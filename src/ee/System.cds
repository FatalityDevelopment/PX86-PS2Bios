/*******************************************************************************
 EE kernel - hardware setup, TLB, GS and small system calls
 ******************************************************************************/


//==============================================================================
// Hardware setup
//==============================================================================

fnc InitHardware(void)
{
    setreg t0, $b000f010                    // every INTC and DMAC mask bit off: writing a set bit clears it
    lw t1, $0(t0)
    sw t1, $0(t0)
    addiu t1, zero, $7fff
    sw t1, -$10(t0)

    setreg t0, $b000e010
    lw t1, $0(t0)
    srl t1, t1, 16
    sll t1, t1, 16
    ori t1, t1, $e3ff
    sw t1, $0(t0)

    setreg t0, $b000e000                    // DMA controller on
    addiu t1, zero, 1
    sw t1, $0(t0)

    setreg t0, $b0000010                    // timers stopped
    sw zero, $0(t0)
    sw zero, $800(t0)
    sw zero, $1000(t0)
    sw zero, $1800(t0)

    call ResetEE($7f)
    setreg t0, $b2001000                    // GS reset
    addiu t1, zero, $200
    sd t1, $0(t0)
    call GsPutImr($ff00)
    lui t0, $8001
    setreg t1, $d3012010                    // GMT-6 (US Central), English, 4:3
    sw t1, :K.OsdConfig(t0)
    setreg t1, $01026000                    // English, month/day/year, 12 hour clock
    sw t1, :K.OsdConfig2(t0)
    call SetGsCrt(1, 2, 1)                  // NTSC, interlaced
    call EnableDmac(6)
    setreg t0, $b000f220                    // tell the IOP that this side of the SIF is ready
    lui t1, 1
    sw t1, $0(t0)
}


//------------------------------------------------------------------------------
// Bits: 0 DMAC, 1 VU1, 2 VIF1, 3 GIF, 4 VU0, 5 VIF0, 6 IPU
//------------------------------------------------------------------------------
fnc ResetEE(EE a0)                                      // parts
{
    andi t0, a0, 1
    if (t0 != zero)                         // stop every channel except the two SIF ones
    {
        setreg t1, $b0008000
        sw zero, $0(t1)
        sw zero, $1000(t1)
        sw zero, $2000(t1)
        sw zero, $3000(t1)
        sw zero, $3400(t1)
        sw zero, $5000(t1)
        sw zero, $5400(t1)
    }

    addiu t2, zero, 1
    andi t0, a0, 4
    if (t0 != zero)
    {
        setreg t1, $b0003c10
        sw t2, $0(t1)
    }

    andi t0, a0, 8
    if (t0 != zero)
    {
        setreg t1, $b0003000
        sw t2, $0(t1)
    }

    andi t0, a0, $20
    if (t0 != zero)
    {
        setreg t1, $b0003810
        sw t2, $0(t1)
    }

    andi t0, a0, $40
    if (t0 != zero)
    {
        setreg t1, $b0002010
        lui t2, $4000
        sw t2, $0(t1)
    }

    andi t0, a0, $12
    if (t0 != zero)                         // VU0 and VU1 reset bits
    {
        daddu t1, zero, zero
        andi t0, a0, $10
        if (t0 != zero)
        {
            ori t1, t1, 2
        }

        andi t0, a0, 2
        if (t0 != zero)
        {
            ori t1, t1, $200
        }

        hexcode $48c9e000                   // ctc2 t1, FBRST
    }
}


//==============================================================================
// TLB
//==============================================================================

//------------------------------------------------------------------------------
// Address map: memory and registers appear at their physical address, memory
// again at $20000000 (uncached) and $30000000 (uncached accelerated), and the
// scratchpad at $70000000. Rows: mask, high, low even, low odd.
// Games write entries 1 to 12, then 13 to 30, with their own values while they run
// from memory, so memory has to be entry 30. Entries from 31 on are for programs.
//------------------------------------------------------------------------------
fnc InitTlb(void)
{
    mtc0 zero, wired
    daddu t1, zero, zero

    InitTlb.unused:                         // invalid, each with a page number of its own
        mtc0 t1, index
        mtc0 zero, pagemask
        sll t2, t1, 13
        lui t3, $e000
        addu t2, t2, t3
        mtc0 t2, entryhi
        mtc0 zero, entrylo0
        mtc0 zero, entrylo1
        tlbwi
        sltiu t2, t1, 47
        bne t2, zero, :InitTlb.unused
        addiu t1, t1, 1

    setreg t0, :TlbRows
    daddu t1, zero, zero

    InitTlb.row:
        lw a0, $0(t0)
        lw a1, $4(t0)
        lw a2, $8(t0)
        lw a3, $c(t0)

        mtc0 t1, index
        mtc0 a0, pagemask
        mtc0 a1, entryhi
        mtc0 a2, entrylo0
        mtc0 a3, entrylo1

        tlbwi
        addiu t0, t0, $10
        addiu t2, zero, 24
        beq t1, t2, :InitTlb.end
        addiu t1, t1, -1                    // entry 0, then 30 down to 24

        bgez t1, :InitTlb.row
        nop

        beq zero, zero, :InitTlb.row
        addiu t1, zero, 30

    InitTlb.end:
        addiu v0, zero, 31
        mtc0 v0, wired
        return v0
}

TlbRows:
    hexcode $00000000                       // scratchpad, 16 KB
    hexcode $70000000
    hexcode $80000007
    hexcode $00000007

    hexcode $01ffe000                       // memory, 32 MB cached
    hexcode $00000000
    hexcode $0000001f
    hexcode $0004001f

    hexcode $01ffe000                       // memory, uncached
    hexcode $20000000
    hexcode $00000017
    hexcode $00040017

    hexcode $01ffe000                       // memory, uncached accelerated
    hexcode $30000000
    hexcode $0000003f
    hexcode $0004003f

    hexcode $01ffe000                       // EE registers and VU memory
    hexcode $10000000
    hexcode $00400017
    hexcode $00440017

    hexcode $01ffe000                       // GS registers
    hexcode $12000000
    hexcode $00480017
    hexcode $004c0017

    hexcode $01ffe000                       // IOP memory window and ROM1
    hexcode $1c000000
    hexcode $00700017
    hexcode $00740017

    hexcode $01ffe000                       // ROM0
    hexcode $1e000000
    hexcode $00780017
    hexcode $007c0017


//------------------------------------------------------------------------------
// SetTlbEntry(index, mask, high, low0, low1)
//------------------------------------------------------------------------------
fnc SetTlbEntry(EE a0, EE a1, EE a2, EE a3)             // index, mask, high, low0
{
    sltiu t1, a0, 48
    if (t1 == zero)
    {
        return -1
    }

    mtc0 a0, index
    mtc0 a1, pagemask
    mtc0 a2, entryhi
    mtc0 a3, entrylo0
    mtc0 t0, entrylo1

    tlbwi
    return a0
}


//------------------------------------------------------------------------------
// PutTlbEntry(mask, high, low0, low1): the first free entry
//------------------------------------------------------------------------------
fnc PutTlbEntry(EE a0, EE a1, EE a2, EE a3)             // mask, high, low0, low1
{
    daddu t9, a0, zero
    daddu t8, a1, zero
    daddu t7, a2, zero
    daddu t6, a3, zero

    addiu t1, zero, 31

    PutTlbEntry.scan:
        mtc0 t1, index
        tlbr
        mfc0 t2, entrylo0
        mfc0 t3, entrylo1
        or t2, t2, t3
        andi t2, t2, 2
        beq t2, zero, :PutTlbEntry.found
        sltiu t2, t1, 47

        bne t2, zero, :PutTlbEntry.scan
        addiu t1, t1, 1

    return -1

    PutTlbEntry.found:
        daddu t0, t6, zero
        call SetTlbEntry(t1, t9, t8, t7)
}


//------------------------------------------------------------------------------
// GetTlbEntry(index, *mask, *high, *low0, *low1)
//------------------------------------------------------------------------------
fnc GetTlbEntry(EE a0, EE a1, EE a2, EE a3)             // index, mask, high, low0
{
    sltiu t1, a0, 48
    if (t1 == zero)
    {
        return -1
    }

    mtc0 a0, index
    tlbr
    mfc0 t1, pagemask
    sw t1, $0(a1)
    mfc0 t1, entryhi
    sw t1, $0(a2)
    mfc0 t1, entrylo0
    sw t1, $0(a3)
    mfc0 t1, entrylo1
    sw t1, $0(t0)
    return a0
}


//------------------------------------------------------------------------------
// ProbeTlbEntry(high, *mask, *low0, *low1): the index, or -1
//------------------------------------------------------------------------------
fnc ProbeTlbEntry(EE a0, EE a1, EE a2, EE a3)           // high, mask, low0, low1
{
    mtc0 a0, entryhi
    tlbp
    mfc0 v0, index
    bltz v0, :ProbeTlbEntry.none
    nop

    tlbr
    mfc0 t1, pagemask
    sw t1, $0(a1)
    mfc0 t1, entrylo0
    sw t1, $0(a2)
    mfc0 t1, entrylo1
    sw t1, $0(a3)
    return v0

    ProbeTlbEntry.none:
        return -1
}


//------------------------------------------------------------------------------
// ExpandScratchPad(page): memory from page on, 8 KB, continues the scratchpad at
// $70004000. 0 takes it away again.
//------------------------------------------------------------------------------
fnc ExpandScratchPad(EE a0) \s0
{
    andi t0, a0, $fff
    if (t0 != zero)
    {
        return -1
    }

    s0 = a0
    setreg a2, $70004000
    mtc0 a2, entryhi
    tlbp
    mfc0 t9, index
    if (s0 == zero)
    {
        bltz t9, :ExpandScratchPad.done
        sll t1, t9, 13

        lui a2, $e000
        addu a2, a2, t1
        daddu t0, zero, zero
        call SetTlbEntry(t9, 0, a2, 0)

        ExpandScratchPad.done:
            return 0
    }

    srl a3, s0, 6
    addiu t0, a3, $5f                       // the second page
    addiu a3, a3, $1f                       // cached, writable, valid, global
    bltz t9, :ExpandScratchPad.new
    nop

    call SetTlbEntry(t9, 0, a2, a3)
    return 0

    ExpandScratchPad.new:
        daddu t8, t0, zero
        call PutTlbEntry(0, a2, a3, t8)
        sra v0, v0, 31                      // an index gives 0, a full TLB -1
}


//==============================================================================
// Processor registers
//==============================================================================

//------------------------------------------------------------------------------
// CpuConfig(value): the switches are for the caches; returns what is set
//------------------------------------------------------------------------------
fnc CpuConfig(EE a0)                                    // value
{
    mfc0 v0, config
}


//------------------------------------------------------------------------------

GetCop0:                                    // number in a0; each row is jr ra / mfc0 v0, $n
    andi t0, a0, 31
    sll t0, t0, 3
    setreg t1, :GetCop0.table
    addu t0, t0, t1
    jr t0
    nop

    GetCop0.table:
        jr ra
        hexcode $40020000
        jr ra
        hexcode $40020800
        jr ra
        hexcode $40021000
        jr ra
        hexcode $40021800
        jr ra
        hexcode $40022000
        jr ra
        hexcode $40022800
        jr ra
        hexcode $40023000
        jr ra
        hexcode $40023800
        jr ra
        hexcode $40024000
        jr ra
        hexcode $40024800
        jr ra
        hexcode $40025000
        jr ra
        hexcode $40025800
        jr ra
        hexcode $40026000
        jr ra
        hexcode $40026800
        jr ra
        hexcode $40027000
        jr ra
        hexcode $40027800
        jr ra
        hexcode $40028000
        jr ra
        hexcode $40028800
        jr ra
        hexcode $40029000
        jr ra
        hexcode $40029800
        jr ra
        hexcode $4002a000
        jr ra
        hexcode $4002a800
        jr ra
        hexcode $4002b000
        jr ra
        hexcode $4002b800
        jr ra
        hexcode $4002c000
        jr ra
        hexcode $4002c800
        jr ra
        hexcode $4002d000
        jr ra
        hexcode $4002d800
        jr ra
        hexcode $4002e000
        jr ra
        hexcode $4002e800
        jr ra
        hexcode $4002f000
        jr ra
        hexcode $4002f800


//==============================================================================
// System configuration
//==============================================================================

fnc SetOsdConfig(EE a0)                                 // config
{
    lw t0, $0(a0)
    lui t1, $8001
    sw t0, :K.OsdConfig(t1)
}


//------------------------------------------------------------------------------
fnc GetOsdConfig(EE a0)                                 // config
{
    lui t1, $8001
    lw t0, :K.OsdConfig(t1)
    sw t0, $0(a0)
}


//------------------------------------------------------------------------------
// (config, size, offset) in a 128 byte block
//------------------------------------------------------------------------------
fnc SetOsdConfig2(EE a0, EE a1, EE a2)                  // config, size, offset
{
    setreg t0, $80010030
    addu t0, t0, a2
    addu t1, a1, a2
    sltiu t1, t1, 129
    if (t1 != zero)
    {
        daddu t2, a0, zero
        daddu t3, a1, zero
        call CopyBytes(t0, t2, t3)
    }
}


//------------------------------------------------------------------------------
fnc GetOsdConfig2(EE a0, EE a1, EE a2)                  // config, size, offset
{
    setreg t0, $80010030
    addu t0, t0, a2
    addu t1, a1, a2
    sltiu t1, t1, 129
    if (t1 != zero)
    {
        daddu t3, a1, zero
        call CopyBytes(a0, t0, t3)
    }
}


//==============================================================================
// Small system calls
//==============================================================================

fnc GetMemorySize(void)
{
    setreg v0, $02000000
}


//------------------------------------------------------------------------------
fnc ReturnZero(void)
{
    return 0
}


//------------------------------------------------------------------------------
// Interrupt2Iop(cause): sets the cause's flag, then interrupts the IOP
//------------------------------------------------------------------------------
fnc InterruptIop(EE a0)                                 // cause
{
    sltiu t0, a0, 32
    if (t0 == zero)
    {
        return -1
    }

    addiu t1, zero, 1
    sllv t1, t1, a0
    setreg t0, $b000f220
    sw t1, $0(t0)
    addiu t0, t0, $20
    lui t1, $0004
    sw t1, $0(t0)
    return 0
}


//------------------------------------------------------------------------------
// Where a system call's function is kept. On a console the interrupt handlers follow
// the table, and programs that bring their own alarms install the one of timer 3 as
// number Syscall.Alarms. No other number past the table has an entry: 0.
//------------------------------------------------------------------------------
define Syscall.Alarms       $12c

fnc SyscallEntry(EE a0)                                 // number
{
    lui t1, $8001
    sltiu t0, a0, 256
    if (t0 != zero)
    {
        sll t0, a0, 2
        addu t0, t0, t1
        addiu v0, t0, :K.Syscalls
        return v0
    }

    addiu t0, zero, :Syscall.Alarms
    if (a0 == t0)
    {
        addiu v0, t1, :K.AlarmHandler
        return v0
    }

    return 0
}


//------------------------------------------------------------------------------
// Installs a system call; the old one stays reachable through GetSyscall
//------------------------------------------------------------------------------
fnc SetSyscall(EE a0, EE a1)                            // number, func
{
    call SyscallEntry(a0)
    if (v0 != zero)
    {
        sw a1, $0(v0)
    }
}


//------------------------------------------------------------------------------
fnc GetSyscall(EE a0)                                   // number
{
    call SyscallEntry(a0)
    if (v0 != zero)
    {
        lw v0, $0(v0)
    }
}


//==============================================================================
// Memory
//==============================================================================

fnc CopyBytes(EE a0, EE a1, EE a2)                      // to, from, count
{
    daddu v0, a0, zero
    while (a2 != zero)
    {
        lbu t9, $0(a1)
        sb t9, $0(a0)
        addiu a0, a0, 1
        addiu a1, a1, 1
        addiu a2, a2, -1
    }
}


//------------------------------------------------------------------------------
// FindAddress(from, to, value): where a word is, or 0
//------------------------------------------------------------------------------
fnc FindAddress(EE a0, EE a1, EE a2)                    // from, to, value
{
    sll a2, a2, 0

    FindAddress.next:
        sltu t0, a0, a1
        beq t0, zero, :FindAddress.none
        nop

        lw t0, $0(a0)
        bne t0, a2, :FindAddress.next
        addiu a0, a0, 4

    addiu v0, a0, -4
    return v0

    FindAddress.none:
        return 0
}
