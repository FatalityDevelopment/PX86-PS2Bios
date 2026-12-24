/*******************************************************************************
 Browser - the host folder: files of the computer that an emulator runs on

 The IOP reaches them as host:, and FILEIO, a module of the console's ROM, passes that on. The
 functions here take the paths of Files & Storage and make entries as a memory card has them.

 An entry has room for 31 characters of a name. HostPath finds out what a file with a longer one
 is really called. If two begin alike, it cannot tell them apart and refuses.
 ******************************************************************************/

define Host.Open            0               // functions of Service.Files
define Host.Close           1
define Host.Read            2
define Host.Write           3
define Host.Remove          6
define Host.MakeDir         7
define Host.RemoveDir       8
define Host.OpenDir         9
define Host.CloseDir        10
define Host.ReadDir         11
define Host.GetStat         12
define Host.SetStat         13

define Host.File            $4000           // upper half: marks the numbers of files, see Work.cds
define Host.Longest         250             // characters of a path
define Host.Most            2048            // entries of a list

define Stat.Mode            $00             // offsets from Host.Entry: $20 = folder, 2 = can be changed
define Stat.Size            $08
define Stat.Created         $0c
define Stat.Changed         $1c
define Stat.SizeHigh        $24
define Stat.Name            $28

define Ends.Head            $00             // what FILEIO writes to Card.Info after reading: bytes
define Ends.Tail            $04             // that the browser has to put in their place itself
define Ends.HeadTo          $08
define Ends.TailTo          $0c
define Ends.HeadData        $10
define Ends.TailData        $20


//==============================================================================
// Start
//==============================================================================

//------------------------------------------------------------------------------
// Looks once if there is a host folder
//------------------------------------------------------------------------------
fnc FindHost(void) \s0
{
    setreg s0, :Work
    addiu t0, zero, 2
    sw t0, :Work.Host(s0)
    call StartBind(:Service.Files, :Rpc.Host)
    call WaitIop()
    setreg t0, :Rpc.Host
    lw t0, $0(t0)
    if (t0 == zero)
    {
        return
    }

    call HostStat(:Text.NoPath)
    if (v0 < 0)
    {
        return
    }

    setreg t0, :Host.Entry
    lw t0, :Stat.Mode(t0)
    andi t0, t0, $20
    if (t0 != zero)
    {
        addiu t0, zero, 1
        sw t0, :Work.Host(s0)
    }
}


//==============================================================================
// Paths
//==============================================================================

//------------------------------------------------------------------------------
// Writes the path for FILEIO to Host.Path. Returns 0 if it is too long, or not clear.
//------------------------------------------------------------------------------
fnc HostPath(EE a0) \s0,s1,s2                           // path: empty, or /name/name
{
    s0 = a0
    call AddText(:Host.Path, :Text.HostDevice)
    s1 = v0                                 // s1 = its end

    HostPath.name:
        lbu t0, $0(s0)
        if (t0 == zero)
        {
            return 1
        }

        addiu s0, s0, 1                     // the /
        setreg t1, :Host.Path
        addiu t1, t1, 5
        if (s1 != t1)
        {
            addiu t0, zero, 47
            sb t0, $0(s1)
            addiu s1, s1, 1
        }

        s2 = s1                             // s2 = start of the name

    HostPath.copy:
        lbu t0, $0(s0)
        beq t0, zero, :HostPath.end
        addiu t1, zero, 47

        beq t0, t1, :HostPath.end
        nop

        sb t0, $0(s1)
        addiu s1, s1, 1
        setreg t1, :Host.Path
        subu t1, s1, t1
        if (t1 > :Host.Longest)
        {
            return 0
        }

        beq zero, zero, :HostPath.copy
        addiu s0, s0, 1

    HostPath.end:
        sb zero, $0(s1)
        subu t0, s1, s2
        if (t0 == 31)
        {
            call FullName(s2)
            s1 = v0
            if (s1 == zero)
            {
                return 0
            }
        }

        beq zero, zero, :HostPath.name
        nop
}


//------------------------------------------------------------------------------
// Replaces the last name in Host.Path by the one in its folder that starts with it. If there is
// none it stays. Returns the end of the path, or 0.
//------------------------------------------------------------------------------
fnc FullName(EE a0) \s0,s1,s2                           // where the name is
{
    s0 = a0
    call AddText(:Host.Short, s0)
    sb zero, $0(s0)
    s1 = 0                                  // s1 = names that fit
    call OpenHostDir()
    s2 = v0
    bltz s2, :FullName.none
    nop

    FullName.next:
        call ReadHostDir(s2)
        blez v0, :FullName.close
        nop

        setreg a0, :Host.Entry
        addiu a0, a0, :Stat.Name
        call PathStart(a0, :Host.Short)
        beq v0, zero, :FullName.next
        nop

        addiu s1, s1, 1
        setreg a1, :Host.Entry
        addiu a1, a1, :Stat.Name
        call AddText(s0, a1)
        beq zero, zero, :FullName.next
        nop

    FullName.close:
        call CloseHostDir(s2)

    FullName.none:
        if (s1 == zero)
        {
            call AddText(s0, :Host.Short)
        }

        if (s1 > 1)
        {
            return 0
        }

    call AddText(s0, s0)                    // finds the end
    setreg t0, :Host.Path
    subu t0, v0, t0
    if (t0 > :Host.Longest)
    {
        return 0
    }
}


//------------------------------------------------------------------------------
fnc PathStart(EE a0, EE a1)                             // returns 1 if a text starts with the other
{
    PathStart.next:
        lbu t1, $0(a1)
        beq t1, zero, :PathStart.same
        lbu t0, $0(a0)

        addiu a0, a0, 1
        beq t0, t1, :PathStart.next
        addiu a1, a1, 1

    return 0

    PathStart.same:
        return 1
}


//------------------------------------------------------------------------------
// Before a node is copied from one folder of the host to another: the copy gets the whole name of
// the original, not only the part in the entry
//------------------------------------------------------------------------------
fnc KeepHostName(EE a0) \s0,s1                          // number of the node
{
    s0 = a0
    setreg s1, :Files
    setreg t0, :Host.Name
    sb zero, $0(t0)
    lw t0, :Work.From(s1)
    lw t1, :Files.Place(s1)
    lw t2, :Work.OldName(s1)
    if (t0 != :Place.Host)
    {
        return
    }

    if (t1 != :Place.Host)
    {
        return
    }

    if (s0 == zero)
    {
        if (t2 != zero)                     // it gets a new name
        {
            return
        }
    }

    sw t2, :Work.Root(s1)
    lw a1, :Work.FromPath(s1)
    call NodePath(:Work.Path, a1, s0)
    sw zero, :Work.Root(s1)
    call HostPath(:Work.Path)
    if (v0 == zero)
    {
        return
    }

    call LastName()
    a1 = v0
    call AddText(:Host.Name, a1)
}


//------------------------------------------------------------------------------
fnc LastName(void)                                      // returns where it is in Host.Path
{
    setreg t0, :Host.Path
    addiu v0, t0, 5
    addiu t2, zero, 47                      // /

    LastName.next:
        lbu t1, $0(t0)
        beq t1, zero, :LastName.end
        addiu t0, t0, 1

        bne t1, t2, :LastName.next
        nop

        beq zero, zero, :LastName.next
        daddu v0, t0, zero

    LastName.end:
}


//==============================================================================
// Calls
//==============================================================================

//------------------------------------------------------------------------------
// Calls a function that takes the path in Host.Path. Returns its answer.
//------------------------------------------------------------------------------
fnc HostCall(EE a0, EE a1, EE a2) \s0,s1,s2             // function, where the path goes, the word
{                                                       // before it
    s0 = a0
    s1 = a1
    s2 = a2
    call ClearArgs()
    setreg t0, :Rpc.Args
    sw s2, $0(t0)
    addu a0, t0, s1
    call AddText(a0, :Host.Path)
    call IopCall(:Rpc.Host, s0, 512)
}


//------------------------------------------------------------------------------
fnc HostFileCall(EE a0, EE a1, EE a2, EE a3) \s0,s1,s2,s3
{                                                       // function, file, address, bytes
    s0 = a0
    s1 = a1
    s2 = a2
    s3 = a3
    call ClearArgs()
    setreg t0, :Rpc.Args
    setreg t1, $1fffffff                    // the address for the IOP
    and t2, s1, t1
    sw t2, $00(t0)
    and t2, s2, t1
    sw t2, $04(t0)
    sw s3, $08(t0)
    if (s0 == :Host.Read)
    {
        setreg t1, :Card.Info.Bus
        sw t1, $0c(t0)
    }

    call IopCall(:Rpc.Host, s0, 32)
}


//------------------------------------------------------------------------------
fnc OpenHostDir(void)                                   // the folder in Host.Path
{
    call HostCall(:Host.OpenDir, 0, 0)
}


//------------------------------------------------------------------------------
// Reads the next entry to Host.Entry. Returns 0 at the end, or below 0.
//------------------------------------------------------------------------------
fnc ReadHostDir(EE a0)                                  // folder
{
    daddu a1, a0, zero
    call HostFileCall(:Host.ReadDir, a1, :Host.Entry.Bus, 0)
}


//------------------------------------------------------------------------------
fnc CloseHostDir(EE a0)
{
    daddu a1, a0, zero
    call HostFileCall(:Host.CloseDir, a1, 0, 0)
}


//------------------------------------------------------------------------------
// Reads the state of a file or folder to Host.Entry. Returns below 0 if there is none.
//------------------------------------------------------------------------------
fnc HostStat(EE a0)                                     // path
{
    call HostPath(a0)
    if (v0 == zero)
    {
        return -1
    }

    call HostCall(:Host.GetStat, 4, :Host.Entry.Bus)
}


//==============================================================================
// Files
//==============================================================================

//------------------------------------------------------------------------------
// Returns the number of the file, 0 for a new folder, or below 0 if it failed
//------------------------------------------------------------------------------
fnc HostOpen(EE a0, EE a1) \s0                          // path, one of the Open numbers
{
    s0 = a1
    call HostPath(a0)
    if (v0 == zero)
    {
        return -1
    }

    if (s0 == :Open.Read)
    {
        call HostCall(:Host.Open, 4, 1)
        goto :HostOpen.file
    }

    setreg t0, :Host.Name                   // see KeepHostName
    lbu t1, $0(t0)
    if (t1 != zero)
    {
        call LastName()
        a0 = v0
        call AddText(a0, :Host.Name)
        setreg t0, :Host.Name
        sb zero, $0(t0)
        setreg t0, :Host.Path
        subu t0, v0, t0
        if (t0 > :Host.Longest)
        {
            return -1
        }
    }

    if (s0 == :Open.Folder)
    {
        call HostCall(:Host.MakeDir, 0, 0)
        return
    }

    call HostCall(:Host.Open, 4, $0a02)     // to write, new, and only if there is none

    HostOpen.file:
        if (v0 >= 0)
        {
            lui t0, :Host.File
            or v0, v0, t0
        }
}


//------------------------------------------------------------------------------
fnc HostClose(EE a0)                                    // file; returns 0, or below 0
{
    daddu a1, a0, zero
    call FileNumber(a1)
    a1 = v0
    call HostFileCall(:Host.Close, a1, 0, 0)
}


//------------------------------------------------------------------------------
fnc FileNumber(EE a0)                                   // returns it without Host.File
{
    lui t0, :Host.File
    xor v0, a0, t0
}


//------------------------------------------------------------------------------
fnc HostRead(EE a0, EE a1, EE a2) \s0,s1,s2             // file, where to, bytes; returns the bytes
{
    s1 = a1
    s2 = a2
    call FileNumber(a0)
    s0 = v0
    setreg t0, :Card.Info
    sq zero, $00(t0)
    call HostFileCall(:Host.Read, s0, s1, s2)
    s0 = v0
    setreg t0, :Card.Info
    lw a0, :Ends.HeadTo(t0)
    addiu a1, t0, :Ends.HeadData
    lw a2, :Ends.Head(t0)
    call CopyEnd(a0, a1, a2)
    setreg t0, :Card.Info
    lw a0, :Ends.TailTo(t0)
    addiu a1, t0, :Ends.TailData
    lw a2, :Ends.Tail(t0)
    call CopyEnd(a0, a1, a2)
    return s0
}


//------------------------------------------------------------------------------
fnc CopyEnd(EE a0, EE a1, EE a2)                        // where to, from, bytes
{
    lui t0, $2000                           // beside the cache, as all buffers for the IOP
    or a0, a0, t0

    CopyEnd.next:
        blez a2, :CopyEnd.end
        addiu a2, a2, -1

        lbu t0, $0(a1)
        addiu a1, a1, 1
        sb t0, $0(a0)
        beq zero, zero, :CopyEnd.next
        addiu a0, a0, 1

    CopyEnd.end:
}


//------------------------------------------------------------------------------
fnc HostWrite(EE a0, EE a1, EE a2) \s0,s1,s2            // file, from, bytes; returns the bytes
{
    s1 = a1
    s2 = a2
    call FileNumber(a0)
    s0 = v0
    call HostFileCall(:Host.Write, s0, s1, s2)
}


//------------------------------------------------------------------------------
fnc HostDelete(EE a0) \s0                               // path; returns 0, or below 0
{
    s0 = a0
    call HostStat(s0)
    if (v0 < 0)
    {
        return
    }

    setreg t0, :Host.Entry
    lw t0, :Stat.Mode(t0)
    andi t0, t0, $20
    if (t0 == zero)
    {
        call HostCall(:Host.Remove, 0, 0)
    }

    call HostCall(:Host.RemoveDir, 0, 0)    // Remove can leave a folder with the name of the file
    call HostCall(:Host.GetStat, 4, :Host.Entry.Bus)
    if (v0 >= 0)
    {
        return -1
    }

    return 0
}


//------------------------------------------------------------------------------
fnc HostSetDates(EE a0, EE a1) \s0                      // path, entry
{
    s0 = a1
    call HostPath(a0)
    if (v0 == zero)
    {
        return -1
    }

    call ClearArgs()
    setreg t0, :Rpc.Args
    addiu t1, zero, $28                     // created, changed
    sw t1, $00(t0)
    lw t1, $00(s0)
    sw t1, $10(t0)
    lw t1, $04(s0)
    sw t1, $14(t0)
    lw t1, $08(s0)
    sw t1, $20(t0)
    lw t1, $0c(s0)
    sw t1, $24(t0)
    addiu a0, t0, $2c
    call AddText(a0, :Host.Path)
    call IopCall(:Rpc.Host, :Host.SetStat, 512)
}


//==============================================================================
// Entries
//==============================================================================

//------------------------------------------------------------------------------
// Writes the entry of a file or folder. Returns 1, or below 0 if there is none.
//------------------------------------------------------------------------------
fnc HostFind(EE a0, EE a1) \s0                          // path, where to
{
    s0 = a1
    call HostStat(a0)
    if (v0 < 0)
    {
        return
    }

    call LastName()
    a0 = v0
    call TakeHostEntry(a0, s0)
    return 1
}


//------------------------------------------------------------------------------
// Returns how many entries, or below 0
//------------------------------------------------------------------------------
fnc ListHost(EE a0, EE a1) \s0,s1,s2                    // path, where to
{
    s1 = a1
    s2 = 0                                  // s2 = entries
    call HostPath(a0)
    if (v0 == zero)
    {
        return -1
    }

    call OpenHostDir()
    s0 = v0
    if (s0 < 0)
    {
        return
    }

    ListHost.next:
        call ReadHostDir(s0)
        if (v0 < 0)
        {
            s2 = -1
        }

        blez v0, :ListHost.close
        setreg a0, :Host.Entry

        addiu a0, a0, :Stat.Name
        lbu t0, $0(a0)
        if (t0 == 46)                       // . and .. are not wanted
        {
            lbu t0, $1(a0)
            beq t0, zero, :ListHost.next
            nop

            if (t0 == 46)
            {
                lbu t0, $2(a0)
                beq t0, zero, :ListHost.next
                nop
            }
        }

        call TakeHostEntry(a0, s1)
        addiu s1, s1, 64
        addiu s2, s2, 1
        if (s2 < :Host.Most)
        {
            goto :ListHost.next
        }

    ListHost.close:
        call CloseHostDir(s0)
        return s2
}


//------------------------------------------------------------------------------
fnc TakeHostEntry(EE a0, EE a1)                         // name, where to; the rest from Host.Entry
{
    setreg t0, :Host.Entry
    sq zero, $00(a1)
    sq zero, $10(a1)
    sq zero, $20(a1)
    sq zero, $30(a1)
    lw t1, :Stat.Created(t0)
    sw t1, $00(a1)
    lw t1, $10(t0)
    sw t1, $04(a1)
    lw t1, :Stat.Changed(t0)
    sw t1, $08(a1)
    lw t1, $20(t0)
    sw t1, $0c(a1)
    lw t1, :Stat.Size(t0)
    lw t2, :Stat.SizeHigh(t0)
    if (t2 != zero)
    {
        addiu t1, zero, -1
    }

    sw t1, :File.Size(a1)
    lw t1, :Stat.Mode(t0)
    andi t2, t1, 7
    andi t1, t1, $20
    ori t3, zero, $8490                     // a file
    if (t1 != zero)
    {
        ori t3, zero, $8420                 // a folder
    }

    or t3, t3, t2
    sh t3, :File.Attributes(a1)
    addiu t3, zero, 31

    TakeHostEntry.name:
        lbu t1, $0(a0)
        beq t1, zero, :TakeHostEntry.end
        addiu a0, a0, 1

        sb t1, :File.Name(a1)
        addiu t3, t3, -1
        bne t3, zero, :TakeHostEntry.name
        addiu a1, a1, 1

    TakeHostEntry.end:
}

string Text.NoPath ""
string Text.HostDevice "host:"
