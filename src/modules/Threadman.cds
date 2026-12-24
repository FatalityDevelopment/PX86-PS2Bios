/*******************************************************************************
 THREADMAN - threads and what they wait for: libraries thbase, thsemap, thevent,
 thmsgbx, thfpool and thvpool

 How it works: a call goes through FromThread or FromInterrupt, which turn
 interrupts off and run the function Do.*. If the caller then has to wait, or a
 better thread is ready, FromThread gives up the processor with a system call. The
 kernel stores the registers on the thread's stack and asks Switch for the next
 thread. A thread that waits gets its result from the one that wakes it, through
 v0 in its stored registers.
 ******************************************************************************/

ModuleId:
    hexcode :ModuleId.name
    hexcode $00000102

string ModuleId.name "Multi_Thread_Manager"


//==============================================================================
// Structures
//==============================================================================

//------------------------------------------------------------------------------
// Anything with an identifier. The identifier is the address * 32 plus a number
// from 1 to 255 that changes, so that an old identifier is not taken for a new one.
//------------------------------------------------------------------------------
define Next             $00                 // ready list, or list of threads that wait for one object
define Prev             $04
define Id               $08
define Type             $0c                 // as ListIds counts them
define AllNext          $10                 // everything of this type
define AllPrev          $14

define Type.Thread      1
define Type.Sema        2
define Type.Event       3
define Type.Mbx         4
define Type.Vpl         5
define Type.Fpl         6


//------------------------------------------------------------------------------
// Thread
//------------------------------------------------------------------------------
define T.Status         $18                 // 1 runs, 2 ready, 4 waits, $10 not started
define T.Priority       $1c
define T.First          $20                 // priority it starts with
define T.WaitType       $24                 // 1 sleep, 2 delay, 3 semaphore, 4 event, 5 mailbox, 6 vpl, 7 fpl
define T.WaitId         $28
define T.Wakeups        $2c
define T.Context        $30
define T.Attr           $34
define T.Option         $38
define T.Entry          $3c
define T.Stack          $40
define T.StackSize      $44
define T.Gp             $48
define T.Object         $4c                 // what it waits for, or 0
define T.Arg1           $50
define T.Arg2           $54
define T.Arg3           $58
define T.IntSwitches    $5c                 // times an interrupt, a call of its own, or a wait or its end stopped it
define T.Switches       $60
define T.Releases       $64
define T.Timer          $68                 // timer node, N.Size bytes
define T.TimerPrev      $6c
define T.RunLow         $80                 // how long it ran, up to the last time it stopped
define T.RunHigh        $84
define T.Size           $88


//------------------------------------------------------------------------------
// Timer node, in a list sorted by time: part of a thread, or an alarm of its own
//------------------------------------------------------------------------------
define N.Low            $08
define N.High           $0c
define N.Function       $10                 // 0: a thread's delay
define N.Argument       $14
define N.Size           $18


//------------------------------------------------------------------------------
// What threads wait for
//------------------------------------------------------------------------------
define O.First          $18                 // threads that wait
define O.Last           $1c
define O.Waiting        $20
define O.Attr           $24                 // bit 0: by priority
define O.Option         $28

define Sema.Start       $2c
define Sema.Most        $30
define Sema.Count       $34

define Event.Start      $2c
define Event.Bits       $30

define Mbx.Count        $2c
define Mbx.Message      $30

define Vpl.Bytes        $2c
define Vpl.Heap         $30

define Fpl.Bytes        $2c
define Fpl.Blocks       $30
define Fpl.Free         $34
define Fpl.Memory       $38
define Fpl.Chain        $3c
define Fpl.Step         $40
define O.Size           $44


//==============================================================================
// Start
//==============================================================================

fnc Start(void) \s0
{
    setreg a0, :Lib.thbase
    jal :QueryLibrary
    nop

    if (v0 != zero)
    {
        return 1                            // there is one already: leave
    }

    addiu a0, zero, $800
    jal :CreateHeap
    addiu a1, zero, 1

    setreg t0, :Heap
    sw v0, $0(t0)
    for (s0 = 1; s0 < 7; s0++)              // the lists of everything
    {
        sll t0, s0, 3
        setreg a0, :All
        addu a0, a0, t0
        sw a0, $0(a0)
        sw a0, $4(a0)
    }

    call InitTime()
    if (v0 != zero)
    {
        return 1
    }

    call InitThreads()

    setreg a0, :Lib.thbase
    jal :RegisterLibrary
    nop

    setreg a0, :Lib.thsemap
    jal :RegisterLibrary
    nop

    setreg a0, :Lib.thevent
    jal :RegisterLibrary
    nop

    setreg a0, :Lib.thmsgbx
    jal :RegisterLibrary
    nop

    setreg a0, :Lib.thfpool
    jal :RegisterLibrary
    nop

    setreg a0, :Lib.thvpool
    jal :RegisterLibrary
    nop

    jal :CpuEnable
    nop

    return 0
}


//------------------------------------------------------------------------------
// The boot flow becomes the first thread, at priority 1 until all modules are
// started. The idle thread is ready at all times.
//------------------------------------------------------------------------------
fnc InitThreads(void) \s0
{
    call NewObject(:Type.Thread, :T.Size)
    s0 = v0
    addiu t0, zero, 1
    sw t0, :T.Status(s0)
    sw t0, :T.Priority(s0)
    addiu t0, zero, 8
    sw t0, :T.First(s0)
    lui t0, $0200
    sw t0, :T.Attr(s0)
    setreg t0, 36864                        // the kernel's boot stack
    sw t0, :T.Stack(s0)
    addiu t0, zero, $1000
    sw t0, :T.StackSize(s0)
    setreg t0, :Current
    sw s0, $0(t0)

    setreg t0, :Ready
    sw t0, $0(t0)
    sw t0, $4(t0)
    call Do.CreateThread(:IdleParam)
    srl t0, v0, 8
    sll s0, t0, 3
    lw t0, :AllNext(s0)                     // it is not in the list of threads
    lw t1, :AllPrev(s0)
    sw t0, $0(t1)
    sw t1, $4(t0)
    lw a0, :Id(s0)
    call Do.StartThread(a0, 0)
    addiu t0, zero, 127
    sw t0, :T.Priority(s0)
    call Do.CreateEvent(:FlagParam)
    setreg t0, :SystemFlag
    sw v0, $0(t0)

    setreg a0, :Switch
    jal :SetNewContext
    nop

    setreg a0, :Preempt
    jal :SetPreempt
    nop

    setreg a0, :BootEnd
    addiu a1, zero, 3
    jal :AddCallback
    addu a2, zero, zero
}

IdleParam:                                  // attributes, option, entry, stack size, priority
    hexcode $02000000
    hexcode 0
    hexcode :Idle
    hexcode $200
    hexcode 126

FlagParam:
    hexcode 2
    hexcode 0
    hexcode 0


//------------------------------------------------------------------------------
Idle:
    beq zero, zero, :Idle
    nop


//------------------------------------------------------------------------------
// Called on the boot thread when all modules are started: from here on it only
// runs when nothing else can.
//------------------------------------------------------------------------------
BootEnd:
    setreg t8, :Do.BootEnd
    beq zero, zero, :FromThread
    nop

Do.BootEnd:
    setreg t0, :Current
    lw t0, $0(t0)
    addiu t1, zero, 127
    sw t1, :T.Priority(t0)
    jr ra
    addu v0, zero, zero


//==============================================================================
// Variables
//==============================================================================

Current:                                    // the thread that runs, 0 after it deleted itself
    hexcode 0

Heap:
    hexcode 0

SystemFlag:
    hexcode 0

Serial:
    hexcode 0

HardTimer:
    hexcode 0

TimeLow:                                    // the time when the counter was last read
    hexcode 0

TimeHigh:
    hexcode 0

SwitchCount:
    hexcode 0

SwitchTime:                                 // when the running thread went on: low, high word
    hexcode 0
    hexcode 0

Interrupted:                                // 1 while an interrupt asks for a switch
    hexcode 0

Timers:                                     // timer nodes: first, last
    hexcode 0
    hexcode 0

All:                                        // first and last of each type; type 0 is not used
    addradd 52

Ready:                                      // threads that can run, best priority first
    addradd 24
    hexcode 128                             // T.Priority: after every thread


//==============================================================================
// Entry and exit
//==============================================================================

//------------------------------------------------------------------------------
// Runs t8 with the caller's a0 to a3 and interrupts off, then goes on with the
// best thread
//------------------------------------------------------------------------------
FromThread:
    addiu sp, sp, -$30
    sw ra, $28(sp)
    sw a0, $10(sp)
    sw a1, $14(sp)
    sw a2, $18(sp)
    sw a3, $1c(sp)
    jal :InInterrupt
    sw t8, $20(sp)

    bne v0, zero, :FromThread.leave
    addiu v0, zero, -100

    jal :CpuSuspend
    addiu a0, sp, $24

    lw t8, $20(sp)
    lw a0, $10(sp)
    lw a1, $14(sp)
    lw a2, $18(sp)
    jalr t8
    lw a3, $1c(sp)

    setreg t0, :Current
    lw t0, $0(t0)
    beq t0, zero, :FromThread.switch
    lw a2, $24(sp)

    lw t1, :T.Status(t0)
    addiu t2, zero, 1
    bne t1, t2, :FromThread.switch
    lw t2, :T.Priority(t0)

    setreg t1, :Ready
    lw t1, $0(t1)
    lw t1, :T.Priority(t1)
    slt t1, t1, t2
    bne t1, zero, :FromThread.switch
    sw v0, $20(sp)

    jal :CpuResume
    addu a0, a2, zero

    lw v0, $20(sp)

    FromThread.leave:
        lw ra, $28(sp)
        jr ra
        addiu sp, sp, $30

    FromThread.switch:                      // a0 = result, a2 = interrupt state to go on with
        addu a0, v0, zero
        addiu v0, zero, $20
        syscall
        beq zero, zero, :FromThread.leave
        nop


//------------------------------------------------------------------------------
// The same for interrupts, where the kernel asks Preempt at the end
//------------------------------------------------------------------------------
FromInterrupt:
    addiu sp, sp, -$30
    sw ra, $28(sp)
    sw a0, $10(sp)
    sw a1, $14(sp)
    sw a2, $18(sp)
    sw a3, $1c(sp)
    jal :InInterrupt
    sw t8, $20(sp)

    beq v0, zero, :FromThread.leave
    addiu v0, zero, -100

    jal :CpuSuspend
    addiu a0, sp, $24

    lw t8, $20(sp)
    lw a0, $10(sp)
    lw a1, $14(sp)
    lw a2, $18(sp)
    jalr t8
    lw a3, $1c(sp)

    sw v0, $20(sp)
    jal :CpuResume
    lw a0, $24(sp)

    beq zero, zero, :FromThread.leave
    lw v0, $20(sp)


//------------------------------------------------------------------------------
// Preempt(): 1 if the interrupted thread is not the one to go on with
//------------------------------------------------------------------------------
Preempt:
    setreg t0, :Current
    lw t0, $0(t0)
    addiu t2, zero, 1
    lw t1, :T.Status(t0)
    bne t1, t2, :Preempt.done
    addiu v0, zero, 1

    setreg t1, :Ready
    lw t1, $0(t1)
    lw t1, :T.Priority(t1)
    lw t2, :T.Priority(t0)
    slt v0, t1, t2

    Preempt.done:
        setreg t1, :Interrupted
        jr ra
        sw v0, $0(t1)


//------------------------------------------------------------------------------
// Switch(registers of the thread that stops): those of the thread that goes on.
// A thread that could still run becomes the first of its priority.
//------------------------------------------------------------------------------
fnc Switch(EE a0) \s0,s1
{
    setreg t0, :Current
    lw s0, $0(t0)
    addu s1, zero, zero                     // status of the thread that stops
    if (s0 != zero)
    {
        sw a0, :T.Context(s0)
        lw s1, :T.Status(s0)
        if (s1 == 1)
        {
            addiu t1, zero, 2
            sw t1, :T.Status(s0)
            setreg a1, :Ready
            jal :InsertFirst
            addu a0, s0, zero
        }

        if (s1 == $10)
        {
            sw zero, :T.Context(s0)
        }
    }

    call CountTime(s0)

    setreg t0, :Ready
    lw a0, $0(t0)
    jal :Unlink
    nop

    if (a0 != s0)
    {
        setreg t0, :SwitchCount
        lw t1, $0(t0)
        addiu t1, t1, 1
        sw t1, $0(t0)

        andi t0, s1, 3                      // it could have gone on
        beq t0, zero, :Switch.waits
        addiu t2, s0, :T.Releases

        setreg t0, :Interrupted
        lw t0, $0(t0)
        beq t0, zero, :Switch.count
        addiu t2, s0, :T.Switches

        beq zero, zero, :Switch.count
        addiu t2, s0, :T.IntSwitches

        Switch.waits:
            beq s0, zero, :Switch.counted
            nop

        Switch.count:
            lw t1, $0(t2)
            addiu t1, t1, 1
            sw t1, $0(t2)

        Switch.counted:
    }

    setreg t0, :Interrupted
    sw zero, $0(t0)

    addiu t1, zero, 1
    sw t1, :T.Status(a0)
    setreg t0, :Current
    sw a0, $0(t0)
    lw v0, :T.Context(a0)
    sw zero, :T.Context(a0)                 // a running thread has none
}


//------------------------------------------------------------------------------
// CountTime(thread that stops, or 0): adds the time since the last switch
//------------------------------------------------------------------------------
fnc CountTime(EE a0) \s0
{
    s0 = a0
    call ReadTime()
    setreg t0, :SwitchTime
    lw t1, $0(t0)
    lw t2, $4(t0)
    sw v0, $0(t0)
    sw v1, $4(t0)
    if (s0 != zero)
    {
        sltu t3, v0, t1
        subu t1, v0, t1
        subu t2, v1, t2
        subu t2, t2, t3                     // t2, t1 = time since then
        lw t3, :T.RunLow(s0)
        lw t0, :T.RunHigh(s0)
        addu t3, t3, t1
        sltu t1, t3, t1
        addu t0, t0, t2
        addu t0, t0, t1
        sw t3, :T.RunLow(s0)
        sw t0, :T.RunHigh(s0)
    }
}


//==============================================================================
// Lists. These keep a0 to a3 and use t0 to t3 only.
//==============================================================================

//------------------------------------------------------------------------------
Unlink:                                     // a0 = node
    lw t0, $0(a0)
    lw t1, $4(a0)
    sw t0, $0(t1)
    jr ra
    sw t1, $4(t0)


//------------------------------------------------------------------------------
Append:                                     // a0 = node, a1 = list: at the end
    addu t0, a1, zero

LinkBefore:                                 // a0 = node, t0 = the one after it
    lw t1, $4(t0)
    sw t0, $0(a0)
    sw t1, $4(a0)
    sw a0, $0(t1)
    jr ra
    sw a0, $4(t0)


//------------------------------------------------------------------------------
// By priority: InsertLast after those of the same priority, InsertFirst before
//------------------------------------------------------------------------------
InsertLast:                                 // a0 = thread, a1 = list
    lw t2, :T.Priority(a0)
    beq zero, zero, :InsertFirst.scan
    addiu t2, t2, 1

InsertFirst:
    lw t2, :T.Priority(a0)

    InsertFirst.scan:                       // to the first with priority t2 or more
        lw t0, $0(a1)

    InsertFirst.next:
        beq t0, a1, :LinkBefore
        nop

        lw t1, :T.Priority(t0)
        slt t1, t1, t2
        beq t1, zero, :LinkBefore
        nop

        beq zero, zero, :InsertFirst.next
        lw t0, $0(t0)


//==============================================================================
// Identifiers
//==============================================================================

//------------------------------------------------------------------------------
// Find: a0 = identifier, t9 = type; v0 = address or 0. Keeps a0 to a3.
//------------------------------------------------------------------------------
Find:
    srl v0, a0, 8
    sll v0, v0, 3
    lui t0, $0020
    sltu t0, v0, t0
    beq t0, zero, :Find.none
    nop

    beq v0, zero, :Find.none
    nop

    lw t0, :Id(v0)
    bne t0, a0, :Find.none
    lw t0, :Type(v0)

    bne t0, t9, :Find.none
    nop

    jr ra
    nop

    Find.none:
        jr ra
        addu v0, zero, zero


//------------------------------------------------------------------------------
// NewObject(type, size): cleared, with an identifier; 0 if there is no memory
//------------------------------------------------------------------------------
fnc NewObject(EE a0, EE a1) \s0,s1
{
    s0 = a0
    s1 = a1
    setreg a0, :Heap
    jal :HeapAlloc
    lw a0, $0(a0)

    if (v0 == zero)
    {
        return 0
    }

    for (t0 = 0; t0 < s1; t0 += 4)
    {
        addu t1, v0, t0
        sw zero, $0(t1)
    }

    setreg t0, :Serial
    lw t1, $0(t0)
    addiu t1, t1, 1
    sltiu t2, t1, 256
    if (t2 == zero)
    {
        addiu t1, zero, 1
    }

    sw t1, $0(t0)
    sll t2, v0, 5
    addu t2, t2, t1
    sw t2, :Id(v0)
    sw s0, :Type(v0)
    addiu t0, v0, :O.First                  // nobody waits; a thread sets these again
    sw t0, :O.First(v0)
    sw t0, :O.Last(v0)

    sll t0, s0, 3
    setreg a1, :All
    addu a1, a1, t0
    addiu a0, v0, :AllNext
    if (s0 == :Type.Thread)
    {
        sw zero, :O.First(v0)
        sw zero, :O.Last(v0)
        lw t0, $0(a1)                       // threads are listed newest first
        jal :LinkBefore
        nop
    }
    else
    {
        jal :Append
        nop
    }
}


//------------------------------------------------------------------------------
fnc DropObject(EE a0) \s0
{
    s0 = a0
    sw zero, :Id(s0)
    jal :Unlink
    addiu a0, s0, :AllNext

    setreg a0, :Heap
    lw a0, $0(a0)
    jal :HeapFree
    addu a1, s0, zero
}


//==============================================================================
// Waiting
//==============================================================================

//------------------------------------------------------------------------------
// WaitFor(object or 0, kind of wait, identifier to show): the calling thread waits.
// Returns 0, which stays the result unless Wake gives another one.
//------------------------------------------------------------------------------
fnc WaitFor(EE a0, EE a1, EE a2)
{
    setreg t0, :Current
    lw t3, $0(t0)
    addiu t0, zero, 4
    sw t0, :T.Status(t3)
    sw a1, :T.WaitType(t3)
    sw a2, :T.WaitId(t3)
    sw a0, :T.Object(t3)
    if (a0 != zero)
    {
        lw t0, :O.Waiting(a0)
        addiu t0, t0, 1
        sw t0, :O.Waiting(a0)
        addu a1, a0, zero
        call Enqueue(t3, a1)
    }

    return 0
}


//------------------------------------------------------------------------------
fnc Enqueue(EE a0, EE a1)                   // thread, object
{
    lw t0, :O.Attr(a1)
    andi t0, t0, 1
    addiu a1, a1, :O.First
    if (t0 != zero)
    {
        jal :InsertLast
        nop
    }
    else
    {
        jal :Append
        nop
    }
}


//------------------------------------------------------------------------------
// EndWait(thread): out of the lists of what it waits for
//------------------------------------------------------------------------------
fnc EndWait(EE a0) \s0
{
    s0 = a0
    lw t2, :T.Object(s0)
    if (t2 != zero)
    {
        lw t0, :O.Waiting(t2)
        addiu t0, t0, -1
        sw t0, :O.Waiting(t2)
        jal :Unlink
        nop
    }

    lw t0, :T.Timer(s0)
    if (t0 != zero)
    {
        jal :Unlink
        addiu a0, s0, :T.Timer

        sw zero, :T.Timer(s0)
    }

    sw zero, :T.Object(s0)
    sw zero, :T.WaitType(s0)
    sw zero, :T.WaitId(s0)
}


//------------------------------------------------------------------------------
// Wake(thread, result): ends its wait
//------------------------------------------------------------------------------
fnc Wake(EE a0, EE a1) \s0
{
    s0 = a0
    lw t0, :T.Context(s0)
    sw a1, $8(t0)                           // v0 of the stored registers
    call EndWait(s0)
    addiu t0, zero, 2
    sw t0, :T.Status(s0)
    setreg a1, :Ready
    jal :InsertLast
    addu a0, s0, zero
}


//------------------------------------------------------------------------------
// DeleteObject(object): whoever waits for it gets -425
//------------------------------------------------------------------------------
fnc DeleteObject(EE a0) \s0
{
    s0 = a0
    while (1)
    {
        lw a0, :O.First(s0)
        addiu t0, s0, :O.First
        if (a0 == t0)
        {
            break
        }

        addiu a1, zero, -425
        call Wake(a0, a1)
    }

    call DropObject(s0)
    return 0
}


//==============================================================================
// Threads
//==============================================================================

//------------------------------------------------------------------------------
// FindThread(identifier): address or an error; 0 is the running thread
//------------------------------------------------------------------------------
fnc FindThread(EE a0)
{
    if (a0 == zero)
    {
        setreg t0, :Current
        lw v0, $0(t0)
    }
    else
    {
        jal :Find
        addiu t9, zero, :Type.Thread

        if (v0 == zero)
        {
            addiu v0, zero, -407
        }
    }
}


//------------------------------------------------------------------------------
// FindOther(identifier): the same, but a thread may not mean itself
//------------------------------------------------------------------------------
fnc FindOther(EE a0) \s0
{
    if (a0 == zero)
    {
        return -406
    }

    call FindThread(a0)
    s0 = v0
    setreg t0, :Current
    lw t0, $0(t0)
    if (s0 == t0)
    {
        jal :InInterrupt
        nop

        if (v0 == zero)
        {
            return -406
        }
    }

    return s0
}


//------------------------------------------------------------------------------
// CreateThread(attributes, option, entry, stack size, priority)
//------------------------------------------------------------------------------
fnc Do.CreateThread(EE a0) \s0,s1,s2
{
    s0 = a0
    lw t0, $0(s0)
    setreg t1, $1ccffff7                    // attributes that do not exist
    and t0, t0, t1
    if (t0 != zero)
    {
        return -401
    }

    lw t0, $8(s0)
    andi t0, t0, 3
    if (t0 != zero)
    {
        return -402
    }

    lw t0, $10(s0)
    addiu t0, t0, -1
    sltiu t0, t0, 126
    if (t0 == zero)
    {
        return -403
    }

    lw s1, $c(s0)
    sltiu t0, s1, $130
    if (t0 != zero)
    {
        return -404
    }

    addiu s1, s1, $ff
    srl s1, s1, 8
    sll s1, s1, 8
    addiu a0, zero, 1                       // from the top of the memory
    addu a1, s1, zero
    jal :AllocMemory
    addu a2, zero, zero

    s2 = v0
    if (s2 == zero)
    {
        return -400
    }

    call NewObject(:Type.Thread, :T.Size)
    if (v0 == zero)
    {
        jal :FreeMemory
        addu a0, s2, zero

        return -400
    }

    sw s2, :T.Stack(v0)
    sw s1, :T.StackSize(v0)
    sw gp, :T.Gp(v0)
    lw t0, $0(s0)
    lw t1, $4(s0)
    lw t2, $8(s0)
    lw t3, $10(s0)
    sw t0, :T.Attr(v0)
    sw t1, :T.Option(v0)
    sw t2, :T.Entry(v0)
    sw t3, :T.First(v0)
    addiu t1, zero, $10
    sw t1, :T.Status(v0)

    lui t1, $0010                           // filled, to see later how much was used
    and t0, t0, t1
    if (t0 == zero)
    {
        addiu t2, zero, -1
        addu t1, s2, s1

        Do.CreateThread.fill:
            addiu t1, t1, -4
            bne t1, s2, :Do.CreateThread.fill
            sw t2, $0(t1)
    }

    lw v0, :Id(v0)
}


//------------------------------------------------------------------------------
fnc Do.DeleteThread(EE a0) \s0
{
    if (a0 == zero)
    {
        return -406
    }

    call FindThread(a0)
    if (v0 < 0)
    {
        return v0
    }

    s0 = v0
    lw t0, :T.Status(s0)
    if (t0 != $10)
    {
        return -414
    }

    jal :FreeMemory
    lw a0, :T.Stack(s0)

    call DropObject(s0)
    return 0
}


//------------------------------------------------------------------------------
// StartThread(identifier, argument)
//------------------------------------------------------------------------------
fnc Do.StartThread(EE a0, EE a1) \s0,s1
{
    s1 = a1
    call FindSleeper(a0)
    if (v0 < 0)
    {
        return v0
    }

    lw t0, :T.Stack(v0)
    lw t1, :T.StackSize(v0)
    addu a3, t0, t1
    addu a0, v0, zero
    addu a1, s1, zero
    jal :Launch
    addu a2, zero, zero

    return 0
}


//------------------------------------------------------------------------------
// StartThreadArgs(identifier, number of bytes, address): the thread gets the number
// and the address of a copy on its stack
//------------------------------------------------------------------------------
fnc Do.StartThreadArgs(EE a0, EE a1, EE a2) \s0,s1,s2
{
    s1 = a1
    s2 = a2
    call FindSleeper(a0)
    if (v0 < 0)
    {
        return v0
    }

    lw t0, :T.Stack(v0)
    lw t1, :T.StackSize(v0)
    addu a3, t0, t1
    addiu t0, s1, 15
    srl t0, t0, 3
    sll t0, t0, 3
    subu a3, a3, t0
    if (s2 != zero)
    {
        for (t0 = 0; t0 < s1; t0++)
        {
            addu t1, s2, t0
            lbu t1, $0(t1)
            addu t2, a3, t0
            sb t1, $0(t2)
        }
    }

    addu a0, v0, zero
    addu a1, s1, zero
    jal :Launch
    addu a2, a3, zero

    return 0
}


//------------------------------------------------------------------------------
fnc FindSleeper(EE a0)                      // a thread that is not started, or an error
{
    if (a0 == zero)
    {
        return -406
    }

    call FindThread(a0)
    if (v0 > 0)
    {
        lw t0, :T.Status(v0)
        if (t0 != $10)
        {
            return -414
        }
    }
}


//------------------------------------------------------------------------------
// Launch(thread, a0, a1, end of its stack): makes the registers it starts with
//------------------------------------------------------------------------------
fnc Launch(EE a0, EE a1, EE a2, EE a3)
{
    lw t0, :T.Attr(a0)
    lui t1, $0020                           // a cleared stack is asked for
    and t0, t0, t1
    if (t0 != zero)
    {
        lw t0, :T.Stack(a0)
        while (t0 != a3)
        {
            sw zero, $0(t0)
            addiu t0, t0, 4
        }
    }

    addiu a3, a3, -$20
    addiu t0, a3, -$b8
    addiu t1, zero, $94

    Launch.clear:
        addu t2, t0, t1
        sw zero, $0(t2)
        bne t1, zero, :Launch.clear
        addiu t1, t1, -4

    addiu t1, zero, -2
    sw t1, $0(t0)
    sw a1, $10(t0)
    sw a2, $14(t0)
    lw t1, :T.Gp(a0)
    sw t1, $70(t0)
    sw a3, $74(t0)
    sw a3, $78(t0)
    setreg t1, :ExitThread                  // where the thread returns to
    sw t1, $7c(t0)
    addiu t1, zero, $404                    // interrupts on
    sw t1, $88(t0)
    lw t1, :T.Entry(a0)
    sw t1, $8c(t0)
    addiu t1, zero, 1
    sw t1, $90(t0)
    sw t0, :T.Context(a0)

    lw t0, :T.First(a0)
    sw t0, :T.Priority(a0)
    sw zero, :T.Wakeups(a0)
    addiu t0, zero, 2
    sw t0, :T.Status(a0)
    setreg a1, :Ready
    jal :InsertLast
    nop
}


//------------------------------------------------------------------------------
fnc Do.ExitThread(void)
{
    setreg t0, :Current
    lw t0, $0(t0)
    addiu t1, zero, $10
    sw t1, :T.Status(t0)
    return 0
}


//------------------------------------------------------------------------------
// The stack is only given back here; nothing takes it before the switch
//------------------------------------------------------------------------------
fnc Do.ExitDeleteThread(void) \s0
{
    setreg t0, :Current
    lw s0, $0(t0)
    sw zero, $0(t0)
    jal :FreeMemory
    lw a0, :T.Stack(s0)

    call DropObject(s0)
    return 0
}


//------------------------------------------------------------------------------
fnc Do.TerminateThread(EE a0) \s0
{
    call FindOther(a0)
    if (v0 < 0)
    {
        return v0
    }

    s0 = v0
    lw t0, :T.Status(s0)
    if (t0 == $10)
    {
        return -413
    }

    if (t0 == 2)
    {
        jal :Unlink
        addu a0, s0, zero
    }

    call EndWait(s0)
    addiu t0, zero, $10
    sw t0, :T.Status(s0)
    sw zero, :T.Context(s0)
    return 0
}


//------------------------------------------------------------------------------
// ChangePriority(identifier, priority); 0 is the priority of the running thread
//------------------------------------------------------------------------------
fnc Do.ChangePriority(EE a0, EE a1) \s0,s1
{
    s1 = a1
    if (s1 == zero)
    {
        setreg t0, :Current
        lw t0, $0(t0)
        lw s1, :T.Priority(t0)
    }

    addiu t0, s1, -1
    sltiu t0, t0, 126
    if (t0 == zero)
    {
        return -403
    }

    call FindThread(a0)
    if (v0 < 0)
    {
        return v0
    }

    s0 = v0
    lw t0, :T.Status(s0)
    if (t0 == $10)
    {
        return -413
    }

    sw s1, :T.Priority(s0)
    if (t0 == 1)                            // the running thread goes behind its new equals
    {
        addiu t1, zero, 2
        sw t1, :T.Status(s0)
        setreg a1, :Ready
        jal :InsertLast
        addu a0, s0, zero

        return 0
    }

    if (t0 == 2)
    {
        jal :Unlink
        addu a0, s0, zero

        setreg a1, :Ready
        jal :InsertLast
        nop
    }

    if (t0 == 4)
    {
        lw s1, :T.Object(s0)
        if (s1 != zero)
        {
            lw t0, :O.Attr(s1)
            andi t0, t0, 1
            if (t0 != zero)
            {
                jal :Unlink
                addu a0, s0, zero

                call Enqueue(s0, s1)
            }
        }
    }

    return 0
}


//------------------------------------------------------------------------------
// RotateReady(priority): the first thread of this priority becomes the last one
//------------------------------------------------------------------------------
fnc Do.RotateReady(EE a0)
{
    setreg t3, :Current
    lw t3, $0(t3)
    if (a0 == zero)
    {
        lw a0, :T.Priority(t3)
    }

    addiu t0, a0, -1
    sltiu t0, t0, 126
    if (t0 == zero)
    {
        return -403
    }

    setreg a1, :Ready
    lw t0, :T.Priority(t3)
    lw t1, :T.Status(t3)
    if (t0 == a0)
    {
        if (t1 == 1)
        {
            addiu t0, zero, 2
            sw t0, :T.Status(t3)
            jal :InsertLast
            addu a0, t3, zero

            return 0
        }
    }

    lw t0, $0(a1)
    while (t0 != a1)
    {
        lw t1, :T.Priority(t0)
        if (t1 == a0)
        {
            jal :Unlink
            addu a0, t0, zero

            jal :InsertLast
            nop

            break
        }

        lw t0, $0(t0)
    }

    return 0
}


//------------------------------------------------------------------------------
fnc Do.ReleaseWait(EE a0) \s0
{
    call FindOther(a0)
    if (v0 < 0)
    {
        return v0
    }

    s0 = v0
    lw t0, :T.Status(s0)
    if (t0 != 4)
    {
        return -416
    }

    addiu a1, zero, -418
    call Wake(s0, a1)
    return 0
}


//------------------------------------------------------------------------------
fnc Do.GetThreadId(void)
{
    setreg t0, :Current
    lw t0, $0(t0)
    lw v0, :Id(t0)
}


//------------------------------------------------------------------------------
fnc Do.GetPriority(void)
{
    setreg t0, :Current
    lw t0, $0(t0)
    lw v0, :T.Priority(t0)
}


//------------------------------------------------------------------------------
// CheckStack(): bytes left for the caller; its stack ended $30 above FromThread's
//------------------------------------------------------------------------------
Do.CheckStack:
    setreg t0, :Current
    lw t0, $0(t0)
    lw t0, :T.Stack(t0)
    addiu v0, sp, $30
    jr ra
    subu v0, v0, t0


//------------------------------------------------------------------------------
// StackFree(identifier): bytes of the stack that were never written
//------------------------------------------------------------------------------
fnc Do.StackFree(EE a0)
{
    call FindThread(a0)
    if (v0 < 0)
    {
        return v0
    }

    lw t0, :T.Stack(v0)
    lw t1, :T.StackSize(v0)
    addiu t2, zero, -1
    addu t1, t0, t1
    addu v0, zero, zero
    while (t0 != t1)
    {
        lw t3, $0(t0)
        if (t3 != t2)
        {
            break
        }

        addiu v0, v0, 4
        addiu t0, t0, 4
    }
}


//==============================================================================
// Sleeping
//==============================================================================

fnc Do.Sleep(void)
{
    setreg t0, :Current
    lw t0, $0(t0)
    lw t1, :T.Wakeups(t0)
    if (t1 != zero)
    {
        addiu t1, t1, -1
        sw t1, :T.Wakeups(t0)
        return 0
    }

    call WaitFor(0, 1, 0)
}


//------------------------------------------------------------------------------
fnc Do.Wakeup(EE a0)
{
    call FindOther(a0)
    if (v0 < 0)
    {
        return v0
    }

    lw t0, :T.Status(v0)
    if (t0 == $10)
    {
        return -413
    }

    lw t0, :T.WaitType(v0)
    if (t0 == 1)
    {
        call Wake(v0, 0)
    }
    else
    {
        lw t0, :T.Wakeups(v0)
        addiu t0, t0, 1
        sw t0, :T.Wakeups(v0)
    }

    return 0
}


//------------------------------------------------------------------------------
fnc Do.CancelWakeup(EE a0)                  // how many were left
{
    call FindThread(a0)
    if (v0 < 0)
    {
        return v0
    }

    addu t0, v0, zero
    lw v0, :T.Wakeups(t0)
    sw zero, :T.Wakeups(t0)
}


//==============================================================================
// Information
//==============================================================================

iReferThread:
    bne a0, zero, :iReferThread.other
    nop

    jr ra
    addiu v0, zero, -406

    iReferThread.other:
        setreg t8, :Do.ReferThread
        beq zero, zero, :FromInterrupt
        nop


//------------------------------------------------------------------------------
// ReferThread(identifier, where to): 17 words
//------------------------------------------------------------------------------
fnc Do.ReferThread(EE a0, EE a1)
{
    call FindThread(a0)
    if (v0 < 0)
    {
        return v0
    }

    lw t0, :T.Attr(v0)
    lw t1, :T.Option(v0)
    lw t2, :T.Status(v0)
    lw t3, :T.Entry(v0)
    sw t0, $00(a1)
    sw t1, $04(a1)
    sw t2, $08(a1)
    sw t3, $0c(a1)
    lw t0, :T.Stack(v0)
    lw t1, :T.StackSize(v0)
    lw t2, :T.Gp(v0)
    lw t3, :T.First(v0)
    sw t0, $10(a1)
    sw t1, $14(a1)
    sw t2, $18(a1)
    sw t3, $1c(a1)
    lw t0, :T.Priority(v0)
    lw t1, :T.WaitType(v0)
    lw t2, :T.WaitId(v0)
    lw t3, :T.Wakeups(v0)
    sw t0, $20(a1)
    sw t1, $24(a1)
    sw t2, $28(a1)
    sw t3, $2c(a1)
    lw t0, :T.Context(v0)
    sw t0, $30(a1)
    sw zero, $34(a1)
    sw zero, $38(a1)
    sw zero, $3c(a1)
    sw zero, $40(a1)
    return 0
}


//------------------------------------------------------------------------------
// ReferRun(identifier, where to, room): 11 words
//------------------------------------------------------------------------------
fnc Do.ReferRun(EE a0, EE a1, EE a2)
{
    call FindThread(a0)
    if (v0 < 0)
    {
        return v0
    }

    sltiu t0, a2, 44
    if (t0 != zero)
    {
        return -432
    }

    lw t0, :T.Status(v0)
    lw t1, :T.Priority(v0)
    lw t2, :T.WaitType(v0)
    lw t3, :T.WaitId(v0)
    sw t0, $00(a1)
    sw t1, $04(a1)
    sw t2, $08(a1)
    sw t3, $0c(a1)
    lw t0, :T.Wakeups(v0)
    lw t1, :T.Context(v0)
    sw t0, $10(a1)
    sw t1, $14(a1)
    lw t0, :T.RunLow(v0)
    lw t1, :T.RunHigh(v0)
    sw t0, $18(a1)
    sw t1, $1c(a1)
    lw t0, :T.IntSwitches(v0)
    lw t1, :T.Switches(v0)
    lw t2, :T.Releases(v0)
    sw t0, $20(a1)
    sw t1, $24(a1)
    sw t2, $28(a1)
    return 0
}


//------------------------------------------------------------------------------
// ReferSystem(where to, room), from a thread or an interrupt: status (0 a thread
// runs, 3 interrupts are off, 4 in an interrupt), timer width, idle time and kernel
// time, times out of idle, thread switches, 8 reserved words. Nobody counts the two
// times and the way out of idle: they stay 0. The reserved words are cleared as far
// as there is room, the ones before them always take 32 bytes.
//------------------------------------------------------------------------------
fnc ReferSystem(EE a0, EE a1) \s0,s1,s2
{
    s0 = a0
    s1 = a1
    sltiu t0, s1, 28
    if (t0 != zero)
    {
        return -1
    }

    addiu sp, sp, -$8
    jal :CpuSuspend
    addiu a0, sp, $10

    s2 = v0
    jal :InInterrupt
    nop

    addu t2, zero, zero
    if (s2 != zero)
    {
        addiu t2, zero, 3
    }

    if (v0 != zero)
    {
        addiu t2, zero, 4
    }

    sw t2, $00(s0)
    addiu t0, zero, 32
    sw t0, $04(s0)
    sw zero, $08(s0)
    sw zero, $0c(s0)
    sw zero, $10(s0)
    sw zero, $14(s0)
    sw zero, $18(s0)
    setreg t0, :SwitchCount
    lw t1, $0(t0)
    sw t1, $1c(s0)
    for (t0 = 32; t0 < s1; t0++)
    {
        addu t1, s0, t0
        sb zero, $0(t1)
    }

    jal :CpuResume
    lw a0, $10(sp)

    addiu sp, sp, $8
    return 0
}


//------------------------------------------------------------------------------
// ListIds(type, where to, room, total or 0): number stored. Types 7 to 9 are the
// threads that sleep, that delay and that are not started.
//------------------------------------------------------------------------------
fnc Do.ListIds(EE a0, EE a1, EE a2, EE a3) \s0,s1
{
    addiu t0, a0, -1
    sltiu t0, t0, 9
    if (t0 == zero)
    {
        return -431
    }

    addu t9, a0, zero
    sltiu t0, a0, 7
    if (t0 == zero)
    {
        addiu a0, zero, :Type.Thread
    }

    sll t0, a0, 3
    setreg s0, :All
    addu s0, s0, t0
    s1 = 0                                  // total
    addu v0, zero, zero
    lw t0, $0(s0)
    while (t0 != s0)
    {
        addiu t1, t0, -$10                     // AllNext
        if (t9 == 7)
        {
            lw t2, :T.WaitType(t1)
            bne t2, a0, :Do.ListIds.next
            nop
        }

        if (t9 == 8)
        {
            lw t2, :T.WaitType(t1)
            addiu t3, zero, 2
            bne t2, t3, :Do.ListIds.next
            nop
        }

        if (t9 == 9)
        {
            lw t2, :T.Status(t1)
            addiu t3, zero, $10
            bne t2, t3, :Do.ListIds.next
            nop
        }

        addiu s1, s1, 1
        slt t2, v0, a2
        beq t2, zero, :Do.ListIds.next
        lw t2, :Id(t1)

        sll t3, v0, 2
        addu t3, t3, a1
        sw t2, $0(t3)
        addiu v0, v0, 1

        Do.ListIds.next:
            lw t0, $0(t0)
    }

    if (a3 != zero)
    {
        sw s1, $0(a3)
    }
}


//------------------------------------------------------------------------------
// Stopping the dispatch and suspending threads: they have numbers,
// but the answer is always -1
//------------------------------------------------------------------------------
NotThere:
    jr ra
    addiu v0, zero, -1


//------------------------------------------------------------------------------
GetSystemFlag:
    setreg v0, :SystemFlag
    jr ra
    lw v0, $0(v0)


//------------------------------------------------------------------------------
GetData:
    setreg v0, :Current
    jr ra
    nop


//------------------------------------------------------------------------------
Nothing:
    jr ra
    addu v0, zero, zero


//==============================================================================
// Time: a hardware timer counts 36864000 a second and never stops
//==============================================================================

fnc InitTime(void) \s0
{
    setreg t0, :Timers
    sw t0, $0(t0)
    sw t0, $4(t0)
    addiu a0, zero, 1
    addiu a1, zero, 32
    jal :AllocHardTimer
    addiu a2, zero, 1

    if (v0 <= 0)
    {
        return 1
    }

    s0 = v0
    setreg t0, :HardTimer
    sw s0, $0(t0)
    jal :SetTimerMode
    addu a1, zero, zero

    addu a0, s0, zero
    jal :SetTimerCounter
    addu a1, zero, zero

    addu a0, s0, zero
    jal :SetTimerMode                       // interrupts at the compare value and at the overflow
    addiu a1, zero, $70

    jal :GetTimerIrq
    addu a0, s0, zero

    s0 = v0
    addu a0, s0, zero
    addiu a1, zero, 1
    setreg a2, :OnTime
    jal :RegisterIrq
    addu a3, zero, zero

    call SetNextTime()
    jal :EnableIrq
    addu a0, s0, zero

    return 0
}


//------------------------------------------------------------------------------
// ReadTime(): v0 = low, v1 = high word. The interrupt comes at least every 29
// seconds, so no overflow is missed.
//------------------------------------------------------------------------------
fnc ReadTime(void)
{
    setreg a0, :HardTimer
    jal :GetTimerCounter
    lw a0, $0(a0)

    setreg t0, :TimeLow
    lw t1, $0(t0)
    lw v1, $4(t0)
    sltu t1, v0, t1
    addu v1, v1, t1
    sw v0, $0(t0)
    sw v1, $4(t0)
}


//------------------------------------------------------------------------------
// Has the interrupt come at the first node's time, but no earlier than in 14 us
//------------------------------------------------------------------------------
fnc SetNextTime(void) \s0
{
    SetNextTime.again:
        call ReadTime()
        setreg t0, :Timers
        lw t1, $0(t0)
        lui t2, $4000
        if (t1 != t0)
        {
            lw t3, :N.Low(t1)
            lw t4, :N.High(t1)
            sltu t5, t3, v0
            subu t3, t3, v0
            subu t4, t4, v1
            subu t4, t4, t5                 // t4, t3 = time left
            if (t4 < 0)
            {
                addu t2, zero, zero
            }

            if (t4 == zero)
            {
                sltu t5, t3, t2
                if (t5 != zero)
                {
                    addu t2, t3, zero
                }
            }

            sltiu t5, t2, $200
            if (t5 != zero)
            {
                addiu t2, zero, $200
            }
        }

        addu s0, v0, t2
        setreg a0, :HardTimer
        lw a0, $0(a0)
        jal :SetTimerCompare
        addu a1, s0, zero

        setreg a0, :HardTimer
        jal :GetTimerCounter
        lw a0, $0(a0)

        subu t0, v0, s0
        bgez t0, :SetNextTime.again         // it passed meanwhile
        nop
}


//------------------------------------------------------------------------------
// AddTimer(node, low, high): into the list, by time
//------------------------------------------------------------------------------
fnc AddTimer(EE a0, EE a1, EE a2)
{
    sw a1, :N.Low(a0)
    sw a2, :N.High(a0)
    setreg t3, :Timers
    lw t0, $0(t3)
    while (t0 != t3)
    {
        lw t1, :N.High(t0)
        if (t1 == a2)
        {
            lw t1, :N.Low(t0)
            sltu t1, a1, t1
        }
        else
        {
            sltu t1, a2, t1
        }

        if (t1 != zero)
        {
            break
        }

        lw t0, $0(t0)
    }

    jal :LinkBefore
    nop
}


//------------------------------------------------------------------------------
// Interrupt: ends delays and calls alarm functions whose time has come
//------------------------------------------------------------------------------
fnc OnTime(EE a0) \s0
{
    setreg a0, :HardTimer
    jal :GetTimerStatus                     // clears the flags
    lw a0, $0(a0)

    while (1)
    {
        call ReadTime()
        setreg t0, :Timers
        lw s0, $0(t0)
        if (s0 == t0)
        {
            break
        }

        lw t0, :N.Low(s0)
        lw t1, :N.High(s0)
        sltu t2, v0, t0
        subu t1, v1, t1
        subu t1, t1, t2
        if (t1 < 0)
        {
            break
        }

        lw t0, :N.Function(s0)
        if (t0 == zero)
        {
            addiu a0, s0, -$68                  // T.Timer
            call Wake(a0, 0)
        }
        else
        {
            jal :Unlink
            addu a0, s0, zero

            lw t0, :N.Function(s0)
            jalr t0
            lw a0, :N.Argument(s0)

            if (v0 == zero)
            {
                setreg a0, :Heap
                lw a0, $0(a0)
                jal :HeapFree
                addu a1, s0, zero
            }
            else
            {
                lw a1, :N.Low(s0)
                lw a2, :N.High(s0)
                addu a1, a1, v0
                sltu t0, a1, v0
                addu a2, a2, t0
                call NotSooner()
                call AddTimer(s0, a1, a2)
            }
        }
    }

    call SetNextTime()
    return 1
}


//------------------------------------------------------------------------------
// GetSystemTime(where to): low word, high word
//------------------------------------------------------------------------------
fnc GetSystemTime(EE a0) \s0
{
    s0 = a0
    addiu sp, sp, -$8
    jal :CpuSuspend
    addiu a0, sp, $10

    call ReadTime()
    sw v0, $0(s0)
    sw v1, $4(s0)
    jal :CpuResume
    lw a0, $10(sp)

    addiu sp, sp, $8
    return 0
}


//------------------------------------------------------------------------------
fnc GetTimeLow(void)
{
    setreg a0, :HardTimer
    jal :GetTimerCounter
    lw a0, $0(a0)
}


//------------------------------------------------------------------------------
// ToClock(microseconds, where to): times 4608 / 125. Uses t0 to t4 and v0.
//------------------------------------------------------------------------------
ToClock:
    addiu t0, zero, 4608
    multu a0, t0
    mfhi t1
    mflo t0
    addiu t4, zero, 125
    divu t1, t4                             // 64 bits by 125, in halves
    mflo t2
    mfhi t1
    sw t2, $4(a1)
    sll t1, t1, 16
    srl t3, t0, 16
    or t1, t1, t3
    divu t1, t4
    mflo t2
    mfhi t1
    sll t2, t2, 16
    sll t1, t1, 16
    andi t3, t0, $ffff
    or t1, t1, t3
    divu t1, t4
    mflo t3
    or t2, t2, t3
    sw t2, $0(a1)
    jr ra
    addu v0, zero, zero


//------------------------------------------------------------------------------
// FromClock(time, seconds, microseconds): where to store the two
//------------------------------------------------------------------------------
FromClock:
    lw t0, $0(a0)
    lw t1, $4(a0)
    setreg t4, 36864000
    divu t1, t4
    mfhi t1                                 // more seconds than fit in a word are lost
    addiu t5, zero, 32

    FromClock.bit:
        srl t2, t0, 31                      // t1, t0 / t4: one bit at a time
        sll t0, t0, 1
        sll t1, t1, 1
        or t1, t1, t2
        sltu t2, t1, t4
        bne t2, zero, :FromClock.next
        addiu t5, t5, -1

        subu t1, t1, t4
        ori t0, t0, 1

    FromClock.next:
        bne t5, zero, :FromClock.bit
        nop

    sw t0, $0(a1)
    addiu t2, zero, 125                     // the rest * 125 / 4608 = / 512 / 9
    multu t1, t2
    mfhi t1
    mflo t0
    sll t1, t1, 23
    srl t0, t0, 9
    or t0, t0, t1
    addiu t2, zero, 9
    divu t0, t2
    mflo t0
    sw t0, $0(a2)
    jr ra
    addu v0, zero, zero


//------------------------------------------------------------------------------
fnc Do.Delay(EE a0) \s0,s1
{
    s0 = a0
    addiu sp, sp, -$8
    jal :ToClock
    addiu a1, sp, $10

    call AfterNow()
    addiu sp, sp, $8
    setreg t0, :Current
    lw s1, $0(t0)
    addiu a0, s1, :T.Timer
    call AddTimer(a0, a1, a2)
    addu a2, s0, zero
    call WaitFor(0, 2, a2)
    call SetNextTime()
    return 0
}


//------------------------------------------------------------------------------
// AfterNow: a1 = address of a time; a1, a2 = now + that time
//------------------------------------------------------------------------------
fnc AfterNow(void) \s0
{
    s0 = a1
    call ReadTime()
    lw a1, $0(s0)
    lw a2, $4(s0)
    addu a1, a1, v0
    sltu t0, a1, v0
    addu a2, a2, v1
    addu a2, a2, t0
    call NotSooner()
}


//------------------------------------------------------------------------------
// NotSooner: a1, a2 = that time, or 200 us from now if it comes before. So threads
// of lower priority get their turn even when one only waits for moments.
//------------------------------------------------------------------------------
fnc NotSooner(void) \s0,s1
{
    s0 = a1
    s1 = a2
    call ReadTime()
    a1 = s0
    a2 = s1
    addiu t0, v0, 7373
    sltu t1, t0, v0
    addu t1, v1, t1                         // t1, t0 = the first time allowed
    subu t2, a2, t1
    if (t2 == zero)
    {
        sltu t3, a1, t0
        subu t2, t2, t3
    }

    if (t2 < 0)
    {
        addu a1, t0, zero
        addu a2, t1, zero
    }
}


//------------------------------------------------------------------------------
// SetAlarm(time, function, argument): function(argument) returns the time to the
// next call, or 0. Only one alarm may have the same function and argument.
//------------------------------------------------------------------------------
fnc Do.SetAlarm(EE a0, EE a1, EE a2) \s0,s1,s2
{
    s0 = a0
    s1 = a1
    s2 = a2
    addu a0, s1, zero
    jal :FindAlarm
    addu a1, s2, zero

    if (v0 != zero)
    {
        return -104
    }

    setreg a0, :Heap
    lw a0, $0(a0)
    jal :HeapAlloc
    addiu a1, zero, :N.Size

    if (v0 == zero)
    {
        return -400
    }

    sw s1, :N.Function(v0)
    sw s2, :N.Argument(v0)
    s1 = v0
    addu a1, s0, zero
    call AfterNow()
    call AddTimer(s1, a1, a2)
    call SetNextTime()
    return 0
}


//------------------------------------------------------------------------------
fnc Do.CancelAlarm(EE a0, EE a1) \s0
{
    jal :FindAlarm
    nop

    if (v0 == zero)
    {
        return -105
    }

    s0 = v0
    jal :Unlink
    addu a0, s0, zero

    setreg a0, :Heap
    lw a0, $0(a0)
    jal :HeapFree
    addu a1, s0, zero

    return 0
}


//------------------------------------------------------------------------------
FindAlarm:                                  // a0 = function, a1 = argument; v0 = node or 0
    setreg t0, :Timers
    lw v0, $0(t0)

    FindAlarm.next:
        beq v0, t0, :FindAlarm.none
        lw t1, :N.Function(v0)

        bne t1, a0, :FindAlarm.other
        lw t2, :N.Argument(v0)

        beq t1, zero, :FindAlarm.other      // a delay
        nop

        bne t2, a1, :FindAlarm.other
        nop

        jr ra
        nop

    FindAlarm.other:
        beq zero, zero, :FindAlarm.next
        lw v0, $0(v0)

    FindAlarm.none:
        jr ra
        addu v0, zero, zero


//==============================================================================
// Semaphores
//==============================================================================

fnc Do.CreateSema(EE a0) \s0                // attributes, option, first count, most
{
    s0 = a0
    lw t0, $0(s0)
    addiu t1, zero, -$102
    and t0, t0, t1
    if (t0 != zero)
    {
        return -401
    }

    call NewObject(:Type.Sema, :O.Size)
    if (v0 == zero)
    {
        return -400
    }

    lw t0, $0(s0)
    lw t1, $4(s0)
    lw t2, $8(s0)
    lw t3, $c(s0)
    sw t0, :O.Attr(v0)
    sw t1, :O.Option(v0)
    sw t2, :Sema.Start(v0)
    sw t2, :Sema.Count(v0)
    sw t3, :Sema.Most(v0)
    lw v0, :Id(v0)
}


//------------------------------------------------------------------------------
fnc Do.DeleteSema(EE a0)
{
    jal :Find
    addiu t9, zero, :Type.Sema

    if (v0 == zero)
    {
        return -408
    }

    call DeleteObject(v0)
}


//------------------------------------------------------------------------------
fnc Do.SignalSema(EE a0)
{
    jal :Find
    addiu t9, zero, :Type.Sema

    if (v0 == zero)
    {
        return -408
    }

    lw t0, :O.Waiting(v0)
    if (t0 != zero)
    {
        lw a0, :O.First(v0)
        call Wake(a0, 0)
        return 0
    }

    lw t0, :Sema.Count(v0)
    lw t1, :Sema.Most(v0)
    slt t1, t0, t1
    if (t1 == zero)
    {
        return -420
    }

    addiu t0, t0, 1
    sw t0, :Sema.Count(v0)
    return 0
}


//------------------------------------------------------------------------------
fnc Do.WaitSema(EE a0)
{
    call Do.PollSema(a0)
    if (v0 == -419)
    {
        jal :Find
        addiu t9, zero, :Type.Sema

        lw a2, :Id(v0)
        call WaitFor(v0, 3, a2)
    }
}


//------------------------------------------------------------------------------
fnc Do.PollSema(EE a0)
{
    jal :Find
    addiu t9, zero, :Type.Sema

    if (v0 == zero)
    {
        return -408
    }

    lw t0, :Sema.Count(v0)
    if (t0 <= 0)
    {
        return -419
    }

    addiu t0, t0, -1
    sw t0, :Sema.Count(v0)
    return 0
}


//------------------------------------------------------------------------------
// ReferSema(identifier, where to): attributes, option, first count, most, count,
// threads that wait
//------------------------------------------------------------------------------
fnc Do.ReferSema(EE a0, EE a1)
{
    jal :Find
    addiu t9, zero, :Type.Sema

    if (v0 == zero)
    {
        return -408
    }

    call ReferStart(v0, a1)
    lw t0, :Sema.Start(v0)
    lw t1, :Sema.Most(v0)
    lw t2, :Sema.Count(v0)
    lw t3, :O.Waiting(v0)
    sw t0, $08(a1)
    sw t1, $0c(a1)
    sw t2, $10(a1)
    sw t3, $14(a1)
    return 0
}


//------------------------------------------------------------------------------
fnc ReferStart(EE a0, EE a1)                // attributes and option; keeps v0 and a1
{
    lw t0, :O.Attr(a0)
    lw t1, :O.Option(a0)
    sw t0, $00(a1)
    sw t1, $04(a1)
}


//==============================================================================
// Event flags
//==============================================================================

fnc Do.CreateEvent(EE a0) \s0               // attributes (2: several may wait), option, bits
{
    s0 = a0
    lw t0, $0(s0)
    addiu t1, zero, -3
    and t0, t0, t1
    if (t0 != zero)
    {
        return -401
    }

    call NewObject(:Type.Event, :O.Size)
    if (v0 == zero)
    {
        return -400
    }

    lw t0, $0(s0)
    lw t1, $4(s0)
    lw t2, $8(s0)
    sw t0, :O.Attr(v0)
    sw t1, :O.Option(v0)
    sw t2, :Event.Start(v0)
    sw t2, :Event.Bits(v0)
    lw v0, :Id(v0)
}


//------------------------------------------------------------------------------
fnc Do.DeleteEvent(EE a0)
{
    jal :Find
    addiu t9, zero, :Type.Event

    if (v0 == zero)
    {
        return -409
    }

    call DeleteObject(v0)
}


//------------------------------------------------------------------------------
// SetEvent(identifier, bits): wakes everyone whose bits are there. One that asked
// to clear them takes them away from those behind it.
//------------------------------------------------------------------------------
fnc Do.SetEvent(EE a0, EE a1) \s0,s1,s2
{
    jal :Find
    addiu t9, zero, :Type.Event

    if (v0 == zero)
    {
        return -409
    }

    s0 = v0
    lw t0, :Event.Bits(s0)
    or t0, t0, a1
    sw t0, :Event.Bits(s0)
    lw s1, :O.First(s0)
    while (1)
    {
        addiu t0, s0, :O.First
        if (s1 == t0)
        {
            break
        }

        s2 = s1
        lw s1, $0(s2)
        lw a0, :Event.Bits(s0)
        lw a1, :T.Arg1(s2)
        jal :Fits
        lw a2, :T.Arg2(s2)

        if (v0 != zero)
        {
            lw t0, :T.Arg3(s2)
            if (t0 != zero)
            {
                sw a0, $0(t0)
            }

            andi t0, a2, $10
            if (t0 != zero)
            {
                sw zero, :Event.Bits(s0)
            }

            call Wake(s2, 0)
        }
    }

    return 0
}


//------------------------------------------------------------------------------
fnc Do.ClearEvent(EE a0, EE a1)             // keeps the bits given
{
    jal :Find
    addiu t9, zero, :Type.Event

    if (v0 == zero)
    {
        return -409
    }

    lw t0, :Event.Bits(v0)
    and t0, t0, a1
    sw t0, :Event.Bits(v0)
    return 0
}


//------------------------------------------------------------------------------
// WaitEvent(identifier, bits, mode, where to or 0). Mode 0: all bits, 1: one of
// them; $10: clear the flag afterwards. Stores the bits as they were.
//------------------------------------------------------------------------------
fnc Do.WaitEvent(EE a0, EE a1, EE a2, EE a3)
{
    call Do.PollEvent(a0, a1, a2, a3)
    if (v0 == -421)
    {
        jal :Find
        addiu t9, zero, :Type.Event

        setreg t0, :Current
        lw t0, $0(t0)
        sw a1, :T.Arg1(t0)
        sw a2, :T.Arg2(t0)
        sw a3, :T.Arg3(t0)
        lw a2, :Id(v0)
        call WaitFor(v0, 4, a2)
    }
}


//------------------------------------------------------------------------------
// Keeps a0 to a3
//------------------------------------------------------------------------------
fnc Do.PollEvent(EE a0, EE a1, EE a2, EE a3)
{
    jal :Find
    addiu t9, zero, :Type.Event

    if (v0 == zero)
    {
        return -409
    }

    addiu t0, zero, -$12
    and t0, a2, t0
    if (t0 != zero)
    {
        return -405
    }

    if (a1 == zero)
    {
        return -423
    }

    lw t0, :O.Waiting(v0)
    if (t0 != zero)
    {
        lw t0, :O.Attr(v0)
        andi t0, t0, 2
        if (t0 == zero)
        {
            return -422
        }
    }

    addu t3, a0, zero
    addu t9, v0, zero
    lw a0, :Event.Bits(t9)
    jal :Fits
    nop

    addu t0, a0, zero
    addu a0, t3, zero
    if (v0 == zero)
    {
        return -421
    }

    if (a3 != zero)
    {
        sw t0, $0(a3)
    }

    andi t0, a2, $10
    if (t0 != zero)
    {
        sw zero, :Event.Bits(t9)
    }

    return 0
}


//------------------------------------------------------------------------------
Fits:                                       // a0 = flag, a1 = bits, a2 = mode; v0 = 1 if they are there
    and t0, a0, a1
    andi t1, a2, 1
    bne t1, zero, :Fits.one
    xor v0, t0, a1

    jr ra
    sltiu v0, v0, 1

    Fits.one:
        jr ra
        sltu v0, zero, t0


//------------------------------------------------------------------------------
// ReferEvent(identifier, where to): attributes, option, first bits, bits, threads
// that wait
//------------------------------------------------------------------------------
fnc Do.ReferEvent(EE a0, EE a1)
{
    jal :Find
    addiu t9, zero, :Type.Event

    if (v0 == zero)
    {
        return -409
    }

    call ReferStart(v0, a1)
    lw t0, :Event.Start(v0)
    lw t1, :Event.Bits(v0)
    lw t2, :O.Waiting(v0)
    sw t0, $08(a1)
    sw t1, $0c(a1)
    sw t2, $10(a1)
    return 0
}


//==============================================================================
// Mailboxes: a message is the sender's memory, { next, priority byte, ... }
//==============================================================================

fnc Do.CreateMbx(EE a0) \s0                 // attributes (4: messages by priority), option
{
    s0 = a0
    lw t0, $0(s0)
    addiu t1, zero, -6
    and t0, t0, t1
    if (t0 != zero)
    {
        return -401
    }

    call NewObject(:Type.Mbx, :O.Size)
    if (v0 == zero)
    {
        return -400
    }

    lw t0, $0(s0)
    lw t1, $4(s0)
    sw t0, :O.Attr(v0)
    sw t1, :O.Option(v0)
    lw v0, :Id(v0)
}


//------------------------------------------------------------------------------
fnc Do.DeleteMbx(EE a0)
{
    jal :Find
    addiu t9, zero, :Type.Mbx

    if (v0 == zero)
    {
        return -410
    }

    call DeleteObject(v0)
}


//------------------------------------------------------------------------------
fnc Do.SendMbx(EE a0, EE a1)                // identifier, message
{
    jal :Find
    addiu t9, zero, :Type.Mbx

    if (v0 == zero)
    {
        return -410
    }

    lw t0, :O.Waiting(v0)
    if (t0 != zero)
    {
        lw a0, :O.First(v0)
        lw t0, :T.Arg1(a0)
        sw a1, $0(t0)
        call Wake(a0, 0)
        return 0
    }

    lw t0, :Mbx.Count(v0)
    addiu t0, t0, 1
    sw t0, :Mbx.Count(v0)
    lw t3, :O.Attr(v0)
    andi t3, t3, 4
    addiu t0, v0, :Mbx.Message              // t0 = where the address of the next message is
    while (1)
    {
        lw t1, $0(t0)
        if (t1 == zero)
        {
            break
        }

        if (t3 != zero)
        {
            lbu t2, $4(t1)
            lbu t4, $4(a1)
            sltu t2, t4, t2
            if (t2 != zero)
            {
                break
            }
        }

        addu t0, t1, zero
    }

    sw t1, $0(a1)
    sw a1, $0(t0)
    return 0
}


//------------------------------------------------------------------------------
fnc Do.ReceiveMbx(EE a0, EE a1)             // where to store the address, identifier
{
    call Do.PollMbx(a0, a1)
    if (v0 == -424)
    {
        setreg t0, :Current
        lw t0, $0(t0)
        sw a0, :T.Arg1(t0)
        addu a0, a1, zero
        jal :Find
        addiu t9, zero, :Type.Mbx

        lw a2, :Id(v0)
        call WaitFor(v0, 5, a2)
    }
}


//------------------------------------------------------------------------------
fnc Do.PollMbx(EE a0, EE a1)                // keeps a0 and a1
{
    addu t3, a0, zero
    addu a0, a1, zero
    jal :Find
    addiu t9, zero, :Type.Mbx

    addu a0, t3, zero
    if (v0 == zero)
    {
        return -410
    }

    lw t1, :Mbx.Message(v0)
    if (t1 == zero)
    {
        return -424
    }

    lw t0, $0(t1)
    sw t0, :Mbx.Message(v0)
    lw t0, :Mbx.Count(v0)
    addiu t0, t0, -1
    sw t0, :Mbx.Count(v0)
    sw t1, $0(a0)
    return 0
}


//------------------------------------------------------------------------------
// ReferMbx(identifier, where to): attributes, option, threads that wait, messages,
// first message
//------------------------------------------------------------------------------
fnc Do.ReferMbx(EE a0, EE a1)
{
    jal :Find
    addiu t9, zero, :Type.Mbx

    if (v0 == zero)
    {
        return -410
    }

    call ReferStart(v0, a1)
    lw t0, :O.Waiting(v0)
    lw t1, :Mbx.Count(v0)
    lw t2, :Mbx.Message(v0)
    sw t0, $08(a1)
    sw t1, $0c(a1)
    sw t2, $10(a1)
    return 0
}


//==============================================================================
// Pools of blocks of one size
//==============================================================================

fnc Do.CreateFpl(EE a0) \s0,s1,s2,s3        // attributes, option, block size, blocks
{
    s0 = a0
    lw t0, $0(s0)
    addiu t1, zero, -$202
    and t0, t0, t1
    if (t0 != zero)
    {
        return -401
    }

    lw s1, $8(s0)
    lw s2, $c(s0)
    if (s1 <= 0)
    {
        return -427
    }

    if (s2 <= 0)
    {
        return -427
    }

    addiu s1, s1, 3
    srl s1, s1, 2
    sll s1, s1, 2
    multu s1, s2
    mfhi t0
    mflo a1
    if (t0 != zero)
    {
        return -400
    }

    lw a0, $0(s0)                           // bit 9: from the top of the memory
    srl a0, a0, 9
    jal :AllocMemory
    addu a2, zero, zero

    s3 = v0
    if (s3 == zero)
    {
        return -400
    }

    call NewObject(:Type.Fpl, :O.Size)
    if (v0 == zero)
    {
        jal :FreeMemory
        addu a0, s3, zero

        return -400
    }

    lw t0, $0(s0)
    lw t1, $4(s0)
    lw t2, $8(s0)
    sw t0, :O.Attr(v0)
    sw t1, :O.Option(v0)
    sw t2, :Fpl.Bytes(v0)
    sw s1, :Fpl.Step(v0)
    sw s2, :Fpl.Blocks(v0)
    sw s2, :Fpl.Free(v0)
    sw s3, :Fpl.Memory(v0)
    sw s3, :Fpl.Chain(v0)

    Do.CreateFpl.chain:                     // each free block holds the address of the next
        addiu s2, s2, -1
        beq s2, zero, :Do.CreateFpl.last
        addu t0, s3, s1

        sw t0, $0(s3)
        beq zero, zero, :Do.CreateFpl.chain
        addu s3, t0, zero

    Do.CreateFpl.last:
        sw zero, $0(s3)
        lw v0, :Id(v0)
}


//------------------------------------------------------------------------------
fnc Do.DeleteFpl(EE a0) \s0
{
    jal :Find
    addiu t9, zero, :Type.Fpl

    if (v0 == zero)
    {
        return -412
    }

    s0 = v0
    jal :FreeMemory
    lw a0, :Fpl.Memory(s0)

    call DeleteObject(s0)
}


//------------------------------------------------------------------------------
fnc Do.AllocateFpl(EE a0)
{
    call Do.PollFpl(a0)
    if (v0 == -400)
    {
        jal :Find
        addiu t9, zero, :Type.Fpl

        lw a2, :Id(v0)
        call WaitFor(v0, 7, a2)
    }
}


//------------------------------------------------------------------------------
fnc Do.PollFpl(EE a0)
{
    jal :Find
    addiu t9, zero, :Type.Fpl

    if (v0 == zero)
    {
        return -412
    }

    lw t0, :Fpl.Chain(v0)
    if (t0 == zero)
    {
        return -400
    }

    lw t1, $0(t0)
    sw t1, :Fpl.Chain(v0)
    lw t1, :Fpl.Free(v0)
    addiu t1, t1, -1
    sw t1, :Fpl.Free(v0)
    addu v0, t0, zero
}


//------------------------------------------------------------------------------
fnc Do.FreeFpl(EE a0, EE a1)                // identifier, block
{
    jal :Find
    addiu t9, zero, :Type.Fpl

    if (v0 == zero)
    {
        return -412
    }

    lw t0, :Fpl.Memory(v0)                  // it must be one of the blocks
    subu t0, a1, t0
    lw t1, :Fpl.Step(v0)
    divu t0, t1
    mfhi t1
    mflo t0
    if (t1 != zero)
    {
        return -426
    }

    lw t1, :Fpl.Blocks(v0)
    sltu t0, t0, t1
    if (t0 == zero)
    {
        return -426
    }

    lw t0, :Fpl.Free(v0)
    if (t0 == t1)
    {
        return -426
    }

    lw t1, :O.Waiting(v0)
    if (t1 != zero)
    {
        lw a0, :O.First(v0)
        call Wake(a0, a1)
        return 0
    }

    addiu t0, t0, 1
    sw t0, :Fpl.Free(v0)
    lw t0, :Fpl.Chain(v0)
    sw t0, $0(a1)
    sw a1, :Fpl.Chain(v0)
    return 0
}


//------------------------------------------------------------------------------
// ReferFpl(identifier, where to): attributes, option, block size, blocks, free
// blocks, threads that wait
//------------------------------------------------------------------------------
fnc Do.ReferFpl(EE a0, EE a1)
{
    jal :Find
    addiu t9, zero, :Type.Fpl

    if (v0 == zero)
    {
        return -412
    }

    call ReferStart(v0, a1)
    lw t0, :Fpl.Bytes(v0)
    lw t1, :Fpl.Blocks(v0)
    lw t2, :Fpl.Free(v0)
    lw t3, :O.Waiting(v0)
    sw t0, $08(a1)
    sw t1, $0c(a1)
    sw t2, $10(a1)
    sw t3, $14(a1)
    return 0
}


//==============================================================================
// Pools of blocks of any size: a heap each
//==============================================================================

fnc Do.CreateVpl(EE a0) \s0,s1              // attributes, option, size
{
    s0 = a0
    lw t0, $0(s0)
    addiu t1, zero, -$202
    and t0, t0, t1
    if (t0 != zero)
    {
        return -401
    }

    lw a0, $8(s0)
    if (a0 <= 0)
    {
        return -427
    }

    lw a1, $0(s0)                           // bit 9: from the top of the memory
    srl a1, a1, 8
    jal :CreateHeap
    andi a1, a1, 2

    s1 = v0
    if (s1 == zero)
    {
        return -400
    }

    call NewObject(:Type.Vpl, :O.Size)
    if (v0 == zero)
    {
        jal :DeleteHeap
        addu a0, s1, zero

        return -400
    }

    lw t0, $0(s0)
    lw t1, $4(s0)
    sw t0, :O.Attr(v0)
    sw t1, :O.Option(v0)
    sw s1, :Vpl.Heap(v0)
    s0 = v0
    jal :HeapFreeSize
    addu a0, s1, zero

    sw v0, :Vpl.Bytes(s0)
    lw v0, :Id(s0)
}


//------------------------------------------------------------------------------
fnc Do.DeleteVpl(EE a0) \s0
{
    jal :Find
    addiu t9, zero, :Type.Vpl

    if (v0 == zero)
    {
        return -411
    }

    s0 = v0
    jal :DeleteHeap
    lw a0, :Vpl.Heap(s0)

    call DeleteObject(s0)
}


//------------------------------------------------------------------------------
fnc Do.AllocateVpl(EE a0, EE a1) \s0,s1
{
    s0 = a0
    s1 = a1
    call Do.PollVpl(a0, a1)
    if (v0 == -400)
    {
        setreg t0, :Current
        lw t0, $0(t0)
        sw s1, :T.Arg1(t0)
        addu a0, s0, zero
        jal :Find
        addiu t9, zero, :Type.Vpl

        lw a2, :Id(v0)
        call WaitFor(v0, 6, a2)
    }
}


//------------------------------------------------------------------------------
fnc Do.PollVpl(EE a0, EE a1)
{
    jal :Find
    addiu t9, zero, :Type.Vpl

    if (v0 == zero)
    {
        return -411
    }

    if (a1 <= 0)
    {
        return -427
    }

    lw t0, :Vpl.Bytes(v0)
    slt t0, t0, a1
    if (t0 != zero)
    {
        return -427
    }

    jal :HeapAlloc
    lw a0, :Vpl.Heap(v0)

    if (v0 == zero)
    {
        return -400
    }
}


//------------------------------------------------------------------------------
fnc Do.FreeVpl(EE a0, EE a1) \s0,s1         // identifier, block
{
    jal :Find
    addiu t9, zero, :Type.Vpl

    if (v0 == zero)
    {
        return -411
    }

    s0 = v0
    jal :HeapFree
    lw a0, :Vpl.Heap(s0)

    if (v0 < 0)
    {
        return -1
    }

    while (1)                               // the first in the queue may fit now
    {
        lw t0, :O.Waiting(s0)
        if (t0 == zero)
        {
            break
        }

        lw s1, :O.First(s0)
        lw a0, :Vpl.Heap(s0)
        jal :HeapAlloc
        lw a1, :T.Arg1(s1)

        if (v0 == zero)
        {
            break
        }

        call Wake(s1, v0)
    }

    return 0
}


//------------------------------------------------------------------------------
// ReferVpl(identifier, where to): attributes, option, size, free bytes, threads
// that wait
//------------------------------------------------------------------------------
fnc Do.ReferVpl(EE a0, EE a1) \s0,s1
{
    s1 = a1
    jal :Find
    addiu t9, zero, :Type.Vpl

    if (v0 == zero)
    {
        return -411
    }

    s0 = v0
    call ReferStart(s0, s1)
    jal :HeapFreeSize
    lw a0, :Vpl.Heap(s0)

    lw t0, :Vpl.Bytes(s0)
    lw t1, :O.Waiting(s0)
    sw t0, $08(s1)
    sw v0, $0c(s1)
    sw t1, $10(s1)
    return 0
}


//==============================================================================
// Entries: which function runs, from a thread or from an interrupt
//==============================================================================

CreateThread:
    setreg t8, :Do.CreateThread
    beq zero, zero, :FromThread
    nop

DeleteThread:
    setreg t8, :Do.DeleteThread
    beq zero, zero, :FromThread
    nop

StartThread:
    setreg t8, :Do.StartThread
    beq zero, zero, :FromThread
    nop

StartThreadArgs:
    setreg t8, :Do.StartThreadArgs
    beq zero, zero, :FromThread
    nop

ExitThread:
    setreg t8, :Do.ExitThread
    beq zero, zero, :FromThread
    nop

ExitDeleteThread:
    setreg t8, :Do.ExitDeleteThread
    beq zero, zero, :FromThread
    nop

TerminateThread:
    setreg t8, :Do.TerminateThread
    beq zero, zero, :FromThread
    nop

iTerminateThread:
    setreg t8, :Do.TerminateThread
    beq zero, zero, :FromInterrupt
    nop

ChangePriority:
    setreg t8, :Do.ChangePriority
    beq zero, zero, :FromThread
    nop

iChangePriority:
    setreg t8, :Do.ChangePriority
    beq zero, zero, :FromInterrupt
    nop

RotateReady:
    setreg t8, :Do.RotateReady
    beq zero, zero, :FromThread
    nop

iRotateReady:
    setreg t8, :Do.RotateReady
    beq zero, zero, :FromInterrupt
    nop

ReleaseWait:
    setreg t8, :Do.ReleaseWait
    beq zero, zero, :FromThread
    nop

iReleaseWait:
    setreg t8, :Do.ReleaseWait
    beq zero, zero, :FromInterrupt
    nop

GetThreadId:
    setreg t8, :Do.GetThreadId
    beq zero, zero, :FromThread
    nop

CheckStack:
    setreg t8, :Do.CheckStack
    beq zero, zero, :FromThread
    nop

ReferThread:
    setreg t8, :Do.ReferThread
    beq zero, zero, :FromThread
    nop

Sleep:
    setreg t8, :Do.Sleep
    beq zero, zero, :FromThread
    nop

Wakeup:
    setreg t8, :Do.Wakeup
    beq zero, zero, :FromThread
    nop

iWakeup:
    setreg t8, :Do.Wakeup
    beq zero, zero, :FromInterrupt
    nop

CancelWakeup:
    setreg t8, :Do.CancelWakeup
    beq zero, zero, :FromThread
    nop

iCancelWakeup:
    setreg t8, :Do.CancelWakeup
    beq zero, zero, :FromInterrupt
    nop

Delay:
    setreg t8, :Do.Delay
    beq zero, zero, :FromThread
    nop

SetAlarm:
    setreg t8, :Do.SetAlarm
    beq zero, zero, :FromThread
    nop

iSetAlarm:
    setreg t8, :Do.SetAlarm
    beq zero, zero, :FromInterrupt
    nop

CancelAlarm:
    setreg t8, :Do.CancelAlarm
    beq zero, zero, :FromThread
    nop

iCancelAlarm:
    setreg t8, :Do.CancelAlarm
    beq zero, zero, :FromInterrupt
    nop

GetPriority:
    setreg t8, :Do.GetPriority
    beq zero, zero, :FromThread
    nop

ReferRun:
    setreg t8, :Do.ReferRun
    beq zero, zero, :FromThread
    nop

StackFree:
    setreg t8, :Do.StackFree
    beq zero, zero, :FromThread
    nop

ListIds:
    setreg t8, :Do.ListIds
    beq zero, zero, :FromThread
    nop

CreateSema:
    setreg t8, :Do.CreateSema
    beq zero, zero, :FromThread
    nop

DeleteSema:
    setreg t8, :Do.DeleteSema
    beq zero, zero, :FromThread
    nop

SignalSema:
    setreg t8, :Do.SignalSema
    beq zero, zero, :FromThread
    nop

iSignalSema:
    setreg t8, :Do.SignalSema
    beq zero, zero, :FromInterrupt
    nop

WaitSema:
    setreg t8, :Do.WaitSema
    beq zero, zero, :FromThread
    nop

PollSema:
    setreg t8, :Do.PollSema
    beq zero, zero, :FromThread
    nop

ReferSema:
    setreg t8, :Do.ReferSema
    beq zero, zero, :FromThread
    nop

iReferSema:
    setreg t8, :Do.ReferSema
    beq zero, zero, :FromInterrupt
    nop

CreateEvent:
    setreg t8, :Do.CreateEvent
    beq zero, zero, :FromThread
    nop

DeleteEvent:
    setreg t8, :Do.DeleteEvent
    beq zero, zero, :FromThread
    nop

SetEvent:
    setreg t8, :Do.SetEvent
    beq zero, zero, :FromThread
    nop

iSetEvent:
    setreg t8, :Do.SetEvent
    beq zero, zero, :FromInterrupt
    nop

ClearEvent:
    setreg t8, :Do.ClearEvent
    beq zero, zero, :FromThread
    nop

iClearEvent:
    setreg t8, :Do.ClearEvent
    beq zero, zero, :FromInterrupt
    nop

WaitEvent:
    setreg t8, :Do.WaitEvent
    beq zero, zero, :FromThread
    nop

PollEvent:
    setreg t8, :Do.PollEvent
    beq zero, zero, :FromThread
    nop

ReferEvent:
    setreg t8, :Do.ReferEvent
    beq zero, zero, :FromThread
    nop

iReferEvent:
    setreg t8, :Do.ReferEvent
    beq zero, zero, :FromInterrupt
    nop

CreateMbx:
    setreg t8, :Do.CreateMbx
    beq zero, zero, :FromThread
    nop

DeleteMbx:
    setreg t8, :Do.DeleteMbx
    beq zero, zero, :FromThread
    nop

SendMbx:
    setreg t8, :Do.SendMbx
    beq zero, zero, :FromThread
    nop

iSendMbx:
    setreg t8, :Do.SendMbx
    beq zero, zero, :FromInterrupt
    nop

ReceiveMbx:
    setreg t8, :Do.ReceiveMbx
    beq zero, zero, :FromThread
    nop

PollMbx:
    setreg t8, :Do.PollMbx
    beq zero, zero, :FromThread
    nop

ReferMbx:
    setreg t8, :Do.ReferMbx
    beq zero, zero, :FromThread
    nop

iReferMbx:
    setreg t8, :Do.ReferMbx
    beq zero, zero, :FromInterrupt
    nop

CreateFpl:
    setreg t8, :Do.CreateFpl
    beq zero, zero, :FromThread
    nop

DeleteFpl:
    setreg t8, :Do.DeleteFpl
    beq zero, zero, :FromThread
    nop

AllocateFpl:
    setreg t8, :Do.AllocateFpl
    beq zero, zero, :FromThread
    nop

PollFpl:
    setreg t8, :Do.PollFpl
    beq zero, zero, :FromThread
    nop

iPollFpl:
    setreg t8, :Do.PollFpl
    beq zero, zero, :FromInterrupt
    nop

FreeFpl:
    setreg t8, :Do.FreeFpl
    beq zero, zero, :FromThread
    nop

ReferFpl:
    setreg t8, :Do.ReferFpl
    beq zero, zero, :FromThread
    nop

iReferFpl:
    setreg t8, :Do.ReferFpl
    beq zero, zero, :FromInterrupt
    nop

CreateVpl:
    setreg t8, :Do.CreateVpl
    beq zero, zero, :FromThread
    nop

DeleteVpl:
    setreg t8, :Do.DeleteVpl
    beq zero, zero, :FromThread
    nop

AllocateVpl:
    setreg t8, :Do.AllocateVpl
    beq zero, zero, :FromThread
    nop

PollVpl:
    setreg t8, :Do.PollVpl
    beq zero, zero, :FromThread
    nop

iPollVpl:
    setreg t8, :Do.PollVpl
    beq zero, zero, :FromInterrupt
    nop

FreeVpl:
    setreg t8, :Do.FreeVpl
    beq zero, zero, :FromThread
    nop

ReferVpl:
    setreg t8, :Do.ReferVpl
    beq zero, zero, :FromThread
    nop

iReferVpl:
    setreg t8, :Do.ReferVpl
    beq zero, zero, :FromInterrupt
    nop


//==============================================================================
// Library tables; an entry is found by its place, counted from 0
//==============================================================================

Lib.thbase:
    hexcode $41c00000
    hexcode 0
    hexcode $00000102
    hexcode $61626874                       // "thbase"
    hexcode $00006573
    hexcode :Nothing                        // 0
    hexcode :Nothing                        // 1
    hexcode :Nothing                        // 2
    hexcode :GetData                        // 3
    hexcode :CreateThread                   // 4
    hexcode :DeleteThread                   // 5
    hexcode :StartThread                    // 6
    hexcode :StartThreadArgs                // 7
    hexcode :ExitThread                     // 8
    hexcode :ExitDeleteThread               // 9
    hexcode :TerminateThread                // 10
    hexcode :iTerminateThread               // 11
    hexcode :NotThere                       // 12
    hexcode :NotThere                       // 13
    hexcode :ChangePriority                 // 14
    hexcode :iChangePriority                // 15
    hexcode :RotateReady                    // 16
    hexcode :iRotateReady                   // 17
    hexcode :ReleaseWait                    // 18
    hexcode :iReleaseWait                   // 19
    hexcode :GetThreadId                    // 20
    hexcode :CheckStack                     // 21
    hexcode :ReferThread                    // 22
    hexcode :iReferThread                   // 23
    hexcode :Sleep                          // 24
    hexcode :Wakeup                         // 25
    hexcode :iWakeup                        // 26
    hexcode :CancelWakeup                   // 27
    hexcode :iCancelWakeup                  // 28
    hexcode :NotThere                       // 29
    hexcode :NotThere                       // 30
    hexcode :NotThere                       // 31
    hexcode :NotThere                       // 32
    hexcode :Delay                          // 33
    hexcode :GetSystemTime                  // 34
    hexcode :SetAlarm                       // 35
    hexcode :iSetAlarm                      // 36
    hexcode :CancelAlarm                    // 37
    hexcode :iCancelAlarm                   // 38
    hexcode :ToClock                        // 39
    hexcode :FromClock                      // 40
    hexcode :GetSystemFlag                  // 41
    hexcode :GetPriority                    // 42
    hexcode :GetTimeLow                     // 43
    hexcode :ReferSystem                    // 44
    hexcode :ReferRun                       // 45
    hexcode :StackFree                      // 46
    hexcode :ListIds                        // 47
    hexcode 0

Lib.thsemap:
    hexcode $41c00000
    hexcode 0
    hexcode $00000102
    hexcode $65736874                       // "thsemap"
    hexcode $0070616d
    hexcode :Nothing                        // 0
    hexcode :Nothing                        // 1
    hexcode :Nothing                        // 2
    hexcode :Nothing                        // 3
    hexcode :CreateSema                     // 4
    hexcode :DeleteSema                     // 5
    hexcode :SignalSema                     // 6
    hexcode :iSignalSema                    // 7
    hexcode :WaitSema                       // 8
    hexcode :PollSema                       // 9
    hexcode :Nothing                        // 10
    hexcode :ReferSema                      // 11
    hexcode :iReferSema                     // 12
    hexcode 0

Lib.thevent:
    hexcode $41c00000
    hexcode 0
    hexcode $00000101
    hexcode $76656874                       // "thevent"
    hexcode $00746e65
    hexcode :Nothing                        // 0
    hexcode :Nothing                        // 1
    hexcode :Nothing                        // 2
    hexcode :Nothing                        // 3
    hexcode :CreateEvent                    // 4
    hexcode :DeleteEvent                    // 5
    hexcode :SetEvent                       // 6
    hexcode :iSetEvent                      // 7
    hexcode :ClearEvent                     // 8
    hexcode :iClearEvent                    // 9
    hexcode :WaitEvent                      // 10
    hexcode :PollEvent                      // 11
    hexcode :Nothing                        // 12
    hexcode :ReferEvent                     // 13
    hexcode :iReferEvent                    // 14
    hexcode 0

Lib.thmsgbx:
    hexcode $41c00000
    hexcode 0
    hexcode $00000101
    hexcode $736d6874                       // "thmsgbx"
    hexcode $00786267
    hexcode :Nothing                        // 0
    hexcode :Nothing                        // 1
    hexcode :Nothing                        // 2
    hexcode :Nothing                        // 3
    hexcode :CreateMbx                      // 4
    hexcode :DeleteMbx                      // 5
    hexcode :SendMbx                        // 6
    hexcode :iSendMbx                       // 7
    hexcode :ReceiveMbx                     // 8
    hexcode :PollMbx                        // 9
    hexcode :Nothing                        // 10
    hexcode :ReferMbx                       // 11
    hexcode :iReferMbx                      // 12
    hexcode 0

Lib.thfpool:
    hexcode $41c00000
    hexcode 0
    hexcode $00000101
    hexcode $70666874                       // "thfpool"
    hexcode $006c6f6f
    hexcode :Nothing                        // 0
    hexcode :Nothing                        // 1
    hexcode :Nothing                        // 2
    hexcode :Nothing                        // 3
    hexcode :CreateFpl                      // 4
    hexcode :DeleteFpl                      // 5
    hexcode :AllocateFpl                    // 6
    hexcode :PollFpl                        // 7
    hexcode :iPollFpl                       // 8
    hexcode :FreeFpl                        // 9
    hexcode :Nothing                        // 10
    hexcode :ReferFpl                       // 11
    hexcode :iReferFpl                      // 12
    hexcode 0

Lib.thvpool:
    hexcode $41c00000
    hexcode 0
    hexcode $00000101
    hexcode $70766874                       // "thvpool"
    hexcode $006c6f6f
    hexcode :Nothing                        // 0
    hexcode :Nothing                        // 1
    hexcode :Nothing                        // 2
    hexcode :Nothing                        // 3
    hexcode :CreateVpl                      // 4
    hexcode :DeleteVpl                      // 5
    hexcode :AllocateVpl                    // 6
    hexcode :PollVpl                        // 7
    hexcode :iPollVpl                       // 8
    hexcode :FreeVpl                        // 9
    hexcode :Nothing                        // 10
    hexcode :ReferVpl                       // 11
    hexcode :iReferVpl                      // 12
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

AddCallback:
    hexcode $03e00008
    hexcode $24000014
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

CpuEnable:
    hexcode $03e00008
    hexcode $24000009

CpuSuspend:
    hexcode $03e00008
    hexcode $24000011

CpuResume:
    hexcode $03e00008
    hexcode $24000012

InInterrupt:
    hexcode $03e00008
    hexcode $24000017

SetNewContext:
    hexcode $03e00008
    hexcode $2400001c

SetPreempt:
    hexcode $03e00008
    hexcode $2400001e
    hexcode 0
    hexcode 0

    hexcode $41e00000
    hexcode 0
    hexcode $00000101
    hexcode $6d737973                       // "sysmem"
    hexcode $00006d65

AllocMemory:
    hexcode $03e00008
    hexcode $24000004

FreeMemory:
    hexcode $03e00008
    hexcode $24000005
    hexcode 0
    hexcode 0

    hexcode $41e00000
    hexcode 0
    hexcode $00000101
    hexcode $70616568                       // "heaplib"
    hexcode $0062696c

CreateHeap:
    hexcode $03e00008
    hexcode $24000004

DeleteHeap:
    hexcode $03e00008
    hexcode $24000005

HeapAlloc:
    hexcode $03e00008
    hexcode $24000006

HeapFree:
    hexcode $03e00008
    hexcode $24000007

HeapFreeSize:
    hexcode $03e00008
    hexcode $24000008
    hexcode 0
    hexcode 0

    hexcode $41e00000
    hexcode 0
    hexcode $00000101
    hexcode $726d6974                       // "timrman"
    hexcode $006e616d

AllocHardTimer:
    hexcode $03e00008
    hexcode $24000004

SetTimerMode:
    hexcode $03e00008
    hexcode $24000007

GetTimerStatus:
    hexcode $03e00008
    hexcode $24000008

SetTimerCounter:
    hexcode $03e00008
    hexcode $24000009

GetTimerCounter:
    hexcode $03e00008
    hexcode $2400000a

SetTimerCompare:
    hexcode $03e00008
    hexcode $2400000b

GetTimerIrq:
    hexcode $03e00008
    hexcode $24000010
    hexcode 0
    hexcode 0
