/*******************************************************************************
 HDD - partitions of the hard disk (device "hdd0:")

 It needs ATAD. The table is a chain: every partition starts with a header of two
 sectors that knows the one before and after it. Sizes are powers of two from 128 MB
 and a partition starts at a multiple of its size, so a free one can be halved, and
 two halves joined.

 A change of the table is written twice: first to the journal (sectors 8 to 262), then
 to its place. Every single change leaves a table that is right, so that wherever the
 power fails the next start finds the one before or the one after it.

 Nothing is written to a disk that does not have this table, unless a program calls
 format.
 ******************************************************************************/

ModuleId:
    hexcode :ModuleId.name
    hexcode $00000200

string ModuleId.name "hdd_driver"


//------------------------------------------------------------------------------
define Error.NoEntry    -2                  // results
define Error.Io         -5
define Error.Address    -6
define Error.File       -9
define Error.Access     -13
define Error.Busy       -16
define Error.Exists     -17
define Error.Device     -19
define Error.Argument   -22
define Error.Files      -24
define Error.Subs       -27
define Error.Space      -28

define Head.Magic       $04                 // header of a partition. $00: sum of the other words
define Head.Next        $08                 // sector, 0 = the last one
define Head.Prev        $0c
define Head.Id          $10
define Head.ReadPass    $30
define Head.FullPass    $38
define Head.Start       $40
define Head.Length      $44
define Head.Type        $48
define Head.Flags       $4a                 // 1 = part of another one
define Head.Subs        $4c                 // number of these
define Head.Created     $50
define Head.Main        $58                 // of a part: where the first one starts, its number
define Head.Number      $5c
define Head.Version     $60
define Head.Text        $100                // only in sector 0
define Head.Format      $120
define Head.Born        $128
define Head.Program     $130                // start and size of a program
define Head.Table       $200                // start and length of the parts
define Head.Bytes       $400

define Type.Mbr         1
define Data             $2000               // first sector of a partition that belongs to its owner
define Extra            8                   // before it: 4 MB for open, read and write
define Extra.Sectors    $1ff8
define Extra.Bytes      $003ff000

define Place.Error      6                   // sectors: the last that failed, partition with an error
define Place.Part       7
define Place.Journal    8
define Place.Copies     10
define Place.Free       263

define Slot.Sector      $00                 // headers in memory. -1 = none
define Slot.Age         $04
define Slot.Changed     $08
define Slot.Data        $0c
define Slot.Bytes       $10

define File.Kind        $00                 // 0 = free, 1 = partition, 2 = list of them
define File.Start       $04
define File.Flags       $08
define File.Place       $0c                 // sectors, or the header that comes next
define File.Bytes       $10

define Io.Unit          $04                 // the file as ioman knows it
define Io.Private       $0c

define Status.Foreign   1                   // no table
define Status.None      3                   // no disk


//==============================================================================
// Start
//==============================================================================

//------------------------------------------------------------------------------
// Start(number of texts, texts): "-o", files that can be open, "-n", headers in memory
//------------------------------------------------------------------------------
fnc Start(EE a0, EE a1) \s0,s1,s2
{
    s0 = a0
    s1 = a1

    Start.next:
        slti t0, s0, 3
        bne t0, zero, :Start.memory
        nop

        lw t0, $4(s1)
        lbu t1, $0(t0)
        lbu s2, $1(t0)
        addiu t2, zero, 45                  // -
        bne t1, t2, :Start.skip
        nop

        lw a0, $8(s1)
        addu a1, zero, zero
        jal :ToNumber
        addiu a2, zero, 10

        addiu t0, zero, 111                 // o
        bne s2, t0, :Start.slots
        slti t1, v0, 32

        beq t1, zero, :Start.skip
        slti t1, v0, 1

        bne t1, zero, :Start.skip
        nop

        setreg t0, :MaxFiles
        sw v0, $0(t0)

    Start.slots:
        addiu t0, zero, 110                 // n
        bne s2, t0, :Start.skip
        slti t1, v0, 41

        beq t1, zero, :Start.skip
        slti t1, v0, 8

        bne t1, zero, :Start.skip
        nop

        setreg t0, :SlotCount
        sw v0, $0(t0)

    Start.skip:
        addiu s0, s0, -1
        beq zero, zero, :Start.next
        addiu s1, s1, 4

    Start.memory:
        setreg t0, :SlotCount
        lw s0, $0(t0)
        addiu t1, zero, :Slot.Bytes
        addiu t1, t1, :Head.Bytes
        multu s0, t1
        mflo a1
        addiu a0, zero, 1                   // from the top
        jal :AllocMemory
        addu a2, zero, zero

        if (v0 == zero)
        {
            return 1
        }

        sll t1, s0, 10
        addu t1, v0, t1                     // the headers first, then what is known of them
        setreg t0, :Slots
        sw t1, $0(t0)
        setreg t0, :Headers
        sw v0, $0(t0)

    Start.slot:
        sw v0, :Slot.Data(t1)
        addiu t2, zero, -1
        sw t2, :Slot.Sector(t1)
        sw zero, :Slot.Changed(t1)
        sw zero, :Slot.Age(t1)
        addiu v0, v0, :Head.Bytes
        addiu s0, s0, -1
        bne s0, zero, :Start.slot
        addiu t1, t1, :Slot.Bytes

        setreg a0, :LockParam
        jal :CreateSema
        nop

        setreg t0, :Lock
        sw v0, $0(t0)
        call FindDisk()

        setreg a0, :Text.Name
        jal :DelDrv
        nop

        setreg a0, :Device
        jal :AddDrv
        nop

        if (v0 != zero)
        {
            return 1
        }

        return 0
}

LockParam:                                  // attributes, option, first and highest value
    hexcode 0
    hexcode 0
    hexcode 1
    hexcode 1

MaxFiles:                                   // 32 at most
    hexcode 1

SlotCount:                                  // 8 at least: more than one change needs
    hexcode 12


//------------------------------------------------------------------------------
Device:                                     // name, type, version, description, functions
    hexcode :Text.Name
    hexcode $10000010
    hexcode 2
    hexcode :Text.Description
    hexcode :Functions

string Text.Name "hdd"
string Text.Description "Partitions of the hard disk"
string Text.System "__"
string Text.Mbr "__mbr"
string Text.Free "__empty"
string Text.Swap "_tmp"

Text.Maker:                                 // 32 characters, no end: the mark by which a disk is known
    print "Sony Computer Entertainment Inc."

Functions:
    hexcode :Nothing                        // init
    hexcode :Nothing                        // deinit
    hexcode :Gate.Format
    hexcode :Gate.Open
    hexcode :Gate.Close
    hexcode :Gate.Read
    hexcode :Gate.Write
    hexcode :Gate.Seek
    hexcode :NotThere                       // ioctl
    hexcode :Gate.Remove
    hexcode :NotThere                       // mkdir
    hexcode :NotThere                       // rmdir
    hexcode :Gate.OpenDir
    hexcode :Gate.Close                     // dclose
    hexcode :Gate.ReadDir
    hexcode :Gate.GetStat
    hexcode :NotThere                       // chstat
    hexcode :Gate.Rename
    hexcode :NotThere                       // chdir
    hexcode :NotThere                       // sync
    hexcode :NotThere                       // mount
    hexcode :NotThere                       // umount
    hexcode :Gate.Seek64
    hexcode :Gate.Control                   // devctl
    hexcode :NotThere                       // symlink
    hexcode :NotThere                       // readlink
    hexcode :Gate.Command                   // ioctl2


Gate.Format:
    setreg t8, :Format
    beq zero, zero, :Gate
    nop


Gate.Open:
    setreg t8, :Open
    beq zero, zero, :Gate
    nop


Gate.Close:
    setreg t8, :Close
    beq zero, zero, :Gate
    nop


Gate.Read:
    setreg t8, :Read
    beq zero, zero, :Gate
    nop


Gate.Write:
    setreg t8, :Write
    beq zero, zero, :Gate
    nop


Gate.Seek:
    setreg t8, :Seek
    beq zero, zero, :Gate
    nop


Gate.Remove:
    setreg t8, :Remove
    beq zero, zero, :Gate
    nop


Gate.OpenDir:
    setreg t8, :OpenDir
    beq zero, zero, :Gate
    nop


Gate.ReadDir:
    setreg t8, :ReadDir
    beq zero, zero, :Gate
    nop


Gate.GetStat:
    setreg t8, :GetStat
    beq zero, zero, :Gate
    nop


Gate.Rename:
    setreg t8, :Rename
    beq zero, zero, :Gate
    nop


Gate.Seek64:
    setreg t8, :Seek64
    beq zero, zero, :Gate
    nop


Gate.Control:
    setreg t8, :Control
    beq zero, zero, :Gate
    nop


Gate.Command:
    setreg t8, :Command
    beq zero, zero, :Gate
    nop


//------------------------------------------------------------------------------
NotThere:
    jr ra
    addiu v0, zero, -1


//------------------------------------------------------------------------------
Nothing:
    jr ra
    addu v0, zero, zero


//------------------------------------------------------------------------------
// Calls t8 with up to 7 arguments: only one thread at a time
//------------------------------------------------------------------------------
Gate:
    lw t0, $10(sp)
    lw t1, $14(sp)
    lw t2, $18(sp)
    addiu sp, sp, -$38
    sw ra, $34(sp)
    sw t8, $30(sp)
    sw a0, $20(sp)
    sw a1, $24(sp)
    sw a2, $28(sp)
    sw a3, $2c(sp)
    sw t0, $10(sp)
    sw t1, $14(sp)
    sw t2, $18(sp)
    setreg t0, :Lock
    jal :WaitSema
    lw a0, $0(t0)

    lw t8, $30(sp)
    lw a0, $20(sp)
    lw a1, $24(sp)
    lw a2, $28(sp)
    jalr t8
    lw a3, $2c(sp)

    sw v0, $20(sp)
    sw v1, $24(sp)
    setreg t0, :Lock
    jal :SignalSema
    lw a0, $0(t0)

    lw v0, $20(sp)
    lw v1, $24(sp)
    lw ra, $34(sp)
    jr ra
    addiu sp, sp, $38


//==============================================================================
// Disk
//==============================================================================

//------------------------------------------------------------------------------
// Is there a disk, and does it have a table? An interrupted change is finished first.
//------------------------------------------------------------------------------
fnc FindDisk(void) \s0
{
    setreg s0, :Status
    addiu t0, zero, :Status.None
    sw t0, $0(s0)
    jal :GetDevice
    addu a0, zero, zero

    if (v0 == zero)
    {
        return 0
    }

    lw t0, $0(v0)                           // exists
    lw t1, $4(v0)                           // with packets: not a disk
    if (t0 == zero)
    {
        return 0
    }

    if (t1 != zero)
    {
        return 0
    }

    lw t0, $8(v0)                           // sectors
    lw t1, $10(v0)                          // 48 bit addresses
    lw t2, $14(v0)
    addiu t3, zero, 1
    if (t1 == t3)
    {
        sltu t3, t0, t2
        if (t3 != zero)
        {
            addu t0, t2, zero
        }
    }

    setreg t1, :Total
    sw t0, $0(t1)
    lui t2, 4                               // the largest partition: a 64th, rounded up
    srl t0, t0, 6

    FindDisk.larger:
        sltu t3, t2, t0
        beq t3, zero, :FindDisk.max
        nop

        beq zero, zero, :FindDisk.larger
        sll t2, t2, 1

    FindDisk.max:
        setreg t1, :Max
        sw t2, $0(t1)
        call Recover()
        call ReadStatus()
}


//------------------------------------------------------------------------------
fnc ReadStatus(void) \s0
{
    addiu t1, zero, :Status.Foreign
    setreg t0, :Status
    sw t1, $0(t0)
    jal :DropAll
    nop

    call Get(0)
    if (v0 < 0)
    {
        return 0
    }

    s0 = v0
    addiu a0, s0, :Head.Text
    setreg a1, :Text.Maker
    jal :Compare
    addiu a2, zero, 32

    if (v0 != zero)
    {
        return 0
    }

    lhu t0, :Head.Type(s0)
    if (t0 != :Type.Mbr)
    {
        return 0
    }

    setreg t0, :Status
    sw zero, $0(t0)
}


//------------------------------------------------------------------------------
// If a change is complete in the journal but perhaps not in its place, it is written
// again. Only if sector 0 is one of ours, and all of the journal is right.
//------------------------------------------------------------------------------
fnc Recover(void) \s0,s1,s2
{
    setreg s2, :Sector
    call Io(0, s2, 1, 0)
    if (v0 != zero)
    {
        return 0
    }

    lw t0, :Head.Magic(s2)
    if (t0 != $00415041)                    // "APA"
    {
        return 0
    }

    call Io(:Place.Journal, s2, 1, 0)
    if (v0 != zero)
    {
        return 0
    }

    lw t0, $0(s2)
    if (t0 != $4150414c)                    // "APAL"
    {
        return 0
    }

    lw s1, $4(s2)
    addiu t0, s1, -1
    sltiu t0, t0, 126
    if (t0 == zero)
    {
        return 0
    }

    for (s0 = 0; s0 < s1; s0 += 1)
    {
        call Copy(s0)
        if (v0 == zero)
        {
            return 0
        }
    }

    for (s0 = 0; s0 < s1; s0 += 1)
    {
        call Copy(s0)
        if (v0 == zero)
        {
            return 0
        }

        sll t0, s0, 2
        addu t0, t0, s2
        lw a0, $8(t0)
        addu a1, v0, zero
        call Io(a0, a1, 2, 1)
        if (v0 != zero)
        {
            return 0
        }
    }

    jal :AtaFlush
    addu a0, zero, zero

    sw zero, $4(s2)
    call Io(:Place.Journal, s2, 1, 1)
    jal :AtaFlush
    addu a0, zero, zero

    jal :DropAll
    nop
}


//------------------------------------------------------------------------------
fnc Copy(EE a0) \s0                                     // a header from the journal, or 0
{
    setreg t0, :Headers
    lw s0, $0(t0)
    sll a0, a0, 1
    addiu a0, a0, :Place.Copies
    call Io(a0, s0, 2, 0)
    if (v0 != zero)
    {
        return 0
    }

    call IsHeader(s0)
    if (v0 != zero)
    {
        addu v0, s0, zero
    }
}


//------------------------------------------------------------------------------
// Io(sector, memory, sectors, 0 read / 1 write): 0 or Error.Io
//------------------------------------------------------------------------------
fnc Io(EE a0, EE a1, EE a2, EE a3) \s0,s1,s2,s3
{
    s0 = a0
    s1 = a1
    s2 = a2
    s3 = a3
    andi t0, a1, 3
    if (t0 == zero)
    {
        addiu sp, sp, -$18
        sw s3, $10(sp)
        addu a0, zero, zero
        addu a1, s1, zero
        addu a2, s0, zero
        jal :AtaTransfer
        addu a3, s2, zero

        addiu sp, sp, $18
        if (v0 != zero)
        {
            call NoteError(s0)
            return :Error.Io
        }

        return 0
    }

    Io.next:                                // DMA only knows whole words
        beq s2, zero, :Io.end
        addu v0, zero, zero

        if (s3 != zero)
        {
            setreg a0, :Bounce
            addu a1, s1, zero
            jal :CopyMemory
            addiu a2, zero, 512
        }

        setreg a1, :Bounce
        addiu a2, zero, 1
        call Io(s0, a1, a2, s3)
        bne v0, zero, :Io.end
        nop

        if (s3 == zero)
        {
            addu a0, s1, zero
            setreg a1, :Bounce
            jal :CopyMemory
            addiu a2, zero, 512
        }

        addiu s0, s0, 1
        addiu s1, s1, 512
        beq zero, zero, :Io.next
        addiu s2, s2, -1

    Io.end:
        nop
}


//------------------------------------------------------------------------------
fnc NoteError(EE a0) \s0                                // for later: which sector it was
{
    s0 = a0
    setreg t0, :Status
    lw t0, $0(t0)
    if (t0 == zero)
    {
        setreg a0, :Bounce
        addu a1, zero, zero
        jal :FillMemory
        addiu a2, zero, 512

        setreg a1, :Bounce
        sw s0, $0(a1)
        addiu sp, sp, -$18
        addiu t0, zero, 1
        sw t0, $10(sp)
        addu a0, zero, zero
        addiu a2, zero, :Place.Error
        jal :AtaTransfer
        addiu a3, zero, 1

        addiu sp, sp, $18
    }
}


//==============================================================================
// Headers in memory
//==============================================================================

//------------------------------------------------------------------------------
// The slot of a sector and v1 = 1, or a slot that can be used for it and v1 = 0
//------------------------------------------------------------------------------
fnc TakeSlot(EE a0)
{
    setreg t0, :Slots
    lw t0, $0(t0)
    setreg t1, :SlotCount
    lw t1, $0(t1)
    addu v0, zero, zero                     // the one that was not used for the longest time
    addiu t2, zero, -1

    TakeSlot.look:
        lw t3, :Slot.Sector(t0)
        beq t3, a0, :TakeSlot.found
        lw t3, :Slot.Changed(t0)

        bne t3, zero, :TakeSlot.next
        lw t3, :Slot.Age(t0)

        sltu t4, t3, t2
        beq t4, zero, :TakeSlot.next
        nop

        addu t2, t3, zero
        addu v0, t0, zero

    TakeSlot.next:
        addiu t1, t1, -1
        bne t1, zero, :TakeSlot.look
        addiu t0, t0, :Slot.Bytes

        addiu t3, zero, -1
        sw t3, :Slot.Sector(v0)
        beq zero, zero, :TakeSlot.age
        addu v1, zero, zero

    TakeSlot.found:
        addu v0, t0, zero
        addiu v1, zero, 1

    TakeSlot.age:
        setreg t0, :Age
        lw t1, $0(t0)
        addiu t1, t1, 1
        sw t1, $0(t0)
        sw t1, :Slot.Age(v0)
}


//------------------------------------------------------------------------------
fnc Get(EE a0) \s0,s1                                   // the header in a sector, or Error.Io
{
    s0 = a0
    call TakeSlot(a0)
    addu s1, v0, zero
    lw v0, :Slot.Data(s1)
    if (v1 != zero)
    {
        return v0
    }

    addu a1, v0, zero
    call Io(s0, a1, 2, 0)
    if (v0 != zero)
    {
        return :Error.Io
    }

    lw a0, :Slot.Data(s1)
    call IsHeader(a0)
    if (v0 == zero)
    {
        return :Error.Io
    }

    lw v0, :Slot.Data(s1)
    lw t0, :Head.Start(v0)
    if (t0 != s0)
    {
        return :Error.Io
    }

    sw s0, :Slot.Sector(s1)
}


//------------------------------------------------------------------------------
fnc New(EE a0) \s0,s1                                   // an empty header for a sector
{
    s0 = a0
    call TakeSlot(a0)
    addu s1, v0, zero
    sw s0, :Slot.Sector(s1)
    addiu t0, zero, 1
    sw t0, :Slot.Changed(s1)
    lw a0, :Slot.Data(s1)
    addu a1, zero, zero
    jal :FillMemory
    addiu a2, zero, :Head.Bytes

    lw v0, :Slot.Data(s1)
    setreg t0, $00415041
    sw t0, :Head.Magic(v0)
    sw s0, :Head.Start(v0)
}


//------------------------------------------------------------------------------
Touch:                                      // the header a0 has changed. Changes t0 and t1.
    setreg t0, :Headers
    lw t0, $0(t0)
    subu t0, a0, t0
    srl t0, t0, 6                           // 1024 bytes there are 16 here
    setreg t1, :Slots
    lw t1, $0(t1)
    addu t0, t0, t1
    addiu t1, zero, 1
    jr ra
    sw t1, :Slot.Changed(t0)


//------------------------------------------------------------------------------
Sum:                                        // of the words of a header after the first
    addu v0, zero, zero
    addiu t0, a0, 4
    addiu t1, a0, :Head.Bytes

    Sum.next:
        lw t2, $0(t0)
        addiu t0, t0, 4
        bne t0, t1, :Sum.next
        addu v0, v0, t2

        jr ra
        nop


//------------------------------------------------------------------------------
fnc IsHeader(EE a0)                                     // 1 = its sum is right
{
    lw t0, :Head.Magic(a0)
    if (t0 != $00415041)
    {
        return 0
    }

    jal :Sum
    nop

    lw t0, $0(a0)
    subu v0, v0, t0
    sltiu v0, v0, 1
}


//------------------------------------------------------------------------------
DropAll:                                    // forgets every header
    setreg t0, :Slots
    lw t0, $0(t0)
    setreg t1, :SlotCount
    lw t1, $0(t1)
    addiu t2, zero, -1

    DropAll.next:
        sw t2, :Slot.Sector(t0)
        sw zero, :Slot.Changed(t0)
        addiu t1, t1, -1
        bne t1, zero, :DropAll.next
        addiu t0, t0, :Slot.Bytes

        jr ra
        nop


//------------------------------------------------------------------------------
// Writes every header that has changed, all or none of them: 0 or Error.Io
//------------------------------------------------------------------------------
fnc Commit(void) \s0,s1,s2,s3
{
    setreg a0, :Sector
    addu a1, zero, zero
    jal :FillMemory
    addiu a2, zero, 512

    setreg s3, :Sector
    setreg t0, $4150414c                    // "APAL"
    sw t0, $0(s3)
    setreg t0, :Slots
    lw s0, $0(t0)
    setreg t0, :SlotCount
    lw s1, $0(t0)
    addu s2, zero, zero

    Commit.copy:
        lw t0, :Slot.Changed(s0)
        beq t0, zero, :Commit.copied
        nop

        lw a0, :Slot.Data(s0)
        jal :Sum
        nop

        sw v0, $0(a0)
        lw t0, :Slot.Sector(s0)
        sll t1, s2, 2
        addu t1, t1, s3
        sw t0, $8(t1)
        addu a1, a0, zero
        sll a0, s2, 1
        addiu a0, a0, :Place.Copies
        call Io(a0, a1, 2, 1)
        bne v0, zero, :Commit.failed
        addiu s2, s2, 1

    Commit.copied:
        addiu s1, s1, -1
        bne s1, zero, :Commit.copy
        addiu s0, s0, :Slot.Bytes

        beq s2, zero, :Commit.end
        addu v0, zero, zero

        jal :AtaFlush
        addu a0, zero, zero

        bne v0, zero, :Commit.failed
        sw s2, $4(s3)

        call Io(:Place.Journal, s3, 1, 1)   // from here on the change is valid
        bne v0, zero, :Commit.failed
        nop

        jal :AtaFlush
        addu a0, zero, zero

        bne v0, zero, :Commit.failed
        nop

        setreg t0, :Slots
        lw s0, $0(t0)
        setreg t0, :SlotCount
        lw s1, $0(t0)

    Commit.write:
        lw t0, :Slot.Changed(s0)
        beq t0, zero, :Commit.written
        nop

        lw a0, :Slot.Sector(s0)
        lw a1, :Slot.Data(s0)
        call Io(a0, a1, 2, 1)
        bne v0, zero, :Commit.failed
        nop

        sw zero, :Slot.Changed(s0)

    Commit.written:
        addiu s1, s1, -1
        bne s1, zero, :Commit.write
        addiu s0, s0, :Slot.Bytes

        jal :AtaFlush
        addu a0, zero, zero

        bne v0, zero, :Commit.failed
        sw zero, $4(s3)
        call Io(:Place.Journal, s3, 1, 1)
        jal :AtaFlush
        addu a0, zero, zero

        beq zero, zero, :Commit.end
        addu v0, zero, zero

    Commit.failed:
        jal :DropAll
        nop

        addiu v0, zero, :Error.Io

    Commit.end:
        nop
}


//==============================================================================
// Names: "name,password,password for reading,size,type"
//==============================================================================

//------------------------------------------------------------------------------
fnc Parse(EE a0) \s0                                    // to Param: 0 or Error.Argument
{
    setreg t0, :Cursor
    sw a0, $0(t0)
    setreg s0, :Param
    call Field(s0, 32)
    if (v0 != zero)
    {
        return :Error.Argument
    }

    setreg a0, :Plain.Full
    call Field(a0, 8)
    if (v0 != zero)
    {
        return :Error.Argument
    }

    setreg a0, :Plain.Read
    call Field(a0, 8)
    if (v0 != zero)
    {
        return :Error.Argument
    }

    call HashBoth()
    setreg a0, :Text8
    call Field(a0, 8)
    if (v0 != zero)
    {
        return :Error.Argument
    }

    setreg a0, :Sizes
    call Look(a0)
    if (v0 < 0)
    {
        return :Error.Argument
    }

    setreg t0, :Param.Size
    sw v0, $0(t0)
    setreg a0, :Text8
    call Field(a0, 8)
    if (v0 != zero)
    {
        return :Error.Argument
    }

    setreg a0, :Types
    call Look(a0)
    if (v0 < 0)
    {
        return :Error.Argument
    }

    setreg t0, :Param.Type
    sw v0, $0(t0)
    return 0
}


//------------------------------------------------------------------------------
fnc ParseSize(EE a0)                                    // "128M" to sectors, or below 0
{
    setreg t0, :Cursor
    sw a0, $0(t0)
    setreg a0, :Text8
    call Field(a0, 8)
    if (v0 == zero)
    {
        setreg a0, :Sizes
        call Look(a0)
        if (v0 == zero)
        {
            return :Error.Argument
        }
    }
}


//------------------------------------------------------------------------------
// Field(where, most characters): the text up to a comma, the rest filled with 0
//------------------------------------------------------------------------------
fnc Field(EE a0, EE a1)
{
    addu t0, a0, zero
    addu t1, a0, a1

    Field.clear:
        sb zero, $0(t0)
        addiu t0, t0, 1
        bne t0, t1, :Field.clear
        nop

        setreg t2, :Cursor
        lw t0, $0(t2)
        addiu t4, zero, 44                  // comma
        addiu t5, zero, 32
        addu v0, zero, zero

    Field.blank:
        lbu t3, $0(t0)
        beq t3, t5, :Field.blank
        addiu t0, t0, 1

        addiu t0, t0, -1

    Field.next:
        lbu t3, $0(t0)
        beq t3, zero, :Field.end
        nop

        beq t3, t4, :Field.end
        addiu t0, t0, 1

        beq a0, t1, :Field.long
        nop

        sb t3, $0(a0)
        beq zero, zero, :Field.next
        addiu a0, a0, 1

    Field.long:
        addiu v0, zero, :Error.Argument

    Field.end:
        sw t0, $0(t2)
}


//------------------------------------------------------------------------------
fnc Look(EE a0)                                         // Text8 in a table: its number, 0 for no text or -22
{
    setreg t0, :Text8
    lw t1, $0(t0)
    lw t2, $4(t0)
    beq t1, zero, :Look.end
    addu v0, zero, zero

    Look.next:
        lw t3, $0(a0)
        lw t4, $4(a0)
        beq t3, zero, :Look.end
        addiu v0, zero, :Error.Argument

        addiu a0, a0, 12
        bne t3, t1, :Look.next
        nop

        bne t4, t2, :Look.next
        nop

        lw v0, $fffc(a0)

    Look.end:
        nop
}


Sizes:
    hexcode $4d383231                       // "128M"
    hexcode $00000000
    hexcode $00040000
    hexcode $4d363532                       // "256M"
    hexcode $00000000
    hexcode $00080000
    hexcode $4d323135                       // "512M"
    hexcode $00000000
    hexcode $00100000
    hexcode $00004731                       // "1G"
    hexcode $00000000
    hexcode $00200000
    hexcode $00004732                       // "2G"
    hexcode $00000000
    hexcode $00400000
    hexcode $00004734                       // "4G"
    hexcode $00000000
    hexcode $00800000
    hexcode $00004738                       // "8G"
    hexcode $00000000
    hexcode $01000000
    hexcode $00473631                       // "16G"
    hexcode $00000000
    hexcode $02000000
    hexcode $00473233                       // "32G"
    hexcode $00000000
    hexcode $04000000
    hexcode 0

Types:
    hexcode $00534650                       // "PFS"
    hexcode $00000000
    hexcode $00000100
    hexcode $00534643                       // "CFS"
    hexcode $00000000
    hexcode $00000101
    hexcode $32545845                       // "EXT2"
    hexcode $00000000
    hexcode $00000083
    hexcode $32545845                       // "EXT2SWAP"
    hexcode $50415753
    hexcode $00000082
    hexcode $53494552                       // "REISER"
    hexcode $00005245
    hexcode $00000088
    hexcode $004c4448                       // "HDL"
    hexcode $00000000
    hexcode $00001337
    hexcode 0


//------------------------------------------------------------------------------
// Passwords are kept as DES of the first 8 characters of the name, with the password as
// the key, bytes in reverse order. No password is 0.
//------------------------------------------------------------------------------
fnc HashBoth(void)
{
    setreg a0, :Plain.Full
    setreg a1, :Param.Full
    call Hash(a0, a1)
    setreg a0, :Plain.Read
    setreg a1, :Param.Read
    call Hash(a0, a1)
}


//------------------------------------------------------------------------------
fnc Hash(EE a0, EE a1) \s0,s1,s2,s3,s4
{
    s0 = a1
    lw t0, $0(a0)
    lw t1, $4(a0)
    sw zero, $0(s0)
    sw zero, $4(s0)
    or t0, t0, t1
    if (t0 == zero)
    {
        return 0
    }

    setreg a1, :Des.Work
    jal :Spread
    nop

    setreg a0, :Des.Key
    setreg a1, :Des.Work
    setreg a2, :Des.Choice1
    jal :Permute
    addiu a3, zero, 56

    setreg a0, :Param
    setreg a1, :Des.Work
    jal :Spread
    nop

    setreg a0, :Des.Left
    setreg a1, :Des.Work
    setreg a2, :Des.First
    jal :Permute
    addiu a3, zero, 64

    setreg s1, :Des.Left
    addiu s2, s1, 32                        // right half
    addu s3, zero, zero                     // round
    setreg s4, 33027                        // rounds in which the key moves by 1, else by 2

    Hash.round:
        setreg a0, :Des.Key
        jal :Rotate
        nop

        setreg a0, :Des.Key
        jal :Rotate
        addiu a0, a0, 28

        srlv t0, s4, s3
        andi t0, t0, 1
        bne t0, zero, :Hash.turned
        nop

        ori t0, zero, 1                     // once more
        sllv t0, t0, s3
        beq zero, zero, :Hash.round
        or s4, s4, t0

    Hash.turned:
        setreg a0, :Des.Part
        setreg a1, :Des.Key
        setreg a2, :Des.Choice2
        jal :Permute
        addiu a3, zero, 48

        setreg a0, :Des.Part                // 6 bits for each of 8 boxes
        setreg a1, :Des.Out
        setreg a2, :Des.Boxes
        addiu t9, zero, 31                  // the bit before the first is the last

    Hash.box:
        addu t0, zero, zero
        addu t1, zero, zero                 // their value
        addu t2, t9, zero

    Hash.bit:
        addu t3, s2, t2
        lbu t3, $0(t3)
        lbu t4, $0(a0)
        addiu a0, a0, 1
        xor t3, t3, t4
        sll t1, t1, 1
        or t1, t1, t3
        addiu t2, t2, 1
        andi t2, t2, 31
        addiu t0, t0, 1
        addiu t3, zero, 6
        bne t0, t3, :Hash.bit
        nop

        andi t3, t1, 1                      // first and last bit: row, the others: column
        sll t3, t3, 4
        andi t4, t1, $20
        or t3, t3, t4
        srl t1, t1, 1
        andi t1, t1, 15
        or t1, t1, t3
        srl t3, t1, 1                       // two values in a byte, the high half first
        addu t3, t3, a2
        lbu t3, $0(t3)
        andi t1, t1, 1
        bne t1, zero, :Hash.low
        nop

        srl t3, t3, 4

    Hash.low:
        srl t4, t3, 3
        andi t4, t4, 1
        sb t4, $0(a1)
        srl t4, t3, 2
        andi t4, t4, 1
        sb t4, $1(a1)
        srl t4, t3, 1
        andi t4, t4, 1
        sb t4, $2(a1)
        andi t4, t3, 1
        sb t4, $3(a1)
        addiu a1, a1, 4
        addiu a2, a2, 32
        addiu t9, t9, 4
        andi t9, t9, 31
        addiu t1, zero, 31
        bne t9, t1, :Hash.box
        nop

        setreg a0, :Des.Work
        setreg a1, :Des.Out
        setreg a2, :Des.Mix
        jal :Permute
        addiu a3, zero, 32

        setreg t0, :Des.Work
        addu t1, zero, zero

    Hash.swap:                              // left, right = right, left ^ result
        addu t2, s1, t1
        addu t3, s2, t1
        addu t4, t0, t1
        lbu t5, $0(t2)
        lbu t6, $0(t3)
        lbu t7, $0(t4)
        sb t6, $0(t2)
        xor t5, t5, t7
        sb t5, $0(t3)
        addiu t1, t1, 1
        addiu t2, zero, 32
        bne t1, t2, :Hash.swap
        nop

        addiu s3, s3, 1
        addiu t0, zero, 16
        bne s3, t0, :Hash.round
        nop

        addu t1, zero, zero                 // right half first, then the way back
        setreg t0, :Des.First
        setreg t9, :Des.Work

    Hash.last:
        xori t2, t1, 32
        addu t2, t2, s1
        lbu t3, $0(t2)
        addu t4, t0, t1
        lbu t4, $0(t4)
        addu t4, t4, t9
        sb t3, $ffff(t4)
        addiu t1, t1, 1
        addiu t2, zero, 64
        bne t1, t2, :Hash.last
        nop

        addiu t0, s0, 7                     // bits to bytes, the last byte first
        addiu t5, s0, -1

    Hash.byte:
        addu t2, zero, zero
        addiu t3, t9, 8

    Hash.pack:
        lbu t4, $0(t9)
        addiu t9, t9, 1
        sll t2, t2, 1
        bne t9, t3, :Hash.pack
        or t2, t2, t4

        sb t2, $0(t0)
        addiu t0, t0, -1
        bne t0, t5, :Hash.byte
        nop
}


//------------------------------------------------------------------------------
Spread:                                     // 8 bytes a0, the last one first, to 64 bits a1
    addiu t0, a0, 7
    addiu t1, a0, -1

    Spread.byte:
        lbu t2, $0(t0)
        addiu t3, zero, 7

    Spread.bit:
        srlv t4, t2, t3
        andi t4, t4, 1
        sb t4, $0(a1)
        addiu a1, a1, 1
        addiu t3, t3, -1
        bgez t3, :Spread.bit
        nop

        addiu t0, t0, -1
        bne t0, t1, :Spread.byte
        nop

        jr ra
        nop


//------------------------------------------------------------------------------
Permute:                                    // a3 bits a0 from bits a1, places from 1 in a2
    lbu t0, $0(a2)
    addu t0, t0, a1
    lbu t0, $ffff(t0)
    sb t0, $0(a0)
    addiu a0, a0, 1
    addiu a3, a3, -1
    bne a3, zero, :Permute
    addiu a2, a2, 1

    jr ra
    nop


//------------------------------------------------------------------------------
Rotate:                                     // 28 bits by one to the left
    lbu t1, $0(a0)
    addiu t2, a0, 27

    Rotate.next:
        lbu t3, $1(a0)
        sb t3, $0(a0)
        addiu a0, a0, 1
        bne a0, t2, :Rotate.next
        nop

        jr ra
        sb t1, $0(a0)


//------------------------------------------------------------------------------
// The tables of DES
//------------------------------------------------------------------------------
Des.First:                                  // first order of the data; the last one is the way back
    hexcode $222a323a
    hexcode $020a121a
    hexcode $242c343c
    hexcode $040c141c
    hexcode $262e363e
    hexcode $060e161e
    hexcode $28303840
    hexcode $08101820
    hexcode $21293139
    hexcode $01091119
    hexcode $232b333b
    hexcode $030b131b
    hexcode $252d353d
    hexcode $050d151d
    hexcode $272f373f
    hexcode $070f171f

Des.Choice1:                                // bits of the key
    hexcode $21293139
    hexcode $01091119
    hexcode $222a323a
    hexcode $020a121a
    hexcode $232b333b
    hexcode $030b131b
    hexcode $242c343c
    hexcode $272f373f
    hexcode $070f171f
    hexcode $262e363e
    hexcode $060e161e
    hexcode $252d353d
    hexcode $050d151d
    hexcode $040c141c

Des.Choice2:                                // bits of the key in a round
    hexcode $180b110e
    hexcode $1c030501
    hexcode $0a15060f
    hexcode $040c1317
    hexcode $0710081a
    hexcode $020d141b
    hexcode $251f3429
    hexcode $281e372f
    hexcode $30212d33
    hexcode $3827312c
    hexcode $2a2e3522
    hexcode $201d2432

Des.Mix:                                    // order of a result
    hexcode $15140710
    hexcode $111c0c1d
    hexcode $1a170f01
    hexcode $0a1f1205
    hexcode $0e180802
    hexcode $09031b20
    hexcode $061e0d13
    hexcode $19040b16

Des.Boxes:                                  // 8 boxes of 64 values, two in a byte
    hexcode $b82fd1e4
    hexcode $07596c3a
    hexcode $d1e2740f
    hexcode $3895cba6
    hexcode $2bd6e841
    hexcode $503a97fc
    hexcode $174982fc
    hexcode $6da03e5b
    hexcode $346b8ef1
    hexcode $5ac02d97
    hexcode $8ef2473d
    hexcode $b5691ac0
    hexcode $d1a47b0e
    hexcode $2f93c658
    hexcode $423fa1d8
    hexcode $e9057cb6
    hexcode $f5639ea0
    hexcode $28b4c71d
    hexcode $6a3409d7
    hexcode $f1cb5e28
    hexcode $308f49d6
    hexcode $e75a2cb1
    hexcode $8769d01a
    hexcode $2cb5e34f
    hexcode $9a06e37d
    hexcode $4fbc8512
    hexcode $036fb5d8
    hexcode $e91a2c47
    hexcode $7dcb90a6
    hexcode $84523ef1
    hexcode $d8a1063f
    hexcode $2ec75b94
    hexcode $b67a412c
    hexcode $e9d03f85
    hexcode $d1472ceb
    hexcode $8639fa50
    hexcode $78ad1b42
    hexcode $0e63c5f9
    hexcode $2d1ec7b8
    hexcode $53a4096f
    hexcode $6892afc1
    hexcode $5be7340d
    hexcode $957c42af
    hexcode $380bde61
    hexcode $c328f59e
    hexcode $b61d4a70
    hexcode $fa952c43
    hexcode $8d6017be
    hexcode $8df02e4b
    hexcode $615a973c
    hexcode $1a49b7d0
    hexcode $862f5ce3
    hexcode $7ec3bd14
    hexcode $920568af
    hexcode $a714d86b
    hexcode $3ce20f95
    hexcode $b16f84d2
    hexcode $c7503ea9
    hexcode $74a3d81f
    hexcode $920e6bc5
    hexcode $e29c417b
    hexcode $58f3ad06
    hexcode $8d4ae721
    hexcode $6b3590fc


//==============================================================================
// The table
//==============================================================================

//------------------------------------------------------------------------------
fnc Find(void) \s0,s1                                   // the partition Param, or an error
{
    addu s0, zero, zero

    Find.next:
        call Get(s0)
        blez v0, :Find.end
        addu s1, v0, zero

        lhu t0, :Head.Type(s1)
        beq t0, zero, :Find.skip
        lhu t0, :Head.Flags(s1)

        andi t0, t0, 1
        bne t0, zero, :Find.skip
        nop

        addiu a0, s1, :Head.Id
        setreg a1, :Param
        jal :Compare
        addiu a2, zero, 32

        beq v0, zero, :Find.end
        addu v0, s1, zero

    Find.skip:
        lw t0, :Head.Next(s1)
        beq t0, zero, :Find.end
        addiu v0, zero, :Error.NoEntry

        sltu t1, s0, t0                     // sectors only grow
        beq t1, zero, :Find.end
        addiu v0, zero, :Error.Io

        beq zero, zero, :Find.next
        addu s0, t0, zero

    Find.end:
        nop
}


//------------------------------------------------------------------------------
fnc Allowed(EE a0, EE a1)                               // header, 1 = to write: 0 or Error.Access
{
    setreg t0, :Param
    lw t1, :Head.FullPass(a0)
    lw t2, $28(t0)
    lw t3, $3c(a0)
    lw t4, $2c(t0)
    xor t1, t1, t2
    xor t3, t3, t4
    or t1, t1, t3
    beq t1, zero, :Allowed.end
    addu v0, zero, zero

    bne a1, zero, :Allowed.end
    addiu v0, zero, :Error.Access

    lw t1, :Head.ReadPass(a0)
    lw t2, $20(t0)
    lw t3, $34(a0)
    lw t4, $24(t0)
    xor t1, t1, t2
    xor t3, t3, t4
    or t1, t1, t3
    bne t1, zero, :Allowed.end
    nop

    addu v0, zero, zero

    Allowed.end:
        nop
}


//------------------------------------------------------------------------------
fnc MakeEmpty(EE a0) \s0                                // nothing stays but place and size
{
    s0 = a0
    addiu a0, s0, :Head.Id
    addu a1, zero, zero
    jal :FillMemory
    addiu a2, zero, $30

    addiu a0, s0, :Head.Type
    addu a1, zero, zero
    jal :FillMemory
    addiu a2, zero, $3b8

    addiu a0, s0, :Head.Id
    setreg a1, :Text.Free
    jal :CopyMemory
    addiu a2, zero, 7

    call Clock()
    setreg t0, :Time
    lw t1, $0(t0)
    lw t2, $4(t0)
    sw t1, :Head.Created(s0)
    sw t2, $54(s0)
    addu a0, s0, zero
    jal :Touch
    nop
}


//------------------------------------------------------------------------------
fnc SetPrev(EE a0, EE a1) \s0                           // of the header in a0 (0: after the last)
{
    s0 = a1
    call Get(a0)
    if (v0 < 0)
    {
        return v0
    }

    sw s0, :Head.Prev(v0)
    addu a0, v0, zero
    jal :Touch
    nop

    return 0
}


//------------------------------------------------------------------------------
fnc Split(EE a0) \s0,s1,s2                              // halves the free partition of a sector
{
    call Get(a0)
    if (v0 < 0)
    {
        return v0
    }

    s0 = v0
    lw s2, :Head.Length(s0)
    lw t0, :Head.Start(s0)
    srl s2, s2, 1
    addu a0, t0, s2
    call New(a0)
    s1 = v0
    sw s2, :Head.Length(s1)
    lw t0, :Head.Next(s0)
    sw t0, :Head.Next(s1)
    lw t0, :Head.Start(s0)
    sw t0, :Head.Prev(s1)
    call MakeEmpty(s1)
    sw s2, :Head.Length(s0)
    lw t0, :Head.Start(s1)
    sw t0, :Head.Next(s0)
    addu a0, s0, zero
    jal :Touch
    nop

    lw a0, :Head.Next(s1)
    lw a1, :Head.Start(s1)
    call SetPrev(a0, a1)
    if (v0 < 0)
    {
        return v0
    }

    call Commit()
}


//------------------------------------------------------------------------------
fnc AddTail(EE a0, EE a1) \s0,s1,s2                     // a free partition after the last one
{
    s0 = a0
    s1 = a1
    call New(a0)
    s2 = v0
    sw s1, :Head.Length(s2)
    call MakeEmpty(s2)
    call Get(0)
    if (v0 < 0)
    {
        return v0
    }

    lw s1, :Head.Prev(v0)                   // the last one until now
    sw s0, :Head.Prev(v0)
    sw s1, :Head.Prev(s2)
    addu a0, v0, zero
    jal :Touch
    nop

    call Get(s1)
    if (v0 < 0)
    {
        return v0
    }

    sw s0, :Head.Next(v0)
    addu a0, v0, zero
    jal :Touch
    nop

    call Commit()
}


//------------------------------------------------------------------------------
// Allocate(sectors): where a free partition of this size starts, or an error. It takes
// the smallest that is large enough, else the space after the last one.
//------------------------------------------------------------------------------
fnc Allocate(EE a0) \s0,s1,s2,s3,s4
{
    s0 = a0
    addu s1, zero, zero                     // sector
    addu s2, zero, zero                     // the best one, and its size
    addiu s3, zero, -1

    Allocate.next:
        call Get(s1)
        blez v0, :Allocate.end
        nop

        lw s4, :Head.Length(v0)
        lhu t0, :Head.Type(v0)
        bne t0, zero, :Allocate.taken
        sltu t0, s4, s0

        bne t0, zero, :Allocate.taken
        sltu t0, s4, s3

        beq t0, zero, :Allocate.taken
        nop

        addu s2, s1, zero
        addu s3, s4, zero

    Allocate.taken:
        lw t0, :Head.Next(v0)
        beq t0, zero, :Allocate.last
        sltu t1, s1, t0

        beq t1, zero, :Allocate.end
        addiu v0, zero, :Error.Io

        beq zero, zero, :Allocate.next
        addu s1, t0, zero

    Allocate.last:
        beq s2, zero, :Allocate.after
        nop

    Allocate.halve:
        beq s3, s0, :Allocate.end
        addu v0, s2, zero

        call Split(s2)
        bne v0, zero, :Allocate.end
        nop

        beq zero, zero, :Allocate.halve
        srl s3, s3, 1

    Allocate.after:                         // up to the next multiple of the size
        addu s1, s1, s4
        addiu t0, s0, -1
        addu t1, s1, t0
        nor t0, t0, zero
        and s2, t1, t0
        sltu t0, s2, s1
        bne t0, zero, :Allocate.full
        nop

        setreg t0, :Total
        lw t0, $0(t0)
        addu t1, s2, s0
        sltu t2, t1, s2
        bne t2, zero, :Allocate.full
        sltu t2, t0, t1

        bne t2, zero, :Allocate.full
        nop

    Allocate.fill:
        beq s1, s2, :Allocate.new
        subu t0, zero, s1

        and s3, s1, t0                      // the largest that can start here
        call AddTail(s1, s3)
        bne v0, zero, :Allocate.end
        nop

        beq zero, zero, :Allocate.fill
        addu s1, s1, s3

    Allocate.new:
        call AddTail(s2, s0)
        bne v0, zero, :Allocate.end
        nop

        beq zero, zero, :Allocate.end
        addu v0, s2, zero

    Allocate.full:
        addiu v0, zero, :Error.Space

    Allocate.end:
        nop
}


//------------------------------------------------------------------------------
// The partition at a sector has become free: joins it with its other half, as often as
// that is free too. Free ones at the end of the table are taken out.
//------------------------------------------------------------------------------
fnc Join(EE a0) \s0,s1,s2,s3
{
    s0 = a0

    Join.next:
        call Get(s0)
        blez v0, :Join.end
        addu s1, v0, zero

        lw s2, :Head.Length(s1)
        setreg t0, :Max
        lw t0, $0(t0)
        sltu t0, s2, t0
        beq t0, zero, :Join.tail
        xor s3, s0, s2                      // where the other half starts

        lw t0, :Head.Next(s1)
        beq t0, s3, :Join.there
        lw t0, :Head.Prev(s1)

        bne t0, s3, :Join.tail
        nop

    Join.there:
        call Get(s3)
        blez v0, :Join.end
        nop

        lhu t0, :Head.Type(v0)
        bne t0, zero, :Join.tail
        lw t0, :Head.Length(v0)

        bne t0, s2, :Join.tail
        sltu t0, s0, s3

        bne t0, zero, :Join.ordered
        nop

        addu t1, s1, zero                   // s1 = first half, v0 = second
        addu s1, v0, zero
        addu v0, t1, zero
        addu s0, s3, zero

    Join.ordered:
        lw s3, :Head.Next(v0)
        sw s3, :Head.Next(s1)
        sll t0, s2, 1
        sw t0, :Head.Length(s1)
        addu a0, s1, zero
        jal :Touch
        nop

        call SetPrev(s3, s0)
        bne v0, zero, :Join.end
        nop

        call Commit()
        beq v0, zero, :Join.next
        nop

        beq zero, zero, :Join.end
        nop

    Join.tail:
        call Get(0)
        blez v0, :Join.end
        nop

        lw t0, :Head.Prev(v0)
        beq t0, zero, :Join.end
        addu v0, zero, zero

        call Get(t0)
        blez v0, :Join.end
        nop

        lhu t0, :Head.Type(v0)
        bne t0, zero, :Join.done
        lw s1, :Head.Prev(v0)

        call SetPrev(zero, s1)
        bne v0, zero, :Join.end
        nop

        call Get(s1)
        blez v0, :Join.end
        nop

        sw zero, :Head.Next(v0)
        addu a0, v0, zero
        jal :Touch
        nop

        call Commit()
        beq v0, zero, :Join.tail
        nop

        beq zero, zero, :Join.end
        nop

    Join.done:
        addu v0, zero, zero

    Join.end:
        nop
}


//------------------------------------------------------------------------------
fnc DeleteSub(EE a0) \s0,s1                             // the last part of a partition
{
    call Get(a0)
    if (v0 < 0)
    {
        return v0
    }

    s0 = v0
    lw t0, :Head.Subs(s0)
    if (t0 == zero)
    {
        return :Error.NoEntry
    }

    addiu t0, t0, -1
    sw t0, :Head.Subs(s0)
    sll t0, t0, 3
    addu t0, t0, s0
    lw s1, :Head.Table(t0)
    sw zero, :Head.Table(t0)
    sw zero, $204(t0)
    addu a0, s0, zero
    jal :Touch
    nop

    call Get(s1)
    if (v0 < 0)
    {
        jal :DropAll
        nop

        return :Error.Io
    }

    call MakeEmpty(v0)
    call Commit()
    if (v0 == zero)
    {
        call Join(s1)
    }
}


//------------------------------------------------------------------------------
fnc Clear(EE a0) \s0                                    // what an earlier owner had at its start
{
    s0 = a0
    addiu a0, s0, :Extra
    setreg a1, :Zeros
    addiu a2, zero, 2
    call Io(a0, a1, a2, 1)
    if (v0 != zero)
    {
        return v0
    }

    addiu a0, s0, :Data
    setreg a1, :Zeros
    addiu a2, zero, 2
    call Io(a0, a1, a2, 1)
}


//------------------------------------------------------------------------------
fnc Create(void) \s0                                    // the partition Param: header or an error
{
    setreg t0, :Param
    lbu t1, $0(t0)
    lbu t2, $1(t0)
    addiu t3, zero, 95                      // names with __ belong to the system
    bne t1, t3, :Create.name
    nop

    bne t2, t3, :Create.name
    nop

    return :Error.Argument

    Create.name:
        setreg t0, :Param.Type
        lw t0, $0(t0)
        if (t0 == zero)
        {
            return :Error.Argument
        }

        setreg t0, :Param.Size
        lw a0, $0(t0)
        call Make(a0)
}


//------------------------------------------------------------------------------
fnc Make(EE a0) \s0,s1                                  // like Create, for any name
{
    if (a0 == zero)
    {
        return :Error.Argument
    }

    setreg t0, :Max
    lw t0, $0(t0)
    sltu t0, t0, a0
    if (t0 != zero)
    {
        return :Error.Argument
    }

    call Allocate(a0)
    if (v0 < 0)
    {
        return v0
    }

    s0 = v0
    call Clear(s0)
    if (v0 != zero)
    {
        return v0
    }

    call Get(s0)
    if (v0 < 0)
    {
        return v0
    }

    s1 = v0
    call MakeEmpty(s1)
    addiu a0, s1, :Head.Id
    setreg a1, :Param
    jal :CopyMemory
    addiu a2, zero, $30

    setreg t0, :Param.Type
    lw t0, $0(t0)
    sh t0, :Head.Type(s1)
    addiu t0, zero, $200
    sw t0, :Head.Version(s1)
    call Commit()
    if (v0 != zero)
    {
        return v0
    }

    call Get(s0)
}


//==============================================================================
// Open files
//==============================================================================

//------------------------------------------------------------------------------
Usable:                                     // a0 = file of ioman: 0, or -19 without a table
    lw t0, :Io.Unit(a0)
    setreg t1, :Status
    lw t1, $0(t1)
    or t0, t0, t1
    beq t0, zero, :Usable.end
    addu v0, zero, zero

    addiu v0, zero, :Error.Device

    Usable.end:
        jr ra
        nop


//------------------------------------------------------------------------------
IsOpen:                                     // the partition at a0: 1 or 0. Changes t0 to t3.
    setreg t0, :Files
    addiu t1, t0, 544

    IsOpen.next:
        lw t2, :File.Kind(t0)
        lw t3, :File.Start(t0)
        addiu t2, t2, -1
        bne t2, zero, :IsOpen.skip
        nop

        beq t3, a0, :IsOpen.end
        addiu v0, zero, 1

    IsOpen.skip:
        addiu t0, t0, :File.Bytes
        bne t0, t1, :IsOpen.next
        addu v0, zero, zero

    IsOpen.end:
        jr ra
        nop


//------------------------------------------------------------------------------
// A place for a file (a0 = 1) or list (2): there are MaxFiles and 2. 0 = none.
//------------------------------------------------------------------------------
fnc FreeFile(EE a0)
{
    setreg t0, :MaxFiles
    lw t0, $0(t0)
    addiu t1, zero, 2
    if (a0 == t1)
    {
        addiu t0, zero, 2
    }

    setreg t1, :Files
    addiu t2, t1, 544
    addu v0, zero, zero

    FreeFile.next:
        lw t3, :File.Kind(t1)
        bne t3, zero, :FreeFile.taken
        nop

        bne v0, zero, :FreeFile.skip
        nop

        beq zero, zero, :FreeFile.skip
        addu v0, t1, zero

    FreeFile.taken:
        bne t3, a0, :FreeFile.skip
        nop

        addiu t0, t0, -1

    FreeFile.skip:
        addiu t1, t1, :File.Bytes
        bne t1, t2, :FreeFile.next
        nop

        bgtz t0, :FreeFile.end
        nop

        addu v0, zero, zero

    FreeFile.end:
        nop
}


//------------------------------------------------------------------------------
fnc Open(EE a0, EE a1, EE a2) \s0,s1,s2,s3              // file, name, flags
{
    s0 = a0
    s2 = a2
    s3 = a1
    jal :Usable
    nop

    if (v0 != zero)
    {
        return v0
    }

    call Parse(s3)
    if (v0 != zero)
    {
        return v0
    }

    setreg t0, :Param
    lw t0, $0(t0)
    if (t0 == zero)
    {
        return :Error.Argument
    }

    call Find()
    s1 = v0
    if (s1 < 0)
    {
        if (s1 != :Error.NoEntry)
        {
            return s1
        }

        andi t0, s2, $200                   // may it be created?
        if (t0 == zero)
        {
            return s1
        }
    }

    if (s1 > 0)
    {
        andi t0, s2, 2
        call Allowed(s1, t0)
        if (v0 != zero)
        {
            return v0
        }

        lw a0, :Head.Start(s1)
        jal :IsOpen
        nop

        if (v0 != zero)
        {
            return :Error.Busy
        }
    }

    call FreeFile(1)
    if (v0 == zero)
    {
        return :Error.Files
    }

    s3 = v0
    if (s1 < 0)
    {
        call Create()
        if (v0 < 0)
        {
            return v0
        }

        s1 = v0
    }

    addiu t0, zero, 1
    sw t0, :File.Kind(s3)
    lw t0, :Head.Start(s1)
    sw t0, :File.Start(s3)
    sw s2, :File.Flags(s3)
    sw zero, :File.Place(s3)
    sw s3, :Io.Private(s0)
    return 0
}


//------------------------------------------------------------------------------
fnc OpenDir(EE a0) \s0
{
    s0 = a0
    jal :Usable
    nop

    if (v0 != zero)
    {
        return v0
    }

    call FreeFile(2)
    if (v0 == zero)
    {
        return :Error.Files
    }

    addiu t0, zero, 2
    sw t0, :File.Kind(v0)
    sw zero, :File.Place(v0)
    sw v0, :Io.Private(s0)
    return 0
}


//------------------------------------------------------------------------------
fnc Close(EE a0)
{
    lw t0, :Io.Private(a0)
    sw zero, :File.Kind(t0)
    jal :AtaFlush
    addu a0, zero, zero

    return 0
}


//------------------------------------------------------------------------------
fnc ReadDir(EE a0, EE a1) \s0,s1,s2
{
    lw s0, :Io.Private(a0)
    s1 = a1
    lw a0, :File.Place(s0)
    if (a0 == -1)
    {
        return 0
    }

    call Get(a0)
    if (v0 < 0)
    {
        return v0
    }

    s2 = v0
    lw t0, :Head.Next(s2)
    lw t1, :Head.Start(s2)
    sltu t1, t1, t0
    if (t1 == zero)
    {
        addiu t0, zero, -1                  // that was the last one
    }

    sw t0, :File.Place(s0)
    call FillStat(s2, s1)
    lhu t0, :Head.Flags(s2)
    andi t0, t0, 1
    if (t0 != zero)
    {
        lw a0, :Head.Main(s2)               // parts have the name of the first one
        call Get(a0)
        if (v0 < 0)
        {
            return v0
        }

        s2 = v0
    }

    addiu a0, s1, $40
    addiu a1, s2, :Head.Id
    jal :CopyMemory
    addiu a2, zero, 32

    sb zero, $60(s1)
    addiu a0, s1, $40
    jal :TextLength
    nop
}


//------------------------------------------------------------------------------
fnc FillStat(EE a0, EE a1)                              // header, iox_stat_t
{
    lhu t0, :Head.Type(a0)
    lhu t1, :Head.Flags(a0)
    lw t2, :Head.Length(a0)
    sw t0, $0(a1)
    sw t1, $4(a1)
    sw t2, $8(a1)
    lw t2, :Head.Created(a0)
    lw t3, $54(a0)
    sw t2, $c(a1)
    sw t3, $10(a1)
    sw t2, $14(a1)
    sw t3, $18(a1)
    sw t2, $1c(a1)
    sw t3, $20(a1)
    sw zero, $24(a1)
    lw t2, :Head.Subs(a0)
    andi t1, t1, 1
    if (t1 != zero)
    {
        lw t2, :Head.Number(a0)
    }

    sw t2, $28(a1)
    sw zero, $2c(a1)
    sw zero, $30(a1)
    sw zero, $34(a1)
    sw zero, $38(a1)
    lw t2, :Head.Start(a0)
    sw t2, $3c(a1)
}


//------------------------------------------------------------------------------
fnc GetStat(EE a0, EE a1, EE a2) \s0,s1                 // file, name, iox_stat_t
{
    s0 = a1
    s1 = a2
    jal :Usable
    nop

    if (v0 != zero)
    {
        return v0
    }

    call Lookup(s0, 0)
    if (v0 < 0)
    {
        return v0
    }

    call FillStat(v0, s1)
    return 0
}


//------------------------------------------------------------------------------
fnc Lookup(EE a0, EE a1) \s0,s1                         // name, 1 = to write: header or an error
{
    s0 = a1
    call Parse(a0)
    if (v0 != zero)
    {
        return v0
    }

    setreg t0, :Param
    lw t0, $0(t0)
    if (t0 == zero)
    {
        return :Error.Argument
    }

    call Find()
    if (v0 < 0)
    {
        return v0
    }

    s1 = v0
    call Allowed(s1, s0)
    if (v0 == zero)
    {
        addu v0, s1, zero
    }
}


//------------------------------------------------------------------------------
// The 4 MB before the owner's data. Read, Write(file, memory, bytes)
//------------------------------------------------------------------------------
Read:
    beq zero, zero, :Move
    addu a3, zero, zero


//------------------------------------------------------------------------------
Write:
    beq zero, zero, :Move
    addiu a3, zero, 1


//------------------------------------------------------------------------------
fnc Move(EE a0, EE a1, EE a2, EE a3) \s0,s1,s2
{
    lw s0, :Io.Private(a0)
    s1 = a2
    lw t0, :File.Kind(s0)
    if (t0 != 1)
    {
        return :Error.File
    }

    lw t0, :File.Flags(s0)
    srlv t0, t0, a3
    andi t0, t0, 1
    if (t0 == zero)
    {
        return :Error.File
    }

    andi t0, s1, 511
    if (t0 != zero)
    {
        return :Error.Argument
    }

    srl s1, s1, 9
    lw t1, :File.Place(s0)
    addiu t0, zero, :Extra.Sectors
    subu t0, t0, t1
    sltu t2, t0, s1
    if (t2 != zero)
    {
        addu s1, t0, zero
    }

    if (s1 == zero)
    {
        return 0
    }

    lw t0, :File.Start(s0)
    addiu t1, t1, :Extra
    addu a0, t0, t1
    if (a3 != zero)
    {
        sltiu t0, a0, :Place.Free           // here is the journal
        if (t0 != zero)
        {
            return :Error.Access
        }
    }

    addu a2, s1, zero
    call Io(a0, a1, a2, a3)
    if (v0 != zero)
    {
        return :Error.Io
    }

    lw t1, :File.Place(s0)
    addu t1, t1, s1
    sw t1, :File.Place(s0)
    sll v0, s1, 9
}


//------------------------------------------------------------------------------
fnc Seek(EE a0, EE a1, EE a2)                           // file, bytes, from where
{
    lw t0, :Io.Private(a0)
    lw t1, :File.Kind(t0)
    if (t1 != 1)
    {
        return :Error.File
    }

    lw t1, :File.Place(t0)
    sll t1, t1, 9
    beq a2, zero, :Seek.start
    addiu t2, a2, -1

    beq t2, zero, :Seek.add
    addiu t2, a2, -2

    bne t2, zero, :Seek.bad
    nop

    setreg t1, :Extra.Bytes
    beq zero, zero, :Seek.add
    nop

    Seek.start:
        addu t1, zero, zero

    Seek.add:
        addu v0, t1, a1
        andi t1, v0, 511
        bne t1, zero, :Seek.bad
        nop

        setreg t1, :Extra.Bytes
        sltu t1, t1, v0
        bne t1, zero, :Seek.bad
        srl t1, v0, 9

        beq zero, zero, :Seek.end
        sw t1, :File.Place(t0)

    Seek.bad:
        addiu v0, zero, :Error.Argument

    Seek.end:
        nop
}


//------------------------------------------------------------------------------
Seek64:                                     // file, -, low, high, from where
    lw t1, $10(sp)
    sra t0, a2, 31
    bne t0, a3, :Seek64.far
    addu a1, a2, zero

    addiu sp, sp, -$18
    sw ra, $10(sp)
    jal :Seek
    addu a2, t1, zero

    sra v1, v0, 31
    lw ra, $10(sp)
    jr ra
    addiu sp, sp, $18

    Seek64.far:
        addiu v0, zero, :Error.Argument
        jr ra
        addiu v1, zero, -1


//==============================================================================
// Changes
//==============================================================================

//------------------------------------------------------------------------------
fnc Remove(EE a0, EE a1) \s0,s1
{
    s0 = a1
    jal :Usable
    nop

    if (v0 != zero)
    {
        return v0
    }

    call Changeable(s0)
    if (v0 < 0)
    {
        return v0
    }

    s0 = v0

    Remove.part:
        call DeleteSub(s0)
        beq v0, zero, :Remove.part
        addiu t0, zero, :Error.NoEntry

        bne v0, t0, :Remove.end
        nop

        call Get(s0)
        blez v0, :Remove.end
        nop

        call MakeEmpty(v0)
        call Commit()
        bne v0, zero, :Remove.end
        nop

        call Join(s0)

    Remove.end:
        nop
}


//------------------------------------------------------------------------------
fnc Changeable(EE a0) \s0                               // name: where it starts, or an error
{
    call Lookup(a0, 1)
    if (v0 < 0)
    {
        return v0
    }

    s0 = v0
    lhu t0, :Head.Id(s0)
    if (t0 == $5f5f)                        // "__"
    {
        return :Error.Access
    }

    lw a0, :Head.Start(s0)
    jal :IsOpen
    nop

    if (v0 != zero)
    {
        return :Error.Busy
    }

    lw v0, :Head.Start(s0)
}


//------------------------------------------------------------------------------
// Rename(file, "old,password,password for reading", new). The passwords stay; since the
// name is part of how they are kept, both must be given.
//------------------------------------------------------------------------------
fnc Rename(EE a0, EE a1, EE a2) \s0,s1,s2
{
    s0 = a1
    s1 = a2
    jal :Usable
    nop

    if (v0 != zero)
    {
        return v0
    }

    call Changeable(s0)
    if (v0 < 0)
    {
        return v0
    }

    s2 = v0
    call Get(s2)
    if (v0 < 0)
    {
        return v0
    }

    setreg t0, :Param
    lw t1, $30(v0)
    lw t2, $34(v0)
    lw t3, $20(t0)
    lw t4, $24(t0)
    xor t1, t1, t3
    xor t2, t2, t4
    or t1, t1, t2
    if (t1 != zero)
    {
        return :Error.Access
    }

    setreg a0, :Bounce                      // the passwords
    setreg a1, :Plain.Full
    jal :CopyMemory
    addiu a2, zero, 16

    call Parse(s1)
    if (v0 != zero)
    {
        return v0
    }

    setreg t0, :Param
    lw t1, $0(t0)
    if (t1 == zero)
    {
        return :Error.Argument
    }

    lhu t1, $0(t0)
    if (t1 == $5f5f)
    {
        return :Error.Argument
    }

    call Find()
    if (v0 > 0)
    {
        return :Error.Exists
    }

    if (v0 != :Error.NoEntry)
    {
        return v0
    }

    setreg a0, :Plain.Full
    setreg a1, :Bounce
    jal :CopyMemory
    addiu a2, zero, 16

    call HashBoth()
    call Get(s2)
    if (v0 < 0)
    {
        return v0
    }

    addiu a0, v0, :Head.Id
    setreg a1, :Param
    addu s0, v0, zero
    jal :CopyMemory
    addiu a2, zero, $30

    addu a0, s0, zero
    jal :Touch
    nop

    call Commit()
}


//------------------------------------------------------------------------------
fnc SwapNames(EE a0) \s0,s1                             // name: with the partition _tmp
{
    call Changeable(a0)
    if (v0 < 0)
    {
        return v0
    }

    s0 = v0
    setreg a0, :Text.Swap
    call Changeable(a0)
    if (v0 < 0)
    {
        return v0
    }

    call Get(v0)
    s1 = v0
    call Get(s0)
    s0 = v0
    addiu t0, zero, 12

    SwapNames.next:
        lw t1, :Head.Id(s0)
        lw t2, :Head.Id(s1)
        sw t2, :Head.Id(s0)
        sw t1, :Head.Id(s1)
        addiu s0, s0, 4
        addiu t0, t0, -1
        bne t0, zero, :SwapNames.next
        addiu s1, s1, 4

        addiu a0, s0, -48
        jal :Touch
        nop

        addiu a0, s1, -48
        jal :Touch
        nop

        call Commit()
}


//------------------------------------------------------------------------------
// Format(file, name): an empty table with the four partitions of the system. Whenever it
// is interrupted there is no table, or one with fewer of them.
//------------------------------------------------------------------------------
fnc Format(EE a0, EE a1) \s0,s1
{
    lw t0, :Io.Unit(a0)
    if (t0 != zero)
    {
        return :Error.Device
    }

    setreg t0, :Status
    lw t0, $0(t0)
    if (t0 == :Status.None)
    {
        return :Error.Device
    }

    if (a1 != zero)
    {
        lbu t0, $0(a1)
        if (t0 != zero)
        {
            return :Error.Argument
        }
    }

    setreg t0, :Files
    addiu t1, t0, 544
    while (t0 != t1)
    {
        lw t2, :File.Kind(t0)
        if (t2 != zero)
        {
            return :Error.Busy
        }

        addiu t0, t0, :File.Bytes
    }

    addiu t1, zero, :Status.Foreign
    setreg t0, :Status
    sw t1, $0(t0)
    jal :DropAll
    nop

    setreg s1, :Zeros
    call Io(0, s1, 2, 1)
    if (v0 != zero)
    {
        return v0
    }

    call Io(:Place.Error, s1, 2, 1)
    if (v0 != zero)
    {
        return v0
    }

    jal :AtaFlush
    addu a0, zero, zero

    call New(0)
    s0 = v0
    lui t0, 4
    sw t0, :Head.Length(s0)
    call MakeEmpty(s0)
    sw zero, $14(s0)
    setreg a1, :Text.Mbr
    addiu a0, s0, :Head.Id
    jal :CopyMemory
    addiu a2, zero, 5

    addiu t0, zero, :Type.Mbr
    sh t0, :Head.Type(s0)
    addiu a0, s0, :Head.Text
    setreg a1, :Text.Maker
    jal :CopyMemory
    addiu a2, zero, 32

    addiu t0, zero, 2
    sw t0, :Head.Format(s0)
    lw t1, :Head.Created(s0)
    lw t2, $54(s0)
    sw t1, :Head.Born(s0)
    sw t2, $12c(s0)
    call Commit()
    if (v0 != zero)
    {
        return v0
    }

    setreg t0, :Status
    sw zero, $0(t0)
    setreg s0, :SystemParts

    Format.next:
        lw a0, $0(s0)
        beq a0, zero, :Format.end
        addu v0, zero, zero

        call Parse(a0)
        setreg t0, :Max
        lw t0, $0(t0)
        setreg t1, :Param.Size
        lw a0, $0(t1)
        sltu t1, t0, a0
        if (t1 != zero)
        {
            addu a0, t0, zero
        }

        call Make(a0)
        blez v0, :Format.end
        nop

        beq zero, zero, :Format.next
        addiu s0, s0, 4

    Format.end:
        nop
}

SystemParts:
    hexcode :Text.Net
    hexcode :Text.System1
    hexcode :Text.Conf
    hexcode :Text.Common
    hexcode 0

string Text.Net "__net,,,128M,PFS"
string Text.System1 "__system,,,256M,PFS"
string Text.Conf "__sysconf,,,512M,PFS"
string Text.Common "__common,,,1G,PFS"


//==============================================================================
// Commands for an open partition
//==============================================================================

//------------------------------------------------------------------------------
fnc Command(EE a0, EE a1, EE a2, EE a3) \s0,s1,s2,s3    // file, command, argument, its size, memory
{
    lw s0, :Io.Private(a0)
    s1 = a1
    s2 = a2
    s3 = a3
    lw t0, :File.Kind(s0)
    if (t0 != 1)
    {
        return :Error.File
    }

    lw a0, :File.Start(s0)
    if (s1 == $6832)
    {
        call Transfer(s0, s2)
        return v0
    }

    if (s1 == $6801)
    {
        call AddSub(s0, s2)
        return v0
    }

    if (s1 == $6802)
    {
        lw t0, :File.Flags(s0)
        andi t0, t0, 2
        if (t0 == zero)
        {
            return :Error.Access
        }

        call DeleteSub(a0)
        return v0
    }

    if (s1 == $6803)
    {
        call Get(a0)
        if (v0 > 0)
        {
            lw v0, :Head.Subs(v0)
        }

        return v0
    }

    if (s1 == $6804)
    {
        jal :AtaFlush
        addu a0, zero, zero

        return v0
    }

    if (s1 == $6833)
    {
        call Part(a0, s2)
        return v1
    }

    if (s1 == $6836)
    {
        call Part(a0, s2)
        return v0
    }

    if (s1 == $6834)                        // this partition has an error
    {
        call NotePart(a0)
        return v0
    }

    if (s1 == $6835)                        // did it have one? It is forgotten then.
    {
        setreg a1, :Bounce
        call Io(:Place.Part, a1, 1, 0)
        setreg t0, :Bounce
        lw t0, $0(t0)
        lw a0, :File.Start(s0)
        if (t0 != a0)
        {
            addu t0, zero, zero
        }

        lw t1, $38(sp)
        if (t1 != zero)
        {
            sw t0, $0(t1)
        }

        if (t0 != zero)
        {
            call NotePart(0)
        }

        return 0
    }

    return :Error.Argument
}


//------------------------------------------------------------------------------
fnc NotePart(EE a0) \s0
{
    s0 = a0
    setreg a0, :Bounce
    addu a1, zero, zero
    jal :FillMemory
    addiu a2, zero, 512

    setreg a1, :Bounce
    sw s0, $0(a1)
    call Io(:Place.Part, a1, 1, 1)
}


//------------------------------------------------------------------------------
// Part(start of the first one, number or 0 for memory with it): v0 = where it starts,
// v1 = sectors, both 0 if there is none
//------------------------------------------------------------------------------
fnc Part(EE a0, EE a1) \s0
{
    addu s0, zero, zero
    if (a1 != zero)
    {
        lw s0, $0(a1)
    }

    call Get(a0)
    if (v0 < 0)
    {
        addu v1, zero, zero
        return 0
    }

    addu t0, v0, zero
    lw v1, :Head.Length(t0)
    lw v0, :Head.Start(t0)
    if (s0 != zero)
    {
        lw t1, :Head.Subs(t0)
        sltu t1, t1, s0
        if (t1 != zero)
        {
            addu v1, zero, zero
            return 0
        }

        sll t1, s0, 3
        addu t0, t0, t1
        lw v0, $1f8(t0)
        lw v1, $1fc(t0)
    }
}


//------------------------------------------------------------------------------
// Transfer(open file, {part, sector, sectors, 0 read / 1 write, memory})
//------------------------------------------------------------------------------
fnc Transfer(EE a0, EE a1) \s0,s1
{
    s0 = a0
    s1 = a1
    lw t0, :File.Flags(s0)
    lw t1, $c(s1)
    if (t1 != zero)
    {
        andi t0, t0, 2
        if (t0 == zero)
        {
            return :Error.Access
        }
    }

    lw a0, :File.Start(s0)
    call Part(a0, s1)
    if (v0 == zero)
    {
        lw t0, $0(s1)
        if (t0 != zero)
        {
            return :Error.Device
        }
    }

    lw t0, $0(s1)
    lw t1, $4(s1)
    lw a2, $8(s1)
    addiu t2, zero, 2                       // a part has only its header
    if (t0 == zero)
    {
        addiu t2, zero, :Data
    }

    sltu t2, t1, t2
    if (t2 != zero)
    {
        return :Error.Address
    }

    sltu t2, v1, t1
    if (t2 != zero)
    {
        return :Error.Address
    }

    subu t2, v1, t1
    sltu t2, t2, a2
    if (t2 != zero)
    {
        return :Error.Address
    }

    if (a2 == zero)
    {
        return 0
    }

    addu a0, v0, t1
    lw a1, $10(s1)
    lw a3, $c(s1)
    if (a3 != zero)
    {
        addiu a3, zero, 1
    }

    call Io(a0, a1, a2, a3)
}


//------------------------------------------------------------------------------
fnc AddSub(EE a0, EE a1) \s0,s1,s2,s3                   // open file, "128M"
{
    s0 = a0
    s1 = a1
    lw t0, :File.Flags(s0)
    andi t0, t0, 2
    if (t0 == zero)
    {
        return :Error.Access
    }

    if (s1 == zero)
    {
        return :Error.Argument
    }

    call ParseSize(s1)
    if (v0 < 0)
    {
        return v0
    }

    s1 = v0
    setreg t0, :Max
    lw t0, $0(t0)
    sltu t0, t0, s1
    if (t0 != zero)
    {
        return :Error.Argument
    }

    lw s3, :File.Start(s0)
    if (s3 == zero)                         // the first partition has no parts
    {
        return :Error.Access
    }

    call Get(s3)
    if (v0 < 0)
    {
        return v0
    }

    lw t0, :Head.Subs(v0)
    sltiu t0, t0, 64
    if (t0 == zero)
    {
        return :Error.Subs
    }

    call Allocate(s1)
    if (v0 < 0)
    {
        return v0
    }

    s2 = v0
    call Clear(s2)
    if (v0 != zero)
    {
        return v0
    }

    call Get(s2)
    if (v0 < 0)
    {
        return v0
    }

    addu s0, v0, zero                       // the new part
    call MakeEmpty(s0)
    call Get(s3)
    if (v0 < 0)
    {
        jal :DropAll
        nop

        return :Error.Io
    }

    addu a0, v0, zero
    sw zero, $10(s0)                        // it has no name
    sw zero, $14(s0)
    lhu t0, :Head.Type(a0)
    sh t0, :Head.Type(s0)
    addiu t0, zero, 1
    sh t0, :Head.Flags(s0)
    sw s3, :Head.Main(s0)
    addiu t0, zero, $200
    sw t0, :Head.Version(s0)
    lw t0, :Head.Subs(a0)
    sll t1, t0, 3
    addu t1, t1, a0
    sw s2, :Head.Table(t1)
    sw s1, $204(t1)
    addiu t0, t0, 1
    sw t0, :Head.Subs(a0)
    sw t0, :Head.Number(s0)
    jal :Touch
    nop

    call Commit()
}


//==============================================================================
// Commands for the disk
//==============================================================================

//------------------------------------------------------------------------------
// Control(file, name, command, argument, its size, memory, its size)
//------------------------------------------------------------------------------
fnc Control(EE a0, EE a1, EE a2, EE a3) \s0,s1,s2,s3
{
    s0 = a0
    s1 = a2
    s2 = a3
    lw s3, $3c(sp)
    lw t0, :Io.Unit(s0)
    if (t0 != zero)
    {
        return :Error.Device
    }

    setreg t0, :Status
    lw t0, $0(t0)
    if (s1 == $4807)
    {
        return t0
    }

    if (t0 == :Status.None)
    {
        return :Error.Device
    }

    if (s1 == $4801)
    {
        setreg t0, :Max
        lw v0, $0(t0)
        return v0
    }

    if (s1 == $4802)
    {
        setreg t0, :Total
        lw v0, $0(t0)
        return v0
    }

    if (s1 == $4803)                        // rest after a while
    {
        addu a1, zero, zero
        if (s2 != zero)
        {
            lbu a1, $0(s2)
        }

        jal :AtaIdle
        addu a0, zero, zero

        return v0
    }

    if (s1 == $4804)
    {
        jal :AtaFlush
        addu a0, zero, zero

        return v0
    }

    if (s1 == $4806)
    {
        jal :AtaFlush
        addu a0, zero, zero

        jal :CardStop
        nop

        return 0
    }

    if (s1 == $4809)
    {
        jal :AtaSmart
        addu a0, zero, zero

        return v0
    }

    if (s1 == $480b)
    {
        jal :AtaIdleNow
        addu a0, zero, zero

        return v0
    }

    if (s1 == $6838)
    {
        addu a0, zero, zero
        jal :AtaId
        addu a1, s3, zero

        return v0
    }

    if (s1 == $6832)
    {
        call Clock()
        setreg t0, :Time
        lw t1, $0(t0)
        lw t2, $4(t0)
        sw t1, $0(s3)
        sw t2, $4(s3)
        return 0
    }

    if (s1 == $6836)
    {
        lw a0, $0(s2)
        lw a2, $4(s2)
        lw t0, $40(sp)
        addu a1, s3, zero
        call Raw(a0, a1, a2, t0)
        return v0
    }

    setreg t0, :Status                      // everything else needs a table
    lw t0, $0(t0)
    if (t0 != zero)
    {
        if (s1 == $4808)
        {
            return 0
        }

        return :Error.Device
    }

    if (s1 == $4805)
    {
        if (s2 == zero)
        {
            return :Error.Argument
        }

        call SwapNames(s2)
        return v0
    }

    if (s1 == $4808)
    {
        call Get(0)
        if (v0 > 0)
        {
            lw v0, :Head.Format(v0)
        }

        return v0
    }

    if (s1 == $480a)
    {
        call CountFree()
        if (v0 != zero)
        {
            return v0
        }

        if (s3 != zero)
        {
            sw v1, $0(s3)
        }

        return 0
    }

    if (s1 == $6833)                        // where the program of sector 0 is
    {
        call Get(0)
        if (v0 < 0)
        {
            return v0
        }

        lw t0, $0(s2)
        lw t1, $4(s2)
        sw t0, :Head.Program(v0)
        sw t1, $134(v0)
        addu a0, v0, zero
        jal :Touch
        nop

        call Commit()
        return v0
    }

    if (s1 == $6834)                        // the last sector that failed; it is forgotten
    {
        setreg a1, :Bounce
        call Io(:Place.Error, a1, 1, 0)
        if (v0 != zero)
        {
            return v0
        }

        setreg t0, :Bounce
        lw t1, $0(t0)
        sw t1, $0(s3)
        if (t1 != zero)
        {
            setreg a1, :Zeros
            call Io(:Place.Error, a1, 1, 1)
        }

        return 0
    }

    if (s1 == $6835)
    {
        call ErrorName(s3)
        return v0
    }

    if (s1 == $6837)
    {
        lw a0, $0(s2)
        lw a2, $4(s2)
        lw a3, $38(sp)
        addiu a1, s2, 8
        addiu a3, a3, -8
        ori a3, a3, 1                       // sizes are multiples of 512: this says write
        call Raw(a0, a1, a2, a3)
        return v0
    }

    return :Error.Argument
}


//------------------------------------------------------------------------------
fnc Raw(EE a0, EE a1, EE a2, EE a3)         // sector, memory, sectors, bytes there (+1 to write)
{
    srl t0, a3, 9
    sltu t0, t0, a2
    if (t0 != zero)
    {
        return :Error.Argument
    }

    setreg t0, :Total
    lw t0, $0(t0)
    sltu t1, t0, a0
    if (t1 != zero)
    {
        return :Error.Address
    }

    subu t0, t0, a0
    sltu t0, t0, a2
    if (t0 != zero)
    {
        return :Error.Address
    }

    if (a2 == zero)
    {
        return 0
    }

    andi a3, a3, 1
    addiu sp, sp, -$20
    sw a3, $18(sp)
    call Io(a0, a1, a2, a3)
    lw t0, $18(sp)
    addiu sp, sp, $20
    if (t0 != zero)
    {
        sw v0, $18(sp)
        jal :DropAll                        // it may have been part of the table
        nop

        lw v0, $18(sp)
    }
}


//------------------------------------------------------------------------------
fnc CountFree(void) \s0,s1,s2                           // v1 = sectors that can still be used
{
    addu s0, zero, zero
    addu s1, zero, zero

    CountFree.next:
        call Get(s0)
        blez v0, :CountFree.end
        nop

        lw s2, :Head.Length(v0)
        lhu t0, :Head.Type(v0)
        bne t0, zero, :CountFree.taken
        nop

        addu s1, s1, s2

    CountFree.taken:
        lw t0, :Head.Next(v0)
        beq t0, zero, :CountFree.last
        sltu t1, s0, t0

        beq t1, zero, :CountFree.end
        addiu v0, zero, :Error.Io

        beq zero, zero, :CountFree.next
        addu s0, t0, zero

    CountFree.last:
        addu s0, s0, s2                     // whole units after the last one
        setreg t0, :Total
        lw t0, $0(t0)
        srl t0, t0, 18
        sll t0, t0, 18
        sltu t1, s0, t0
        beq t1, zero, :CountFree.done
        subu t0, t0, s0

        addu s1, s1, t0

    CountFree.done:
        addu v0, zero, zero
        addu v1, s1, zero

    CountFree.end:
        nop
}


//------------------------------------------------------------------------------
fnc ErrorName(EE a0) \s0,s1                             // of the partition with an error, 32 bytes
{
    s0 = a0
    addu a1, zero, zero
    jal :FillMemory
    addiu a2, zero, 32

    setreg a1, :Bounce
    call Io(:Place.Part, a1, 1, 0)
    if (v0 != zero)
    {
        return v0
    }

    setreg t0, :Bounce
    lw s1, $0(t0)
    if (s1 == zero)
    {
        return 0
    }

    call NotePart(0)
    call Get(s1)
    if (v0 < 0)
    {
        return v0
    }

    addu a0, s0, zero
    addiu a1, v0, :Head.Id
    jal :CopyMemory
    addiu a2, zero, 32

    return 0
}


//==============================================================================
// Date and time
//==============================================================================

//------------------------------------------------------------------------------
// Puts it into Time: 0, second, minute, hour, day, month, year. The clock is in the
// disc controller. If there is a cdvdman it is asked, since it may be using it.
//------------------------------------------------------------------------------
fnc Clock(void) \s0
{
    setreg t0, :Bcd
    sw zero, $0(t0)
    sw zero, $4(t0)

    for (s0 = 1; s0 < 4; s0 += 1)           // any version of the library
    {
        setreg a0, :CdLibrary
        sll t0, s0, 8
        jal :QueryLibrary
        sw t0, $8(a0)

        if (v0 != zero)
        {
            lw t9, $60(v0)                  // 24 = read the clock
            setreg a0, :Bcd
            jalr t9
            nop

            beq zero, zero, :Clock.convert
            nop
        }
    }

    call AskClock()

    Clock.convert:
        setreg s0, :Time
        setreg t9, :Bcd
        sb zero, $0(s0)
        lbu a0, $1(t9)
        jal :FromBcd
        nop

        sb v0, $1(s0)
        jal :FromBcd
        lbu a0, $2(t9)

        sb v0, $2(s0)
        jal :FromBcd
        lbu a0, $3(t9)

        sb v0, $3(s0)
        jal :FromBcd
        lbu a0, $5(t9)

        sb v0, $4(s0)
        lbu a0, $6(t9)
        jal :FromBcd
        andi a0, a0, $1f

        sb v0, $5(s0)
        jal :FromBcd
        lbu a0, $7(t9)

        addiu v0, v0, 2000
        sh v0, $6(s0)
}


//------------------------------------------------------------------------------
FromBcd:
    srl t0, a0, 4
    sll t1, t0, 3
    sll t0, t0, 1
    addu t0, t0, t1
    andi v0, a0, 15
    jr ra
    addu v0, v0, t0


//------------------------------------------------------------------------------
// S-command 8 of the disc controller. Status bits: $80 busy, $40 nothing to read.
//------------------------------------------------------------------------------
fnc AskClock(void) \s0
{
    setreg a0, :State
    jal :CpuSuspend
    nop

    setreg s0, $bf402000

    AskClock.old:
        lbu t0, $17(s0)
        andi t1, t0, $80
        bne t1, zero, :AskClock.old
        andi t1, t0, $40

        bne t1, zero, :AskClock.send        // drop what an earlier command left
        nop

        beq zero, zero, :AskClock.old
        lbu t0, $18(s0)

    AskClock.send:
        addiu t0, zero, 8
        sb t0, $16(s0)
        setreg t2, :Bcd
        addiu t3, t2, 8

    AskClock.answer:
        lbu t0, $17(s0)
        andi t1, t0, $80
        bne t1, zero, :AskClock.answer
        andi t1, t0, $40

        bne t1, zero, :AskClock.end
        lbu t0, $18(s0)

        beq t2, t3, :AskClock.answer
        nop

        sb t0, $0(t2)
        beq zero, zero, :AskClock.answer
        addiu t2, t2, 1

    AskClock.end:
        setreg t0, :State
        jal :CpuResume
        lw a0, $0(t0)
}


CdLibrary:                                  // what QueryLibrary needs
    hexcode $41e00000
    hexcode 0
    hexcode 0
    hexcode $64766463                       // "cdvdman"
    hexcode $006e616d


//==============================================================================
// Data
//==============================================================================

memalign 16

Lock:
    hexcode 0

Status:
    hexcode 3

Total:                                      // sectors of the disk
    hexcode 0

Max:                                        // largest partition
    hexcode 0

Slots:
    hexcode 0

Headers:                                    // the memory they use, one after the other
    hexcode 0

Age:
    hexcode 0

Cursor:
    hexcode 0

Param:                                      // like in a header: name, passwords
    addradd 28

Param.Read:
    hexcode 0
    hexcode 0

Param.Full:
    hexcode 0
    hexcode 0

Param.Size:
    hexcode 0

Param.Type:
    hexcode 0

Plain.Full:
    hexcode 0
    hexcode 0

Plain.Read:
    hexcode 0
    hexcode 0

Text8:
    hexcode 0
    hexcode 0

State:
    hexcode 0

Bcd:
    hexcode 0
    hexcode 0

Time:
    hexcode 0
    hexcode 0

Files:                                      // 32 and 2
    addradd 540

Des.Key:
    addradd 52

Des.Part:
    addradd 44

Des.Out:
    addradd 28

Des.Left:
    addradd 60

Des.Work:
    addradd 60

Sector:                                     // the journal's
    addradd 508

Bounce:
    addradd 508

Zeros:                                      // nobody writes here
    addradd 1020


//==============================================================================
// Imports
//==============================================================================

    hexcode $41e00000
    hexcode 0
    hexcode $00000101
    hexcode $64616f6c                       // "loadcore"
    hexcode $65726f63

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
    hexcode $63737973                       // "sysclib"
    hexcode $0062696c

Compare:
    hexcode $03e00008
    hexcode $2400000b

CopyMemory:
    hexcode $03e00008
    hexcode $2400000c

FillMemory:
    hexcode $03e00008
    hexcode $2400000e

TextLength:
    hexcode $03e00008
    hexcode $2400001b

ToNumber:
    hexcode $03e00008
    hexcode $24000024
    hexcode 0
    hexcode 0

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
    hexcode $39766564                       // "dev9"
    hexcode $00000000

CardStop:
    hexcode $03e00008
    hexcode $24000006
    hexcode 0
    hexcode 0

    hexcode $41e00000
    hexcode 0
    hexcode $00000101
    hexcode $64617461                       // "atad"
    hexcode $00000000

GetDevice:
    hexcode $03e00008
    hexcode $24000004

AtaTransfer:
    hexcode $03e00008
    hexcode $24000009

AtaIdle:
    hexcode $03e00008
    hexcode $2400000d

AtaId:
    hexcode $03e00008
    hexcode $2400000e

AtaSmart:
    hexcode $03e00008
    hexcode $2400000f

AtaFlush:
    hexcode $03e00008
    hexcode $24000011

AtaIdleNow:
    hexcode $03e00008
    hexcode $24000012
    hexcode 0
    hexcode 0
