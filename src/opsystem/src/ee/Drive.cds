/*******************************************************************************
 Browser - USB sticks and the hard disk

 The modules of the ROM do the work, loaded by path through LOADFILE as any program does it:
 USBD, USBMASS and MASSFS make the device mass0:, and DEV9, ATAD, HDD and PFS make hdd0:, the
 partitions, and pfs0: and pfs1:, the files of one that is mounted. FILEXIO passes on the calls.

 The functions here take the paths of Files & Storage and make entries as a memory card has them.
 The first folder of the hard disk has its partitions. A path that goes into one mounts it, and
 all are unmounted when a job ends, so that nothing is left to write when the console is
 switched off. Two can be mounted, for a copy from one to the other.

 An entry has room for 31 characters of a name. DrivePath finds out what a file with a longer
 one is really called. If two begin alike, it cannot tell them apart and refuses.
 ******************************************************************************/

define Xio.OpenDir          1               // functions of Service.Drives
define Xio.ReadDir          2
define Xio.CloseDir         3
define Xio.Mount            4
define Xio.Unmount          5
define Xio.Open             9
define Xio.Close            10
define Xio.Read             11
define Xio.Write            12
define Xio.RemoveDir        15
define Xio.GetStat          16
define Xio.SetStat          17
define Xio.Format           18              // device, 128: partition, $280: settings, $480: their bytes
define Xio.Rename           21
define Xio.Devctl           24
define Xio.Ioctl2           27              // file, 4: data, $804: command, $808: its bytes
define Xio.MakeDir          29
define Xio.Remove           30

define Xio.Name             512             // bytes of a name in the arguments
define Xio.DiskState        $4807           // devctl: 0 = ready, 1 = not formatted, 3 = no disk
define Xio.DiskSize         $4802           // sectors
define Xio.DiskMax          $4801           // sectors of the largest partition
define Xio.AddPart          $6801           // ioctl2: a partition gets another piece of a size
define Xio.DropPart         $6802           // takes the last piece away
define Xio.PartCount        $6803           // pieces behind the main one
define Xio.DiskRest         $480a           // sectors that no partition has
define Xio.ZoneSize         $5001           // devctl: bytes of the smallest piece
define Xio.ZoneFree         $5002           // and how many are free

define State.Mode           $00             // offsets from Store.Entry: $1000 = folder, and the rights
define State.Flags          $04             // of a partition: 1 = part of another one
define State.Size           $08
define State.Created        $0c
define State.Changed        $1c
define State.SizeHigh       $24
define State.Name           $40

define Partition.Files      $0100           // State.Mode of a partition: it has files

define Drive.File           $2000           // upper half: marks the numbers of files, see Work.cds
define Drive.Longest        250             // characters of a path
define Drive.Most           2048            // entries of a list
define Drive.Every          150             // frames until the USB ports are looked at again. MASSFS
                                            // finishes a stick when it is left alone for two seconds


//==============================================================================
// Start
//==============================================================================

//------------------------------------------------------------------------------
// Runs in the background when the menu is there: loads the modules once, then keeps an eye on
// the USB ports while Files & Storage is open
//------------------------------------------------------------------------------
fnc UpdateDrives(void) \s0
{
    setreg t0, :Vars
    lw t1, :Var.Act(t0)
    if (t1 != :Act.Menu)
    {
        return
    }

    lw t2, :Var.Stage(t0)
    if (t2 == :Stage.Start)                 // the IOP is left alone before a game starts
    {
        return
    }

    setreg s0, :Work
    lw t1, :Work.Drives(s0)
    if (t1 == zero)
    {
        call IopFree()
        if (v0 != zero)
        {
            call StartDrives()
            addiu t0, zero, 1
            sw t0, :Work.Drives(s0)
        }

        return
    }

    if (t2 != :Stage.List)                  // the lists do not wait for this
    {
        call SpaceMissing()
        if (v0 != zero)
        {
            call IopFree()
            if (v0 != zero)
            {
                call MeasureDrives()
            }

            return
        }
    }

    setreg t0, :Vars
    lw t2, :Var.Stage(t0)
    if (t2 != :Stage.Media)
    {
        if (t2 != :Stage.List)
        {
            sw zero, :Work.UsbWait(s0)
            return
        }
    }

    lw t1, :Work.UsbWait(s0)
    if (t1 != zero)
    {
        addiu t1, t1, -1
        sw t1, :Work.UsbWait(s0)
        return
    }

    call IopFree()
    if (v0 != zero)
    {
        call FindStick()
    }
}


//------------------------------------------------------------------------------
fnc StartDrives(void) \s0
{
    setreg s0, :Store
    addiu t0, zero, 32                      // the buffers there are not cleared at the start
    ClearStore.next:
        sq zero, $0(s0)
        addiu t0, t0, -1
        bne t0, zero, :ClearStore.next
        addiu s0, s0, 16

    call ConnectService(:Service.Loadfile, :Rpc.Loadfile)
    call LoadDrivers(:StartDrives.usb)
    call LoadDrivers(:StartDrives.disk)
    s0 = v0
    call LoadDrivers(:StartDrives.calls)
    if (v0 < 0)
    {
        return
    }

    call ConnectService(:Service.Drives, :Rpc.Drives)
    if (s0 >= 0)
    {
        call FindDisk()
    }

    call FindStick()
    call ForgetDrives()
}

StartDrives.usb:                            // path, arguments or 0, their bytes; 0 at the end
    hexcode :Text.Usbd
    hexcode 0
    hexcode 0
    hexcode :Text.Usbmass
    hexcode 0
    hexcode 0
    hexcode :Text.Massfs
    hexcode 0
    hexcode 0
    hexcode 0

StartDrives.disk:
    hexcode :Text.Dev9
    hexcode 0
    hexcode 0
    hexcode :Text.Atad
    hexcode 0
    hexcode 0
    hexcode :Text.HddModule
    hexcode :Text.HddOptions
    hexcode 5
    hexcode :Text.PfsModule
    hexcode 0
    hexcode 0
    hexcode 0

StartDrives.calls:
    hexcode :Text.Filexio
    hexcode 0
    hexcode 0
    hexcode 0

string Text.Usbd "rom0:USBD"
string Text.Usbmass "rom0:USBMASS"
string Text.Massfs "rom0:MASSFS"
string Text.Dev9 "rom0:DEV9"
string Text.Atad "rom0:ATAD"
string Text.HddModule "rom0:HDD"
string Text.PfsModule "rom0:PFS"
string Text.Filexio "rom0:FILEXIO"

Text.HddOptions:                            // "-o", "4": two partitions and the list are open at once
    hexcode $34006f2d
    hexcode 0


//------------------------------------------------------------------------------
// Loads modules in their order, up to one that is refused: without the hardware the first
// module leaves, and the next one misses its library. Returns below 0 then.
//------------------------------------------------------------------------------
fnc LoadDrivers(EE a0) \s0                              // rows as in StartDrives
{
    s0 = a0
    v0 = 0

    LoadDrivers.next:
        lw t0, $0(s0)
        beq t0, zero, :LoadDrivers.end
        nop

        call ClearArgs()
        lw a1, $0(s0)
        setreg a0, :Rpc.Args
        addiu a0, a0, $8
        call AddText(a0, a1)
        lw t0, $4(s0)
        lw t1, $8(s0)
        setreg t2, :Rpc.Args
        sw t1, $0(t2)
        if (t0 != zero)
        {
            lw t1, $0(t0)
            sw t1, $104(t2)
            lw t1, $4(t0)
            sw t1, $108(t2)
        }

        call IopCall(:Rpc.Loadfile, 0, 512)
        bgez v0, :LoadDrivers.next
        addiu s0, s0, 12

    LoadDrivers.end:
}


//------------------------------------------------------------------------------
// WaitService for the background: the picture goes on while the IOP is asked
//------------------------------------------------------------------------------
fnc ConnectService(EE a0, EE a1) \s0,s1                 // number of the service, service to fill in
{
    s0 = a0
    s1 = a1

    ConnectService.ask:
        call StartBind(s0, s1)
        call WaitIop()
        lw t0, $0(s1)
        beq t0, zero, :ConnectService.ask
        nop
}


//------------------------------------------------------------------------------
// Asks HDD about the hard disk
//------------------------------------------------------------------------------
fnc FindDisk(void)
{
    call AddText(:Store.Path, :Text.HddDevice)
    call DriveNumber(:Xio.DiskState)
    t1 = 0                                  // Hdd.None
    if (v0 == zero)
    {
        addiu t1, zero, :Hdd.Ready
    }

    if (v0 == 1)                            // no partition table
    {
        addiu t1, zero, :Hdd.Empty
    }

    setreg t0, :Work
    sw t1, :Work.Hdd(t0)
}


//------------------------------------------------------------------------------
fnc FindStick(void) \s0
{
    setreg s0, :Work
    addiu t0, zero, :Drive.Every
    sw t0, :Work.UsbWait(s0)
    call DriveState(:Place.Usb, :Text.NoPath)
    nor t0, v0, zero
    srl t0, t0, 31                          // 1 = it is there
    lw t1, :Work.Usb(s0)
    sw t0, :Work.Usb(s0)
    if (t0 != t1)
    {
        lw t1, :Work.UsbChanges(s0)
        addiu t1, t1, 1
        sw t1, :Work.UsbChanges(s0)
        addiu t1, zero, -1
        sw t1, :Work.UsbFree(s0)
    }
}


//------------------------------------------------------------------------------
// The free space that the media show: it is measured again after a job that may change it
//------------------------------------------------------------------------------
fnc ForgetSpace(void)
{
    setreg t0, :Work
    lw t1, :Work.Job(t0)
    addiu t2, zero, -1
    if (t1 == :Job.List)
    {
        return
    }

    if (t1 == :Job.Info)
    {
        return
    }

    sw t2, :Work.HddFree(t0)
    sw t2, :Work.UsbFree(t0)
}


//------------------------------------------------------------------------------
fnc ForgetDrives(void)
{
    setreg t0, :Work
    addiu t1, zero, -1
    sw t1, :Work.HddFree(t0)
    sw t1, :Work.UsbFree(t0)
}


//------------------------------------------------------------------------------
fnc SpaceMissing(void)                                 // returns 1 if there is something to measure
{
    setreg t0, :Work
    lw t1, :Work.Hdd(t0)
    lw t2, :Work.HddFree(t0)
    if (t1 == :Hdd.Ready)
    {
        if (t2 == -1)
        {
            return 1
        }
    }

    lw v0, :Work.Usb(t0)
    lw t2, :Work.UsbFree(t0)
    if (t2 != -1)
    {
        return 0
    }
}


//------------------------------------------------------------------------------
fnc MeasureDrives(void) \s0
{
    setreg s0, :Work
    lw t0, :Work.Usb(s0)
    lw t1, :Work.UsbFree(s0)
    if (t0 != zero)
    {
        if (t1 == -1)
        {
            call DrivePath(:Place.Usb, :Text.NoPath)
            call DeviceFree()
            if (v0 < 0)                     // it cannot tell
            {
                v0 = 0
            }

            sw v0, :Work.UsbFree(s0)
        }
    }

    lw t0, :Work.Hdd(s0)
    lw t1, :Work.HddFree(s0)
    if (t0 == :Hdd.Ready)
    {
        if (t1 == -1)
        {
            call PartitionsFree()
            sw v0, :Work.HddFree(s0)
        }
    }
}


//------------------------------------------------------------------------------
// Returns the free KB of the hard disk, or -1 if a job waits: what no partition has yet, and what
// is free in the partitions with files. They are mounted only to read.
//------------------------------------------------------------------------------
fnc PartitionsFree(void) \s0,s1,s2
{
    s1 = 0                                  // s1 = KB
    setreg s2, :Store
    call AddText(:Store.Path, :Text.HddDevice)
    call OpenDriveDir()
    s0 = v0
    if (s0 < 0)
    {
        return 0
    }

    addiu t0, zero, 1
    sw t0, :Store.ReadOnly(s2)

    PartitionsFree.next:
        setreg t0, :Work
        lw t0, :Work.Job(t0)
        bne t0, zero, :PartitionsFree.stop  // something was opened: that goes first
        nop

        call AddText(:Store.Path, :Text.HddDevice)   // ReadDriveDir looks at it
        call ReadDriveDir(s0)
        blez v0, :PartitionsFree.end
        nop

        setreg a0, :Store.Entry
        addiu a0, a0, :State.Name
        call MountPartition(a0)
        bltz v0, :PartitionsFree.next       // it has no file system
        nop

        a1 = v0
        call UnitName(:Store.Path, a1)
        call DeviceFree()
        if (v0 > 0)
        {
            addu s1, s1, v0
        }

        lw a0, :Store.Last(s2)
        call UnmountUnit(a0)
        beq zero, zero, :PartitionsFree.next
        nop

    PartitionsFree.stop:
        addiu s1, zero, -1                  // measured again later

    PartitionsFree.end:
        sw zero, :Store.ReadOnly(s2)
        call CloseDriveDir(s0)
        if (s1 >= 0)
        {
            call AddText(:Store.Path, :Text.HddDevice)
            call DriveNumber(:Xio.DiskRest)
            if (v0 >= 0)
            {
                setreg t0, :Store.Entry
                lw t0, $8(t0)
                srl t0, t0, 1               // sectors to KB
                addu s1, s1, t0
            }
        }

        return s1
}


//------------------------------------------------------------------------------
// Returns 1 if a drive is still the one that it was at that count of changes
//------------------------------------------------------------------------------
fnc SameDrive(EE a0, EE a1) \s0,s1                      // place, count
{
    s0 = a0
    s1 = a1
    if (s0 == :Place.Hdd)                   // nobody takes it out
    {
        return 1
    }

    call FindStick()
    setreg t0, :Work
    lw t1, :Work.Usb(t0)
    if (t1 == zero)
    {
        return 0
    }

    lw t1, :Work.UsbChanges(t0)
    xor v0, t1, s1
    sltiu v0, v0, 1
}


//==============================================================================
// Partitions
//==============================================================================

//------------------------------------------------------------------------------
// Mounts a partition, unless it is. Returns its unit, or below 0. The one that was not used
// last makes room.
//------------------------------------------------------------------------------
fnc MountPartition(EE a0) \s0,s1,s2                     // name
{
    s0 = a0
    setreg s2, :Store
    for (s1 = 0; s1 < 2; s1++)
    {
        call MountName(s1)
        call SameText(v0, s0)
        if (v0 != zero)
        {
            sw s1, :Store.Last(s2)
            return s1
        }
    }

    lw s1, :Store.Last(s2)
    xori s1, s1, 1
    call UnmountUnit(s1)
    if (v0 < 0)
    {
        return
    }

    call ClearDriveArgs()
    call AddText(:Store.Args, :Text.HddDevice)
    call AddText(v0, s0)
    setreg a0, :Store.Args
    addiu a0, a0, :Xio.Name
    call UnitName(a0, s1)
    lw t0, :Store.ReadOnly(s2)
    setreg t1, :Store.Args
    sw t0, $400(t1)
    call DriveCall(:Xio.Mount, 1040)
    if (v0 < 0)
    {
        return
    }

    call MountName(s1)
    call AddText(v0, s0)
    sw s1, :Store.Last(s2)
    return s1
}


//------------------------------------------------------------------------------
fnc UnmountUnit(EE a0) \s0                              // returns 0, or below 0
{
    s0 = a0
    call MountName(s0)
    lbu t0, $0(v0)
    if (t0 == zero)
    {
        return 0
    }

    sb zero, $0(v0)
    call ClearDriveArgs()
    call UnitName(:Store.Args, s0)
    call DriveCall(:Xio.Unmount, 512)
}


//------------------------------------------------------------------------------
// After a job: everything goes to the disk
//------------------------------------------------------------------------------
fnc ReleaseDisk(void)
{
    setreg t0, :Work
    lw t0, :Work.Hdd(t0)
    if (t0 != zero)
    {
        call UnmountUnit(0)
        call UnmountUnit(1)
    }
}


//------------------------------------------------------------------------------
fnc MountName(EE a0)                                    // unit; returns where its partition's name is
{
    setreg v0, :Store.Mounts
    sll t0, a0, 6
    addu v0, v0, t0
}


//------------------------------------------------------------------------------
// Writes pfs0: or pfs1: and returns the end
//------------------------------------------------------------------------------
fnc UnitName(EE a0, EE a1) \s0,s1                       // where to, unit
{
    s0 = a0
    s1 = a1
    call AddText(s0, :Text.PfsDevice)
    addiu t0, s1, 48
    sb t0, $3(s0)
}


//------------------------------------------------------------------------------
// Gives a partition an empty file system
//------------------------------------------------------------------------------
fnc FormatPart(EE a0) \s0                               // hdd0: and its name; returns below 0 if it fails
{
    s0 = a0
    call ClearDriveArgs()
    call AddText(:Store.Args, :Text.PfsDevice)
    setreg a0, :Store.Args
    addiu a0, a0, 128
    call AddText(a0, s0)
    setreg t0, :Store.Args
    ori t1, zero, 8192                      // bytes of a zone
    sw t1, $280(t0)
    addiu t1, zero, 4
    sw t1, $480(t0)
    call DriveCall(:Xio.Format, 1168)
}


//------------------------------------------------------------------------------
// Formats the hard disk: HDD makes an empty table and the partitions of the system, then each
// of them gets its file system from PFS. Returns 0, or a text why it failed.
//------------------------------------------------------------------------------
fnc FormatDisk(void) \s0,s1
{
    setreg t0, :Files
    addiu t1, zero, 5                       // steps
    sw t1, :Work.Total(t0)
    call WaitPicture()
    call ClearDriveArgs()
    call AddText(:Store.Args, :Text.HddDevice)
    call DriveCall(:Xio.Format, 1168)
    s1 = v0
    setreg s0, :FormatDisk.parts

    FormatDisk.next:
        bltz s1, :FormatDisk.end
        nop

        call CountDone(1)
        call WaitPicture()                  // the bar has moved
        lw t0, $0(s0)
        beq t0, zero, :FormatDisk.end
        nop

        lw a0, $0(s0)
        call FormatPart(a0)
        s1 = v0
        beq zero, zero, :FormatDisk.next
        addiu s0, s0, 4

    FormatDisk.end:
        call FindDisk()
        if (s1 < 0)
        {
            return :Text.NotFormatted
        }

        return 0
}

FormatDisk.parts:
    hexcode :Text.PartNet
    hexcode :Text.PartSystem
    hexcode :Text.PartConf
    hexcode :Text.PartCommon
    hexcode 0

string Text.PartNet "hdd0:__net"
string Text.PartSystem "hdd0:__system"
string Text.PartConf "hdd0:__sysconf"
string Text.PartCommon "hdd0:__common"
string Text.NotFormatted "It cannot be formatted"


//==============================================================================
// Paths
//==============================================================================

//------------------------------------------------------------------------------
// Writes the path for FILEXIO to Store.Path. Returns 0 if it is too long, not clear, or in a
// partition that cannot be mounted.
//------------------------------------------------------------------------------
fnc DrivePath(EE a0, EE a1) \s0,s1,s2                   // place, path: empty, or /name/name
{
    s0 = a1
    setreg a1, :Text.MassDevice
    if (a0 == :Place.Hdd)
    {
        setreg a1, :Text.HddDevice
    }

    call AddText(:Store.Path, a1)
    s1 = v0                                 // s1 = its end
    setreg t0, :Store
    sw s1, :Store.First(t0)

    DrivePath.name:
        lbu t0, $0(s0)
        if (t0 == zero)
        {
            return 1
        }

        addiu s0, s0, 1                     // the /
        setreg t1, :Store
        lw t1, :Store.First(t1)
        if (s1 != t1)
        {
            addiu t0, zero, 47
            sb t0, $0(s1)
            addiu s1, s1, 1
        }

        s2 = s1                             // s2 = start of the name

    DrivePath.copy:
        lbu t0, $0(s0)
        beq t0, zero, :DrivePath.end
        addiu t1, zero, 47

        beq t0, t1, :DrivePath.end
        nop

        sb t0, $0(s1)
        addiu s1, s1, 1
        setreg t1, :Store.Path
        subu t1, s1, t1
        if (t1 > :Drive.Longest)
        {
            return 0
        }

        beq zero, zero, :DrivePath.copy
        addiu s0, s0, 1

    DrivePath.end:
        sb zero, $0(s1)
        subu t0, s1, s2
        if (t0 == 31)
        {
            call FullDriveName(s2)
            s1 = v0
            if (s1 == zero)
            {
                return 0
            }
        }

        call OnPartitions()
        beq v0, zero, :DrivePath.name
        nop

        call MountPartition(s2)             // the name was that of a partition
        if (v0 < 0)
        {
            return 0
        }

        a1 = v0
        call UnitName(:Store.Path, a1)
        s1 = v0
        addiu t0, zero, 47
        sb t0, $0(s1)
        addiu s1, s1, 1
        sb zero, $0(s1)
        setreg t0, :Store
        sw s1, :Store.First(t0)
        beq zero, zero, :DrivePath.name
        nop
}


//------------------------------------------------------------------------------
fnc OnPartitions(void)                                  // returns 1 if Store.Path is on hdd0:
{
    setreg t0, :Store.Path
    lbu t0, $0(t0)
    xori t0, t0, 104                        // h
    sltiu v0, t0, 1
}


//------------------------------------------------------------------------------
// Replaces the last name in Store.Path by the one in its folder that starts with it. If there is
// none it stays. Returns the end of the path, or 0.
//------------------------------------------------------------------------------
fnc FullDriveName(EE a0) \s0,s1,s2                      // where the name is
{
    s0 = a0
    call AddText(:Store.Short, s0)
    sb zero, $0(s0)
    s1 = 0                                  // s1 = names that fit
    call OpenDriveDir()
    s2 = v0
    bltz s2, :FullDriveName.none
    nop

    FullDriveName.next:
        call ReadDriveDir(s2)
        blez v0, :FullDriveName.close
        nop

        setreg a0, :Store.Entry
        addiu a0, a0, :State.Name
        call PathStart(a0, :Store.Short)
        beq v0, zero, :FullDriveName.next
        nop

        addiu s1, s1, 1
        setreg a1, :Store.Entry
        addiu a1, a1, :State.Name
        call AddText(:Store.Long, a1)
        beq zero, zero, :FullDriveName.next
        nop

    FullDriveName.close:
        call CloseDriveDir(s2)

    FullDriveName.none:
        if (s1 > 1)
        {
            return 0
        }

    setreg a1, :Store.Short
    if (s1 != zero)
    {
        setreg a1, :Store.Long
    }

    call AddText(s0, a1)
    setreg t0, :Store.Path
    subu t0, v0, t0
    if (t0 > :Drive.Longest)
    {
        return 0
    }
}


//------------------------------------------------------------------------------
// KeepHostName for a copy from or to a drive: it gets the whole name of the original
//------------------------------------------------------------------------------
fnc KeepDriveName(EE a0) \s0,s1                         // number of the node
{
    s0 = a0
    setreg s1, :Files
    lw t0, :Work.From(s1)
    lw t1, :Files.Place(s1)
    lw t2, :Work.OldName(s1)
    if (t0 < :Place.Host)                   // cards and discs have no longer names
    {
        return
    }

    if (t1 < :Place.Host)
    {
        return
    }

    if (t0 == :Place.Host)
    {
        if (t1 == :Place.Host)
        {
            return
        }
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
    lw a0, :Work.From(s1)
    if (a0 == :Place.Host)
    {
        call HostPath(:Work.Path)
        if (v0 == zero)
        {
            return
        }

        call LastName()
    }
    else
    {
        call DrivePath(a0, :Work.Path)
        if (v0 == zero)
        {
            return
        }

        call LastDriveName()
    }

    a1 = v0
    call AddText(:Host.Name, a1)
}


//------------------------------------------------------------------------------
fnc LastDriveName(void)                                 // returns where it is in Store.Path
{
    setreg t0, :Store
    lw t0, :Store.First(t0)
    daddu v0, t0, zero
    addiu t2, zero, 47                      // /

    LastDriveName.next:
        lbu t1, $0(t0)
        beq t1, zero, :LastDriveName.end
        addiu t0, t0, 1

        bne t1, t2, :LastDriveName.next
        nop

        beq zero, zero, :LastDriveName.next
        daddu v0, t0, zero

    LastDriveName.end:
}


//==============================================================================
// Calls
//==============================================================================

//------------------------------------------------------------------------------
fnc ClearDriveArgs(void)
{
    call ClearQuads(:Store.Args, 260)
}


//------------------------------------------------------------------------------
// Calls a function with Store.Args. Returns its answer.
//------------------------------------------------------------------------------
fnc DriveCall(EE a0, EE a1) \s0                         // function, bytes of arguments
{
    setreg t0, :Rpc
    setreg t1, :Store.Args.Bus
    sw t1, :Rpc.From(t0)
    daddu t1, a1, zero
    daddu a1, a0, zero
    daddu a2, t1, zero
    call IopCall(:Rpc.Drives, a1, a2)
    setreg t0, :Rpc
    sw zero, :Rpc.From(t0)
}


//------------------------------------------------------------------------------
// Calls a function that takes the path in Store.Path, and two words after it
//------------------------------------------------------------------------------
fnc DriveNameCall(EE a0, EE a1, EE a2) \s0,s1,s2        // function, words
{
    s0 = a0
    s1 = a1
    s2 = a2
    call ClearDriveArgs()
    call AddText(:Store.Args, :Store.Path)
    setreg t0, :Store.Args
    sw s1, $200(t0)
    sw s2, $204(t0)
    call DriveCall(s0, 528)
}


//------------------------------------------------------------------------------
fnc DriveFileCall(EE a0, EE a1, EE a2, EE a3) \s0,s1,s2,s3
{                                                       // function, file, address, bytes
    s0 = a0
    s1 = a1
    s2 = a2
    s3 = a3
    call ClearDriveArgs()
    setreg t0, :Store.Args
    setreg t1, $1fffffff                    // the address for the IOP
    and t2, s1, t1
    sw t2, $00(t0)
    and t2, s2, t1
    sw t2, $04(t0)
    sw s3, $08(t0)
    if (s0 == :Xio.Read)
    {
        setreg t1, :Store.Ends.Bus
        sw t1, $0c(t0)
    }

    call DriveCall(s0, 32)
}


//------------------------------------------------------------------------------
fnc OpenDriveDir(void)                                  // the folder in Store.Path
{
    call DriveNameCall(:Xio.OpenDir, 0, 0)
}


//------------------------------------------------------------------------------
fnc CloseDriveDir(EE a0)
{
    daddu a1, a0, zero
    call DriveFileCall(:Xio.CloseDir, a1, 0, 0)
}


//------------------------------------------------------------------------------
// Reads the next entry to Store.Entry. Returns 0 at the end, or below 0. Of the partitions only
// those with files count, and not the further parts of one.
//------------------------------------------------------------------------------
fnc ReadDriveDir(EE a0) \s0,s1                          // folder
{
    s0 = a0

    ReadDriveDir.next:
        call DriveFileCall(:Xio.ReadDir, s0, :Store.Entry.Bus, 0)
        s1 = v0
        if (s1 <= 0)
        {
            return s1
        }

        call OnPartitions()
        if (v0 == zero)
        {
            return s1
        }

        setreg t0, :Store.Entry
        lw t1, :State.Mode(t0)
        lw t2, :State.Flags(t0)
        andi t2, t2, 1
        bne t2, zero, :ReadDriveDir.next
        addiu t2, zero, :Partition.Files

        bne t1, t2, :ReadDriveDir.next
        nop

    ori t1, zero, $11ff                     // to the lists it is a folder
    sw t1, :State.Mode(t0)
    return s1
}


//------------------------------------------------------------------------------
// Reads the state of a file or folder to Store.Entry. Returns below 0 if there is none.
//------------------------------------------------------------------------------
fnc DriveState(EE a0, EE a1)                            // place, path
{
    call DrivePath(a0, a1)
    if (v0 == zero)
    {
        return -1
    }

    call DriveNameCall(:Xio.GetStat, :Store.Entry.Bus, 0)
}


//------------------------------------------------------------------------------
// devctl of the device in Store.Path
//------------------------------------------------------------------------------
fnc DriveNumber(EE a0) \s0                              // command
{
    s0 = a0
    call ClearDriveArgs()
    call AddText(:Store.Args, :Store.Path)
    setreg t0, :Store.Args
    sb zero, $6(t0)                         // mass0: and pfs0:/ keep what the device needs
    addiu t0, t0, $1000
    sw s0, $0(t0)
    if (s0 == :Xio.DiskRest)                // it gives its number as data: 4 bytes, which come
    {                                       // to Store.Entry behind their address and size
        setreg t1, :Store.Entry.Bus
        sw t1, $8(t0)
        addiu t2, zero, 4
        sw t2, $c(t0)
        sw t1, $10(t0)
    }

    call DriveCall(:Xio.Devctl, 4128)
}


//==============================================================================
// Files
//==============================================================================

//------------------------------------------------------------------------------
// Returns the number of the file, 0 for a new folder, or below 0 if it failed
//------------------------------------------------------------------------------
fnc DriveOpen(EE a0, EE a1, EE a2) \s0                  // place, path, one of the Open numbers
{
    s0 = a2
    call DrivePath(a0, a1)
    if (v0 == zero)
    {
        return -1
    }

    if (s0 == :Open.Read)
    {
        call DriveNameCall(:Xio.Open, 1, 0)
        goto :DriveOpen.file
    }

    setreg t0, :Host.Name                   // see KeepDriveName
    lbu t1, $0(t0)
    if (t1 != zero)
    {
        call LastDriveName()
        a0 = v0
        call AddText(a0, :Host.Name)
        setreg t0, :Host.Name
        sb zero, $0(t0)
        setreg t0, :Store.Path
        subu t0, v0, t0
        if (t0 > :Drive.Longest)
        {
            return -1
        }
    }

    if (s0 == :Open.Folder)
    {
        call DriveNameCall(:Xio.MakeDir, $1ff, 0)
        return
    }

    call DriveNameCall(:Xio.Open, $0a02, $1ff)  // to write, new, and only if there is none

    DriveOpen.file:
        if (v0 >= 0)
        {
            lui t0, :Drive.File
            or v0, v0, t0
        }
}


//------------------------------------------------------------------------------
fnc DriveNumberOf(EE a0)                                // returns a file's number without Drive.File
{
    lui t0, :Drive.File
    xor v0, a0, t0
}


//------------------------------------------------------------------------------
fnc DriveClose(EE a0)                                   // file; returns 0, or below 0
{
    call DriveNumberOf(a0)
    a1 = v0
    call DriveFileCall(:Xio.Close, a1, 0, 0)
}


//------------------------------------------------------------------------------
fnc DriveRead(EE a0, EE a1, EE a2) \s0,s1,s2            // file, where to: a multiple of 64, bytes;
{                                                       // returns the bytes
    s1 = a1
    s2 = a2
    call DriveNumberOf(a0)
    s0 = v0
    setreg t0, :Store.Ends
    sq zero, $00(t0)
    call DriveFileCall(:Xio.Read, s0, s1, s2)
    s0 = v0
    setreg t0, :Store.Ends                  // what does not fill 64 bytes comes back there
    lw a0, $0c(t0)
    addiu a1, t0, $50
    lw a2, $04(t0)
    call CopyEnd(a0, a1, a2)
    return s0
}


//------------------------------------------------------------------------------
fnc DriveWrite(EE a0, EE a1, EE a2) \s0,s1,s2           // file, from, bytes; returns the bytes
{
    s1 = a1
    s2 = a2
    call DriveNumberOf(a0)
    s0 = v0
    call DriveFileCall(:Xio.Write, s0, s1, s2)
}


//------------------------------------------------------------------------------
fnc DriveDelete(EE a0, EE a1)                           // place, path; returns 0, or below 0
{
    call DriveState(a0, a1)
    if (v0 < 0)
    {
        return
    }

    setreg t0, :Store.Entry
    lw t0, :State.Mode(t0)
    srl t0, t0, 12
    if (t0 == 1)
    {
        call DriveNameCall(:Xio.RemoveDir, 0, 0)
        return
    }

    call DriveNameCall(:Xio.Remove, 0, 0)
}


//------------------------------------------------------------------------------
// Gives a file or folder another name in its folder; returns 0, or below 0
//------------------------------------------------------------------------------
fnc DriveRename(EE a0, EE a1, EE a2) \s0                // place, path, new name
{
    s0 = a2
    call DrivePath(a0, a1)
    if (v0 == zero)
    {
        return -1
    }

    call ClearDriveArgs()
    call AddText(:Store.Args, :Store.Path)
    call LastDriveName()
    a0 = v0
    call AddText(a0, s0)
    setreg a0, :Store.Args
    addiu a0, a0, :Xio.Name
    call AddText(a0, :Store.Path)
    call DriveCall(:Xio.Rename, 1024)
}


//------------------------------------------------------------------------------
fnc DriveSetDates(EE a0, EE a1, EE a2) \s0              // place, path, entry
{
    s0 = a2
    call DrivePath(a0, a1)
    if (v0 == zero)
    {
        return -1
    }

    setreg t0, :Store.Entry
    sq zero, $00(t0)
    sq zero, $10(t0)
    sq zero, $20(t0)
    sq zero, $30(t0)
    lw t1, $00(s0)
    sw t1, :State.Created(t0)
    lw t1, $04(s0)
    sw t1, $10(t0)
    lw t1, $08(s0)
    sw t1, :State.Changed(t0)
    lw t1, $0c(s0)
    sw t1, $20(t0)
    call DriveNameCall(:Xio.SetStat, :Store.Entry.Bus, $28)
}


//------------------------------------------------------------------------------
// Returns the free space in KB of a stick, or of the partition that is open in Files & Storage,
// or below 0. Store.Zone is what the smallest file takes, in KB.
//------------------------------------------------------------------------------
fnc DriveFree(EE a0)                                    // place
{
    call DrivePath(a0, :Files.Path)
    if (v0 == zero)
    {
        return -1
    }

    call DeviceFree()
}


//------------------------------------------------------------------------------
fnc DeviceFree(void) \s0,s1                             // the same for the device in Store.Path
{
    call DriveNumber(:Xio.ZoneSize)
    s0 = v0
    if (s0 <= 0)
    {
        return -1
    }

    call DriveNumber(:Xio.ZoneFree)
    s1 = v0
    if (s1 < 0)
    {
        return -1
    }

    setreg t0, :Store
    addiu t1, s0, 1023
    srl t1, t1, 10
    sw t1, :Store.Zone(t0)
    srl t1, s0, 10
    if (t1 == zero)                         // 512 bytes
    {
        srl v0, s1, 1
        return
    }

    multu s1, t1
    mflo v0
    mfhi t2
    if (t2 != zero)
    {
        v0 = -1
    }

    if (v0 < 0)                             // 2 TB or more
    {
        setreg v0, $7fffffff
    }
}


//==============================================================================
// Entries
//==============================================================================

//------------------------------------------------------------------------------
// Writes the entry of a file or folder. Returns 1, or below 0 if there is none.
//------------------------------------------------------------------------------
fnc DriveFind(EE a0, EE a1, EE a2) \s0                  // place, path, where to
{
    s0 = a2
    call DriveState(a0, a1)
    if (v0 < 0)
    {
        return
    }

    call LastDriveName()
    a0 = v0
    call TakeDriveEntry(a0, s0)
    return 1
}


//------------------------------------------------------------------------------
// Returns how many entries, or below 0
//------------------------------------------------------------------------------
fnc ListDrive(EE a0, EE a1, EE a2) \s0,s1,s2            // place, path, where to
{
    s1 = a2
    s2 = 0                                  // s2 = entries
    call DrivePath(a0, a1)
    if (v0 == zero)
    {
        return -1
    }

    call OpenDriveDir()
    s0 = v0
    if (s0 < 0)
    {
        return
    }

    ListDrive.next:
        call ReadDriveDir(s0)
        if (v0 < 0)
        {
            s2 = -1
        }

        blez v0, :ListDrive.close
        setreg a0, :Store.Entry

        addiu a0, a0, :State.Name
        lbu t0, $0(a0)
        if (t0 == 46)                       // . and .. are not wanted
        {
            lbu t0, $1(a0)
            beq t0, zero, :ListDrive.next
            nop

            if (t0 == 46)
            {
                lbu t0, $2(a0)
                beq t0, zero, :ListDrive.next
                nop
            }
        }

        call TakeDriveEntry(a0, s1)
        addiu s1, s1, 64
        addiu s2, s2, 1
        if (s2 < :Drive.Most)
        {
            goto :ListDrive.next
        }

    ListDrive.close:
        call CloseDriveDir(s0)
        return s2
}


//------------------------------------------------------------------------------
fnc TakeDriveEntry(EE a0, EE a1)                        // name, where to; the rest from Store.Entry
{
    setreg t0, :Store.Entry
    sq zero, $00(a1)
    sq zero, $10(a1)
    sq zero, $20(a1)
    sq zero, $30(a1)
    lw t1, :State.Created(t0)
    sw t1, $00(a1)
    lw t1, $10(t0)
    sw t1, $04(a1)
    lw t1, :State.Changed(t0)
    sw t1, $08(a1)
    lw t1, $20(t0)
    sw t1, $0c(a1)
    lw t1, :State.Size(t0)
    lw t2, :State.SizeHigh(t0)
    if (t2 != zero)
    {
        addiu t1, zero, -1
    }

    sw t1, :File.Size(a1)
    lw t1, :State.Mode(t0)
    srl t2, t1, 6                           // the rights of the owner, or of everybody
    or t2, t2, t1
    andi t2, t2, 7
    srl t1, t1, 12
    ori t3, zero, $8490                     // a file
    if (t1 == 1)
    {
        ori t3, zero, $8420                 // a folder
    }

    or t3, t3, t2
    sh t3, :File.Attributes(a1)
    addiu t3, zero, 31

    TakeDriveEntry.name:
        lbu t1, $0(a0)
        beq t1, zero, :TakeDriveEntry.end
        addiu a0, a0, 1

        sb t1, :File.Name(a1)
        addiu t3, t3, -1
        bne t3, zero, :TakeDriveEntry.name
        addiu a1, a1, 1

    TakeDriveEntry.end:
}

string Text.MassDevice "mass0:/"
string Text.HddDevice "hdd0:"
string Text.PfsDevice "pfs0:"
