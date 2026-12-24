/*******************************************************************************
 SIFMAN - transfers between the IOP and the EE (library sifman)

 Requests collect in one of two tables while the channel sends the other. A request's
 id is the number of its table << 16, its place there << 8 and its number of parts.
 ******************************************************************************/

ModuleId:
    hexcode :ModuleId.name
    hexcode $00000101

string ModuleId.name "SIF_manager"


//==============================================================================
// Start
//==============================================================================

fnc Start(void)
{
    setreg a0, :Library
    jal :QueryLibrary
    nop

    if (v0 != zero)
    {
        return 1                            // there is one already: leave
    }

    setreg a0, :Library
    jal :RegisterLibrary
    nop

    return 0
}


//------------------------------------------------------------------------------
// Library table; an entry is found by its place, counted from 0
//------------------------------------------------------------------------------
Library:
    hexcode $41c00000
    hexcode 0
    hexcode $00000101
    hexcode $6d666973                       // "sifman"
    hexcode $00006e61
    hexcode :Nothing                        // 0
    hexcode :Nothing                        // 1
    hexcode :Stop                           // 2
    hexcode :Nothing                        // 3
    hexcode :Dma2Init                       // 4
    hexcode :Init                           // 5
    hexcode :SetDChain                      // 6
    hexcode :SetDma                         // 7
    hexcode :DmaStat                        // 8
    hexcode :SetOneDma                      // 9
    hexcode :SendSync                       // 10
    hexcode :IsSending                      // 11
    hexcode :Dma0Transfer                   // 12
    hexcode :SendSync                       // 13
    hexcode :IsSending                      // 14
    hexcode :Dma1Transfer                   // 15
    hexcode :Dma1Sync                       // 16
    hexcode :Dma1Sending                    // 17
    hexcode :Dma2Transfer                   // 18
    hexcode :Dma2Sync                       // 19
    hexcode :Dma2Sending                    // 20
    hexcode :GetMSFlag                      // 21
    hexcode :SetMSFlag                      // 22
    hexcode :GetSMFlag                      // 23
    hexcode :SetSMFlag                      // 24
    hexcode :GetMainAddr                    // 25
    hexcode :GetSubAddr                     // 26
    hexcode :SetSubAddr                     // 27
    hexcode :OnSent                         // 28
    hexcode :CheckInit                      // 29
    hexcode :SetDmaHandler                  // 30
    hexcode :ResetDmaHandler                // 31
    hexcode :SetDmaIntr                     // 32
    hexcode 0


//------------------------------------------------------------------------------
Nothing:
    jr ra
    addu v0, zero, zero


//------------------------------------------------------------------------------
// Hardware
//------------------------------------------------------------------------------
define Hw.Dma2          $10a0               // at $bf800000: address, block, control, chain
define Hw.Enable        $10f0               // DMA channels 0 to 6
define Hw.Dma0          $1520               // SIF0, channel 9: to the EE
define Hw.Dma1          $1530               // SIF1, channel 10: from the EE
define Hw.EnableHigh    $1570               // DMA channels 7 to 12

define Sif.Main         $00                 // at $bd000000: where the EE receives
define Sif.Sub          $10                 // where the IOP receives
define Sif.MainFlag     $20                 // the EE sets bits, the IOP clears them
define Sif.SubFlag      $30                 // the IOP sets bits, the EE clears them
define Sif.Control      $40

define Irq.Sif0         $2a


//------------------------------------------------------------------------------
// Variables
//------------------------------------------------------------------------------
V:
    addradd 28

define V.Ready          $00                 // Init was here
define V.Table          $04                 // the table that collects requests
define V.Count          $08                 // entries in it
define V.Batch          $0c                 // its number
define V.Function       $10                 // called after every transfer
define V.Argument       $14
define V.First          $18                 // oldest and next notice, counted without end
define V.Next           $1c


//==============================================================================
// Setup
//==============================================================================

fnc Init(void) \s0
{
    setreg s0, :V
    lw t0, :V.Ready(s0)
    if (t0 != zero)
    {
        return 1
    }

    addiu t0, zero, 1
    sw t0, :V.Ready(s0)
    setreg t0, :Table.A
    sw t0, :V.Table(s0)

    lui t0, $bf80
    lw t1, :Hw.EnableHigh(t0)
    ori t1, t1, $8800                       // channels 9 and 10 on
    sw t1, :Hw.EnableHigh(t0)
    sw zero, $1528(t0)
    sw zero, $1538(t0)

    addiu a0, zero, :Irq.Sif0
    addiu a1, zero, 1
    setreg a2, :OnSent
    jal :RegisterIrq
    addu a3, zero, zero

    jal :EnableIrq
    addiu a0, zero, :Irq.Sif0

    call SetDChain()
    lui t0, $bd00
    sw zero, :Sif.Sub(t0)
    lui a0, 1                               // the EE may start
    jal :SetSMFlag
    nop

    return 1
}


//------------------------------------------------------------------------------
CheckInit:
    setreg v0, :V
    jr ra
    lw v0, :V.Ready(v0)


//------------------------------------------------------------------------------
fnc Stop(void)
{
    jal :DisableIrq
    addiu a0, zero, :Irq.Sif0

    lui t0, $bf80
    sw zero, $1528(t0)
    sw zero, $1538(t0)
}


//------------------------------------------------------------------------------
// Sets a bit of the control register, which flips the bits it is given
//------------------------------------------------------------------------------
ControlBit:                                 // a0 = bit
    lui t0, $bd00
    lw t1, :Sif.Control(t0)
    and t1, t1, a0
    bne t1, zero, :ControlBit.end
    nop

    sw a0, :Sif.Control(t0)

    ControlBit.end:
        jr ra
        nop


//==============================================================================
// Requests to send
//==============================================================================

//------------------------------------------------------------------------------
// A part of a request: address here, address on the EE, size, attributes. A table
// entry: address here, words, then the tag for the EE's channel: size and address.
//------------------------------------------------------------------------------
define Part.From        $00
define Part.To          $04
define Part.Size        $08
define Part.Flags       $0c                 // 2 tell the IOP, 4 tell the EE, 8 to the scratchpad


//------------------------------------------------------------------------------
// SetDma(parts, count): returns the request's id, or 0 if there is no room
//------------------------------------------------------------------------------
SetDma:
    addu a2, zero, zero


//------------------------------------------------------------------------------
// SetDmaIntr(parts, count, function, argument): also calls the function afterwards
//------------------------------------------------------------------------------
fnc SetDmaIntr(EE a0, EE a1, EE a2, EE a3) \s0,s1,s2,s3,s4,s5
{
    s0 = a0
    s1 = a1
    s3 = a2
    s4 = a3
    addiu sp, sp, -$18
    jal :CpuSuspend
    addiu a0, sp, $10

    addu s5, zero, zero                     // id
    setreg s2, :V
    blez s1, :SetDmaIntr.end
    lw t2, :V.Count(s2)

    addu t0, t2, s1
    sltiu t0, t0, 33
    beq t0, zero, :SetDmaIntr.end
    nop

    beq s3, zero, :SetDmaIntr.room
    lw t3, :V.Next(s2)

    lw t0, :V.First(s2)
    subu t0, t3, t0
    sltiu t0, t0, 64
    beq t0, zero, :SetDmaIntr.end
    nop

    SetDmaIntr.room:
        lw t0, :V.Batch(s2)
        sll s5, t0, 16
        sll t0, t2, 8
        or s5, s5, t0
        or s5, s5, s1
        beq s3, zero, :SetDmaIntr.table
        andi t0, t3, 63

        sll t0, t0, 4                       // a notice: id, function, argument
        setreg t1, :Notices
        addu t0, t0, t1
        sw s5, $0(t0)
        sw s3, $4(t0)
        sw s4, $8(t0)
        addiu t3, t3, 1
        sw t3, :V.Next(s2)

    SetDmaIntr.table:
        lw t1, :V.Table(s2)
        sll t0, t2, 4
        addu t1, t1, t0
        beq t2, zero, :SetDmaIntr.part
        addu t2, t2, s1

        lw t0, $fff0(t1)                    // the entry before is not the last any more
        sll t0, t0, 8
        srl t0, t0, 8
        sw t0, $fff0(t1)

    SetDmaIntr.part:
        call WriteEntry(t1, s0)
        addiu s0, s0, $10
        addiu s1, s1, -1
        bne s1, zero, :SetDmaIntr.part
        addiu t1, t1, $10

    lw t0, $fff0(t1)                        // $80000000 ends the table
    lui t3, $8000
    or t0, t0, t3
    lw t3, $fffc(s0)
    andi t3, t3, 2
    sll t3, t3, 29
    or t0, t0, t3
    sw t0, $fff0(t1)
    sw t2, :V.Count(s2)
    call Send()

    SetDmaIntr.end:
        jal :CpuResume
        lw a0, $10(sp)

        addiu sp, sp, $18
        return s5
}


//------------------------------------------------------------------------------
// Turns a part into a table entry. Changes only t4 to t7.
//------------------------------------------------------------------------------
fnc WriteEntry(EE t1, EE s0)                            // entry, part
{
    lw t4, :Part.From(s0)
    sll t4, t4, 8
    srl t4, t4, 8
    sw t4, $0(t1)

    lw t4, :Part.Size(s0)
    addiu t5, t4, 3
    srl t5, t5, 2
    sw t5, $4(t1)
    addiu t4, t4, 15
    srl t4, t4, 4
    lui t5, $1000                           // the EE reads a tag after this data
    or t4, t4, t5
    lw t6, :Part.Flags(s0)
    andi t5, t6, 4
    sll t5, t5, 29
    or t4, t4, t5
    sw t4, $8(t1)

    lw t4, :Part.To(s0)
    setreg t5, $1fffffff
    and t4, t4, t5
    andi t5, t6, 8
    sll t5, t5, 28
    or t4, t4, t5
    sw t4, $c(t1)
}


//------------------------------------------------------------------------------
// Sends what has collected if the channel is free. Interrupts are off.
//------------------------------------------------------------------------------
fnc Send(void)
{
    lui t0, $bf80
    lw t1, $1528(t0)
    lui t2, $0100
    and t1, t1, t2
    if (t1 != zero)
    {
        return 0
    }

    setreg t3, :V
    lw t1, :V.Count(t3)
    if (t1 == zero)
    {
        return 0
    }

    sw zero, :V.Count(t3)
    lw t1, :V.Batch(t3)
    addiu t1, t1, 1
    andi t1, t1, $ffff
    sw t1, :V.Batch(t3)

    lw a0, :V.Table(t3)                     // the other table collects now
    setreg t1, :Table.A
    if (a0 == t1)
    {
        setreg t1, :Table.B
    }

    sw t1, :V.Table(t3)
    call SendTable(a0)
}


//------------------------------------------------------------------------------
fnc SendTable(EE a0)
{
    lui t2, $bf80
    sw zero, $1528(t2)
    sw a0, $152c(t2)
    jal :ControlBit
    addiu a0, zero, $20

    addiu t0, zero, $20                     // words a block
    sw t0, $1524(t2)
    setreg t0, $01000701                    // from memory, chain, start
    sw t0, $1528(t2)
}


//------------------------------------------------------------------------------
// DmaStat(id): 1 waiting, 0 on its way, -1 finished
//------------------------------------------------------------------------------
DmaStat:
    setreg t0, :V
    lw t1, :V.Batch(t0)
    srl t2, a0, 16
    bne t1, t2, :DmaStat.sent
    lw t3, :V.Count(t0)

    srl t2, a0, 8
    andi t2, t2, $ff
    sltu v0, t2, t3
    bne v0, zero, :DmaStat.end
    nop

    jr ra
    addiu v0, zero, -1

    DmaStat.sent:
        addiu t1, t1, -1
        andi t1, t1, $ffff
        bne t1, t2, :DmaStat.end
        addiu v0, zero, -1

        lui t0, $bf80
        lw t0, $1528(t0)
        lui t1, $0100
        and t0, t0, t1
        beq t0, zero, :DmaStat.end
        nop

        addu v0, zero, zero

    DmaStat.end:
        jr ra
        nop


//------------------------------------------------------------------------------
// Interrupt of channel 9: sends the next table, then tells whoever wants to know
//------------------------------------------------------------------------------
fnc OnSent(void) \s0
{
    setreg s0, :V
    call Send()
    lw t9, :V.Function(s0)
    if (t9 != zero)
    {
        jalr t9
        lw a0, :V.Argument(s0)
    }

    OnSent.next:
        lw t0, :V.First(s0)
        lw t1, :V.Next(s0)
        beq t0, t1, :OnSent.end
        andi t0, t0, 63

        sll t0, t0, 4
        setreg t4, :Notices
        addu t4, t4, t0
        jal :DmaStat
        lw a0, $0(t4)

        bgez v0, :OnSent.end                // they finish in order
        lw t0, :V.First(s0)

        addiu t0, t0, 1
        sw t0, :V.First(s0)
        lw t9, $4(t4)
        jalr t9
        lw a0, $8(t4)

        beq zero, zero, :OnSent.next
        nop

    OnSent.end:
        return 1                            // the interrupt stays on
}


//------------------------------------------------------------------------------
SetDmaHandler:                              // function, argument
    setreg t0, :V
    sw a1, :V.Argument(t0)
    jr ra
    sw a0, :V.Function(t0)


//------------------------------------------------------------------------------
ResetDmaHandler:
    setreg t0, :V
    jr ra
    sw zero, :V.Function(t0)


//==============================================================================
// Direct use of the channels
//==============================================================================

//------------------------------------------------------------------------------
// Receives one chain from the EE; it says where the data goes
//------------------------------------------------------------------------------
fnc SetDChain(void)
{
    jal :ControlBit
    addiu a0, zero, $40

    lui t0, $bf80
    sw zero, $1538(t0)
    addiu t1, zero, $20
    sw t1, $1534(t0)
    setreg t1, $41000300                    // to memory, chain, start
    sw t1, $1538(t0)
}


//------------------------------------------------------------------------------
// SetOneDma(address, EE address, size, attributes): sends at once, past the tables
//------------------------------------------------------------------------------
fnc SetOneDma(EE a0, EE a1, EE a2, EE a3) \s0
{
    addiu sp, sp, -$20
    sw a0, $10(sp)
    sw a1, $14(sp)
    sw a2, $18(sp)
    sw a3, $1c(sp)
    jal :SendSync
    nop

    addiu s0, sp, $10
    setreg t1, :OneEntry
    call WriteEntry(t1, s0)
    lw t0, $0(t1)
    lui t2, $8000
    or t0, t0, t2
    sw t0, $0(t1)
    call SendTable(t1)
    addiu sp, sp, $20
}


//------------------------------------------------------------------------------
IsSending:
    lui v0, $bf80
    lw v0, $1528(v0)
    lui t0, $0100
    jr ra
    and v0, v0, t0


//------------------------------------------------------------------------------
Dma1Sending:
    lui v0, $bf80
    lw v0, $1538(v0)
    lui t0, $0100
    jr ra
    and v0, v0, t0


//------------------------------------------------------------------------------
Dma2Sending:
    lui v0, $bf80
    lw v0, $10a8(v0)
    lui t0, $0100
    jr ra
    and v0, v0, t0


//------------------------------------------------------------------------------
SendSync:
    lui t1, $bf80
    lui t0, $0100

    SendSync.wait:
        lw v0, $1528(t1)
        and v0, v0, t0
        bne v0, zero, :SendSync.wait
        nop

        jr ra
        nop


//------------------------------------------------------------------------------
Dma1Sync:
    lui t1, $bf80
    lui t0, $0100

    Dma1Sync.wait:
        lw v0, $1538(t1)
        and v0, v0, t0
        bne v0, zero, :Dma1Sync.wait
        nop

        jr ra
        nop


//------------------------------------------------------------------------------
Dma2Sync:
    lui t1, $bf80
    lui t0, $0100

    Dma2Sync.wait:
        lw v0, $10a8(t1)
        and v0, v0, t0
        bne v0, zero, :Dma2Sync.wait
        nop

        jr ra
        nop


//------------------------------------------------------------------------------
fnc Dma2Init(void)
{
    jal :ControlBit
    addiu a0, zero, $80

    lui t0, $bf80
    lw t1, :Hw.Enable(t0)
    ori t1, t1, $0800                       // channel 2 on
    sw t1, :Hw.Enable(t0)
    return 1
}


//------------------------------------------------------------------------------
// Transfers without a chain: address, size, mode. SIF0 only sends and SIF1 only
// receives; for SIF2 bit 0 of the mode means send.
//------------------------------------------------------------------------------
Dma0Transfer:
    setreg t0, $bf801520
    addiu a2, zero, 1
    j :StartBlocks
    addiu t1, zero, 32


//------------------------------------------------------------------------------
Dma1Transfer:
    setreg t0, $bf801530
    addu a2, zero, zero
    j :StartBlocks
    addiu t1, zero, 32


//------------------------------------------------------------------------------
Dma2Transfer:
    setreg t0, $bf8010a0
    andi a2, a2, 1
    addiu t1, zero, 16


//------------------------------------------------------------------------------
StartBlocks:                                // t0 = channel, t1 = words a block
    sw zero, $8(t0)
    sw a0, $0(t0)
    sll t2, t1, 2
    addu a1, a1, t2
    addiu a1, a1, -1
    divu a1, t2
    mflo t2
    sll t2, t2, 16
    or t1, t1, t2
    sw t1, $4(t0)
    setreg v0, $01000200
    or v0, v0, a2
    jr ra
    sw v0, $8(t0)


//==============================================================================
// Registers both processors see
//==============================================================================

GetMSFlag:
    lui v0, $bd00
    jr ra
    lw v0, :Sif.MainFlag(v0)


//------------------------------------------------------------------------------
SetMSFlag:                                  // clears these bits
    lui t0, $bd00
    sw a0, :Sif.MainFlag(t0)
    jr ra
    lw v0, :Sif.MainFlag(t0)


//------------------------------------------------------------------------------
GetSMFlag:
    lui v0, $bd00
    jr ra
    lw v0, :Sif.SubFlag(v0)


//------------------------------------------------------------------------------
SetSMFlag:                                  // sets these bits
    lui t0, $bd00
    sw a0, :Sif.SubFlag(t0)
    jr ra
    lw v0, :Sif.SubFlag(t0)


//------------------------------------------------------------------------------
GetMainAddr:
    lui v0, $bd00
    jr ra
    lw v0, :Sif.Main(v0)


//------------------------------------------------------------------------------
GetSubAddr:
    lui v0, $bd00
    jr ra
    lw v0, :Sif.Sub(v0)


//------------------------------------------------------------------------------
SetSubAddr:
    lui t0, $bd00
    sw a0, :Sif.Sub(t0)
    jr ra
    lw v0, :Sif.Sub(t0)


//==============================================================================
// Tables
//==============================================================================

memalign 16
Table.A:
    addradd 508

Table.B:
    addradd 508

OneEntry:
    addradd 12

Notices:
    addradd 1020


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

DisableIrq:
    hexcode $03e00008
    hexcode $24000007

CpuSuspend:
    hexcode $03e00008
    hexcode $24000011

CpuResume:
    hexcode $03e00008
    hexcode $24000012
    hexcode 0
    hexcode 0
