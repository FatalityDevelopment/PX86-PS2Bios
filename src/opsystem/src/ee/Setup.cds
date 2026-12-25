/*******************************************************************************
 Browser - the settings of the console: reads and writes them, and works on their values

 They are in the NVM, which belongs to the disc controller, as does the clock. Function 11 of
 CDVDFSV passes a command on to it, so this is the way that every console has. The commands run
 as jobs in the background, see Work.cds.

 Setup.Data is what the screens show. A change goes there first and sets a bit of Setup.Dirty.
 SyncSetup writes it a moment later, and reads everything back.
 ******************************************************************************/

define Drive.Command        11              // function of Service.Drive

define Disc.ReadClock       $08             // commands of the disc controller
define Disc.WriteClock      $09
define Disc.ReadIlink       $12
define Disc.WriteIlink      $13
define Disc.ReadModel       $17
define Disc.ReadRegion      $36
define Disc.WriteRegion     $3e
define Disc.OpenConfig      $40
define Disc.ReadConfig      $41
define Disc.WriteConfig     $42
define Disc.CloseConfig     $43
define Disc.More            $03             // its first parameter says what it does

define Clock.Zone           540             // the clock runs in Japanese time, whatever is set


//==============================================================================
// Jobs
//==============================================================================

//------------------------------------------------------------------------------
// Runs once a frame. Starts the jobs: a change is written when nothing else follows it for a
// moment, or when its screen closes. The clock is read twice a second while it is shown.
//------------------------------------------------------------------------------
fnc UpdateSetup(void) \s0
{
    setreg t0, :Vars
    lw t1, :Var.Mailbox(t0)
    setreg t2, :Work
    lw t2, :Work.Job(t2)
    or t1, t1, t2
    if (t1 != zero)
    {
        return
    }

    setreg s0, :Setup
    lw t1, :Var.Stage(t0)
    lw t2, :Setup.Dirty(s0)
    if (t2 != zero)
    {
        lw t2, :Setup.Wait(s0)
        if (t1 == :Stage.Settings)
        {
            if (t2 != zero)
            {
                addiu t2, t2, -1
                sw t2, :Setup.Wait(s0)
                return
            }
        }

        sw zero, :Setup.Wait(s0)
        call StartJob(:Job.Setup)
        return
    }

    if (t1 != :Stage.Settings)
    {
        return
    }

    lw t2, :Setup.Tick(s0)
    if (t2 != zero)
    {
        addiu t2, t2, -1
        sw t2, :Setup.Tick(s0)
        return
    }

    addiu t2, zero, 30
    sw t2, :Setup.Tick(s0)
    call StartJob(:Job.Clock)
}


//------------------------------------------------------------------------------
// Writes what was changed, then reads everything. What the console did not take is shown as it
// was before.
//------------------------------------------------------------------------------
fnc SyncSetup(void) \s0,s1
{
    setreg s0, :Setup
    lw s1, :Setup.Dirty(s0)
    sw zero, :Setup.Dirty(s0)
    andi s1, s1, $0f                        // without Dirty.Read
    setreg t0, :Rpc.Drive
    lw t0, $0(t0)
    if (t0 == zero)
    {
        return
    }

    if (s1 != zero)
    {
        call CopySetup(:Setup.Sent, :Setup.Data)
        call StoreSetup(s1)
    }

    call ReadSetup()
    lw t0, :Setup.Dirty(s0)
    if (t0 != zero)                         // changed again meanwhile: the next job shows it
    {
        return
    }

    call CopySetup(:Setup.Data, :Setup.New)
    call CheckBlock()
    addiu t0, zero, 1
    sw t0, :Setup.State(s0)
    if (s1 == zero)
    {
        return
    }

    call SetupStored(s1)
    if (v0 == zero)
    {
        call PlaySound(:Sound.Error)
        return
    }

    andi t0, s1, :Dirty.Block
    if (t0 != zero)
    {
        call TellKernel()
    }
}


//------------------------------------------------------------------------------
fnc ReadClock(void)
{
    setreg t0, :Rpc.Drive
    lw t0, $0(t0)
    if (t0 == zero)
    {
        return
    }

    call DiscCommand(:Disc.ReadClock, 0, 0)
    setreg t0, :Setup
    lw t0, :Setup.Dirty(t0)
    if (t0 == zero)
    {
        setreg a0, :Setup.Data
        addiu a0, a0, :Data.Clock
        call KeepAnswer(a0)
    }
}


//==============================================================================
// Disc controller
//==============================================================================

//------------------------------------------------------------------------------
// The answer, up to 16 bytes, is in Rpc.Reply then. Most start with a status: 0 = done.
//------------------------------------------------------------------------------
fnc DiscCommand(EE a0, EE a1, EE a2) \s0,s1,s2          // command, parameters, bytes of them
{
    s0 = a0
    s1 = a1
    s2 = a2
    call ClearArgs()
    setreg t0, :Rpc.Args
    sb s0, $0(t0)
    sh s2, $2(t0)
    while (s2 != zero)
    {
        lbu t1, $0(s1)
        sb t1, $4(t0)
        addiu s1, s1, 1
        addiu t0, t0, 1
        addiu s2, s2, -1
    }

    call StartCall(:Rpc.Drive, :Drive.Command, 32, 16)
    call WaitIop()
}


//------------------------------------------------------------------------------
fnc KeepAnswer(EE a0)                                   // where to, 16 bytes
{
    setreg t0, :Rpc.Reply
    lq t1, $0(t0)
    sq t1, $0(a0)
}


//------------------------------------------------------------------------------
// Opens the settings blocks. The controller may be busy with the NVM.
//------------------------------------------------------------------------------
fnc OpenConfig(EE a0) \s0,s1                            // parameters
{
    s0 = a0
    addiu s1, zero, 60

    OpenConfig.next:
        call DiscCommand(:Disc.OpenConfig, s0, 3)
        setreg t0, :Rpc.Reply
        lbu t0, $0(t0)
        andi t0, t0, $81
        beq t0, zero, :OpenConfig.end
        addiu s1, s1, -1

        bne s1, zero, :OpenConfig.next
        nop

    OpenConfig.end:
}


//------------------------------------------------------------------------------
fnc ReadSetup(void) \s0
{
    setreg s0, :Setup.New
    call DiscCommand(:Disc.ReadIlink, 0, 0)
    addiu a0, s0, :Data.Ilink
    call KeepAnswer(a0)
    call DiscCommand(:Disc.More, :Param.ConsoleId, 1)
    addiu a0, s0, :Data.Console
    call KeepAnswer(a0)
    call DiscCommand(:Disc.More, :Param.Zero, 1)
    addiu a0, s0, :Data.Controller
    call KeepAnswer(a0)
    call DiscCommand(:Disc.ReadRegion, 0, 0)
    addiu a0, s0, :Data.Region
    call KeepAnswer(a0)

    call DiscCommand(:Disc.ReadModel, :Param.Zero, 1)
    addiu a0, s0, :Data.Model
    call KeepModel(a0)
    call DiscCommand(:Disc.ReadModel, :Param.Eight, 1)
    addiu a0, s0, $58                       // Data.Model + 8
    call KeepModel(a0)

    call OpenConfig(:Param.ReadConfig)
    call DiscCommand(:Disc.ReadConfig, 0, 0)
    addiu a0, s0, :Data.Ps1Block
    call KeepAnswer(a0)
    call DiscCommand(:Disc.ReadConfig, 0, 0)
    call KeepAnswer(s0)
    call DiscCommand(:Disc.CloseConfig, 0, 0)

    call DiscCommand(:Disc.ReadClock, 0, 0)
    addiu a0, s0, :Data.Clock
    call KeepAnswer(a0)
}


//------------------------------------------------------------------------------
// Half of the model's name: status, 8 characters
//------------------------------------------------------------------------------
fnc KeepModel(EE a0)                                    // where to
{
    setreg t0, :Rpc.Reply
    addiu t1, zero, 8

    KeepModel.next:
        lbu t2, $1(t0)
        sb t2, $0(a0)
        addiu t0, t0, 1
        addiu t1, t1, -1
        bne t1, zero, :KeepModel.next
        addiu a0, a0, 1
}


//------------------------------------------------------------------------------
// Writes parts of Setup.Sent
//------------------------------------------------------------------------------
fnc StoreSetup(EE a0) \s0,s1                            // the bits of Setup.Dirty
{
    s1 = a0
    setreg s0, :Setup.Sent
    andi t0, s1, :Dirty.Block
    if (t0 != zero)                         // the block for PlayStation discs goes back as it was
    {
        call OpenConfig(:Param.WriteConfig)
        addiu a1, s0, :Data.Ps1Block
        call DiscCommand(:Disc.WriteConfig, a1, 16)
        call DiscCommand(:Disc.WriteConfig, s0, 16)
        call DiscCommand(:Disc.CloseConfig, 0, 0)
    }

    andi t0, s1, :Dirty.Region
    if (t0 != zero)
    {
        addiu a1, s0, $21                   // Data.Region, after the status
        call DiscCommand(:Disc.WriteRegion, a1, 15)
    }

    andi t0, s1, :Dirty.Clock
    if (t0 != zero)
    {
        addiu a1, s0, $71                   // Data.Clock, after the status
        call DiscCommand(:Disc.WriteClock, a1, 7)
    }

    andi t0, s1, :Dirty.Ilink
    if (t0 != zero)
    {
        addiu a1, s0, $31                   // Data.Ilink, after the status
        call DiscCommand(:Disc.WriteIlink, a1, 8)
    }
}


//------------------------------------------------------------------------------
// Returns 1 if the console has now what was written. The clock goes on, so it is not compared.
//------------------------------------------------------------------------------
fnc SetupStored(EE a0) \s0                              // the bits of Setup.Dirty
{
    s0 = a0
    andi t0, s0, :Dirty.Block
    if (t0 != zero)
    {
        call SameBytes(0, 16)
        beq v0, zero, :SetupStored.end
        nop
    }

    andi t0, s0, :Dirty.Region
    if (t0 != zero)
    {
        call SameBytes($23, 5)              // letters and language; the bits come from the ROM in
        beq v0, zero, :SetupStored.end      // some controllers
        nop
    }

    andi t0, s0, :Dirty.Ilink
    if (t0 != zero)
    {
        call SameBytes($31, 8)
        beq v0, zero, :SetupStored.end
        nop
    }

    addiu v0, zero, 1

    SetupStored.end:
}


//------------------------------------------------------------------------------
fnc SameBytes(EE a0, EE a1)                             // offset, bytes; compares Sent and New
{
    setreg t0, :Setup.Sent
    addu t0, t0, a0
    setreg t1, :Setup.New
    addu t1, t1, a0

    SameBytes.next:
        lbu t2, $0(t0)
        lbu t3, $0(t1)
        bne t2, t3, :SameBytes.end
        v0 = 0

        addiu a1, a1, -1
        addiu t0, t0, 1
        bne a1, zero, :SameBytes.next
        addiu t1, t1, 1

    addiu v0, zero, 1

    SameBytes.end:
}


//------------------------------------------------------------------------------
fnc CopySetup(EE a0, EE a1)                             // to, from: 128 bytes
{
    addiu t0, zero, 8

    CopySetup.next:
        lq t1, $0(a1)
        sq t1, $0(a0)
        addiu a1, a1, $10
        addiu t0, t0, -1
        bne t0, zero, :CopySetup.next
        addiu a0, a0, $10
}

Param.Zero:                                 // bytes, the first one lowest
    hexcode $00

Param.Eight:
    hexcode $08

Param.ConsoleId:
    hexcode $45

Param.ReadConfig:                           // read, area 1, 2 blocks
    hexcode $00020100

Param.WriteConfig:
    hexcode $00020101


//==============================================================================
// Settings block. Its bytes:
//   0  bit 0 digital sound off, 1 screen format, 3 component video, 4 not Japanese
//   1  bit 0 language, 5 version
//   2  bit 0 upper bits of the time zone, 3 summer time, 4 12 hour clock, 5 date format,
//      7 set up
//   3  time zone in minutes
//   15 sum of the others
//==============================================================================

//------------------------------------------------------------------------------
fnc BlockSum(void)                                      // of Setup.Data
{
    setreg t0, :Setup.Data
    addiu t1, t0, 15
    v0 = 0

    BlockSum.next:
        lbu t2, $0(t0)
        addiu t0, t0, 1
        bne t0, t1, :BlockSum.next
        addu v0, v0, t2

    andi v0, v0, $ff
}


//------------------------------------------------------------------------------
// A block that was never set up or is damaged: starts from the settings below
//------------------------------------------------------------------------------
fnc CheckBlock(void) \s0
{
    setreg s0, :Setup.Data
    call BlockSum()
    lbu t0, $f(s0)
    lb t1, $2(s0)
    if (t0 == v0)
    {
        if (t1 < 0)
        {
            return
        }
    }

    setreg t0, :Block.Default
    lw t1, $0(t0)
    lw t2, $4(t0)
    lw t3, $8(t0)
    lw t4, $c(t0)
    sw t1, $0(s0)
    sw t2, $4(s0)
    sw t3, $8(s0)
    sw t4, $c(s0)
}

Block.Default:                              // English, GMT-6, month/day/year, 12 hour clock, 4:3
    hexcode $98b62130
    hexcode $00007500
    hexcode $00000000
    hexcode $14000000


//------------------------------------------------------------------------------
// The block was changed: it is written soon
//------------------------------------------------------------------------------
fnc BlockChanged(void) \s0
{
    setreg s0, :Setup.Data
    lbu t0, $2(s0)
    ori t0, t0, $80
    sb t0, $2(s0)
    lbu t0, $1(s0)
    andi t0, t0, $1f
    lbu t1, $0(s0)
    andi t1, t1, $ef
    if (t0 != zero)
    {
        ori t1, t1, $10
    }

    sb t1, $0(s0)
    call BlockSum()
    sb v0, $f(s0)
    call MarkDirty(:Dirty.Block)
}


//------------------------------------------------------------------------------
fnc MarkDirty(EE a0)                                    // one of the Dirty numbers
{
    setreg t0, :Setup
    lw t1, :Setup.Dirty(t0)
    or t1, t1, a0
    sw t1, :Setup.Dirty(t0)
    addiu t1, zero, 40
    sw t1, :Setup.Wait(t0)
}


//------------------------------------------------------------------------------
// Games ask the EE kernel, not the NVM. The first word knows eight languages; for the others it
// says English and version 2, which sends games to the second one.
//------------------------------------------------------------------------------
fnc TellKernel(void)
{
    setreg t9, :Setup.Data
    lbu t0, $0(t9)
    lbu t1, $1(t9)
    lbu t2, $2(t9)
    lbu t3, $3(t9)
    andi t4, t1, $1f                        // language
    andi t1, t1, $e0                        // version
    daddu t5, t4, zero
    if (t4 >= 8)
    {
        addiu t5, zero, 1
        addiu t1, zero, $40
    }

    setreg t9, :Setup.Kernel
    andi t0, t0, $1f
    sll t1, t1, 8
    or t0, t0, t1
    sll t5, t5, 16
    or t0, t0, t5
    sll t3, t3, 21
    or t0, t0, t3
    sll t3, t2, 29                          // the upper bits of the time zone
    or t0, t0, t3
    sw t0, $0(t9)

    andi t2, t2, $78
    sll t2, t2, 9
    lui t1, 2
    or t2, t2, t1
    sll t4, t4, 24
    or t2, t2, t4
    sw t2, $4(t9)

    daddu a0, t9, zero
    addiu v1, zero, :Sys.SetConfig
    syscall

    setreg a0, :Setup.Kernel
    addiu a0, a0, 4
    addiu a1, zero, 4
    a2 = 0
    addiu v1, zero, :Sys.SetConfig2
    syscall
}


//==============================================================================
// Region
//==============================================================================

define Region.Letter        $00             // row of the table
define Region.Bit           $04
define Region.Language      $08             // three letters
define Region.Name          $0c
define Region.Count         5

//------------------------------------------------------------------------------
// Returns the row of the console's region, or 0. Early consoles do not have the command.
//------------------------------------------------------------------------------
fnc PickedRegion(void)
{
    setreg t0, :Setup.Data
    lbu t1, $20(t0)                         // status
    lbu a0, $23(t0)
    if (t1 != zero)
    {
        return 0
    }

    call RegionOf(a0)
}


//------------------------------------------------------------------------------
fnc RegionOf(EE a0)                                     // letter; returns its row, or 0
{
    setreg v0, :Regions

    RegionOf.next:                          // the end comes first: a letter of 0 is no region
        lw t0, :Region.Letter(v0)
        beq t0, zero, :RegionOf.none
        nop

        bne t0, a0, :RegionOf.next
        addiu v0, v0, 16

    addiu v0, v0, -16
    return v0

    RegionOf.none:
        v0 = 0
}


//------------------------------------------------------------------------------
// After status and region bits come two letters, the language, and more that stays as it is
//------------------------------------------------------------------------------
fnc StepRegion(EE a0) \s0                               // -1 or 1
{
    s0 = a0
    call PickedRegion()
    if (v0 == zero)
    {
        return
    }

    setreg t0, :Regions
    subu t1, v0, t0
    sra t1, t1, 4
    addu t1, t1, s0
    if (t1 < 0)
    {
        addiu t1, zero, 4                   // Region.Count - 1
    }

    if (t1 >= :Region.Count)
    {
        t1 = 0
    }

    sll t1, t1, 4
    addu t0, t0, t1
    setreg t2, :Setup.Data
    lw t1, :Region.Bit(t0)
    sb t1, $21(t2)
    sb zero, $22(t2)
    lw t1, :Region.Letter(t0)
    sb t1, $23(t2)
    sb t1, $24(t2)
    lbu t1, $8(t0)
    sb t1, $25(t2)
    lbu t1, $9(t0)
    sb t1, $26(t2)
    lbu t1, $a(t0)
    sb t1, $27(t2)
    call MarkDirty(:Dirty.Region)
}

Regions:
    hexcode $4a                             // J
    hexcode $01
    hexcode $006e706a                       // jpn
    hexcode :Text.Japan
    hexcode $41                             // A
    hexcode $02
    hexcode $00676e65                       // eng
    hexcode :Text.Usa
    hexcode $45                             // E
    hexcode $04
    hexcode $00676e65
    hexcode :Text.Europe
    hexcode $48                             // H
    hexcode $10
    hexcode $00676e65
    hexcode :Text.Asia
    hexcode $43                             // C
    hexcode $40
    hexcode $00686373                       // sch
    hexcode :Text.China
    hexcode 0


//==============================================================================
// Time
//==============================================================================

//------------------------------------------------------------------------------
fnc ZoneMinutes(void)                                   // returns the time zone, -720 to 780
{
    setreg t0, :Setup.Data
    lbu t1, $2(t0)
    lbu t2, $3(t0)
    sll v0, t1, 29
    sll t2, t2, 21
    or v0, v0, t2
    sra v0, v0, 21
}


//------------------------------------------------------------------------------
// Returns what the local time is ahead of the clock, in minutes
//------------------------------------------------------------------------------
fnc ClockShift(void)
{
    call ZoneMinutes()
    addiu v0, v0, -540                      // Clock.Zone
    setreg t0, :Setup.Data
    lbu t0, $2(t0)
    andi t0, t0, $08
    if (t0 != zero)
    {
        addiu v0, v0, 60
    }
}


//------------------------------------------------------------------------------
// Goes to the next time zone of the table; the present one may lie between two of them
//------------------------------------------------------------------------------
fnc StepZone(EE a0) \s0                                 // -1 or 1
{
    s0 = a0
    call ZoneMinutes()
    setreg t0, :Zones
    lw t3, $0(t0)                           // the first one above comes after the last
    setreg t4, :Zones.Last
    lw t4, $0(t4)
    t5 = 0                                  // found
    if (s0 < 0)
    {
        t3 = t4
    }

    StepZone.next:
        lw t1, $0(t0)
        lw t2, $4(t0)
        beq t2, zero, :StepZone.end
        nop

        if (s0 < 0)
        {
            if (t1 < v0)                    // the last one below
            {
                t3 = t1
            }
        }
        else
        {
            if (t1 > v0)                    // the first one above
            {
                if (t5 == zero)
                {
                    t3 = t1
                    addiu t5, zero, 1
                }
            }
        }

        beq zero, zero, :StepZone.next
        addiu t0, t0, 8

    StepZone.end:
    setreg t0, :Setup.Data
    sb t3, $3(t0)
    srl t3, t3, 8
    andi t3, t3, 7
    lbu t1, $2(t0)
    andi t1, t1, $f8
    or t1, t1, t3
    sb t1, $2(t0)
    call BlockChanged()
}


//------------------------------------------------------------------------------
// Minutes, a place there; in order
//------------------------------------------------------------------------------
Zones:
    hexcode $fffffd6c                       // -660
    hexcode :Zone.Midway
    hexcode $fffffda8                       // -600
    hexcode :Zone.Honolulu
    hexcode $fffffde4                       // -540
    hexcode :Zone.Anchorage
    hexcode $fffffe20                       // -480
    hexcode :Zone.LosAngeles
    hexcode $fffffe5c                       // -420
    hexcode :Zone.Denver
    hexcode $fffffe98                       // -360
    hexcode :Zone.Chicago
    hexcode $fffffed4                       // -300
    hexcode :Zone.NewYork
    hexcode $ffffff10                       // -240
    hexcode :Zone.Halifax
    hexcode $ffffff2e                       // -210
    hexcode :Zone.StJohns
    hexcode $ffffff4c                       // -180
    hexcode :Zone.BuenosAires
    hexcode $ffffff88                       // -120
    hexcode :Zone.Atlantic
    hexcode $ffffffc4                       // -60
    hexcode :Zone.Azores
    hexcode 0
    hexcode :Zone.London
    hexcode 60
    hexcode :Zone.Paris
    hexcode 120
    hexcode :Zone.Athens
    hexcode 180
    hexcode :Zone.Moscow
    hexcode 210
    hexcode :Zone.Tehran
    hexcode 240
    hexcode :Zone.Dubai
    hexcode 270
    hexcode :Zone.Kabul
    hexcode 300
    hexcode :Zone.Karachi
    hexcode 330
    hexcode :Zone.NewDelhi
    hexcode 345
    hexcode :Zone.Kathmandu
    hexcode 360
    hexcode :Zone.Dhaka
    hexcode 390
    hexcode :Zone.Yangon
    hexcode 420
    hexcode :Zone.Bangkok
    hexcode 480
    hexcode :Zone.HongKong
    hexcode 540
    hexcode :Zone.Tokyo
    hexcode 570
    hexcode :Zone.Adelaide
    hexcode 600
    hexcode :Zone.Sydney
    hexcode 660
    hexcode :Zone.Noumea
    hexcode 720
    hexcode :Zone.Auckland
Zones.Last:
    hexcode 780
    hexcode :Zone.Tonga
    hexcode 0
    hexcode 0


//------------------------------------------------------------------------------
fnc FromBcd(EE a0)
{
    srl t0, a0, 4
    andi v0, a0, $0f
    sll t1, t0, 3
    addu v0, v0, t1
    sll t1, t0, 1
    addu v0, v0, t1
}


//------------------------------------------------------------------------------
fnc ToBcd(EE a0)                                        // 0 to 99
{
    addiu t0, zero, 10
    divu a0, t0
    mflo t1
    mfhi v0
    sll t1, t1, 4
    or v0, v0, t1
}


//------------------------------------------------------------------------------
fnc MonthDays(EE a0, EE a1)                             // year from 2000 on, month 1 to 12
{
    setreg t0, :Month.Days
    addu t0, t0, a1
    lbu v0, $0(t0)
    andi t0, a0, 3
    if (a1 == 2)
    {
        if (t0 == zero)
        {
            addiu v0, v0, 1
        }
    }
}

Month.Days:                                 // one byte each, the first is not used
    hexcode $1f1c1f00
    hexcode $1f1e1f1e
    hexcode $1f1e1f1e
    hexcode $0000001f


//------------------------------------------------------------------------------
// Returns the minutes since the start of 2000
//------------------------------------------------------------------------------
fnc ToMinutes(EE a0) \s0,s1,s2                          // year, month, day, hour, minute: words
{
    s0 = a0
    lw t0, $0(s0)                           // days of whole years
    addiu t1, zero, 365
    mult t0, t1
    mflo s1
    addiu t0, t0, 3
    srl t0, t0, 2
    addu s1, s1, t0
    addiu s2, zero, 1

    ToMinutes.month:
        lw t0, $4(s0)
        beq s2, t0, :ToMinutes.day
        nop

        lw a0, $0(s0)
        call MonthDays(a0, s2)
        addu s1, s1, v0
        beq zero, zero, :ToMinutes.month
        addiu s2, s2, 1

    ToMinutes.day:
    lw t0, $8(s0)
    addu s1, s1, t0
    addiu s1, s1, -1
    addiu t1, zero, 24
    mult s1, t1
    mflo s1
    lw t0, $c(s0)
    addu s1, s1, t0
    addiu t1, zero, 60
    mult s1, t1
    mflo s1
    lw t0, $10(s0)
    addu v0, s1, t0
}


//------------------------------------------------------------------------------
fnc FromMinutes(EE a0, EE a1) \s0,s1,s2,s3              // minutes, where to: as in ToMinutes
{
    s0 = a1
    s1 = a0
    if (s1 < 0)
    {
        s1 = 0
    }

    addiu t0, zero, 60
    divu s1, t0
    mflo s1
    mfhi t1
    sw t1, $10(s0)
    addiu t0, zero, 24
    divu s1, t0
    mflo s1                                 // days
    mfhi t1
    sw t1, $c(s0)

    s2 = 0
    FromMinutes.year:
        andi t0, s2, 3
        addiu t1, zero, 365
        if (t0 == zero)
        {
            addiu t1, zero, 366
        }

        if (s1 >= t1)
        {
            subu s1, s1, t1
            addiu s2, s2, 1
            goto :FromMinutes.year
        }

    sw s2, $0(s0)
    addiu s3, zero, 1
    FromMinutes.month:
        call MonthDays(s2, s3)
        if (s1 >= v0)
        {
            subu s1, s1, v0
            addiu s3, s3, 1
            goto :FromMinutes.month
        }

    sw s3, $4(s0)
    addiu s1, s1, 1
    sw s1, $8(s0)
}


//------------------------------------------------------------------------------
// Puts the local time into Setup.Now: year, month, day, hour, minute, second
//------------------------------------------------------------------------------
fnc LocalTime(void) \s0,s1
{
    setreg s0, :Setup.Data                  // Data.Clock: status, second, minute, hour, 0, day,
    setreg s1, :Setup.Now                   // month, year
    lbu a0, $77(s0)
    call FromBcd(a0)
    sw v0, $0(s1)
    lbu a0, $76(s0)
    andi a0, a0, $1f
    call FromBcd(a0)
    addiu t0, v0, -1
    sltiu t0, t0, 12
    if (t0 == zero)                         // the clock was never set
    {
        addiu v0, zero, 1
    }

    sw v0, $4(s1)
    lbu a0, $75(s0)
    call FromBcd(a0)
    if (v0 == zero)
    {
        addiu v0, zero, 1
    }

    sw v0, $8(s1)
    lbu a0, $73(s0)
    call FromBcd(a0)
    sw v0, $c(s1)
    lbu a0, $72(s0)
    call FromBcd(a0)
    sw v0, $10(s1)
    lbu a0, $71(s0)
    call FromBcd(a0)
    sw v0, $14(s1)

    call ToMinutes(s1)
    s0 = v0
    call ClockShift()
    addu a0, s0, v0
    call FromMinutes(a0, s1)
}


//------------------------------------------------------------------------------
// Sets the clock to a local time
//------------------------------------------------------------------------------
fnc SetLocalTime(EE a0) \s0,s1                          // as Setup.Now
{
    s0 = a0
    call ToMinutes(s0)
    s1 = v0
    call ClockShift()
    subu a0, s1, v0
    call FromMinutes(a0, s0)
    setreg s1, :Setup.Data
    sb zero, $70(s1)
    sb zero, $74(s1)
    lw a0, $14(s0)
    call ToBcd(a0)
    sb v0, $71(s1)
    lw a0, $10(s0)
    call ToBcd(a0)
    sb v0, $72(s1)
    lw a0, $c(s0)
    call ToBcd(a0)
    sb v0, $73(s1)
    lw a0, $8(s0)
    call ToBcd(a0)
    sb v0, $75(s1)
    lw a0, $4(s0)
    call ToBcd(a0)
    sb v0, $76(s1)
    lw a0, $0(s0)
    call ToBcd(a0)
    sb v0, $77(s1)
    call MarkDirty(:Dirty.Clock)
}

string Text.Japan "Japan"
string Text.Usa "USA"
string Text.Europe "Europe"
string Text.Asia "Asia"
string Text.China "China"
string Zone.Midway "Midway"
string Zone.Honolulu "Honolulu"
string Zone.Anchorage "Anchorage"
string Zone.LosAngeles "Los Angeles"
string Zone.Denver "Denver"
string Zone.Chicago "Chicago"
string Zone.NewYork "New York"
string Zone.Halifax "Halifax"
string Zone.StJohns "St. John's"
string Zone.BuenosAires "Buenos Aires"
string Zone.Atlantic "Mid-Atlantic"
string Zone.Azores "Azores"
string Zone.London "London"
string Zone.Paris "Paris"
string Zone.Athens "Athens"
string Zone.Moscow "Moscow"
string Zone.Tehran "Tehran"
string Zone.Dubai "Dubai"
string Zone.Kabul "Kabul"
string Zone.Karachi "Karachi"
string Zone.NewDelhi "New Delhi"
string Zone.Kathmandu "Kathmandu"
string Zone.Dhaka "Dhaka"
string Zone.Yangon "Yangon"
string Zone.Bangkok "Bangkok"
string Zone.HongKong "Hong Kong"
string Zone.Tokyo "Tokyo"
string Zone.Adelaide "Adelaide"
string Zone.Sydney "Sydney"
string Zone.Noumea "Noumea"
string Zone.Auckland "Auckland"
string Zone.Tonga "Tonga"
