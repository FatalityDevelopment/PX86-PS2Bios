/*******************************************************************************
 IOP kernel - interrupts (library intrman) and vertical blank (library vblank)

 Numbers: 0 to 31 are the bits of $bf801070. $20 to $26 and $28 to $2d are the DMA
 channels 0 to 6 and 7 to 12, which share bit 3. A handler returns 0 to have
 its interrupt switched off.
 ******************************************************************************/


//==============================================================================
// Handlers
//==============================================================================

fnc RegisterIrq(EE a0, EE a1, EE a2, EE a3)             // number, mode, function, argument
{
    andi a0, a0, $ff
    sltiu t0, a0, 64
    if (t0 == zero)
    {
        return -101
    }

    sll t0, a0, 3
    lw t1, :V.Irq(t0)
    if (t1 != zero)
    {
        return -104
    }

    sw a2, :V.Irq(t0)
    sw a3, $5204(t0)
    return 0
}


//------------------------------------------------------------------------------
fnc ReleaseIrq(EE a0)
{
    andi a0, a0, $ff
    sltiu t0, a0, 64
    if (t0 == zero)
    {
        return -101
    }

    sll t0, a0, 3
    lw t1, :V.Irq(t0)
    if (t1 == zero)
    {
        return -105
    }

    sw zero, :V.Irq(t0)
    return 0
}


//==============================================================================
// Interrupt masks
//==============================================================================

//------------------------------------------------------------------------------
// Mask register and bit of an interrupt number: t0 = address, t1 = bits, t2 = tag bit
//------------------------------------------------------------------------------
IrqPlace:
    andi t3, a0, $ff
    addiu t1, zero, 1
    lui t0, $bf80
    sltiu t4, t3, $20
    bne t4, zero, :IrqPlace.line
    sltiu t4, t3, $28

    bne t4, zero, :IrqPlace.low
    addiu t3, t3, -$10                      // bit 16 + channel

    ori t0, t0, $1574                       // channels 7 to 12
    addiu t3, t3, -8                        // bit 16 + channel - 7
    jr ra
    sllv t1, t1, t3

    IrqPlace.low:
        ori t0, t0, $10f4                   // channels 0 to 6
        jr ra
        sllv t1, t1, t3

    IrqPlace.line:
        ori t0, t0, $1074
        jr ra
        sllv t1, t1, t3


//------------------------------------------------------------------------------
fnc EnableIrq(EE a0) \s0
{
    call IntOff()
    jal :IrqPlace
    s0 = v0

    lw t2, $0(t0)
    andi t3, a0, $e0
    if (t3 != zero)
    {
        setreg t3, $00ffffff                // the flag bits clear when written as 1
        and t2, t2, t3
        or t2, t2, t1
        sw t2, $0(t0)
        andi t3, a0, $300                   // also at tags with an interrupt flag: bit = channel
        if (t3 != zero)
        {
            andi t3, a0, $1f
            sltiu t4, t3, 8
            if (t4 == zero)
            {
                addiu t3, t3, -1
            }

            addiu t4, zero, 1
            sllv t4, t4, t3
            setreg t5, $bf801574
            lw t6, $0(t5)
            setreg t7, $00ffffff
            and t6, t6, t7
            or t6, t6, t4
            sw t6, $0(t5)
        }

        setreg t0, $bf8010f4                // master enable, and the shared line
        lw t2, $0(t0)
        setreg t3, $00ffffff
        and t2, t2, t3
        lui t3, $0080
        or t2, t2, t3
        sw t2, $0(t0)

        setreg t0, $bf801074
        lw t2, $0(t0)
        ori t2, t2, 8
        sw t2, $0(t0)
    }
    else
    {
        or t2, t2, t1
        sw t2, $0(t0)
    }

    call IntOn(s0)
    return 0
}


//------------------------------------------------------------------------------
fnc DisableIrq(EE a0, EE a1) \s0,s1,s2
{
    s1 = a1
    andi s2, a0, $ff
    call IntOff()
    jal :IrqPlace
    s0 = v0

    lw t2, $0(t0)
    and t3, t2, t1
    if (t3 == zero)
    {
        call IntOn(s0)
        if (s1 != zero)
        {
            addiu t0, zero, -103
            sw t0, $0(s1)
        }

        return -103
    }

    xor t2, t2, t1
    sltiu t3, s2, $20
    if (t3 == zero)
    {
        setreg t3, $00ffffff
        and t2, t2, t3
    }

    sw t2, $0(t0)
    if (s1 != zero)
    {
        sw s2, $0(s1)
    }

    call IntOn(s0)
    return 0
}


//==============================================================================
// Processor interrupt state
//==============================================================================

fnc CpuDisable(void)
{
    call IntOff()
    if (v0 == zero)
    {
        return -102
    }

    return 0
}


//------------------------------------------------------------------------------
fnc CpuEnable(void)
{
    call IntOn(1)
    return 0
}


//------------------------------------------------------------------------------
fnc CpuSuspend(EE a0)
{
    call IntOff()
    sw v0, $0(a0)
    if (v0 == zero)
    {
        return -102
    }

    return 0
}


//------------------------------------------------------------------------------
fnc CpuResume(EE a0)
{
    call IntOn(a0)
    return 0
}


//------------------------------------------------------------------------------
// function, up to three arguments; runs with interrupts off
//------------------------------------------------------------------------------
fnc CallInKernel(EE a0, EE a1, EE a2, EE a3) \s0,s1
{
    s1 = a0
    call IntOff()
    s0 = v0
    addu a0, a1, zero
    addu a1, a2, zero
    jalr s1
    addu a2, a3, zero
    s1 = v0
    call IntOn(s0)
    return s1
}


//------------------------------------------------------------------------------
fnc InInterrupt(void)
{
    lw v0, :V.Nest(zero)
    sltu v0, zero, v0
}


//==============================================================================
// Thread manager hooks
//==============================================================================

fnc SetNewContext(EE a0)
{
    sw a0, :V.NewContext(zero)
}


//------------------------------------------------------------------------------
fnc ClearNewContext(void)
{
    sw zero, :V.NewContext(zero)
}


//------------------------------------------------------------------------------
fnc SetPreempt(EE a0)
{
    sw a0, :V.Preempt(zero)
}


//------------------------------------------------------------------------------
fnc ClearPreempt(void)
{
    sw zero, :V.Preempt(zero)
}


//==============================================================================
// Dispatch
//==============================================================================

fnc DispatchInterrupts(void) \s0,s1
{
    while (1)
    {
        setreg t0, $bf801070
        lw s0, $0(t0)
        lw t1, $4(t0)
        and s0, s0, t1
        if (s0 == zero)
        {
            break
        }

        s1 = 0

        DispatchInterrupts.find:
            srlv t1, s0, s1
            andi t1, t1, 1
            beq t1, zero, :DispatchInterrupts.find
            addiu s1, s1, 1

        addiu s1, s1, -1
        addiu t1, zero, 1
        sllv t1, t1, s1
        nor t1, t1, zero
        sw t1, $0(t0)                       // writing 0 acknowledges
        if (s1 == 3)
        {
            call DispatchDma($10f4, $20)
            call DispatchDma($1574, $28)
        }
        else
        {
            call RunIrq(s1)
        }
    }
}


//------------------------------------------------------------------------------
fnc DispatchDma(EE a0, EE a1) \s0,s1,s2                 // register, first interrupt number
{
    lui t0, $bf80
    or s0, a0, t0
    s1 = a1
    for (s2 = 0; s2 < 7; s2++)
    {
        lw t0, $0(s0)
        addiu t1, s2, 24
        srlv t1, t0, t1
        andi t1, t1, 1
        if (t1 != zero)
        {
            setreg t1, $00ffffff
            and t0, t0, t1
            lui t1, $0100
            sllv t1, t1, s2
            or t0, t0, t1
            sw t0, $0(s0)                   // acknowledge this channel only
            addu a0, s1, s2
            call RunIrq(a0)
        }
    }
}


//------------------------------------------------------------------------------
fnc RunIrq(EE a0) \s0
{
    s0 = a0
    sll t0, a0, 3
    lw t1, :V.Irq(t0)
    if (t1 == zero)
    {
        call DisableIrq(s0, 0)
        return 0
    }

    jalr t1
    lw a0, $5204(t0)
    if (v0 == zero)
    {
        call DisableIrq(s0, 0)
    }
}


//==============================================================================
// Vertical blank (library vblank)
//==============================================================================

fnc InitVblank(void)
{
    call RegisterIrq(0, 1, :OnVblank, 0)
    call RegisterIrq(11, 1, :OnVblank, 1)
    call EnableIrq(0)
    call EnableIrq(11)
}


//------------------------------------------------------------------------------
fnc OnVblank(EE a0) \s0,s1                              // 0 start, 1 end
{
    s1 = a0
    lw t0, :V.VblankEvent(zero)
    if (t0 != zero)
    {
        addiu t1, a0, 1
        call EventCall(7, t0, t1)           // wake the waiting threads, then lower the bits again
        lw t0, :V.VblankEvent(zero)
        call EventCall(9, t0, 0)
    }

    for (s0 = 0; s0 < 256; s0 += 16)
    {
        lw t0, :V.Vblank(s0)
        if (t0 != zero)
        {
            lw t1, $5404(s0)
            if (t1 == s1)
            {
                jalr t0
                lw a0, $5408(s0)
                if (v0 == zero)
                {
                    sw zero, :V.Vblank(s0)
                }
            }
        }
    }

    return 1
}


//------------------------------------------------------------------------------
fnc AddVblankHandler(EE a0, EE a1, EE a2, EE a3)        // when, priority, function, argument
{
    addu t0, zero, zero

    AddVblankHandler.scan:
        lw t1, :V.Vblank(t0)
        beq t1, zero, :AddVblankHandler.found
        sltiu t1, t0, 240

        bne t1, zero, :AddVblankHandler.scan
        addiu t0, t0, 16

    return -400

    AddVblankHandler.found:
        andi a0, a0, 1
        sw a0, $5404(t0)
        sw a3, $5408(t0)
        sw a2, :V.Vblank(t0)
        return 0
}


//------------------------------------------------------------------------------
fnc RemoveVblankHandler(EE a0, EE a1)                   // when, function
{
    for (t0 = 0; t0 < 256; t0 += 16)
    {
        lw t1, :V.Vblank(t0)
        if (t1 == a1)
        {
            lw t2, $5404(t0)
            if (t2 == a0)
            {
                sw zero, :V.Vblank(t0)
                return 0
            }
        }
    }

    return -105
}


//==============================================================================
// Waiting for the vertical blank
//==============================================================================

//------------------------------------------------------------------------------
// EventCall(number, a, b): a function of the thread manager's event flag library
//------------------------------------------------------------------------------
fnc EventCall(EE a0, EE a1, EE a2) \s0
{
    s0 = a0
    addu t8, a1, zero
    addu t9, a2, zero
    call QueryLibrary(:EventLibrary)
    if (v0 == zero)
    {
        return 0
    }

    sll t0, s0, 2
    addu t0, t0, v0
    lw t0, $0(t0)
    addu a0, t8, zero
    addu a1, t9, zero
    addu a2, zero, zero
    jalr t0
    addu a3, zero, zero
}

EventLibrary:
    hexcode 0
    hexcode 0
    hexcode $00000101
    hexcode $76656874                       // "thevent"
    hexcode $00746e65


//------------------------------------------------------------------------------
fnc WaitVblankStart(void)
{
    call WaitVblank(1)
}


//------------------------------------------------------------------------------
fnc WaitVblankEnd(void)
{
    call WaitVblank(2)
}


//------------------------------------------------------------------------------
fnc WaitVblank(EE a0) \s0
{
    s0 = a0
    lw t0, :V.VblankEvent(zero)
    if (t0 == zero)
    {
        call EventCall(4, :VblankEventParam, 0)
        sw v0, :V.VblankEvent(zero)
    }

    lw t0, :V.VblankEvent(zero)
    call EventCall(10, t0, s0)
}

VblankEventParam:                           // attributes (several threads may wait), option, first bits
    hexcode 2
    hexcode 0
    hexcode 0
