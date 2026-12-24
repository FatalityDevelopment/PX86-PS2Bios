/*******************************************************************************
 CDVDMAN - the CD/DVD drive for the IOP: library "cdvdman" and devices "cdrom" and
 "cdrom0"

 Commands to the disc (N-commands) end with interrupt 2, and data comes over DMA channel 3 straight into
 the caller's buffer. Commands to the controller (S-commands) are answered at once.
 Functions that are not here return 0.
 ******************************************************************************/

ModuleId:
    hexcode :ModuleId.name
    hexcode $00000101

string ModuleId.name "cdvd_driver"


//------------------------------------------------------------------------------
// Registers of the drive, from $bf400000
//------------------------------------------------------------------------------
define Drive.Command    $2004
define Drive.Ready      $2005               // write: a parameter; read: $80 busy, $40 ready
define Drive.Error      $2006
define Drive.Break      $2007
define Drive.Cause      $2008               // 1 command done, 4 power button, 8 tray
define Drive.Status     $200a
define Drive.Sticky     $200b               // every status since S-command 5
define Drive.Type       $200f
define Drive.SCommand   $2016
define Drive.SReady     $2017               // write: a parameter; read: $80 busy, $40 no data
define Drive.SData      $2018


//------------------------------------------------------------------------------
// What the module knows, at Vars
//------------------------------------------------------------------------------
define V.Busy           $00                 // reason for the callback; 0 = no command runs
define V.Owner          $04                 // who sent it: below
define V.Error          $08
define V.DeviceError    $0c                 // of the last command of Owner.Device
define V.Callback       $10
define V.CallbackGp     $14
define V.Flag           $18                 // event flag: below
define V.Lock           $1c                 // semaphore for Buffer and what is found in it
define V.Buffer         $20
define V.First          $24                 // the first sector in Buffer
define V.Count          $28                 // and how many are there
define V.RootSector     $2c                 // 0 = not looked up
define V.RootSize       $30
define V.Base           $34                 // sector where the volume starts: 0, or layer 1
define V.Changed        $38                 // the tray was open since TrayReq asked last
define V.PowerCall      $3c
define V.PowerValue     $40
define V.PowerGp        $44
define V.Start          $48                 // address of the data being read
define V.Chain          $4c
define V.Stream0        $50                 // functions set with numbers 48 and 49
define V.Stream1        $54

define Owner.Caller     0
define Owner.Device     1
define Owner.Stream     2

define Flag.Idle        1
define Flag.Device      2                   // a command of Owner.Device is done
define Flag.Stream      4                   // the stream has data, or has ended

define Reason.Read      1
define Reason.Audio     2
define Reason.Toc       3
define Reason.Seek      4
define Reason.Standby   5
define Reason.Stop      6
define Reason.Pause     7
define Reason.Break     8
define Reason.None      9                   // the callback does not hear of it

define Buffer.Sectors   8


//------------------------------------------------------------------------------
// A read for StartRead
//------------------------------------------------------------------------------
define R.Sector         $00
define R.Count          $04
define R.Address        $08
define R.Mode           $0c                 // tries, speed, pattern (bytes), or 0
define R.Kind           $10                 // 0 data, 1 sound, 2 whole DVD sectors
define R.Owner          $14


//==============================================================================
// Start
//==============================================================================

fnc Start(void) \s0
{
    setreg a0, :Library
    jal :RegisterLibrary
    nop

    if (v0 != zero)
    {
        return 1                            // there is one already: leave
    }

    setreg s0, :Vars
    setreg a0, :FlagParam
    jal :CreateFlag
    nop

    sw v0, :V.Flag(s0)
    setreg a0, :LockParam
    jal :CreateSema
    nop

    sw v0, :V.Lock(s0)
    addiu a0, zero, 1                       // from the top of memory
    addiu a1, zero, $4000                   // Buffer.Sectors
    jal :AllocMemory
    addu a2, zero, zero

    sw v0, :V.Buffer(s0)
    addiu t0, zero, 1
    sw t0, :V.Changed(s0)

    lui t0, $bf40                           // forget what earlier commands left
    lbu t1, :Drive.Error(t0)
    lbu t1, :Drive.Cause(t0)
    sb t1, :Drive.Cause(t0)

    lui t0, $bf80
    lw t1, $10f0(t0)
    ori t1, t1, $8000                       // DMA channel 3 may run
    sw t1, $10f0(t0)

    addiu a0, zero, 2
    addiu a1, zero, 1
    setreg a2, :OnDrive
    jal :RegisterIrq
    addu a3, zero, zero

    jal :EnableIrq
    addiu a0, zero, 2

    setreg a0, :Device
    jal :AddDrv
    nop

    return 0
}

FlagParam:                                  // several threads may wait; option; bits
    hexcode 2
    hexcode 0
    hexcode 1

LockParam:                                  // attributes, option, first and highest value
    hexcode 0
    hexcode 0
    hexcode 1
    hexcode 1


//==============================================================================
// Commands to the disc
//==============================================================================

//------------------------------------------------------------------------------
// Send(command, parameters, count, reason): interrupts must be off and no command run
//------------------------------------------------------------------------------
fnc Send(EE a0, EE a1, EE a2, EE a3) \s0
{
    s0 = a0
    lui t0, $bf40

    Send.ready:
        lbu t1, :Drive.Ready(t0)
        andi t1, t1, $c0
        addiu t2, zero, $40
        bne t1, t2, :Send.ready
        nop

    addu a2, a2, a1

    Send.parameter:
        beq a1, a2, :Send.go
        nop

        lbu t1, $0(a1)
        sb t1, :Drive.Ready(t0)
        beq zero, zero, :Send.parameter
        addiu a1, a1, 1

    Send.go:
        setreg t1, :Vars
        sw a3, :V.Busy(t1)
        sw zero, :V.Error(t1)
        call SetFlag(0, :Flag.Idle)
        lui t0, $bf40
        sb s0, :Drive.Command(t0)
}


//------------------------------------------------------------------------------
// SetFlag(1 set or 0 clear, bits): from threads and interrupts
//------------------------------------------------------------------------------
fnc SetFlag(EE a0, EE a1) \s0,s1
{
    s0 = a0
    s1 = a1
    jal :QueryIntrContext
    nop

    setreg a0, :Vars
    lw a0, :V.Flag(a0)
    if (s0 != zero)
    {
        addu a1, s1, zero
        beq v0, zero, :SetFlag.set
        nop

        jal :iSetEvent
        nop

        beq zero, zero, :SetFlag.end
        nop

        SetFlag.set:
            jal :SetEvent
            nop
    }
    else
    {
        nor a1, s1, zero
        beq v0, zero, :SetFlag.clear
        nop

        jal :iClearEvent
        nop

        beq zero, zero, :SetFlag.end
        nop

        SetFlag.clear:
            jal :ClearEvent
            nop
    }

    SetFlag.end:
        nop
}


//------------------------------------------------------------------------------
// Begin(command, parameters, count, reason): 1, or 0 while another command runs
//------------------------------------------------------------------------------
fnc Begin(EE a0, EE a1, EE a2, EE a3) \s0,s1,s2,s3,s4
{
    s0 = a0
    s1 = a1
    s2 = a2
    s3 = a3
    s4 = 0
    addiu sp, sp, -$18
    jal :CpuSuspend
    addiu a0, sp, $10

    setreg t0, :Vars
    lw t1, :V.Busy(t0)
    if (t1 == zero)
    {
        sw zero, :V.Owner(t0)
        call Send(s0, s1, s2, s3)
        s4 = 1
    }

    jal :CpuResume
    lw a0, $10(sp)

    addiu sp, sp, $18
    return s4
}


//------------------------------------------------------------------------------
CdNop:
    addu a0, zero, zero
    addu a2, zero, zero
    j :Begin
    addiu a3, zero, :Reason.None


//------------------------------------------------------------------------------
CdStandby:
    addiu a0, zero, 2
    addu a2, zero, zero
    j :Begin
    addiu a3, zero, :Reason.Standby


//------------------------------------------------------------------------------
CdStop:
    addiu a0, zero, 3
    addu a2, zero, zero
    j :Begin
    addiu a3, zero, :Reason.Stop


//------------------------------------------------------------------------------
CdPause:
    addiu a0, zero, 4
    addu a2, zero, zero
    j :Begin
    addiu a3, zero, :Reason.Pause


//------------------------------------------------------------------------------
fnc CdSeek(EE a0)                                       // sector
{
    addiu sp, sp, -$18
    sw a0, $10(sp)
    addiu a0, zero, 5
    addiu a1, sp, $10
    addiu a2, zero, 4
    jal :Begin
    addiu a3, zero, :Reason.Seek

    addiu sp, sp, $18
}


//------------------------------------------------------------------------------
CdApplyNCmd:                                // command, parameters, count
    andi a0, a0, $ff
    andi a2, a2, $ffff
    j :Begin
    addiu a3, zero, :Reason.None


//------------------------------------------------------------------------------
// The command that runs ends with error 1 and an interrupt; the callback hears of a
// break instead of it
//------------------------------------------------------------------------------
fnc CdBreak(void)
{
    addiu sp, sp, -$18
    jal :CpuSuspend
    addiu a0, sp, $10

    setreg t0, :Vars
    lw t1, :V.Busy(t0)
    addiu t2, zero, 1
    if (t1 == zero)
    {
        sw t2, :V.Error(t0)
    }
    else
    {
        addiu t1, zero, :Reason.Break
        sw t1, :V.Busy(t0)
        lui t0, $bf40
        sb t2, :Drive.Break(t0)
    }

    jal :CpuResume
    lw a0, $10(sp)

    addiu sp, sp, $18
    return 1
}


//==============================================================================
// Reading
//==============================================================================

//------------------------------------------------------------------------------
// StartRead(read): 1, or 0 while another command runs. Data sectors are read with
// command 6 from DVDs too: it gives their 2048 bytes without anything around them.
//------------------------------------------------------------------------------
fnc StartRead(EE a0) \s0,s1,s2
{
    s0 = a0
    s1 = 0
    addiu sp, sp, -$28                      // $10 interrupts, $14 parameters
    jal :CpuSuspend
    addiu a0, sp, $10

    setreg s2, :Vars
    lw t0, :V.Busy(s2)
    bne t0, zero, :StartRead.end
    nop

    lw t0, :R.Sector(s0)
    sw t0, $14(sp)
    lw t0, :R.Count(s0)
    sw t0, $18(sp)
    sw zero, $1c(sp)
    lw t1, :R.Mode(s0)
    beq t1, zero, :StartRead.mode
    nop

    lbu t2, $0(t1)                          // tries
    sb t2, $1c(sp)
    lbu t2, $1(t1)                          // speed
    sb t2, $1d(sp)
    lbu t2, $2(t1)                          // pattern
    sb t2, $1e(sp)

    StartRead.mode:
        lui t0, $bf40
        lbu t0, :Drive.Type(t0)
        addiu t1, zero, $14
        beq t0, t1, :StartRead.dvd
        addiu t1, zero, $fe

        bne t0, t1, :StartRead.speed
        addu t3, zero, zero

    StartRead.dvd:
        addiu t3, zero, 32
        lw t1, :R.Kind(s0)
        bne t1, zero, :StartRead.speed
        nop

        sb zero, $1e(sp)                    // a DVD has only one pattern

    StartRead.speed:
        lbu t1, $1d(sp)
        sltiu t2, t1, 21
        bne t2, zero, :StartRead.known
        nop

        addiu t1, zero, 1

    StartRead.known:
        setreg t2, :Speeds
        addu t2, t2, t1
        bne t3, zero, :StartRead.table
        nop

        addiu t2, t2, 21                    // CD

    StartRead.table:
        lbu t1, $0(t2)
        sb t1, $1d(sp)

    lw t0, :R.Kind(s0)                      // blocks of the DMA for a sector
    sll t0, t0, 4
    lbu t1, $1e(sp)
    sltiu t2, t1, 3
    bne t2, zero, :StartRead.size
    sll t1, t1, 2

    addu t1, zero, zero

    StartRead.size:
        addu t0, t0, t1
        setreg t1, :Blocks
        addu t0, t0, t1
        lhu t2, $0(t0)                      // words in a block
        lhu t3, $2(t0)                      // blocks
        lw t4, :R.Count(s0)
        mult t3, t4
        mflo t3
        srl t4, t3, 16
        beq t4, zero, :StartRead.channel
        nop

        ori t3, zero, $ffff

    StartRead.channel:
        sll t3, t3, 16
        or t3, t3, t2
        lui t0, $bf80
        sw zero, $10b8(t0)
        lw t1, :R.Address(s0)
        sw t1, :V.Start(s2)
        sw t1, $10b0(t0)
        sw t3, $10b4(t0)
        setreg t1, $41000200
        sw t1, $10b8(t0)

    lw t0, :R.Owner(s0)
    sw t0, :V.Owner(s2)
    lw t0, :R.Kind(s0)
    addiu a0, t0, 6                         // 6 data, 7 sound, 8 DVD sectors
    addiu a3, zero, :Reason.Read
    addiu t1, zero, 1
    bne t0, t1, :StartRead.send
    addiu a1, sp, $14

    addiu a3, zero, :Reason.Audio

    StartRead.send:
        jal :Send
        addiu a2, zero, 11

        s1 = 1

    StartRead.end:
        jal :CpuResume
        lw a0, $10(sp)

        addiu sp, sp, $28
        return s1
}

Blocks:                                     // words in a block and blocks for each pattern
    hexcode $00100020                       // data: 2048 bytes
    hexcode $00610006                       // 2328
    hexcode $0027000f                       // 2340
    hexcode 0
    hexcode $0031000c                       // sound: 2352 bytes
    hexcode $00250010                       // 2368
    hexcode $0033000c                       // 2448
    hexcode 0
    hexcode $002b000c                       // DVD sectors: 2064 bytes
    hexcode $002b000c
    hexcode $002b000c
    hexcode 0

Speeds:                                     // for speeds 0 to 20 in the mode: DVD, then CD
    hexcode $02018302
    hexcode $83830302
    hexcode $83408383
    hexcode $83838383
    hexcode $83838383
    hexcode $01850403
    hexcode $85040302
    hexcode $40858585
    hexcode $85850285
    hexcode $85858585
    hexcode $00000585


//------------------------------------------------------------------------------
CdReadAudio:                                // sector, count, buffer, mode
    beq zero, zero, :CdRead.kind
    addiu t0, zero, 1


//------------------------------------------------------------------------------
CdReadRaw:
    beq zero, zero, :CdRead.kind
    addiu t0, zero, 2


//------------------------------------------------------------------------------
CdRead:
    addu t0, zero, zero

    CdRead.kind:
        addiu sp, sp, -$30
        sw ra, $28(sp)
        sw a0, $10(sp)
        sw a1, $14(sp)
        sw a2, $18(sp)
        sw a3, $1c(sp)
        sw t0, $20(sp)
        sw zero, $24(sp)                    // Owner.Caller
        jal :StartRead
        addiu a0, sp, $10

        lw ra, $28(sp)
        jr ra
        addiu sp, sp, $30


//------------------------------------------------------------------------------
// CdReadChain(entries, mode): entries of sector, count and address follow each other
// up to one of $ffffffff. Bit 0 of an address is a mark.
//------------------------------------------------------------------------------
fnc CdReadChain(EE a0, EE a1)
{
    setreg t0, :Vars
    lw t1, :V.Busy(t0)
    if (t1 != zero)
    {
        return 0
    }

    addiu t1, a0, $c
    sw t1, :V.Chain(t0)
    setreg t2, :ChainRead
    sw a1, :R.Mode(t2)
    call ChainStep(a0)
    if (v0 == zero)
    {
        setreg t0, :Vars
        sw zero, :V.Chain(t0)
    }
}


//------------------------------------------------------------------------------
fnc ChainStep(EE a0)                                    // entry
{
    setreg t0, :ChainRead
    lw t1, $0(a0)
    sw t1, :R.Sector(t0)
    lw t1, $4(a0)
    sw t1, :R.Count(t0)
    lw t1, $8(a0)
    srl t1, t1, 1
    sll t1, t1, 1
    sw t1, :R.Address(t0)
    call StartRead(t0)
}


//------------------------------------------------------------------------------
// CdGetToc(buffer): 2064 bytes from a DVD, 1024 from a CD. A thread waits for them.
//------------------------------------------------------------------------------
fnc CdGetToc(EE a0) \s0,s1
{
    s0 = a0
    s1 = 0
    addiu sp, sp, -$18
    jal :CpuSuspend
    addiu a0, sp, $10

    setreg t0, :Vars
    lw t1, :V.Busy(t0)
    if (t1 == zero)
    {
        sw zero, :V.Owner(t0)
        sw s0, :V.Start(t0)
        lui t1, $bf40
        lbu t1, :Drive.Type(t1)
        setreg t2, $00080020                // 8 blocks of 32 words
        addiu t3, zero, $14
        beq t1, t3, :CdGetToc.dvd
        addiu t3, zero, $fe

        bne t1, t3, :CdGetToc.channel
        nop

        CdGetToc.dvd:
            setreg t2, $002b000c

        CdGetToc.channel:
            lui t1, $bf80
            sw zero, $10b8(t1)
            sw s0, $10b0(t1)
            sw t2, $10b4(t1)
            setreg t2, $41000200
            sw t2, $10b8(t1)
            sb zero, $14(sp)
            addiu a0, zero, 9
            addiu a1, sp, $14
            addiu a2, zero, 1
            jal :Send
            addiu a3, zero, :Reason.Toc

            s1 = 1
    }

    jal :CpuResume
    lw a0, $10(sp)

    addiu sp, sp, $18
    if (s1 != zero)
    {
        call CdSync(0)
    }

    return s1
}


//------------------------------------------------------------------------------
CdGetReadPos:                               // bytes of the read that runs
    setreg t0, :Vars
    lw t1, :V.Busy(t0)
    addiu t2, zero, :Reason.Read
    bne t1, t2, :CdGetReadPos.none
    lui t1, $bf80

    lw t1, $10b0(t1)
    lw t0, :V.Start(t0)
    jr ra
    subu v0, t1, t0

    CdGetReadPos.none:
        jr ra
        addu v0, zero, zero


//==============================================================================
// Interrupt 2: a command is done, the power button, or the tray
//==============================================================================

fnc OnDrive(EE a0) \s0,s1,s2,s3
{
    setreg s0, :Vars
    lui s1, $bf40
    lbu s2, :Drive.Cause(s1)
    sb s2, :Drive.Cause(s1)
    andi t0, s2, 4
    beq t0, zero, :OnDrive.command
    nop

    lw t0, :V.PowerCall(s0)
    beq t0, zero, :OnDrive.command
    nop

    addu s3, gp, zero
    lw a0, :V.PowerValue(s0)
    jalr t0
    lw gp, :V.PowerGp(s0)

    addu gp, s3, zero

    OnDrive.command:
        lw s3, :V.Busy(s0)
        beq s3, zero, :OnDrive.end
        andi t0, s2, 1

        bne t0, zero, :OnDrive.done
        lbu t1, :Drive.Error(s1)

        andi t0, s2, 8                      // the tray opened: a command cannot go on
        beq t0, zero, :OnDrive.end
        lbu t0, :Drive.Ready(s1)

        andi t0, t0, $80
        bne t0, zero, :OnDrive.end
        addiu t1, zero, $11

    OnDrive.done:
        sw t1, :V.Error(s0)
        sw zero, :V.Busy(s0)
        lw s2, :V.Owner(s0)
        beq t1, zero, :OnDrive.owner
        nop

        lui t0, $bf80                       // no data will come any more
        sw zero, $10b8(t0)
        sw zero, :V.Chain(s0)

    OnDrive.owner:
        addiu t0, zero, :Owner.Device
        bne s2, t0, :OnDrive.stream
        addiu a1, zero, :Flag.Idle

        sw t1, :V.DeviceError(s0)
        addiu a1, zero, $3                  // Flag.Idle, Flag.Device

    OnDrive.stream:
        jal :iSetEvent
        lw a0, :V.Flag(s0)

        addiu t0, zero, :Owner.Stream
        bne s2, t0, :OnDrive.chain
        nop

        lw a0, :V.Error(s0)
        sw zero, :V.Error(s0)               // only CdStRead tells of it
        call StreamDone(a0)

    OnDrive.chain:
        bne s2, zero, :OnDrive.next
        lw a0, :V.Chain(s0)

        beq a0, zero, :OnDrive.callback
        lw t0, $0(a0)

        addiu t1, zero, -1
        beq t0, t1, :OnDrive.unchain
        addiu t1, a0, $c

        sw t1, :V.Chain(s0)
        call ChainStep(a0)
        beq zero, zero, :OnDrive.end
        nop

    OnDrive.unchain:
        sw zero, :V.Chain(s0)

    OnDrive.callback:
        lw t0, :V.Callback(s0)
        beq t0, zero, :OnDrive.next
        slti t1, s3, :Reason.None

        beq t1, zero, :OnDrive.next
        addu s1, gp, zero

        addu a0, s3, zero
        jalr t0
        lw gp, :V.CallbackGp(s0)

        addu gp, s1, zero

    OnDrive.next:
        call StreamNext()

    OnDrive.end:
        return 1
}


//------------------------------------------------------------------------------
CdCallback:                                 // function(reason), called in interrupts
    setreg t0, :Vars
    lw v0, :V.Callback(t0)
    sw a0, :V.Callback(t0)
    jr ra
    sw gp, :V.CallbackGp(t0)


//------------------------------------------------------------------------------
CdPowerCallback:                            // function, value for it
    setreg t0, :Vars
    lw v0, :V.PowerCall(t0)
    sw a0, :V.PowerCall(t0)
    sw a1, :V.PowerValue(t0)
    jr ra
    sw gp, :V.PowerGp(t0)


//------------------------------------------------------------------------------
CdStream0:
    setreg t0, :Vars
    lw v0, :V.Stream0(t0)
    jr ra
    sw a0, :V.Stream0(t0)


//------------------------------------------------------------------------------
CdStream1:
    setreg t0, :Vars
    lw v0, :V.Stream1(t0)
    jr ra
    sw a0, :V.Stream1(t0)


//==============================================================================
// State
//==============================================================================

//------------------------------------------------------------------------------
// CdSync(mode): waits until no command runs. An odd mode, or an interrupt, only asks:
// 1 while one runs.
//------------------------------------------------------------------------------
fnc CdSync(EE a0) \s0
{
    andi s0, a0, 1
    jal :QueryIntrContext
    nop

    or v0, v0, s0
    setreg t0, :Vars
    if (v0 != zero)
    {
        lw t0, :V.Busy(t0)
        sltu v0, zero, t0
        return v0
    }

    lw a0, :V.Flag(t0)
    addiu a1, zero, :Flag.Idle
    addu a2, zero, zero
    jal :WaitEvent
    addu a3, zero, zero

    return 0
}


//------------------------------------------------------------------------------
CdCheckCmd:                                 // 1 when a command can be sent
    setreg t0, :Vars
    lw t0, :V.Busy(t0)
    jr ra
    sltiu v0, t0, 1


//------------------------------------------------------------------------------
fnc CdInit(EE a0)                                       // 0 and others wait, 1 does not, 5 ends
{
    if (a0 == zero)
    {
        call CdSync(0)
    }

    return 1
}


//------------------------------------------------------------------------------
CdGetError:
    setreg t0, :Vars
    jr ra
    lw v0, :V.Error(t0)


//------------------------------------------------------------------------------
CdStatus:
    lui t0, $bf40
    jr ra
    lbu v0, :Drive.Status(t0)


//------------------------------------------------------------------------------
CdStatus2:
    lui t0, $bf40
    jr ra
    lbu v0, :Drive.Sticky(t0)


//------------------------------------------------------------------------------
CdGetDiskType:
    lui t0, $bf40
    jr ra
    lbu v0, :Drive.Type(t0)


//------------------------------------------------------------------------------
// CdDiskReady(mode): 2 ready, 6 not. Mode 0 waits until it is, and until the drive
// knows what disc there is.
//------------------------------------------------------------------------------
fnc CdDiskReady(EE a0) \s0
{
    s0 = a0
    beq s0, zero, :CdDiskReady.wait
    nop

    setreg t0, :Vars
    lw t0, :V.Busy(t0)
    lui t1, $bf40
    lbu t1, :Drive.Ready(t1)
    andi t1, t1, $c0
    xori t1, t1, $40
    or t0, t0, t1
    if (t0 != zero)
    {
        return 6
    }

    return 2

    CdDiskReady.wait:
        call CdSync(0)
        lui t1, $bf40
        lbu t0, :Drive.Type(t1)
        addiu t0, t0, -1
        sltiu t0, t0, 5                     // 1 to 5: looking at it
        bne t0, zero, :CdDiskReady.later
        lbu t0, :Drive.Ready(t1)

        andi t0, t0, $c0
        addiu t1, zero, $40
        beq t0, t1, :CdDiskReady.ready
        nop

    CdDiskReady.later:
        jal :DelayThread
        addiu a0, zero, 2000

        beq zero, zero, :CdDiskReady.wait
        nop

    CdDiskReady.ready:
        return 2
}


//------------------------------------------------------------------------------
// CheckTray(): notes that the tray was open; what is known of the disc is void then
//------------------------------------------------------------------------------
fnc CheckTray(void)
{
    lui t0, $bf40
    lbu t0, :Drive.Sticky(t0)
    andi t0, t0, 1
    if (t0 != zero)
    {
        setreg t0, :Vars
        addiu t1, zero, 1
        sw t1, :V.Changed(t0)
        sw zero, :V.Count(t0)
        sw zero, :V.RootSector(t0)
        call Ask($0105, 0, 0, 0)            // start again with the status of now
    }
}


//------------------------------------------------------------------------------
// CdTrayReq(0 open, 1 close, 2 ask; place for 1 = the tray was open since the last time)
//------------------------------------------------------------------------------
fnc CdTrayReq(EE a0, EE a1) \s0,s1
{
    s0 = a0
    s1 = a1
    call CheckTray()
    slti t0, s0, 2
    if (t0 != zero)
    {
        addiu sp, sp, -$18
        sb s0, $10(sp)
        addiu a1, sp, $10
        call Ask($0106, a1, 1, 0)
        addiu sp, sp, $18
    }

    if (s1 != zero)
    {
        setreg t0, :Vars
        lw t1, :V.Changed(t0)
        sw t1, $0(s1)
        sw zero, :V.Changed(t0)
    }

    return 1
}


//------------------------------------------------------------------------------
fnc CdIntToPos(EE a0, EE a1)                            // sector, place: BCD minute, second, sector
{
    addiu a0, a0, 150
    addiu t0, zero, 75
    divu a0, t0
    mflo t1
    mfhi t2
    addiu t0, zero, 60
    divu t1, t0
    mflo t3
    mfhi t4
    addu t5, a1, zero
    jal :Bcd
    addu a0, t2, zero

    sb v0, $2(t5)
    jal :Bcd
    addu a0, t4, zero

    sb v0, $1(t5)
    jal :Bcd
    addu a0, t3, zero

    sb v0, $0(t5)
    return t5
}


//------------------------------------------------------------------------------
Bcd:                                        // a0 = 0 to 99; changes t6, t7
    addiu t6, zero, 10
    divu a0, t6
    mflo t6
    mfhi t7
    sll t6, t6, 4
    jr ra
    or v0, t6, t7


//------------------------------------------------------------------------------
fnc CdPosToInt(EE a0)
{
    addu t5, a0, zero
    addu a0, t5, zero
    jal :Binary
    addiu a1, zero, 0

    addiu t0, zero, 60
    multu v0, t0
    mflo t4
    addu a0, t5, zero
    jal :Binary
    addiu a1, zero, 1

    addu t4, t4, v0
    addiu t0, zero, 75
    multu t4, t0
    mflo t4
    addu a0, t5, zero
    jal :Binary
    addiu a1, zero, 2

    addu v0, v0, t4
    addiu v0, v0, -150
}


//------------------------------------------------------------------------------
Binary:                                     // address, place of a BCD byte; changes t6, t7
    addu a0, a0, a1
    lbu t6, $0(a0)
    srl t7, t6, 4
    sll v0, t7, 3
    addu v0, v0, t7
    addu v0, v0, t7
    andi t6, t6, 15
    jr ra
    addu v0, v0, t6


//==============================================================================
// Commands to the controller
//==============================================================================

//------------------------------------------------------------------------------
// Ask(command + bytes of the answer * $100, parameters, count, place for the answer):
// always 1. Bytes the controller does not send become 0.
//------------------------------------------------------------------------------
fnc Ask(EE a0, EE a1, EE a2, EE a3) \s0,s1,s2,s3
{
    s0 = a0
    s1 = a1
    s2 = a2
    s3 = a3
    addiu sp, sp, -$18
    jal :CpuSuspend
    addiu a0, sp, $10

    lui t0, $bf40

    Ask.clear:                              // drop what an earlier command left
        lbu t1, :Drive.SReady(t0)
        andi t2, t1, $80
        bne t2, zero, :Ask.clear
        andi t2, t1, $40

        bne t2, zero, :Ask.parameter
        nop

        lbu t1, :Drive.SData(t0)
        beq zero, zero, :Ask.clear
        nop

    Ask.parameter:
        blez s2, :Ask.send
        addiu s2, s2, -1

        lbu t1, $0(s1)
        sb t1, :Drive.SReady(t0)
        beq zero, zero, :Ask.parameter
        addiu s1, s1, 1

    Ask.send:
        sb s0, :Drive.SCommand(t0)
        srl s0, s0, 8

    Ask.wait:
        lbu t1, :Drive.SReady(t0)
        andi t2, t1, $80
        bne t2, zero, :Ask.wait
        nop

    Ask.answer:
        beq s0, zero, :Ask.end
        addiu s0, s0, -1

        lbu t1, :Drive.SReady(t0)
        andi t1, t1, $40
        bne t1, zero, :Ask.put
        addu t2, zero, zero

        lbu t2, :Drive.SData(t0)

    Ask.put:
        beq s3, zero, :Ask.answer
        nop

        sb t2, $0(s3)
        beq zero, zero, :Ask.answer
        addiu s3, s3, 1

    Ask.end:
        jal :CpuResume
        lw a0, $10(sp)

        addiu sp, sp, $18
        return 1
}


//------------------------------------------------------------------------------
// Simple(kind, value or buffer, place for the status): kind has a byte each for command,
// first parameter ($ff none), bytes that go to the controller ($ff: the value), and
// bytes that come back behind the status
//------------------------------------------------------------------------------
fnc Simple(EE a0, EE a1, EE a2) \s0,s1,s2,s3
{
    s0 = a0
    s1 = a1
    s2 = a2
    addiu sp, sp, -$38                      // $10 parameters, $24 answer
    addiu t0, sp, $10
    srl t1, s0, 8
    andi t1, t1, $ff
    addiu t2, zero, $ff
    beq t1, t2, :Simple.data
    srl t3, s0, 16

    sb t1, $0(t0)
    addiu t0, t0, 1

    Simple.data:
        andi t3, t3, $ff
        bne t3, t2, :Simple.next
        addu t4, s1, zero

        sb s1, $0(t0)
        addiu t0, t0, 1
        addu t3, zero, zero

    Simple.next:
        beq t3, zero, :Simple.send
        addiu t3, t3, -1

        lbu t5, $0(t4)
        addiu t4, t4, 1
        sb t5, $0(t0)
        beq zero, zero, :Simple.next
        addiu t0, t0, 1

    Simple.send:
        addiu a1, sp, $10
        subu a2, t0, a1
        srl s3, s0, 24                      // bytes that come back
        addiu t1, s3, 1
        sll t1, t1, 8
        andi a0, s0, $ff
        or a0, a0, t1
        jal :Ask
        addiu a3, sp, $24

        if (s2 != zero)
        {
            lbu t0, $24(sp)
            sw t0, $0(s2)
        }

        beq s3, zero, :Simple.end
        addu a0, s1, zero

        addiu a1, sp, $25
        jal :MemCopy
        addu a2, s3, zero

    Simple.end:
        addiu sp, sp, $38
        return 1
}


//------------------------------------------------------------------------------
CdRI:                                       // 8 bytes, status
    addu a2, a1, zero
    addu a1, a0, zero
    setreg a0, $0800ff12
    j :Simple
    nop


//------------------------------------------------------------------------------
CdWI:
    addu a2, a1, zero
    addu a1, a0, zero
    setreg a0, $0008ff13
    j :Simple
    nop


//------------------------------------------------------------------------------
CdReadConsoleId:                            // 8 bytes, status
    addu a2, a1, zero
    addu a1, a0, zero
    setreg a0, $08004503
    j :Simple
    nop


//------------------------------------------------------------------------------
CdWriteConsoleId:
    addu a2, a1, zero
    addu a1, a0, zero
    setreg a0, $00084403
    j :Simple
    nop


//------------------------------------------------------------------------------
CdCtrlADout:                                // value, status
    addu a2, a1, zero
    addu a1, a0, zero
    setreg a0, $00ffff14
    j :Simple
    nop


//------------------------------------------------------------------------------
CdForbidDVDP:                               // status
    addu a2, a0, zero
    ori a0, zero, $ff15
    j :Simple
    nop


//------------------------------------------------------------------------------
CdReadSubQ:                                 // 10 bytes, status
    addu a2, a1, zero
    addu a1, a0, zero
    setreg a0, $0a00ff02
    j :Simple
    nop


//------------------------------------------------------------------------------
CdAutoAdjust:                               // value, status
    addu a2, a1, zero
    addu a1, a0, zero
    setreg a0, $00ffff16
    j :Simple
    nop


//------------------------------------------------------------------------------
CdBlueLed:                                  // value, status
    addu a2, a1, zero
    addu a1, a0, zero
    setreg a0, $00ffff1c
    j :Simple
    nop


//------------------------------------------------------------------------------
CdCancelPowerOff:                           // status
    addu a2, a0, zero
    ori a0, zero, $ff1b
    j :Simple
    nop


//------------------------------------------------------------------------------
CdPowerOff:                                 // status
    addu a2, a0, zero
    ori a0, zero, $ff0f
    j :Simple
    nop


//------------------------------------------------------------------------------
CdBootCertify:                              // 4 bytes
    addu a1, a0, zero
    addu a2, zero, zero
    setreg a0, $0004ff1a
    j :Simple
    nop


//------------------------------------------------------------------------------
CdCloseConfig:                              // status
    addu a2, a0, zero
    ori a0, zero, $ff43
    j :Simple
    nop


//------------------------------------------------------------------------------
CdMV:                                       // 3 bytes: version and kind of console; status
    addu a2, a1, zero
    addu a1, a0, zero
    setreg a0, $03000003
    j :Simple
    nop


//------------------------------------------------------------------------------
fnc CdRM(EE a0, EE a1) \s0,s1                           // 16 bytes, status
{
    s0 = a0
    s1 = a1
    setreg a0, $08000017
    call Simple(a0, s0, s1)
    lw t0, $0(s1)
    if (t0 == zero)
    {
        setreg a0, $08000817
        addiu a1, s0, 8
        call Simple(a0, a1, s1)
    }

    return 1
}


//------------------------------------------------------------------------------
fnc CdWM(EE a0, EE a1) \s0,s1
{
    s0 = a0
    s1 = a1
    setreg a0, $00080018
    call Simple(a0, s0, s1)
    lw t0, $0(s1)
    if (t0 == zero)
    {
        setreg a0, $00080818
        addiu a1, s0, 8
        call Simple(a0, a1, s1)
    }

    return 1
}


//------------------------------------------------------------------------------
fnc CdReadNvm(EE a0, EE a1, EE a2) \s0,s1               // address, place, status (a byte)
{
    s0 = a1
    s1 = a2
    addiu sp, sp, -$18
    srl t0, a0, 8
    sb t0, $10(sp)
    sb a0, $11(sp)
    addiu a0, zero, $030a
    addiu a1, sp, $10
    addiu a2, zero, 2
    jal :Ask
    addiu a3, sp, $14

    lbu t0, $14(sp)
    sb t0, $0(s1)
    lbu t0, $15(sp)
    lbu t1, $16(sp)
    sll t0, t0, 8
    or t0, t0, t1
    sh t0, $0(s0)
    addiu sp, sp, $18
    return 1
}


//------------------------------------------------------------------------------
fnc CdWriteNvm(EE a0, EE a1, EE a2)                     // address, value, status (a byte)
{
    addiu sp, sp, -$18
    srl t0, a0, 8
    sb t0, $10(sp)
    sb a0, $11(sp)
    srl t0, a1, 8
    sb t0, $12(sp)
    sb a1, $13(sp)
    addu a3, a2, zero
    addiu a0, zero, $010b
    addiu a1, sp, $10
    jal :Ask
    addiu a2, zero, 4

    addiu sp, sp, $18
    return 1
}


//------------------------------------------------------------------------------
// CdOpenConfig(area, 0 read or 1 write, blocks, status)
//------------------------------------------------------------------------------
fnc CdOpenConfig(EE a0, EE a1, EE a2, EE a3)
{
    addiu sp, sp, -$18
    sb a1, $10(sp)
    sb a0, $11(sp)
    sb a2, $12(sp)
    setreg t0, :ConfigBlocks
    sw a2, $0(t0)
    addu a2, a3, zero
    addiu a1, sp, $10
    setreg a0, $0003ff40
    jal :Simple
    nop

    addiu sp, sp, $18
    return 1
}


//------------------------------------------------------------------------------
// A block has 15 bytes for the caller, and their sum
//------------------------------------------------------------------------------
fnc CdReadConfig(EE a0, EE a1) \s0,s1,s2                // buffer, status
{
    s0 = a0
    s1 = a1
    setreg s2, :ConfigBlocks
    lw s2, $0(s2)
    sw zero, $0(s1)
    addiu sp, sp, -$20

    CdReadConfig.block:
        blez s2, :CdReadConfig.end
        addiu a3, sp, $10

        call Ask($1041, 0, 0, a3)
        addu a0, s0, zero
        addiu a1, sp, $10
        jal :MemCopy
        addiu a2, zero, 15

        addiu s0, s0, 15
        beq zero, zero, :CdReadConfig.block
        addiu s2, s2, -1

    CdReadConfig.end:
        addiu sp, sp, $20
        return 1
}


//------------------------------------------------------------------------------
fnc CdWriteConfig(EE a0, EE a1) \s0,s1,s2
{
    s0 = a0
    s1 = a1
    setreg s2, :ConfigBlocks
    lw s2, $0(s2)
    sw zero, $0(s1)
    addiu sp, sp, -$20

    CdWriteConfig.block:
        blez s2, :CdWriteConfig.end
        addu t0, zero, zero

        addu t2, zero, zero

    CdWriteConfig.byte:
        addu t3, s0, t0
        lbu t3, $0(t3)
        addu t2, t2, t3
        addu t4, sp, t0
        sb t3, $10(t4)
        addiu t0, t0, 1
        slti t3, t0, 15
        bne t3, zero, :CdWriteConfig.byte
        nop

        sb t2, $1f(sp)
        setreg a0, $0010ff42
        addiu a1, sp, $10
        call Simple(a0, a1, s1)
        lw t0, $0(s1)
        bne t0, zero, :CdWriteConfig.end
        addiu s0, s0, 15

        beq zero, zero, :CdWriteConfig.block
        addiu s2, s2, -1

    CdWriteConfig.end:
        addiu sp, sp, $20
        return 1
}


//------------------------------------------------------------------------------
fnc CdReadClock(EE a0) \s0                              // status, second, minute, hour, 0, day, month, year
{
    s0 = a0
    call CdRC(s0)
    lbu t0, $6(s0)
    andi t0, t0, $7f                        // the top bit does not belong to the month
    sb t0, $6(s0)
    return 1
}


//------------------------------------------------------------------------------
fnc CdRC(EE a0)
{
    addu a3, a0, zero
    addiu a0, zero, $0808
    jal :Ask
    addu a2, zero, zero
}


//------------------------------------------------------------------------------
fnc CdWriteClock(EE a0)
{
    addu a3, a0, zero                       // the status goes into the first byte
    addiu a1, a0, 1
    addiu a0, zero, $0109
    jal :Ask
    addiu a2, zero, 7
}


//------------------------------------------------------------------------------
fnc CdApplySCmd(EE a0, EE a1, EE a2, EE a3)             // command, parameters, count, 16 bytes
{
    andi a0, a0, $ff
    ori a0, a0, $1000
    jal :Ask
    andi a2, a2, $ffff
}


//------------------------------------------------------------------------------
// CdDualInfo(place for 1 = two layers, place for the first sector of the second)
//------------------------------------------------------------------------------
fnc CdDualInfo(EE a0, EE a1) \s0,s1,s2
{
    s0 = a0
    s1 = a1
    sw zero, $0(s0)
    sw zero, $0(s1)
    jal :CdGetDiskType
    nop

    if (v0 != $14)
    {
        return 1
    }

    call TakeLock()
    setreg s2, :Vars
    sw zero, :V.Count(s2)                   // the buffer gets something else

    CdDualInfo.start:
        setreg s2, :Vars
        lw a0, :V.Buffer(s2)
        call CdGetToc(a0)
        s2 = v0
        call CdSync(0)
        beq s2, zero, :CdDualInfo.start
        nop

        setreg s2, :Vars
    lw t0, :V.Error(s2)
    if (t0 == zero)
    {
        lw t0, :V.Buffer(s2)
        lbu t1, $e(t0)
        andi t1, t1, $60                    // layers - 1
        beq t1, zero, :CdDualInfo.one
        addiu t1, zero, 1

        sw t1, $0(s0)
        lbu t1, $15(t0)                     // last sector of the first, from $30000
        lbu t2, $16(t0)
        lbu t3, $17(t0)
        sll t1, t1, 16
        sll t2, t2, 8
        or t1, t1, t2
        or t1, t1, t3
        lui t2, $fffd
        addu t1, t1, t2
        addiu t1, t1, 1
        sw t1, $0(s1)

        CdDualInfo.one:
            nop
    }

    call FreeLock()
    return 1
}


//==============================================================================
// Files of the disc (ISO 9660). Whoever calls these has the lock.
//==============================================================================

//------------------------------------------------------------------------------
fnc TakeLock(void)
{
    setreg a0, :Vars
    lw a0, :V.Lock(a0)
    jal :WaitSema
    nop
}


//------------------------------------------------------------------------------
fnc FreeLock(void)
{
    setreg a0, :Vars
    lw a0, :V.Lock(a0)
    jal :SignalSema
    nop
}


//------------------------------------------------------------------------------
// ReadSectors(sector, count, address): 0, or the drive's error. Waits for the drive if
// others use it, tries a sector that cannot be read again, and lets other threads run.
//------------------------------------------------------------------------------
fnc ReadSectors(EE a0, EE a1, EE a2) \s0,s1,s2
{
    setreg s0, :DeviceRead
    sw a0, :R.Sector(s0)
    sw a1, :R.Count(s0)
    sw a2, :R.Address(s0)
    setreg s1, :Vars
    addiu s2, zero, 3

    ReadSectors.start:
        call SetFlag(0, :Flag.Device)
        call StartRead(s0)
        bne v0, zero, :ReadSectors.wait
        nop

        call CdSync(0)
        beq zero, zero, :ReadSectors.start
        nop

    ReadSectors.wait:
        lw a0, :V.Flag(s1)
        addiu a1, zero, :Flag.Device
        addu a2, zero, zero
        jal :WaitEvent
        addu a3, zero, zero

        lw v0, :V.DeviceError(s1)
        beq v0, zero, :ReadSectors.end
        addiu t0, zero, $30

        bne v0, t0, :ReadSectors.end
        addiu s2, s2, -1

        bne s2, zero, :ReadSectors.start
        nop

    ReadSectors.end:
        nop
}


//------------------------------------------------------------------------------
// GetSector(sector, sectors that belong to it from there on): its address, or 0. More of
// them are read along.
//------------------------------------------------------------------------------
fnc GetSector(EE a0, EE a1) \s0,s1
{
    s0 = a0
    setreg s1, :Vars
    lw t0, :V.First(s1)
    subu t0, s0, t0
    lw t1, :V.Count(s1)
    sltu t1, t0, t1
    bne t1, zero, :GetSector.there
    nop

    slti t0, a1, 9                          // Buffer.Sectors
    bne t0, zero, :GetSector.read
    nop

    addiu a1, zero, :Buffer.Sectors

    GetSector.read:
        sw s0, :V.First(s1)
        sw a1, :V.Count(s1)
        lw a2, :V.Buffer(s1)
        call ReadSectors(s0, a1, a2)
        beq v0, zero, :GetSector.done
        lw t0, :V.Count(s1)

        sw zero, :V.Count(s1)
        addiu a1, zero, 1                   // one behind it may be the bad one
        bne t0, a1, :GetSector.read
        nop

        return 0

    GetSector.done:
        addu t0, zero, zero

    GetSector.there:
        sll t0, t0, 11
        lw v0, :V.Buffer(s1)
        addu v0, v0, t0
}


//------------------------------------------------------------------------------
Word:                                       // the word at a0, on any address; changes t8, t9
    lbu v0, $0(a0)
    lbu t8, $1(a0)
    lbu t9, $2(a0)
    sll t8, t8, 8
    or v0, v0, t8
    lbu t8, $3(a0)
    sll t9, t9, 16
    or v0, v0, t9
    sll t8, t8, 24
    jr ra
    or v0, v0, t8


//------------------------------------------------------------------------------
fnc FindRoot(void) \s0,s1                               // 1 = there is a volume
{
    call CheckTray()
    setreg s0, :Vars
    lw t0, :V.RootSector(s0)
    bne t0, zero, :FindRoot.end
    addiu v0, zero, 1

    call CdDiskReady(0)
    sw zero, :V.Count(s0)
    lw a0, :V.Base(s0)
    addiu a0, a0, 16
    call GetSector(a0, 1)
    if (v0 == zero)
    {
        return 0
    }

    s1 = v0
    addiu a0, s1, 1
    jal :Word
    nop

    setreg t0, $30304443                    // "CD00"
    if (v0 != t0)
    {
        sw zero, :V.Count(s0)
        return 0
    }

    addiu a0, s1, $a6                       // size in the root's entry at $9c
    jal :Word
    nop

    sw v0, :V.RootSize(s0)
    addiu a0, s1, $9e
    jal :Word
    nop

    lw t0, :V.Base(s0)
    addu v0, v0, t0
    sw v0, :V.RootSector(s0)
    addiu v0, zero, 1

    FindRoot.end:
        nop
}


//------------------------------------------------------------------------------
// FindName(name, length, kind of names): looks in the folder in Found, and puts the entry
// there. 1 = found. Kind 1 also takes a file whose name goes on with ";" and a version.
//------------------------------------------------------------------------------
fnc FindName(EE a0, EE a1, EE a2) \s0,s1,s2,s3,s4,s5
{
    s0 = a0
    s1 = a1
    s2 = a2
    setreg t0, :Found
    lw s3, :Found.Sector(t0)
    lw s4, :Found.Size(t0)

    FindName.sector:
        blez s4, :FindName.none
        addiu a1, s4, 2047

        srl a1, a1, 11
        call GetSector(s3, a1)
        beq v0, zero, :FindName.none
        addu s5, v0, zero

    FindName.entry:
        lbu t0, $0(s5)
        beq t0, zero, :FindName.next        // no more in this sector
        nop

        lbu t1, $20(s5)                     // length of its name
        beq t1, s1, :FindName.compare
        addu t2, zero, zero

        beq s2, zero, :FindName.other
        sltu t3, s1, t1

        beq t3, zero, :FindName.other
        addu t3, s5, s1

        lbu t3, $21(t3)
        addiu t4, zero, $3b                 // ";"
        bne t3, t4, :FindName.other
        nop

    FindName.compare:
        addu t3, s0, t2
        lbu t3, $0(t3)
        addu t4, s5, t2
        lbu t4, $21(t4)
        bne t3, t4, :FindName.other
        addiu t2, t2, 1

        bne t2, s1, :FindName.compare
        nop

        call TakeEntry(s5)
        return 1

    FindName.other:
        addu s5, s5, t0
        setreg t1, :Vars
        lw t1, :V.Buffer(t1)
        subu t1, s5, t1
        andi t1, t1, $7ff
        bne t1, zero, :FindName.entry
        nop

    FindName.next:
        addiu s3, s3, 1
        beq zero, zero, :FindName.sector
        addiu s4, s4, -2048

    FindName.none:
        return 0
}


//------------------------------------------------------------------------------
// What is known of a file, at Found
//------------------------------------------------------------------------------
define Found.Sector     $00
define Found.Size       $04
define Found.Folder     $08
define Found.Date       $0c                 // 0, second, minute, hour, day, month, year (2 bytes)
define Found.Length     $14
define Found.Name       $18


//------------------------------------------------------------------------------
fnc TakeEntry(EE a0) \s0,s1                             // entry of a folder
{
    s0 = a0
    setreg s1, :Found
    addiu a0, s0, 2
    jal :Word
    nop

    setreg t0, :Vars
    lw t0, :V.Base(t0)
    addu v0, v0, t0
    sw v0, :Found.Sector(s1)
    addiu a0, s0, 10
    jal :Word
    nop

    sw v0, :Found.Size(s1)
    lbu t0, $19(s0)
    andi t0, t0, 2
    sw t0, :Found.Folder(s1)

    sb zero, $c(s1)
    lbu t0, $17(s0)
    sb t0, $d(s1)
    lbu t0, $16(s0)
    sb t0, $e(s1)
    lbu t0, $15(s0)
    sb t0, $f(s1)
    lbu t0, $14(s0)
    sb t0, $10(s1)
    lbu t0, $13(s0)
    sb t0, $11(s1)
    lbu t0, $12(s0)
    addiu t0, t0, 1900
    sb t0, $12(s1)
    srl t0, t0, 8
    sb t0, $13(s1)

    lbu a2, $20(s0)
    sw a2, :Found.Length(s1)
    addu t0, s1, a2
    sb zero, :Found.Name(t0)
    addiu a0, s1, :Found.Name
    jal :MemCopy
    addiu a1, s0, $21
}


//------------------------------------------------------------------------------
// Walk(path, kind of names): fills Found. 0 nothing there, 1 found, 2 the path is empty or
// ends with "\": Found has the folder in front of it. A path starts with "\".
//------------------------------------------------------------------------------
fnc Walk(EE a0, EE a1) \s0,s1,s2
{
    s0 = a0
    s1 = a1
    call FindRoot()
    if (v0 == zero)
    {
        return 0
    }

    setreg t0, :Vars
    lw a0, :V.RootSector(t0)                // its first entry "." is the root itself
    call GetSector(a0, 1)
    if (v0 == zero)
    {
        return 0
    }

    call TakeEntry(v0)
    lbu t0, $0(s0)
    beq t0, zero, :Walk.folder
    addiu t1, zero, $5c

    bne t0, t1, :Walk.none
    nop

    Walk.part:
        lbu t0, $0(s0)
        addiu t1, zero, $5c
        beq t0, t1, :Walk.part
        addiu s0, s0, 1

        beq t0, zero, :Walk.folder
        addiu s0, s0, -1

        setreg t2, :Found
        lw t2, :Found.Folder(t2)
        beq t2, zero, :Walk.none
        addu s2, zero, zero

    Walk.length:
        addu t2, s0, s2
        lbu t0, $0(t2)
        beq t0, zero, :Walk.look
        nop

        bne t0, t1, :Walk.length
        addiu s2, s2, 1

        addiu s2, s2, -1

    Walk.look:
        call FindName(s0, s2, s1)
        beq v0, zero, :Walk.none
        addu s0, s0, s2

        lbu t0, $0(s0)
        bne t0, zero, :Walk.part
        nop

        return 1

    Walk.none:
        return 0

    Walk.folder:
        setreg t0, :Found
        lw t0, :Found.Folder(t0)
        beq t0, zero, :Walk.none
        nop

        return 2
}


//------------------------------------------------------------------------------
CdSearchFile:                               // place for the file, path
    j :CdLayerSearchFile
    addu a2, zero, zero


//------------------------------------------------------------------------------
// CdLayerSearchFile(place, path, layer): 1 = found. The place gets sector, size, name (16)
// and date (8). A disc with one layer has the same files in both.
//------------------------------------------------------------------------------
fnc CdLayerSearchFile(EE a0, EE a1, EE a2) \s0,s1,s2
{
    s0 = a0
    s1 = a1
    addu s2, zero, zero
    addiu sp, sp, -$20
    if (a2 != zero)
    {
        addiu a0, sp, $10
        addiu a1, sp, $14
        call CdDualInfo(a0, a1)
        lw s2, $14(sp)
    }

    addiu sp, sp, $20
    call TakeLock()
    call SetBase(s2)
    call Walk(s1, 0)
    s2 = v0
    if (s2 == 1)
    {
        setreg s1, :Found
        lw t0, :Found.Sector(s1)
        sw t0, $0(s0)
        lw t0, :Found.Size(s1)
        sw t0, $4(s0)
        addiu a0, s0, 8
        addiu a1, s1, :Found.Name
        jal :StrNCopy
        addiu a2, zero, 16

        sb zero, $17(s0)
        addiu a0, s0, $18
        addiu a1, s1, :Found.Date
        jal :MemCopy
        addiu a2, zero, 8
    }

    call SetBase(0)
    call FreeLock()
    xori s2, s2, 1
    sltiu v0, s2, 1
}


//------------------------------------------------------------------------------
fnc SetBase(EE a0)
{
    setreg t0, :Vars
    lw t1, :V.Base(t0)
    beq t1, a0, :SetBase.end
    nop

    sw a0, :V.Base(t0)
    sw zero, :V.RootSector(t0)

    SetBase.end:
        nop
}


//==============================================================================
// Streams: a ring in the caller's memory that is filled while the drive is free
//==============================================================================

define S.Address        $00                 // 0 = no ring
define S.Sectors        $04
define S.Bank           $08                 // sectors read at once
define S.State          $0c                 // below
define S.Next           $10                 // sector that is read next
define S.In             $14                 // place in the ring for it
define S.Out            $18                 // place of the first sector not taken yet
define S.Count          $1c                 // sectors to take
define S.Reading        $20                 // sectors that are on their way; 0 = not wanted
define S.Step           $24                 // Bank, or 1 near a sector that cannot be read
define S.Tries          $28
define S.Error          $2c
define S.Mode           $30

define State.Stopped    0
define State.Runs       1
define State.Paused     2
define State.Ended      3                   // by an error


//------------------------------------------------------------------------------
fnc CdStInit(EE a0, EE a1, EE a2) \s0,s1                // sectors, banks, address of the ring
{
    if (a1 == zero)
    {
        return 0
    }

    divu a0, a1
    mflo s0
    multu s0, a1
    mflo s1
    addiu sp, sp, -$18
    sw a2, $10(sp)
    call CdStStop()
    lw a2, $10(sp)
    addiu sp, sp, $18
    if (s0 == zero)
    {
        return 0
    }

    setreg t0, :Stream
    sw a2, :S.Address(t0)
    sw s1, :S.Sectors(t0)
    sw s0, :S.Bank(t0)
    return 1
}


//------------------------------------------------------------------------------
fnc CdStStart(EE a0, EE a1)                             // sector, mode
{
    setreg t0, :Stream
    lw t1, :S.Address(t0)
    if (t1 == zero)
    {
        return 0
    }

    addu t1, zero, zero
    beq a1, zero, :CdStStart.mode
    nop

    lbu t1, $0(a1)
    lbu t2, $1(a1)
    sll t2, t2, 8
    or t1, t1, t2

    CdStStart.mode:                         // always whole sectors of 2048 bytes
        sw t1, :S.Mode(t0)
        call StreamFrom(a0)
        return 1
}


//------------------------------------------------------------------------------
CdStSeek:                                   // sector
    setreg t0, :Stream
    lw t0, :S.State(t0)
    beq t0, zero, :CdStSeek.none
    nop

    j :StreamFrom
    nop

    CdStSeek.none:
        jr ra
        addu v0, zero, zero


//------------------------------------------------------------------------------
fnc StreamFrom(EE a0) \s0                               // the ring starts again with this sector
{
    s0 = a0
    call StreamStop()
    setreg t0, :Stream
    sw s0, :S.Next(t0)
    sw zero, :S.In(t0)
    sw zero, :S.Out(t0)
    sw zero, :S.Count(t0)
    sw zero, :S.Tries(t0)
    sw zero, :S.Error(t0)
    lw t1, :S.Bank(t0)
    sw t1, :S.Step(t0)
    addiu t1, zero, :State.Runs
    sw t1, :S.State(t0)
    call StreamNext()
    return 1
}


//------------------------------------------------------------------------------
// StreamStop(): a read of the stream that runs is broken off, its data not wanted
//------------------------------------------------------------------------------
fnc StreamStop(void)
{
    addiu sp, sp, -$18
    jal :CpuSuspend
    addiu a0, sp, $10

    setreg t0, :Stream
    sw zero, :S.State(t0)
    sw zero, :S.Count(t0)
    lw t1, :S.Reading(t0)
    beq t1, zero, :StreamStop.end
    addiu t2, zero, 1

    sw zero, :S.Reading(t0)
    lui t0, $bf40
    sb t2, :Drive.Break(t0)

    StreamStop.end:
        jal :CpuResume
        lw a0, $10(sp)

        addiu sp, sp, $18
}


//------------------------------------------------------------------------------
fnc CdStStop(void)
{
    call StreamStop()
    call SetFlag(1, :Flag.Stream)           // a reader that waits gets no more
    setreg t0, :Vars
    lw t1, :V.Busy(t0)
    beq t1, zero, :CdStStop.end
    lw t1, :V.Owner(t0)

    addiu t2, zero, :Owner.Stream
    bne t1, t2, :CdStStop.end
    nop

    call CdSync(0)

    CdStStop.end:
        return 1
}


//------------------------------------------------------------------------------
fnc CdStPause(void)
{
    setreg t0, :Stream
    lw t1, :S.State(t0)
    if (t1 == :State.Runs)
    {
        addiu t1, zero, :State.Paused
        sw t1, :S.State(t0)
    }

    return 1
}


//------------------------------------------------------------------------------
fnc CdStResume(void)
{
    setreg t0, :Stream
    lw t1, :S.State(t0)
    if (t1 == :State.Paused)
    {
        addiu t1, zero, :State.Runs
        sw t1, :S.State(t0)
        call StreamNext()
    }

    return 1
}


//------------------------------------------------------------------------------
CdStStat:                                   // sectors to take
    setreg t0, :Stream
    jr ra
    lw v0, :S.Count(t0)


//------------------------------------------------------------------------------
// StreamNext(): reads on if there is room and the drive is free. From threads and
// interrupts.
//------------------------------------------------------------------------------
fnc StreamNext(void) \s0
{
    addiu sp, sp, -$18
    jal :CpuSuspend
    addiu a0, sp, $10

    setreg s0, :Stream
    lw t0, :S.State(s0)
    addiu t1, zero, :State.Runs
    bne t0, t1, :StreamNext.end
    lw t0, :S.Reading(s0)

    bne t0, zero, :StreamNext.end
    lw t1, :S.Sectors(s0)

    lw t2, :S.In(s0)
    subu t2, t1, t2                         // up to the ring's end
    lw t3, :S.Step(s0)
    sltu t4, t2, t3
    beq t4, zero, :StreamNext.room
    nop

    addu t3, t2, zero

    StreamNext.room:
        lw t4, :S.Count(s0)
        subu t1, t1, t4
        sltu t1, t1, t3
        bne t1, zero, :StreamNext.end
        nop

        setreg a0, :StreamRead
        lw t0, :S.Next(s0)
        sw t0, :R.Sector(a0)
        sw t3, :R.Count(a0)
        lw t0, :S.In(s0)
        sll t0, t0, 11
        lw t1, :S.Address(s0)
        addu t0, t0, t1
        sw t0, :R.Address(a0)
        sw t3, :S.Reading(s0)
        call StartRead(a0)
        if (v0 == zero)
        {
            sw zero, :S.Reading(s0)         // the drive is busy: after its command
        }

    StreamNext.end:
        jal :CpuResume
        lw a0, $10(sp)

        addiu sp, sp, $18
}


//------------------------------------------------------------------------------
fnc StreamDone(EE a0) \s0                               // error; from the interrupt only
{
    setreg s0, :Stream
    lw t0, :S.Reading(s0)
    beq t0, zero, :StreamDone.end
    sw zero, :S.Reading(s0)

    bne a0, zero, :StreamDone.error
    lw t1, :S.Next(s0)

    addu t1, t1, t0
    sw t1, :S.Next(s0)
    lw t1, :S.Count(s0)
    addu t1, t1, t0
    sw t1, :S.Count(s0)
    lw t1, :S.In(s0)
    addu t1, t1, t0
    lw t2, :S.Sectors(s0)
    bne t1, t2, :StreamDone.in
    sw zero, :S.Tries(s0)

    addu t1, zero, zero

    StreamDone.in:
        sw t1, :S.In(s0)
        beq zero, zero, :StreamDone.tell
        nop

    StreamDone.error:                       // the sectors in front of the bad one count
        sw a0, :S.Error(s0)
        addiu t1, zero, 1
        sw t1, :S.Step(s0)
        lw t2, :S.Tries(s0)
        addiu t2, t2, 1
        sw t2, :S.Tries(s0)
        sltiu t2, t2, 4
        bne t2, zero, :StreamDone.end
        addiu t1, zero, :State.Ended

        sw t1, :S.State(s0)

    StreamDone.tell:
        setreg a0, :Vars
        lw a0, :V.Flag(a0)
        jal :iSetEvent
        addiu a1, zero, :Flag.Stream

    StreamDone.end:
        nop
}


//------------------------------------------------------------------------------
// CdStRead(sectors, address, 1 = wait for all of them, place for the error): how many
//------------------------------------------------------------------------------
fnc CdStRead(EE a0, EE a1, EE a2, EE a3) \s0,s1,s2,s3,s4,s5
{
    s0 = a0
    s1 = a1
    s2 = a2
    s3 = a3
    s4 = 0
    setreg s5, :Stream

    CdStRead.next:
        beq s4, s0, :CdStRead.end
        nop

        call SetFlag(0, :Flag.Stream)
        lw t0, :S.Count(s5)
        beq t0, zero, :CdStRead.empty
        subu t1, s0, s4

        sltu t2, t1, t0
        beq t2, zero, :CdStRead.wrap
        nop

        addu t0, t1, zero

    CdStRead.wrap:
        lw t1, :S.Sectors(s5)
        lw t2, :S.Out(s5)
        subu t3, t1, t2
        sltu t4, t3, t0
        beq t4, zero, :CdStRead.copy
        nop

        addu t0, t3, zero

    CdStRead.copy:
        addiu sp, sp, -$20
        sw t0, $14(sp)
        addu a0, s1, zero
        lw a1, :S.Address(s5)
        sll t2, t2, 11
        addu a1, a1, t2
        jal :MemCopy
        sll a2, t0, 11

        jal :CpuSuspend
        addiu a0, sp, $10

        lw t0, $14(sp)
        lw t1, :S.Count(s5)
        subu t1, t1, t0
        sw t1, :S.Count(s5)
        lw t1, :S.Out(s5)
        addu t1, t1, t0
        lw t2, :S.Sectors(s5)
        bne t1, t2, :CdStRead.out
        nop

        addu t1, zero, zero

    CdStRead.out:
        sw t1, :S.Out(s5)
        addu s4, s4, t0
        sll t0, t0, 11
        addu s1, s1, t0
        jal :CpuResume
        lw a0, $10(sp)

        addiu sp, sp, $20
        call StreamNext()
        beq zero, zero, :CdStRead.next
        nop

    CdStRead.empty:
        lw t0, :S.State(s5)
        addiu t0, t0, -1
        sltiu t0, t0, 2                     // runs or paused
        beq t0, zero, :CdStRead.end
        nop

        beq s2, zero, :CdStRead.end
        nop

        jal :QueryIntrContext
        nop

        bne v0, zero, :CdStRead.end
        nop

        setreg a0, :Vars
        lw a0, :V.Flag(a0)
        addiu a1, zero, :Flag.Stream
        addu a2, zero, zero
        jal :WaitEvent
        addu a3, zero, zero

        beq zero, zero, :CdStRead.next
        nop

    CdStRead.end:
        if (s3 != zero)
        {
            lw t0, :S.State(s5)
            addu t1, zero, zero
            addiu t2, zero, :State.Ended
            bne t0, t2, :CdStRead.error
            nop

            lw t1, :S.Error(s5)

            CdStRead.error:
                sw t1, $0(s3)
        }

        return s4
}


//==============================================================================
// Devices "cdrom" and "cdrom0" for ioman: all units are the one drive
//==============================================================================

Device:                                     // name, type, version, description, functions
    hexcode :Text.Name
    hexcode $10000010
    hexcode 1
    hexcode :Text.Description
    hexcode :Functions

string Text.Name "cdrom"
string Text.Description "CD/DVD drive"

Functions:
    hexcode :Nothing                        // init
    hexcode :Nothing                        // deinit
    hexcode :Refuse                         // format
    hexcode :DevOpen
    hexcode :DevClose
    hexcode :DevRead
    hexcode :Refuse                         // write
    hexcode :DevSeek
    hexcode :Nothing                        // ioctl
    hexcode :Refuse                         // remove
    hexcode :Refuse                         // mkdir
    hexcode :Refuse                         // rmdir
    hexcode :DevOpenDir
    hexcode :DevClose                       // dclose
    hexcode :DevReadDir
    hexcode :DevGetStat
    hexcode :Refuse                         // chstat
    hexcode :NotThere                       // rename
    hexcode :NotThere                       // chdir
    hexcode :NotThere                       // sync
    hexcode :NotThere                       // mount
    hexcode :NotThere                       // umount
    hexcode :NotThere                       // lseek64
    hexcode :NotThere                       // devctl
    hexcode :NotThere                       // symlink
    hexcode :NotThere                       // readlink
    hexcode :NotThere                       // ioctl2


//------------------------------------------------------------------------------
Nothing:
    jr ra
    addu v0, zero, zero


//------------------------------------------------------------------------------
Refuse:
    jr ra
    addiu v0, zero, -5


//------------------------------------------------------------------------------
NotThere:
    jr ra
    addiu v0, zero, -48


//------------------------------------------------------------------------------
// An open file or folder; Io.Private of the ioman file points to it
//------------------------------------------------------------------------------
define Io.Mode          $00                 // as given to open
define Io.Private       $0c

define F.Used           $00
define F.Sector         $04
define F.Size           $08
define F.Place          $0c
define F.Bytes          $10
define F.Files          16


//------------------------------------------------------------------------------
DevOpen:                                    // file, name, flags
    beq zero, zero, :OpenFound
    addu a2, zero, zero


//------------------------------------------------------------------------------
DevOpenDir:
    beq zero, zero, :OpenFound
    addiu a2, zero, 1


//------------------------------------------------------------------------------
fnc OpenFound(EE a0, EE a1, EE a2) \s0,s1,s2            // file, name, 1 = a folder
{
    s0 = a0
    s1 = a1
    s2 = a2
    call TakeLock()
    call Walk(s1, 1)
    addiu s1, zero, -2
    beq v0, zero, :OpenFound.end
    nop

    setreg t0, :Found

    lw t1, :Found.Folder(t0)
    sltu t1, zero, t1
    bne t1, s2, :OpenFound.end
    nop

    addiu s1, zero, -23
    setreg t1, :Files
    addiu t2, t1, 256                       // F.Files of F.Bytes

    OpenFound.look:
        lw t3, :F.Used(t1)
        beq t3, zero, :OpenFound.free
        addiu t3, zero, 1

        addiu t1, t1, :F.Bytes
        bne t1, t2, :OpenFound.look
        nop

        beq zero, zero, :OpenFound.end
        nop

    OpenFound.free:
        sw t3, :F.Used(t1)
        lw t3, :Found.Sector(t0)
        sw t3, :F.Sector(t1)
        lw t3, :Found.Size(t0)
        sw t3, :F.Size(t1)
        sw zero, :F.Place(t1)
        sw t1, :Io.Private(s0)
        bne s2, zero, :OpenFound.end
        addu s1, zero, zero

        addiu t3, zero, 1                   // IOMAN lets a file be read however it was opened
        sw t3, :Io.Mode(s0)

    OpenFound.end:
        call FreeLock()
        return s1
}


//------------------------------------------------------------------------------
DevClose:
    lw t0, :Io.Private(a0)
    addu v0, zero, zero
    jr ra
    sw zero, :F.Used(t0)


//------------------------------------------------------------------------------
// Whole sectors go straight into the caller's memory, the rest through Buffer
//------------------------------------------------------------------------------
fnc DevRead(EE a0, EE a1, EE a2) \s0,s1,s2,s3,s4        // file, address, size
{
    if (a2 < 0)
    {
        return -1
    }

    lw s0, :Io.Private(a0)
    s1 = a1
    s2 = a2
    lw t0, :F.Size(s0)
    lw t1, :F.Place(s0)
    subu t0, t0, t1                         // what is left
    sltu t1, t0, s2
    if (t1 != zero)
    {
        s2 = t0
    }

    s4 = 0                                  // bytes read
    call TakeLock()

    DevRead.next:
        beq s2, zero, :DevRead.end
        lw t0, :F.Place(s0)

        andi t1, t0, $7ff
        bne t1, zero, :DevRead.part
        srl a1, s2, 11

        beq a1, zero, :DevRead.part
        andi t2, s1, 3

        bne t2, zero, :DevRead.part
        nop

        srl t0, t0, 11
        sll s3, a1, 11
        lw a0, :F.Sector(s0)
        addu a0, a0, t0
        call ReadSectors(a0, a1, s1)
        beq v0, zero, :DevRead.took
        nop

        beq zero, zero, :DevRead.end
        nop

    DevRead.part:
        addiu s3, zero, 2048
        subu s3, s3, t1
        sltu t1, s2, s3
        beq t1, zero, :DevRead.sector
        srl t0, t0, 11

        addu s3, s2, zero

    DevRead.sector:
        lw a0, :F.Sector(s0)
        addu a0, a0, t0
        lw a1, :F.Size(s0)
        addiu a1, a1, 2047
        srl a1, a1, 11
        subu a1, a1, t0
        call GetSector(a0, a1)
        beq v0, zero, :DevRead.end
        lw t0, :F.Place(s0)

        andi t0, t0, $7ff
        addu a1, v0, t0
        addu a0, s1, zero
        jal :MemCopy
        addu a2, s3, zero

    DevRead.took:
        lw t0, :F.Place(s0)
        addu t0, t0, s3
        sw t0, :F.Place(s0)
        addu s1, s1, s3
        addu s4, s4, s3
        beq zero, zero, :DevRead.next
        subu s2, s2, s3

    DevRead.end:
        call FreeLock()
        return s4
}


//------------------------------------------------------------------------------
// From the end (2) an offset counts backwards. A place outside the file becomes its end.
//------------------------------------------------------------------------------
fnc DevSeek(EE a0, EE a1, EE a2)                        // file, offset, from where
{
    sltiu t0, a2, 3
    if (t0 == zero)
    {
        return -22
    }

    lw t0, :Io.Private(a0)
    lw t1, :F.Size(t0)
    if (a2 == 1)
    {
        lw t2, :F.Place(t0)
        addu a1, a1, t2
    }

    if (a2 == 2)
    {
        subu a1, t1, a1
    }

    sltu t2, t1, a1
    if (t2 != zero)
    {
        addu a1, t1, zero
    }

    sw a1, :F.Place(t0)
    return a1
}


//------------------------------------------------------------------------------
// DevReadDir(file, place): status (64 bytes) and name; length of the name, 0 at the end
//------------------------------------------------------------------------------
fnc DevReadDir(EE a0, EE a1) \s0,s1,s2
{
    lw s0, :Io.Private(a0)
    s1 = a1
    s2 = 0
    call TakeLock()

    DevReadDir.sector:
        lw t0, :F.Place(s0)
        lw a1, :F.Size(s0)
        sltu t1, t0, a1
        beq t1, zero, :DevReadDir.end
        srl t0, t0, 11

        addiu a1, a1, 2047
        srl a1, a1, 11
        subu a1, a1, t0
        lw a0, :F.Sector(s0)
        addu a0, a0, t0
        call GetSector(a0, a1)
        addiu s2, zero, -5
        beq v0, zero, :DevReadDir.end
        lw t0, :F.Place(s0)

        addu s2, zero, zero
        andi t1, t0, $7ff
        addu a0, v0, t1
        lbu t1, $0(a0)
        bne t1, zero, :DevReadDir.entry
        addu t1, t1, t0

        srl t0, t0, 11                      // the rest of the sector is empty
        addiu t0, t0, 1
        sll t0, t0, 11
        beq zero, zero, :DevReadDir.sector
        sw t0, :F.Place(s0)

    DevReadDir.entry:
        sw t1, :F.Place(s0)
        call TakeEntry(a0)
        call PutStat(s1)
        setreg t0, :Found
        lbu t1, :Found.Name(t0)
        slti t1, t1, 2
        beq t1, zero, :DevReadDir.name
        lw s2, :Found.Length(t0)

        lbu t1, :Found.Name(t0)             // 0 is "." and 1 is ".."
        addiu s2, t1, 1
        addiu t2, zero, $2e
        sh t2, :Found.Name(t0)
        beq t1, zero, :DevReadDir.name
        nop

        addiu t2, zero, $2e2e
        sh t2, :Found.Name(t0)
        sb zero, $1a(t0)                    // Found.Name + 2

    DevReadDir.name:
        addiu a0, s1, 64
        addiu a1, t0, :Found.Name
        jal :MemCopy
        addiu a2, s2, 1

    DevReadDir.end:
        call FreeLock()
        return s2
}


//------------------------------------------------------------------------------
fnc DevGetStat(EE a0, EE a1, EE a2) \s0,s1              // file, name, place
{
    s0 = a1
    s1 = a2
    call TakeLock()
    call Walk(s0, 1)
    addiu s0, zero, -2
    if (v0 != zero)
    {
        call PutStat(s1)
        s0 = 0
    }

    call FreeLock()
    return s0
}


//------------------------------------------------------------------------------
// PutStat(place): mode, attribute, size, times made, read and changed, 7 words more. Of
// Found.
//------------------------------------------------------------------------------
fnc PutStat(EE a0)
{
    setreg t0, :Found
    lw t1, :Found.Folder(t0)
    addiu t2, zero, $2124                   // a file: all may read it
    beq t1, zero, :PutStat.mode
    nop

    addiu t2, zero, $116d                   // a folder: and look into it

    PutStat.mode:
        sw t2, $0(a0)
        sw zero, $4(a0)
        lw t1, :Found.Size(t0)
        sw t1, $8(a0)
        lw t1, $c(t0)                       // Found.Date
        lw t2, $10(t0)
        sw t1, $c(a0)
        sw t2, $10(a0)
        sw t1, $14(a0)
        sw t2, $18(a0)
        sw t1, $1c(a0)
        sw t2, $20(a0)
        addiu t0, a0, $24
        addiu t1, a0, $40

    PutStat.zero:
        sw zero, $0(t0)
        addiu t0, t0, 4
        bne t0, t1, :PutStat.zero
        nop
}


//------------------------------------------------------------------------------
CdFsvBuffer:                                // memory that others may use while they have the drive
    setreg t0, :Vars
    jr ra
    lw v0, :V.Buffer(t0)


//------------------------------------------------------------------------------
One:                                        // settings that this drive does not need
    jr ra
    addiu v0, zero, 1


//------------------------------------------------------------------------------
// Library table; an entry is found by its place, counted from 0
//------------------------------------------------------------------------------
Library:
    hexcode $41c00000
    hexcode 0
    hexcode $00000101
    hexcode $64766463                       // "cdvdman"
    hexcode $006e616d
    hexcode :Nothing                        // 0
    hexcode :Nothing                        // 1
    hexcode :Nothing                        // 2
    hexcode :Nothing                        // 3
    hexcode :CdInit                         // 4
    hexcode :CdStandby                      // 5
    hexcode :CdRead                         // 6
    hexcode :CdSeek                         // 7
    hexcode :CdGetError                     // 8
    hexcode :CdGetToc                       // 9
    hexcode :CdSearchFile                   // 10
    hexcode :CdSync                         // 11
    hexcode :CdGetDiskType                  // 12
    hexcode :CdDiskReady                    // 13
    hexcode :CdTrayReq                      // 14
    hexcode :CdStop                         // 15
    hexcode :CdPosToInt                     // 16
    hexcode :CdIntToPos                     // 17
    hexcode :Nothing                        // 18
    hexcode :Nothing                        // 19
    hexcode :CdReadRaw                      // 20
    hexcode :CdCheckCmd                     // 21
    hexcode :CdRI                           // 22
    hexcode :CdWI                           // 23
    hexcode :CdReadClock                    // 24
    hexcode :CdWriteClock                   // 25
    hexcode :CdReadNvm                      // 26
    hexcode :CdWriteNvm                     // 27
    hexcode :CdStatus                       // 28
    hexcode :CdApplySCmd                    // 29
    hexcode :Nothing                        // 30
    hexcode :CdOpenConfig                   // 31
    hexcode :CdCloseConfig                  // 32
    hexcode :CdReadConfig                   // 33
    hexcode :CdWriteConfig                  // 34
    hexcode :Nothing                        // 35
    hexcode :Nothing                        // 36
    hexcode :CdCallback                     // 37
    hexcode :CdPause                        // 38
    hexcode :CdBreak                        // 39
    hexcode :CdReadAudio                    // 40
    hexcode :CdReadConsoleId                // 41
    hexcode :CdWriteConsoleId               // 42
    hexcode :CdMV                           // 43
    hexcode :CdGetReadPos                   // 44
    hexcode :CdCtrlADout                    // 45
    hexcode :CdNop                          // 46
    hexcode :CdFsvBuffer                    // 47
    hexcode :CdStream0                      // 48
    hexcode :CdStream1                      // 49
    hexcode :Nothing                        // 50
    hexcode :CdRC                           // 51
    hexcode :CdForbidDVDP                   // 52
    hexcode :CdReadSubQ                     // 53
    hexcode :CdApplyNCmd                    // 54
    hexcode :CdAutoAdjust                   // 55
    hexcode :CdStInit                       // 56
    hexcode :CdStRead                       // 57
    hexcode :CdStSeek                       // 58
    hexcode :CdStStart                      // 59
    hexcode :CdStStat                       // 60
    hexcode :CdStStop                       // 61
    hexcode :CdRead                         // 62
    hexcode :Nothing                        // 63
    hexcode :CdRM                           // 64
    hexcode :CdWM                           // 65
    hexcode :CdReadChain                    // 66
    hexcode :CdStPause                      // 67
    hexcode :CdStResume                     // 68
    hexcode :Nothing                        // 69
    hexcode :CdBootCertify                  // 70
    hexcode :Nothing                        // 71
    hexcode :CdBlueLed                      // 72
    hexcode :CdCancelPowerOff               // 73
    hexcode :CdPowerOff                     // 74
    hexcode :One                            // 75
    hexcode :Nothing                        // 76
    hexcode :CdStSeek                       // 77
    hexcode :CdPowerCallback                // 78
    hexcode :Nothing                        // 79
    hexcode :Nothing                        // 80
    hexcode :One                            // 81
    hexcode :Nothing                        // 82
    hexcode :CdDualInfo                     // 83
    hexcode :CdLayerSearchFile              // 84
    hexcode :Nothing                        // 85
    hexcode :Nothing                        // 86
    hexcode :Nothing                        // 87
    hexcode :Nothing                        // 88
    hexcode :Nothing                        // 89
    hexcode :CdStatus2                      // 90
    hexcode :Nothing                        // 91
    hexcode :Nothing                        // 92
    hexcode :Nothing                        // 93
    hexcode :Nothing                        // 94
    hexcode :Nothing                        // 95
    hexcode :Nothing                        // 96
    hexcode :Nothing                        // 97
    hexcode :Nothing                        // 98
    hexcode :Nothing                        // 99
    hexcode :Nothing                        // 100
    hexcode :Nothing                        // 101
    hexcode :Nothing                        // 102
    hexcode :Nothing                        // 103
    hexcode :Nothing                        // 104
    hexcode :Nothing                        // 105
    hexcode :Nothing                        // 106
    hexcode :Nothing                        // 107
    hexcode :Nothing                        // 108
    hexcode :Nothing                        // 109
    hexcode :Nothing                        // 110
    hexcode :Nothing                        // 111
    hexcode :Nothing                        // 112
    hexcode :Nothing                        // 113
    hexcode :Nothing                        // 114
    hexcode :Nothing                        // 115
    hexcode :Nothing                        // 116
    hexcode :Nothing                        // 117
    hexcode :Nothing                        // 118
    hexcode :Nothing                        // 119
    hexcode :Nothing                        // 120
    hexcode :Nothing                        // 121
    hexcode :Nothing                        // 122
    hexcode :Nothing                        // 123
    hexcode :Nothing                        // 124
    hexcode :Nothing                        // 125
    hexcode :Nothing                        // 126
    hexcode :Nothing                        // 127
    hexcode :Nothing                        // 128
    hexcode :Nothing                        // 129
    hexcode :Nothing                        // 130
    hexcode :Nothing                        // 131
    hexcode :Nothing                        // 132
    hexcode :Nothing                        // 133
    hexcode :Nothing                        // 134
    hexcode :Nothing                        // 135
    hexcode :Nothing                        // 136
    hexcode :Nothing                        // 137
    hexcode :Nothing                        // 138
    hexcode :Nothing                        // 139
    hexcode :Nothing                        // 140
    hexcode :Nothing                        // 141
    hexcode :Nothing                        // 142
    hexcode :Nothing                        // 143
    hexcode :Nothing                        // 144
    hexcode :Nothing                        // 145
    hexcode :Nothing                        // 146
    hexcode :Nothing                        // 147
    hexcode :Nothing                        // 148
    hexcode :Nothing                        // 149
    hexcode :Nothing                        // 150
    hexcode :Nothing                        // 151
    hexcode :Nothing                        // 152
    hexcode :Nothing                        // 153
    hexcode :Nothing                        // 154
    hexcode :Nothing                        // 155
    hexcode :Nothing                        // 156
    hexcode :Nothing                        // 157
    hexcode :Nothing                        // 158
    hexcode :Nothing                        // 159
    hexcode :Nothing                        // 160
    hexcode :Nothing                        // 161
    hexcode :Nothing                        // 162
    hexcode :Nothing                        // 163
    hexcode :Nothing                        // 164
    hexcode :Nothing                        // 165
    hexcode :Nothing                        // 166
    hexcode :Nothing                        // 167
    hexcode :Nothing                        // 168
    hexcode :Nothing                        // 169
    hexcode :Nothing                        // 170
    hexcode :Nothing                        // 171
    hexcode :Nothing                        // 172
    hexcode :Nothing                        // 173
    hexcode :Nothing                        // 174
    hexcode :Nothing                        // 175
    hexcode :Nothing                        // 176
    hexcode :Nothing                        // 177
    hexcode :Nothing                        // 178
    hexcode :Nothing                        // 179
    hexcode :Nothing                        // 180
    hexcode :Nothing                        // 181
    hexcode :Nothing                        // 182
    hexcode :Nothing                        // 183
    hexcode :Nothing                        // 184
    hexcode :Nothing                        // 185
    hexcode :Nothing                        // 186
    hexcode :Nothing                        // 187
    hexcode :Nothing                        // 188
    hexcode :Nothing                        // 189
    hexcode :Nothing                        // 190
    hexcode :Nothing                        // 191
    hexcode 0


//==============================================================================
// Memory
//==============================================================================

Vars:
    addradd $54

Stream:
    addradd $2c

Stream.Mode:
    hexcode 0

DeviceRead:                                 // reads for StartRead
    addradd $8
    hexcode :DeviceMode
    hexcode 0
    hexcode 1                               // Owner.Device

StreamRead:
    addradd $8
    hexcode :Stream.Mode
    hexcode 0
    hexcode 2                               // Owner.Stream

ChainRead:
    addradd $14

DeviceMode:                                 // 16 tries, speed 1
    hexcode $00000110

ConfigBlocks:
    hexcode 0

Found:
    addradd $114

Files:
    addradd 252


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
    hexcode 0
    hexcode 0

    hexcode $41e00000
    hexcode 0
    hexcode $00000101
    hexcode $6d737973                       // "sysmem"
    hexcode $00006d65

AllocMemory:
    hexcode $03e00008
    hexcode $24000004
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

CpuSuspend:
    hexcode $03e00008
    hexcode $24000011

CpuResume:
    hexcode $03e00008
    hexcode $24000012

QueryIntrContext:
    hexcode $03e00008
    hexcode $24000017
    hexcode 0
    hexcode 0

    hexcode $41e00000
    hexcode 0
    hexcode $00000101
    hexcode $63737973                       // "sysclib"
    hexcode $0062696c

MemCopy:
    hexcode $03e00008
    hexcode $2400000c

StrNCopy:
    hexcode $03e00008
    hexcode $2400001e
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

CreateFlag:
    hexcode $03e00008
    hexcode $24000004

SetEvent:
    hexcode $03e00008
    hexcode $24000006

iSetEvent:
    hexcode $03e00008
    hexcode $24000007

ClearEvent:
    hexcode $03e00008
    hexcode $24000008

iClearEvent:
    hexcode $03e00008
    hexcode $24000009

WaitEvent:
    hexcode $03e00008
    hexcode $2400000a
    hexcode 0
    hexcode 0

    hexcode $41e00000
    hexcode 0
    hexcode $00000101
    hexcode $616d6f69                       // "ioman"
    hexcode $0000006e

AddDrv:
    hexcode $03e00008
    hexcode $24000014
    hexcode 0
    hexcode 0
