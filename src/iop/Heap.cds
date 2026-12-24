/*******************************************************************************
 IOP kernel - heaps (library heaplib)

 A heap is a list of memory blocks: next, size, flags, magic, then cells of
 { size with header, used }. Flag 1 lets it grow, flag 2 takes memory from the top.
 ******************************************************************************/


//==============================================================================
// Heaps
//==============================================================================

fnc CreateHeap(EE a0, EE a1) \s0,s1
{
    addiu s0, a0, $ff
    srl s0, s0, 8
    sll s0, s0, 8
    s1 = a1
    call NewHeapBlock(s0, s1)
}


//------------------------------------------------------------------------------
fnc NewHeapBlock(EE a0, EE a1) \s0,s1
{
    s0 = a0
    s1 = a1
    srl a0, a1, 1
    andi a0, a0, 1
    call AllocMemory(a0, s0, 0)
    if (v0 <> zero)
    {
        sw zero, $0(v0)
        sw s0, $4(v0)
        sw s1, $8(v0)

        setreg t0, $50414548
        sw t0, $c(v0)
        addiu t0, s0, -$10
        sw t0, $10(v0)
        sw zero, $14(v0)
    }
}


//------------------------------------------------------------------------------
fnc DeleteHeap(EE a0) \s0
{
    lw t0, $c(a0)
    if (t0 <> $50414548)
    {
        return 0
    }

    while (a0 <> zero)
    {
        lw s0, $0(a0)
        sw zero, $c(a0)
        call FreeMemory(a0)
        a0 = s0
    }
}


//==============================================================================
// Memory of a heap
//==============================================================================

fnc HeapAlloc(EE a0, EE a1) \s0,s1,s2
{
    s0 = a0
    addiu a1, a1, 15                        // cell header, and multiples of 8
    srl a1, a1, 3
    sll s1, a1, 3
    lw t0, $c(s0)
    if (t0 <> $50414548)
    {
        return 0
    }

    HeapAlloc.again:
        s2 = s0

    HeapAlloc.block:
        lw t1, $4(s2)
        addu t1, s2, t1                     // end of the block
        addiu t0, s2, $10

    HeapAlloc.cell:
        lw t2, $0(t0)
        lw t3, $4(t0)
        bne t3, zero, :HeapAlloc.next
        addu t4, t0, t2

    HeapAlloc.join:                         // take in the free cells that follow, t4 = the next one
        sltu t5, t4, t1
        beq t5, zero, :HeapAlloc.joined
        nop

        lw t5, $4(t4)
        bne t5, zero, :HeapAlloc.joined
        lw t5, $0(t4)

        addu t2, t2, t5
        addu t4, t4, t5
        beq zero, zero, :HeapAlloc.join
        sw t2, $0(t0)

    HeapAlloc.joined:
        sltu t5, t2, s1
        bne t5, zero, :HeapAlloc.next
        subu t5, t2, s1

        sltiu t6, t5, 16
        if (t6 == zero)                     // split
        {
            addu t4, t0, s1
            sw t5, $0(t4)
            sw zero, $4(t4)
            sw s1, $0(t0)
        }

        addiu t5, zero, 1
        sw t5, $4(t0)
        addiu v0, t0, 8
        return v0

    HeapAlloc.next:
        addu t0, t0, t2
        sltu t5, t0, t1
        bne t5, zero, :HeapAlloc.cell
        nop

    lw t0, $0(s2)
    if (t0 <> zero)
    {
        s2 = t0
        goto :HeapAlloc.block
    }

    lw a1, $8(s0)                           // full: grow if allowed
    andi t0, a1, 1
    if (t0 == zero)
    {
        return 0
    }

    addiu a0, s1, $10f
    srl a0, a0, 8
    sll a0, a0, 8
    lw t0, $4(s0)
    sltu t1, a0, t0
    if (t1 <> zero)
    {
        a0 = t0
    }

    call NewHeapBlock(a0, a1)
    if (v0 == zero)
    {
        return 0
    }

    sw v0, $0(s2)
    goto :HeapAlloc.again
}


//------------------------------------------------------------------------------
fnc HeapFree(EE a0, EE a1)
{
    while (a0 <> zero)
    {
        lw t0, $4(a0)
        subu t1, a1, a0
        sltu t1, t1, t0
        if (t1 <> zero)
        {
            lw t0, -$4(a1)
            if (t0 <> 1)
            {
                return -4
            }

            sw zero, -$4(a1)
            return 0
        }

        lw a0, $0(a0)
    }

    return -4
}


//------------------------------------------------------------------------------
fnc HeapFreeSize(EE a0)
{
    addu v0, zero, zero
    while (a0 <> zero)
    {
        lw t1, $4(a0)
        addu t1, a0, t1
        addiu t0, a0, $10

        HeapFreeSize.cell:
            lw t2, $0(t0)
            lw t3, $4(t0)
            if (t3 == zero)
            {
                addu v0, v0, t2
                addiu v0, v0, -8
            }

            addu t0, t0, t2
            sltu t3, t0, t1
            bne t3, zero, :HeapFreeSize.cell
            nop

        lw a0, $0(a0)
    }
}
