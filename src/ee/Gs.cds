/*******************************************************************************
 Browser - video mode, textures and the GIF

 The screen is 640 x 448, interlaced, with two buffers of 32 bit pixels. Only the save icons
 have a depth buffer. GS memory, in blocks of 256 bytes:
   $0000 buffer 0   $1180 buffer 1   $2300 environment   $2f00 font   $3300 icons
   $3500 orb   $3580 picture of a save icon   $3680 its texture   $3700 logo
   $3b00 finished save icons   $3f80 their depth buffer
 ******************************************************************************/


//==============================================================================
// Setup
//==============================================================================

fnc InitVideo(void)
{
    call WaitGif()
    addiu t1, zero, 1                       // reset
    setreg t0, :Gif.Control
    sw t1, $0(t0)
    setreg t0, :Gif.Mode
    sw zero, $0(t0)

    setreg t0, :Dma.Control                 // DMA on
    lw t1, $0(t0)
    ori t1, t1, 1
    sw t1, $0(t0)

    call SetRegisters(:VideoRegisters, :VideoRegisters.end)
    setreg t0, 100000                       // the video clock settles

    InitVideo.wait:
        bne t0, zero, :InitVideo.wait
        addiu t0, t0, -1
}


//------------------------------------------------------------------------------
fnc SetRegisters(EE a0, EE a1)                          // table of GS registers, its end
{
    setreg t2, :Gs

    SetRegisters.next:
        lw t3, $0(a0)
        lwu t4, $4(a0)
        lwu t5, $8(a0)
        addiu a0, a0, $c
        addu t3, t3, t2
        dsll32 t5, t5, 0
        or t4, t4, t5
        bne a0, a1, :SetRegisters.next
        sd t4, $0(t3)
}


//------------------------------------------------------------------------------
// GS registers for NTSC: offset, low, high
//------------------------------------------------------------------------------
VideoRegisters:
    hexcode $0000                           // PMODE: picture off
    hexcode 0
    hexcode 0

    hexcode $1000                           // CSR: reset
    hexcode $00000200
    hexcode 0

    hexcode $1010                           // IMR: no interrupts
    hexcode $00007f00
    hexcode 0

    hexcode $1000                           // CSR: clear all events
    hexcode $0000001f
    hexcode 0

    hexcode $0000                           // PMODE: picture off
    hexcode 0
    hexcode 0

    hexcode $0010                           // SMODE1, sync held
    hexcode $40814504
    hexcode $00000007

    hexcode $0030                           // SRFSH
    hexcode $00000008
    hexcode 0

    hexcode $0040                           // SYNCH1
    hexcode $1f06f040
    hexcode $0007f5b6

    hexcode $0050                           // SYNCH2
    hexcode $0033a4d8
    hexcode 0

    hexcode $0060                           // SYNCV
    hexcode $01a01801
    hexcode $00c78006

    hexcode $0020                           // SMODE2: interlaced, field mode
    hexcode $00000001
    hexcode 0

    hexcode $00e0                           // BGCOLOR: black
    hexcode 0
    hexcode 0

    hexcode $0070                           // DISPFB1: buffer 0, 640 wide
    hexcode $00001400
    hexcode 0

    hexcode $0090                           // DISPFB2
    hexcode $00001400
    hexcode 0

    hexcode $0080                           // DISPLAY1: 640 x 448 at 636, 50
    hexcode $0183227c
    hexcode $001bf9ff

    hexcode $00a0                           // DISPLAY2
    hexcode $0183227c
    hexcode $001bf9ff

    hexcode $0010                           // SMODE1, sync runs
    hexcode $40804504
    hexcode $00000007

VideoRegisters.end:


//------------------------------------------------------------------------------
// Leaves the GS to a game as it is after power on: no picture, empty memory, the drawing
// state reset and the video mode of the kernel. Uses the memory of the save icons.
//------------------------------------------------------------------------------
fnc ReleaseVideo(void) \s0
{
    setreg t0, :Gs
    sd zero, :Gs.Pmode(t0)
    call ClearQuads(:Empty, :Empty.Quads)

    setreg t0, :Packet.Upload
    lui t1, $2000
    or t0, t0, t1
    lui t1, $0010                           // 32 bit pixels, 1024 wide, from block 0
    sw t1, $14(t0)
    addiu t1, zero, 1024                    // all 4 MB
    sw t1, $30(t0)
    sw t1, $34(t0)
    call SendGif(:Packet.Upload, 5)

    for (s0 = 16; s0 != 0; s0--)
    {
        setreg t0, :Packet.Image
        lui t1, $2000
        or t0, t0, t1
        ori t1, zero, $c000                 // Empty.Quads, last packet
        sw t1, $0(t0)
        call SendGif(:Packet.Image, 1)
        call SendGif(:Empty, :Empty.Quads)
    }

    call SendGif(:Packet.Finish, 2)
    call WaitFinish()

    addiu t1, zero, 1                       // reset
    setreg t0, :Gif.Control
    sw t1, $0(t0)
    call SetRegisters(:ReleasedRegisters, :ReleasedRegisters.end)
    addiu a0, zero, 1                       // interlaced, NTSC, frame mode
    addiu a1, zero, 2
    addiu a2, zero, 1
    addiu v1, zero, :Sys.SetVideoMode
    syscall
}

define Empty                $21000000
define Empty.Quads          $4000


ReleasedRegisters:
    hexcode $1000                           // CSR: reset
    hexcode $00000200
    hexcode 0

    hexcode $1010                           // IMR: no interrupts
    hexcode $0000ff00
    hexcode 0

    hexcode $0000                           // PMODE: picture off
    hexcode 0
    hexcode 0

    hexcode $0070                           // DISPFB1
    hexcode 0
    hexcode 0

    hexcode $0080                           // DISPLAY1
    hexcode 0
    hexcode 0

    hexcode $0090                           // DISPFB2
    hexcode 0
    hexcode 0

    hexcode $00a0                           // DISPLAY2
    hexcode 0
    hexcode 0

ReleasedRegisters.end:


//==============================================================================
// Textures
//==============================================================================

fnc UploadTextures(void) \s0
{
    setreg s0, :Textures

    UploadTextures.next:
        call UploadTexture(s0)
        addiu s0, s0, $10
        setreg t0, :Textures.end
        bne s0, t0, :UploadTextures.next
        nop

    call SendGif(:Packet.Drawing, 13)       // also drops what the texture cache held before
}


//------------------------------------------------------------------------------
// Sends the size and place in GS memory, then the pixels in parts of up to 256 KB
//------------------------------------------------------------------------------
fnc UploadTexture(EE a0) \s0,s1,s2                      // row of Textures
{
    setreg t0, :Packet.Upload
    lui t1, $2000
    or t0, t0, t1
    lw t1, $4(a0)
    sw t1, $14(t0)
    lw t1, $8(a0)
    sw t1, $30(t0)
    lw t1, $c(a0)
    sw t1, $34(t0)

    lw t0, $0(a0)
    lw s0, :Asset.Address(t0)
    lw s1, :Asset.Size(t0)
    srl s1, s1, 4                           // quadwords left
    call SendGif(:Packet.Upload, 5)

    while (s1 != zero)
    {
        s2 = s1
        sltiu t0, s2, $4001
        if (t0 == zero)
        {
            addiu s2, zero, $4000
        }

        setreg t0, :Packet.Image
        lui t1, $2000
        or t0, t0, t1
        ori t1, s2, $8000                   // count, last packet
        sw t1, $0(t0)
        call SendGif(:Packet.Image, 1)
        call SendGif(s0, s2)

        sll t0, s2, 4
        addu s0, s0, t0
        subu s1, s1, s2
    }
}


//------------------------------------------------------------------------------
// Rows: asset; pixel format << 24 | width / 64 << 16 | first block; width; height.
// The packets in the packs name the same places, so these cannot move on their own.
//------------------------------------------------------------------------------
Textures:
    hexcode :Assets.Environment             // 16 bit
    hexcode $020c2300
    hexcode 768
    hexcode 512

    hexcode :Assets.Font
    hexcode $00082f00
    hexcode 512
    hexcode 128

    hexcode :Assets.Icons
    hexcode $00083300
    hexcode 512
    hexcode 64

    hexcode :Assets.Logo
    hexcode $00083700
    hexcode 512
    hexcode 128

Textures.end:


//==============================================================================
// Buffers
//==============================================================================

//------------------------------------------------------------------------------
// The GS draws into this buffer from now on
//------------------------------------------------------------------------------
fnc SelectBuffer(EE a0)                                 // 0 or 1
{
    setreg t0, :Packet.Frame
    lui t1, $2000
    or t0, t0, t1
    lui t1, 10                              // width / 64
    if (a0 != zero)
    {
        ori t1, t1, 140                     // buffer 1 starts at page 140
    }

    sw t1, $10(t0)
    call SendGif(:Packet.Frame, 2)
}


//------------------------------------------------------------------------------
fnc ShowBuffer(EE a0)                                   // 0 or 1
{
    setreg t0, :Gs
    addiu t1, zero, $1400                   // width / 64 << 9
    if (a0 != zero)
    {
        ori t1, t1, 140
    }

    sd t1, :Gs.Dispfb1(t0)
    ori t1, zero, $ffa5                     // circuit 1 on, over the background color
    sd t1, :Gs.Pmode(t0)
}


//==============================================================================
// Waiting
//==============================================================================

//------------------------------------------------------------------------------
// Until the GS has drawn everything up to Packet.Finish
//------------------------------------------------------------------------------
fnc WaitFinish(void)
{
    setreg t0, :Gs.Status
    lui t1, $0800                           // tries

    WaitFinish.look:
        ld t2, $0(t0)
        andi t2, t2, 2
        bne t2, zero, :WaitFinish.done
        addiu t1, t1, -1

        bne t1, zero, :WaitFinish.look
        nop

    call Fail(:Error.Finish)

    WaitFinish.done:
        sd t2, $0(t0)                       // writing an event clears it
}


//------------------------------------------------------------------------------
// Until the next vertical blank starts. Work in the background goes on meanwhile.
//------------------------------------------------------------------------------
fnc WaitVsync(void) \s0
{
    setreg t0, :Gs.Status
    addiu t2, zero, 8
    sd t2, $0(t0)                           // forget an old one
    lui s0, $0040                           // tries

    WaitVsync.look:
        call ContinueWork()
        setreg t0, :Gs.Status
        ld t2, $0(t0)
        andi t2, t2, 8
        bne t2, zero, :WaitVsync.done
        addiu s0, s0, -1

        bne s0, zero, :WaitVsync.look
        nop

    call Fail(:Error.Vsync)

    WaitVsync.done:
        sd t2, $0(t0)
}


//==============================================================================
// GIF
//==============================================================================

//------------------------------------------------------------------------------
// Sends packets to the GS and waits until they are read
//------------------------------------------------------------------------------
fnc SendGif(EE a0, EE a1)                               // address, quadwords
{
    setreg t0, :Dma.Gif
    sll a0, a0, 3                           // DMA takes physical addresses
    srl a0, a0, 3
    sw a0, :Dma.Address(t0)
    sw a1, :Dma.Count(t0)
    addiu t1, zero, $101                    // from memory, start
    sw t1, $0(t0)
    call WaitGif()
}


//------------------------------------------------------------------------------
fnc WaitGif(void)
{
    setreg t0, :Dma.Gif
    lui t1, $0800                           // tries

    WaitGif.look:
        lw t2, $0(t0)
        andi t2, t2, $100
        beq t2, zero, :WaitGif.done
        addiu t1, t1, -1

        bne t1, zero, :WaitGif.look
        nop

    call Fail(:Error.Gif)

    WaitGif.done:
}


//==============================================================================
// Packets
//==============================================================================

//------------------------------------------------------------------------------
// A GIF tag: count and "last" bit, format, registers; then the GS registers to write:
// value low, value high, register, 0
//------------------------------------------------------------------------------
memalign 16
Packet.Drawing:                             // state that no picture changes
    hexcode $0000800c
    hexcode $10000000
    hexcode $0000000e
    hexcode 0

    hexcode 1                               // PRMODECONT: use PRIM
    hexcode 0
    hexcode $1a
    hexcode 0

    hexcode 0                               // XYOFFSET_1
    hexcode 0
    hexcode $18
    hexcode 0

    hexcode $027f0000                       // SCISSOR_1: 0 to 639, 0 to 447
    hexcode $01bf0000
    hexcode $40
    hexcode 0

    hexcode $00030000                       // TEST_1: every pixel passes
    hexcode 0
    hexcode $47
    hexcode 0

    hexcode 0                               // ZBUF_1: never written
    hexcode 1
    hexcode $4e
    hexcode 0

    hexcode 1                               // COLCLAMP
    hexcode 0
    hexcode $46
    hexcode 0

    hexcode 0                               // PABE
    hexcode 0
    hexcode $49
    hexcode 0

    hexcode 0                               // FBA_1
    hexcode 0
    hexcode $4a
    hexcode 0

    hexcode 0                               // TEXA: 16 bit pixels with their top bit are opaque
    hexcode $00000080
    hexcode $3b
    hexcode 0

    hexcode $00000044                       // ALPHA_1: mix with what is there
    hexcode 0
    hexcode $42
    hexcode 0

    hexcode 0                               // TEXFLUSH
    hexcode 0
    hexcode $3f
    hexcode 0

    hexcode 0                               // DIMX
    hexcode 0
    hexcode $44
    hexcode 0


Packet.Frame:
    hexcode $00008001
    hexcode $10000000
    hexcode $0000000e
    hexcode 0

    hexcode $000a0000                       // FRAME_1; SelectBuffer sets the page
    hexcode 0
    hexcode $4c
    hexcode 0


Packet.Finish:
    hexcode $00008001
    hexcode $10000000
    hexcode $0000000e
    hexcode 0

    hexcode 0                               // FINISH
    hexcode 0
    hexcode $61
    hexcode 0


Packet.Upload:                              // UploadTexture sets the values
    hexcode $00008004
    hexcode $10000000
    hexcode $0000000e
    hexcode 0

    hexcode 0                               // BITBLTBUF: place
    hexcode 0
    hexcode $50
    hexcode 0

    hexcode 0                               // TRXPOS: 0, 0
    hexcode 0
    hexcode $51
    hexcode 0

    hexcode 0                               // TRXREG: width, height
    hexcode 0
    hexcode $52
    hexcode 0

    hexcode 0                               // TRXDIR: from memory to the GS
    hexcode 0
    hexcode $53
    hexcode 0


Packet.Image:                               // tag in front of pixels; UploadTexture sets the count
    hexcode 0
    hexcode $08000000
    hexcode 0
    hexcode 0
