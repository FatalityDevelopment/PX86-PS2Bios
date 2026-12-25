/*******************************************************************************
 IOMAN - files and devices (library ioman)
 ******************************************************************************/

ModuleId:
    hexcode :ModuleId.name
    hexcode $00000104

ModuleId.name:                              // texts stay in place here: nothing may follow Variables
    print "IO/File_Manager"


//==============================================================================
// Start
//==============================================================================

fnc Start(void)
{
    setreg a0, :Library
    jal :QueryLibrary
    nop

    if (v0 != zero)
    {
        return 1                            // there is one already: leave
    }

    setreg a0, :Library
    jal :RegisterLibrary
    nop

    call StdioInit()
    return 0
}


//------------------------------------------------------------------------------
// The serial port is device "tty": files 0 (input) and 1 (output) from the start
//------------------------------------------------------------------------------
fnc StdioInit(void)
{
    call AddDrv(:Tty)
    call Open(:Text.Tty, 3, 0)
    call Open(:Text.Tty, 3, 0)
    return 0
}

Text.Tty:
    print "tty00:"


//------------------------------------------------------------------------------
// Library table; an entry is found by its place, counted from 0
//------------------------------------------------------------------------------
Library:
    hexcode $41c00000
    hexcode 0
    hexcode $00000104
    hexcode $616d6f69                       // "ioman"
    hexcode $0000006e
    hexcode :Nothing                        // 0
    hexcode :Nothing                        // 1
    hexcode :Nothing                        // 2
    hexcode :GetDevices                     // 3
    hexcode :Open                           // 4
    hexcode :Close                          // 5
    hexcode :Read                           // 6
    hexcode :Write                          // 7
    hexcode :Lseek                          // 8
    hexcode :Ioctl                          // 9
    hexcode :RemoveFile                     // 10
    hexcode :MakeDir                        // 11
    hexcode :RemoveDir                      // 12
    hexcode :OpenDir                        // 13
    hexcode :Close                          // 14 directories too
    hexcode :ReadDir                        // 15
    hexcode :GetStat                        // 16
    hexcode :ChangeStat                     // 17
    hexcode :Format                         // 18
    hexcode :Nothing                        // 19
    hexcode :AddDrv                         // 20
    hexcode :DelDrv                         // 21
    hexcode :GetDeviceType                  // 22
    hexcode :StdioInit                      // 23
    hexcode :Nothing                        // 24
    hexcode :Rename                         // 25
    hexcode :ChangeDir                      // 26
    hexcode :Sync                           // 27
    hexcode :Mount                          // 28
    hexcode :Unmount                        // 29
    hexcode :Lseek64                        // 30
    hexcode :Devctl                         // 31
    hexcode :SymbolicLink                   // 32
    hexcode :ReadLink                       // 33
    hexcode :Ioctl2                         // 34
    hexcode 0


//------------------------------------------------------------------------------
Nothing:
    jr ra
    addu v0, zero, zero


//------------------------------------------------------------------------------
define File.Mode        $00                 // as given to open; 8 = directory; -1 = free
define File.Unit        $04
define File.Device      $08
define File.Private     $0c                 // for the device
define File.Size        $10

define Device.Name      $00
define Device.Type      $04                 // bit 28: the table goes on after chstat
define Device.Functions $10

define Do.Init          $00                 // places in the function table
define Do.Deinit        $04
define Do.Format        $08
define Do.Open          $0c
define Do.Close         $10
define Do.Read          $14
define Do.Write         $18
define Do.Lseek         $1c
define Do.Ioctl         $20
define Do.Remove        $24
define Do.MakeDir       $28
define Do.RemoveDir     $2c
define Do.OpenDir       $30
define Do.CloseDir      $34
define Do.ReadDir       $38
define Do.GetStat       $3c
define Do.ChangeStat    $40
define Do.Rename        $44
define Do.ChangeDir     $48
define Do.Sync          $4c
define Do.Mount         $50
define Do.Unmount       $54
define Do.Lseek64       $58
define Do.Devctl        $5c
define Do.SymbolicLink  $60
define Do.ReadLink      $64
define Do.Ioctl2        $68


//==============================================================================
// Devices
//==============================================================================

GetDevices:
    setreg v0, :Devices
    jr ra
    nop


//------------------------------------------------------------------------------
// AddDrv(device): 0, or -1 if it is there already or does not start
//------------------------------------------------------------------------------
fnc AddDrv(EE a0) \s0,s1
{
    s0 = a0
    lw a0, :Device.Name(s0)
    call FindDevice(a0, -1)
    if (v0 != zero)
    {
        return -1
    }

    setreg s1, :Devices
    addiu t1, s1, 128

    AddDrv.look:
        lw t0, $0(s1)
        beq t0, zero, :AddDrv.free
        nop

        addiu s1, s1, 4
        bne s1, t1, :AddDrv.look
        nop

        return -1

    AddDrv.free:
        sw s0, $0(s1)
        lw t0, :Device.Functions(s0)
        lw t9, :Do.Init(t0)
        jalr t9
        addu a0, s0, zero

        if (v0 < 0)
        {
            sw zero, $0(s1)
            return -1
        }

        return 0
}


//------------------------------------------------------------------------------
fnc DelDrv(EE a0) \s0                                   // name
{
    call FindDevice(a0, -1)
    if (v0 == zero)
    {
        return -1
    }

    s0 = v1                                 // its place in the table
    lw t0, :Device.Functions(v0)
    lw t9, :Do.Deinit(t0)
    jalr t9
    addu a0, v0, zero

    if (v0 < 0)
    {
        return -1
    }

    sw zero, $0(s0)
    return 0
}


//------------------------------------------------------------------------------
// The device with this name of a1 characters (-1: up to the end mark), or 0. Its
// place in the table in v1.
//------------------------------------------------------------------------------
fnc FindDevice(EE a0, EE a1)
{
    setreg v1, :Devices
    addiu t9, v1, 128

    FindDevice.next:
        lw v0, $0(v1)
        beq v0, zero, :FindDevice.other
        addu t0, a0, zero

        lw t1, :Device.Name(v0)
        addu t2, a1, zero

    FindDevice.compare:
        beq t2, zero, :FindDevice.length
        lbu t4, $0(t1)

        lbu t3, $0(t0)
        bne t3, t4, :FindDevice.other
        addiu t0, t0, 1

        beq t3, zero, :FindDevice.end
        addiu t1, t1, 1

        beq zero, zero, :FindDevice.compare
        addiu t2, t2, -1

    FindDevice.length:                      // the device's name must end here too
        beq t4, zero, :FindDevice.end
        nop

    FindDevice.other:
        addiu v1, v1, 4
        bne v1, t9, :FindDevice.next
        nop

        addu v0, zero, zero

    FindDevice.end:
        nop
}


//------------------------------------------------------------------------------
// Splits "device12:name". Returns the device or 0, the unit in v1, the name in t0.
//------------------------------------------------------------------------------
fnc ParsePath(EE a0) \s0,s1
{
    addiu t1, zero, 32

    ParsePath.space:
        lbu t0, $0(a0)
        beq t0, t1, :ParsePath.space
        addiu a0, a0, 1

    addiu a0, a0, -1
    addu s0, a0, zero
    addiu t1, zero, 58                      // ":"

    ParsePath.colon:
        lbu t0, $0(s0)
        beq t0, zero, :ParsePath.none
        nop

        bne t0, t1, :ParsePath.colon
        addiu s0, s0, 1

    addiu t2, s0, -1                        // the digits before it are the unit
    addu s1, zero, zero
    addiu t3, zero, 1

    ParsePath.digit:
        beq t2, a0, :ParsePath.find
        lbu t0, $ffff(t2)

        addiu t0, t0, -48
        sltiu t1, t0, 10
        beq t1, zero, :ParsePath.find
        nop

        multu t0, t3
        mflo t0
        addu s1, s1, t0
        sll t0, t3, 3
        sll t3, t3, 1
        addu t3, t3, t0
        beq zero, zero, :ParsePath.digit
        addiu t2, t2, -1

    ParsePath.find:
        subu a1, t2, a0
        beq a1, zero, :ParsePath.none
        nop

        call FindDevice(a0, a1)
        addu v1, s1, zero
        beq zero, zero, :ParsePath.end
        addu t0, s0, zero

    ParsePath.none:
        addu v0, zero, zero

    ParsePath.end:
        nop
}


//==============================================================================
// Open files
//==============================================================================

//------------------------------------------------------------------------------
// The open file of a number, or 0. Changes only t0 and t1.
//------------------------------------------------------------------------------
GetFile:
    sltiu t0, a0, 32
    beq t0, zero, :GetFile.none
    sll t0, a0, 4

    setreg v0, :Files
    addu v0, v0, t0
    lw t0, :File.Device(v0)
    bne t0, zero, :GetFile.end
    nop

    GetFile.none:
        addu v0, zero, zero

    GetFile.end:
        jr ra
        nop


//------------------------------------------------------------------------------
fnc OpenDir(EE a0)
{
    addiu a1, zero, 8
    addu a2, zero, zero
    call OpenWith(a0, a1, a2, :Do.OpenDir)
}


//------------------------------------------------------------------------------
fnc Open(EE a0, EE a1, EE a2)                           // name, flags, access rights
{
    call OpenWith(a0, a1, a2, :Do.Open)
}


//------------------------------------------------------------------------------
fnc OpenWith(EE a0, EE a1, EE a2, EE a3) \s0,s1,s2,s3,s4
{
    s1 = a1
    s2 = a2
    s3 = a3
    call ParsePath(a0)
    if (v0 == zero)
    {
        return -19
    }

    addu s4, t0, zero                       // name
    addiu sp, sp, -$20
    sw v0, $14(sp)
    sw v1, $18(sp)
    jal :CpuSuspend
    addiu a0, sp, $10

    setreg s0, :Files
    addiu t1, s0, 512
    lw t2, $14(sp)
    lw v1, $18(sp)

    OpenWith.look:
        lw t0, :File.Device(s0)
        beq t0, zero, :OpenWith.free
        nop

        addiu s0, s0, :File.Size
        bne s0, t1, :OpenWith.look
        nop

        beq zero, zero, :OpenWith.taken
        addu s0, zero, zero

    OpenWith.free:
        sw t2, :File.Device(s0)
        sw s1, :File.Mode(s0)
        sw v1, :File.Unit(s0)
        sw zero, :File.Private(s0)

    OpenWith.taken:
        jal :CpuResume
        lw a0, $10(sp)

        addiu sp, sp, $20
        if (s0 == zero)
        {
            return -24
        }

        addu a0, s0, zero
        addu a1, s4, zero
        addu a3, s2, zero
        addiu t0, zero, :Do.OpenDir
        bne s3, t0, :OpenWith.call
        addu a2, s1, zero

        addu a2, zero, zero

    OpenWith.call:
        addu t4, s3, zero
        jal :CallDevice
        nop

        if (v0 < 0)
        {
            sw zero, :File.Device(s0)
            return v0
        }

        setreg t0, :Files
        subu v0, s0, t0
        srl v0, v0, 4
}


//------------------------------------------------------------------------------
// Calls the function at place t4 of the file's device; the arguments are in place.
// A device that leaves it out gets -48 back.
//------------------------------------------------------------------------------
CallDevice:
    lw t0, :File.Device(a0)
    lw t0, :Device.Functions(t0)
    addu t0, t0, t4
    lw t9, $0(t0)
    beq t9, zero, :CallDevice.none
    addiu v0, zero, -48

    jr t9
    nop

    CallDevice.none:
        jr ra
        nop


//------------------------------------------------------------------------------
fnc Close(EE a0) \s0,s1
{
    s0 = a0
    jal :GetFile
    nop

    if (v0 == zero)
    {
        return -9
    }

    s1 = v0
    lw t0, :File.Mode(s1)
    andi t0, t0, 8
    beq t0, zero, :Close.call
    addiu t4, zero, :Do.Close

    addiu t4, zero, :Do.CloseDir

    Close.call:
        jal :CallDevice
        addu a0, s1, zero

        sw zero, :File.Device(s1)
        if (v0 < 0)
        {
            return v0
        }

        return s0
}


//------------------------------------------------------------------------------
Read:                                       // file, buffer, size
    addiu t4, zero, :Do.Read
    j :Transfer
    addiu t5, zero, 1


//------------------------------------------------------------------------------
Write:
    addiu t4, zero, :Do.Write
    j :Transfer
    addiu t5, zero, 2


//------------------------------------------------------------------------------
ReadDir:                                    // file, entry
    addiu t4, zero, :Do.ReadDir
    addiu t5, zero, 8


//------------------------------------------------------------------------------
fnc Transfer(EE a0, EE a1, EE a2)                       // t4 = function, t5 = mode it needs
{
    jal :GetFile
    nop

    beq v0, zero, :Transfer.bad
    nop

    lw t0, :File.Mode(v0)
    and t0, t0, t5
    beq t0, zero, :Transfer.bad
    nop

    jal :CallDevice
    addu a0, v0, zero

    beq zero, zero, :Transfer.end
    nop

    Transfer.bad:
        addiu v0, zero, -9

    Transfer.end:
        nop
}


//------------------------------------------------------------------------------
fnc Lseek(EE a0, EE a1, EE a2)                          // file, offset, from where
{
    jal :GetFile
    nop

    if (v0 == zero)
    {
        return -9
    }

    sltiu t0, a2, 3
    if (t0 == zero)
    {
        return -22
    }

    addiu t4, zero, :Do.Lseek
    jal :CallDevice
    addu a0, v0, zero
}


//------------------------------------------------------------------------------
fnc Ioctl(EE a0, EE a1, EE a2)                          // file, command, data
{
    jal :GetFile
    nop

    if (v0 == zero)
    {
        return -9
    }

    addiu t4, zero, :Do.Ioctl
    jal :CallDevice
    addu a0, v0, zero
}


//------------------------------------------------------------------------------
// Ioctl2(file, command, data, size, result, its size)
//------------------------------------------------------------------------------
Ioctl2:
    lw t6, $10(sp)
    lw t7, $14(sp)
    j :LongCall
    addiu t4, zero, :Do.Ioctl2


//------------------------------------------------------------------------------
// Lseek64(file, nothing, offset low, high, from where): a 64 bit argument starts at
// an even register. The result is in v0 and v1.
//------------------------------------------------------------------------------
Lseek64:
    lw t6, $10(sp)
    addu t7, zero, zero
    addiu t4, zero, :Do.Lseek64


//------------------------------------------------------------------------------
fnc LongCall(EE a0, EE a1, EE a2, EE a3)                // t4 = function, t6 and t7 = more arguments
{
    jal :GetFile
    nop

    if (v0 == zero)
    {
        return -9
    }

    lw t0, :File.Device(v0)
    lw t0, :Device.Type(t0)
    lui t1, $1000
    and t0, t0, t1
    if (t0 == zero)
    {
        return -48
    }

    addiu sp, sp, -$18
    sw t6, $10(sp)
    sw t7, $14(sp)
    jal :CallDevice
    addu a0, v0, zero

    addiu sp, sp, $18
}


//------------------------------------------------------------------------------
fnc GetDeviceType(EE a0)                                // file
{
    jal :GetFile
    nop

    if (v0 == zero)
    {
        return -9
    }

    lw v0, :File.Device(v0)
    lw v0, :Device.Type(v0)
}


//==============================================================================
// Calls with a name. The device gets a file structure that is not open.
//==============================================================================

RemoveFile:
    addu a1, zero, zero
    j :NameCall
    addiu t4, zero, :Do.Remove


//------------------------------------------------------------------------------
MakeDir:
    j :NameCall
    addiu t4, zero, :Do.MakeDir


//------------------------------------------------------------------------------
RemoveDir:
    addu a1, zero, zero
    j :NameCall
    addiu t4, zero, :Do.RemoveDir


//------------------------------------------------------------------------------
GetStat:                                    // name, result
    j :NameCall
    addiu t4, zero, :Do.GetStat


//------------------------------------------------------------------------------
ChangeStat:                                 // name, values, which
    j :NameCall
    addiu t4, zero, :Do.ChangeStat


//------------------------------------------------------------------------------
Format:                                     // device, block device, data, size
    j :NameCall
    addiu t4, zero, :Do.Format


//------------------------------------------------------------------------------
Rename:                                     // old, new: on the same unit
    j :TwoNames
    addiu t4, zero, :Do.Rename


//------------------------------------------------------------------------------
ChangeDir:
    addu a1, zero, zero
    j :NameCall
    addiu t4, zero, :Do.ChangeDir


//------------------------------------------------------------------------------
Sync:                                       // device, flag
    j :NameCall
    addiu t4, zero, :Do.Sync


//------------------------------------------------------------------------------
Mount:                                      // file system, device, flags, data, size
    lw t6, $10(sp)
    j :NameCall
    addiu t4, zero, :Do.Mount


//------------------------------------------------------------------------------
Unmount:
    addu a1, zero, zero
    j :NameCall
    addiu t4, zero, :Do.Unmount


//------------------------------------------------------------------------------
Devctl:                                     // name, command, data, size, result, its size
    lw t6, $10(sp)
    lw t7, $14(sp)
    j :NameCall
    addiu t4, zero, :Do.Devctl


//------------------------------------------------------------------------------
SymbolicLink:                               // old, new: on the same unit
    j :TwoNames
    addiu t4, zero, :Do.SymbolicLink


//------------------------------------------------------------------------------
ReadLink:                                   // name, buffer, size
    j :NameCall
    addiu t4, zero, :Do.ReadLink


//------------------------------------------------------------------------------
// The second name must be on the same device and unit; it goes on without them
//------------------------------------------------------------------------------
fnc TwoNames(EE a0, EE a1) \s0,s1,s2,s3,s4
{
    s0 = a0
    s1 = a1
    s2 = t4
    call HasColon(s1)
    if (v0 != zero)
    {
        call ParsePath(s1)
        addu s4, v0, zero
        s3 = v1
        s1 = t0
        call ParsePath(s0)
        beq v0, zero, :TwoNames.call        // NameCall says what is wrong
        nop

        bne s4, v0, :TwoNames.other
        nop

        bne s3, v1, :TwoNames.other
        nop
    }

    TwoNames.call:
        addu t4, s2, zero
        addu a0, s0, zero
        jal :NameCall
        addu a1, s1, zero

        beq zero, zero, :TwoNames.end
        nop

    TwoNames.other:
        addiu v0, zero, -18

    TwoNames.end:
        nop
}


//------------------------------------------------------------------------------
fnc HasColon(EE a0)
{
    addiu t1, zero, 58

    HasColon.next:
        lbu t0, $0(a0)
        beq t0, zero, :HasColon.end
        addu v0, zero, zero

        bne t0, t1, :HasColon.next
        addiu a0, a0, 1

        addiu v0, zero, 1

    HasColon.end:
        nop
}


//------------------------------------------------------------------------------
// a0 = name, a1 to a3, t6 and t7 = the other arguments, t4 = function
//------------------------------------------------------------------------------
fnc NameCall(EE a0, EE a1, EE a2, EE a3) \s0,s1,s2,s3,s4,s5
{
    s0 = a1
    s1 = a2
    s2 = a3
    s3 = t4
    s4 = t6
    s5 = t7
    call ParsePath(a0)
    if (v0 == zero)
    {
        return -19
    }

    addiu t1, zero, :Do.ChangeStat
    sltu t1, t1, s3
    beq t1, zero, :NameCall.call
    lw t1, :Device.Type(v0)

    lui t2, $1000
    and t1, t1, t2
    if (t1 == zero)
    {
        return -48
    }

    NameCall.call:
        addiu sp, sp, -$30
        sw zero, $20(sp)                    // a file: mode, unit, device, private
        sw v1, $24(sp)
        sw v0, $28(sp)
        sw zero, $2c(sp)
        sw s2, $10(sp)
        sw s4, $14(sp)
        sw s5, $18(sp)
        addu t4, s3, zero
        addiu a0, sp, $20
        addu a1, t0, zero
        addu a2, s0, zero
        jal :CallDevice
        addu a3, s1, zero

        addiu sp, sp, $30
        addiu t0, zero, :Do.Devctl          // only these two give more than success back
        beq s3, t0, :NameCall.end
        addiu t0, zero, :Do.ReadLink

        beq s3, t0, :NameCall.end
        nop

        blez v0, :NameCall.end
        nop

        addu v0, zero, zero

    NameCall.end:
        nop
}


//==============================================================================
// Device "tty": writes to the serial port
//==============================================================================

Tty:                                        // name, type, version, description, functions
    hexcode :Tty.name
    hexcode 3
    hexcode 1
    hexcode :Tty.text
    hexcode :Tty.functions

Tty.name:
    print "tty"
Tty.text:
    print "serial port"

Tty.functions:
    hexcode :Nothing                        // init
    hexcode :Nothing                        // deinit
    hexcode :Nothing                        // format
    hexcode :Nothing                        // open
    hexcode :Nothing                        // close
    hexcode :Nothing                        // read
    hexcode :TtyWrite                       // write
    hexcode :Nothing                        // lseek
    hexcode :Nothing                        // ioctl
    hexcode :Nothing                        // remove
    hexcode :Nothing                        // mkdir
    hexcode :Nothing                        // rmdir
    hexcode :Nothing                        // dopen
    hexcode :Nothing                        // dclose
    hexcode :Nothing                        // dread
    hexcode :Nothing                        // getstat
    hexcode :Nothing                        // chstat


//------------------------------------------------------------------------------
TtyWrite:                                   // file, text, size
    lui t0, $bf80
    blez a2, :TtyWrite.end
    addu v0, a2, zero

    TtyWrite.next:
        lbu t1, $0(a1)
        addiu a1, a1, 1
        addiu a2, a2, -1
        bne a2, zero, :TtyWrite.next
        sb t1, $380c(t0)

    TtyWrite.end:
        jr ra
        nop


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


//==============================================================================
// Memory. File managers that programs bring along find this module by its name and
// take the devices from here, 12 bytes behind the start.
//==============================================================================

memalign 16
Variables:                                  // from here on nothing is stored, see module.ps1
    addradd 8

Devices:                                    // 32
    addradd 124

Files:                                      // 32
    addradd 504
    hexcode 0
