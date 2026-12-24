/*******************************************************************************
 EE kernel - semaphores. Waiting threads are served in the order they came.
 ******************************************************************************/


//==============================================================================
// Creating and deleting
//==============================================================================

fnc FindSema(EE a0)                                     // id
{
    sltiu t0, a0, 256
    if (t0 == zero)
    {
        return 0
    }

    sll t0, a0, 6
    setreg v0, $80014000
    addu v0, v0, t0
    lw t0, :Sema.Used(v0)
    if (t0 == zero)
    {
        return 0
    }
}


//------------------------------------------------------------------------------
fnc CreateSema(EE a0)                                   // param
{
    lw t0, $8(a0)
    bltz t0, :CreateSema.fail
    daddu v0, zero, zero

    setreg t2, $80014000

    CreateSema.scan:
        lw t1, :Sema.Used(t2)
        beq t1, zero, :CreateSema.found
        sltiu t1, v0, 255

        addiu v0, v0, 1
        bne t1, zero, :CreateSema.scan
        addiu t2, t2, $40

    CreateSema.fail:
        return -1

    CreateSema.found:
        addiu t1, zero, 1
        sw t1, :Sema.Used(t2)
        sw t0, :Sema.Count(t2)
        sw t0, :Sema.Init(t2)
        lw t1, $4(a0)
        sw t1, :Sema.Max(t2)
        lw t1, $10(a0)
        sw t1, :Sema.Attr(t2)
        lw t1, $14(a0)

        sw t1, :Sema.Option(t2)
        sw zero, :Sema.Waiting(t2)
        sw zero, $18(t2)
        sw zero, $1c(t2)
}


//------------------------------------------------------------------------------
// Threads still waiting get -1
//------------------------------------------------------------------------------
fnc DeleteSema(EE a0) \s0,s1,s2                         // id
{
    s1 = a0
    call FindSema(a0)
    if (v0 == zero)
    {
        return -1
    }

    s0 = v0
    while (1)
    {
        lw s2, :Sema.Queue(s0)
        if (s2 == zero)
        {
            break
        }

        call DetachThread(s2)
        call EndWait(s2, -1)
    }

    sw zero, :Sema.Used(s0)
    return s1
}


//==============================================================================
// Signal and wait
//==============================================================================

fnc SignalSema(EE a0) \s0,s1,s2                         // id
{
    s1 = a0
    call FindSema(a0)
    if (v0 == zero)
    {
        return -1
    }

    s0 = v0
    lw s2, :Sema.Queue(s0)
    if (s2 != zero)
    {
        call DetachThread(s2)
        call EndWait(s2, s1)
        return s1
    }

    lw t0, :Sema.Count(s0)
    addiu t0, t0, 1
    sw t0, :Sema.Count(s0)
    return s1
}


//------------------------------------------------------------------------------
fnc WaitSema(EE a0) \s0,s1                              // id
{
    s1 = a0
    call FindSema(a0)
    if (v0 == zero)
    {
        return -1
    }

    s0 = v0
    lw t0, :Sema.Count(s0)
    if (t0 != zero)
    {
        addiu t0, t0, -1
        sw t0, :Sema.Count(s0)
        return s1
    }

    lui t0, $8001
    lw t0, :K.Nest(t0)
    if (t0 != zero)
    {
        return -1                           // a handler cannot wait, and the thread it interrupted did not ask to
    }

    lw t0, :Sema.Waiting(s0)
    addiu t0, t0, 1
    sw t0, :Sema.Waiting(s0)
    call BlockCurrent(2, s1)
    addiu a0, s0, :Sema.Queue
    call QueueAdd(a0, v0)
}


//------------------------------------------------------------------------------
fnc PollSema(EE a0)                                     // id
{
    daddu t9, a0, zero
    call FindSema(a0)
    if (v0 == zero)
    {
        return -1
    }

    lw t0, :Sema.Count(v0)
    if (t0 == zero)
    {
        return -1
    }

    addiu t0, t0, -1
    sw t0, :Sema.Count(v0)
    return t9
}


//==============================================================================
// Status
//==============================================================================

fnc ReferSemaStatus(EE a0, EE a1)                       // id, info
{
    daddu t9, a0, zero
    call FindSema(a0)
    if (v0 == zero)
    {
        return -1
    }

    lw t0, :Sema.Count(v0)
    sw t0, $0(a1)
    lw t0, :Sema.Max(v0)
    sw t0, $4(a1)
    lw t0, :Sema.Init(v0)
    sw t0, $8(a1)
    lw t0, :Sema.Waiting(v0)
    sw t0, $c(a1)
    lw t0, :Sema.Attr(v0)
    sw t0, $10(a1)
    lw t0, :Sema.Option(v0)
    sw t0, $14(a1)
    return t9
}
