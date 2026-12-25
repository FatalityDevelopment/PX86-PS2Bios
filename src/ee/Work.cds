/*******************************************************************************
 Browser - work on files while the menu keeps moving

 File work is written as straight code, but takes many frames. It runs on a stack of its own:
 SwitchTask leaves it and goes on in the main loop, or the other way round. The main loop
 switches to it once a frame, and it switches back whenever it has to wait for the IOP.

 Card.cds and Disc.cds also ask the IOP. Work.Lock keeps them away while a job runs, and a job
 only starts when neither of them waits for an answer.
 ******************************************************************************/


//==============================================================================
// Tasks
//==============================================================================

//------------------------------------------------------------------------------
// The first switch must find a stack as SwitchTask leaves it
//------------------------------------------------------------------------------
fnc InitWork(void)
{
    setreg t0, :Work.StackEnd
    addiu t0, t0, -$150                     // what SwitchTask saves, 16 bytes each: ra first
    addiu t1, zero, 21
    daddu t2, t0, zero

    InitWork.clear:
        sq zero, $0(t2)
        addiu t1, t1, -1
        bne t1, zero, :InitWork.clear
        addiu t2, t2, $10

    setreg t1, :WorkMain
    sw t1, $0(t0)
    setreg t1, :Work
    sw t0, :Work.Sleeping(t1)
}


//------------------------------------------------------------------------------
// Goes on where the other task called this. What fnc saves here is on the stack of the one,
// and what it restores is on that of the other.
//------------------------------------------------------------------------------
fnc SwitchTask(void) \s0,s1,s2,s3,s4,s5,s6,s7,f20,f21,f22,f23,f24,f25,f26,f27,f28,f29,f30,f31
{
    setreg t0, :Work
    lw t1, :Work.Sleeping(t0)
    sw sp, :Work.Sleeping(t0)
    daddu sp, t1, zero
}


//------------------------------------------------------------------------------
// Runs once a frame, from the main loop. With a boot ROM the IOP is not the browser's to use.
//------------------------------------------------------------------------------
fnc UpdateWork(void)
{
    setreg t0, :Vars
    lw t0, :Var.Mailbox(t0)
    if (t0 == zero)
    {
        setreg t0, :Work
        lw t1, :Work.Pictures(t0)
        addiu t1, t1, 1
        sw t1, :Work.Pictures(t0)
        call SwitchTask()
    }
}


//------------------------------------------------------------------------------
// For a job: returns when the menu has drawn and shown a picture with what the job set before
//------------------------------------------------------------------------------
fnc WaitPicture(void) \s0
{
    setreg t0, :Work
    lw s0, :Work.Pictures(t0)
    addiu s0, s0, 2                         // the first one may have been drawn already

    WaitPicture.next:
        call SwitchTask()
        setreg t0, :Work
        lw t0, :Work.Pictures(t0)
        subu t0, t0, s0
        bltz t0, :WaitPicture.next
        nop
}


//------------------------------------------------------------------------------
// Runs again and again until the frame ends: a job goes on as soon as its answer is there, not
// only in the next frame
//------------------------------------------------------------------------------
fnc ContinueWork(void)
{
    setreg t0, :Work
    lw t0, :Work.Lock(t0)
    if (t0 == zero)
    {
        return
    }

    call PollRpc()
    setreg t0, :Rpc
    lw t0, :Rpc.Busy(t0)
    if (t0 == zero)
    {
        call SwitchTask()
    }
}


//------------------------------------------------------------------------------
fnc WorkMain(void) \s0
{
    setreg s0, :Work

    WorkMain.next:
        sw zero, :Work.Lock(s0)
        call SwitchTask()
        lw t0, :Work.Host(s0)
        if (t0 == zero)
        {
            call IopFree()
            beq v0, zero, :WorkMain.next
            nop

            call FindHost()
        }

        call UpdateDrives()
        lw t0, :Work.Job(s0)
        bne t0, zero, :WorkMain.job
        nop

        call NextIcon()
        bltz v0, :WorkMain.next
        nop

        call IopFree()
        beq v0, zero, :WorkMain.next
        nop

        WorkMain.icon:                      // all that are missing, one after the other
            call NextIcon()
            bltz v0, :WorkMain.next
            nop

            call LoadIcon(v0)
            beq zero, zero, :WorkMain.icon
            nop

    WorkMain.job:
        call IopFree()
        beq v0, zero, :WorkMain.next
        lw t0, :Work.Job(s0)

        setreg t1, :WorkMain.jobs
        sll t0, t0, 2
        addu t1, t1, t0
        lw t1, $0(t1)
        jalr t1
        nop

        call ForgetSpace()
        call ReleaseDisk()
        beq zero, zero, :WorkMain.next
        sw zero, :Work.Job(s0)
}

WorkMain.jobs:                              // in the order of the Job numbers
    hexcode 0
    hexcode :ListPlace
    hexcode :PasteEntry
    hexcode :DeleteEntry
    hexcode :SyncSetup
    hexcode :ReadClock
    hexcode :ListNet
    hexcode :LoadNet
    hexcode :StoreNet
    hexcode :DeleteNet
    hexcode :RenameEntry
    hexcode :FormatPlace
    hexcode :ReadInfo
    hexcode :RemoveStick
    hexcode :ReadSizes
    hexcode :NewPartition


//------------------------------------------------------------------------------
// Returns 1 and locks the IOP if nobody else waits for it
//------------------------------------------------------------------------------
fnc IopFree(void)
{
    setreg t0, :Rpc
    lw t1, :Rpc.Busy(t0)
    if (t1 != zero)
    {
        return 0
    }

    setreg t0, :Card
    lw t1, :Card.Step(t0)
    if (t1 != 1)                            // between two rounds
    {
        return 0
    }

    setreg t0, :Disc                        // it starts again later
    lw t1, :Disc.Step(t0)
    if (t1 > 1)
    {
        addiu t1, zero, 1
        sw t1, :Disc.Step(t0)
    }

    setreg t0, :Work
    addiu v0, zero, 1
    sw v0, :Work.Lock(t0)
}


//==============================================================================
// Calls
//==============================================================================

//------------------------------------------------------------------------------
// Calls a function of a service with Rpc.Args, and lets the menu go on until the answer
// comes. Returns the first word of it.
//------------------------------------------------------------------------------
fnc IopCall(EE a0, EE a1, EE a2)                        // service, function, bytes of arguments
{
    call StartCall(a0, a1, a2, 4)
    call WaitIop()
    setreg t0, :Rpc.Reply
    lw v0, $0(t0)
}


//------------------------------------------------------------------------------
fnc WaitIop(void)
{
    WaitIop.next:
        setreg t0, :Rpc
        lw t0, :Rpc.Busy(t0)
        beq t0, zero, :WaitIop.end
        nop

        call SwitchTask()
        beq zero, zero, :WaitIop.next
        nop

    WaitIop.end:
}


//------------------------------------------------------------------------------
// What follows is for memory cards, and for the host with Place.Host as the slot: then the
// functions of HostFile.cds do it. The numbers of its files have the bit Host.File. Place.Usb
// and Place.Hdd lead to Drive.cds in the same way, and its files have the bit Drive.File.
//------------------------------------------------------------------------------

//------------------------------------------------------------------------------
// The arguments that have a path: slot, path, flags
//------------------------------------------------------------------------------
fnc PathArgs(EE a0, EE a1, EE a2) \s0,s1,s2
{
    s0 = a0
    s1 = a1
    s2 = a2
    call ClearArgs()
    setreg t0, :Rpc.Args
    sw s0, $00(t0)
    sw s2, $08(t0)
    addiu a0, t0, $14
    call AddText(a0, s1)
}


//------------------------------------------------------------------------------
// Returns the number of the file, 0 for a new folder, or below 0 if it failed
//------------------------------------------------------------------------------
fnc CardOpen(EE a0, EE a1, EE a2)                       // slot, path, one of the Open numbers
{
    if (a0 >= :Place.Usb)
    {
        call DriveOpen(a0, a1, a2)
        return
    }

    if (a0 == :Place.Host)
    {
        call HostOpen(a1, a2)
        return
    }

    call PathArgs(a0, a1, a2)
    call IopCall(:Rpc.Card, :Card.Open, 512)
}


//------------------------------------------------------------------------------
fnc CardClose(EE a0) \s0                                // file; returns 0, or below 0
{
    srl t0, a0, 29                          // Drive.File
    if (t0 == 1)
    {
        call DriveClose(a0)
        return
    }

    srl t0, a0, 30                          // Host.File
    if (t0 == 1)
    {
        call HostClose(a0)
        return
    }

    s0 = a0
    call ClearArgs()
    setreg t0, :Rpc.Args
    sw s0, $00(t0)
    call IopCall(:Rpc.Card, :Card.Close, 48)
}


//------------------------------------------------------------------------------
// Returns the bytes read. The place must be a multiple of 64 and have room for a multiple of
// 16. The end of a file that does not fill 16 bytes comes back in Card.Info, and goes to its place
// from there.
//------------------------------------------------------------------------------
fnc CardRead(EE a0, EE a1, EE a2) \s0,s1,s2             // file, where to, bytes
{
    s0 = a0
    s1 = a1
    addiu s2, a2, 47                        // more than 16 and a multiple of it
    srl s2, s2, 4
    sll s2, s2, 4
    srl t0, s0, 29                          // Drive.File
    if (t0 == 1)
    {
        call DriveRead(s0, s1, s2)
        return
    }

    srl t0, s0, 30                          // Host.File
    if (t0 == 1)
    {
        call HostRead(s0, s1, s2)
        return
    }

    call ClearArgs()
    setreg t0, :Rpc.Args
    sw s0, $00(t0)
    sw s2, $0c(t0)
    setreg t1, $1fffffff                    // the address for the IOP
    and t1, s1, t1
    sw t1, $18(t0)
    setreg t1, :Card.Info.Bus
    sw t1, $1c(t0)
    setreg t0, :Card.Info
    sw zero, :Ends.Tail(t0)
    call IopCall(:Rpc.Card, :Card.Read, 48)
    s0 = v0
    setreg t0, :Card.Info
    lw a0, :Ends.TailTo(t0)
    addiu a1, t0, :Ends.TailData
    lw a2, :Ends.Tail(t0)
    call CopyEnd(a0, a1, a2)
    return s0
}


//------------------------------------------------------------------------------
fnc CardWrite(EE a0, EE a1, EE a2) \s0,s1,s2            // file, from, bytes; returns the bytes
{
    srl t0, a0, 29                          // Drive.File
    if (t0 == 1)
    {
        call DriveWrite(a0, a1, a2)
        return
    }

    srl t0, a0, 30                          // Host.File
    if (t0 == 1)
    {
        call HostWrite(a0, a1, a2)
        return
    }

    s0 = a0
    s1 = a1
    s2 = a2
    call ClearArgs()
    setreg t0, :Rpc.Args
    sw s0, $00(t0)
    sw s2, $0c(t0)
    setreg t1, $1fffffff
    and t1, s1, t1
    sw t1, $18(t0)
    call IopCall(:Rpc.Card, :Card.Write, 48)
}


//------------------------------------------------------------------------------
// Writes entries of 64 bytes. Returns how many, or below 0.
//------------------------------------------------------------------------------
fnc CardList(EE a0, EE a1, EE a2, EE a3) \s0,s1         // slot, path with *, where to, most
{
    if (a0 >= :Place.Usb)
    {
        call DriveFind(a0, a1, a2)
        return
    }

    if (a0 == :Place.Host)
    {
        call HostFind(a1, a2)
        return
    }

    s0 = a2
    s1 = a3
    call PathArgs(a0, a1, 0)
    setreg t0, :Rpc.Args
    sw s1, $0c(t0)
    setreg t1, $1fffffff
    and t1, s0, t1
    sw t1, $10(t0)
    call IopCall(:Rpc.Card, :Card.GetList, 512)
}


//------------------------------------------------------------------------------
fnc CardDelete(EE a0, EE a1)                            // slot, path; returns 0, or below 0
{
    if (a0 >= :Place.Usb)
    {
        call DriveDelete(a0, a1)
        return
    }

    if (a0 == :Place.Host)
    {
        call HostDelete(a1)
        return
    }

    call PathArgs(a0, a1, 0)
    call IopCall(:Rpc.Card, :Card.Remove, 512)
}


//------------------------------------------------------------------------------
// Sets dates and attributes of a file or folder from an entry
//------------------------------------------------------------------------------
fnc CardSetInfo(EE a0, EE a1, EE a2, EE a3) \s0         // slot, path, Info.Dates or .All, entry
{
    if (a0 >= :Place.Usb)
    {
        call DriveSetDates(a0, a1, a3)
        return
    }

    if (a0 == :Place.Host)
    {
        call HostSetDates(a1, a3)
        return
    }

    s0 = a3
    call PathArgs(a0, a1, a2)
    setreg t0, :Work.Entry
    lq t1, $00(s0)
    lq t2, $10(s0)
    sq t1, $00(t0)
    sq t2, $10(t0)
    setreg t0, :Rpc.Args
    setreg t1, :Work.Entry.Bus
    sw t1, $10(t0)
    call IopCall(:Rpc.Card, :Card.SetInfo, 512)
}


//------------------------------------------------------------------------------
// Gives a file or folder another name; returns 0, or below 0
//------------------------------------------------------------------------------
fnc CardRename(EE a0, EE a1, EE a2) \s0                 // slot, path, new name
{
    if (a0 >= :Place.Usb)
    {
        call DriveRename(a0, a1, a2)
        return
    }

    if (a0 == :Place.Host)                  // FILEIO has nothing for that
    {
        return -1
    }

    s0 = a2
    call PathArgs(a0, a1, :Info.Name)
    setreg t0, :Work.Entry
    sq zero, $00(t0)
    sq zero, $10(t0)
    sq zero, $20(t0)
    sq zero, $30(t0)
    addiu a0, t0, :File.Name
    call AddText(a0, s0)
    setreg t0, :Rpc.Args
    setreg t1, :Work.Entry.Bus
    sw t1, $10(t0)
    call IopCall(:Rpc.Card, :Card.SetInfo, 512)
}


//------------------------------------------------------------------------------
// Returns the free space in KB, or below 0 if there is no PS2 card, or another one than
// before. Card.cds makes its list anew then.
//------------------------------------------------------------------------------
fnc CardFree(EE a0) \s0                                 // slot
{
    if (a0 >= :Place.Usb)
    {
        call DriveFree(a0)
        return
    }

    if (a0 == :Place.Host)                  // nobody knows
    {
        setreg v0, $7fffffff
        return
    }

    s0 = a0
    call AskCard(s0)
    if (v0 != zero)
    {
        call CountChange(s0)
        call ForgetSlot(s0)
        return -1
    }

    setreg t0, :Card.Info
    lw t1, :Info.Type(t0)
    lw v0, :Info.Free(t0)
    if (t1 != 2)
    {
        return -1
    }
}


//------------------------------------------------------------------------------
// Fills Card.Info. Returns 0 for the same card as before, -1 for another one, -2 if it is not
// formatted.
//------------------------------------------------------------------------------
fnc AskCard(EE a0) \s0                                  // slot
{
    s0 = a0
    call ClearArgs()
    setreg t0, :Rpc.Args
    sw s0, $04(t0)
    addiu t1, zero, 1
    sw t1, $0c(t0)
    sw t1, $10(t0)
    setreg t1, :Card.Info.Bus
    sw t1, $1c(t0)
    setreg t0, :Card.Info
    sw zero, :Info.Type(t0)
    call IopCall(:Rpc.Card, :Card.GetInfo, 48)
}


//------------------------------------------------------------------------------
// Card.cds must look at the card again
//------------------------------------------------------------------------------
fnc ForgetSlot(EE a0)                                   // slot
{
    if (a0 >= :Place.Disc)
    {
        return
    }

    setreg t0, :Card
    sll t1, a0, 4
    addu t0, t0, t1
    lw t1, $20(t0)                          // Slot.State
    if (t1 == :Slot.Ready)
    {
        sw zero, $20(t0)                    // Slot.Checking
    }
}
