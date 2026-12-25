/******************************************************************************
 XMTAPMAN - multitaps (library mtapman 1.2, SIF servers $80000901 to $80000903)

 Ports 0 and 1 are those of the controllers, 2 and 3 the same two for memory cards:
 a multitap chooses the slot for each separately. Only ports that a program opened
 are looked at. Controllers and cards are
 reached through XSIO2MAN, which calls the functions registered in Start.
 ******************************************************************************/

ModuleId:
    hexcode :ModuleId.name
    hexcode $00000102

string ModuleId.name "xmtapman"


//------------------------------------------------------------------------------
define Ports            4

define Tap.Open         $00
define Tap.Slots        $04                 // how many slots it has, 0 = there is no multitap
define Tap.Size         $08

define Command.Pads     $12                 // are you there, for controllers; one more for cards
define Command.Choose   $21                 // use this slot, for controllers; one more for cards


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

    setreg a0, :ServerParam
    jal :CreateThread
    nop

    if (v0 < 0)
    {
        return 1
    }

    addu a0, v0, zero
    jal :StartThread
    addu a1, zero, zero

    setreg a0, :ChangeSlots
    jal :SetChangeSlot
    nop

    setreg a0, :SlotMax
    jal :SetSlotMax
    nop

    setreg a0, :SlotMax
    jal :SetSlotMax2
    nop

    setreg a0, :LookAll
    jal :SetUpdateSlots
    nop

    setreg a0, :Library
    jal :RegisterLibrary
    nop

    return 0
}

ServerParam:                                // attributes, option, entry, stack size, priority
    hexcode $02000000
    hexcode 0
    hexcode :Server
    hexcode $800
    hexcode $27


//------------------------------------------------------------------------------
// Library table; an entry is found by its place, counted from 0
//------------------------------------------------------------------------------
Library:
    hexcode $41c00000
    hexcode 0
    hexcode $00000102
    hexcode $7061746d                       // "mtapman"
    hexcode $006e616d
    hexcode :Nothing                        // 0
    hexcode :Nothing                        // 1
    hexcode :Nothing                        // 2
    hexcode :Nothing                        // 3
    hexcode :OpenPort                       // 4
    hexcode :ClosePort                      // 5
    hexcode :GetSlots                       // 6
    hexcode :ChangeOne                      // 7
    hexcode 0


//------------------------------------------------------------------------------
Nothing:
    jr ra
    addu v0, zero, zero


//==============================================================================
// Functions
//==============================================================================

//------------------------------------------------------------------------------
// OpenPort(port): 1, and from now on it is looked at. 0 if there is no such port.
//------------------------------------------------------------------------------
fnc OpenPort(EE a0) \s0,s1
{
    s0 = a0
    call TapOf(s0)
    if (v0 != zero)
    {
        s1 = v0
        jal :TakePort
        nop

        addiu t0, zero, 1
        sw t0, :Tap.Open(s1)
        call Look(s0)
        jal :FreePort
        nop

        return 1
    }
}


//------------------------------------------------------------------------------
// ClosePort(port): 1 if it was open. The first slot is the one that stays in use.
//------------------------------------------------------------------------------
fnc ClosePort(EE a0) \s0,s1,s2
{
    s0 = a0
    call TapOf(s0)
    if (v0 != zero)
    {
        s1 = v0
        jal :TakePort
        nop

        lw s2, :Tap.Open(s1)
        lw t0, :Tap.Slots(s1)
        if (t0 != zero)
        {
            call Choose(s0, 0)
        }

        sw zero, :Tap.Open(s1)
        sw zero, :Tap.Slots(s1)
        jal :FreePort
        nop

        return s2
    }
}


//------------------------------------------------------------------------------
// GetSlots(port): how many slots it has now, 1 without a multitap, 0 if there is no such port
//------------------------------------------------------------------------------
fnc GetSlots(EE a0) \s0
{
    s0 = a0
    call TapOf(s0)
    if (v0 != zero)
    {
        call Connected(s0)
        if (v0 == zero)
        {
            return 1
        }
    }
}


//------------------------------------------------------------------------------
// Connected(port): asks the multitap of an open port how many slots it has, 0 if there is none
//------------------------------------------------------------------------------
fnc Connected(EE a0) \s0
{
    s0 = a0
    call TapOf(s0)
    if (v0 != zero)
    {
        jal :TakePort
        nop

        call Look(s0)
        s0 = v0
        jal :FreePort
        nop

        return s0
    }
}


//------------------------------------------------------------------------------
fnc ChangeOne(EE a0, EE a1) \s0,s1                      // port, slot: 1 if it is there
{
    s0 = a0
    s1 = a1
    call TapOf(s0)
    if (v0 != zero)
    {
        jal :TakePort
        nop

        call Choose(s0, s1)
        s0 = v0
        jal :FreePort
        nop

        return s0
    }
}


//==============================================================================
// Functions that XSIO2MAN calls, while its caller has the port
//==============================================================================

//------------------------------------------------------------------------------
// ChangeSlots(words): 0 to 3 are the slots for the ports, -1 leaves one alone. 4 to 7
// say then whether they are there. 1 if all are.
//------------------------------------------------------------------------------
fnc ChangeSlots(EE a0) \s0,s1,s2
{
    s0 = a0
    addiu s2, zero, 1
    for (s1 = 0; s1 < :Ports; s1 += 1)
    {
        addiu v0, zero, 1
        lw a1, $0(s0)
        if (a1 >= 0)
        {
            call Choose(s1, a1)
        }

        sw v0, $10(s0)
        and s2, s2, v0
        addiu s0, s0, 4
    }

    return s2
}


//------------------------------------------------------------------------------
// SlotMax(port): what was found the last time
//------------------------------------------------------------------------------
fnc SlotMax(EE a0)
{
    call TapOf(a0)
    if (v0 != zero)
    {
        lw v0, :Tap.Slots(v0)
        if (v0 == zero)
        {
            return 1
        }
    }
}


//------------------------------------------------------------------------------
fnc LookAll(void) \s0
{
    for (s0 = 0; s0 < :Ports; s0 += 1)
    {
        call Look(s0)
    }

    return 0
}


//==============================================================================
// Commands to a multitap: $21, command, slot. All answers have $80 and $5a in the
// bytes 1 and 2. This thread has the port.
//==============================================================================

//------------------------------------------------------------------------------
// Look(port): how many slots it has now, 0 if it is closed or has no multitap
//------------------------------------------------------------------------------
fnc Look(EE a0) \s0,s1
{
    s0 = a0
    call TapOf(s0)
    s1 = v0
    lw t0, :Tap.Open(s1)
    beq t0, zero, :Look.none
    addu v0, zero, zero

    call Ask(s0, :Command.Pads, 0, 6)
    beq v0, zero, :Look.none
    nop

    setreg t0, :Reply
    lbu v0, $3(t0)
    lbu t0, $5(t0)
    xori t0, t0, $5a
    beq t0, zero, :Look.none
    nop

    addu v0, zero, zero

    Look.none:
        sw v0, :Tap.Slots(s1)
}


//------------------------------------------------------------------------------
// Choose(port, slot): 1 if it is in use now. Without a multitap there is only slot 0.
//------------------------------------------------------------------------------
fnc Choose(EE a0, EE a1) \s0,s1,s2
{
    s0 = a0
    s1 = a1
    call TapOf(s0)
    s2 = v0
    lw t0, :Tap.Slots(s2)
    if (t0 != zero)
    {
        sltu t0, s1, t0
        if (t0 == zero)
        {
            return 0
        }

        call Ask(s0, :Command.Choose, s1, 7)
        if (v0 != zero)
        {
            setreg t0, :Reply
            lbu t1, $5(t0)
            lbu t2, $6(t0)
            xor t1, t1, s1
            xori t2, t2, $5a
            or t1, t1, t2
            sltiu v0, t1, 1
            return v0
        }

        sw zero, :Tap.Slots(s2)             // it was pulled out
    }

    sltiu v0, s1, 1
}


//------------------------------------------------------------------------------
// Ask(port, command for controllers, slot, bytes): 1 if a multitap answered
//------------------------------------------------------------------------------
fnc Ask(EE a0, EE a1, EE a2, EE a3)
{
    srl t0, a0, 1                           // one more for cards
    addu t0, t0, a1
    setreg t1, :Request
    addiu t2, zero, $21
    sb t2, $0(t1)
    sb t0, $1(t1)
    sb a2, $2(t1)
    sb zero, $3(t1)
    sw zero, $4(t1)

    setreg t1, :Reply
    sw zero, $0(t1)
    sw zero, $4(t1)

    setreg t0, :Td
    sll t1, a3, 8
    sll t2, a3, 18
    or t1, t1, t2
    or t1, t1, a0
    ori t1, t1, $40
    sw t1, $28(t0)                          // the only command
    sw a3, $6c(t0)
    sw a3, $70(t0)
    addu a0, t0, zero
    jal :PortTransfer
    nop

    setreg t0, :Reply
    lbu t1, $1(t0)
    lbu t2, $2(t0)
    xori t1, t1, $80
    xori t2, t2, $5a
    or t1, t1, t2
    sltiu v0, t1, 1
}


//------------------------------------------------------------------------------
// TapOf(port): what is known of it, or 0
//------------------------------------------------------------------------------
fnc TapOf(EE a0)
{
    addu v0, zero, zero
    sltiu t0, a0, :Ports
    if (t0 != zero)
    {
        sll t0, a0, 3                       // Tap.Size
        setreg v0, :Taps
        addu v0, v0, t0
    }
}


//==============================================================================
// Requests of the EE
//==============================================================================

fnc Server(void)
{
    jal :InitRpc
    addu a0, zero, zero

    jal :GetThreadId
    nop

    setreg a0, :Queue
    jal :SetRpcQueue
    addu a1, v0, zero

    call AddServer(:ServerData1, $80000901, :AnswerOpen)
    call AddServer(:ServerData2, $80000902, :AnswerClose)
    call AddServer(:ServerData3, $80000903, :AnswerConnected)
    setreg a0, :Queue
    jal :RpcLoop
    nop
}


//------------------------------------------------------------------------------
fnc AddServer(EE a0, EE a1, EE a2)
{
    addiu sp, sp, -$20                      // server, number, function, buffer, cancel, buffer, queue
    sw zero, $10(sp)
    sw zero, $14(sp)
    setreg t0, :Queue
    sw t0, $18(sp)
    setreg a3, :Words
    jal :RegisterRpc
    nop

    addiu sp, sp, $20
}


//------------------------------------------------------------------------------
// Answers(function, words, size): word 0 is the port, the result comes back in word 1
//------------------------------------------------------------------------------
fnc AnswerOpen(EE a0, EE a1) \s0
{
    s0 = a1
    lw a0, $0(s0)
    call OpenPort(a0)
    sw v0, $4(s0)
    return s0
}


//------------------------------------------------------------------------------
fnc AnswerClose(EE a0, EE a1) \s0
{
    s0 = a1
    lw a0, $0(s0)
    call ClosePort(a0)
    sw v0, $4(s0)
    return s0
}


//------------------------------------------------------------------------------
fnc AnswerConnected(EE a0, EE a1) \s0
{
    s0 = a1
    lw a0, $0(s0)
    call Connected(a0)
    sltu v0, zero, v0
    sw v0, $4(s0)
    return s0
}


//==============================================================================
// Data
//==============================================================================

Taps:                                       // Ports times Tap.Size
    addradd 28

Td:                                         // a transfer for sio2man, with one command
    hexcode 0
    hexcode $ff060505
    hexcode $ff060505
    hexcode $ff060505
    hexcode $ff060505
    hexcode $0002012c
    hexcode $0002012c
    hexcode $0002012c
    hexcode $0002012c
    addradd 76                              // to $74
    hexcode :Request
    hexcode :Reply
    addradd 20

Request:
    addradd 4

Reply:
    addradd 4

Queue:
    addradd 28

ServerData1:
    addradd 76

ServerData2:
    addradd 76

ServerData3:
    addradd 76

memalign 16
Words:
    addradd 124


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
    hexcode $61626874                       // "thbase"
    hexcode $00006573

CreateThread:
    hexcode $03e00008
    hexcode $24000004

StartThread:
    hexcode $03e00008
    hexcode $24000006

GetThreadId:
    hexcode $03e00008
    hexcode $24000014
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

    hexcode $41e00000
    hexcode 0
    hexcode $00000102
    hexcode $326f6973                       // "sio2man"
    hexcode $006e616d

PortTransfer:
    hexcode $03e00008
    hexcode $24000019

FreePort:
    hexcode $03e00008
    hexcode $2400001a

TakePort:
    hexcode $03e00008
    hexcode $24000030

SetChangeSlot:
    hexcode $03e00008
    hexcode $24000033

SetSlotMax:
    hexcode $03e00008
    hexcode $24000034

SetSlotMax2:
    hexcode $03e00008
    hexcode $24000035

SetUpdateSlots:
    hexcode $03e00008
    hexcode $24000036
    hexcode 0
    hexcode 0
