/*******************************************************************************
 Browser - the options of a medium in Files & Storage

 Triangle opens them for the selected medium: open it, show information about it, format it, or
 make a USB drive ready to be taken out. The hard disk can get another partition, see Partition.cds. What a medium does not have is grey. Formatting asks
 first, with Cancel selected. A card or hard disk that is not formatted asks when it is opened.

 The boxes lie over the media and use the variables of the boxes over the list: Files.Place is
 the medium they are about, and Files.Changes tells whether it is still the same one.
 ******************************************************************************/

define Option.Open          0
define Option.Info          1
define Option.Format        2
define Option.NewPart       3
define Option.Remove        4
define Option.Count         5

define Info.Line            64              // bytes of a line in Store.Info
define Info.LineCount           3


//==============================================================================
// Buttons
//==============================================================================

//------------------------------------------------------------------------------
// The box will be about the selected medium. Returns 0 if a job still uses the variables.
//------------------------------------------------------------------------------
fnc PickMedium(void) \s0
{
    setreg t0, :Work
    lw t0, :Work.Job(t0)
    if (t0 != zero)
    {
        return 0
    }

    setreg s0, :Files
    call MediumPlace()
    sw v0, :Files.Place(s0)
    a0 = v0
    call CardChanges(a0)
    sw v0, :Files.Changes(s0)
    sw zero, :Files.BoxPick(s0)
    return 1
}


//------------------------------------------------------------------------------
fnc OpenOptions(void)
{
    call PickMedium()
    if (v0 != zero)
    {
        call SetBox(:Box.Options)
        call PlaySound(:Sound.Select)
    }
}


//------------------------------------------------------------------------------
fnc SetBox(EE a0)                                       // one of the Box numbers
{
    setreg t0, :Files
    sw a0, :Files.Box(t0)
}


//------------------------------------------------------------------------------
fnc OptionEnabled(EE a0)                                // one of the Option numbers
{
    setreg t0, :OptionEnabled.media
    sll t1, a0, 2
    addu t0, t0, t1
    lw t0, $0(t0)
    setreg t1, :Vars
    lw t1, :Var.Medium(t1)
    srlv v0, t0, t1
    andi v0, v0, 1
    if (a0 == :Option.NewPart)
    {
        setreg t0, :Work
        lw t0, :Work.Hdd(t0)
        if (t0 != :Hdd.Ready)               // it must be formatted first
        {
            v0 = 0
        }
    }
}

OptionEnabled.media:                        // a bit for each medium that has the option
    hexcode $3f
    hexcode $0f                             // cards, USB, hard disk
    hexcode $0b                             // cards, hard disk
    hexcode $08                             // hard disk
    hexcode $04                             // USB


//------------------------------------------------------------------------------
fnc ControlOptions(EE a0) \s0,s1,s2                     // pressed
{
    s1 = a0
    setreg s0, :Files
    andi t1, s1, $3000                      // Button.Triangle, Button.Circle
    if (t1 != zero)
    {
        call SetBox(:Box.None)
        call PlaySound(:Sound.Back)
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
        ControlOptions.next:                // skips what cannot be used
            lw t0, :Files.BoxPick(s0)
            addu t0, t0, s2
            if (t0 < 0)
            {
                addiu t0, zero, :Option.Remove
            }

            if (t0 == :Option.Count)
            {
                t0 = 0
            }

            sw t0, :Files.BoxPick(s0)
            daddu a0, t0, zero
            call OptionEnabled(a0)
            beq v0, zero, :ControlOptions.next
            nop

        call PlaySound(:Sound.Move)
        return
    }

    andi t1, s1, :Button.Cross
    if (t1 == zero)
    {
        return
    }

    lw s2, :Files.BoxPick(s0)
    call SetBox(:Box.None)
    if (s2 == :Option.Open)
    {
        call OpenMedium()
        return
    }

    call PlaySound(:Sound.Select)
    if (s2 == :Option.Format)
    {
        call AskFormat()
        return
    }

    if (s2 == :Option.Info)
    {
        setreg t0, :Store.Info              // empty until the job has them
        sb zero, $00(t0)
        sb zero, $40(t0)
        sb zero, $80(t0)
        call SetBox(:Box.Info)
        call StartJob(:Job.Info)
        return
    }

    call SetBox(:Box.Busy)
    if (s2 == :Option.NewPart)
    {
        call StartJob(:Job.Sizes)
        return
    }

    call StartJob(:Job.Remove)
}


//------------------------------------------------------------------------------
// Asks whether the selected medium shall be formatted
//------------------------------------------------------------------------------
fnc AskFormat(void)
{
    call PickMedium()
    if (v0 != zero)
    {
        call SetBox(:Box.Format)
    }
}


//------------------------------------------------------------------------------
fnc ControlFormatBox(EE a0) \s0,s1                      // pressed
{
    s1 = a0
    setreg s0, :Files
    andi t1, s1, $00f0
    if (t1 != zero)
    {
        lw t1, :Files.BoxPick(s0)
        xori t1, t1, 1
        sw t1, :Files.BoxPick(s0)
        call PlaySound(:Sound.Move)
    }

    andi t1, s1, :Button.Circle
    bne t1, zero, :ControlFormatBox.leave
    andi t1, s1, :Button.Cross

    if (t1 == zero)
    {
        return
    }

    lw t1, :Files.BoxPick(s0)
    beq t1, zero, :ControlFormatBox.leave
    nop

    call PlaySound(:Sound.Select)
    call SetBox(:Box.Busy)
    call StartJob(:Job.Format)
    return

    ControlFormatBox.leave:
        call SetBox(:Box.None)
        call PlaySound(:Sound.Back)
}


//------------------------------------------------------------------------------
fnc ControlInfoBox(EE a0)                               // pressed
{
    setreg t0, :Work
    lw t0, :Work.Job(t0)
    if (t0 != zero)
    {
        return
    }

    andi t0, a0, $6000                      // Button.Cross, Button.Circle
    if (t0 != zero)
    {
        call SetBox(:Box.None)
        call PlaySound(:Sound.Back)
    }
}


//------------------------------------------------------------------------------
// Runs once a frame over the media: closes a box whose card or drive is gone, or another one.
// Returns 1 if a box stays that must be seen to its end.
//------------------------------------------------------------------------------
fnc CheckOptions(void) \s0
{
    setreg s0, :Files
    lw t0, :Files.Box(s0)
    if (t0 == :Box.Busy)
    {
        return 1
    }

    if (t0 == :Box.Message)
    {
        return 1
    }

    if (t0 == zero)
    {
        return 0
    }

    setreg t0, :Work
    lw t0, :Work.Job(t0)
    if (t0 != zero)
    {
        return 1
    }

    setreg t0, :Vars
    lw a0, :Var.Medium(t0)
    call MediumEnabled(a0)
    beq v0, zero, :CheckOptions.close
    lw a0, :Files.Place(s0)

    call CardChanges(a0)
    lw t0, :Files.Changes(s0)
    if (t0 == v0)
    {
        return 0
    }

    CheckOptions.close:
        call SetBox(:Box.None)
        return 0
}


//==============================================================================
// Jobs
//==============================================================================

//------------------------------------------------------------------------------
// Shows a text over the media at the end of a job
//------------------------------------------------------------------------------
fnc EndOption(EE a0, EE a1) \s0                         // text, sound
{
    s0 = a1
    setreg t0, :Files
    sw a0, :Files.Message(t0)
    call SetBox(:Box.Message)
    call PlaySound(s0)
}


//------------------------------------------------------------------------------
fnc FormatPlace(void) \s0
{
    call WaitPicture()                      // "Formatting..." is on the screen before it starts
    setreg s0, :Files
    lw a0, :Files.Place(s0)
    if (a0 == :Place.Hdd)
    {
        call FormatDisk()
    }
    else
    {
        call FormatCard(a0)
    }

    if (v0 != zero)
    {
        a0 = v0
        call EndOption(a0, :Sound.Error)
        return
    }

    lw t0, :Files.Place(s0)                 // what was copied from there is gone
    lw t1, :Clip.Place(s0)
    if (t0 == t1)
    {
        sw zero, :Clip.State(s0)
    }

    call EndOption(:Text.Formatted, :Sound.Done)
}


//------------------------------------------------------------------------------
// Returns 0, or a text why it failed. It must be the card that the question was about.
//------------------------------------------------------------------------------
fnc FormatCard(EE a0) \s0,s1                            // slot
{
    s0 = a0
    call AskCard(s0)
    if (v0 == -1)                           // another one, just now
    {
        call CountChange(s0)
        call ForgetSlot(s0)
        return :Text.OtherCard
    }

    setreg t0, :Card.Info
    lw t0, :Info.Type(t0)
    if (t0 != 2)
    {
        return :Text.OtherCard
    }

    call CardChanges(s0)
    setreg t0, :Files
    lw t0, :Files.Changes(t0)
    if (t0 != v0)
    {
        return :Text.OtherCard
    }

    call ClearArgs()
    setreg t0, :Rpc.Args
    sw s0, $04(t0)
    call IopCall(:Rpc.Card, :Card.Format, 48)
    s1 = v0
    call CountChange(s0)
    setreg t0, :Card                        // Card.cds makes its list anew
    sll t1, s0, 4
    addu t0, t0, t1
    sw zero, $20(t0)                        // Slot.Checking
    if (s1 < 0)
    {
        return :Text.NotFormatted
    }

    return 0
}


//------------------------------------------------------------------------------
// MASSFS writes what is left and lets the stick go. It comes back when it is plugged in again.
//------------------------------------------------------------------------------
fnc RemoveStick(void) \s0
{
    call DrivePath(:Place.Usb, :Text.NoPath)
    call DriveNumber(0)
    s0 = v0
    call FindStick()
    if (s0 < 0)
    {
        call EndOption(:Text.CannotWrite, :Sound.Error)
        return
    }

    call EndOption(:Text.TakeOut, :Sound.Done)
}


//------------------------------------------------------------------------------
// Writes the lines of the information box
//------------------------------------------------------------------------------
fnc ReadInfo(void) \s0,s1
{
    setreg s0, :Files
    lw a0, :Files.Place(s0)
    if (a0 == :Place.Usb)
    {
        call DrivePath(:Place.Usb, :Text.NoPath)
        call DeviceFree()
        if (v0 < 0)
        {
            call InfoText(0, :Text.CannotRead)
            return
        }

        a2 = v0
        call InfoSize(0, :Text.FreeSpace, a2)
        setreg t0, :Store
        lw a2, :Store.Zone(t0)
        call InfoSize(1, :Text.ClusterSize, a2)
        return
    }

    if (a0 == :Place.Hdd)
    {
        call DiskInfo()
        return
    }

    setreg t0, :Card
    sll t1, a0, 4
    addu s1, t0, t1
    addiu s1, s1, :Card.Slots
    lw t0, :Slot.State(s1)
    if (t0 == :Slot.Unformatted)
    {
        call InfoText(0, :Text.Unformatted)
        return
    }

    lw a2, :Slot.Free(s1)
    call InfoSize(0, :Text.FreeSpace, a2)
    lw a2, :Slot.Count(s1)
    call InfoNumber(1, :Text.SaveCount, a2)
}


//------------------------------------------------------------------------------
fnc DiskInfo(void) \s0,s1
{
    call AddText(:Store.Path, :Text.HddDevice)
    call DriveNumber(:Xio.DiskSize)
    srl a2, v0, 1                           // sectors to KB
    call InfoSize(0, :Text.DiskSize, a2)
    setreg t0, :Work
    lw t0, :Work.Hdd(t0)
    if (t0 == :Hdd.Empty)
    {
        call InfoText(1, :Text.Unformatted)
        return
    }

    call AddText(:Store.Path, :Text.HddDevice)
    call OpenDriveDir()
    s0 = v0
    if (s0 < 0)
    {
        call InfoText(1, :Text.CannotRead)
        return
    }

    s1 = 0                                  // s1 = partitions

    DiskInfo.next:
        call ReadDriveDir(s0)
        blez v0, :DiskInfo.end
        nop

        beq zero, zero, :DiskInfo.next
        addiu s1, s1, 1

    DiskInfo.end:
        call CloseDriveDir(s0)
        call InfoNumber(1, :Text.PartCount, s1)
        call AddText(:Store.Path, :Text.HddDevice)
        call DriveNumber(:Xio.DiskRest)
        if (v0 >= 0)
        {
            setreg t0, :Store.Entry
            lw a2, $8(t0)
            srl a2, a2, 1
            call InfoSize(2, :Text.NoPart, a2)
        }
}


//------------------------------------------------------------------------------
fnc InfoText(EE a0, EE a1)                              // line, text; returns its end
{
    setreg t0, :Store.Info
    sll t1, a0, 6                           // Info.Line
    addu a0, t0, t1
    call AddText(a0, a1)
}


//------------------------------------------------------------------------------
fnc InfoNumber(EE a0, EE a1, EE a2) \s0                 // line, text, number
{
    s0 = a2
    call InfoText(a0, a1)
    a0 = v0
    call AddNumber(a0, s0)
}


//------------------------------------------------------------------------------
fnc InfoSize(EE a0, EE a1, EE a2) \s0                   // line, text, KB
{
    s0 = a2
    call InfoText(a0, a1)
    a0 = v0
    call AddSpace(a0, s0)
}


//------------------------------------------------------------------------------
// Adds a size: up to 9999 KB, then MB, then GB with one digit behind the point
//------------------------------------------------------------------------------
fnc AddSpace(EE a0, EE a1) \s0,s1                       // where to, KB
{
    s0 = a1
    sltiu t0, s0, 10000
    if (t0 != zero)
    {
        call AddNumber(a0, s0)
        call AddText(v0, :Text.Kb)
        return
    }

    srl s0, s0, 10
    sltiu t0, s0, 1000
    if (t0 != zero)
    {
        call AddNumber(a0, s0)
        call AddText(v0, :Text.Mb)
        return
    }

    andi t0, s0, 1023                       // s1 = tenths
    addiu t1, zero, 10
    mult t0, t1
    mflo t0
    srl s1, t0, 10
    srl s0, s0, 10
    call AddNumber(a0, s0)
    addiu t0, zero, 46                      // .
    sb t0, $0(v0)
    addiu a0, v0, 1
    call AddNumber(a0, s1)
    call AddText(v0, :Text.Gb)
}


//------------------------------------------------------------------------------
// What the media show below a name: a text and its color. Returns 0 for no text.
//------------------------------------------------------------------------------
fnc MediumText(EE a0) \s0                               // one of the Medium numbers
{
    s0 = a0
    call SetColor(:Color.CardText)
    if (s0 < :Medium.Usb)
    {
        setreg t0, :Card
        sll t1, s0, 4
        addu a0, t0, t1
        addiu a0, a0, :Card.Slots
        lw t0, :Slot.State(a0)
        if (t0 == :Slot.Empty)
        {
            return 0
        }

        call SlotText(a0)
        return
    }

    setreg t0, :Work
    lw t1, :Work.Usb(t0)
    lw t2, :Work.UsbFree(t0)
    if (s0 == :Medium.Hdd)
    {
        lw t1, :Work.Hdd(t0)
        lw t2, :Work.HddFree(t0)
        if (t1 == :Hdd.Empty)
        {
            call SetColor(:Color.Red)
            return :Text.Unformatted
        }
    }

    if (s0 >= :Medium.Disc)
    {
        return 0
    }

    if (t1 == zero)
    {
        return 0
    }

    if (t2 == -1)
    {
        return :Text.Checking
    }

    a1 = t2
    call AddSpace(:Card.Line, a1)
    call AddText(v0, :Text.IsFree)
    return :Card.Line
}


//==============================================================================
// Pictures
//==============================================================================

//------------------------------------------------------------------------------
fnc DrawOptions(void) \s0,s1,s2
{
    setreg s0, :Files
    call DrawPlate(330, 182, 168, 156, $80301408)
    for (s1 = 0; s1 < :Option.Count; s1++)
    {
        addiu t0, zero, 28
        mult s1, t0
        mflo s2
        addiu s2, s2, 204                   // middle of the line
        lw t0, :Files.BoxPick(s0)
        if (t0 == s1)
        {
            addiu a1, s2, -13
            call DrawChoice(331, a1, 166)
        }

        call OptionEnabled(s1)
        setreg a0, :Color.Grey
        if (v0 != zero)
        {
            setreg a0, :Color.White
        }

        call SetColor(a0)
        call SetTextSize(78)
        setreg t0, :DrawOptions.names
        sll t1, s1, 2
        addu t0, t0, t1
        lw a0, $0(t0)
        call DrawText(a0, 350, s2)
    }
}

DrawOptions.names:                          // in the order of the Option numbers
    hexcode :Text.Open
    hexcode :Text.Information
    hexcode :Text.Format
    hexcode :Text.NewPart
    hexcode :Text.Remove


//------------------------------------------------------------------------------
fnc DrawFormatBox(void) \s0,s1
{
    call DrawPlate(232, 186, 364, 110, $80301408)
    setreg s0, :Files
    lw a0, :Files.Place(s0)
    setreg s1, :DrawFormatBox.texts
    if (a0 == :Place.Hdd)
    {
        addiu s1, s1, 8
        setreg t0, :Work
        lw t0, :Work.Hdd(t0)
        xori t0, t0, :Hdd.Empty
    }
    else
    {
        setreg t0, :Card
        sll t1, a0, 4
        addu t0, t0, t1
        lw t0, $20(t0)                      // Slot.State
        xori t0, t0, :Slot.Unformatted
    }

    setreg a0, :Text.EraseAsk
    if (t0 == zero)                         // it is not formatted
    {
        addiu s1, s1, 4
        setreg a0, :Text.FormatAsk
    }

    call DrawBoxText(a0, 232)
    lw a0, $0(s1)
    call DrawBoxText(a0, 208)
    lw a0, :Files.BoxPick(s0)
    call DrawAnswers(a0, :Text.Format)
}

DrawFormatBox.texts:
    hexcode :Text.CardAsk
    hexcode :Text.CardNoFormat
    hexcode :Text.DiskAsk
    hexcode :Text.DiskNoFormat


//------------------------------------------------------------------------------
fnc DrawInfoBox(void) \s0,s1
{
    call DrawPlate(232, 186, 364, 110, $80301408)
    call MediumName()
    a0 = v0
    call DrawBoxText(a0, 206)
    for (s0 = 0; s0 < :Info.LineCount; s0++)
    {
        setreg a0, :Store.Info
        sll t0, s0, 6                       // Info.Line
        addu a0, a0, t0
        lbu t0, $0(a0)
        if (t0 != zero)
        {
            addiu t0, zero, 24
            mult s0, t0
            mflo s1
            addiu a1, s1, 238
            call DrawBoxText(a0, a1)
        }
    }
}

string Text.Open "Open"
string Text.Information "Information"
string Text.Remove "Remove Safely"
string Text.CardAsk "Format this memory card?"
string Text.CardNoFormat "The memory card is not formatted"
string Text.DiskAsk "Format the hard disk?"
string Text.DiskNoFormat "The hard disk is not formatted"
string Text.EraseAsk "This erases all files on it"
string Text.FormatAsk "Format it now? This erases all data on it"
string Text.Formatted "Formatting is complete"
string Text.TakeOut "The USB drive can be removed now"
string Text.IsFree " free"
string Text.NoPart "Not partitioned:  "
string Text.FreeSpace "Free space:  "
string Text.ClusterSize "Cluster size:  "
string Text.SaveCount "Saves:  "
string Text.DiskSize "Size:  "
string Text.PartCount "Partitions:  "
string Text.Gb " GB"
