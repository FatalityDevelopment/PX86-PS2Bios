/*******************************************************************************
 IOP kernel - exception handlers (library excepman)

 A handler is a block of its owner's memory: next handler, priority, code. The
 code gets the exception as it came, with only k0 changed. It ends the exception
 itself, or jumps to the code of the next handler. Interrupts (cause 0) and
 system calls (cause 8) belong to the kernel.
 ******************************************************************************/


//==============================================================================
// Adding
//==============================================================================

fnc ExceptionTable(void)
{
    addiu v0, zero, :V.Exceptions
}


//------------------------------------------------------------------------------
fnc AddException(EE a0, EE a1)                          // cause, handler
{
    addu t0, a1, zero
    call AddPriorityException(a0, 2, t0)
}


//------------------------------------------------------------------------------
// Priority 0 runs first, 3 last
//------------------------------------------------------------------------------
fnc AddPriorityException(EE a0, EE a1, EE a2)           // cause, priority, handler
{
    call ExceptionPlace(a0)
    if (v0 == zero)
    {
        return -50
    }

    andi a1, a1, 3
    lw t3, :V.DefaultHandler(zero)

    AddPriorityException.next:              // v0 = where the pointer to t0 is
        lw t0, $0(v0)
        beq t0, zero, :AddPriorityException.found
        nop

        beq t0, t3, :AddPriorityException.found
        lw t1, $4(t0)

        andi t1, t1, 3
        slt t1, a1, t1
        bne t1, zero, :AddPriorityException.found
        nop

        beq zero, zero, :AddPriorityException.next
        addu v0, t0, zero

    AddPriorityException.found:
        sw t0, $0(a2)
        sw a1, $4(a2)
        sw a2, $0(v0)
        return 0
}


//------------------------------------------------------------------------------
// Address of a cause's first handler, or 0
//------------------------------------------------------------------------------
fnc ExceptionPlace(EE a0)                               // cause
{
    sltiu t0, a0, 16
    if (t0 == zero)
    {
        return 0
    }

    andi t0, a0, 7
    if (t0 == zero)
    {
        return 0
    }

    sll t0, a0, 2
    addiu v0, t0, :V.Exceptions
}


//------------------------------------------------------------------------------
// The default handler gets every cause that has no handler of its own
//------------------------------------------------------------------------------
fnc AddDefaultException(EE a0)                          // handler
{
    lw t0, :V.DefaultHandler(zero)
    sw t0, $0(a0)
    call SetDefaultException(a0)
    return 0
}


//------------------------------------------------------------------------------
fnc SetDefaultException(EE a0) \s0,s1                   // handler, or 0
{
    s0 = a0
    for (s1 = 1; s1 < 16; s1++)
    {
        call ExceptionPlace(s1)
        if (v0 <> zero)
        {
            lw t1, :V.DefaultHandler(zero)

            SetDefaultException.last:       // every list ends with the default handler, or 0
                lw t0, $0(v0)
                beq t0, t1, :SetDefaultException.set
                nop

                beq zero, zero, :SetDefaultException.last
                addu v0, t0, zero

            SetDefaultException.set:
                sw s0, $0(v0)
        }
    }

    sw s0, :V.DefaultHandler(zero)
}


//==============================================================================
// Removing
//==============================================================================

fnc RemoveException(EE a0, EE a1)                       // cause, handler
{
    call ExceptionPlace(a0)
    if (v0 == zero)
    {
        return -50
    }

    RemoveException.next:
        lw t0, $0(v0)
        beq t0, zero, :RemoveException.none
        nop

        beq t0, a1, :RemoveException.found
        nop

        beq zero, zero, :RemoveException.next
        addu v0, t0, zero

    RemoveException.found:
        lw t1, $0(a1)
        sw t1, $0(v0)
        return 0

    RemoveException.none:
        return -52
}


//------------------------------------------------------------------------------
fnc RemoveDefaultException(EE a0)                       // handler
{
    lw t0, :V.DefaultHandler(zero)
    if (t0 <> a0)
    {
        return -52
    }

    lw t0, $0(a0)
    call SetDefaultException(t0)
    return 0
}
