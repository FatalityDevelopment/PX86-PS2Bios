/*******************************************************************************
 EE kernel - transfers to the IOP (DMA channel 6) and the SIF registers

 A request becomes a chain of $40 byte entries:
   +$00 CNT 1 qword   +$10 where the IOP puts it
   +$20 REF data      +$30 NEXT entry        (the last REF ends the chain)
 Requests queue in K.SifRequests; SifPump starts the next when the channel stops.
 A request id is a rising number, so "finished" is a comparison with K.SifDone.
 ******************************************************************************/


//==============================================================================
// Transfers
//==============================================================================

fnc SifSetDma(EE a0, EE a1) \s0,s1,s2,s3                // transfers, count
{
    s0 = a0
    s1 = a1
    call SifPump()
    lui t9, $8001
    if (s1 <= 0)
    {
        return 0
    }

    lw t0, :K.SifSeq(t9)
    lw t1, :K.SifDone(t9)
    subu t1, t0, t1
    sltiu t1, t1, 32                        // 32 requests can wait
    if (t1 == zero)
    {
        return 0
    }

    sltiu t1, s1, 9                         // each has room for 8 parts, so 256 entries never overlap
    if (t1 == zero)
    {
        return 0
    }

    addiu s2, t0, 1                         // id
    andi t1, s2, 31
    sll t1, t1, 9
    setreg s3, $80018000
    addu s3, s3, t1
    daddu t0, s3, zero

    SifSetDma.part:
        lw t1, $8(s0)                       // size
        addiu t2, t1, 15
        srl t2, t2, 4
        lui t3, $1000                       // CNT
        ori t3, t3, 1

        sw t3, $0(t0)
        sw zero, $4(t0)
        sw zero, $8(t0)
        sw zero, $c(t0)

        lw t4, $4(s0)                       // destination and interrupt flags for the IOP
        lw t5, $c(s0)
        sll t4, t4, 3
        srl t4, t4, 3
        andi t6, t5, 4
        if (t6 != zero)
        {
            lui t6, $4000
            or t4, t4, t6
        }

        andi t6, t5, $40
        if (t6 != zero)
        {
            lui t6, $8000
            or t4, t4, t6
        }

        sw t4, $10(t0)
        sll t6, t2, 2                       // words: all of the quadwords, the IOP's channel counts in fours
        sw t6, $14(t0)
        sw zero, $18(t0)
        sw zero, $1c(t0)
        lui t6, $3000                       // REF, or REFE on the last
        if (s1 == 1)
        {
            daddu t6, zero, zero
        }

        or t6, t6, t2
        sw t6, $20(t0)
        lw t4, $0(s0)
        srl t6, t4, 28
        if (t6 == 7)
        {
            andi t4, t4, $3fff              // scratchpad
            lui t6, $8000
            or t4, t4, t6
        }
        else
        {
            sll t4, t4, 3
            srl t4, t4, 3
        }

        sw t4, $24(t0)
        sw zero, $28(t0)
        sw zero, $2c(t0)
        lui t6, $2000                       // NEXT
        sw t6, $30(t0)
        addiu t6, t0, $40
        sll t6, t6, 3
        srl t6, t6, 3
        sw t6, $34(t0)
        sw zero, $38(t0)
        sw zero, $3c(t0)
        addiu t0, t0, $40
        addiu s1, s1, -1
        bne s1, zero, :SifSetDma.part
        addiu s0, s0, $10

    lui t9, $8001
    sw s2, :K.SifSeq(t9)
    call SifPump()
    return s2
}


//------------------------------------------------------------------------------
// If the channel is idle, count its request as done and start the next one
//------------------------------------------------------------------------------
fnc SifPump(void)
{
    setreg t0, $b000c400
    lw t1, $0(t0)
    andi t1, t1, $100
    if (t1 != zero)
    {
        return 0
    }

    lui t2, $8001
    lw t3, :K.SifHead(t2)                   // last request started
    sw t3, :K.SifDone(t2)
    lw t4, :K.SifSeq(t2)
    if (t3 == t4)
    {
        return 0
    }

    addiu t3, t3, 1
    sw t3, :K.SifHead(t2)
    andi t4, t3, 31
    sll t4, t4, 9
    setreg t5, $00018000
    addu t5, t5, t4
    sw zero, $20(t0)
    sw t5, $30(t0)
    addiu t5, zero, $184                    // chain, tag interrupts, start
    sw t5, $0(t0)
}


//------------------------------------------------------------------------------
// Negative = finished, 0 = running, positive = waiting
//------------------------------------------------------------------------------
fnc SifDmaStat(EE a0) \s0                               // id
{
    s0 = a0
    call SifPump()
    lui t2, $8001
    lw t0, :K.SifDone(t2)
    subu t0, t0, s0
    bgez t0, :SifDmaStat.done
    lw t0, :K.SifHead(t2)

    if (t0 == s0)
    {
        return 0
    }

    return 1

    SifDmaStat.done:
        return -1
}


//------------------------------------------------------------------------------
fnc SifSetDChain(void)
{
    setreg t0, $b000c000
    sw zero, $20(t0)
    addiu t1, zero, $184
    sw t1, $0(t0)
}


//------------------------------------------------------------------------------
fnc SifStopDma(void)
{
    setreg t0, $b000c000
    sw zero, $0(t0)
    sw zero, $20(t0)
    lw v0, $0(t0)
}


//==============================================================================
// Registers
//==============================================================================

//------------------------------------------------------------------------------
// 1 to 4 are the hardware registers, $80000000 and up are kept in memory
//------------------------------------------------------------------------------
fnc SifSetReg(EE a0, EE a1)                             // number, value
{
    bltz a0, :SifSetReg.soft
    addiu t0, a0, -1

    sltiu t1, t0, 4
    if (t1 == zero)
    {
        return 0
    }

    sll t0, t0, 4
    setreg t1, $b000f200
    addu t1, t1, t0
    sw a1, $0(t1)
    lw v0, $0(t1)
    return v0

    SifSetReg.soft:
        andi t0, a0, 31
        sll t0, t0, 2
        lui t1, $8001
        addu t0, t0, t1
        sw a1, :K.SifRegs(t0)
        return a1
}


//------------------------------------------------------------------------------
fnc SifGetReg(EE a0)                                    // number
{
    bltz a0, :SifGetReg.soft
    addiu t0, a0, -1

    sltiu t1, t0, 4
    if (t1 == zero)
    {
        return 0
    }

    sll t0, t0, 4
    setreg t1, $b000f200
    addu t1, t1, t0
    lw v0, $0(t1)                           // the IOP may be writing: read until two reads agree

    SifGetReg.again:
        lw t2, $0(t1)
        bne v0, t2, :SifGetReg.again
        daddu v0, t2, zero

    return v0

    SifGetReg.soft:
        andi t0, a0, 31
        sll t0, t0, 2
        lui t1, $8001
        addu t0, t0, t1
        lw v0, :K.SifRegs(t0)
}
