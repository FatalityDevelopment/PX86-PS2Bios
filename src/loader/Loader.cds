/*******************************************************************************
 Loader - starts programs from a disc, and OpSystem again

 The EE kernel starts it from ROM for LoadExecPS2(), with the program's path and
 arguments: it loads the program, restarts the IOP with modules from the disc and runs
 the program. Exit() comes here too, with the path of OpSystem: then the IOP gets the
 modules from ROM again before OpSystem starts. If a program cannot be loaded, OpSystem
 starts as well.

 Its code and its variables stay below $00088000. Most programs begin at $00100000, some
 lower; the buffer for the sectors goes where the program does not come. The drive
 belongs to the IOP, so all reading goes through the disc service of the IOP kernel (src/iop/Disc.cds).
 ******************************************************************************/

define Sys.LoadExecPS2      $06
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

define Header               $00083000       // first sector of the program
define Args                 $00083800       // argc, argv[16], text
define Stack                $00083a00
define StackSize            $00004600       // up to $88000: unpacking takes 11 KB
define Lowest               $00088000       // programs begin here or above
define Buffer.Size          $8000           // 16 sectors


//==============================================================================
// Start
//==============================================================================

address $00082000

Loader:
    addiu a0, zero, 0                       // gp
    setreg a1, :Stack
    setreg a2, :StackSize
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
    lw t1, $0(s0)
    if (t1 == $6f726463)                    // "cdro"
    {
        call LoadProgram(s0)
        if (v0 != zero)
        {
            s1 = v0
            call Print(:Text.Starting)
            call Print(s0)
            call Print(:Text.Newline)
            call RestartIop(:Text.DiscModules)

            daddu a0, s1, zero              // entry
            daddu a1, zero, zero            // gp: set by the program itself
            setreg t0, :Args
            lw a2, $0(t0)
            addiu a3, t0, 4
            addiu v1, zero, :Sys.ExecPS2
            syscall
        }
    }

    setreg t0, :Args
    lw t1, $0(t0)
    addiu s1, t1, -1                        // OpSystem gets the arguments behind its path
    lw t2, $4(s0)
    if (t2 != $53504f3a)                    // "rom0:OPSYSTEM"
    {
        call Print(:Text.NoProgram)
        call Print(s0)
        call Print(:Text.Newline)
        s1 = 0
    }

    call ReadSettings()
    call RestartIop(:Text.RomModules)
    setreg a0, :Text.OpSystem
    daddu a1, s1, zero
    setreg a2, :Args
    addiu a2, a2, 8
    addiu v1, zero, :Sys.LoadExecPS2
    syscall
}

string Text.NoProgram "Loader: cannot load "
string Text.Starting "Loader: starting "
string Text.Newline "\n"
string Text.OpSystem "rom0:OPSYSTEM"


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
// The modules in the IOP get the command to restart it into the disc service, unless it
// is there already: header (size, 0, command number, 0), length of the text, 0, text.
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
fnc RestartIop(EE a0) \s0                               // command
{
    daddu a1, a0, zero
    call PacketText(0, a1)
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

string Text.DiscModules "rom0:UDNL cdrom0:"        // with any image that is on the disc
string Text.RomModules "rom0:BOOT"


//------------------------------------------------------------------------------
// Gives the EE kernel the settings that are in the NVM now, before OpSystem starts.
// Programs that follow each other keep them, also what a program set itself.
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
    lw t1, $0(t1)
    sw t1, :Req.Data(t0)
    call Request(2)
    setreg t0, :Reply
    lw v0, $0(t0)
}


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
    lw a1, $0(a1)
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
    lhu t2, $2c(t0)
    sll t2, t2, 5
    addu t1, t1, t2
    sltiu t1, t1, 2049                      // only the program headers in the first sector are known
    if (t1 == zero)
    {
        return 0
    }

    call PlaceBuffer()
    if (v0 == zero)
    {
        return 0
    }

    setreg t0, :Header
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
// Looks for a place for Buffer that no segment touches: below $00100000, or else from
// the end of memory down. Returns 0 if there is none. The first sector is in Header.
//------------------------------------------------------------------------------
Buffer:                                     // its address
    hexcode $000f8000

fnc PlaceBuffer(void)
{
    setreg v0, $000f8000
    setreg v1, :Header
    lw t0, $1c(v1)
    addu v1, v1, t0                         // program headers
    setreg t8, :Buffer.Size

    PlaceBuffer.try:
        setreg t0, :Header
        lhu t1, $2c(t0)
        daddu t0, v1, zero
        addu t2, v0, t8                     // the place ends here

    PlaceBuffer.segment:
        beq t1, zero, :PlaceBuffer.end
        lw t3, $0(t0)

        addiu t1, t1, -1
        addiu t4, zero, 1
        lw t5, $8(t0)                       // address
        lw t6, $14(t0)                      // and size in memory
        bne t3, t4, :PlaceBuffer.segment
        addiu t0, t0, $20

        addu t6, t5, t6
        sltu t5, t5, t2
        sltu t6, v0, t6
        and t5, t5, t6
        beq t5, zero, :PlaceBuffer.segment
        nop

        setreg t3, :Lowest
        beq v0, t3, :PlaceBuffer.above
        lui t4, $0010

        beq v0, t4, :PlaceBuffer.none
        nop

        beq zero, zero, :PlaceBuffer.try
        subu v0, v0, t8

    PlaceBuffer.above:
        setreg v0, $01ff8000
        beq zero, zero, :PlaceBuffer.try
        nop

    PlaceBuffer.none:
        return 0

    PlaceBuffer.end:
        setreg t0, :Buffer
        sw v0, $0(t0)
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
    setreg t0, :Lowest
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
        lw a1, $0(a1)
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

elf.entry :Loader
