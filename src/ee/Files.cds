/*******************************************************************************
 Browser - Files & Storage: the media, and the list of files

 A medium that is not there is shown but cannot be selected: a slot without a PS2 card, a USB
 port without a stick, a console without a hard disk, a drive without files, or the host if there
 is none. An emulator has one, a folder of the computer it runs on. All others have a list of
 their files. The first folder of the hard disk has its partitions. Triangle opens the options of a
 medium, see Options.cds. Circle goes back folder by folder. Triangle opens the actions:
 they start work in FileWork.cds, which runs in the background.
 ******************************************************************************/

define Medium.Card1         0               // the media, in two rows of three
define Medium.Card2         1
define Medium.Usb           2
define Medium.Hdd           3
define Medium.Disc          4
define Medium.Host          5
define Medium.Count         6


//==============================================================================
// Media
//==============================================================================

//------------------------------------------------------------------------------
// Returns 0 for a medium that cannot be opened
//------------------------------------------------------------------------------
fnc MediumEnabled(EE a0)                                // one of the Medium numbers
{
    if (a0 < :Medium.Usb)
    {
        setreg t0, :Card
        sll t1, a0, 4
        addu t0, t0, t1
        lw t0, $20(t0)                      // Slot.State
        if (t0 == :Slot.Empty)
        {
            return 0
        }

        xori v0, t0, :Slot.Ps1              // also one that can only be formatted
        sltu v0, zero, v0
        return v0
    }

    if (a0 == :Medium.Disc)
    {
        call DiscIn()
        return v0
    }

    setreg t0, :Work
    if (a0 == :Medium.Usb)
    {
        lw v0, :Work.Usb(t0)
        return v0
    }

    if (a0 == :Medium.Hdd)
    {
        lw v0, :Work.Hdd(t0)
        return v0
    }

    v0 = 0
    if (a0 == :Medium.Host)
    {
        setreg t0, :Work
        lw t0, :Work.Host(t0)
        xori t0, t0, 1
        sltiu v0, t0, 1
    }
}


//------------------------------------------------------------------------------
fnc FirstMedium(void) \s0                               // that can be opened, or -1
{
    for (s0 = 0; s0 < :Medium.Count; s0++)
    {
        call MediumEnabled(s0)
        if (v0 != zero)
        {
            return s0
        }
    }

    return -1
}


//------------------------------------------------------------------------------
// The selected medium may have been taken out
//------------------------------------------------------------------------------
fnc CheckMedium(void) \s0
{
    setreg s0, :Vars
    lw a0, :Var.Medium(s0)
    call MediumEnabled(a0)
    if (v0 != zero)
    {
        return
    }

    lw t0, :Var.Stage(s0)
    if (t0 == :Stage.Media)
    {
        call CheckOptions()                 // the end of a job must be seen first
        if (v0 != zero)
        {
            return
        }
    }

    call FirstMedium()
    if (v0 >= 0)
    {
        sw v0, :Var.Medium(s0)
        return
    }

    lw t0, :Var.Stage(s0)
    if (t0 == :Stage.Media)
    {
        call OpenStage(:Stage.Menu)
    }
}


//------------------------------------------------------------------------------
// Selects the first medium in a row of ControlMedia.ways that can be opened
//------------------------------------------------------------------------------
fnc MoveMedium(EE a0) \s0,s1                            // direction: Up, Right, Down, Left
{
    setreg s0, :ControlMedia.ways
    setreg t0, :Vars
    lw t0, :Var.Medium(t0)
    sll t0, t0, 4
    addu s0, s0, t0
    sll t0, a0, 2
    addu s0, s0, t0
    lw s0, $0(s0)                           // one digit for each, + 1

    MoveMedium.next:
        andi s1, s0, 15
        if (s1 == zero)
        {
            return
        }

        addiu s1, s1, -1
        call MediumEnabled(s1)
        beq v0, zero, :MoveMedium.next
        srl s0, s0, 4

    setreg t0, :Vars
    sw s1, :Var.Medium(t0)
    call PlaySound(:Sound.Move)
}

ControlMedia.ways:                          // from each medium up, right, down, left; the
    hexcode $000                            // nearest is the last digit
    hexcode $032
    hexcode $654
    hexcode $000

    hexcode $000
    hexcode $003
    hexcode $645
    hexcode $001

    hexcode $000
    hexcode $000
    hexcode $456
    hexcode $012

    hexcode $321
    hexcode $065
    hexcode $000
    hexcode $000

    hexcode $312
    hexcode $006
    hexcode $000
    hexcode $004

    hexcode $123
    hexcode $000
    hexcode $000
    hexcode $045


//------------------------------------------------------------------------------
fnc ControlMedia(EE a0) \s0,s1                          // pressed
{
    s1 = a0
    for (s0 = 0; s0 < 4; s0++)
    {
        addiu t0, s0, 4                     // Button.Up, Right, Down, Left
        srlv t0, s1, t0
        andi t0, t0, 1
        if (t0 != zero)
        {
            call MoveMedium(s0)
        }
    }

    andi t0, s1, :Button.Triangle
    if (t0 != zero)
    {
        call OpenOptions()
        return
    }

    andi t0, s1, :Button.Cross
    if (t0 != zero)
    {
        call OpenMedium()
    }
}


//------------------------------------------------------------------------------
// Opens the list of the selected medium, or asks whether to format it
//------------------------------------------------------------------------------
fnc OpenMedium(void)
{
    setreg t0, :Vars
    lw t0, :Var.Medium(t0)
    if (t0 == :Medium.Hdd)
    {
        setreg t1, :Work
        lw t1, :Work.Hdd(t1)
        if (t1 == :Hdd.Empty)
        {
            call PlaySound(:Sound.Select)
            call AskFormat()
            return
        }
    }

    if (t0 < :Medium.Usb)
    {
        setreg t1, :Card
        sll t2, t0, 4
        addu t1, t1, t2
        lw t1, $20(t1)                      // Slot.State
        if (t1 == :Slot.Unformatted)
        {
            call PlaySound(:Sound.Select)
            call AskFormat()
            return
        }

        if (t1 != :Slot.Ready)
        {
            return
        }
    }

    call MediumPlace()
    a0 = v0
    call OpenPlace(a0)
}


//------------------------------------------------------------------------------
fnc MediumPlace(void)                                  // returns the Place number of the selected medium
{
    setreg t0, :Vars
    lw t0, :Var.Medium(t0)
    setreg t1, :ControlMedia.places
    sll t0, t0, 2
    addu t1, t1, t0
    lw v0, $0(t1)
}


//------------------------------------------------------------------------------
fnc MediumName(void)                                   // returns the name of the selected medium
{
    setreg t0, :Vars
    lw t0, :Var.Medium(t0)
    setreg t1, :DrawMedium.names
    sll t0, t0, 2
    addu t1, t1, t0
    lw v0, $0(t1)
}

ControlMedia.places:                        // in the order of the Medium numbers
    hexcode 0
    hexcode 1
    hexcode :Place.Usb
    hexcode :Place.Hdd
    hexcode :Place.Disc
    hexcode :Place.Host


//------------------------------------------------------------------------------
fnc PlaceMedia(void) \s0
{
    for (s0 = 0; s0 < :Medium.Count; s0++)
    {
        call MediumEnabled(s0)
        setfpr f14, $3f051eb8               // 0.52
        setfpr f15, $3e75c28f               // 0.24
        if (v0 != zero)
        {
            setfpr f15, $3f0ccccd           // 0.55
        }

        setreg t0, :Vars
        lw t0, :Var.Medium(t0)
        if (t0 == s0)
        {
            setfpr f14, $3f266666           // 0.65
            setfpr f15, :Float.1
        }

        setfpr f13, $433a0000               // 186: the upper row
        t1 = s0
        if (t1 >= 3)
        {
            setfpr f13, $439d0000           // 314
            addiu t1, t1, -3
        }

        mtc1 t1, f12
        cvt.s.w f12, f12
        setfpr f0, $43020000                // 130
        mul.s f12, f12, f0
        setfpr f0, $438e0000                // 284
        add.s f12, f12, f0
        call PlaceThing(s0, f12, f13, f14, f15)
    }
}


//------------------------------------------------------------------------------
fnc DrawMedium(EE a0, EE a1) \s0,s1,f20,f21             // thing, its number
{
    s0 = a0
    s1 = a1
    setreg a1, $43700000                    // 240
    call DrawThingGlow(s0, a1)
    call ThingModel(s0)
    setreg t0, :DrawMedium.models
    sll t1, s1, 2
    addu t0, t0, t1
    lw a0, $0(t0)
    call DrawModel(a0)
    call FadeThingText(s0)
    if (v0 == zero)
    {
        return
    }

    if (s1 < :Medium.Usb)
    {
        call ThingPlace(s0)
        mov.s f12, f2
        call DrawSlotNumber(s1, f12)
    }

    call ThingPlace(s0)
    mov.s f20, f0
    setfpr f0, $42540000                    // 53
    add.s f21, f1, f0
    call SetColor(:Color.White)
    call SetTextSize(66)
    setreg t0, :DrawMedium.names
    sll t1, s1, 2
    addu t0, t0, t1
    lw a0, $0(t0)
    call DrawTextMiddle(a0, f20, f21)


    //---------------------------------------------------------------- its free space
    call MediumText(s1)
    s1 = v0
    if (s1 == zero)
    {
        return
    }

    call SetTextSize(56)
    setfpr f0, $41880000                    // 17
    add.s f21, f21, f0
    call DrawTextMiddle(s1, f20, f21)
}

DrawMedium.models:                          // in the order of the Medium numbers
    hexcode :Model.Card
    hexcode :Model.Card
    hexcode :Model.Usb
    hexcode :Model.Hdd
    hexcode :Model.Cd
    hexcode :Model.Host

DrawMedium.names:
    hexcode :Text.Card1
    hexcode :Text.Card2
    hexcode :Text.Usb
    hexcode :Text.Hdd
    hexcode :Text.CdDrive
    hexcode :Text.Host

string Text.Card1 "Memory Card 1"
string Text.Card2 "Memory Card 2"
string Text.Usb "USB Drive"
string Text.Hdd "HDD"
string Text.CdDrive "CD Drive"
string Text.Host "Host Directory"


//==============================================================================
// Folders
//==============================================================================

define List.First           2               // the line behind . and ..
define List.Rows            11
define List.Line            21

//------------------------------------------------------------------------------
// Opens the list of a place at its first folder
//------------------------------------------------------------------------------
fnc OpenPlace(EE a0) \s0                                // one of the Place numbers
{
    setreg t0, :Work
    lw t0, :Work.Job(t0)
    if (t0 != zero)                         // still busy with the one before
    {
        return
    }

    setreg s0, :Files
    sw a0, :Files.Place(s0)
    sw zero, :Files.Box(s0)
    call CardChanges(a0)
    sw v0, :Files.Changes(s0)
    call FirstFolder()
    call OpenStage(:Stage.List)
}


//------------------------------------------------------------------------------
fnc FirstFolder(void)
{
    setreg t0, :Files
    sw zero, :Files.Depth(t0)
    sw zero, :Files.Top(t0)
    addiu t1, zero, :List.First
    sw t1, :Files.Pick(t0)
    sw zero, :Files.Count(t0)
    setreg t1, :Files.Path
    sb zero, $0(t1)
    call StartJob(:Job.List)
}


//------------------------------------------------------------------------------
fnc StartJob(EE a0)                                     // one of the Job numbers
{
    setreg t0, :Files
    sw zero, :Work.Stop(t0)
    sw zero, :Work.Done(t0)
    sw zero, :Work.Total(t0)
    if (a0 == :Job.List)
    {
        sw zero, :Files.State(t0)           // Files.Reading
    }

    setreg t0, :Work
    sw a0, :Work.Job(t0)
}


//------------------------------------------------------------------------------
// Returns the entry of the list that is selected
//------------------------------------------------------------------------------
fnc PickedFile(void)
{
    setreg t0, :Files
    lw t0, :Files.Pick(t0)
    setreg v0, :Files.Dots
    sll t0, t0, 6
    addu v0, v0, t0
}


//------------------------------------------------------------------------------
// Returns how often the card in a slot or the USB stick was changed; the others have no count
//------------------------------------------------------------------------------
fnc CardChanges(EE a0)                                  // one of the Place numbers
{
    if (a0 == :Place.Usb)
    {
        setreg t0, :Work
        lw v0, :Work.UsbChanges(t0)
        return v0
    }

    if (a0 >= :Place.Disc)
    {
        return 0
    }

    setreg t0, :Card.Changes
    sll t1, a0, 2
    addu t0, t0, t1
    lw v0, $0(t0)
}


//------------------------------------------------------------------------------
// Runs once a frame while the list is open: its card or stick may be gone, or another one
//------------------------------------------------------------------------------
fnc CheckList(void) \s0
{
    setreg t0, :Work
    lw t0, :Work.Job(t0)
    if (t0 != zero)
    {
        return
    }

    setreg s0, :Files
    lw a0, :Files.Place(s0)
    if (a0 == :Place.Usb)
    {
        setreg t0, :Work
        lw t0, :Work.Usb(t0)
        xori t0, t0, 1
        sll t0, t0, 1                       // Slot.Empty if there is none
        goto :CheckList.state
    }

    if (a0 >= :Place.Disc)
    {
        return
    }

    setreg t0, :Card
    sll t1, a0, 4
    addu t0, t0, t1
    lw t0, $20(t0)                          // Slot.State

    CheckList.state:
    if (t0 >= :Slot.Empty)
    {
        sw zero, :Files.Box(s0)
        call CloseKeyboard()
        call OpenStage(:Stage.Media)
        return
    }

    call CardChanges(a0)
    lw t0, :Files.Changes(s0)
    if (t0 != v0)
    {
        sw v0, :Files.Changes(s0)
        sw zero, :Files.Box(s0)
        call CloseKeyboard()
        call FirstFolder()
    }
}


//------------------------------------------------------------------------------
// Goes into the selected folder
//------------------------------------------------------------------------------
fnc EnterFolder(void) \s0,s1,s2
{
    setreg s0, :Files
    call PickedFile()
    s1 = v0
    lw t0, :Files.Depth(s0)
    if (t0 >= 7)
    {
        return
    }

    setreg s2, :Files.Dirs                  // where to come back to
    sll t1, t0, 4
    addu s2, s2, t1
    lw t1, :Files.Top(s0)
    sw t1, :Dir.Top(s2)
    lw t1, :Files.Pick(s0)
    sw t1, :Dir.Pick(s2)
    addiu t0, t0, 1
    sw t0, :Files.Depth(s0)
    addiu s2, s2, 16
    lw t1, :File.Block(s1)
    sw t1, :Dir.Block(s2)
    lw t1, :File.Size(s1)
    sw t1, :Dir.Size(s2)
    sw zero, :Files.Top(s0)
    addiu t1, zero, :List.First
    sw t1, :Files.Pick(s0)

    call PathEnd()
    addiu t0, zero, 47                      // /
    sb t0, $0(v0)
    addiu a0, v0, 1
    addiu a1, s1, :File.Name
    call AddText(a0, a1)
    call PlaySound(:Sound.Select)
    call StartJob(:Job.List)
}


//------------------------------------------------------------------------------
// One folder up, or from the first folder back to the media
//------------------------------------------------------------------------------
fnc GoUp(void)
{
    setreg t9, :Files
    lw t0, :Files.Depth(t9)
    if (t0 == zero)
    {
        call OpenStage(:Stage.Media)
        return
    }

    lw t0, :Files.State(t9)
    if (t0 != zero)                         // Files.Reading
    {
        call LeaveFolder()
    }
}


//------------------------------------------------------------------------------
fnc LeaveFolder(void) \s0
{
    setreg s0, :Files
    lw t0, :Files.Depth(s0)
    addiu t0, t0, -1
    sw t0, :Files.Depth(s0)
    setreg t1, :Files.Dirs
    sll t0, t0, 4
    addu t1, t1, t0
    lw t2, :Dir.Top(t1)
    sw t2, :Files.Top(s0)
    lw t2, :Dir.Pick(t1)
    sw t2, :Files.Pick(s0)

    call PathEnd()                          // back to the last /
    addiu t1, zero, 47
    LeaveFolder.next:
        addiu v0, v0, -1
        lbu t0, $0(v0)
        bne t0, t1, :LeaveFolder.next
        nop

    sb zero, $0(v0)
    call PlaySound(:Sound.Back)
    call StartJob(:Job.List)
}


//------------------------------------------------------------------------------
fnc PathEnd(void)                                       // returns the end of Files.Path
{
    setreg v0, :Files.Path

    PathEnd.next:
        lbu t0, $0(v0)
        bne t0, zero, :PathEnd.next
        addiu v0, v0, 1

    addiu v0, v0, -1
}


//==============================================================================
// Buttons
//==============================================================================

//------------------------------------------------------------------------------
fnc ControlList(EE a0, EE a1) \s0,s1,s2                 // pressed, held
{
    s1 = a0
    s2 = a1
    setreg s0, :Files
    lw t0, :Files.Box(s0)
    if (t0 != zero)
    {
        call ControlBox(s1)
        return
    }

    andi t0, s1, :Button.Circle
    if (t0 != zero)
    {
        call GoUp()
        return
    }

    lw t0, :Files.State(s0)
    if (t0 != :Files.Ready)
    {
        return
    }

    call RepeatButtons(s1, s2)
    lw t0, :Files.Pick(s0)
    s2 = t0                                 // the old one
    andi t1, v0, :Button.Up
    if (t1 != zero)
    {
        addiu t0, t0, -1
    }

    andi t1, v0, :Button.Down
    if (t1 != zero)
    {
        addiu t0, t0, 1
    }

    andi t1, v0, :Button.Left               // a page
    if (t1 != zero)
    {
        addiu t0, t0, -10
    }

    andi t1, v0, :Button.Right
    if (t1 != zero)
    {
        addiu t0, t0, 10
    }

    sw t0, :Files.Pick(s0)
    call KeepPick()
    lw t0, :Files.Pick(s0)
    if (t0 != s2)
    {
        call PlaySound(:Sound.Move)
    }

    andi t0, s1, :Button.Triangle
    if (t0 != zero)
    {
        call OpenActions()
        return
    }

    andi t0, s1, :Button.Cross
    if (t0 != zero)
    {
        lw t0, :Files.Pick(s0)
        if (t0 == zero)                     // . reads the folder again
        {
            call PlaySound(:Sound.Select)
            call StartJob(:Job.List)
            return
        }

        if (t0 == 1)                        // ..
        {
            call GoUp()
            return
        }

        call PickedFile()
        lhu t0, :File.Attributes(v0)
        andi t0, t0, $20
        if (t0 != zero)
        {
            call EnterFolder()
            return
        }

        call OpenActions()
    }
}


//------------------------------------------------------------------------------
// The selected entry must be there, and on the screen
//------------------------------------------------------------------------------
fnc KeepPick(void)
{
    setreg t9, :Files
    lw t0, :Files.Pick(t9)
    lw t1, :Files.Count(t9)
    lw t2, :Files.Top(t9)
    if (t0 >= t1)
    {
        addiu t0, t1, -1
    }

    if (t0 < 0)
    {
        t0 = 0
    }

    if (t2 > t0)
    {
        t2 = t0
    }

    addiu t3, t0, -10                       // List.Rows - 1
    if (t2 < t3)
    {
        t2 = t3
    }

    sw t0, :Files.Pick(t9)
    sw t2, :Files.Top(t9)
}


//==============================================================================
// Actions
//==============================================================================

define Action.Copy          0
define Action.Cut           1
define Action.Paste         2
define Action.Rename        3
define Action.Delete        4
define Action.Count         5

//------------------------------------------------------------------------------
// Returns 0 if an action makes no sense here. A disc can only be copied from, and partitions
// are only opened.
//------------------------------------------------------------------------------
fnc ActionEnabled(EE a0)                                // one of the Action numbers
{
    setreg t0, :Files
    lw t1, :Files.Pick(t0)
    sltiu t1, t1, :List.First               // . and .. are not to be copied or deleted
    xori t1, t1, 1
    lw t2, :Files.Place(t0)
    lw t3, :Clip.State(t0)
    if (t2 == :Place.Hdd)
    {
        lw t4, :Files.Depth(t0)
        if (t4 == zero)                     // partitions can only be deleted
        {
            if (a0 != :Action.Delete)
            {
                return 0
            }

            if (t1 != zero)
            {
                call PickedFile()
                lhu t1, :File.Name(v0)
                xori t1, t1, $5f5f          // not those of the system: they start with __
                sltu t1, zero, t1
            }

            return t1
        }
    }

    if (a0 == :Action.Paste)
    {
        if (t2 == :Place.Disc)
        {
            return 0
        }

        return t3
    }

    if (a0 != :Action.Copy)
    {
        if (t2 == :Place.Disc)
        {
            return 0
        }
    }

    return t1
}


//------------------------------------------------------------------------------
fnc FirstAction(void) \s0                               // the first one that can be used, or -1
{
    for (s0 = 0; s0 < :Action.Count; s0++)
    {
        call ActionEnabled(s0)
        if (v0 != zero)
        {
            return s0
        }
    }

    return -1
}


//------------------------------------------------------------------------------
fnc OpenActions(void)
{
    call FirstAction()
    if (v0 < 0)
    {
        return
    }

    setreg t0, :Files
    sw v0, :Files.BoxPick(t0)
    addiu t1, zero, :Box.Actions
    sw t1, :Files.Box(t0)
    call PlaySound(:Sound.Select)
}


//------------------------------------------------------------------------------
fnc ControlBox(EE a0) \s0,s1,s2                         // pressed
{
    s1 = a0
    setreg s0, :Files
    lw t0, :Files.Box(s0)
    if (t0 == :Box.Busy)                    // Circle stops copying at the next chance
    {
        setreg t1, :Work
        lw t1, :Work.Job(t1)
        if (t1 != :Job.Paste)
        {
            if (t1 != :Job.Rename)
            {
                return
            }
        }

        andi t1, s1, :Button.Circle
        if (t1 != zero)
        {
            sw t1, :Work.Stop(s0)
        }

        return
    }

    if (t0 == :Box.Format)
    {
        call ControlFormatBox(s1)
        return
    }

    if (t0 == :Box.Options)
    {
        call ControlOptions(s1)
        return
    }

    if (t0 == :Box.Size)
    {
        call ControlSizeBox(s1)
        return
    }

    if (t0 == :Box.Info)
    {
        call ControlInfoBox(s1)
        return
    }

    andi t1, s1, :Button.Circle
    if (t1 != zero)
    {
        sw zero, :Files.Box(s0)
        call PlaySound(:Sound.Back)
        return
    }

    if (t0 == :Box.Message)
    {
        andi t1, s1, :Button.Cross
        if (t1 != zero)
        {
            sw zero, :Files.Box(s0)
            call PlaySound(:Sound.Back)
        }

        return
    }

    if (t0 == :Box.Delete)
    {
        andi t1, s1, $00f0
        if (t1 != zero)
        {
            lw t1, :Files.BoxPick(s0)
            xori t1, t1, 1
            sw t1, :Files.BoxPick(s0)
            call PlaySound(:Sound.Move)
        }

        andi t1, s1, :Button.Cross
        if (t1 != zero)
        {
            call PlaySound(:Sound.Select)
            lw t1, :Files.BoxPick(s0)
            sw zero, :Files.Box(s0)
            if (t1 != zero)
            {
                addiu t1, zero, :Box.Busy
                sw t1, :Files.Box(s0)
                call StartJob(:Job.Delete)
            }
        }

        return
    }


    if (t0 == :Box.Save)
    {
        call ControlSaveBox(s1)
        return
    }


    //---------------------------------------------------------------- actions
    andi t1, s1, :Button.Triangle
    if (t1 != zero)
    {
        call PlaySound(:Sound.Back)
        sw zero, :Files.Box(s0)
        return
    }

    s2 = 0
    andi t1, s1, :Button.Up
    if (t1 != zero)
    {
        s2 = -1
    }

    andi t1, s1, :Button.Down
    if (t1 != zero)
    {
        s2 = 1
    }

    if (s2 != zero)
    {
        ControlBox.next:                    // skips what cannot be used
            lw t0, :Files.BoxPick(s0)
            addu t0, t0, s2
            if (t0 < 0)
            {
                addiu t0, zero, :Action.Delete
            }

            if (t0 == :Action.Count)
            {
                t0 = 0
            }

            sw t0, :Files.BoxPick(s0)
            daddu a0, t0, zero
            call ActionEnabled(a0)
            beq v0, zero, :ControlBox.next
            nop

        call PlaySound(:Sound.Move)
        return
    }

    andi t1, s1, :Button.Cross
    if (t1 == zero)
    {
        return
    }

    call PlaySound(:Sound.Select)
    lw s2, :Files.BoxPick(s0)
    sw zero, :Files.Box(s0)
    if (s2 == :Action.Delete)
    {
        addiu t0, zero, :Box.Delete
        sw t0, :Files.Box(s0)
        sw zero, :Files.BoxPick(s0)         // Cancel
        return
    }

    if (s2 == :Action.Rename)
    {
        call PickedFile()
        addiu a1, v0, :File.Name
        call AddText(:Files.NewName, a1)
        call OpenKeyboard(:Files.NewName, :Text.Rename, 31)
        setreg t0, :Keys
        addiu t1, zero, :Job.Rename
        sw t1, :Keys.Job(t0)
        return
    }

    if (s2 == :Action.Paste)
    {
        addiu t0, zero, :Box.Busy
        sw t0, :Files.Box(s0)
        call StartJob(:Job.Paste)
        return
    }

    addiu t0, s2, 1                         // Clip.Copy or Clip.Cut
    sw t0, :Clip.State(s0)
    lw t0, :Files.Place(s0)
    sw t0, :Clip.Place(s0)
    lw t0, :Files.Disc(s0)
    sw t0, :Clip.Disc(s0)
    lw t0, :Files.Changes(s0)
    sw t0, :Clip.Changes(s0)
    call AddText(:Clip.Path, :Files.Path)
    call PickedFile()
    setreg t0, :Clip.Entry
    lq t1, $00(v0)
    lq t2, $10(v0)
    lq t3, $20(v0)
    lq t4, $30(v0)
    sq t1, $00(t0)
    sq t2, $10(t0)
    sq t3, $20(t0)
    sq t4, $30(t0)
}


//==============================================================================
// Picture of the list
//==============================================================================

define List.Left            212
define List.Top             166             // middle of the first row

define Color.Panel          $6c1c0a04
define Color.Grey           $80504a44

//------------------------------------------------------------------------------
fnc PlaceList(void)
{
    setfpr f12, $43cf0000                   // 414
    setfpr f13, $437a0000                   // 250
    setfpr f14, :Float.1
    setfpr f15, :Float.1
    call PlaceThing(:Thing.List, f12, f13, f14, f15)
}


//------------------------------------------------------------------------------
fnc DrawList(EE a0, EE a1) \s0,s1,s2,s3                 // thing, its number
{
    s3 = a0
    call ThingWay(a0)
    setfpr f1, :Float.1
    sub.s f0, f1, f0
    mfc1 a0, f0
    call SetPull(a0)
    call DrawPlate(206, 110, 416, 288, :Color.Panel)

    setreg s0, :Files
    call DrawPlaceLine()
    lw t0, :Files.State(s0)
    if (t0 != :Files.Ready)
    {
        lw a0, :Files.Error(s0)
        if (t0 == :Files.Reading)
        {
            setreg a0, :Text.Reading
        }

        call DrawListText(a0)
        goto :DrawList.end
    }

    lw s1, :Files.Top(s0)
    for (s2 = 0; s2 < :List.Rows; s2++)
    {
        lw t0, :Files.Count(s0)
        if (s1 >= t0)
        {
            break
        }

        call DrawFile(s1, s2)
        addiu s1, s1, 1
    }

    lw a1, :Files.Count(s0)
    lw t0, :Thing.Out(s3)
    if (t0 == :Out.Full)
    {
        if (a1 > :List.Rows)
        {
            lw a0, :Files.Top(s0)
            call DrawBar(a0, a1, :List.Rows, 156, 231)
        }
    }

    DrawList.end:
        call SetPull(0)
}


//------------------------------------------------------------------------------
fnc DrawListText(EE a0) \s0
{
    s0 = a0
    call SetColor(:Color.PanelText)
    call SetTextSize(74)
    setfpr f12, $43cf0000                   // 414
    setfpr f13, $43830000                   // 262
    call DrawTextMiddle(s0, f12, f13)
}


//------------------------------------------------------------------------------
// A dark plate with bright lines above and below
//------------------------------------------------------------------------------
fnc DrawPlate(EE a0, EE a1, EE a2, EE a3, EE t0) \s0,s1,f20,f21,f22,f23
{                                                       // left, top, width, height, color
    mtc1 a0, f20
    cvt.s.w f20, f20
    mtc1 a1, f21
    cvt.s.w f21, f21
    mtc1 a2, f22
    cvt.s.w f22, f22
    mtc1 a3, f23
    cvt.s.w f23, f23
    s0 = t0
    call DrawShade(s0, s0, f20, f21, f22, f23)
    setfpr f15, :Float.1
    call DrawShade(:Color.PanelEdge, :Color.PanelEdge, f20, f21, f22, f15)
    add.s f13, f21, f23
    setfpr f15, :Float.1
    call DrawShade(:Color.PanelEdge, :Color.PanelEdge, f20, f13, f22, f15)
}


//------------------------------------------------------------------------------
// The place and folder on the left, what Paste would bring on the right
//------------------------------------------------------------------------------
fnc DrawPlaceLine(void) \s0,s1
{
    setreg s0, :Files
    setreg t0, :DrawPlaceLine.places
    lw t1, :Files.Place(s0)
    sll t1, t1, 2
    addu t0, t0, t1
    lw a1, $0(t0)
    call AddText(:Text.Line, a1)
    setreg a1, :Files.Path
    lbu t0, $0(a1)
    if (t0 != zero)
    {
        call AddText(v0, :Text.Colon)
        setreg a1, :Files.Path
        addiu a1, a1, 1
        call AddText(v0, a1)
    }

    lw s1, :Clip.State(s0)
    addiu a3, zero, 396
    if (s1 != zero)
    {
        addiu a3, zero, 224
    }

    s0 = a3
    call SetColor(:Color.White)
    call SetTextSize(74)
    call DrawTextFit(:Text.Line, 216, 127, s0)

    if (s1 != zero)
    {
        setreg a1, :Text.ToCopy
        if (s1 == :Clip.Cut)
        {
            setreg a1, :Text.ToMove
        }

        call AddText(:Text.Line, a1)
        setreg a1, :Clip.Entry
        addiu a1, a1, :File.Name
        call AddText(v0, a1)
        call SetColor(:Color.CardText)
        call SetTextSize(56)
        call DrawTextFit(:Text.Line, 452, 128, 164)
    }

    setfpr f12, $434e0000                   // 206
    setfpr f13, $43100000                   // 144
    setfpr f14, $43d00000                   // 416
    setfpr f15, :Float.1
    call DrawShade($40ff8428, $40ff8428, f12, f13, f14, f15)
}

DrawPlaceLine.places:                       // in the order of the Place numbers
    hexcode :Text.Card1
    hexcode :Text.Card2
    hexcode :Text.CdDrive
    hexcode :Text.Host
    hexcode :Text.Usb
    hexcode :Text.Hdd


//------------------------------------------------------------------------------
// A line: symbol, name, size, date
//------------------------------------------------------------------------------
fnc DrawFile(EE a0, EE a1) \s0,s1,s2,f20                // number, row
{
    setreg s0, :Files.Dots
    sll t0, a0, 6
    addu s0, s0, t0                         // s0 = entry
    setreg t0, :Files
    lw t0, :Files.Pick(t0)
    s2 = a0
    addiu t1, zero, :List.Line
    mult a1, t1
    mflo t1
    addiu s1, t1, :List.Top                 // s1 = middle of the line
    mtc1 s1, f20
    cvt.s.w f20, f20
    if (t0 == s2)
    {
        call DrawPicked(s1)
    }

    setfpr f12, $435e0000                   // 222
    mov.s f13, f20
    setfpr f14, $3e19999a                   // 0.15
    mtc1 zero, f15
    mtc1 zero, f16
    call SetModel(f12, f13, f14, f15, f16)
    setfpr f12, $3f733333                   // 0.95
    call SetModelLight(f12)
    lhu s2, :File.Attributes(s0)
    andi s2, s2, $20                        // s2 = it is a folder
    setreg a0, :Model.File
    if (s2 != zero)
    {
        setreg a0, :Model.Folder
    }

    call DrawModel(a0)

    call SetColor(:Color.White)
    call SetTextSize(64)
    addiu a0, s0, :File.Name
    call DrawTextFit(a0, 236, s1, 196)

    call SetColor(:Color.PanelText)
    call SetTextSize(58)
    if (s2 != zero)
    {
        call AddText(:Text.Line, :Text.Folder)
    }
    else
    {
        lw a1, :File.Size(s0)
        call AddSize(:Text.Line, a1)
    }

    call TextWidth(:Text.Line)
    setfpr f12, $43f80000                   // 496: its right end
    sub.s f12, f12, f0
    call DrawTextAt(:Text.Line, f12, f20)
    call AddDate(:Text.Line, s0)
    call DrawText(:Text.Line, 508, s1)
}


//------------------------------------------------------------------------------
// Adds a size: up to 9999 bytes, then KB, then MB
//------------------------------------------------------------------------------
fnc AddSize(EE a0, EE a1) \s0                           // where to, bytes
{
    setreg s0, :Text.Bytes
    sltiu t0, a1, 10000
    if (t0 == zero)
    {
        setreg s0, :Text.Kb
        srl t0, a1, 10
        andi a1, a1, 1023
        sltu a1, zero, a1
        addu a1, a1, t0
        sltiu t0, a1, 10000
        if (t0 == zero)
        {
            setreg s0, :Text.Mb
            srl a1, a1, 10
        }
    }

    call AddNumber(a0, a1)
    call AddText(v0, s0)
}


//==============================================================================
// Boxes over the list
//==============================================================================

fnc DrawBox(void) \s0,s1,s2
{
    setreg s0, :Files
    setreg t0, :Vars
    lw t0, :Var.Stage(t0)
    lw s1, :Files.Box(s0)
    if (t0 != :Stage.List)
    {
        if (t0 != :Stage.Saves)
        {
            if (t0 != :Stage.Media)
            {
                return
            }
        }
    }

    if (s1 == zero)
    {
        return
    }

    call SetColor($50000000)                // the list goes back
    call DrawRect(206, 110, 416, 289)
    if (s1 == :Box.Actions)
    {
        call DrawPlate(340, 182, 148, 156, $80301408)
        for (s1 = 0; s1 < :Action.Count; s1++)
        {
            addiu t0, zero, 28
            mult s1, t0
            mflo s2
            addiu s2, s2, 204               // middle of the line
            lw t0, :Files.BoxPick(s0)
            if (t0 == s1)
            {
                addiu a1, s2, -13
                call DrawChoice(341, a1, 146)
            }

            call ActionEnabled(s1)
            setreg a0, :Color.Grey
            if (v0 != zero)
            {
                setreg a0, :Color.White
            }

            call SetColor(a0)
            call SetTextSize(78)
            setreg t0, :DrawBox.actions
            sll t1, s1, 2
            addu t0, t0, t1
            lw a0, $0(t0)
            call DrawText(a0, 362, s2)
        }

        return
    }

    if (s1 == :Box.Save)
    {
        call DrawSaveBox()
        return
    }

    if (s1 == :Box.Format)
    {
        call DrawFormatBox()
        return
    }

    if (s1 == :Box.Options)
    {
        call DrawOptions()
        return
    }

    if (s1 == :Box.Size)
    {
        call DrawSizeBox()
        return
    }

    if (s1 == :Box.Info)
    {
        call DrawInfoBox()
        return
    }

    call DrawPlate(232, 196, 364, 100, $80301408)
    if (s1 == :Box.Message)
    {
        lw a0, :Files.Message(s0)
        call DrawBoxText(a0, 246)
        return
    }

    if (s1 == :Box.Delete)
    {
        call PickedFile()
        addiu a0, v0, :File.Name
        setreg t0, :Vars
        lw t0, :Var.Stage(t0)
        if (t0 == :Stage.Saves)
        {
            call SaveName()
            a0 = v0
        }

        lw a1, :Files.BoxPick(s0)
        call DrawAsk(a0, a1)
        return
    }


    //---------------------------------------------------------------- work goes on
    setreg t0, :Work
    lw t0, :Work.Job(t0)
    setreg a0, :Text.Deleting
    if (t0 == :Job.Remove)
    {
        setreg a0, :Text.Finishing
    }

    if (t0 == :Job.Sizes)
    {
        setreg a0, :Text.Checking
    }

    if (t0 == :Job.NewPart)
    {
        setreg a0, :Text.Creating
    }

    if (t0 == :Job.Paste)
    {
        setreg a0, :Text.Copying
    }

    if (t0 == :Job.Rename)
    {
        setreg a0, :Text.Renaming
    }

    if (t0 == :Job.Format)
    {
        setreg a0, :Text.Formatting
    }

    lw t0, :Work.Stop(s0)
    if (t0 != zero)
    {
        setreg a0, :Text.Stopping
    }

    call DrawBoxText(a0, 224)
    call SetColor($40ff8428)
    call DrawRect(256, 262, 316, 6)
    lw t0, :Work.Done(s0)
    lw t1, :Work.Total(s0)
    if (t1 == zero)
    {
        setreg t0, :Work                    // one step that takes its time: the bar runs through
        lw t2, :Work.Job(t0)
        if (t2 == :Job.Format)
        {
            lw t0, :Work.Pictures(t0)
            sll t0, t0, 2
            andi t0, t0, 255
            addiu a0, t0, 256
            s1 = a0
            call SetColor($80ffc070)
            call DrawRect(s1, 262, 60, 6)
        }

        return
    }

    if (t0 > t1)
    {
        t0 = t1
    }

    addiu t2, zero, 316
    mult t0, t2
    mflo t0
    divu t0, t1
    mflo s1
    call SetColor($80ffc070)
    call DrawRect(256, 262, s1, 6)
}

DrawBox.actions:                            // in the order of the Action numbers
    hexcode :Text.Copy
    hexcode :Text.Cut
    hexcode :Text.Paste
    hexcode :Text.Rename
    hexcode :Text.Delete


//------------------------------------------------------------------------------
// Whether something shall be deleted
//------------------------------------------------------------------------------
fnc DrawAsk(EE a0, EE a1) \s0,s1                        // its name, 0 = Cancel is selected
{
    s0 = a0
    s1 = a1
    call AddText(:Text.Line, :Text.DeleteAsk)
    call AddText(v0, s0)
    call AddText(v0, :Text.Ask)
    call AtPartitions()
    if (v0 == zero)
    {
        call DrawBoxText(:Text.Line, 224)
    }
    else
    {
        call DrawBoxText(:Text.Line, 212)
        call DrawBoxText(:Text.EraseAsk, 235)
    }

    call DrawAnswers(s1, :Text.Delete)
}


//------------------------------------------------------------------------------
fnc DrawAnswers(EE a0, EE a1) \s0                        // 0 = Cancel is selected, the other answer
{
    daddu t0, a0, zero
    s0 = a1
    addiu a0, zero, 254
    if (t0 != zero)
    {
        addiu a0, zero, 424
    }

    call DrawChoice(a0, 253, 150)
    call SetColor(:Color.White)
    call SetTextSize(78)
    setfpr f12, $43a48000                   // 329
    setfpr f13, $43850000                   // 266
    call DrawTextMiddle(:Text.Cancel, f12, f13)
    setfpr f12, $43f98000                   // 499
    setfpr f13, $43850000                   // 266
    call DrawTextMiddle(s0, f12, f13)
}


//------------------------------------------------------------------------------
fnc DrawBoxText(EE a0, EE a1) \s0,f20
{                                                       // text, middle of the line
    s0 = a0
    mtc1 a1, f20
    cvt.s.w f20, f20
    call SetColor(:Color.White)
    call SetTextSize(76)
    setfpr f12, $43cf0000                   // 414
    setfpr f14, $43aa0000                   // 340
    call DrawTextMiddleFit(s0, f12, f20, f14)
}


//------------------------------------------------------------------------------
// Behind the line of a box that is selected
//------------------------------------------------------------------------------
fnc DrawChoice(EE a0, EE a1, EE a2)                     // left, top, width
{
    mtc1 a0, f12
    cvt.s.w f12, f12
    mtc1 a1, f13
    cvt.s.w f13, f13
    mtc1 a2, f14
    cvt.s.w f14, f14
    setfpr f15, $41d00000                   // 26
    call DrawShade($80f05c14, $80a83008, f12, f13, f14, f15)
}

string Text.Folder "Folder"
string Text.Colon ":  "
string Text.ToCopy "Copy: "
string Text.ToMove "Move: "
string Text.Bytes " B"
string Text.Mb " MB"
string Text.Copy "Copy"
string Text.Cut "Cut"
string Text.Paste "Paste"
string Text.Rename "Rename"
string Text.Renaming "Renaming..."
string Text.Delete "Delete"
string Text.Cancel "Cancel"
string Text.Format "Format"
string Text.Formatting "Formatting, this may take a moment..."
string Text.Finishing "Finishing..."
string Text.Creating "Creating the partition..."
string Text.DeleteAsk "Delete "
string Text.Ask "?"
string Text.Copying "Copying..."
string Text.Deleting "Deleting..."
string Text.Stopping "Stopping..."
