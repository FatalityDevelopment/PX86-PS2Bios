/*******************************************************************************
 CLEARSPU - silences the sound processor SPU2 and does not stay

 Afterwards both cores are on without sound, nothing plays, nothing is on its way,
 no interrupt is asked for, all volumes are 0 and sound memory is empty.
 ******************************************************************************/

ModuleId:
    hexcode :ModuleId.name
    hexcode $00000101

string ModuleId.name "clearspu"


//------------------------------------------------------------------------------
define R.Attr           $19a                // of a core, from $bf900000 or $bf900400
define R.IrqAddress     $19c
define R.Koff           $1a4
define R.Tsa            $1a8
define R.AutoDma        $1b0
define R.Endx           $340
define R.Statx          $344

define G.Out            $7c0                // both cores

define Dma.Address      $10c0               // channel 4, from $bf800000
define Dma.Blocks       $10c4
define Dma.Control      $10c8
define Dma.Control7     $1508               // channel 7

define Pieces           1024                // of 2 KB


//==============================================================================
// Start
//==============================================================================

fnc Start(void) \s0,s1
{
    lui t0, $bf80
    sw zero, :Dma.Control(t0)
    sw zero, :Dma.Control7(t0)
    addiu a0, zero, 4
    jal :DmaPriority
    addiu a1, zero, 3

    jal :DmaEnable
    addiu a0, zero, 4

    lui s0, $bf90
    sh zero, :G.Out(s0)
    for (s1 = 0; s1 < 2; s1 += 1)
    {
        call Silence(s0)
        addiu s0, s0, $400
    }

    call ClearMemory()
    return 1
}


//------------------------------------------------------------------------------
// Silence(registers of a core): stops it, then sets every volume, switch, voice and
// effect to 0
//------------------------------------------------------------------------------
fnc Silence(EE a0) \s0
{
    s0 = a0
    sh zero, :R.AutoDma(s0)
    sh zero, :R.Attr(s0)
    call Pause()
    ori t0, zero, $8000                     // on
    sh t0, :R.Attr(s0)
    call Pause()

    addiu t0, zero, -1
    addiu t1, zero, $ff
    sh t0, :R.Koff(s0)
    sh t1, $1a6(s0)
    call Pause()

    call Zero(s0, $180)                     // voices
    addiu a0, s0, $180                      // modulation, noise, the ways of the voices
    call Zero(a0, $1a)
    addiu a0, s0, :R.IrqAddress
    call Zero(a0, 4)
    addiu a0, s0, $1c0                      // addresses of voices and effects
    call Zero(a0, $180)
    sh zero, :R.Endx(s0)
    sh zero, $342(s0)

    lui a0, $bf90                           // volumes: the second core has them $28 further
    andi t0, s0, $400
    if (t0 != zero)
    {
        addiu a0, a0, $28
    }

    addiu a0, a0, $760
    call Zero(a0, $28)
}


//------------------------------------------------------------------------------
fnc Zero(EE a0, EE a1)                                  // registers, bytes
{
    while (a1 > 0)
    {
        sh zero, $0(a0)
        addiu a0, a0, 2
        addiu a1, a1, -2
    }
}


//------------------------------------------------------------------------------
// About ten samples
//------------------------------------------------------------------------------
fnc Pause(void)
{
    for (t0 = 0; t0 < 1300; t0 += 1)
    {
        nop
    }
}


//------------------------------------------------------------------------------
// All 2 MB, through the first core
//------------------------------------------------------------------------------
fnc ClearMemory(void)
{
    lui t0, $bf90
    lui t1, $bf80
    for (t2 = 0; t2 < :Pieces; t2 += 1)
    {
        srl t3, t2, 6                       // $400 halfwords each
        sh t3, :R.Tsa(t0)
        sll t3, t2, 10
        sh t3, $1aa(t0)
        ori t3, zero, $8020                 // on, DMA to sound memory
        sh t3, :R.Attr(t0)

        setreg t3, :Zeros
        sw t3, :Dma.Address(t1)
        lui t3, 32                          // 32 blocks of 16 words
        ori t3, t3, $10
        sw t3, :Dma.Blocks(t1)
        lui t3, $0100
        ori t3, t3, $0201
        sw t3, :Dma.Control(t1)
        lui t4, 1                           // give up after a while

        ClearMemory.wait:
            lw t3, :Dma.Control(t1)
            lui t5, $0100
            and t3, t3, t5
            beq t3, zero, :ClearMemory.ready
            addiu t4, t4, -1

            bne t4, zero, :ClearMemory.wait
            nop

        ClearMemory.ready:
            lhu t3, :R.Statx(t0)
            andi t3, t3, $80
            bne t3, zero, :ClearMemory.next
            addiu t4, t4, -1

            bgtz t4, :ClearMemory.ready
            nop

        ClearMemory.next:
            ori t3, zero, $8000
            sh t3, :R.Attr(t0)
    }

    sh zero, :R.Tsa(t0)
    sh zero, $1aa(t0)
}


//==============================================================================
// Data
//==============================================================================

memalign 16
Zeros:
    addradd 2048


//==============================================================================
// Imports: magic, link, version, name, then a stub for each function
//==============================================================================

    hexcode $41e00000
    hexcode 0
    hexcode $00000102
    hexcode $63616d64                       // "dmacman"
    hexcode $006e616d

DmaPriority:
    hexcode $03e00008
    hexcode $24000021

DmaEnable:
    hexcode $03e00008
    hexcode $24000022
    hexcode 0
    hexcode 0
