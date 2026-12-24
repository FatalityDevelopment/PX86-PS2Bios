/*******************************************************************************
 PFS - files on a partition of the hard disk (device "pfs0:")

 It reaches the partition through HDD: ioman's open and ioctl2.

 A partition is divided into zones (2 to 128 KB). A bitmap knows which are taken. A file
 has an inode of 1 KB in a zone of its own; it lists the pieces of the file as first zone
 and count, and goes on in further segments when it is full. Folders are files with names.

 Blocks of 1 KB that belong to the structure stay in memory and are written together: a
 copy of each to the log, then to its place. A power failure leaves the file system as it
 was before or after. What is in the log is finished with the next mount.
 ******************************************************************************/

ModuleId:
    hexcode :ModuleId.name
    hexcode $00000200

string ModuleId.name "pfs_driver"


//------------------------------------------------------------------------------
define Error.NoEntry    -2                  // results
define Error.Io         -5
define Error.File       -9
define Error.Access     -13
define Error.Busy       -16
define Error.Exists     -17
define Error.Device     -19
define Error.NoFolder   -20
define Error.Folder     -21
define Error.Argument   -22
define Error.Files      -24
define Error.Space      -28
define Error.ReadOnly   -30
define Error.LongName   -36
define Error.NotEmpty   -90
define Error.Links      -92

define Super            $2000               // sector of the partition; its copy is in the next one
define Super.Version    $04
define Super.Module     $08
define Super.State      $0c
define Super.Zone       $10
define Super.Subs       $14
define Super.Log        $18                 // zone, part, zones
define Super.Root       $20

define Node.Magic       $04                 // inode. $00: sum of the other words
define Node.Self        $08                 // of a segment: the inode
define Node.Next        $10
define Node.Last        $18                 // of a segment: the one before
define Node.Data        $28                 // zone, part (16), zones (16); the first is the node
define Node.Mode        $3b8
define Node.Attr        $3ba
define Node.User        $3bc
define Node.Access      $3c0
define Node.Created     $3c8
define Node.Modified    $3d0
define Node.Size        $3d8
define Node.SizeHigh    $3dc
define Node.Zones       $3e0
define Node.Entries     $3e4                // with the first one of every segment
define Node.Segments    $3e8

define First.Max        114                 // entries of the inode, and of a further segment
define Segment.Max      123

define Entry.Part       $04                 // name in a folder. $00: zone of the inode
define Entry.Length     $05
define Entry.Bytes      $06                 // up to the next one; bits 12 to 15: kind
define Entry.Name       $08

define Attr.Closed      $80

define Buf.Mount        $00                 // a block in memory
define Buf.Part         $04
define Buf.Sector       $08
define Buf.Age          $0c
define Buf.Changed      $10
define Buf.Node         $14                 // 1 = an inode with a right sum
define Buf.Data         $18
define Buf.Bytes        $20

define Mount.File       $00                 // number of HDD's file + 1, 0 = not mounted
define Mount.Flags      $04                 // 1 = only to read
define Mount.Shift      $08                 // zone in bytes = 1 << Shift
define Mount.Scale      $0c                 // in sectors
define Mount.Subs       $10
define Mount.LogPart    $14
define Mount.Log        $18                 // sector
define Mount.RootPart   $1c
define Mount.Root       $20                 // sector
define Mount.HerePart   $24
define Mount.Here       $28
define Mount.NewPart    $2c                 // where the next free zone is looked for
define Mount.New        $30
define Mount.Free       $34                 // -1 = not counted yet
define Mount.SizePart   $38                 // the last part that was asked for its size
define Mount.Size       $3c
define Mount.Bytes      $40

define File.Kind        $00                 // 0 = free, 1 = file, 2 = folder
define File.Mount       $04
define File.Flags       $08
define File.Place       $0c
define File.PlaceHigh   $10
define File.Cursor      $14                 // starts with the place of the inode
define File.Part        $14
define File.Sector      $18
define File.Changed     $34
define File.Attribute   $38                 // place in the list of attributes
define File.Owner       $3c
define File.Bytes       $40

define Cur.Part         $00                 // a place in the list of zones: the inode
define Cur.Sector       $04
define Cur.SegPart      $08                 // segment
define Cur.Segment      $0c
define Cur.Index        $10                 // entry there
define Cur.Number       $14                 // entries before it
define Cur.Base         $18                 // zones of the file before it

define Io.Unit          $04                 // the file as ioman knows it
define Io.Private       $0c


//==============================================================================
// Start
//==============================================================================

//------------------------------------------------------------------------------
// Start(number of texts, texts): "-m" mounts, "-o" open files, "-n" blocks in memory
//------------------------------------------------------------------------------
fnc Start(EE a0, EE a1) \s0,s1,s2,s3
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

        slti t0, v0, 1
        bne t0, zero, :Start.skip
        slti t0, v0, 126

        beq t0, zero, :Start.skip
        slti t1, v0, 33

        addiu t0, zero, 110                 // n
        beq s2, t0, :Start.blocks
        addiu t0, zero, 111

        beq t1, zero, :Start.skip
        nop

        beq s2, t0, :Start.files
        addiu t0, zero, 109

        bne s2, t0, :Start.skip
        nop

        setreg t0, :MaxMounts
        beq zero, zero, :Start.skip
        sw v0, $0(t0)

    Start.files:
        setreg t0, :MaxFiles
        beq zero, zero, :Start.skip
        sw v0, $0(t0)

    Start.blocks:
        slti t1, v0, 24
        bne t1, zero, :Start.skip
        nop

        setreg t0, :MaxBlocks
        sw v0, $0(t0)

    Start.skip:
        addiu s0, s0, -1
        beq zero, zero, :Start.next
        addiu s1, s1, 4

    Start.memory:                           // blocks, 4 KB to work, then the tables
        setreg t0, :MaxBlocks
        lw t0, $0(t0)
        sll s0, t0, 10
        sll t1, t0, 5
        setreg t0, :MaxFiles
        lw t0, $0(t0)
        sll s1, t0, 6
        setreg t0, :MaxMounts
        lw t0, $0(t0)
        sll s2, t0, 6
        addu s3, s0, t1
        addu s3, s3, s1
        addu s3, s3, s2
        addiu s3, s3, $1000
        addiu a0, zero, 1                   // from the top
        addu a1, s3, zero
        jal :AllocMemory
        addu a2, zero, zero

        if (v0 == zero)
        {
            return 1
        }

        addu a0, v0, zero
        addu a1, zero, zero
        addu a2, s3, zero
        addu s3, v0, zero
        jal :FillMemory
        nop

        setreg t0, :Blocks
        sw s3, $0(t0)
        addu t1, s3, s0
        setreg t0, :Work
        sw t1, $0(t0)
        addiu t1, t1, $1000
        setreg t0, :Files
        sw t1, $0(t0)
        addu t1, t1, s1
        setreg t0, :Mounts
        sw t1, $0(t0)
        addu t1, t1, s2
        setreg t0, :Buffers
        sw t1, $0(t0)

    Start.buffer:
        sw s3, :Buf.Data(t1)
        addiu s3, s3, 1024
        addiu s0, s0, -1024
        bne s0, zero, :Start.buffer
        addiu t1, t1, :Buf.Bytes

        setreg a0, :LockParam
        jal :CreateSema
        nop

        setreg t0, :Lock
        sw v0, $0(t0)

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

MaxMounts:
    hexcode 2

MaxFiles:
    hexcode 8

MaxBlocks:                                  // 24 at least: more than one change needs
    hexcode 24


//------------------------------------------------------------------------------
Device:                                     // name, type, version, description, functions
    hexcode :Text.Name
    hexcode $10000010
    hexcode 2
    hexcode :Text.Description
    hexcode :Functions

string Text.Name "pfs"
string Text.Description "Files on the hard disk"

Functions:
    hexcode :Nothing                        // init
    hexcode :Nothing                        // deinit
    hexcode :Gate.Format
    hexcode :Gate.Open.File                 // open
    hexcode :Gate.Close.File                // close
    hexcode :Gate.Read
    hexcode :Gate.Write
    hexcode :Gate.Seek
    hexcode :NotThere                       // ioctl
    hexcode :Gate.Remove
    hexcode :Gate.MakeDir
    hexcode :Gate.RemoveDir
    hexcode :Gate.OpenDir
    hexcode :Gate.Close.File                // dclose
    hexcode :Gate.ReadDir
    hexcode :Gate.GetStat
    hexcode :Gate.SetStat
    hexcode :Gate.Rename
    hexcode :Gate.ChangeDir
    hexcode :Gate.Sync
    hexcode :Gate.Mount
    hexcode :Gate.Unmount
    hexcode :Gate.Seek64
    hexcode :Gate.Control                   // devctl
    hexcode :Gate.MakeLink
    hexcode :Gate.ReadLink
    hexcode :Gate.Command                   // ioctl2


Gate.Format:
    setreg t8, :Format
    beq zero, zero, :Gate
    nop


Gate.Open.File:
    setreg t8, :Open.File
    beq zero, zero, :Gate
    nop


Gate.Close.File:
    setreg t8, :Close.File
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


Gate.MakeDir:
    setreg t8, :MakeDir
    beq zero, zero, :Gate
    nop


Gate.RemoveDir:
    setreg t8, :RemoveDir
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


Gate.SetStat:
    setreg t8, :SetStat
    beq zero, zero, :Gate
    nop


Gate.Rename:
    setreg t8, :Rename
    beq zero, zero, :Gate
    nop


Gate.ChangeDir:
    setreg t8, :ChangeDir
    beq zero, zero, :Gate
    nop


Gate.Sync:
    setreg t8, :Sync
    beq zero, zero, :Gate
    nop


Gate.Mount:
    setreg t8, :Mount
    beq zero, zero, :Gate
    nop


Gate.Unmount:
    setreg t8, :Unmount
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


Gate.MakeLink:
    setreg t8, :MakeLink
    beq zero, zero, :Gate
    nop


Gate.ReadLink:
    setreg t8, :ReadLink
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
// The partition
//==============================================================================

//------------------------------------------------------------------------------
// Load, Store(part, sector, memory, sectors): 0 or an error
//------------------------------------------------------------------------------
Load:
    beq zero, zero, :Io
    addu t8, zero, zero


//------------------------------------------------------------------------------
Store:
    addiu t8, zero, 1

Io:
    addiu sp, sp, -$38
    sw ra, $30(sp)
    sw a0, $18(sp)
    sw a1, $1c(sp)
    sw a3, $20(sp)
    sw t8, $24(sp)
    sw a2, $28(sp)
    sw zero, $10(sp)
    sw zero, $14(sp)
    setreg t0, :This
    lw t0, $0(t0)
    lw a0, :Mount.File(t0)
    addiu a0, a0, -1
    addiu a1, zero, $6832
    addiu a2, sp, $18
    jal :Ioctl2
    addiu a3, zero, 20

    beq v0, zero, :Io.end
    nop

    jal :HddCommand                         // it is noted that this partition has an error
    addiu a1, zero, $6834

    addiu v0, zero, :Error.Io

    Io.end:
        lw ra, $30(sp)
        jr ra
        addiu sp, sp, $38


//------------------------------------------------------------------------------
Flush:                                      // the disk writes what it still holds
    addiu a1, zero, $6804


//------------------------------------------------------------------------------
HddCommand:                                 // a1 without data
    addiu sp, sp, -$20
    sw ra, $18(sp)
    sw zero, $10(sp)
    sw zero, $14(sp)
    setreg t0, :This
    lw t0, $0(t0)
    lw a0, :Mount.File(t0)
    addiu a0, a0, -1
    addu a2, zero, zero
    jal :Ioctl2
    addu a3, zero, zero

    lw ra, $18(sp)
    jr ra
    addiu sp, sp, $20


//------------------------------------------------------------------------------
fnc ZonesOf(EE a0) \s0                                  // of a part of the mounted partition
{
    setreg s0, :This
    lw s0, $0(s0)
    lw t0, :Mount.SizePart(s0)
    lw v0, :Mount.Size(s0)
    if (v0 != zero)
    {
        if (t0 == a0)
        {
            return v0
        }
    }

    sw a0, :Mount.SizePart(s0)
    addiu sp, sp, -$20
    sw a0, $18(sp)
    sw zero, $10(sp)
    sw zero, $14(sp)
    lw a0, :Mount.File(s0)
    addiu a0, a0, -1
    addiu a1, zero, $6833
    addiu a2, sp, $18
    jal :Ioctl2
    addiu a3, zero, 4

    addiu sp, sp, $20
    lw t0, :Mount.Shift(s0)
    addiu t0, t0, -9
    srlv v0, v0, t0
    sw v0, :Mount.Size(s0)
}


//==============================================================================
// Blocks in memory
//==============================================================================

//------------------------------------------------------------------------------
// FindBuffer(part, sector): v0 = the one that has it and v1 = 1, or one to use and v1 = 0
//------------------------------------------------------------------------------
fnc FindBuffer(EE a0, EE a1)
{
    setreg t9, :This
    lw t9, $0(t9)
    setreg t0, :Buffers
    lw t0, $0(t0)
    setreg t1, :MaxBlocks
    lw t1, $0(t1)
    addu v0, zero, zero                     // the one that was not used for the longest time
    addiu t2, zero, -1

    FindBuffer.look:
        lw t3, :Buf.Sector(t0)
        bne t3, a1, :FindBuffer.other
        lw t3, :Buf.Part(t0)

        bne t3, a0, :FindBuffer.other
        lw t3, :Buf.Mount(t0)

        beq t3, t9, :FindBuffer.found
        nop

    FindBuffer.other:
        lw t3, :Buf.Changed(t0)
        bne t3, zero, :FindBuffer.next
        lw t3, :Buf.Age(t0)

        sltu t4, t3, t2
        beq t4, zero, :FindBuffer.next
        nop

        addu t2, t3, zero
        addu v0, t0, zero

    FindBuffer.next:
        addiu t1, t1, -1
        bne t1, zero, :FindBuffer.look
        addiu t0, t0, :Buf.Bytes

        sw zero, :Buf.Mount(v0)
        sw zero, :Buf.Node(v0)
        sw a0, :Buf.Part(v0)
        sw a1, :Buf.Sector(v0)
        beq zero, zero, :FindBuffer.age
        addu v1, zero, zero

    FindBuffer.found:
        addu v0, t0, zero
        addiu v1, zero, 1

    FindBuffer.age:
        setreg t0, :Age
        lw t1, $0(t0)
        addiu t1, t1, 1
        sw t1, $0(t0)
        sw t1, :Buf.Age(v0)
}


//------------------------------------------------------------------------------
fnc Block(EE a0, EE a1) \s0,s1,s2                       // part, sector: memory or an error
{
    s1 = a0
    s2 = a1
    call FindBuffer(a0, a1)
    addu s0, v0, zero
    if (v1 == zero)
    {
        addu a0, s1, zero
        addu a1, s2, zero
        lw a2, :Buf.Data(s0)
        jal :Load
        addiu a3, zero, 2

        if (v0 != zero)
        {
            return :Error.Io
        }

        setreg t0, :This
        lw t0, $0(t0)
        sw t0, :Buf.Mount(s0)
    }

    addu v1, s0, zero
    lw v0, :Buf.Data(s0)
}


//------------------------------------------------------------------------------
fnc NewBlock(EE a0, EE a1) \s0                          // the same, empty and to be written
{
    call FindBuffer(a0, a1)
    addu s0, v0, zero
    setreg t0, :This
    lw t0, $0(t0)
    sw t0, :Buf.Mount(s0)
    addiu t0, zero, 1
    sw t0, :Buf.Changed(s0)
    sw zero, :Buf.Node(s0)
    lw a0, :Buf.Data(s0)
    addu a1, zero, zero
    jal :FillMemory
    addiu a2, zero, 1024

    addu v1, s0, zero
    lw v0, :Buf.Data(s0)
}


//------------------------------------------------------------------------------
fnc Node(EE a0, EE a1) \s0,s1                           // like Block, for an inode or a segment
{
    call Block(a0, a1)
    if (v0 < 0)
    {
        return v0
    }

    s0 = v0
    s1 = v1
    lw t0, :Buf.Node(s1)
    if (t0 == zero)
    {
        lw t0, :Node.Magic(s0)
        addiu t1, zero, $44                 // "SEGD" or "SEGI"
        andi t2, t0, $ff
        beq t2, t1, :Node.magic
        addiu t1, zero, $49

        bne t2, t1, :Node.bad
        nop

    Node.magic:
        srl t0, t0, 8
        if (t0 != $00534547)
        {
            beq zero, zero, :Node.bad
            nop
        }

        addu a0, s0, zero
        jal :Sum
        nop

        lw t0, $0(s0)
        bne t0, v0, :Node.bad
        addiu t0, zero, 1

        sw t0, :Buf.Node(s1)
    }

    addu v0, s0, zero
    beq zero, zero, :Node.end
    addu v1, s1, zero

    Node.bad:
        addiu v0, zero, :Error.Io

    Node.end:
        nop
}


//------------------------------------------------------------------------------
Touch:                                      // the block at a0 has changed. Changes t0 and t1.
    setreg t0, :Blocks
    lw t0, $0(t0)
    subu t0, a0, t0
    srl t0, t0, 10
    sll t0, t0, 5
    setreg t1, :Buffers
    lw t1, $0(t1)
    addu t0, t0, t1
    addiu t1, zero, 1
    jr ra
    sw t1, :Buf.Changed(t0)


//------------------------------------------------------------------------------
Sum:                                        // of the words of a block after the first
    addu v0, zero, zero
    addiu t0, a0, 4
    addiu t1, a0, 1024

    Sum.next:
        lw t2, $0(t0)
        addiu t0, t0, 4
        bne t0, t1, :Sum.next
        addu v0, v0, t2

        jr ra
        nop


//------------------------------------------------------------------------------
// Forget(part, sector, sectors): blocks there are not needed any more, changed or not.
// With a0 = -1 all of the mounted partition.
//------------------------------------------------------------------------------
fnc Forget(EE a0, EE a1, EE a2)
{
    setreg t9, :This
    lw t9, $0(t9)
    setreg t0, :Buffers
    lw t0, $0(t0)
    setreg t1, :MaxBlocks
    lw t1, $0(t1)
    addiu t4, zero, -1

    Forget.next:
        lw t2, :Buf.Mount(t0)
        bne t2, t9, :Forget.skip
        nop

        beq a0, t4, :Forget.this
        lw t2, :Buf.Part(t0)

        bne t2, a0, :Forget.skip
        lw t2, :Buf.Sector(t0)

        subu t2, t2, a1
        sltu t2, t2, a2
        beq t2, zero, :Forget.skip
        nop

    Forget.this:
        sw zero, :Buf.Mount(t0)
        sw zero, :Buf.Changed(t0)
        sw zero, :Buf.Age(t0)

    Forget.skip:
        addiu t1, t1, -1
        bne t1, zero, :Forget.next
        addiu t0, t0, :Buf.Bytes
}


//------------------------------------------------------------------------------
// Writes every changed block of the mounted partition, all or none: 0 or Error.Io
//------------------------------------------------------------------------------
fnc Commit(void) \s0,s1,s2,s3
{
    setreg s3, :Work
    lw s3, $0(s3)
    addu a0, s3, zero
    addu a1, zero, zero
    jal :FillMemory
    addiu a2, zero, 1024

    setreg t0, $5046534c                    // "PFSL"
    sw t0, $0(s3)
    addu s2, zero, zero
    setreg s0, :Buffers
    lw s0, $0(s0)
    setreg s1, :MaxBlocks
    lw s1, $0(s1)

    Commit.copy:
        jal :IsChanged
        nop

        beq v0, zero, :Commit.copied
        nop

        lw a0, :Buf.Data(s0)
        lw t0, :Buf.Node(s0)
        if (t0 != zero)
        {
            jal :Sum
            nop

            sw v0, $0(a0)
        }

        sll t0, s2, 3
        addu t0, t0, s3
        lw t1, :Buf.Sector(s0)
        sw t1, $8(t0)
        lw t1, :Buf.Part(s0)
        sh t1, $c(t0)
        addiu s2, s2, 1
        sll t1, s2, 1
        sh t1, $e(t0)
        addu a2, a0, zero
        setreg t0, :This
        lw t0, $0(t0)
        lw a0, :Mount.LogPart(t0)
        lw a1, :Mount.Log(t0)
        addu a1, a1, t1
        jal :Store
        addiu a3, zero, 2

        bne v0, zero, :Commit.failed
        nop

    Commit.copied:
        addiu s1, s1, -1
        bne s1, zero, :Commit.copy
        addiu s0, s0, :Buf.Bytes

        beq s2, zero, :Commit.end
        addu v0, zero, zero

        jal :Flush
        nop

        bne v0, zero, :Commit.failed
        nop

        sh s2, $4(s3)
        addiu t0, s3, 8
        addiu t1, s3, 1024
        addu t2, zero, zero

    Commit.sum:
        lw t3, $0(t0)
        addiu t0, t0, 4
        bne t0, t1, :Commit.sum
        addu t2, t2, t3

        sh t2, $6(s3)
        jal :WriteLog                       // from here on the change is valid
        nop

        bne v0, zero, :Commit.failed
        nop

        setreg s0, :Buffers
        lw s0, $0(s0)
        setreg s1, :MaxBlocks
        lw s1, $0(s1)

    Commit.write:
        jal :IsChanged
        nop

        beq v0, zero, :Commit.written
        nop

        lw a0, :Buf.Part(s0)
        lw a1, :Buf.Sector(s0)
        lw a2, :Buf.Data(s0)
        jal :Store
        addiu a3, zero, 2

        bne v0, zero, :Commit.failed
        nop

        sw zero, :Buf.Changed(s0)

    Commit.written:
        addiu s1, s1, -1
        bne s1, zero, :Commit.write
        addiu s0, s0, :Buf.Bytes

        jal :Flush
        nop

        bne v0, zero, :Commit.failed
        nop

        sw zero, $4(s3)
        jal :WriteLog
        nop

        beq v0, zero, :Commit.end
        nop

    Commit.failed:
        addiu v0, zero, :Error.Io
        jal :Cancel
        nop

    Commit.end:
        nop
}


//------------------------------------------------------------------------------
IsChanged:                                  // the buffer s0, of the mounted partition: v0
    lw v0, :Buf.Changed(s0)
    beq v0, zero, :IsChanged.end
    nop

    setreg t0, :This
    lw t0, $0(t0)
    lw t1, :Buf.Mount(s0)
    beq t0, t1, :IsChanged.end
    nop

    addu v0, zero, zero

    IsChanged.end:
        jr ra
        nop


//------------------------------------------------------------------------------
fnc WriteLog(void)                                      // the first block of the log, from Work
{
    setreg a2, :Work
    lw a2, $0(a2)
    setreg t0, :This
    lw t0, $0(t0)
    lw a0, :Mount.LogPart(t0)
    lw a1, :Mount.Log(t0)
    jal :Store
    addiu a3, zero, 2

    if (v0 == zero)
    {
        jal :Flush
        nop
    }
}


//------------------------------------------------------------------------------
// Makes sure that the next change finds enough blocks. Between two changes only.
//------------------------------------------------------------------------------
fnc Spare(void)
{
    setreg t0, :Buffers
    lw t0, $0(t0)
    setreg t1, :MaxBlocks
    lw t1, $0(t1)
    addiu t2, zero, 14                      // one change needs less

    Spare.next:
        lw t3, :Buf.Changed(t0)
        bne t3, zero, :Spare.changed
        nop

        addiu t2, t2, -1

    Spare.changed:
        addiu t1, t1, -1
        bne t1, zero, :Spare.next
        addiu t0, t0, :Buf.Bytes

        blez t2, :Spare.end
        addu v0, zero, zero

        call CommitAll()

    Spare.end:
        nop
}


//------------------------------------------------------------------------------
fnc CommitAll(void) \s0,s1,s2,s3                        // of every mounted partition
{
    setreg t0, :This
    lw s2, $0(t0)
    setreg t0, :Mounts
    lw s0, $0(t0)
    setreg t0, :MaxMounts
    lw s1, $0(t0)
    addu s3, zero, zero

    CommitAll.next:
        lw t0, :Mount.File(s0)
        beq t0, zero, :CommitAll.skip
        nop

        setreg t0, :This
        sw s0, $0(t0)
        call Commit()
        bne s0, s2, :CommitAll.skip
        nop

        addu s3, v0, zero

    CommitAll.skip:
        addiu s1, s1, -1
        bne s1, zero, :CommitAll.next
        addiu s0, s0, :Mount.Bytes

        setreg t0, :This
        sw s2, $0(t0)
        addu v0, s3, zero
}


//==============================================================================
// Zones
//==============================================================================

//------------------------------------------------------------------------------
// MapBlock(part, zone): the block of the bitmap that knows it. t9 = bit in it
//------------------------------------------------------------------------------
fnc MapBlock(EE a0, EE a1) \s0
{
    andi s0, a1, 8191
    setreg t0, :This
    lw t0, $0(t0)
    lw t1, :Mount.Scale(t0)
    srl t2, a1, 13
    sll t2, t2, 1
    addu a1, t1, t2                         // zone 0 of a part holds its header
    if (a0 == zero)
    {
        addiu a1, a1, :Super                // in the first part the super block comes before
    }

    call Block(a0, a1)
    addu t9, s0, zero
}


//------------------------------------------------------------------------------
// TakeZones(part, zone, most): takes free zones that follow each other from this one on.
// How many it were, or an error
//------------------------------------------------------------------------------
fnc TakeZones(EE a0, EE a1, EE a2) \s0,s1,s2
{
    s0 = a0
    s1 = a1
    s2 = a2
    call ZonesOf(a0)
    sltu t0, s1, v0
    if (t0 == zero)
    {
        return 0
    }

    subu t0, v0, s1
    sltu t1, t0, s2
    if (t1 != zero)
    {
        addu s2, t0, zero
    }

    call MapBlock(s0, s1)
    if (v0 < 0)
    {
        return v0
    }

    addu a0, v0, zero
    addiu t0, zero, 8192                    // no further than this block
    subu t0, t0, t9
    sltu t1, t0, s2
    if (t1 != zero)
    {
        addu s2, t0, zero
    }

    addu v0, zero, zero

    TakeZones.next:
        beq v0, s2, :TakeZones.end
        srl t0, t9, 5

        sll t0, t0, 2
        addu t0, t0, a0
        lw t1, $0(t0)
        addiu t2, zero, 1
        sllv t2, t2, t9
        and t3, t1, t2
        bne t3, zero, :TakeZones.end
        or t1, t1, t2

        sw t1, $0(t0)
        addiu t9, t9, 1
        beq zero, zero, :TakeZones.next
        addiu v0, v0, 1

    TakeZones.end:
        if (v0 != zero)
        {
            jal :Touch
            nop

            setreg t0, :This
            lw t0, $0(t0)
            sw s0, :Mount.NewPart(t0)
            addu t1, s1, v0
            sw t1, :Mount.New(t0)
            lw t1, :Mount.Free(t0)
            if (t1 != -1)
            {
                subu t1, t1, v0
                sw t1, :Mount.Free(t0)
            }
        }
}


//------------------------------------------------------------------------------
fnc FreeZones(EE a0, EE a1, EE a2) \s0,s1,s2            // part, zone, zones: 0 or an error
{
    s0 = a0
    s1 = a1
    s2 = a2
    setreg t0, :This
    lw t0, $0(t0)
    lw t1, :Mount.NewPart(t0)
    lw t2, :Mount.New(t0)
    sltu t2, a1, t2                         // the next search starts here
    if (t1 == a0)
    {
        if (t2 != zero)
        {
            sw a1, :Mount.New(t0)
        }
    }

    lw t1, :Mount.Free(t0)
    if (t1 != -1)
    {
        addu t1, t1, a2
        sw t1, :Mount.Free(t0)
    }

    setreg t2, :Partial.Sector
    addiu t1, zero, -1
    sw t1, $0(t2)
    lw t2, :Mount.Scale(t0)
    multu a1, t2
    mflo a1
    multu a2, t2
    mflo a2
    call Forget(a0, a1, a2)

    FreeZones.block:
        beq s2, zero, :FreeZones.end
        addu v0, zero, zero

        call MapBlock(s0, s1)
        blez v0, :FreeZones.end
        nop

        addu a0, v0, zero
        jal :Touch
        nop

    FreeZones.next:
        srl t0, t9, 5
        sll t0, t0, 2
        addu t0, t0, a0
        lw t1, $0(t0)
        addiu t2, zero, 1
        sllv t2, t2, t9
        nor t2, t2, zero
        and t1, t1, t2
        sw t1, $0(t0)
        addiu s1, s1, 1
        addiu s2, s2, -1
        beq s2, zero, :FreeZones.end
        addu v0, zero, zero

        addiu t9, t9, 1
        sltiu t0, t9, 8192
        bne t0, zero, :FreeZones.next
        nop

        beq zero, zero, :FreeZones.block
        nop

    FreeZones.end:
        nop
}


//------------------------------------------------------------------------------
// The next free zone after the last one that was taken: v0 = 1 with Found, 0 = full
//------------------------------------------------------------------------------
fnc FindZone(void) \s0,s1,s2,s3,s4
{
    setreg s4, :This
    lw s4, $0(s4)
    lw s0, :Mount.NewPart(s4)
    lw s1, :Mount.New(s4)
    addu s3, zero, zero                     // second time from the start

    FindZone.part:
        call ZonesOf(s0)
        s2 = v0

    FindZone.block:
        sltu t0, s1, s2
        beq t0, zero, :FindZone.nextpart
        nop

        call MapBlock(s0, s1)
        bltz v0, :FindZone.end
        nop

    FindZone.next:
        srl t0, t9, 5
        sll t0, t0, 2
        addu t0, t0, v0
        lw t1, $0(t0)
        addiu t2, zero, -1
        bne t1, t2, :FindZone.word
        andi t2, t9, 31

        addiu t3, zero, 32                  // all 32 are taken
        subu t3, t3, t2
        beq zero, zero, :FindZone.step
        nop

    FindZone.word:
        srlv t1, t1, t2
        andi t1, t1, 1
        beq t1, zero, :FindZone.found
        addiu t3, zero, 1

    FindZone.step:
        addu s1, s1, t3
        addu t9, t9, t3
        sltu t0, s1, s2
        beq t0, zero, :FindZone.nextpart
        sltiu t0, t9, 8192

        bne t0, zero, :FindZone.next
        nop

        beq zero, zero, :FindZone.block
        nop

    FindZone.nextpart:
        addiu s0, s0, 1
        addu s1, zero, zero
        lw t0, :Mount.Subs(s4)
        sltu t0, t0, s0
        beq t0, zero, :FindZone.part
        nop

        bne s3, zero, :FindZone.end
        addu v0, zero, zero

        addu s0, zero, zero
        beq zero, zero, :FindZone.part
        addiu s3, zero, 1

    FindZone.found:
        sltu t0, s1, s2
        beq t0, zero, :FindZone.nextpart
        nop

        setreg t0, :Found.Part
        sw s0, $0(t0)
        setreg t0, :Found.Zone
        sw s1, $0(t0)
        addiu v0, zero, 1

    FindZone.end:
        nop
}


//------------------------------------------------------------------------------
fnc CountFree(void) \s0,s1,s2,s3,s4                     // free zones of the mounted partition
{
    setreg s3, :This
    lw s3, $0(s3)
    lw v0, :Mount.Free(s3)
    addiu t0, zero, -1
    bne v0, t0, :CountFree.end
    addu s0, zero, zero

    addu s2, zero, zero

    CountFree.part:
        addu s1, zero, zero

    CountFree.block:
        call ZonesOf(s0)
        sltu t0, s1, v0
        beq t0, zero, :CountFree.nextpart
        nop

        subu s4, v0, s1
        sltiu t0, s4, 8192
        bne t0, zero, :CountFree.zones
        nop

        addiu s4, zero, 8192

    CountFree.zones:
        call MapBlock(s0, s1)
        bltz v0, :CountFree.end
        srl t0, s4, 3

        addu t0, t0, v0

    CountFree.word:
        lw t1, $0(v0)
        addiu v0, v0, 4
        nor t1, t1, zero
        beq t1, zero, :CountFree.skip
        nop

    CountFree.bit:
        addiu t2, t1, -1
        and t1, t1, t2
        bne t1, zero, :CountFree.bit
        addiu s2, s2, 1

    CountFree.skip:
        bne v0, t0, :CountFree.word
        nop

        beq zero, zero, :CountFree.block
        addiu s1, s1, 8192

    CountFree.nextpart:
        addiu s0, s0, 1
        lw t0, :Mount.Subs(s3)
        sltu t0, t0, s0
        beq t0, zero, :CountFree.part
        nop

        sw s2, :Mount.Free(s3)
        addu v0, s2, zero

    CountFree.end:
        nop
}


//==============================================================================
// Zones of a file
//==============================================================================

//------------------------------------------------------------------------------
ResetCursor:                                // a0 with its inode set: at the start of the file
    lw t0, :Cur.Part(a0)
    lw t1, :Cur.Sector(a0)
    sw t0, :Cur.SegPart(a0)
    sw t1, :Cur.Segment(a0)
    addiu t0, zero, 1
    sw t0, :Cur.Index(a0)
    sw t0, :Cur.Number(a0)
    jr ra
    sw zero, :Cur.Base(a0)


//------------------------------------------------------------------------------
// Map(cursor, zone of the file): v0 = its sector in the part Map.Part and v1 = zones that
// follow each other from there. 0 = the file ends before it, below 0 = an error
//------------------------------------------------------------------------------
fnc Map(EE a0, EE a1) \s0,s1,s2,s3
{
    s0 = a0
    s1 = a1
    lw t0, :Cur.Base(s0)
    sltu t0, s1, t0
    if (t0 != zero)
    {
        jal :ResetCursor
        nop
    }

    lw a0, :Cur.Part(s0)
    lw a1, :Cur.Sector(s0)
    call Node(a0, a1)
    if (v0 < 0)
    {
        return v0
    }

    lw s2, :Node.Entries(v0)

    Map.next:
        lw t0, :Cur.Number(s0)
        sltu t0, t0, s2
        if (t0 == zero)
        {
            return 0
        }

        lw a0, :Cur.SegPart(s0)
        lw a1, :Cur.Segment(s0)
        call Node(a0, a1)
        if (v0 < 0)
        {
            return v0
        }

        lw t0, :Cur.Index(s0)
        lbu t1, :Node.Magic(v0)
        addiu t2, zero, :First.Max
        addiu t3, zero, $44
        beq t1, t3, :Map.max
        nop

        addiu t2, zero, :Segment.Max

    Map.max:
        beq t0, t2, :Map.segment
        sll t1, t0, 3

        addu t1, t1, v0
        lw t2, $28(t1)                      // zone
        lhu t3, $2c(t1)                     // part
        lhu t4, $2e(t1)                     // zones
        lw t5, :Cur.Base(s0)
        addu t6, t5, t4
        sltu t7, s1, t6
        bne t7, zero, :Map.found
        lw t7, :Cur.Number(s0)

        addiu t7, t7, 1                     // stays at the last one: it may grow
        bne t7, s2, :Map.step
        nop

        return 0

    Map.step:
        sw t7, :Cur.Number(s0)
        sw t6, :Cur.Base(s0)
        addiu t0, t0, 1
        beq zero, zero, :Map.next
        sw t0, :Cur.Index(s0)

    Map.segment:
        lw t0, :Node.Next(v0)
        lhu t1, $14(v0)
        if (t0 == zero)
        {
            return :Error.Io
        }

        jal :Scale
        nop

        sw t0, :Cur.Segment(s0)
        sw t1, :Cur.SegPart(s0)
        addiu t0, zero, 1
        sw t0, :Cur.Index(s0)
        lw t0, :Cur.Number(s0)
        addiu t0, t0, 1
        beq zero, zero, :Map.next
        sw t0, :Cur.Number(s0)

    Map.found:
        setreg t0, :Map.Part
        sw t3, $0(t0)
        subu t0, s1, t5
        subu v1, t4, t0
        addu t0, t2, t0
        jal :Scale
        nop

        addu v0, t0, zero
}


//------------------------------------------------------------------------------
Scale:                                      // t0 = zone to t0 = sector. Changes t8.
    setreg t8, :This
    lw t8, $0(t8)
    lw t8, :Mount.Scale(t8)
    multu t0, t8
    jr ra
    mflo t0


//------------------------------------------------------------------------------
// Extend(part, sector of the inode, zones): gives a file more zones, at most these. How
// many, or an error
//------------------------------------------------------------------------------
fnc Extend(EE a0, EE a1, EE a2) \s0,s1,s2,s3,s4
{
    s0 = a0
    s1 = a1
    s2 = a2
    call Last(s0, s1)
    if (v0 < 0)
    {
        return v0
    }

    sltiu t0, v1, 2
    bne t0, zero, :Extend.new
    sll t0, v1, 3

    addu t0, t0, v0                         // right after the last piece?
    lw t1, $20(t0)
    lhu a0, $24(t0)
    lhu t2, $26(t0)
    addu a1, t1, t2
    setreg t3, 65534
    subu t3, t3, t2
    sltu t4, t3, s2
    addu a2, s2, zero
    beq t4, zero, :Extend.fits
    nop

    addu a2, t3, zero
    blez a2, :Extend.new
    nop

    Extend.fits:
        call TakeZones(a0, a1, a2)
        if (v0 < 0)
        {
            return v0
        }

        beq v0, zero, :Extend.new
        s4 = v0

        call Last(s0, s1)
        if (v0 < 0)
        {
            return v0
        }

        sll t0, v1, 3
        addu t0, t0, v0
        lhu t1, $26(t0)
        addu t1, t1, s4
        sh t1, $26(t0)
        addu a0, v0, zero
        jal :Touch
        nop

        beq zero, zero, :Extend.count
        addu a2, zero, zero

    Extend.new:
        call Last(s0, s1)
        if (v0 < 0)
        {
            return v0
        }

        lbu t0, :Node.Magic(v0)
        addiu t1, zero, :First.Max
        addiu t2, zero, $44
        beq t0, t2, :Extend.max
        nop

        addiu t1, zero, :Segment.Max

    Extend.max:
        bne v1, t1, :Extend.find
        nop

        call AddSegment(s0, s1)
        if (v0 < 0)
        {
            return v0
        }

    Extend.find:
        call FindZone()
        if (v0 < 0)
        {
            return v0
        }

        if (v0 == zero)
        {
            return :Error.Space
        }

        setreg t0, :Found.Part
        lw a0, $0(t0)
        setreg t0, :Found.Zone
        lw a1, $0(t0)
        setreg t0, 65534
        addu a2, s2, zero
        sltu t1, t0, a2
        if (t1 != zero)
        {
            addu a2, t0, zero
        }

        call TakeZones(a0, a1, a2)
        if (v0 < 0)
        {
            return v0
        }

        s4 = v0
        call Last(s0, s1)
        if (v0 < 0)
        {
            return v0
        }

        sll t0, v1, 3
        addu t0, t0, v0
        setreg t1, :Found.Zone
        lw t1, $0(t1)
        sw t1, $28(t0)
        setreg t1, :Found.Part
        lw t1, $0(t1)
        sh t1, $2c(t0)
        sh s4, $2e(t0)
        addu a0, v0, zero
        jal :Touch
        nop

        addiu a2, zero, 1

    Extend.count:
        addu s3, a2, zero
        call Node(s0, s1)
        if (v0 < 0)
        {
            return v0
        }

        lw t0, :Node.Zones(v0)
        addu t0, t0, s4
        sw t0, :Node.Zones(v0)
        lw t0, :Node.Entries(v0)
        addu t0, t0, s3
        sw t0, :Node.Entries(v0)
        addu a0, v0, zero
        jal :Touch
        nop

        addu v0, s4, zero
}


//------------------------------------------------------------------------------
// Last(part, sector of the inode): v0 = its last segment, v1 = entries there
//------------------------------------------------------------------------------
fnc Last(EE a0, EE a1) \s0
{
    call Node(a0, a1)
    if (v0 < 0)
    {
        return v0
    }

    lw s0, :Node.Entries(v0)
    sltiu t0, s0, 115
    if (t0 == zero)
    {
        lw t0, :Node.Last(v0)
        lhu a0, $1c(v0)
        jal :Scale
        nop

        addu a1, t0, zero
        call Node(a0, a1)
        addiu t0, s0, -115                  // 114, then 123 in each
        addiu t1, zero, :Segment.Max
        divu t0, t1
        mfhi s0
        addiu s0, s0, 1
    }

    addu v1, s0, zero
}


//------------------------------------------------------------------------------
fnc AddSegment(EE a0, EE a1) \s0,s1,s2,s3,s4            // to an inode: 0 or an error
{
    s0 = a0
    s1 = a1
    call FindZone()
    if (v0 < 0)
    {
        return v0
    }

    if (v0 == zero)
    {
        return :Error.Space
    }

    setreg t0, :Found.Part
    lw s2, $0(t0)
    setreg t0, :Found.Zone
    lw s3, $0(t0)
    addiu a2, zero, 1
    call TakeZones(s2, s3, a2)
    if (v0 < 0)
    {
        return v0
    }

    call Last(s0, s1)
    if (v0 < 0)
    {
        return v0
    }

    s4 = v0
    addu t0, s3, zero
    jal :Scale
    nop

    addu a1, t0, zero
    call NewBlock(s2, a1)
    addiu t0, zero, 1
    sw t0, :Buf.Node(v1)
    setreg t0, $53454749                    // "SEGI"
    sw t0, :Node.Magic(v0)
    lw t0, :Node.Self(s4)                   // the inode is the same for every segment
    lw t1, $c(s4)
    sw t0, :Node.Self(v0)
    sw t1, $c(v0)
    lw t0, :Node.Data(s4)
    lw t1, $2c(s4)
    sw t0, :Node.Last(v0)
    sw t1, $1c(v0)
    sw s3, :Node.Data(v0)
    sh s2, $2c(v0)
    addiu t0, zero, 1
    sh t0, $2e(v0)
    sw s3, :Node.Next(s4)
    sh s2, $14(s4)
    sh t0, $16(s4)
    addu a0, s4, zero
    jal :Touch
    nop

    call Node(s0, s1)
    if (v0 < 0)
    {
        return v0
    }

    sw s3, :Node.Last(v0)
    sh s2, $1c(v0)
    addiu t0, zero, 1
    sh t0, $1e(v0)
    lw t0, :Node.Zones(v0)
    addiu t0, t0, 1
    sw t0, :Node.Zones(v0)
    lw t0, :Node.Entries(v0)
    addiu t0, t0, 1
    sw t0, :Node.Entries(v0)
    lw t0, :Node.Segments(v0)
    addiu t0, t0, 1
    sw t0, :Node.Segments(v0)
    addu a0, v0, zero
    jal :Touch
    nop

    return 0
}


//------------------------------------------------------------------------------
// Empty(part, sector of the inode, 1 = the inode too): gives its zones back. The inode is
// empty before the first one is free: they may need several changes.
//------------------------------------------------------------------------------
fnc Empty(EE a0, EE a1, EE a2) \s0,s1,s2,s3
{
    s0 = a2
    addiu sp, sp, -$20
    sw a0, $18(sp)
    sw a1, $1c(sp)
    call Node(a0, a1)
    lw a0, $18(sp)
    lw a1, $1c(sp)
    addiu sp, sp, $20
    if (v0 < 0)
    {
        return v0
    }

    s1 = v0
    lw s2, :Node.Entries(s1)
    call CopyNode(s1)
    if (s0 == zero)
    {
        addiu a0, s1, $30
        addu a1, zero, zero
        jal :FillMemory
        addiu a2, zero, $388

        sw zero, :Node.Next(s1)
        sw zero, $14(s1)
        lw t0, :Node.Self(s1)
        lw t1, $c(s1)
        sw t0, :Node.Last(s1)
        sw t1, $1c(s1)
        sw zero, :Node.Size(s1)
        sw zero, :Node.SizeHigh(s1)
        addiu t0, zero, 1
        sw t0, :Node.Zones(s1)
        sw t0, :Node.Entries(s1)
        sw t0, :Node.Segments(s1)
        addu a0, s1, zero
        jal :Touch
        nop
    }

    setreg s3, :Work
    lw s3, $0(s3)
    addiu s3, s3, 1024                      // the copy
    addiu s1, zero, 1
    if (s0 != zero)
    {
        addu s1, zero, zero                 // entry 0 is the inode itself
    }

    Empty.next:
        lbu t0, :Node.Magic(s3)
        addiu t1, zero, :First.Max
        addiu t2, zero, $44
        beq t0, t2, :Empty.max
        nop

        addiu t1, zero, :Segment.Max

    Empty.max:
        beq s1, t1, :Empty.segment
        nop

        sltu t0, s1, s2
        beq t0, zero, :Empty.end
        addu v0, zero, zero

        sll t0, s1, 3
        addu t0, t0, s3
        lw a1, $28(t0)
        lhu a0, $2c(t0)
        lhu a2, $2e(t0)
        call FreeZones(a0, a1, a2)
        bne v0, zero, :Empty.end
        nop

        call Spare()
        bne v0, zero, :Empty.end
        nop

        beq zero, zero, :Empty.next
        addiu s1, s1, 1

    Empty.segment:
        subu s2, s2, t1                     // entries of the others
        beq s2, zero, :Empty.end
        addu v0, zero, zero

        lw t0, :Node.Next(s3)
        lhu a0, $14(s3)
        jal :Scale
        nop

        addu a1, t0, zero
        call Node(a0, a1)
        blez v0, :Empty.end
        nop

        call CopyNode(v0)
        beq zero, zero, :Empty.next
        addu s1, zero, zero

    Empty.end:
        nop
}


//------------------------------------------------------------------------------
fnc CopyNode(EE a0)                                     // to the second KB of Work
{
    addu a1, a0, zero
    setreg a0, :Work
    lw a0, $0(a0)
    addiu a0, a0, 1024
    jal :CopyMemory
    addiu a2, zero, 1024
}


//==============================================================================
// Folders
//==============================================================================

//------------------------------------------------------------------------------
// FolderBlock(offset): the KB of the folder in Folder that has it. t9 = place in it
//------------------------------------------------------------------------------
fnc FolderBlock(EE a0) \s0,s1
{
    s0 = a0
    setreg s1, :This
    lw s1, $0(s1)
    lw t0, :Mount.Shift(s1)
    srlv a1, a0, t0
    setreg a0, :Folder
    call Map(a0, a1)
    if (v0 < 0)
    {
        return v0
    }

    if (v0 == zero)
    {
        return :Error.Io
    }

    lw t0, :Mount.Shift(s1)
    addiu t1, zero, 1
    sllv t1, t1, t0
    addiu t1, t1, -1
    and t1, t1, s0
    srl t1, t1, 10
    sll t1, t1, 1
    addu a1, v0, t1
    setreg t0, :Map.Part
    lw a0, $0(t0)
    call Block(a0, a1)
    andi t9, s0, 1023
}


//------------------------------------------------------------------------------
SetFolder:                                  // Folder = the inode in part a0, sector a1
    setreg t0, :Folder
    sw a0, :Cur.Part(t0)
    sw a1, :Cur.Sector(t0)
    beq zero, zero, :ResetCursor
    addu a0, t0, zero


//------------------------------------------------------------------------------
// Look(name, length): searches Folder. 0: Entry.Part, Entry.Sector (its inode) and
// Entry.Place, Entry.Before (offsets in the folder). -2: Room is a place for the name, or -1
//------------------------------------------------------------------------------
fnc Look(EE a0, EE a1) \s0,s1,s2,s3,s4,s5
{
    s0 = a0
    s1 = a1
    setreg t0, :Room
    addiu t1, zero, -1
    sw t1, $0(t0)
    setreg t0, :Folder
    lw a0, :Cur.Part(t0)
    lw a1, :Cur.Sector(t0)
    call Node(a0, a1)
    if (v0 < 0)
    {
        return v0
    }

    lhu t0, :Node.Mode(v0)
    andi t0, t0, $f000
    if (t0 != $1000)
    {
        return :Error.NoFolder
    }

    lw s2, :Node.Size(v0)
    addu s3, zero, zero                     // offset of 512 bytes

    Look.piece:
        sltu t0, s3, s2
        beq t0, zero, :Look.end
        addiu v0, zero, :Error.NoEntry

        call FolderBlock(s3)
        bltz v0, :Look.end
        addu s4, v0, t9

        addu s5, zero, zero                 // offset there
        addiu t9, zero, -1                  // the one before

    Look.next:
        addu t0, s4, s5
        lhu t1, :Entry.Bytes(t0)
        andi t1, t1, $fff
        andi t2, t1, 3
        bne t2, zero, :Look.bad
        sltiu t2, t1, 8

        bne t2, zero, :Look.bad
        addu t2, s5, t1

        sltiu t2, t2, 513
        beq t2, zero, :Look.bad
        lbu t3, :Entry.Length(t0)

        beq t3, zero, :Look.room
        addu t4, zero, zero                 // bytes that it needs

        addiu t4, t3, 11
        srl t4, t4, 2
        sll t4, t4, 2
        bne t3, s1, :Look.room
        nop

        addu t5, zero, zero                 // the same name?

    Look.letter:
        addu t6, s0, t5
        lbu t6, $0(t6)
        addu t7, t0, t5
        lbu t7, :Entry.Name(t7)
        bne t6, t7, :Look.room
        addiu t5, t5, 1

        bne t5, s1, :Look.letter
        nop

        beq zero, zero, :Look.found
        nop

    Look.room:
        subu t5, t1, t4
        addiu t6, s1, 11
        srl t6, t6, 2
        sll t6, t6, 2
        slt t5, t5, t6
        bne t5, zero, :Look.skip
        nop

        setreg t5, :Room
        lw t6, $0(t5)
        bgez t6, :Look.skip
        nop

        addu t6, s3, s5
        sw t6, $0(t5)

    Look.skip:
        addu t9, s5, zero
        addu s5, s5, t1
        sltiu t2, s5, 512
        bne t2, zero, :Look.next
        nop

        beq zero, zero, :Look.piece
        addiu s3, s3, 512

    Look.found:
        setreg t5, :Entry.Before
        addiu t6, zero, -1
        beq t9, t6, :Look.first
        nop

        addu t6, s3, t9

    Look.first:
        sw t6, $0(t5)
        setreg t5, :Entry.Place
        addu t6, s3, s5
        sw t6, $0(t5)
        lbu t1, :Entry.Part(t0)
        lw t0, $0(t0)
        jal :Scale
        nop

        setreg t5, :Entry.Folder
        setreg t6, :Entry.Sector
        sw t1, $0(t5)
        sw t0, $0(t6)
        beq zero, zero, :Look.end
        addu v0, zero, zero

    Look.bad:
        addiu v0, zero, :Error.Io

    Look.end:
        nop
}


//------------------------------------------------------------------------------
// AddEntry(name, length, zone of the inode, part | kind << 12): right after Look said -2
//------------------------------------------------------------------------------
fnc AddEntry(EE a0, EE a1, EE a2, EE a3) \s0,s1,s2,s3,s4,s5
{
    s0 = a0
    s1 = a1
    s2 = a2
    s3 = a3
    setreg t0, :Room
    lw s4, $0(t0)
    if (s4 >= 0)
    {
        call FolderBlock(s4)
        if (v0 < 0)
        {
            return v0
        }

        addu s5, v0, t9
        addu a0, v0, zero
        jal :Touch
        nop

        lhu t0, :Entry.Bytes(s5)
        lbu t1, :Entry.Length(s5)
        beq t1, zero, :AddEntry.put
        andi t2, t0, $fff

        addiu t3, t1, 11                    // it keeps what it needs
        srl t3, t3, 2
        sll t3, t3, 2
        andi t0, t0, $f000
        or t0, t0, t3
        sh t0, :Entry.Bytes(s5)
        addu s5, s5, t3
        beq zero, zero, :AddEntry.put
        subu t2, t2, t3
    }

    setreg t0, :Folder                      // 512 bytes more
    lw a0, :Cur.Part(t0)
    lw a1, :Cur.Sector(t0)
    call Node(a0, a1)
    if (v0 < 0)
    {
        return v0
    }

    lw s4, :Node.Size(v0)
    setreg t0, :This
    lw t0, $0(t0)
    lw t0, :Mount.Shift(t0)
    lw t1, :Node.Zones(v0)
    lw t2, :Node.Segments(v0)
    subu t1, t1, t2
    sllv t1, t1, t0
    if (t1 == s4)
    {
        setreg t0, :Folder
        lw a0, :Cur.Part(t0)
        lw a1, :Cur.Sector(t0)
        addiu a2, zero, 1
        call Extend(a0, a1, a2)
        if (v0 < 0)
        {
            return v0
        }
    }

    call FolderBlock(s4)
    if (v0 < 0)
    {
        return v0
    }

    addu s5, v0, t9
    andi t0, s4, 1023
    if (t0 == zero)
    {
        addu a0, v0, zero
        addu a1, zero, zero
        jal :FillMemory
        addiu a2, zero, 1024
    }

    addu a0, s5, zero
    jal :Touch
    nop

    setreg t0, :Folder
    lw a0, :Cur.Part(t0)
    lw a1, :Cur.Sector(t0)
    call Node(a0, a1)
    if (v0 < 0)
    {
        return v0
    }

    addiu t0, s4, 512
    sw t0, :Node.Size(v0)
    addu a0, v0, zero
    jal :Touch
    nop

    addiu t2, zero, 512

    AddEntry.put:
        sw s2, $0(s5)
        sb s3, :Entry.Part(s5)
        sb s1, :Entry.Length(s5)
        srl t0, s3, 12
        sll t0, t0, 12
        or t0, t0, t2
        sh t0, :Entry.Bytes(s5)
        addiu a0, s5, :Entry.Name
        addu a1, s0, zero
        jal :CopyMemory
        addu a2, s1, zero

        setreg t0, :Folder
        lw a0, :Cur.Part(t0)
        lw a1, :Cur.Sector(t0)
        call Stamp(a0, a1)
}


//------------------------------------------------------------------------------
fnc DeleteEntry(void) \s0,s1                            // the one that Look found
{
    setreg t0, :Entry.Place
    lw a0, $0(t0)
    call FolderBlock(a0)
    if (v0 < 0)
    {
        return v0
    }

    addu s0, v0, t9
    addu a0, v0, zero
    jal :Touch
    nop

    setreg t0, :Entry.Before
    lw t0, $0(t0)
    if (t0 < 0)
    {
        sw zero, $0(s0)                     // the first of 512 bytes stays without a name
        sb zero, :Entry.Part(s0)
        sb zero, :Entry.Length(s0)
        beq zero, zero, :DeleteEntry.end
        nop
    }

    setreg t1, :Entry.Place
    lw t1, $0(t1)
    subu t1, t1, t0
    subu t1, s0, t1                         // the one before gets its bytes
    lhu t2, :Entry.Bytes(s0)
    lhu t3, :Entry.Bytes(t1)
    andi t2, t2, $fff
    addu t3, t3, t2
    sh t3, :Entry.Bytes(t1)

    DeleteEntry.end:
        setreg t0, :Folder
        lw a0, :Cur.Part(t0)
        lw a1, :Cur.Sector(t0)
        call Stamp(a0, a1)
}


//------------------------------------------------------------------------------
fnc Stamp(EE a0, EE a1) \s0                             // the inode was modified now
{
    call Node(a0, a1)
    if (v0 < 0)
    {
        return v0
    }

    s0 = v0
    call Clock()
    setreg t0, :Time
    lw t1, $0(t0)
    lw t2, $4(t0)
    sw t1, :Node.Modified(s0)
    sw t2, $3d4(s0)
    addu a0, s0, zero
    jal :Touch
    nop

    return 0
}


//------------------------------------------------------------------------------
// Walk(path, 1 = a link at the end counts too): 0 and Entry with the inode; Folder and
// Name are where it is. -2 with Missing = 1 if only the last name does not exist.
//------------------------------------------------------------------------------
fnc Walk(EE a0, EE a1) \s0,s1,s2,s3,s4,s5,s6
{
    s0 = a0
    s1 = a1
    addu s6, zero, zero                     // links
    setreg t0, :Missing
    sw zero, $0(t0)
    setreg t0, :Name.Length
    sw zero, $0(t0)
    setreg t0, :This
    lw t0, $0(t0)
    lbu t1, $0(s0)
    if (t1 == zero)
    {
        return :Error.NoEntry
    }

    lw s2, :Mount.HerePart(t0)
    lw s3, :Mount.Here(t0)

    Walk.start:
        lbu t1, $0(s0)
        addiu t2, zero, 47                  // /
        bne t1, t2, :Walk.name
        nop

        setreg t0, :This
        lw t0, $0(t0)
        lw s2, :Mount.RootPart(t0)
        lw s3, :Mount.Root(t0)

    Walk.name:
        lbu t1, $0(s0)
        addiu t2, zero, 47
        beq t1, t2, :Walk.name
        addiu s0, s0, 1

        addiu s0, s0, -1
        beq t1, zero, :Walk.found
        addu s4, zero, zero                 // letters

    Walk.letter:
        addu t0, s0, s4
        lbu t1, $0(t0)
        beq t1, zero, :Walk.look
        addiu t2, zero, 47

        bne t1, t2, :Walk.letter
        addiu s4, s4, 1

        addiu s4, s4, -1

    Walk.look:
        addu a0, s2, zero
        addu a1, s3, zero
        jal :SetFolder
        nop

        setreg t0, :Name
        sw s0, $0(t0)
        setreg t0, :Name.Length
        addu a1, s4, zero
        slti t1, a1, 256
        bne t1, zero, :Walk.length          // the rest of a longer name does not count
        nop

        addiu a1, zero, 255

    Walk.length:
        sw a1, $0(t0)
        call Look(s0, a1)
        addu s5, v0, zero
        addu s0, s0, s4

    Walk.rest:                              // is it the last one?
        lbu t1, $0(s0)
        addiu t2, zero, 47
        beq t1, t2, :Walk.rest
        addiu s0, s0, 1

        addiu s0, s0, -1
        beq s5, zero, :Walk.there
        nop

        bne t1, zero, :Walk.failed
        slti t0, s6, 256

        beq t0, zero, :Walk.failed          // a link to nowhere
        addiu t0, zero, :Error.NoEntry

        bne s5, t0, :Walk.failed
        nop

        setreg t0, :Missing
        addiu t1, zero, 1
        sw t1, $0(t0)

    Walk.failed:
        return s5

    Walk.there:
        addu s4, t1, zero                   // 0 = the last one
        setreg t0, :Entry.Folder
        lw s2, $0(t0)
        setreg t0, :Entry.Sector
        lw s3, $0(t0)
        call Node(s2, s3)
        if (v0 < 0)
        {
            return v0
        }

        lhu t0, :Node.Mode(v0)
        srl t0, t0, 12
        addiu t1, zero, 4
        bne t0, t1, :Walk.name
        nop

        bne s4, zero, :Walk.link
        nop

        beq s1, zero, :Walk.name
        nop

        ori s6, s6, 256

    Walk.link:                              // go on with its text and the rest
        addiu s6, s6, 1
        andi t0, s6, 255
        if (t0 == 9)
        {
            return :Error.Links
        }

        setreg s5, :Work
        lw s5, $0(s5)
        addiu s5, s5, $800
        andi t0, s6, 1
        sll t0, t0, 10
        addu s5, s5, t0
        addiu t1, v0, $30
        addu t2, s5, zero
        addiu t3, s5, 1022

    Walk.copy:
        lbu t4, $0(t1)
        addiu t1, t1, 1
        sb t4, $0(t2)
        beq t4, zero, :Walk.tail
        nop

        bne t2, t3, :Walk.copy
        addiu t2, t2, 1

        return :Error.LongName

    Walk.tail:
        addiu t4, zero, 47
        sb t4, $0(t2)

    Walk.copytail:
        beq t2, t3, :Walk.long
        addiu t2, t2, 1

        lbu t4, $0(s0)
        addiu s0, s0, 1
        bne t4, zero, :Walk.copytail
        sb t4, $0(t2)

        setreg t0, :Folder                  // it is seen from the folder with the link
        lw s2, :Cur.Part(t0)
        lw s3, :Cur.Sector(t0)
        beq zero, zero, :Walk.start
        addu s0, s5, zero

    Walk.long:
        return :Error.LongName

    Walk.found:
        setreg t0, :Entry.Folder
        sw s2, $0(t0)
        setreg t0, :Entry.Sector
        sw s3, $0(t0)
        addu v0, zero, zero
}


//------------------------------------------------------------------------------
// NewNode(mode): an inode for a new file, in Entry. 0 or an error
//------------------------------------------------------------------------------
fnc NewNode(EE a0) \s0,s1,s2,s3
{
    s0 = a0
    call FindZone()
    if (v0 < 0)
    {
        return v0
    }

    if (v0 == zero)
    {
        return :Error.Space
    }

    setreg t0, :Found.Part
    lw s1, $0(t0)
    setreg t0, :Found.Zone
    lw s2, $0(t0)
    addiu a2, zero, 1
    call TakeZones(s1, s2, a2)
    if (v0 < 0)
    {
        return v0
    }

    setreg t0, :Entry.Folder
    sw s1, $0(t0)
    addu t0, s2, zero
    jal :Scale
    nop

    setreg t1, :Entry.Sector
    sw t0, $0(t1)
    addiu a1, t0, 2                         // the KB after it is for attributes
    call NewBlock(s1, a1)
    addiu t0, zero, 1024
    sh t0, $2(v0)
    setreg t1, :Entry.Sector
    lw a1, $0(t1)
    call NewBlock(s1, a1)
    s3 = v0
    addiu t0, zero, 1
    sw t0, :Buf.Node(v1)
    setreg t0, $53454744                    // "SEGD"
    sw t0, :Node.Magic(s3)
    sw s2, :Node.Self(s3)
    sh s1, $c(s3)
    addiu t0, zero, 1
    sh t0, $e(s3)
    lw t1, $c(s3)
    sw s2, :Node.Last(s3)
    sw t1, $1c(s3)
    sw s2, :Node.Data(s3)
    sw t1, $2c(s3)
    sw t0, :Node.Zones(s3)
    sw t0, :Node.Entries(s3)
    sw t0, :Node.Segments(s3)
    sw s1, $3ec(s3)
    sh s0, :Node.Mode(s3)
    addiu t0, zero, -1
    sw t0, :Node.User(s3)
    srl t0, s0, 12
    addiu t1, zero, :Attr.Closed
    addiu t2, zero, 2
    beq t0, t2, :NewNode.attr
    addiu t2, zero, 1

    addiu t1, zero, $a0
    beq t0, t2, :NewNode.attr
    nop

    addu t1, zero, zero

    NewNode.attr:
        sh t1, :Node.Attr(s3)
        call Clock()
        setreg t0, :Time
        lw t1, $0(t0)
        lw t2, $4(t0)
        sw t1, :Node.Access(s3)
        sw t2, $3c4(s3)
        sw t1, :Node.Created(s3)
        sw t2, $3cc(s3)
        sw t1, :Node.Modified(s3)
        sw t2, $3d4(s3)
        addu v0, zero, zero
}


//------------------------------------------------------------------------------
// Make(mode): what Walk has not found gets an inode and a name. 0 or an error
//------------------------------------------------------------------------------
fnc Make(EE a0) \s0,s1,s2
{
    s0 = a0
    setreg t0, :Folder
    lw s1, :Cur.Part(t0)
    lw s2, :Cur.Sector(t0)
    call NewNode(s0)
    if (v0 != zero)
    {
        return v0
    }

    srl t0, s0, 12
    if (t0 == 1)
    {
        call FillFolder(s1, s2)
        if (v0 != zero)
        {
            jal :Cancel
            nop

            return v0
        }
    }

    setreg t0, :Entry.Folder
    lw a0, $0(t0)
    setreg t0, :Entry.Sector
    lw a1, $0(t0)
    call Node(a0, a1)
    if (v0 < 0)
    {
        return v0
    }

    lw a2, :Node.Self(v0)
    lhu a3, $c(v0)
    srl t0, s0, 12
    sll t0, t0, 12
    or a3, a3, t0
    setreg t0, :Name
    lw a0, $0(t0)
    setreg t0, :Name.Length
    lw a1, $0(t0)
    call AddEntry(a0, a1, a2, a3)
    if (v0 != zero)
    {
        jal :Cancel
        nop
    }
}


//------------------------------------------------------------------------------
Cancel:                                     // nothing of the change happens. Keeps v0.
    addiu sp, sp, -$18
    sw ra, $14(sp)
    sw v0, $10(sp)
    jal :Forget
    addiu a0, zero, -1

    setreg t0, :This
    lw t0, $0(t0)
    addiu t1, zero, -1
    sw t1, :Mount.Free(t0)
    lw v0, $10(sp)
    lw ra, $14(sp)
    jr ra
    addiu sp, sp, $18


//------------------------------------------------------------------------------
// FillFolder(part, sector of the folder above): "." and ".." for the inode in Entry
//------------------------------------------------------------------------------
fnc FillFolder(EE a0, EE a1) \s0,s1,s2,s3,s4
{
    call Node(a0, a1)
    if (v0 < 0)
    {
        return v0
    }

    lw s0, :Node.Self(v0)
    lhu s1, $c(v0)
    setreg t0, :Entry.Folder
    lw s2, $0(t0)
    setreg t0, :Entry.Sector
    lw s3, $0(t0)
    addiu a2, zero, 1
    call Extend(s2, s3, a2)
    if (v0 < 0)
    {
        return v0
    }

    call Node(s2, s3)
    if (v0 < 0)
    {
        return v0
    }

    s4 = v0
    addiu t0, zero, 512
    sw t0, :Node.Size(s4)
    lw t0, $30(s4)
    lhu a0, $34(s4)
    jal :Scale
    nop

    addu a1, t0, zero
    call NewBlock(a0, a1)
    lw t0, :Node.Self(s4)
    lhu t1, $c(s4)
    sw t0, $0(v0)
    sb t1, :Entry.Part(v0)
    addiu t0, zero, 1
    sb t0, :Entry.Length(v0)
    addiu t0, zero, $100c
    sh t0, :Entry.Bytes(v0)
    addiu t0, zero, 46                      // .
    sb t0, $8(v0)
    sw s0, $c(v0)
    sb s1, $10(v0)
    addiu t1, zero, 2
    sb t1, $11(v0)
    addiu t1, zero, $11f4
    sh t1, $12(v0)
    sb t0, $14(v0)
    sb t0, $15(v0)
    return 0
}


//==============================================================================
// Who calls
//==============================================================================

//------------------------------------------------------------------------------
UseUnit:                                    // a0 = file of ioman: v0 = 0 and This, or -19
    lw t0, :Io.Unit(a0)
    setreg t1, :MaxMounts
    lw t1, $0(t1)
    sltu t1, t0, t1
    beq t1, zero, :UseUnit.none
    sll t0, t0, 6

    setreg t1, :Mounts
    lw t1, $0(t1)
    addu t0, t0, t1
    lw t1, :Mount.File(t0)
    beq t1, zero, :UseUnit.none
    addu v0, zero, zero

    setreg t1, :This
    jr ra
    sw t0, $0(t1)

    UseUnit.none:
        jr ra
        addiu v0, zero, :Error.Device


//------------------------------------------------------------------------------
UseFile:                                    // a0 = file of ioman: v0 = ours and This, or -9
    lw v0, :Io.Private(a0)
    beq v0, zero, :UseFile.none
    nop

    lw t0, :File.Owner(v0)
    bne t0, a0, :UseFile.none
    lw t0, :File.Kind(v0)

    beq t0, zero, :UseFile.none
    lw t0, :File.Mount(v0)

    setreg t1, :This
    jr ra
    sw t0, $0(t1)

    UseFile.none:
        jr ra
        addiu v0, zero, :Error.File


//------------------------------------------------------------------------------
// Begin(file of ioman, name, 1 = to write): 0 and This, or an error
//------------------------------------------------------------------------------
fnc Begin(EE a0, EE a1, EE a2) \s0
{
    s0 = a2
    jal :UseUnit
    nop

    if (v0 != zero)
    {
        return v0
    }

    if (s0 != zero)
    {
        setreg t0, :This
        lw t0, $0(t0)
        lw t0, :Mount.Flags(t0)
        andi t0, t0, 1
        if (t0 != zero)
        {
            return :Error.ReadOnly
        }

        call Commit()                       // so that a change that fails takes nothing along
    }
}


//------------------------------------------------------------------------------
// IsOpen: how many files use the inode a0, a1 of the mounted partition. Their cursors
// start again, since its zones will change. Changes t0 to t4.
//------------------------------------------------------------------------------
IsOpen:
    setreg t0, :Files
    lw t0, $0(t0)
    setreg t1, :MaxFiles
    lw t1, $0(t1)
    setreg t4, :This
    lw t4, $0(t4)
    addu v0, zero, zero

    IsOpen.next:
        lw t2, :File.Kind(t0)
        beq t2, zero, :IsOpen.skip
        lw t2, :File.Mount(t0)

        bne t2, t4, :IsOpen.skip
        lw t2, :File.Part(t0)

        bne t2, a0, :IsOpen.skip
        lw t2, :File.Sector(t0)

        bne t2, a1, :IsOpen.skip
        addiu t3, zero, 1

        addiu v0, v0, 1
        sw a0, $1c(t0)
        sw a1, $20(t0)
        sw t3, $24(t0)
        sw t3, $28(t0)
        sw zero, $2c(t0)

    IsOpen.skip:
        addiu t1, t1, -1
        bne t1, zero, :IsOpen.next
        addiu t0, t0, :File.Bytes

        jr ra
        nop


//------------------------------------------------------------------------------
FreeFile:                                   // a place for an open file, cleared, or 0
    setreg v0, :Files
    lw v0, $0(v0)
    setreg t1, :MaxFiles
    lw t1, $0(t1)

    FreeFile.next:
        lw t2, :File.Kind(v0)
        beq t2, zero, :FreeFile.found
        addiu t1, t1, -1

        bne t1, zero, :FreeFile.next
        addiu v0, v0, :File.Bytes

        jr ra
        addu v0, zero, zero

    FreeFile.found:
        addiu t0, v0, :File.Bytes

    FreeFile.clear:
        addiu t0, t0, -4
        bne t0, v0, :FreeFile.clear
        sw zero, $0(t0)

        jr ra
        nop


//==============================================================================
// Mount and format
//==============================================================================

//------------------------------------------------------------------------------
// Mount(file, name, partition, flags): 1 = only to read
//------------------------------------------------------------------------------
fnc Mount(EE a0, EE a1, EE a2, EE a3) \s0,s1,s2,s3
{
    s0 = a2
    s1 = a3
    lw t0, :Io.Unit(a0)
    setreg t1, :MaxMounts
    lw t1, $0(t1)
    sltu t1, t0, t1
    if (t1 == zero)
    {
        return :Error.Device
    }

    sll t0, t0, 6
    setreg s2, :Mounts
    lw s2, $0(s2)
    addu s2, s2, t0
    lw t0, :Mount.File(s2)
    if (t0 != zero)
    {
        return :Error.Busy
    }

    if (s0 == zero)
    {
        return :Error.Argument
    }

    addu a0, s2, zero
    addu a1, zero, zero
    jal :FillMemory
    addiu a2, zero, :Mount.Bytes

    addu a0, s0, zero
    addiu a1, zero, 3
    jal :Open
    addu a2, zero, zero

    if (v0 < 0)
    {
        return v0
    }

    addiu v0, v0, 1
    sw v0, :Mount.File(s2)
    sw s1, :Mount.Flags(s2)
    setreg t0, :This
    sw s2, $0(t0)
    call ReadSuper()
    s3 = v0
    if (s3 != zero)
    {
        jal :Forget
        addiu a0, zero, -1

        lw a0, :Mount.File(s2)
        jal :Close
        addiu a0, a0, -1

        sw zero, :Mount.File(s2)
    }

    return s3
}


//------------------------------------------------------------------------------
fnc ReadSuper(void) \s0,s1,s2,s3
{
    setreg s0, :This
    lw s0, $0(s0)
    setreg s1, :Work
    lw s1, $0(s1)
    addiu s2, zero, :Super

    ReadSuper.next:                         // the copy is good enough
        addu a0, zero, zero
        addu a1, s2, zero
        addu a2, s1, zero
        jal :Load
        addiu a3, zero, 1

        bne v0, zero, :ReadSuper.other
        lw t0, $0(s1)

        setreg t1, $50465300                // "PFS"
        bne t0, t1, :ReadSuper.other
        lw t0, :Super.Version(s1)

        sltiu t0, t0, 4
        beq t0, zero, :ReadSuper.other
        lw t0, :Super.Zone(s1)

        call ShiftOf(t0)
        bne v0, zero, :ReadSuper.good
        nop

    ReadSuper.other:
        addiu s2, s2, 1
        addiu t0, zero, 8194
        bne s2, t0, :ReadSuper.next
        nop

        return :Error.Io

    ReadSuper.good:
        sw v0, :Mount.Shift(s0)
        addiu t1, v0, -9
        addiu t0, zero, 1
        sllv t0, t0, t1
        sw t0, :Mount.Scale(s0)
        lw t0, :Super.Subs(s1)
        sw t0, :Mount.Subs(s0)
        addiu t0, zero, -1
        sw t0, :Mount.Free(s0)
        lw t0, :Super.Log(s1)
        lhu t1, $1c(s1)
        jal :Scale
        nop

        sw t0, :Mount.Log(s0)
        sw t1, :Mount.LogPart(s0)
        lw t0, :Mount.Flags(s0)
        andi t0, t0, 1
        bne t0, zero, :ReadSuper.root
        addiu t0, zero, :Super

        beq s2, t0, :ReadSuper.root
        nop

        addu a0, zero, zero                 // only the copy was good
        addiu a1, zero, :Super
        addu a2, s1, zero
        jal :Store
        addiu a3, zero, 1

    ReadSuper.root:
        lw t0, :Super.Root(s1)
        lhu t1, $24(s1)
        jal :Scale
        nop

        sw t0, :Mount.Root(s0)
        sw t1, :Mount.RootPart(s0)
        sw t0, :Mount.Here(s0)
        sw t1, :Mount.HerePart(s0)
        call Recover()
        if (v0 != zero)
        {
            return v0
        }

        lw a0, :Mount.RootPart(s0)
        lw a1, :Mount.Root(s0)
        call Node(a0, a1)
        if (v0 < 0)
        {
            return v0
        }

        addiu sp, sp, -$18                  // has the partition got more parts?
        sw zero, $10(sp)
        sw zero, $14(sp)
        lw a0, :Mount.File(s0)
        addiu a0, a0, -1
        addiu a1, zero, $6803
        addu a2, zero, zero
        jal :Ioctl2
        addu a3, zero, zero

        addiu sp, sp, $18
        s3 = v0
        lw t0, :Mount.Subs(s0)
        slt t1, s3, t0
        if (t1 != zero)
        {
            return :Error.Io
        }

        lw t1, :Mount.Flags(s0)
        andi t1, t1, 1
        bne t1, zero, :ReadSuper.done
        nop

        beq t0, s3, :ReadSuper.done
        addiu s2, t0, 1

    ReadSuper.part:
        call FormatPart(s2)
        if (v0 != zero)
        {
            return v0
        }

        addiu s2, s2, 1
        slt t0, s3, s2
        beq t0, zero, :ReadSuper.part
        nop

        sw s3, :Mount.Subs(s0)
        call ChangeSuper(:Super.Subs, s3)
        return v0

    ReadSuper.done:
        return 0
}


//------------------------------------------------------------------------------
fnc ChangeSuper(EE a0, EE a1) \s0,s1,s2                 // a word of it: 0 or an error
{
    s0 = a0
    s1 = a1
    setreg s2, :Work
    lw s2, $0(s2)
    addu a0, zero, zero
    addiu a1, zero, :Super
    addu a2, s2, zero
    jal :Load
    addiu a3, zero, 1

    if (v0 != zero)
    {
        return v0
    }

    jal :Flush
    nop

    addu t0, s2, s0
    sw s1, $0(t0)
    addu a0, zero, zero
    addiu a1, zero, 8193
    addu a2, s2, zero
    jal :Store
    addiu a3, zero, 1

    if (v0 != zero)
    {
        return v0
    }

    jal :Flush
    nop

    addu a0, zero, zero
    addiu a1, zero, :Super
    addu a2, s2, zero
    jal :Store
    addiu a3, zero, 1

    if (v0 == zero)
    {
        jal :Flush
        nop
    }
}


//------------------------------------------------------------------------------
fnc ShiftOf(EE a0)                                      // of a zone size, 0 = not allowed
{
    addiu v0, zero, 11
    addiu t0, zero, 2048

    ShiftOf.next:
        beq t0, a0, :ShiftOf.end
        addiu v0, v0, 1

        slti t1, v0, 18
        bne t1, zero, :ShiftOf.next
        sll t0, t0, 1

        addiu v0, zero, 1

    ShiftOf.end:
        addiu v0, v0, -1
}


//------------------------------------------------------------------------------
// Writes a complete change in the log to its place: 0 or an error
//------------------------------------------------------------------------------
fnc Recover(void) \s0,s1,s2,s3
{
    setreg s0, :This
    lw s0, $0(s0)
    setreg s1, :Work
    lw s1, $0(s1)
    lw a0, :Mount.LogPart(s0)
    lw a1, :Mount.Log(s0)
    addu a2, s1, zero
    jal :Load
    addiu a3, zero, 2

    if (v0 != zero)
    {
        return v0
    }

    lw t0, $0(s1)
    if (t0 != $5046534c)
    {
        return 0
    }

    lhu s2, $4(s1)
    addiu t0, s2, -1
    sltiu t0, t0, 127
    if (t0 == zero)
    {
        return 0
    }

    addiu t0, s1, 8
    addiu t1, s1, 1024
    addu t2, zero, zero

    Recover.sum:
        lw t3, $0(t0)
        addiu t0, t0, 4
        bne t0, t1, :Recover.sum
        addu t2, t2, t3

        andi t2, t2, $ffff
        lhu t3, $6(s1)
        bne t2, t3, :Recover.clear
        addiu s3, s1, 8

    Recover.next:
        lw a0, :Mount.LogPart(s0)
        lw a1, :Mount.Log(s0)
        lhu t0, $6(s3)
        addu a1, a1, t0
        addiu a2, s1, 1024
        jal :Load
        addiu a3, zero, 2

        bne v0, zero, :Recover.end
        nop

        lhu a0, $4(s3)
        lw a1, $0(s3)
        addiu a2, s1, 1024
        jal :Store
        addiu a3, zero, 2

        bne v0, zero, :Recover.end
        nop

        addiu s2, s2, -1
        bne s2, zero, :Recover.next
        addiu s3, s3, 8

        jal :Flush
        nop

    Recover.clear:
        sw zero, $4(s1)
        call WriteLog()

    Recover.end:
        nop
}


//------------------------------------------------------------------------------
fnc FormatPart(EE a0) \s0,s1,s2,s3,s4                   // the bitmap of a part: 0 or an error
{
    s0 = a0
    setreg s4, :This
    lw s4, $0(s4)
    call ZonesOf(a0)
    s3 = v0
    lw t0, :Mount.Shift(s4)
    addiu t0, t0, 3                         // zones of the bitmap
    addiu t1, zero, 1
    sllv t1, t1, t0
    addiu t1, t1, -1
    addu t1, t1, s3
    srlv s2, t1, t0
    addiu s2, s2, 1                         // and the one before it
    if (s0 == zero)
    {
        addiu t0, zero, :Super              // the first part: root and log too
        lw t1, :Mount.Scale(s4)
        divu t0, t1
        mflo t0
        addu s2, s2, t0
        addiu t0, zero, 256
        divu t0, t1
        mflo t0
        bne t0, zero, :FormatPart.log
        nop

        addiu t0, zero, 1

    FormatPart.log:
        addu s2, s2, t0
        addiu s2, s2, 2
    }

    addu s1, zero, zero                     // zone

    FormatPart.block:
        setreg a0, :Work
        lw a0, $0(a0)
        addu a1, zero, zero
        jal :FillMemory
        addiu a2, zero, 1024

        addu t0, s1, zero
        setreg a2, :Work
        lw a2, $0(a2)

    FormatPart.bit:                         // the first s2 zones are taken
        sltu t1, t0, s2
        beq t1, zero, :FormatPart.write
        subu t1, t0, s1

        sltiu t2, t1, 8192
        beq t2, zero, :FormatPart.write
        nop

        srl t2, t1, 3
        addu t2, t2, a2
        lbu t3, $0(t2)
        andi t1, t1, 7
        addiu t4, zero, 1
        sllv t4, t4, t1
        or t3, t3, t4
        sb t3, $0(t2)
        beq zero, zero, :FormatPart.bit
        addiu t0, t0, 1

    FormatPart.write:
        addu a0, s0, zero
        lw a1, :Mount.Scale(s4)
        if (s0 == zero)
        {
            addiu a1, a1, :Super
        }

        srl t0, s1, 13
        sll t0, t0, 1
        addu a1, a1, t0
        jal :Store
        addiu a3, zero, 2

        bne v0, zero, :FormatPart.end
        nop

        addiu s1, s1, 8192
        sltu t0, s1, s3
        bne t0, zero, :FormatPart.block
        nop

        addu v0, zero, zero

    FormatPart.end:
        nop
}


//------------------------------------------------------------------------------
// Format(file, name, partition, {zone size}): the super block is written last, so that a
// partition is empty or not formatted
//------------------------------------------------------------------------------
fnc Format(EE a0, EE a1, EE a2, EE a3) \s0,s1,s2,s3
{
    s0 = a2
    s1 = a3
    if (s1 == zero)
    {
        return :Error.Argument
    }

    if (s0 == zero)
    {
        return :Error.Argument
    }

    setreg s2, :FormatMount                 // it is not mounted, but its parts are reached so
    addu a0, s2, zero
    addu a1, zero, zero
    jal :FillMemory
    addiu a2, zero, :Mount.Bytes

    lw a0, $0(s1)
    call ShiftOf(a0)
    if (v0 == zero)
    {
        return :Error.Argument
    }

    sw v0, :Mount.Shift(s2)
    addiu t1, v0, -9
    addiu t0, zero, 1
    sllv t0, t0, t1
    sw t0, :Mount.Scale(s2)
    addu a0, s0, zero
    setreg a1, :Work
    lw a1, $0(a1)
    jal :GetPartition
    nop

    if (v0 < 0)
    {
        return v0
    }

    setreg t0, :Work
    lw t0, $0(t0)
    lw t0, $0(t0)
    addiu t0, t0, -256                      // $100 and $101: what may hold files
    sltiu t0, t0, 2
    if (t0 == zero)
    {
        return :Error.Argument
    }

    addu a0, s0, zero
    addiu a1, zero, 3
    jal :Open
    addu a2, zero, zero

    if (v0 < 0)
    {
        return v0
    }

    addiu v0, v0, 1
    sw v0, :Mount.File(s2)
    setreg t0, :This
    sw s2, $0(t0)
    call FormatAll()
    s3 = v0
    jal :Forget
    addiu a0, zero, -1

    lw a0, :Mount.File(s2)
    jal :Close
    addiu a0, a0, -1

    sw zero, :Mount.File(s2)
    return s3
}


//------------------------------------------------------------------------------
fnc FormatAll(void) \s0,s1,s2,s3,s4
{
    setreg s2, :This
    lw s2, $0(s2)
    setreg s4, :Work
    lw s4, $0(s4)
    addiu sp, sp, -$18
    sw zero, $10(sp)
    sw zero, $14(sp)
    lw a0, :Mount.File(s2)
    addiu a0, a0, -1
    addiu a1, zero, $6803
    addu a2, zero, zero
    jal :Ioctl2
    addu a3, zero, zero

    addiu sp, sp, $18
    if (v0 < 0)
    {
        return v0
    }

    sw v0, :Mount.Subs(s2)
    addu a0, s4, zero
    addu a1, zero, zero
    jal :FillMemory
    addiu a2, zero, 1024

    addu a0, zero, zero                     // from here on nobody can mount it
    addiu a1, zero, :Super
    addu a2, s4, zero
    jal :Store
    addiu a3, zero, 2

    if (v0 != zero)
    {
        return v0
    }

    jal :Flush
    nop

    addu s0, zero, zero

    FormatAll.part:
        call FormatPart(s0)
        if (v0 != zero)
        {
            return v0
        }

        addiu s0, s0, 1
        lw t0, :Mount.Subs(s2)
        slt t0, t0, s0
        beq t0, zero, :FormatAll.part
        nop

        addu a0, zero, zero
        call ZonesOf(a0)
        lw t0, :Mount.Shift(s2)
        addiu t0, t0, 3
        addiu t1, zero, 1
        sllv t1, t1, t0
        addiu t1, t1, -1
        addu t1, t1, v0
        srlv s0, t1, t0
        addiu t0, zero, :Super
        lw t1, :Mount.Scale(s2)
        divu t0, t1
        mflo t0
        addu s0, s0, t0
        addiu s0, s0, 1                     // zone of the log
        addiu t0, zero, 256
        divu t0, t1
        mflo s1                             // 128 KB
        bne s1, zero, :FormatAll.log
        nop

        addiu s1, zero, 1

    FormatAll.log:
        addu t0, s0, zero
        jal :Scale
        nop

        sw t0, :Mount.Log(s2)
        addu a0, s4, zero
        addu a1, zero, zero
        jal :FillMemory
        addiu a2, zero, 1024

        setreg t0, $5046534c                // "PFSL"
        sw t0, $0(s4)
        call WriteLog()
        if (v0 != zero)
        {
            return v0
        }

        addu s3, s0, s1                     // zone of the root's inode, its names follow
        sw s3, :Mount.New(s2)
        addiu t0, zero, -1
        sw t0, :Mount.Free(s2)
        addu t0, s3, zero
        jal :Scale
        nop

        sw t0, :Mount.Root(s2)
        addu a0, zero, zero
        addu a1, s3, zero
        addiu a2, zero, 2                   // these are free again for a moment
        call FreeZones(a0, a1, a2)
        if (v0 != zero)
        {
            return v0
        }

        addiu a0, zero, $11ff
        call NewNode(a0)
        if (v0 != zero)
        {
            return v0
        }

        addu a0, zero, zero
        lw a1, :Mount.Root(s2)
        call FillFolder(a0, a1)
        if (v0 != zero)
        {
            return v0
        }

        addu a0, zero, zero
        lw a1, :Mount.Root(s2)
        call Node(a0, a1)
        if (v0 < 0)
        {
            return v0
        }

        sw zero, :Node.User(v0)             // it belongs to the system
        call Commit()
        if (v0 != zero)
        {
            return v0
        }

        addu a0, s4, zero
        addu a1, zero, zero
        jal :FillMemory
        addiu a2, zero, 1024

        setreg t0, $50465300                // "PFS"
        sw t0, $0(s4)
        addiu t0, zero, 3
        sw t0, :Super.Version(s4)
        addiu t0, zero, $200
        sw t0, :Super.Module(s4)
        lw t1, :Mount.Shift(s2)
        addiu t0, zero, 1
        sllv t0, t0, t1
        sw t0, :Super.Zone(s4)
        lw t0, :Mount.Subs(s2)
        sw t0, :Super.Subs(s4)
        sw s0, :Super.Log(s4)
        sh s1, $1e(s4)
        sw s3, :Super.Root(s4)
        addiu t0, zero, 1
        sh t0, $26(s4)
        addiu s0, zero, 8193                // first the copy

    FormatAll.super:
        addu a0, zero, zero
        addu a1, s0, zero
        addu a2, s4, zero
        jal :Store
        addiu a3, zero, 1

        bne v0, zero, :FormatAll.end
        nop

        jal :Flush
        nop

        addiu s0, s0, -1
        addiu t0, zero, 8191
        bne s0, t0, :FormatAll.super
        nop

        addu v0, zero, zero

    FormatAll.end:
        nop
}


//------------------------------------------------------------------------------
fnc Unmount(EE a0) \s0,s1
{
    jal :UseUnit
    nop

    if (v0 != zero)
    {
        return v0
    }

    setreg s0, :This
    lw s0, $0(s0)
    setreg t0, :Files
    lw t0, $0(t0)
    setreg t1, :MaxFiles
    lw t1, $0(t1)

    Unmount.next:
        lw t2, :File.Kind(t0)
        beq t2, zero, :Unmount.skip
        lw t2, :File.Mount(t0)

        bne t2, s0, :Unmount.skip
        nop

        return :Error.Busy

    Unmount.skip:
        addiu t1, t1, -1
        bne t1, zero, :Unmount.next
        addiu t0, t0, :File.Bytes

        call Commit()
        s1 = v0
        jal :Forget
        addiu a0, zero, -1

        setreg t0, :Partial.Sector
        addiu t1, zero, -1
        sw t1, $0(t0)
        jal :Flush
        nop

        lw a0, :Mount.File(s0)
        jal :Close
        addiu a0, a0, -1

        sw zero, :Mount.File(s0)
        return s1
}


//==============================================================================
// Data of a file
//==============================================================================

//------------------------------------------------------------------------------
// Move(file, memory, bytes, 1 = write): from the position on, all in zones that the file
// has. The position goes on. Bytes, or an error
//------------------------------------------------------------------------------
fnc Move(EE a0, EE a1, EE a2, EE a3) \s0,s1,s2,s3,s4,s5,s6,s7
{
    s0 = a0
    s1 = a1
    s2 = a2
    s3 = a3
    addu s4, zero, zero                     // bytes done

    Move.next:
        beq s2, zero, :Move.end
        addu v0, s4, zero

        lw s7, :File.Mount(s0)
        lw s7, :Mount.Shift(s7)
        lw s5, :File.Place(s0)
        lw t0, :File.PlaceHigh(s0)
        srlv a1, s5, s7
        addiu t1, zero, 32
        subu t1, t1, s7
        sllv t0, t0, t1
        or a1, a1, t0
        addiu a0, s0, :File.Cursor
        call Map(a0, a1)
        bltz v0, :Move.end
        nop

        bne v0, zero, :Move.there
        nop

        return :Error.Io

    Move.there:
        sltiu t0, v1, 4096                  // so that the bytes fit in a register
        bne t0, zero, :Move.zones
        nop

        addiu v1, zero, 4096

    Move.zones:
        jal :MapSector                      // s6 = sector, t0 = place in the zone
        nop

        sllv t1, v1, s7
        subu t1, t1, t0                     // bytes that follow
        andi t2, s5, 511
        bne t2, zero, :Move.part
        sltiu t3, s2, 512

        bne t3, zero, :Move.part
        andi t3, s1, 3

        bne t3, zero, :Move.part
        sltu t3, s2, t1

        beq t3, zero, :Move.sectors
        nop

        addu t1, s2, zero

    Move.sectors:                           // straight between the disk and the memory
        srl a3, t1, 9
        sll s5, a3, 9
        setreg t0, :Map.Part
        lw a0, $0(t0)
        addu a1, s6, zero
        beq s3, zero, :Move.load
        addu a2, s1, zero

        setreg t0, :Partial.Sector
        addiu t1, zero, -1
        sw t1, $0(t0)
        jal :Store
        nop

        beq zero, zero, :Move.done
        nop

    Move.load:
        jal :Load
        nop

        beq zero, zero, :Move.done
        nop

    Move.part:                              // some bytes of one sector
        setreg t0, :Map.Part
        lw a0, $0(t0)
        addu a1, s6, zero
        call LoadPartial(a0, a1)
        bne v0, zero, :Move.end
        andi t0, s5, 511

        addiu s5, zero, 512
        subu s5, s5, t0
        sltu t1, s2, s5
        beq t1, zero, :Move.copy
        nop

        addu s5, s2, zero

    Move.copy:
        setreg t1, :Partial
        addu t1, t1, t0
        addu a0, s1, zero
        addu a1, t1, zero
        beq s3, zero, :Move.bytes
        nop

        addu a0, t1, zero
        addu a1, s1, zero

    Move.bytes:
        jal :CopyMemory
        addu a2, s5, zero

        beq s3, zero, :Move.done
        addu v0, zero, zero

        setreg t0, :Partial.Part
        lw a0, $0(t0)
        addu a1, s6, zero
        setreg a2, :Partial
        jal :Store
        addiu a3, zero, 1

    Move.done:
        bne v0, zero, :Move.end
        subu s2, s2, s5

        addu s1, s1, s5
        addu s4, s4, s5
        lw t0, :File.Place(s0)
        addu t1, t0, s5
        sw t1, :File.Place(s0)
        sltu t1, t1, t0
        lw t0, :File.PlaceHigh(s0)
        addu t0, t0, t1
        beq zero, zero, :Move.next
        sw t0, :File.PlaceHigh(s0)

    Move.end:
        nop
}


//------------------------------------------------------------------------------
MapSector:                                  // for Move: v0 = first sector there
    addiu t0, zero, 1
    sllv t0, t0, s7
    addiu t0, t0, -1
    and t0, t0, s5
    srl s6, t0, 9
    jr ra
    addu s6, s6, v0


//------------------------------------------------------------------------------
fnc LoadPartial(EE a0, EE a1) \s0                       // part, sector: into Partial
{
    s0 = a1
    setreg t0, :This
    lw t0, $0(t0)
    setreg t1, :Partial.Mount
    lw t2, $0(t1)
    bne t0, t2, :LoadPartial.load
    sw t0, $0(t1)

    setreg t1, :Partial.Part
    lw t2, $0(t1)
    bne t2, a0, :LoadPartial.load
    nop

    setreg t1, :Partial.Sector
    lw t2, $0(t1)
    beq t2, a1, :LoadPartial.end
    addu v0, zero, zero

    LoadPartial.load:
        setreg t1, :Partial.Part
        sw a0, $0(t1)
        setreg t1, :Partial.Sector
        addiu t2, zero, -1
        sw t2, $0(t1)
        setreg a2, :Partial
        jal :Load
        addiu a3, zero, 1

        bne v0, zero, :LoadPartial.end
        nop

        setreg t1, :Partial.Sector
        sw s0, $0(t1)

    LoadPartial.end:
        nop
}


//------------------------------------------------------------------------------
fnc Read(EE a0, EE a1, EE a2) \s0,s1,s2                 // file, memory, bytes
{
    s1 = a1
    s2 = a2
    jal :UseFile
    nop

    if (v0 < 0)
    {
        return v0
    }

    s0 = v0
    lw t0, :File.Kind(s0)
    lw t1, :File.Flags(s0)
    addiu t0, t0, -1
    bne t0, zero, :Read.refused
    andi t1, t1, 1

    beq t1, zero, :Read.refused
    nop

    if (s2 <= 0)
    {
        return 0
    }

    call FileNode(s0)
    if (v0 < 0)
    {
        return v0
    }

    lw t0, :Node.Size(v0)                   // what is left of the file
    lw t1, :Node.SizeHigh(v0)
    lw t2, :File.Place(s0)
    lw t3, :File.PlaceHigh(s0)
    sltu t4, t0, t2
    subu t0, t0, t2
    subu t1, t1, t3
    subu t1, t1, t4
    bltz t1, :Read.none
    nop

    bne t1, zero, :Read.move
    sltu t4, t0, s2

    beq t4, zero, :Read.move
    nop

    addu s2, t0, zero

    Read.move:
        addu a3, zero, zero
        call Move(s0, s1, s2, a3)
        return v0

    Read.none:
        return 0

    Read.refused:
        return :Error.File
}


//------------------------------------------------------------------------------
fnc FileNode(EE a0)                                     // the inode of an open file
{
    lw a1, :File.Sector(a0)
    lw a0, :File.Part(a0)
    call Node(a0, a1)
}


//------------------------------------------------------------------------------
fnc Write(EE a0, EE a1, EE a2) \s0,s1,s2,s3,s4,s5       // file, memory, bytes
{
    s1 = a1
    s2 = a2
    jal :UseFile
    nop

    if (v0 < 0)
    {
        return v0
    }

    s0 = v0
    lw t0, :File.Kind(s0)
    lw t1, :File.Flags(s0)
    addiu t0, t0, -1
    bne t0, zero, :Write.refused
    andi t1, t1, 2

    beq t1, zero, :Write.refused
    nop

    if (s2 <= 0)
    {
        return 0
    }

    call FileNode(s0)
    if (v0 < 0)
    {
        return v0
    }

    lw t0, :File.Flags(s0)
    andi t0, t0, $100
    if (t0 != zero)
    {
        lw t0, :Node.Size(v0)               // always at the end
        lw t1, :Node.SizeHigh(v0)
        sw t0, :File.Place(s0)
        sw t1, :File.PlaceHigh(s0)
    }

    lw t0, :File.Changed(s0)
    if (t0 == zero)
    {
        addiu t0, zero, 1
        sw t0, :File.Changed(s0)
        lhu t0, :Node.Attr(v0)
        andi t0, t0, $ff7f                  // not closed
        sh t0, :Node.Attr(v0)
        addu a0, v0, zero
        jal :Touch
        nop
    }

    addu s3, zero, zero                     // bytes done

    Write.next:
        beq s2, zero, :Write.end
        addu v0, s3, zero

        call Spare()
        bltz v0, :Write.end
        nop

        call FileNode(s0)
        bltz v0, :Write.end
        nop

        setreg s5, :This
        lw s5, $0(s5)
        lw s5, :Mount.Shift(s5)
        lw t0, :Node.Zones(v0)              // bytes that fit in its zones
        lw t1, :Node.Segments(v0)
        subu t0, t0, t1
        sllv t1, t0, s5
        addiu t2, zero, 32
        subu t2, t2, s5
        srlv t2, t0, t2
        lw t3, :File.Place(s0)
        lw t4, :File.PlaceHigh(s0)
        sltu t5, t1, t3
        subu s4, t1, t3
        subu t2, t2, t4
        subu t2, t2, t5
        bne t2, zero, :Write.all
        nop

        beq s4, zero, :Write.extend
        sltu t0, s4, s2

        bne t0, zero, :Write.move
        nop

    Write.all:
        addu s4, s2, zero

    Write.move:
        addiu a3, zero, 1
        call Move(s0, s1, s4, a3)
        bltz v0, :Write.end
        nop

        addu s1, s1, s4
        addu s3, s3, s4
        subu s2, s2, s4
        call FileNode(s0)
        bltz v0, :Write.end
        nop

        lw t0, :Node.Size(v0)               // is it longer now?
        lw t1, :Node.SizeHigh(v0)
        lw t2, :File.Place(s0)
        lw t3, :File.PlaceHigh(s0)
        sltu t4, t1, t3
        bne t4, zero, :Write.longer
        nop

        bne t1, t3, :Write.next
        sltu t4, t0, t2

        beq t4, zero, :Write.next
        nop

    Write.longer:
        sw t2, :Node.Size(v0)
        sw t3, :Node.SizeHigh(v0)
        addu a0, v0, zero
        jal :Touch
        nop

        beq zero, zero, :Write.next
        nop

    Write.extend:                           // the position is at the end of the last zone
        addiu t0, zero, 1
        sllv t0, t0, s5
        addiu t0, t0, -1
        addu t0, t0, s2
        srlv a2, t0, s5
        lw a0, :File.Part(s0)
        lw a1, :File.Sector(s0)
        call Extend(a0, a1, a2)
        bgtz v0, :Write.next
        nop

    Write.end:
        return v0

    Write.refused:
        return :Error.File
}


//------------------------------------------------------------------------------
// Seek(file, offset, 0 = start, 1 = position, 2 = end), Seek64 with 64 bits in a2 and a3.
// No further than the end of the file
//------------------------------------------------------------------------------
fnc Seek(EE a0, EE a1, EE a2)
{
    addu t0, a2, zero
    addu a2, a1, zero
    sra a3, a1, 31
    call Place(a0, t0, a2, a3)
}


//------------------------------------------------------------------------------
Seek64:
    beq zero, zero, :Place
    lw a1, $10(sp)


//------------------------------------------------------------------------------
fnc Place(EE a0, EE a1, EE a2, EE a3) \s0,s1,s2,s3      // file, from where, offset
{
    s1 = a1
    s2 = a2
    s3 = a3
    jal :UseFile
    nop

    if (v0 < 0)
    {
        addiu v1, zero, -1
        return v0
    }

    s0 = v0
    lw t0, :File.Kind(s0)
    if (t0 != 1)
    {
        addiu v1, zero, -1
        return :Error.File
    }

    call FileNode(s0)
    if (v0 < 0)
    {
        addiu v1, zero, -1
        return v0
    }

    lw t0, :Node.Size(v0)
    lw t1, :Node.SizeHigh(v0)
    addu t2, zero, zero
    addu t3, zero, zero
    beq s1, zero, :Place.add
    addiu t4, zero, 1

    lw t2, :File.Place(s0)
    beq s1, t4, :Place.add
    lw t3, :File.PlaceHigh(s0)

    addu t2, t0, zero
    addu t3, t1, zero
    addiu t4, zero, 2
    bne s1, t4, :Place.wrong
    nop

    Place.add:
        addu t2, t2, s2
        sltu t4, t2, s2
        addu t3, t3, s3
        addu t3, t3, t4
        bltz t3, :Place.wrong
        sltu t4, t1, t3

        bne t4, zero, :Place.wrong
        nop

        bne t1, t3, :Place.set
        sltu t4, t0, t2

        bne t4, zero, :Place.wrong
        nop

    Place.set:
        sw t2, :File.Place(s0)
        sw t3, :File.PlaceHigh(s0)
        addu v0, t2, zero
        beq zero, zero, :Place.end
        addu v1, t3, zero

    Place.wrong:
        addiu v0, zero, :Error.Argument
        addiu v1, zero, -1

    Place.end:
        nop
}


//==============================================================================
// Files and folders
//==============================================================================

//------------------------------------------------------------------------------
// Open(file, name, flags, mode): 1 = read, 2 = write, $100 = at the end, $200 = make,
// $400 = empty it, $800 = only a new one
//------------------------------------------------------------------------------
fnc Open.File(EE a0, EE a1, EE a2, EE a3) \s0,s1,s2,s3,s4
{
    s0 = a0
    s1 = a1
    s2 = a2
    andi s3, a3, $fff
    andi a2, s2, $602
    call Begin(a0, a1, a2)
    if (v0 != zero)
    {
        return v0
    }

    jal :FreeFile
    nop

    if (v0 == zero)
    {
        return :Error.Files
    }

    s4 = v0
    addiu a1, zero, 1
    call Walk(s1, a1)
    beq v0, zero, :Open.File.there
    nop

    setreg t0, :Missing
    lw t0, $0(t0)
    andi t1, s2, $200
    beq t0, zero, :Open.File.end
    nop

    beq t1, zero, :Open.File.end
    nop

    ori a0, s3, $2000
    call Make(a0)
    bne v0, zero, :Open.File.end
    nop

    call Commit()
    bne v0, zero, :Open.File.end
    nop

    beq zero, zero, :Open.File.open
    nop

    Open.File.there:
        setreg t0, :Entry.Folder
        lw a0, $0(t0)
        setreg t0, :Entry.Sector
        lw a1, $0(t0)
        call Node(a0, a1)
        bltz v0, :Open.File.end
        nop

        lhu t0, :Node.Mode(v0)
        srl t1, t0, 12
        addiu t2, zero, 2
        bne t1, t2, :Open.File.end
        addiu v0, zero, :Error.Folder

        andi t1, s2, $a00
        addiu t2, zero, $a00
        beq t1, t2, :Open.File.end
        addiu v0, zero, :Error.Exists

        andi t1, s2, 1
        beq t1, zero, :Open.File.writes
        andi t2, t0, $124                   // may somebody read it?

        beq t2, zero, :Open.File.end
        addiu v0, zero, :Error.Access

    Open.File.writes:
        andi t1, s2, 2
        beq t1, zero, :Open.File.open
        andi t2, t0, $92

        beq t2, zero, :Open.File.end
        addiu v0, zero, :Error.Access

        andi t1, s2, $400
        beq t1, zero, :Open.File.open
        nop

        call Truncate()
        bne v0, zero, :Open.File.end
        nop

    Open.File.open:
        addiu t0, zero, 1
        jal :SetFile
        nop

        addu v0, zero, zero

    Open.File.end:
        nop
}


//------------------------------------------------------------------------------
SetFile:                                    // s4 = Entry, for ioman's file s0, of kind t0
    addiu sp, sp, -$18
    sw ra, $14(sp)
    sw t0, :File.Kind(s4)
    sw s2, :File.Flags(s4)
    sw s0, :File.Owner(s4)
    sw s4, :Io.Private(s0)
    setreg t0, :This
    lw t0, $0(t0)
    sw t0, :File.Mount(s4)
    setreg t0, :Entry.Folder
    lw t0, $0(t0)
    sw t0, :File.Part(s4)
    setreg t0, :Entry.Sector
    lw t0, $0(t0)
    sw t0, :File.Sector(s4)
    jal :ResetCursor
    addiu a0, s4, :File.Cursor

    lw ra, $14(sp)
    jr ra
    addiu sp, sp, $18


//------------------------------------------------------------------------------
fnc Truncate(void) \s0,s1                               // the file in Entry: 0 or an error
{
    setreg t0, :Entry.Folder
    lw s0, $0(t0)
    setreg t0, :Entry.Sector
    lw s1, $0(t0)
    addu a0, s0, zero
    jal :IsOpen                             // others start at the front too
    addu a1, s1, zero

    call Stamp(s0, s1)
    if (v0 < 0)
    {
        return v0
    }

    addu a2, zero, zero
    call Empty(s0, s1, a2)
    if (v0 != zero)
    {
        return v0
    }

    call Commit()
}


//------------------------------------------------------------------------------
fnc Close.File(EE a0) \s0,s1
{
    s0 = a0
    jal :UseFile
    nop

    if (v0 < 0)
    {
        return v0
    }

    sw zero, :Io.Private(s0)
    call CloseIt(v0)
}


//------------------------------------------------------------------------------
fnc CloseIt(EE a0) \s0,s1                               // one of our files
{
    s0 = a0
    sw zero, :File.Kind(s0)
    lw t0, :File.Changed(s0)
    if (t0 == zero)
    {
        return 0
    }

    lw a1, :File.Sector(s0)
    lw a0, :File.Part(s0)
    call Stamp(a0, a1)
    if (v0 != zero)
    {
        return v0
    }

    lw a0, :File.Part(s0)
    jal :IsWritten                          // does another one still write?
    lw a1, :File.Sector(s0)

    if (v0 == zero)
    {
        call FileNode(s0)
        if (v0 < 0)
        {
            return v0
        }

        lhu t0, :Node.Attr(v0)
        ori t0, t0, :Attr.Closed
        sh t0, :Node.Attr(v0)
        addu a0, v0, zero
        jal :Touch
        nop
    }

    call Commit()
}


//------------------------------------------------------------------------------
IsWritten:                                  // is there an open file with changes at a0, a1?
    setreg t0, :Files
    lw t0, $0(t0)
    setreg t1, :MaxFiles
    lw t1, $0(t1)
    setreg t4, :This
    lw t4, $0(t4)

    IsWritten.next:
        lw t2, :File.Kind(t0)
        beq t2, zero, :IsWritten.skip
        lw t2, :File.Mount(t0)

        bne t2, t4, :IsWritten.skip
        lw t2, :File.Part(t0)

        bne t2, a0, :IsWritten.skip
        lw t2, :File.Sector(t0)

        bne t2, a1, :IsWritten.skip
        lw v0, :File.Changed(t0)

        bne v0, zero, :IsWritten.end
        nop

    IsWritten.skip:
        addiu t1, t1, -1
        bne t1, zero, :IsWritten.next
        addiu t0, t0, :File.Bytes

        addu v0, zero, zero

    IsWritten.end:
        jr ra
        nop


//------------------------------------------------------------------------------
fnc OpenDir(EE a0, EE a1) \s0,s1,s2,s3,s4
{
    s0 = a0
    s1 = a1
    addu a2, zero, zero
    call Begin(a0, a1, a2)
    if (v0 != zero)
    {
        return v0
    }

    addiu a1, zero, 1
    call Walk(s1, a1)
    if (v0 != zero)
    {
        return v0
    }

    call EntryNode()
    if (v0 < 0)
    {
        return v0
    }

    lhu t0, :Node.Mode(v0)
    srl t0, t0, 12
    if (t0 != 1)
    {
        return :Error.NoFolder
    }

    jal :FreeFile
    nop

    if (v0 == zero)
    {
        return :Error.Files
    }

    s4 = v0
    addu s2, zero, zero
    jal :SetFile
    addiu t0, zero, 2

    return 0
}


//------------------------------------------------------------------------------
fnc EntryNode(void)                                     // the inode that Walk found
{
    setreg t0, :Entry.Folder
    lw a0, $0(t0)
    setreg t0, :Entry.Sector
    lw a1, $0(t0)
    call Node(a0, a1)
}


//------------------------------------------------------------------------------
fnc ReadDir(EE a0, EE a1) \s0,s1,s2,s3,s4               // length of the name, 0 = the end
{
    s1 = a1
    jal :UseFile
    nop

    if (v0 < 0)
    {
        return v0
    }

    s0 = v0
    lw t0, :File.Kind(s0)
    if (t0 != 2)
    {
        return :Error.File
    }

    lw a0, :File.Part(s0)
    lw a1, :File.Sector(s0)
    jal :SetFolder
    nop

    ReadDir.next:
        call FileNode(s0)
        if (v0 < 0)
        {
            return v0
        }

        lw t0, :Node.Size(v0)
        lw s2, :File.Place(s0)
        sltu t0, s2, t0
        if (t0 == zero)
        {
            return 0
        }

        srl s3, s2, 9
        sll s3, s3, 9
        call FolderBlock(s3)
        if (v0 < 0)
        {
            return v0
        }

        addu t0, v0, t9                     // names come and go: look from the front
        addiu t3, s3, 512

    ReadDir.entry:
        lhu t1, :Entry.Bytes(t0)
        andi t1, t1, $fff
        slti t2, t1, 8
        if (t2 != zero)
        {
            return :Error.Io
        }

        sltu t2, s3, s2
        bne t2, zero, :ReadDir.skip
        lbu t2, :Entry.Length(t0)

        bne t2, zero, :ReadDir.found
        nop

    ReadDir.skip:
        addu s3, s3, t1
        addu t0, t0, t1
        bne s3, t3, :ReadDir.entry
        nop

        beq zero, zero, :ReadDir.next
        sw s3, :File.Place(s0)

    ReadDir.found:
        addu s3, s3, t1
        sw s3, :File.Place(s0)
        s4 = t2
        lbu s3, :Entry.Part(t0)
        lw s2, $0(t0)
        addiu a0, s1, $40
        addiu a1, t0, :Entry.Name
        jal :CopyMemory
        addu a2, s4, zero

        addu t0, s1, s4
        sb zero, $40(t0)
        addu t0, s2, zero
        jal :Scale
        nop

        addu a0, s3, zero
        addu a1, t0, zero
        call Node(a0, a1)
        if (v0 < 0)
        {
            return v0
        }

        call FillStat(v0, s1)
        return s4
}


//------------------------------------------------------------------------------
fnc FillStat(EE a0, EE a1)                              // inode, iox_stat_t
{
    lhu t0, :Node.Mode(a0)
    lhu t1, :Node.Attr(a0)
    lw t2, :Node.Size(a0)
    lw t3, :Node.SizeHigh(a0)
    sw t0, $0(a1)
    sw t1, $4(a1)
    sw t2, $8(a1)
    sw t3, $24(a1)
    lw t0, :Node.Created(a0)
    lw t1, $3cc(a0)
    sw t0, $c(a1)
    sw t1, $10(a1)
    lw t0, :Node.Access(a0)
    lw t1, $3c4(a0)
    sw t0, $14(a1)
    sw t1, $18(a1)
    lw t0, :Node.Modified(a0)
    lw t1, $3d4(a0)
    sw t0, $1c(a1)
    sw t1, $20(a1)
    lhu t0, :Node.User(a0)
    lhu t1, $3be(a0)
    lw t2, :Node.Zones(a0)
    lw t3, :Node.Entries(a0)
    sw t0, $28(a1)
    sw t1, $2c(a1)
    sw t2, $30(a1)
    sw t3, $34(a1)
    sw zero, $38(a1)
    sw zero, $3c(a1)
}


//------------------------------------------------------------------------------
fnc GetStat(EE a0, EE a1, EE a2) \s0,s1
{
    s0 = a1
    s1 = a2
    addu a2, zero, zero
    call Begin(a0, a1, a2)
    if (v0 != zero)
    {
        return v0
    }

    addu a1, zero, zero
    call Walk(s0, a1)
    if (v0 != zero)
    {
        return v0
    }

    call EntryNode()
    if (v0 < 0)
    {
        return v0
    }

    call FillStat(v0, s1)
    return 0
}


//------------------------------------------------------------------------------
// SetStat(file, name, iox_stat_t, what): 1 = mode, 2 = attributes, 8, $10 and $20 = times
//------------------------------------------------------------------------------
fnc SetStat(EE a0, EE a1, EE a2, EE a3) \s0,s1,s2
{
    s0 = a1
    s1 = a2
    s2 = a3
    addiu a2, zero, 1
    call Begin(a0, a1, a2)
    if (v0 != zero)
    {
        return v0
    }

    addu a1, zero, zero
    call Walk(s0, a1)
    if (v0 != zero)
    {
        return v0
    }

    andi t0, s2, $44                        // size and owner are not for that
    if (t0 != zero)
    {
        return :Error.Access
    }

    call EntryNode()
    if (v0 < 0)
    {
        return v0
    }

    andi t0, s2, 1
    if (t0 != zero)
    {
        lw t0, $0(s1)
        lhu t1, :Node.Mode(v0)
        andi t0, t0, $fff
        andi t1, t1, $f000
        or t0, t0, t1
        sh t0, :Node.Mode(v0)
    }

    andi t0, s2, 2
    if (t0 != zero)
    {
        lw t0, $4(s1)
        lhu t1, :Node.Attr(v0)
        andi t0, t0, $ff5f
        andi t1, t1, $a0                    // closed and folder stay
        or t0, t0, t1
        sh t0, :Node.Attr(v0)
    }

    andi t0, s2, 8
    if (t0 != zero)
    {
        lw t0, $c(s1)
        lw t1, $10(s1)
        sw t0, :Node.Created(v0)
        sw t1, $3cc(v0)
    }

    andi t0, s2, $10
    if (t0 != zero)
    {
        lw t0, $14(s1)
        lw t1, $18(s1)
        sw t0, :Node.Access(v0)
        sw t1, $3c4(v0)
    }

    andi t0, s2, $20
    if (t0 != zero)
    {
        lw t0, $1c(s1)
        lw t1, $20(s1)
        sw t0, :Node.Modified(v0)
        sw t1, $3d4(v0)
    }

    addu a0, v0, zero
    jal :Touch
    nop

    call Commit()
}


//------------------------------------------------------------------------------
fnc MakeDir(EE a0, EE a1, EE a2) \s0,s1
{
    s0 = a1
    andi s1, a2, $fff
    addiu a2, zero, 1
    call Begin(a0, a1, a2)
    if (v0 != zero)
    {
        return v0
    }

    addiu a1, zero, 1
    call Walk(s0, a1)
    if (v0 == zero)
    {
        return :Error.Exists
    }

    setreg t0, :Missing
    lw t0, $0(t0)
    if (t0 == zero)
    {
        return v0
    }

    ori a0, s1, $1000
    call Make(a0)
    if (v0 != zero)
    {
        return v0
    }

    call Commit()
}


//------------------------------------------------------------------------------
fnc Remove(EE a0, EE a1) \s0                            // a file or a link
{
    s0 = a1
    addiu a2, zero, 1
    call Begin(a0, a1, a2)
    if (v0 != zero)
    {
        return v0
    }

    addu a1, zero, zero
    call Walk(s0, a1)
    if (v0 != zero)
    {
        return v0
    }

    call EntryNode()
    if (v0 < 0)
    {
        return v0
    }

    lhu t0, :Node.Mode(v0)
    srl t0, t0, 12
    if (t0 == 1)
    {
        return :Error.Folder
    }

    call Erase()
}


//------------------------------------------------------------------------------
fnc Erase(void) \s0,s1                                  // Entry, name and zones
{
    setreg t0, :Entry.Folder
    lw s0, $0(t0)
    setreg t0, :Entry.Sector
    lw s1, $0(t0)
    addu a0, s0, zero
    jal :IsOpen
    addu a1, s1, zero

    if (v0 != zero)
    {
        return :Error.Busy
    }

    call DeleteEntry()
    if (v0 != zero)
    {
        return v0
    }

    addiu a2, zero, 1
    call Empty(s0, s1, a2)
    if (v0 != zero)
    {
        return v0
    }

    call Commit()
}


//------------------------------------------------------------------------------
fnc RemoveDir(EE a0, EE a1) \s0
{
    s0 = a1
    addiu a2, zero, 1
    call Begin(a0, a1, a2)
    if (v0 != zero)
    {
        return v0
    }

    addu a1, zero, zero
    call Walk(s0, a1)
    if (v0 != zero)
    {
        return v0
    }

    call EntryNode()
    if (v0 < 0)
    {
        return v0
    }

    lhu t0, :Node.Mode(v0)
    srl t0, t0, 12
    if (t0 != 1)
    {
        return :Error.NoFolder
    }

    jal :IsReal
    nop

    if (v0 != zero)
    {
        return :Error.NotEmpty
    }

    call IsEmpty()
    if (v0 != zero)
    {
        return v0
    }

    call Erase()
}


//------------------------------------------------------------------------------
IsReal:                                     // 0, or 1 for the root, "." and ".."
    setreg t0, :Name.Length
    lw t0, $0(t0)
    beq t0, zero, :IsReal.end
    addiu v0, zero, 1

    setreg t1, :Name
    lw t1, $0(t1)
    lbu t2, $0(t1)
    addiu t3, zero, 46                      // .
    bne t2, t3, :IsReal.end
    addu v0, zero, zero

    addiu t2, zero, 1
    beq t0, t2, :IsReal.end
    addiu v0, zero, 1

    lbu t2, $1(t1)
    bne t2, t3, :IsReal.end
    addu v0, zero, zero

    addiu t2, zero, 2
    bne t0, t2, :IsReal.end
    nop

    addiu v0, zero, 1

    IsReal.end:
        jr ra
        nop


//------------------------------------------------------------------------------
// Has the folder in Entry only "." and ".."? 0, -90, or -16 while somebody is there.
// Folder stays what Walk found.
//------------------------------------------------------------------------------
fnc IsEmpty(void) \s0,s1,s2,s3
{
    setreg t0, :Folder
    lw s2, :Cur.Part(t0)
    lw s3, :Cur.Sector(t0)
    setreg t0, :Entry.Folder
    lw a0, $0(t0)
    setreg t0, :Entry.Sector
    lw a1, $0(t0)
    jal :SetFolder
    nop

    call EntryNode()
    if (v0 < 0)
    {
        return v0
    }

    lw s1, :Node.Size(v0)
    addu s0, zero, zero

    IsEmpty.piece:
        sltu t0, s0, s1
        beq t0, zero, :IsEmpty.end
        addu v0, zero, zero

        call FolderBlock(s0)
        bltz v0, :IsEmpty.end
        addu t0, v0, t9

        addu t1, zero, zero

    IsEmpty.next:
        lbu t2, :Entry.Length(t0)
        beq t2, zero, :IsEmpty.skip
        lbu t3, $8(t0)

        addiu t4, zero, 46
        bne t3, t4, :IsEmpty.name
        addiu t3, zero, 1

        beq t2, t3, :IsEmpty.skip
        lbu t3, $9(t0)

        bne t3, t4, :IsEmpty.name
        addiu t3, zero, 2

        beq t2, t3, :IsEmpty.skip
        nop

    IsEmpty.name:
        beq zero, zero, :IsEmpty.end
        addiu v0, zero, :Error.NotEmpty

    IsEmpty.skip:
        lhu t2, :Entry.Bytes(t0)
        andi t2, t2, $fff
        sltiu t3, t2, 8
        bne t3, zero, :IsEmpty.end
        addiu v0, zero, :Error.Io

        addu t0, t0, t2
        addu t1, t1, t2
        sltiu t3, t1, 512
        bne t3, zero, :IsEmpty.next
        nop

        beq zero, zero, :IsEmpty.piece
        addiu s0, s0, 512

    IsEmpty.end:
        s0 = v0
        addu a0, s2, zero
        jal :SetFolder
        addu a1, s3, zero

        if (s0 != zero)
        {
            return s0
        }

        setreg t0, :This                    // the current folder has to stay
        lw t0, $0(t0)
        lw t1, :Mount.HerePart(t0)
        lw t2, :Mount.Here(t0)
        setreg t0, :Entry.Folder
        lw t0, $0(t0)
        bne t0, t1, :IsEmpty.free
        nop

        setreg t0, :Entry.Sector
        lw t0, $0(t0)
        bne t0, t2, :IsEmpty.free
        nop

        return :Error.Busy

    IsEmpty.free:
        return 0
}


//------------------------------------------------------------------------------
// Rename(file, old, new): also into another folder. A file that has the new name is
// replaced, and an empty folder by a folder.
//------------------------------------------------------------------------------
fnc Rename(EE a0, EE a1, EE a2) \s0,s1,s2,s3,s4,s5,s6,s7
{
    s0 = a1
    s1 = a2
    addiu a2, zero, 1
    call Begin(a0, a1, a2)
    if (v0 != zero)
    {
        return v0
    }

    addu a1, zero, zero                     // is there an old one at all?
    call Walk(s0, a1)
    if (v0 != zero)
    {
        return v0
    }

    addu a1, zero, zero
    call Walk(s1, a1)
    addu s7, v0, zero                       // 0 = the new name is taken
    beq v0, zero, :Rename.keep
    nop

    setreg t0, :Missing
    lw t0, $0(t0)
    if (t0 == zero)
    {
        return v0
    }

    Rename.keep:
        setreg t0, :Folder                  // s5, s6 = the new folder
        lw s5, :Cur.Part(t0)
        lw s6, :Cur.Sector(t0)
        jal :IsReal
        nop

        if (v0 != zero)
        {
            return :Error.Busy
        }

        setreg t0, :Name.Length
        lw a2, $0(t0)
        setreg t0, :NewName.Length
        sw a2, $0(t0)
        setreg t0, :Name
        lw a1, $0(t0)
        setreg a0, :NewName
        jal :CopyMemory
        nop

        if (s7 == zero)
        {
            setreg t0, :Entry.Folder        // s1, s2 = what has the name
            lw s1, $0(t0)
            setreg t0, :Entry.Sector
            lw s2, $0(t0)
            call EntryNode()
            if (v0 < 0)
            {
                return v0
            }

            lhu t0, :Node.Mode(v0)
            srl t0, t0, 12
            if (t0 == 1)
            {
                addiu s7, zero, 1           // a folder
                call IsEmpty()
                if (v0 != zero)
                {
                    setreg t0, :Target
                    sw v0, $0(t0)
                    beq zero, zero, :Rename.old
                    nop
                }
            }

            setreg t0, :Target              // what it is about, reported after the kinds
            sw zero, $0(t0)
        }

    Rename.old:
        addu a1, zero, zero
        call Walk(s0, a1)
        if (v0 != zero)
        {
            return v0
        }

        jal :IsReal
        nop

        if (v0 != zero)
        {
            return :Error.Busy
        }

        setreg t0, :Entry.Folder            // s3, s4 = the old inode
        lw s3, $0(t0)
        setreg t0, :Entry.Sector
        lw s4, $0(t0)
        call EntryNode()
        if (v0 < 0)
        {
            return v0
        }

        lhu s0, :Node.Mode(v0)
        srl s0, s0, 12
        bltz s7, :Rename.inside
        nop

        bne s1, s3, :Rename.kinds
        nop

        bne s2, s4, :Rename.kinds
        nop

        return :Error.Busy

    Rename.kinds:
        addiu t0, zero, 1
        beq s0, t0, :Rename.folder
        nop

        beq s7, zero, :Rename.used
        nop

        return :Error.Folder

    Rename.folder:
        bne s7, zero, :Rename.used
        nop

        return :Error.NoFolder

    Rename.used:
        setreg t0, :Target
        lw v0, $0(t0)
        if (v0 != zero)
        {
            return v0
        }

        addu a0, s1, zero
        jal :IsOpen
        addu a1, s2, zero

        if (v0 != zero)
        {
            return :Error.Busy
        }

    Rename.inside:
        addiu t0, zero, 1
        bne s0, t0, :Rename.do
        nop

        call IsInside(s5, s6)
        if (v0 != zero)
        {
            return v0
        }

    Rename.do:
        call Move.Name(s0, s5, s6, s7)
        if (v0 != zero)
        {
            jal :Cancel
            nop

            return v0
        }

        call Commit()
        bne v0, zero, :Rename.end
        nop

        bltz s7, :Rename.end
        nop

        addiu a2, zero, 1                   // what had the name before
        call Empty(s1, s2, a2)
        if (v0 != zero)
        {
            return v0
        }

        call Commit()

    Rename.end:
        nop
}


//------------------------------------------------------------------------------
// Move.Name(kind, part and sector of the new folder, below 0 = the name is new). Entry,
// Folder and Name are those of the old one.
//------------------------------------------------------------------------------
fnc Move.Name(EE a0, EE a1, EE a2, EE a3) \s0,s1,s2,s3,s4,s5,s6
{
    s0 = a0
    s1 = a1
    s2 = a2
    s3 = a3
    setreg t0, :Folder
    lw s4, :Cur.Part(t0)
    lw s5, :Cur.Sector(t0)
    call EntryNode()
    if (v0 < 0)
    {
        return v0
    }

    lw s6, :Node.Self(v0)
    lhu t0, $c(v0)
    sll t1, s0, 12
    or s0, t0, t1                           // part and kind for the name
    addu a0, s1, zero
    jal :SetFolder
    addu a1, s2, zero

    setreg a0, :NewName
    setreg a1, :NewName.Length
    lw a1, $0(a1)
    call Look(a0, a1)
    if (s3 < 0)
    {
        if (v0 != -2)
        {
            return v0
        }

        setreg a0, :NewName
        setreg a1, :NewName.Length
        lw a1, $0(a1)
        call AddEntry(a0, a1, s6, s0)
        if (v0 != zero)
        {
            return v0
        }
    }

    if (s3 >= 0)
    {
        if (v0 != zero)
        {
            return v0
        }

        setreg t0, :Entry.Place             // the name gets the other inode
        lw a0, $0(t0)
        call FolderBlock(a0)
        if (v0 < 0)
        {
            return v0
        }

        addu t2, v0, t9
        sw s6, $0(t2)
        sb s0, :Entry.Part(t2)
        lhu t3, :Entry.Bytes(t2)
        andi t3, t3, $fff
        srl t4, s0, 12
        sll t4, t4, 12
        or t3, t3, t4
        sh t3, :Entry.Bytes(t2)
        addu a0, v0, zero
        jal :Touch
        nop
    }

    addu a0, s4, zero                       // the old name goes
    jal :SetFolder
    addu a1, s5, zero

    setreg a0, :Name
    lw a0, $0(a0)
    setreg a1, :Name.Length
    lw a1, $0(a1)
    call Look(a0, a1)
    if (v0 != zero)
    {
        return v0
    }

    call DeleteEntry()
    if (v0 != zero)
    {
        return v0
    }

    srl t0, s0, 12
    if (t0 != 1)
    {
        return 0
    }

    call Node(s1, s2)                       // ".." of a folder is the new one
    if (v0 < 0)
    {
        return v0
    }

    lw s1, :Node.Self(v0)
    lhu s2, $c(v0)
    andi t1, s0, $ff
    addu t0, s6, zero
    jal :Scale
    nop

    addu a0, t1, zero
    addu a1, t0, zero
    jal :SetFolder
    nop

    setreg a0, :Text.Above
    addiu a1, zero, 2
    call Look(a0, a1)
    if (v0 != zero)
    {
        return v0
    }

    setreg t0, :Entry.Place
    lw a0, $0(t0)
    call FolderBlock(a0)
    if (v0 < 0)
    {
        return v0
    }

    addu t2, v0, t9
    sw s1, $0(t2)
    sb s2, :Entry.Part(t2)
    addu a0, v0, zero
    jal :Touch
    nop

    return 0
}

string Text.Above ".."


//------------------------------------------------------------------------------
// IsInside(folder): is it the one in Entry or below it? Then -16. Keeps Folder and Entry.
//------------------------------------------------------------------------------
fnc IsInside(EE a0, EE a1) \s0,s1,s2,s3,s4,s5,s6
{
    s0 = a0
    s1 = a1
    setreg t0, :Entry.Folder
    lw s2, $0(t0)
    setreg t0, :Entry.Sector
    lw s3, $0(t0)
    setreg t0, :Folder
    lw s4, :Cur.Part(t0)
    lw s5, :Cur.Sector(t0)
    addu s6, zero, zero

    IsInside.next:
        bne s0, s2, :IsInside.above
        nop

        beq s1, s3, :IsInside.end
        addiu s6, zero, :Error.Busy

        addu s6, zero, zero

    IsInside.above:
        setreg t0, :This
        lw t0, $0(t0)
        lw t1, :Mount.RootPart(t0)
        lw t2, :Mount.Root(t0)
        bne s0, t1, :IsInside.look
        nop

        beq s1, t2, :IsInside.end
        nop

    IsInside.look:
        addu a0, s0, zero
        jal :SetFolder
        addu a1, s1, zero

        setreg a0, :Text.Above
        addiu a1, zero, 2
        call Look(a0, a1)
        bne v0, zero, :IsInside.end
        addu s6, v0, zero

        setreg t0, :Entry.Folder
        lw s0, $0(t0)
        setreg t0, :Entry.Sector
        lw s1, $0(t0)
        beq zero, zero, :IsInside.next
        nop

    IsInside.end:
        addu a0, s4, zero
        jal :SetFolder
        addu a1, s5, zero

        setreg t0, :Entry.Folder
        sw s2, $0(t0)
        setreg t0, :Entry.Sector
        sw s3, $0(t0)
        return s6
}


//------------------------------------------------------------------------------
fnc ChangeDir(EE a0, EE a1) \s0
{
    s0 = a1
    addu a2, zero, zero
    call Begin(a0, a1, a2)
    if (v0 != zero)
    {
        return v0
    }

    addiu a1, zero, 1
    call Walk(s0, a1)
    if (v0 != zero)
    {
        return v0
    }

    call EntryNode()
    if (v0 < 0)
    {
        return v0
    }

    lhu t0, :Node.Mode(v0)
    srl t0, t0, 12
    if (t0 != 1)
    {
        return :Error.NoFolder
    }

    setreg t0, :This
    lw t0, $0(t0)
    setreg t1, :Entry.Folder
    lw t1, $0(t1)
    setreg t2, :Entry.Sector
    lw t2, $0(t2)
    sw t1, :Mount.HerePart(t0)
    sw t2, :Mount.Here(t0)
    return 0
}


//------------------------------------------------------------------------------
fnc MakeLink(EE a0, EE a1, EE a2) \s0,s1                // file, text, name
{
    s0 = a1
    s1 = a2
    addiu a2, zero, 1
    call Begin(a0, a1, a2)
    if (v0 != zero)
    {
        return v0
    }

    addu a0, s0, zero
    jal :TextLength
    nop

    if (v0 == zero)
    {
        return :Error.NoEntry
    }

    slti t0, v0, 904
    if (t0 == zero)
    {
        return :Error.LongName
    }

    addu a1, zero, zero
    call Walk(s1, a1)
    if (v0 == zero)
    {
        return :Error.Exists
    }

    setreg t0, :Missing
    lw t0, $0(t0)
    if (t0 == zero)
    {
        return v0
    }

    addiu a0, zero, $41ff
    call Make(a0)
    if (v0 != zero)
    {
        return v0
    }

    call EntryNode()
    if (v0 < 0)
    {
        return v0
    }

    addiu t0, v0, $30

    MakeLink.next:
        lbu t1, $0(s0)
        addiu s0, s0, 1
        sb t1, $0(t0)
        bne t1, zero, :MakeLink.next
        addiu t0, t0, 1

        call Commit()
}


//------------------------------------------------------------------------------
fnc ReadLink(EE a0, EE a1, EE a2, EE a3) \s0,s1,s2      // length of the text
{
    s0 = a1
    s1 = a2
    s2 = a3
    addu a2, zero, zero
    call Begin(a0, a1, a2)
    if (v0 != zero)
    {
        return v0
    }

    addu a1, zero, zero
    call Walk(s0, a1)
    if (v0 != zero)
    {
        return v0
    }

    call EntryNode()
    if (v0 < 0)
    {
        return v0
    }

    lhu t0, :Node.Mode(v0)
    srl t0, t0, 12
    if (t0 != 4)
    {
        return :Error.Argument
    }

    addiu t0, v0, $30
    addu v0, zero, zero

    ReadLink.next:
        beq v0, s2, :ReadLink.end
        addu t1, t0, v0

        lbu t2, $0(t1)
        addu t1, s1, v0
        beq t2, zero, :ReadLink.end
        sb t2, $0(t1)

        beq zero, zero, :ReadLink.next
        addiu v0, v0, 1

    ReadLink.end:
        nop
}


//------------------------------------------------------------------------------
fnc Sync(EE a0)
{
    jal :UseUnit
    nop

    if (v0 != zero)
    {
        return v0
    }

    call Commit()
    if (v0 != zero)
    {
        return v0
    }

    jal :Flush
    nop
}


//------------------------------------------------------------------------------
// Control(file, name, command, ...): devctl
//------------------------------------------------------------------------------
fnc Control(EE a0, EE a1, EE a2) \s0,s1
{
    s0 = a2
    if (s0 == $5003)
    {
        setreg s0, :Files                   // close everything, of every unit
        lw s0, $0(s0)
        setreg s1, :MaxFiles
        lw s1, $0(s1)

    Control.next:
        lw t0, :File.Kind(s0)
        beq t0, zero, :Control.skip
        lw t0, :File.Mount(s0)

        setreg t1, :This
        sw t0, $0(t1)
        call CloseIt(s0)

    Control.skip:
        addiu s1, s1, -1
        bne s1, zero, :Control.next
        addiu s0, s0, :File.Bytes

        return 0
    }

    jal :UseUnit
    nop

    if (v0 != zero)
    {
        return v0
    }

    if (s0 == $5001)
    {
        setreg t0, :This
        lw t0, $0(t0)
        lw t0, :Mount.Shift(t0)
        addiu v0, zero, 1
        sllv v0, v0, t0
        return v0
    }

    if (s0 == $5002)
    {
        call CountFree()
        return v0
    }

    addiu t0, s0, $affc                     // $5004: state, $5005: clears it
    sltiu t0, t0, 2
    if (t0 == zero)
    {
        return :Error.Argument
    }

    addu a0, zero, zero
    addiu a1, zero, :Super
    setreg a2, :Work
    lw a2, $0(a2)
    jal :Load
    addiu a3, zero, 1

    if (v0 != zero)
    {
        return v0
    }

    if (s0 == $5004)
    {
        setreg t0, :Work
        lw t0, $0(t0)
        lw v0, :Super.State(t0)
        return v0
    }

    addiu a0, zero, :Super.State
    addu a1, zero, zero
    call ChangeSuper(a0, a1)
}


//------------------------------------------------------------------------------
// Command(file, command, data, bytes, answer, bytes): ioctl2
//------------------------------------------------------------------------------
fnc Command(EE a0, EE a1, EE a2) \s0,s1,s2,s3,s4        // the answer is at $38(sp)
{
    s1 = a1
    s2 = a2
    jal :UseFile
    nop

    if (v0 < 0)
    {
        return v0
    }

    s0 = v0
    addiu t0, s1, $8fff                     // $7001 to $7006
    sltiu t1, t0, 6
    if (t1 == zero)
    {
        return :Error.Argument
    }

    lw t2, :File.Flags(s0)
    andi t2, t2, 2
    sltiu t0, t0, 4
    if (t0 != zero)
    {
        if (t2 == zero)
        {
            return :Error.Access            // these change something
        }

        call Commit()
        if (v0 != zero)
        {
            return v0
        }
    }

    if (s1 == $7001)
    {
        lw s3, $0(s2)

    Command.zones:
        blez s3, :Command.done
        nop

        call Spare()
        if (v0 < 0)
        {
            return v0
        }

        lw a0, :File.Part(s0)
        lw a1, :File.Sector(s0)
        call Extend(a0, a1, s3)
        if (v0 < 0)
        {
            s3 = v0
            call Commit()
            return s3
        }

        beq zero, zero, :Command.zones
        subu s3, s3, v0
    }

    if (s1 == $7002)
    {
        call Shrink(s0)
        return v0
    }

    lw t0, :File.Sector(s0)
    addiu a1, t0, 2
    lw a0, :File.Part(s0)
    call Block(a0, a1)
    if (v0 < 0)
    {
        return v0
    }

    s3 = v0                                 // the attributes
    if (s1 == $7006)
    {
        lw t0, :File.Attribute(s0)

    Command.look:
        sltiu t1, t0, 1021
        if (t1 == zero)
        {
            return 0
        }

        addu t2, s3, t0
        lhu t1, $2(t2)
        if (t1 == zero)
        {
            return 0
        }

        addu t0, t0, t1
        sw t0, :File.Attribute(s0)
        lbu t3, $0(t2)
        beq t3, zero, :Command.look
        nop

        lw s1, $38(sp)
        s2 = t2
        s4 = t3
        addu a0, s1, zero
        addiu a1, s2, 4
        jal :CopyText
        addu a2, s4, zero

        addiu a0, s1, 256
        addu a1, s2, s4
        addiu a1, a1, 4
        lbu a2, $1(s2)
        jal :CopyText
        nop

        return s4
    }

    addu a0, s2, zero
    jal :TextLength
    nop

    s4 = v0
    addiu t0, v0, -1
    sltiu t0, t0, 255
    if (t0 == zero)
    {
        return :Error.Argument
    }

    call FindAttribute(s3, s2, s4)
    if (s1 == $7003)
    {
        call AddAttribute(s3, s2, s4, v0)
        if (v0 != zero)
        {
            return v0
        }

        beq zero, zero, :Command.done
        nop
    }

    if (v0 == zero)
    {
        return :Error.NoEntry
    }

    if (s1 == $7005)
    {
        lw a0, $38(sp)
        addu a1, v0, s4
        addiu a1, a1, 4
        lbu s4, $1(v0)
        jal :CopyText
        addu a2, s4, zero

        return s4
    }

    lhu t0, $2(v0)                          // $7004: the one before gets its bytes
    beq v0, s3, :Command.first
    nop

    lhu t1, $2(v1)
    addu t1, t1, t0
    beq zero, zero, :Command.deleted
    sh t1, $2(v1)

    Command.first:
        sh zero, $0(v0)

    Command.deleted:
        addu a0, s3, zero
        jal :Touch
        nop

    Command.done:
        call Commit()
}


//------------------------------------------------------------------------------
CopyText:                                   // like CopyMemory, and a zero after it
    addiu sp, sp, -$20
    sw ra, $18(sp)
    addu t0, a0, a2
    sw t0, $10(sp)
    jal :CopyMemory
    nop

    lw t0, $10(sp)
    sb zero, $0(t0)
    lw ra, $18(sp)
    jr ra
    addiu sp, sp, $20


//------------------------------------------------------------------------------
// FindAttribute(list, name, length): v0 = the entry or 0, v1 = the one before
//------------------------------------------------------------------------------
fnc FindAttribute(EE a0, EE a1, EE a2)
{
    addu v1, zero, zero
    addu v0, a0, zero
    addiu t9, a0, 1024

    FindAttribute.next:
        lbu t0, $0(v0)
        bne t0, a2, :FindAttribute.other
        addu t1, zero, zero

    FindAttribute.letter:
        addu t2, a1, t1
        lbu t2, $0(t2)
        addu t3, v0, t1
        lbu t3, $4(t3)
        bne t2, t3, :FindAttribute.other
        addiu t1, t1, 1

        bne t1, a2, :FindAttribute.letter
        nop

        beq zero, zero, :FindAttribute.end
        nop

    FindAttribute.other:
        lhu t0, $2(v0)
        beq t0, zero, :FindAttribute.none
        addu v1, v0, zero

        addu v0, v0, t0
        sltu t0, v0, t9
        bne t0, zero, :FindAttribute.next
        nop

    FindAttribute.none:
        addu v0, zero, zero

    FindAttribute.end:
        nop
}


//------------------------------------------------------------------------------
// AddAttribute(list, name and value, length of the name, the one that has the name or 0)
//------------------------------------------------------------------------------
fnc AddAttribute(EE a0, EE a1, EE a2, EE a3) \s0,s1,s2,s3,s4
{
    s0 = a0
    s1 = a1
    s2 = a2
    if (a3 != zero)
    {
        return :Error.Exists
    }

    addiu a0, s1, 256
    jal :TextLength
    nop

    s3 = v0
    addiu t0, v0, -1
    sltiu t0, t0, 255
    if (t0 == zero)
    {
        return :Error.Argument
    }

    addu t0, s2, s3
    addiu t0, t0, 7
    srl t0, t0, 2
    sll t0, t0, 2                           // bytes that it needs
    addu s4, s0, zero
    addiu t9, s0, 1024

    AddAttribute.next:
        lhu t1, $2(s4)
        if (t1 == zero)
        {
            return :Error.Space
        }

        lbu t2, $0(s4)
        beq t2, zero, :AddAttribute.room
        addu t3, zero, zero

        lbu t4, $1(s4)
        addu t3, t2, t4
        addiu t3, t3, 7
        srl t3, t3, 2
        sll t3, t3, 2

    AddAttribute.room:
        subu t4, t1, t3
        slt t4, t4, t0
        beq t4, zero, :AddAttribute.put
        nop

        addu s4, s4, t1
        sltu t2, s4, t9
        bne t2, zero, :AddAttribute.next
        nop

        return :Error.Space

    AddAttribute.put:
        beq t3, zero, :AddAttribute.fill
        nop

        sh t3, $2(s4)
        subu t1, t1, t3
        addu s4, s4, t3

    AddAttribute.fill:
        sb s2, $0(s4)
        sb s3, $1(s4)
        sh t1, $2(s4)
        addiu a0, s4, 4
        addu a1, s1, zero
        jal :CopyMemory
        addu a2, s2, zero

        addu a0, s4, s2
        addiu a0, a0, 4
        addiu a1, s1, 256
        jal :CopyMemory
        addu a2, s3, zero

        addu a0, s0, zero
        jal :Touch
        nop

        return 0
}


//------------------------------------------------------------------------------
// Shrink(file): gives zones back that are not needed for its size
//------------------------------------------------------------------------------
fnc Shrink(EE a0) \s0,s1,s2,s3,s4
{
    s0 = a0
    lw a0, :File.Part(s0)
    jal :IsOpen                             // no cursor may stay behind the end
    lw a1, :File.Sector(s0)

    Shrink.next:
        call Spare()
        bltz v0, :Shrink.end
        nop

        call FileNode(s0)
        bltz v0, :Shrink.end
        nop

        s4 = v0
        lw t9, :File.Mount(s0)
        lw t9, :Mount.Shift(t9)
        addiu t0, zero, 1
        sllv t0, t0, t9
        addiu t0, t0, -1
        lw t1, :Node.Size(v0)
        lw t2, :Node.SizeHigh(v0)
        addu t1, t1, t0
        sltu t3, t1, t0
        addu t2, t2, t3
        srlv t1, t1, t9
        addiu t3, zero, 32
        subu t3, t3, t9
        sllv t2, t2, t3
        or t1, t1, t2                       // zones that it needs
        lw t2, :Node.Zones(v0)
        lw t3, :Node.Segments(v0)
        subu t2, t2, t3
        subu s1, t2, t1                     // too many
        blez s1, :Shrink.done
        nop

        lw a0, :File.Part(s0)
        lw a1, :File.Sector(s0)
        call Last(a0, a1)
        bltz v0, :Shrink.end
        nop

        slti t0, v1, 2
        bne t0, zero, :Shrink.segment
        sll t0, v1, 3

        addu t0, t0, v0
        lhu a0, $24(t0)
        lw a1, $20(t0)
        lhu a2, $26(t0)
        sltu t1, s1, a2
        bne t1, zero, :Shrink.piece
        addu s2, zero, zero

        addiu s2, zero, 1                   // all of the piece
        addu s1, a2, zero
        sw zero, $20(t0)
        beq zero, zero, :Shrink.free
        sw zero, $24(t0)

    Shrink.piece:
        subu t1, a2, s1
        sh t1, $26(t0)
        addu a1, a1, t1
        addu a2, s1, zero

    Shrink.free:
        s3 = a0
        addu a0, v0, zero
        jal :Touch
        nop

        lw t0, :Node.Zones(s4)
        subu t0, t0, s1
        sw t0, :Node.Zones(s4)
        lw t0, :Node.Entries(s4)
        subu t0, t0, s2
        sw t0, :Node.Entries(s4)
        addu a0, s4, zero
        jal :Touch
        nop

        addu a0, s3, zero
        call FreeZones(a0, a1, a2)
        bltz v0, :Shrink.end
        nop

        beq zero, zero, :Shrink.next
        nop

    Shrink.segment:                         // a segment without a piece
        lw s1, :Node.Data(v0)
        lhu s2, $2c(v0)
        lw t0, :Node.Last(v0)
        lhu a0, $1c(v0)
        jal :Scale
        nop

        addu a1, t0, zero
        call Node(a0, a1)
        bltz v0, :Shrink.end
        nop

        sw zero, :Node.Next(v0)
        sw zero, $14(v0)
        lw t0, :Node.Data(v0)
        lw t1, $2c(v0)
        sw t0, :Node.Last(s4)
        sw t1, $1c(s4)
        addu a0, v0, zero
        jal :Touch
        nop

        lw t0, :Node.Zones(s4)
        addiu t0, t0, -1
        sw t0, :Node.Zones(s4)
        lw t0, :Node.Entries(s4)
        addiu t0, t0, -1
        sw t0, :Node.Entries(s4)
        lw t0, :Node.Segments(s4)
        addiu t0, t0, -1
        sw t0, :Node.Segments(s4)
        addu a0, s4, zero
        jal :Touch
        nop

        addiu a2, zero, 1
        call FreeZones(s2, s1, a2)
        bltz v0, :Shrink.end
        nop

        beq zero, zero, :Shrink.next
        nop

    Shrink.done:
        call Commit()

    Shrink.end:
        nop
}


//==============================================================================
// Time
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

State:                                      // interrupts
    hexcode 0

This:                                       // the mount that is in use
    hexcode 0

Mounts:
    hexcode 0

Files:
    hexcode 0

Buffers:                                    // what the blocks are
    hexcode 0

Blocks:
    hexcode 0

Work:                                       // 4 KB: log, inode that is given back, two paths
    hexcode 0

Age:
    hexcode 0

Missing:                                    // 1 = only the last name of the path is not there
    hexcode 0

Name:
    hexcode 0

Name.Length:
    hexcode 0

Room:                                       // place for a new name
    hexcode 0

Entry.Folder:                               // the inode that was found: part
    hexcode 0

Entry.Sector:
    hexcode 0

Entry.Place:                                // its name in the folder
    hexcode 0

Entry.Before:                               // -1 = it is the first of its 512 bytes
    hexcode 0

Found.Part:                                 // free zone
    hexcode 0

Found.Zone:
    hexcode 0

Map.Part:
    hexcode 0

Target:                                     // error of what already has the new name
    hexcode 0

Partial.Mount:                              // sector in Partial
    hexcode 0

Partial.Part:
    hexcode 0

Partial.Sector:
    hexcode $ffffffff

Folder:                                     // a cursor
    addradd 24

FormatMount:
    addradd 60

Time:
    addradd 4

Bcd:
    addradd 4

NewName.Length:
    hexcode 0

NewName:
    addradd 252

Partial:
    addradd 508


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

Open:
    hexcode $03e00008
    hexcode $24000004

Close:
    hexcode $03e00008
    hexcode $24000005

GetPartition:
    hexcode $03e00008
    hexcode $24000010

AddDrv:
    hexcode $03e00008
    hexcode $24000014

DelDrv:
    hexcode $03e00008
    hexcode $24000015

Ioctl2:
    hexcode $03e00008
    hexcode $24000022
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
