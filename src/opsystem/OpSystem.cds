/*******************************************************************************
 OpSystem - the program the EE kernel loads from ROM and starts with ExecPS2()

 It starts the game in the drive: reads SYSTEM.CNF, loads the program BOOT2 names,
 restarts the IOP with modules from the disc and runs the program. LoadExecPS2()
 also comes here, with the program's path and arguments. Without a disc it halts;
 the system browser will take that place.

 It stays below $00100000, where programs begin. The drive belongs to the IOP, so
 all reading goes through the disc service of the IOP kernel (src/iop/Disc.cds).
 ******************************************************************************/

define Sys.ExecPS2          $07
define Sys.SetupThread      $3c
define Sys.SetOsdConfig     $4a
define Sys.SifStopDma       $6b
define Sys.SetOsdConfig2    $6e
define Sys.SifSetDma        $77
define Sys.SifSetDChain     $78
define Sys.SifSetReg        $79
define Sys.SifGetReg        $7a
define Sys.Unpack           $100

define Req.Lsn              $60             // the request, as in src/iop/Disc.cds
define Req.Count            $64
define Req.Data             $68
define Req.Reply            $6c
define Req.Command          $7c

define Buffer               $000d0000       // 16 sectors
define Header               $000d8000       // first sector of the program
define Args                 $000d9000       // argc, argv[16], text
define Stack                $000e0000


//==============================================================================
// Start
//==============================================================================

address $00082000

OpSystem:
    addiu a0, zero, 0                       // gp
    setreg a1, :Stack
    setreg a2, $00010000
    setreg a3, :Args
    setreg t0, :Halt
    addiu v1, zero, :Sys.SetupThread
    syscall

    daddu sp, v0, zero
    call Main()


//------------------------------------------------------------------------------
Halt:
    beq zero, zero, :Halt
    nop


//------------------------------------------------------------------------------
fnc Main(void) \s0,s1
{
    call ConnectDisc()
    setreg t0, :Args
    lw s0, $4(t0)                           // argv[0]
    lw t2, $0(t0)
    beq t2, zero, :Main.path                // none: the program ended with Exit()
    daddu t1, zero, zero

    lw t1, $0(s0)

    Main.path:

    if (t1 != $6f726463)                    // "cdro": LoadExecPS2() of a program on the disc
    {
        call ReadSettings()
        call ReadBootPath()
        if (v0 == zero)
        {
            call Print(:Text.NoDisc)
            return 0
        }

        s0 = v0
        setreg t0, :Args                    // the program gets its own path as argv[0]
        addiu t1, zero, 1
        sw t1, $0(t0)
        sw s0, $4(t0)
    }

    call LoadProgram(s0)
    if (v0 == zero)
    {
        call Print(:Text.NoProgram)
        call Print(s0)
        call Print(:Text.Newline)
        return 0
    }

    s1 = v0
    call Print(:Text.Starting)
    call Print(s0)
    call Print(:Text.Newline)
    call RestartIop()

    daddu a0, s1, zero                      // entry
    daddu a1, zero, zero                    // gp: set by the program itself
    setreg t0, :Args
    lw a2, $0(t0)
    addiu a3, t0, 4
    addiu v1, zero, :Sys.ExecPS2
    syscall
}

string Text.NoDisc "OpSystem: no PlayStation 2 disc\n"
string Text.NoProgram "OpSystem: cannot load "
string Text.Starting "OpSystem: starting "
string Text.Newline "\n"


//------------------------------------------------------------------------------
fnc Print(EE a0)
{
    setreg t0, $1000f180                    // EE stdio port
    while (1)
    {
        lbu t1, $0(a0)
        if (t1 == zero)
        {
            break
        }

        sb t1, $0(t0)
        addiu a0, a0, 1
    }
}


//==============================================================================
// IOP
//==============================================================================

//------------------------------------------------------------------------------
fnc GetSifReg(EE a0)
{
    addiu v1, zero, :Sys.SifGetReg
    syscall
}


//------------------------------------------------------------------------------
fnc SetSifReg(EE a0, EE a1)
{
    addiu v1, zero, :Sys.SifSetReg
    syscall
}


//------------------------------------------------------------------------------
// Waits for the IOP to finish starting. Returns its flags.
//------------------------------------------------------------------------------
fnc WaitForIop(void)
{
    WaitForIop.look:
        call GetSifReg(4)
        lui t0, 4
        and t0, t0, v0
        beq t0, zero, :WaitForIop.look
        nop
}


//------------------------------------------------------------------------------
// Sends a0 bytes from Packet to address a1 of the IOP
//------------------------------------------------------------------------------
fnc SendPacket(EE a0, EE a1)
{
    setreg t0, :Transfer
    sw a1, $4(t0)
    sw a0, $8(t0)
    daddu a0, t0, zero
    addiu a1, zero, 1
    addiu v1, zero, :Sys.SifSetDma
    syscall
}

memalign 16
Transfer:                                   // from, to, bytes, flags: interrupt the IOP at the end
    hexcode :Packet
    hexcode 0
    hexcode 0
    hexcode $44

memalign 64
Packet:
    addradd 128

memalign 64
Reply:
    addradd 64


//------------------------------------------------------------------------------
// Copies text to Packet + a0
//------------------------------------------------------------------------------
fnc PacketText(EE a0, EE a1)
{
    setreg t0, :Packet
    addu t0, t0, a0
    addiu t2, zero, 79

    PacketText.next:
        lbu t1, $0(a1)
        addiu a1, a1, 1
        beq t1, zero, :PacketText.end
        addiu t2, t2, -1

        sb t1, $0(t0)
        bne t2, zero, :PacketText.next
        addiu t0, t0, 1

    PacketText.end:
        sb zero, $0(t0)
}


//------------------------------------------------------------------------------
// After power on the IOP is in its disc service. When a program is running already
// (LoadExecPS2), the modules in the IOP get the command to restart it into the
// service: header (size, 0, command number, 0), length of the text, 0, text.
//------------------------------------------------------------------------------
fnc ConnectDisc(void) \s0
{
    call WaitForIop()
    lui t0, 2                               // commands are up: modules are running
    and t0, t0, v0
    if (t0 != zero)
    {
        call GetSifReg(2)                   // where they take commands
        s0 = v0
        setreg t0, :Packet
        addiu t1, zero, 104
        sw t1, $0(t0)
        sw zero, $4(t0)
        setreg t1, $80000003
        sw t1, $8(t0)
        sw zero, $c(t0)
        addiu t1, zero, 9
        sw t1, $10(t0)
        sw zero, $14(t0)
        call PacketText($18, :Text.Service)
        addiu v1, zero, :Sys.SifStopDma
        syscall
        lui a1, 4
        call SetSifReg(4, a1)               // writing a flag clears it
        call SendPacket(104, s0)
        lui a1, 3
        call SetSifReg(4, a1)
        call WaitForIop()
    }
}

string Text.Service "rom0:DISC"


//------------------------------------------------------------------------------
// Sends a request and waits for the reply; Req.Lsn, Count and Data are set
//------------------------------------------------------------------------------
fnc Request(EE a0) \s0                                  // command
{
    setreg t0, :Packet
    sw a0, :Req.Command(t0)
    setreg t1, :Reply
    sw t1, :Req.Reply(t0)
    addiu v1, zero, :Sys.SifSetDChain
    syscall
    call GetSifReg(2)
    s0 = v0
    call SendPacket(128, s0)
    setreg t0, $1000c000                    // DMA channel 5 stops after the reply

    Request.wait:
        lw t1, $0(t0)
        andi t1, t1, $100
        bne t1, zero, :Request.wait
        nop
}


//------------------------------------------------------------------------------
// The IOP leaves the service and loads its modules. The transfer channel and the
// kernel's SIF registers go back to how a program finds them after power on.
//------------------------------------------------------------------------------
fnc RestartIop(void) \s0
{
    call PacketText(0, :Text.Modules)
    lui a1, 7
    call SetSifReg(4, a1)
    call GetSifReg(2)
    s0 = v0
    setreg t0, :Packet
    addiu t1, zero, 3
    sw t1, :Req.Command(t0)
    call SendPacket(128, s0)
    call WaitForIop()

    addiu v1, zero, :Sys.SifStopDma
    syscall
    setreg t0, $1000e010                    // the channel's old interrupt
    addiu t1, zero, $20
    sw t1, $0(t0)
    lui a0, $8000
    call SetSifReg(a0, 0)
    setreg a0, $80000001
    call SetSifReg(a0, 0)
    setreg a0, $80000002
    call SetSifReg(a0, 0)
}

string Text.Modules "rom0:UDNL"


//------------------------------------------------------------------------------
// Gives the EE kernel the settings that are in the NVM now. They stay there when
// programs follow each other. After LoadExecPS2() of a program on the disc this is
// not done again, so that what a program set itself also stays.
//------------------------------------------------------------------------------
fnc ReadSettings(void)
{
    call Request(4)
    setreg a0, :Reply
    addiu v1, zero, :Sys.SetOsdConfig
    syscall

    setreg a0, :Reply
    addiu a0, a0, 4
    addiu a1, zero, 4
    daddu a2, zero, zero
    addiu v1, zero, :Sys.SetOsdConfig2
    syscall
}


//==============================================================================
// Disc
//==============================================================================

//------------------------------------------------------------------------------
// Returns the first sector of a file, and its size in v1; or 0
//------------------------------------------------------------------------------
fnc FindFile(EE a0)                                     // path
{
    daddu a1, a0, zero
    call PacketText(0, a1)
    call Request(1)
    setreg t0, :Reply
    lw v0, $0(t0)
    lw v1, $4(t0)
}


//------------------------------------------------------------------------------
// Reads up to 16 sectors to Buffer. Returns 1 if all came.
//------------------------------------------------------------------------------
fnc ReadSectors(EE a0, EE a1)                           // first sector, count
{
    setreg t0, :Packet
    sw a0, :Req.Lsn(t0)
    sw a1, :Req.Count(t0)
    setreg t1, :Buffer
    sw t1, :Req.Data(t0)
    call Request(2)
    setreg t0, :Reply
    lw v0, $0(t0)
}


//------------------------------------------------------------------------------
// Finds the line "BOOT2 = path" in SYSTEM.CNF. Returns the path, or 0.
//------------------------------------------------------------------------------
fnc ReadBootPath(void) \s0
{
    call FindFile(:Text.Cnf)
    if (v0 == zero)
    {
        return 0
    }

    daddu a0, v0, zero
    slti t0, v1, 2047
    if (t0 == zero)
    {
        addiu v1, zero, 2047
    }

    s0 = v1
    call ReadSectors(a0, 1)
    if (v0 == zero)
    {
        return 0
    }

    setreg t0, :Buffer
    addu t1, t0, s0
    sb zero, $0(t1)

    ReadBootPath.find:
        lbu t1, $0(t0)
        beq t1, zero, :ReadBootPath.none
        lwr t1, $0(t0)

        lwl t1, $3(t0)
        lbu t2, $4(t0)
        addiu t0, t0, 1
        setreg t3, $544f4f42                // "BOOT"
        bne t1, t3, :ReadBootPath.find
        addiu t3, zero, $32                 // "2"

        bne t2, t3, :ReadBootPath.find
        nop

    addiu t0, t0, 4

    ReadBootPath.space:                     // spaces, tabs and =
        lbu t1, $0(t0)
        beq t1, zero, :ReadBootPath.none
        addiu t0, t0, 1

        sltiu t2, t1, 33
        bne t2, zero, :ReadBootPath.space
        addiu t2, zero, $3d

        beq t1, t2, :ReadBootPath.space
        nop

    addiu t0, t0, -1
    setreg v0, :BootPath
    daddu t3, v0, zero
    addiu t4, v0, 79

    ReadBootPath.copy:
        lbu t1, $0(t0)
        addiu t0, t0, 1
        sltiu t2, t1, 33
        bne t2, zero, :ReadBootPath.end
        nop

        sb t1, $0(t3)
        addiu t3, t3, 1
        bne t3, t4, :ReadBootPath.copy
        nop

    ReadBootPath.end:
        sb zero, $0(t3)
        return v0

    ReadBootPath.none:
        return 0
}

string Text.Cnf "SYSTEM.CNF"

memalign 16
BootPath:
    addradd 80


//==============================================================================
// Program
//==============================================================================

//------------------------------------------------------------------------------
// Loads an executable on the disc, or one that is packed. Returns its entry point, or 0.
//------------------------------------------------------------------------------
fnc LoadProgram(EE a0) \s0,s1,s2                        // path
{
    call FindFile(a0)
    if (v0 == zero)
    {
        return 0
    }

    s0 = v0
    s1 = v1
    call ReadSectors(s0, 1)
    if (v0 == zero)
    {
        return 0
    }

    setreg a0, :Header                      // Buffer is needed for the segments
    setreg a1, :Buffer
    call Copy(a0, a1, 2048)
    setreg t0, :Header
    lw t1, $0(t0)
    if (t1 == $315a4443)                    // "CDZ1"
    {
        call LoadPacked(s0, s1)
        return v0
    }

    if (t1 != $464c457f)                    // "\x7fELF"
    {
        return 0
    }

    lw t1, $1c(t0)
    addu s1, t0, t1                         // program headers
    lhu s2, $2c(t0)
    while (s2 != zero)
    {
        lw t0, $0(s1)
        if (t0 == 1)
        {
            call LoadSegment(s0, s1)
            if (v0 == zero)
            {
                return 0
            }
        }

        addiu s1, s1, $20
        addiu s2, s2, -1
    }

    setreg t0, :Header
    lw v0, $18(t0)
}


//------------------------------------------------------------------------------
// Loads a packed program: reads the file to a place where the program does not come,
// and unpacks it. Info and sections are described in src/ee/Extended.cds. Returns the
// entry point, or 0.
//------------------------------------------------------------------------------
fnc LoadPacked(EE a0, EE a1) \s0,s1                     // first sector, size
{
    s0 = a0
    setreg t0, :Header
    lw t1, $4(t0)                           // entry; 0: this is a file, no program
    lw t2, $8(t0)
    beq t1, zero, :LoadPacked.bad
    addiu t2, t2, -1

    sltiu t2, t2, 127                       // their descriptions fit in the first sector
    beq t2, zero, :LoadPacked.bad
    nop

    call FindRoom(a1)
    s1 = v0
    beq s1, zero, :LoadPacked.bad
    nop

    setreg t0, :Whole                       // the file as one segment
    sw s1, $8(t0)
    sw a1, $10(t0)
    sw a1, $14(t0)
    call LoadSegment(s0, t0)
    beq v0, zero, :LoadPacked.bad
    nop

    daddu a0, zero, zero                    // the blob follows the info
    daddu a1, s1, zero
    daddu a2, zero, zero
    addiu v1, zero, :Sys.Unpack
    syscall

    addiu t0, zero, -1
    beq v0, t0, :LoadPacked.bad
    nop

    return v0

    LoadPacked.bad:
        return 0
}

Whole:                                      // a program header, see LoadSegment
    addradd $20


//------------------------------------------------------------------------------
// Looks for room for a packed file of a0 bytes: at the end of memory, or else right
// below one of the program's sections. Returns the address, or 0 if there is none, a
// section lies outside the memory for programs or the file is too short for them.
// Keeps a0 and a1.
//------------------------------------------------------------------------------
fnc FindRoom(EE a0)
{
    setreg t0, :Header
    lw t1, $8(t0)
    sll t1, t1, 4
    addiu t0, t0, $10                       // sections, t0 to t1
    addu t1, t0, t1
    lui t8, $0010                           // memory for programs, t8 to t9
    lui t9, $0200
    daddu t2, t0, zero
    subu v1, t1, t0
    addiu v1, v1, $10                       // where the data of the next section is in the file

    FindRoom.check:
        lw t3, $0(t2)
        lw t4, $c(t2)
        sltu t5, t3, t8
        bne t5, zero, :FindRoom.none
        sltu t5, t9, t3

        bne t5, zero, :FindRoom.none
        subu t5, t9, t3

        sltu t5, t5, t4
        bne t5, zero, :FindRoom.none
        lw t5, $8(t2)

        sltu t5, t4, t5
        bne t5, zero, :FindRoom.none
        lw t5, $4(t2)

        sltu t6, a0, t5
        bne t6, zero, :FindRoom.none
        addiu t5, t5, 15

        srl t5, t5, 4
        sll t5, t5, 4
        addu v1, v1, t5
        sltu t6, a0, v1
        bne t6, zero, :FindRoom.none
        addiu t2, t2, $10

        bne t2, t1, :FindRoom.check
        nop

    daddu t2, t0, zero
    daddu t3, t9, zero                      // where the file would end

    FindRoom.try:
        subu t4, t3, t8
        sltu t4, t4, a0
        bne t4, zero, :FindRoom.next
        subu v0, t3, a0

        srl v0, v0, 4
        sll v0, v0, 4
        sltu t4, v0, t8
        bne t4, zero, :FindRoom.next
        daddu t5, t0, zero

    FindRoom.section:                       // free of each section?
        lw t6, $0(t5)
        lw t7, $c(t5)
        addu t7, t6, t7
        sltu t6, t6, t3
        sltu t7, v0, t7
        and t6, t6, t7
        bne t6, zero, :FindRoom.next
        addiu t5, t5, $10

        bne t5, t1, :FindRoom.section
        nop

        return v0

    FindRoom.next:
        beq t2, t1, :FindRoom.none
        nop

        lw t3, $0(t2)
        beq zero, zero, :FindRoom.try
        addiu t2, t2, $10

    FindRoom.none:
        return 0
}


//------------------------------------------------------------------------------
// Program header: $4 place in the file, $8 address, $10 size in the file, $14 in
// memory. Segments with nothing in the file are overlays, which can lie over the
// others: the program sets them up itself.
//------------------------------------------------------------------------------
fnc LoadSegment(EE a0, EE a1) \s0,s1,s2,s3,s4,s5,s6     // file's first sector, program header
{
    s6 = a1
    lw t0, $10(s6)
    if (t0 == zero)
    {
        return 1
    }

    lw s2, $8(s6)
    lui t0, $0010
    sltu t0, s2, t0
    if (t0 != zero)                         // this program and the kernel are there
    {
        return 0
    }

    lw t0, $4(s6)
    srl t1, t0, 11
    addu s0, a0, t1                         // next sector
    andi s1, t0, 2047                       // bytes to skip in it
    lw s3, $10(s6)                          // bytes left
    while (s3 != zero)
    {
        addu t0, s1, s3
        addiu t0, t0, 2047
        srl s4, t0, 11
        sltiu t0, s4, 16
        if (t0 == zero)
        {
            addiu s4, zero, 16
        }

        call ReadSectors(s0, s4)
        if (v0 == zero)
        {
            return 0
        }

        sll s5, s4, 11
        subu s5, s5, s1                     // bytes that came
        sltu t0, s3, s5
        if (t0 != zero)
        {
            s5 = s3
        }

        setreg a1, :Buffer
        addu a1, a1, s1
        call Copy(s2, a1, s5)
        addu s0, s0, s4
        addu s2, s2, s5
        subu s3, s3, s5
        s1 = 0
    }

    lw t0, $10(s6)
    lw t1, $14(s6)
    subu a1, t1, t0
    call Clear(s2, a1)
    return 1
}


//------------------------------------------------------------------------------
// 16 bytes at a time where both addresses allow it
//------------------------------------------------------------------------------
fnc Copy(EE a0, EE a1, EE a2)                           // to, from, bytes
{
    or t0, a0, a1
    andi t0, t0, 15
    if (t0 == zero)
    {
        srl t0, a2, 4
        andi a2, a2, 15
        while (t0 != zero)
        {
            lq t1, $0(a1)
            addiu a1, a1, $10
            addiu t0, t0, -1
            sq t1, $0(a0)
            addiu a0, a0, $10
        }
    }

    while (a2 != zero)
    {
        lbu t1, $0(a1)
        addiu a1, a1, 1
        addiu a2, a2, -1
        sb t1, $0(a0)
        addiu a0, a0, 1
    }
}


//------------------------------------------------------------------------------
fnc Clear(EE a0, EE a1)                                 // address, bytes
{
    while (a1 != zero)
    {
        andi t0, a0, 15
        sltiu t1, a1, 16
        or t0, t0, t1
        if (t0 == zero)
        {
            sq zero, $0(a0)
            addiu a0, a0, $10
            addiu a1, a1, -$10
        }
        else
        {
            sb zero, $0(a0)
            addiu a0, a0, 1
            addiu a1, a1, -1
        }
    }
}

elf.entry :OpSystem
