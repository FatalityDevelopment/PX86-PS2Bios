/*******************************************************************************
 EE kernel - messages, sent to the serial port at $b000f180
 ******************************************************************************/


//==============================================================================
// Plain text
//==============================================================================

fnc PrintChar(EE a0)                                    // character
{
    setreg t0, $b000f180
    sb a0, $0(t0)
}


//------------------------------------------------------------------------------
fnc Print(EE a0)                                        // text
{
    setreg t0, $b000f180
    while (1)
    {
        lbu t1, $0(a0)
        if (t1 == zero)
        {
            break
        }

        sb t1, $0(t0)
        addiu a0, a0, 1
    }
}


//------------------------------------------------------------------------------
// Digits come out from the highest, so each call prints the ones above it first
//------------------------------------------------------------------------------
fnc PrintNumber(EE a0, EE a1, EE a2) \s0                // value, base, digits at least
{
    divu a0, a1
    mflo t0
    mfhi s0
    addiu a2, a2, -1
    slt t1, zero, a2
    or t1, t1, t0
    if (t1 <> zero)
    {
        call PrintNumber(t0, a1, a2)
    }

    slti t0, s0, 10
    if (t0 == zero)
    {
        addiu s0, s0, 39                    // a to f
    }

    addiu a0, s0, $30
    call PrintChar(a0)
}


//==============================================================================
// Formatted text
//==============================================================================

//------------------------------------------------------------------------------
// _print(format, ...): up to 7 values, in a1 to a3 and t0 to t3. Knows %s %c %d
// %i %u %x %X %p %%. A width pads numbers with zeros; - . and l are skipped.
//------------------------------------------------------------------------------
fnc PrintFormatted(EE a0, EE a1, EE a2, EE a3) \s0,s1,s2,s3
{
    s0 = a0
    setreg s1, $80010b40                    // K.PrintArgs
    sw a1, $0(s1)
    sw a2, $4(s1)
    sw a3, $8(s1)
    sw t0, $c(s1)
    sw t1, $10(s1)
    sw t2, $14(s1)
    sw t3, $18(s1)

    PrintFormatted.next:
        lbu a0, $0(s0)
        beq a0, zero, :PrintFormatted.end
        addiu s0, s0, 1

        addiu t0, zero, $25                 // %
        beq a0, t0, :PrintFormatted.value
        daddu s2, zero, zero                // width

        call PrintChar(a0)
        beq zero, zero, :PrintFormatted.next
        nop

    PrintFormatted.value:
        lbu s3, $0(s0)
        beq s3, zero, :PrintFormatted.end
        addiu s0, s0, 1

        addiu t0, s3, -$30
        sltiu t1, t0, 10
        if (t1 <> zero)
        {
            sll t1, s2, 3
            sll t2, s2, 1
            addu s2, t1, t2
            addu s2, s2, t0
            goto :PrintFormatted.value
        }

        if (s3 == $2d)                      // -
        {
            goto :PrintFormatted.value
        }

        if (s3 == $2e)                      // .
        {
            goto :PrintFormatted.value
        }

        if (s3 == $6c)                      // l
        {
            goto :PrintFormatted.value
        }

        if (s3 == $25)
        {
            call PrintChar(s3)
            goto :PrintFormatted.next
        }

        lw a0, $0(s1)
        addiu s1, s1, 4
        if (s3 == $73)                      // s
        {
            call Print(a0)
            goto :PrintFormatted.next
        }

        if (s3 == $63)                      // c
        {
            call PrintChar(a0)
            goto :PrintFormatted.next
        }

        if (s3 == $75)                      // u
        {
            call PrintNumber(a0, 10, s2)
            goto :PrintFormatted.next
        }

        andi t0, s3, $df                    // capital
        if (t0 == $58)                      // x
        {
            call PrintNumber(a0, 16, s2)
            goto :PrintFormatted.next
        }

        if (s3 == $70)                      // p
        {
            call PrintNumber(a0, 16, 8)
            goto :PrintFormatted.next
        }

        bgez a0, :PrintFormatted.signed     // d, i and anything else
        daddu s3, a0, zero

        call PrintChar($2d)
        subu s3, zero, s3

    PrintFormatted.signed:
        call PrintNumber(s3, 10, s2)
        goto :PrintFormatted.next

    PrintFormatted.end:
        return 0
}


//------------------------------------------------------------------------------
// Deci2Call(number, params): there is no debug station. Only $10, which prints a
// text, does something; the rest fails.
//------------------------------------------------------------------------------
fnc Deci2Call(EE a0, EE a1)                             // number, params
{
    if (a0 == $10)
    {
        lw a0, $0(a1)
        call Print(a0)
        return 0
    }

    return -1
}
