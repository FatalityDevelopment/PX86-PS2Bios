/*******************************************************************************
 LIBSD - the sound processor SPU2 (library libsd)

 Programs load it themselves.
 ******************************************************************************/

ModuleId:
    hexcode :ModuleId.name
    hexcode $00000105

string ModuleId.name "libsd"


//------------------------------------------------------------------------------
// Registers of a core, from $bf900000 or $bf900400
//------------------------------------------------------------------------------
define R.VolumeL        $000                // of a voice; the next voice $10 further
define R.VolumeR        $002
define R.Pitch          $004
define R.Adsr1          $006
define R.Adsr2          $008
define R.Pmon           $180
define R.Non            $184
define R.VmixL          $188
define R.VmixEl         $18c
define R.VmixR          $190
define R.VmixEr         $194
define R.Mmix           $198
define R.Attr           $19a
define R.Kon            $1a0
define R.Koff           $1a4
define R.Tsa            $1a8                // where a transfer starts in sound memory
define R.Data           $1ac                // the processor writes sound memory here
define R.AutoDma        $1b0
define R.Ssa            $1c0                // of a voice; the next voice 12 further
define R.Esa            $2e0
define R.EffectSizes    $2e4                // two sizes, then twenty addresses
define R.SameL          $2ec
define R.SameR          $2f0
define R.Comb1L         $2f4
define R.SameSourceL    $304
define R.Apf1L          $32c
define R.Apf1R          $330
define R.Eea            $33c
define R.Endx           $340
define R.Statx          $344

define M.Mvol           $760                // second core: $28 further, not $400
define M.Evol           $764
define M.Avol           $768
define M.Bvol           $76c
define M.EffectVolumes  $774                // ten
define M.Wall           $77e
define M.Second         $28
define M.Back           -$3d8

define G.Out            $7c0                // both cores
define G.IrqInfo        $7c2
define G.SpdifMode      $7c6
define G.SpdifMedia     $7c8
define G.SpdifCopy      $7ca

define Attr.On          $8000
define Attr.Sound       $4000
define Attr.Effects     $80
define Attr.Irq         $40
define Attr.Dma         $30
define Attr.ByCpu       $10
define Attr.Write       $20
define Attr.Read        $30

define Statx.Ready      $80

define Dma.Address      $0                  // $bf8010c0 for core 0, $bf801500 for core 1
define Dma.Blocks       $4
define Dma.Control      $8

define Irq.Sound        9
define Irq.Dma0         $24
define Irq.Dma1         $28


//------------------------------------------------------------------------------
// What is known of a core
//------------------------------------------------------------------------------
define C.Kind           $00                 // what its channel does
define C.Unread         $04                 // a transfer ended, and nobody knows
define C.Handler        $08
define C.Argument       $0c
define C.Callback       $10                 // the older way
define C.Half           $14                 // of a buffer that repeats
define C.From           $18
define C.Bytes          $1c                 // in a half
define C.Event          $20                 // bit 0: the channel is free
define C.ClearAt        $24                 // next piece of a work area
define C.ClearLast      $28
define C.Quiet          $2c                 // tell no handler
define C.Mode           $30                 // of the effect
define C.Delay          $34
define C.Feedback       $38
define C.Size           $3c

define Kind.Voice       1
define Kind.Clear       2
define Kind.Block       3
define Kind.Loop        4

define Error.Value      -100
define Error.Unread     -201
define Error.Handler    -202
define Error.Busy       -210

define Silence          $2800               // where silent voices play, after the areas of the cores
define Piece            $200                // of a work area, in halfwords
define Piece.Back       -$200


//==============================================================================
// Start
//==============================================================================

fnc Start(void) \s0,s1
{
    setreg a0, :Library
    jal :QueryLibrary
    nop

    if (v0 != zero)
    {
        return 1                            // there is one already: leave
    }

    setreg s0, :Cores
    for (s1 = 0; s1 < 2; s1 += 1)
    {
        setreg a0, :EventParam
        jal :CreateEvent
        nop

        sw v0, :C.Event(s0)
        addiu s0, s0, :C.Size
    }

    addiu a0, zero, 4
    jal :DmaPriority
    addiu a1, zero, 3

    addiu a0, zero, 7
    jal :DmaPriority
    addiu a1, zero, 3

    jal :DmaEnable
    addiu a0, zero, 4

    jal :DmaEnable
    addiu a0, zero, 7

    setreg a0, :Library
    jal :RegisterLibrary
    nop

    return 0
}

EventParam:                                 // attributes (several may wait), option, bits
    hexcode 2
    hexcode 0
    hexcode 1


//------------------------------------------------------------------------------
// Library table; an entry is found by its place, counted from 0
//------------------------------------------------------------------------------
Library:
    hexcode $41c00000
    hexcode 0
    hexcode $00000105
    hexcode $7362696c                       // "libsd"
    hexcode $00000064
    hexcode :Nothing                        // 0
    hexcode :Nothing                        // 1
    hexcode :Quit                           // 2
    hexcode :Nothing                        // 3
    hexcode :Init                           // 4
    hexcode :SetParam                       // 5
    hexcode :GetParam                       // 6
    hexcode :SetSwitch                      // 7
    hexcode :GetSwitch                      // 8
    hexcode :SetAddr                        // 9
    hexcode :GetAddr                        // 10
    hexcode :SetCoreAttr                    // 11
    hexcode :GetCoreAttr                    // 12
    hexcode :Note2Pitch                     // 13
    hexcode :Pitch2Note                     // 14
    hexcode :ProcBatch                      // 15
    hexcode :ProcBatchEx                    // 16
    hexcode :VoiceTrans                     // 17
    hexcode :BlockTrans                     // 18
    hexcode :VoiceTransStatus               // 19
    hexcode :BlockTransStatus               // 20
    hexcode :SetTransCallback               // 21
    hexcode :SetIrqCallback                 // 22
    hexcode :SetEffectAttr                  // 23
    hexcode :GetEffectAttr                  // 24
    hexcode :ClearEffectWorkArea            // 25
    hexcode :SetTransHandler                // 26
    hexcode :SetSoundHandler                // 27
    hexcode :GetTransArgument               // 28
    hexcode :GetSoundArgument               // 29
    hexcode :StopTrans                      // 30
    hexcode :CleanEffectWorkArea            // 31
    hexcode :SetEffectMode                  // 32
    hexcode :SetEffectParams                // 33
    hexcode 0


//------------------------------------------------------------------------------
Nothing:
    jr ra
    addu v0, zero, zero


//==============================================================================
// Helpers
//==============================================================================

//------------------------------------------------------------------------------
// Bit 0 of a0: the core. Returns its registers in v0 and what is known of it in v1.
// Changes t8 only.
//------------------------------------------------------------------------------
Core:
    andi t8, a0, 1
    setreg v1, :Cores
    beq t8, zero, :Core.registers
    lui v0, $bf90

    addiu v0, v0, $400
    addiu v1, v1, :C.Size

    Core.registers:
        jr ra
        nop


//------------------------------------------------------------------------------
// Bit 0 of a0: the core. Returns the registers of its DMA channel in v0.
//------------------------------------------------------------------------------
Channel:
    andi t8, a0, 1
    lui v0, $bf80
    beq t8, zero, :Channel.end
    addiu v0, v0, $10c0

    addiu v0, v0, $440

    Channel.end:
        jr ra
        nop


//------------------------------------------------------------------------------
// Interrupts off. Returns what CpuResume wants.
//------------------------------------------------------------------------------
fnc Lock(void)
{
    addiu sp, sp, -$18
    jal :CpuSuspend
    addiu a0, sp, $10

    lw v0, $10(sp)
    addiu sp, sp, $18
}


//------------------------------------------------------------------------------
// Waits until sound memory has taken everything, but not for ever
//------------------------------------------------------------------------------
Ready:                                      // registers of the core
    lui t0, 2

    Ready.wait:
        lhu t1, :R.Statx(a0)
        andi t1, t1, :Statx.Ready
        bne t1, zero, :Ready.end
        addiu t0, t0, -1

        bne t0, zero, :Ready.wait
        nop

    Ready.end:
        jr ra
        nop


//------------------------------------------------------------------------------
// About ten samples
//------------------------------------------------------------------------------
Pause:
    addiu t0, zero, 2600

    Pause.wait:
        bne t0, zero, :Pause.wait
        addiu t0, t0, -1

    jr ra
    nop


//------------------------------------------------------------------------------
// Changes attributes of a core: bits to clear, bits to set
//------------------------------------------------------------------------------
fnc ChangeAttr(EE a0, EE a1, EE a2) \s0,s1,s2
{
    s1 = a1
    s2 = a2
    jal :Core
    nop

    s0 = v0
    call Lock()
    lhu t0, :R.Attr(s0)
    nor t1, s1, zero
    and t0, t0, t1
    or t0, t0, s2
    sh t0, :R.Attr(s0)
    jal :CpuResume
    addu a0, v0, zero
}


//==============================================================================
// Init and Quit
//==============================================================================

//------------------------------------------------------------------------------
// Init(warm): everything silent. A warm start keeps the volumes of the cores and
// the place of the effects.
//------------------------------------------------------------------------------
fnc Init(EE a0) \s0,s1,s2
{
    s2 = a0
    call Detach()

    setreg t0, :Sound.Handler
    sw zero, $0(t0)
    sw zero, $4(t0)
    sw zero, $8(t0)
    setreg t0, :SpdifMode
    sw zero, $0(t0)

    lui s0, $bf90
    addiu t0, zero, $900
    sh t0, :G.SpdifMode(s0)
    addiu t0, zero, $200
    sh t0, :G.SpdifMedia(s0)
    addiu t0, zero, 8
    sh t0, :G.SpdifCopy(s0)
    if (s2 == zero)
    {
        sh zero, :G.Out(s0)
        jal :Pause
        nop

        ori t0, zero, $8000
        sh t0, :G.Out(s0)
        jal :Pause
        nop

        call Reset(0)
        call Reset(1)
    }

    for (s1 = 0; s1 < 2; s1 += 1)
    {
        call Forget(s1)
    }

    call Silent()

    ori t0, zero, $c032
    sh t0, :G.Out(s0)
    call Mix(0, s2)
    call Mix(1, s2)
    call Attach()
    return 0
}


//------------------------------------------------------------------------------
// The first start of a core
//------------------------------------------------------------------------------
fnc Reset(EE a0) \s0,s1
{
    s1 = a0
    jal :Core
    nop

    s0 = v0
    sh zero, :R.AutoDma(s0)
    sh zero, :R.Attr(s0)
    jal :Pause
    nop

    ori t0, zero, :Attr.On
    sh t0, :R.Attr(s0)
    jal :Pause
    nop

    sh zero, :R.Pmon(s0)
    sh zero, $182(s0)
    sh zero, :R.Non(s0)
    sh zero, $186(s0)

    addiu t0, s1, $e                        // effects: the last 64 K halfwords of each half
    sh t0, :R.Esa(s0)
    addiu t1, zero, -8
    sh t1, $2e2(s0)
    sh t0, :R.Eea(s0)

    setreg t2, :Cores
    beq s1, zero, :Reset.volumes
    lui t1, $bf90

    addiu t1, t1, :M.Second
    addiu t2, t2, :C.Size

    Reset.volumes:
        sh zero, :M.Mvol(t1)
        sh zero, $762(t1)
        sh zero, :M.Evol(t1)
        sh zero, $766(t1)
        sw zero, :C.Argument(t2)
        sw zero, :C.Mode(t2)
        sw zero, :C.Delay(t2)
        sw zero, :C.Feedback(t2)
}


//------------------------------------------------------------------------------
// No transfer, no handlers
//------------------------------------------------------------------------------
fnc Forget(EE a0) \s0,s1
{
    s0 = a0
    jal :Channel
    nop

    sw zero, :Dma.Control(v0)
    jal :Core
    addu a0, s0, zero

    s1 = v1
    sh zero, :R.AutoDma(v0)
    sw zero, :C.Kind(s1)
    sw zero, :C.Unread(s1)
    sw zero, :C.Handler(s1)
    sw zero, :C.Callback(s1)
    sw zero, :C.Half(s1)
    lw a0, :C.Event(s1)
    jal :SetEvent                           // whoever waits has nothing to wait for
    addiu a1, zero, 1

    call ChangeAttr(s0, :Attr.Dma, 0)
}


//------------------------------------------------------------------------------
// All voices play a silent block that repeats, then none plays
//------------------------------------------------------------------------------
fnc Silent(void) \s0,s1,s2
{
    lui s0, $bf90
    sh zero, :R.Tsa(s0)
    addiu t0, zero, :Silence
    sh t0, $1aa(s0)
    addiu t0, zero, $0700                   // one block: it starts, ends and repeats here
    sh t0, :R.Data(s0)
    for (t1 = 0; t1 < 7; t1 += 1)
    {
        sh zero, :R.Data(s0)
    }

    call ChangeAttr(0, :Attr.Dma, :Attr.ByCpu)
    jal :Ready
    addu a0, s0, zero

    call ChangeAttr(0, :Attr.Dma, 0)

    for (s1 = 0; s1 < 2; s1 += 1)
    {
        s2 = s0
        addiu t1, s0, :R.Ssa
        addiu t2, zero, $3fff
        addiu t3, zero, :Silence
        for (t0 = 0; t0 < 24; t0 += 1)
        {
            sh zero, :R.VolumeL(s2)
            sh zero, :R.VolumeR(s2)
            sh t2, :R.Pitch(s2)
            sh zero, :R.Adsr1(s2)
            sh zero, :R.Adsr2(s2)
            sh zero, $0(t1)
            sh t3, $2(t1)
            addiu s2, s2, $10
            addiu t1, t1, 12
        }

        addiu t0, zero, -1
        addiu t1, zero, $ff
        sh t0, :R.Kon(s0)
        sh t1, $1a2(s0)
        jal :Pause
        nop

        addiu t0, zero, -1
        addiu t1, zero, $ff
        sh t0, :R.Koff(s0)
        sh t1, $1a6(s0)
        jal :Pause
        nop

        sh zero, :R.Endx(s0)
        sh zero, $342(s0)
        addiu s0, s0, $400
    }
}


//------------------------------------------------------------------------------
// What reaches the output: all voices, with and without effects
//------------------------------------------------------------------------------
fnc Mix(EE a0, EE a1) \s0,s1
{
    s0 = a0
    s1 = a1
    jal :Core
    nop

    addiu t0, zero, -1
    addiu t1, zero, $ff
    sh t0, :R.VmixL(v0)
    sh t1, $18a(v0)
    sh t0, :R.VmixEl(v0)
    sh t1, $18e(v0)
    sh t0, :R.VmixR(v0)
    sh t1, $192(v0)
    sh t0, :R.VmixEr(v0)
    sh t1, $196(v0)

    lui t1, $bf90
    if (s0 == zero)
    {
        addiu t0, zero, $ff0                // the first core: its voices and its memory input
        sh t0, :R.Mmix(v0)
        sh zero, :M.Avol(t1)
        sh zero, $76a(t1)
        sh zero, :M.Bvol(t1)
        sh zero, $76e(t1)
    }
    else
    {
        addiu t0, zero, $ffc                // the second also takes the first, at full volume
        sh t0, :R.Mmix(v0)
        addiu t0, zero, $7fff
        sh t0, $790(t1)
        sh t0, $792(t1)
        sh zero, $794(t1)
        sh zero, $796(t1)
    }

    ori t0, s0, $c000                       // on, with sound; the second with external input
    if (s1 != zero)
    {
        ori t0, t0, :Attr.Effects
    }

    sh t0, :R.Attr(v0)
}


//------------------------------------------------------------------------------
// The three interrupts
//------------------------------------------------------------------------------
fnc Attach(void)
{
    addiu a0, zero, :Irq.Dma0
    addiu a1, zero, 1
    setreg a2, :OnTransfer
    jal :RegisterIrq
    addu a3, zero, zero

    addiu a0, zero, :Irq.Dma1
    addiu a1, zero, 1
    setreg a2, :OnTransfer
    jal :RegisterIrq
    addiu a3, zero, 1

    addiu a0, zero, :Irq.Sound
    addiu a1, zero, 1
    setreg a2, :OnSound
    jal :RegisterIrq
    addu a3, zero, zero

    jal :EnableIrq
    addiu a0, zero, :Irq.Dma0

    jal :EnableIrq
    addiu a0, zero, :Irq.Dma1

    jal :EnableIrq
    addiu a0, zero, :Irq.Sound
}


//------------------------------------------------------------------------------
fnc Detach(void)
{
    addiu sp, sp, -$18
    addiu a0, zero, :Irq.Dma0
    jal :DisableIrq
    addiu a1, sp, $10

    addiu a0, zero, :Irq.Dma1
    jal :DisableIrq
    addiu a1, sp, $10

    addiu a0, zero, :Irq.Sound
    jal :DisableIrq
    addiu a1, sp, $10

    jal :ReleaseIrq
    addiu a0, zero, :Irq.Dma0

    jal :ReleaseIrq
    addiu a0, zero, :Irq.Dma1

    jal :ReleaseIrq
    addiu a0, zero, :Irq.Sound

    addiu sp, sp, $18
}


//------------------------------------------------------------------------------
// Quit(): no transfers and no interrupts any more. Sound goes on.
//------------------------------------------------------------------------------
fnc Quit(void)
{
    call StopTrans(0)
    call StopTrans(1)
    call Detach()
    return 0
}


//==============================================================================
// Parameters, switches, addresses
//==============================================================================

//------------------------------------------------------------------------------
// The register of an entry: bits 8-15 number, bit 0 core, bit 7 the registers that
// the second core has $28 further. Returns 0 for a number that does not exist.
// Leaves the entry in a0 and the number in t0; changes t1.
//------------------------------------------------------------------------------
Register:
    andi a0, a0, $ffff
    srl t0, a0, 8
    sltiu t1, t0, $23
    beq t1, zero, :Register.none
    sll t1, t0, 1

    setreg v0, :Registers
    addu t1, t1, v0
    lhu v0, $0(t1)
    lui t1, $bf90
    addu v0, v0, t1
    andi t1, a0, 1
    beq t1, zero, :Register.end
    andi t1, a0, $80

    beq t1, zero, :Register.end
    addiu v0, v0, $400

    jr ra
    addiu v0, v0, :M.Back

    Register.none:
        addu v0, zero, zero

    Register.end:
        jr ra
        nop


//------------------------------------------------------------------------------
fnc SetParam(EE a0, EE a1)                              // entry, value
{
    jal :Register
    nop

    if (v0 != zero)
    {
        andi t0, a0, $3e                    // voice
        sll t0, t0, 3
        addu v0, v0, t0
        sh a1, $0(v0)
    }

    return 0
}


//------------------------------------------------------------------------------
fnc GetParam(EE a0)
{
    jal :Register
    nop

    if (v0 != zero)
    {
        andi t0, a0, $3e
        sll t0, t0, 3
        addu v0, v0, t0
        lhu v0, $0(v0)
    }
}


//------------------------------------------------------------------------------
fnc SetSwitch(EE a0, EE a1)                             // entry, a bit for each voice
{
    jal :Register
    andi a0, a0, $ff7f                     // the second core has all of these $400 further

    if (v0 != zero)
    {
        sh a1, $0(v0)
        srl t0, a1, 16
        andi t0, t0, $ff
        sh t0, $2(v0)
    }

    return 0
}


//------------------------------------------------------------------------------
fnc GetSwitch(EE a0)
{
    jal :Register
    andi a0, a0, $ff7f

    if (v0 != zero)
    {
        lhu t0, $0(v0)
        lhu t1, $2(v0)
        sll t1, t1, 16
        or v0, t0, t1
    }
}


//------------------------------------------------------------------------------
// Addresses count bytes here and halfwords in the registers
//------------------------------------------------------------------------------
fnc SetAddr(EE a0, EE a1)
{
    call AddrRegister(a0)
    if (v0 != zero)
    {
        srl t2, a1, 17
        sh t2, $0(v0)
        if (t0 != $1d)                      // the end of the effects has the high half only
        {
            srl t2, a1, 1
            andi t2, t2, $fff8
            sh t2, $2(v0)
        }
    }

    return 0
}


//------------------------------------------------------------------------------
fnc GetAddr(EE a0)
{
    call AddrRegister(a0)
    if (v0 != zero)
    {
        lhu t2, $0(v0)
        sll t2, t2, 17
        if (t0 == $1d)
        {
            lui t3, 1
            ori t3, t3, $ffff
        }
        else
        {
            lhu t3, $2(v0)
            sll t3, t3, 1
        }

        or v0, t2, t3
    }
}


//------------------------------------------------------------------------------
// Register, and the place of the voice for the addresses of voices
//------------------------------------------------------------------------------
fnc AddrRegister(EE a0)
{
    jal :Register
    andi a0, a0, $ff7f

    if (v0 != zero)
    {
        andi t1, a0, $3e
        sll t2, t1, 1
        addu t1, t1, t2                     // 12 bytes a voice
        sll t1, t1, 1
        addu v0, v0, t1
    }
}


//------------------------------------------------------------------------------
// SetCoreAttr(entry, value): 2 effects, 4 interrupt, 6 sound, 8 noise clock, 10
// digital output. Any other sets the external input.
//------------------------------------------------------------------------------
fnc SetCoreAttr(EE a0, EE a1)
{
    andi a1, a1, $ffff
    andi t0, a0, $fffe
    if (t0 == 10)
    {
        call SetSpdif(a1)
        return v0
    }

    andi t0, a0, $e                         // above them, only the digital output counts
    if (t0 == 8)
    {
        andi t1, a1, $3f
        sll a2, t1, 8
        call ChangeAttr(a0, $3f00, a2)
        return 0
    }

    call AttrBit(a0)
    andi t1, a1, 1
    addu a2, zero, zero
    if (t1 != zero)
    {
        a2 = v0
    }

    call ChangeAttr(a0, v0, a2)
    return 0
}


//------------------------------------------------------------------------------
// The bit of an entry. Changes t0 and v0.
//------------------------------------------------------------------------------
fnc AttrBit(EE a0)
{
    andi t0, a0, $e
    addiu v0, zero, 1
    if (t0 == 2)
    {
        addiu v0, zero, :Attr.Effects
    }

    if (t0 == 4)
    {
        addiu v0, zero, :Attr.Irq
    }

    if (t0 == 6)
    {
        addiu v0, zero, :Attr.Sound
    }
}


//------------------------------------------------------------------------------
fnc GetCoreAttr(EE a0)
{
    andi t0, a0, $fffe
    if (t0 == 10)
    {
        setreg v0, :SpdifMode
        lw v0, $0(v0)
        return v0
    }

    jal :Core
    nop

    lhu t2, :R.Attr(v0)
    andi t0, a0, $e
    if (t0 == 8)
    {
        srl t2, t2, 8
        andi v0, t2, $3f
        return v0
    }

    call AttrBit(a0)
    if (v0 == 1)
    {
        return 0                            // the external input is not told
    }

    and t2, t2, v0
    sltu v0, zero, t2
}


//------------------------------------------------------------------------------
// Digital output: 0 as sound, 1 as data, 2 off
//------------------------------------------------------------------------------
fnc SetSpdif(EE a0)
{
    sltiu t0, a0, 3
    if (t0 == zero)
    {
        return :Error.Value
    }

    addiu t1, zero, $900
    ori t0, zero, $c032
    if (a0 == 1)
    {
        addiu t1, zero, $902
        ori t0, zero, $c112
    }

    if (a0 == 2)
    {
        ori t0, zero, $c012
    }

    lui t2, $bf90
    sh t0, :G.Out(t2)
    sh t1, :G.SpdifMode(t2)
    setreg t0, :SpdifMode
    sw a0, $0(t0)
    return 0
}


//==============================================================================
// Notes
//==============================================================================

//------------------------------------------------------------------------------
// Note2Pitch(note of the sample, its fine part, note, fine part): the pitch that
// plays a sample as this note; $1000 plays it as it is. A semitone has 128 fine
// parts.
//------------------------------------------------------------------------------
fnc Note2Pitch(EE a0, EE a1, EE a2, EE a3)
{
    andi a0, a0, $ffff
    andi a1, a1, $ffff
    andi a2, a2, $ffff
    sll a3, a3, 16
    sra a3, a3, 16
    subu t0, a2, a0
    sll t0, t0, 7
    addu t0, t0, a1
    addu t0, t0, a3                         // fine parts from the sample's note

    addiu t1, zero, 2                       // shifts to the right: 2 - octaves
    while (t0 < 0)
    {
        addiu t0, t0, 1536
        addiu t1, t1, 1
    }

    while (t0 >= 1536)
    {
        addiu t0, t0, -1536
        addiu t1, t1, -1
    }

    if (t1 < 0)
    {
        addu t1, zero, zero                 // two octaves up is all there is
    }

    srl t2, t0, 7
    sll t2, t2, 2
    setreg t3, :Semitones
    addu t3, t3, t2
    lw t2, $0(t3)
    andi t3, t0, $7f
    sll t3, t3, 1
    setreg t4, :Fine
    addu t4, t4, t3
    lhu t3, $0(t4)
    multu t2, t3
    mflo t2
    srl t2, t2, 16                          // $4000 to $7fff

    sltiu t3, t1, 31
    if (t3 == zero)
    {
        return 0
    }

    addiu t3, zero, 1
    sllv t3, t3, t1
    srl t3, t3, 1
    addu t2, t2, t3
    srlv t2, t2, t1
    andi v0, t2, $ffff
}


//------------------------------------------------------------------------------
// Pitch2Note(note of the sample, its fine part, pitch): note in bits 8-15, fine part
// below, always even
//------------------------------------------------------------------------------
fnc Pitch2Note(EE a0, EE a1, EE a2)
{
    andi a0, a0, $ffff
    andi a1, a1, $ffff
    andi a2, a2, $ffff
    if (a2 == zero)
    {
        addiu a2, zero, 1
    }

    if (a2 > $4000)
    {
        addiu a2, zero, $4000
    }

    sll t0, a2, 1                           // $4000 is the first of the semitones, 2 octaves up
    addiu a0, a0, 24
    ori t2, zero, $8000
    while (t0 < t2)
    {
        sll t0, t0, 1
        addiu a0, a0, -12
    }

    setreg t1, :Semitones
    addiu t2, zero, 11

    Pitch2Note.semitone:
        sll t3, t2, 2
        addu t3, t3, t1
        lw t3, $0(t3)
        sltu t4, t0, t3
        bne t4, zero, :Pitch2Note.semitone
        addiu t2, t2, -1

    addu a0, a0, t2
    addiu a0, a0, 1
    sll t0, t0, 15
    divu t0, t3
    mflo t0

    setreg t1, :Fine
    addiu t2, zero, 127

    Pitch2Note.fine:
        sll t3, t2, 1
        addu t3, t3, t1
        lhu t3, $0(t3)
        sltu t4, t0, t3
        bne t4, zero, :Pitch2Note.fine
        addiu t2, t2, -1

    addiu t2, t2, 1
    addu t2, t2, a1
    addiu t2, t2, 1
    srl t3, t2, 7
    addu a0, a0, t3
    andi t2, t2, $7e
    andi a0, a0, $ff
    sll a0, a0, 8
    or v0, a0, t2
}


//==============================================================================
// Batches
//==============================================================================

//------------------------------------------------------------------------------
// ProcBatch(entries, results or 0, count): entries of 8 bytes: function, entry,
// value. Returns the count, or below 0 the place of an entry that is wrong.
//------------------------------------------------------------------------------
fnc ProcBatch(EE a0, EE a1, EE a2)
{
    addiu a3, zero, -1
    call Batch(a0, a1, a2, a3)
}


//------------------------------------------------------------------------------
// ProcBatchEx(entries, results or 0, count, voices): an entry for voice 31 stands
// for each of these voices, with a result for each
//------------------------------------------------------------------------------
fnc ProcBatchEx(EE a0, EE a1, EE a2, EE a3)
{
    lui t0, $ff
    ori t0, t0, $ffff
    and a3, a3, t0
    call Batch(a0, a1, a2, a3)
}


//------------------------------------------------------------------------------
// Voices -1: no entry stands for others
//------------------------------------------------------------------------------
fnc Batch(EE a0, EE a1, EE a2, EE a3) \s0,s1,s2,s3,s4,s5,s6
{
    s0 = a0
    s1 = a1
    s2 = a2
    s3 = a3
    s6 = a1                                 // the first result
    for (s4 = 0; s4 < s2; s4 += 1)
    {
        addu s5, zero, zero
        lhu t0, $0(s0)
        lhu t1, $2(s0)
        if (s3 != -1)
        {
            call Several(t0, t1)
            s5 = v0
        }

        if (s5 != zero)
        {
            addu a1, zero, zero
            if (s6 != zero)
            {
                a1 = s1
            }

            call ForVoices(s0, a1, s3)
            addu s1, s1, v0
        }
        else
        {
            lhu a1, $2(s0)
            subu a3, s1, s6
            call One(s0, a1, s6, a3)
            if (v1 != zero)
            {
                nor v0, s4, zero            // -(place + 1)
                return v0
            }

            if (s6 != zero)
            {
                sw v0, $0(s1)
            }

            addiu s1, s1, 4
        }

        addiu s0, s0, 8
    }

    subu v0, s1, s6
    srl v0, v0, 2
}


//------------------------------------------------------------------------------
// Whether an entry stands for several voices: voice 31, for addresses with bit 6
//------------------------------------------------------------------------------
fnc Several(EE a0, EE a1)                               // function, entry
{
    addu v0, zero, zero
    andi t0, a0, $ffef
    if (t0 == 1)                            // parameters
    {
        andi t1, a1, $3e
        xori t1, t1, $3e
        sltiu v0, t1, 1
    }

    if (t0 == 3)
    {
        andi t1, a1, $7e
        xori t1, t1, $7e
        sltiu v0, t1, 1
    }
}


//------------------------------------------------------------------------------
// ForVoices(entry, results or 0, voices). Returns the size of the results. Setting
// writes one result, 0, at the last place. Reading parameters has a place for all 24
// voices; one that was not asked for gets what came before it.
//------------------------------------------------------------------------------
fnc ForVoices(EE a0, EE a1, EE a2) \s0,s1,s2,s3,s4,s5,s6
{
    s0 = a0
    s1 = a1
    s2 = a2
    addu s3, zero, zero                     // size of the results
    addu s6, zero, zero                     // the last one
    lhu s5, $0(s0)
    for (s4 = 0; s4 < 24; s4 += 1)
    {
        andi t0, s2, 1
        if (t0 != zero)
        {
            lhu a1, $2(s0)
            addiu t0, zero, -$3f
            and a1, a1, t0
            sll t0, s4, 1
            or a1, a1, t0
            call One(s0, a1, 0, 0)
            s6 = v0
            beq zero, zero, :ForVoices.result
            nop
        }

        addiu t0, zero, $11
        bne s5, t0, :ForVoices.next
        nop

        ForVoices.result:
            if (s1 != zero)
            {
                if (s5 >= $11)
                {
                    addu t0, s1, s3
                    sw s6, $0(t0)
                }
            }

            addiu s3, s3, 4

        ForVoices.next:
            srl s2, s2, 1
    }

    if (s5 < $11)
    {
        if (s1 != zero)
        {
            if (s3 != zero)
            {
                addu t0, s1, s3
                sw zero, -4(t0)
            }
        }
    }

    return s3
}


//------------------------------------------------------------------------------
// One(place in the batch, entry, results, their size so far). Returns the result,
// and in v1 whether the function does not exist.
//------------------------------------------------------------------------------
fnc One(EE a0, EE a1, EE a2, EE a3)
{
    lhu t0, $0(a0)
    addu t1, a1, zero
    lw a1, $4(a0)
    addu a0, t1, zero
    addiu t0, t0, -1
    sltiu t1, t0, $14
    beq t1, zero, :One.wrong
    sll t0, t0, 2

    setreg t1, :One.table
    addu t1, t1, t0
    lw t1, $0(t1)
    jr t1
    nop

    One.param:
        jal :SetParam
        nop

        beq zero, zero, :One.end
        nop

    One.switch:
        jal :SetSwitch
        nop

        beq zero, zero, :One.end
        nop

    One.addr:
        jal :SetAddr
        nop

        beq zero, zero, :One.end
        nop

    One.core:
        jal :SetCoreAttr
        nop

        beq zero, zero, :One.end
        nop

    One.iop:                                // the entry is the value here, the value its address
        beq zero, zero, :One.zero
        sw a0, $0(a1)

    One.ee:
        setreg t0, :Word
        sw a0, $0(t0)
        addu a0, t0, zero
        jal :ToEe
        addiu a2, zero, 4

        beq zero, zero, :One.zero
        nop

    One.results:                            // so many bytes of the results so far
        beq a2, zero, :One.zero
        addu t0, a0, zero

        addu a0, a2, zero
        jal :ToEe
        addu a2, t0, zero

        beq zero, zero, :One.zero
        nop

    One.getParam:
        jal :GetParam
        nop

        beq zero, zero, :One.end
        nop

    One.getSwitch:
        jal :GetSwitch
        nop

        beq zero, zero, :One.end
        nop

    One.getAddr:
        jal :GetAddr
        nop

        beq zero, zero, :One.end
        nop

    One.getCore:
        jal :GetCoreAttr
        nop

        beq zero, zero, :One.end
        nop

    One.wrong:
        beq zero, zero, :One.return
        addiu v1, zero, 1

    One.zero:
        addu v0, zero, zero

    One.end:
        addu v1, zero, zero

    One.return:
        nop
}

One.table:                                  // functions 1 to $14
    hexcode :One.param
    hexcode :One.switch
    hexcode :One.addr
    hexcode :One.core
    hexcode :One.iop
    hexcode :One.ee
    hexcode :One.results
    hexcode :One.wrong
    hexcode :One.wrong
    hexcode :One.wrong
    hexcode :One.wrong
    hexcode :One.wrong
    hexcode :One.wrong
    hexcode :One.wrong
    hexcode :One.wrong
    hexcode :One.wrong
    hexcode :One.getParam
    hexcode :One.getSwitch
    hexcode :One.getAddr
    hexcode :One.getCore


//------------------------------------------------------------------------------
// ToEe(data, EE address, size): returns when it has arrived
//------------------------------------------------------------------------------
fnc ToEe(EE a0, EE a1, EE a2) \s0
{
    addiu sp, sp, -$20
    sw a0, $10(sp)
    sw a1, $14(sp)
    sw a2, $18(sp)
    sw zero, $1c(sp)

    ToEe.send:
        addiu a0, sp, $10
        jal :SifSetDma
        addiu a1, zero, 1

        beq v0, zero, :ToEe.send            // no room: again
        nop

    s0 = v0

    ToEe.wait:
        jal :SifDmaStat
        addu a0, s0, zero

        bgez v0, :ToEe.wait
        nop

    addiu sp, sp, $20
}


//==============================================================================
// Transfers
//==============================================================================

//------------------------------------------------------------------------------
// VoiceTrans(channel, mode, IOP address, sound address, size): between IOP memory and
// sound memory. Mode 0 writes, 1 reads, 8 writes without DMA. Returns the size in
// whole blocks of 64 bytes.
//------------------------------------------------------------------------------
fnc VoiceTrans(EE a0, EE a1, EE a2, EE a3) \s0,s1,s2,s3,s4,s5
{
    lw s4, $40(sp)
    andi s0, a0, 1
    s1 = a1
    s2 = a2
    s3 = a3
    if (s4 == zero)
    {
        return :Error.Value
    }

    andi t0, s1, 2
    if (t0 != zero)
    {
        return :Error.Value
    }

    addiu s4, s4, 63
    srl s4, s4, 6
    call Lock()
    s5 = v0
    call Claim(s0, :Kind.Voice)
    if (v0 != zero)
    {
        s4 = v0
        jal :CpuResume
        addu a0, s5, zero

        return s4
    }

    srl a1, s3, 1
    call SetTsa(s0, a1)
    andi t0, s1, 9
    if (t0 == 8)
    {
        jal :CpuResume
        addu a0, s5, zero

        call ByCpu(s0, s2, s4)
    }
    else
    {
        andi t0, s1, 1
        addiu a2, zero, :Attr.Write
        ori a3, zero, 1                     // from memory
        if (t0 != zero)
        {
            addiu a2, zero, :Attr.Read
            addu a3, zero, zero
        }

        s1 = a3
        call ChangeAttr(s0, :Attr.Dma, a2)
        call StartDma(s0, s2, s4, s1)
        jal :CpuResume
        addu a0, s5, zero
    }

    sll v0, s4, 6
}


//------------------------------------------------------------------------------
// Claim(channel, kind): takes a free channel. Returns 0 or an error. Interrupts are
// off.
//------------------------------------------------------------------------------
fnc Claim(EE a0, EE a1) \s0,s1
{
    s1 = a1
    jal :Core
    nop

    s0 = v1
    lw t0, :C.Kind(s0)
    if (t0 != zero)
    {
        return :Error.Busy
    }

    lw t0, :C.Unread(s0)
    if (t0 != zero)
    {
        if (s1 < :Kind.Block)
        {
            return :Error.Unread
        }
    }

    sw s1, :C.Kind(s0)
    sw zero, :C.Quiet(s0)
    jal :InInterrupt
    nop

    lw a0, :C.Event(s0)
    if (v0 != zero)
    {
        jal :iClearEvent
        addiu a1, zero, -2
    }
    else
    {
        jal :ClearEvent
        addiu a1, zero, -2
    }

    return 0
}


//------------------------------------------------------------------------------
fnc SetTsa(EE a0, EE a1)                                // core, address in halfwords
{
    jal :Core
    nop

    srl t0, a1, 16
    andi t0, t0, $f
    sh t0, :R.Tsa(v0)
    andi t0, a1, $fff8
    sh t0, $1aa(v0)
}


//------------------------------------------------------------------------------
// StartDma(channel, address, blocks of 64 bytes, 1 = from memory)
//------------------------------------------------------------------------------
fnc StartDma(EE a0, EE a1, EE a2, EE a3)
{
    jal :Channel
    nop

    sw a1, :Dma.Address(v0)
    sll t0, a2, 16
    ori t0, t0, $10                         // words a block
    sw t0, :Dma.Blocks(v0)
    lui t0, $0100
    ori t0, t0, $0200
    or t0, t0, a3
    sw t0, :Dma.Control(v0)
}


//------------------------------------------------------------------------------
// ByCpu(core, address, blocks of 64 bytes)
//------------------------------------------------------------------------------
fnc ByCpu(EE a0, EE a1, EE a2) \s0,s1,s2,s3
{
    s0 = a0
    s1 = a1
    s2 = a2
    jal :Core
    nop

    s3 = v0
    while (s2 > 0)
    {
        for (t0 = 0; t0 < 32; t0 += 1)
        {
            lhu t1, $0(s1)
            sh t1, :R.Data(s3)
            addiu s1, s1, 2
        }

        call ChangeAttr(s0, :Attr.Dma, :Attr.ByCpu)
        jal :Ready
        addu a0, s3, zero

        call ChangeAttr(s0, :Attr.Dma, 0)
        addiu s2, s2, -1
    }

    call Free(s0)
}


//------------------------------------------------------------------------------
// The channel is free: registers, state, and whoever waits
//------------------------------------------------------------------------------
fnc Free(EE a0) \s0
{
    s0 = a0
    call ChangeAttr(s0, :Attr.Dma, 0)
    jal :Core
    addu a0, s0, zero

    sh zero, :R.AutoDma(v0)
    sw zero, :C.Kind(v1)
    s0 = v1
    jal :InInterrupt
    nop

    lw a0, :C.Event(s0)
    if (v0 != zero)
    {
        jal :iSetEvent
        addiu a1, zero, 1
    }
    else
    {
        jal :SetEvent
        addiu a1, zero, 1
    }
}


//------------------------------------------------------------------------------
// VoiceTransStatus(channel, wait): 1 = no transfer runs, 0 = one does
//------------------------------------------------------------------------------
fnc VoiceTransStatus(EE a0, EE a1) \s0,s1
{
    s1 = a0
    jal :Core
    nop

    s0 = v1
    lw t0, :C.Kind(s0)
    addiu t0, t0, -1
    sltiu t0, t0, 2                         // Kind.Voice, Kind.Clear
    if (t0 != zero)
    {
        if (a1 == zero)
        {
            return 0
        }

        jal :InInterrupt
        nop

        if (v0 != zero)                     // the channel's own interrupt comes later
        {
            jal :Channel
            addu a0, s1, zero

            VoiceTransStatus.wait:
                lw t0, :Dma.Control(v0)
                lui t1, $0100
                and t0, t0, t1
                bne t0, zero, :VoiceTransStatus.wait
                nop

            return 1
        }

        lw a0, :C.Event(s0)
        addiu a1, zero, 1
        addu a2, zero, zero
        jal :WaitEvent
        addu a3, zero, zero
    }

    sw zero, :C.Unread(s0)
    return 1
}


//------------------------------------------------------------------------------
// BlockTrans(channel, mode, address, size, start): sound that plays without voices.
// Mode 0 writes, 1 reads, 2 stops, 3 writes from a place within; with $10 it goes on
// for ever through both halves. Returns the size, or that of a half.
//------------------------------------------------------------------------------
fnc BlockTrans(EE a0, EE a1, EE a2, EE a3) \s0,s1,s2,s3,s4,s5,s6
{
    lw s4, $40(sp)
    andi s0, a0, 1
    s1 = a1
    s2 = a2
    s3 = a3
    andi t0, s1, 3
    if (t0 == 2)
    {
        call StopTrans(s0)
        return v0
    }

    if (s3 == zero)
    {
        return :Error.Value
    }

    if (t0 != 3)
    {
        s4 = s2                             // from the beginning
    }

    subu t0, s4, s2
    sltu t0, t0, s3
    if (t0 == zero)
    {
        return :Error.Value
    }

    addiu s5, zero, :Kind.Block
    addu s6, zero, zero                     // half
    andi t0, s1, $10
    if (t0 != zero)
    {
        addiu s5, zero, :Kind.Loop
        srl s3, s3, 1
        subu t0, s4, s2
        sltu t0, t0, s3
        if (t0 == zero)
        {
            addiu s6, zero, 1
        }
    }

    call Lock()
    sw v0, $34(sp)                          // where a1 has its room
    call Claim(s0, s5)
    if (v0 != zero)
    {
        s3 = v0
        beq zero, zero, :BlockTrans.end
        nop
    }

    jal :Core
    addu a0, s0, zero

    sw s6, :C.Half(v1)
    sw s2, :C.From(v1)
    sw s3, :C.Bytes(v1)

    andi t0, s1, 3
    addiu s1, zero, 1                       // from memory
    if (t0 == 1)
    {
        addu s1, zero, zero
    }

    addu a1, zero, zero
    if (s1 == zero)
    {
        addiu a1, zero, $400                // what the first core plays
    }

    call SetTsa(s0, a1)
    addiu t0, zero, 4
    if (s1 != zero)
    {
        addiu t0, s0, 1
    }

    jal :Core
    addu a0, s0, zero

    sh t0, :R.AutoDma(v0)

    addu t0, s2, s3                         // up to the end of this half
    if (s6 != zero)
    {
        addu t0, t0, s3
    }

    subu a2, t0, s4
    addiu a2, a2, 63
    srl a2, a2, 6
    call StartDma(s0, s4, a2, s1)

    BlockTrans.end:
        jal :CpuResume
        lw a0, $34(sp)

        addu v0, s3, zero
}


//------------------------------------------------------------------------------
// BlockTransStatus(channel): the address the transfer has reached, and in bit 24 the
// half; 0 as address when none runs
//------------------------------------------------------------------------------
fnc BlockTransStatus(EE a0)
{
    jal :Core
    nop

    lw t0, :C.Half(v1)
    lw t1, :C.Kind(v1)
    sll t0, t0, 24
    if (t1 >= :Kind.Block)
    {
        jal :Channel
        nop

        lw t1, :Dma.Address(v0)
        or t0, t0, t1
    }

    return t0
}


//------------------------------------------------------------------------------
// StopTrans(channel): returns the address the transfer had reached, with its half
//------------------------------------------------------------------------------
fnc StopTrans(EE a0) \s0,s1,s2,s3
{
    s0 = a0
    call Lock()
    s3 = v0
    jal :Core
    addu a0, s0, zero

    s1 = v0
    addu s2, zero, zero
    sw zero, :C.Unread(v1)
    lw t0, :C.Kind(v1)
    if (t0 != zero)
    {
        lw t2, :C.Half(v1)
        jal :Channel
        addu a0, s0, zero

        lw t3, :Dma.Control(v0)
        lui t1, $0100
        nor t1, t1, zero
        and t3, t3, t1
        sw t3, :Dma.Control(v0)
        lw s2, :Dma.Address(v0)
        if (t0 >= :Kind.Block)
        {
            sll t2, t2, 24
            or s2, s2, t2
        }
        else
        {
            jal :Ready
            addu a0, s1, zero
        }

        jal :Core
        addu a0, s0, zero

        sw zero, :C.Kind(v1)                // an interrupt on its way finds nothing
        jal :CpuResume
        addu a0, s3, zero

        call Free(s0)
        return s2
    }

    jal :CpuResume
    addu a0, s3, zero

    return 0
}


//------------------------------------------------------------------------------
// Interrupts $24 and $28: a transfer is done. Returns 1 to leave the interrupt on.
//------------------------------------------------------------------------------
fnc OnTransfer(EE a0) \s0,s1,s2
{
    s0 = a0
    jal :Core
    nop

    s1 = v1
    s2 = v0
    lw t0, :C.Kind(s1)
    if (t0 == zero)
    {
        return 1                            // stopped
    }

    if (t0 == :Kind.Loop)
    {
        lw t1, :C.Half(s1)
        xori t1, t1, 1
        sw t1, :C.Half(s1)
        lw a1, :C.From(s1)
        lw a2, :C.Bytes(s1)
        if (t1 != zero)
        {
            addu a1, a1, a2
        }

        addiu a2, a2, 63
        srl a2, a2, 6
        jal :Channel
        nop

        lw t0, :Dma.Control(v0)
        andi a3, t0, 1
        call StartDma(s0, a1, a2, a3)
        call Tell(s0)
        return 1
    }

    if (t0 != :Kind.Block)
    {
        jal :Ready
        addu a0, s2, zero

        lw t0, :C.Kind(s1)
        if (t0 == :Kind.Clear)
        {
            call ClearPiece(s0)
            if (v0 != zero)
            {
                return 1
            }
        }

        lw t0, :C.Handler(s1)
        lw t1, :C.Quiet(s1)
        or t0, t0, t1
        if (t0 == zero)
        {
            addiu t0, zero, 1
            sw t0, :C.Unread(s1)
        }
    }

    call Free(s0)
    lw t0, :C.Quiet(s1)
    if (t0 == zero)
    {
        call Tell(s0)
    }

    return 1
}


//------------------------------------------------------------------------------
// Calls the handler of a channel, or else the older callback
//------------------------------------------------------------------------------
fnc Tell(EE a0)
{
    andi a0, a0, 1
    jal :Core
    nop

    lw t0, :C.Handler(v1)
    if (t0 != zero)
    {
        jalr t0
        lw a1, :C.Argument(v1)

        return 0
    }

    lw t0, :C.Callback(v1)
    if (t0 != zero)
    {
        jalr t0
        addu a0, zero, zero
    }
}


//------------------------------------------------------------------------------
// Interrupt 9: sound memory was used at an address of the program. Each core tells it
// once, then its interrupt is off.
//------------------------------------------------------------------------------
fnc OnSound(void) \s0
{
    OnSound.next:
        lui t0, $bf90
        lhu s0, :G.IrqInfo(t0)
        srl s0, s0, 2
        andi s0, s0, 3
        beq s0, zero, :OnSound.end
        andi t1, s0, 1

        if (t1 != zero)
        {
            call ChangeAttr(0, :Attr.Irq, 0)
        }

        andi t1, s0, 2
        if (t1 != zero)
        {
            call ChangeAttr(1, :Attr.Irq, 0)
        }

        setreg t1, :Sound.Handler
        lw t0, $0(t1)
        if (t0 != zero)
        {
            addu a0, s0, zero
            jalr t0
            lw a1, $4(t1)
        }
        else
        {
            lw t0, $8(t1)
            if (t0 != zero)
            {
                jalr t0
                addu a0, zero, zero
            }
        }

        beq zero, zero, :OnSound.next
        nop

    OnSound.end:
        addiu v0, zero, 1
}


//==============================================================================
// Handlers: each call returns the function that was there
//==============================================================================

fnc SetTransHandler(EE a0, EE a1, EE a2)                // channel, function, argument
{
    sltiu t0, a0, 2
    if (t0 == zero)
    {
        return 0
    }

    jal :Core
    nop

    lw v0, :C.Handler(v1)
    sw a2, :C.Argument(v1)
    sw a1, :C.Handler(v1)
}


//------------------------------------------------------------------------------
fnc GetTransArgument(EE a0)
{
    sltiu t0, a0, 2
    if (t0 == zero)
    {
        return 0
    }

    jal :Core
    nop

    lw v0, :C.Argument(v1)
}


//------------------------------------------------------------------------------
fnc SetTransCallback(EE a0, EE a1)                      // channel, function
{
    jal :Core
    nop

    lw v0, :C.Callback(v1)
    sw a1, :C.Callback(v1)
}


//------------------------------------------------------------------------------
fnc SetSoundHandler(EE a0, EE a1)                       // function, argument
{
    setreg t0, :Sound.Handler
    lw v0, $0(t0)
    sw a1, $4(t0)
    sw a0, $0(t0)
}


//------------------------------------------------------------------------------
fnc GetSoundArgument(void)
{
    setreg t0, :Sound.Handler
    lw v0, $4(t0)
}


//------------------------------------------------------------------------------
fnc SetIrqCallback(EE a0)
{
    setreg t0, :Sound.Handler
    lw v0, $8(t0)
    sw a0, $8(t0)
}


//==============================================================================
// Effects
//==============================================================================

//------------------------------------------------------------------------------
// SetEffectAttr(core, effect): the effect is core, mode, depths left and right (16
// bits each), delay, feedback. Mode $100 more clears its work area.
//------------------------------------------------------------------------------
fnc SetEffectAttr(EE a0, EE a1)
{
    call Effect(a0, a1, 1)
}


//------------------------------------------------------------------------------
// SetEffectMode(core, effect): the mode alone, no depth. Does
// not wait for the work area.
//------------------------------------------------------------------------------
fnc SetEffectMode(EE a0, EE a1)
{
    call Effect(a0, a1, 0)
}


//------------------------------------------------------------------------------
// Effect(core, effect, with its parameters). The effect is off while it changes.
//------------------------------------------------------------------------------
fnc Effect(EE a0, EE a1, EE a2) \s0,s1,s2,s3,s4
{
    andi s0, a0, 1
    s1 = a1
    s2 = a2
    lw a0, $4(s1)
    call Preset(a0)
    if (v0 == zero)
    {
        return :Error.Value
    }

    s3 = v0
    jal :Core
    addu a0, s0, zero

    lhu s4, :R.Attr(v0)
    andi s4, s4, :Attr.Effects
    if (s4 != zero)
    {
        call ChangeAttr(s0, :Attr.Effects, 0)
    }

    jal :Core
    addu a0, s0, zero

    lw t0, $4(s1)
    andi t0, t0, $ff
    sw t0, :C.Mode(v1)
    sw zero, :C.Delay(v1)
    sw zero, :C.Feedback(v1)
    call WriteEffect(s0, s3)
    if (s2 != zero)
    {
        call Parameters(s0, s1)
    }
    else
    {
        call Depths(s0, 0)
    }

    addu s3, zero, zero
    lw t0, $4(s1)
    andi t1, t0, $100
    if (t1 != zero)
    {
        call Clear(s0, 0, t0, s2)
        s3 = v0
    }

    call ChangeAttr(s0, 0, s4)
    return s3
}


//------------------------------------------------------------------------------
// SetEffectParams(core, effect): depths, delay and feedback of the effect that is set
//------------------------------------------------------------------------------
fnc SetEffectParams(EE a0, EE a1) \s0,s1
{
    andi s0, a0, 1
    s1 = a1
    lw a0, $4(s1)
    call Preset(a0)
    if (v0 == zero)
    {
        return :Error.Value
    }

    jal :Core
    addu a0, s0, zero

    lw t0, :C.Mode(v1)
    lw t1, $4(s1)
    andi t1, t1, $ff
    if (t0 != t1)
    {
        return :Error.Value
    }

    call Parameters(s0, s1)
    return 0
}


//------------------------------------------------------------------------------
fnc GetEffectAttr(EE a0, EE a1)
{
    andi a0, a0, 1
    jal :Core
    nop

    sw a0, $0(a1)
    lw t0, :C.Mode(v1)
    lw t1, :C.Delay(v1)
    lw t2, :C.Feedback(v1)
    sw t0, $4(a1)
    sw t1, $c(a1)
    sw t2, $10(a1)
    lui t0, $bf90
    if (a0 != zero)
    {
        addiu t0, t0, :M.Second
    }

    lhu t1, :M.Evol(t0)
    lhu t2, $766(t0)
    sh t1, $8(a1)
    sh t2, $a(a1)
    return 0
}


//------------------------------------------------------------------------------
// The preset of a mode, or 0
//------------------------------------------------------------------------------
fnc Preset(EE a0)
{
    andi t0, a0, $ff
    sltiu t1, t0, 10
    if (t1 == zero)
    {
        return 0
    }

    sll t1, t0, 6                           // 68 bytes each
    sll t0, t0, 2
    addu t1, t1, t0
    setreg v0, :Presets
    addu v0, v0, t1
}


//------------------------------------------------------------------------------
// Depths, and for the two echoes delay and feedback
//------------------------------------------------------------------------------
fnc Parameters(EE a0, EE a1) \s0,s1,s2
{
    s0 = a0
    s1 = a1
    lw a1, $8(s1)
    call Depths(s0, a1)
    jal :Core
    addu a0, s0, zero

    lw t0, :C.Mode(v1)
    addiu t0, t0, -7
    sltiu t0, t0, 2
    if (t0 != zero)
    {
        lw a1, $c(s1)
        lw a2, $10(s1)
        sw a1, :C.Delay(v1)
        sw a2, :C.Feedback(v1)
        call Echo(s0, a1, a2)
    }
}


//------------------------------------------------------------------------------
fnc Depths(EE a0, EE a1)                                // core, right << 16 | left
{
    lui t0, $bf90
    if (a0 != zero)
    {
        addiu t0, t0, :M.Second
    }

    sh a1, :M.Evol(t0)
    srl t1, a1, 16
    sh t1, $766(t0)
}


//------------------------------------------------------------------------------
// WriteEffect(core, preset): two sizes, ten volumes and twenty addresses. The work
// area ends where the program said and starts by its size.
//------------------------------------------------------------------------------
fnc WriteEffect(EE a0, EE a1) \s0,s1
{
    s0 = a0
    s1 = a1
    jal :Core
    nop

    addiu t4, v0, :R.EffectSizes
    addiu t5, s1, 4
    addu t6, zero, zero

    WriteEffect.address:                    // counted in 8 bytes, here in halfwords
        lhu t0, $0(t5)
        sll t0, t0, 2
        srl t1, t0, 16
        sh t1, $0(t4)
        sh t0, $2(t4)
        addiu t4, t4, 4
        addiu t5, t5, 2
        addiu t6, t6, 1
        if (t6 == 2)
        {
            addiu t5, t5, $10               // the volumes
        }

        sltiu t0, t6, 22
        bne t0, zero, :WriteEffect.address
        nop

    lui t4, $bf90
    if (s0 != zero)
    {
        addiu t4, t4, :M.Second
    }

    addiu t5, s1, 8
    for (t6 = 0; t6 < 10; t6 += 1)
    {
        if (t6 == 8)
        {
            addiu t5, s1, 64                // the last two follow the addresses
        }

        lhu t0, $0(t5)
        sh t0, :M.EffectVolumes(t4)
        addiu t4, t4, 2
        addiu t5, t5, 2
    }

    call WorkEnd(s0)
    lw t0, $0(s1)
    srl t0, t0, 1
    subu t0, v0, t0
    srl t1, t0, 16
    sh t1, :R.Esa(t7)
    sh t0, $2e2(t7)
}


//------------------------------------------------------------------------------
// The halfword after the work area of a core; leaves its registers in t7
//------------------------------------------------------------------------------
fnc WorkEnd(EE a0)
{
    jal :Core
    nop

    addu t7, v0, zero
    lhu v0, :R.Eea(t7)
    andi v0, v0, $f
    addiu v0, v0, 1
    sll v0, v0, 16
}


//------------------------------------------------------------------------------
// Echo(core, delay, feedback), both 0 to 127: the preset has the longest
// delay, $4000 halfwords. Its addresses are the delay, once or twice, and a few
// halfwords; a shorter delay moves them. The feedback is a part of the full volume.
//------------------------------------------------------------------------------
fnc Echo(EE a0, EE a1, EE a2) \s0,s1
{
    s1 = a2
    s0 = a0
    call Limit(a1)
    addiu s0, v0, 1
    sll s0, s0, 7                           // the delay in halfwords
    call Limit(s1)
    sll t0, v0, 8
    sll t1, v0, 1
    addu s1, t0, t1                         // $7ffe for 127

    lui t0, $bf90
    andi t1, a0, 1
    if (t1 != zero)
    {
        addiu t0, t0, :M.Second
    }

    sh s1, :M.Wall(t0)

    jal :Core
    nop

    sll t0, s0, 1
    addiu t0, t0, -4
    sh zero, :R.SameL(v0)
    sh t0, $2ee(v0)
    addiu t0, s0, -4
    sh zero, :R.SameR(v0)
    sh t0, $2f2(v0)
    addiu t0, s0, $14
    sh zero, :R.Comb1L(v0)
    sh t0, $2f6(v0)
    sh zero, :R.SameSourceL(v0)
    sh t0, $306(v0)
    addiu t0, s0, $10
    sh zero, :R.Apf1L(v0)
    sh t0, $32e(v0)
    addiu t0, s0, 8
    sh zero, :R.Apf1R(v0)
    sh t0, $332(v0)
}


//------------------------------------------------------------------------------
fnc Limit(EE a1)                                        // to 0 up to 127
{
    addu v0, a1, zero
    if (v0 < 0)
    {
        addu v0, zero, zero
    }

    if (v0 > 127)
    {
        addiu v0, zero, 127
    }
}


//------------------------------------------------------------------------------
// ClearEffectWorkArea(core, channel, mode): writes zeros into the work area of the
// core, as large as the mode has it. Returns when it is done.
//------------------------------------------------------------------------------
fnc ClearEffectWorkArea(EE a0, EE a1, EE a2)
{
    call Clear(a0, a1, a2, 1)
}


//------------------------------------------------------------------------------
// CleanEffectWorkArea(core, channel, mode): the same without waiting; the channel's
// handler learns the end
//------------------------------------------------------------------------------
fnc CleanEffectWorkArea(EE a0, EE a1, EE a2)
{
    call Clear(a0, a1, a2, 0)
}


//------------------------------------------------------------------------------
// Clear(core, channel, mode, wait)
//------------------------------------------------------------------------------
fnc Clear(EE a0, EE a1, EE a2, EE a3) \s0,s1,s2,s3,s4
{
    s0 = a0
    andi s1, a1, 1
    s2 = a3
    andi t9, a2, $ff
    call Preset(a2)
    if (v0 == zero)
    {
        return :Error.Value
    }

    if (t9 == zero)
    {
        return 0                            // no effect, no work area
    }

    s3 = v0
    if (s2 != zero)
    {
        jal :InInterrupt
        nop

        if (v0 != zero)
        {
            return :Error.Handler
        }
    }

    call Lock()
    s4 = v0
    call Claim(s1, :Kind.Clear)
    if (v0 != zero)
    {
        s3 = v0
        jal :CpuResume
        addu a0, s4, zero

        return s3
    }

    call WorkEnd(s0)
    addu t9, v0, zero
    jal :Core
    addu a0, s1, zero

    lw t0, $0(s3)
    srl t0, t0, 1
    subu t0, t9, t0
    sw t0, :C.ClearAt(v1)
    addiu t0, t9, :Piece.Back
    sw t0, :C.ClearLast(v1)
    sw s2, :C.Quiet(v1)
    call ChangeAttr(s1, :Attr.Dma, :Attr.Write)
    call ClearPiece(s1)
    jal :CpuResume
    addu a0, s4, zero

    if (s2 != zero)
    {
        call VoiceTransStatus(s1, 1)
    }

    return 0
}


//------------------------------------------------------------------------------
// ClearPiece(channel): starts the next piece. Returns 0 if there is none. The last
// one ends where the area ends and may begin within the one before.
//------------------------------------------------------------------------------
fnc ClearPiece(EE a0) \s0
{
    s0 = a0
    jal :Core
    nop

    lw a1, :C.ClearAt(v1)
    lw t0, :C.ClearLast(v1)
    addiu t1, t0, :Piece
    if (a1 >= t1)
    {
        return 0
    }

    if (a1 > t0)
    {
        a1 = t0
    }

    addiu t0, a1, :Piece
    sw t0, :C.ClearAt(v1)
    call SetTsa(s0, a1)
    setreg a1, :Zeros
    call StartDma(s0, a1, 16, 1)
    return 1
}


//==============================================================================
// Tables
//==============================================================================

//------------------------------------------------------------------------------
// Registers by number, two a line
//------------------------------------------------------------------------------
Registers:
    hexcode $00020000                       // VOLL VOLR
    hexcode $00060004                       // PITCH ADSR1
    hexcode $000a0008                       // ADSR2 ENVX
    hexcode $000e000c                       // VOLXL VOLXR
    hexcode $07600198                       // MMIX MVOLL
    hexcode $07640762                       // MVOLR EVOLL
    hexcode $07680766                       // EVOLR AVOLL
    hexcode $076c076a                       // AVOLR BVOLL
    hexcode $0770076e                       // BVOLR MVOLXL
    hexcode $01800772                       // MVOLXR PMON
    hexcode $01a00184                       // NON KON
    hexcode $034001a4                       // KOFF ENDX
    hexcode $018c0188                       // VMIXL VMIXEL
    hexcode $01940190                       // VMIXR VMIXER
    hexcode $033c02e0                       // ESA EEA
    hexcode $019c01a8                       // TSA IRQA
    hexcode $01c401c0                       // SSA LSAX
    hexcode $000001c8                       // NAX


//------------------------------------------------------------------------------
// $8000 * 2^(n/12), rounded down
//------------------------------------------------------------------------------
Semitones:
    hexcode $00008000
    hexcode $0000879c
    hexcode $00008fac
    hexcode $00009837
    hexcode $0000a145
    hexcode $0000aadc
    hexcode $0000b504
    hexcode $0000bfc8
    hexcode $0000cb2f
    hexcode $0000d744
    hexcode $0000e411
    hexcode $0000f1a1


//------------------------------------------------------------------------------
// $8000 * 2^(n/1536), rounded down: 128 fine parts of a semitone
//------------------------------------------------------------------------------
Fine:
    hexcode $800e8000
    hexcode $802c801d
    hexcode $804a803b
    hexcode $80678058
    hexcode $80858076
    hexcode $80a38094
    hexcode $80c080b1
    hexcode $80de80cf
    hexcode $80fc80ed
    hexcode $811a810b
    hexcode $81388129
    hexcode $81558146
    hexcode $81738164
    hexcode $81918182
    hexcode $81af81a0
    hexcode $81cd81be
    hexcode $81eb81dc
    hexcode $820981fa
    hexcode $82278218
    hexcode $82458236
    hexcode $82638254
    hexcode $82828272
    hexcode $82a08291
    hexcode $82be82af
    hexcode $82dc82cd
    hexcode $82fa82eb
    hexcode $8319830a
    hexcode $83378328
    hexcode $83558346
    hexcode $83748364
    hexcode $83928383
    hexcode $83b083a1
    hexcode $83cf83c0
    hexcode $83ed83de
    hexcode $840c83fd
    hexcode $842a841b
    hexcode $8449843a
    hexcode $84688458
    hexcode $84868477
    hexcode $84a58495
    hexcode $84c384b4
    hexcode $84e284d3
    hexcode $850184f1
    hexcode $85208510
    hexcode $853e852f
    hexcode $855d854e
    hexcode $857c856d
    hexcode $859b858b
    hexcode $85ba85aa
    hexcode $85d985c9
    hexcode $85f885e8
    hexcode $86178607
    hexcode $86368626
    hexcode $86558645
    hexcode $86748664
    hexcode $86938683
    hexcode $86b286a2
    hexcode $86d186c1
    hexcode $86f086e0
    hexcode $870f8700
    hexcode $872e871f
    hexcode $874e873e
    hexcode $876d875d
    hexcode $878c877d


//------------------------------------------------------------------------------
// Effects by mode: the size of the work area in bytes, then 32 halfwords. Two sizes,
// eight volumes, twenty addresses, two volumes. Sizes and addresses count 8 bytes.
//------------------------------------------------------------------------------
Presets:
    hexcode $00000010                       // off
    hexcode $00000000
    hexcode $00000000
    hexcode $00000000
    hexcode $00000000
    hexcode $00000000
    hexcode $00010001
    hexcode $00010001
    hexcode $00010001
    hexcode $00000000
    hexcode $00010001
    hexcode $00010001
    hexcode $00010001
    hexcode $00000000
    hexcode $00010001
    hexcode $00010001
    hexcode $00000000

    hexcode $000026c0                       // room
    hexcode $005b007d
    hexcode $54b86d80
    hexcode $0000bed0
    hexcode $ba800000
    hexcode $53005800
    hexcode $033304d6
    hexcode $022703f0
    hexcode $01ef0374
    hexcode $01b50334
    hexcode $00000000
    hexcode $00000000
    hexcode $00000000
    hexcode $00000000
    hexcode $013601b4
    hexcode $005c00b8
    hexcode $80008000

    hexcode $00001f40                       // small studio
    hexcode $00250033
    hexcode $4fa870f0
    hexcode $4410bce0
    hexcode $9c00c0f0
    hexcode $4ec05280
    hexcode $031b03e4
    hexcode $02af03a4
    hexcode $02660372
    hexcode $025d031c
    hexcode $018e025c
    hexcode $0135022f
    hexcode $00b701d2
    hexcode $00b5018f
    hexcode $008000b4
    hexcode $0026004c
    hexcode $80008000

    hexcode $00004840                       // medium studio
    hexcode $007f00b1
    hexcode $4fa870f0
    hexcode $4510bce0
    hexcode $b4c0bef0
    hexcode $4ec05280
    hexcode $076b0904
    hexcode $065f0824
    hexcode $061607a2
    hexcode $05ed076c
    hexcode $042e05ec
    hexcode $0305050f
    hexcode $02b70462
    hexcode $0265042f
    hexcode $01b20264
    hexcode $00800100
    hexcode $80008000

    hexcode $00006fe0                       // large studio
    hexcode $00a900e3
    hexcode $4fa86f60
    hexcode $4510bce0
    hexcode $a680bef0
    hexcode $52c05680
    hexcode $0b580dfb
    hexcode $0a3c0d09
    hexcode $09730bd9
    hexcode $08da0b59
    hexcode $05e908d9
    hexcode $04b007ec
    hexcode $03d206ef
    hexcode $031d05ea
    hexcode $0238031c
    hexcode $00aa0154
    hexcode $80008000

    hexcode $0000ade0                       // hall
    hexcode $013901a5
    hexcode $50006000
    hexcode $b8004c00
    hexcode $c000bc00
    hexcode $5c006000
    hexcode $11bb15ba
    hexcode $10bd14c2
    hexcode $0dc111bc
    hexcode $0dc311c0
    hexcode $09c10dc0
    hexcode $07c10bc4
    hexcode $06cd0a00
    hexcode $05c109c2
    hexcode $041a05c0
    hexcode $013a0274
    hexcode $80008000

    hexcode $0000f6c0                       // space echo
    hexcode $0231033d
    hexcode $50007e00
    hexcode $b000b400
    hexcode $b0004c00
    hexcode $54006000
    hexcode $1a311ed6
    hexcode $183b1d14
    hexcode $16b21bc2
    hexcode $15ef1a32
    hexcode $105515ee
    hexcode $0f2d1334
    hexcode $0c5d11f6
    hexcode $0ae11056
    hexcode $07a20ae0
    hexcode $02320464
    hexcode $80008000

    hexcode $00018040                       // echo
    hexcode $00010001
    hexcode $7fff7fff
    hexcode $00000000
    hexcode $81000000
    hexcode $00000000
    hexcode $0fff1fff
    hexcode $00051005
    hexcode $00000000
    hexcode $00051005
    hexcode $00000000
    hexcode $00000000
    hexcode $00000000
    hexcode $00000000
    hexcode $10021004
    hexcode $00020004
    hexcode $80008000

    hexcode $00018040                       // delay
    hexcode $00010001
    hexcode $7fff7fff
    hexcode $00000000
    hexcode $00000000
    hexcode $00000000
    hexcode $0fff1fff
    hexcode $00051005
    hexcode $00000000
    hexcode $00051005
    hexcode $00000000
    hexcode $00000000
    hexcode $00000000
    hexcode $00000000
    hexcode $10021004
    hexcode $00020004
    hexcode $80008000

    hexcode $00003c00                       // half echo (pipe)
    hexcode $00130017
    hexcode $4fa870f0
    hexcode $4510bce0
    hexcode $8500bef0
    hexcode $54c05f80
    hexcode $02af0371
    hexcode $01df02e5
    hexcode $01d702b0
    hexcode $026a0358
    hexcode $011e01d6
    hexcode $00b1012d
    hexcode $0059011f
    hexcode $00e301a0
    hexcode $00400058
    hexcode $00140028
    hexcode $80008000


//==============================================================================
// Data
//==============================================================================

Cores:                                      // two, see C.
    addradd 120

Sound.Handler:                              // function, argument, older callback
    hexcode 0
    hexcode 0
    hexcode 0

SpdifMode:
    hexcode 0

Word:                                       // on its way to the EE
    hexcode 0

memalign 16
Zeros:                                      // for work areas
    addradd 1024


//==============================================================================
// Imports: magic, link, version, name, then a stub for each function
//==============================================================================

    hexcode $41e00000
    hexcode 0
    hexcode $00000101
    hexcode $64616f6c                       // "loadcore"
    hexcode $65726f63

RegisterLibrary:
    hexcode $03e00008
    hexcode $24000006

QueryLibrary:
    hexcode $03e00008
    hexcode $2400000b
    hexcode 0
    hexcode 0

    hexcode $41e00000
    hexcode 0
    hexcode $00000102
    hexcode $72746e69                       // "intrman"
    hexcode $006e616d

RegisterIrq:
    hexcode $03e00008
    hexcode $24000004

ReleaseIrq:
    hexcode $03e00008
    hexcode $24000005

EnableIrq:
    hexcode $03e00008
    hexcode $24000006

DisableIrq:
    hexcode $03e00008
    hexcode $24000007

CpuSuspend:
    hexcode $03e00008
    hexcode $24000011

CpuResume:
    hexcode $03e00008
    hexcode $24000012

InInterrupt:
    hexcode $03e00008
    hexcode $24000017
    hexcode 0
    hexcode 0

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

    hexcode $41e00000
    hexcode 0
    hexcode $00000101
    hexcode $76656874                       // "thevent"
    hexcode $00746e65

CreateEvent:
    hexcode $03e00008
    hexcode $24000004

SetEvent:
    hexcode $03e00008
    hexcode $24000006

iSetEvent:
    hexcode $03e00008
    hexcode $24000007

ClearEvent:
    hexcode $03e00008
    hexcode $24000008

iClearEvent:
    hexcode $03e00008
    hexcode $24000009

WaitEvent:
    hexcode $03e00008
    hexcode $2400000a
    hexcode 0
    hexcode 0

    hexcode $41e00000
    hexcode 0
    hexcode $00000101
    hexcode $6d666973                       // "sifman"
    hexcode $00006e61

SifSetDma:
    hexcode $03e00008
    hexcode $24000007

SifDmaStat:
    hexcode $03e00008
    hexcode $24000008
    hexcode 0
    hexcode 0
