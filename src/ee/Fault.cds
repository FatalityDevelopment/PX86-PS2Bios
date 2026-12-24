/*******************************************************************************
 EE kernel - exceptions other than interrupts and system calls
 ******************************************************************************/


//==============================================================================
// Entry
//==============================================================================

//------------------------------------------------------------------------------
// k0 = cause code * 4. An installed handler gets the exception as it came, with
// only k0 and k1 changed, and leaves with eret. Without one: report and stop.
//------------------------------------------------------------------------------
Fault:
    lui k1, $8001
    addu k1, k1, k0
    lw k1, :K.ExceptionHandlers(k1)
    beq k1, zero, :Fault.report
    nop

    jr k1
    nop

    Fault.report:
        setreg k0, $8001c000
        sq ra, $1f0(k0)
        jal :SaveContext
        nop

        daddu s0, k0, zero
        setreg sp, $80070000
        mfc0 s1, cause
        srl t0, s1, 2
        andi t0, t0, 31
        slti t1, t0, 14
        if (t1 == zero)
        {
            addiu t0, zero, 14              // the last name: unknown
        }

        sll t0, t0, 2
        setreg t1, :FaultNames
        addu t0, t0, t1
        lw s2, $0(t0)
        lw s3, :Ctx.Epc(s0)
        call FaultReport(s0, s2, s3, s1)


//------------------------------------------------------------------------------
// Performance counter and debug exceptions keep their address in errorepc
//------------------------------------------------------------------------------
DebugFault:
    setreg k0, $8001c000
    sq ra, $1f0(k0)
    jal :SaveContext
    nop

    daddu s0, k0, zero
    setreg sp, $80070000
    mfc0 s1, cause
    hexcode $4013f000                       // mfc0 s3, errorepc
    call FaultReport(s0, :Text.Debug, s3, s1)


//==============================================================================
// Report
//==============================================================================

fnc FaultReport(EE a0, EE a1, EE a2, EE a3) \s0,s1,s2   // context, name, address, cause
{
    s0 = a0
    lui t0, $8001
    lw t0, :K.Current(t0)
    lw t0, :Th.Id(t0)
    mfc0 t1, badvaddr
    lw t2, :Ctx.Status(s0)
    call PrintFormatted(:Text.Fault, a1, a2, a3)

    s2 = s0
    for (s1 = 0; s1 < 8; s1++)
    {
        sll t0, s1, 2
        setreg t1, :RegisterNames
        addu t0, t0, t1
        lw a1, $0(t0)
        lw a2, $0(s2)
        lw a3, $10(s2)
        lw t0, $20(s2)
        lw t1, $30(s2)
        call PrintFormatted(:Text.Registers, a1, a2, a3)
        addiu s2, s2, $40
    }

    setreg t0, $b20000e0                    // red screen
    addiu t1, zero, $ff
    sd t1, $0(t0)

    FaultReport.halt:
        beq zero, zero, :FaultReport.halt
        nop
}


//==============================================================================
// Installing handlers
//==============================================================================

//------------------------------------------------------------------------------
// SetVTLBRefillHandler(code, func): codes 1 to 3, the TLB exceptions
//------------------------------------------------------------------------------
fnc SetTlbHandler(EE a0, EE a1)                         // code, func
{
    addiu t0, a0, -1
    sltiu t0, t0, 3
    if (t0 != zero)
    {
        sll t0, a0, 2
        lui t1, $8001
        addu t0, t0, t1
        sw a1, :K.ExceptionHandlers(t0)
    }
}


//------------------------------------------------------------------------------
// SetVCommonHandler(code, func): codes 4 to 15, except 8, the system calls
//------------------------------------------------------------------------------
fnc SetCommonHandler(EE a0, EE a1)                      // code, func
{
    addiu t0, a0, -4
    sltiu t0, t0, 12
    if (t0 != zero)
    {
        if (a0 != 8)
        {
            sll t0, a0, 2
            lui t1, $8001
            addu t0, t0, t1
            sw a1, :K.ExceptionHandlers(t0)
        }
    }
}


//------------------------------------------------------------------------------
// SetVInterruptHandler(line, func): 2 INTC, 3 DMAC, 7 processor timer; 0 gives
// the line back to the kernel
//------------------------------------------------------------------------------
fnc SetLineHandler(EE a0, EE a1)                        // line, func
{
    sltiu t0, a0, 8
    addiu t1, zero, $8c
    srlv t1, t1, a0
    and t0, t0, t1
    if (t0 == zero)
    {
        return 0
    }

    lui t1, $8001
    sll t2, a0, 2
    addu t2, t2, t1
    addiu t3, zero, $100
    sllv t3, t3, a0
    lw t4, :K.LineMask(t1)
    or t4, t4, t3
    if (a1 == zero)
    {
        xor t4, t4, t3
    }

    sw a1, :K.LineHandlers(t2)
    sw t4, :K.LineMask(t1)
}


//==============================================================================
// Text
//==============================================================================

FaultNames:
    hexcode :Text.Unknown                   // 0
    hexcode :Text.TlbModified               // 1
    hexcode :Text.TlbLoad                   // 2
    hexcode :Text.TlbStore                  // 3
    hexcode :Text.AddressLoad               // 4
    hexcode :Text.AddressStore              // 5
    hexcode :Text.BusFetch                  // 6
    hexcode :Text.BusData                   // 7
    hexcode :Text.Unknown                   // 8
    hexcode :Text.Break                     // 9
    hexcode :Text.Reserved                  // 10
    hexcode :Text.Coprocessor               // 11
    hexcode :Text.Overflow                  // 12
    hexcode :Text.Trap                      // 13
    hexcode :Text.Unknown                   // 14 and up

RegisterNames:
    hexcode :Text.R0
    hexcode :Text.R4
    hexcode :Text.R8
    hexcode :Text.R12
    hexcode :Text.R16
    hexcode :Text.R20
    hexcode :Text.R24
    hexcode :Text.R28

string Text.Fault "EE kernel: %s at %08x, cause %08x, thread %d, address %08x, status %08x\n"
string Text.Registers "  %s %08x %08x %08x %08x\n"
string Text.Unknown "exception"
string Text.TlbModified "write to a read-only page"
string Text.TlbLoad "TLB miss on load"
string Text.TlbStore "TLB miss on store"
string Text.AddressLoad "address error on load"
string Text.AddressStore "address error on store"
string Text.BusFetch "bus error on fetch"
string Text.BusData "bus error on data"
string Text.Break "breakpoint"
string Text.Reserved "reserved instruction"
string Text.Coprocessor "coprocessor unusable"
string Text.Overflow "overflow"
string Text.Trap "trap"
string Text.Debug "debug or counter exception"
string Text.R0 "zero at v0 v1"
string Text.R4 "a0 a1 a2 a3  "
string Text.R8 "t0 t1 t2 t3  "
string Text.R12 "t4 t5 t6 t7  "
string Text.R16 "s0 s1 s2 s3  "
string Text.R20 "s4 s5 s6 s7  "
string Text.R24 "t8 t9 k0 k1  "
string Text.R28 "gp sp fp ra  "
