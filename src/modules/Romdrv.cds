/*******************************************************************************
 ROMDRV - device "rom": the files in the boot ROM
 ******************************************************************************/

ModuleId:
    hexcode :ModuleId.name
    hexcode $00000201

string ModuleId.name "ROM_file_driver"


//==============================================================================
// Start
//==============================================================================

//------------------------------------------------------------------------------
// The ROM begins with its reset code. The directory is where the name "RESET" lies.
//------------------------------------------------------------------------------
fnc Start(void) \s0
{
    lui s0, $bfc0
    setreg t1, $45534552                    // "RESE"
    lui t2, $bfc4

    Start.look:
        lw t0, $0(s0)
        beq t0, t1, :Start.found
        addiu s0, s0, $10

        bne s0, t2, :Start.look
        nop

        return 1

    Start.found:
        addiu s0, s0, -$10
        setreg t0, :Directory
        sw s0, $0(t0)

    setreg a0, :Text.Name
    jal :DelDrv
    nop

    setreg a0, :Device
    jal :AddDrv
    nop

    sltu v0, zero, v0                       // 0 stays, 1 leaves
}


//------------------------------------------------------------------------------
Device:                                     // name, type, version, description, functions
    hexcode :Text.Name
    hexcode $10
    hexcode 1
    hexcode :Text.Description
    hexcode :Functions

string Text.Name "rom"
string Text.Description "ROM files"

Functions:
    hexcode :Nothing                        // init
    hexcode :Nothing                        // deinit
    hexcode :Nothing                        // format
    hexcode :Open
    hexcode :Close
    hexcode :Read
    hexcode :Nothing                        // write
    hexcode :Lseek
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
Nothing:
    jr ra
    addu v0, zero, zero


//------------------------------------------------------------------------------
// An open file; File.Private of the ioman file points to it
//------------------------------------------------------------------------------
define File.Private     $0c
define File.Unit        $04

define Rom.Data         $00                 // 0 = free
define Rom.Size         $04
define Rom.Place        $08


//==============================================================================
// Functions
//==============================================================================

//------------------------------------------------------------------------------
// Names in the ROM have up to 10 characters. A directory entry: name, 2 bytes more,
// size. Files follow each other on 16 byte boundaries.
//------------------------------------------------------------------------------
fnc Open(EE a0, EE a1, EE a2) \s0                       // file, name, flags
{
    lw t0, :File.Unit(a0)
    if (t0 != zero)
    {
        return -6                           // no other ROM
    }

    if (a2 != 1)
    {
        return -13
    }

    setreg t0, :Directory
    lw t0, $0(t0)
    lui t1, $bfc0                           // data of the first file

    Open.entry:
        lbu t2, $0(t0)
        beq t2, zero, :Open.none
        addu t3, zero, zero

    Open.compare:
        addu t4, a1, t3
        lbu t4, $0(t4)
        addu t5, t0, t3
        lbu t5, $0(t5)
        bne t4, t5, :Open.other
        addiu t3, t3, 1

        beq t4, zero, :Open.found
        sltiu t5, t3, 10

        bne t5, zero, :Open.compare
        nop

        addu t4, a1, t3                     // all 10 agree: the name must end here
        lbu t4, $0(t4)
        beq t4, zero, :Open.found
        nop

    Open.other:
        lw t2, $c(t0)
        addiu t2, t2, 15
        srl t2, t2, 4
        sll t2, t2, 4
        addu t1, t1, t2
        beq zero, zero, :Open.entry
        addiu t0, t0, $10

    Open.none:
        return -2

    Open.found:
        lw t6, $c(t0)                       // size
        addu t7, t1, zero
        addu s0, a0, zero
        addiu sp, sp, -$20
        sw t6, $14(sp)
        sw t7, $18(sp)
        addiu a0, sp, $10
        jal :CpuSuspend
        nop

        lw t7, $18(sp)
        setreg t0, :Files
        addiu t1, t0, 96

    Open.look:
        lw t2, :Rom.Data(t0)
        beq t2, zero, :Open.free
        nop

        addiu t0, t0, $c
        bne t0, t1, :Open.look
        nop

        addu s0, zero, zero
        beq zero, zero, :Open.taken
        nop

    Open.free:
        sw t7, :Rom.Data(t0)
        lw t6, $14(sp)
        sw t6, :Rom.Size(t0)
        sw zero, :Rom.Place(t0)
        sw t0, :File.Private(s0)

    Open.taken:
        jal :CpuResume
        lw a0, $10(sp)

        addiu sp, sp, $20
        if (s0 == zero)
        {
            return -12
        }

        return 0
}


//------------------------------------------------------------------------------
fnc Close(EE a0)
{
    lw t0, :File.Private(a0)
    sw zero, :Rom.Data(t0)
    return 0
}


//------------------------------------------------------------------------------
fnc Read(EE a0, EE a1, EE a2) \s0                       // file, buffer, size
{
    if (a2 < 0)
    {
        return -22
    }

    lw t0, :File.Private(a0)
    lw t1, :Rom.Size(t0)
    lw t2, :Rom.Place(t0)
    subu t1, t1, t2                         // what is left
    slt t3, t1, a2
    beq t3, zero, :Read.size
    addu s0, a2, zero

    addu s0, t1, zero

    Read.size:
        addu t3, t2, s0
        sw t3, :Rom.Place(t0)
        lw t1, :Rom.Data(t0)
        addu a0, a1, zero
        addu a1, t1, t2
        jal :MemCopy
        addu a2, s0, zero

        return s0
}


//------------------------------------------------------------------------------
fnc Lseek(EE a0, EE a1, EE a2)                          // file, offset, from where
{
    lw t0, :File.Private(a0)
    lw t1, :Rom.Size(t0)
    if (a2 == 1)
    {
        lw t2, :Rom.Place(t0)
        addu a1, a1, t2
    }

    if (a2 == 2)
    {
        addu a1, a1, t1
    }

    sltu t2, t1, a1                         // before the start counts as past the end
    beq t2, zero, :Lseek.inside
    nop

    addu a1, t1, zero

    Lseek.inside:
        sw a1, :Rom.Place(t0)
        return a1
}


//==============================================================================
// Memory
//==============================================================================

Directory:
    hexcode 0

Files:                                      // 8
    addradd 92


//==============================================================================
// Imports: magic, link, version, name, then a stub for each function
//==============================================================================

    hexcode $41e00000
    hexcode 0
    hexcode $00000101
    hexcode $616d6f69                       // "ioman"
    hexcode $0000006e

AddDrv:
    hexcode $03e00008
    hexcode $24000014

DelDrv:
    hexcode $03e00008
    hexcode $24000015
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
