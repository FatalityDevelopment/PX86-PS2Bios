/*******************************************************************************
 XSIO2MAN - the serial port of controllers and memory cards, with multitaps
 (library sio2man 1.2)

 The functions of the older
 SIO2MAN are in Sio2.cds. A multitap manager registers four functions, and the
 managers of controllers and cards call them through this library.

 A program chooses a slot before its transfer, and nobody else may choose another
 one in between. So a thread that did keeps the port until it gives it back. One
 that did not is rid of it when its transfer is done, as with SIO2MAN.
 ******************************************************************************/

ModuleId:
    hexcode :ModuleId.name
    hexcode $00000102

string ModuleId.name "xsio2man"


//------------------------------------------------------------------------------
define Ports            4                   // 0 and 1 for controllers, 2 and 3 for memory cards


//------------------------------------------------------------------------------
// Library table; an entry is found by its place, counted from 0
//------------------------------------------------------------------------------
Library:
    hexcode $41c00000
    hexcode 0
    hexcode $00000102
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
    hexcode :Take                           // 23 for controllers
    hexcode :Take                           // 24 for memory cards
    hexcode :Transfer                       // 25
    hexcode :Give                           // 26
    hexcode :SetControl                     // 27 the same again, with other numbers
    hexcode :GetControl                     // 28
    hexcode :GetStat6c                      // 29
    hexcode :SetPortControl1                // 30
    hexcode :GetPortControl1                // 31
    hexcode :SetPortControl2                // 32
    hexcode :GetPortControl2                // 33
    hexcode :GetStat70                      // 34
    hexcode :SetQueue                       // 35
    hexcode :GetQueue                       // 36
    hexcode :GetStat74                      // 37
    hexcode :SetReg78                       // 38
    hexcode :GetReg78                       // 39
    hexcode :SetReg7c                       // 40
    hexcode :GetReg7c                       // 41
    hexcode :DataOut                        // 42
    hexcode :DataIn                         // 43
    hexcode :SetInterrupt                   // 44
    hexcode :GetInterrupt                   // 45
    hexcode :Take                           // 46
    hexcode :Take                           // 47
    hexcode :TakeForTap                     // 48 for the multitap
    hexcode :Transfer                       // 49
    hexcode :Give                           // 50
    hexcode :SetChangeSlot                  // 51 what the multitap manager offers
    hexcode :SetSlotMax                     // 52
    hexcode :SetSlotMax2                    // 53
    hexcode :SetUpdateSlots                 // 54
    hexcode :ChangeSlot                     // 55 and the calls to it
    hexcode :GetSlotMax                     // 56
    hexcode :GetSlotMax2                    // 57
    hexcode :UpdateSlots                    // 58
    hexcode 0


//==============================================================================
// Who has the port
//==============================================================================

//------------------------------------------------------------------------------
// Mine(): 1 if this thread has the port
//------------------------------------------------------------------------------
fnc Mine(void)
{
    jal :GetThreadId
    nop

    setreg t0, :Owner
    lw t0, $0(t0)
    xor t0, t0, v0
    sltiu v0, t0, 1
}


//------------------------------------------------------------------------------
// Reserves the port. A thread that has it already must give it back once more.
//------------------------------------------------------------------------------
fnc Take(void)
{
    call Mine()
    if (v0 == zero)
    {
        call TakePort()
        return 0
    }

    setreg t0, :Holds
    lw t1, $0(t0)
    addiu t1, t1, 1
    sw t1, $0(t0)
    return 0
}


//------------------------------------------------------------------------------
// The same, and it stays reserved after a transfer
//------------------------------------------------------------------------------
fnc TakeForTap(void)
{
    call Mine()
    if (v0 == zero)
    {
        call TakePort()
    }

    setreg t0, :Holds
    lw t1, $0(t0)
    addiu t1, t1, 1
    sw t1, $0(t0)
    return 0
}


//------------------------------------------------------------------------------
// Gives the port back, if this thread still has it
//------------------------------------------------------------------------------
fnc Give(void)
{
    call Mine()
    if (v0 != zero)
    {
        setreg t0, :Holds
        lw t1, $0(t0)
        addiu t1, t1, -1
        sw t1, $0(t0)
        if (t1 <= 0)
        {
            call FreePort()
        }
    }

    return 0
}


//==============================================================================
// Multitap
//==============================================================================

SetChangeSlot:
    setreg t0, :Manager
    jr ra
    sw a0, $0(t0)


//------------------------------------------------------------------------------
SetSlotMax:
    setreg t0, :Manager
    jr ra
    sw a0, $4(t0)


//------------------------------------------------------------------------------
SetSlotMax2:
    setreg t0, :Manager
    jr ra
    sw a0, $8(t0)


//------------------------------------------------------------------------------
SetUpdateSlots:
    setreg t0, :Manager
    jr ra
    sw a0, $c(t0)


//------------------------------------------------------------------------------
// ChangeSlot(words): 0 to 3 are the slots for the four ports, -1 leaves a port alone.
// 4 to 7 say then whether they are there. 1 if all are. Without a manager there are
// no multitaps, so only slot 0 is there.
//------------------------------------------------------------------------------
fnc ChangeSlot(EE a0)
{
    setreg t0, :Manager
    lw a1, $0(t0)
    if (a1 != zero)
    {
        call WithPort(a0, a1)
        return v0
    }

    addiu v0, zero, 1
    for (t0 = 0; t0 < :Ports; t0 += 1)
    {
        lw t1, $0(a0)
        slti t1, t1, 1
        sw t1, $10(a0)
        and v0, v0, t1
        addiu a0, a0, 4
    }
}


//------------------------------------------------------------------------------
// GetSlotMax(port): how many slots it has now, 1 without a multitap
//------------------------------------------------------------------------------
fnc GetSlotMax(EE a0)
{
    setreg t0, :Manager
    lw t9, $4(t0)
    beq t9, zero, :GetSlotMax.none
    addiu v0, zero, 1

    jalr t9
    nop

    GetSlotMax.none:
        nop
}


//------------------------------------------------------------------------------
fnc GetSlotMax2(EE a0)
{
    setreg t0, :Manager
    lw t9, $8(t0)
    beq t9, zero, :GetSlotMax2.none
    addiu v0, zero, 1

    jalr t9
    nop

    GetSlotMax2.none:
        nop
}


//------------------------------------------------------------------------------
// Has the manager look which multitaps are there
//------------------------------------------------------------------------------
fnc UpdateSlots(void)
{
    setreg t0, :Manager
    lw a1, $c(t0)
    if (a1 != zero)
    {
        call WithPort(a0, a1)
    }

    return 0
}


//------------------------------------------------------------------------------
// WithPort(argument, function): the function runs while this thread has the port. If
// the thread had it before, it keeps it.
//------------------------------------------------------------------------------
fnc WithPort(EE a0, EE a1) \s0,s1,s2
{
    s0 = a0
    s1 = a1
    call Mine()
    s2 = v0
    if (s2 == zero)
    {
        call TakePort()
    }

    setreg t0, :Holds
    lw t1, $0(t0)
    if (t1 == zero)
    {
        addiu t1, zero, 1
        sw t1, $0(t0)
    }

    jalr s1
    addu a0, s0, zero

    s0 = v0
    if (s2 == zero)
    {
        call Give()
    }

    return s0
}

Manager:                                    // functions: change slot, slots (2), look for multitaps
    hexcode 0
    hexcode 0
    hexcode 0
    hexcode 0
