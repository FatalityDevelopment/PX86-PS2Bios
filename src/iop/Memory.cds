/*******************************************************************************
 IOP kernel - memory manager (library sysmem)

 The nodes cover all memory in address order, each used or free. Sizes and
 addresses are multiples of 256.
 ******************************************************************************/


//==============================================================================
// Interrupt switch
//==============================================================================

fnc IntOff(void)                                        // returns the state for IntOn
{
    lui t0, $bf80
    lw v0, $1078(t0)
}


//------------------------------------------------------------------------------
fnc IntOn(EE a0)
{
    lui t0, $bf80
    sw a0, $1078(t0)
}


//==============================================================================
// Memory nodes
//==============================================================================

fnc InitMemory(void)
{
    addiu t0, zero, $5800                   // chain the spare nodes
    addiu t1, zero, $7bf0
    sw t0, :V.MemSpare(zero)

    InitMemory.next:
        addiu t2, t0, $10
        sw t2, $0(t0)
        bne t2, t1, :InitMemory.next
        addu t0, t2, zero

    sw zero, $0(t1)
    call NewNode()
    sw v0, :V.MemFirst(zero)
    sw zero, :Mem.Next(v0)
    sw zero, :Mem.Address(v0)

    setreg t0, $00200000
    sw t0, :Mem.Size(v0)
    sw zero, :Mem.Used(v0)
    call AllocMemory(2, 40960, 0)           // the kernel itself
}


//------------------------------------------------------------------------------
fnc NewNode(void)
{
    lw v0, :V.MemSpare(zero)
    if (v0 <> zero)
    {
        lw t9, $0(v0)
        sw t9, :V.MemSpare(zero)
    }
}


//------------------------------------------------------------------------------
// Makes the first a1 bytes of node a0 a node of their own. Returns 0 if that failed.
//------------------------------------------------------------------------------
fnc SplitNode(EE a0, EE a1)
{
    lw t0, :Mem.Size(a0)
    beq t0, a1, :SplitNode.same
    nop

    call NewNode()
    if (v0 == zero)
    {
        return 0
    }

    lw t0, :Mem.Size(a0)
    lw t1, :Mem.Address(a0)
    lw t2, :Mem.Next(a0)
    subu t0, t0, a1
    sw t0, :Mem.Size(v0)
    addu t1, t1, a1

    sw t1, :Mem.Address(v0)
    sw t2, :Mem.Next(v0)
    sw zero, :Mem.Used(v0)
    sw a1, :Mem.Size(a0)
    sw v0, :Mem.Next(a0)

    SplitNode.same:
        return 1
}


//==============================================================================
// Allocate and free
//==============================================================================

//------------------------------------------------------------------------------
// mode 0: lowest place that fits, 1: highest, 2: at address a2
//------------------------------------------------------------------------------
fnc AllocMemory(EE a0, EE a1, EE a2) \s0,s1,s2,s3,s4
{
    s1 = a0
    s2 = a2
    addiu a1, a1, $ff
    srl a1, a1, 8
    sll s3, a1, 8
    if (s3 == zero)
    {
        return 0
    }

    call IntOff()
    s4 = v0
    lw s0, :V.MemFirst(zero)
    addu t9, zero, zero                     // best so far

    AllocMemory.scan:
        beq s0, zero, :AllocMemory.end
        lw t0, :Mem.Used(s0)

        bne t0, zero, :AllocMemory.next
        lw t0, :Mem.Size(s0)

        sltu t1, t0, s3
        bne t1, zero, :AllocMemory.next
        addiu t1, zero, 2

        beq s1, zero, :AllocMemory.end      // first fit
        addu t9, s0, zero

        bne s1, t1, :AllocMemory.next       // last fit keeps looking
        lw t1, :Mem.Address(s0)             // fixed address: must lie inside

        addu t9, zero, zero
        sltu t2, s2, t1
        bne t2, zero, :AllocMemory.next
        addu t3, t1, t0

        addu t2, s2, s3
        sltu t2, t3, t2
        bne t2, zero, :AllocMemory.next
        nop

        beq zero, zero, :AllocMemory.end
        addu t9, s0, zero

    AllocMemory.next:
        beq zero, zero, :AllocMemory.scan
        lw s0, :Mem.Next(s0)

    AllocMemory.end:
        beq t9, zero, :AllocMemory.fail
        addu s0, t9, zero

        beq s1, zero, :AllocMemory.take
        lw t0, :Mem.Size(s0)                // room to leave in front of the block

        addiu t1, zero, 2
        bne s1, t1, :AllocMemory.front
        subu a1, t0, s3

        lw t0, :Mem.Address(s0)
        subu a1, s2, t0
        srl a1, a1, 8
        sll a1, a1, 8

    AllocMemory.front:
        beq a1, zero, :AllocMemory.take
        nop

        call SplitNode(s0, a1)
        beq v0, zero, :AllocMemory.fail
        lw s0, :Mem.Next(s0)

    AllocMemory.take:
        call SplitNode(s0, s3)
        beq v0, zero, :AllocMemory.fail
        addiu t0, zero, 1

        sw t0, :Mem.Used(s0)
        beq zero, zero, :AllocMemory.done
        lw s0, :Mem.Address(s0)

    AllocMemory.fail:
        addu s0, zero, zero

    AllocMemory.done:
        call IntOn(s4)
        return s0
}


//------------------------------------------------------------------------------
// Joins node a0 with the one behind it when both are free
//------------------------------------------------------------------------------
fnc JoinNode(EE a0)
{
    lw t0, :Mem.Next(a0)
    beq t0, zero, :JoinNode.no
    lw t1, :Mem.Used(a0)

    bne t1, zero, :JoinNode.no
    lw t1, :Mem.Used(t0)

    bne t1, zero, :JoinNode.no
    lw t1, :Mem.Size(a0)

    lw t2, :Mem.Size(t0)
    addu t1, t1, t2
    sw t1, :Mem.Size(a0)
    lw t1, :Mem.Next(t0)
    sw t1, :Mem.Next(a0)
    lw t1, :V.MemSpare(zero)
    sw t1, $0(t0)
    sw t0, :V.MemSpare(zero)

    JoinNode.no:
}


//------------------------------------------------------------------------------
fnc FreeMemory(EE a0) \s0,s1,s2
{
    addu t5, a0, zero
    call IntOff()
    s2 = v0
    lw s0, :V.MemFirst(zero)
    addu s1, zero, zero                     // node before
    while (s0 <> zero)
    {
        lw t0, :Mem.Address(s0)
        if (t0 == t5)
        {
            break
        }

        s1 = s0
        lw s0, :Mem.Next(s0)
    }

    beq s0, zero, :FreeMemory.fail
    lw t0, :Mem.Used(s0)

    beq t0, zero, :FreeMemory.fail
    sw zero, :Mem.Used(s0)

    call JoinNode(s0)
    if (s1 <> zero)
    {
        call JoinNode(s1)
    }

    call IntOn(s2)
    return 0

    FreeMemory.fail:
        call IntOn(s2)
        return -1
}


//==============================================================================
// Information
//==============================================================================

fnc MemorySize(void)
{
    setreg v0, $00200000
}


//------------------------------------------------------------------------------
fnc MaxFreeMemory(void)
{
    lw t0, :V.MemFirst(zero)
    addu t3, zero, zero
    while (t0 <> zero)
    {
        lw t1, :Mem.Used(t0)
        lw t2, :Mem.Size(t0)
        if (t1 == zero)
        {
            sltu t1, t3, t2
            if (t1 <> zero)
            {
                t3 = t2
            }
        }

        lw t0, :Mem.Next(t0)
    }

    return t3
}


//------------------------------------------------------------------------------
fnc TotalFreeMemory(void)
{
    lw t0, :V.MemFirst(zero)
    addu t3, zero, zero
    while (t0 <> zero)
    {
        lw t1, :Mem.Used(t0)
        lw t2, :Mem.Size(t0)
        if (t1 == zero)
        {
            addu t3, t3, t2
        }

        lw t0, :Mem.Next(t0)
    }

    return t3
}


//------------------------------------------------------------------------------
// Node that contains address a0, or 0
//------------------------------------------------------------------------------
fnc FindNode(EE a0)
{
    lw v0, :V.MemFirst(zero)
    while (v0 <> zero)
    {
        lw t0, :Mem.Address(v0)
        lw t1, :Mem.Size(v0)
        subu t0, a0, t0
        sltu t0, t0, t1
        if (t0 <> zero)
        {
            break
        }

        lw v0, :Mem.Next(v0)
    }
}


//------------------------------------------------------------------------------
// Both results have bit 31 set for a free block, and are -1 outside of memory
//------------------------------------------------------------------------------
fnc BlockAddress(EE a0)
{
    call FindNode(a0)
    if (v0 == zero)
    {
        return -1
    }

    lw t0, :Mem.Address(v0)
    lw t1, :Mem.Used(v0)
    if (t1 == zero)
    {
        lui t1, $8000
        or t0, t0, t1
    }

    return t0
}


//------------------------------------------------------------------------------
fnc BlockSize(EE a0)
{
    call FindNode(a0)
    if (v0 == zero)
    {
        return -1
    }

    lw t0, :Mem.Size(v0)
    lw t1, :Mem.Used(v0)
    if (t1 == zero)
    {
        lui t1, $8000
        or t0, t0, t1
    }

    return t0
}


//==============================================================================
// Messages
//==============================================================================

fnc PutChar(EE a0)
{
    setreg t8, $bf80380c
    sb a0, $0(t8)
}


//------------------------------------------------------------------------------
fnc Print(EE a0)
{
    setreg t8, $bf80380c
    while (1)
    {
        lbu t9, $0(a0)
        if (t9 == zero)
        {
            break
        }

        sb t9, $0(t8)
        addiu a0, a0, 1
    }
}


//------------------------------------------------------------------------------
fnc PrintHex(EE a0)
{
    call PrintNumber(a0, 16, 8)
    call PutChar(32)
}


//------------------------------------------------------------------------------
// value, base, least number of digits
//------------------------------------------------------------------------------
fnc PrintNumber(EE a0, EE a1, EE a2) \s0
{
    addiu sp, sp, -$20
    addiu s0, sp, $1f
    sb zero, $0(s0)

    PrintNumber.digit:
        divu a0, a1
        mfhi t0
        mflo a0
        slti t1, t0, 10
        bne t1, zero, :PrintNumber.store
        addiu t0, t0, $30

        addiu t0, t0, $27                   // a to f

    PrintNumber.store:
        addiu s0, s0, -1
        addiu a2, a2, -1
        bgtz a2, :PrintNumber.digit
        sb t0, $0(s0)

        bne a0, zero, :PrintNumber.digit
        nop

    call Print(s0)
    addiu sp, sp, $20
}


//------------------------------------------------------------------------------
// Kprintf(format, ...): %d %u %x %X %p %s %c %%, with a zero or space padded width
//------------------------------------------------------------------------------
Kprintf:
    sw a1, $4(sp)
    sw a2, $8(sp)
    sw a3, $c(sp)
    addiu t0, sp, 4
    j :KprintfArgs
    addu a1, t0, zero


//------------------------------------------------------------------------------
fnc KprintfArgs(EE a0, EE a1) \s0,s1
{
    s0 = a0
    s1 = a1
    if (s0 == zero)
    {
        return 0
    }

    while (1)
    {
        lbu t0, $0(s0)
        addiu s0, s0, 1
        if (t0 == zero)
        {
            break
        }

        if (t0 <> $25)
        {
            call PutChar(t0)
            goto :KprintfArgs.next
        }

        addu a2, zero, zero                 // width

        KprintfArgs.type:
            lbu t0, $0(s0)
            addiu s0, s0, 1
            addiu t1, t0, -$30
            sltiu t2, t1, 10
            if (t2 <> zero)
            {
                sll t2, a2, 3
                sll t3, a2, 1
                addu a2, t2, t3
                addu a2, a2, t1
                goto :KprintfArgs.type
            }

            if (t0 == $6c)                  // l
            {
                goto :KprintfArgs.type
            }

            if (t0 == zero)
            {
                break
            }

            if (t0 == $25)
            {
                call PutChar(t0)
                goto :KprintfArgs.next
            }

            lw t4, $0(s1)
            addiu s1, s1, 4
            if (t0 == $73)                  // s
            {
                if (t4 <> zero)
                {
                    call Print(t4)
                }

                goto :KprintfArgs.next
            }

            if (t0 == $63)                  // c
            {
                call PutChar(t4)
                goto :KprintfArgs.next
            }

            addiu a1, zero, 16
            if (t0 == $64)                  // d
            {
                addiu a1, zero, 10
                if (t4 < 0)
                {
                    subu t4, zero, t4
                    call PutChar(45)
                }
            }

            if (t0 == $75)                  // u
            {
                addiu a1, zero, 10
            }

            call PrintNumber(t4, a1, a2)

        KprintfArgs.next:
    }
}
