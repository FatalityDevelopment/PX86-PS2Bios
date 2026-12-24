/*******************************************************************************
 SoundChip - IOP module that plays the sounds of the menu on the SPU2

 Sound.cds embeds and starts it. Its service has two functions: Load gives each sample a
 voice, Play starts voices. It uses the second half of the chip, the one that the speakers
 are connected to.
 ******************************************************************************/

define Chip.Service         $50584253       // as Service.SoundChip in Layout.cds
define Chip.Voices          17
define Chip.Memory          $2800           // the samples, in units of 2 bytes

define Chip                 $bf900000
define Chip.KeyOn           $5a0            // offsets from Chip
define Chip.Voice           $400            // volume, volume, pitch, envelope: 16 bytes each
define Chip.First           $5c0            // address of the first sample: 12 bytes each
define Chip.Control         $59a

define Dma.Enable           $bf801570
define Dma.Chip             $bf801500       // channel 7: address, blocks, control


ModuleId:
    hexcode :ModuleId.name
    hexcode $00000101

string ModuleId.name "px86_sound_chip"


//==============================================================================
// Start
//==============================================================================

fnc Start(void) \s0
{
    jal :InitRpc
    addu a0, zero, zero

    setreg a0, :ThreadParam
    jal :CreateThread
    nop

    s0 = v0
    if (s0 < 0)
    {
        return 1
    }

    setreg a0, :Queue                       // here, so that the service is there at once
    jal :SetRpcQueue
    addu a1, s0, zero

    addiu sp, sp, -$20                      // server, number, function, buffer, cancel, buffer, queue
    sw zero, $10(sp)
    sw zero, $14(sp)
    setreg t0, :Queue
    sw t0, $18(sp)
    setreg a0, :Server
    setreg a1, :Chip.Service
    setreg a2, :Answer
    setreg a3, :Request
    jal :RegisterRpc
    nop

    addiu sp, sp, $20
    addu a0, s0, zero
    jal :StartThread
    addu a1, zero, zero

    return 0
}


//------------------------------------------------------------------------------
fnc Serve(void)
{
    setreg a0, :Queue
    jal :RpcLoop
    nop
}

ThreadParam:                                // attributes, option, entry, stack size, priority
    hexcode $02000000
    hexcode 0
    hexcode :Serve
    hexcode $800
    hexcode $30


//==============================================================================
// Service
//==============================================================================

//------------------------------------------------------------------------------
// 0 = Play: bits of the voices. 1 = Load: address of the samples in IOP memory, size.
//------------------------------------------------------------------------------
fnc Answer(EE a0, EE a1, EE a2) \s0
{
    s0 = a1
    if (a0 == zero)
    {
        lw t0, $0(s0)
        setreg t1, :Chip
        sh t0, :Chip.KeyOn(t1)
        srl t0, t0, 16
        sh t0, $5a2(t1)                     // voices 16 to 23
        return s0
    }

    lw a0, $0(s0)
    lw a1, $4(s0)
    call Load(a0, a1)
    return s0
}


//------------------------------------------------------------------------------
// The samples start with two tables of 24 words: for each voice where its sample will be in the
// memory of the chip, and how fast it plays ($1000 = 48 kHz)
//------------------------------------------------------------------------------
fnc Load(EE a0, EE a1)                                  // address, size: a multiple of 64
{
    setreg t0, :Words

    Load.word:
        lw t1, $0(t0)
        lw t2, $4(t0)
        beq t1, zero, :Load.words
        addiu t0, t0, 8

        beq zero, zero, :Load.word
        sw t2, $0(t1)

    Load.words:
        setreg t1, :Dma.Enable
        lw t2, $0(t1)
        ori t2, t2, 8
        sw t2, $0(t1)
        setreg t0, :Halves
        setreg t3, :Chip

    Load.half:
        lw t1, $0(t0)
        lw t2, $4(t0)
        beq t1, zero, :Load.halves
        addiu t0, t0, 8

        addu t1, t1, t3
        beq zero, zero, :Load.half
        sh t2, $0(t1)

    Load.halves:
        setreg t0, :Dma.Chip
        sw a0, $0(t0)
        srl t1, a1, 6                       // blocks of 16 words
        sll t1, t1, 16
        ori t1, t1, 16
        sw t1, $4(t0)
        setreg t1, $01000201
        sw t1, $8(t0)
        lui t2, $0100

    Load.wait:
        lw t1, $8(t0)
        and t1, t1, t2
        bne t1, zero, :Load.wait
        nop

    addiu t1, zero, -$4000                  // $c000: on, without transfer
    sh t1, :Chip.Control(t3)

    addiu t4, t3, :Chip.Voice
    addiu t5, t3, :Chip.First
    addiu t6, zero, :Chip.Voices

    Load.voice:
        addiu t1, zero, $3fff               // left, right
        sh t1, $0(t4)
        sh t1, $2(t4)
        lw t1, $60(a0)
        sh t1, $4(t4)
        addiu t1, zero, $000f               // full at once, and it stays so
        sh t1, $6(t4)
        addiu t1, zero, $1fc0
        sh t1, $8(t4)
        lw t1, $0(a0)
        addiu a0, a0, 4
        srl t2, t1, 16
        sh t2, $0(t5)
        sh t1, $2(t5)
        addiu t4, t4, 16
        addiu t6, t6, -1
        bne t6, zero, :Load.voice
        addiu t5, t5, 12
}


//==============================================================================
// Registers
//==============================================================================

Words:                                      // bus: addresses and speed of the chip
    hexcode $bf801404
    hexcode $bf900000
    hexcode $bf80140c
    hexcode $bf900800
    hexcode $bf801014
    hexcode $200b31e1
    hexcode $bf801414
    hexcode $200b31e1
    hexcode 0
    hexcode 0

Halves:                                     // offsets from Chip
    hexcode $7c0                            // digital output
    hexcode $c032
    hexcode $7c6
    hexcode $0900
    hexcode $7c8
    hexcode $0200
    hexcode $7ca
    hexcode $0008
    hexcode :Chip.Control                   // off and on again
    hexcode 0
    hexcode :Chip.Control
    hexcode $c000
    hexcode $5a4                            // all voices end
    hexcode $ffff
    hexcode $5a6
    hexcode $00ff
    hexcode $580                            // no voice changes the pitch of another
    hexcode 0
    hexcode $582
    hexcode 0
    hexcode $584                            // no voice makes noise
    hexcode 0
    hexcode $586
    hexcode 0
    hexcode $588                            // the voices, left and right
    hexcode $ffff
    hexcode $58a
    hexcode $00ff
    hexcode $590
    hexcode $ffff
    hexcode $592
    hexcode $00ff
    hexcode $598                            // only voices: no echo, no first half
    hexcode $0c00
    hexcode $788                            // volume, left and right
    hexcode $3fff
    hexcode $78a
    hexcode $3fff
    hexcode $5b0                            // the samples go to Chip.Memory
    hexcode 0
    hexcode $5a8
    hexcode 0
    hexcode $5aa
    hexcode :Chip.Memory
    hexcode :Chip.Control
    hexcode $c020
    hexcode 0
    hexcode 0


//==============================================================================
// Variables
//==============================================================================

Queue:
    addradd 24

Server:
    addradd 72

Request:
    addradd 64


//==============================================================================
// Imports: magic, link, version, name, then a stub for each function
//==============================================================================

    hexcode $41e00000
    hexcode 0
    hexcode $00000101
    hexcode $61626874                       // "thbase"
    hexcode $00006573

CreateThread:
    hexcode $03e00008
    hexcode $24000004

StartThread:
    hexcode $03e00008
    hexcode $24000006
    hexcode 0
    hexcode 0

    hexcode $41e00000
    hexcode 0
    hexcode $00000101
    hexcode $63666973                       // "sifcmd"
    hexcode $0000646d

InitRpc:
    hexcode $03e00008
    hexcode $2400000e

RegisterRpc:
    hexcode $03e00008
    hexcode $24000011

SetRpcQueue:
    hexcode $03e00008
    hexcode $24000013

RpcLoop:
    hexcode $03e00008
    hexcode $24000016
    hexcode 0
    hexcode 0
