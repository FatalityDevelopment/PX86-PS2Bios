/*******************************************************************************
 Browser - lists, copies and deletes files. All of it runs in the background, see Work.cds.

 A memory card, the host, a stick and the hard disk take paths, a disc (ISO 9660) the first sector of a file. All entries
 have the form of Card.GetList; those of a disc have their first sector at File.Block.

 Many consoles cannot give a file another name: then it is copied to the new name, and the
 original is deleted.

 To copy or delete, CollectTree first lists everything that belongs to an entry, folders
 before what is in them. Nothing is written before all of it is known to fit. A copy that fails
 or is stopped takes away what it made, and the original goes only after a whole copy.

 Functions that can fail return 0, or a text that says why.
 ******************************************************************************/

define Node.Parent          $40             // row of Work.Nodes: an entry, then the number of its
define Node.Depth           $44             // folder or -1, and how deep it is
define Node.Most            2048
define Node.Deepest         7

define File.Block           $1c             // first sector on a disc

define Chunk.Size           $8000           // bytes that are copied at once


//==============================================================================
// Jobs
//==============================================================================

//------------------------------------------------------------------------------
// Reads the folder that is open in Files & Storage
//------------------------------------------------------------------------------
fnc ListPlace(void) \s0
{
    setreg t0, :Files.Dots                  // the lists fill in the dates
    sq zero, $00(t0)
    sq zero, $10(t0)
    sq zero, $40(t0)
    sq zero, $50(t0)
    setreg s0, :Files
    lw t0, :Files.Place(s0)
    if (t0 == :Place.Disc)
    {
        lw t0, :Files.Depth(s0)
        if (t0 == zero)
        {
            call OpenDisc()
            bne v0, zero, :ListPlace.failed
            nop

            setreg t0, :Files.Dirs          // its first folder
            setreg t1, :Work.Entry
            lw t2, :File.Block(t1)
            sw t2, :Dir.Block(t0)
            lw t2, :File.Size(t1)
            sw t2, :Dir.Size(t0)
            lw t2, :Work.Disc(s0)
            sw t2, :Files.Disc(s0)
        }

        setreg t0, :Files.Dirs
        lw t1, :Files.Depth(s0)
        sll t1, t1, 4
        addu t0, t0, t1
        lw a0, :Dir.Block(t0)
        lw a1, :Dir.Size(t0)
        call ListDisc(a0, a1, :Files.List)
    }
    else
    {
        lw a0, :Files.Place(s0)
        call ListCard(a0, :Files.Path, :Files.List)
    }

    if (v0 < 0)
    {
        setreg v0, :Text.CannotRead
        beq zero, zero, :ListPlace.failed
        nop
    }

    addiu v0, v0, 2
    sw v0, :Files.Count(s0)
    setreg t0, :Files.Dots
    ori t1, zero, $8427                     // folders
    sh t1, :File.Attributes(t0)
    sh t1, $54(t0)
    addiu t1, zero, 46                      // .
    sw t1, :File.Name(t0)
    addiu t1, zero, $2e2e                   // ..
    sw t1, $60(t0)
    addiu t0, zero, :Files.Ready
    sw t0, :Files.State(s0)
    return

    ListPlace.failed:
        sw v0, :Files.Error(s0)
        sw zero, :Files.Count(s0)
        addiu t0, zero, :Files.Failed
        sw t0, :Files.State(s0)
}


//------------------------------------------------------------------------------
// Copies the entry in Clip.Entry to the open folder, which is not on a disc. After Cut it also
// deletes the original.
//------------------------------------------------------------------------------
fnc PasteEntry(void) \s0,s1,s2,s6
{
    setreg s0, :Files
    lw s1, :Clip.Place(s0)                  // s1 = from, s2 = to
    lw s2, :Files.Place(s0)
    s6 = 0                                  // s6 = why it failed


    //---------------------------------------------------------------- does it make sense?
    if (s1 == s2)
    {
        call SameText(:Clip.Path, :Files.Path)
        setreg s6, :Text.SameFolder
        bne v0, zero, :PasteEntry.end
        nop

        call AddText(:Work.Path, :Clip.Path)
        addiu t0, zero, 47                  // /
        sb t0, $0(v0)
        addiu a0, v0, 1
        setreg a1, :Clip.Entry
        addiu a1, a1, :File.Name
        call AddText(a0, a1)
        call PathInside(:Files.Path, :Work.Path)
        setreg s6, :Text.Inside
        bne v0, zero, :PasteEntry.end
        nop
    }

    if (s1 == :Place.Disc)
    {
        call OpenDisc()
        s6 = v0
        bne s6, zero, :PasteEntry.end
        lw t0, :Work.Disc(s0)

        lw t1, :Clip.Disc(s0)
        setreg s6, :Text.OtherDisc
        bne t0, t1, :PasteEntry.end
        nop
    }

    if (s1 != :Place.Disc)                  // the card may be another one by now, and the file
    {                                       // may have been replaced
        lw a1, :Clip.Changes(s0)
        call SameCard(s1, a1)
        s6 = v0
        call ChangedText(s1)
        t0 = s6
        s6 = v0
        beq t0, zero, :PasteEntry.end
        nop

        call AddText(:Work.Path, :Clip.Path)
        addiu t0, zero, 47
        sb t0, $0(v0)
        addiu a0, v0, 1
        setreg a1, :Clip.Entry
        addiu a1, a1, :File.Name
        call AddText(a0, a1)
        call CardList(s1, :Work.Path, :Work.List, 1)
        setreg s6, :Text.CannotRead
        blez v0, :PasteEntry.end
        nop

        setreg t0, :Work.List
        setreg t1, :Clip.Entry
        lq t2, $00(t0)                      // dates, size and attributes; the name is the same
        lq t3, $10(t0)
        sq t2, $00(t1)
        sq t3, $10(t1)
    }

    call AddText(:Work.Path, :Files.Path)
    addiu t0, zero, 47
    sb t0, $0(v0)
    addiu a0, v0, 1
    setreg a1, :Clip.Entry
    addiu a1, a1, :File.Name
    call AddText(a0, a1)
    call CardList(s2, :Work.Path, :Work.List, 1)
    setreg s6, :Text.Exists
    bgtz v0, :PasteEntry.end
    nop


    //---------------------------------------------------------------- does it fit?
    call CollectTree(s1, :Clip.Path, :Clip.Entry)
    s6 = v0
    bne s6, zero, :PasteEntry.end
    lw t0, :Clip.State(s0)

    if (t0 == :Clip.Cut)
    {
        call FindProtected()
        s6 = v0
        bne s6, zero, :PasteEntry.end
        nop
    }

    call TreeFits(s2)
    s6 = v0
    bne s6, zero, :PasteEntry.end
    nop


    //---------------------------------------------------------------- copy
    sw s1, :Work.From(s0)
    setreg t0, :Clip.Path
    sw t0, :Work.FromPath(s0)
    sw zero, :Work.OldName(s0)
    addiu a0, zero, :Info.All
    if (s1 >= :Place.Disc)                  // the host has no attributes of a card either
    {
        addiu a0, zero, :Info.Dates
    }

    call CopyNodes(a0)
    s6 = v0
    bne s6, zero, :PasteEntry.written
    nop


    //---------------------------------------------------------------- the original
    lw t0, :Clip.State(s0)
    if (t0 == :Clip.Cut)
    {
        sw zero, :Clip.State(s0)
        lw a1, :Clip.Changes(s0)
        call SameCard(s1, a1)
        setreg s6, :Text.StillThere
        if (v0 != zero)
        {
            call DeleteNodes(s1, :Clip.Path)
            if (v0 == zero)
            {
                s6 = 0
            }
        }

        call ForgetSlot(s1)
    }

    PasteEntry.written:
        call ForgetSlot(s2)

    PasteEntry.end:
        call EndJob(s6)
        lw t0, :Clip.State(s0)
        if (t0 != :Clip.Once)
        {
            return
        }

        sw zero, :Clip.State(s0)
        if (s6 == zero)
        {
            setreg t0, :Text.Copied
            sw t0, :Files.Message(s0)
            addiu t0, zero, :Box.Message
            sw t0, :Files.Box(s0)
        }
}


//------------------------------------------------------------------------------
// Deletes the selected entry
//------------------------------------------------------------------------------
fnc DeleteEntry(void) \s0,s1
{
    setreg s0, :Files
    lw a0, :Files.Place(s0)
    lw a1, :Files.Changes(s0)
    call SameCard(a0, a1)
    s1 = v0
    lw a0, :Files.Place(s0)
    call ChangedText(a0)
    t0 = s1
    s1 = v0
    beq t0, zero, :DeleteEntry.end
    nop

    call AtPartitions()
    if (v0 != zero)
    {
        call PickedFile()
        addiu a0, v0, :File.Name
        call DeletePartition(a0)
        s1 = v0
        goto :DeleteEntry.end
    }

    call PickedFile()
    daddu a2, v0, zero
    lw a0, :Files.Place(s0)
    call CollectTree(a0, :Files.Path, a2)
    s1 = v0
    bne s1, zero, :DeleteEntry.end
    nop

    call FindProtected()
    s1 = v0
    bne s1, zero, :DeleteEntry.end
    nop

    lw a0, :Files.Place(s0)
    call DeleteNodes(a0, :Files.Path)
    s1 = v0
    lw a0, :Files.Place(s0)
    call ForgetSlot(a0)

    DeleteEntry.end:
        call EndJob(s1)
}


//------------------------------------------------------------------------------
// Gives the selected entry the name in Files.NewName
//------------------------------------------------------------------------------
fnc RenameEntry(void) \s0,s1,s2
{
    setreg s0, :Files
    lw a0, :Files.Place(s0)
    lw a1, :Files.Changes(s0)
    call SameCard(a0, a1)
    s1 = v0
    lw a0, :Files.Place(s0)
    call ChangedText(a0)
    t0 = s1
    s1 = v0                                 // s1 = why it failed
    beq t0, zero, :RenameEntry.end
    nop

    call PickedFile()
    addiu s2, v0, :File.Name                // s2 = the old name
    call SameText(s2, :Files.NewName)
    s1 = 0
    bne v0, zero, :RenameEntry.end
    nop

    call SameText(:Files.NewName, :Text.Dot)
    setreg s1, :Text.BadName
    bne v0, zero, :RenameEntry.end
    nop

    call SameText(:Files.NewName, :Text.Dots)
    bne v0, zero, :RenameEntry.end
    nop

    call EntryPath(:Files.Path, :Files.NewName)
    lw a0, :Files.Place(s0)
    call CardList(a0, :Work.Path, :Work.List, 1)
    setreg s1, :Text.Exists
    bgtz v0, :RenameEntry.end
    nop


    //---------------------------------------------------------------- what Paste would bring
    lw t0, :Clip.Place(s0)
    lw t1, :Files.Place(s0)
    if (t0 == t1)
    {
        call EntryPath(:Files.Path, s2)
        call AddText(:Work.Path2, :Work.Path)
        setreg a1, :Clip.Entry
        addiu a1, a1, :File.Name
        call EntryPath(:Clip.Path, a1)
        call PathInside(:Work.Path, :Work.Path2)
        if (v0 != zero)                     // it is not there any more
        {
            sw zero, :Clip.State(s0)
        }
    }


    //---------------------------------------------------------------- the name
    call EntryPath(:Files.Path, s2)
    lw a0, :Files.Place(s0)
    call CardRename(a0, :Work.Path, :Files.NewName)
    call EntryPath(:Files.Path, :Files.NewName)
    lw a0, :Files.Place(s0)
    call CardList(a0, :Work.Path, :Work.List, 1)
    s1 = 0
    if (v0 <= 0)                            // many consoles leave the name as it was
    {
        call MoveToName(s2)
        s1 = v0
    }

    lw a0, :Files.Place(s0)
    call ForgetSlot(a0)

    RenameEntry.end:
        call EndJob(s1)
        if (s1 == zero)
        {
            call PickName(:Files.NewName)
        }
}


//------------------------------------------------------------------------------
// Copies an entry of the open folder to the name in Files.NewName, then deletes the original
//------------------------------------------------------------------------------
fnc MoveToName(EE a0) \s0,s1                            // its old name
{
    s1 = a0
    setreg s0, :Files
    call PickedFile()
    daddu a2, v0, zero
    lw a0, :Files.Place(s0)
    call CollectTree(a0, :Files.Path, a2)
    if (v0 != zero)
    {
        return
    }

    call FindProtected()
    if (v0 != zero)
    {
        return
    }

    lw a0, :Files.Place(s0)
    call TreeFits(a0)
    if (v0 != zero)
    {
        return
    }

    setreg a0, :Work.Nodes                  // the first node gets the new name
    addiu a0, a0, :File.Name
    call AddText(a0, :Files.NewName)
    lw t0, :Files.Place(s0)
    sw t0, :Work.From(s0)
    setreg t0, :Files.Path
    sw t0, :Work.FromPath(s0)
    sw s1, :Work.OldName(s0)
    call CopyNodes(:Info.All)
    if (v0 != zero)
    {
        return
    }

    lw a0, :Files.Place(s0)
    lw a1, :Files.Changes(s0)
    call SameCard(a0, a1)
    if (v0 == zero)
    {
        return :Text.StillThere
    }

    sw s1, :Work.Root(s0)
    lw a0, :Files.Place(s0)
    call DeleteNodes(a0, :Files.Path)
    sw zero, :Work.Root(s0)
    if (v0 != zero)
    {
        return :Text.StillThere
    }
}


//------------------------------------------------------------------------------
// Selects the entry with that name
//------------------------------------------------------------------------------
fnc PickName(EE a0) \s0,s1,s2,s3
{
    s0 = a0
    setreg s1, :Files
    lw s2, :Files.Count(s1)
    setreg s3, :Files.Dots
    addiu s3, s3, :File.Name

    PickName.next:
        addiu s2, s2, -1
        if (s2 < 0)
        {
            return
        }

        sll t0, s2, 6
        addu a0, s3, t0
        call SameText(a0, s0)
        beq v0, zero, :PickName.next
        nop

    sw s2, :Files.Pick(s1)
    call KeepPick()
}


//------------------------------------------------------------------------------
fnc EntryPath(EE a0, EE a1) \s0                         // folder, name; writes it to Work.Path
{
    s0 = a1
    daddu a1, a0, zero
    call AddText(:Work.Path, a1)
    addiu t0, zero, 47                      // /
    sb t0, $0(v0)
    addiu a0, v0, 1
    call AddText(a0, s0)
}


//------------------------------------------------------------------------------
// Returns 1 if a slot still has the card that it had at that count of changes. Asks the card:
// Card.cds only does once in a while.
//------------------------------------------------------------------------------
fnc SameCard(EE a0, EE a1) \s0,s1                       // slot, count
{
    if (a0 >= :Place.Usb)
    {
        call SameDrive(a0, a1)
        return
    }

    s0 = a0
    s1 = a1
    call CardFree(s0)
    if (v0 < 0)
    {
        return 0
    }

    call CardChanges(s0)
    xor v0, v0, s1
    sltiu v0, v0, 1
}


//------------------------------------------------------------------------------
fnc ChangedText(EE a0)                                  // place; what to say if SameCard returns 0
{
    setreg v0, :Text.OtherCard
    if (a0 >= :Place.Usb)
    {
        setreg v0, :Text.OtherDrive
    }
}


//------------------------------------------------------------------------------
// Shows the folder as it is now, and the text if something failed
//------------------------------------------------------------------------------
fnc EndJob(EE a0) \s0,s1                                // text or 0
{
    s0 = a0
    setreg s1, :Files
    sw s0, :Files.Message(s1)
    call ListPlace()
    call KeepPick()
    addiu t0, zero, :Box.Message
    addiu a0, zero, :Sound.Error
    if (s0 == zero)
    {
        addiu t0, zero, :Box.None
        addiu a0, zero, :Sound.Done
        lw t1, :Work.Stop(s1)
        if (t1 != zero)
        {
            addiu a0, zero, :Sound.Back
        }
    }

    sw t0, :Files.Box(s1)
    call PlaySound(a0)
}


//==============================================================================
// Trees
//==============================================================================

//------------------------------------------------------------------------------
fnc NodeAt(EE a0)                                       // number; returns its row
{
    setreg v0, :Work.Nodes
    sll t0, a0, 6                           // 80 bytes
    addu v0, v0, t0
    sll t0, a0, 4
    addu v0, v0, t0
}


//------------------------------------------------------------------------------
// Puts an entry and everything in it into Work.Nodes. Work.Total is what it takes on a card.
//------------------------------------------------------------------------------
fnc CollectTree(EE a0, EE a1, EE a2) \s0,s1,s2,s3,s4,s5
{                                                       // place, path of its folder, entry
    s0 = a0
    s1 = a1
    setreg s2, :Files
    sw zero, :Work.Count(s2)
    sw zero, :Work.Total(s2)
    sw zero, :Work.Done(s2)
    daddu a0, a2, zero
    call AddNode(a0, -1, 0)
    s3 = 0                                  // s3 = node whose content is next

    CollectTree.next:
        lw t0, :Work.Count(s2)
        if (s3 >= t0)
        {
            return 0
        }

        lw t0, :Work.Stop(s2)
        if (t0 != zero)
        {
            return :Text.Stopped
        }

        call NodeAt(s3)
        s4 = v0
        lhu t0, :File.Attributes(s4)
        andi t0, t0, $20
        beq t0, zero, :CollectTree.done
        nop

        if (s0 == :Place.Disc)
        {
            lw a0, :File.Block(s4)
            lw a1, :File.Size(s4)
            call ListDisc(a0, a1, :Work.List)
        }
        else
        {
            call NodePath(:Work.Path, s1, s3)
            call ListCard(s0, :Work.Path, :Work.List)
        }

        s5 = v0
        if (s5 < 0)
        {
            return :Text.CannotRead
        }

        lw t0, :Work.Count(s2)
        addu t0, t0, s5
        if (t0 > :Node.Most)
        {
            return :Text.TooMany
        }

        lw t0, :Node.Depth(s4)
        if (t0 >= :Node.Deepest)
        {
            if (s5 != zero)
            {
                return :Text.TooDeep
            }
        }

        lw t0, :Node.Depth(s4)
        addiu t0, t0, 1
        s4 = t0
        setreg t9, :Work.List

    CollectTree.entry:
        blez s5, :CollectTree.done
        addiu s5, s5, -1

        daddu a0, t9, zero
        call AddNode(a0, s3, s4)
        beq zero, zero, :CollectTree.entry
        addiu t9, t9, 64

    CollectTree.done:
        beq zero, zero, :CollectTree.next
        addiu s3, s3, 1
}


//------------------------------------------------------------------------------
// Changes only t0 to t3 and v0
//------------------------------------------------------------------------------
fnc AddNode(EE a0, EE a1, EE a2)                        // entry, its folder's number, depth
{
    setreg t3, :Files
    lw t0, :Work.Count(t3)
    addiu t1, t0, 1
    sw t1, :Work.Count(t3)
    setreg v0, :Work.Nodes
    sll t1, t0, 6
    addu v0, v0, t1
    sll t1, t0, 4
    addu v0, v0, t1
    lq t0, $00(a0)
    lq t1, $10(a0)
    sq t0, $00(v0)
    sq t1, $10(v0)
    lq t0, $20(a0)
    lq t1, $30(a0)
    sq t0, $20(v0)
    sq t1, $30(v0)
    sw a1, :Node.Parent(v0)
    sw a2, :Node.Depth(v0)

    lhu t0, :File.Attributes(v0)
    andi t0, t0, $20
    addiu t1, zero, 1                       // a folder starts with a KB
    if (t0 == zero)
    {
        lw t1, :File.Size(v0)
        srl t2, t1, 10
        andi t1, t1, 1023
        sltu t1, zero, t1
        addu t1, t1, t2
    }

    lw t0, :Work.Total(t3)
    addu t0, t0, t1
    sw t0, :Work.Total(t3)
}


//------------------------------------------------------------------------------
// Writes the path of a node. Returns its end.
//------------------------------------------------------------------------------
fnc NodePath(EE a0, EE a1, EE a2) \s0                   // where to, path of the first one's folder,
{                                                       // number
    s0 = a2
    call AddText(a0, a1)
    call AddNodePath(v0, s0)
}


//------------------------------------------------------------------------------
fnc AddNodePath(EE a0, EE a1) \s0,s1                    // where to, number
{
    s0 = a0
    call NodeAt(a1)
    s1 = v0
    lw a1, :Node.Parent(s1)
    if (a1 >= 0)                            // its folder first
    {
        call AddNodePath(s0, a1)
        s0 = v0
    }

    addiu t0, zero, 47                      // /
    sb t0, $0(s0)
    addiu a0, s0, 1
    addiu a1, s1, :File.Name
    lw t0, :Node.Parent(s1)
    if (t0 < 0)
    {
        setreg t0, :Files
        lw t0, :Work.Root(t0)
        if (t0 != zero)
        {
            a1 = t0
        }
    }

    call AddText(a0, a1)
}


//------------------------------------------------------------------------------
// A card refuses to delete what is protected: look before anything is gone
//------------------------------------------------------------------------------
fnc FindProtected(void)
{
    setreg t0, :Files
    lw t0, :Work.Count(t0)
    setreg t1, :Work.Nodes

    FindProtected.next:
        lhu t2, :File.Attributes(t1)
        andi t2, t2, 2
        bne t2, zero, :FindProtected.more
        addiu t0, t0, -1

        return :Text.Protected

    FindProtected.more:
        bne t0, zero, :FindProtected.next
        addiu t1, t1, 80

    return 0
}


//------------------------------------------------------------------------------
// Returns 0 if there is room for the nodes in a place, or a text
//------------------------------------------------------------------------------
fnc TreeFits(EE a0) \s0                                 // place
{
    s0 = a0
    call CardFree(s0)
    if (v0 < 0)
    {
        return :Text.CannotRead
    }

    setreg t2, :Files
    lw t0, :Work.Total(t2)
    lw t1, :Work.Count(t2)
    if (s0 >= :Place.Usb)                   // the end of each file takes a whole zone
    {
        setreg t3, :Store
        lw t3, :Store.Zone(t3)
        addiu t1, t1, 1
        mult t1, t3
        mflo t1
        addu t0, t0, t1
        sltu t0, v0, t0
        if (t0 != zero)
        {
            return :Text.DriveFull
        }

        return 0
    }

    srl t1, t1, 1                           // two names take a KB
    addu t0, t0, t1
    addiu t0, t0, 2
    sltu t0, v0, t0
    if (t0 != zero)
    {
        return :Text.Full
    }

    return 0
}


//------------------------------------------------------------------------------
// Deletes the nodes, the last one first, so each folder is empty by then
//------------------------------------------------------------------------------
fnc DeleteNodes(EE a0, EE a1) \s0,s1,s2,s3              // slot, path of the first one's folder
{
    s0 = a0
    s1 = a1
    setreg s2, :Files
    lw s3, :Work.Count(s2)
    sw s3, :Work.Total(s2)
    sw zero, :Work.Done(s2)

    DeleteNodes.next:
        addiu s3, s3, -1
        if (s3 < 0)
        {
            return 0
        }

        call NodePath(:Work.Path, s1, s3)
        call CardDelete(s0, :Work.Path)
        if (v0 < 0)
        {
            return :Text.CannotDelete
        }

        lw t0, :Work.Done(s2)
        addiu t0, t0, 1
        beq zero, zero, :DeleteNodes.next
        sw t0, :Work.Done(s2)
}


//==============================================================================
// Copying
//==============================================================================

//------------------------------------------------------------------------------
// Copies all nodes from Work.From to the open folder. If that fails it takes back what it made.
// Returns 0, or a text.
//------------------------------------------------------------------------------
fnc CopyNodes(EE a0) \s0,s1,s2                          // what to set, Info.Dates or Info.All
{
    s2 = a0
    setreg s0, :Files
    sw zero, :Work.Made(s0)
    for (s1 = 0; s1 < :Node.Most; s1++)
    {
        lw t0, :Work.Count(s0)
        if (s1 >= t0)
        {
            break
        }

        call CopyNode(s1)
        if (v0 != zero)
        {
            s2 = v0
            lw t0, :Work.Made(s0)
            sw t0, :Work.Count(s0)
            if (t0 != zero)
            {
                lw a0, :Files.Place(s0)
                call DeleteNodes(a0, :Files.Path)
            }

            return s2
        }
    }

    CopyNodes.dates:                        // from the inside out: a new file changes that of
        addiu s1, s1, -1                    // its folder
        if (s1 < 0)
        {
            return 0
        }

        call NodePath(:Work.Path, :Files.Path, s1)
        call NodeAt(s1)
        daddu a3, v0, zero
        lw a0, :Files.Place(s0)
        call CardSetInfo(a0, :Work.Path, s2, a3)
        beq zero, zero, :CopyNodes.dates
        nop
}


//------------------------------------------------------------------------------
// From Work.From to Files.Place
//------------------------------------------------------------------------------
fnc CopyNode(EE a0) \s0,s1,s2,s3,s4,s5,s6,s7            // number
{
    s1 = a0
    setreg s0, :Files
    call NodeAt(s1)
    s2 = v0                                 // s2 = node
    call KeepHostName(s1)
    call KeepDriveName(s1)
    call NodePath(:Work.Path, :Files.Path, s1)
    lw a0, :Files.Place(s0)
    lhu t0, :File.Attributes(s2)
    andi t0, t0, $20
    if (t0 != zero)
    {
        call CardOpen(a0, :Work.Path, :Open.Folder)
        if (v0 != zero)
        {
            goto :CopyNode.noWrite
        }

        addiu t0, s1, 1
        sw t0, :Work.Made(s0)
        call CountDone(1)
        return 0
    }

    call CardOpen(a0, :Work.Path, :Open.New)
    s3 = v0                                 // s3 = new file
    if (s3 < 0)
    {
        goto :CopyNode.noWrite
    }

    addiu t0, s1, 1
    sw t0, :Work.Made(s0)
    s4 = -1                                 // s4 = original
    s7 = 0                                  // s7 = why it failed
    lw t0, :Work.From(s0)
    if (t0 != :Place.Disc)
    {
        lw t0, :Work.OldName(s0)
        sw t0, :Work.Root(s0)
        lw a1, :Work.FromPath(s0)
        call NodePath(:Work.Path, a1, s1)
        sw zero, :Work.Root(s0)
        lw a0, :Work.From(s0)
        call CardOpen(a0, :Work.Path, :Open.Read)
        s4 = v0
        setreg s7, :Text.CannotRead
        bltz s4, :CopyNode.close
        nop

        s7 = 0
    }

    lw s5, :File.Size(s2)                   // s5 = bytes to go
    if (s5 == -1)                           // 4 GB or more
    {
        setreg s7, :Text.CannotRead
        goto :CopyNode.close
    }

    lw s6, :File.Block(s2)                  // s6 = next sector

    CopyNode.next:
        beq s5, zero, :CopyNode.close
        lw t0, :Work.Stop(s0)

        setreg s7, :Text.Stopped
        bne t0, zero, :CopyNode.close
        nop

        daddu s2, s5, zero                  // s2 = bytes of this part
        ori t0, zero, :Chunk.Size
        sltu t1, t0, s2
        if (t1 != zero)
        {
            s2 = t0
        }

        if (s4 < 0)
        {
            addiu t0, s2, 2047
            srl a1, t0, 11
            call ReadDisc(s6, a1, :Work.Buffer)
            addiu s6, s6, 16                // sectors in Chunk.Size
            setreg s7, :Text.CannotRead
            beq v0, zero, :CopyNode.close
            nop
        }
        else
        {
            call CardReadAll(s4, :Work.Buffer, s2)
            setreg s7, :Text.CannotRead
            beq v0, zero, :CopyNode.close
            nop
        }

        call CardWrite(s3, :Work.Buffer, s2)
        setreg s7, :Text.CannotWrite
        bne v0, s2, :CopyNode.close
        nop

        s7 = 0
        subu s5, s5, s2
        addiu t0, s2, 1023
        srl a0, t0, 10
        call CountDone(a0)
        beq zero, zero, :CopyNode.next
        nop

    CopyNode.close:
        if (s4 >= 0)
        {
            call CardClose(s4)
        }

        call CardClose(s3)                  // writes what is left
        if (v0 < 0)
        {
            setreg s7, :Text.CannotWrite
        }

        return s7

    CopyNode.noWrite:
        return :Text.CannotWrite
}


//------------------------------------------------------------------------------
// Reads a part of a file that is not at its end, so CardRead must not take more than asked
// for. Returns 0 if it does not come.
//------------------------------------------------------------------------------
fnc CardReadAll(EE a0, EE a1, EE a2) \s0                // file, where to, bytes
{
    s0 = a2
    addiu a2, a2, -32                       // it rounds up by at least that
    ori t0, zero, :Chunk.Size
    if (s0 != t0)                           // the last part: anything up to 48 more is not there
    {
        a2 = s0
    }

    call CardRead(a0, a1, a2)
    xor v0, v0, s0
    sltiu v0, v0, 1
}


//------------------------------------------------------------------------------
fnc CountDone(EE a0)                                    // KB
{
    setreg t0, :Files
    lw t1, :Work.Done(t0)
    addu t1, t1, a0
    sw t1, :Work.Done(t0)
}


//==============================================================================
// Lists
//==============================================================================

//------------------------------------------------------------------------------
// Lists a folder of a card or the host without . and .. (for Files.List they go to Files.Dots). Returns
// how many entries, or below 0.
//------------------------------------------------------------------------------
fnc ListCard(EE a0, EE a1, EE a2) \s0,s1                // slot, path, where to
{
    s0 = a0
    s1 = a2
    if (a0 >= :Place.Usb)
    {
        call ListDrive(a0, a1, a2)
        return
    }

    if (a0 == :Place.Host)
    {
        call ListHost(a1, a2)
        return
    }

    call AddText(:Work.Path2, a1)
    call AddText(v0, :Text.Everything)
    call CardList(s0, :Work.Path2, s1, 2048)
    if (v0 <= 0)
    {
        return
    }

    daddu t9, v0, zero
    daddu t0, s1, zero                      // from
    daddu t1, s1, zero                      // to
    v0 = 0

    ListCard.next:
        lbu t2, :File.Name(t0)
        addiu t3, zero, 46                  // .
        bne t2, t3, :ListCard.keep
        lbu t2, $21(t0)

        beq t2, zero, :ListCard.dots
        nop

        bne t2, t3, :ListCard.keep
        lbu t2, $22(t0)

        beq t2, zero, :ListCard.dots
        nop

    ListCard.keep:
        lq t2, $00(t0)
        lq t3, $10(t0)
        lq t4, $20(t0)
        lq t5, $30(t0)
        sq t2, $00(t1)
        sq t3, $10(t1)
        sq t4, $20(t1)
        sq t5, $30(t1)
        sb zero, $3f(t1)
        addiu t1, t1, 64
        addiu v0, v0, 1
        beq zero, zero, :ListCard.skip
        nop

    ListCard.dots:                          // the date
        setreg t3, :Files.List
        bne s1, t3, :ListCard.skip
        lbu t2, $21(t0)

        setreg t3, :Files.Dots
        sltu t2, zero, t2                   // 1 for ..
        sll t2, t2, 6
        addu t3, t3, t2
        lq t2, $00(t0)
        sq t2, $00(t3)

    ListCard.skip:
        addiu t9, t9, -1
        bne t9, zero, :ListCard.next
        addiu t0, t0, 64
}


//------------------------------------------------------------------------------
// Lists a folder of the disc. Returns how many entries, or below 0.
//------------------------------------------------------------------------------
fnc ListDisc(EE a0, EE a1, EE a2) \s0,s1,s2,s3,s4,s5    // first sector, bytes, where to
{
    s0 = a0
    addiu t0, a1, 2047
    srl s1, t0, 11                          // s1 = sectors to go
    s2 = a2
    s3 = 0                                  // s3 = entries

    ListDisc.sector:
        if (s1 == zero)
        {
            return s3
        }

        call ReadDisc(s0, 1, :Work.Buffer)
        if (v0 == zero)
        {
            return -1
        }

        addiu s0, s0, 1
        addiu s1, s1, -1
        setreg s4, :Work.Buffer
        addiu s5, s4, 2048

    ListDisc.entry:
        sltu t0, s4, s5
        beq t0, zero, :ListDisc.sector
        lbu t0, :Entry.Length(s4)

        beq t0, zero, :ListDisc.sector      // the rest of the sector is empty
        lbu t1, $20(s4)                     // length of the name

        if (t1 == 1)                        // the folder itself and the one above
        {
            lbu t1, :Entry.Name(s4)
            sltiu t1, t1, 2
            bne t1, zero, :ListDisc.more
            nop
        }

        if (s3 >= 2048)
        {
            return s3
        }

        call TakeDiscEntry(s4, s2)
        addiu s2, s2, 64
        addiu s3, s3, 1

    ListDisc.more:
        lbu t0, :Entry.Length(s4)
        beq zero, zero, :ListDisc.entry
        addu s4, s4, t0
}


//------------------------------------------------------------------------------
fnc TakeDiscEntry(EE a0, EE a1) \s0,s1                  // entry on the disc, where to
{
    s0 = a0
    s1 = a1
    sq zero, $00(s1)
    sq zero, $10(s1)
    sq zero, $20(s1)
    sq zero, $30(s1)
    addiu a0, s0, :Entry.Block
    call LoadWord(a0)
    sw v0, :File.Block(s1)
    addiu a0, s0, :Entry.Size
    call LoadWord(a0)
    sw v0, :File.Size(s1)
    ori t0, zero, $8497                     // a file
    lbu t1, $19(s0)
    andi t1, t1, 2
    if (t1 != zero)
    {
        ori t0, zero, $8427                 // a folder
    }

    sh t0, :File.Attributes(s1)

    lbu t0, $12(s0)                         // year from 1900, month, day, hour, minute, second
    addiu t0, t0, 1900
    sh t0, $e(s1)
    lbu t0, $13(s0)
    sb t0, $d(s1)
    lbu t0, $14(s0)
    sb t0, $c(s1)
    lbu t0, $15(s0)
    sb t0, $b(s1)
    lbu t0, $16(s0)
    sb t0, $a(s1)
    lbu t0, $17(s0)
    sb t0, $9(s1)
    ld t0, $8(s1)
    sd t0, $0(s1)

    lbu t0, $20(s0)                         // the name, without its version
    addiu t1, s0, :Entry.Name
    addiu t2, s1, :File.Name
    addiu t3, zero, 31

    TakeDiscEntry.name:
        beq t0, zero, :TakeDiscEntry.end
        addiu t0, t0, -1

        beq t3, zero, :TakeDiscEntry.end
        addiu t3, t3, -1

        lbu t4, $0(t1)
        addiu t5, zero, 59                  // ;
        beq t4, t5, :TakeDiscEntry.end
        addiu t1, t1, 1

        sb t4, $0(t2)
        beq zero, zero, :TakeDiscEntry.name
        addiu t2, t2, 1

    TakeDiscEntry.end:
        lbu t4, -$1(t2)
        if (t4 == 46)                       // a name without an ending has a dot there
        {
            sb zero, -$1(t2)
        }
}


//==============================================================================
// Disc
//==============================================================================

//------------------------------------------------------------------------------
// Finds the first folder of the disc: puts it into Work.Entry, and a number that another disc
// would not have into Work.Disc. Returns 0, or a text.
//------------------------------------------------------------------------------
fnc OpenDisc(void) \s0,s1,s2
{
    call DriveReady()
    if (v0 == zero)
    {
        call ConnectDrive()
        setreg t0, :Disc                    // UpdateDisc need not do it again
        addiu t1, zero, 1
        sw t1, :Disc.Step(t0)
    }

    while (1)                               // until the drive knows what disc it is
    {
        call StartCall(:Rpc.Drive, :Drive.GetType, 0, 4)
        call WaitIop()
        setreg t0, :Rpc.Reply
        lbu s2, $0(t0)
        addiu t0, s2, -1
        sltiu t0, t0, 4
        if (t0 == zero)
        {
            break
        }

        call SwitchTask()
    }

    if (s2 == zero)
    {
        return :Text.NoDiscIn
    }

    if (s2 == :Type.AudioCd)
    {
        return :Text.NoFiles
    }

    call ReadDisc(:Volume.Sector, 1, :Work.Buffer)
    if (v0 == zero)
    {
        return :Text.CannotRead
    }

    setreg s0, :Work.Buffer
    lw t0, $0(s0)
    if (t0 != $30444301)                    // 1, "CD0"
    {
        return :Text.NoFiles
    }

    setreg s1, :Work.Entry
    addiu a0, s0, :Volume.RootBlock
    call LoadWord(a0)
    sw v0, :File.Block(s1)
    addiu a0, s0, :Volume.RootSize
    call LoadWord(a0)
    sw v0, :File.Size(s1)

    addiu t0, zero, 512
    t1 = 0

    OpenDisc.sum:
        lw t2, $0(s0)
        sll t3, t1, 5
        subu t1, t3, t1                     // 31 times
        addu t1, t1, t2
        addiu t0, t0, -1
        bne t0, zero, :OpenDisc.sum
        addiu s0, s0, 4

    setreg t0, :Files
    sw t1, :Work.Disc(t0)
    return 0
}


//------------------------------------------------------------------------------
// Returns 1 if all sectors came. Tries three times.
//------------------------------------------------------------------------------
fnc ReadDisc(EE a0, EE a1, EE a2) \s0,s1,s2,s3          // first sector, count, where to
{
    s0 = a0
    s1 = a1
    s2 = a2
    for (s3 = 0; s3 < 3; s3++)
    {
        setreg t0, :Rpc.Args
        sw s0, $00(t0)
        sw s1, $04(t0)
        setreg t1, $1fffffff
        and t1, s2, t1
        sw t1, $08(t0)
        addiu t1, zero, $0110               // as in ReadSector
        sw t1, $0c(t0)
        setreg t1, :Disc.Info.Bus
        sw t1, $10(t0)
        setreg t1, :Disc.Position
        sw t1, $14(t0)
        call IopCall(:Rpc.Reader, :Reader.Read, 24)
        sll t0, s1, 11
        if (v0 == t0)
        {
            return 1
        }
    }

    return 0
}


//==============================================================================
// Paths
//==============================================================================

//------------------------------------------------------------------------------
fnc SameText(EE a0, EE a1)                              // returns 1 if they are the same
{
    SameText.next:
        lbu t0, $0(a0)
        lbu t1, $0(a1)
        addiu a0, a0, 1
        bne t0, t1, :SameText.other
        addiu a1, a1, 1

        bne t0, zero, :SameText.next
        nop

    return 1

    SameText.other:
        return 0
}


//------------------------------------------------------------------------------
// Returns 1 if a path is a folder or something in it
//------------------------------------------------------------------------------
fnc PathInside(EE a0, EE a1)                            // path, folder
{
    PathInside.next:
        lbu t0, $0(a0)
        lbu t1, $0(a1)
        beq t1, zero, :PathInside.end
        addiu a0, a0, 1

        beq t0, t1, :PathInside.next
        addiu a1, a1, 1

    return 0

    PathInside.end:
        beq t0, zero, :PathInside.inside
        addiu t1, zero, 47                  // /

        beq t0, t1, :PathInside.inside
        nop

    return 0

    PathInside.inside:
        return 1
}

string Text.Everything "/*"
string Text.CannotRead "It cannot be read"
string Text.CannotWrite "It cannot be written"
string Text.CannotDelete "It cannot be deleted"
string Text.BadName "This name cannot be used"
string Text.Copied "Copied"
string Text.Dot "."
string Text.Dots ".."
string Text.SameFolder "It is in this folder already"
string Text.Inside "A folder cannot go into itself"
string Text.Exists "This folder has something with that name"
string Text.Full "There is not enough space on the card"
string Text.DriveFull "There is not enough space on the drive"
string Text.Protected "It is protected"
string Text.StillThere "Copied, but the original cannot be deleted"
string Text.OtherDisc "Another disc is in the drive"
string Text.OtherCard "The card was changed"
string Text.OtherDrive "The drive was changed"
string Text.NoDiscIn "There is no disc in the drive"
string Text.NoFiles "The disc has no files"
string Text.TooMany "It has too many files"
string Text.TooDeep "It has too many folders in each other"
string Text.Stopped "Stopped"
