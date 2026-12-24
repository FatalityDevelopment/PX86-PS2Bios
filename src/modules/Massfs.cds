/*******************************************************************************
 MASSFS - files on USB sticks: device "mass"

 mass0: is the first volume that USBMASS found, mass1: the next one. FAT12, FAT16,
 FAT32 with long names, and exFAT, to read and to write.

 Nothing on a stick is trusted: sizes, cluster numbers and the length of chains are
 checked before they are used. A volume that turns out to be damaged is only read
 from then on, and one that does not add up is not touched at all.

 The stick may be pulled out at any time, so the order of writes matters. New clusters
 are marked in the table before anything leads to them, contents are written before
 the size that covers them, and an entry goes before its clusters are given back.
 What can be lost that way is some free space, never the contents of another file.
 ******************************************************************************/

ModuleId:
    hexcode :ModuleId.name
    hexcode $00000101

string ModuleId.name "massfs"


define Error.Missing    -2                 // no such file
define Error.Broken     -5                 // damaged, or the stick does not answer
define Error.Denied     -13                // write protected file
define Error.Busy       -16                // open
define Error.Exists     -17
define Error.Device     -19                // no stick
define Error.NoFolder   -20
define Error.Folder     -21
define Error.Invalid    -22
define Error.TooMany    -24                // files open
define Error.TooLong    -27                // file
define Error.Full       -28
define Error.Protected  -30                // write protected stick, or a damaged one
define Error.NotEmpty   -90
define Error.LongName   -91
define Exfat            64                 // Kind; the others are 12, 16 and 32
define End              -1                 // the last cluster of a file leads there

define Vol.Serial       $00                // of USBMASS, 0 = nothing here
define Vol.Kind         $04
define Vol.Good         $08                // 1 = may be written
define Vol.Bytes        $0c                // of a sector: size, and the same as a power of 2
define Vol.Shift        $10
define Vol.Sectors      $14
define Vol.FatStart     $18
define Vol.FatSize      $1c
define Vol.Copies       $20
define Vol.RootStart    $24                // FAT12 and 16: first sector and number of entries
define Vol.RootCount    $28
define Vol.RootFirst    $2c                // the others: first cluster
define Vol.DataStart    $30
define Vol.CShift       $34                // of a cluster: size as a power of 2, and in bytes
define Vol.CBytes       $38
define Vol.Clusters     $3c                // their numbers are 2 to Clusters + 1
define Vol.Free         $40                // -1 = not known
define Vol.Hint         $44                // where to look for a free one
define Vol.Info         $48                // sector with the number of free ones, or 0
define Vol.Bitmap       $4c                // exFAT: sector where it starts
define Vol.Pages        $50                // exFAT: its table of capital letters
define Vol.WasDirty     $54                // it was not put away properly the last time
define Vol.Marked       $58                // 1 = it says on the stick that it is in use
define Vol.Idle         $5c                // half seconds since the last call
define Vol.Refused      $60                // serial number and error of a volume that is not for us
define Vol.Why          $64
define VolSize          104

// A file or folder that is in use
define Node.Refs        $00
define Node.On          $04                // volume; 0 = the stick is gone
define Node.First       $08                // cluster, 0 = none (or the root folder of FAT12 and 16)
define Node.Size        $0c
define Node.SizeHigh    $10
define Node.Valid       $14                // exFAT: what was written so far; the rest reads as 0
define Node.ValidHigh   $18
define Node.Joined      $1c                // exFAT: clusters lie one behind the other, and the table does not know them
define Node.Attr        $20
define Node.Have        $24                // clusters and the last one; Have is -1 before they were counted
define Node.Tail        $28
define Node.Changed     $2c                // the entry on the stick is out of date
define Node.Limit       $30                // of a folder: entries
define Node.Up          $34                // its entry: first cluster of the folder, and place there. UpIndex -1 = the root folder
define Node.UpJoined    $38
define Node.UpIndex     $3c
define NodeSize         64

// An open file, or a walk through a folder
define File.Of          $00
define File.Mode        $04                // 0 = free
define File.Pos         $08
define File.PosHigh     $0c
define File.Index       $10                // the last place that was looked up; 0 = none
define File.Cluster     $14
define File.At          $18                // folder: next entry
define File.Wants       $1c                // how many free ones a new name takes
define File.Room        $20                // free entries for a new name: first one, or -1
define File.Run         $24                // free ones just before
define File.RunSize     $28
define File.Stop        $2c                // where the used entries end
define File.Mark        $30                // 1 = there is an entry there that says so
define FileSize         52

// What NextItem found
define Item.Named       $00                // length of the name; it is at Found
define Item.IAttr       $04
define Item.IFirst      $08
define Item.ISize       $0c
define Item.ISizeHigh   $10
define Item.IValid      $14
define Item.IValidHigh  $18
define Item.IJoined     $1c
define Item.Made        $20                // date << 16 | time
define Item.Used        $24
define Item.Written     $28
define Item.Index0      $2c                // first entry, the main one, last one
define Item.Index1      $30
define Item.IndexLast   $34
define Item.Short       $38
define ItemSize         68

define Line.Owner       $00
define Line.Block       $04
define Line.Marks       $08
define Line.Stamp       $0c
define LineSize         16

define Units            8
define Nodes.Count      16
define Files.Count      16
define Lines.Count      12                 // of 4 KB

define My.Lock          $00
define My.Err           $04                // of the call that is running
define My.Caller        $08                // its file structure
define My.Cache         $0c
define My.Recent        $10
define My.Stamps        $14
define My.Path          $18                // buffers: path, last name in it, the same in capitals, name of an entry
define My.Name          $1c
define My.Want          $20
define My.Found         $24
define My.NameSize      $28
define My.Set           $2c                // entries of a new name, of an old one
define My.Keep          $30
define My.Need          $34                // how many entries a name takes
define My.Exact         $38                // the name is its short name already; it is one but for small letters
define My.Fits          $3c
define My.Tails         $40                // numbers behind ~ that are taken
define My.Tails2        $44
define My.Hash          $48
define My.Avoid         $4c
define My.Crossed       $50
define My.LastOf        $54                // where the last name was found: volume, folder, and the entry behind it
define My.LastUp        $58
define My.LastAt        $5c
define My.Bits          $60
define My.Short11       $64
define My.Short2        $70
define My.Bcd           $a0
define My.Time          $a8
define My.Here          $b0                // nodes: the folder of the name, and a second one
define My.Other         $f0
define My.Walk          $130
define My.Walk2         $164
define My.It            $198
define My.Old           $1dc
define My.Info          $220
define My.Vols          $240               // the list
define My.Nodes         $244               // the others, at the end of the buffers
define My.Files         $248
define My.Lines         $24c


//==============================================================================
// Start
//==============================================================================

//------------------------------------------------------------------------------
fnc Start(void) \s0
{
    setreg s0, :My
    setreg a0, :Usbmass                     // no USBMASS: there are no volumes
    jal :QueryLibrary
    nop

    beq v0, zero, :Start.end
    addiu v0, zero, 1

    addiu a0, zero, 0
    addiu a1, zero, $340
    jal :AllocMemory
    addiu a2, zero, 0

    sw v0, :My.Vols(s0)
    lw v0, :My.Vols(s0)
    beq v0, zero, :Start.end
    addiu v0, zero, 1

    lw a0, :My.Vols(s0)
    addiu a1, zero, 0
    jal :MemSet
    addiu a2, zero, $340

    setreg a0, :LockParam
    jal :CreateSema
    nop

    setreg a0, :Device                      // there is a device of this name already
    jal :AddDrv
    sw v0, :My.Lock(s0)

    bne v0, zero, :Start.end
    addiu v0, zero, 1

    setreg a0, :ThreadParam
    jal :CreateThread
    nop

    addu a0, v0, zero
    jal :StartThread
    addiu a1, zero, 0

    addu v0, zero, zero

    Start.end:
        nop
}

LockParam:
    hexcode 0
    hexcode 0
    hexcode 1
    hexcode 1

ThreadParam:
    hexcode $2000000
    hexcode 0
    hexcode :Main
    hexcode $1000
    hexcode $50

Usbmass:
    hexcode 0
    hexcode 0
    hexcode $101
    hexcode $6d627375
    hexcode $737361


//------------------------------------------------------------------------------
// "usbmass"
//------------------------------------------------------------------------------
Device:
    hexcode :Text.Mass
    hexcode $10000010
    hexcode $101
    hexcode :Text.UsbSticks
    hexcode :Functions

Functions:
    hexcode :Nothing                        // init
    hexcode :Nothing                        // deinit
    hexcode 0                               // format: never
    hexcode :Open
    hexcode :Close
    hexcode :Read
    hexcode :Write
    hexcode :Seek
    hexcode 0                               // ioctl
    hexcode :Remove
    hexcode :MakeDir
    hexcode :RemoveDir
    hexcode :OpenDir
    hexcode :Close                          // directory
    hexcode :ReadDir
    hexcode :GetStat
    hexcode :ChangeStat
    hexcode :Rename
    hexcode 0                               // chdir
    hexcode :Sync
    hexcode 0                               // mount
    hexcode 0                               // umount
    hexcode :Seek64
    hexcode :Devctl
    hexcode 0                               // symlink
    hexcode 0                               // readlink
    hexcode 0                               // ioctl2


//------------------------------------------------------------------------------
Nothing:
    jr ra
    addu v0, zero, zero


//------------------------------------------------------------------------------
// Half a second after half a second: when a stick was left alone for a while, all that is still in memory goes to it,
// and it is marked as put away
//------------------------------------------------------------------------------
fnc Main(void) \s0,s1
{
    // s0 = v
    setreg s1, :My

    Main.loop:
        setreg a0, $0007a120
        jal :DelayThread
        nop

        jal :WaitSema
        lw a0, :My.Lock(s1)

        lw s0, :My.Vols(s1)

    Main.loop2:
        lw v0, :My.Vols(s1)
        addiu v0, v0, $340
        sltu v0, s0, v0
        beq v0, zero, :Main.done2
        nop

        lw v0, :Vol.Serial(s0)
        beq v0, zero, :Main.skip
        nop

        sw zero, :My.Err(s1)
        jal :CheckVolume
        lw a0, :Vol.Serial(s0)

        beq v0, zero, :Main.skip2
        addu a0, s0, zero

        jal :Drop
        nop

        beq zero, zero, :Main.skip
        nop

    Main.skip2:
        lw v0, :Vol.Idle(s0)
        addiu v0, v0, 1
        sw v0, :Vol.Idle(s0)
        lw v1, :Vol.Idle(s0)
        addiu v0, zero, 3
        bne v1, v0, :Main.skip
        addu a0, s0, zero

        jal :Rest
        nop

    Main.skip:
        beq zero, zero, :Main.loop2
        addiu s0, s0, :VolSize

    Main.done2:
        jal :SignalSema
        lw a0, :My.Lock(s1)

        beq zero, zero, :Main.loop
        nop
}


//==============================================================================
// The calls of the device
//==============================================================================

//------------------------------------------------------------------------------
fnc Open(EE a0, EE a1, EE a2)
{
    addiu sp, sp, -24
    setreg v0, :DoOpen
    sw v0, $10(sp)
    jal :Named
    addiu a3, zero, 0

    addiu sp, sp, 24
}


//------------------------------------------------------------------------------
fnc Remove(EE a0, EE a1)
{
    addiu sp, sp, -24
    setreg v0, :DoRemove
    sw v0, $10(sp)
    addiu a2, zero, 0
    jal :Named
    addiu a3, zero, 0

    addiu sp, sp, 24
}


//------------------------------------------------------------------------------
fnc MakeDir(EE a0, EE a1)
{
    addiu sp, sp, -24
    setreg v0, :DoMakeDir
    sw v0, $10(sp)
    addiu a2, zero, 0
    jal :Named
    addiu a3, zero, 0

    addiu sp, sp, 24
}


//------------------------------------------------------------------------------
fnc RemoveDir(EE a0, EE a1)
{
    addiu sp, sp, -24
    setreg v0, :DoRemove
    sw v0, $10(sp)
    addiu a2, zero, 1
    jal :Named
    addiu a3, zero, 0

    addiu sp, sp, 24
}


//------------------------------------------------------------------------------
fnc OpenDir(EE a0, EE a1)
{
    addiu sp, sp, -24
    setreg v0, :DoOpenDir
    sw v0, $10(sp)
    addiu a2, zero, 0
    jal :Named
    addiu a3, zero, 0

    addiu sp, sp, 24
}


//------------------------------------------------------------------------------
fnc GetStat(EE a0, EE a1, EE a2)
{
    addiu sp, sp, -24
    setreg v0, :DoGetStat
    sw v0, $10(sp)
    jal :Named
    addiu a3, zero, 0

    addiu sp, sp, 24
}


//------------------------------------------------------------------------------
fnc ChangeStat(EE a0, EE a1, EE a2, EE a3)
{
    addiu sp, sp, -24
    setreg v0, :DoChangeStat
    jal :Named
    sw v0, $10(sp)

    addiu sp, sp, 24
}


//------------------------------------------------------------------------------
fnc Rename(EE a0, EE a1, EE a2)
{
    addiu sp, sp, -24
    setreg v0, :DoRename
    sw v0, $10(sp)
    jal :Named
    addiu a3, zero, 0

    addiu sp, sp, 24
}


//------------------------------------------------------------------------------
fnc Sync(EE a0, EE a1)
{
    addiu sp, sp, -24
    setreg v0, :DoSync
    sw v0, $10(sp)
    addiu a2, zero, 0
    jal :Named
    addiu a3, zero, 0

    addiu sp, sp, 24
}


//------------------------------------------------------------------------------
fnc Devctl(EE a0, EE a1, EE a2)
{
    addiu sp, sp, -24
    setreg v0, :DoDevctl
    sw v0, $10(sp)
    jal :Named
    addiu a3, zero, 0

    addiu sp, sp, 24
}


//------------------------------------------------------------------------------
fnc Close(EE a0)
{
    addiu a1, zero, 0
    setreg a3, :DoClose
    jal :Numbered
    addiu a2, zero, 0
}


//------------------------------------------------------------------------------
fnc Read(EE a0, EE a1, EE a2)
{
    setreg a3, :DoRead
    jal :Numbered
    nop
}


//------------------------------------------------------------------------------
fnc Write(EE a0, EE a1, EE a2)
{
    setreg a3, :DoWrite
    jal :Numbered
    nop
}


//------------------------------------------------------------------------------
fnc ReadDir(EE a0, EE a1)
{
    setreg a3, :DoReadDir
    jal :Numbered
    addiu a2, zero, 0
}


//------------------------------------------------------------------------------
fnc Seek(EE a0, EE a1, EE a2)
{
    addiu sp, sp, -24
    addu v0, a1, zero
    sw a2, $10(sp)
    addiu a1, zero, 0
    addu a2, v0, zero
    srl v0, v0, 31
    jal :Seek64
    subu a3, zero, v0

    addiu sp, sp, 24
}


//------------------------------------------------------------------------------
// A call with a path: finds the volume of the unit, and looks at a stick that is new
//------------------------------------------------------------------------------
fnc Named(EE a0, EE a1, EE a2, EE a3) \s0,s1,s2,s3,s4,s5,s6,s7
{
    // s1 = unit/v, s2 = r, s3 = f, s4 = y, s5 = x, s6 = path, s7 = do
    addiu sp, sp, -32
    addu s3, a0, zero
    addu s6, a1, zero
    addu s5, a2, zero
    addu s4, a3, zero
    setreg s0, :My
    lw s7, $68(sp)
    lw s1, $4(s3)
    addu a0, s1, zero                       // may wait for a stick that was just plugged in
    jal :GetVolume
    addiu a1, sp, $10

    addu s2, v0, zero
    jal :WaitSema
    lw a0, :My.Lock(s0)

    sw zero, :My.Err(s0)
    sltiu v0, s1, :Units
    beq v0, zero, :Named.skip
    sw s3, :My.Caller(s0)

    lw v0, :My.Vols(s0)
    addiu v1, zero, :VolSize
    multu s1, v1
    mflo v1
    addu s1, v0, v1
    lw v0, :Vol.Serial(s1)
    beq v0, zero, :Named.skip2
    nop

    bne s2, zero, :Named.skip3
    nop

    lw v0, :Vol.Serial(s1)
    lw v1, $10(sp)
    beq v0, v1, :Named.skip2
    nop

    Named.skip3:
        jal :Drop
        addu a0, s1, zero

    Named.skip2:
        bne s2, zero, :Named.skip4
        nop

        lw v0, :Vol.Serial(s1)
        bne v0, zero, :Named.skip5
        addu a0, s1, zero

        jal :Mount
        addiu a1, sp, $10

        addu s2, v0, zero

    Named.skip5:
        sw zero, :Vol.Idle(s1)

    Named.skip4:
        bne s2, zero, :Named.join
        addu a0, s1, zero

        addu a1, s6, zero
        addu a2, s5, zero
        addu t9, s7, zero
        jalr t9
        addu a3, s4, zero

        beq zero, zero, :Named.join
        addu s2, v0, zero

    Named.skip:
        addiu s2, zero, :Error.Device

    Named.join:
        jal :SignalSema
        lw a0, :My.Lock(s0)

        addu v0, s2, zero
        addiu sp, sp, 32
}


//------------------------------------------------------------------------------
// A call with an open file
//------------------------------------------------------------------------------
fnc Numbered(EE a0, EE a1, EE a2, EE a3) \s0,s1,s2,s3,s4,s5
{
    // s1 = f/r/v, s2 = h, s3 = do, s4 = y, s5 = x
    addu s1, a0, zero
    addu s5, a1, zero
    addu s4, a2, zero
    addu s3, a3, zero
    setreg s0, :My
    jal :WaitSema
    lw a0, :My.Lock(s0)

    sw zero, :My.Err(s0)
    lw s2, $c(s1)
    lw v0, :File.Of(s2)
    lw s1, :Node.On(v0)
    beq s1, zero, :Numbered.skip
    nop

    jal :CheckVolume
    lw a0, :Vol.Serial(s1)

    beq v0, zero, :Numbered.skip
    addu a0, s1, zero

    jal :Drop
    nop

    addiu s1, zero, 0

    Numbered.skip:
        beq s1, zero, :Numbered.skip2
        nop

        sw zero, :Vol.Idle(s1)
        addu a0, s1, zero
        addu a1, s2, zero
        addu a2, s5, zero
        addu t9, s3, zero
        jalr t9
        addu a3, s4, zero

        beq zero, zero, :Numbered.join
        addu s1, v0, zero

    Numbered.skip2:
        setreg v0, :DoClose
        bne s3, v0, :Numbered.join
        addiu s1, zero, :Error.Device

        jal :Release
        addu a0, s2, zero

    Numbered.join:
        jal :SignalSema
        lw a0, :My.Lock(s0)

        addu v0, s1, zero
}


//==============================================================================
// Files
//==============================================================================

//------------------------------------------------------------------------------
// Flags: 1 read, 2 write, $100 append, $200 create, $400 empty it, $800 it must be new
//------------------------------------------------------------------------------
fnc DoOpen(EE a0, EE a1, EE a2) \s0,s1,s2,s3,s4,s5
{
    // s1 = r, s2 = v, s3 = o, s4 = flags, s5 = h
    addu s2, a0, zero
    addu s4, a2, zero
    setreg s0, :My
    jal :Lookup
    addu a0, s2, zero

    addu s1, v0, zero
    bltz s1, :DoOpen.end
    addu v0, s1, zero

    addiu v0, zero, 2
    beq s1, v0, :DoOpen.end
    addiu v0, zero, :Error.Folder

    bne s1, zero, :DoOpen.skip3
    addiu v0, s0, :My.It

    andi v0, s4, $200
    beq v0, zero, :DoOpen.end
    addiu v0, zero, :Error.Missing

    jal :Change
    addu a0, s2, zero

    beq v0, zero, :DoOpen.skip6
    addu a0, s2, zero

    addiu a1, zero, 32
    jal :Create
    addiu a2, zero, 0

    bne v0, zero, :DoOpen.join
    nop

    DoOpen.skip6:
        beq zero, zero, :DoOpen.end
        lw v0, :My.Err(s0)

    DoOpen.skip3:
        andi t0, s4, $a00
        addiu v1, zero, $a00
        bne t0, v1, :DoOpen.skip7
        nop

        beq zero, zero, :DoOpen.end
        addiu v0, zero, :Error.Exists

    DoOpen.skip7:
        lw v1, :Item.IAttr(v0)
        andi v1, v1, 16
        beq v1, zero, :DoOpen.skip8
        nop

        beq zero, zero, :DoOpen.end
        addiu v0, zero, :Error.Folder

    DoOpen.skip8:
        andi v1, s4, 2
        beq v1, zero, :DoOpen.join
        nop

        lw v1, :Vol.Good(s2)
        bne v1, zero, :DoOpen.skip10
        nop

        beq zero, zero, :DoOpen.end
        addiu v0, zero, :Error.Protected

    DoOpen.skip10:
        lw v0, :Item.IAttr(v0)
        andi v0, v0, 1
        bne v0, zero, :DoOpen.end
        addiu v0, zero, :Error.Denied

    DoOpen.join:
        addu a0, s2, zero
        jal :OpenItem
        andi a1, s4, $103

        addu s5, v0, zero
        bne s5, zero, :DoOpen.skip12
        nop

        beq zero, zero, :DoOpen.end
        lw v0, :My.Err(s0)

    DoOpen.skip12:
        andi v1, s4, $402
        addiu v0, zero, $402
        bne v1, v0, :DoOpen.skip13
        lw s3, :File.Of(s5)

        lw v0, :Node.First(s3)
        bne v0, zero, :DoOpen.skip14
        nop

        lw v0, :Node.Size(s3)
        bne v0, zero, :DoOpen.skip14
        nop

        lw v0, :Node.SizeHigh(s3)
        beq v0, zero, :DoOpen.skip13
        nop

    DoOpen.skip14:
        lw v1, :Node.Refs(s3)
        addiu v0, zero, 1
        bne v1, v0, :DoOpen.skip15
        addiu s1, zero, :Error.Busy

        addiu s1, zero, 0
        jal :Change
        addu a0, s2, zero

        beq v0, zero, :DoOpen.skip17
        addu a0, s3, zero

        jal :Empty
        nop

        bne v0, zero, :DoOpen.skip15
        nop

    DoOpen.skip17:
        lw s1, :My.Err(s0)

    DoOpen.skip15:
        beq s1, zero, :DoOpen.skip13
        addu a0, s5, zero

        jal :Release
        nop

        beq zero, zero, :DoOpen.end
        addu v0, s1, zero

    DoOpen.skip13:
        lw v0, :My.Caller(s0)
        sw s5, $c(v0)
        addu v0, zero, zero

    DoOpen.end:
        nop
}


//------------------------------------------------------------------------------
fnc DoClose(EE a0, EE a1) \s0,s1,s2,s3
{
    // s1 = h, s2 = r, s3 = v
    addu s3, a0, zero
    addu s1, a1, zero
    setreg s0, :My
    addiu s2, zero, 0
    lw v0, :File.Mode(s1)
    andi v0, v0, 2
    beq v0, zero, :DoClose.skip
    lw a0, :File.Of(s1)

    jal :Save
    nop

    beq v0, zero, :DoClose.skip3
    addu a0, s3, zero

    jal :Flush
    nop

    bne v0, zero, :DoClose.skip
    nop

    DoClose.skip3:
        lw s2, :My.Err(s0)

    DoClose.skip:
        jal :Release
        addu a0, s1, zero

        addu v0, s2, zero
}


//------------------------------------------------------------------------------
// A file structure for what NextItem found last, 0 if there are too many
//------------------------------------------------------------------------------
fnc OpenItem(EE a0, EE a1) \s0,s1
{
    // s0 = k, s1 = mode
    addu s1, a1, zero
    setreg t2, :My
    addiu t0, t2, :My.It
    addiu v0, t2, :My.Here
    lw v0, :Node.First(v0)
    lw s0, :My.Nodes(t2)
    addiu t1, zero, 0
    addiu v1, zero, :Nodes.Count

    OpenItem.loop:
        beq v1, zero, :OpenItem.done
        nop

        lw t3, :Node.Refs(s0)
        bne t3, zero, :OpenItem.skip
        nop

        beq zero, zero, :OpenItem.join
        addu t1, s0, zero

    OpenItem.skip:
        lw t3, :Node.On(s0)
        bne t3, a0, :OpenItem.join
        nop

        lw t3, :Node.Up(s0)
        bne t3, v0, :OpenItem.join
        nop

        lw t4, :Node.UpIndex(s0)
        lw t3, :Item.Index1(t0)
        beq t4, t3, :OpenItem.done
        nop

    OpenItem.join:
        addiu s0, s0, :NodeSize
        beq zero, zero, :OpenItem.loop
        addiu v1, v1, -1

    OpenItem.done:
        bne v1, zero, :OpenItem.skip3
        nop

        bne t1, zero, :OpenItem.skip4
        addiu v0, zero, :Error.TooMany

        sw v0, :My.Err(t2)
        beq zero, zero, :OpenItem.end
        addu v0, zero, zero

    OpenItem.skip4:
        addu s0, t1, zero
        addu a0, s0, zero
        jal :Fill
        addiu a1, t2, :My.Here

        beq v0, zero, :OpenItem.end
        addu v0, zero, zero

    OpenItem.skip3:
        addu a0, s0, zero
        jal :OpenNode
        addu a1, s1, zero

    OpenItem.end:
        nop
}


//------------------------------------------------------------------------------
fnc OpenNode(EE a0, EE a1) \s0,s1,s2
{
    // s0 = f, s1 = o, s2 = mode
    addu s1, a0, zero
    addu s2, a1, zero
    setreg v1, :My
    lw s0, :My.Files(v1)
    addiu v0, zero, :Files.Count

    OpenNode.loop:
        beq v0, zero, :OpenNode.done
        nop

        lw t0, :File.Mode(s0)
        beq t0, zero, :OpenNode.done
        nop

        addiu s0, s0, :FileSize
        beq zero, zero, :OpenNode.loop
        addiu v0, v0, -1

    OpenNode.done:
        bne v0, zero, :OpenNode.skip
        addiu v0, zero, :Error.TooMany

        sw v0, :My.Err(v1)
        beq zero, zero, :OpenNode.end
        addu v0, zero, zero

    OpenNode.skip:
        addu a0, s0, zero
        addiu a1, zero, 0
        jal :MemSet
        addiu a2, zero, :FileSize

        sw s1, :File.Of(s0)
        lui v0, $1
        or v0, s2, v0
        sw v0, :File.Mode(s0)
        lw v0, :Node.Refs(s1)
        addiu v0, v0, 1
        sw v0, :Node.Refs(s1)
        addu v0, s0, zero

    OpenNode.end:
        nop
}


//------------------------------------------------------------------------------
Release:
    lw v0, :File.Of(a0)
    lw v1, :Node.Refs(v0)
    addiu v1, v1, -1
    sw v1, :Node.Refs(v0)
    jr ra
    sw zero, :File.Mode(a0)


//------------------------------------------------------------------------------
// 1 if what NextItem found is open
//------------------------------------------------------------------------------
IsOpen:
    setreg t1, :My
    lw v0, :My.Nodes(t1)
    addiu t0, zero, :Nodes.Count
    addiu v1, t1, :My.Here
    lw v1, :Node.First(v1)
    addiu t1, t1, :My.It

    IsOpen.loop:
        beq t0, zero, :IsOpen.done
        nop

        lw t2, :Node.Refs(v0)
        beq t2, zero, :IsOpen.skip
        nop

        lw t2, :Node.On(v0)
        bne t2, a0, :IsOpen.skip
        nop

        lw t2, :Node.Up(v0)
        bne t2, v1, :IsOpen.skip
        nop

        lw t3, :Node.UpIndex(v0)
        lw t2, :Item.Index1(t1)
        bne t3, t2, :IsOpen.skip
        nop

        jr ra
        nop

    IsOpen.skip:
        addiu v0, v0, :NodeSize
        beq zero, zero, :IsOpen.loop
        addiu t0, t0, -1

    IsOpen.done:
        jr ra
        addu v0, zero, zero


//------------------------------------------------------------------------------
// All contents go: first the entry, then the clusters
//------------------------------------------------------------------------------
fnc Empty(EE a0) \s0,s1,s2,s3
{
    // s0 = o, s1 = joined, s2 = first, s3 = count
    addu s0, a0, zero
    lw v0, :Node.Joined(s0)
    beq v0, zero, :Empty.skip
    addu a0, s0, zero

    jal :Measure
    nop

    beq v0, zero, :Empty.end
    addu v0, zero, zero

    Empty.skip:
        lw s2, :Node.First(s0)
        lw s1, :Node.Joined(s0)
        lw s3, :Node.Have(s0)
        sw zero, :Node.First(s0)
        sw zero, :Node.Size(s0)
        sw zero, :Node.SizeHigh(s0)
        sw zero, :Node.Valid(s0)
        sw zero, :Node.ValidHigh(s0)
        sw zero, :Node.Joined(s0)
        sw zero, :Node.Have(s0)
        addiu v0, zero, 1
        sw v0, :Node.Changed(s0)
        jal :Save
        addu a0, s0, zero

        beq v0, zero, :Empty.end
        addu v0, zero, zero

        lw a0, :Node.On(s0)
        addu a1, s2, zero
        addu a2, s1, zero
        jal :FreeChain
        addu a3, s3, zero

        jal :Flush
        lw a0, :Node.On(s0)

    Empty.end:
        nop
}


//------------------------------------------------------------------------------
fnc DoRead(EE a0, EE a1, EE a2, EE a3) \s0,s1,s2,s3,s4
{
    // s1 = real, s2 = f, s3 = size, s4 = data
    addu s2, a1, zero
    addu s4, a2, zero
    addu s3, a3, zero
    setreg s0, :My
    lw t1, :File.Of(s2)

    // up to the end of the file
    lw v1, :Node.Size(t1)
    lw v0, :File.Pos(s2)
    subu v0, v1, v0
    lw t0, :Node.SizeHigh(t1)
    lw v1, :File.PosHigh(s2)
    subu t2, t0, v1
    lw t0, :Node.Size(t1)
    lw v1, :File.Pos(s2)
    sltu v1, t0, v1
    subu v1, t2, v1
    bltz v1, :DoRead.skip2
    or t0, v1, v0

    bne t0, zero, :DoRead.skip
    nop

    DoRead.skip2:
        beq zero, zero, :DoRead.end
        addu v0, zero, zero

    DoRead.skip:
        bne v1, zero, :DoRead.skip3
        sltu v1, v0, s3

        beq v1, zero, :DoRead.skip3
        nop

        addu s3, v0, zero

    DoRead.skip3:
        bltz s3, :DoRead.end
        addiu v0, zero, :Error.Invalid

        addiu t0, zero, 0

        // what was never written reads as 0
        lw v1, :Node.Valid(t1)
        lw v0, :File.Pos(s2)
        subu v0, v1, v0
        lw t2, :Node.ValidHigh(t1)
        lw v1, :File.PosHigh(s2)
        subu v1, t2, v1
        lw t2, :Node.Valid(t1)
        lw t1, :File.Pos(s2)
        sltu t1, t2, t1
        subu v1, v1, t1
        bgez v1, :DoRead.skip5
        addu s1, s3, zero

        addiu s1, zero, 0

    DoRead.skip5:
        bne v1, zero, :DoRead.skip6
        sltu v1, v0, s1

        beq v1, zero, :DoRead.skip6
        nop

        addu s1, v0, zero

    DoRead.skip6:
        beq s1, zero, :DoRead.skip7
        addu a0, s2, zero

        addu a1, s4, zero
        addu a2, s1, zero
        jal :Move
        addiu a3, zero, 0

        addu t0, v0, zero
        lw v0, :My.Err(s0)
        beq v0, zero, :DoRead.skip7
        nop

        bne t0, zero, :DoRead.skip7
        nop

        beq zero, zero, :DoRead.end
        lw v0, :My.Err(s0)

    DoRead.skip7:
        bne t0, s1, :DoRead.skip9
        nop

        beq s3, s1, :DoRead.skip9
        addu a0, s4, s1

        addiu a1, zero, 0
        jal :MemSet
        subu a2, s3, s1

        addu a0, s2, zero
        jal :Forward
        subu a1, s3, s1

        addu t0, s3, zero

    DoRead.skip9:
        addu v0, t0, zero

    DoRead.end:
        nop
}


//------------------------------------------------------------------------------
fnc DoWrite(EE a0, EE a1, EE a2, EE a3) \s0,s1,s2,s3,s4,s5,s6,s7,fp
{
    // s1 = f, s2 = o, s3 = n/r, s4 = pos, s5 = old2, s6 = old, s7 = high, fp = v
    addiu sp, sp, -24
    addu fp, a0, zero
    addu s1, a1, zero
    sw a2, $14(sp)
    sw a3, $10(sp)
    setreg s0, :My
    lw s2, :File.Of(s1)
    lw v0, $10(sp)
    beq v0, zero, :DoWrite.end
    addu v0, zero, zero

    lw v0, $10(sp)
    bltz v0, :DoWrite.end
    addiu v0, zero, :Error.Invalid

    jal :Change
    addu a0, fp, zero

    bne v0, zero, :DoWrite.skip3
    nop

    beq zero, zero, :DoWrite.end
    lw v0, :My.Err(s0)

    DoWrite.skip3:
        lw v0, :File.Mode(s1)
        andi v0, v0, $100
        beq v0, zero, :DoWrite.skip4
        nop

        lw v0, :Node.Size(s2)
        sw v0, :File.Pos(s1)
        lw v0, :Node.SizeHigh(s2)
        sw v0, :File.PosHigh(s1)

    DoWrite.skip4:
        lw v1, :Vol.Kind(fp)
        addiu v0, zero, :Exfat
        beq v1, v0, :DoWrite.skip5
        nop

        lw v0, :File.PosHigh(s1)
        bne v0, zero, :DoWrite.skip7
        nop

        lw v1, :File.Pos(s1)
        addiu v0, zero, -1
        bne v1, v0, :DoWrite.skip6
        nop

    DoWrite.skip7:
        beq zero, zero, :DoWrite.end
        addiu v0, zero, :Error.TooLong

    DoWrite.skip6:
        addiu v1, zero, -1                  // 4 GB less one byte
        lw v0, :File.Pos(s1)
        subu v0, v1, v0
        lw v1, $10(sp)
        sltu v0, v0, v1
        beq v0, zero, :DoWrite.skip5
        addiu v1, zero, -1

        lw v0, :File.Pos(s1)
        subu v0, v1, v0
        sw v0, $10(sp)

    DoWrite.skip5:
        // a gap becomes 0
        lw v1, :Node.ValidHigh(s2)
        lw v0, :File.PosHigh(s1)
        sltu v0, v1, v0
        bne v0, zero, :DoWrite.skip10
        nop

        lw v1, :File.PosHigh(s1)
        lw v0, :Node.ValidHigh(s2)
        bne v1, v0, :DoWrite.skip9
        nop

        lw v1, :Node.Valid(s2)
        lw v0, :File.Pos(s1)
        sltu v0, v1, v0
        beq v0, zero, :DoWrite.skip9
        nop

    DoWrite.skip10:
        lw s4, :File.Pos(s1)
        lw s7, :File.PosHigh(s1)
        lw s6, :Node.Size(s2)
        lw s5, :Node.SizeHigh(s2)
        lw v0, :Node.Valid(s2)
        sw v0, :File.Pos(s1)
        lw v0, :Node.ValidHigh(s2)
        sw v0, :File.PosHigh(s1)

    DoWrite.loop:
        lw v0, :File.Pos(s1)
        bne v0, s4, :DoWrite.skip11
        nop

        lw v0, :File.PosHigh(s1)
        beq v0, s7, :DoWrite.skip9
        nop

    DoWrite.skip11:
        lui v1, $1
        lw v0, :File.Pos(s1)
        andi v0, v0, $ffff
        subu s3, v1, v0
        lw v0, :File.PosHigh(s1)
        bne v0, s7, :DoWrite.skip12
        nop

        lw v0, :File.Pos(s1)
        subu v0, s4, v0
        sltu v0, v0, s3
        beq v0, zero, :DoWrite.skip12
        nop

        lw v0, :File.Pos(s1)
        subu s3, s4, v0

    DoWrite.skip12:
        addu a0, s1, zero
        jal :Grow
        addu a1, s3, zero

        bne v0, s3, :DoWrite.skip14
        addu a0, s1, zero

        addiu a1, zero, 0
        addu a2, s3, zero
        jal :Move
        addiu a3, zero, 1

        beq v0, s3, :DoWrite.loop
        nop

    DoWrite.skip14:
        lw s3, :My.Err(s0)
        bne s3, zero, :DoWrite.skip15
        nop

        addiu s3, zero, :Error.Full

    DoWrite.skip15:
        sw s4, :File.Pos(s1)
        sw s7, :File.PosHigh(s1)
        sw s6, :Node.Size(s2)
        sw s5, :Node.SizeHigh(s2)
        lw v1, :Vol.Kind(fp)
        addiu v0, zero, :Exfat
        bne v1, v0, :DoWrite.skip17
        nop

        lw v0, :Node.ValidHigh(s2)
        sltu v0, s5, v0
        bne v0, zero, :DoWrite.skip17
        nop

        lw v0, :Node.ValidHigh(s2)
        bne v0, s5, :DoWrite.skip16
        nop

        lw v0, :Node.Valid(s2)
        sltu v0, s6, v0
        beq v0, zero, :DoWrite.skip16
        nop

    DoWrite.skip17:
        sw s6, :Node.Valid(s2)
        sw s5, :Node.ValidHigh(s2)

    DoWrite.skip16:
        sw zero, :My.Err(s0)                // as it was before
        jal :Cut
        addu a0, s2, zero

        beq zero, zero, :DoWrite.end
        addu v0, s3, zero

    DoWrite.skip9:
        addu a0, s1, zero
        jal :Grow
        lw a1, $10(sp)

        sw v0, $10(sp)
        lw v0, $10(sp)
        bne v0, zero, :DoWrite.skip18
        nop

        beq zero, zero, :DoWrite.end
        lw v0, :My.Err(s0)

    DoWrite.skip18:
        addu a0, s1, zero
        lw a1, $14(sp)
        lw a2, $10(sp)
        jal :Move
        addiu a3, zero, 1

        bne v0, zero, :DoWrite.skip19
        nop

        beq zero, zero, :DoWrite.end
        lw v0, :My.Err(s0)

    DoWrite.skip19:

    DoWrite.end:
        addiu sp, sp, 24
}


//------------------------------------------------------------------------------
// Makes a file long enough for some bytes at its place: how many of them fit, 0 with Err
//------------------------------------------------------------------------------
fnc Grow(EE a0, EE a1) \s0,s1,s2,s3,s4,s5
{
    // s1 = f, s2 = s, s3 = size, s4 = o, s5 = v
    addu s1, a0, zero
    addu s3, a1, zero
    setreg s0, :My
    lw s4, :File.Of(s1)
    lw s5, :Node.On(s4)
    lw s2, :Vol.CShift(s5)
    lw v0, :File.Pos(s1)
    addu v0, v0, s3
    addiu v1, v0, -1
    lw t0, :File.PosHigh(s1)
    lw v0, :File.Pos(s1)
    sltu v0, v1, v0
    addu v0, t0, v0
    srlv t0, v0, s2
    beq t0, zero, :Grow.skip
    nop

    addiu v0, zero, :Error.TooLong
    sw v0, :My.Err(s0)
    beq zero, zero, :Grow.end
    addu v0, zero, zero

    Grow.skip:
        srlv t0, v1, s2
        addiu v1, zero, 32
        subu v1, v1, s2
        sllv v0, v0, v1
        or v0, t0, v0
        addiu a1, v0, 1
        jal :Reach
        addu a0, s4, zero

        bne v0, zero, :Grow.end
        addu v0, s3, zero

        lw v1, :My.Err(s0)
        addiu v0, zero, :Error.Full
        bne v1, v0, :Grow.end
        addu v0, zero, zero

        // a part, if there is some room
        lw v0, :File.Pos(s1)
        srlv t0, v0, s2
        lw v1, :File.PosHigh(s1)
        addiu v0, zero, 32
        subu v0, v0, s2
        sllv v0, v1, v0
        or v0, t0, v0
        lw v1, :Node.Have(s4)
        sltu v1, v0, v1
        bne v1, zero, :Grow.skip4
        nop

        beq zero, zero, :Grow.end
        addu v0, zero, zero

    Grow.skip4:
        lw v1, :Node.Have(s4)
        subu v0, v1, v0
        sllv v0, v0, s2
        lw v1, :File.Pos(s1)
        lw t0, :Vol.CBytes(s5)
        addiu t0, t0, -1
        and v1, v1, t0
        subu v0, v0, v1
        sltu v1, s3, v0
        beq v1, zero, :Grow.skip5
        nop

        addu v0, s3, zero

    Grow.skip5:
        sw zero, :My.Err(s0)

    Grow.end:
        nop
}


//------------------------------------------------------------------------------
Forward:
    lw v0, :File.Pos(a0)
    addu v0, v0, a1
    sw v0, :File.Pos(a0)
    lw v0, :File.Pos(a0)
    sltu v0, v0, a1
    beq v0, zero, :Forward.end
    nop

    lw v0, :File.PosHigh(a0)
    addiu v0, v0, 1
    jr ra
    sw v0, :File.PosHigh(a0)

    Forward.end:
        jr ra
        nop


//------------------------------------------------------------------------------
// Reads or writes at the place of a file. The clusters are there. data 0: writes zeros. How many bytes; fewer with Err
//------------------------------------------------------------------------------
fnc Move(EE a0, EE a1, EE a2, EE a3) \s0,s1,s2,s3,s4,s5,s6,s7,fp
{
    // s1 = n, s2 = index/new/p, s3 = v, s4 = f, s5 = c, s6 = left, s7 = o, fp = data
    addiu sp, sp, -56
    addu s4, a0, zero
    addu fp, a1, zero
    sw a2, $28(sp)
    sw a3, $24(sp)
    setreg s0, :My
    lw s7, :File.Of(s4)
    lw s3, :Node.On(s7)
    lw v0, :Vol.CShift(s3)
    sw v0, $2c(sp)
    addiu v0, zero, 0
    sw v0, $20(sp)
    lw v0, :Vol.CBytes(s3)
    addiu v0, v0, -1
    sw v0, $30(sp)

    Move.loop:
        lw v1, $20(sp)
        lw v0, $28(sp)
        beq v1, v0, :Move.done
        nop

        lw v0, :File.Pos(s4)
        lw v1, $2c(sp)
        srlv t0, v0, v1
        lw v1, :File.PosHigh(s4)
        addiu v0, zero, 32
        lw t1, $2c(sp)
        subu v0, v0, t1
        sllv v0, v1, v0
        or s2, t0, v0
        addu a0, s4, zero
        jal :Locate
        addu a1, s2, zero

        addu s5, v0, zero
        bne s5, zero, :Move.skip
        nop

        lw v0, :My.Err(s0)
        bne v0, zero, :Move.done
        addu a0, s3, zero

        jal :Damage
        nop

        beq zero, zero, :Move.done
        nop

    Move.skip:
        lw v0, :File.Pos(s4)
        lw v1, $30(sp)
        and v0, v0, v1
        sw v0, $18(sp)
        lw v0, :Vol.Bytes(s3)
        addiu v0, v0, -1
        lw v1, $18(sp)
        and v0, v1, v0
        sw v0, $1c(sp)
        lw v1, $20(sp)
        lw v0, $28(sp)
        subu s6, v0, v1
        addu a0, s3, zero
        jal :ClusterSector
        addu a1, s5, zero

        lw v1, :Vol.Shift(s3)
        lw t0, $18(sp)
        srlv v1, t0, v1
        addu v0, v0, v1
        sw v0, $14(sp)
        lw v0, $1c(sp)
        bne v0, zero, :Move.skip3
        sltiu v0, s6, $1000

        bne v0, zero, :Move.skip3
        nop

        beq fp, zero, :Move.skip3
        andi v0, fp, 3

        bne v0, zero, :Move.skip3
        nop

        // many sectors at once, over clusters that lie one behind the other
        lw v0, :Vol.CBytes(s3)
        lw v1, $18(sp)
        subu s1, v0, v1

    Move.loop2:
        sltu v0, s1, s6
        beq v0, zero, :Move.done2
        lui v0, $4

        sltu v0, s1, v0
        beq v0, zero, :Move.done2
        addiu s2, s2, 1

        addu a0, s4, zero
        jal :Locate
        addu a1, s2, zero

        addiu v1, s5, 1
        bne v0, v1, :Move.done2
        addu s5, v0, zero

        lw v0, :Vol.CBytes(s3)
        beq zero, zero, :Move.loop2
        addu s1, s1, v0

    Move.done2:
        sltu v0, s6, s1
        beq v0, zero, :Move.skip5
        sw zero, :My.Err(s0)

        lw v0, :Vol.Bytes(s3)
        subu v0, zero, v0
        and s1, s6, v0

    Move.skip5:
        lw v0, $24(sp)
        sw v0, $10(sp)
        addu a0, s3, zero
        lw a1, $14(sp)
        lw v0, :Vol.Shift(s3)
        srlv a2, s1, v0
        jal :Direct
        addu a3, fp, zero

        bne v0, zero, :Move.join
        nop

        beq zero, zero, :Move.done
        nop

    Move.skip3:
        lw v0, :Vol.Bytes(s3)
        lw v1, $1c(sp)
        subu s1, v0, v1
        sltu v0, s6, s1
        beq v0, zero, :Move.skip7
        nop

        addu s1, s6, zero

    Move.skip7:
        lw v0, $24(sp)
        beq v0, zero, :Move.skip8
        addiu s2, zero, 0

        lw v0, $1c(sp)
        bne v0, zero, :Move.skip8
        nop

        lw v0, $18(sp)
        andi v0, v0, $fff
        bne v0, zero, :Move.skip8
        nop

        lw v0, :Vol.CBytes(s3)
        sltiu v0, v0, $1000
        bne v0, zero, :Move.skip8
        addiu v1, zero, $1000

        lw v0, :Vol.Shift(s3)
        srlv v0, v1, v0
        addiu v0, v0, -1
        lw v1, $14(sp)
        and v0, v1, v0
        bne v0, zero, :Move.skip8
        addu a0, s4, zero

        jal :Beyond
        addu a1, s7, zero

        beq v0, zero, :Move.skip8
        nop

        addiu s2, zero, 1

    Move.skip8:
        beq s2, zero, :Move.skip9
        addu a0, s3, zero

        jal :NewLine
        lw a1, $14(sp)

        beq zero, zero, :Move.join2
        addu s2, v0, zero

    Move.skip9:
        addu a0, s3, zero
        jal :Sector
        lw a1, $14(sp)

        addu s2, v0, zero

    Move.join2:
        beq s2, zero, :Move.done
        nop

        lw v0, $1c(sp)
        addu s2, s2, v0
        lw v0, $24(sp)
        beq v0, zero, :Move.skip11
        nop

        beq fp, zero, :Move.skip12
        addu a0, s2, zero

        addu a1, fp, zero
        jal :MemCopy
        addu a2, s1, zero

        beq zero, zero, :Move.join3
        nop

    Move.skip12:
        addu a0, s2, zero
        addiu a1, zero, 0
        jal :MemSet
        addu a2, s1, zero

    Move.join3:
        addu a0, s3, zero
        jal :Touch
        addu a1, s2, zero

        beq zero, zero, :Move.join
        nop

    Move.skip11:
        addu a0, fp, zero
        addu a1, s2, zero
        jal :MemCopy
        addu a2, s1, zero

    Move.join:
        beq fp, zero, :Move.skip13
        nop

        addu fp, fp, s1

    Move.skip13:
        lw v0, $20(sp)
        addu v0, v0, s1
        sw v0, $20(sp)
        addu a0, s4, zero
        jal :Forward
        addu a1, s1, zero

        lw v0, $24(sp)
        beq v0, zero, :Move.loop
        addiu v0, zero, 1

        sw v0, :Node.Changed(s7)
        lw v1, :Node.SizeHigh(s7)
        lw v0, :File.PosHigh(s4)
        sltu v0, v1, v0
        bne v0, zero, :Move.skip16
        nop

        lw v1, :File.PosHigh(s4)
        lw v0, :Node.SizeHigh(s7)
        bne v1, v0, :Move.skip15
        nop

        lw v1, :Node.Size(s7)
        lw v0, :File.Pos(s4)
        sltu v0, v1, v0
        beq v0, zero, :Move.skip15
        nop

    Move.skip16:
        lw v0, :File.Pos(s4)
        sw v0, :Node.Size(s7)
        lw v0, :File.PosHigh(s4)
        sw v0, :Node.SizeHigh(s7)

    Move.skip15:
        addu a0, s4, zero
        jal :Beyond
        addu a1, s7, zero

        beq v0, zero, :Move.loop
        nop

        lw v0, :File.Pos(s4)
        sw v0, :Node.Valid(s7)
        lw v0, :File.PosHigh(s4)
        beq zero, zero, :Move.loop
        sw v0, :Node.ValidHigh(s7)

    Move.done:
        lw v0, $20(sp)
        addiu sp, sp, 56
}


//------------------------------------------------------------------------------
// 1 if nothing was written yet from the place of the file on
//------------------------------------------------------------------------------
Beyond:
    lw t0, :Node.ValidHigh(a1)
    lw v1, :File.PosHigh(a0)
    sltu v1, t0, v1
    bne v1, zero, :Beyond.skip2
    addiu v0, zero, 0

    lw t0, :File.PosHigh(a0)
    lw v1, :Node.ValidHigh(a1)
    bne t0, v1, :Beyond.skip
    nop

    lw v1, :File.Pos(a0)
    lw t0, :Node.Valid(a1)
    sltu v1, v1, t0
    bne v1, zero, :Beyond.skip
    nop

    Beyond.skip2:
        addiu v0, zero, 1

    Beyond.skip:
        jr ra
        nop


//------------------------------------------------------------------------------
// Seek64(file, nothing, offset, its high half, from where): the new place in two halves
//------------------------------------------------------------------------------
fnc Seek64(EE a0, EE a1, EE a2, EE a3) \s0,s1,s2,s3,s4
{
    // s1 = offset/r2, s2 = high/r, s3 = from, s4 = f
    addu s4, a0, zero
    addu s1, a2, zero
    addu s2, a3, zero
    setreg s0, :My
    lw s3, $38(sp)
    jal :WaitSema
    lw a0, :My.Lock(s0)

    lw v1, $c(s4)
    lw v0, :File.Of(v1)
    addiu t1, zero, 0
    addiu t2, zero, 1
    bne s3, t2, :Seek64.skip
    addiu t0, zero, 0

    lw t1, :File.Pos(v1)
    lw t0, :File.PosHigh(v1)

    Seek64.skip:
        addiu t2, zero, 2
        bne s3, t2, :Seek64.skip2
        nop

        lw t1, :Node.Size(v0)
        lw t0, :Node.SizeHigh(v0)

    Seek64.skip2:
        addu t1, t1, s1
        addu t0, t0, s2
        sltu t2, t1, s1
        addu t0, t0, t2
        addiu s2, zero, :Error.Invalid
        bltz t0, :Seek64.skip3
        addiu s1, zero, -1

        sltiu t2, s3, 3
        beq t2, zero, :Seek64.skip3
        nop

        sw t1, :File.Pos(v1)
        sw t0, :File.PosHigh(v1)
        addu s2, t1, zero
        addu s1, t0, zero

    Seek64.skip3:
        lw v0, :Node.On(v0)
        bne v0, zero, :Seek64.skip4
        nop

        addiu s2, zero, :Error.Device
        addiu s1, zero, -1

    Seek64.skip4:
        jal :SignalSema
        lw a0, :My.Lock(s0)

        addu v0, s2, zero
        addu v1, s1, zero
}


//==============================================================================
// Folders
//==============================================================================

//------------------------------------------------------------------------------
fnc DoOpenDir(EE a0, EE a1) \s0,s1,s2
{
    // s1 = o, s2 = v
    addu s2, a0, zero
    setreg s0, :My
    jal :Lookup
    addu a0, s2, zero

    bgez v0, :DoOpenDir.skip
    nop

    beq zero, zero, :DoOpenDir.end
    nop

    DoOpenDir.skip:
        bne v0, zero, :DoOpenDir.skip2
        nop

        beq zero, zero, :DoOpenDir.end
        addiu v0, zero, :Error.Missing

    DoOpenDir.skip2:
        addiu v1, zero, 1
        bne v0, v1, :DoOpenDir.skip3
        addiu v0, s0, :My.It

        lw v0, :Item.IAttr(v0)
        andi v0, v0, 16
        beq v0, zero, :DoOpenDir.end
        addiu v0, zero, :Error.NoFolder

        addu a0, s2, zero
        jal :OpenItem
        addiu a1, zero, 1

        beq zero, zero, :DoOpenDir.join
        nop

    DoOpenDir.skip3:
        lw s1, :My.Nodes(s0)
        addiu v0, zero, :Nodes.Count

    DoOpenDir.loop:
        beq v0, zero, :DoOpenDir.done
        nop

        lw v1, :Node.Refs(s1)
        beq v1, zero, :DoOpenDir.done
        nop

        addiu s1, s1, :NodeSize
        beq zero, zero, :DoOpenDir.loop
        addiu v0, v0, -1

    DoOpenDir.done:
        beq v0, zero, :DoOpenDir.end
        addiu v0, zero, :Error.TooMany

        addu a0, s2, zero
        jal :Root
        addu a1, s1, zero

        addu a0, s1, zero
        jal :OpenNode
        addiu a1, zero, 1

    DoOpenDir.join:
        bne v0, zero, :DoOpenDir.skip6
        nop

        beq zero, zero, :DoOpenDir.end
        lw v0, :My.Err(s0)

    DoOpenDir.skip6:
        lw v1, :My.Caller(s0)
        sw v0, $c(v1)
        addu v0, zero, zero

    DoOpenDir.end:
        nop
}


//------------------------------------------------------------------------------
// The next entry: 1, or 0 at the end
//------------------------------------------------------------------------------
fnc DoReadDir(EE a0, EE a1, EE a2) \s0,s1,s2,s3,s4
{
    // s1 = to, s2 = i, s3 = v, s4 = h/o
    addu s3, a0, zero
    addu s4, a1, zero
    addu s1, a2, zero
    setreg s0, :My
    jal :NextItem
    addu a0, s4, zero

    addiu v1, zero, 1
    beq v0, v1, :DoReadDir.skip
    nop

    beq zero, zero, :DoReadDir.end
    nop

    DoReadDir.skip:
        addiu s2, s0, :My.It
        lw s4, :File.Of(s4)
        addu a0, s2, zero
        jal :ToStat
        addu a1, s1, zero

        lw v1, :My.Nodes(s0)
        addiu v0, zero, :Nodes.Count

    DoReadDir.loop:
        beq v0, zero, :DoReadDir.done
        nop

        lw t0, :Node.Refs(v1)
        beq t0, zero, :DoReadDir.skip2
        nop

        lw t0, :Node.On(v1)
        bne t0, s3, :DoReadDir.skip2
        nop

        lw t1, :Node.Up(v1)
        lw t0, :Node.First(s4)
        bne t1, t0, :DoReadDir.skip2
        nop

        lw t1, :Node.UpIndex(v1)
        lw t0, :Item.Index1(s2)
        bne t1, t0, :DoReadDir.skip2
        nop

        lw t0, :Node.Size(v1)
        sw t0, $8(s1)
        lw t0, :Node.SizeHigh(v1)
        sw t0, $24(s1)

    DoReadDir.skip2:
        addiu v1, v1, :NodeSize
        beq zero, zero, :DoReadDir.loop
        addiu v0, v0, -1

    DoReadDir.done:
        addiu a0, s1, 64
        addiu a1, zero, 0
        jal :MemSet
        addiu a2, zero, $100

        lw a0, :My.Found(s0)
        lw a1, :Item.Named(s2)
        addiu a2, s1, 64
        jal :ToUtf8
        addiu a3, zero, 255

        bne v0, zero, :DoReadDir.skip3
        nop

        lw v1, :Vol.Kind(s3)
        addiu v0, zero, :Exfat
        beq v1, v0, :DoReadDir.skip3
        addiu a0, s2, :Item.Short

        jal :ShortText
        addiu a1, zero, 0

        lw a0, :My.Found(s0)
        lw a1, :Item.Named(s2)
        addiu a2, s1, 64
        jal :ToUtf8
        addiu a3, zero, 255

    DoReadDir.skip3:
        addiu v0, zero, 1

    DoReadDir.end:
        nop
}


//------------------------------------------------------------------------------
fnc DoGetStat(EE a0, EE a1, EE a2) \s0,s1,s2,s3
{
    // s0 = i, s1 = r, s2 = to, s3 = v
    addu s3, a0, zero
    addu s2, a2, zero
    setreg s0, :My
    jal :Lookup
    addu a0, s3, zero

    addu s1, v0, zero
    bltz s1, :DoGetStat.end
    addu v0, s1, zero

    beq s1, zero, :DoGetStat.end
    addiu v0, zero, :Error.Missing

    addiu v0, zero, 2
    bne s1, v0, :DoGetStat.skip3
    addiu s0, s0, :My.It

    addu a0, s0, zero
    addiu a1, zero, 0
    jal :MemSet
    addiu a2, zero, :ItemSize

    addiu v0, zero, 16
    sw v0, :Item.IAttr(s0)

    DoGetStat.skip3:
        addu a0, s0, zero
        jal :ToStat
        addu a1, s2, zero

        addiu v0, zero, 1
        bne s1, v0, :DoGetStat.skip4
        addu a0, s3, zero

        jal :IsOpen
        nop

        beq v0, zero, :DoGetStat.skip4
        nop

        lw v1, :Node.Size(v0)
        sw v1, $8(s2)
        lw v0, :Node.SizeHigh(v0)
        sw v0, $24(s2)

    DoGetStat.skip4:
        addu v0, zero, zero

    DoGetStat.end:
        nop
}


//------------------------------------------------------------------------------
// The structure for getstat and dread: mode, attributes, size, three times, high half of the size
//------------------------------------------------------------------------------
fnc ToStat(EE a0, EE a1) \s0,s1
{
    // s0 = to, s1 = i
    addu s1, a0, zero
    addu s0, a1, zero
    addu a0, s0, zero
    addiu a1, zero, 0
    jal :MemSet
    addiu a2, zero, 64

    lw v1, :Item.IAttr(s1)
    andi t0, v1, 16
    beq t0, zero, :ToStat.skip
    addiu v0, zero, $21ff

    addiu v0, zero, $11ff

    ToStat.skip:
        andi t0, v1, 1                      // nobody may write
        beq t0, zero, :ToStat.skip2
        addiu t0, zero, -147

        and v0, v0, t0

    ToStat.skip2:
        sw v0, $0(s0)
        andi v0, v1, 16
        bne v0, zero, :ToStat.skip3
        sw v1, $4(s0)

        lw v0, :Item.ISize(s1)
        sw v0, $8(s0)
        lw v0, :Item.ISizeHigh(s1)
        sw v0, $24(s0)

    ToStat.skip3:
        lw a0, :Item.Made(s1)
        jal :ToTime
        addiu a1, s0, 12

        lw a0, :Item.Used(s1)
        jal :ToTime
        addiu a1, s0, 20

        lw a0, :Item.Written(s1)
        jal :ToTime
        addiu a1, s0, 28
}


//------------------------------------------------------------------------------
ToTime:
    beq a0, zero, :ToTime.end
    nop

    andi v0, a0, 31
    sll v0, v0, 1
    sb v0, $1(a1)
    srl v0, a0, 5
    andi v0, v0, 63
    sb v0, $2(a1)
    srl v0, a0, 11
    andi v0, v0, 31
    sb v0, $3(a1)
    srl v0, a0, 16
    andi v0, v0, 31
    sb v0, $4(a1)
    srl v0, a0, 21
    andi v0, v0, 15
    sb v0, $5(a1)
    srl v0, a0, 25
    addiu v0, v0, $7bc
    sb v0, $6(a1)
    srl v0, v0, 8
    jr ra
    sb v0, $7(a1)

    ToTime.end:
        jr ra
        nop


//------------------------------------------------------------------------------
FromTime:
    lbu v1, $6(a0)
    lbu v0, $7(a0)
    sll v0, v0, 8
    or v0, v1, v0
    addiu v0, v0, -1980
    lbu v1, $5(a0)
    sltiu t1, v0, 128                       // 1 January 1980
    beq t1, zero, :FromTime.skip2
    lbu t0, $4(a0)

    addiu t1, v1, -1
    sltiu t1, t1, 12
    beq t1, zero, :FromTime.skip2
    addiu t1, t0, -1

    sltiu t1, t1, 31
    bne t1, zero, :FromTime.skip
    nop

    FromTime.skip2:
        jr ra
        lui v0, $21

    FromTime.skip:
        sll v0, v0, 25
        sll v1, v1, 21
        or v0, v0, v1
        sll v1, t0, 16
        or v1, v0, v1
        lbu v0, $3(a0)
        andi v0, v0, 31
        sll v0, v0, 11
        or v1, v1, v0
        lbu v0, $2(a0)
        andi v0, v0, 63
        sll v0, v0, 5
        or v0, v1, v0
        lbu v1, $1(a0)
        srl v1, v1, 1
        andi v1, v1, 31
        jr ra
        or v0, v0, v1


//------------------------------------------------------------------------------
// Which: 1 mode (only whether it may be written), 2 attributes, 8, $10 and $20 the three times
//------------------------------------------------------------------------------
fnc DoChangeStat(EE a0, EE a1, EE a2, EE a3) \s0,s1,s2,s3,s4,s5,s6,s7,fp
{
    // s1 = attr, s2 = o/written, s3 = v, s4 = made, s5 = which, s6 = used, s7 = from,
    // fp = i
    addiu sp, sp, -24
    addu s3, a0, zero
    addu s7, a2, zero
    addu s5, a3, zero
    setreg s0, :My
    jal :Lookup
    addu a0, s3, zero

    bgez v0, :DoChangeStat.skip
    nop

    beq zero, zero, :DoChangeStat.end
    nop

    DoChangeStat.skip:
        bne v0, zero, :DoChangeStat.skip2
        nop

        beq zero, zero, :DoChangeStat.end
        addiu v0, zero, :Error.Missing

    DoChangeStat.skip2:
        addiu v1, zero, 2
        beq v0, v1, :DoChangeStat.end
        addiu v0, zero, :Error.Invalid

        jal :Change
        addu a0, s3, zero

        bne v0, zero, :DoChangeStat.skip4
        nop

        beq zero, zero, :DoChangeStat.end
        lw v0, :My.Err(s0)

    DoChangeStat.skip4:
        addiu fp, s0, :My.It
        lw s1, :Item.IAttr(fp)
        jal :IsOpen
        addu a0, s3, zero

        addu s2, v0, zero
        beq s2, zero, :DoChangeStat.skip5
        addu a0, s2, zero

        jal :Save
        nop

        bne v0, zero, :DoChangeStat.skip5
        nop

        beq zero, zero, :DoChangeStat.end
        lw v0, :My.Err(s0)

    DoChangeStat.skip5:
        addiu v0, s0, :My.Walk
        sw v0, $10(sp)
        andi v0, s5, 1
        beq v0, zero, :DoChangeStat.skip6
        addiu v0, zero, -2

        and v1, s1, v0
        lw v0, $0(s7)
        andi v0, v0, 146
        sltiu v0, v0, 1
        or s1, v1, v0

    DoChangeStat.skip6:
        andi v0, s5, 2
        beq v0, zero, :DoChangeStat.skip7
        andi v1, s1, 216

        lw v0, $4(s7)
        andi v0, v0, 39
        or s1, v1, v0

    DoChangeStat.skip7:
        beq s2, zero, :DoChangeStat.skip8
        nop

        sw s1, :Node.Attr(s2)

    DoChangeStat.skip8:
        addiu s4, zero, 0
        addiu s6, zero, 0
        andi v0, s5, 8
        beq v0, zero, :DoChangeStat.skip9
        addiu s2, zero, 0

        jal :FromTime
        addiu a0, s7, 12

        addu s4, v0, zero

    DoChangeStat.skip9:
        andi v0, s5, 16
        beq v0, zero, :DoChangeStat.skip10
        addiu a0, s7, 20

        jal :FromTime
        nop

        addu s6, v0, zero

    DoChangeStat.skip10:
        andi v0, s5, 32
        beq v0, zero, :DoChangeStat.skip11
        addiu a0, s7, 28

        jal :FromTime
        nop

        addu s2, v0, zero

    DoChangeStat.skip11:
        lw v1, :Vol.Kind(s3)
        addiu v0, zero, :Exfat
        bne v1, v0, :DoChangeStat.skip12
        nop

        lw a0, $10(sp)
        jal :ReadSet
        lw a1, :Item.Index1(fp)

        bne v0, zero, :DoChangeStat.skip13
        nop

        beq zero, zero, :DoChangeStat.end
        lw v0, :My.Err(s0)

    DoChangeStat.skip13:
        lw v0, :My.Set(s0)
        beq s4, zero, :DoChangeStat.skip14
        sh s1, $4(v0)

        sw s4, $8(v0)
        sb zero, $14(v0)
        sb zero, $16(v0)

    DoChangeStat.skip14:
        beq s2, zero, :DoChangeStat.skip15
        nop

        sw s2, $c(v0)
        sb zero, $15(v0)
        sb zero, $17(v0)

    DoChangeStat.skip15:
        beq s6, zero, :DoChangeStat.skip16
        nop

        sw s6, $10(v0)
        sb zero, $18(v0)

    DoChangeStat.skip16:
        lw a0, $10(sp)
        jal :WriteSet
        lw a1, :Item.Index1(fp)

        bne v0, zero, :DoChangeStat.join
        nop

        beq zero, zero, :DoChangeStat.end
        lw v0, :My.Err(s0)

    DoChangeStat.skip12:
        lw a0, $10(sp)
        jal :Entry
        lw a1, :Item.Index1(fp)

        bne v0, zero, :DoChangeStat.skip18
        nop

        beq zero, zero, :DoChangeStat.end
        lw v0, :My.Err(s0)

    DoChangeStat.skip18:
        beq s4, zero, :DoChangeStat.skip19
        sb s1, $b(v0)

        sb zero, $d(v0)
        sh s4, $e(v0)
        srl v1, s4, 16
        sh v1, $10(v0)

    DoChangeStat.skip19:
        beq s2, zero, :DoChangeStat.skip20
        nop

        sh s2, $16(v0)
        srl v1, s2, 16
        sh v1, $18(v0)

    DoChangeStat.skip20:
        beq s6, zero, :DoChangeStat.skip21
        srl v1, s6, 16

        sh v1, $12(v0)

    DoChangeStat.skip21:
        addu a0, s3, zero
        jal :Touch
        addu a1, v0, zero

    DoChangeStat.join:
        jal :Flush
        addu a0, s3, zero

        bne v0, zero, :DoChangeStat.skip22
        nop

        beq zero, zero, :DoChangeStat.end
        lw v0, :My.Err(s0)

    DoChangeStat.skip22:
        addu v0, zero, zero

    DoChangeStat.end:
        addiu sp, sp, 24
}


//------------------------------------------------------------------------------
fnc DoMakeDir(EE a0, EE a1) \s0,s1,s2,s3,s4,s5,s6,s7
{
    // s1 = v, s2 = c, s3 = p/r, s4 = ok, s5 = up, s6 = o, s7 = n
    addu s1, a0, zero
    setreg s0, :My
    jal :Lookup
    addu a0, s1, zero

    addu s3, v0, zero
    bltz s3, :DoMakeDir.end
    addu v0, s3, zero

    bne s3, zero, :DoMakeDir.end
    addiu v0, zero, :Error.Exists

    jal :Change
    addu a0, s1, zero

    beq v0, zero, :DoMakeDir.skip4
    addu a0, s1, zero

    jal :Prepare
    nop

    bne v0, zero, :DoMakeDir.skip3
    nop

    DoMakeDir.skip4:
        beq zero, zero, :DoMakeDir.end
        lw v0, :My.Err(s0)

    DoMakeDir.skip3:
        addu a0, s1, zero
        jal :Take
        lw a1, :Vol.Hint(s1)

        addu s2, v0, zero
        bne s2, zero, :DoMakeDir.skip5
        nop

        beq zero, zero, :DoMakeDir.end
        lw v0, :My.Err(s0)

    DoMakeDir.skip5:
        addu a0, s1, zero
        jal :Wipe
        addu a1, s2, zero

        addu s4, v0, zero
        beq s4, zero, :DoMakeDir.skip6
        nop

        lw v1, :Vol.Kind(s1)
        addiu v0, zero, :Exfat
        beq v1, v0, :DoMakeDir.skip6
        nop

        // "." and ".." come first in a folder
        addu a0, s1, zero
        jal :ClusterSector
        addu a1, s2, zero

        addu a1, v0, zero
        jal :Sector
        addu a0, s1, zero

        addu s3, v0, zero
        sltu s4, zero, s3
        beq s4, zero, :DoMakeDir.skip6
        addiu s6, s0, :My.Here

        jal :Now
        nop

        addu s7, v0, zero
        lw v1, :Node.UpIndex(s6)
        addiu v0, zero, -1
        bne v1, v0, :DoMakeDir.skip8
        lw s5, :Node.First(s6)

        addiu s5, zero, 0

    DoMakeDir.skip8:
        addu a0, s3, zero
        addiu a1, zero, 1
        addu a2, s2, zero
        jal :Dots
        addu a3, s7, zero

        addiu a0, s3, 32
        addiu a1, zero, 2
        addu a2, s5, zero
        jal :Dots
        addu a3, s7, zero

        addu a0, s1, zero
        jal :Touch
        addu a1, s3, zero

    DoMakeDir.skip6:
        beq s4, zero, :DoMakeDir.skip9
        addu a0, s1, zero

        jal :Flush
        nop

        beq v0, zero, :DoMakeDir.skip9
        addu a0, s1, zero

        addiu a1, zero, 16
        jal :Create
        addu a2, s2, zero

        bne v0, zero, :DoMakeDir.end
        addu v0, zero, zero

    DoMakeDir.skip9:
        lw s3, :My.Err(s0)
        sw zero, :My.Err(s0)
        addu a0, s1, zero
        addu a1, s2, zero
        addiu a2, zero, 1
        jal :FreeChain
        addiu a3, zero, 1

        jal :Flush
        addu a0, s1, zero

        addu v0, s3, zero

    DoMakeDir.end:
        nop
}


//------------------------------------------------------------------------------
fnc Dots(EE a0, EE a1, EE a2, EE a3) \s0,s1,s2,s3
{
    // s0 = p, s1 = time, s2 = c, s3 = n
    addu s0, a0, zero
    addu s3, a1, zero
    addu s2, a2, zero
    addu s1, a3, zero
    addu a0, s0, zero
    addiu a1, zero, 32
    jal :MemSet
    addiu a2, zero, 11

    addiu v0, zero, 46
    sb v0, $0(s0)
    addiu v0, zero, 2
    bne s3, v0, :Dots.skip
    addiu v0, zero, 46

    sb v0, $1(s0)

    Dots.skip:
        addiu v0, zero, 16
        sb v0, $b(s0)
        sh s1, $e(s0)
        srl v1, s1, 16
        lui v0, $ffff
        and v0, s1, v0
        or v0, v1, v0
        sw v0, $10(s0)
        srl v0, s2, 16
        sh v0, $14(s0)
        sh s1, $16(s0)
        srl v0, s1, 16
        sh v0, $18(s0)
        sh s2, $1a(s0)
}


//------------------------------------------------------------------------------
// Removes a file, or with folder = 1 an empty folder
//------------------------------------------------------------------------------
fnc DoRemove(EE a0, EE a1, EE a2) \s0,s1,s2,s3,s4
{
    // s1 = v, s2 = o, s3 = i, s4 = folder
    addu s1, a0, zero
    addu s4, a2, zero
    setreg s0, :My
    jal :Lookup
    addu a0, s1, zero

    bgez v0, :DoRemove.skip
    nop

    beq zero, zero, :DoRemove.end
    nop

    DoRemove.skip:
        bne v0, zero, :DoRemove.skip2
        nop

        beq zero, zero, :DoRemove.end
        addiu v0, zero, :Error.Missing

    DoRemove.skip2:
        addiu v1, zero, 2
        bne v0, v1, :DoRemove.skip3
        nop

        bne s4, zero, :DoRemove.end
        addiu v0, zero, :Error.Busy

        beq zero, zero, :DoRemove.end
        addiu v0, zero, :Error.Folder

    DoRemove.skip3:
        addiu s3, s0, :My.It
        lw v0, :Item.IAttr(s3)
        andi v0, v0, 16
        bne v0, zero, :DoRemove.skip5
        nop

        beq s4, zero, :DoRemove.join
        addiu v0, zero, :Error.NoFolder

        beq zero, zero, :DoRemove.end
        nop

    DoRemove.skip5:
        beq s4, zero, :DoRemove.end
        addiu v0, zero, :Error.Folder

    DoRemove.join:
        jal :IsOpen
        addu a0, s1, zero

        bne v0, zero, :DoRemove.end
        addiu v0, zero, :Error.Busy

        lw v0, :Item.IAttr(s3)
        andi v0, v0, 1
        bne v0, zero, :DoRemove.end
        addiu v0, zero, :Error.Denied

        lw v0, :Vol.Good(s1)
        beq v0, zero, :DoRemove.end
        addiu v0, zero, :Error.Protected

        addiu s2, s0, :My.Other
        addu a0, s2, zero
        jal :Fill
        addiu a1, s0, :My.Here

        bne v0, zero, :DoRemove.skip11
        nop

        beq zero, zero, :DoRemove.end
        lw v0, :My.Err(s0)

    DoRemove.skip11:
        beq s4, zero, :DoRemove.skip12
        addiu a0, s0, :My.Old

        addu a1, s3, zero
        jal :MemCopy
        addiu a2, zero, :ItemSize

        addiu a0, s0, :My.Walk2
        jal :StartWalk
        addu a1, s2, zero

        jal :NextItem
        addiu a0, s0, :My.Walk2

        bgez v0, :DoRemove.skip13
        nop

        beq zero, zero, :DoRemove.end
        nop

    DoRemove.skip13:
        addiu v1, zero, 1
        beq v0, v1, :DoRemove.end
        addiu v0, zero, :Error.NotEmpty

        addu a0, s3, zero
        addiu a1, s0, :My.Old
        jal :MemCopy
        addiu a2, zero, :ItemSize

    DoRemove.skip12:
        lw v0, :Node.Joined(s2)
        beq v0, zero, :DoRemove.skip17
        addu a0, s2, zero

        jal :Measure
        nop

        beq v0, zero, :DoRemove.skip16
        nop

    DoRemove.skip17:
        jal :Change
        addu a0, s1, zero

        bne v0, zero, :DoRemove.skip15
        nop

    DoRemove.skip16:
        beq zero, zero, :DoRemove.end
        lw v0, :My.Err(s0)

    DoRemove.skip15:
        addiu a0, s0, :My.Walk
        jal :Erase
        addu a1, s3, zero

        beq v0, zero, :DoRemove.skip19
        addu a0, s1, zero

        jal :Flush
        nop

        bne v0, zero, :DoRemove.skip18
        nop

    DoRemove.skip19:
        beq zero, zero, :DoRemove.end
        lw v0, :My.Err(s0)

    DoRemove.skip18:
        addu a0, s1, zero
        lw a1, :Node.First(s2)
        lw a2, :Node.Joined(s2)
        jal :FreeChain
        lw a3, :Node.Have(s2)

        jal :Flush
        addu a0, s1, zero

        bne v0, zero, :DoRemove.skip20
        nop

        beq zero, zero, :DoRemove.end
        lw v0, :My.Err(s0)

    DoRemove.skip20:
        addu v0, zero, zero

    DoRemove.end:
        nop
}


//------------------------------------------------------------------------------
// The entry gets a new name, or moves to another folder. The file itself stays where it is.
//------------------------------------------------------------------------------
fnc DoRename(EE a0, EE a1, EE a2) \s0,s1,s2,s3,s4,s5,s6
{
    // s1 = v, s2 = d/i, s3 = new/o, s4 = j, s5 = o2, s6 = folder
    addu s1, a0, zero
    addu s3, a2, zero
    setreg s0, :My
    jal :Lookup
    addu a0, s1, zero

    bgez v0, :DoRename.skip
    nop

    beq zero, zero, :DoRename.end
    nop

    DoRename.skip:
        bne v0, zero, :DoRename.skip2
        nop

        beq zero, zero, :DoRename.end
        addiu v0, zero, :Error.Missing

    DoRename.skip2:
        addiu v1, zero, 2
        beq v0, v1, :DoRename.end
        addiu v0, zero, :Error.Busy

        jal :IsOpen
        addu a0, s1, zero

        bne v0, zero, :DoRename.end
        addiu v0, zero, :Error.Busy

        jal :Change
        addu a0, s1, zero

        bne v0, zero, :DoRename.skip5
        nop

        beq zero, zero, :DoRename.end
        lw v0, :My.Err(s0)

    DoRename.skip5:
        addiu s2, s0, :My.It
        addiu a0, s0, :My.Walk
        jal :Entry
        lw a1, :Item.Index1(s2)

        bne v0, zero, :DoRename.skip6
        nop

        beq zero, zero, :DoRename.end
        lw v0, :My.Err(s0)

    DoRename.skip6:
        lw a0, :My.Keep(s0)
        addu a1, v0, zero
        jal :MemCopy
        addiu a2, zero, 32

        lw v1, :Vol.Kind(s1)
        addiu v0, zero, :Exfat
        bne v1, v0, :DoRename.skip7
        addiu a0, s0, :My.Walk

        lw v0, :Item.Index1(s2)
        jal :Entry
        addiu a1, v0, 1

        bne v0, zero, :DoRename.skip8
        nop

        beq zero, zero, :DoRename.end
        lw v0, :My.Err(s0)

    DoRename.skip8:
        lw v1, :My.Keep(s0)
        addiu a0, v1, 32
        addu a1, v0, zero
        jal :MemCopy
        addiu a2, zero, 32

    DoRename.skip7:
        addiu a0, s0, :My.Old
        addu a1, s2, zero
        jal :MemCopy
        addiu a2, zero, :ItemSize

        addiu a0, s0, :My.Other
        addiu a1, s0, :My.Here
        jal :MemCopy
        addiu a2, zero, :NodeSize

        lw v0, :Item.IAttr(s2)
        andi v0, v0, 16
        sltu s6, zero, v0
        beq s6, zero, :DoRename.skip9       // a folder cannot go into itself
        nop

        lw v0, :Item.IFirst(s2)
        sw v0, :My.Avoid(s0)

    DoRename.skip9:
        addu a0, s1, zero
        jal :Lookup
        addu a1, s3, zero

        bgez v0, :DoRename.skip10
        sw zero, :My.Avoid(s0)

        beq zero, zero, :DoRename.end
        nop

    DoRename.skip10:
        lw v1, :My.Crossed(s0)
        beq v1, zero, :DoRename.skip11
        nop

        beq zero, zero, :DoRename.end
        addiu v0, zero, :Error.Invalid

    DoRename.skip11:
        addiu v1, zero, 2
        bne v0, v1, :DoRename.skip12
        nop

        beq zero, zero, :DoRename.end
        addiu v0, zero, :Error.Exists

    DoRename.skip12:
        addiu s3, s0, :My.Here
        addiu s5, s0, :My.Other
        addiu v1, zero, 1                   // only small letters for capitals, or the other way round?
        bne v0, v1, :DoRename.skip13
        addiu s4, s0, :My.Old

        lw v1, :Node.First(s3)
        lw v0, :Node.First(s5)
        bne v1, v0, :DoRename.skip15
        nop

        lw v1, :Item.Index1(s2)
        lw v0, :Item.Index1(s4)
        beq v1, v0, :DoRename.skip14
        nop

    DoRename.skip15:
        beq zero, zero, :DoRename.end
        addiu v0, zero, :Error.Exists

    DoRename.skip14:
        addiu s2, s0, :My.Walk
        addu a0, s2, zero
        jal :StartWalk
        addu a1, s3, zero

        lw v0, :My.Need(s0)
        sw v0, :File.Wants(s2)
        sw zero, :My.Tails(s0)
        sw zero, :My.Tails2(s0)
        addu a0, s2, zero                   // the whole folder: is there room, which short names are taken
        jal :Scan
        addiu a1, zero, 0

        bgez v0, :DoRename.skip13
        nop

        beq zero, zero, :DoRename.end
        lw v0, :My.Err(s0)

    DoRename.skip13:
        jal :Prepare
        addu a0, s1, zero

        bne v0, zero, :DoRename.skip17
        nop

        beq zero, zero, :DoRename.end
        lw v0, :My.Err(s0)

    DoRename.skip17:
        addiu a0, s0, :My.Walk2
        jal :StartWalk
        addiu a1, s0, :My.Other

        addiu a0, s0, :My.Walk2
        jal :Erase
        addu a1, s4, zero

        bne v0, zero, :DoRename.skip18
        nop

        beq zero, zero, :DoRename.end
        lw v0, :My.Err(s0)

    DoRename.skip18:
        // in one sector both changes are one write. Otherwise the old name goes first: two names for one file would
        // be worse than none.
        lw v0, :Vol.Bytes(s1)
        srl v0, v0, 5
        lw t0, :Node.First(s3)
        lw v1, :Node.First(s5)
        bne t0, v1, :DoRename.skip20
        addiu s2, s0, :My.Walk

        lw t0, :File.Room(s2)
        lw v1, :Item.Index0(s4)
        xor v1, t0, v1
        sltu v1, v1, v0
        beq v1, zero, :DoRename.skip20
        nop

        lw t0, :File.Room(s2)
        lw v1, :My.Need(s0)
        addu v1, t0, v1
        addiu v1, v1, -1
        lw t0, :File.Room(s2)
        xor v1, v1, t0
        sltu v1, v1, v0
        beq v1, zero, :DoRename.skip20
        nop

        lw t0, :Item.IndexLast(s4)
        lw v1, :Item.Index0(s4)
        xor v1, t0, v1
        sltu v0, v1, v0
        bne v0, zero, :DoRename.skip19
        nop

    DoRename.skip20:
        jal :Flush
        addu a0, s1, zero

        bne v0, zero, :DoRename.skip19
        nop

        beq zero, zero, :DoRename.end
        lw v0, :My.Err(s0)

    DoRename.skip19:
        lw v1, :Vol.Kind(s1)
        addiu v0, zero, :Exfat
        bne v1, v0, :DoRename.skip22
        nop

        jal :BuildSet
        lw a0, :My.Keep(s0)

        beq zero, zero, :DoRename.join
        nop

    DoRename.skip22:
        addu a0, s1, zero
        jal :BuildEntries
        lw a1, :My.Keep(s0)

    DoRename.join:
        jal :Store
        addu a0, s1, zero

        bne v0, zero, :DoRename.skip23
        nop

        beq zero, zero, :DoRename.end
        lw v0, :My.Err(s0)

    DoRename.skip23:
        beq s6, zero, :DoRename.skip24
        nop

        lw v1, :Vol.Kind(s1)
        addiu v0, zero, :Exfat
        beq v1, v0, :DoRename.skip24
        nop

        lw v0, :Node.First(s3)
        lw v1, :Node.First(s5)
        beq v0, v1, :DoRename.skip24
        nop

        addu a0, s1, zero                   // the way back leads to the new folder
        jal :ClusterSector
        lw a1, :Item.IFirst(s4)

        addu a1, v0, zero
        jal :Sector
        addu a0, s1, zero

        bne v0, zero, :DoRename.skip25
        nop

        beq zero, zero, :DoRename.end
        lw v0, :My.Err(s0)

    DoRename.skip25:
        lbu t0, $20(v0)
        addiu v1, zero, 46
        bne t0, v1, :DoRename.skip26
        nop

        lbu t0, $21(v0)
        addiu v1, zero, 46
        bne t0, v1, :DoRename.skip26
        nop

        lw t1, :Node.UpIndex(s3)
        addiu t0, zero, -1
        bne t1, t0, :DoRename.skip27
        lw v1, :Node.First(s3)

        addiu v1, zero, 0

    DoRename.skip27:
        srl t0, v1, 16
        sh t0, $34(v0)
        sh v1, $3a(v0)
        addu a0, s1, zero
        jal :Touch
        addu a1, v0, zero

    DoRename.skip26:
        jal :Flush
        addu a0, s1, zero

        bne v0, zero, :DoRename.skip24
        nop

        beq zero, zero, :DoRename.end
        lw v0, :My.Err(s0)

    DoRename.skip24:
        addu v0, zero, zero

    DoRename.end:
        nop
}


//------------------------------------------------------------------------------
fnc DoSync(EE a0) \s0
{
    setreg s0, :My
    jal :Rest
    nop

    bne v0, zero, :DoSync.skip
    nop

    beq zero, zero, :DoSync.end
    lw v0, :My.Err(s0)

    DoSync.skip:
        addu v0, zero, zero

    DoSync.end:
        nop
}


//------------------------------------------------------------------------------
// $5001 bytes of a cluster, $5002 how many are free. 0: the stick will be pulled out, 1: all sticks will
//------------------------------------------------------------------------------
fnc DoDevctl(EE a0, EE a1, EE a2) \s0,s1,s2
{
    // s1 = k/v, s2 = r
    setreg s0, :My
    addiu v0, zero, $5001
    bne a2, v0, :DoDevctl.skip
    addu s1, a0, zero

    beq zero, zero, :DoDevctl.end
    lw v0, :Vol.CBytes(s1)

    DoDevctl.skip:
        addiu v0, zero, $5002
        bne a2, v0, :DoDevctl.skip2
        nop

        lw v1, :Vol.Free(s1)
        addiu v0, zero, -1
        bne v1, v0, :DoDevctl.skip3
        addu a0, s1, zero

        jal :CountFree
        nop

        sw v0, :Vol.Free(s1)

    DoDevctl.skip3:
        lw v0, :My.Err(s0)
        beq v0, zero, :DoDevctl.skip4
        addiu v0, zero, -1

        sw v0, :Vol.Free(s1)
        beq zero, zero, :DoDevctl.end
        lw v0, :My.Err(s0)

    DoDevctl.skip4:
        beq zero, zero, :DoDevctl.end
        lw v0, :Vol.Free(s1)

    DoDevctl.skip2:
        bne a2, zero, :DoDevctl.skip5
        addu a0, s1, zero

        jal :PutAway
        nop

        beq zero, zero, :DoDevctl.end
        nop

    DoDevctl.skip5:
        addiu v0, zero, 1
        bne a2, v0, :DoDevctl.end
        addiu v0, zero, :Error.Invalid

        lw s1, :My.Vols(s0)
        addiu s2, zero, 0

    DoDevctl.loop:
        lw v0, :My.Vols(s0)
        addiu v0, v0, $340
        sltu v0, s1, v0
        beq v0, zero, :DoDevctl.done
        nop

        lw v0, :Vol.Serial(s1)
        beq v0, zero, :DoDevctl.skip7
        addu a0, s1, zero

        jal :PutAway
        nop

        beq v0, zero, :DoDevctl.skip7
        nop

        addu s2, v0, zero

    DoDevctl.skip7:
        beq zero, zero, :DoDevctl.loop
        addiu s1, s1, :VolSize

    DoDevctl.done:
        addu v0, s2, zero

    DoDevctl.end:
        nop
}


//------------------------------------------------------------------------------
fnc PutAway(EE a0) \s0,s1,s2
{
    // s1 = v, s2 = serial
    addu s1, a0, zero
    setreg s0, :My
    sw zero, :My.Err(s0)
    lw s2, :Vol.Serial(s1)
    jal :Rest
    addu a0, s1, zero

    bne v0, zero, :PutAway.skip
    nop

    beq zero, zero, :PutAway.end
    lw v0, :My.Err(s0)

    PutAway.skip:
        jal :Drop
        addu a0, s1, zero

        jal :StopVolume
        addu a0, s2, zero

    PutAway.end:
        nop
}


//==============================================================================
// Names
//==============================================================================

//------------------------------------------------------------------------------
// Lookup(volume, path): 1 found: Here is its folder, It the entry. 0 not found, but the folder is there. 2 the root
// folder. Or an error.
//------------------------------------------------------------------------------
fnc Lookup(EE a0, EE a1) \s0,s1,s2,s3,s4,s5
{
    // s1 = p, s2 = o, s3 = d, s4 = v, s5 = i
    addu s4, a0, zero
    setreg s0, :My
    jal :Straight
    addu a0, a1, zero

    bne v0, zero, :Lookup.skip
    nop

    beq zero, zero, :Lookup.end
    lw v0, :My.Err(s0)

    Lookup.skip:
        addiu s2, s0, :My.Here
        addiu s3, s0, :My.Walk
        addiu s5, s0, :My.It
        lw s1, :My.Path(s0)
        addu a0, s4, zero
        jal :Root
        addu a1, s2, zero

        sw zero, :My.Crossed(s0)
        lbu v0, $0(s1)
        beq v0, zero, :Lookup.end
        addiu v0, zero, 2

    Lookup.loop:
        jal :Part
        addu a0, s1, zero

        addu s1, v0, zero
        bne s1, zero, :Lookup.skip3
        nop

        beq zero, zero, :Lookup.end
        lw v0, :My.Err(s0)

    Lookup.skip3:
        jal :ShortForm
        addu a0, s4, zero

        addu a0, s3, zero
        jal :StartWalk
        addu a1, s2, zero

        // programs often take files in the order of the folder: first look behind the last one
        addiu v0, zero, 0
        lw v1, :My.LastOf(s0)
        bne v1, s4, :Lookup.skip4
        nop

        lw t0, :My.LastUp(s0)
        lw v1, :Node.First(s2)
        bne t0, v1, :Lookup.skip4
        nop

        lw v1, :My.LastAt(s0)
        beq v1, zero, :Lookup.skip4
        nop

        lw v0, :My.LastAt(s0)
        sw v0, :File.At(s3)
        addu a0, s3, zero
        jal :Scan
        addiu a1, zero, 1

    Lookup.skip4:
        bne v0, zero, :Lookup.skip5
        addu a0, s3, zero

        jal :StartWalk
        addu a1, s2, zero

        lw v0, :My.Need(s0)
        sw v0, :File.Wants(s3)
        sw zero, :My.Tails(s0)
        sw zero, :My.Tails2(s0)
        addu a0, s3, zero
        jal :Scan
        addiu a1, zero, 1

    Lookup.skip5:
        addiu v1, zero, 1
        bne v0, v1, :Lookup.skip6
        nop

        sw s4, :My.LastOf(s0)
        lw v1, :Node.First(s2)
        sw v1, :My.LastUp(s0)
        lw v1, :Item.IndexLast(s5)
        addiu v1, v1, 1
        sw v1, :My.LastAt(s0)

    Lookup.skip6:
        bltz v0, :Lookup.skip8
        nop

        lbu v1, $0(s1)
        bne v1, zero, :Lookup.skip7
        nop

    Lookup.skip8:
        beq zero, zero, :Lookup.end
        nop

    Lookup.skip7:
        beq v0, zero, :Lookup.end
        addiu v0, zero, :Error.Missing

        lw v0, :Item.IAttr(s5)
        andi v0, v0, 16
        beq v0, zero, :Lookup.end
        addiu v0, zero, :Error.NoFolder

        lw v1, :Item.IFirst(s5)
        lw v0, :My.Avoid(s0)
        bne v1, v0, :Lookup.skip11
        addiu v0, zero, 1

        sw v0, :My.Crossed(s0)

    Lookup.skip11:
        addu a0, s2, zero
        jal :Fill
        addu a1, s2, zero

        bne v0, zero, :Lookup.skip12
        nop

        beq zero, zero, :Lookup.end
        lw v0, :My.Err(s0)

    Lookup.skip12:
        beq zero, zero, :Lookup.loop
        addiu s1, s1, 1

    Lookup.end:
        nop
}


//------------------------------------------------------------------------------
// The path without empty parts, "." and "..", into Path
//------------------------------------------------------------------------------
fnc Straight(EE a0) \s0,s1,s2,s3,s4
{
    // s1 = from, s2 = n, s3 = to, s4 = end
    addu s1, a0, zero
    setreg s0, :My
    lw s3, :My.Path(s0)
    lw v0, :My.Path(s0)
    addiu s4, v0, $3e8

    Straight.loop2:
        lbu v1, $0(s1)
        addiu v0, zero, 47
        beq v1, v0, :Straight.skip
        nop

        lbu v1, $0(s1)
        addiu v0, zero, 92
        bne v1, v0, :Straight.done2
        nop

    Straight.skip:
        beq zero, zero, :Straight.loop2
        addiu s1, s1, 1

    Straight.done2:
        lbu v0, $0(s1)
        beq v0, zero, :Straight.done
        addiu s2, zero, 0

    Straight.loop3:
        addu v0, s1, s2
        lbu v0, $0(v0)
        beq v0, zero, :Straight.done3
        addu v0, s1, s2

        lbu v1, $0(v0)
        addiu v0, zero, 47
        beq v1, v0, :Straight.done3
        addu v0, s1, s2

        lbu v1, $0(v0)
        addiu v0, zero, 92
        beq v1, v0, :Straight.done3
        nop

        beq zero, zero, :Straight.loop3
        addiu s2, s2, 1

    Straight.done3:
        addiu v0, zero, 1
        bne s2, v0, :Straight.skip3
        nop

        lbu v1, $0(s1)
        addiu v0, zero, 46
        bne v1, v0, :Straight.skip3
        nop

        beq zero, zero, :Straight.loop2
        addiu s1, s1, 1

    Straight.skip3:
        addiu v0, zero, 2
        bne s2, v0, :Straight.skip4
        nop

        lbu v1, $0(s1)
        addiu v0, zero, 46
        bne v1, v0, :Straight.skip4
        nop

        lbu v1, $1(s1)
        addiu v0, zero, 46
        bne v1, v0, :Straight.skip4
        nop

        addiu s1, s1, 2

    Straight.loop4:
        lw v0, :My.Path(s0)
        beq s3, v0, :Straight.loop2
        nop

        addiu s3, s3, -1
        lbu v1, $0(s3)
        addiu v0, zero, 47
        bne v1, v0, :Straight.loop4
        nop

        beq zero, zero, :Straight.loop2
        nop

    Straight.skip4:
        addu v0, s3, s2
        sltu v0, v0, s4
        bne v0, zero, :Straight.skip6
        addiu v0, zero, :Error.LongName

        sw v0, :My.Err(s0)
        beq zero, zero, :Straight.end
        addu v0, zero, zero

    Straight.skip6:
        lw v0, :My.Path(s0)
        beq s3, v0, :Straight.skip7
        addiu v0, zero, 47

        sb v0, $0(s3)
        addiu s3, s3, 1

    Straight.skip7:
        addu a0, s3, zero
        addu a1, s1, zero
        jal :MemCopy
        addu a2, s2, zero

        addu s3, s3, s2
        beq zero, zero, :Straight.loop2
        addu s1, s1, s2

    Straight.done:
        sb zero, $0(s3)
        addiu v0, zero, 1

    Straight.end:
        nop
}


//------------------------------------------------------------------------------
// The next name of the path, from UTF-8 into Name, and in capitals into Want. The place behind it; 0 if it cannot be a name.
//------------------------------------------------------------------------------
fnc Part(EE a0) \s0,s1,s2,s3,s4,s5,s6
{
    // s1 = c, s2 = p, s3 = n, s4 = k, s5 = hash, s6 = v
    addu s2, a0, zero
    setreg s0, :My
    addiu s3, zero, 0
    addiu v0, zero, :Error.Invalid
    sw v0, :My.Err(s0)

    Part.loop:
        lbu v0, $0(s2)
        beq v0, zero, :Part.loop3
        nop

        lbu v1, $0(s2)
        addiu v0, zero, 47
        beq v1, v0, :Part.loop3
        nop

        lbu s1, $0(s2)
        sltiu v0, s1, 32
        bne v0, zero, :Part.skip2
        addiu s2, s2, 1

        addiu v0, zero, 34
        beq s1, v0, :Part.skip2
        addiu v0, zero, 42

        beq s1, v0, :Part.skip2
        addiu v0, zero, 58

        beq s1, v0, :Part.skip2
        addiu v0, zero, 60

        beq s1, v0, :Part.skip2
        addiu v0, zero, 62

        beq s1, v0, :Part.skip2
        addiu v0, zero, 63

        beq s1, v0, :Part.skip2
        addiu v0, zero, 124

        bne s1, v0, :Part.skip
        nop

    Part.skip2:
        beq zero, zero, :Part.end
        addu v0, zero, zero

    Part.skip:
        sltiu v0, s1, 128
        bne v0, zero, :Part.skip3
        addiu v1, zero, 1

        sltiu v0, s1, 224
        bne v0, zero, :Part.skip4
        addiu t0, zero, 128

        addiu v1, zero, 2
        addiu t0, zero, $800

    Part.skip4:
        sltiu v0, s1, 240
        bne v0, zero, :Part.skip5
        nop

        addiu v1, zero, 3
        lui t0, $1

    Part.skip5:
        sltiu v0, s1, 194
        bne v0, zero, :Part.skip7
        sltiu v0, s1, 245

        bne v0, zero, :Part.skip6
        nop

    Part.skip7:
        beq zero, zero, :Part.end
        addu v0, zero, zero

    Part.skip6:
        addiu v0, zero, 63
        srlv v0, v0, v1
        and s1, s1, v0

    Part.loop2:
        beq v1, zero, :Part.done2
        nop

        lbu v0, $0(s2)
        andi t2, v0, 192
        addiu t1, zero, 128
        beq t2, t1, :Part.skip8
        nop

        beq zero, zero, :Part.end
        addu v0, zero, zero

    Part.skip8:
        sll t1, s1, 6
        andi v0, v0, 63
        or s1, t1, v0
        addiu s2, s2, 1
        beq zero, zero, :Part.loop2
        addiu v1, v1, -1

    Part.done2:
        sltu v0, s1, t0
        bne v0, zero, :Part.skip10
        lui v0, $11

        sltu v0, s1, v0
        beq v0, zero, :Part.skip10
        srl v1, s1, 11

        addiu v0, zero, 27
        bne v1, v0, :Part.skip9
        nop

    Part.skip10:
        beq zero, zero, :Part.end
        addu v0, zero, zero

    Part.skip9:
        lui v0, $1
        sltu v0, s1, v0
        bne v0, zero, :Part.skip3
        sltiu v0, s3, 255

        bne v0, zero, :Part.skip12
        addiu v0, zero, :Error.LongName

        sw v0, :My.Err(s0)
        beq zero, zero, :Part.end
        addu v0, zero, zero

    Part.skip12:
        lui v0, $ffff
        addu s1, s1, v0
        lw v1, :My.Name(s0)
        sll v0, s3, 1
        addu v1, v1, v0
        srl v0, s1, 10
        ori v0, v0, $d800
        sh v0, $0(v1)
        addiu s3, s3, 1
        andi v0, s1, $3ff
        ori s1, v0, $dc00

    Part.skip3:
        sltiu v0, s3, 255
        bne v0, zero, :Part.skip13
        addiu v0, zero, :Error.LongName

        sw v0, :My.Err(s0)
        beq zero, zero, :Part.end
        addu v0, zero, zero

    Part.skip13:
        lw v1, :My.Name(s0)
        sll v0, s3, 1
        addu v0, v1, v0
        sh s1, $0(v0)
        beq zero, zero, :Part.loop
        addiu s3, s3, 1

    Part.loop3:
        beq s3, zero, :Part.done3
        nop

        lw v1, :My.Name(s0)
        sll v0, s3, 1
        addu v0, v1, v0
        lhu v1, $fffe(v0)
        addiu v0, zero, 46
        beq v1, v0, :Part.skip14
        nop

        lw v1, :My.Name(s0)
        sll v0, s3, 1
        addu v0, v1, v0
        lhu v1, $fffe(v0)
        addiu v0, zero, 32
        bne v1, v0, :Part.done3
        nop

    Part.skip14:
        beq zero, zero, :Part.loop3
        addiu s3, s3, -1

    Part.done3:
        beq s3, zero, :Part.end
        addu v0, zero, zero

        lw v1, :My.Name(s0)
        sll v0, s3, 1
        addu v0, v1, v0
        sh zero, $0(v0)
        sw s3, :My.NameSize(s0)
        lw s6, $b4(s0)
        addiu s4, zero, 0
        addiu s5, zero, 0

    Part.loop4:
        beq s4, s3, :Part.done4
        addu a0, s6, zero

        lw v1, :My.Name(s0)
        sll v0, s4, 1
        addu v0, v1, v0
        jal :Capital
        lhu a1, $0(v0)

        addu s1, v0, zero
        lw v1, :My.Want(s0)
        sll v0, s4, 1
        addu v0, v1, v0
        sh s1, $0(v0)
        jal :Turn16
        addu a0, s5, zero

        andi v1, s1, 255
        addu v0, v0, v1
        jal :Turn16
        andi a0, v0, $ffff

        srl v1, s1, 8
        addu v0, v0, v1
        andi s5, v0, $ffff
        beq zero, zero, :Part.loop4
        addiu s4, s4, 1

    Part.done4:
        sw s5, :My.Hash(s0)
        sw zero, :My.Err(s0)
        addu v0, s2, zero

    Part.end:
        nop
}


//------------------------------------------------------------------------------
Turn16:
    sll v0, a0, 15
    andi v0, v0, $8000
    srl v1, a0, 1
    jr ra
    or v0, v0, v1


//------------------------------------------------------------------------------
// UTF-16 to UTF-8, up to size bytes and a 0. 0 if it had to be cut.
//------------------------------------------------------------------------------
ToUtf8:
    addu t0, a2, a3
    sll v0, a1, 1
    addu v0, a0, v0

    ToUtf8.loop:
        beq a0, v0, :ToUtf8.done
        nop

        lhu t1, $0(a0)
        addiu a0, a0, 2
        srl t3, t1, 10
        addiu t2, zero, 54
        bne t3, t2, :ToUtf8.skip
        lhu v1, $0(a0)

        beq a0, v0, :ToUtf8.skip
        srl t3, v1, 10

        addiu t2, zero, 55
        bne t3, t2, :ToUtf8.skip
        nop

        andi t1, t1, $3ff
        sll t2, t1, 10
        lui t1, $1
        addu t1, t2, t1
        andi v1, v1, $3ff
        addu t1, t1, v1
        addiu a0, a0, 2

    ToUtf8.skip:
        sltiu v1, t1, 128
        bne v1, zero, :ToUtf8.skip2
        addiu a1, zero, 1

        addiu a1, zero, 2

    ToUtf8.skip2:
        sltiu v1, t1, $800
        bne v1, zero, :ToUtf8.skip3
        nop

        addiu a1, zero, 3

    ToUtf8.skip3:
        lui v1, $1
        sltu v1, t1, v1
        bne v1, zero, :ToUtf8.skip4
        nop

        addiu a1, zero, 4

    ToUtf8.skip4:
        addu v1, a2, a1
        sltu v1, t0, v1
        beq v1, zero, :ToUtf8.skip5
        nop

        sb zero, $0(a2)
        jr ra
        addu v0, zero, zero

    ToUtf8.skip5:
        addiu v1, zero, 1
        bne a1, v1, :ToUtf8.skip6
        nop

        beq zero, zero, :ToUtf8.join
        sb t1, $0(a2)

    ToUtf8.skip6:
        addu v1, a1, zero

    ToUtf8.loop2:
        addiu t2, zero, 1
        beq v1, t2, :ToUtf8.done2
        addiu v1, v1, -1

        addu t3, a2, v1
        andi t2, t1, 63
        ori t2, t2, 128
        sb t2, $0(t3)
        beq zero, zero, :ToUtf8.loop2
        srl t1, t1, 6

    ToUtf8.done2:
        addiu t2, zero, 240
        addiu v1, zero, 4
        subu v1, v1, a1
        sllv v1, t2, v1
        or v1, t1, v1
        sb v1, $0(a2)

    ToUtf8.join:
        beq zero, zero, :ToUtf8.loop
        addu a2, a2, a1

    ToUtf8.done:
        sb zero, $0(a2)
        jr ra
        addiu v0, zero, 1


//------------------------------------------------------------------------------
// A capital letter: exFAT has a table, for the others these ranges
//------------------------------------------------------------------------------
Capital:
    sltiu v0, a1, 128
    beq v0, zero, :Capital.skip
    addiu v0, a1, -97

    sltiu v0, v0, 26
    bne v0, zero, :Capital.end
    addiu v0, a1, -32

    jr ra
    addu v0, a1, zero

    Capital.skip:
        lw v0, :Vol.Pages(a0)
        beq v0, zero, :Capital.skip3
        nop

        lw v1, :Vol.Pages(a0)
        srl v0, a1, 8
        addu v0, v1, v0
        lbu v0, $0(v0)
        bne v0, zero, :Capital.skip4
        nop

        jr ra
        addu v0, a1, zero

    Capital.skip4:
        lw v1, :Vol.Pages(a0)
        addiu v1, v1, $100
        addiu v0, v0, -1
        sll v0, v0, 9
        addu v0, v1, v0
        andi v1, a1, 255
        sll v1, v1, 1
        addu v0, v0, v1
        jr ra
        lhu v0, $0(v0)

    Capital.skip3:
        setreg v0, :Letters

    Capital.loop:
        lhu v1, $2(v0)
        sltu v1, v1, a1
        beq v1, zero, :Capital.done
        nop

        beq zero, zero, :Capital.loop
        addiu v0, v0, 6

    Capital.done:
        lhu v1, $0(v0)
        sltu v1, a1, v1
        beq v1, zero, :Capital.skip5
        nop

        jr ra
        addu v0, a1, zero

    Capital.skip5:
        lhu v0, $4(v0)
        addiu v1, zero, 1                   // capital and small letter take turns, the capital is even
        bne v0, v1, :Capital.skip6
        nop

        addiu v0, zero, -2
        jr ra
        and v0, a1, v0

    Capital.skip6:
        addiu v1, zero, 2                   // it is odd
        bne v0, v1, :Capital.skip7
        nop

        addiu v0, a1, -1
        jr ra
        ori v0, v0, 1

    Capital.skip7:
        addu v0, a1, v0
        jr ra
        andi v0, v0, $ffff

    Capital.end:
        jr ra
        nop

Letters:
    // first, last, what to add
    hexcode $00f600e0
    hexcode $00f8ffe0
    hexcode $ffe000fe
    hexcode $00ff00ff
    hexcode $01000079
    hexcode $0001012f
    hexcode $01370132
    hexcode $01390001
    hexcode $00020148
    hexcode $0177014a
    hexcode $01790001
    hexcode $0002017e
    hexcode $01dc01cd
    hexcode $01de0002
    hexcode $000101ef
    hexcode $021f01f8
    hexcode $02220001
    hexcode $00010233
    hexcode $03ac03ac
    hexcode $03adffda
    hexcode $ffdb03af
    hexcode $03c103b1
    hexcode $03c3ffe0
    hexcode $ffe003cb
    hexcode $03cc03cc
    hexcode $03cdffc0
    hexcode $ffc103ce
    hexcode $03ef03d8
    hexcode $04300001
    hexcode $ffe0044f
    hexcode $045f0450
    hexcode $0460ffb0
    hexcode $00010481
    hexcode $04bf048a
    hexcode $04c10001
    hexcode $000204ce
    hexcode $052f04d0
    hexcode $05610001
    hexcode $ffd00586
    hexcode $1e951e00
    hexcode $1ea00001
    hexcode $00011eff
    hexcode $217f2170
    hexcode $24d0fff0
    hexcode $ffe624e9
    hexcode $ff5aff41
    hexcode $ffffffe0
    hexcode $0000ffff


//------------------------------------------------------------------------------
// Makes the short name of Name, and says how many entries it takes
//------------------------------------------------------------------------------
fnc ShortForm(EE a0) \s0,s1,s2
{
    // s1 = n, s2 = v
    addu s2, a0, zero
    setreg s0, :My
    addiu a0, s0, :My.Short11
    addiu a1, zero, 32
    jal :MemSet
    addiu a2, zero, 11

    addiu t2, zero, 1
    addiu t1, zero, 1
    lw s1, :My.NameSize(s0)
    addiu t0, zero, 0
    addu t3, s1, zero

    ShortForm.loop:
        beq t0, s1, :ShortForm.done
        nop

        lw v1, :My.Name(s0)
        sll v0, t0, 1
        addu v0, v1, v0
        lhu v1, $0(v0)
        addiu v0, zero, 46
        bne v1, v0, :ShortForm.skip
        nop

        addu t3, t0, zero

    ShortForm.skip:
        beq zero, zero, :ShortForm.loop
        addiu t0, t0, 1

    ShortForm.done:
        addiu t0, zero, 0

    ShortForm.loop2:
        lw v1, :My.Name(s0)
        sll v0, t0, 1
        addu v0, v1, v0
        lhu v0, $0(v0)
        addiu v1, zero, 46
        bne v0, v1, :ShortForm.done2
        nop

        addiu t0, t0, 1
        beq zero, zero, :ShortForm.loop2
        addiu t1, zero, 0

    ShortForm.done2:
        sltu v0, t3, t0
        beq v0, zero, :ShortForm.skip2
        nop

        addu t3, s1, zero

    ShortForm.skip2:
        addiu v0, zero, 0
        addiu v1, zero, 8

    ShortForm.loop3:
        beq t0, s1, :ShortForm.done3
        nop

        lw t5, :My.Name(s0)
        sll t4, t0, 1
        addu t4, t5, t4
        bne t0, t3, :ShortForm.skip3
        lhu t4, $0(t4)

        addiu v0, zero, 8
        addiu v1, zero, 11
        beq zero, zero, :ShortForm.loop3
        addiu t0, t0, 1

    ShortForm.skip3:
        addiu t5, t4, -97
        sltiu t5, t5, 26
        beq t5, zero, :ShortForm.skip4
        addiu t0, t0, 1

        addiu t4, t4, -32
        addiu t2, zero, 0

    ShortForm.skip4:
        addiu t5, zero, 32
        beq t4, t5, :ShortForm.skip6
        addiu t5, zero, 46

        bne t4, t5, :ShortForm.skip5
        nop

    ShortForm.skip6:
        beq zero, zero, :ShortForm.loop3
        addiu t1, zero, 0

    ShortForm.skip5:
        sltiu t5, t4, 128
        beq t5, zero, :ShortForm.skip8
        addiu t5, zero, 43

        beq t4, t5, :ShortForm.skip8
        addiu t5, zero, 44

        beq t4, t5, :ShortForm.skip8
        addiu t5, zero, 59

        beq t4, t5, :ShortForm.skip8
        addiu t5, zero, 61

        beq t4, t5, :ShortForm.skip8
        addiu t5, zero, 91

        beq t4, t5, :ShortForm.skip8
        addiu t5, zero, 93

        bne t4, t5, :ShortForm.skip7
        nop

    ShortForm.skip8:
        addiu t4, zero, 95
        addiu t1, zero, 0

    ShortForm.skip7:
        bne v0, v1, :ShortForm.skip9
        nop

        beq zero, zero, :ShortForm.loop3
        addiu t1, zero, 0

    ShortForm.skip9:
        addiu t5, s0, :My.Short11
        addu t5, t5, v0
        sb t4, $0(t5)
        beq zero, zero, :ShortForm.loop3
        addiu v0, v0, 1

    ShortForm.done3:
        lbu v1, :My.Short11(s0)
        addiu v0, zero, 32
        bne v1, v0, :ShortForm.skip10
        addiu v0, zero, 95

        sb v0, :My.Short11(s0)
        addiu t1, zero, 0

    ShortForm.skip10:
        sw t1, :My.Fits(s0)
        beq t2, zero, :ShortForm.skip11
        addiu v0, zero, 0

        beq t1, zero, :ShortForm.skip11
        nop

        addiu v0, zero, 1

    ShortForm.skip11:
        sw v0, :My.Exact(s0)
        sw zero, :My.Tails(s0)
        sw zero, :My.Tails2(s0)

        // a second one with 4 digits from the whole name, if many begin the same way
        addiu a0, s0, :My.Short2
        addiu a1, s0, :My.Short11
        jal :MemCopy
        addiu a2, zero, 11

        lbu v1, $71(s0)
        addiu v0, zero, 32
        bne v1, v0, :ShortForm.skip12
        addiu t0, zero, 2

        addiu t0, zero, 1

    ShortForm.skip12:
        addiu v0, zero, 12

    ShortForm.loop4:
        addiu v1, s0, :My.Short2
        addu t2, v1, t0
        setreg t1, :Digits
        lw v1, :My.Hash(s0)
        srlv v1, v1, v0
        andi v1, v1, 15
        addu v1, t1, v1
        lbu v1, $0(v1)
        sb v1, $0(t2)
        addiu v0, v0, -4
        bgez v0, :ShortForm.loop4
        addiu t0, t0, 1

    ShortForm.loop5:
        sltiu v0, t0, 8
        beq v0, zero, :ShortForm.done5
        addiu v0, s0, :My.Short2

        addu v1, v0, t0
        addiu v0, zero, 32
        sb v0, $0(v1)
        beq zero, zero, :ShortForm.loop5
        addiu t0, t0, 1

    ShortForm.done5:
        lw v1, :Vol.Kind(s2)
        addiu v0, zero, :Exfat
        bne v1, v0, :ShortForm.skip13
        addiu v1, s1, 14

        addiu v0, zero, 15
        divu v1, v0
        mflo v0
        addiu v0, v0, 2
        beq zero, zero, :ShortForm.end
        sw v0, :My.Need(s0)

    ShortForm.skip13:
        addiu v0, zero, 1
        sw v0, :My.Need(s0)
        lw v0, :My.Exact(s0)
        bne v0, zero, :ShortForm.end
        nop

        addiu v1, s1, 12
        addiu v0, zero, 13
        divu v1, v0
        mflo v0
        addiu v0, v0, 1
        sw v0, :My.Need(s0)

    ShortForm.end:
        nop
}

Digits:
    hexcode :Text.Abcdef


//------------------------------------------------------------------------------
// Notes which numbers behind ~ are taken, if the entry has the same short name otherwise
//------------------------------------------------------------------------------
fnc NoteTail(EE a0) \s0,s1,s2
{
    // s1 = short
    addu s1, a0, zero
    setreg s0, :My
    lw s2, :My.Tails(s0)
    addu a0, s1, zero
    addiu a1, s0, :My.Short11
    jal :TailOf
    addiu a2, zero, 6

    or v0, s2, v0
    sw v0, :My.Tails(s0)
    lw s2, :My.Tails2(s0)
    addu a0, s1, zero
    addiu a1, s0, :My.Short2
    jal :TailOf
    addiu a2, zero, 6

    or v0, s2, v0
    sw v0, :My.Tails2(s0)
}


//------------------------------------------------------------------------------
TailOf:
    addiu v0, zero, 0

    TailOf.loop:
        sltu v1, v0, a2
        beq v1, zero, :TailOf.done
        addu v1, a1, v0

        lbu t0, $0(v1)
        addiu v1, zero, 32
        beq t0, v1, :TailOf.done
        addu v1, a0, v0

        lbu t0, $0(v1)
        addu v1, a1, v0
        lbu v1, $0(v1)
        beq t0, v1, :TailOf.skip
        nop

        jr ra
        addu v0, zero, zero

    TailOf.skip:
        beq zero, zero, :TailOf.loop
        addiu v0, v0, 1

    TailOf.done:
        addu v1, a0, v0
        lbu v1, $1(v1)
        addu v0, a0, v0
        lbu t0, $0(v0)
        addiu v0, zero, 126
        bne t0, v0, :TailOf.skip3
        addiu v1, v1, -48

        sltiu v0, v1, 10
        beq v0, zero, :TailOf.skip3
        nop

        lbu t0, $8(a0)
        lbu v0, $8(a1)
        bne t0, v0, :TailOf.skip3
        nop

        lbu t0, $9(a0)
        lbu v0, $9(a1)
        bne t0, v0, :TailOf.skip3
        nop

        lbu v0, $a(a0)
        lbu t0, $a(a1)
        beq v0, t0, :TailOf.skip2
        nop

    TailOf.skip3:
        jr ra
        addu v0, zero, zero

    TailOf.skip2:
        addiu v0, zero, 1
        jr ra
        sllv v0, v0, v1


//------------------------------------------------------------------------------
// Puts the first free number into the short name
//------------------------------------------------------------------------------
fnc AddTail(void) \s0,s1
{
    // s1 = a
    setreg s0, :My
    lw v0, :My.Fits(s0)
    bne v0, zero, :AddTail.end
    nop

    addiu s1, s0, :My.Short11
    lw v0, :My.Tails(s0)
    andi t1, v0, 30
    addiu t0, zero, 30
    bne t1, t0, :AddTail.skip2
    addiu v1, zero, 4

    addu a0, s1, zero
    addiu a1, s0, :My.Short2
    jal :MemCopy
    addiu a2, zero, 11

    lw v0, :My.Tails2(s0)
    addiu v1, zero, 9

    AddTail.skip2:
        addiu t0, zero, 1

    AddTail.loop:
        srlv t1, v0, t0
        andi t1, t1, 1
        beq t1, zero, :AddTail.done
        sltu t1, t0, v1

        beq t1, zero, :AddTail.done
        nop

        beq zero, zero, :AddTail.loop
        addiu t0, t0, 1

    AddTail.done:
        addiu v0, zero, 0

    AddTail.loop2:
        sltiu v1, v0, 6
        beq v1, zero, :AddTail.done2
        addu v1, s1, v0

        lbu t1, $0(v1)
        addiu v1, zero, 32
        beq t1, v1, :AddTail.done2
        nop

        beq zero, zero, :AddTail.loop2
        addiu v0, v0, 1

    AddTail.done2:
        addu t1, s1, v0
        addiu v1, zero, 126
        sb v1, $0(t1)
        addu v0, s1, v0
        addiu v1, t0, 48
        sb v1, $1(v0)

    AddTail.end:
        nop
}


//------------------------------------------------------------------------------
// A short name as text into Found. low: bits of the entry for small letters: 8 name, 16 ending
//------------------------------------------------------------------------------
fnc ShortText(EE a0, EE a1) \s0,s1,s2,s3,s4,s5
{
    // s1 = k, s2 = c, s3 = n, s4 = short, s5 = low
    addu s4, a0, zero
    addu s5, a1, zero
    setreg s0, :My
    addiu s3, zero, 0
    addiu s1, zero, 0

    ShortText.loop:
        addiu v0, zero, 11
        beq s1, v0, :ShortText.done
        addiu v0, zero, 8

        bne s1, v0, :ShortText.skip
        nop

        lbu v1, $8(s4)
        addiu v0, zero, 32
        beq v1, v0, :ShortText.skip
        srl s5, s5, 1

        lw v1, :My.Found(s0)
        sll v0, s3, 1
        addu v1, v1, v0
        addiu v0, zero, 46
        sh v0, $0(v1)
        addiu s3, s3, 1

    ShortText.skip:
        addu v0, s4, s1
        lbu s2, $0(v0)
        addiu v0, zero, 5
        bne s2, v0, :ShortText.skip3
        nop

        bne s1, zero, :ShortText.skip3
        nop

        addiu s2, zero, 229

    ShortText.skip3:
        addiu v0, zero, 32
        bne s2, v0, :ShortText.skip4
        sltiu v0, s1, 8

        beq v0, zero, :ShortText.skip6
        addu a0, s4, s1

        addiu v0, zero, 8
        jal :Blank
        subu a1, v0, s1

        bne v0, zero, :ShortText.skip5
        nop

    ShortText.skip6:
        sltiu v0, s1, 8
        bne v0, zero, :ShortText.skip4
        addu a0, s4, s1

        addiu v0, zero, 11
        jal :Blank
        subu a1, v0, s1

        beq v0, zero, :ShortText.skip4
        nop

    ShortText.skip5:
        beq zero, zero, :ShortText.loop
        addiu s1, s1, 1

    ShortText.skip4:
        sltiu v0, s2, 128
        bne v0, zero, :ShortText.skip7
        nop

        setreg v0, :Codepage
        addiu v1, s2, -128
        sll v1, v1, 1
        addu v0, v0, v1
        beq zero, zero, :ShortText.join
        lhu s2, $0(v0)

    ShortText.skip7:
        andi v0, s5, 8
        beq v0, zero, :ShortText.join
        addiu v0, s2, -65

        sltiu v0, v0, 26
        beq v0, zero, :ShortText.join
        nop

        addiu s2, s2, 32

    ShortText.join:
        lw v1, :My.Found(s0)
        sll v0, s3, 1
        addu v0, v1, v0
        sh s2, $0(v0)
        addiu s3, s3, 1
        beq zero, zero, :ShortText.loop
        addiu s1, s1, 1

    ShortText.done:
        lw v1, :My.Found(s0)
        sll v0, s3, 1
        addu v0, v1, v0
        sh zero, $0(v0)
        sw s3, :My.It(s0)
}


//------------------------------------------------------------------------------
Blank:

    Blank.loop:
        beq a1, zero, :Blank.done
        nop

        lbu v1, $0(a0)
        addiu v0, zero, 32
        bne v1, v0, :Blank.end
        addu v0, zero, zero

        addiu a0, a0, 1
        beq zero, zero, :Blank.loop
        addiu a1, a1, -1

    Blank.done:
        jr ra
        addiu v0, zero, 1

    Blank.end:
        jr ra
        nop

Codepage:
    // characters $80 to $ff of code page 437
    hexcode $00fc00c7
    hexcode $00e200e9
    hexcode $00e000e4
    hexcode $00e700e5
    hexcode $00eb00ea
    hexcode $00ef00e8
    hexcode $00ec00ee
    hexcode $00c500c4
    hexcode $00e600c9
    hexcode $00f400c6
    hexcode $00f200f6
    hexcode $00f900fb
    hexcode $00d600ff
    hexcode $00a200dc
    hexcode $00a500a3
    hexcode $019220a7
    hexcode $00ed00e1
    hexcode $00fa00f3
    hexcode $00d100f1
    hexcode $00ba00aa
    hexcode $231000bf
    hexcode $00bd00ac
    hexcode $00a100bc
    hexcode $00bb00ab
    hexcode $25922591
    hexcode $25022593
    hexcode $25612524
    hexcode $25562562
    hexcode $25632555
    hexcode $25572551
    hexcode $255c255d
    hexcode $2510255b
    hexcode $25342514
    hexcode $251c252c
    hexcode $253c2500
    hexcode $255f255e
    hexcode $2554255a
    hexcode $25662569
    hexcode $25502560
    hexcode $2567256c
    hexcode $25642568
    hexcode $25592565
    hexcode $25522558
    hexcode $256b2553
    hexcode $2518256a
    hexcode $2588250c
    hexcode $258c2584
    hexcode $25802590
    hexcode $00df03b1
    hexcode $03c00393
    hexcode $03c303a3
    hexcode $03c400b5
    hexcode $039803a6
    hexcode $03b403a9
    hexcode $03c6221e
    hexcode $222903b5
    hexcode $00b12261
    hexcode $22642265
    hexcode $23212320
    hexcode $224800f7
    hexcode $221900b0
    hexcode $221a00b7
    hexcode $00b2207f
    hexcode $00a025a0


//==============================================================================
// Entries of a folder
//==============================================================================

//------------------------------------------------------------------------------
// The root folder as a node
//------------------------------------------------------------------------------
fnc Root(EE a0, EE a1) \s0,s1
{
    // s0 = o, s1 = v
    addu s1, a0, zero
    addu s0, a1, zero
    addu a0, s0, zero
    addiu a1, zero, 0
    jal :MemSet
    addiu a2, zero, :NodeSize

    sw s1, :Node.On(s0)
    lw v0, :Vol.RootFirst(s1)
    sw v0, :Node.First(s0)
    addiu v0, zero, -1
    sw v0, :Node.Have(s0)
    addiu v0, zero, -1
    sw v0, :Node.UpIndex(s0)
    addiu v0, zero, 16
    sw v0, :Node.Attr(s0)
    lui v0, $1
    sw v0, :Node.Limit(s0)
    lw v1, :Vol.Kind(s1)
    addiu v0, zero, :Exfat
    bne v1, v0, :Root.skip
    lui v0, $4

    sw v0, :Node.Limit(s0)

    Root.skip:
        lw v0, :Node.First(s0)
        bne v0, zero, :Root.end
        nop

        lw v0, :Vol.RootCount(s1)
        sw v0, :Node.Limit(s0)

    Root.end:
        nop
}


//------------------------------------------------------------------------------
// What NextItem found as a node. up: its folder, may be the same node.
//------------------------------------------------------------------------------
fnc Fill(EE a0, EE a1) \s0,s1,s2,s3,s4,s5
{
    // s0 = o, s1 = i, s2 = v, s3 = refs, s4 = joined, s5 = first
    addu s0, a0, zero
    setreg v0, :My
    lw s2, :Node.On(a1)
    lw s5, :Node.First(a1)
    lw s4, :Node.Joined(a1)
    lw s3, :Node.Refs(s0)
    addiu s1, v0, :My.It
    addu a0, s0, zero
    addiu a1, zero, 0
    jal :MemSet
    addiu a2, zero, :NodeSize

    sw s2, :Node.On(s0)
    sw s3, :Node.Refs(s0)
    sw s5, :Node.Up(s0)
    sw s4, :Node.UpJoined(s0)
    lw v0, :Item.Index1(s1)
    sw v0, :Node.UpIndex(s0)
    addiu v0, zero, -1
    sw v0, :Node.Have(s0)
    lw v0, :Item.IFirst(s1)
    sw v0, :Node.First(s0)
    lw v0, :Item.ISize(s1)
    sw v0, :Node.Size(s0)
    lw v0, :Item.ISizeHigh(s1)
    sw v0, :Node.SizeHigh(s0)
    lw v0, :Item.IValid(s1)
    sw v0, :Node.Valid(s0)
    lw v0, :Item.IValidHigh(s1)
    sw v0, :Node.ValidHigh(s0)
    lw v0, :Item.IJoined(s1)
    sw v0, :Node.Joined(s0)
    lw v0, :Item.IAttr(s1)
    sw v0, :Node.Attr(s0)
    lui v0, $1
    sw v0, :Node.Limit(s0)
    lw v1, :Vol.Kind(s2)
    addiu v0, zero, :Exfat
    bne v1, v0, :Fill.skip
    nop

    lw v0, :Item.ISize(s1)
    srl v0, v0, 5
    sw v0, :Node.Limit(s0)
    lw v0, :Item.ISizeHigh(s1)
    bne v0, zero, :Fill.skip3
    lui v1, $80

    lw v0, :Node.Limit(s0)
    sltu v0, v1, v0
    beq v0, zero, :Fill.skip
    nop

    Fill.skip3:
        lui v0, $80
        sw v0, :Node.Limit(s0)

    Fill.skip:
        // the first cluster must be one, and so must all if they lie one behind the other
        addiu t0, zero, 0
        lw v0, :Node.First(s0)
        beq v0, zero, :Fill.skip4
        nop

        lw v0, :Node.First(s0)
        addiu v1, v0, -2
        lw v0, :Vol.Clusters(s2)
        sltu v0, v1, v0
        bne v0, zero, :Fill.skip4
        nop

        addiu t0, zero, 1

    Fill.skip4:
        lw v0, :Node.First(s0)
        bne v0, zero, :Fill.skip5
        addiu t1, zero, 0

        lw v0, :Node.Attr(s0)
        andi v0, v0, 16
        bne v0, zero, :Fill.skip7
        nop

        lw v1, :Node.Size(s0)
        lw v0, :Node.SizeHigh(s0)
        or v0, v1, v0
        beq v0, zero, :Fill.skip6
        nop

    Fill.skip7:
        addiu t1, zero, 1

    Fill.skip6:
        beq t1, zero, :Fill.skip5
        nop

        addiu t0, zero, 1

    Fill.skip5:
        lw v0, :Node.Joined(s0)
        beq v0, zero, :Fill.skip8
        nop

        bne t0, zero, :Fill.skip8
        nop

        lw v0, :Vol.CShift(s2)
        lw t1, :Node.Size(s0)
        lw v1, :Vol.CBytes(s2)
        addu v1, t1, v1
        addiu t1, v1, -1
        lw t2, :Node.SizeHigh(s0)
        lw v1, :Node.Size(s0)
        sltu v1, t1, v1
        addu v1, t2, v1
        srlv t2, t1, v0
        addiu t1, zero, 32
        subu t1, t1, v0
        sllv t1, v1, t1
        srlv v0, v1, v0
        bne v0, zero, :Fill.skip10
        or t1, t2, t1

        lw v0, :Vol.Clusters(s2)
        addiu v0, v0, 2
        lw v1, :Node.First(s0)
        subu v0, v0, v1
        sltu v0, v0, t1
        beq v0, zero, :Fill.skip8
        nop

    Fill.skip10:
        addiu t0, zero, 1

    Fill.skip8:
        beq t0, zero, :Fill.skip11
        addu a0, s2, zero

        jal :Damage
        nop

        beq zero, zero, :Fill.end
        addu v0, zero, zero

    Fill.skip11:
        addiu v0, zero, 1

    Fill.end:
        nop
}


//------------------------------------------------------------------------------
fnc StartWalk(EE a0, EE a1) \s0,s1
{
    // s0 = d, s1 = o
    addu s0, a0, zero
    addu s1, a1, zero
    addu a0, s0, zero
    addiu a1, zero, 0
    jal :MemSet
    addiu a2, zero, :FileSize

    sw s1, :File.Of(s0)
    addiu v0, zero, -1
    sw v0, :File.Room(s0)
}


//------------------------------------------------------------------------------
// The entry of a number, 0 behind the last one (or with Err)
//------------------------------------------------------------------------------
fnc Entry(EE a0, EE a1) \s0,s1,s2
{
    // s0 = v, s1 = n, s2 = s
    addu s1, a1, zero
    lw v0, :File.Of(a0)
    lw v1, :Node.Limit(v0)
    sltu v1, s1, v1
    bne v1, zero, :Entry.skip
    lw s0, :Node.On(v0)

    beq zero, zero, :Entry.end
    addu v0, zero, zero

    Entry.skip:
        lw v0, :Node.First(v0)
        bne v0, zero, :Entry.skip2
        nop

        addu a0, s0, zero
        lw a1, :Vol.RootStart(s0)
        jal :SectorAt
        sll a2, s1, 5

        beq zero, zero, :Entry.end
        nop

    Entry.skip2:
        lw v0, :Vol.CShift(s0)
        addiu s2, v0, -5
        jal :Locate
        srlv a1, s1, s2

        bne v0, zero, :Entry.skip3
        nop

        beq zero, zero, :Entry.end
        addu v0, zero, zero

    Entry.skip3:
        addu a0, s0, zero
        jal :ClusterSector
        addu a1, v0, zero

        addu a1, v0, zero
        addu a0, s0, zero
        addiu v0, zero, 1
        sllv v0, v0, s2
        addiu v0, v0, -1
        and v0, s1, v0
        jal :SectorAt
        sll a2, v0, 5

    Entry.end:
        nop
}


//------------------------------------------------------------------------------
fnc SectorAt(EE a0, EE a1, EE a2) \s0,s1
{
    // s0 = v, s1 = at
    addu s0, a0, zero
    addu s1, a2, zero
    addu a0, s0, zero
    lw v0, :Vol.Shift(s0)
    srlv v0, s1, v0
    jal :Sector
    addu a1, a1, v0

    bne v0, zero, :SectorAt.skip
    nop

    beq zero, zero, :SectorAt.end
    addu v0, zero, zero

    SectorAt.skip:
        lw v1, :Vol.Bytes(s0)
        addiu v1, v1, -1
        and v1, s1, v1
        addu v0, v0, v1

    SectorAt.end:
        nop
}


//------------------------------------------------------------------------------
// Goes on in a folder until the name of the path is found (1), or to its end (0). all: stop = 0 goes on behind the name
//------------------------------------------------------------------------------
fnc Scan(EE a0, EE a1) \s0,s1,s2,s3
{
    // s1 = d, s2 = stop, s3 = i
    addu s1, a0, zero
    addu s2, a1, zero
    setreg s0, :My
    addiu s3, s0, :My.It

    Scan.loop:
        jal :NextItem
        addu a0, s1, zero

        addiu v1, zero, 1
        beq v0, v1, :Scan.skip
        nop

        beq zero, zero, :Scan.end
        nop

    Scan.skip:
        lw v0, :My.Need(s0)
        sltiu v0, v0, 2
        bne v0, zero, :Scan.skip2
        nop

        lw v0, :File.Of(s1)
        lw v0, :Node.On(v0)
        lw v1, :Vol.Kind(v0)
        addiu v0, zero, :Exfat
        beq v1, v0, :Scan.skip2
        addiu a0, s3, :Item.Short

        jal :NoteTail
        nop

    Scan.skip2:
        beq s2, zero, :Scan.loop
        addu a0, s1, zero

        jal :Same
        nop

        beq v0, zero, :Scan.loop
        addiu v0, zero, 1

    Scan.end:
        nop
}


//------------------------------------------------------------------------------
// Is the entry the one that is wanted?
//------------------------------------------------------------------------------
fnc Same(EE a0) \s0,s1,s2,s3
{
    // s1 = i/k, s2 = v, s3 = n
    setreg s0, :My
    addiu s1, s0, :My.It
    lw v0, :File.Of(a0)
    lw s2, :Node.On(v0)
    lw v1, :Vol.Kind(s2)
    addiu v0, zero, :Exfat
    beq v1, v0, :Same.skip
    lw s3, :My.NameSize(s0)

    lw v0, :My.Fits(s0)
    beq v0, zero, :Same.skip
    addiu a0, s1, :Item.Short

    addiu a1, s0, :My.Short11
    jal :MemSame
    addiu a2, zero, 11

    bne v0, zero, :Same.end
    addiu v0, zero, 1

    Same.skip:
        lw v0, :Item.Named(s1)
        bne v0, s3, :Same.end
        addu v0, zero, zero

        addiu s1, zero, 0

    Same.loop:
        beq s1, s3, :Same.done
        addu a0, s2, zero

        lw v0, :My.Found(s0)
        sll v1, s1, 1
        addu v0, v0, v1
        jal :Capital
        lhu a1, $0(v0)

        lw t0, :My.Want(s0)
        sll v1, s1, 1
        addu v1, t0, v1
        lhu v1, $0(v1)
        bne v0, v1, :Same.end
        addu v0, zero, zero

        beq zero, zero, :Same.loop
        addiu s1, s1, 1

    Same.done:
        addiu v0, zero, 1

    Same.end:
        nop
}


//------------------------------------------------------------------------------
MemSame:

    MemSame.loop:
        beq a2, zero, :MemSame.done
        nop

        lbu v1, $0(a0)
        lbu v0, $0(a1)
        bne v1, v0, :MemSame.end
        addu v0, zero, zero

        addiu a0, a0, 1
        addiu a1, a1, 1
        beq zero, zero, :MemSame.loop
        addiu a2, a2, -1

    MemSame.done:
        jr ra
        addiu v0, zero, 1

    MemSame.end:
        jr ra
        nop


//------------------------------------------------------------------------------
// The next file or folder into It and Found: 1, or 0 at the end, or an error
//------------------------------------------------------------------------------
fnc NextItem(EE a0) \s0,s1,s2,s3,s4,s5,s6,s7,fp
{
    // s1 = p, s2 = i, s3 = d, s4 = at, s5 = whole, s6 = want, s7 = attr, fp = sum
    addiu sp, sp, -24
    addu s3, a0, zero
    setreg s0, :My
    lw v0, :File.Of(s3)
    lw v0, :Node.On(v0)
    sw v0, $10(sp)
    addiu s2, s0, :My.It
    addiu s6, zero, 0
    addiu s5, zero, 0
    addiu fp, zero, 0

    NextItem.loop:
        lw s4, :File.At(s3)
        addu a0, s3, zero
        jal :Entry
        addu a1, s4, zero

        addu s1, v0, zero
        bne s1, zero, :NextItem.skip
        nop

        lw v0, :My.Err(s0)
        beq v0, zero, :NextItem.skip2
        nop

        beq zero, zero, :NextItem.end
        lw v0, :My.Err(s0)

    NextItem.skip2:
        sw s4, :File.Stop(s3)
        sw zero, :File.Mark(s3)
        beq zero, zero, :NextItem.end
        addu v0, zero, zero

    NextItem.skip:
        lbu v1, $0(s1)
        bne v1, zero, :NextItem.skip3
        nop

        sw s4, :File.Stop(s3)
        addiu v0, zero, 1
        sw v0, :File.Mark(s3)
        beq zero, zero, :NextItem.end
        addu v0, zero, zero

    NextItem.skip3:
        addiu v0, s4, 1
        sw v0, :File.At(s3)
        lw v0, $10(sp)
        lw t0, :Vol.Kind(v0)
        addiu v0, zero, :Exfat
        bne t0, v0, :NextItem.skip4
        sltiu v0, v1, 128

        beq v0, zero, :NextItem.skip5
        addu a0, s3, zero

        jal :FreeEntry
        addu a1, s4, zero

        beq zero, zero, :NextItem.loop
        nop

    NextItem.skip5:
        addiu v0, zero, 133
        bne v1, v0, :NextItem.loop
        sw zero, :File.RunSize(s3)

        addu a0, s3, zero
        jal :ReadSet
        addu a1, s4, zero

        beq v0, zero, :NextItem.skip7
        nop

        lw v0, :Item.IndexLast(s2)
        addiu v0, v0, 1
        sw v0, :File.At(s3)
        jal :FromSet
        addu a0, s4, zero

        beq v0, zero, :NextItem.loop
        addiu v0, zero, 1

        beq zero, zero, :NextItem.end
        nop

    NextItem.skip7:
        lw v0, :My.Err(s0)
        beq v0, zero, :NextItem.loop
        nop

        beq zero, zero, :NextItem.end
        lw v0, :My.Err(s0)

    NextItem.skip4:
        addiu v0, zero, 229
        bne v1, v0, :NextItem.skip10
        addu a0, s3, zero

        jal :FreeEntry
        addu a1, s4, zero

        beq zero, zero, :NextItem.loop
        addiu s5, zero, 0

    NextItem.skip10:
        sw zero, :File.RunSize(s3)
        lbu s7, $b(s1)
        andi t0, s7, 63                     // a piece of a long name, the last one comes first
        addiu v0, zero, 15
        bne t0, v0, :NextItem.skip11
        andi v0, v1, 31

        andi v1, v1, 64
        beq v1, zero, :NextItem.skip12
        addiu v1, v0, -1

        sltiu s5, v1, 20
        addu s6, v0, zero
        lbu fp, $d(s1)
        sw s4, :Item.Index0(s2)
        lw v1, :My.Found(s0)
        addiu t0, zero, 26
        multu v0, t0
        mflo t0
        addu v1, v1, t0
        sh zero, $0(v1)

    NextItem.skip12:
        beq s5, zero, :NextItem.skip14
        nop

        bne v0, s6, :NextItem.skip14
        nop

        beq v0, zero, :NextItem.skip14
        nop

        lbu v0, $d(s1)
        beq v0, fp, :NextItem.skip13
        nop

    NextItem.skip14:
        beq zero, zero, :NextItem.loop
        addiu s5, zero, 0

    NextItem.skip13:
        addiu s6, s6, -1
        addiu v0, zero, 0
        lw v1, :My.Found(s0)
        addiu t0, zero, 26
        multu s6, t0
        mflo t0
        addu t0, v1, t0

    NextItem.loop2:
        addiu v1, zero, 13
        beq v0, v1, :NextItem.loop
        nop

        setreg v1, :Places
        addu v1, v1, v0
        lbu v1, $0(v1)
        addu v1, s1, v1
        lbu t1, $0(v1)
        lbu v1, $1(v1)
        sll v1, v1, 8
        or v1, t1, v1
        sh v1, $0(t0)
        addiu t0, t0, 2
        beq zero, zero, :NextItem.loop2
        addiu v0, v0, 1

    NextItem.skip11:
        andi v0, s7, 8                      // the name of the volume; the folder itself and the one above
        bne v0, zero, :NextItem.skip16
        addiu v0, zero, 46

        bne v1, v0, :NextItem.skip15
        nop

    NextItem.skip16:
        beq zero, zero, :NextItem.loop
        addiu s5, zero, 0

    NextItem.skip15:
        addiu a0, s2, :Item.Short
        addu a1, s1, zero
        jal :MemCopy
        addiu a2, zero, 11

        sw s4, :Item.Index1(s2)
        sw s4, :Item.IndexLast(s2)
        sw s7, :Item.IAttr(s2)
        lhu v0, $1a(s1)
        sw v0, :Item.IFirst(s2)
        lw v0, $1c(s1)
        sw v0, :Item.ISize(s2)
        sw zero, :Item.ISizeHigh(s2)
        sw zero, :Item.IJoined(s2)
        lw v0, $10(sp)
        lw v1, :Vol.Kind(v0)
        addiu v0, zero, 32
        bne v1, v0, :NextItem.skip17
        nop

        lw t0, :Item.IFirst(s2)
        lhu v0, $14(s1)
        sll v1, v0, 16
        lui v0, $fff
        and v0, v1, v0
        or v0, t0, v0
        sw v0, :Item.IFirst(s2)

    NextItem.skip17:
        lw v0, :Item.ISize(s2)
        sw v0, :Item.IValid(s2)
        sw zero, :Item.IValidHigh(s2)
        lhu v1, $e(s1)
        lhu v0, $10(s1)
        sll v0, v0, 16
        or v0, v1, v0
        sw v0, :Item.Made(s2)
        lhu v0, $12(s1)
        sll v0, v0, 16
        sw v0, :Item.Used(s2)
        lhu v1, $16(s1)
        lhu v0, $18(s1)
        sll v0, v0, 16
        or v0, v1, v0
        beq s5, zero, :NextItem.skip18
        sw v0, :Item.Written(s2)

        bne s6, zero, :NextItem.skip18
        addu a0, s1, zero

        jal :ShortSum
        nop

        bne v0, fp, :NextItem.skip18
        addiu v0, zero, 0

    NextItem.loop3:
        lw t0, :My.Found(s0)
        sll v1, v0, 1
        addu v1, t0, v1
        lhu v1, $0(v1)
        beq v1, zero, :NextItem.done3
        nop

        beq zero, zero, :NextItem.loop3
        addiu v0, v0, 1

    NextItem.done3:
        beq v0, zero, :NextItem.skip18
        sltiu v1, v0, $100

        beq v1, zero, :NextItem.skip18
        nop

        sw v0, :Item.Named(s2)
        beq zero, zero, :NextItem.end
        addiu v0, zero, 1

    NextItem.skip18:
        sw s4, :Item.Index0(s2)
        addiu a0, s2, :Item.Short
        jal :ShortText
        lbu a1, $c(s1)

        addiu v0, zero, 1

    NextItem.end:
        addiu sp, sp, 24
}

Places:
    hexcode $07050301
    hexcode $12100e09
    hexcode $1c181614
    hexcode $0000001e


//------------------------------------------------------------------------------
ShortSum:
    addiu v1, zero, 11
    addiu v0, zero, 0

    ShortSum.loop:
        beq v1, zero, :ShortSum.done
        sll t0, v0, 7

        srl v0, v0, 1
        andi v0, v0, 127
        or t0, t0, v0
        lbu v0, $0(a0)
        addu v0, t0, v0
        andi v0, v0, 255
        addiu a0, a0, 1
        beq zero, zero, :ShortSum.loop
        addiu v1, v1, -1

    ShortSum.done:
        jr ra
        nop


//------------------------------------------------------------------------------
// Counts free entries. A new name goes into one sector if it fits there, so that it is there completely or not at all.
//------------------------------------------------------------------------------
fnc FreeEntry(EE a0, EE a1) \s0,s1
{
    // s0 = d, s1 = at
    addu s0, a0, zero
    lw v0, :File.RunSize(s0)
    bne v0, zero, :FreeEntry.skip
    addu s1, a1, zero

    sw s1, :File.Run(s0)

    FreeEntry.skip:
        lw v0, :File.RunSize(s0)
        addiu v0, v0, 1
        sw v0, :File.RunSize(s0)
        lw v1, :File.Room(s0)
        addiu v0, zero, -1
        bne v1, v0, :FreeEntry.end
        nop

        lw v0, :File.Wants(s0)
        beq v0, zero, :FreeEntry.end
        nop

        addu a0, s0, zero
        jal :RoomFrom
        lw a1, :File.Run(s0)

        addiu v1, s1, 1
        lw t0, :File.Wants(s0)
        addu t0, v0, t0
        sltu v1, v1, t0
        bne v1, zero, :FreeEntry.end
        nop

        sw v0, :File.Room(s0)

    FreeEntry.end:
        nop
}


//------------------------------------------------------------------------------
RoomFrom:
    lw v0, :File.Of(a0)
    lw v0, :Node.On(v0)
    lw v0, :Vol.Bytes(v0)
    srl v0, v0, 5
    addiu v1, v0, -1
    lw t0, :File.Wants(a0)
    sltu t0, v0, t0
    bne t0, zero, :RoomFrom.skip
    and v1, a1, v1

    lw t0, :File.Wants(a0)
    addu t0, v1, t0
    sltu t0, v0, t0
    beq t0, zero, :RoomFrom.skip
    subu v1, a1, v1

    jr ra
    addu v0, v1, v0

    RoomFrom.skip:
        jr ra
        addu v0, a1, zero


//------------------------------------------------------------------------------
// Makes sure that the folder has room for the name of the path, at Room of the walk
//------------------------------------------------------------------------------
fnc Prepare(EE a0) \s0,s1,s2,s3,s4
{
    // s0 = n, s1 = d, s2 = v, s3 = at, s4 = end
    addu s2, a0, zero
    setreg s0, :My
    lw v0, :My.Tails(s0)                    // no short name is left
    andi v1, v0, 30
    addiu v0, zero, 30
    bne v1, v0, :Prepare.skip
    addiu s1, s0, :My.Walk

    lw v0, :My.Tails2(s0)
    andi v1, v0, $3fe
    addiu v0, zero, $3fe
    bne v1, v0, :Prepare.skip
    nop

    lw v0, :My.Fits(s0)
    bne v0, zero, :Prepare.skip
    addiu v0, zero, :Error.Exists

    sw v0, :My.Err(s0)
    beq zero, zero, :Prepare.end
    addu v0, zero, zero

    Prepare.skip:
        lw v1, :File.Room(s1)
        addiu v0, zero, -1
        bne v1, v0, :Prepare.end
        addiu v0, zero, 1

        lw v0, :File.RunSize(s1)
        beq v0, zero, :Prepare.skip3
        lw s3, :File.Stop(s1)

        lw s3, :File.Run(s1)

    Prepare.skip3:
        addu a0, s1, zero
        jal :RoomFrom
        addu a1, s3, zero

        addu s3, v0, zero
        lw v0, :File.Wants(s1)
        addu s4, s3, v0
        lui v0, $1
        sltu v0, v0, s4
        beq v0, zero, :Prepare.skip6
        nop

        lw v1, :Vol.Kind(s2)
        addiu v0, zero, :Exfat
        bne v1, v0, :Prepare.skip5
        nop

    Prepare.skip6:
        lui v0, $4
        sltu v0, v0, s4
        beq v0, zero, :Prepare.loop
        nop

    Prepare.skip5:
        addiu v0, zero, :Error.Full
        sw v0, :My.Err(s0)
        beq zero, zero, :Prepare.end
        addu v0, zero, zero

    Prepare.loop:
        addu a0, s1, zero
        jal :Entry
        addiu a1, s4, -1

        bne v0, zero, :Prepare.done
        nop

        lw v0, :My.Err(s0)
        bne v0, zero, :Prepare.skip8
        addu a0, s1, zero

        jal :Longer
        nop

        bne v0, zero, :Prepare.loop
        nop

    Prepare.skip8:
        beq zero, zero, :Prepare.end
        addu v0, zero, zero

    Prepare.done:
        lw v0, :File.Mark(s1)               // what follows the end may be anything; it becomes the new end
        beq v0, zero, :Prepare.skip9
        addu a0, s1, zero

        jal :Entry
        addu a1, s4, zero

        beq v0, zero, :Prepare.skip10
        nop

        lbu v1, $0(v0)
        beq v1, zero, :Prepare.skip10
        nop

        sb zero, $0(v0)
        addu a0, s2, zero
        jal :Touch
        addu a1, v0, zero

        jal :Flush
        addu a0, s2, zero

        beq v0, zero, :Prepare.end
        addu v0, zero, zero

    Prepare.skip10:
        lw v0, :My.Err(s0)
        bne v0, zero, :Prepare.end
        addu v0, zero, zero

    Prepare.skip9:
        lw s0, :File.Stop(s1)

    Prepare.loop2:
        sltu v0, s0, s3
        beq v0, zero, :Prepare.done2
        addu a0, s1, zero

        jal :Entry
        addu a1, s0, zero

        bne v0, zero, :Prepare.skip13
        nop

        beq zero, zero, :Prepare.end
        addu v0, zero, zero

    Prepare.skip13:
        lw t0, :Vol.Kind(s2)
        addiu v1, zero, :Exfat
        bne t0, v1, :Prepare.skip14
        addiu v1, zero, 5

        beq zero, zero, :Prepare.join
        sb v1, $0(v0)

    Prepare.skip14:
        addiu v1, zero, 229
        sb v1, $0(v0)

    Prepare.join:
        addu a0, s2, zero
        jal :Touch
        addu a1, v0, zero

        beq zero, zero, :Prepare.loop2
        addiu s0, s0, 1

    Prepare.done2:
        sw s3, :File.Room(s1)
        addiu v0, zero, 1

    Prepare.end:
        nop
}


//------------------------------------------------------------------------------
// One more cluster for a folder
//------------------------------------------------------------------------------
fnc Longer(EE a0) \s0,s1
{
    // s0 = o, s1 = v
    setreg v0, :My
    lw s0, :File.Of(a0)
    lw v1, :Node.First(s0)                  // the root folder of FAT12 and 16 cannot grow
    bne v1, zero, :Longer.skip
    lw s1, :Node.On(s0)

    addiu v1, zero, :Error.Full
    sw v1, :My.Err(v0)
    beq zero, zero, :Longer.end
    addu v0, zero, zero

    Longer.skip:
        jal :Measure
        addu a0, s0, zero

        beq v0, zero, :Longer.skip3
        addu a0, s0, zero

        lw v0, :Node.Have(s0)
        jal :Reach
        addiu a1, v0, 1

        bne v0, zero, :Longer.skip2
        nop

    Longer.skip3:
        beq zero, zero, :Longer.end
        addu v0, zero, zero

    Longer.skip2:
        lw v0, :Vol.Kind(s1)
        addiu v1, zero, :Exfat
        bne v0, v1, :Longer.skip4
        nop

        lw v1, :Node.UpIndex(s0)
        addiu v0, zero, -1
        beq v1, v0, :Longer.skip4
        nop

        lw v0, :Node.Size(s0)
        lw v1, :Vol.CBytes(s1)
        addu v0, v0, v1
        sw v0, :Node.Size(s0)
        lw v0, :Node.Size(s0)
        sw v0, :Node.Valid(s0)
        lw v0, :Node.Size(s0)
        srl v0, v0, 5
        sw v0, :Node.Limit(s0)
        addiu v0, zero, 1
        sw v0, :Node.Changed(s0)
        jal :Save
        addu a0, s0, zero

        beq zero, zero, :Longer.end
        nop

    Longer.skip4:
        sw zero, :Node.Changed(s0)
        jal :Flush
        addu a0, s1, zero

    Longer.end:
        nop
}


//------------------------------------------------------------------------------
// Marks all entries of a name as free
//------------------------------------------------------------------------------
fnc Erase(EE a0, EE a1) \s0,s1,s2,s3
{
    // s0 = n, s1 = v, s2 = i, s3 = d
    addu s3, a0, zero
    addu s2, a1, zero
    setreg v0, :My
    sw zero, :My.LastAt(v0)
    lw s0, :Item.Index0(s2)
    lw v0, :File.Of(s3)
    lw s1, :Node.On(v0)

    Erase.loop:
        lw v0, :Item.IndexLast(s2)
        sltu v0, v0, s0
        bne v0, zero, :Erase.done
        addu a0, s3, zero

        jal :Entry
        addu a1, s0, zero

        bne v0, zero, :Erase.skip
        nop

        beq zero, zero, :Erase.end
        addu v0, zero, zero

    Erase.skip:
        lw t0, :Vol.Kind(s1)
        addiu v1, zero, :Exfat
        bne t0, v1, :Erase.skip2
        nop

        lbu v1, $0(v0)
        andi v1, v1, 127
        beq zero, zero, :Erase.join
        sb v1, $0(v0)

    Erase.skip2:
        addiu v1, zero, 229
        sb v1, $0(v0)

    Erase.join:
        addu a0, s1, zero
        jal :Touch
        addu a1, v0, zero

        beq zero, zero, :Erase.loop
        addiu s0, s0, 1

    Erase.done:
        addiu v0, zero, 1

    Erase.end:
        nop
}


//------------------------------------------------------------------------------
// A new file or folder with the name of the path. It becomes the new item.
//------------------------------------------------------------------------------
fnc Create(EE a0, EE a1, EE a2) \s0,s1,s2,s3,s4,s5
{
    // s1 = a, s2 = n, s3 = v, s4 = c, s5 = attr
    addu s3, a0, zero
    addu s5, a1, zero
    addu s4, a2, zero
    setreg s0, :My
    jal :Prepare
    addu a0, s3, zero

    beq v0, zero, :Create.end
    addu v0, zero, zero

    jal :Now
    lw s1, :My.Keep(s0)

    addu s2, v0, zero
    addu a0, s1, zero
    addiu a1, zero, 0
    jal :MemSet
    addiu a2, zero, 64

    lw v1, :Vol.Kind(s3)
    addiu v0, zero, :Exfat
    bne v1, v0, :Create.skip2
    addiu v0, zero, 133

    sb v0, $0(s1)
    sh s5, $4(s1)
    sw s2, $8(s1)
    sw s2, $c(s1)
    sw s2, $10(s1)
    addiu v0, zero, 192
    sb v0, $20(s1)
    addiu v0, zero, 1
    beq s4, zero, :Create.skip3
    sb v0, $21(s1)

    addiu v0, zero, 3
    sb v0, $21(s1)
    sw s4, $34(s1)
    lw v0, :Vol.CBytes(s3)
    sw v0, $28(s1)
    lw v0, :Vol.CBytes(s3)
    sw v0, $38(s1)

    Create.skip3:
        jal :BuildSet
        addu a0, s1, zero

        beq zero, zero, :Create.join
        nop

    Create.skip2:
        sb s5, $b(s1)
        sh s2, $e(s1)
        srl v0, s2, 16
        sh v0, $10(s1)
        srl v0, s2, 16
        sh v0, $12(s1)
        srl v0, s4, 16
        sh v0, $14(s1)
        sh s2, $16(s1)
        srl v0, s2, 16
        sh v0, $18(s1)
        sh s4, $1a(s1)
        addu a0, s3, zero
        jal :BuildEntries
        addu a1, s1, zero

    Create.join:
        jal :Store
        addu a0, s3, zero

        beq v0, zero, :Create.end
        addu v0, zero, zero

        addiu a0, s0, :My.Walk
        lw v0, :File.Room(a0)
        jal :NextItem
        sw v0, :File.At(a0)

        addiu v1, zero, 1
        beq v0, v1, :Create.skip5
        nop

        lw v0, :My.Err(s0)
        bne v0, zero, :Create.skip6
        addiu v0, zero, :Error.Broken

        sw v0, :My.Err(s0)

    Create.skip6:
        beq zero, zero, :Create.end
        addu v0, zero, zero

    Create.skip5:
        addiu v0, zero, 1

    Create.end:
        nop
}


//------------------------------------------------------------------------------
// The entries of the name into Set, for FAT: long name backwards, then the short one with everything else from an old entry
//------------------------------------------------------------------------------
fnc BuildEntries(EE a0, EE a1) \s0,s1,s2,s3,s4
{
    // s1 = a, s2 = n, s3 = p/sum, s4 = old
    setreg s0, :My
    jal :AddTail
    addu s4, a1, zero

    lw v0, :My.Need(s0)
    addiu s2, v0, -1
    lw s1, :My.Set(s0)
    sll v0, s2, 5
    addu s3, s1, v0
    addu a0, s3, zero
    addu a1, s4, zero
    jal :MemCopy
    addiu a2, zero, 32

    addu a0, s3, zero
    addiu a1, s0, :My.Short11
    jal :MemCopy
    addiu a2, zero, 11

    sb zero, $c(s3)
    jal :ShortSum
    addu a0, s3, zero

    addu s3, v0, zero

    BuildEntries.loop:
        beq s2, zero, :BuildEntries.end
        nop

        addu a0, s1, zero
        addiu a1, zero, 0
        jal :MemSet
        addiu a2, zero, 32

        sb s2, $0(s1)
        lw v0, :My.Need(s0)
        addiu v0, v0, -1
        bne s2, v0, :BuildEntries.skip
        ori v0, s2, 64

        sb v0, $0(s1)

    BuildEntries.skip:
        addiu v0, zero, 15
        sb v0, $b(s1)
        sb s3, $d(s1)
        addiu v0, zero, 0
        addiu v1, s2, -1
        addiu t0, zero, 13
        multu v1, t0
        mflo t1

    BuildEntries.loop2:
        addiu v1, zero, 13
        beq v0, v1, :BuildEntries.done2
        ori t0, zero, $ffff

        lw v1, :My.NameSize(s0)
        sltu v1, t1, v1
        beq v1, zero, :BuildEntries.skip2
        nop

        lw t0, :My.Name(s0)
        sll v1, t1, 1
        addu v1, t0, v1
        lhu t0, $0(v1)

    BuildEntries.skip2:
        lw v1, :My.NameSize(s0)
        bne t1, v1, :BuildEntries.skip3
        nop

        addiu t0, zero, 0

    BuildEntries.skip3:
        setreg v1, :Places
        addu v1, v1, v0
        lbu v1, $0(v1)
        addu v1, s1, v1
        sb t0, $0(v1)
        srl t0, t0, 8
        sb t0, $1(v1)
        addiu v0, v0, 1
        beq zero, zero, :BuildEntries.loop2
        addiu t1, t1, 1

    BuildEntries.done2:
        addiu s1, s1, 32
        beq zero, zero, :BuildEntries.loop
        addiu s2, s2, -1

    BuildEntries.end:
        nop
}


//------------------------------------------------------------------------------
// The same for exFAT: the first two entries come from an old set
//------------------------------------------------------------------------------
fnc BuildSet(EE a0) \s0,s1,s2
{
    // s1 = a, s2 = old
    addu s2, a0, zero
    setreg s0, :My
    lw s1, :My.Set(s0)
    addu a0, s1, zero
    addiu a1, zero, 0
    lw v0, :My.Need(s0)
    jal :MemSet
    sll a2, v0, 5

    addu a0, s1, zero
    addu a1, s2, zero
    jal :MemCopy
    addiu a2, zero, 64

    lw v0, :My.Need(s0)
    addiu v0, v0, -1
    sb v0, $1(s1)
    lw v0, :My.NameSize(s0)
    sb v0, $23(s1)
    lw v0, :My.Hash(s0)
    sh v0, $24(s1)
    addiu v1, zero, 0
    addiu v0, s1, 64

    BuildSet.loop:
        lw t0, :My.NameSize(s0)
        sltu t0, v1, t0
        beq t0, zero, :BuildSet.done
        addiu t0, zero, 15

        divu v1, t0
        mfhi t0
        bne t0, zero, :BuildSet.skip
        addiu t0, zero, 193

        sb t0, $0(v0)
        addiu v0, v0, 2

    BuildSet.skip:
        lw t1, :My.Name(s0)
        sll t0, v1, 1
        addu t0, t1, t0
        lhu t0, $0(t0)
        sh t0, $0(v0)
        addiu v0, v0, 2
        beq zero, zero, :BuildSet.loop
        addiu v1, v1, 1

    BuildSet.done:
        jal :SetSum
        nop

        sh v0, $2(s1)
}


//------------------------------------------------------------------------------
fnc Store(EE a0) \s0,s1,s2,s3,s4
{
    // s1 = n, s2 = p, s3 = d, s4 = v
    addu s4, a0, zero
    setreg s0, :My
    sw zero, :My.LastAt(s0)
    addiu s3, s0, :My.Walk
    addiu s1, zero, 0

    Store.loop:
        lw v0, :My.Need(s0)
        sltu v0, s1, v0
        beq v0, zero, :Store.done
        addu a0, s3, zero

        lw v0, :File.Room(s3)
        jal :Entry
        addu a1, v0, s1

        addu s2, v0, zero
        beq s2, zero, :Store.end
        addu v0, zero, zero

        addu a0, s2, zero
        lw v1, :My.Set(s0)
        sll v0, s1, 5
        addu a1, v1, v0
        jal :MemCopy
        addiu a2, zero, 32

        addu a0, s4, zero
        jal :Touch
        addu a1, s2, zero

        beq zero, zero, :Store.loop
        addiu s1, s1, 1

    Store.done:
        jal :Flush
        addu a0, s4, zero

    Store.end:
        nop
}


//------------------------------------------------------------------------------
// Checksum of the exFAT entries in Set
//------------------------------------------------------------------------------
fnc SetSum(void) \s0,s1,s2
{
    // s0 = k, s1 = a, s2 = n
    setreg v0, :My
    lw s1, :My.Set(v0)
    lbu v0, $1(s1)
    addiu v0, v0, 1
    sll s2, v0, 5
    addiu a0, zero, 0
    addiu s0, zero, 0

    SetSum.loop:
        beq s0, s2, :SetSum.done
        addiu v0, zero, 2

        beq s0, v0, :SetSum.skip
        addiu v0, zero, 3

        beq s0, v0, :SetSum.skip
        nop

        jal :Turn16
        nop

        addu v1, s1, s0
        lbu v1, $0(v1)
        addu v0, v0, v1
        andi a0, v0, $ffff

    SetSum.skip:
        beq zero, zero, :SetSum.loop
        addiu s0, s0, 1

    SetSum.done:
        addu v0, a0, zero
}


//------------------------------------------------------------------------------
// Gets the entries of a file on exFAT into Set. 0 if they do not belong together (or with Err)
//------------------------------------------------------------------------------
fnc ReadSet(EE a0, EE a1) \s0,s1,s2,s3,s4,s5,s6
{
    // s1 = n, s2 = count, s3 = p, s4 = a, s5 = at, s6 = d
    addu s6, a0, zero
    addu s5, a1, zero
    setreg s0, :My
    lw s4, :My.Set(s0)
    addiu s1, zero, 0
    addiu s2, zero, 1

    ReadSet.loop:
        sltu v0, s1, s2
        beq v0, zero, :ReadSet.done
        addu a0, s6, zero

        jal :Entry
        addu a1, s5, s1

        addu s3, v0, zero
        beq s3, zero, :ReadSet.end
        addu v0, zero, zero

        sll v0, s1, 5
        addu a0, s4, v0
        addu a1, s3, zero
        jal :MemCopy
        addiu a2, zero, 32

        bne s1, zero, :ReadSet.skip2
        nop

        lbu v0, $1(s4)
        addiu s2, v0, 1
        sltiu v0, s2, 3
        bne v0, zero, :ReadSet.skip4
        sltiu v0, s2, 20

        bne v0, zero, :ReadSet.join
        nop

    ReadSet.skip4:
        beq zero, zero, :ReadSet.end
        addu v0, zero, zero

    ReadSet.skip2:
        lbu v0, $0(s3)
        sltiu v0, v0, 192
        bne v0, zero, :ReadSet.end
        addu v0, zero, zero

    ReadSet.join:
        beq zero, zero, :ReadSet.loop
        addiu s1, s1, 1

    ReadSet.done:
        addu v0, s5, s1
        addiu v0, v0, -1
        sw v0, $1cc(s0)
        lbu v1, $20(s4)
        addiu v0, zero, 192
        bne v1, v0, :ReadSet.skip6
        addiu s0, zero, 0

        jal :SetSum
        lhu s1, $2(s4)

        bne s1, v0, :ReadSet.skip6
        nop

        addiu s0, zero, 1

    ReadSet.skip6:
        addu v0, s0, zero

    ReadSet.end:
        nop
}


//------------------------------------------------------------------------------
fnc WriteSet(EE a0, EE a1) \s0,s1,s2,s3,s4,s5
{
    // s0 = n, s1 = p, s2 = a, s3 = d, s4 = v, s5 = at
    addu s3, a0, zero
    addu s5, a1, zero
    setreg v0, :My
    lw s2, :My.Set(v0)
    addiu s0, zero, 0
    lw v0, :File.Of(s3)
    jal :SetSum
    lw s4, :Node.On(v0)

    sh v0, $2(s2)

    WriteSet.loop:
        lbu v0, $1(s2)
        sltu v0, v0, s0
        bne v0, zero, :WriteSet.done
        addu a0, s3, zero

        jal :Entry
        addu a1, s5, s0

        addu s1, v0, zero
        beq s1, zero, :WriteSet.end
        addu v0, zero, zero

        addu a0, s1, zero
        sll v0, s0, 5
        addu a1, s2, v0
        jal :MemCopy
        addiu a2, zero, 32

        addu a0, s4, zero
        jal :Touch
        addu a1, s1, zero

        beq zero, zero, :WriteSet.loop
        addiu s0, s0, 1

    WriteSet.done:
        addiu v0, zero, 1

    WriteSet.end:
        nop
}


//------------------------------------------------------------------------------
// Set as an item; 0 if the name is not complete
//------------------------------------------------------------------------------
FromSet:
    setreg t3, :My
    lw t2, :My.Set(t3)
    lbu v1, $23(t2)
    beq v1, zero, :FromSet.skip2
    addiu t1, t3, :My.It

    lbu v0, $1(t2)
    addiu t4, v1, 14
    addiu t0, zero, 15
    divu t4, t0
    mflo t0
    addiu t0, t0, 1
    sltu v0, v0, t0
    beq v0, zero, :FromSet.skip
    nop

    FromSet.skip2:
        jr ra
        addu v0, zero, zero

    FromSet.skip:
        sw a0, :Item.Index0(t1)
        sw a0, :Item.Index1(t1)
        sw v1, :Item.Named(t1)
        addiu t0, zero, 0
        addiu v0, t2, 64

    FromSet.loop:
        beq t0, v1, :FromSet.done
        addiu t4, zero, 15

        divu t0, t4
        mfhi t4
        bne t4, zero, :FromSet.skip3
        nop

        lbu t5, $0(v0)
        addiu t4, zero, 193
        beq t5, t4, :FromSet.skip4
        nop

        jr ra
        addu v0, zero, zero

    FromSet.skip4:
        addiu v0, v0, 2

    FromSet.skip3:
        lw t5, :My.Found(t3)
        sll t4, t0, 1
        addu t5, t5, t4
        lhu t4, $0(v0)
        sh t4, $0(t5)
        addiu v0, v0, 2
        beq zero, zero, :FromSet.loop
        addiu t0, t0, 1

    FromSet.done:
        lw v0, :My.Found(t3)
        sll v1, t0, 1
        addu v0, v0, v1
        sh zero, $0(v0)
        lhu v0, $4(t2)
        sw v0, :Item.IAttr(t1)
        lbu v0, $21(t2)
        srl v0, v0, 1
        andi v0, v0, 1
        sw v0, :Item.IJoined(t1)
        lw v0, $28(t2)
        sw v0, :Item.IValid(t1)
        lw v0, $2c(t2)
        sw v0, :Item.IValidHigh(t1)
        lw v0, $34(t2)
        sw v0, :Item.IFirst(t1)
        lw v0, $38(t2)
        sw v0, :Item.ISize(t1)
        lw v0, $3c(t2)
        sw v0, :Item.ISizeHigh(t1)
        lw v1, :Item.ISizeHigh(t1)
        lw v0, :Item.IValidHigh(t1)
        sltu v0, v1, v0
        bne v0, zero, :FromSet.skip6
        nop

        lw v1, :Item.IValidHigh(t1)
        lw v0, :Item.ISizeHigh(t1)
        bne v1, v0, :FromSet.skip5
        nop

        lw v1, :Item.ISize(t1)
        lw v0, :Item.IValid(t1)
        sltu v0, v1, v0
        beq v0, zero, :FromSet.skip5
        nop

    FromSet.skip6:
        lw v0, :Item.ISize(t1)
        sw v0, :Item.IValid(t1)
        lw v0, :Item.ISizeHigh(t1)
        sw v0, :Item.IValidHigh(t1)

    FromSet.skip5:
        lw v0, :Item.IFirst(t1)
        bne v0, zero, :FromSet.skip7
        nop

        sw zero, :Item.IJoined(t1)

    FromSet.skip7:
        lw v0, $8(t2)
        sw v0, :Item.Made(t1)
        lw v0, $c(t2)
        sw v0, :Item.Written(t1)
        lw v0, $10(t2)
        sw v0, :Item.Used(t1)
        jr ra
        addiu v0, zero, 1


//------------------------------------------------------------------------------
// Writes size, first cluster and time of a file into its entry, after everything that they stand for
//------------------------------------------------------------------------------
fnc Save(EE a0) \s0,s1,s2,s3
{
    // s0 = a/p, s1 = o, s2 = v, s3 = last
    addiu sp, sp, -136
    addu s1, a0, zero
    setreg s0, :My
    lw s2, :Node.On(s1)
    lw v0, :Node.Changed(s1)
    beq v0, zero, :Save.end
    addiu v0, zero, 1

    bne s2, zero, :Save.skip2
    addiu v0, zero, :Error.Device

    sw v0, :My.Err(s0)
    beq zero, zero, :Save.end
    addu v0, zero, zero

    Save.skip2:
        lw v0, :Vol.Good(s2)
        bne v0, zero, :Save.skip3
        addiu v0, zero, :Error.Protected

        sw v0, :My.Err(s0)
        beq zero, zero, :Save.end
        addu v0, zero, zero

    Save.skip3:
        jal :Flush
        addu a0, s2, zero

        beq v0, zero, :Save.end
        addu v0, zero, zero

        addiu a0, sp, $10
        addiu a1, zero, 0
        jal :MemSet
        addiu a2, zero, 64

        sw s2, $14(sp)
        lw v0, :Node.Up(s1)
        sw v0, $18(sp)
        lw v0, :Node.UpJoined(s1)
        sw v0, $2c(sp)
        lw v0, :Node.UpIndex(s1)
        addiu v0, v0, 32
        sw v0, $40(sp)
        lw v0, :Node.Up(s1)
        bne v0, zero, :Save.skip5
        nop

        lw v0, :Vol.RootCount(s2)
        sw v0, $40(sp)

    Save.skip5:
        addiu a0, sp, $50
        jal :StartWalk
        addiu a1, sp, $10

        lw v1, :Vol.Kind(s2)
        addiu v0, zero, :Exfat
        bne v1, v0, :Save.skip6
        nop

        lw s3, $1cc(s0)
        addiu a0, sp, $50
        jal :ReadSet
        lw a1, :Node.UpIndex(s1)

        bne v0, zero, :Save.skip7
        nop

        lw v0, :My.Err(s0)
        bne v0, zero, :Save.skip8
        addu a0, s2, zero

        jal :Damage
        nop

    Save.skip8:
        beq zero, zero, :Save.end
        addu v0, zero, zero

    Save.skip7:
        sw s3, $1cc(s0)
        lw s0, :My.Set(s0)
        lw v0, :Node.Joined(s1)
        sll v0, v0, 1
        ori v0, v0, 1
        sb v0, $21(s0)
        lw v0, :Node.Valid(s1)
        sw v0, $28(s0)
        lw v0, :Node.ValidHigh(s1)
        sw v0, $2c(s0)
        lw v0, :Node.First(s1)
        sw v0, $34(s0)
        lw v0, :Node.Size(s1)
        sw v0, $38(s0)
        lw v0, :Node.SizeHigh(s1)
        sw v0, $3c(s0)
        lw v0, :Node.Attr(s1)
        andi v0, v0, 16
        bne v0, zero, :Save.skip9
        nop

        jal :Now
        nop

        sw v0, $c(s0)
        sb zero, $15(s0)
        sb zero, $17(s0)
        lhu v0, $4(s0)
        ori v0, v0, 32
        sh v0, $4(s0)

    Save.skip9:
        addiu a0, sp, $50
        jal :WriteSet
        lw a1, :Node.UpIndex(s1)

        bne v0, zero, :Save.join
        addu v0, zero, zero

        beq zero, zero, :Save.end
        nop

    Save.skip6:
        addiu a0, sp, $50
        jal :Entry
        lw a1, :Node.UpIndex(s1)

        addu s0, v0, zero
        beq s0, zero, :Save.end
        addu v0, zero, zero

        jal :Now
        nop

        lw v1, :Node.First(s1)
        sh v1, $1a(s0)
        lw v1, :Node.First(s1)
        srl v1, v1, 16
        sh v1, $14(s0)
        lw v1, :Node.Size(s1)
        sw v1, $1c(s0)
        sh v0, $16(s0)
        srl v1, v0, 16
        sh v1, $18(s0)
        srl v0, v0, 16
        sh v0, $12(s0)
        lbu v0, $b(s0)
        ori v0, v0, 32
        sb v0, $b(s0)
        addu a0, s2, zero
        jal :Touch
        addu a1, s0, zero

    Save.join:
        sw zero, :Node.Changed(s1)
        jal :Flush
        addu a0, s2, zero

    Save.end:
        addiu sp, sp, 136
}


//==============================================================================
// Clusters
//==============================================================================

//------------------------------------------------------------------------------
ClusterSector:
    lw v0, :Vol.DataStart(a0)
    addiu t0, a1, -2
    lw v1, :Vol.CShift(a0)
    lw t1, :Vol.Shift(a0)
    subu v1, v1, t1
    sllv v1, t0, v1
    jr ra
    addu v0, v0, v1


//------------------------------------------------------------------------------
// The volume does not add up: no more writes
//------------------------------------------------------------------------------
Damage:
    setreg v0, :My
    sw zero, :Vol.Good(a0)
    addiu v1, zero, :Error.Broken
    jr ra
    sw v1, :My.Err(v0)


//------------------------------------------------------------------------------
// What the table says about a cluster: the next one, 0 free, End; or something else
//------------------------------------------------------------------------------
fnc GetFat(EE a0, EE a1) \s0,s1,s2,s3
{
    // s0 = x, s1 = v, s2 = c, s3 = at/kind
    addu s1, a0, zero
    lw s3, :Vol.Kind(s1)
    addiu v0, zero, 12
    bne s3, v0, :GetFat.skip
    addu s2, a1, zero

    srl v0, s2, 1
    addu s3, s2, v0
    addu a0, s1, zero
    lw a1, :Vol.FatStart(s1)
    jal :SectorAt
    addu a2, s3, zero

    bne v0, zero, :GetFat.skip2
    nop

    beq zero, zero, :GetFat.end
    addu v0, zero, zero

    GetFat.skip2:
        lbu s0, $0(v0)
        addu a0, s1, zero
        lw a1, :Vol.FatStart(s1)
        jal :SectorAt
        addiu a2, s3, 1

        bne v0, zero, :GetFat.skip3
        nop

        beq zero, zero, :GetFat.end
        addu v0, zero, zero

    GetFat.skip3:
        lbu v0, $0(v0)
        sll v0, v0, 8
        or s0, s0, v0
        andi v0, s2, 1
        beq v0, zero, :GetFat.skip4
        nop

        srl s0, s0, 4

    GetFat.skip4:
        andi s0, s0, $fff
        sltiu v0, s0, $ff8
        beq v0, zero, :GetFat.end
        addiu v0, zero, :End

        beq zero, zero, :GetFat.end
        addu v0, s0, zero

    GetFat.skip:
        addiu v0, zero, 16
        bne s3, v0, :GetFat.skip6
        addu a0, s1, zero

        lw a1, :Vol.FatStart(s1)
        jal :SectorAt
        sll a2, s2, 1

        bne v0, zero, :GetFat.skip7
        nop

        beq zero, zero, :GetFat.end
        addu v0, zero, zero

    GetFat.skip7:
        lhu s0, $0(v0)
        ori v0, zero, $fff8
        sltu v0, s0, v0
        beq v0, zero, :GetFat.end
        addiu v0, zero, :End

        beq zero, zero, :GetFat.end
        addu v0, s0, zero

    GetFat.skip6:
        addu a0, s1, zero
        lw v1, :Vol.FatStart(s1)
        lw v0, :Vol.Shift(s1)
        addiu v0, v0, -2
        srlv v0, s2, v0
        jal :Sector
        addu a1, v1, v0

        bne v0, zero, :GetFat.skip9
        nop

        beq zero, zero, :GetFat.end
        addu v0, zero, zero

    GetFat.skip9:
        sll v1, s2, 2
        lw t0, :Vol.Bytes(s1)
        addiu t0, t0, -1
        and v1, v1, t0
        addu v0, v0, v1
        lw s0, $0(v0)
        addiu v0, zero, 32
        bne s3, v0, :GetFat.skip10
        nop

        setreg v0, $0fffffff
        and s0, s0, v0
        setreg v0, $0ffffff8
        sltu v0, s0, v0
        beq v0, zero, :GetFat.end
        addiu v0, zero, :End

        beq zero, zero, :GetFat.end
        addu v0, s0, zero

    GetFat.skip10:
        addiu v0, zero, -8
        sltu v0, s0, v0
        beq v0, zero, :GetFat.end
        addiu v0, zero, :End

        addu v0, s0, zero

    GetFat.end:
        nop
}


//------------------------------------------------------------------------------
fnc SetFat(EE a0, EE a1, EE a2) \s0,s1,s2,s3
{
    // s0 = v, s1 = x, s2 = c, s3 = at/kind
    addu s0, a0, zero
    addu s2, a1, zero
    lw s3, :Vol.Kind(s0)
    addiu v0, zero, 12
    bne s3, v0, :SetFat.skip
    addu s1, a2, zero

    srl v0, s2, 1
    addu s3, s2, v0
    andi s1, s1, $fff
    addu a0, s0, zero
    lw a1, :Vol.FatStart(s0)
    jal :SectorAt
    addu a2, s3, zero

    beq v0, zero, :SetFat.end
    nop

    andi v1, s2, 1
    beq v1, zero, :SetFat.skip3
    nop

    lbu v1, $0(v0)
    andi t0, v1, 15
    sll v1, s1, 4
    or v1, t0, v1
    beq zero, zero, :SetFat.join
    sb v1, $0(v0)

    SetFat.skip3:
        sb s1, $0(v0)

    SetFat.join:
        addu a0, s0, zero
        jal :Touch
        addu a1, v0, zero

        addu a0, s0, zero
        lw a1, :Vol.FatStart(s0)
        jal :SectorAt
        addiu a2, s3, 1

        beq v0, zero, :SetFat.end
        nop

        andi v1, s2, 1
        beq v1, zero, :SetFat.skip5
        srl v1, s1, 4

        beq zero, zero, :SetFat.join2
        sb v1, $0(v0)

    SetFat.skip5:
        lbu v1, $0(v0)
        andi v1, v1, 240
        srl t0, s1, 8
        or v1, v1, t0
        sb v1, $0(v0)

    SetFat.join2:
        addu a0, s0, zero
        jal :Touch
        addu a1, v0, zero

        beq zero, zero, :SetFat.end
        nop

    SetFat.skip:
        addiu v0, zero, 16
        bne s3, v0, :SetFat.skip6
        addu a0, s0, zero

        lw a1, :Vol.FatStart(s0)
        jal :SectorAt
        sll a2, s2, 1

        beq v0, zero, :SetFat.end
        nop

        beq zero, zero, :SetFat.join3
        sh s1, $0(v0)

    SetFat.skip6:
        addu a0, s0, zero
        lw v1, :Vol.FatStart(s0)
        lw v0, :Vol.Shift(s0)
        addiu v0, v0, -2
        srlv v0, s2, v0
        jal :Sector
        addu a1, v1, v0

        beq v0, zero, :SetFat.end
        nop

        sll t0, s2, 2
        lw v1, :Vol.Bytes(s0)
        addiu v1, v1, -1
        and v1, t0, v1
        addu v0, v0, v1
        addiu v1, zero, 32
        bne s3, v1, :SetFat.skip9
        nop

        setreg v1, $0fffffff
        and t1, s1, v1
        lw t0, $0(v0)
        lui v1, $f000
        and v1, t0, v1
        or s1, t1, v1

    SetFat.skip9:
        sw s1, $0(v0)

    SetFat.join3:
        addu a0, s0, zero
        jal :Touch
        addu a1, v0, zero

    SetFat.end:
        nop
}


//------------------------------------------------------------------------------
// The sector of the table that has a cluster
//------------------------------------------------------------------------------
FatSector:
    lw v1, :Vol.Kind(a0)
    addiu v0, zero, 12
    bne v1, v0, :FatSector.skip
    srl v0, a1, 1

    beq zero, zero, :FatSector.join
    addu a1, a1, v0

    FatSector.skip:
        lw v1, :Vol.Kind(a0)
        addiu v0, zero, 16
        beq v1, v0, :FatSector.join
        sll a1, a1, 1

        lw v0, :Vol.Shift(a0)
        addiu v0, v0, -1
        jr ra
        srlv v0, a1, v0

    FatSector.join:
        lw v0, :Vol.Shift(a0)
        jr ra
        srlv v0, a1, v0


//------------------------------------------------------------------------------
// The next cluster, or End. 0 with Err if the table is wrong there.
//------------------------------------------------------------------------------
fnc Next(EE a0, EE a1) \s0,s1
{
    // s1 = v
    addu s1, a0, zero
    setreg s0, :My
    jal :GetFat
    addu a0, s1, zero

    lw v1, :My.Err(s0)
    beq v1, zero, :Next.skip
    nop

    beq zero, zero, :Next.end
    addu v0, zero, zero

    Next.skip:
        addiu v1, zero, :End
        bne v0, v1, :Next.skip2
        nop

        beq zero, zero, :Next.end
        nop

    Next.skip2:
        addiu t0, v0, -2
        lw v1, :Vol.Clusters(s1)
        sltu v1, t0, v1
        bne v1, zero, :Next.skip3
        addu a0, s1, zero

        jal :Damage
        nop

        beq zero, zero, :Next.end
        addu v0, zero, zero

    Next.skip3:

    Next.end:
        nop
}


//------------------------------------------------------------------------------
// The cluster of a number in a file or folder; 0 behind the last one (or with Err)
//------------------------------------------------------------------------------
fnc Locate(EE a0, EE a1) \s0,s1,s2,s3,s4
{
    // s0 = at, s1 = c, s2 = f, s3 = n, s4 = v
    addu s2, a0, zero
    addu s3, a1, zero
    lw v0, :File.Of(s2)
    lw v1, :Node.Joined(v0)
    beq v1, zero, :Locate.skip
    lw s4, :Node.On(v0)

    lw v0, :Node.First(v0)
    addu s1, v0, s3
    addiu v0, s1, -2
    lw v1, :Vol.Clusters(s4)
    sltu v0, v0, v1
    beq v0, zero, :Locate.end
    addu v0, zero, zero

    beq zero, zero, :Locate.end
    addu v0, s1, zero

    Locate.skip:
        lw s1, :File.Cluster(s2)
        beq s1, zero, :Locate.skip4
        lw s0, :File.Index(s2)

        sltu v1, s3, s0
        beq v1, zero, :Locate.skip3
        nop

    Locate.skip4:
        lw s1, :Node.First(v0)
        addiu s0, zero, 0

    Locate.skip3:
        beq s1, zero, :Locate.end
        addu v0, zero, zero

    Locate.loop:
        beq s0, s3, :Locate.done
        addu a0, s4, zero

        jal :Next
        addu a1, s1, zero

        beq v0, zero, :Locate.skip7
        addiu v1, zero, :End

        bne v0, v1, :Locate.skip6
        nop

    Locate.skip7:
        sw s1, :File.Cluster(s2)
        sw s0, :File.Index(s2)
        beq zero, zero, :Locate.end
        addu v0, zero, zero

    Locate.skip6:
        addu s1, v0, zero
        beq zero, zero, :Locate.loop
        addiu s0, s0, 1

    Locate.done:
        sw s1, :File.Cluster(s2)
        sw s0, :File.Index(s2)
        addu v0, s1, zero

    Locate.end:
        nop
}


//------------------------------------------------------------------------------
// Counts the clusters of a file
//------------------------------------------------------------------------------
fnc Measure(EE a0) \s0,s1,s2,s3,s4
{
    // s1 = n, s2 = v, s3 = last, s4 = o
    addu s4, a0, zero
    setreg s0, :My
    lw v1, :Node.Have(s4)
    addiu v0, zero, -1
    bne v1, v0, :Measure.end
    addiu v0, zero, 1

    lw s2, :Node.On(s4)
    lw a1, :Node.First(s4)
    addiu s1, zero, 0
    lw v0, :Node.Joined(s4)
    beq v0, zero, :Measure.loop
    addiu s3, zero, 0

    lw v0, :Vol.CShift(s2)
    lw v1, :Node.Size(s4)
    lw t0, :Vol.CBytes(s2)
    addu v1, v1, t0
    addiu v1, v1, -1
    lw t1, :Node.SizeHigh(s4)
    lw t0, :Node.Size(s4)
    sltu t0, v1, t0
    addu t0, t1, t0
    srlv t1, v1, v0
    addiu v1, zero, 32
    subu v0, v1, v0
    sllv v0, t0, v0
    or s1, t1, v0
    addu v0, a1, s1
    beq zero, zero, :Measure.join
    addiu s3, v0, -1

    Measure.loop:
        beq a1, zero, :Measure.join
        addiu v0, zero, :End

        beq a1, v0, :Measure.join
        nop

        addiu s1, s1, 1
        lw v0, :Vol.Clusters(s2)            // it goes round in circles
        sltu v0, v0, s1
        beq v0, zero, :Measure.skip3
        addu s3, a1, zero

        jal :Damage
        addu a0, s2, zero

        beq zero, zero, :Measure.end
        addu v0, zero, zero

    Measure.skip3:
        jal :Next
        addu a0, s2, zero

        addu a1, v0, zero
        lw v0, :My.Err(s0)
        beq v0, zero, :Measure.loop
        addu v0, zero, zero

    beq zero, zero, :Measure.end
    nop

    Measure.join:
        sw s1, :Node.Have(s4)
        sw s3, :Node.Tail(s4)
        addiu v0, zero, 1

    Measure.end:
        nop
}


//------------------------------------------------------------------------------
// Makes a file at least so many clusters long. 0 with Err; then it may have got some of them.
//------------------------------------------------------------------------------
fnc Reach(EE a0, EE a1) \s0,s1,s2,s3,s4,s5
{
    // s1 = x, s2 = o, s3 = v, s4 = c, s5 = count
    addu s2, a0, zero
    addu s5, a1, zero
    setreg s0, :My
    lw s3, :Node.On(s2)
    jal :Measure
    addu a0, s2, zero

    beq v0, zero, :Reach.end
    addu v0, zero, zero

    Reach.loop:
        lw v0, :Node.Have(s2)
        sltu v0, v0, s5
        beq v0, zero, :Reach.done
        nop

        lw v0, :Node.Have(s2)
        bne v0, zero, :Reach.skip2
        lw a1, :Node.Tail(s2)

        lw a1, :Vol.Hint(s3)

    Reach.skip2:
        jal :Take
        addu a0, s3, zero

        addu s4, v0, zero
        beq s4, zero, :Reach.end
        addu v0, zero, zero

        lw v0, :Node.Attr(s2)               // a folder must end somewhere
        andi v0, v0, 16
        beq v0, zero, :Reach.skip4
        addu a0, s3, zero

        jal :Wipe
        addu a1, s4, zero

        beq v0, zero, :Reach.end
        addu v0, zero, zero

    Reach.skip4:
        lw v0, :Node.Have(s2)
        bne v0, zero, :Reach.skip5
        nop

        sw s4, :Node.First(s2)
        lw v0, :Vol.Kind(s3)
        xori v0, v0, :Exfat
        sltiu v0, v0, 1
        beq zero, zero, :Reach.join
        sw v0, :Node.Joined(s2)

    Reach.skip5:
        lw v1, :Vol.Kind(s3)
        addiu v0, zero, :Exfat
        bne v1, v0, :Reach.skip6
        nop

        lw v0, :Node.Joined(s2)             // from now on the table must know them
        beq v0, zero, :Reach.skip7
        nop

        lw v0, :Node.Tail(s2)
        addiu v0, v0, 1
        beq s4, v0, :Reach.skip7
        nop

        lw s1, :Node.First(s2)

    Reach.loop2:
        lw v0, :Node.Tail(s2)
        beq s1, v0, :Reach.done2
        addu a0, s3, zero

        addu a1, s1, zero
        jal :SetFat
        addiu a2, s1, 1

        beq zero, zero, :Reach.loop2
        addiu s1, s1, 1

    Reach.done2:
        addu a0, s3, zero
        addu a1, s1, zero
        jal :SetFat
        addiu a2, zero, :End

        sw zero, :Node.Joined(s2)

    Reach.skip7:
        lw v0, :Node.Joined(s2)
        bne v0, zero, :Reach.join2
        addu a0, s3, zero

        addu a1, s4, zero
        jal :SetFat
        addiu a2, zero, :End

        jal :Flush
        addu a0, s3, zero

        beq v0, zero, :Reach.end
        addu v0, zero, zero

        addu a0, s3, zero
        lw a1, :Node.Tail(s2)
        jal :SetFat
        addu a2, s4, zero

        beq zero, zero, :Reach.join2
        nop

    Reach.skip6:
        // the new one must be marked on the stick before the old end leads to it
        lw v1, :Vol.Kind(s3)
        addiu v0, zero, 12
        beq v1, v0, :Reach.skip11
        addu a0, s3, zero

        jal :FatSector
        addu a1, s4, zero

        addu s1, v0, zero
        addu a0, s3, zero
        jal :FatSector
        lw a1, :Node.Tail(s2)

        beq s1, v0, :Reach.skip10
        nop

    Reach.skip11:
        jal :Flush
        addu a0, s3, zero

        beq v0, zero, :Reach.end
        addu v0, zero, zero

    Reach.skip10:
        addu a0, s3, zero
        lw a1, :Node.Tail(s2)
        jal :SetFat
        addu a2, s4, zero

    Reach.join2:
        lw v0, :My.Err(s0)
        bne v0, zero, :Reach.end
        addu v0, zero, zero

    Reach.join:
        sw s4, :Node.Tail(s2)
        lw v0, :Node.Have(s2)
        addiu v0, v0, 1
        sw v0, :Node.Have(s2)
        addiu v0, zero, 1
        beq zero, zero, :Reach.loop
        sw v0, :Node.Changed(s2)

    Reach.done:
        addiu v0, zero, 1

    Reach.end:
        nop
}


//------------------------------------------------------------------------------
// Gives back what a file has behind its end
//------------------------------------------------------------------------------
fnc Cut(EE a0) \s0,s1,s2,s3,s4,s5,s6,s7
{
    // s1 = o, s2 = tail, s3 = v, s4 = count, s5 = first, s6 = have, s7 = joined
    addiu sp, sp, -72
    addu s1, a0, zero
    setreg s0, :My
    lw s3, :Node.On(s1)
    lw v0, :Vol.CShift(s3)
    lw s6, :Node.Have(s1)
    lw s5, :Node.First(s1)
    addiu v1, zero, -1
    beq s6, v1, :Cut.end
    lw s7, :Node.Joined(s1)

    lw t0, :Node.Size(s1)
    lw v1, :Vol.CBytes(s3)
    addu v1, t0, v1
    addiu t0, v1, -1
    lw t1, :Node.SizeHigh(s1)
    lw v1, :Node.Size(s1)
    sltu v1, t0, v1
    addu v1, t1, v1
    srlv t1, t0, v0
    addiu t0, zero, 32
    subu v0, t0, v0
    sllv v0, v1, v0
    or s4, t1, v0
    sltu v0, s4, s6
    beq v0, zero, :Cut.end
    nop

    bne s4, zero, :Cut.skip3
    nop

    sw zero, :Node.First(s1)
    sw zero, :Node.Joined(s1)
    beq zero, zero, :Cut.join
    addiu s2, zero, 0

    Cut.skip3:
        addu v0, s5, s4
        addiu s2, v0, -1
        lw v0, :Node.Joined(s1)
        bne v0, zero, :Cut.join
        addiu s5, s2, 1

        addiu a0, sp, $10
        jal :StartWalk
        addu a1, s1, zero

        addiu a0, sp, $10
        jal :Locate
        addiu a1, s4, -1

        addu s2, v0, zero
        beq s2, zero, :Cut.end
        nop

        addu a0, s3, zero
        jal :Next
        addu a1, s2, zero

        addu s5, v0, zero
        lw v0, :My.Err(s0)
        bne v0, zero, :Cut.end
        nop

        addu a0, s3, zero
        addu a1, s2, zero
        jal :SetFat
        addiu a2, zero, :End

        jal :Flush
        addu a0, s3, zero

        beq v0, zero, :Cut.end
        nop

    Cut.join:
        sw s4, :Node.Have(s1)
        sw s2, :Node.Tail(s1)
        addu a0, s3, zero
        addu a1, s5, zero
        addu a2, s7, zero
        jal :FreeChain
        subu a3, s6, s4

    Cut.end:
        addiu sp, sp, 72
}


//------------------------------------------------------------------------------
// A free cluster behind another one, marked as the end of a file. 0 with Err if there is none.
//------------------------------------------------------------------------------
fnc Take(EE a0, EE a1) \s0,s1,s2,s3,s4,s5
{
    // s0 = c, s1 = v, s3 = n, s4 = last, s5 = odd
    addu s1, a0, zero
    setreg s2, :My
    lw s3, :Vol.Clusters(s1)
    addu s0, a1, zero
    addiu s4, s3, 1
    lw v0, :Vol.Kind(s1)
    xori v0, v0, 12
    sltiu s5, v0, 1

    Take.loop2:
        beq s3, zero, :Take.done2
        nop

        addiu s0, s0, 1
        sltu v0, s4, s0
        bne v0, zero, :Take.skip2
        sltiu v0, s0, 2

        beq v0, zero, :Take.skip
        nop

    Take.skip2:
        addiu s0, zero, 2

    Take.skip:
        lw v1, :Vol.Kind(s1)
        addiu v0, zero, :Exfat
        bne v1, v0, :Take.skip3
        addiu s3, s3, -1

        addu a0, s1, zero
        lw a1, :Vol.Bitmap(s1)
        addiu v0, s0, -2
        jal :SectorAt
        srl a2, v0, 3

        addu a1, v0, zero
        beq a1, zero, :Take.end
        addu v0, zero, zero

        lbu v0, $0(a1)
        addiu v1, s0, -2
        addiu t0, zero, 255
        bne v0, t0, :Take.skip5
        andi v1, v1, 7

        bne v1, zero, :Take.skip5
        sltiu t0, s3, 8

        bne t0, zero, :Take.skip5
        addiu t0, s0, 8

        sltu t0, s4, t0
        bne t0, zero, :Take.skip5
        nop

        addiu s0, s0, 7
        beq zero, zero, :Take.loop2
        addiu s3, s3, -7

    Take.skip5:
        srlv t0, v0, v1
        andi t0, t0, 1
        bne t0, zero, :Take.loop2
        addiu t0, zero, 1

        sllv v1, t0, v1
        or v0, v0, v1
        sb v0, $0(a1)
        jal :Touch
        addu a0, s1, zero

        beq zero, zero, :Take.join
        nop

    Take.skip3:
        addu a0, s1, zero
        jal :GetFat
        addu a1, s0, zero

        lw v1, :My.Err(s2)
        beq v1, zero, :Take.skip7
        nop

        beq zero, zero, :Take.end
        addu v0, zero, zero

    Take.skip7:
        bne v0, zero, :Take.loop2           // half in one sector, half in the next: only if nothing else is left
        nop

        beq s5, zero, :Take.skip8
        srl v0, s0, 1

        addu v1, s0, v0
        lw v0, :Vol.Bytes(s1)
        addiu v0, v0, -1
        and v1, v1, v0
        lw v0, :Vol.Bytes(s1)
        addiu v0, v0, -1
        beq v1, v0, :Take.loop2
        nop

    Take.skip8:
        addu a0, s1, zero
        addu a1, s0, zero
        jal :SetFat
        addiu a2, zero, :End

        lw v0, :My.Err(s2)
        bne v0, zero, :Take.end
        addu v0, zero, zero

    Take.join:
        sw s0, :Vol.Hint(s1)
        lw v1, :Vol.Free(s1)
        addiu v0, zero, -1
        beq v1, v0, :Take.skip11
        nop

        lw v0, :Vol.Free(s1)
        beq v0, zero, :Take.skip11
        nop

        lw v0, :Vol.Free(s1)
        addiu v0, v0, -1
        sw v0, :Vol.Free(s1)

    Take.skip11:
        beq zero, zero, :Take.end
        addu v0, s0, zero

    Take.done2:
        bne s5, zero, :Take.skip12
        addiu v0, zero, :Error.Full

        sw v0, :My.Err(s2)
        beq zero, zero, :Take.end
        addu v0, zero, zero

    Take.skip12:
        addiu s5, zero, 0
        beq zero, zero, :Take.loop2
        lw s3, :Vol.Clusters(s1)

    Take.end:
        nop
}


//------------------------------------------------------------------------------
// Gives clusters back: a chain, or with joined some that lie one behind the other
//------------------------------------------------------------------------------
fnc FreeChain(EE a0, EE a1, EE a2, EE a3) \s0,s1,s2,s3,s4,s5,s6,s7,fp
{
    // s1 = v, s2 = c, s3 = n, s4 = there, s5 = s, s6 = next, s7 = joined, fp = count
    addu s1, a0, zero
    addu s2, a1, zero
    addu s7, a2, zero
    setreg s0, :My
    beq s2, zero, :FreeChain.end
    addu fp, a3, zero

    addiu s3, zero, 0
    addiu s4, zero, -1

    FreeChain.loop:
        addiu v0, zero, :End
        beq s2, v0, :FreeChain.end
        nop

        beq s7, zero, :FreeChain.skip2
        nop

        beq s3, fp, :FreeChain.end
        nop

        beq zero, zero, :FreeChain.join
        addiu s6, s2, 1

    FreeChain.skip2:
        addu a0, s1, zero
        jal :Next
        addu a1, s2, zero

        addu s6, v0, zero
        lw v0, :My.Err(s0)
        bne v0, zero, :FreeChain.end
        nop

        lw v0, :Vol.Clusters(s1)
        sltu v0, v0, s3
        bne v0, zero, :FreeChain.end
        nop

        // from the start to the end also on the stick: what is left is always a whole chain
        addu a0, s1, zero
        jal :FatSector
        addu a1, s2, zero

        addu s5, v0, zero
        lw v1, :Vol.Kind(s1)
        addiu v0, zero, :Exfat
        beq v1, v0, :FreeChain.join
        nop

        beq s5, s4, :FreeChain.join
        addiu v0, zero, -1

        beq s4, v0, :FreeChain.skip7
        addu a0, s1, zero

        jal :Flush
        nop

        beq v0, zero, :FreeChain.end
        nop

    FreeChain.skip7:
        addu s4, s5, zero

    FreeChain.join:
        lw v1, :Vol.Kind(s1)
        addiu v0, zero, :Exfat
        bne v1, v0, :FreeChain.skip8
        addu a0, s1, zero

        lw a1, :Vol.Bitmap(s1)
        addiu v0, s2, -2
        jal :SectorAt
        srl a2, v0, 3

        beq v0, zero, :FreeChain.end
        nop

        lbu t1, $0(v0)
        addiu t0, zero, -1
        addiu v1, zero, 1
        addiu t2, s2, -2
        andi t2, t2, 7
        sllv v1, v1, t2
        subu v1, t0, v1
        and v1, t1, v1
        sb v1, $0(v0)
        addu a0, s1, zero
        jal :Touch
        addu a1, v0, zero

        beq zero, zero, :FreeChain.join2
        nop

    FreeChain.skip8:
        addu a0, s1, zero
        addu a1, s2, zero
        jal :SetFat
        addiu a2, zero, 0

    FreeChain.join2:
        lw v1, :Vol.Free(s1)
        addiu v0, zero, -1
        beq v1, v0, :FreeChain.skip10
        nop

        lw v0, :Vol.Free(s1)
        addiu v0, v0, 1
        sw v0, :Vol.Free(s1)

    FreeChain.skip10:
        addu s2, s6, zero
        beq zero, zero, :FreeChain.loop
        addiu s3, s3, 1

    FreeChain.end:
        nop
}


//------------------------------------------------------------------------------
fnc CountFree(EE a0) \s0,s1,s2,s3,s4
{
    // s1 = c, s2 = n, s3 = last, s4 = v
    addu s4, a0, zero
    setreg s0, :My
    addiu s2, zero, 0
    addiu s1, zero, 2
    lw v0, :Vol.Clusters(s4)
    addiu s3, v0, 1

    CountFree.loop:
        sltu v0, s3, s1
        bne v0, zero, :CountFree.done
        nop

        lw v1, :Vol.Kind(s4)
        addiu v0, zero, :Exfat
        bne v1, v0, :CountFree.skip
        addu a0, s4, zero

        lw a1, :Vol.Bitmap(s4)
        addiu v0, s1, -2
        jal :SectorAt
        srl a2, v0, 3

        bne v0, zero, :CountFree.skip2
        nop

        beq zero, zero, :CountFree.end
        addu v0, zero, zero

    CountFree.skip2:
        lbu v0, $0(v0)
        addiu v1, zero, 8

    CountFree.loop2:
        beq v1, zero, :CountFree.loop
        sltu t0, s3, s1

        bne t0, zero, :CountFree.skip3
        andi t0, v0, 1

        bne t0, zero, :CountFree.skip3
        nop

        addiu s2, s2, 1

    CountFree.skip3:
        srl v0, v0, 1
        addiu s1, s1, 1
        beq zero, zero, :CountFree.loop2
        addiu v1, v1, -1

    CountFree.skip:
        addu a0, s4, zero
        jal :GetFat
        addu a1, s1, zero

        bne v0, zero, :CountFree.skip4
        nop

        addiu s2, s2, 1

    CountFree.skip4:
        lw v0, :My.Err(s0)
        bne v0, zero, :CountFree.end
        addu v0, zero, zero

        beq zero, zero, :CountFree.loop
        addiu s1, s1, 1

    CountFree.done:
        addu v0, s2, zero

    CountFree.end:
        nop
}


//------------------------------------------------------------------------------
// Zeros in a whole cluster
//------------------------------------------------------------------------------
fnc Wipe(EE a0, EE a1) \s0,s1,s2,s3,s4
{
    // s1 = at, s2 = n, s3 = end, s4 = v
    addiu sp, sp, -24
    addu s4, a0, zero
    setreg s0, :My
    jal :ClusterSector
    addu a0, s4, zero

    addu s1, v0, zero
    addiu t0, zero, 1
    lw v1, :Vol.CShift(s4)
    lw v0, :Vol.Shift(s4)
    subu v0, v1, v0
    sllv v0, t0, v0
    addu s3, s1, v0

    Wipe.loop:
        sltu v0, s1, s3
        beq v0, zero, :Wipe.done
        addiu v1, zero, $1000

        lw v0, :Vol.Shift(s4)
        srlv s2, v1, v0
        subu v0, s3, s1
        sltu v0, v0, s2
        beq v0, zero, :Wipe.skip
        nop

        subu s2, s3, s1

    Wipe.skip:
        lw v0, :My.Path(s0)
        addiu a0, v0, $400
        addiu a1, zero, 0
        jal :MemSet
        addiu a2, zero, $1000

        addiu v0, zero, 1
        sw v0, $10(sp)
        addu a0, s4, zero
        addu a1, s1, zero
        addu a2, s2, zero
        lw v0, :My.Path(s0)
        jal :Direct
        addiu a3, v0, $400

        beq v0, zero, :Wipe.end
        addu v0, zero, zero

        beq zero, zero, :Wipe.loop
        addu s1, s1, s2

    Wipe.done:
        addiu v0, zero, 1

    Wipe.end:
        addiu sp, sp, 24
}


//==============================================================================
// Volumes
//==============================================================================

//------------------------------------------------------------------------------
// Before the first change: may it be written? Then the stick says that it is in use, and that the number of free
// clusters is not sure.
//------------------------------------------------------------------------------
fnc Change(EE a0) \s0
{
    // s0 = v
    addu s0, a0, zero
    setreg v0, :My
    lw v1, :Vol.Good(s0)
    bne v1, zero, :Change.skip
    addiu v1, zero, :Error.Protected

    sw v1, :My.Err(v0)
    beq zero, zero, :Change.end
    addu v0, zero, zero

    Change.skip:
        lw v0, :Vol.Marked(s0)
        bne v0, zero, :Change.end
        addiu v0, zero, 1

        addu a0, s0, zero
        jal :MarkFat
        addiu a1, zero, 0

        beq v0, zero, :Change.skip4
        addu a0, s0, zero

        jal :SetInfo
        addiu a1, zero, -1

        beq v0, zero, :Change.skip4
        addu a0, s0, zero

        jal :Flush
        nop

        bne v0, zero, :Change.skip3
        nop

    Change.skip4:
        beq zero, zero, :Change.end
        addu v0, zero, zero

    Change.skip3:
        addiu v0, zero, 1
        sw v0, :Vol.Marked(s0)
        addiu v0, zero, 1

    Change.end:
        nop
}


//------------------------------------------------------------------------------
// Everything goes to the stick, and it is marked as put away if it was so before
//------------------------------------------------------------------------------
fnc Rest(EE a0) \s0,s1,s2,s3
{
    // s1 = o, s2 = n, s3 = v
    addu s3, a0, zero
    setreg s0, :My
    lw s1, :My.Nodes(s0)
    addiu s2, zero, :Nodes.Count

    Rest.loop:
        beq s2, zero, :Rest.done
        nop

        lw v0, :Node.Refs(s1)
        beq v0, zero, :Rest.skip
        nop

        lw v0, :Node.On(s1)
        bne v0, s3, :Rest.skip
        nop

        lw v0, :Node.Changed(s1)
        beq v0, zero, :Rest.skip
        addu a0, s1, zero

        jal :Save
        nop

        beq v0, zero, :Rest.end
        addu v0, zero, zero

    Rest.skip:
        addiu s1, s1, :NodeSize
        beq zero, zero, :Rest.loop
        addiu s2, s2, -1

    Rest.done:
        jal :Flush
        addu a0, s3, zero

        beq v0, zero, :Rest.end
        addu v0, zero, zero

        lw v0, :Vol.Marked(s3)
        beq v0, zero, :Rest.skip3
        nop

        lw v0, :Vol.Good(s3)
        beq v0, zero, :Rest.skip3
        nop

        lw v0, :Vol.WasDirty(s3)
        bne v0, zero, :Rest.skip4
        addu a0, s3, zero

        jal :MarkFat
        addiu a1, zero, 1

        beq v0, zero, :Rest.skip5
        addu a0, s3, zero

        jal :SetInfo
        lw a1, :Vol.Free(s3)

        beq v0, zero, :Rest.skip5
        addu a0, s3, zero

        jal :Flush
        nop

        bne v0, zero, :Rest.skip4
        nop

    Rest.skip5:
        beq zero, zero, :Rest.end
        addu v0, zero, zero

    Rest.skip4:
        sw zero, :Vol.Marked(s3)

    Rest.skip3:
        jal :FlushVolume
        lw a0, :Vol.Serial(s3)

        beq v0, zero, :Rest.skip6
        nop

        sw v0, :My.Err(s0)
        beq zero, zero, :Rest.end
        addu v0, zero, zero

    Rest.skip6:
        addiu v0, zero, 1

    Rest.end:
        nop
}


//------------------------------------------------------------------------------
// The mark: a bit in entry 1 of the table, or for exFAT in the first sector
//------------------------------------------------------------------------------
fnc MarkFat(EE a0, EE a1) \s0,s1
{
    // s0 = v, s1 = clean
    addu s0, a0, zero
    lw v0, :Vol.WasDirty(s0)
    bne v0, zero, :MarkFat.skip2
    addu s1, a1, zero

    lw v1, :Vol.Kind(s0)
    addiu v0, zero, 12
    bne v1, v0, :MarkFat.skip
    nop

    MarkFat.skip2:
        beq zero, zero, :MarkFat.end
        addiu v0, zero, 1

    MarkFat.skip:
        lw v1, :Vol.Kind(s0)
        addiu v0, zero, :Exfat
        bne v1, v0, :MarkFat.skip3
        addu a0, s0, zero

        jal :Sector
        addiu a1, zero, 0

        bne v0, zero, :MarkFat.skip4
        nop

        beq zero, zero, :MarkFat.end
        addu v0, zero, zero

    MarkFat.skip4:
        lbu v1, $6a(v0)
        addiu t0, zero, -3
        and t0, v1, t0
        addiu v1, zero, 1
        subu v1, v1, s1
        sll v1, v1, 1
        or v1, t0, v1
        sb v1, $6a(v0)
        addiu v1, zero, 255                 // how full it is: not known
        sb v1, $70(v0)
        addu a0, s0, zero
        jal :Touch
        addu a1, v0, zero

        beq zero, zero, :MarkFat.end
        addiu v0, zero, 1

    MarkFat.skip3:
        addu a0, s0, zero
        jal :Sector
        lw a1, :Vol.FatStart(s0)

        bne v0, zero, :MarkFat.skip5
        nop

        beq zero, zero, :MarkFat.end
        addu v0, zero, zero

    MarkFat.skip5:
        lw t0, :Vol.Kind(s0)
        addiu v1, zero, 16
        bne t0, v1, :MarkFat.skip6
        nop

        lbu v1, $3(v0)
        andi v1, v1, 127
        sll t0, s1, 7
        or v1, v1, t0
        beq zero, zero, :MarkFat.join
        sb v1, $3(v0)

    MarkFat.skip6:
        lbu v1, $7(v0)
        andi v1, v1, 247
        sll t0, s1, 3
        or v1, v1, t0
        sb v1, $7(v0)

    MarkFat.join:
        addu a0, s0, zero
        jal :Touch
        addu a1, v0, zero

        addiu v0, zero, 1

    MarkFat.end:
        nop
}


//------------------------------------------------------------------------------
fnc SetInfo(EE a0, EE a1) \s0,s1
{
    // s0 = v, s1 = free
    addu s0, a0, zero
    addu s1, a1, zero
    lw v0, :Vol.Info(s0)
    beq v0, zero, :SetInfo.end
    addiu v0, zero, 1

    addu a0, s0, zero
    jal :Sector
    lw a1, :Vol.Info(s0)

    bne v0, zero, :SetInfo.skip2
    nop

    beq zero, zero, :SetInfo.end
    addu v0, zero, zero

    SetInfo.skip2:
        sw s1, $1e8(v0)
        lw v1, :Vol.Hint(s0)
        sw v1, $1ec(v0)
        addu a0, s0, zero
        jal :Touch
        addu a1, v0, zero

        addiu v0, zero, 1

    SetInfo.end:
        nop
}


//------------------------------------------------------------------------------
// A volume is gone. Its files cannot be used any more.
//------------------------------------------------------------------------------
fnc Drop(EE a0) \s0,s1
{
    // s1 = v
    addu s1, a0, zero
    setreg s0, :My
    sw zero, :My.LastAt(s0)
    lw v1, :My.Nodes(s0)
    addiu v0, zero, :Nodes.Count

    Drop.loop:
        beq v0, zero, :Drop.done
        nop

        lw t0, :Node.On(v1)
        bne t0, s1, :Drop.skip
        nop

        sw zero, :Node.On(v1)

    Drop.skip:
        addiu v1, v1, :NodeSize
        beq zero, zero, :Drop.loop
        addiu v0, v0, -1

    Drop.done:
        lw v1, :My.Lines(s0)
        addiu v0, zero, :Lines.Count

    Drop.loop2:
        beq v0, zero, :Drop.done2
        nop

        lw t0, :Line.Owner(v1)
        bne t0, s1, :Drop.skip2
        nop

        sw zero, :Line.Owner(v1)
        sw zero, :Line.Marks(v1)

    Drop.skip2:
        addiu v1, v1, :LineSize
        beq zero, zero, :Drop.loop2
        addiu v0, v0, -1

    Drop.done2:
        lw v0, :Vol.Pages(s1)
        beq v0, zero, :Drop.skip3
        addiu a0, s0, :My.Bits

        jal :CpuSuspend
        nop

        jal :FreeMemory
        lw a0, :Vol.Pages(s1)

        jal :CpuResume
        lw a0, :My.Bits(s0)

    Drop.skip3:
        addu a0, s1, zero
        addiu a1, zero, 0
        jal :MemSet
        addiu a2, zero, :VolSize
}


//------------------------------------------------------------------------------
// Mount(volume, what USBMASS says): 0 or an error. Checks the first sector.
//------------------------------------------------------------------------------
fnc Mount(EE a0, EE a1) \s0,s1,s2,s3
{
    // s0 = r, s1 = v, s2 = m, s3 = info
    addu s1, a0, zero
    addu s3, a1, zero
    setreg s0, :My
    lw v1, :Vol.Refused(s1)
    lw v0, $0(s3)
    bne v1, v0, :Mount.skip
    nop

    beq zero, zero, :Mount.end
    lw v0, :Vol.Why(s1)

    Mount.skip:
        lw v0, :My.Cache(s0)                // memory only when there is a stick
        bne v0, zero, :Mount.skip2
        addiu a0, s0, :My.Bits

        jal :CpuSuspend
        nop

        addiu a0, zero, 0
        ori a1, zero, $ec00
        jal :AllocMemory
        addiu a2, zero, 0

        addu s2, v0, zero
        jal :CpuResume
        lw a0, :My.Bits(s0)

        beq s2, zero, :Mount.end
        addiu v0, zero, -12

        sw s2, :My.Cache(s0)
        ori v0, zero, $c000
        addu s2, s2, v0
        sw s2, :My.Path(s0)
        addiu v0, s2, $1400
        sw v0, :My.Name(s0)
        addiu v0, s2, $1640
        sw v0, :My.Want(s0)
        addiu v0, s2, $1880
        sw v0, :My.Found(s0)
        addiu v0, s2, $1b00
        sw v0, :My.Set(s0)
        addiu v0, s2, $1e00
        sw v0, :My.Keep(s0)
        addiu v0, s2, $1e40
        sw v0, :My.Nodes(s0)
        addiu v0, s2, $2240
        sw v0, :My.Files(s0)
        addiu v0, s2, $2580
        sw v0, :My.Lines(s0)
        lw a0, :My.Nodes(s0)
        addiu a1, zero, 0
        jal :MemSet
        addiu a2, zero, $800

    Mount.skip2:
        addu a0, s1, zero
        addiu a1, zero, 0
        jal :MemSet
        addiu a2, zero, :VolSize

        lw v0, $0(s3)
        sw v0, :Vol.Serial(s1)
        lw v0, $4(s3)
        sw v0, :Vol.Bytes(s1)
        lw v0, $8(s3)
        sw v0, :Vol.Sectors(s1)
        lw v0, $c(s3)
        sltiu v0, v0, 1
        sw v0, :Vol.Good(s1)
        addiu v0, zero, -1
        sw v0, :Vol.Free(s1)
        addiu v0, zero, 1
        sw v0, :Vol.Hint(s1)
        addiu v0, zero, 9

    Mount.loop:
        addiu v1, zero, 1
        sllv t0, v1, v0
        lw v1, :Vol.Bytes(s1)
        beq t0, v1, :Mount.done
        nop

        beq zero, zero, :Mount.loop
        addiu v0, v0, 1

    Mount.done:
        sw v0, :Vol.Shift(s1)
        addu a0, s1, zero
        jal :Sector
        addiu a1, zero, 0

        beq v0, zero, :Mount.skip4
        addiu v1, zero, 0

        lw t0, $4(v0)
        setreg v1, $54414658
        bne t0, v1, :Mount.skip5
        nop

        lw t0, $0(v0)
        setreg v1, $459076eb
        bne t0, v1, :Mount.skip5
        addu a0, s1, zero

        jal :MountExfat
        addu a1, v0, zero

        beq zero, zero, :Mount.skip4
        addu v1, v0, zero

    Mount.skip5:
        addu a0, s1, zero
        jal :MountFat
        addu a1, v0, zero

        addu v1, v0, zero

    Mount.skip4:
        bne v1, zero, :Mount.end
        addu v0, zero, zero

        lw s0, :My.Err(s0)
        bne s0, zero, :Mount.skip7
        nop

        addiu s0, zero, :Error.Broken

    Mount.skip7:
        jal :Drop
        addu a0, s1, zero

        addiu v0, zero, :Error.Broken
        bne s0, v0, :Mount.skip8
        nop

        lw v0, $0(s3)
        sw v0, :Vol.Refused(s1)
        sw s0, :Vol.Why(s1)

    Mount.skip8:
        addu v0, s0, zero

    Mount.end:
        nop
}


//------------------------------------------------------------------------------
Half:
    lbu v0, $0(a0)
    lbu v1, $1(a0)
    sll v1, v1, 8
    jr ra
    or v0, v0, v1


//------------------------------------------------------------------------------
fnc MountFat(EE a0, EE a1) \s0,s1,s2,s3,s4,s5
{
    // s0 = v, s1 = media/n/s, s2 = a/info, s3 = per/size, s4 = start, s5 = count
    addu s0, a0, zero
    addu s2, a1, zero
    lbu s3, $d(s2)
    addiu s1, zero, 0
    jal :Half
    addiu a0, s2, 11

    lw v1, :Vol.Bytes(s0)
    bne v0, v1, :MountFat.skip2
    nop

    beq s3, zero, :MountFat.skip2
    addiu v0, s3, -1

    and v0, s3, v0
    beq v0, zero, :MountFat.loop
    nop

    MountFat.skip2:
        beq zero, zero, :MountFat.end
        addu v0, zero, zero

    MountFat.loop:
        addiu v0, zero, 1
        sllv v0, v0, s1
        beq v0, s3, :MountFat.done
        nop

        beq zero, zero, :MountFat.loop
        addiu s1, s1, 1

    MountFat.done:
        lw v0, :Vol.Shift(s0)
        addu v0, v0, s1
        sw v0, :Vol.CShift(s0)
        addiu v1, zero, 1
        lw v0, :Vol.CShift(s0)
        sllv v0, v1, v0
        sw v0, :Vol.CBytes(s0)
        lw v0, :Vol.CShift(s0)
        sltiu v0, v0, 19
        beq v0, zero, :MountFat.end
        addu v0, zero, zero

        lhu s4, $e(s2)
        lbu v0, $10(s2)
        sw v0, :Vol.Copies(s0)
        lhu s3, $16(s2)
        jal :Half
        addiu a0, s2, 17

        addu s5, v0, zero
        jal :Half
        addiu a0, s2, 19

        addu v1, v0, zero
        sltiu v0, s3, 1
        beq v0, zero, :MountFat.skip4
        nop

        lw s3, $24(s2)

    MountFat.skip4:
        bne v1, zero, :MountFat.skip5
        nop

        lw v1, $20(s2)

    MountFat.skip5:
        beq s4, zero, :MountFat.skip7
        nop

        lw t0, :Vol.Copies(s0)
        addiu t0, t0, -1
        sltiu t0, t0, 2
        beq t0, zero, :MountFat.skip7
        nop

        beq s3, zero, :MountFat.skip7
        nop

        lw t0, :Vol.Sectors(s0)
        sltu t0, t0, v1
        bne t0, zero, :MountFat.skip7
        sltu t0, v1, s3

        beq t0, zero, :MountFat.skip6
        nop

    MountFat.skip7:
        beq zero, zero, :MountFat.end
        addu v0, zero, zero

    MountFat.skip6:
        sll t1, s5, 5
        lw t0, :Vol.Bytes(s0)
        addu t0, t1, t0
        addiu t1, t0, -1
        lw t0, :Vol.Shift(s0)
        srlv t0, t1, t0
        sw s4, :Vol.FatStart(s0)
        sw s3, :Vol.FatSize(s0)
        lw t1, :Vol.Copies(s0)
        multu s3, t1
        mflo t1
        addu t1, s4, t1
        sw t1, :Vol.RootStart(s0)
        sw s5, :Vol.RootCount(s0)
        lw t1, :Vol.RootStart(s0)
        addu t0, t1, t0
        sw t0, :Vol.DataStart(s0)
        lw t0, :Vol.DataStart(s0)
        sltu t0, t0, v1
        bne t0, zero, :MountFat.skip8
        nop

        beq zero, zero, :MountFat.end
        addu v0, zero, zero

    MountFat.skip8:
        lw t0, :Vol.DataStart(s0)
        subu v1, v1, t0
        srlv s1, v1, s1
        bne s1, zero, :MountFat.skip9
        sw s1, :Vol.Clusters(s0)

        beq zero, zero, :MountFat.end
        addu v0, zero, zero

    MountFat.skip9:
        // the number of clusters says how large an entry of the table is, and all must have room there
        beq v0, zero, :MountFat.skip10
        nop

        bne s5, zero, :MountFat.skip12
        nop

        lhu v0, $2a(s2)
        bne v0, zero, :MountFat.skip12
        nop

        setreg v0, $0ffffff0
        sltu v0, v0, s1
        beq v0, zero, :MountFat.skip11
        nop

    MountFat.skip12:
        beq zero, zero, :MountFat.end
        addu v0, zero, zero

    MountFat.skip11:
        addiu v0, zero, 32
        sw v0, :Vol.Kind(s0)
        lw v0, $2c(s2)
        sw v0, :Vol.RootFirst(s0)
        sw zero, :Vol.RootStart(s0)
        lw v0, :Vol.RootFirst(s0)
        addiu v0, v0, -2
        sltu v0, v0, s1
        beq v0, zero, :MountFat.skip14
        nop

        lw v0, :Vol.Shift(s0)
        addiu v0, v0, -2
        sllv v1, s3, v0
        addiu v0, s1, 2
        sltu v0, v1, v0
        beq v0, zero, :MountFat.skip13
        lui v0, $100

        sltu v0, s3, v0
        beq v0, zero, :MountFat.skip13
        nop

    MountFat.skip14:
        beq zero, zero, :MountFat.end
        addu v0, zero, zero

    MountFat.skip13:
        lbu v0, $28(s2)                     // only one copy is in use
        andi v0, v0, 128
        beq v0, zero, :MountFat.skip15
        nop

        lbu v0, $28(s2)
        andi v0, v0, 15
        lw v1, :Vol.Copies(s0)
        sltu v1, v0, v1
        bne v1, zero, :MountFat.skip16
        nop

        beq zero, zero, :MountFat.end
        addu v0, zero, zero

    MountFat.skip16:
        multu v0, s3
        mflo v0
        addu v0, s4, v0
        sw v0, :Vol.FatStart(s0)
        addiu v0, zero, 1
        sw v0, :Vol.Copies(s0)

    MountFat.skip15:
        lhu s2, $30(s2)
        beq s2, zero, :MountFat.join
        sltu v0, s2, s4

        beq v0, zero, :MountFat.join
        addu a0, s0, zero

        jal :Sector
        addu a1, s2, zero

        bne v0, zero, :MountFat.skip18
        nop

        beq zero, zero, :MountFat.end
        addu v0, zero, zero

    MountFat.skip18:
        lw t0, $0(v0)
        setreg v1, $41615252
        bne t0, v1, :MountFat.join
        nop

        lw t0, $1e4(v0)
        setreg v1, $61417272
        bne t0, v1, :MountFat.join
        nop

        lw t0, $1fc(v0)
        lui v1, $aa55
        bne t0, v1, :MountFat.join
        nop

        sw s2, :Vol.Info(s0)
        lw v1, $1e8(v0)
        sltu v1, s1, v1
        bne v1, zero, :MountFat.skip20
        nop

        lw v1, $1e8(v0)
        sw v1, :Vol.Free(s0)

    MountFat.skip20:
        lw v1, $1ec(v0)
        addiu v1, v1, -2
        sltu v1, v1, s1
        beq v1, zero, :MountFat.join
        nop

        lw v0, $1ec(v0)
        beq zero, zero, :MountFat.join
        sw v0, :Vol.Hint(s0)

    MountFat.skip10:
        beq s5, zero, :MountFat.skip23
        ori v0, zero, $fff5

        sltu v0, s1, v0
        bne v0, zero, :MountFat.skip22
        nop

    MountFat.skip23:
        beq zero, zero, :MountFat.end
        addu v0, zero, zero

    MountFat.skip22:
        addiu v0, zero, 16
        sw v0, :Vol.Kind(s0)
        sltiu v0, s1, $ff5
        beq v0, zero, :MountFat.skip24
        addiu v0, zero, 12

        sw v0, :Vol.Kind(s0)
        lw v0, :Vol.Shift(s0)
        addiu v0, v0, 1
        sllv v0, s3, v0
        addiu t0, s1, 2
        sll v1, t0, 1
        addu v1, v1, t0
        sltu v0, v0, v1
        beq v0, zero, :MountFat.join
        addu v0, zero, zero

        beq zero, zero, :MountFat.end
        nop

    MountFat.skip24:
        lw v0, :Vol.Shift(s0)
        addiu v0, v0, -1
        sllv v0, s3, v0
        addiu v1, s1, 2
        sltu v0, v0, v1
        bne v0, zero, :MountFat.end
        addu v0, zero, zero

    MountFat.join:
        // entry 0 repeats the kind of medium; entry 1 has two bits: put away properly, no errors
        addu a0, s0, zero
        jal :Sector
        addiu a1, zero, 0

        addu s2, v0, zero
        beq s2, zero, :MountFat.end
        addu v0, zero, zero

        lbu s1, $15(s2)
        addu a0, s0, zero
        jal :Sector
        lw a1, :Vol.FatStart(s0)

        bne v0, zero, :MountFat.skip28
        nop

        beq zero, zero, :MountFat.end
        addu v0, zero, zero

    MountFat.skip28:
        lbu v1, $0(v0)
        beq v1, s1, :MountFat.skip29
        nop

        sw zero, :Vol.Good(s0)

    MountFat.skip29:
        lw t0, :Vol.Kind(s0)
        addiu v1, zero, 16
        bne t0, v1, :MountFat.skip30
        nop

        lbu v0, $3(v0)
        beq zero, zero, :MountFat.join3
        srl v0, v0, 6

    MountFat.skip30:
        lbu v0, $7(v0)
        srl v0, v0, 2

    MountFat.join3:
        lw t0, :Vol.Kind(s0)
        addiu v1, zero, 12
        beq t0, v1, :MountFat.skip31
        andi v1, v0, 2

        sltiu v1, v1, 1
        andi v0, v0, 1
        bne v0, zero, :MountFat.skip31
        sw v1, :Vol.WasDirty(s0)

        sw zero, :Vol.Good(s0)

    MountFat.skip31:
        lw v0, :Vol.WasDirty(s0)
        beq v0, zero, :MountFat.skip33
        addiu v0, zero, -1

        sw v0, :Vol.Free(s0)

    MountFat.skip33:
        addiu v0, zero, 1

    MountFat.end:
        nop
}


//------------------------------------------------------------------------------
fnc MountExfat(EE a0, EE a1) \s0,s1,s2,s3,s4,s5,s6,s7,fp
{
    // s1 = sum, s2 = n, s3 = v, s4 = bitmap/c, s5 = letters, s6 = d, s7 = size,
    // fp = size2
    addiu sp, sp, -32
    addu s3, a0, zero
    setreg s0, :My
    addiu s2, zero, 11

    MountExfat.loop:
        addiu v0, zero, 64
        beq s2, v0, :MountExfat.done
        addu v0, a1, s2

        lbu v0, $0(v0)
        bne v0, zero, :MountExfat.end
        addu v0, zero, zero

        beq zero, zero, :MountExfat.loop
        addiu s2, s2, 1

    MountExfat.done:
        lbu t0, $6d(a1)
        lw v0, $5c(a1)
        sw v0, $18(sp)
        lw v1, $58(a1)
        lbu t2, $6c(a1)
        lw t1, :Vol.Shift(s3)
        bne t2, t1, :MountExfat.skip3
        lw v0, $48(a1)

        addiu t2, zero, 25
        lw t1, :Vol.Shift(s3)
        subu t1, t2, t1
        sltu t1, t1, t0
        bne t1, zero, :MountExfat.skip3
        nop

        lbu t2, $6e(a1)
        addiu t1, zero, 1
        bne t2, t1, :MountExfat.skip3
        nop

        lbu t2, $69(a1)
        addiu t1, zero, 1
        beq t2, t1, :MountExfat.skip2
        nop

    MountExfat.skip3:
        beq zero, zero, :MountExfat.end
        addu v0, zero, zero

    MountExfat.skip2:
        lw t1, $4c(a1)
        bne t1, zero, :MountExfat.skip5
        nop

        lw t1, :Vol.Sectors(s3)
        sltu t1, t1, v0
        bne t1, zero, :MountExfat.skip5
        sltu t1, v1, v0

        beq t1, zero, :MountExfat.skip5
        nop

        lw t1, $18(sp)
        beq t1, zero, :MountExfat.skip5
        subu v0, v0, v1

        srlv v0, v0, t0
        lw t1, $18(sp)
        sltu v0, v0, t1
        beq v0, zero, :MountExfat.skip4
        nop

    MountExfat.skip5:
        beq zero, zero, :MountExfat.end
        addu v0, zero, zero

    MountExfat.skip4:
        addiu v0, zero, :Exfat
        sw v0, :Vol.Kind(s3)
        lw v0, :Vol.Shift(s3)
        addu v0, v0, t0
        sw v0, :Vol.CShift(s3)
        addiu t0, zero, 1
        lw v0, :Vol.CShift(s3)
        sllv v0, t0, v0
        sw v0, :Vol.CBytes(s3)
        lw v0, $50(a1)
        sw v0, :Vol.FatStart(s3)
        lw v0, $54(a1)
        sw v0, :Vol.FatSize(s3)
        addiu v0, zero, 1
        sw v0, :Vol.Copies(s3)
        sw v1, :Vol.DataStart(s3)
        lw v0, $18(sp)
        sw v0, :Vol.Clusters(s3)
        lw v0, $60(a1)
        sw v0, :Vol.RootFirst(s3)
        lw v0, :Vol.FatStart(s3)
        sltiu v0, v0, 24
        bne v0, zero, :MountExfat.skip7
        nop

        lw v0, :Vol.FatStart(s3)
        sltu v0, v0, v1
        beq v0, zero, :MountExfat.skip7
        nop

        lw v0, :Vol.FatStart(s3)
        subu v1, v1, v0
        lw v0, :Vol.FatSize(s3)
        sltu v0, v1, v0
        bne v0, zero, :MountExfat.skip7
        nop

        lw v1, :Vol.FatSize(s3)
        lw v0, :Vol.Shift(s3)
        addiu v0, v0, -2
        sllv v1, v1, v0
        lw v0, $18(sp)
        addiu v0, v0, 2
        sltu v0, v1, v0
        beq v0, zero, :MountExfat.skip8
        nop

        lw v1, :Vol.FatSize(s3)
        lui v0, $100
        sltu v0, v1, v0
        bne v0, zero, :MountExfat.skip7
        nop

    MountExfat.skip8:
        lw v0, :Vol.RootFirst(s3)
        addiu v0, v0, -2
        lw v1, $18(sp)
        sltu v0, v0, v1
        bne v0, zero, :MountExfat.skip6
        nop

    MountExfat.skip7:
        beq zero, zero, :MountExfat.end
        addu v0, zero, zero

    MountExfat.skip6:
        lbu v0, $6a(a1)
        andi v1, v0, 2
        sltu v1, zero, v1
        andi v0, v0, 5                      // the second table counts, or the medium has errors
        beq v0, zero, :MountExfat.skip9
        sw v1, :Vol.WasDirty(s3)

        sw zero, :Vol.Good(s3)

    MountExfat.skip9:
        // the first 11 sectors have a checksum in the twelfth
        addiu s2, zero, 0
        addiu s1, zero, 0

    MountExfat.loop2:
        addiu v0, zero, 11
        beq s2, v0, :MountExfat.done2
        addu a0, s3, zero

        jal :Sector
        addu a1, s2, zero

        bne v0, zero, :MountExfat.skip10
        nop

        beq zero, zero, :MountExfat.end
        addu v0, zero, zero

    MountExfat.skip10:
        addiu v1, zero, 0

    MountExfat.loop3:
        lw t0, :Vol.Bytes(s3)
        beq v1, t0, :MountExfat.done3
        nop

        bne s2, zero, :MountExfat.skip12
        addiu t0, zero, 106

        beq v1, t0, :MountExfat.skip11
        addiu t0, zero, 107

        beq v1, t0, :MountExfat.skip11
        addiu t0, zero, 112

        beq v1, t0, :MountExfat.skip11
        nop

    MountExfat.skip12:
        sll t0, s1, 31
        srl t1, s1, 1
        or t1, t0, t1
        addu t0, v0, v1
        lbu t0, $0(t0)
        addu s1, t1, t0

    MountExfat.skip11:
        beq zero, zero, :MountExfat.loop3
        addiu v1, v1, 1

    MountExfat.done3:
        beq zero, zero, :MountExfat.loop2
        addiu s2, s2, 1

    MountExfat.done2:
        addu a0, s3, zero
        jal :Sector
        addiu a1, zero, 11

        beq v0, zero, :MountExfat.skip14
        nop

        lw v0, $0(v0)
        beq v0, s1, :MountExfat.skip13
        nop

    MountExfat.skip14:
        beq zero, zero, :MountExfat.end
        addu v0, zero, zero

    MountExfat.skip13:
        // the root folder says where the bitmap and the table of capital letters are
        addiu v0, s0, :My.Here
        sw v0, $1c(sp)
        addiu s6, s0, :My.Walk
        addu a0, s3, zero
        jal :Root
        lw a1, $1c(sp)

        addu a0, s6, zero
        jal :StartWalk
        lw a1, $1c(sp)

        addiu s2, zero, 0
        addiu s4, zero, 0
        addiu s5, zero, 0
        addiu s7, zero, 0
        addiu fp, zero, 0

    MountExfat.loop4:
        addu a0, s6, zero
        jal :Entry
        addu a1, s2, zero

        beq v0, zero, :MountExfat.done4
        nop

        lbu v1, $0(v0)
        beq v1, zero, :MountExfat.done4
        nop

        lbu t0, $0(v0)
        addiu v1, zero, 129
        bne t0, v1, :MountExfat.skip17
        nop

        lbu v1, $1(v0)
        andi v1, v1, 1
        bne v1, zero, :MountExfat.skip17
        nop

        lw s4, $14(v0)
        lw s7, $18(v0)

    MountExfat.skip17:
        lbu t0, $0(v0)
        addiu v1, zero, 130
        bne t0, v1, :MountExfat.skip18
        nop

        lw s5, $14(v0)
        lw fp, $18(v0)
        lw s1, $4(v0)

    MountExfat.skip18:
        beq zero, zero, :MountExfat.loop4
        addiu s2, s2, 1

    MountExfat.done4:
        lw v0, :My.Err(s0)
        bne v0, zero, :MountExfat.skip20
        addiu v0, s4, -2

        lw v1, $18(sp)
        sltu v0, v0, v1
        beq v0, zero, :MountExfat.skip20
        nop

        lw v0, $18(sp)
        addiu v0, v0, 7
        srl v0, v0, 3
        sltu v0, s7, v0
        bne v0, zero, :MountExfat.skip20
        addiu v0, s5, -2

        lw v1, $18(sp)
        sltu v0, v0, v1
        bne v0, zero, :MountExfat.skip19
        nop

    MountExfat.skip20:
        beq zero, zero, :MountExfat.end
        addu v0, zero, zero

    MountExfat.skip19:
        addu a0, s3, zero
        jal :ClusterSector
        addu a1, s4, zero

        sw v0, :Vol.Bitmap(s3)
        lw v0, $18(sp)
        addiu v0, v0, 7
        srl v0, v0, 3
        addiu v1, v0, -1
        lw v0, :Vol.CShift(s3)
        srlv s2, v1, v0

    MountExfat.loop5:
        beq s2, zero, :MountExfat.done5
        addu a0, s3, zero

        jal :Next
        addu a1, s4, zero

        addiu v1, s4, 1
        beq v0, v1, :MountExfat.skip21
        nop

        lw v0, :My.Err(s0)
        bne v0, zero, :MountExfat.skip22
        nop

        sw zero, :Vol.Good(s3)

    MountExfat.skip22:
        beq zero, zero, :MountExfat.end
        addu v0, zero, zero

    MountExfat.skip21:
        addu s4, v0, zero
        beq zero, zero, :MountExfat.loop5
        addiu s2, s2, -1

    MountExfat.done5:
        sw fp, $10(sp)
        sw s1, $14(sp)
        addu a0, s3, zero
        lw a1, $1c(sp)
        addu a2, s6, zero
        jal :Capitals
        addu a3, s5, zero

    MountExfat.end:
        addiu sp, sp, 32
}


//------------------------------------------------------------------------------
// The table of capital letters: only the pages where something changes are kept
//------------------------------------------------------------------------------
fnc Capitals(EE a0, EE a1, EE a2, EE a3) \s0,s1,s2,s3,s4,s5,s6,s7,fp
{
    // s1 = c/v, s2 = check, s3 = pages, s4 = used, s5 = skip, s6 = n, s7 = size,
    // fp = d
    addiu sp, sp, -24
    addu s1, a0, zero
    setreg s0, :My
    lw s7, $60(sp)
    lw v0, $64(sp)
    sw v0, $10(sp)
    lui v0, $2
    sltu v0, v0, s7
    bne v0, zero, :Capitals.skip2
    addu fp, a2, zero

    beq s7, zero, :Capitals.skip2
    andi v0, s7, 1

    beq v0, zero, :Capitals.skip
    nop

    Capitals.skip2:
        beq zero, zero, :Capitals.end
        addu v0, zero, zero

    Capitals.skip:
        sw a3, :Node.First(a1)
        sw s7, :Node.Size(a1)
        sw s7, :Node.Valid(a1)
        sw zero, :Node.Joined(a1)
        jal :StartWalk
        addu a0, fp, zero

        jal :CpuSuspend
        addiu a0, s0, :My.Bits

        addiu a0, zero, 0
        addiu a1, zero, $2900
        jal :AllocMemory
        addiu a2, zero, 0

        addu s3, v0, zero
        jal :CpuResume
        lw a0, :My.Bits(s0)

        bne s3, zero, :Capitals.skip3
        addiu v0, zero, -12

        sw v0, :My.Err(s0)
        beq zero, zero, :Capitals.end
        addu v0, zero, zero

    Capitals.skip3:
        sw s3, :Vol.Pages(s1)
        addu a0, s3, zero
        addiu a1, zero, 0
        jal :MemSet
        addiu a2, zero, $100

        addiu s4, zero, 0
        addiu s1, zero, 0
        addiu s2, zero, 0
        addiu s5, zero, 0

    Capitals.loop:
        beq s7, zero, :Capitals.done
        addiu s6, zero, $200

        sltu v0, s7, s6
        beq v0, zero, :Capitals.skip4
        nop

        addu s6, s7, zero

    Capitals.skip4:
        addu a0, fp, zero
        lw a1, :My.Want(s0)
        addu a2, s6, zero
        jal :Move
        addiu a3, zero, 0

        bne v0, s6, :Capitals.end
        addu v0, zero, zero

        addiu t2, zero, 0

    Capitals.loop2:
        beq t2, s6, :Capitals.done2
        nop

        lw v0, :My.Want(s0)
        addu v0, v0, t2
        lhu v1, $0(v0)
        sll v0, s2, 31
        srl t0, s2, 1
        or t0, v0, t0
        andi v0, v1, 255
        addu s2, t0, v0
        sll v0, s2, 31
        srl t0, s2, 1
        or t0, v0, t0
        srl v0, v1, 8
        addu s2, t0, v0
        beq s5, zero, :Capitals.skip6
        addiu t2, t2, 2

        addu s1, s1, v1
        lui v0, $1
        sltu v0, v0, s1
        beq v0, zero, :Capitals.loop2
        addiu s5, zero, 0

        beq zero, zero, :Capitals.end
        addu v0, zero, zero

    Capitals.skip6:
        ori v0, zero, $ffff                 // so many characters stay as they are
        bne v1, v0, :Capitals.skip8
        nop

        beq zero, zero, :Capitals.loop2
        addiu s5, zero, 1

    Capitals.skip8:
        ori v0, zero, $ffff
        sltu v0, v0, s1
        bne v0, zero, :Capitals.end
        addu v0, zero, zero

        beq v1, s1, :Capitals.skip10
        srl t0, s1, 8

        addu v0, s3, t0
        lbu v0, $0(v0)
        bne v0, zero, :Capitals.skip11
        addiu v0, zero, 20

        beq s4, v0, :Capitals.end
        addu v0, zero, zero

        addiu t1, s3, $100
        sll v0, s4, 9
        addu t1, t1, v0
        addiu v0, zero, 0

    Capitals.loop3:
        addiu t3, zero, $100
        beq v0, t3, :Capitals.done3
        sll t3, v0, 1

        addu t4, t1, t3
        sll t3, t0, 8
        or t3, t3, v0
        sh t3, $0(t4)
        beq zero, zero, :Capitals.loop3
        addiu v0, v0, 1

    Capitals.done3:
        addiu s4, s4, 1
        addu v0, s3, t0
        sb s4, $0(v0)

    Capitals.skip11:
        addiu v0, s3, $100
        addu t0, s3, t0
        lbu t0, $0(t0)
        addiu t0, t0, -1
        sll t0, t0, 9
        addu t0, v0, t0
        andi v0, s1, 255
        sll v0, v0, 1
        addu v0, t0, v0
        sh v1, $0(v0)

    Capitals.skip10:
        beq zero, zero, :Capitals.loop2
        addiu s1, s1, 1

    Capitals.done2:
        beq zero, zero, :Capitals.loop
        subu s7, s7, s6

    Capitals.done:
        lw v0, $10(sp)
        xor v0, s2, v0
        sltiu v0, v0, 1

    Capitals.end:
        addiu sp, sp, 24
}


//==============================================================================
// Sectors
//==============================================================================

//------------------------------------------------------------------------------
// The contents of a sector in memory, 0 with Err. Good until some other sectors were asked for.
//------------------------------------------------------------------------------
fnc Sector(EE a0, EE a1) \s0,s1,s2,s3,s4,s5,s6
{
    // s1 = l, s2 = v, s3 = block, s4 = count/s, s5 = sector
    addu s2, a0, zero
    addu s5, a1, zero
    setreg s0, :My
    addiu v1, zero, 12
    lw v0, :Vol.Shift(s2)
    subu s4, v1, v0
    srlv v0, s5, s4
    lw s1, :My.Recent(s0)
    beq s1, zero, :Sector.skip2
    sllv s3, v0, s4

    lw v0, :Line.Block(s1)
    bne v0, s3, :Sector.skip2
    nop

    lw v0, :Line.Owner(s1)
    beq v0, s2, :Sector.skip
    nop

    Sector.skip2:
        lw s1, :My.Lines(s0)
        addiu v0, zero, :Lines.Count

    Sector.loop:
        beq v0, zero, :Sector.done
        nop

        lw v1, :Line.Block(s1)
        bne v1, s3, :Sector.skip3
        nop

        lw v1, :Line.Owner(s1)
        beq v1, s2, :Sector.done
        nop

    Sector.skip3:
        addiu s1, s1, :LineSize
        beq zero, zero, :Sector.loop
        addiu v0, v0, -1

    Sector.done:
        bne v0, zero, :Sector.skip4
        nop

        jal :OldLine
        nop

        addu s1, v0, zero
        beq s1, zero, :Sector.end
        addu v0, zero, zero

        addiu v0, zero, 1
        sllv s4, v0, s4
        lw v0, :Vol.Sectors(s2)
        sltu v0, s5, v0
        bne v0, zero, :Sector.skip6
        addu a0, s2, zero

        jal :Damage
        nop

        beq zero, zero, :Sector.end
        addu v0, zero, zero

    Sector.skip6:
        lw v0, :Vol.Sectors(s2)
        subu v0, v0, s3
        sltu v0, v0, s4
        beq v0, zero, :Sector.skip7
        nop

        lw v0, :Vol.Sectors(s2)
        subu s4, v0, s3

    Sector.skip7:
        lw s6, :Vol.Serial(s2)
        jal :LineData
        addu a0, s1, zero

        addu a0, s6, zero
        addu a3, v0, zero
        addu a1, s3, zero
        jal :ReadVolume
        addu a2, s4, zero

        beq v0, zero, :Sector.skip8
        nop

        sw v0, :My.Err(s0)
        beq zero, zero, :Sector.end
        addu v0, zero, zero

    Sector.skip8:
        sw s2, :Line.Owner(s1)
        sw s3, :Line.Block(s1)

    Sector.skip4:
        sw s1, :My.Recent(s0)
        lw v0, :My.Stamps(s0)
        addiu v0, v0, 1
        sw v0, :My.Stamps(s0)
        lw v0, :My.Stamps(s0)
        sw v0, :Line.Stamp(s1)

    Sector.skip:
        jal :LineData
        addu a0, s1, zero

        subu v1, s5, s3
        lw t0, :Vol.Shift(s2)
        sllv v1, v1, t0
        addu v0, v0, v1

    Sector.end:
        nop
}


//------------------------------------------------------------------------------
LineData:
    setreg v0, :My
    lw v1, :My.Cache(v0)
    lw v0, :My.Lines(v0)
    subu v0, a0, v0
    sll v0, v0, 8
    jr ra
    addu v0, v1, v0


//------------------------------------------------------------------------------
// The place that was not used for the longest time, now free. 0 with Err
//------------------------------------------------------------------------------
fnc OldLine(void) \s0
{
    // s0 = old
    setreg v0, :My
    lw v1, :My.Lines(v0)
    addiu v0, zero, :Lines.Count
    addu s0, v1, zero

    OldLine.loop:
        beq v0, zero, :OldLine.done
        nop

        lw t0, :Line.Owner(v1)
        bne t0, zero, :OldLine.skip
        nop

        beq zero, zero, :OldLine.done
        addu s0, v1, zero

    OldLine.skip:
        lw t1, :Line.Stamp(v1)
        lw t0, :Line.Stamp(s0)
        subu t0, t1, t0
        bgez t0, :OldLine.skip2
        nop

        addu s0, v1, zero

    OldLine.skip2:
        addiu v1, v1, :LineSize
        beq zero, zero, :OldLine.loop
        addiu v0, v0, -1

    OldLine.done:
        jal :FlushLine
        addu a0, s0, zero

        beq v0, zero, :OldLine.end
        addu v0, zero, zero

        sw zero, :Line.Owner(s0)
        addu v0, s0, zero

    OldLine.end:
        nop
}


//------------------------------------------------------------------------------
// 4 KB that will be written completely, or lie behind everything that was
//------------------------------------------------------------------------------
fnc NewLine(EE a0, EE a1) \s0,s1,s2,s3
{
    // s1 = l, s2 = v, s3 = sector
    addu s2, a0, zero
    addu s3, a1, zero
    setreg s0, :My
    addu a0, s2, zero
    addu a1, s3, zero
    addiu v1, zero, $1000
    lw v0, :Vol.Shift(s2)
    jal :Forget
    srlv a2, v1, v0

    jal :OldLine
    nop

    addu s1, v0, zero
    beq s1, zero, :NewLine.end
    addu v0, zero, zero

    sw s2, :Line.Owner(s1)
    sw s3, :Line.Block(s1)
    sw s1, :My.Recent(s0)
    lw v0, :My.Stamps(s0)
    addiu v0, v0, 1
    sw v0, :My.Stamps(s0)
    lw v0, :My.Stamps(s0)
    sw v0, :Line.Stamp(s1)
    jal :LineData
    addu a0, s1, zero

    addu a0, v0, zero
    addiu a1, zero, 0
    jal :MemSet
    addiu a2, zero, $1000

    jal :LineData
    addu a0, s1, zero

    NewLine.end:
        nop
}


//------------------------------------------------------------------------------
// The sector of an address has changed
//------------------------------------------------------------------------------
Touch:
    setreg v1, :My
    lw v0, :My.Cache(v1)
    subu v0, a1, v0
    lw t0, :My.Lines(v1)
    srl v1, v0, 12
    sll v1, v1, 4
    addu v1, t0, v1
    lw t1, :Line.Marks(v1)
    addiu t0, zero, 1
    andi v0, v0, $fff
    lw t2, :Vol.Shift(a0)
    srlv v0, v0, t2
    sllv v0, t0, v0
    or v0, t1, v0
    jr ra
    sw v0, :Line.Marks(v1)


//------------------------------------------------------------------------------
// Writes what changed, to all copies of the table too. 0 with Err; then nothing more is written to the volume.
//------------------------------------------------------------------------------
fnc FlushLine(EE a0) \s0,s1,s2,s3,s4,s5,s6,s7,fp
{
    // s1 = n, s2 = first, s3 = at, s4 = v, s5 = marks, s6 = end, s7 = data, fp = l
    addiu sp, sp, -24
    addu fp, a0, zero
    setreg s0, :My
    lw s5, :Line.Marks(fp)
    beq s5, zero, :FlushLine.skip2
    lw s4, :Line.Owner(fp)

    bne s4, zero, :FlushLine.skip
    nop

    FlushLine.skip2:
        beq zero, zero, :FlushLine.end
        addiu v0, zero, 1

    FlushLine.skip:
        sw zero, :Line.Marks(fp)
        addiu s3, zero, 0
        lw v0, :Vol.Shift(s4)
        sw v0, $10(sp)
        lw v1, :Vol.FatStart(s4)
        lw v0, :Vol.FatSize(s4)
        addu s6, v1, v0

    FlushLine.loop:
        srlv v0, s5, s3
        beq v0, zero, :FlushLine.done
        srlv v0, s5, s3

        andi v0, v0, 1
        bne v0, zero, :FlushLine.skip3
        nop

        beq zero, zero, :FlushLine.loop
        addiu s3, s3, 1

    FlushLine.skip3:
        lw v0, :Line.Block(fp)
        addu s2, v0, s3
        addiu s1, zero, 1

    FlushLine.loop2:
        addu v0, s3, s1
        srlv v0, s5, v0
        andi v0, v0, 1
        beq v0, zero, :FlushLine.done2
        addu v1, s2, s1

        lw v0, :Vol.FatStart(s4)
        beq v1, v0, :FlushLine.done2
        addu v0, s2, s1

        beq v0, s6, :FlushLine.done2
        nop

        beq zero, zero, :FlushLine.loop2
        addiu s1, s1, 1

    FlushLine.done2:
        jal :LineData
        addu a0, fp, zero

        lw v1, $10(sp)
        sllv v1, s3, v1
        addu s7, v0, v1
        lw a0, :Vol.Serial(s4)
        addu a1, s2, zero
        addu a2, s1, zero
        jal :WriteVolume
        addu a3, s7, zero

        bne v0, zero, :FlushLine.skip4
        nop

        lw t0, :Vol.Copies(s4)
        addiu v1, zero, 2
        bne t0, v1, :FlushLine.skip4
        nop

        lw v1, :Vol.FatStart(s4)
        sltu v1, s2, v1
        bne v1, zero, :FlushLine.skip4
        sltu v1, s2, s6

        beq v1, zero, :FlushLine.skip4
        nop

        lw a0, :Vol.Serial(s4)
        lw v0, :Vol.FatSize(s4)
        addu a1, s2, v0
        addu a2, s1, zero
        jal :WriteVolume
        addu a3, s7, zero

    FlushLine.skip4:
        beq v0, zero, :FlushLine.skip5
        nop

        sw v0, :My.Err(s0)
        sw zero, :Vol.Good(s4)
        beq zero, zero, :FlushLine.end
        addu v0, zero, zero

    FlushLine.skip5:
        beq zero, zero, :FlushLine.loop
        addu s3, s3, s1

    FlushLine.done:
        addiu v0, zero, 1

    FlushLine.end:
        addiu sp, sp, 24
}


//------------------------------------------------------------------------------
fnc Flush(EE a0) \s0,s1,s2
{
    // s0 = l, s1 = n, s2 = v
    addu s2, a0, zero
    setreg v0, :My
    lw s0, :My.Lines(v0)
    addiu s1, zero, :Lines.Count

    Flush.loop:
        beq s1, zero, :Flush.done
        nop

        lw v0, :Line.Owner(s0)
        bne v0, s2, :Flush.skip
        addu a0, s0, zero

        jal :FlushLine
        nop

        beq v0, zero, :Flush.end
        addu v0, zero, zero

    Flush.skip:
        addiu s0, s0, :LineSize
        beq zero, zero, :Flush.loop
        addiu s1, s1, -1

    Flush.done:
        addiu v0, zero, 1

    Flush.end:
        nop
}


//------------------------------------------------------------------------------
// Sectors that will be written past the memory: what it knows about them goes to the stick and is forgotten
//------------------------------------------------------------------------------
fnc Forget(EE a0, EE a1, EE a2) \s0,s1,s2,s3,s4,s5
{
    // s1 = l, s2 = n, s3 = v, s4 = sector, s5 = count
    addu s3, a0, zero
    addu s4, a1, zero
    addu s5, a2, zero
    setreg s0, :My
    lw s1, :My.Lines(s0)
    addiu s2, zero, :Lines.Count

    Forget.loop:
        beq s2, zero, :Forget.done
        nop

        lw v0, :Line.Owner(s1)
        bne v0, s3, :Forget.skip
        nop

        lw v1, :Line.Block(s1)
        addu v0, s4, s5
        sltu v0, v1, v0
        beq v0, zero, :Forget.skip
        nop

        lw t0, :Line.Block(s1)
        addiu v1, zero, $1000
        lw v0, :Vol.Shift(s3)
        srlv v0, v1, v0
        addu v0, t0, v0
        sltu v0, s4, v0
        beq v0, zero, :Forget.skip
        addu a0, s1, zero

        jal :FlushLine
        nop

        beq v0, zero, :Forget.end
        addu v0, zero, zero

        sw zero, :Line.Owner(s1)
        lw v0, :My.Recent(s0)
        bne v0, s1, :Forget.skip
        nop

        sw zero, :My.Recent(s0)

    Forget.skip:
        addiu s1, s1, :LineSize
        beq zero, zero, :Forget.loop
        addiu s2, s2, -1

    Forget.done:
        addiu v0, zero, 1

    Forget.end:
        nop
}


//------------------------------------------------------------------------------
// Many sectors straight to or from the buffer of the caller
//------------------------------------------------------------------------------
fnc Direct(EE a0, EE a1, EE a2, EE a3) \s0,s1,s2,s3,s4,s5
{
    // s1 = v, s2 = sector, s3 = count, s4 = data, s5 = write
    addu s1, a0, zero
    addu s2, a1, zero
    addu s3, a2, zero
    addu s4, a3, zero
    setreg s0, :My
    lw s5, $40(sp)
    addu a0, s1, zero
    addu a1, s2, zero
    jal :Forget
    addu a2, s3, zero

    beq v0, zero, :Direct.end
    addu v0, zero, zero

    beq s5, zero, :Direct.skip2
    nop

    lw a0, :Vol.Serial(s1)
    addu a1, s2, zero
    addu a2, s3, zero
    jal :WriteVolume
    addu a3, s4, zero

    beq v0, zero, :Direct.join
    nop

    beq zero, zero, :Direct.join
    sw zero, :Vol.Good(s1)

    Direct.skip2:
        lw a0, :Vol.Serial(s1)
        addu a1, s2, zero
        addu a2, s3, zero
        jal :ReadVolume
        addu a3, s4, zero

    Direct.join:
        beq v0, zero, :Direct.skip4
        nop

        sw v0, :My.Err(s0)
        beq zero, zero, :Direct.end
        addu v0, zero, zero

    Direct.skip4:
        addiu v0, zero, 1

    Direct.end:
        nop
}


//==============================================================================
// Date and time
//==============================================================================

//------------------------------------------------------------------------------
// The time as files have it: date << 16 | time. The clock is in the disc controller; if there is a cdvdman it is
// asked, since it may be using it.
//------------------------------------------------------------------------------
fnc Now(void) \s0,s1,s2
{
    // s0 = t, s1 = n, s2 = a
    setreg s0, :My
    addiu s1, zero, 1
    addiu s2, s0, :My.Bcd
    sw zero, $0(s2)
    sw zero, $4(s2)
    addiu v0, zero, 0

    Now.loop:
        sltiu v1, s1, 4
        beq v1, zero, :Now.done
        nop

        bne v0, zero, :Now.done
        nop

        setreg a0, :CdLibrary
        sll v0, s1, 8
        jal :QueryLibrary
        sw v0, $8(a0)

        beq zero, zero, :Now.loop
        addiu s1, s1, 1

    Now.done:
        beq v0, zero, :Now.skip
        nop

        lw t9, $60(v0)
        jalr t9
        addu a0, s2, zero

        beq zero, zero, :Now.join
        nop

    Now.skip:
        jal :AskClock
        addu a0, s2, zero

    Now.join:
        addiu s0, s0, :My.Time
        jal :FromBcd
        lbu a0, $1(s2)

        sb v0, $1(s0)
        jal :FromBcd
        lbu a0, $2(s2)

        sb v0, $2(s0)
        jal :FromBcd
        lbu a0, $3(s2)

        sb v0, $3(s0)
        jal :FromBcd
        lbu a0, $5(s2)

        sb v0, $4(s0)
        lbu v0, $6(s2)
        jal :FromBcd
        andi a0, v0, 31

        sb v0, $5(s0)
        jal :FromBcd
        lbu a0, $7(s2)

        addiu v0, v0, $7d0
        sb v0, $6(s0)
        srl v0, v0, 8
        sb v0, $7(s0)
        jal :FromTime
        addu a0, s0, zero
}

CdLibrary:
    hexcode 0
    hexcode 0
    hexcode $100
    hexcode $76646463
    hexcode $6e616d


//------------------------------------------------------------------------------
// "cdvdman"
//------------------------------------------------------------------------------
FromBcd:
    srl v0, a0, 4
    sll v1, v0, 3
    sll v0, v0, 1
    addu v0, v1, v0
    andi v1, a0, 15
    jr ra
    addu v0, v0, v1


//------------------------------------------------------------------------------
// S-command 8 of the disc controller. Status: $80 busy, $40 nothing to read.
//------------------------------------------------------------------------------
fnc AskClock(EE a0) \s0,s1
{
    // s1 = a
    addu s1, a0, zero
    setreg s0, :My
    jal :CpuSuspend
    addiu a0, s0, :My.Bits

    setreg v1, $bf402000

    AskClock.loop:
        lbu v0, $17(v1)
        andi t0, v0, 192
        addiu v0, zero, 64
        bne t0, v0, :AskClock.loop
        addiu v0, zero, 8

    sb v0, $16(v1)

    AskClock.loop2:
        lbu v0, $17(v1)
        andi v0, v0, 128
        bne v0, zero, :AskClock.loop2
        addiu t0, s1, 8

    AskClock.loop3:
        lbu v0, $17(v1)
        andi v0, v0, 64
        bne v0, zero, :AskClock.done3
        nop

        beq s1, t0, :AskClock.loop3
        lbu v0, $18(v1)

        sb v0, $0(s1)
        beq zero, zero, :AskClock.loop3
        addiu s1, s1, 1

    AskClock.done3:
        jal :CpuResume
        lw a0, :My.Bits(s0)
}

string Text.Mass "mass"
string Text.UsbSticks "USB sticks"
string Text.Abcdef "0123456789ABCDEF"


//==============================================================================
// Memory
//==============================================================================

memalign 16
My:
    addradd 588


//==============================================================================
// Imports: magic, link, version, name, then a stub for each function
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

FreeMemory:
    hexcode $03e00008
    hexcode $24000005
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
    hexcode $616d6f69                       // "ioman"
    hexcode $0000006e

AddDrv:
    hexcode $03e00008
    hexcode $24000014
    hexcode 0
    hexcode 0

    hexcode $41e00000
    hexcode 0
    hexcode $00000101
    hexcode $6d627375                       // "usbmass"
    hexcode $00737361

GetVolume:
    hexcode $03e00008
    hexcode $24000004

ReadVolume:
    hexcode $03e00008
    hexcode $24000005

WriteVolume:
    hexcode $03e00008
    hexcode $24000006

FlushVolume:
    hexcode $03e00008
    hexcode $24000007

StopVolume:
    hexcode $03e00008
    hexcode $24000008

CheckVolume:
    hexcode $03e00008
    hexcode $24000009
    hexcode 0
    hexcode 0
