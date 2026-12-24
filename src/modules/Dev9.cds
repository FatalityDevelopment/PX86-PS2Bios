/*******************************************************************************
 DEV9 - the expansion bay: interrupts, transfers and the ID of the network adaptor
 (library dev9)

 The drivers for the hard disk and the network use it.
 Without an adaptor in the bay it leaves.
 ******************************************************************************/

ModuleId:
    hexcode :ModuleId.name
    hexcode $00000208                       // drivers ask for a module 2.x; the library is 1.9

string ModuleId.name "dev9"


//------------------------------------------------------------------------------
define Bay              $bf80               // high half of the bay's own registers
define Bay.Card         $1462               // bit 0: nothing plugged in
define Bay.Revision     $146e               // $3x: an expansion bay

define Spd              $b000               // high half of the adaptor's registers
define Spd.DmaControl   $24
define Spd.Status       $28                 // interrupts: which are there, which are wanted
define Spd.Mask         $2a
define Spd.PinsOut      $2c                 // direction of the pins
define Spd.Pins         $2e

define Pin.Dark         $01                 // the light is on at 0
define Pin.Select       $80                 // the EEPROM with the network address
define Pin.Clock        $40
define Pin.In           $20
define Pin.Drive        $e1                 // select, clock, data to it, light

define Dma.Fast         $06                 // wide and fast; bit 0: network, not disk
define Channel          8

define Irq.Bay          13
define Irq.Dma          $29


//==============================================================================
// Start
//==============================================================================

fnc Start(void)
{
    setreg a0, :Library
    jal :QueryLibrary
    nop

    if (v0 != zero)
    {
        return 1                            // there is one already: leave
    }

    lui t0, :Bay
    lhu t1, :Bay.Revision(t0)
    lhu t2, :Bay.Card(t0)
    andi t1, t1, $f0
    if (t1 != $30)
    {
        return 1
    }

    andi t2, t2, 1
    if (t2 != zero)
    {
        return 1
    }

    lui t0, :Spd
    sh zero, :Spd.Mask(t0)

    setreg a0, :FreeParam
    jal :CreateSema
    nop

    setreg t0, :Free
    sw v0, $0(t0)
    setreg a0, :DoneParam
    jal :CreateSema
    nop

    setreg t0, :Done
    sw v0, $0(t0)

    addiu a0, zero, :Irq.Bay
    addiu a1, zero, 1
    setreg a2, :OnInterrupt
    jal :RegisterIrq
    addu a3, zero, zero

    addiu a0, zero, :Irq.Dma
    addiu a1, zero, 1
    setreg a2, :OnTransferred
    jal :RegisterIrq
    addu a3, zero, zero

    addiu a0, zero, :Channel
    jal :DmaPriority
    addiu a1, zero, 3

    jal :DmaEnable
    addiu a0, zero, :Channel

    jal :EnableIrq
    addiu a0, zero, :Irq.Dma

    jal :EnableIrq
    addiu a0, zero, :Irq.Bay

    setreg a0, :Library
    jal :RegisterLibrary
    nop

    return 0
}

FreeParam:                                  // attributes, option, first and highest value
    hexcode 0
    hexcode 0
    hexcode 1
    hexcode 1

DoneParam:
    hexcode 0
    hexcode 0
    hexcode 0
    hexcode 1


//------------------------------------------------------------------------------
// Library table; an entry is found by its place, counted from 0
//------------------------------------------------------------------------------
Library:
    hexcode $41c00000
    hexcode 0
    hexcode $00000109
    hexcode $39766564                       // "dev9"
    hexcode $00000000
    hexcode :Nothing                        // 0
    hexcode :Nothing                        // 1
    hexcode :Nothing                        // 2
    hexcode :Nothing                        // 3
    hexcode :SetHandler                     // 4
    hexcode :Transfer                       // 5
    hexcode :CardStop                       // 6
    hexcode :WantInterrupts                 // 7
    hexcode :StopInterrupts                 // 8
    hexcode :GetNetworkId                   // 9
    hexcode :SetLight                       // 10
    hexcode :SetStopHandler                 // 11
    hexcode :SetBeforeDma                   // 12
    hexcode :SetAfterDma                    // 13
    hexcode :Nothing                        // 14 pin 3 and a second light, which only
    hexcode :Nothing                        // 15 the DVR has
    hexcode 0


//------------------------------------------------------------------------------
Nothing:
    jr ra
    addu v0, zero, zero


//==============================================================================
// Interrupts of the adaptor
//==============================================================================

//------------------------------------------------------------------------------
// SetHandler(number, function): called in the interrupt, with 0 as its argument
//------------------------------------------------------------------------------
fnc SetHandler(EE a0, EE a1)
{
    sltiu t0, a0, 16
    if (t0 != zero)
    {
        sll t0, a0, 2
        setreg t1, :Handlers
        addu t0, t0, t1
        sw a1, $0(t0)
    }
}


//------------------------------------------------------------------------------
fnc WantInterrupts(EE a0) \s0                           // bits
{
    s0 = a0
    addiu sp, sp, -$18
    jal :CpuSuspend
    addiu a0, sp, $10

    lui t0, :Spd
    lhu t1, :Spd.Mask(t0)
    or t1, t1, s0
    sh t1, :Spd.Mask(t0)
    lw a0, $10(sp)
    jal :CpuResume
    addiu sp, sp, $18
}


//------------------------------------------------------------------------------
fnc StopInterrupts(EE a0) \s0                           // bits
{
    s0 = a0
    addiu sp, sp, -$18
    jal :CpuSuspend
    addiu a0, sp, $10

    lui t0, :Spd
    lhu t1, :Spd.Mask(t0)
    nor t2, s0, zero
    and t1, t1, t2
    sh t1, :Spd.Mask(t0)
    lw a0, $10(sp)
    jal :CpuResume
    addiu sp, sp, $18
}


//------------------------------------------------------------------------------
// One line for all of them. Writing the mask again at the end brings the interrupt back
// if anything is still there.
//------------------------------------------------------------------------------
fnc OnInterrupt(EE a0) \s0,s1
{
    lui t0, :Spd
    lhu s0, :Spd.Status(t0)
    lhu t1, :Spd.Mask(t0)
    and s0, s0, t1
    for (s1 = 0; s1 < 16; s1 += 1)
    {
        srlv t0, s0, s1
        andi t0, t0, 1
        if (t0 != zero)
        {
            sll t0, s1, 2
            setreg t1, :Handlers
            addu t0, t0, t1
            lw t9, $0(t0)
            if (t9 != zero)
            {
                jalr t9
                addu a0, zero, zero
            }
            else
            {
                addiu a0, zero, 1           // nobody takes it: it would come back forever
                sllv a0, a0, s1
                call StopInterrupts(a0)
            }
        }
    }

    lui t0, :Spd
    lhu t1, :Spd.Mask(t0)
    sh zero, :Spd.Mask(t0)
    sh t1, :Spd.Mask(t0)
    return 1
}


//==============================================================================
// Transfers
//==============================================================================

//------------------------------------------------------------------------------
// Transfer(device, address, words a block | blocks << 16, direction): waits for its end.
// Device 0 is the disk, 1 the network; direction 1 is from memory. The drivers start and
// stop their side in the functions that they set for before and after.
//------------------------------------------------------------------------------
fnc Transfer(EE a0, EE a1, EE a2, EE a3) \s0,s1,s2,s3
{
    sltiu t0, a0, 4
    if (t0 == zero)
    {
        return -1
    }

    s0 = a0
    s1 = a1
    s2 = a2
    s3 = a3
    setreg t0, :Free
    jal :WaitSema
    lw a0, $0(t0)

    andi t1, s0, 1
    ori t1, t1, :Dma.Fast
    lui t0, :Spd
    sh t1, :Spd.DmaControl(t0)
    setreg a0, :BeforeDma
    call CallFor(a0, s0, s2, s3)

    addiu sp, sp, -$18
    sw s3, $10(sp)
    addiu a0, zero, :Channel
    addu a1, s1, zero
    andi a2, s2, $ffff
    jal :DmaRequest
    srl a3, s2, 16

    addiu sp, sp, $18
    jal :DmaStart
    addiu a0, zero, :Channel

    setreg t0, :Done
    jal :WaitSema
    lw a0, $0(t0)

    setreg a0, :AfterDma
    call CallFor(a0, s0, s2, s3)
    setreg t0, :Free
    jal :SignalSema
    lw a0, $0(t0)

    return 0
}


//------------------------------------------------------------------------------
fnc CallFor(EE a0, EE a1, EE a2, EE a3)                 // table, device, blocks, direction
{
    sll t0, a1, 2
    addu t0, t0, a0
    lw t9, $0(t0)
    if (t9 != zero)
    {
        addu a0, a2, zero
        jalr t9
        addu a1, a3, zero
    }
}


//------------------------------------------------------------------------------
fnc OnTransferred(EE a0)
{
    setreg t0, :Done
    jal :iSignalSema
    lw a0, $0(t0)

    return 1
}


//------------------------------------------------------------------------------
fnc SetBeforeDma(EE a0, EE a1)                          // device, function
{
    setreg t1, :BeforeDma
    call SetFor(a0, a1)
}


//------------------------------------------------------------------------------
fnc SetAfterDma(EE a0, EE a1)
{
    setreg t1, :AfterDma
    call SetFor(a0, a1)
}


//------------------------------------------------------------------------------
fnc SetFor(EE a0, EE a1)                                // device, function; t1 = table
{
    sltiu t0, a0, 4
    if (t0 != zero)
    {
        sll t0, a0, 2
        addu t0, t0, t1
        sw a1, $0(t0)
    }
}


//==============================================================================
// Switching off
//==============================================================================

//------------------------------------------------------------------------------
fnc SetStopHandler(EE a0, EE a1)                        // place, function
{
    sltiu t0, a0, 16
    if (t0 == zero)
    {
        return -1
    }

    sll t0, a0, 2
    setreg t1, :StopHandlers
    addu t0, t0, t1
    sw a1, $0(t0)
    return 0
}


//------------------------------------------------------------------------------
// Lets each driver finish; what it wants no more it switches off itself
//------------------------------------------------------------------------------
fnc CardStop(void) \s0,s1
{
    setreg s0, :StopHandlers
    for (s1 = 0; s1 < 16; s1 += 1)
    {
        lw t9, $0(s0)
        if (t9 != zero)
        {
            jalr t9
            nop
        }

        addiu s0, s0, 4
    }

    return 0
}


//==============================================================================
// Pins: the light and the EEPROM
//==============================================================================

fnc SetLight(EE a0)                                     // 0 = off
{
    lui t0, :Spd
    addiu t1, zero, :Pin.Drive
    sh t1, :Spd.PinsOut(t0)
    sltiu t1, a0, 1
    sh t1, :Spd.Pins(t0)
    return 0
}


//------------------------------------------------------------------------------
// GetNetworkId(buffer): the first four halfwords of the EEPROM. They are the network
// address and the sum of its three halfwords. -1 if the sum is wrong.
//------------------------------------------------------------------------------
fnc GetNetworkId(EE a0) \s0,s1,s2
{
    s0 = a0
    lui s1, :Spd
    sh zero, :Spd.Pins(s1)                  // not selected
    addiu t0, zero, :Pin.Drive
    sh t0, :Spd.PinsOut(s1)

    addiu s2, zero, $180                    // start bit, read, address 0: nine bits
    for (t8 = 0; t8 < 9; t8 += 1)
    {
        srl t0, s2, 3                       // the highest first, on the pin for data
        andi t0, t0, :Pin.In
        call Clock(t0)
        sll s2, s2, 1
    }

    lhu t0, :Spd.Pins(s1)                   // a 0 comes before the data
    addu s2, zero, zero
    for (t8 = 0; t8 < 4; t8 += 1)
    {
        addu t6, zero, zero
        for (t7 = 0; t7 < 16; t7 += 1)
        {
            call Clock(0)
            lhu t0, :Spd.Pins(s1)
            srl t0, t0, 4
            andi t0, t0, 1
            sll t6, t6, 1
            or t6, t6, t0
        }

        sh t6, $0(s0)
        addiu s0, s0, 2
        if (t8 < 3)
        {
            addu s2, s2, t6
        }
    }

    sh zero, :Spd.Pins(s1)
    andi s2, s2, $ffff
    if (s2 != t6)
    {
        return -1
    }

    return 0
}


//------------------------------------------------------------------------------
fnc Clock(EE a0)                                        // data bit; changes t0 and t1
{
    lui t1, :Spd
    ori t0, a0, :Pin.Select
    sh t0, :Spd.Pins(t1)
    ori t0, t0, :Pin.Clock
    sh t0, :Spd.Pins(t1)
}


//==============================================================================
// Data
//==============================================================================

memalign 4

Free:                                       // semaphores
    hexcode 0

Done:
    hexcode 0

Handlers:
    addradd $40

StopHandlers:
    addradd $40

BeforeDma:
    addradd $10

AfterDma:
    addradd $10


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

EnableIrq:
    hexcode $03e00008
    hexcode $24000006

CpuSuspend:
    hexcode $03e00008
    hexcode $24000011

CpuResume:
    hexcode $03e00008
    hexcode $24000012
    hexcode 0
    hexcode 0

    hexcode $41e00000
    hexcode 0
    hexcode $00000102
    hexcode $63616d64                       // "dmacman"
    hexcode $006e616d

DmaRequest:
    hexcode $03e00008
    hexcode $2400001c

DmaStart:
    hexcode $03e00008
    hexcode $24000020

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
    hexcode $65736874                       // "thsemap"
    hexcode $0070616d

CreateSema:
    hexcode $03e00008
    hexcode $24000004

SignalSema:
    hexcode $03e00008
    hexcode $24000006

iSignalSema:
    hexcode $03e00008
    hexcode $24000007

WaitSema:
    hexcode $03e00008
    hexcode $24000008
    hexcode 0
    hexcode 0
