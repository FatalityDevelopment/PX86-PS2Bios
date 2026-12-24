/*******************************************************************************
 USBMASS - memory sticks, disks and card readers on USB: library usbmass 1.1

 A driver for USBD. It takes the devices of the mass storage class that carry SCSI
 commands in bulk transfers, asks them for size and write protection, and looks for
 volumes on them: a partition table of either kind (MBR, GPT), or a file system
 from the first sector on. Only volumes with FAT or exFAT count. A file system
 module reads and writes their sectors through the library.

 A volume has a serial number that is never used again. After the stick is pulled
 out, or the card in a reader changes, all calls with the old number fail with -19.
 ******************************************************************************/

ModuleId:
    hexcode :ModuleId.name
    hexcode $00000101

string ModuleId.name "usbmass"


define Error.Device     -19
define Error.Broken     -5
define Error.Protected  -30
define Error.Invalid    -22

// What a disk is doing
define Disk.New         1
define Disk.Ready       2
define Disk.Dead        3                  // three resets in a row did not help
define Disk.Gone        4
define Late             $1000              // result of a transfer that did not end in time

// How a command ended
define End.Good         0
define End.Check        1                  // the device can say why
define End.Lost         2                  // out of step: the device must be reset

// A transfer that runs
define Slot.SlotDisk    $00
define Slot.Result      $04
define Slot.Count       $08
define Slot.SlotSize    $0c
define SlotSize         16

define Disk.State       $00                // 0 = free
define Disk.Id          $04                // number of the device
define Disk.Face        $08                // its interface
define Disk.Config      $0c
define Disk.Zero        $10                // pipes
define Disk.In          $14
define Disk.Out         $18
define Disk.Lock        $1c
define Disk.Event       $20                // 1 a transfer ended, 2 it took too long, 4 pulled out
define Disk.Bits        $24
define Disk.Tag         $28
define Disk.Resets      $2c
define Disk.Clock       $30
define Disk.Setup       $38
define Disk.Cbw         $40
define Disk.Csw         $60
define Disk.Slots       $70
define Disk.InDesc      $c0
define Disk.OutDesc     $c8
define DiskSize         232

// A medium in a disk: a card reader has more than one
define Unit.Of          $00                // disk; 0 = free
define Unit.Lun         $04
define Unit.Ready       $08                // 0 no medium, 1 ready, -1 not for us
define Unit.Size        $0c                // bytes in a sector
define Unit.Sectors     $10
define Unit.Flags       $14                // 1 write protected, 2 does not know SYNCHRONIZE CACHE
define UnitSize         24

define Volume.Serial    $00
define Volume.On        $04
define Volume.First     $08
define Volume.Length    $0c
define VolumeSize       16

define Disks.Count      4
define Units.Count      8
define Volumes.Count    8

define My.Work          $00                // 4 KB, used by the thread
define My.Events        $04                // 1 something was plugged in or pulled out, 2 time to look for cards
define My.Seen          $08
define My.Alarm         $0c
define My.Busy          $14                // disks that are being looked at
define My.Serials       $18
define My.Disks         $1c                // Disks.Count * DiskSize
define My.Units         $3bc
define My.Volumes       $47c


//==============================================================================
// Start
//==============================================================================

//------------------------------------------------------------------------------
fnc Start(void) \s0,s1,s2
{
    // s1 = n, s2 = k
    setreg s0, :My
    setreg a0, :Library                     // there is one already: leave
    jal :QueryLibrary
    nop

    bne v0, zero, :Start.end
    addiu v0, zero, 1

    setreg a0, :Usbd                        // no USBD, so no controller
    jal :QueryLibrary
    nop

    beq v0, zero, :Start.end
    addiu v0, zero, 1

    addiu a0, zero, 0
    addiu a1, zero, $1000
    jal :AllocMemory
    addiu a2, zero, 0

    sw v0, :My.Work(s0)
    lw v0, :My.Work(s0)
    beq v0, zero, :Start.end
    addiu v0, zero, 1

    setreg a0, :Library
    jal :RegisterLibrary
    nop

    setreg a0, :EventParam
    jal :CreateEvent
    nop

    sw v0, :My.Events(s0)
    addiu s1, zero, 0

    Start.loop:
        sltiu v0, s1, :Disks.Count
        beq v0, zero, :Start.done
        addiu v0, s0, :My.Disks

        addiu v1, zero, :DiskSize
        multu s1, v1
        mflo v1
        setreg a0, :LockParam
        jal :CreateSema
        addu s2, v0, v1

        setreg a0, :EventParam
        jal :CreateEvent
        sw v0, :Disk.Lock(s2)

        sw v0, :Disk.Event(s2)
        beq zero, zero, :Start.loop
        addiu s1, s1, 1

    Start.done:
        addiu v0, zero, 1                   // until USBD had time to look at its ports
        setreg a0, :ThreadParam
        jal :CreateThread
        sw v0, :My.Busy(s0)

        addu a0, v0, zero
        jal :StartThread
        addiu a1, zero, 0

        setreg a0, :Driver
        jal :RegisterLdd
        nop

        addu v0, zero, zero

    Start.end:
        nop
}

LockParam:
    hexcode 0
    hexcode 0
    hexcode 1
    hexcode 1

EventParam:
    hexcode 2
    hexcode 0
    hexcode 0

ThreadParam:
    hexcode $2000000
    hexcode 0
    hexcode :Main
    hexcode $1000
    hexcode $28

Driver:
    hexcode 0
    hexcode 0
    hexcode :Text.Usbmass
    hexcode :Probe
    hexcode :Connect
    hexcode :Disconnect
    hexcode 0
    hexcode 0
    hexcode 0
    hexcode 0
    hexcode 0
    hexcode 0

Usbd:
    hexcode 0
    hexcode 0
    hexcode $101
    hexcode $64627375
    hexcode 0


//------------------------------------------------------------------------------
// "usbd"
//------------------------------------------------------------------------------
Library:
    hexcode $41c00000
    hexcode 0
    hexcode $101
    hexcode $6d627375
    hexcode $737361                         // "usbmass"
    hexcode :Nothing                        // 0
    hexcode :Nothing                        // 1
    hexcode :Nothing                        // 2
    hexcode :Nothing                        // 3
    hexcode :GetVolume                      // 4
    hexcode :ReadVolume                     // 5
    hexcode :WriteVolume                    // 6
    hexcode :FlushVolume                    // 7
    hexcode :StopVolume                     // 8
    hexcode :CheckVolume                    // 9
    hexcode 0


//------------------------------------------------------------------------------
Nothing:
    jr ra
    addu v0, zero, zero


//==============================================================================
// The library
//==============================================================================

//------------------------------------------------------------------------------
// GetVolume(n, result): serial number, bytes in a sector, sectors, 1 if write protected.
// 0, or -19 if there are not so many. Waits while a new device is being looked at.
//------------------------------------------------------------------------------
fnc GetVolume(EE a0, EE a1) \s0,s1,s2,s3
{
    // s1 = tries, s2 = v, s3 = to
    addu s3, a1, zero
    setreg s0, :My
    sltiu v0, a0, :Volumes.Count
    beq v0, zero, :GetVolume.end
    addiu v0, zero, :Error.Device

    addiu v0, s0, :My.Volumes
    sll v1, a0, 4
    addu s2, v0, v1
    addiu s1, zero, 0

    GetVolume.loop:
        lw v0, :Volume.Serial(s2)
        bne v0, zero, :GetVolume.done
        nop

        lw v0, :My.Busy(s0)
        beq v0, zero, :GetVolume.skip3
        addiu v0, zero, $1f4

        bne s1, v0, :GetVolume.skip2
        nop

    GetVolume.skip3:
        beq zero, zero, :GetVolume.end
        addiu v0, zero, :Error.Device

    GetVolume.skip2:
        jal :DelayThread
        addiu a0, zero, $4e20

        beq zero, zero, :GetVolume.loop
        addiu s1, s1, 1

    GetVolume.done:
        lw v0, :Volume.On(s2)
        lw v1, :Volume.Serial(s2)
        sw v1, $0(s3)
        lw v1, :Unit.Size(v0)
        sw v1, $4(s3)
        lw v1, :Volume.Length(s2)
        sw v1, $8(s3)
        lw v0, :Unit.Flags(v0)
        andi v0, v0, 1
        sw v0, $c(s3)
        addu v0, zero, zero

    GetVolume.end:
        nop
}


//------------------------------------------------------------------------------
// ReadVolume(serial, sector, count, buffer): 0 or an error. The buffer starts at a multiple of 4.
//------------------------------------------------------------------------------
fnc ReadVolume(EE a0, EE a1, EE a2, EE a3)
{
    addiu sp, sp, -24
    addiu v0, zero, 40
    jal :Sectors10
    sw v0, $10(sp)

    addiu sp, sp, 24
}


//------------------------------------------------------------------------------
fnc WriteVolume(EE a0, EE a1, EE a2, EE a3)
{
    addiu sp, sp, -24
    addiu v0, zero, 42
    jal :Sectors10
    sw v0, $10(sp)

    addiu sp, sp, 24
}


//------------------------------------------------------------------------------
fnc Sectors10(EE a0, EE a1, EE a2, EE a3) \s0,s1,s2,s3,s4
{
    // s0 = sector, s1 = op, s2 = serial, s3 = data, s4 = count
    addiu sp, sp, -24
    addu s2, a0, zero
    addu s0, a1, zero
    addu s4, a2, zero
    addu s3, a3, zero
    lw s1, $50(sp)
    jal :FindVolume
    addu a0, s2, zero

    bne v0, zero, :Sectors10.skip
    nop

    beq zero, zero, :Sectors10.end
    addiu v0, zero, :Error.Device

    Sectors10.skip:
        lw v1, :Volume.Length(v0)
        sltu v1, v1, s0
        bne v1, zero, :Sectors10.skip3
        nop

        lw v1, :Volume.Length(v0)
        subu v1, v1, s0
        sltu v1, v1, s4
        bne v1, zero, :Sectors10.skip3
        andi v1, s3, 3

        beq v1, zero, :Sectors10.skip2
        nop

    Sectors10.skip3:
        beq zero, zero, :Sectors10.end
        addiu v0, zero, :Error.Invalid

    Sectors10.skip2:
        addiu v1, zero, 42
        bne s1, v1, :Sectors10.skip4
        lw a0, :Volume.On(v0)

        lw v1, :Unit.Flags(a0)
        andi v1, v1, 1
        beq v1, zero, :Sectors10.skip4
        nop

        beq zero, zero, :Sectors10.end
        addiu v0, zero, :Error.Protected

    Sectors10.skip4:
        sw s1, $10(sp)
        sw s2, $14(sp)
        lw v0, :Volume.First(v0)
        addu a1, v0, s0
        addu a2, s4, zero
        jal :Move
        addu a3, s3, zero

    Sectors10.end:
        addiu sp, sp, 24
}


//------------------------------------------------------------------------------
// The device writes what it still keeps in its own memory
//------------------------------------------------------------------------------
fnc FlushVolume(EE a0) \s0
{
    // s0 = u
    jal :FindVolume
    nop

    bne v0, zero, :FlushVolume.skip
    nop

    beq zero, zero, :FlushVolume.end
    addiu v0, zero, :Error.Device

    FlushVolume.skip:
        lw s0, :Volume.On(v0)
        lw v0, :Unit.Flags(s0)
        andi v0, v0, 2
        bne v0, zero, :FlushVolume.end
        addu v0, zero, zero

        addu a0, s0, zero
        addiu a1, zero, 53
        jal :Simple
        addiu a2, zero, 0

        addiu v1, zero, :Error.Invalid      // many do not know it, and keep nothing
        bne v0, v1, :FlushVolume.skip3
        nop

        lw v0, :Unit.Flags(s0)
        ori v0, v0, 2
        sw v0, :Unit.Flags(s0)
        addiu v0, zero, 0

    FlushVolume.skip3:

    FlushVolume.end:
        nop
}


//------------------------------------------------------------------------------
// The medium will be pulled out: it stops, and its volumes are gone until then
//------------------------------------------------------------------------------
fnc StopVolume(EE a0) \s0,s1
{
    // s0 = u, s1 = r/serial
    addu s1, a0, zero
    jal :FindVolume
    addu a0, s1, zero

    bne v0, zero, :StopVolume.skip
    nop

    beq zero, zero, :StopVolume.end
    addiu v0, zero, :Error.Device

    StopVolume.skip:
        lw s0, :Volume.On(v0)
        jal :FlushVolume
        addu a0, s1, zero

        addu s1, v0, zero
        addu a0, s0, zero
        addiu a1, zero, 27
        jal :Simple
        addiu a2, zero, 0

        addiu v0, zero, -1
        sw v0, :Unit.Ready(s0)
        jal :DropVolumes
        addu a0, s0, zero

        addu v0, s1, zero

    StopVolume.end:
        nop
}


//------------------------------------------------------------------------------
// 0 while a volume is there, then -19
//------------------------------------------------------------------------------
fnc CheckVolume(EE a0)
{
    jal :FindVolume
    nop

    beq v0, zero, :CheckVolume.end
    addiu v0, zero, :Error.Device

    addu v0, zero, zero

    CheckVolume.end:
        nop
}


//------------------------------------------------------------------------------
FindVolume:
    setreg v0, :My
    addiu v0, v0, :My.Volumes
    addiu v1, zero, 0

    FindVolume.loop:
        sltiu t0, v1, :Volumes.Count
        beq t0, zero, :FindVolume.done
        nop

        lw t0, :Volume.Serial(v0)
        bne t0, a0, :FindVolume.skip
        nop

        beq a0, zero, :FindVolume.skip
        nop

        jr ra
        nop

    FindVolume.skip:
        addiu v0, v0, :VolumeSize
        beq zero, zero, :FindVolume.loop
        addiu v1, v1, 1

    FindVolume.done:
        jr ra
        addu v0, zero, zero


//------------------------------------------------------------------------------
DropVolumes:
    setreg v0, :My
    addiu v0, v0, :My.Volumes
    addiu v1, zero, 0

    DropVolumes.loop:
        sltiu t0, v1, :Volumes.Count
        beq t0, zero, :DropVolumes.end
        nop

        lw t0, :Volume.On(v0)
        bne t0, a0, :DropVolumes.skip
        nop

        sw zero, :Volume.Serial(v0)

    DropVolumes.skip:
        addiu v0, v0, :VolumeSize
        beq zero, zero, :DropVolumes.loop
        addiu v1, v1, 1

    DropVolumes.end:
        jr ra
        nop


//==============================================================================
// What USBD calls
//==============================================================================

//------------------------------------------------------------------------------
// 1 if the device is for this driver and there is room for it
//------------------------------------------------------------------------------
fnc Probe(EE a0) \s0
{
    addiu s0, zero, 0
    jal :FindFace
    addiu a1, zero, 0

    beq v0, zero, :Probe.skip
    nop

    jal :FreeDisk
    nop

    beq v0, zero, :Probe.skip
    nop

    addiu s0, zero, 1

    Probe.skip:
        addu v0, s0, zero
}


//------------------------------------------------------------------------------
FreeDisk:
    setreg v0, :My
    addiu v0, v0, :My.Disks
    addiu v1, zero, 0

    FreeDisk.loop:
        sltiu t0, v1, :Disks.Count
        beq t0, zero, :FreeDisk.done
        nop

        lw t0, :Disk.State(v0)
        bne t0, zero, :FreeDisk.skip
        nop

        jr ra
        nop

    FreeDisk.skip:
        addiu v0, v0, :DiskSize
        beq zero, zero, :FreeDisk.loop
        addiu v1, v1, 1

    FreeDisk.done:
        jr ra
        addu v0, zero, zero


//------------------------------------------------------------------------------
// Looks for an interface of class 8 with SCSI (or older sets that share its commands) over bulk-only transport and
// both its endpoints. Fills in the disk if there is one.
//------------------------------------------------------------------------------
fnc FindFace(EE a0, EE a1) \s0,s1,s2,s3,s4,s5
{
    // s0 = k, s1 = out, s2 = in, s3 = face, s4 = config, s5 = id
    addu s5, a0, zero
    addu s0, a1, zero
    addu a0, s5, zero
    addiu a1, zero, 0
    jal :ScanDescriptor
    addiu a2, zero, 0

    addiu s4, zero, 1
    addiu s2, zero, 0
    addiu s1, zero, 0
    addiu s3, zero, -1

    FindFace.loop:
        beq v0, zero, :FindFace.done
        nop

        lbu v1, $1(v0)
        addiu t0, zero, 2
        bne v1, t0, :FindFace.skip
        nop

        lbu s4, $5(v0)

    FindFace.skip:
        addiu t0, zero, 4
        bne v1, t0, :FindFace.skip2
        nop

        addiu s3, zero, -1
        addiu s2, zero, 0
        addiu s1, zero, 0
        lbu t1, $3(v0)
        bne t1, zero, :FindFace.skip2
        lbu t0, $6(v0)

        lbu t2, $5(v0)
        addiu t1, zero, 8
        bne t2, t1, :FindFace.skip2
        nop

        lbu t2, $7(v0)
        addiu t1, zero, 80
        bne t2, t1, :FindFace.skip2
        addiu t1, zero, 6

        beq t0, t1, :FindFace.skip4
        addiu t1, zero, 5

        beq t0, t1, :FindFace.skip4
        addiu t1, zero, 2

        bne t0, t1, :FindFace.skip2
        nop

    FindFace.skip4:
        lbu s3, $2(v0)

    FindFace.skip2:
        addiu t0, zero, 5
        bne v1, t0, :FindFace.skip5
        addiu v1, zero, -1

        beq s3, v1, :FindFace.skip5
        nop

        lbu v1, $3(v0)
        andi t0, v1, 3
        addiu v1, zero, 2
        bne t0, v1, :FindFace.skip5
        nop

        lbu v1, $2(v0)
        andi v1, v1, 128
        beq v1, zero, :FindFace.skip6
        nop

        beq zero, zero, :FindFace.skip5
        addu s2, v0, zero

    FindFace.skip6:
        addu s1, v0, zero

    FindFace.skip5:
        beq s2, zero, :FindFace.skip7
        nop

        beq s1, zero, :FindFace.skip7
        nop

        beq s0, zero, :FindFace.skip8
        nop

        sw s4, :Disk.Config(s0)
        sw s3, :Disk.Face(s0)
        addiu a0, s0, :Disk.InDesc
        addu a1, s2, zero
        jal :MemCopy
        addiu a2, zero, 7

        addiu a0, s0, :Disk.OutDesc
        addu a1, s1, zero
        jal :MemCopy
        addiu a2, zero, 7

    FindFace.skip8:
        beq zero, zero, :FindFace.end
        addiu v0, zero, 1

    FindFace.skip7:
        addu a0, s5, zero
        addu a1, v0, zero
        jal :ScanDescriptor
        addiu a2, zero, 0

        beq zero, zero, :FindFace.loop
        nop

    FindFace.done:
        addu v0, zero, zero

    FindFace.end:
        nop
}


//------------------------------------------------------------------------------
fnc Connect(EE a0) \s0,s1,s2
{
    // s1 = k, s2 = id
    setreg s0, :My
    jal :FreeDisk
    addu s2, a0, zero

    addu s1, v0, zero
    beq s1, zero, :Connect.end
    addiu v0, zero, -1

    addu a0, s2, zero
    jal :FindFace
    addu a1, s1, zero

    sw s2, :Disk.Id(s1)
    sw zero, :Disk.Resets(s1)
    addu a0, s2, zero
    jal :SetPrivate
    addu a1, s1, zero

    jal :CpuSuspend
    addiu a0, s0, :My.Seen

    lw v0, :My.Busy(s0)
    addiu v0, v0, 1
    sw v0, :My.Busy(s0)
    jal :CpuResume
    lw a0, :My.Seen(s0)

    addiu v0, zero, :Disk.New
    sw v0, :Disk.State(s1)
    lw a0, :My.Events(s0)                   // the thread does the rest: here nothing may wait
    jal :SetEvent
    addiu a1, zero, 1

    addu v0, zero, zero

    Connect.end:
        nop
}


//------------------------------------------------------------------------------
fnc Disconnect(EE a0) \s0,s1
{
    // s1 = k
    setreg s0, :My
    jal :GetPrivate
    nop

    addu s1, v0, zero
    beq s1, zero, :Disconnect.skip2
    addiu v0, s0, :My.Disks

    sltu v0, s1, v0
    bne v0, zero, :Disconnect.skip2
    addiu v0, s0, :My.Units

    sltu v0, s1, v0
    bne v0, zero, :Disconnect.skip
    nop

    Disconnect.skip2:
        beq zero, zero, :Disconnect.end
        addu v0, zero, zero

    Disconnect.skip:
        lw v1, :Disk.State(s1)
        addiu v0, zero, :Disk.New
        bne v1, v0, :Disconnect.skip3
        addiu a0, s0, :My.Seen

        jal :CpuSuspend
        nop

        lw v0, :My.Busy(s0)
        addiu v0, v0, -1
        sw v0, :My.Busy(s0)
        jal :CpuResume
        lw a0, :My.Seen(s0)

    Disconnect.skip3:
        addiu v0, zero, :Disk.Gone
        sw v0, :Disk.State(s1)
        lw a0, :Disk.Event(s1)
        jal :SetEvent
        addiu a1, zero, 4

        lw a0, :My.Events(s0)
        jal :SetEvent
        addiu a1, zero, 1

        addu v0, zero, zero

    Disconnect.end:
        nop
}


//==============================================================================
// The thread
//==============================================================================

//------------------------------------------------------------------------------
fnc Main(void) \s0,s1,s2,s3
{
    // s1 = k/u, s2 = n, s3 = empty
    addiu sp, sp, -32
    setreg s0, :My
    setreg a0, $000f4240
    jal :ToClock
    addiu a1, sp, $18

    addiu a0, sp, $18
    setreg a1, :OnStarted
    jal :SetAlarm
    addiu a2, zero, 0

    Main.loop:
        addiu s2, zero, 0
        addiu s1, s0, :My.Disks

    Main.loop2:
        sltiu v0, s2, :Disks.Count
        beq v0, zero, :Main.done2
        nop

        lw v1, :Disk.State(s1)
        addiu v0, zero, :Disk.Gone
        bne v1, v0, :Main.skip
        addu a0, s1, zero

        jal :Forget
        nop

    Main.skip:
        lw v1, :Disk.State(s1)
        addiu v0, zero, :Disk.New
        bne v1, v0, :Main.skip2
        addu a0, s1, zero

        jal :Meet
        nop

    Main.skip2:
        addiu s1, s1, :DiskSize
        beq zero, zero, :Main.loop2
        addiu s2, s2, 1

    Main.done2:
        addiu s2, zero, 0
        addiu s1, s0, :My.Units
        addiu s3, zero, 0

    Main.loop3:
        sltiu v0, s2, :Units.Count
        beq v0, zero, :Main.done3
        nop

        lw v0, :Unit.Of(s1)
        beq v0, zero, :Main.skip3
        nop

        lw v0, :Unit.Ready(s1)
        bne v0, zero, :Main.skip3
        addu a0, s1, zero

        jal :Look
        nop

        lw v0, :Unit.Ready(s1)
        bne v0, zero, :Main.skip3
        nop

        addiu s3, zero, 1

    Main.skip3:
        addiu s1, s1, :UnitSize
        beq zero, zero, :Main.loop3
        addiu s2, s2, 1

    Main.done3:
        beq s3, zero, :Main.skip5           // a card may come
        nop

        setreg a0, $000f4240
        jal :ToClock
        addiu a1, s0, :My.Alarm

        addiu a0, s0, :My.Alarm
        setreg a1, :OnTime
        jal :SetAlarm
        addiu a2, zero, 0

    Main.skip5:
        lw a0, :My.Events(s0)
        addiu a1, zero, 3
        addiu a2, zero, 17
        jal :WaitEvent
        addiu a3, sp, $10

        beq s3, zero, :Main.loop
        nop

        setreg a0, :OnTime
        jal :CancelAlarm
        addiu a1, zero, 0

        beq zero, zero, :Main.loop
        nop

    addiu sp, sp, 32
}


//------------------------------------------------------------------------------
OnStarted:
    setreg v0, :My
    lw v1, :My.Busy(v0)
    addiu v1, v1, -1
    sw v1, :My.Busy(v0)
    jr ra
    addu v0, zero, zero


//------------------------------------------------------------------------------
fnc OnTime(void)
{
    setreg v0, :My
    lw a0, :My.Events(v0)
    jal :iSetEvent
    addiu a1, zero, 2

    addu v0, zero, zero
}


//------------------------------------------------------------------------------
// A disk that was pulled out. USBD has closed its pipes.
//------------------------------------------------------------------------------
fnc Forget(EE a0) \s0,s1,s2,s3
{
    // s1 = u, s2 = n, s3 = k
    addu s3, a0, zero
    setreg s0, :My
    addiu s2, zero, 0
    addiu s1, s0, :My.Units

    Forget.loop:
        sltiu v0, s2, :Units.Count
        beq v0, zero, :Forget.done
        nop

        lw v0, :Unit.Of(s1)
        bne v0, s3, :Forget.skip
        addu a0, s1, zero

        jal :DropVolumes
        nop

    Forget.skip:
        addiu s1, s1, :UnitSize
        beq zero, zero, :Forget.loop
        addiu s2, s2, 1

    Forget.done:
        jal :WaitSema
        lw a0, :Disk.Lock(s3)               // whoever still talks to it sees that it is gone

        addiu s2, zero, 0
        addiu s1, s0, :My.Units

    Forget.loop2:
        sltiu v0, s2, :Units.Count
        beq v0, zero, :Forget.done2
        nop

        lw v0, :Unit.Of(s1)
        bne v0, s3, :Forget.skip2
        nop

        sw zero, :Unit.Of(s1)

    Forget.skip2:
        addiu s1, s1, :UnitSize
        beq zero, zero, :Forget.loop2
        addiu s2, s2, 1

    Forget.done2:
        sw zero, :Disk.State(s3)
        jal :SignalSema
        lw a0, :Disk.Lock(s3)
}


//------------------------------------------------------------------------------
// A new disk
//------------------------------------------------------------------------------
fnc Meet(EE a0) \s0,s1,s2,s3,s4,s5,s6
{
    // s1 = u, s2 = n, s3 = k, s4 = lun, s5 = last, s6 = ok
    addiu sp, sp, -24
    addu s3, a0, zero
    setreg s0, :My
    lw a0, :Disk.Id(s3)
    jal :OpenPipe
    addiu a1, zero, 0

    sw v0, :Disk.Zero(s3)
    lw a0, :Disk.Id(s3)
    jal :OpenAligned
    addiu a1, s3, :Disk.InDesc

    sw v0, :Disk.In(s3)
    lw a0, :Disk.Id(s3)
    jal :OpenAligned
    addiu a1, s3, :Disk.OutDesc

    sw v0, :Disk.Out(s3)
    lw v1, :Disk.In(s3)
    addiu v0, zero, -1
    beq v1, v0, :Meet.skip
    addiu s6, zero, 0

    lw v1, :Disk.Out(s3)
    addiu v0, zero, -1
    beq v1, v0, :Meet.skip
    nop

    addiu s6, zero, 1

    Meet.skip:
        beq s6, zero, :Meet.skip2
        addiu s2, zero, 3

    Meet.loop:
        sw zero, $10(sp)
        sw zero, $14(sp)
        addu a0, s3, zero
        addiu a1, zero, $900
        lw a2, :Disk.Config(s3)
        jal :Ask
        addiu a3, zero, 0

        beq v0, zero, :Meet.skip3
        addiu s2, s2, -1

        bne s2, zero, :Meet.loop
        nop

    Meet.skip3:
        sltiu s6, v0, 1

    Meet.skip2:
        beq s6, zero, :Meet.skip4
        nop

        lw v0, :My.Work(s0)
        sb zero, $0(v0)
        lw v1, :My.Work(s0)                 // highest number of a medium; many stall
        addiu v0, zero, 1
        sw v1, $10(sp)
        sw v0, $14(sp)
        addu a0, s3, zero
        ori a1, zero, $fea1
        addiu a2, zero, 0
        jal :Ask
        lw a3, :Disk.Face(s3)

        beq v0, zero, :Meet.skip5
        nop

        lw v0, :My.Work(s0)
        sb zero, $0(v0)

    Meet.skip5:
        lw v0, :My.Work(s0)
        lbu s5, $0(v0)
        sltiu v0, s5, 8
        bne v0, zero, :Meet.skip6
        nop

        addiu s5, zero, 0

    Meet.skip6:
        addiu s2, zero, 0
        addiu s1, s0, :My.Units
        addiu s4, zero, 0

    Meet.loop2:
        sltiu v0, s2, :Units.Count
        beq v0, zero, :Meet.skip4
        sltu v0, s5, s4

        bne v0, zero, :Meet.skip4
        nop

        lw v0, :Unit.Of(s1)
        bne v0, zero, :Meet.skip7
        addu a0, s1, zero

        addiu a1, zero, 0
        jal :MemSet
        addiu a2, zero, :UnitSize

        sw s4, :Unit.Lun(s1)
        sw s3, :Unit.Of(s1)
        addiu s4, s4, 1
        jal :Look
        addu a0, s1, zero

    Meet.skip7:
        addiu s1, s1, :UnitSize
        beq zero, zero, :Meet.loop2
        addiu s2, s2, 1

    Meet.skip4:
        jal :CpuSuspend
        addiu a0, s0, :My.Seen

        lw v1, :Disk.State(s3)              // otherwise Disconnect has counted
        addiu v0, zero, :Disk.New
        bne v1, v0, :Meet.skip8
        nop

        lw v0, :My.Busy(s0)
        addiu v0, v0, -1
        beq s6, zero, :Meet.skip9
        sw v0, :My.Busy(s0)

        addiu v0, zero, :Disk.Ready
        beq zero, zero, :Meet.skip8
        sw v0, :Disk.State(s3)

    Meet.skip9:
        addiu v0, zero, :Disk.Dead
        sw v0, :Disk.State(s3)

    Meet.skip8:
        jal :CpuResume
        lw a0, :My.Seen(s0)

        addiu sp, sp, 24
}


//------------------------------------------------------------------------------
// Is there a medium, and what is on it?
//------------------------------------------------------------------------------
fnc Look(EE a0) \s0,s1
{
    // s0 = u, s1 = a
    addiu sp, sp, -24
    addu s0, a0, zero
    setreg v0, :My
    lw s1, :My.Work(v0)
    addiu v0, zero, 36                      // INQUIRY: what is it
    sw v0, $10(sp)
    addu a0, s0, zero
    addiu a1, zero, 18
    addiu a2, zero, 36
    jal :Get
    addu a3, s1, zero

    beq v0, zero, :Look.skip
    addiu v1, zero, :Error.Device

    beq v0, v1, :Look.end
    nop

    addiu v0, zero, -1
    beq zero, zero, :Look.end
    sw v0, :Unit.Ready(s0)

    Look.skip:
        lbu v0, $0(s1)                      // no disk
        andi v0, v0, 31
        beq v0, zero, :Look.skip3
        addiu v0, zero, -1

        beq zero, zero, :Look.end
        sw v0, :Unit.Ready(s0)

    Look.skip3:
        addu a0, s0, zero
        addiu a1, zero, 0
        jal :Simple
        addiu a2, zero, 0

        bne v0, zero, :Look.end
        nop

        addiu v0, zero, 8                   // READ CAPACITY
        sw v0, $10(sp)
        addu a0, s0, zero
        addiu a1, zero, 37
        addiu a2, zero, 0
        jal :Get
        addu a3, s1, zero

        bne v0, zero, :Look.end
        nop

        jal :Big
        addiu a0, s1, 4

        addiu v1, zero, $200
        beq v0, v1, :Look.skip6
        addiu v1, zero, $400

        beq v0, v1, :Look.skip6
        addiu v1, zero, $800

        beq v0, v1, :Look.skip6
        addiu v1, zero, $1000

        beq v0, v1, :Look.skip6
        nop

        addiu v0, zero, -1
        beq zero, zero, :Look.end
        sw v0, :Unit.Ready(s0)

    Look.skip6:
        sw v0, :Unit.Size(s0)
        jal :Big
        addu a0, s1, zero

        addiu v0, v0, 1
        sw v0, :Unit.Sectors(s0)
        lw v0, :Unit.Sectors(s0)            // larger than 32 bits can say: only its start
        bne v0, zero, :Look.skip7
        addiu v0, zero, -1

        sw v0, :Unit.Sectors(s0)

    Look.skip7:
        sw zero, :Unit.Flags(s0)
        addu a0, s1, zero
        addiu a1, zero, 0
        jal :MemSet
        addiu a2, zero, 192

        addiu v0, zero, 192                 // MODE SENSE, all pages
        sw v0, $10(sp)
        addu a0, s0, zero
        addiu a1, zero, 26
        addiu a2, zero, 192
        jal :Get
        addu a3, s1, zero

        bne v0, zero, :Look.skip8
        nop

        lbu v0, $2(s1)
        andi v0, v0, 128
        beq v0, zero, :Look.skip8
        addiu v0, zero, 1

        sw v0, :Unit.Flags(s0)

    Look.skip8:
        addiu v0, zero, 1
        sw v0, :Unit.Ready(s0)
        jal :FindVolumes
        addu a0, s0, zero

    Look.end:
        addiu sp, sp, 24
}


//==============================================================================
// Commands
//==============================================================================

//------------------------------------------------------------------------------
// A command without data
//------------------------------------------------------------------------------
fnc Simple(EE a0, EE a1, EE a2) \s0,s1,s2
{
    // s0 = op, s1 = x, s2 = u
    addiu sp, sp, -40
    addu s2, a0, zero
    addu s0, a1, zero
    addu s1, a2, zero
    addiu a0, sp, $18
    addiu a1, zero, 0
    jal :MemSet
    addiu a2, zero, 16

    sb s0, $18(sp)
    sb s1, $1c(sp)
    sltiu v0, s0, 32
    bne v0, zero, :Simple.skip
    addiu a2, zero, 6

    addiu a2, zero, 10

    Simple.skip:
        sw zero, $10(sp)
        sw zero, $14(sp)
        addu a0, s2, zero
        addiu a1, sp, $18
        jal :Command
        addiu a3, zero, 0

        addiu sp, sp, 40
}


//------------------------------------------------------------------------------
// A command that gives some bytes. x: what stands at byte 4.
//------------------------------------------------------------------------------
fnc Get(EE a0, EE a1, EE a2, EE a3) \s0,s1,s2,s3,s4
{
    // s0 = op, s1 = x, s2 = u, s3 = size, s4 = data
    addiu sp, sp, -40
    addu s2, a0, zero
    addu s0, a1, zero
    addu s1, a2, zero
    addu s4, a3, zero
    lw s3, $60(sp)
    addiu a0, sp, $18
    addiu a1, zero, 0
    jal :MemSet
    addiu a2, zero, 16

    sb s0, $18(sp)
    addiu v0, zero, 26
    bne s0, v0, :Get.skip
    sb s1, $1c(sp)

    addiu v0, zero, 63
    sb v0, $1a(sp)

    Get.skip:
        sltiu v0, s0, 32
        bne v0, zero, :Get.skip2
        addiu a2, zero, 6

        addiu a2, zero, 10

    Get.skip2:
        sw s4, $10(sp)
        sw s3, $14(sp)
        addu a0, s2, zero
        addiu a1, sp, $18
        jal :Command
        addiu a3, zero, 1

        addiu sp, sp, 40
}


//------------------------------------------------------------------------------
// Reads ($28) or writes ($2a) sectors, up to 64 KB with one command. serial: stops when this volume is gone; 0 = none
//------------------------------------------------------------------------------
fnc Move(EE a0, EE a1, EE a2, EE a3) \s0,s1,s2,s3,s4,s5,s6,s7
{
    // s0 = n, s1 = sector, s2 = count, s3 = u, s4 = data, s5 = serial, s6 = op,
    // s7 = most
    addiu sp, sp, -40
    addu s3, a0, zero
    addu s1, a1, zero
    addu s2, a2, zero
    addu s4, a3, zero
    lw s6, $70(sp)
    lw s5, $74(sp)
    lui v1, $1
    lw v0, :Unit.Size(s3)
    divu v1, v0
    mflo s7

    Move.loop:
        beq s2, zero, :Move.done
        addu s0, s2, zero

        sltu v0, s7, s0
        beq v0, zero, :Move.skip
        nop

        addu s0, s7, zero

    Move.skip:
        addiu a0, sp, $18
        addiu a1, zero, 0
        jal :MemSet
        addiu a2, zero, 16

        sb s6, $18(sp)
        srl v0, s1, 24
        sb v0, $1a(sp)
        srl v0, s1, 16
        sb v0, $1b(sp)
        srl v0, s1, 8
        sb v0, $1c(sp)
        sb s1, $1d(sp)
        srl v0, s0, 8
        sb v0, $1f(sp)
        beq s5, zero, :Move.skip2
        sb s0, $20(sp)

        jal :FindVolume
        addu a0, s5, zero

        beq v0, zero, :Move.end
        addiu v0, zero, :Error.Device

    Move.skip2:
        lw v0, :Unit.Size(s3)
        multu s0, v0
        mflo v0
        sw s4, $10(sp)
        sw v0, $14(sp)
        addu a0, s3, zero
        addiu a1, sp, $18
        addiu a2, zero, 10
        xori v0, s6, 40
        jal :Command
        sltiu a3, v0, 1

        beq v0, zero, :Move.skip3
        nop

        beq zero, zero, :Move.end
        nop

    Move.skip3:
        addu s1, s1, s0
        subu s2, s2, s0
        lw v0, :Unit.Size(s3)
        multu s0, v0
        mflo v0
        beq zero, zero, :Move.loop
        addu s4, s4, v0

    Move.done:
        addu v0, zero, zero

    Move.end:
        addiu sp, sp, 40
}


//------------------------------------------------------------------------------
// Command(unit, command, its length, 1 if data comes, data, size): 0 or an error. Tries again where that makes sense.
//------------------------------------------------------------------------------
fnc Command(EE a0, EE a1, EE a2, EE a3) \s0,s1,s2,s3,s4,s5,s6,s7,fp
{
    // s1 = k, s2 = u, s3 = r, s4 = tries, s5 = waits, s6 = size, s7 = len, fp = in
    addiu sp, sp, -40
    addu s2, a0, zero
    sw a1, $20(sp)
    addu s7, a2, zero
    addu fp, a3, zero
    setreg s0, :My
    lw v0, $70(sp)
    sw v0, $1c(sp)
    lw s6, $74(sp)
    lw s1, :Unit.Of(s2)
    jal :WaitSema
    lw a0, :Disk.Lock(s1)

    addiu s4, zero, 0
    addiu s3, zero, :Error.Broken
    addiu s5, zero, 0

    Command.loop:
        sltiu v0, s4, 4
        beq v0, zero, :Command.done
        nop

        lw v0, :Disk.State(s1)
        sltiu v0, v0, :Disk.Dead
        beq v0, zero, :Command.skip2
        nop

        lw v0, :Unit.Of(s2)
        beq v0, s1, :Command.skip
        nop

    Command.skip2:
        beq zero, zero, :Command.done
        addiu s3, zero, :Error.Device

    Command.skip:
        sw fp, $10(sp)
        lw v0, $1c(sp)
        sw v0, $14(sp)
        sw s6, $18(sp)
        addu a0, s1, zero
        lw a1, :Unit.Lun(s2)
        lw a2, $20(sp)
        jal :Transport
        addu a3, s7, zero

        bne v0, zero, :Command.skip3
        nop

        sw zero, :Disk.Resets(s1)
        beq zero, zero, :Command.done
        addiu s3, zero, 0

    Command.skip3:
        addiu v1, zero, :End.Lost
        bne v0, v1, :Command.skip4
        addiu s3, zero, :Error.Broken

        lw v0, :Disk.Resets(s1)
        addiu v0, v0, 1
        sw v0, :Disk.Resets(s1)
        lw v0, :Disk.Resets(s1)
        sltiu v0, v0, 4
        bne v0, zero, :Command.skip5
        nop

        lw v1, :Disk.State(s1)
        addiu v0, zero, :Disk.Gone
        beq v1, v0, :Command.skip6
        addiu v0, zero, :Disk.Dead

        sw v0, :Disk.State(s1)

    Command.skip6:
        beq zero, zero, :Command.done
        addiu s3, zero, :Error.Device

    Command.skip5:
        jal :Reset
        addu a0, s1, zero

        beq zero, zero, :Command.join
        nop

    Command.skip4:
        addu a0, s1, zero
        jal :Sense
        lw a1, :Unit.Lun(s2)

        addu v1, v0, zero
        srl v0, v1, 16
        srl v1, v1, 8
        andi v1, v1, 255
        addiu t0, zero, 58                  // no medium, or another one: the thread looks at it again
        beq v1, t0, :Command.skip8
        addiu t0, zero, 6

        bne v0, t0, :Command.skip7
        addiu t0, zero, 40

        bne v1, t0, :Command.skip7
        nop

        lw t0, :Unit.Ready(s2)
        addiu v1, zero, 1
        bne t0, v1, :Command.skip7
        nop

    Command.skip8:
        lw v1, :Unit.Ready(s2)
        addiu v0, zero, 1
        bne v1, v0, :Command.done
        addiu s3, zero, :Error.Device

        sw zero, :Unit.Ready(s2)
        jal :DropVolumes
        addu a0, s2, zero

        lw a0, :My.Events(s0)
        jal :SetEvent
        addiu a1, zero, 1

        beq zero, zero, :Command.done
        nop

    Command.skip7:
        addiu v1, zero, 7
        bne v0, v1, :Command.skip10
        nop

        beq zero, zero, :Command.done
        addiu s3, zero, :Error.Protected

    Command.skip10:
        addiu v1, zero, 5
        bne v0, v1, :Command.skip11
        nop

        beq zero, zero, :Command.done
        addiu s3, zero, :Error.Invalid

    Command.skip11:
        addiu v1, zero, 2                   // it is just starting
        beq v0, v1, :Command.skip13
        addiu v1, zero, 6

        bne v0, v1, :Command.join
        nop

    Command.skip13:
        sltiu v1, s5, 50
        beq v1, zero, :Command.join
        nop

        addiu s5, s5, 1
        addiu v1, zero, 2
        bne v0, v1, :Command.join
        addiu s4, s4, -1

        setreg a0, $000186a0
        jal :DelayThread
        nop

    Command.join:
        beq zero, zero, :Command.loop
        addiu s4, s4, 1

    Command.done:
        jal :SignalSema
        lw a0, :Disk.Lock(s1)

        addu v0, s3, zero
        addiu sp, sp, 40
}


//------------------------------------------------------------------------------
// REQUEST SENSE: key << 16 | code << 8 | qualifier, 0 if it does not say
//------------------------------------------------------------------------------
fnc Sense(EE a0, EE a1) \s0,s1
{
    // s0 = k, s1 = end/lun
    addiu sp, sp, -64
    addu s0, a0, zero
    addu s1, a1, zero
    addiu a0, sp, $1c
    addiu a1, zero, 0
    jal :MemSet
    addiu a2, zero, 16

    addiu a0, sp, $2c
    addiu a1, zero, 0
    jal :MemSet
    addiu a2, zero, 20

    addiu v0, zero, 3
    sb v0, $1c(sp)
    addiu v0, zero, 18
    sb v0, $20(sp)
    addiu t0, zero, 1
    addiu v1, sp, $2c
    addiu v0, zero, 18
    sw t0, $10(sp)
    sw v1, $14(sp)
    sw v0, $18(sp)
    addu a0, s0, zero
    addu a1, s1, zero
    addiu a2, sp, $1c
    jal :Transport
    addiu a3, zero, 6

    addu s1, v0, zero
    addiu v0, zero, :End.Lost
    bne s1, v0, :Sense.skip
    addu a0, s0, zero

    jal :Reset
    nop

    Sense.skip:
        bne s1, zero, :Sense.skip3
        nop

        lbu v0, $2c(sp)
        andi v1, v0, 126
        addiu v0, zero, 112
        beq v1, v0, :Sense.skip2
        nop

    Sense.skip3:
        beq zero, zero, :Sense.end
        addu v0, zero, zero

    Sense.skip2:
        lbu v0, $2e(sp)
        andi v0, v0, 15
        sll v1, v0, 16
        lbu v0, $38(sp)
        sll v0, v0, 8
        or v0, v1, v0
        lbu v1, $39(sp)
        or v0, v0, v1

    Sense.end:
        addiu sp, sp, 64
}


//==============================================================================
// Bulk-only transport
//==============================================================================

//------------------------------------------------------------------------------
// One command: its block, the data, the answer
//------------------------------------------------------------------------------
fnc Transport(EE a0, EE a1, EE a2, EE a3) \s0,s1,s2,s3,s4,s5,s6,s7,fp
{
    // s0 = len/n/r, s1 = a/taken, s2 = left/lun/tries, s3 = c/put, s4 = data, s5 = k,
    // s6 = t, s7 = pipe, fp = got
    addiu sp, sp, -32
    addu s5, a0, zero
    addu s2, a1, zero
    addu s3, a2, zero
    addu s0, a3, zero
    lw v0, $68(sp)
    sw v0, $14(sp)
    lw s4, $6c(sp)
    lw v0, $70(sp)
    sw v0, $18(sp)
    addiu s1, s5, :Disk.Cbw
    lw v0, :Disk.Tag(s5)
    addiu v0, v0, 1
    sw v0, :Disk.Tag(s5)
    addu a0, s1, zero
    addiu a1, zero, 0
    jal :MemSet
    addiu a2, zero, 32

    setreg v0, $43425355                    // "USBC"
    sw v0, $0(s1)
    lw v0, :Disk.Tag(s5)
    sw v0, $4(s1)
    lw v0, $18(sp)
    sw v0, $8(s1)
    lw v0, $14(sp)
    sll v0, v0, 7
    sb v0, $c(s1)
    sb s2, $d(s1)
    sb s0, $e(s1)
    addiu a0, s1, 15
    addu a1, s3, zero
    jal :MemCopy
    addu a2, s0, zero

    addiu v0, zero, 31
    sw v0, $10(sp)
    addu a0, s5, zero
    addiu a1, zero, 0
    lw a2, :Disk.Out(s5)
    jal :Go
    addu a3, s1, zero

    addu a0, s5, zero
    jal :Take
    addiu a1, zero, 0

    bne v0, zero, :Transport.skip2
    nop

    lw v0, $78(s5)
    addiu v1, zero, 31
    beq v0, v1, :Transport.skip
    nop

    Transport.skip2:
        beq zero, zero, :Transport.end
        addiu v0, zero, :End.Lost

    Transport.skip:
        lw v0, $14(sp)
        beq v0, zero, :Transport.skip3
        lw s7, :Disk.Out(s5)

        lw s7, :Disk.In(s5)

    Transport.skip3:
        lw s2, $18(sp)
        addiu s3, zero, 0
        addiu s1, zero, 0
        addiu fp, zero, 0

    Transport.loop:
        bne s2, zero, :Transport.loop2
        nop

        beq s3, s1, :Transport.done
        nop

    // three transfers wait in line, so that the bus always has something to do
    Transport.loop2:
        beq s2, zero, :Transport.done2
        subu v0, s3, s1

        sltiu v0, v0, 3
        beq v0, zero, :Transport.done2
        addiu v1, zero, $2000

        andi v0, s4, $fff
        subu v1, v1, v0
        addiu v0, zero, -64
        and s0, v1, v0
        sltu v0, s2, s0
        beq v0, zero, :Transport.skip5
        nop

        addu s0, s2, zero

    Transport.skip5:
        sw s0, $10(sp)
        addu a0, s5, zero
        addiu v0, zero, 3
        divu s3, v0
        mfhi v0
        addiu a1, v0, 1
        addu a2, s7, zero
        jal :Go
        addu a3, s4, zero

        addu s6, v0, zero
        sw s0, :Slot.SlotSize(s6)
        addu s4, s4, s0
        subu s2, s2, s0
        beq zero, zero, :Transport.loop2
        addiu s3, s3, 1

    Transport.done2:
        addiu v0, s5, :Disk.Slots
        addiu v1, zero, 3
        divu s1, v1
        mfhi v1
        addiu v1, v1, 1
        sll v1, v1, 4
        addu s6, v0, v1
        addu a0, s5, zero
        addiu v0, zero, 3
        divu s1, v0
        mfhi v0
        jal :Take
        addiu a1, v0, 1

        addu s0, v0, zero
        addiu v0, zero, 4                   // it has nothing more to say, or does not want more: the answer tells why
        bne s0, v0, :Transport.skip6
        addiu s1, s1, 1

    Transport.loop3:
        beq s1, s3, :Transport.done3
        addu a0, s5, zero

        addiu v0, zero, 3
        divu s1, v0
        mfhi v0
        jal :Take
        addiu a1, v0, 1

        addiu v1, zero, :Late
        beq v0, v1, :Transport.end
        addiu v0, zero, :End.Lost

        beq zero, zero, :Transport.loop3
        addiu s1, s1, 1

    Transport.done3:
        addu a0, s5, zero
        jal :ClearHalt
        lw a1, $14(sp)

        beq v0, zero, :Transport.done
        addiu v0, zero, :End.Lost

        beq zero, zero, :Transport.end
        nop

    Transport.skip6:
        bne s0, zero, :Transport.end
        addiu v0, zero, :End.Lost

        lw v0, :Slot.Count(s6)
        addu fp, fp, v0
        lw v0, :Slot.Count(s6)
        lw v1, :Slot.SlotSize(s6)
        beq v0, v1, :Transport.loop
        nop

        bne s2, zero, :Transport.skip12
        nop

        beq s3, s1, :Transport.loop
        nop

    Transport.skip12:
        beq zero, zero, :Transport.end
        addiu v0, zero, :End.Lost

    Transport.done:
        addiu s1, s5, :Disk.Csw
        addiu s2, zero, 2

    Transport.loop4:
        sw zero, $0(s1)
        addiu v0, zero, 13
        sw v0, $10(sp)
        addu a0, s5, zero
        addiu a1, zero, 4
        lw a2, :Disk.In(s5)
        jal :Go
        addu a3, s1, zero

        addu a0, s5, zero
        jal :Take
        addiu a1, zero, 4

        addu s0, v0, zero
        addiu v0, zero, 4
        bne s0, v0, :Transport.skip13
        addiu s2, s2, -1

        addu a0, s5, zero
        jal :ClearHalt
        addiu a1, zero, 1

        bne v0, zero, :Transport.end
        addiu v0, zero, :End.Lost

    Transport.skip13:
        addiu v1, zero, 4
        beq s0, v1, :Transport.skip15
        addiu v0, zero, 0                   // stalled, or an empty packet that belongs to the data

        bne s0, zero, :Transport.skip14
        nop

        lw v1, $b8(s5)
        bne v1, zero, :Transport.skip14
        nop

    Transport.skip15:
        addiu v0, zero, 1

    Transport.skip14:
        beq v0, zero, :Transport.skip16
        nop

        bne s2, zero, :Transport.loop4
        nop

    Transport.skip16:
        bne s0, zero, :Transport.skip18     // "USBS"
        nop

        lw v1, $b8(s5)
        addiu v0, zero, 13
        bne v1, v0, :Transport.skip18
        nop

        lw v1, $0(s1)
        setreg v0, $53425355
        bne v1, v0, :Transport.skip18
        nop

        lw v0, $4(s1)
        lw v1, :Disk.Tag(s5)
        bne v0, v1, :Transport.skip18
        nop

        lbu v0, $c(s1)
        sltiu v0, v0, 2
        bne v0, zero, :Transport.skip17
        nop

    Transport.skip18:
        beq zero, zero, :Transport.end
        addiu v0, zero, :End.Lost

    Transport.skip17:
        lbu v0, $c(s1)
        bne v0, zero, :Transport.end
        addiu v0, zero, :End.Check

        lw v0, $18(sp)
        sltiu v0, v0, $200                  // sectors come and go completely
        bne v0, zero, :Transport.skip20
        nop

        lw v0, $18(sp)
        bne fp, v0, :Transport.skip21
        nop

        lw v0, $8(s1)
        beq v0, zero, :Transport.skip20
        nop

    Transport.skip21:
        beq zero, zero, :Transport.end
        addiu v0, zero, :End.Check

    Transport.skip20:
        addu v0, zero, zero

    Transport.end:
        addiu sp, sp, 32
}


//------------------------------------------------------------------------------
// Starts a transfer in one of the places
//------------------------------------------------------------------------------
fnc Go(EE a0, EE a1, EE a2, EE a3) \s0
{
    // s0 = s
    addiu sp, sp, -24
    lw v0, $40(sp)
    addiu v1, a0, :Disk.Slots
    sll t0, a1, 4
    addu s0, v1, t0
    sw a0, :Slot.SlotDisk(s0)
    addiu v1, zero, -1
    sw v1, :Slot.Result(s0)
    sw zero, :Slot.Count(s0)
    setreg v1, :OnDone
    sw v1, $10(sp)
    sw s0, $14(sp)
    addu a0, a2, zero
    addu a1, a3, zero
    addu a2, v0, zero
    jal :TransferPipe
    addiu a3, zero, 0

    beq v0, zero, :Go.skip
    nop

    sw v0, :Slot.Result(s0)

    Go.skip:
        addu v0, s0, zero
        addiu sp, sp, 24
}


//------------------------------------------------------------------------------
fnc OnDone(EE a0, EE a1, EE a2)
{
    sw a1, :Slot.Count(a2)
    sw a0, :Slot.Result(a2)
    lw v0, :Slot.SlotDisk(a2)
    lw a0, :Disk.Event(v0)
    jal :SetEvent
    addiu a1, zero, 1
}


//------------------------------------------------------------------------------
fnc OnLate(EE a0)
{
    lw a0, :Disk.Event(a0)
    jal :iSetEvent
    addiu a1, zero, 2

    addu v0, zero, zero
}


//------------------------------------------------------------------------------
// Waits for the end of a transfer, at most 10 seconds: its result
//------------------------------------------------------------------------------
fnc Take(EE a0, EE a1) \s0,s1
{
    // s0 = k, s1 = s
    addu s0, a0, zero
    addiu v0, s0, :Disk.Slots
    sll v1, a1, 4
    addu s1, v0, v1
    lw v1, :Slot.Result(s1)
    addiu v0, zero, -1
    bne v1, v0, :Take.skip
    nop

    lw a0, :Disk.Event(s0)
    jal :ClearEvent
    addiu a1, zero, 5

    setreg a0, $00989680
    jal :ToClock
    addiu a1, s0, :Disk.Clock

    addiu a0, s0, :Disk.Clock
    setreg a1, :OnLate
    jal :SetAlarm
    addu a2, s0, zero

    Take.loop:
        lw v1, :Slot.Result(s1)
        addiu v0, zero, -1
        bne v1, v0, :Take.done
        nop

        lw v1, :Disk.State(s0)
        addiu v0, zero, :Disk.Gone
        beq v1, v0, :Take.done
        nop

        lw a0, :Disk.Event(s0)
        addiu a1, zero, 7
        addiu a2, zero, 17
        jal :WaitEvent
        addiu a3, s0, :Disk.Bits

        lw v0, :Disk.Bits(s0)
        andi v0, v0, 2
        beq v0, zero, :Take.loop
        nop

    Take.done:
        setreg a0, :OnLate
        jal :CancelAlarm
        addu a1, s0, zero

    Take.skip:
        lw v1, :Slot.Result(s1)
        addiu v0, zero, -1
        beq v1, v0, :Take.end
        addiu v0, zero, :Late

        lw v0, :Slot.Result(s1)

    Take.end:
        nop
}


//------------------------------------------------------------------------------
// Ask(disk, request << 8 | type, value, index, data, size) through endpoint 0
//------------------------------------------------------------------------------
fnc Ask(EE a0, EE a1, EE a2, EE a3) \s0,s1
{
    // s0 = k, s1 = r
    addiu sp, sp, -24
    addu s0, a0, zero
    lw v0, $48(sp)
    lw v1, $4c(sp)
    addiu t0, s0, :Disk.Setup
    sll t1, a2, 16
    or t1, a1, t1
    sw t1, $0(t0)
    sll t1, v1, 16
    or t1, a3, t1
    sw t1, $4(t0)
    addiu t1, s0, :Disk.Slots
    sw s0, :Slot.SlotDisk(t1)
    addiu t2, zero, -1
    sw t2, :Slot.Result(t1)
    setreg t2, :OnDone
    sw t2, $10(sp)
    sw t1, $14(sp)
    lw a0, :Disk.Zero(s0)
    addu a1, v0, zero
    addu a2, v1, zero
    jal :TransferPipe
    addu a3, t0, zero

    bne v0, zero, :Ask.end
    addiu v0, zero, :Late

    addu a0, s0, zero
    jal :Take
    addiu a1, zero, 0

    addu s1, v0, zero
    addiu v0, zero, :Late
    bne s1, v0, :Ask.skip2
    nop

    lw v1, :Disk.State(s0)
    addiu v0, zero, :Disk.Gone
    beq v1, v0, :Ask.skip2
    nop

    jal :ClosePipe
    lw a0, :Disk.Zero(s0)

    lw a0, :Disk.Id(s0)
    jal :OpenPipe
    addiu a1, zero, 0

    sw v0, :Disk.Zero(s0)

    Ask.skip2:
        addu v0, s1, zero

    Ask.end:
        addiu sp, sp, 24
}


//------------------------------------------------------------------------------
// An endpoint that stalled goes on
//------------------------------------------------------------------------------
fnc ClearHalt(EE a0, EE a1)
{
    addiu sp, sp, -24
    beq a1, zero, :ClearHalt.skip
    lbu a3, $ca(a0)

    lbu a3, $c2(a0)

    ClearHalt.skip:
        sw zero, $10(sp)
        sw zero, $14(sp)
        addiu a1, zero, $102
        jal :Ask
        addiu a2, zero, 0

        addiu sp, sp, 24
}


//------------------------------------------------------------------------------
// Both sides forget all that was going on
//------------------------------------------------------------------------------
fnc Reset(EE a0) \s0
{
    // s0 = k
    addiu sp, sp, -24
    addu s0, a0, zero
    lw v1, :Disk.State(s0)
    addiu v0, zero, :Disk.Gone
    beq v1, v0, :Reset.end
    nop

    jal :ClosePipe
    lw a0, :Disk.In(s0)

    jal :ClosePipe
    lw a0, :Disk.Out(s0)

    sw zero, $10(sp)
    sw zero, $14(sp)
    addu a0, s0, zero
    ori a1, zero, $ff21
    addiu a2, zero, 0
    jal :Ask
    lw a3, :Disk.Face(s0)

    jal :DelayThread
    addiu a0, zero, $2710

    addu a0, s0, zero
    jal :ClearHalt
    addiu a1, zero, 1

    addu a0, s0, zero
    jal :ClearHalt
    addiu a1, zero, 0

    lw a0, :Disk.Id(s0)
    jal :OpenAligned
    addiu a1, s0, :Disk.InDesc

    sw v0, :Disk.In(s0)
    lw a0, :Disk.Id(s0)
    jal :OpenAligned
    addiu a1, s0, :Disk.OutDesc

    sw v0, :Disk.Out(s0)

    Reset.end:
        addiu sp, sp, 24
}


//==============================================================================
// Volumes
//==============================================================================

//------------------------------------------------------------------------------
// Partitions, or a file system on all of it
//------------------------------------------------------------------------------
fnc FindVolumes(EE a0) \s0,s1,s2,s3
{
    // s0 = a/e, s1 = n, s2 = u, s3 = first
    addiu sp, sp, -88
    addu s2, a0, zero
    setreg v0, :My
    lw s0, :My.Work(v0)
    addiu v0, zero, 40
    sw v0, $10(sp)
    sw zero, $14(sp)
    addu a0, s2, zero
    addiu a1, zero, 0
    addiu a2, zero, 1
    jal :Move
    addu a3, s0, zero

    bne v0, zero, :FindVolumes.end
    nop

    addu a0, s2, zero
    jal :IsVolume
    addu a1, s0, zero

    beq v0, zero, :FindVolumes.skip2
    addu a0, s2, zero

    addiu a1, zero, 0
    jal :AddVolume
    lw a2, :Unit.Sectors(s2)

    beq zero, zero, :FindVolumes.end
    nop

    FindVolumes.skip2:
        lhu v1, $1fe(s0)
        ori v0, zero, $aa55
        bne v1, v0, :FindVolumes.end
        nop

        addiu a0, sp, $18
        addiu a1, s0, $1be
        jal :MemCopy
        addiu a2, zero, 64

        addiu s1, zero, 0
        addiu s0, sp, $18

    FindVolumes.loop:
        sltiu v0, s1, 4
        beq v0, zero, :FindVolumes.done
        nop

        lbu v0, $0(s0)
        andi v0, v0, 127
        bne v0, zero, :FindVolumes.end
        nop

        lbu v1, $4(s0)
        addiu v0, zero, 238
        bne v1, v0, :FindVolumes.skip5
        addu a0, s2, zero

        jal :Gpt
        nop

        beq zero, zero, :FindVolumes.end
        nop

    FindVolumes.skip5:
        addiu s0, s0, 16
        beq zero, zero, :FindVolumes.loop
        addiu s1, s1, 1

    FindVolumes.done:
        addiu s1, zero, 0
        addiu s0, sp, $18

    FindVolumes.loop2:
        sltiu v0, s1, 4
        beq v0, zero, :FindVolumes.end
        nop

        jal :Half
        addiu a0, s0, 8

        addu s3, v0, zero
        lbu v0, $4(s0)
        addiu v1, zero, 5
        beq v0, v1, :FindVolumes.skip7
        addiu v1, zero, 15

        beq v0, v1, :FindVolumes.skip7
        addiu v1, zero, 133

        bne v0, v1, :FindVolumes.skip6
        nop

    FindVolumes.skip7:
        jal :Half
        addiu a0, s0, 12

        addu a2, v0, zero
        addu a0, s2, zero
        jal :Chain
        addu a1, s3, zero

        beq zero, zero, :FindVolumes.join
        nop

    FindVolumes.skip6:
        beq v0, zero, :FindVolumes.join
        addiu a0, s0, 12

        jal :Half
        nop

        addu a2, v0, zero
        addu a0, s2, zero
        jal :AddVolume
        addu a1, s3, zero

    FindVolumes.join:
        addiu s0, s0, 16
        beq zero, zero, :FindVolumes.loop2
        addiu s1, s1, 1

    FindVolumes.end:
        addiu sp, sp, 88
}


//------------------------------------------------------------------------------
// The partitions in an extended one: each has a table with itself and the way to the next
//------------------------------------------------------------------------------
fnc Chain(EE a0, EE a1, EE a2) \s0,s1,s2,s3,s4,s5,s6,s7,fp
{
    // s0 = at, s1 = a, s2 = base, s3 = u, s4 = n, s5 = next, s6 = first, s7 = length,
    // fp = type
    addiu sp, sp, -32
    addu s3, a0, zero
    addu s2, a1, zero
    addu s7, a2, zero
    setreg v0, :My
    addiu s0, zero, 0
    addiu s4, zero, 0
    lw s1, :My.Work(v0)

    Chain.loop:
        sltiu v0, s4, 32
        beq v0, zero, :Chain.end
        nop

        sltu v0, s0, s7
        beq v0, zero, :Chain.end
        nop

        addu v1, s2, s0
        lw v0, :Unit.Sectors(s3)
        sltu v0, v1, v0
        beq v0, zero, :Chain.end
        nop

        addu v0, s2, s0
        sltu v0, v0, s2
        bne v0, zero, :Chain.end
        nop

        addiu v0, zero, 40
        sw v0, $10(sp)
        sw zero, $14(sp)
        addu a0, s3, zero
        addu a1, s2, s0
        addiu a2, zero, 1
        jal :Move
        addu a3, s1, zero

        bne v0, zero, :Chain.end
        nop

        lhu v1, $1fe(s1)
        ori v0, zero, $aa55
        bne v1, v0, :Chain.end
        nop

        lbu fp, $1c2(s1)
        jal :Half
        addiu a0, s1, $1c6

        addu s6, v0, zero
        jal :Half
        addiu a0, s1, $1ca

        sw v0, $1c(sp)
        jal :Half
        addiu a0, s1, $1d6

        addu s5, v0, zero
        lbu v0, $1d2(s1)
        beq fp, zero, :Chain.skip5
        sw v0, $18(sp)

        subu v0, s7, s0
        sltu v0, s6, v0
        beq v0, zero, :Chain.skip5
        addu a0, s3, zero

        addu v0, s2, s0
        addu a1, v0, s6
        jal :AddVolume
        lw a2, $1c(sp)

    Chain.skip5:
        lw v0, $18(sp)
        beq v0, zero, :Chain.end
        nop

        sltu v0, s0, s5
        beq v0, zero, :Chain.end
        nop

        addu s0, s5, zero
        beq zero, zero, :Chain.loop
        addiu s4, s4, 1

    Chain.end:
        addiu sp, sp, 32
}


//------------------------------------------------------------------------------
// The newer kind of table. There is a copy at the end.
//------------------------------------------------------------------------------
fnc Gpt(EE a0) \s0,s1,s2,s3,s4,s5,s6,s7
{
    // s0 = i, s1 = n, s2 = u, s3 = a, s4 = at, s5 = count, s6 = each, s7 = size
    addiu sp, sp, -40
    addu s2, a0, zero
    setreg s0, :My
    addu a0, s2, zero
    addiu a1, zero, 1
    jal :GptHead
    addiu a2, sp, $18

    bne v0, zero, :Gpt.skip
    addu a0, s2, zero

    lw v0, :Unit.Sectors(s2)
    addiu a1, v0, -1
    jal :GptHead
    addiu a2, sp, $18

    beq v0, zero, :Gpt.end
    nop

    Gpt.skip:
        lw s4, $18(sp)
        lw s5, $1c(sp)
        lw s7, $20(sp)
        lw s3, :My.Work(s0)
        addiu s1, zero, 0
        lw v0, :Unit.Size(s2)
        divu v0, s7
        mflo s6

    Gpt.loop:
        sltu v0, s1, s5
        beq v0, zero, :Gpt.end
        nop

        addiu v0, zero, 40
        sw v0, $10(sp)
        sw zero, $14(sp)
        addu a0, s2, zero
        addu a1, s4, zero
        addiu a2, zero, 1
        jal :Move
        addu a3, s3, zero

        bne v0, zero, :Gpt.end
        nop

        addiu s0, zero, 0

    Gpt.loop2:
        sltu v0, s0, s6
        beq v0, zero, :Gpt.done2
        sltu v0, s1, s5

        beq v0, zero, :Gpt.done2
        nop

        multu s0, s7
        mflo v0
        addu v1, s3, v0

        // no volumes: free entries, and the one that a PC starts from
        lw t0, $0(v1)
        lw v0, $4(v1)
        or t0, t0, v0
        lw v0, $8(v1)
        or v0, t0, v0
        beq v0, zero, :Gpt.skip3
        nop

        lw t0, $0(v1)
        setreg v0, $c12a7328
        bne t0, v0, :Gpt.skip4
        nop

        lw t0, $4(v1)
        setreg v0, $11d2f81f
        beq t0, v0, :Gpt.skip3
        nop

    Gpt.skip4:
        lw a1, $20(v1)
        lw t0, $24(v1)
        bne t0, zero, :Gpt.skip3
        lw v0, $28(v1)

        sltu t0, v0, a1
        bne t0, zero, :Gpt.skip3
        nop

        lw v1, $2c(v1)
        beq v1, zero, :Gpt.skip6
        nop

        lw v0, :Unit.Sectors(s2)
        addiu v0, v0, -1

    Gpt.skip6:
        sltiu v1, a1, 2
        bne v1, zero, :Gpt.skip3
        addu a0, s2, zero

        subu v0, v0, a1
        jal :AddVolume
        addiu a2, v0, 1

        addiu v0, zero, 40
        sw v0, $10(sp)
        sw zero, $14(sp)
        addu a0, s2, zero
        addu a1, s4, zero
        addiu a2, zero, 1
        jal :Move
        addu a3, s3, zero

        bne v0, zero, :Gpt.end
        nop

    Gpt.skip3:
        addiu s0, s0, 1
        beq zero, zero, :Gpt.loop2
        addiu s1, s1, 1

    Gpt.done2:
        beq zero, zero, :Gpt.loop
        addiu s4, s4, 1

    Gpt.end:
        addiu sp, sp, 40
}


//------------------------------------------------------------------------------
// Checks one of the two: start, number and size of its entries. 1 if all is right
//------------------------------------------------------------------------------
fnc GptHead(EE a0, EE a1, EE a2) \s0,s1,s2,s3,s4,s5,s6
{
    // s0 = head/left, s1 = n/sector, s2 = a, s3 = at, s4 = u, s5 = crc, s6 = sum
    addiu sp, sp, -24
    addu s4, a0, zero
    addu s1, a1, zero
    addu s0, a2, zero
    setreg v0, :My
    lw s2, :My.Work(v0)
    addiu v0, zero, 40
    sw v0, $10(sp)
    sw zero, $14(sp)
    addu a0, s4, zero
    addu a1, s1, zero
    addiu a2, zero, 1
    jal :Move
    addu a3, s2, zero

    bne v0, zero, :GptHead.end
    addu v0, zero, zero

    lw v1, $0(s2)                           // "EFI PART"
    setreg v0, $20494645
    bne v1, v0, :GptHead.skip3
    nop

    lw v1, $4(s2)
    setreg v0, $54524150
    beq v1, v0, :GptHead.skip2
    nop

    GptHead.skip3:
        beq zero, zero, :GptHead.end
        addu v0, zero, zero

    GptHead.skip2:
        lw a2, $c(s2)
        sltiu v0, a2, 92
        bne v0, zero, :GptHead.skip5
        nop

        lw v0, :Unit.Size(s4)
        sltu v0, v0, a2
        beq v0, zero, :GptHead.skip4
        nop

    GptHead.skip5:
        beq zero, zero, :GptHead.end
        addu v0, zero, zero

    GptHead.skip4:
        lw s6, $10(s2)
        sw zero, $10(s2)
        addiu a0, zero, -1
        jal :Crc
        addu a1, s2, zero

        addiu v1, zero, -1
        xor v1, s6, v1
        bne v0, v1, :GptHead.skip7
        nop

        lw v0, $18(s2)
        bne v0, s1, :GptHead.skip7
        nop

        lw v0, $1c(s2)
        bne v0, zero, :GptHead.skip7
        nop

        lw v0, $4c(s2)
        beq v0, zero, :GptHead.skip6
        nop

    GptHead.skip7:
        beq zero, zero, :GptHead.end
        addu v0, zero, zero

    GptHead.skip6:
        lw s3, $48(s2)
        lw v1, $50(s2)
        lw v0, $54(s2)
        addiu t0, zero, 128
        beq v0, t0, :GptHead.skip10
        lw s6, $58(s2)

        addiu t0, zero, $100
        beq v0, t0, :GptHead.skip10
        addiu t0, zero, $200

        bne v0, t0, :GptHead.skip9
        nop

    GptHead.skip10:
        beq v1, zero, :GptHead.skip9
        sltiu t0, v1, $101

        bne t0, zero, :GptHead.skip8
        nop

    GptHead.skip9:
        beq zero, zero, :GptHead.end
        addu v0, zero, zero

    GptHead.skip8:
        sltiu t0, s3, 2
        bne t0, zero, :GptHead.skip12
        nop

        lw t0, :Unit.Sectors(s4)
        sltu t0, s3, t0
        bne t0, zero, :GptHead.skip11
        nop

    GptHead.skip12:
        beq zero, zero, :GptHead.end
        addu v0, zero, zero

    GptHead.skip11:
        sw s3, $0(s0)
        sw v1, $4(s0)
        sw v0, $8(s0)
        multu v1, v0
        mflo s0
        addiu s5, zero, -1

    GptHead.loop:
        beq s0, zero, :GptHead.done
        addiu v0, zero, 40

        sw v0, $10(sp)
        sw zero, $14(sp)
        addu a0, s4, zero
        addu a1, s3, zero
        addiu a2, zero, 1
        jal :Move
        addu a3, s2, zero

        bne v0, zero, :GptHead.end
        addu v0, zero, zero

        lw s1, :Unit.Size(s4)
        sltu v0, s0, s1
        beq v0, zero, :GptHead.skip14
        nop

        addu s1, s0, zero

    GptHead.skip14:
        addu a0, s5, zero
        addu a1, s2, zero
        jal :Crc
        addu a2, s1, zero

        addu s5, v0, zero
        subu s0, s0, s1
        beq zero, zero, :GptHead.loop
        addiu s3, s3, 1

    GptHead.done:
        addiu v0, zero, -1
        xor v0, s6, v0
        xor v0, s5, v0
        sltiu v0, v0, 1

    GptHead.end:
        addiu sp, sp, 24
}


//------------------------------------------------------------------------------
Crc:
    addu t0, a1, a2

    Crc.loop:
        beq a1, t0, :Crc.done
        nop

        lbu v0, $0(a1)
        xor a0, a0, v0
        addiu a1, a1, 1
        addiu v1, zero, 8

    Crc.loop2:
        beq v1, zero, :Crc.loop
        andi v0, a0, 1

        beq v0, zero, :Crc.skip
        srl a0, a0, 1

        setreg v0, $edb88320
        xor a0, a0, v0

    Crc.skip:
        beq zero, zero, :Crc.loop2
        addiu v1, v1, -1

    Crc.done:
        jr ra
        addu v0, a0, zero


//------------------------------------------------------------------------------
// A volume if there is a file system and it lies in no other one
//------------------------------------------------------------------------------
fnc AddVolume(EE a0, EE a1, EE a2) \s0,s1,s2,s3
{
    // s1 = first, s2 = u, s3 = count
    addiu sp, sp, -24
    addu s2, a0, zero
    addu s3, a2, zero
    setreg s0, :My
    beq s3, zero, :AddVolume.end
    addu s1, a1, zero

    lw v0, :Unit.Sectors(s2)
    sltu v0, s1, v0
    beq v0, zero, :AddVolume.end
    nop

    lw v0, :Unit.Sectors(s2)
    subu v0, v0, s1
    sltu v0, v0, s3
    beq v0, zero, :AddVolume.skip3
    nop

    lw v0, :Unit.Sectors(s2)
    subu s3, v0, s1

    AddVolume.skip3:
        addiu v0, s0, :My.Volumes
        addiu v1, zero, 0

    AddVolume.loop:
        sltiu t0, v1, :Volumes.Count
        beq t0, zero, :AddVolume.done
        nop

        lw t0, :Volume.Serial(v0)
        beq t0, zero, :AddVolume.skip4
        nop

        lw t0, :Volume.On(v0)
        bne t0, s2, :AddVolume.skip4
        nop

        lw t1, :Volume.First(v0)
        lw t0, :Volume.Length(v0)
        addu t0, t1, t0
        sltu t0, s1, t0
        beq t0, zero, :AddVolume.skip4
        nop

        lw t1, :Volume.First(v0)
        addu t0, s1, s3
        sltu t0, t1, t0
        bne t0, zero, :AddVolume.end
        nop

    AddVolume.skip4:
        addiu v0, v0, :VolumeSize
        beq zero, zero, :AddVolume.loop
        addiu v1, v1, 1

    AddVolume.done:
        addiu v0, zero, 40
        sw v0, $10(sp)
        sw zero, $14(sp)
        addu a0, s2, zero
        addu a1, s1, zero
        addiu a2, zero, 1
        jal :Move
        lw a3, :My.Work(s0)

        bne v0, zero, :AddVolume.end
        nop

        addu a0, s2, zero
        jal :IsVolume
        lw a1, :My.Work(s0)

        beq v0, zero, :AddVolume.end
        nop

        addiu v0, s0, :My.Volumes
        addiu v1, zero, 0

    AddVolume.loop2:
        sltiu t0, v1, :Volumes.Count
        beq t0, zero, :AddVolume.end
        nop

        lw t0, :Volume.Serial(v0)
        bne t0, zero, :AddVolume.skip7
        nop

        sw s2, :Volume.On(v0)
        sw s1, :Volume.First(v0)
        sw s3, :Volume.Length(v0)
        lw v1, :My.Serials(s0)
        addiu v1, v1, 1
        sw v1, :My.Serials(s0)
        lw v1, :My.Serials(s0)
        beq zero, zero, :AddVolume.end
        sw v1, :Volume.Serial(v0)

    AddVolume.skip7:
        addiu v0, v0, :VolumeSize
        beq zero, zero, :AddVolume.loop2
        addiu v1, v1, 1

    AddVolume.end:
        addiu sp, sp, 24
}


//------------------------------------------------------------------------------
// Does a sector look like the first one of FAT or exFAT? The file system module checks the rest.
//------------------------------------------------------------------------------
IsVolume:
    lhu v1, $1fe(a1)
    ori v0, zero, $aa55
    bne v1, v0, :IsVolume.end
    addu v0, zero, zero

    lw v1, $0(a1)                           // a jump, then "EXFAT"
    setreg v0, $459076eb
    bne v1, v0, :IsVolume.skip2
    nop

    lw v1, $4(a1)
    setreg v0, $54414658
    beq v1, v0, :IsVolume.end
    addiu v0, zero, 1

    IsVolume.skip2:
        lbu v0, $0(a1)
        addiu v1, zero, 235
        beq v0, v1, :IsVolume.skip3
        nop

        lbu v1, $0(a1)
        addiu v0, zero, 233
        bne v1, v0, :IsVolume.end
        addu v0, zero, zero

    IsVolume.skip3:
        lbu v1, $b(a1)
        lbu v0, $c(a1)
        sll v0, v0, 8
        or v0, v1, v0
        lbu v1, $d(a1)
        lbu t0, $10(a1)
        lw t2, :Unit.Size(a0)
        bne v0, t2, :IsVolume.skip4
        addiu t1, zero, 0

        beq v1, zero, :IsVolume.skip4
        addiu v0, v1, -1

        and v0, v1, v0
        bne v0, zero, :IsVolume.skip4
        nop

        lhu v0, $e(a1)
        beq v0, zero, :IsVolume.skip4
        addiu v0, t0, -1

        sltiu v0, v0, 2
        beq v0, zero, :IsVolume.skip4
        nop

        lbu v1, $15(a1)
        addiu v0, zero, 240
        beq v1, v0, :IsVolume.skip5
        nop

        lbu v0, $15(a1)
        sltiu v0, v0, 248
        bne v0, zero, :IsVolume.skip4
        nop

    IsVolume.skip5:
        lhu v0, $16(a1)
        lw v1, $24(a1)
        or v0, v0, v1
        beq v0, zero, :IsVolume.skip4
        nop

        addiu t1, zero, 1

    IsVolume.skip4:
        jr ra
        addu v0, t1, zero

    IsVolume.end:
        jr ra
        nop


//==============================================================================
// Numbers
//==============================================================================

//------------------------------------------------------------------------------
// The bytes with the highest one first
//------------------------------------------------------------------------------
Big:
    lbu v0, $0(a0)
    sll v1, v0, 24
    lbu v0, $1(a0)
    sll v0, v0, 16
    or v1, v1, v0
    lbu v0, $2(a0)
    sll v0, v0, 8
    or v0, v1, v0
    lbu v1, $3(a0)
    jr ra
    or v0, v0, v1


//------------------------------------------------------------------------------
// A number at an even address
//------------------------------------------------------------------------------
Half:
    lhu v0, $0(a0)
    lhu v1, $2(a0)
    sll v1, v1, 16
    jr ra
    or v0, v0, v1

string Text.Usbmass "usbmass"


//==============================================================================
// Memory
//==============================================================================

memalign 16
My:
    addradd 1272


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

QueryLibrary:
    hexcode $03e00008
    hexcode $2400000b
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

CpuSuspend:
    hexcode $03e00008
    hexcode $24000011

CpuResume:
    hexcode $03e00008
    hexcode $24000012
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

MemSet:
    hexcode $03e00008
    hexcode $2400000e
    hexcode 0
    hexcode 0

    hexcode $41e00000
    hexcode 0
    hexcode $00000101
    hexcode $61626874                       // "thbase"
    hexcode $00006573

CreateThread:
    hexcode $03e00008
    hexcode $24000004

StartThread:
    hexcode $03e00008
    hexcode $24000006

DelayThread:
    hexcode $03e00008
    hexcode $24000021

SetAlarm:
    hexcode $03e00008
    hexcode $24000023

CancelAlarm:
    hexcode $03e00008
    hexcode $24000025

ToClock:
    hexcode $03e00008
    hexcode $24000027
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

CreateEvent:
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

WaitEvent:
    hexcode $03e00008
    hexcode $2400000a
    hexcode 0
    hexcode 0

    hexcode $41e00000
    hexcode 0
    hexcode $00000101
    hexcode $64627375                       // "usbd"
    hexcode $00000000

RegisterLdd:
    hexcode $03e00008
    hexcode $24000004

ScanDescriptor:
    hexcode $03e00008
    hexcode $24000006

SetPrivate:
    hexcode $03e00008
    hexcode $24000007

GetPrivate:
    hexcode $03e00008
    hexcode $24000008

OpenPipe:
    hexcode $03e00008
    hexcode $24000009

ClosePipe:
    hexcode $03e00008
    hexcode $2400000a

TransferPipe:
    hexcode $03e00008
    hexcode $2400000b

OpenAligned:
    hexcode $03e00008
    hexcode $2400000c
    hexcode 0
    hexcode 0
