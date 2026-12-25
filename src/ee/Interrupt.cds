/*******************************************************************************
 EE kernel - interrupt handlers, DMA channels and alarms

 Handlers run on the interrupt stack in kernel mode with interrupts off, IE and
 EIE of the status register both 0. They may make system calls, and ei alone turns
 nothing on. One that sets IE too gets interrupts again; the kernel then nests.
 A handler that returns -1 stops the rest of its chain.
 ******************************************************************************/


//==============================================================================
// Dispatch
//==============================================================================

fnc DispatchInterrupts(void) \s0,s1,s2
{
    mfc0 s0, cause
    mfc0 t0, status
    and s0, s0, t0
    andi t0, s0, $400                       // INTC
    if (t0 != zero)
    {
        setreg t0, $b000f000
        lw s1, $0(t0)
        lw t1, $10(t0)
        and s1, s1, t1
        for (s2 = 0; s2 < 16; s2++)
        {
            srlv t0, s1, s2
            andi t0, t0, 1
            if (t0 != zero)
            {
                addiu t0, zero, 1
                sllv t0, t0, s2
                setreg t1, $b000f000
                sw t0, $0(t1)               // acknowledge before the handlers, so a new one is not lost
                if (s2 == 1)
                {
                    call RunSbusHandlers()
                }

                if (s2 == 2)
                {
                    call VerticalSync()
                }

                if (s2 == 12)
                {
                    lui t0, $8001
                    lw t0, :K.AlarmHandler(t0)
                    jalr t0
                    nop

                    di
                }

                if (s2 == 15)
                {
                    call RunPgifHandler()
                }

                sll t0, s2, 2
                lui t1, $8001
                addu a0, t0, t1
                addiu a0, a0, :K.IntcHeads
                call RunHandlers(a0, s2)
            }
        }
    }

    andi t0, s0, $800                       // DMAC
    if (t0 != zero)
    {
        setreg t0, $b000e010
        lw t1, $0(t0)
        srl t2, t1, 16
        and s1, t1, t2
        for (s2 = 0; s2 < 15; s2++)
        {
            srlv t0, s1, s2
            andi t0, t0, 1
            if (t0 != zero)
            {
                addiu t0, zero, 1
                sllv t0, t0, s2
                setreg t1, $b000e010
                sw t0, $0(t1)
                if (s2 == 6)
                {
                    call SifPump()
                }

                sll t0, s2, 2
                lui t1, $8001
                addu a0, t0, t1
                addiu a0, a0, :K.DmacHeads
                call RunHandlers(a0, s2)
            }
        }
    }

    srl t0, s0, 15                          // processor timer
    andi t0, t0, 1
    if (t0 != zero)
    {
        mtc0 zero, compare                  // acknowledges; it fires again when the count wraps
        lui t0, $8001
        lw t0, :K.TimerHandler(t0)
        if (t0 != zero)
        {
            jalr t0
            nop

            di
        }
    }
}


//------------------------------------------------------------------------------
fnc RunHandlers(EE a0, EE a1) \s0,s1,s2                 // list, cause
{
    s1 = a1
    lw s0, $0(a0)
    while (s0 != zero)
    {
        lw s2, :Hnd.Next(s0)                // the handler may remove itself
        lw t0, :Hnd.Enabled(s0)
        if (t0 != zero)
        {
            lw t0, :Hnd.Func(s0)
            lw gp, :Hnd.Gp(s0)
            daddu a0, s1, zero
            lw a1, :Hnd.Arg(s0)
            jalr t0
            daddu a2, zero, zero

            di
            sll v0, v0, 0
            if (v0 == -1)
            {
                break
            }
        }

        s0 = s2
    }
}


//==============================================================================
// Handler lists
//==============================================================================

//------------------------------------------------------------------------------
// AddHandler(list, func, next, arg): next = 0 puts it first, anything else last. Returns an id.
//------------------------------------------------------------------------------
fnc AddHandler(EE a0, EE a1, EE a2, EE a3)              // list, func, next, arg
{
    setreg t0, $80011420
    addiu v0, zero, 1                       // id 0 is never used

    AddHandler.scan:
        lw t1, :Hnd.Used(t0)
        beq t1, zero, :AddHandler.found
        sltiu t1, v0, 127

        addiu v0, v0, 1
        bne t1, zero, :AddHandler.scan
        addiu t0, t0, $20

    return -1

    AddHandler.found:
        addiu t1, zero, 1

        sw t1, :Hnd.Used(t0)
        sw t1, :Hnd.Enabled(t0)
        sw a1, :Hnd.Func(t0)
        sw a3, :Hnd.Arg(t0)
        sw gp, :Hnd.Gp(t0)                  // system calls keep the caller's gp

        lw t2, $0(a0)
        if (a2 == zero)
        {
            sw t2, :Hnd.Next(t0)
            sw t0, $0(a0)
            return v0
        }

        while (t2 != zero)                  // Hnd.Next is the first field, so a node works as a list head
        {
            daddu a0, t2, zero
            lw t2, $0(a0)
        }

        sw zero, :Hnd.Next(t0)
        sw t0, $0(a0)
}


//------------------------------------------------------------------------------
fnc RemoveHandler(EE a0, EE a1)                         // list, id
{
    sll t0, a1, 5
    setreg t1, $80011400
    addu t0, t0, t1
    while (1)
    {
        lw t1, $0(a0)
        if (t1 == zero)
        {
            return -1
        }

        if (t1 == t0)
        {
            break
        }

        daddu a0, t1, zero
    }

    lw t1, :Hnd.Next(t0)
    sw t1, $0(a0)
    sw zero, :Hnd.Used(t0)
    return a1
}


//------------------------------------------------------------------------------
// List heads: INTC causes at K.IntcHeads, DMAC channels right behind at K.DmacHeads
//------------------------------------------------------------------------------
fnc AddIntcHandler(EE a0, EE a1, EE a2, EE a3)          // cause, func, next, arg
{
    sltiu t0, a0, 16
    if (t0 == zero)
    {
        return -1
    }

    sll t0, a0, 2
    setreg a0, $80010600
    addu a0, a0, t0
    call AddHandler(a0, a1, a2, a3)
}


//------------------------------------------------------------------------------
fnc RemoveIntcHandler(EE a0, EE a1)                     // cause, id
{
    sltiu t0, a0, 16
    if (t0 == zero)
    {
        return -1
    }

    sll t0, a0, 2
    setreg a0, $80010600
    addu a0, a0, t0
    call RemoveHandler(a0, a1)
}


//------------------------------------------------------------------------------
fnc AddDmacHandler(EE a0, EE a1, EE a2, EE a3)          // channel, func, next, arg
{
    sltiu t0, a0, 15
    if (t0 == zero)
    {
        return -1
    }

    sll t0, a0, 2
    setreg a0, $80010640
    addu a0, a0, t0
    call AddHandler(a0, a1, a2, a3)
}


//------------------------------------------------------------------------------
fnc RemoveDmacHandler(EE a0, EE a1)                     // channel, id
{
    sltiu t0, a0, 15
    if (t0 == zero)
    {
        return -1
    }

    sll t0, a0, 2
    setreg a0, $80010640
    addu a0, a0, t0
    call RemoveHandler(a0, a1)
}


//------------------------------------------------------------------------------
fnc EnableHandler(EE a0)                                // id
{
    sltiu t0, a0, 128
    if (t0 == zero)
    {
        return -1
    }

    sll t0, a0, 5
    setreg t1, $80011400
    addu t0, t0, t1
    addiu t1, zero, 1
    sw t1, :Hnd.Enabled(t0)
    return 0
}


//------------------------------------------------------------------------------
fnc DisableHandler(EE a0)                               // id
{
    sltiu t0, a0, 128
    if (t0 == zero)
    {
        return -1
    }

    sll t0, a0, 5
    setreg t1, $80011400
    addu t0, t0, t1
    sw zero, :Hnd.Enabled(t0)
    return 0
}


//==============================================================================
// Interrupt masks
//==============================================================================

//------------------------------------------------------------------------------
// Mask bits toggle when written, so each call looks first.
// The result is 1 if the state changed, 0 if it already was that way.
//------------------------------------------------------------------------------
fnc EnableIntc(EE a0)                                   // cause
{
    setreg t0, $b000f010
    addiu t1, zero, 1
    sllv t1, t1, a0
    lw t2, $0(t0)
    and t2, t2, t1
    if (t2 != zero)
    {
        return 0
    }

    sw t1, $0(t0)
    return 1
}


//------------------------------------------------------------------------------
fnc DisableIntc(EE a0)                                  // cause
{
    setreg t0, $b000f010
    addiu t1, zero, 1
    sllv t1, t1, a0
    lw t2, $0(t0)
    and t2, t2, t1
    if (t2 == zero)
    {
        return 0
    }

    sw t1, $0(t0)
    return 1
}


//------------------------------------------------------------------------------
fnc EnableDmac(EE a0)                                   // channel
{
    setreg t0, $b000e010
    lui t1, 1
    sllv t1, t1, a0
    lw t2, $0(t0)
    and t2, t2, t1
    if (t2 != zero)
    {
        return 0
    }

    sw t1, $0(t0)
    return 1
}


//------------------------------------------------------------------------------
fnc DisableDmac(EE a0)                                  // channel
{
    if (a0 == 6)                            // the kernel's own transfer queue runs on this one
    {
        return 0
    }

    setreg t0, $b000e010
    lui t1, 1
    sllv t1, t1, a0
    lw t2, $0(t0)
    and t2, t2, t1
    if (t2 == zero)
    {
        return 0
    }

    sw t1, $0(t0)
    return 1
}


//==============================================================================
// Vertical blank
//==============================================================================

//------------------------------------------------------------------------------
// SetVSyncFlag(flag, csr): both are written at the next vertical blank, once
//------------------------------------------------------------------------------
fnc SetVSyncFlag(EE a0, EE a1)                          // flag, csr
{
    lui t0, $8001
    sw a0, :K.VsyncFlag(t0)
    sw a1, :K.VsyncCsr(t0)
}


//------------------------------------------------------------------------------
fnc VerticalSync(void)
{
    lui t0, $8001
    lw t1, :K.VsyncFlag(t0)
    if (t1 != zero)
    {
        addiu t2, zero, 1
        sw t2, $0(t1)
        sw zero, :K.VsyncFlag(t0)
    }

    lw t1, :K.VsyncCsr(t0)
    if (t1 != zero)
    {
        setreg t2, $b2001000
        ld t2, $0(t2)
        sd t2, $0(t1)
        sw zero, :K.VsyncCsr(t0)
    }
}


//==============================================================================
// Alarms
//==============================================================================

//------------------------------------------------------------------------------
// Alarms count horizontal blanks on timer 3. A callback gets (id, time, arg).
//------------------------------------------------------------------------------
fnc SetAlarm(EE a0, EE a1, EE a2)                       // time, func, arg
{
    setreg t0, $80012800
    daddu v0, zero, zero

    SetAlarm.scan:
        lw t1, :Alarm.Used(t0)
        beq t1, zero, :SetAlarm.found
        sltiu t1, v0, 63

        addiu v0, v0, 1
        bne t1, zero, :SetAlarm.scan
        addiu t0, t0, $20

    return -1

    SetAlarm.found:
        addiu t1, zero, 1

        sw t1, :Alarm.Used(t0)
        sw a1, :Alarm.Func(t0)
        sw a2, :Alarm.Arg(t0)
        sw gp, :Alarm.Gp(t0)

        andi a0, a0, $ffff
        sw a0, :Alarm.Time(t0)

        setreg t1, $b0001800
        lw t1, $0(t1)
        sw t1, :Alarm.Start(t0)
        daddu t9, v0, zero
        call ProgramAlarm()
        return t9
}


//------------------------------------------------------------------------------
fnc ReleaseAlarm(EE a0)                                 // id
{
    sltiu t0, a0, 64
    if (t0 == zero)
    {
        return -1
    }

    sll t0, a0, 5
    setreg t1, $80012800
    addu t0, t0, t1
    lw t1, :Alarm.Used(t0)
    if (t1 == zero)
    {
        return -1
    }

    sw zero, :Alarm.Used(t0)
    daddu t9, a0, zero
    call ProgramAlarm()
    return t9
}


//------------------------------------------------------------------------------
// Points the timer at the alarm that is due first
//------------------------------------------------------------------------------
fnc ProgramAlarm(void)
{
    setreg t0, $b0001800
    lw t1, $0(t0)
    setreg t2, $80012800
    setreg t3, $80012fe0                    // the last one
    setreg t4, $00010000                    // nearest so far

    ProgramAlarm.next:
        lw t5, :Alarm.Used(t2)
        if (t5 != zero)
        {
            lw t5, :Alarm.Start(t2)
            subu t5, t1, t5
            andi t5, t5, $ffff
            lw t6, :Alarm.Time(t2)
            subu t5, t6, t5
            slti t6, t5, 2
            if (t6 != zero)
            {
                addiu t5, zero, 2           // due now: a compare value in the past would be missed
            }

            slt t6, t5, t4
            if (t6 != zero)
            {
                daddu t4, t5, zero
            }
        }

        bne t2, t3, :ProgramAlarm.next
        addiu t2, t2, $20

    srl t5, t4, 16
    if (t5 != zero)
    {
        addiu t5, zero, $c83                // count, no interrupt
        sw t5, $10(t0)
        return 0
    }

    addu t4, t4, t1
    andi t4, t4, $ffff
    sw t4, $20(t0)
    addiu t5, zero, $d83                    // horizontal blank clock, counting, interrupt on compare
    sw t5, $10(t0)
    call EnableIntc(12)
}


//------------------------------------------------------------------------------
fnc RunAlarms(void) \s0,s1
{
    for (s1 = 0; s1 < 64; s1++)
    {
        sll t0, s1, 5
        setreg s0, $80012800
        addu s0, s0, t0
        lw t0, :Alarm.Used(s0)
        if (t0 != zero)
        {
            setreg t0, $b0001800
            lw t0, $0(t0)
            lw t1, :Alarm.Start(s0)
            subu t0, t0, t1
            andi t0, t0, $ffff
            lw a1, :Alarm.Time(s0)
            sltu t0, t0, a1
            if (t0 == zero)
            {
                sw zero, :Alarm.Used(s0)
                lw a2, :Alarm.Arg(s0)
                lw gp, :Alarm.Gp(s0)
                lw t0, :Alarm.Func(s0)
                jalr t0
                daddu a0, s1, zero

                di
            }
        }
    }

    call ProgramAlarm()
}


//==============================================================================
// Processor timer
//==============================================================================

fnc SetTimerHandler(EE a0)                              // func
{
    lui t0, $8001
    sw a0, :K.TimerHandler(t0)
}


//------------------------------------------------------------------------------
// Cycles from now, or a negative number to stop
//------------------------------------------------------------------------------
fnc SetTimer(EE a0)                                     // cycles
{
    mfc0 t0, status
    bgez a0, :SetTimer.set
    ori t0, t0, $8000

    setreg t1, $ffff7fff
    and t0, t0, t1

    SetTimer.set:
        mfc0 t1, count
        addu t1, t1, a0
        mtc0 t1, compare
        mtc0 t0, status
}


//==============================================================================
// SBUS and PlayStation mode interrupts
//==============================================================================

//------------------------------------------------------------------------------
// AddSbusIntcHandler(cause, func): called as func(cause) when the IOP sets the
// flag of the cause (0 to 31) and interrupts. One handler a cause.
//------------------------------------------------------------------------------
fnc AddSbusHandler(EE a0, EE a1) \s0                    // cause, func
{
    sltiu t0, a0, 32
    if (t0 == zero)
    {
        return -1
    }

    sll t0, a0, 2
    lui t1, $8001
    addu t0, t0, t1
    lw t1, :K.SbusHandlers(t0)
    if (t1 != zero)
    {
        return -1
    }

    s0 = a0
    sw a1, :K.SbusHandlers(t0)
    call EnableIntc(1)
    return s0
}


//------------------------------------------------------------------------------
fnc RemoveSbusHandler(EE a0)                            // cause
{
    sltiu t0, a0, 32
    if (t0 == zero)
    {
        return -1
    }

    sll t0, a0, 2
    lui t1, $8001
    addu t0, t0, t1
    lw t1, :K.SbusHandlers(t0)
    if (t1 == zero)
    {
        return -1
    }

    sw zero, :K.SbusHandlers(t0)
    return a0
}


//------------------------------------------------------------------------------
// Only flags with a handler are touched: the others report the state of the IOP
//------------------------------------------------------------------------------
fnc RunSbusHandlers(void) \s0,s1
{
    for (s1 = 0; s1 < 32; s1++)
    {
        sll t0, s1, 2
        lui t1, $8001
        addu t0, t0, t1
        lw s0, :K.SbusHandlers(t0)
        if (s0 != zero)
        {
            setreg t0, $b000f230
            lw t1, $0(t0)
            addiu t2, zero, 1
            sllv t2, t2, s1
            and t1, t1, t2
            if (t1 != zero)
            {
                sw t2, $0(t0)               // clears it
                jalr s0
                daddu a0, s1, zero

                di
            }
        }
    }
}


//------------------------------------------------------------------------------
fnc SetPgifHandler(EE a0)                               // func
{
    lui t0, $8001
    sw a0, :K.PgifHandler(t0)
}


//------------------------------------------------------------------------------
fnc RunPgifHandler(void)
{
    lui t0, $8001
    lw t0, :K.PgifHandler(t0)
    if (t0 != zero)
    {
        jalr t0
        addiu a0, zero, 15

        di
    }
}
