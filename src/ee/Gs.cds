/*******************************************************************************
 EE kernel - GS video modes and interrupt mask
 ******************************************************************************/


//==============================================================================
// Video mode
//==============================================================================

//------------------------------------------------------------------------------
// SetGsCrt(interlace, mode, field). A mode that is not in the table gives NTSC.
// The horizontal sync registers are not programmed: PX86 does not use them.
//------------------------------------------------------------------------------
fnc SetGsCrt(EE a0, EE a1, EE a2)                       // interlace, mode, field
{
    andi a1, a1, $ff
    setreg t0, :VideoModes
    setreg t1, :VideoModes.end

    SetGsCrt.find:
        lw t2, $0(t0)
        beq t2, a1, :SetGsCrt.found
        addiu t0, t0, $18

        bne t0, t1, :SetGsCrt.find
        nop

    setreg t0, :VideoModes
    addiu t0, t0, $18

    SetGsCrt.found:                         // t0 = the row after it
        setreg t1, $b2000000
        lwu t2, -$10(t0)
        lwu t3, -$c(t0)
        dsll32 t3, t3, 0
        or t2, t2, t3
        sd t2, $10(t1)                      // SMODE1

        lwu t2, -$8(t0)
        lwu t3, -$4(t0)
        dsll32 t3, t3, 0
        or t2, t2, t3
        sd t2, $70(t1)                      // SYNCV

        lwu t2, -$14(t0)
        sd t2, $30(t1)                      // SRFSH

        andi t2, a0, 1
        andi t3, a2, 1
        sll t3, t3, 1
        or t2, t2, t3
        sd t2, $20(t1)                      // SMODE2: interlace, field or frame
}


//------------------------------------------------------------------------------
// Rows: mode, SRFSH, SMODE1 low and high, SYNCV low and high. SYNCV holds the
// line counts of the video modes.
//------------------------------------------------------------------------------
VideoModes:
    hexcode $00000002                       // NTSC
    hexcode $00000008
    hexcode $40804504
    hexcode $00000007
    hexcode $01a01801
    hexcode $00c78006

    hexcode $00000003                       // PAL
    hexcode $00000008
    hexcode $40806504
    hexcode $00000007
    hexcode $02801401
    hexcode $00a90005

    hexcode $00000050                       // 480p
    hexcode $00000004
    hexcode $40400504
    hexcode $00000017
    hexcode $01e00009
    hexcode $00c78000

    hexcode $00000051                       // 1080i
    hexcode $00000004
    hexcode $402004b2
    hexcode $00000003
    hexcode $01e00004
    hexcode $0150e000

    hexcode $00000052                       // 720p
    hexcode $00000004
    hexcode $402004b2
    hexcode $00000013
    hexcode $01400005
    hexcode $00ab4000

    hexcode $00000053                       // 576p
    hexcode $00000004
    hexcode $40480504
    hexcode $00000017
    hexcode $02700005
    hexcode $00a90000

    hexcode $0000001a                       // 640x480 60 Hz
    hexcode $00000004
    hexcode $4040047a
    hexcode $00000013
    hexcode $0210000a
    hexcode $00478000

    hexcode $0000001b                       // 72 Hz
    hexcode $00000004
    hexcode $404004e3
    hexcode $00000013
    hexcode $01c00009
    hexcode $00678000

    hexcode $0000001c                       // 75 Hz
    hexcode $00000004
    hexcode $404004e3
    hexcode $00000013
    hexcode $01000001
    hexcode $00678000

    hexcode $0000001d                       // 85 Hz
    hexcode $00000004
    hexcode $40400083
    hexcode $00000013
    hexcode $01900001
    hexcode $00678000

    hexcode $0000002a                       // 800x600 56 Hz
    hexcode $00000004
    hexcode $40400083
    hexcode $00000013
    hexcode $01600001
    hexcode $00496000

    hexcode $0000002b                       // 60 Hz
    hexcode $00000004
    hexcode $4040063e
    hexcode $00000013
    hexcode $01700001
    hexcode $00896000

    hexcode $0000002c                       // 72 Hz
    hexcode $00000004
    hexcode $40400655
    hexcode $00000013
    hexcode $01700025
    hexcode $00c96000

    hexcode $0000002d                       // 75 Hz
    hexcode $00000004
    hexcode $40400563
    hexcode $00000013
    hexcode $01500001
    hexcode $00696000

    hexcode $0000002e                       // 85 Hz
    hexcode $00000004
    hexcode $404000cb
    hexcode $00000013
    hexcode $01b00001
    hexcode $00696000

    hexcode $0000003b                       // 1024x768 60 Hz
    hexcode $00000004
    hexcode $404000eb
    hexcode $00000013
    hexcode $01d00003
    hexcode $00cc0000

    hexcode $0000003c                       // 70 Hz
    hexcode $00000004
    hexcode $4020061e
    hexcode $00000013
    hexcode $01d00003
    hexcode $00cc0000

    hexcode $0000003d                       // 75 Hz
    hexcode $00000004
    hexcode $4020051b
    hexcode $00000013
    hexcode $01c00001
    hexcode $006c0000

    hexcode $0000003e                       // 85 Hz
    hexcode $00000004
    hexcode $40200039
    hexcode $00000013
    hexcode $02400001
    hexcode $006c0000

    hexcode $0000004a                       // 1280x1024 60 Hz
    hexcode $00000004
    hexcode $40200041
    hexcode $00000013
    hexcode $02600001
    hexcode $00700000

    hexcode $0000004b                       // 75 Hz
    hexcode $00000004
    hexcode $40200051
    hexcode $00000013
    hexcode $02600001
    hexcode $00700000

VideoModes.end:


//==============================================================================
// Interrupt mask
//==============================================================================

fnc GsGetImr(void)
{
    lui t0, $8001
    ld v0, :K.GsImr(t0)
}


//------------------------------------------------------------------------------
fnc GsPutImr(EE a0)                                     // mask; returns the previous mask
{
    lui t0, $8001
    ld v0, :K.GsImr(t0)
    sd a0, :K.GsImr(t0)

    setreg t1, $b2001010
    sd a0, $0(t1)
}


//==============================================================================
// Screen position
//==============================================================================

//------------------------------------------------------------------------------
// The position parameters are kept for the program but not applied
//------------------------------------------------------------------------------
fnc GetGsHParam(EE a0, EE a1, EE a2)                    // three addresses
{
    lui t0, $8001
    lw t1, $ab0(t0)                         // K.GsHParam
    lw t2, $ab4(t0)
    lw t3, $ab8(t0)
    sw t1, $0(a0)
    sw t2, $0(a1)
    sw t3, $0(a2)
}


//------------------------------------------------------------------------------
fnc SetGsHParam(EE a0, EE a1, EE a2, EE a3)             // four addresses
{
    lui t0, $8001
    lw t1, $0(a0)
    lw t2, $0(a1)
    lw t3, $0(a2)
    lw t4, $0(a3)
    sw t1, $ab0(t0)                         // K.GsHParam
    sw t2, $ab4(t0)
    sw t3, $ab8(t0)
    sw t4, $abc(t0)
}


//------------------------------------------------------------------------------
fnc GetGsVParam(void)
{
    lui t0, $8001
    lw v0, :K.GsVParam(t0)
}


//------------------------------------------------------------------------------
fnc SetGsVParam(EE a0)                                  // value
{
    lui t0, $8001
    sw a0, :K.GsVParam(t0)
}


//------------------------------------------------------------------------------
// _GetGsDxDyOffset(mode, *dx, *dy, *dw, *dh): the screen needs no correction
//------------------------------------------------------------------------------
fnc GetGsOffset(EE a0, EE a1, EE a2, EE a3)             // mode, dx, dy, dw
{
    sw zero, $0(a1)
    sw zero, $0(a2)
    sw zero, $0(a3)
    sw zero, $0(t0)
}
