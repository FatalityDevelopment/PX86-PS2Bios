/*******************************************************************************
 SIO2MAN - the serial port of controllers and memory cards (library sio2man)

 A transfer is a queue of up to 16 commands, whose bytes go out and come back
 through registers, by DMA, or both.
 ******************************************************************************/

ModuleId:
    hexcode :ModuleId.name
    hexcode $00000101

string ModuleId.name "sio2man"


//------------------------------------------------------------------------------
define Port.Queue       $00                 // registers, from $bf808200
define Port.Control1    $40                 // two for each of the four ports, by turns
define Port.Control2    $44
define Port.DataOut     $60
define Port.DataIn      $64
define Port.Control     $68
define Port.Stat6c      $6c
define Port.Stat70      $70
define Port.Stat74      $74
define Port.Reg78       $78
define Port.Reg7c       $7c
define Port.Interrupt   $80

define Control.Reset    $3bc                // empty queue and data, interrupts on

define Td.Stat6c        $00                 // a transfer: what came of it
define Td.Control1      $04                 // four ports
define Td.Control2      $14
define Td.Stat70        $24
define Td.Queue         $28                 // 16 commands, up to the first 0
define Td.Stat74        $68
define Td.InSize        $6c                 // bytes to and from the devices
define Td.OutSize       $70
define Td.In            $74
define Td.Out           $78
define Td.InDma         $7c                 // address, words a block, blocks
define Td.OutDma        $88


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

    addiu a0, zero, 17
    addiu a1, zero, 1
    setreg a2, :OnInterrupt
    jal :RegisterIrq
    addu a3, zero, zero

    jal :EnableIrq
    addiu a0, zero, 17

    addiu a0, zero, 11
    jal :DmaPriority
    addiu a1, zero, 3

    addiu a0, zero, 12
    jal :DmaPriority
    addiu a1, zero, 3

    jal :DmaEnable
    addiu a0, zero, 11

    jal :DmaEnable
    addiu a0, zero, 12

    lui t0, $bf80
    ori t0, t0, $8200
    addiu t1, zero, :Control.Reset
    sw t1, :Port.Control(t0)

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
    hexcode $00000101
    hexcode $326f6973                       // "sio2man"
    hexcode $006e616d
    hexcode :Nothing                        // 0
    hexcode :Nothing                        // 1
    hexcode :Nothing                        // 2
    hexcode :Nothing                        // 3
    hexcode :SetControl                     // 4
    hexcode :GetControl                     // 5
    hexcode :GetStat6c                      // 6
    hexcode :SetPortControl1                // 7
    hexcode :GetPortControl1                // 8
    hexcode :SetPortControl2                // 9
    hexcode :GetPortControl2                // 10
    hexcode :GetStat70                      // 11
    hexcode :SetQueue                       // 12
    hexcode :GetQueue                       // 13
    hexcode :GetStat74                      // 14
    hexcode :SetReg78                       // 15
    hexcode :GetReg78                       // 16
    hexcode :SetReg7c                       // 17
    hexcode :GetReg7c                       // 18
    hexcode :DataOut                        // 19
    hexcode :DataIn                         // 20
    hexcode :SetInterrupt                   // 21
    hexcode :GetInterrupt                   // 22
    hexcode :TakePort                       // 23 for controllers
    hexcode :TakePort                       // 24 for memory cards
    hexcode :Transfer                       // 25
    hexcode :Nothing                        // 26 gives the port back; Transfer did already
    hexcode 0


//------------------------------------------------------------------------------
Nothing:
    jr ra
    addu v0, zero, zero


//==============================================================================
// Registers
//==============================================================================

SetControl:
    lui t0, $bf81
    jr ra
    sw a0, $8268(t0)


//------------------------------------------------------------------------------
GetControl:
    lui t0, $bf81
    jr ra
    lw v0, $8268(t0)


//------------------------------------------------------------------------------
GetStat6c:
    lui t0, $bf81
    jr ra
    lw v0, $826c(t0)


//------------------------------------------------------------------------------
GetStat70:
    lui t0, $bf81
    jr ra
    lw v0, $8270(t0)


//------------------------------------------------------------------------------
GetStat74:
    lui t0, $bf81
    jr ra
    lw v0, $8274(t0)


//------------------------------------------------------------------------------
SetPortControl1:                            // port, value
    sll a0, a0, 3
    lui t0, $bf81
    addu t0, t0, a0
    jr ra
    sw a1, $8240(t0)


//------------------------------------------------------------------------------
GetPortControl1:
    sll a0, a0, 3
    lui t0, $bf81
    addu t0, t0, a0
    jr ra
    lw v0, $8240(t0)


//------------------------------------------------------------------------------
SetPortControl2:
    sll a0, a0, 3
    lui t0, $bf81
    addu t0, t0, a0
    jr ra
    sw a1, $8244(t0)


//------------------------------------------------------------------------------
GetPortControl2:
    sll a0, a0, 3
    lui t0, $bf81
    addu t0, t0, a0
    jr ra
    lw v0, $8244(t0)


//------------------------------------------------------------------------------
SetQueue:                                   // place, command
    sll a0, a0, 2
    lui t0, $bf81
    addu t0, t0, a0
    jr ra
    sw a1, $8200(t0)


//------------------------------------------------------------------------------
GetQueue:
    sll a0, a0, 2
    lui t0, $bf81
    addu t0, t0, a0
    jr ra
    lw v0, $8200(t0)


//------------------------------------------------------------------------------
SetReg78:
    lui t0, $bf81
    jr ra
    sw a0, $8278(t0)


//------------------------------------------------------------------------------
GetReg78:
    lui t0, $bf81
    jr ra
    lw v0, $8278(t0)


//------------------------------------------------------------------------------
SetReg7c:
    lui t0, $bf81
    jr ra
    sw a0, $827c(t0)


//------------------------------------------------------------------------------
GetReg7c:
    lui t0, $bf81
    jr ra
    lw v0, $827c(t0)


//------------------------------------------------------------------------------
DataOut:
    lui t0, $bf81
    jr ra
    sb a0, $8260(t0)


//------------------------------------------------------------------------------
DataIn:
    lui t0, $bf81
    jr ra
    lbu v0, $8264(t0)


//------------------------------------------------------------------------------
SetInterrupt:
    lui t0, $bf81
    jr ra
    sw a0, $8280(t0)


//------------------------------------------------------------------------------
GetInterrupt:
    lui t0, $bf81
    jr ra
    lw v0, $8280(t0)


//==============================================================================
// Transfers
//==============================================================================

//------------------------------------------------------------------------------
// Reserves the port for this thread, until its transfer is done
//------------------------------------------------------------------------------
fnc TakePort(void)
{
    setreg a0, :Free
    jal :WaitSema
    lw a0, $0(a0)

    jal :GetThreadId
    nop

    setreg t0, :Owner
    sw v0, $0(t0)
}


//------------------------------------------------------------------------------
fnc Transfer(EE a0) \s0,s1
{
    s0 = a0
    jal :GetThreadId
    nop

    setreg t0, :Owner
    lw t0, $0(t0)
    if (t0 != v0)
    {
        call TakePort()                     // a second one without asking again
    }

    setreg a0, :Done
    jal :PollSema                           // forget an older interrupt
    lw a0, $0(a0)

    lui s1, $bf80
    ori s1, s1, $8200
    addiu t0, zero, :Control.Reset
    sw t0, :Port.Control(s1)

    addu t0, s0, zero
    addu t1, s1, zero
    for (t2 = 0; t2 < 4; t2 += 1)
    {
        lw t3, :Td.Control1(t0)
        lw t4, :Td.Control2(t0)
        sw t3, :Port.Control1(t1)
        sw t4, :Port.Control2(t1)
        addiu t0, t0, 4
        addiu t1, t1, 8
    }

    addu t0, s0, zero
    addu t1, s1, zero
    for (t2 = 0; t2 < 16; t2 += 1)
    {
        lw t3, :Td.Queue(t0)
        addiu t0, t0, 4
        sw t3, :Port.Queue(t1)
        addiu t1, t1, 4
    }

    lw t0, :Td.In(s0)
    lw t1, :Td.InSize(s0)
    while (t1 > 0)
    {
        lbu t2, $0(t0)
        addiu t0, t0, 1
        sb t2, :Port.DataOut(s1)
        addiu t1, t1, -1
    }

    call StartDma(11, s0, :Td.InDma, 1)
    call StartDma(12, s0, :Td.OutDma, 0)

    lw t0, :Port.Control(s1)
    ori t0, t0, 1
    sw t0, :Port.Control(s1)

    setreg a0, :Done
    jal :WaitSema
    lw a0, $0(a0)

    lw t0, :Port.Stat6c(s1)
    lw t1, :Port.Stat70(s1)
    lw t2, :Port.Stat74(s1)
    sw t0, :Td.Stat6c(s0)
    sw t1, :Td.Stat70(s0)
    sw t2, :Td.Stat74(s0)

    lw t0, :Td.Out(s0)
    lw t1, :Td.OutSize(s0)
    while (t1 > 0)
    {
        lbu t2, :Port.DataIn(s1)
        addiu t1, t1, -1
        sb t2, $0(t0)
        addiu t0, t0, 1
    }

    lw t0, :Td.OutDma(s0)
    if (t0 != zero)
    {
        call EndDma()
    }

    setreg t0, :Owner
    sw zero, $0(t0)
    setreg a0, :Free
    jal :SignalSema
    lw a0, $0(a0)

    return 1
}


//------------------------------------------------------------------------------
// StartDma(channel, transfer, where its three words are, direction): 1 = from memory
//------------------------------------------------------------------------------
fnc StartDma(EE a0, EE a1, EE a2, EE a3) \s0
{
    s0 = a0
    addu t0, a1, a2
    lw a1, $0(t0)
    if (a1 != zero)
    {
        lw a2, $4(t0)
        addu t1, a3, zero
        lw a3, $8(t0)
        addiu sp, sp, -$18
        jal :DmaRequest
        sw t1, $10(sp)

        addiu sp, sp, $18
        jal :DmaStart
        addu a0, s0, zero
    }
}


//------------------------------------------------------------------------------
// The last block may still be on its way to memory. A channel that asked for more
// than the devices sent never ends: give up after a while.
//------------------------------------------------------------------------------
fnc EndDma(void) \s0
{
    ori s0, zero, $8000

    EndDma.wait:
        jal :DmaGetChcr
        addiu a0, zero, 12

        lui t0, $0100
        and t0, t0, v0
        beq t0, zero, :EndDma.done
        addiu s0, s0, -1

        bgtz s0, :EndDma.wait
        nop

    EndDma.done:
        nop
}


//------------------------------------------------------------------------------
// Interrupt 17: a transfer is done. Returns 1 to leave the interrupt on.
//------------------------------------------------------------------------------
fnc OnInterrupt(void)
{
    lui t0, $bf80
    ori t0, t0, $8200
    lw t1, :Port.Interrupt(t0)
    sw t1, :Port.Interrupt(t0)

    setreg a0, :Done
    jal :iSignalSema
    lw a0, $0(a0)

    return 1
}


//==============================================================================
// Data
//==============================================================================

Free:                                       // semaphores: nobody uses the port,
    hexcode 0

Done:                                       // a transfer is done
    hexcode 0

Owner:                                      // thread that has the port
    hexcode 0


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
    hexcode $00000101
    hexcode $72746e69                       // "intrman"
    hexcode $006e616d

RegisterIrq:
    hexcode $03e00008
    hexcode $24000004

EnableIrq:
    hexcode $03e00008
    hexcode $24000006
    hexcode 0
    hexcode 0

    hexcode $41e00000
    hexcode 0
    hexcode $00000102
    hexcode $63616d64                       // "dmacman"
    hexcode $006e616d

DmaGetChcr:
    hexcode $03e00008
    hexcode $24000009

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
    hexcode $61626874                       // "thbase"
    hexcode $00006573

GetThreadId:
    hexcode $03e00008
    hexcode $24000014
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

PollSema:
    hexcode $03e00008
    hexcode $24000009
    hexcode 0
    hexcode 0
