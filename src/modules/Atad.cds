/*******************************************************************************
 ATAD - the hard disk on the expansion bay (library atad)

 It needs DEV9. The disk is looked for when a program first asks for it, not when the
 module starts.

 Commands with data go through the data register or, for DmaTransfer, through DMA
 channel 8. Addresses have 28 bits; 48 if the disk says that it knows them.
 ******************************************************************************/

ModuleId:
    hexcode :ModuleId.name
    hexcode $00000103

string ModuleId.name "atad"


//------------------------------------------------------------------------------
define Error.NotReady   -501                // results
define Error.Timeout    -502
define Error.Transfer   -503
define Error.NoData     -504
define Error.NoDevice   -505
define Error.Command    -506
define Error.Checksum   -510

define Spd              $b000               // high half of the adaptor's registers
define Spd.Parts        $04                 // bit 1: a disk can be connected
define Spd.Transfer     $32                 // bit 7: on, bit 0: to the disk
define Spd.Buffer       $38
define Spd.Disk         $64                 // bit 7: reset, bit 6: the disk may run, bit 2: DMA

define Ata.Data         $40
define Ata.Error        $42                 // written: feature
define Ata.Count        $44
define Ata.Sector       $46
define Ata.Low          $48
define Ata.High         $4a
define Ata.Select       $4c
define Ata.Status       $4e                 // written: command. Reading it takes the interrupt away
define Ata.Control      $5c                 // read: status. Written: 2 = no interrupt, 4 = reset

define Status.Error     $01
define Status.Data      $08
define Status.Busy      $80

define Info.Exists      $00                 // of a device
define Info.Packet      $04
define Info.Sectors     $08
define Info.Security    $0c
define Info.Long        $10                 // 48 bit addresses
define Info.AllSectors  $14
define Info.Bytes       $18

define Kind.Plain       1                   // commands: without data, data register, DMA
define Kind.Write       3
define Kind.Dma         4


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

    lui t0, :Spd
    lhu t0, :Spd.Parts(t0)
    andi t0, t0, 2
    if (t0 == zero)
    {
        return 1
    }

    setreg a0, :LockParam
    jal :CreateSema
    nop

    setreg t0, :Lock
    sw v0, $0(t0)
    setreg a0, :EventParam
    jal :CreateEvent
    nop

    setreg t0, :Event
    sw v0, $0(t0)

    addu a0, zero, zero
    setreg a1, :OnInterrupt
    jal :SetHandler
    nop

    addu a0, zero, zero
    setreg a1, :BeforeDma
    jal :SetBeforeDma
    nop

    addu a0, zero, zero
    setreg a1, :AfterDma
    jal :SetAfterDma
    nop

    setreg a0, :Library
    jal :RegisterLibrary
    nop

    return 0
}

LockParam:                                  // attributes, option, first and highest value
    hexcode 0
    hexcode 0
    hexcode 1
    hexcode 1

EventParam:                                 // attributes, option, bits
    hexcode 0
    hexcode 0
    hexcode 0


//------------------------------------------------------------------------------
Library:
    hexcode $41c00000
    hexcode 0
    hexcode $00000103
    hexcode $64617461                       // "atad"
    hexcode $00000000
    hexcode :Nothing                        // 0
    hexcode :Nothing                        // 1
    hexcode :Nothing                        // 2
    hexcode :Nothing                        // 3
    hexcode :GetDevice                      // 4
    hexcode :Reset                          // 5
    hexcode :Execute                        // 6
    hexcode :WaitResult                     // 7
    hexcode :GetError                       // 8
    hexcode :DmaTransfer                    // 9
    hexcode :SetPassword                    // 10
    hexcode :Unlock                         // 11
    hexcode :EraseUnit                      // 12
    hexcode :Idle                           // 13
    hexcode :GetSceId                       // 14
    hexcode :SmartStatus                    // 15
    hexcode :SmartSave                      // 16
    hexcode :FlushCache                     // 17
    hexcode :IdleNow                        // 18
    hexcode :DmaTransfer64                  // 19
    hexcode 0


//------------------------------------------------------------------------------
Nothing:
    jr ra
    addu v0, zero, zero


//==============================================================================
// Interrupt and time limit
//==============================================================================

OnInterrupt:                                // reading the status takes it away
    addiu sp, sp, -$18
    sw ra, $10(sp)
    lui t0, :Spd
    lhu t0, :Ata.Status(t0)
    setreg a0, :Event
    lw a0, $0(a0)
    jal :iSetEvent
    addiu a1, zero, 1

    lw ra, $10(sp)
    jr ra
    addiu sp, sp, $18


//------------------------------------------------------------------------------
OnAlarm:
    addiu sp, sp, -$18
    sw ra, $10(sp)
    setreg a0, :Event
    lw a0, $0(a0)
    jal :iSetEvent
    addiu a1, zero, 2

    lw ra, $10(sp)
    addu v0, zero, zero                     // not again
    jr ra
    addiu sp, sp, $18


//------------------------------------------------------------------------------
// Waits for the end of a command that interrupts: 0 or Error.Timeout
//------------------------------------------------------------------------------
fnc WaitInterrupt(void)
{
    addiu sp, sp, -$28
    lui a0, 122                             // 8 seconds
    jal :ToClock
    addiu a1, sp, $18

    addiu a0, sp, $18
    setreg a1, :OnAlarm
    jal :SetAlarm
    addu a2, zero, zero

    addiu t0, sp, $20
    sw zero, $10(sp)
    setreg a0, :Event
    lw a0, $0(a0)
    addiu a1, zero, 3
    addiu a2, zero, $11                     // any of them, and clear them
    jal :WaitEvent
    addu a3, t0, zero

    setreg a0, :OnAlarm
    jal :CancelAlarm
    addu a1, zero, zero

    lw t0, $20(sp)
    addiu sp, sp, $28
    andi t0, t0, 1
    if (t0 == zero)
    {
        return :Error.Timeout
    }

    return 0
}


//------------------------------------------------------------------------------
// WaitIdle(bits): until these bits of the status are 0. Asks often at first, then once
// in a millisecond for 8 seconds. Returns the status, or Error.Timeout
//------------------------------------------------------------------------------
fnc WaitIdle(EE a0) \s0,s1
{
    s0 = a0
    s1 = 9000

    WaitIdle.look:
        lui t0, :Spd
        lhu v0, :Ata.Control(t0)
        andi v0, v0, $ff
        and t1, v0, s0
        beq t1, zero, :WaitIdle.end
        addiu s1, s1, -1

        sltiu t1, s1, 8000
        beq t1, zero, :WaitIdle.look
        nop

        beq s1, zero, :WaitIdle.late
        nop

        jal :DelayThread
        addiu a0, zero, 1000

        beq zero, zero, :WaitIdle.look
        nop

    WaitIdle.late:
        addiu v0, zero, :Error.Timeout

    WaitIdle.end:
        nop
}


//==============================================================================
// Commands
//==============================================================================

//------------------------------------------------------------------------------
// Execute(buffer, blocks, feature, count, sector, low, high, select, command): starts a
// command. WaitResult moves its data and tells how it went.
//------------------------------------------------------------------------------
fnc Execute(EE a0, EE a1, EE a2, EE a3) \s0,s1,s2
{
    setreg s0, :Now
    sw a0, $0(s0)
    sw a1, $4(s0)
    sw zero, $8(s0)
    s1 = a2
    s2 = a3
    lw a0, $40(sp)
    addu a1, a2, zero
    call KindOf(a0, a1)
    if (v0 == zero)
    {
        return :Error.Command
    }

    sw v0, $8(s0)
    lw a0, $3c(sp)
    call Select(a0)
    if (v0 != zero)
    {
        sw zero, $8(s0)
        return v0
    }

    setreg a0, :Event
    lw a0, $0(a0)
    jal :ClearEvent
    addu a1, zero, zero

    lui t0, :Spd
    addiu t1, zero, 2                       // the data register is asked, the others interrupt
    lw t2, $8(s0)
    xori t3, t2, :Kind.Plain
    beq t3, zero, :Execute.interrupt
    xori t3, t2, :Kind.Dma

    bne t3, zero, :Execute.start
    nop

    Execute.interrupt:
        addu t1, zero, zero

    Execute.start:
        sh t1, :Ata.Control(t0)
        lw t1, $30(sp)
        lw t2, $34(sp)
        lw t3, $38(sp)
        lw t4, $40(sp)
        srl t5, s1, 8                       // registers keep the byte before the last one:
        srl t6, s2, 8                       // the high half of 48 bit addresses
        sh t5, :Ata.Error(t0)
        sh t6, :Ata.Count(t0)
        srl t5, t1, 8
        srl t6, t2, 8
        srl t7, t3, 8
        sh t5, :Ata.Sector(t0)
        sh t6, :Ata.Low(t0)
        sh t7, :Ata.High(t0)
        andi t5, s1, $ff
        andi t6, s2, $ff
        andi t1, t1, $ff
        andi t2, t2, $ff
        andi t3, t3, $ff
        sh t5, :Ata.Error(t0)
        sh t6, :Ata.Count(t0)
        sh t1, :Ata.Sector(t0)
        sh t2, :Ata.Low(t0)
        sh t3, :Ata.High(t0)
        sh t4, :Ata.Status(t0)
        return 0
}


//------------------------------------------------------------------------------
fnc KindOf(EE a0, EE a1)                                // command, feature: 0 = unknown
{
    andi a0, a0, $ff
    andi a1, a1, $ff
    setreg t0, :Commands

    KindOf.next:
        lbu t1, $0(t0)
        lbu t2, $1(t0)
        beq t1, zero, :KindOf.end
        addu v0, zero, zero

        addiu t0, t0, 4
        bne t1, a0, :KindOf.next
        nop

        beq t2, zero, :KindOf.found
        nop

        bne t2, a1, :KindOf.next
        nop

    KindOf.found:
        lbu v0, $fffe(t0)

    KindOf.end:
        nop
}

Commands:                                   // command, feature or 0 for any, kind
    hexcode $00020020                       // read
    hexcode $00020024
    hexcode $00030030                       // write
    hexcode $00030034
    hexcode $000400c8                       // the same with DMA
    hexcode $00040025
    hexcode $000400ca
    hexcode $00040035
    hexcode $000200ec                       // identify
    hexcode $000200a1
    hexcode $0002ec8e                       // maker of the console
    hexcode $0002d0b0                       // SMART: values, limits, log
    hexcode $0002d1b0
    hexcode $0002d5b0
    hexcode $000100b0                       // SMART: the others
    hexcode $00010008                       // reset
    hexcode $00010010                       // recalibrate
    hexcode $00010070                       // seek
    hexcode $00010090                       // diagnosis
    hexcode $00010091                       // geometry
    hexcode $000100c6                       // sectors at once
    hexcode $000100e0                       // standby, idle, sleep, state
    hexcode $000100e1
    hexcode $000100e2
    hexcode $000100e3
    hexcode $000100e5
    hexcode $000100e6
    hexcode $000100e7                       // empty the cache
    hexcode $000100ea
    hexcode $000100ef                       // features
    hexcode 0


//------------------------------------------------------------------------------
// Select(select register): the device in bit 4 gets the next command. 0 or an error
//------------------------------------------------------------------------------
fnc Select(EE a0) \s0
{
    s0 = a0
    call WaitIdle(:Status.Busy)
    if (v0 < 0)
    {
        return v0
    }

    lui t0, :Spd
    sh s0, :Ata.Select(t0)
    call WaitIdle($88)                      // busy or waiting for data
    if (v0 < 0)
    {
        return :Error.NotReady
    }

    andi t0, v0, $40                        // nobody is there
    if (t0 == zero)
    {
        return :Error.NoDevice
    }

    andi t0, v0, $20                        // an empty bus reads as ones
    if (t0 != zero)
    {
        return :Error.NoDevice
    }

    return 0
}


//------------------------------------------------------------------------------
// Moves the data of the command, waits for its end: 0 or an error
//------------------------------------------------------------------------------
fnc WaitResult(void) \s0,s1,s2,s3
{
    setreg s0, :Now
    lw s1, $8(s0)
    sw zero, $8(s0)
    if (s1 == zero)
    {
        return :Error.NoData
    }

    if (s1 == :Kind.Dma)
    {
        call MoveByDma()
        return v0
    }

    if (s1 == :Kind.Plain)
    {
        call WaitInterrupt()
        if (v0 != zero)
        {
            return v0
        }
    }

    lw s2, $0(s0)
    lw s3, $4(s0)

    WaitResult.block:
        call WaitIdle(:Status.Busy)
        if (v0 < 0)
        {
            return v0
        }

        andi t0, v0, :Status.Error
        beq t0, zero, :WaitResult.data
        nop

        call GetError()
        srl t0, v0, 7
        if (t0 != zero)
        {
            return :Error.Checksum
        }

        return :Error.Transfer

    WaitResult.data:
        beq s3, zero, :WaitResult.end
        andi t0, v0, :Status.Data

        addiu t1, zero, :Kind.Plain
        beq s1, t1, :WaitResult.end
        nop

        beq t0, zero, :WaitResult.none
        lui t0, :Spd

        addiu t1, s2, 512
        addiu t2, zero, :Kind.Write
        beq s1, t2, :WaitResult.write
        addiu s3, s3, -1

    WaitResult.read:
        lhu t2, :Ata.Data(t0)
        sb t2, $0(s2)
        srl t2, t2, 8
        sb t2, $1(s2)
        addiu s2, s2, 2
        bne s2, t1, :WaitResult.read
        nop

        beq zero, zero, :WaitResult.block
        nop

    WaitResult.write:
        lbu t2, $0(s2)
        lbu t3, $1(s2)
        addiu s2, s2, 2
        sll t3, t3, 8
        or t2, t2, t3
        bne s2, t1, :WaitResult.write
        sh t2, :Ata.Data(t0)

        beq zero, zero, :WaitResult.block
        nop

    WaitResult.none:                        // it has fewer blocks than asked for
        return :Error.NoData

    WaitResult.end:
        return 0
}


//------------------------------------------------------------------------------
// The transfer only starts when the disk has taken the command: DEV9 waits for its end
// without a limit
//------------------------------------------------------------------------------
fnc MoveByDma(void) \s0
{
    setreg s0, :Now
    call WaitIdle(:Status.Busy)
    if (v0 < 0)
    {
        return v0
    }

    andi t0, v0, :Status.Error
    if (t0 == zero)
    {
        lw a1, $0(s0)
        lw a2, $4(s0)
        sll a2, a2, 18                      // 4 blocks of 32 words are a sector
        ori a2, a2, 32
        lw a3, $c(s0)
        jal :Transfer
        addu a0, zero, zero
    }

    call WaitInterrupt()
    if (v0 != zero)
    {
        return v0
    }

    lui t0, :Spd
    lhu t0, :Ata.Control(t0)
    andi t0, t0, :Status.Error
    if (t0 == zero)
    {
        return 0
    }

    call GetError()
    srl t0, v0, 7
    if (t0 != zero)
    {
        return :Error.Checksum
    }

    return :Error.Transfer
}


//------------------------------------------------------------------------------
// The adaptor's side of a transfer: DEV9 calls these before and after it
//------------------------------------------------------------------------------
BeforeDma:                                  // blocks, direction
    lui t0, :Spd
    addiu t1, zero, 3
    sh t1, :Spd.Buffer(t0)
    ori t1, a1, $86
    sh t1, :Spd.Transfer(t0)
    addiu t1, zero, $4c
    jr ra
    sh t1, :Spd.Disk(t0)


//------------------------------------------------------------------------------
AfterDma:
    lui t0, :Spd
    addiu t1, zero, $48
    sh t1, :Spd.Disk(t0)
    addiu t1, zero, 6
    jr ra
    sh t1, :Spd.Transfer(t0)


//------------------------------------------------------------------------------
fnc GetError(void)                                      // the disk's error register
{
    lui v0, :Spd
    lhu v0, :Ata.Error(v0)
    andi v0, v0, $ff
}


//------------------------------------------------------------------------------
// Simple(device, feature, count, command): a command without data. 0 or an error
//------------------------------------------------------------------------------
fnc Simple(EE a0, EE a1, EE a2, EE a3) \s0,s1,s2
{
    s0 = a1
    s1 = a2
    s2 = a3
    sll a0, a0, 4
    addiu sp, sp, -$28
    sw a0, $1c(sp)
    sw zero, $10(sp)
    sw zero, $14(sp)
    sw zero, $18(sp)
    if (s2 == $b0)
    {
        addiu t0, zero, $4f                 // SMART wants this address
        sw t0, $14(sp)
        addiu t0, zero, $c2
        sw t0, $18(sp)
    }

    sw s2, $20(sp)
    addu a0, zero, zero
    addu a1, zero, zero
    addu a2, s0, zero
    jal :Execute
    addu a3, s1, zero

    addiu sp, sp, $28
    if (v0 == zero)
    {
        call WaitResult()
    }
}


//==============================================================================
// Devices
//==============================================================================

//------------------------------------------------------------------------------
// GetDevice(0 or 1): what is known of it. The first call looks for the disks.
//------------------------------------------------------------------------------
fnc GetDevice(EE a0) \s0
{
    s0 = a0
    call Take()
    setreg t0, :Known
    lw t0, $0(t0)
    if (t0 == zero)
    {
        call Probe()
    }

    call Give()
    addiu t0, zero, :Info.Bytes
    multu s0, t0
    mflo t0
    setreg v0, :Devices
    addu v0, v0, t0
}


//------------------------------------------------------------------------------
fnc Probe(void)
{
    lui t0, :Spd                            // the adaptor's part, then the disks
    addiu t1, zero, $80
    sh t1, :Spd.Disk(t0)
    addiu t1, zero, $48
    sh t1, :Spd.Disk(t0)
    call SoftReset()
    call Identify(0)
    call Identify(1)
    setreg t0, :Known
    addiu t1, zero, 1
    sw t1, $0(t0)
    jal :WantInterrupts
    addiu a0, zero, 1
}


//------------------------------------------------------------------------------
fnc SoftReset(void)
{
    setreg t0, :Known
    sw zero, $0(t0)
    setreg t0, :Devices
    addiu t1, t0, $30
    while (t0 != t1)
    {
        sw zero, $0(t0)
        addiu t0, t0, 4
    }

    lui t0, :Spd
    addiu t1, zero, 6
    sh t1, :Ata.Control(t0)
    jal :DelayThread
    addiu a0, zero, 200

    lui t0, :Spd
    addiu t1, zero, 2
    sh t1, :Ata.Control(t0)
    call WaitIdle(:Status.Busy)
    if (v0 > 0)
    {
        addu v0, zero, zero
    }
}


//------------------------------------------------------------------------------
// Asks a device what it is
//------------------------------------------------------------------------------
fnc Identify(EE a0) \s0,s1,s2
{
    s0 = a0
    addiu t0, zero, :Info.Bytes
    multu s0, t0
    mflo t0
    setreg s1, :Devices
    addu s1, s1, t0
    sll a0, s0, 4
    call Select(a0)
    if (v0 != zero)
    {
        return 0
    }

    lui t0, :Spd                            // disks have 0 here after a reset, devices with
    lhu t1, :Ata.Low(t0)                    // packets $eb14
    lhu t2, :Ata.High(t0)
    andi t1, t1, $ff
    andi t2, t2, $ff
    sll t2, t2, 8
    or t1, t1, t2
    addiu s2, zero, $ec
    setreg t2, 60180
    if (t1 == t2)
    {
        addiu s2, zero, $a1
    }

    addiu sp, sp, -$28
    sw zero, $10(sp)
    sw zero, $14(sp)
    sw zero, $18(sp)
    sll t0, s0, 4
    sw t0, $1c(sp)
    sw s2, $20(sp)
    setreg a0, :Sector
    addiu a1, zero, 1
    addu a2, zero, zero
    jal :Execute
    addu a3, zero, zero

    addiu sp, sp, $28
    if (v0 != zero)
    {
        return 0
    }

    call WaitResult()
    if (v0 != zero)
    {
        return 0
    }

    addiu t0, zero, 1
    sw t0, :Info.Exists(s1)
    setreg t1, :Sector
    if (s2 == $a1)
    {
        sw t0, :Info.Packet(s1)
        return 0
    }

    lhu t2, $78(t1)                         // words 60 and 61: size
    lhu t3, $7a(t1)
    sll t3, t3, 16
    or t2, t2, t3
    lhu t4, $100(t1)                        // 128: security
    sw t4, :Info.Security(s1)
    lhu t4, $a6(t1)                         // 83: bit 10 = 48 bit addresses
    srl t4, t4, 10
    andi t4, t4, 1
    sw t4, :Info.Long(s1)
    if (t4 != zero)
    {
        lhu t3, $c8(t1)                     // 100 to 103: size
        lhu t5, $ca(t1)
        lhu t6, $cc(t1)
        lhu t7, $ce(t1)
        sll t5, t5, 16
        or t3, t3, t5
        or t6, t6, t7
        if (t6 != zero)
        {
            addiu t3, zero, -1
        }

        sw t3, :Info.AllSectors(s1)
    }

    srl t3, t2, 28                          // more cannot be reached with 28 bits
    if (t3 != zero)
    {
        setreg t2, $0fffffff
    }

    sw t2, :Info.Sectors(s1)
}


//------------------------------------------------------------------------------
// A pointer to the device for t0 = its number, or 0 if it is not there. Changes t0, t1.
//------------------------------------------------------------------------------
FindDevice:
    sltiu v0, t0, 2
    beq v0, zero, :FindDevice.none
    addiu t1, zero, :Info.Bytes

    multu t0, t1
    mflo t0
    setreg v0, :Devices
    addu v0, v0, t0
    lw t0, :Info.Exists(v0)
    bne t0, zero, :FindDevice.end
    nop

    FindDevice.none:
        addu v0, zero, zero

    FindDevice.end:
        jr ra
        nop


//------------------------------------------------------------------------------
Reset:                                      // the devices must be asked for again
    addiu sp, sp, -$18
    sw ra, $10(sp)
    jal :Take
    nop

    jal :SoftReset
    nop

    sw v0, $14(sp)
    jal :Give
    nop

    lw v0, $14(sp)
    lw ra, $10(sp)
    jr ra
    addiu sp, sp, $18


//------------------------------------------------------------------------------
// One thread at a time. Programs that call Execute themselves must see to that.
//------------------------------------------------------------------------------
fnc Take(void)
{
    setreg a0, :Lock
    jal :WaitSema
    lw a0, $0(a0)
}


//------------------------------------------------------------------------------
fnc Give(void)
{
    setreg a0, :Lock
    jal :SignalSema
    lw a0, $0(a0)
}


//==============================================================================
// Reading and writing
//==============================================================================

DmaTransfer:                                // device, buffer, first sector, sectors, direction
    lw t0, $10(sp)
    addiu sp, sp, -$20
    sw ra, $18(sp)
    sw a3, $10(sp)
    sw t0, $14(sp)
    jal :DmaTransfer64
    addu a3, zero, zero

    lw ra, $18(sp)
    jr ra
    addiu sp, sp, $20


//------------------------------------------------------------------------------
// DmaTransfer64(device, buffer, first sector low, high, sectors, direction): up to 256
// sectors in one command. Direction 1 is to the disk. A command is tried again if data came
// damaged through the cable.
//------------------------------------------------------------------------------
fnc DmaTransfer64(EE a0, EE a1, EE a2, EE a3) \s0,s1,s2,s3,s4,s5,s6,s7
{
    s0 = a0
    s1 = a1
    s2 = a2
    s3 = a3
    lw s4, $48(sp)
    lw s5, $4c(sp)
    s7 = 0
    addu t0, s0, zero
    jal :FindDevice
    nop

    if (v0 == zero)
    {
        return :Error.NoDevice
    }

    call Take()

    DmaTransfer64.next:
        beq s4, zero, :DmaTransfer64.end
        addiu s6, zero, 3

    DmaTransfer64.again:
        addu t4, s4, zero                   // t4 = sectors in this command
        sltiu t0, s4, 256
        bne t0, zero, :DmaTransfer64.start
        nop

        addiu t4, zero, 256

    DmaTransfer64.start:
        setreg t0, :Now
        sw s5, $c(t0)
        addiu sp, sp, -$28
        andi t1, s2, $ff
        srl t2, s2, 8
        andi t2, t2, $ff
        srl t3, s2, 16
        andi t3, t3, $ff
        srl t5, s2, 24
        addu t6, s2, t4                     // where it ends
        srl t6, t6, 28
        or t6, t6, s3
        bne t6, zero, :DmaTransfer64.long
        addiu t7, zero, $c8

        beq s5, zero, :DmaTransfer64.go
        nop

        beq zero, zero, :DmaTransfer64.go
        addiu t7, zero, $ca

    DmaTransfer64.long:                     // the higher bytes go before the lower ones
        sll t5, t5, 8
        or t1, t1, t5
        andi t6, s3, $ff
        sll t6, t6, 8
        or t2, t2, t6
        andi t6, s3, $ff00
        or t3, t3, t6
        addu t5, zero, zero
        addiu t7, zero, $25
        beq s5, zero, :DmaTransfer64.go
        nop

        addiu t7, zero, $35

    DmaTransfer64.go:
        sll t6, s0, 4
        or t5, t5, t6
        ori t5, t5, $40
        sw t1, $10(sp)
        sw t2, $14(sp)
        sw t3, $18(sp)
        sw t5, $1c(sp)
        sw t7, $20(sp)
        sw t4, $24(sp)
        addu a0, s1, zero
        addu a1, t4, zero
        addu a2, zero, zero
        jal :Execute
        addu a3, t4, zero

        lw t4, $24(sp)
        addiu sp, sp, $28
        s7 = v0
        bne s7, zero, :DmaTransfer64.end
        nop

        addiu sp, sp, -$18
        sw t4, $10(sp)
        call WaitResult()
        lw t4, $10(sp)
        addiu sp, sp, $18
        s7 = v0
        bne s7, zero, :DmaTransfer64.failed
        nop

        sll t0, t4, 9
        addu s1, s1, t0
        addu t0, s2, t4
        sltu t1, t0, s2
        addu s3, s3, t1
        addu s2, t0, zero
        beq zero, zero, :DmaTransfer64.next
        subu s4, s4, t4

    DmaTransfer64.failed:
        addiu t0, zero, :Error.Checksum
        bne s7, t0, :DmaTransfer64.end
        addiu s6, s6, -1

        bne s6, zero, :DmaTransfer64.again
        nop

    DmaTransfer64.end:
        call Give()
        return s7
}


//==============================================================================
// Other calls
//==============================================================================

//------------------------------------------------------------------------------
// SimpleFor: Simple for a device that must be there, one thread at a time
//------------------------------------------------------------------------------
fnc SimpleFor(EE a0, EE a1, EE a2, EE a3) \s0,s1,s2,s3
{
    s0 = a0
    s1 = a1
    s2 = a2
    s3 = a3
    addu t0, a0, zero
    jal :FindDevice
    nop

    if (v0 == zero)
    {
        return :Error.NoDevice
    }

    call Take()
    call Simple(s0, s1, s2, s3)
    s0 = v0
    call Give()
    return s0
}


//------------------------------------------------------------------------------
Idle:                                       // device, time in units of 5 seconds
    addu a2, a1, zero
    addu a1, zero, zero
    j :SimpleFor
    addiu a3, zero, $e3


//------------------------------------------------------------------------------
IdleNow:
    addu a1, zero, zero
    addu a2, zero, zero
    j :SimpleFor
    addiu a3, zero, $e1


//------------------------------------------------------------------------------
SmartSave:
    addiu a1, zero, $d3
    addu a2, zero, zero
    j :SimpleFor
    addiu a3, zero, $b0


//------------------------------------------------------------------------------
// 0 = the disk thinks that it is well, 1 = it does not
//------------------------------------------------------------------------------
fnc SmartStatus(EE a0)
{
    call SimpleFor(a0, $da, 0, $b0)
    if (v0 == zero)
    {
        lui t0, :Spd
        lhu t0, :Ata.Low(t0)
        andi t0, t0, $ff
        if (t0 == $f4)
        {
            return 1
        }
    }
}


//------------------------------------------------------------------------------
fnc FlushCache(EE a0) \s0
{
    s0 = a0
    addu t0, a0, zero
    jal :FindDevice
    nop

    if (v0 == zero)
    {
        return :Error.NoDevice
    }

    lw t0, :Info.Long(v0)
    addiu a3, zero, $e7
    if (t0 != zero)
    {
        addiu a3, zero, $ea
    }

    addu a0, s0, zero
    addu a1, zero, zero
    jal :SimpleFor
    addu a2, zero, zero
}


//------------------------------------------------------------------------------
// GetSceId(device, 512 bytes): what only disks that were sold for the console answer
//------------------------------------------------------------------------------
fnc GetSceId(EE a0, EE a1) \s0,s1
{
    s0 = a0
    s1 = a1
    addu t0, a0, zero
    jal :FindDevice
    nop

    if (v0 == zero)
    {
        return :Error.NoDevice
    }

    call Take()
    addiu sp, sp, -$28
    sw zero, $10(sp)
    sw zero, $14(sp)
    sw zero, $18(sp)
    sll t0, s0, 4
    sw t0, $1c(sp)
    addiu t0, zero, $8e
    sw t0, $20(sp)
    addu a0, s1, zero
    addiu a1, zero, 1
    addiu a2, zero, $ec
    jal :Execute
    addu a3, zero, zero

    addiu sp, sp, $28
    if (v0 == zero)
    {
        call WaitResult()
    }

    s0 = v0
    call Give()
    return s0
}


//------------------------------------------------------------------------------
// Passwords: disks here have none. Setting one fails, and none is locked.
//------------------------------------------------------------------------------
SetPassword:
    addiu v1, zero, :Error.Transfer
    beq zero, zero, :Password
    nop

Unlock:
EraseUnit:
    addu v1, zero, zero

Password:
    addiu sp, sp, -$18
    sw ra, $10(sp)
    jal :FindDevice
    addu t0, a0, zero

    lw ra, $10(sp)
    beq v0, zero, :Password.none
    addiu sp, sp, $18

    jr ra
    addu v0, v1, zero

    Password.none:
        jr ra
        addiu v0, zero, :Error.NoDevice


//==============================================================================
// Memory
//==============================================================================

memalign 16

Lock:
    hexcode 0

Event:
    hexcode 0

Known:                                      // the devices were asked
    hexcode 0

Now:                                        // the command: buffer, blocks, kind, direction
    addradd 12

Devices:                                    // 2
    addradd 44

Sector:
    addradd 508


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
    hexcode $61626874                       // "thbase"
    hexcode $00006573

DelayThread:
    hexcode $03e00008
    hexcode $24000021

SetAlarm:
    hexcode $03e00008
    hexcode $24000023

CancelAlarm:
    hexcode $03e00008
    hexcode $24000025

ToClock:
    hexcode $03e00008
    hexcode $24000027
    hexcode 0
    hexcode 0

    hexcode $41e00000
    hexcode 0
    hexcode $00000101
    hexcode $65736874                       // "thsemap"
    hexcode $0070616d

CreateSema:
    hexcode $03e00008
    hexcode $24000004

SignalSema:
    hexcode $03e00008
    hexcode $24000006

WaitSema:
    hexcode $03e00008
    hexcode $24000008
    hexcode 0
    hexcode 0

    hexcode $41e00000
    hexcode 0
    hexcode $00000101
    hexcode $76656874                       // "thevent"
    hexcode $00746e65

CreateEvent:
    hexcode $03e00008
    hexcode $24000004

iSetEvent:
    hexcode $03e00008
    hexcode $24000007

ClearEvent:
    hexcode $03e00008
    hexcode $24000008

WaitEvent:
    hexcode $03e00008
    hexcode $2400000a
    hexcode 0
    hexcode 0

    hexcode $41e00000
    hexcode 0
    hexcode $00000101
    hexcode $39766564                       // "dev9"
    hexcode $00000000

SetHandler:
    hexcode $03e00008
    hexcode $24000004

Transfer:
    hexcode $03e00008
    hexcode $24000005

WantInterrupts:
    hexcode $03e00008
    hexcode $24000007

SetBeforeDma:
    hexcode $03e00008
    hexcode $2400000c

SetAfterDma:
    hexcode $03e00008
    hexcode $2400000d
    hexcode 0
    hexcode 0
