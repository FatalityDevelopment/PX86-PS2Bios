/*******************************************************************************
 Browser - makes and deletes partitions of the hard disk

 First its size is selected: 128 MB, twice as much each time, or all that is free. Then the keyboard
 asks for the name. A partition for files starts with +, so that no name can be one of the system.

 HDD makes pieces of up to a 64th of the disk. A larger partition is a main piece with others behind
 it, and PFS spreads its file system over all of them. Sizes are counted in units of 128 MB, the
 smallest piece there is.
 ******************************************************************************/

define Part.UnitShift       18              // sectors of a unit
define Part.UsualSize       8               // units: 1 GB
define Part.NameLength      30              // with the + it is 31, as many as HDD can keep


//==============================================================================
// Size
//==============================================================================

//------------------------------------------------------------------------------
// Asks the disk how much a partition can have, then the box with the sizes opens
//------------------------------------------------------------------------------
fnc ReadSizes(void) \s0,s1
{
    setreg s0, :Store
    call AddText(:Store.Path, :Text.HddDevice)
    call DriveNumber(:Xio.DiskMax)
    srl s1, v0, :Part.UnitShift
    sw s1, :Store.Max(s0)
    call DriveNumber(:Xio.DiskRest)
    setreg t0, :Store.Entry
    lw t0, $8(t0)
    srl t0, t0, :Part.UnitShift
    sw t0, :Store.Rest(s0)
    if (v0 != zero)
    {
        t0 = 0
    }

    if (s1 == zero)
    {
        t0 = 0
    }

    if (t0 == zero)
    {
        call EndOption(:Text.DriveFull, :Sound.Error)
        return
    }

    addiu t1, zero, :Part.UsualSize
    if (t1 > t0)
    {
        t1 = t0
    }

    sw t1, :Store.Size(s0)
    call WriteSizes()
    call SetBox(:Box.Size)
}


//------------------------------------------------------------------------------
fnc ControlSizeBox(EE a0) \s0,s1                        // pressed
{
    s1 = a0
    setreg s0, :Store
    andi t0, s1, :Button.Circle
    if (t0 != zero)
    {
        call SetBox(:Box.None)
        call PlaySound(:Sound.Back)
        return
    }

    andi t0, s1, $0030                      // Button.Up, Button.Right
    if (t0 != zero)
    {
        call LargerSize()
        return
    }

    andi t0, s1, $00c0                      // Button.Down, Button.Left
    if (t0 != zero)
    {
        call SmallerSize()
        return
    }

    andi t0, s1, :Button.Cross
    if (t0 == zero)
    {
        return
    }

    call SetBox(:Box.None)
    setreg t0, :Files.NewName
    sb zero, $0(t0)
    call OpenKeyboard(:Files.NewName, :Text.PartName, :Part.NameLength)
    setreg t0, :Keys
    addiu t1, zero, :Job.NewPart
    sw t1, :Keys.Job(t0)
}


//------------------------------------------------------------------------------
fnc LargerSize(void)
{
    setreg t0, :Store
    lw t1, :Store.Size(t0)
    lw t2, :Store.Rest(t0)
    if (t1 == t2)
    {
        return
    }

    addiu t3, zero, 1                       // the next in 1, 2, 4 ...

    LargerSize.next:
        slt t4, t1, t3
        beq t4, zero, :LargerSize.next
        sll t3, t3, 1

    srl t3, t3, 1
    if (t3 > t2)
    {
        t3 = t2
    }

    sw t3, :Store.Size(t0)
    call WriteSizes()
    call PlaySound(:Sound.Move)
}


//------------------------------------------------------------------------------
fnc SmallerSize(void)
{
    setreg t0, :Store
    lw t1, :Store.Size(t0)
    if (t1 == 1)
    {
        return
    }

    addiu t3, zero, 1                       // the one before in 1, 2, 4 ...

    SmallerSize.next:
        sll t3, t3, 1
        slt t4, t3, t1
        bne t4, zero, :SmallerSize.next
        nop

    srl t3, t3, 1
    sw t3, :Store.Size(t0)
    call WriteSizes()
    call PlaySound(:Sound.Move)
}


//------------------------------------------------------------------------------
// Writes the lines of the box
//------------------------------------------------------------------------------
fnc WriteSizes(void) \s0
{
    setreg s0, :Store
    lw t0, :Store.Size(s0)
    sll a1, t0, 17                          // in KB
    setreg a0, :Store.Info
    call AddSpace(a0, a1)
    a0 = v0
    lw t0, :Store.Size(s0)
    lw t1, :Store.Rest(s0)
    if (t0 == t1)
    {
        call AddText(a0, :Text.PartAll)
    }

    setreg t0, :Store.Info
    sb zero, $40(t0)
    lw t0, :Store.Rest(s0)
    sll a2, t0, 17
    call InfoSize(2, :Text.FreeSpace, a2)
}


//------------------------------------------------------------------------------
// The size between its arrows, which are grey at the ends, and what the buttons do
//------------------------------------------------------------------------------
fnc DrawSizeBox(void) \s0
{
    setreg s0, :Store
    call DrawPlate(232, 174, 364, 138, $80301408)
    call DrawBoxText(:Text.PartSize, 194)
    call DrawChoice(284, 209, 260)
    call SetColor(:Color.White)
    call SetTextSize(76)
    setfpr f12, $43cf0000                   // 414
    setfpr f13, $435e0000                   // 222
    setfpr f14, $43480000                   // 200
    call DrawTextMiddleFit(:Store.Info, f12, f13, f14)

    lw t0, :Store.Size(s0)
    xori a0, t0, 1
    call SetArrowColor(a0)
    call DrawText(:Text.Less, 294, 222)
    lw t0, :Store.Size(s0)
    lw t1, :Store.Rest(s0)
    xor a0, t0, t1
    call SetArrowColor(a0)
    call DrawText(:Text.More, 522, 222)

    call SetColor(:Color.CardText)
    call SetTextSize(60)
    setfpr f12, $43cf0000                   // 414
    setfpr f13, $43780000                   // 248
    call DrawTextMiddle(:Text.PartArrows, f12, f13)
    setreg a0, :Store.Info
    addiu a0, a0, $80
    setfpr f12, $43cf0000                   // 414
    setfpr f13, $43850000                   // 266
    call DrawTextMiddle(a0, f12, f13)

    call SetTextSize(67)
    setfpr f12, $44110000                   // 580
    setfpr f13, $43920000                   // 292
    call DrawHintAt(:Hint.Circle, :Text.Cancel, f12, f13)
    mov.s f12, f0
    setfpr f13, $43920000                   // 292
    call DrawHintAt(:Hint.Cross, :Text.PartNext, f12, f13)
}


//------------------------------------------------------------------------------
fnc SetArrowColor(EE a0)                                // 0 = it leads nowhere
{
    setreg t0, :Color.Grey
    if (a0 != zero)
    {
        setreg t0, :Color.White
    }

    call SetColor(t0)
    call SetTextSize(76)
}


//==============================================================================
// Job
//==============================================================================

//------------------------------------------------------------------------------
// Makes the partition with the size in Store.Size and the name in Files.NewName
//------------------------------------------------------------------------------
fnc NewPartition(void) \s0
{
    call MakePartition()
    s0 = v0
    setreg t0, :Files                       // the bar is full
    lw t1, :Work.Total(t0)
    sw t1, :Work.Done(t0)
    if (s0 != zero)
    {
        call EndOption(s0, :Sound.Error)
        return
    }

    call EndOption(:Text.PartReady, :Sound.Done)
}


//------------------------------------------------------------------------------
// Returns 0, or a text why it failed. Then the disk is as before.
//------------------------------------------------------------------------------
fnc MakePartition(void) \s0,s1,s2,s3
{
    setreg s0, :Store
    lw s2, :Store.Size(s0)                  // s2 = units that are missing
    setreg t0, :Files
    srl t1, s2, 2                           // the file system counts as a quarter
    addu t1, t1, s2
    addiu t1, t1, 1
    sw t1, :Work.Total(t0)
    call WaitPicture()


    //---------------------------------------------------------------- only a name that is free
    call PartPath()
    call DriveNameCall(:Xio.GetStat, :Store.Entry.Bus, 0)
    if (v0 >= 0)
    {
        return :Text.PartExists
    }

    if (v0 != -2)
    {
        return :Text.NotMade
    }


    //---------------------------------------------------------------- its pieces
    lw s1, :Store.Max(s0)                   // s1 = units of the next piece
    addiu s3, zero, -1                      // s3 = file, as soon as there is one

    MakePartition.next:
        beq s2, zero, :MakePartition.whole
        slt t0, s2, s1

        beq t0, zero, :MakePartition.piece
        nop

        beq zero, zero, :MakePartition.next
        srl s1, s1, 1

    MakePartition.piece:
        call AddPiece(s3, s1)
        addiu t0, zero, -28                 // no room for one of that size
        beq v0, t0, :MakePartition.smaller
        addiu t0, zero, -27                 // HDD puts no more than 65 together

        beq v0, t0, :MakePartition.most
        nop

        bltz v0, :MakePartition.stop
        nop

        if (s3 < 0)
        {
            s3 = v0
        }

        subu s2, s2, s1
        call CountDone(s1)
        call WaitPicture()
        beq zero, zero, :MakePartition.next
        nop

    MakePartition.smaller:
        srl s1, s1, 1
        bne s1, zero, :MakePartition.next
        nop

    // now what is left has no place, or there are too many pieces
    MakePartition.most:                     // that is enough if it should be all
        lw t0, :Store.Size(s0)
        lw t1, :Store.Rest(s0)
        bne t0, t1, :MakePartition.stop
        nop

        bgez s3, :MakePartition.whole
        nop

    MakePartition.stop:                     // it did not become as large as it should
        setreg s1, :Text.NotMade
        bltz s3, :MakePartition.end
        nop

        call DriveFileCall(:Xio.Close, s3, 0, 0)
        beq zero, zero, :MakePartition.drop
        nop


    //---------------------------------------------------------------- its file system
    MakePartition.whole:
        call DriveFileCall(:Xio.Close, s3, 0, 0)
        call PartPath()
        call FormatPart(:Store.Path)
        setreg s1, :Text.NotMade
        bltz v0, :MakePartition.drop
        nop

        beq zero, zero, :MakePartition.end
        addiu s1, zero, 0

    MakePartition.drop:
        call PartPath()
        call DriveNameCall(:Xio.Remove, 0, 0)

    MakePartition.end:
        return s1
}


//------------------------------------------------------------------------------
fnc PartPath(void)                                      // to Store.Path; returns its end
{
    call AddText(:Store.Path, :Text.HddDevice)
    call AddText(v0, :Text.PartMark)
    call AddText(v0, :Files.NewName)
}


//------------------------------------------------------------------------------
// Makes the partition, or gives it another piece. Returns its file, or below 0.
//------------------------------------------------------------------------------
fnc AddPiece(EE a0, EE a1) \s0,s1                       // file, below 0 = there is none; units
{
    s0 = a0
    s1 = a1
    if (s0 < 0)
    {
        call PartPath()
        call AddText(v0, :Text.PartNoPass)
        call PieceSize(v0, s1)
        call AddText(v0, :Text.PartType)
        call DriveNameCall(:Xio.Open, $0202, 0)     // to write, new
        return
    }

    call ClearDriveArgs()
    setreg a0, :Store.Args
    addiu a0, a0, 4
    call PieceSize(a0, s1)
    call PieceCall(s0, :Xio.AddPart, 8)
}


//------------------------------------------------------------------------------
// A command for an open partition: its data is already in Store.Args
//------------------------------------------------------------------------------
fnc PieceCall(EE a0, EE a1, EE a2)                      // file, command, bytes of data
{
    setreg t0, :Store.Args
    sw a0, $0(t0)
    sw a1, $804(t0)
    sw a2, $808(t0)
    call DriveCall(:Xio.Ioctl2, 2080)
}


//------------------------------------------------------------------------------
fnc PieceSize(EE a0, EE a1) \s0                         // where to, units: 128M to 512M, 1G to 32G
{
    setreg s0, :Text.Gigabytes
    srl t0, a1, 3
    if (t0 == zero)
    {
        setreg s0, :Text.Megabytes
        sll t0, a1, 7
    }

    a1 = t0
    call AddNumber(a0, a1)
    call AddText(v0, s0)
}


//==============================================================================
// Deleting
//==============================================================================

//------------------------------------------------------------------------------
fnc AtPartitions(void)                                  // returns 1 if the open list has the partitions
{
    setreg t0, :Files
    lw t1, :Files.Place(t0)
    lw t2, :Files.Depth(t0)
    xori t1, t1, :Place.Hdd
    or t1, t1, t2
    sltiu v0, t1, 1
    setreg t0, :Vars
    lw t0, :Var.Stage(t0)
    if (t0 != :Stage.List)
    {
        v0 = 0
    }
}


//------------------------------------------------------------------------------
// Deletes a partition: first the pieces behind the main one, the last one first, so that the bar
// moves. Returns 0, or a text why it failed. HDD refuses those of the system, too.
//------------------------------------------------------------------------------
fnc DeletePartition(EE a0) \s0,s1,s2                    // name
{
    s0 = a0
    call WaitPicture()
    call ReleaseDisk()
    call AddText(:Store.Path, :Text.HddDevice)
    call AddText(v0, s0)
    call DriveNameCall(:Xio.Open, 2, 0)     // to write
    s1 = v0                                 // s1 = file
    if (s1 < 0)
    {
        return :Text.PartKept
    }

    call ClearDriveArgs()
    call PieceCall(s1, :Xio.PartCount, 0)
    s2 = v0                                 // s2 = pieces that are left
    setreg t0, :Files
    addiu t1, s2, 1
    sw t1, :Work.Total(t0)

    DeletePartition.next:
        blez s2, :DeletePartition.main
        nop

        call ClearDriveArgs()
        call PieceCall(s1, :Xio.DropPart, 0)
        bltz v0, :DeletePartition.main      // Remove finds out why
        nop

        call CountDone(1)
        call WaitPicture()
        beq zero, zero, :DeletePartition.next
        addiu s2, s2, -1

    DeletePartition.main:
        call DriveFileCall(:Xio.Close, s1, 0, 0)
        call DriveNameCall(:Xio.Remove, 0, 0)
        if (v0 < 0)
        {
            return :Text.PartKept
        }

        return 0
}

string Text.PartKept "The partition cannot be deleted"
string Text.NewPart "New Partition"
string Text.PartName "Name of the partition"
string Text.PartSize "Size of the new partition"
string Text.PartArrows "Left and Right change the size"
string Text.PartNext "Accept"
string Text.PartAll "  (all of it)"
string Text.PartReady "The partition is ready"
string Text.PartExists "There is a partition with that name"
string Text.NotMade "The partition cannot be created"
string Text.PartMark "+"
string Text.PartNoPass ",,,"
string Text.PartType ",PFS"
string Text.Gigabytes "G"
string Text.Megabytes "M"
