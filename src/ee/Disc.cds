/*******************************************************************************
 Browser - what is in the disc drive: presence, type and game ID

 CDVDFSV, an IOP module of the ROM, answers for the drive. UpdateDisc goes one step on each
 time an answer has come, so the menu keeps moving while the disc is slow. The game ID is
 the name of the program that SYSTEM.CNF on the disc names. That program is also what Start
 Game loads.
 ******************************************************************************/

define Drive.GetType        3               // functions of Service.Drive and Service.Reader
define Reader.Read          1

define Volume.Sector        16              // where the description of an ISO 9660 disc is
define Volume.RootBlock     $9e             // first sector and size of the root directory
define Volume.RootSize      $a6

define Entry.Length         $00             // entry of a directory
define Entry.Block          $02
define Entry.Size           $0a
define Entry.Name           $21

define Disc.AskEvery        15              // frames


//==============================================================================
// Steps
//==============================================================================

//------------------------------------------------------------------------------
// Runs once a frame. Connects to the drive, then only works while the menu or Files & Storage is open. With a
// boot ROM the IOP is not the browser's to use.
//------------------------------------------------------------------------------
fnc UpdateDisc(void) \s0
{
    setreg s0, :Vars
    lw t1, :Var.Mailbox(s0)
    if (t1 != zero)
    {
        return
    }

    call DriveReady()
    if (v0 != zero)
    {
        lw t1, :Var.Stage(s0)
        if (t1 != :Stage.Menu)
        {
            if (t1 != :Stage.Media)
            {
                setreg t0, :Disc
                addiu t1, zero, 1
                sw t1, :Disc.Restart(t0)
                return
            }
        }
    }

    setreg t0, :Rpc
    lw t1, :Rpc.Busy(t0)
    setreg t0, :Work
    lw t2, :Work.Lock(t0)
    or t1, t1, t2                           // or a job in the background uses the IOP
    if (t1 != zero)
    {
        return
    }

    setreg t0, :Card                        // UpdateCards ends its round first
    lw t1, :Card.Step(t0)
    addiu t1, t1, -2
    sltiu t1, t1, 5
    if (t1 != zero)
    {
        return
    }

    setreg s0, :Disc
    call DriveReady()
    lw t0, :Disc.Step(s0)
    lw t1, :Disc.Restart(s0)
    and t1, t1, v0
    if (t1 != zero)
    {
        sw zero, :Disc.Restart(s0)
        setreg t1, :Disc.Path               // it may be another disc of the same type
        sb zero, $0(t1)
        sw zero, :Disc.IdState(s0)          // Id.Reading
        sw zero, :Disc.Tries(s0)
        addiu t0, zero, 1                   // ask for the type
        sw zero, :Disc.Pause(s0)
    }

    sll t0, t0, 2
    setreg t1, :UpdateDisc.steps
    addu t0, t1, t0
    lw t0, $0(t0)
    jr t0
    nop


    //---------------------------------------------------------------- 0: connect
    UpdateDisc.connect:
        call ConnectDrive()
        sw zero, :Disc.Pause(s0)
        addiu t0, zero, :Type.Checking      // until the drive answers
        sw t0, :Disc.Type(s0)
        call NextStep(1)
        return


    //---------------------------------------------------------------- 1, 2: type
    UpdateDisc.ask:
        lw t0, :Disc.Pause(s0)
        if (t0 != zero)
        {
            addiu t0, t0, -1
            sw t0, :Disc.Pause(s0)
            return
        }

        addiu t0, zero, :Disc.AskEvery
        sw t0, :Disc.Pause(s0)
        call StartCall(:Rpc.Drive, :Drive.GetType, 0, 4)
        call NextStep(2)
        return

    UpdateDisc.type:
        setreg t0, :Rpc.Reply
        lbu t0, $0(t0)
        lw t1, :Disc.Type(s0)
        sw t0, :Disc.Type(s0)
        if (t0 != t1)                       // another disc
        {
            setreg t1, :Disc.Path
            sb zero, $0(t1)
            sw zero, :Disc.IdState(s0)      // Id.Reading
            sw zero, :Disc.Tries(s0)
        }

        addiu t0, t0, -16                   // Type.Ps1Cd
        sltiu t0, t0, 5
        lw t1, :Disc.IdState(s0)
        if (t0 != zero)
        {
            if (t1 == :Id.Reading)
            {
                call ReadSector(:Volume.Sector)
                call NextStep(3)
                return
            }
        }

        call NextStep(1)
        return


    //---------------------------------------------------------------- 3 to 5: game ID
    UpdateDisc.volume:
        call CheckVolume()
        if (v0 == zero)
        {
            goto :UpdateDisc.failed
        }

        setreg a0, :Disc.Sector
        addiu a0, a0, :Volume.RootSize
        call LoadWord(a0)
        addiu t0, v0, 2047
        srl t0, t0, 11
        sw t0, :Disc.Left(s0)
        setreg a0, :Disc.Sector
        addiu a0, a0, :Volume.RootBlock
        call LoadWord(a0)
        sw v0, :Disc.Block(s0)
        call ReadSector(v0)
        call NextStep(4)
        return

    UpdateDisc.directory:
        call SectorCame()
        if (v0 == zero)
        {
            goto :UpdateDisc.failed
        }

        call FindSettings()
        if (v0 != zero)
        {
            call ReadSector(v0)
            call NextStep(5)
            return
        }

        lw t0, :Disc.Left(s0)
        addiu t0, t0, -1
        sw t0, :Disc.Left(s0)
        if (t0 <= 0)
        {
            addiu t0, zero, :Id.Missing
            goto :UpdateDisc.setId
        }

        lw a0, :Disc.Block(s0)
        addiu a0, a0, 1
        sw a0, :Disc.Block(s0)
        call ReadSector(a0)
        return

    UpdateDisc.settings:
        call SectorCame()
        if (v0 == zero)
        {
            goto :UpdateDisc.failed
        }

        call FindProgram()
        call FindId()
        addiu t0, zero, :Id.Missing
        if (v0 != zero)
        {
            addiu t0, zero, :Id.Found
        }

    UpdateDisc.setId:
        sw t0, :Disc.IdState(s0)
        call NextStep(1)
        return


    //---------------------------------------------------------------- errors
    UpdateDisc.failed:                      // ask for the type first: the disc may be gone
        lw t0, :Disc.Tries(s0)
        addiu t0, t0, 1
        sw t0, :Disc.Tries(s0)
        if (t0 == 3)
        {
            addiu t0, zero, :Id.Failed
            sw t0, :Disc.IdState(s0)
        }

        call NextStep(1)
}

UpdateDisc.steps:
    hexcode :UpdateDisc.connect
    hexcode :UpdateDisc.ask
    hexcode :UpdateDisc.type
    hexcode :UpdateDisc.volume
    hexcode :UpdateDisc.directory
    hexcode :UpdateDisc.settings


//------------------------------------------------------------------------------
// Waits until both services of the drive are ready
//------------------------------------------------------------------------------
fnc ConnectDrive(void)
{
    call OpenRpc()
    call WaitService(:Service.Drive, :Rpc.Drive)
    call WaitService(:Service.Reader, :Rpc.Reader)
}


//------------------------------------------------------------------------------
// Returns 1 if the browser is connected to the drive. Without it Disc and CD Drive are grey.
//------------------------------------------------------------------------------
fnc DriveReady(void)
{
    setreg t0, :Disc
    lw t0, :Disc.Step(t0)
    addiu t0, t0, -1                        // 1 to 5
    sltiu v0, t0, 5
}


//------------------------------------------------------------------------------
// Returns 1 if there is a disc with files in the drive
//------------------------------------------------------------------------------
fnc DiscIn(void)
{
    call DriveReady()
    setreg t0, :Disc
    lw t0, :Disc.Type(t0)
    addiu t1, t0, -5                        // Type.CheckingLast + 1: not empty, not checking
    sltiu t1, t1, 248                       // below Type.AudioCd
    xori t0, t0, :Type.VideoDvd
    sltiu t0, t0, 1
    or t0, t0, t1
    and v0, v0, t0
}


//------------------------------------------------------------------------------
fnc NextStep(EE a0)                                     // number in UpdateDisc.steps
{
    setreg t0, :Disc
    sw a0, :Disc.Step(t0)
}


//==============================================================================
// Reading
//==============================================================================

//------------------------------------------------------------------------------
// Starts to read one sector to Disc.Sector
//------------------------------------------------------------------------------
fnc ReadSector(EE a0)                                   // number of the sector
{
    setreg t0, :Rpc.Args
    sw a0, $00(t0)
    addiu t1, zero, 1                       // count
    sw t1, $04(t0)
    setreg t1, :Disc.Sector.Bus
    sw t1, $08(t0)
    addiu t1, zero, $0110                   // 16 tries, normal speed, 2048 bytes a sector
    sw t1, $0c(t0)
    setreg t1, :Disc.Info.Bus
    sw t1, $10(t0)
    setreg t1, :Disc.Position
    sw t1, $14(t0)
    call StartCall(:Rpc.Reader, :Reader.Read, 24, 4)
}


//------------------------------------------------------------------------------
// Returns 1 if the whole sector was read
//------------------------------------------------------------------------------
fnc SectorCame(void)
{
    setreg t0, :Rpc.Reply
    lw t0, $0(t0)
    addiu v0, zero, 1
    if (t0 != 2048)
    {
        v0 = 0
    }
}


//------------------------------------------------------------------------------
// Returns 1 if Disc.Sector describes an ISO 9660 disc
//------------------------------------------------------------------------------
fnc CheckVolume(void)
{
    call SectorCame()
    if (v0 != zero)
    {
        setreg t0, :Disc.Sector
        lw t0, $0(t0)
        setreg t1, $30444301                // 1, "CD0"
        if (t0 != t1)
        {
            v0 = 0
        }
    }
}


//------------------------------------------------------------------------------
// Returns a word that is on a multiple of 2
//------------------------------------------------------------------------------
fnc LoadWord(EE a0)
{
    lhu v0, $0(a0)
    lhu t0, $2(a0)
    sll t0, t0, 16
    or v0, v0, t0
}


//==============================================================================
// Searching
//==============================================================================

//------------------------------------------------------------------------------
// Looks for SYSTEM.CNF in the part of the directory in Disc.Sector. Returns its first
// sector or 0, and puts its size in Disc.Length.
//------------------------------------------------------------------------------
fnc FindSettings(void) \s0
{
    setreg s0, :Disc.Sector

    FindSettings.entry:
        setreg t0, :Disc.Sector
        subu t0, s0, t0
        sltiu t0, t0, 2048
        beq t0, zero, :FindSettings.none
        lbu t1, :Entry.Length(s0)

        beq t1, zero, :FindSettings.none    // the rest of the sector is empty
        addiu t2, s0, :Entry.Name

        setreg t3, :Text.Settings.File
        FindSettings.compare:
            lbu t4, $0(t3)
            beq t4, zero, :FindSettings.found
            lbu t5, $0(t2)

            addiu t3, t3, 1
            beq t4, t5, :FindSettings.compare
            addiu t2, t2, 1

        beq zero, zero, :FindSettings.entry
        addu s0, s0, t1

    FindSettings.found:
        addiu a0, s0, :Entry.Size
        call LoadWord(a0)
        setreg t1, :Disc
        sw v0, :Disc.Length(t1)
        addiu a0, s0, :Entry.Block
        call LoadWord(a0)
        return v0

    FindSettings.none:
        return 0
}

string Text.Settings.File "SYSTEM.CNF;"


//------------------------------------------------------------------------------
// Returns what follows "BOOT2 =" or "BOOT =" in the text in Disc.Sector, or 0
//------------------------------------------------------------------------------
fnc FindBoot(void)
{
    setreg t0, :Disc.Sector
    setreg t9, :Disc
    lw t1, :Disc.Length(t9)
    sltiu t2, t1, 2047
    if (t2 == zero)
    {
        addiu t1, zero, 2047
    }

    addu t1, t0, t1
    sb zero, $0(t1)                         // end of the text

    FindBoot.boot:                            // "BOOT", byte by byte
        lbu t2, $0(t0)
        beq t2, zero, :FindBoot.none
        lbu t3, $1(t0)

        lbu t4, $2(t0)
        lbu t5, $3(t0)
        sll t3, t3, 8
        sll t4, t4, 16
        sll t5, t5, 24
        or t2, t2, t3
        or t2, t2, t4
        or t2, t2, t5
        setreg t3, $544f4f42
        bne t2, t3, :FindBoot.boot
        addiu t0, t0, 1

    FindBoot.equals:
        lbu t2, $0(t0)
        beq t2, zero, :FindBoot.none
        addiu t3, zero, 61                  // =

        bne t2, t3, :FindBoot.equals
        addiu t0, t0, 1
    return t0

    FindBoot.none:
        return 0
}


//------------------------------------------------------------------------------
// Copies the path of the program to Disc.Path, as it stands there
//------------------------------------------------------------------------------
fnc FindProgram(void)
{
    call FindBoot()
    setreg t1, :Disc.Path
    addiu t2, zero, 63                      // Disc.Path.Size - 1
    beq v0, zero, :FindProgram.end
    nop

    FindProgram.space:
        lbu t0, $0(v0)
        addiu t3, zero, 32
        beq t0, t3, :FindProgram.space
        addiu v0, v0, 1

    FindProgram.next:
        sltiu t3, t0, 33                    // the end of the line
        bne t3, zero, :FindProgram.end
        nop

        beq t2, zero, :FindProgram.end
        addiu t2, t2, -1

        sb t0, $0(t1)
        addiu t1, t1, 1
        lbu t0, $0(v0)
        beq zero, zero, :FindProgram.next
        addiu v0, v0, 1

    FindProgram.end:
        sb zero, $0(t1)
}


//------------------------------------------------------------------------------
// Takes the game ID from the text of SYSTEM.CNF in Disc.Sector, from a line such as
//   BOOT2 = cdrom0:\SLUS_200.02;1
// SLUS_200.02 becomes SLUS-20002, in capitals. Returns 0 if the name does not have this form.
//------------------------------------------------------------------------------
fnc FindId(void)
{
    call FindBoot()
    beq v0, zero, :FindId.none
    daddu t0, v0, zero

    setreg t9, :Disc
    daddu t1, t0, zero                      // t1 = start of the name, t0 = its end
    FindId.name:
        lbu t2, $0(t0)
        sltiu t3, t2, 33                    // a space or the end of the line
        bne t3, zero, :FindId.space
        addiu t3, zero, 59                  // ;

        beq t2, t3, :FindId.copy
        addiu t3, zero, 92                  // \

        beq t2, t3, :FindId.folder
        addiu t3, zero, 47                  // /

        beq t2, t3, :FindId.folder
        addiu t3, zero, 58                  // :

        beq t2, t3, :FindId.folder
        nop

        beq zero, zero, :FindId.name
        addiu t0, t0, 1

    FindId.folder:                          // the name starts after it
        addiu t0, t0, 1
        beq zero, zero, :FindId.name
        daddu t1, t0, zero

    FindId.space:                           // skip those in front of the name
        addiu t3, zero, 32
        bne t2, t3, :FindId.copy
        nop

        beq t0, t1, :FindId.folder
        nop

    FindId.copy:
        subu t2, t0, t1                     // four letters, _, three digits, a dot, two digits
        lbu t3, $4(t1)
        lbu t4, $8(t1)
        if (t2 != 11)
        {
            goto :FindId.none
        }

        if (t3 != 95)                       // _
        {
            goto :FindId.none
        }

        if (t4 != 46)                       // .
        {
            goto :FindId.none
        }

        addiu t4, t9, :Disc.Id

    FindId.next:
        lbu t2, $0(t1)
        addiu t1, t1, 1
        if (t2 == 46)
        {
            goto :FindId.skip
        }

        if (t2 == 95)
        {
            addiu t2, zero, 45              // -
        }

        if (t2 >= 97)                       // a to z
        {
            addiu t2, t2, -32
        }

        sb t2, $0(t4)
        addiu t4, t4, 1

    FindId.skip:
        bne t1, t0, :FindId.next
        nop

    sb zero, $0(t4)
    return 1

    FindId.none:
        return 0
}


//==============================================================================
// Start Game
//==============================================================================

define Start.Frames         40              // from the last item in the orb to the dark screen

//------------------------------------------------------------------------------
// Returns 1 if there is a PlayStation 2 game to start, or a boot ROM that starts it
//------------------------------------------------------------------------------
fnc GameReady(void)
{
    setreg t0, :Vars
    lw t0, :Var.Mailbox(t0)
    if (t0 != zero)
    {
        return 1
    }

    setreg t0, :Disc
    lw t1, :Disc.Type(t0)
    addiu t1, t1, -18                       // Type.Ps2Cd to Type.Ps2Dvd
    sltiu v0, t1, 3
    if (v0 != zero)
    {
        lw t1, :Disc.IdState(t0)
        sltu v0, zero, t1                   // not Id.Reading
        setreg t1, :Disc.Path
        lbu t1, $0(t1)
        sltu t1, zero, t1
        and v0, v0, t1
    }
}


//------------------------------------------------------------------------------
// The kernel starts the browser with "PowerOn" behind its path when the console was
// switched on, and without it when a game has ended.
//------------------------------------------------------------------------------
fnc LookAtArgs(void)
{
    setreg t0, :Args
    lw t1, $0(t0)
    if (t1 == 2)
    {
        lw a0, $8(t0)
        call SameText(a0, :Text.PowerOn)
        setreg t0, :Vars
        sw v0, :Var.PowerOn(t0)
    }
}

string Text.PowerOn "PowerOn"


//------------------------------------------------------------------------------
// Runs once a frame. After power on the game in the drive starts as soon as the disc is
// recognized. Another disc, no disc or a pressed button leaves the menu to the user.
//------------------------------------------------------------------------------
fnc UpdatePowerOn(void)
{
    setreg t9, :Vars
    lw t0, :Var.PowerOn(t9)
    if (t0 == zero)
    {
        return
    }

    lw t0, :Var.Held(t9)
    if (t0 != zero)
    {
        sw zero, :Var.PowerOn(t9)
        return
    }

    lw t0, :Var.Intro(t9)
    if (t0 != zero)
    {
        return
    }

    call DriveReady()
    if (v0 == zero)
    {
        return
    }

    setreg t0, :Disc
    lw t1, :Disc.Type(t0)
    addiu t2, t1, -1                        // Type.Checking to Type.CheckingLast
    sltiu t2, t2, 4
    if (t2 != zero)
    {
        return
    }

    addiu t2, t1, -18                       // Type.Ps2Cd to Type.Ps2Dvd
    sltiu t2, t2, 3
    lw t1, :Disc.IdState(t0)
    if (t2 != zero)
    {
        if (t1 == :Id.Reading)
        {
            return
        }
    }

    setreg t9, :Vars
    sw zero, :Var.PowerOn(t9)
    call GameReady()
    if (v0 != zero)
    {
        call OpenStage(:Stage.Start)
    }
}


//------------------------------------------------------------------------------
// Runs once a frame. When the orb has the menu, the screen gets dark and the game starts. It
// does not come back here unless it cannot be loaded; the kernel decides what happens then.
//------------------------------------------------------------------------------
fnc UpdateStart(void)
{
    setreg t9, :Vars
    lw t0, :Var.Stage(t9)
    if (t0 != :Stage.Start)
    {
        return
    }

    lw t0, :Var.View(t9)
    if (t0 != :View.Wheel)
    {
        return
    }

    lw t0, :Var.Dark(t9)
    if (t0 < :Start.Frames)
    {
        addiu t0, t0, 1
        sw t0, :Var.Dark(t9)
        return
    }

    setreg t0, :Rpc                         // nobody may wait for the IOP
    lw t0, :Rpc.Busy(t0)
    setreg t1, :Work
    lw t1, :Work.Lock(t1)
    or t0, t0, t1
    setreg t1, :Sound
    lw t1, :Sound.Busy(t1)
    or t0, t0, t1
    if (t0 != zero)
    {
        return
    }

    setreg t0, :Card
    lw t0, :Card.Step(t0)
    addiu t0, t0, -2
    sltiu t0, t0, 5
    if (t0 != zero)
    {
        return
    }

    call ReleaseVideo()
    setreg a0, :Disc.Path
    a1 = 0
    a2 = 0
    addiu v1, zero, :Sys.LoadProgram        // LoadExecPS2(path, argc, argv)
    syscall
}


//==============================================================================
// Panel
//==============================================================================

//------------------------------------------------------------------------------
// The lines of the info about the disc, with the color and text size that are set
//------------------------------------------------------------------------------
fnc DrawDisc(void) \s0,s1
{
    setreg s0, :Disc
    lw s1, :Disc.Type(s0)
    call DrawText(:Text.Disc, :Panel.Left, 209)
    call DrawText(:Text.Return, :Panel.Left, 301)

    if (s1 == :Type.None)
    {
        call DrawText(:Text.NoDisc, :Panel.Value, 209)
        return
    }

    sltiu t0, s1, 5                         // up to Type.CheckingLast
    if (t0 != zero)
    {
        call DrawText(:Text.Checking, :Panel.Value, 209)
        return
    }

    call DrawText(:Text.Inserted, :Panel.Value, 209)
    call DrawText(:Text.Type, :Panel.Left, 232)
    setreg t0, :Disc.Types                  // rows: type, name; the last one fits every type

    DrawDisc.find:
        lw t1, $0(t0)
        lw a0, $4(t0)
        beq t1, s1, :DrawDisc.found
        nop

        bne t1, zero, :DrawDisc.find
        addiu t0, t0, 8

    DrawDisc.found:
        call DrawText(a0, :Panel.Value, 232)

    addiu t0, s1, -16                       // Type.Ps1Cd to Type.Ps2Dvd
    sltiu t0, t0, 5
    if (t0 != zero)
    {
        call DrawText(:Text.GameId, :Panel.Left, 255)
        lw t0, :Disc.IdState(s0)
        addiu a0, s0, :Disc.Id
        if (t0 == :Id.Reading)
        {
            setreg a0, :Text.Reading
        }

        if (t0 == :Id.Missing)
        {
            setreg a0, :Text.NotFound
        }

        if (t0 == :Id.Failed)
        {
            setreg a0, :Text.Unreadable
        }

        call DrawText(a0, :Panel.Value, 255)
    }
}

define Panel.Value          290             // left end of the second column

Disc.Types:
    hexcode $10
    hexcode :Text.Ps1Cd
    hexcode $11
    hexcode :Text.Ps1CdAudio
    hexcode $12
    hexcode :Text.Ps2Cd
    hexcode $13
    hexcode :Text.Ps2CdAudio
    hexcode $14
    hexcode :Text.Ps2Dvd
    hexcode $fd
    hexcode :Text.AudioCd
    hexcode $fe
    hexcode :Text.VideoDvd
    hexcode 0
    hexcode :Text.Unknown

string Text.Disc "Disc"
string Text.NoDisc "Not inserted"
string Text.Checking "Checking..."
string Text.Inserted "Inserted"
string Text.Type "Type"
string Text.Ps1Cd "PlayStation CD"
string Text.Ps1CdAudio "PlayStation CD with audio"
string Text.Ps2Cd "PlayStation 2 CD"
string Text.Ps2CdAudio "PlayStation 2 CD with audio"
string Text.Ps2Dvd "PlayStation 2 DVD"
string Text.AudioCd "Audio CD"
string Text.VideoDvd "Video DVD"
string Text.Unknown "Unknown"
string Text.GameId "Game ID"
string Text.Reading "Reading..."
string Text.NotFound "Not found"
string Text.Unreadable "Cannot be read"
