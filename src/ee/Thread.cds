/*******************************************************************************
 EE kernel - threads

 A running or ready thread is in the queue of its priority; the scheduler takes
 the first thread of the best queue. K.Ready has one bit a priority. Thread 0
 idles at priority 128, below everything a program can create.
 States: 1 run, 2 ready, 4 wait, 8 suspend, 12 wait+suspend, 16 dormant, 0 free.
 ******************************************************************************/


//==============================================================================
// Queues and scheduling
//==============================================================================

//------------------------------------------------------------------------------
// Queues: list = { first, last }, linked through Th.Next and Th.Prev
//------------------------------------------------------------------------------
fnc QueueAdd(EE a0, EE a1)                              // list, thread
{
    lw t0, $4(a0)
    sw zero, :Th.Next(a1)
    sw t0, :Th.Prev(a1)
    sw a1, $4(a0)
    if (t0 == zero)
    {
        sw a1, $0(a0)
    }
    else
    {
        sw a1, :Th.Next(t0)
    }
}


//------------------------------------------------------------------------------
fnc QueueRemove(EE a0, EE a1)                           // list, thread
{
    lw t0, :Th.Next(a1)
    lw t1, :Th.Prev(a1)
    if (t1 == zero)
    {
        sw t0, $0(a0)
    }
    else
    {
        sw t0, :Th.Next(t1)
    }

    if (t0 == zero)
    {
        sw t1, $4(a0)
    }
    else
    {
        sw t1, :Th.Prev(t0)
    }

    sw zero, :Th.Next(a1)
    sw zero, :Th.Prev(a1)
}


//------------------------------------------------------------------------------
fnc MakeReady(EE a0) \s0                                // thread
{
    s0 = a0
    addiu t0, zero, 2
    sw t0, :Th.State(s0)
    sw zero, :Th.WaitType(s0)
    sw zero, :Th.WaitId(s0)
    lw t0, :Th.Priority(s0)
    lui t1, $8001
    addiu t2, zero, 1
    sw t2, :K.Resched(t1)
    srl t2, t0, 5                           // mark the priority as occupied
    sll t2, t2, 2
    addu t2, t2, t1
    lui t3, $8000
    srlv t3, t3, t0
    lw t4, :K.Ready(t2)
    or t4, t4, t3
    sw t4, :K.Ready(t2)
    sll t0, t0, 3
    addu a0, t0, t1
    addiu a0, a0, :K.Queues
    call QueueAdd(a0, s0)
}


//------------------------------------------------------------------------------
fnc RemoveReady(EE a0) \s0,s1                           // thread
{
    s0 = a0
    lui t1, $8001
    addiu t2, zero, 1
    sw t2, :K.Resched(t1)
    lw t0, :Th.Priority(s0)
    sll t0, t0, 3
    addu s1, t0, t1
    addiu s1, s1, :K.Queues
    call QueueRemove(s1, s0)
    lw t0, $0(s1)
    if (t0 == zero)
    {
        lw t0, :Th.Priority(s0)
        lui t1, $8001
        srl t2, t0, 5
        sll t2, t2, 2
        addu t2, t2, t1
        lui t3, $8000
        srlv t3, t3, t0
        nor t3, t3, zero
        lw t4, :K.Ready(t2)
        and t4, t4, t3
        sw t4, :K.Ready(t2)
    }
}


//------------------------------------------------------------------------------
fnc Reschedule(void)
{
    lui t0, $8001
    sw zero, :K.Resched(t0)
    daddu t1, t0, zero

    Reschedule.scan:                        // the idle thread guarantees an end
        lw t2, :K.Ready(t1)
        beq t2, zero, :Reschedule.scan
        addiu t1, t1, 4

    addiu t1, t1, -4
    subu t1, t1, t0
    sll t1, t1, 3
    bltz t2, :Reschedule.found
    daddu t3, zero, zero

    plzcw t3, t2
    sll t3, t3, 0
    addiu t3, t3, 1

    Reschedule.found:
        addu t1, t1, t3
        sll t1, t1, 3
        addu t1, t1, t0
        lw t2, :K.Queues(t1)
        lw t3, :K.Current(t0)
        lw t4, :Th.State(t3)
        if (t4 == 1)
        {
            addiu t4, zero, 2
            sw t4, :Th.State(t3)
        }

        addiu t4, zero, 1
        sw t4, :Th.State(t2)
        sw t2, :K.Current(t0)
}


//==============================================================================
// Creating and starting
//==============================================================================

//------------------------------------------------------------------------------
// id -> thread, or 0 when there is no such thread
//------------------------------------------------------------------------------
fnc FindThread(EE a0)                                   // id
{
    sltiu t0, a0, 256
    if (t0 == zero)
    {
        return 0
    }

    if (a0 == zero)
    {
        return 0
    }

    sll t0, a0, 9
    sll t1, a0, 8
    addu t0, t0, t1
    setreg v0, $80020000
    addu v0, v0, t0
    lw t0, :Th.State(v0)
    if (t0 == zero)
    {
        return 0
    }
}


//------------------------------------------------------------------------------
// The same, with 0 meaning the calling thread
//------------------------------------------------------------------------------
fnc FindThreadOrSelf(EE a0)                             // id
{
    if (a0 == zero)
    {
        lui t0, $8001
        lw v0, :K.Current(t0)
        return v0
    }

    call FindThread(a0)
}


//------------------------------------------------------------------------------
fnc CreateThread(EE a0)                                 // param
{
    lw t0, $14(a0)
    sltiu t1, t0, 128
    if (t1 == zero)
    {
        return -1
    }

    setreg t2, $80020300
    addiu v0, zero, 1

    CreateThread.scan:
        lw t1, :Th.State(t2)
        beq t1, zero, :CreateThread.found
        sltiu t1, v0, 255

        addiu v0, v0, 1
        bne t1, zero, :CreateThread.scan
        addiu t2, t2, $300

    return -1

    CreateThread.found:
        addiu t1, zero, $10

        sw t1, :Th.State(t2)
        sw v0, :Th.Id(t2)
        sw t0, :Th.InitPriority(t2)
        sw t0, :Th.Priority(t2)

        lw t1, $4(a0)
        sw t1, :Th.Func(t2)
        lw t1, $8(a0)
        sw t1, :Th.Stack(t2)
        lw t1, $c(a0)
        sw t1, :Th.StackSize(t2)
        lw t1, $10(a0)

        sw t1, :Th.Gp(t2)
        sw zero, :Th.Attr(t2)
        sw zero, :Th.Option(t2)
        sw zero, :Th.Wakeups(t2)
        sw zero, :Th.WaitType(t2)
        sw zero, :Th.WaitId(t2)
}


//------------------------------------------------------------------------------
// Fresh registers for a thread: entry, stack top, gp, status
//------------------------------------------------------------------------------
fnc InitContext(EE a0, EE a1, EE a2, EE a3)             // thread, entry, stack, gp
{
    addiu t0, a0, $2b0
    daddu t1, a0, zero

    InitContext.clear:
        addiu t1, t1, $10
        bne t1, t0, :InitContext.clear
        sq zero, -$10(t1)

    sw a1, :Ctx.Epc(a0)
    srl a2, a2, 4
    sll a2, a2, 4
    sd a2, $1d0(a0)
    sd a2, $1e0(a0)
    sd a3, $1c0(a0)

    setreg t0, $70030c13                    // user mode, interrupts on
    sw t0, :Ctx.Status(a0)
}


//------------------------------------------------------------------------------
fnc StartThread(EE a0, EE a1) \s0,s1                    // id, arg
{
    s1 = a1
    call FindThread(a0)
    if (v0 == zero)
    {
        return -1
    }

    s0 = v0
    lw t0, :Th.State(s0)
    if (t0 != $10)
    {
        return -1
    }

    lw t0, :Th.Stack(s0)
    lw t1, :Th.StackSize(s0)
    addu a2, t0, t1
    addiu a2, a2, -$20
    lw a1, :Th.Func(s0)
    lw a3, :Th.Gp(s0)
    call InitContext(s0, a1, a2, a3)
    sd s1, $40(s0)
    lui t0, $8001
    lw t0, :K.RootFunc(t0)
    sd t0, $1f0(s0)                         // returning from the thread function lands here
    lw t0, :Th.InitPriority(s0)
    sw t0, :Th.Priority(s0)
    sw zero, :Th.Wakeups(s0)
    call MakeReady(s0)
    lw v0, :Th.Id(s0)
}


//==============================================================================
// Stopping and deleting
//==============================================================================

//------------------------------------------------------------------------------
// Takes a thread out of whatever it is in: ready queue or semaphore queue
//------------------------------------------------------------------------------
fnc DetachThread(EE a0) \s0                             // thread
{
    s0 = a0
    lw t0, :Th.State(s0)
    sltiu t1, t0, 3
    if (t1 != zero)
    {
        call RemoveReady(s0)
        return 0
    }

    lw t0, :Th.WaitType(s0)
    if (t0 == 2)
    {
        lw t0, :Th.WaitId(s0)
        sll t0, t0, 6
        setreg t1, $80014000
        addu t0, t0, t1
        lw t1, :Sema.Waiting(t0)
        addiu t1, t1, -1
        sw t1, :Sema.Waiting(t0)
        addiu a0, t0, :Sema.Queue
        call QueueRemove(a0, s0)
    }
}


//------------------------------------------------------------------------------
fnc StopThread(EE a0) \s0                               // thread
{
    s0 = a0
    call DetachThread(s0)
    addiu t0, zero, $10

    sw t0, :Th.State(s0)
    sw zero, :Th.WaitType(s0)
    sw zero, :Th.WaitId(s0)
    sw zero, :Th.Wakeups(s0)
}


//------------------------------------------------------------------------------
fnc ExitThread(void)
{
    lui t0, $8001
    lw a0, :K.Current(t0)
    call StopThread(a0)
}


//------------------------------------------------------------------------------
fnc ExitDeleteThread(void) \s0
{
    lui t0, $8001
    lw s0, :K.Current(t0)
    call StopThread(s0)
    sw zero, :Th.State(s0)
}


//------------------------------------------------------------------------------
fnc TerminateThread(EE a0) \s0                          // id
{
    s0 = a0
    call FindThread(a0)
    if (v0 == zero)
    {
        return -1
    }

    lui t0, $8001
    lw t0, :K.Current(t0)
    if (t0 == v0)
    {
        return -1
    }

    lw t0, :Th.State(v0)
    if (t0 == $10)
    {
        return -1
    }

    call StopThread(v0)
    return s0
}


//------------------------------------------------------------------------------
fnc DeleteThread(EE a0) \s0                             // id
{
    s0 = a0
    call FindThread(a0)
    if (v0 == zero)
    {
        return -1
    }

    lw t0, :Th.State(v0)
    if (t0 != $10)
    {
        return -1
    }

    sw zero, :Th.State(v0)
    return s0
}


//==============================================================================
// Priority
//==============================================================================

//------------------------------------------------------------------------------
// Returns the old priority
//------------------------------------------------------------------------------
fnc ChangeThreadPriority(EE a0, EE a1) \s0,s1,s2        // id, priority
{
    s1 = a1
    sltiu t0, a1, 128
    if (t0 == zero)
    {
        return -1
    }

    call FindThreadOrSelf(a0)
    if (v0 == zero)
    {
        return -1
    }

    s0 = v0
    lw t0, :Th.State(s0)
    if (t0 == $10)
    {
        return -1
    }

    lw s2, :Th.Priority(s0)
    sltiu t1, t0, 3
    if (t1 != zero)
    {
        call RemoveReady(s0)
        sw s1, :Th.Priority(s0)
        call MakeReady(s0)
    }
    else
    {
        sw s1, :Th.Priority(s0)
    }

    return s2
}


//------------------------------------------------------------------------------
fnc RotateThreadReadyQueue(EE a0) \s0,s1                // priority
{
    s0 = a0
    sltiu t0, a0, 128
    if (t0 == zero)
    {
        return -1
    }

    sll t0, a0, 3
    lui t1, $8001
    addu t0, t0, t1
    lw s1, :K.Queues(t0)
    if (s1 != zero)
    {
        call RemoveReady(s1)
        call MakeReady(s1)
    }

    return s0
}


//==============================================================================
// Waiting, waking and suspending
//==============================================================================

//------------------------------------------------------------------------------
// Ends a wait: ready, or just suspended if it was both. result = what the waiting call returns
//------------------------------------------------------------------------------
fnc EndWait(EE a0, EE a1) \s0                           // thread, result
{
    s0 = a0
    sd a1, $20(s0)
    lw t0, :Th.State(s0)
    if (t0 == $c)
    {
        addiu t0, zero, 8
        sw t0, :Th.State(s0)
        sw zero, :Th.WaitType(s0)
        sw zero, :Th.WaitId(s0)
        return 0
    }

    call MakeReady(s0)
}


//------------------------------------------------------------------------------
fnc ReleaseWaitThread(EE a0) \s0,s1                     // id
{
    s1 = a0
    call FindThread(a0)
    if (v0 == zero)
    {
        return -1
    }

    s0 = v0
    lw t0, :Th.State(s0)
    andi t0, t0, 4
    if (t0 == zero)
    {
        return -1
    }

    call DetachThread(s0)
    call EndWait(s0, -1)
    return s1
}


//------------------------------------------------------------------------------
fnc GetThreadId(void)
{
    lui t0, $8001
    lw t0, :K.Current(t0)
    lw v0, :Th.Id(t0)
}


//==============================================================================
// Status
//==============================================================================

fnc ReferThreadStatus(EE a0, EE a1) \s0                 // id, info
{
    s0 = a1
    call FindThreadOrSelf(a0)
    if (v0 == zero)
    {
        return -1
    }

    lw t0, :Th.State(v0)
    if (s0 == zero)
    {
        return t0
    }

    sw t0, $0(s0)
    lw t1, :Th.Func(v0)
    sw t1, $4(s0)
    lw t1, :Th.Stack(v0)
    sw t1, $8(s0)
    lw t1, :Th.StackSize(v0)
    sw t1, $c(s0)
    lw t1, :Th.Gp(v0)
    sw t1, $10(s0)
    lw t1, :Th.InitPriority(v0)
    sw t1, $14(s0)
    lw t1, :Th.Priority(v0)
    sw t1, $18(s0)
    lw t1, :Th.Attr(v0)
    sw t1, $1c(s0)
    lw t1, :Th.Option(v0)
    sw t1, $20(s0)
    lw t1, :Th.WaitType(v0)
    sw t1, $24(s0)
    lw t1, :Th.WaitId(v0)
    sw t1, $28(s0)
    lw t1, :Th.Wakeups(v0)
    sw t1, $2c(s0)
    return t0
}


//------------------------------------------------------------------------------
// Moves the calling thread out of the ready queue
//------------------------------------------------------------------------------
fnc BlockCurrent(EE a0, EE a1) \s0,s1,s2                // type, id
{
    s1 = a0
    s2 = a1
    lui t0, $8001
    lw s0, :K.Current(t0)
    call RemoveReady(s0)
    addiu t0, zero, 4
    sw t0, :Th.State(s0)
    sw s1, :Th.WaitType(s0)
    sw s2, :Th.WaitId(s0)
    return s0
}


//------------------------------------------------------------------------------
fnc SleepThread(void)
{
    lui t0, $8001
    lw t0, :K.Current(t0)
    lw t1, :Th.Wakeups(t0)
    if (t1 != zero)
    {
        addiu t1, t1, -1
        sw t1, :Th.Wakeups(t0)
        lw v0, :Th.Id(t0)
        return v0
    }

    lui t0, $8001
    lw t0, :K.Nest(t0)
    if (t0 != zero)
    {
        return -1                           // not from a handler, see WaitSema
    }

    call BlockCurrent(1, 0)
}


//------------------------------------------------------------------------------
fnc WakeupThread(EE a0) \s0                             // id
{
    s0 = a0
    call FindThread(a0)
    if (v0 == zero)
    {
        return -1
    }

    lw t0, :Th.State(v0)
    if (t0 == $10)
    {
        return -1
    }

    lw t1, :Th.WaitType(v0)
    if (t1 == 1)
    {
        call EndWait(v0, s0)
        return s0
    }

    lw t0, :Th.Wakeups(v0)
    addiu t0, t0, 1
    sw t0, :Th.Wakeups(v0)
    return s0
}


//------------------------------------------------------------------------------
// Returns how many wakeups were pending
//------------------------------------------------------------------------------
fnc CancelWakeupThread(EE a0)                           // id
{
    call FindThreadOrSelf(a0)
    if (v0 == zero)
    {
        return -1
    }

    lw t0, :Th.Wakeups(v0)
    sw zero, :Th.Wakeups(v0)
    return t0
}


//------------------------------------------------------------------------------
fnc SuspendThread(EE a0) \s0,s1                         // id
{
    s1 = a0
    call FindThread(a0)
    if (v0 == zero)
    {
        return -1
    }

    s0 = v0
    lw t0, :Th.State(s0)
    sltiu t1, t0, 3
    if (t1 != zero)
    {
        call RemoveReady(s0)
        addiu t0, zero, 8
        sw t0, :Th.State(s0)
        return s1
    }

    if (t0 == 4)
    {
        addiu t0, zero, $c
        sw t0, :Th.State(s0)
        return s1
    }

    return -1
}


//------------------------------------------------------------------------------
fnc ResumeThread(EE a0) \s0,s1                          // id
{
    s1 = a0
    call FindThread(a0)
    if (v0 == zero)
    {
        return -1
    }

    s0 = v0
    lw t0, :Th.State(s0)
    if (t0 == 8)
    {
        call MakeReady(s0)
        return s1
    }

    if (t0 == $c)
    {
        addiu t0, zero, 4
        sw t0, :Th.State(s0)
        return s1
    }

    return -1
}


//==============================================================================
// Program startup
//==============================================================================

//------------------------------------------------------------------------------
// SetupThread(gp, stack, size, args, root): called by a program's startup code. Returns its stack pointer.
//------------------------------------------------------------------------------
fnc SetupThread(EE a0, EE a1, EE a2, EE a3) \s0         // gp, stack, size, args
{
    lui t9, $8001
    lw s0, :K.Current(t9)
    sw a0, :Th.Gp(s0)
    sw t0, :K.RootFunc(t9)
    if (a1 == -1)
    {
        setreg t1, $02000000                // the end of memory
        subu a1, t1, a2
    }

    sw a1, :Th.Stack(s0)
    sw a2, :Th.StackSize(s0)
    sw a1, :K.StackBase(t9)
    if (a3 != zero)                         // args: argc, argv[16], text
    {
        setreg t1, $80010900
        lw t2, $0(t1)
        sw t2, $0(a3)
        addiu t3, zero, 0

        SetupThread.argv:
            sll t4, t3, 2
            addu t5, t1, t4
            lw t6, $4(t5)                   // offsets inside the block
            addu t7, a3, t4
            sw zero, $4(t7)
            slt t8, t3, t2
            if (t8 != zero)
            {
                addu t6, t6, a3
                sw t6, $4(t7)
            }

            sltiu t8, t3, 15
            bne t8, zero, :SetupThread.argv
            addiu t3, t3, 1

        addiu t3, zero, $44

        SetupThread.text:
            addu t5, t1, t3
            lbu t6, $0(t5)
            addu t7, a3, t3
            addiu t3, t3, 1
            sltiu t8, t3, $144
            bne t8, zero, :SetupThread.text
            sb t6, $0(t7)
    }

    addu v0, a1, a2
    addiu v0, v0, -$40
    srl v0, v0, 4
    sll v0, v0, 4
}


//------------------------------------------------------------------------------
// A size of -1 gives the heap everything up to the main stack
//------------------------------------------------------------------------------
fnc SetupHeap(EE a0, EE a1)                             // start, size
{
    lui t0, $8001
    if (a1 == -1)
    {
        lw v0, :K.StackBase(t0)
    }
    else
    {
        addu v0, a0, a1
    }

    sw v0, :K.HeapEnd(t0)
}


//------------------------------------------------------------------------------
fnc EndOfHeap(void)
{
    lui t0, $8001
    lw v0, :K.HeapEnd(t0)
}


//==============================================================================
// First threads
//==============================================================================

fnc InitThreads(void) \s0
{
    setreg s0, $80020000                    // thread 0: idle
    setreg a2, $80073000
    call InitContext(s0, :Idle, a2, 0)
    setreg t0, $70030c03                    // kernel mode
    sw t0, :Ctx.Status(s0)
    addiu t0, zero, 128
    sw t0, :Th.Priority(s0)
    sw t0, :Th.InitPriority(s0)
    call MakeReady(s0)
    lui t0, $8001
    sw s0, :K.Current(t0)
    addiu s0, s0, $300                      // thread 1: starts the operating system from ROM
    setreg a2, $80072000
    call InitContext(s0, :StartOpSystem, a2, 0)
    setreg t0, $70030c03
    sw t0, :Ctx.Status(s0)
    addiu t0, zero, 1
    sw t0, :Th.Id(s0)
    call MakeReady(s0)
    call Reschedule()
}


//------------------------------------------------------------------------------
Idle:
    beq zero, zero, :Idle
    nop
