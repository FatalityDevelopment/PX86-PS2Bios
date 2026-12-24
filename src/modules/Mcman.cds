/*******************************************************************************
 MCMAN - memory cards: library "mcman" and device "mc"

 A card holds pages of 512 bytes with 16 more for codes that repair a wrong bit.
 16 pages are a block, the smallest part that can be erased, and only an erased page
 can be written. Two pages are a cluster. The file system: page 0 describes the
 card, a table (FAT) says which cluster follows which, and a folder is a list of
 entries with a page each.

 Blocks stay in memory while they are worked on. What changed goes back to the card
 at the end of each call that is not just a write to an open file.

 PlayStation 1 cards count as no card.
 ******************************************************************************/

ModuleId:
    hexcode :ModuleId.name
    hexcode $00000101

string ModuleId.name "mcman"


//------------------------------------------------------------------------------
define Error.Format     -2                  // results: the card is not formatted
define Error.Full       -3
define Error.None       -4                  // no such file
define Error.Denied     -5
define Error.NotEmpty   -6                  // also: a file where a folder is needed
define Error.Files      -7                  // too many are open
define Error.Card       -8                  // the card does not answer as it should
define Error.NoCard     -12

define Card.Port        $00                 // 2 or 3
define Card.Known       $04
define Card.Format      $08                 // 0, or Error.Format
define Card.News        $0c                 // what the next question for a new card gets
define Card.Mark        $10                 // the last byte of its answers; another card has another one
define Card.Clusters    $14
define Card.Offset      $18                 // first cluster for files; the FAT counts from here
define Card.End         $1c                 // how many follow
define Card.Root        $20
define Card.Limit       $24                 // files may use the ones below
define Card.Here        $28                 // current folder: its first cluster
define Card.Hint        $2c                 // none is free below
define Card.FatIndex    $30                 // the part of the FAT that was needed last
define Card.FatCluster  $34
define Card.Fat         $38                 // clusters that list the clusters of the FAT (8)
define Card.Walk        $58                 // last place in a folder
define Card.Size        $70

define Walk.First       $00                 // first cluster of a chain, -1 = nothing known
define Walk.Index       $04
define Walk.Cluster     $08

define Dir.First        $00                 // a folder: first cluster, page of its entry,
define Dir.Page         $04                 // number of entries
define Dir.Count        $08

define Entry.Mode       $00                 // on the card
define Entry.Length     $04                 // bytes, or entries of a folder
define Entry.Created    $08
define Entry.Cluster    $10                 // first one; in ".": of the folder above
define Entry.Index      $14                 // in ".": place in the folder above
define Entry.Modified   $18
define Entry.Attribute  $20
define Entry.Name       $40                 // 32 bytes

define File.Used        $00
define File.Card        $04
define File.Mode        $08                 // 1 read, 2 write
define File.Place       $0c
define File.Size        $10
define File.First       $14
define File.Page        $18                 // of its entry
define File.Folder      $1c
define File.Changed     $20                 // 1 = since it was saved, 2 = it is new
define File.Walk        $24
define File.Above       $30                 // page of the entry of its folder
define File.Bytes       $34
define Files.Count      3

define Block.Card       $00                 // a block in memory; 0 = free
define Block.Number     $04
define Block.Valid      $08                 // a bit for each page that is there
define Block.Dirty      $0c
define Block.Age        $10
define Block.Data       $14
define Block.Bytes      $18
define Blocks.Count     6

define Leaf.Name        0                   // last part of a path: a name, nothing, "." or ".."
define Leaf.Nothing     1
define Leaf.Dot         2
define Leaf.Dots        3


//==============================================================================
// Start
//==============================================================================

fnc Start(void) \s0,s1,s2
{
    setreg a0, :Library
    jal :QueryLibrary
    nop

    if (v0 != zero)
    {
        return 1                            // there is one already: leave
    }

    addiu a0, zero, 1                       // from the top
    ori a1, zero, $c000                     // Blocks.Count * 8 KB
    jal :AllocMemory
    addu a2, zero, zero

    if (v0 == zero)
    {
        return 1
    }

    setreg t0, :Blocks
    for (t1 = 0; t1 < :Blocks.Count; t1 += 1)
    {
        sw v0, :Block.Data(t0)
        addiu v0, v0, $2000
        addiu t0, t0, :Block.Bytes
    }

    setreg a0, :LockParam
    jal :CreateSema
    nop

    setreg t0, :Lock
    sw v0, $0(t0)
    call MakeTable()

    setreg a0, :Library
    jal :RegisterLibrary
    nop

    setreg a0, :Text.Name
    jal :DelDrv
    nop

    setreg a0, :Device
    jal :AddDrv
    nop

    return 0
}

LockParam:                                  // attributes, option, first and highest value
    hexcode 0
    hexcode 0
    hexcode 1
    hexcode 1


//------------------------------------------------------------------------------
Library:
    hexcode $41c00000
    hexcode 0
    hexcode $00000101
    hexcode $616d636d                       // "mcman"
    hexcode $0000006e
    hexcode :Nothing                        // 0
    hexcode :Nothing                        // 1
    hexcode :Nothing                        // 2
    hexcode :Nothing                        // 3
    hexcode :Nothing                        // 4
    hexcode :Gate.Detect                    // 5
    hexcode :Gate.Open                      // 6
    hexcode :Gate.Close                     // 7
    hexcode :Gate.Read                      // 8
    hexcode :Gate.Write                     // 9
    hexcode :Gate.Seek                      // 10
    hexcode :Gate.Format                    // 11
    hexcode :Gate.GetDir                    // 12
    hexcode :Gate.Delete                    // 13
    hexcode :Gate.Flush                     // 14
    hexcode :Gate.ChDir                     // 15
    hexcode :Gate.SetInfo                   // 16
    hexcode :Gate.EraseBlock                // 17
    hexcode :Gate.ReadPage                  // 18
    hexcode :Gate.WritePage                 // 19
    hexcode :Checksum                       // 20
    hexcode :Gate.Detect2                   // 21
    hexcode :Gate.GetFormat                 // 22
    hexcode :Gate.EntSpace                  // 23
    hexcode :Nothing                        // 24 replace a bad block
    hexcode :Gate.CloseAll                  // 25
    hexcode :Nothing                        // 26
    hexcode :Nothing                        // 27
    hexcode :Nothing                        // 28
    hexcode :Nothing                        // 29 PlayStation 1: read a page
    hexcode :Nothing                        // 30 PlayStation 1: write a page
    hexcode :Nothing                        // 31
    hexcode :Nothing                        // 32
    hexcode :Nothing                        // 33
    hexcode :Nothing                        // 34
    hexcode :Nothing                        // 35
    hexcode :Gate.Unformat                  // 36
    hexcode :Nothing                        // 37
    hexcode :Gate.FreeClusters              // 38
    hexcode :Gate.GetType                   // 39
    hexcode :Nothing                        // 40 PlayStation 1: a flag
    hexcode :Nothing                        // 41
    hexcode :GetModule                      // 42
    hexcode :Gate.GetSpec                   // 43
    hexcode :Gate.GetFat                    // 44
    hexcode :Nothing                        // 45 check a block
    hexcode :Gate.SetFat                    // 46
    hexcode :Nothing                        // 47
    hexcode :Nothing                        // 48
    hexcode :Nothing                        // 49
    hexcode :Nothing                        // 50
    hexcode :Nothing                        // 51
    hexcode :Nothing                        // 52
    hexcode :Nothing                        // 53
    hexcode 0


//------------------------------------------------------------------------------
Nothing:
    jr ra
    addu v0, zero, zero

GetModule:
    setreg v0, :ModuleId
    jr ra
    nop


//==============================================================================
// Gates: one thread at a time. Each gate names the function behind it.
//==============================================================================

//------------------------------------------------------------------------------
// Calls t8 with up to 6 arguments
//------------------------------------------------------------------------------
Gate:
    lw t0, $10(sp)
    lw t1, $14(sp)
    addiu sp, sp, -$30
    sw ra, $2c(sp)
    sw t8, $28(sp)
    sw a0, $18(sp)
    sw a1, $1c(sp)
    sw a2, $20(sp)
    sw a3, $24(sp)
    sw t0, $10(sp)
    sw t1, $14(sp)
    setreg t0, :Lock
    jal :WaitSema
    lw a0, $0(t0)

    lw t8, $28(sp)
    lw a0, $18(sp)
    lw a1, $1c(sp)
    lw a2, $20(sp)
    jalr t8
    lw a3, $24(sp)

    sw v0, $18(sp)
    setreg t0, :Lock
    jal :SignalSema
    lw a0, $0(t0)

    lw v0, $18(sp)
    lw ra, $2c(sp)
    jr ra
    addiu sp, sp, $30


Gate.Detect:
    setreg t8, :Detect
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

Gate.Format:
    setreg t8, :Format
    beq zero, zero, :Gate
    nop

Gate.GetDir:
    setreg t8, :GetDir
    beq zero, zero, :Gate
    nop

Gate.Delete:
    setreg t8, :Delete
    beq zero, zero, :Gate
    nop

Gate.Flush:
    setreg t8, :Flush
    beq zero, zero, :Gate
    nop

Gate.ChDir:
    setreg t8, :ChDir
    beq zero, zero, :Gate
    nop

Gate.SetInfo:
    setreg t8, :SetInfo
    beq zero, zero, :Gate
    nop

Gate.EraseBlock:
    setreg t8, :EraseBlock
    beq zero, zero, :Gate
    nop

Gate.ReadPage:
    setreg t8, :ReadPage
    beq zero, zero, :Gate
    nop

Gate.WritePage:
    setreg t8, :WritePage
    beq zero, zero, :Gate
    nop

Gate.Detect2:
    setreg t8, :Detect2
    beq zero, zero, :Gate
    nop

Gate.GetFormat:
    setreg t8, :GetFormat
    beq zero, zero, :Gate
    nop

Gate.EntSpace:
    setreg t8, :EntSpace
    beq zero, zero, :Gate
    nop

Gate.CloseAll:
    setreg t8, :CloseAll
    beq zero, zero, :Gate
    nop

Gate.Unformat:
    setreg t8, :Unformat
    beq zero, zero, :Gate
    nop

Gate.FreeClusters:
    setreg t8, :FreeClusters
    beq zero, zero, :Gate
    nop

Gate.GetType:
    setreg t8, :GetType
    beq zero, zero, :Gate
    nop

Gate.GetSpec:
    setreg t8, :GetSpec
    beq zero, zero, :Gate
    nop

Gate.GetFat:
    setreg t8, :GetFat
    beq zero, zero, :Gate
    nop

Gate.SetFat:
    setreg t8, :SetFat
    beq zero, zero, :Gate
    nop

Gate.DevFormat:
    setreg t8, :DevFormat
    beq zero, zero, :Gate
    nop

Gate.DevOpen:
    setreg t8, :DevOpen
    beq zero, zero, :Gate
    nop

Gate.DevClose:
    setreg t8, :DevClose
    beq zero, zero, :Gate
    nop

Gate.DevRead:
    setreg t8, :DevRead
    beq zero, zero, :Gate
    nop

Gate.DevWrite:
    setreg t8, :DevWrite
    beq zero, zero, :Gate
    nop

Gate.DevSeek:
    setreg t8, :DevSeek
    beq zero, zero, :Gate
    nop

Gate.DevRemove:
    setreg t8, :DevRemove
    beq zero, zero, :Gate
    nop

Gate.DevMakeDir:
    setreg t8, :DevMakeDir
    beq zero, zero, :Gate
    nop

Gate.DevOpenDir:
    setreg t8, :DevOpenDir
    beq zero, zero, :Gate
    nop

Gate.DevReadDir:
    setreg t8, :DevReadDir
    beq zero, zero, :Gate
    nop

Gate.DevGetStat:
    setreg t8, :DevGetStat
    beq zero, zero, :Gate
    nop

Gate.DevSetStat:
    setreg t8, :DevSetStat
    beq zero, zero, :Gate
    nop

Gate.DevRename:
    setreg t8, :DevRename
    beq zero, zero, :Gate
    nop


//==============================================================================
// Commands to a card. Each has 144 bytes in Out and In, one behind the other.
//==============================================================================

//------------------------------------------------------------------------------
// Put(place, length, command, value): a command. If the value is not -1 it follows
// as 4 bytes and their sum without carry. Returns the place of the next command.
//------------------------------------------------------------------------------
fnc Put(EE a0, EE a1, EE a2, EE a3)
{
    addiu t0, zero, $81
    sb t0, $0(a0)
    sb a2, $1(a0)
    sb zero, $2(a0)
    sb zero, $3(a0)
    if (a3 != -1)
    {
        srl t0, a3, 8
        srl t1, a3, 16
        srl t2, a3, 24
        sb a3, $2(a0)
        sb t0, $3(a0)
        sb t1, $4(a0)
        sb t2, $5(a0)
        xor t0, t0, a3
        xor t1, t1, t2
        xor t0, t0, t1
        sb t0, $6(a0)
        sb zero, $7(a0)
        sb zero, $8(a0)
    }

    setreg t0, :Td                          // the queue has the lengths
    lw t1, $94(t0)
    addiu t2, t1, 1
    sw t2, $94(t0)
    sll t1, t1, 2
    addu t1, t1, t0
    setreg t3, :This
    lw t3, $0(t3)
    lw t3, :Card.Port(t3)
    sll t4, a1, 8
    sll t5, a1, 18
    or t3, t3, t4
    or t3, t3, t5
    ori t3, t3, $40
    sw t3, $28(t1)
    sw zero, $2c(t1)
    addiu v0, a0, 144
}


//------------------------------------------------------------------------------
// Begin(length, command, value): the first command. Returns the place of the next.
//------------------------------------------------------------------------------
fnc Begin(EE a0, EE a1, EE a2)
{
    setreg t0, :Td
    sw zero, $94(t0)
    addu a3, a2, zero
    addu a2, a1, zero
    addu a1, a0, zero
    setreg a0, :Out
    call Put(a0, a1, a2, a3)
}


//------------------------------------------------------------------------------
// Sends the commands; 1 if there is a card
//------------------------------------------------------------------------------
fnc Send(void)
{
    setreg t0, :Td
    lw t1, $94(t0)
    sw t1, $84(t0)
    sw t1, $90(t0)
    jal :TakePort
    nop

    setreg a0, :Td
    jal :PortTransfer
    nop

    setreg t0, :Td
    lw t0, $0(t0)
    andi t0, t0, $f000
    xori t0, t0, $1000
    sltiu v0, t0, 1
}


//------------------------------------------------------------------------------
// Short(length, command, byte): last byte of a 4 byte answer, or -1 if there is no card
//------------------------------------------------------------------------------
fnc Short(EE a0, EE a1, EE a2) \s0
{
    s0 = a2
    call Begin(a0, a1, -1)
    setreg t0, :Out
    sb s0, $2(t0)
    call Send()
    if (v0 != zero)
    {
        setreg t0, :In
        lbu t1, $2(t0)
        if (t1 == $2b)
        {
            lbu v0, $3(t0)
            return v0
        }
    }

    return -1
}


//------------------------------------------------------------------------------
// Reads a page and repairs it: 1 good, 0 not
//------------------------------------------------------------------------------
fnc LoadPage(EE a0, EE a1) \s0,s1,s2,s3,s4              // page, buffer
{
    s1 = a1
    addu a2, a0, zero
    call Begin(9, $23, a2)
    s0 = v0
    addiu s2, zero, 4
    while (s2 != zero)
    {
        call Put(s0, 134, $43, -1)
        addiu t0, zero, 128
        sb t0, $2(s0)
        s0 = v0
        addiu s2, s2, -1
    }

    call Put(s0, 22, $43, -1)
    addiu t0, zero, 16
    sb t0, $2(s0)
    call Put(v0, 4, $81, -1)
    call Send()
    if (v0 == zero)
    {
        return 0
    }

    setreg s0, :In
    addiu s0, s0, 144
    setreg s2, :In
    addiu s2, s2, $2d4                      // 5 * 144 + 4: the codes
    addiu s3, zero, 1
    addiu s4, s1, 512

    LoadPage.part:
        lbu t0, $3(s0)
        addiu t1, zero, $2b
        beq t0, t1, :LoadPage.copy
        nop

        addu s3, zero, zero

    LoadPage.copy:
        addu a0, s1, zero
        addiu a1, s0, 4
        jal :MemCopy
        addiu a2, zero, 128

        call Repair(s1, s2)
        and s3, s3, v0
        addiu s0, s0, 144
        addiu s1, s1, 128
        bne s1, s4, :LoadPage.part
        addiu s2, s2, 3

        return s3
}


//------------------------------------------------------------------------------
// Writes a page that is erased: 1 good, 0 not
//------------------------------------------------------------------------------
fnc StorePage(EE a0, EE a1, EE a2) \s0,s1,s2,s3         // page, buffer, codes (16 bytes)
{
    s1 = a1
    s3 = a2
    addu a2, a0, zero
    call Begin(9, $22, a2)
    s0 = v0
    addiu s2, zero, 4
    while (s2 != zero)
    {
        call Put(s0, 134, $42, -1)
        call Fill(s0, s1, 128)
        s0 = v0
        addiu s1, s1, 128
        addiu s2, s2, -1
    }

    call Put(s0, 22, $42, -1)
    call Fill(s0, s3, 16)
    call Put(v0, 4, $81, -1)
    call Send()
    if (v0 != zero)
    {
        setreg t0, :In
        lbu t1, $2d3(t0)                    // the answer to the last part of the page
        xori t1, t1, $2b
        sltiu v0, t1, 1
    }
}


//------------------------------------------------------------------------------
// Fill(command, from, size): what a command writes, and its sum. Returns the place
// of the next command.
//------------------------------------------------------------------------------
fnc Fill(EE a0, EE a1, EE a2)
{
    sb a2, $2(a0)
    addu t0, a0, zero
    addu t1, zero, zero
    addu t2, a1, a2
    while (a1 != t2)
    {
        lbu t3, $0(a1)
        addiu a1, a1, 1
        sb t3, $3(t0)
        addiu t0, t0, 1
        xor t1, t1, t3
    }

    sb t1, $3(t0)
    sb zero, $4(t0)
    sb zero, $5(t0)
    addiu v0, a0, 144
}


//------------------------------------------------------------------------------
fnc Erase(EE a0)                                        // block
{
    sll a2, a0, 4
    call Begin(9, $21, a2)
    call Put(v0, 4, $82, -1)
    call Put(v0, 4, $12, -1)                // waits for it
    call Send()
}


//==============================================================================
// Codes: 3 bytes for 128. They hold sums without carry over the places of the bits
// that are set, so a single wrong bit shows where it is.
//==============================================================================

//------------------------------------------------------------------------------
// For each byte value: sum of (bit number, 7 - bit number), $80 if the count is odd
//------------------------------------------------------------------------------
fnc MakeTable(void)
{
    setreg t0, :Table
    addu t1, zero, zero

    MakeTable.value:
        addu t2, zero, zero                 // sum
        addu t3, zero, zero                 // bit

    MakeTable.bit:
        srlv t4, t1, t3
        andi t4, t4, 1
        beq t4, zero, :MakeTable.next
        sll t4, t3, 4

        addiu t5, zero, 7
        subu t5, t5, t3
        or t4, t4, t5
        ori t4, t4, $80
        xor t2, t2, t4

    MakeTable.next:
        addiu t3, t3, 1
        sltiu t4, t3, 8
        bne t4, zero, :MakeTable.bit
        addu t4, t0, t1

        sb t2, $0(t4)
        addiu t1, t1, 1
        sltiu t4, t1, 256
        bne t4, zero, :MakeTable.value
        nop
}


//------------------------------------------------------------------------------
fnc Checksum(EE a0, EE a1)                              // 128 bytes, place for 3 bytes
{
    setreg t0, :Table
    addu t1, zero, zero                     // place
    addu t2, zero, zero                     // sum of the bits
    addu t3, zero, zero                     // sum of the places of odd bytes

    Checksum.byte:
        addu t4, a0, t1
        lbu t4, $0(t4)
        addu t4, t4, t0
        lbu t4, $0(t4)
        xor t2, t2, t4
        andi t4, t4, $80
        beq t4, zero, :Checksum.next
        nop

        xor t3, t3, t1

    Checksum.next:
        addiu t1, t1, 1
        sltiu t4, t1, 128
        bne t4, zero, :Checksum.byte
        nop

    andi t4, t2, $80
    beq t4, zero, :Checksum.even
    xori t5, t3, $7f                        // the same for the places from the end

    addu t5, t3, zero

    Checksum.even:
        xori t3, t3, $7f
        andi t2, t2, $7f
        xori t2, t2, $77
        sb t2, $0(a1)
        sb t5, $1(a1)
        sb t3, $2(a1)
        return t3
}


//------------------------------------------------------------------------------
// Repair(128 bytes, their codes): 1 good, 0 more than one bit is wrong
//------------------------------------------------------------------------------
fnc Repair(EE a0, EE a1) \s0,s1
{
    s0 = a0
    s1 = a1
    lbu t0, $0(s1)
    lbu t1, $1(s1)
    and t0, t0, t1
    lbu t1, $2(s1)
    and t0, t0, t1
    if (t0 == $ff)
    {
        return 1                            // an erased page
    }

    setreg a1, :Codes
    addiu a1, a1, 12
    call Checksum(s0, a1)
    setreg t3, :Codes
    lbu t0, $c(t3)
    lbu t1, $d(t3)
    lbu t2, $e(t3)
    lbu t3, $0(s1)
    lbu t4, $1(s1)
    lbu t5, $2(s1)
    xor t0, t0, t3
    xor t1, t1, t4
    xor t2, t2, t5
    or t3, t0, t1
    or t3, t3, t2
    if (t3 == zero)
    {
        return 1
    }

    xor t3, t1, t2                          // a wrong bit changes each half of a sum
    if (t3 == $7f)                          // in the opposite way
    {
        srl t4, t0, 4
        xor t5, t4, t0
        andi t5, t5, $f
        if (t5 == 7)
        {
            addu t2, t2, s0
            lbu t5, $0(t2)
            addiu t3, zero, 1
            sllv t3, t3, t4
            xor t5, t5, t3
            sb t5, $0(t2)
            return 1
        }
    }

    sll t1, t1, 8                           // one bit of the code itself?
    sll t2, t2, 16
    or t0, t0, t1
    or t0, t0, t2
    addiu t1, t0, -1
    and t0, t0, t1
    sltiu v0, t0, 1
}


//==============================================================================
// Blocks in memory
//==============================================================================

//------------------------------------------------------------------------------
// GetPage(page, how): where it is in memory, or 0. How: 0 = to look at it, 1 = to
// change it, 2 = to write all of it. The place is good for the next few calls.
//------------------------------------------------------------------------------
fnc GetPage(EE a0, EE a1) \s0,s1,s2,s3
{
    s1 = a0
    s2 = a1
    srl t0, a0, 4
    setreg t1, :This
    lw t1, $0(t1)
    setreg s0, :Blocks
    addiu t2, s0, $90                       // Blocks.Count * Block.Bytes
    addu t3, s0, zero

    GetPage.look:
        lw t4, :Block.Card(s0)
        bne t4, t1, :GetPage.other
        lw t4, :Block.Number(s0)

        beq t4, t0, :GetPage.found
        nop

    GetPage.other:
        lw t4, :Block.Age(s0)               // t3 = the one that was not used for the longest
        lw t5, :Block.Age(t3)
        slt t4, t4, t5
        beq t4, zero, :GetPage.next
        nop

        addu t3, s0, zero

    GetPage.next:
        addiu s0, s0, :Block.Bytes
        bne s0, t2, :GetPage.look
        nop

        addu s0, t3, zero
        call StoreBlock(s0)
        if (v0 == zero)
        {
            return 0
        }

        setreg t1, :This
        lw t1, $0(t1)
        srl t0, s1, 4
        sw t1, :Block.Card(s0)
        sw t0, :Block.Number(s0)
        sw zero, :Block.Valid(s0)
        sw zero, :Block.Dirty(s0)

    GetPage.found:
        setreg t0, :Age
        lw t1, $0(t0)
        addiu t1, t1, 1
        sw t1, $0(t0)
        sw t1, :Block.Age(s0)

        andi t0, s1, 15
        sll t1, t0, 9
        lw s3, :Block.Data(s0)
        addu s3, s3, t1
        lw t1, :Block.Valid(s0)
        srlv t1, t1, t0
        andi t1, t1, 1
        bne t1, zero, :GetPage.there
        nop

        if (s2 != 2)
        {
            call LoadPage(s1, s3)
            if (v0 == zero)
            {
                return 0
            }
        }

        andi t0, s1, 15
        addiu t1, zero, 1
        sllv t1, t1, t0
        lw t2, :Block.Valid(s0)
        or t2, t2, t1
        sw t2, :Block.Valid(s0)

    GetPage.there:
        if (s2 != zero)
        {
            sw s2, :Block.Dirty(s0)
        }

        return s3
}


//------------------------------------------------------------------------------
// StoreBlock(block): writes it if it was changed. 0 if the card does not take it;
// what it held is lost then.
//------------------------------------------------------------------------------
fnc StoreBlock(EE a0) \s0,s1,s2,s3,s4
{
    s0 = a0
    lw t0, :Block.Dirty(s0)
    if (t0 == zero)
    {
        return 1
    }

    setreg t0, :This                        // it may belong to the other card
    lw s4, $0(t0)
    lw t1, :Block.Card(s0)
    sw t1, $0(t0)
    sw zero, :Block.Dirty(s0)
    lw s2, :Block.Data(s0)
    lw s3, :Block.Number(s0)
    sll s3, s3, 4

    for (s1 = 0; s1 < 16; s1 += 1)          // pages nobody needed so far
    {
        lw t0, :Block.Valid(s0)
        srlv t0, t0, s1
        andi t0, t0, 1
        if (t0 == zero)
        {
            sll a1, s1, 9
            addu a1, a1, s2
            addu a0, s3, s1
            call LoadPage(a0, a1)
        }
    }

    ori t0, zero, $ffff
    sw t0, :Block.Valid(s0)
    lw a0, :Block.Number(s0)
    call Erase(a0)
    beq v0, zero, :StoreBlock.failed
    nop

    for (s1 = 0; s1 < 16; s1 += 1)
    {
        call IsErased(s2)
        if (v0 == zero)
        {
            call MakeCodes(s2)
            addu a0, s3, s1
            setreg a2, :Codes
            call StorePage(a0, s2, a2)
            beq v0, zero, :StoreBlock.failed
            nop
        }

        addiu s2, s2, 512
    }

    addiu v0, zero, 1
    beq zero, zero, :StoreBlock.end
    nop

    StoreBlock.failed:
        sw zero, :Block.Card(s0)
        sw zero, :Block.Valid(s0)
        addu v0, zero, zero

    StoreBlock.end:
        setreg t0, :This
        sw s4, $0(t0)
}


//------------------------------------------------------------------------------
// A page with only ones is the same as an erased one
//------------------------------------------------------------------------------
fnc IsErased(EE a0)
{
    addiu t0, a0, 512
    addiu t1, zero, -1

    IsErased.word:
        lw t2, $0(a0)
        bne t2, t1, :IsErased.end
        addu v0, zero, zero

        addiu a0, a0, 4
        bne a0, t0, :IsErased.word
        addiu v0, zero, 1

    IsErased.end:
        nop
}


//------------------------------------------------------------------------------
fnc MakeCodes(EE a0) \s0,s1,s2                          // page
{
    s0 = a0
    setreg s1, :Codes
    sw zero, $c(s1)
    addiu s2, s0, 512
    while (s0 != s2)
    {
        call Checksum(s0, s1)
        addiu s0, s0, 128
        addiu s1, s1, 3
    }
}


//------------------------------------------------------------------------------
// Writes all changes of this card, the contents of files before the table and the
// folders, which come first on a card. 0, or an error.
//------------------------------------------------------------------------------
fnc Sync(void) \s0
{
    addu s0, zero, zero

    Sync.next:
        setreg t0, :This
        lw t0, $0(t0)
        setreg t1, :Blocks
        addiu t2, t1, $90
        addu a0, zero, zero
        addiu t5, zero, -1

    Sync.look:
        lw t3, :Block.Card(t1)
        bne t3, t0, :Sync.other
        lw t3, :Block.Dirty(t1)

        beq t3, zero, :Sync.other
        lw t3, :Block.Number(t1)

        slt t4, t5, t3
        beq t4, zero, :Sync.other
        nop

        addu t5, t3, zero
        addu a0, t1, zero

    Sync.other:
        addiu t1, t1, :Block.Bytes
        bne t1, t2, :Sync.look
        nop

        beq a0, zero, :Sync.end
        nop

        call StoreBlock(a0)
        bne v0, zero, :Sync.next
        nop

        addiu s0, zero, :Error.Card
        beq zero, zero, :Sync.next
        nop

    Sync.end:
        return s0
}


//------------------------------------------------------------------------------
// Drops the blocks of this card
//------------------------------------------------------------------------------
fnc DropBlocks(void)
{
    setreg t0, :This
    lw t0, $0(t0)
    setreg t1, :Blocks
    addiu t2, t1, $90
    while (t1 != t2)
    {
        lw t3, :Block.Card(t1)
        if (t3 == t0)
        {
            sw zero, :Block.Card(t1)
            sw zero, :Block.Dirty(t1)
        }

        addiu t1, t1, :Block.Bytes
    }
}


//==============================================================================
// Which card is there
//==============================================================================

//------------------------------------------------------------------------------
// Select(port, slot): makes it the card for the functions below. 0, Error.Format or
// Error.NoCard.
//------------------------------------------------------------------------------
fnc Select(EE a0, EE a1)
{
    sltiu t0, a0, 2
    beq t0, zero, :Select.none
    addiu v0, zero, :Error.NoCard

    bne a1, zero, :Select.none
    addiu t0, zero, :Card.Size

    mult a0, t0
    mflo t0
    setreg t1, :Cards
    addu t1, t1, t0
    addiu t0, a0, 2
    sw t0, :Card.Port(t1)
    setreg t0, :This
    sw t1, $0(t0)
    call Identify()

    Select.none:
        nop
}


//------------------------------------------------------------------------------
// The same for the card in This. A new card has not got our mark yet: every answer
// of a card ends with a byte that can be set, and that is lost without power.
//------------------------------------------------------------------------------
fnc Identify(void) \s0
{
    setreg t0, :This
    lw s0, $0(t0)
    call Short(4, $11, 0)
    if (v0 == -1)
    {
        lw t0, :Card.Known(s0)
        if (t0 != zero)
        {
            call Forget()
        }

        return :Error.NoCard
    }

    lw t0, :Card.Known(s0)
    beq t0, zero, :Identify.new
    lw t0, :Card.Mark(s0)

    bne t0, v0, :Identify.new
    nop

    lw v0, :Card.Format(s0)
    beq zero, zero, :Identify.end
    nop

    Identify.new:
        call Forget()
        call Short(5, $f3, 0)
        lw a0, :Card.Port(s0)
        addu a1, zero, zero
        jal :AuthCard
        addu a2, zero, zero

        call Short(5, $27, $5a)
        call Short(4, $11, 0)
        sw v0, :Card.Mark(s0)
        call Learn()

    Identify.end:
        nop
}


//------------------------------------------------------------------------------
// The card is gone: so are its files
//------------------------------------------------------------------------------
fnc Forget(void)
{
    call DropBlocks()
    setreg t0, :This
    lw t0, $0(t0)
    sw zero, :Card.Known(t0)
    sw zero, :Card.News(t0)
    setreg t1, :Files
    addiu t2, t1, $9c                       // Files.Count * File.Bytes
    while (t1 != t2)
    {
        lw t3, :File.Card(t1)
        if (t3 == t0)
        {
            sw zero, :File.Used(t1)
            sw zero, :File.Card(t1)
        }

        addiu t1, t1, :File.Bytes
    }
}


//------------------------------------------------------------------------------
// Size of the card and what page 0 says. Returns 0 or Error.Format.
//------------------------------------------------------------------------------
fnc Learn(void) \s0,s1
{
    setreg t0, :This
    lw s0, $0(t0)
    addiu t0, zero, 1
    sw t0, :Card.Known(s0)
    addiu t0, zero, :Error.Format
    sw t0, :Card.Format(s0)
    sw t0, :Card.News(s0)

    call Begin(13, $26, -1)                 // what kind of card
    call Send()
    setreg t0, :In
    lbu t1, $7(t0)
    lbu t2, $8(t0)
    sll t2, t2, 8
    or t1, t1, t2
    srl t1, t1, 1
    if (t1 == zero)
    {
        addiu t1, zero, 8192                // 8 MB
    }

    sw t1, :Card.Clusters(s0)

    call GetPage(0, 0)
    beq v0, zero, :Learn.end
    s1 = v0

    addu a0, s1, zero
    setreg a1, :Text.Magic
    jal :MemCompare
    addiu a2, zero, 28

    bne v0, zero, :Learn.end
    lw t0, $28(s1)

    setreg t1, $00020200                    // 512 bytes, 2 pages in a cluster
    bne t0, t1, :Learn.end
    lhu t0, $2c(s1)

    addiu t1, zero, 16                      // pages in a block
    bne t0, t1, :Learn.end
    lw t0, $30(s1)

    lw t1, $34(s1)
    lw t2, $38(s1)
    lw t3, $3c(s1)
    sw t0, :Card.Clusters(s0)
    sw t1, :Card.Offset(s0)
    sw t2, :Card.End(s0)
    sw t3, :Card.Root(s0)
    sw t3, :Card.Here(s0)
    addiu t0, zero, 1000
    divu t2, t0
    mflo t1
    mult t1, t0
    mflo t1
    addiu t1, t1, 1
    sw t1, :Card.Limit(s0)
    sw zero, :Card.Hint(s0)
    addiu t0, zero, -1
    sw t0, :Card.FatIndex(s0)
    sw t0, $58(s0)                          // Card.Walk
    addiu a0, s0, :Card.Fat
    addiu a1, s1, $50
    jal :MemCopy
    addiu a2, zero, 32

    sw zero, :Card.Format(s0)
    addiu t0, zero, -1
    sw t0, :Card.News(s0)

    Learn.end:
        lw v0, :Card.Format(s0)
}


//==============================================================================
// The table: bit 31 = in use, below it the cluster that follows. -1 = the last one.
//==============================================================================

//------------------------------------------------------------------------------
// FatEntry(cluster, how): where its entry is in memory, or 0; "how" as for GetPage
//------------------------------------------------------------------------------
fnc FatEntry(EE a0, EE a1) \s0,s1,s2
{
    s1 = a0
    s2 = a1
    setreg t0, :This
    lw s0, $0(t0)
    lw t0, :Card.End(s0)
    sltu t0, s1, t0
    if (t0 == zero)
    {
        return 0
    }

    srl t0, s1, 8                           // 256 entries in a cluster
    lw t1, :Card.FatIndex(s0)
    beq t0, t1, :FatEntry.known
    nop

    srl t1, s1, 16
    sll t1, t1, 2
    addu t1, t1, s0
    lw a0, :Card.Fat(t1)
    sll a0, a0, 1
    srl t1, s1, 15
    andi t1, t1, 1
    addu a0, a0, t1
    call GetPage(a0, 0)
    if (v0 == zero)
    {
        return 0
    }

    srl t0, s1, 8
    andi t1, t0, 127
    sll t1, t1, 2
    addu t1, t1, v0
    lw t1, $0(t1)
    sw t0, :Card.FatIndex(s0)
    sw t1, :Card.FatCluster(s0)

    FatEntry.known:
        lw a0, :Card.FatCluster(s0)
        sll a0, a0, 1
        srl t1, s1, 7
        andi t1, t1, 1
        addu a0, a0, t1
        call GetPage(a0, s2)
        if (v0 != zero)
        {
            andi t0, s1, 127
            sll t0, t0, 2
            addu v0, v0, t0
        }
}


//------------------------------------------------------------------------------
// Follow(first cluster, index, walk): that cluster of a chain, or -1
//------------------------------------------------------------------------------
fnc Follow(EE a0, EE a1, EE a2) \s0,s1
{
    s0 = a2
    s1 = a1
    if (a0 == -1)
    {
        return -1
    }

    lw t0, :Walk.First(s0)
    bne t0, a0, :Follow.start
    lw t0, :Walk.Index(s0)

    sltu t0, s1, t0
    beq t0, zero, :Follow.step
    nop

    Follow.start:
        sw a0, :Walk.First(s0)
        sw zero, :Walk.Index(s0)
        sw a0, :Walk.Cluster(s0)

    Follow.step:
        lw t0, :Walk.Index(s0)
        beq t0, s1, :Follow.end
        lw a0, :Walk.Cluster(s0)

        call FatEntry(a0, 0)
        if (v0 == zero)
        {
            return -1
        }

        lw t0, $0(v0)
        if (t0 >= 0)
        {
            return -1                       // not in use: the chain is broken
        }

        if (t0 == -1)
        {
            return -1
        }

        sll t0, t0, 1
        srl t0, t0, 1
        sw t0, :Walk.Cluster(s0)
        lw t0, :Walk.Index(s0)
        addiu t0, t0, 1
        sw t0, :Walk.Index(s0)
        beq zero, zero, :Follow.step
        nop

    Follow.end:
        lw v0, :Walk.Cluster(s0)
}


//------------------------------------------------------------------------------
// Extend(last): takes a free cluster and puts it behind the last one of a chain, or
// starts a chain if that is -1. Returns the cluster, or -1.
//------------------------------------------------------------------------------
fnc Extend(EE a0) \s0,s1,s2
{
    s2 = a0
    setreg t0, :This
    lw s0, $0(t0)
    lw s1, :Card.Hint(s0)

    Extend.part:
        lw t0, :Card.Limit(s0)
        slt t0, s1, t0
        beq t0, zero, :Extend.full
        nop

        call FatEntry(s1, 0)
        beq v0, zero, :Extend.full
        lw t1, :Card.Limit(s0)

    Extend.look:
        lw t0, $0(v0)
        bgez t0, :Extend.found
        addiu v0, v0, 4

        addiu s1, s1, 1
        beq s1, t1, :Extend.full
        andi t0, s1, 127

        bne t0, zero, :Extend.look
        nop

        beq zero, zero, :Extend.part
        nop

    Extend.found:
        call FatEntry(s1, 1)
        addiu t0, zero, -1
        sw t0, $0(v0)
        addiu t0, s1, 1
        sw t0, :Card.Hint(s0)
        if (s2 != -1)
        {
            call FatEntry(s2, 1)
            beq v0, zero, :Extend.full
            lui t0, $8000

            or t0, t0, s1
            sw t0, $0(v0)
        }

        return s1

    Extend.full:
        sw s1, :Card.Hint(s0)
        return -1
}


//------------------------------------------------------------------------------
// Frees a chain. Only bit 31 goes, so that a deleted file can come back.
//------------------------------------------------------------------------------
fnc FreeChain(EE a0) \s0,s1
{
    s1 = a0
    setreg t0, :This
    lw s0, $0(t0)
    addiu t0, zero, -1
    sw t0, $58(s0)                          // Card.Walk

    FreeChain.next:
        if (s1 == -1)
        {
            return 0
        }

        call FatEntry(s1, 1)
        if (v0 == zero)
        {
            return 0
        }

        lw t0, $0(v0)
        if (t0 >= 0)
        {
            return 0
        }

        sll t1, t0, 1
        srl t1, t1, 1
        sw t1, $0(v0)
        lw t2, :Card.Hint(s0)
        slt t2, s1, t2
        beq t2, zero, :FreeChain.hint
        nop

        sw s1, :Card.Hint(s0)

    FreeChain.hint:
        addu s1, t1, zero
        addiu t1, zero, -1
        bne t0, t1, :FreeChain.next
        nop
}


//------------------------------------------------------------------------------
fnc CountFree(void) \s0,s1,s2
{
    setreg t0, :This
    lw s0, $0(t0)
    addu s1, zero, zero
    addu s2, zero, zero

    CountFree.part:
        call FatEntry(s1, 0)
        beq v0, zero, :CountFree.end
        lw t1, :Card.Limit(s0)

    CountFree.look:
        lw t0, $0(v0)
        nor t0, t0, zero
        srl t0, t0, 31
        addu s2, s2, t0
        addiu s1, s1, 1
        beq s1, t1, :CountFree.end
        andi t0, s1, 127

        bne t0, zero, :CountFree.look
        addiu v0, v0, 4

        beq zero, zero, :CountFree.part
        nop

    CountFree.end:
        return s2
}


//==============================================================================
// Folders and paths
//==============================================================================

//------------------------------------------------------------------------------
// First page of a cluster for files
//------------------------------------------------------------------------------
fnc ClusterPage(EE a0)
{
    setreg t0, :This
    lw t0, $0(t0)
    lw t0, :Card.Offset(t0)
    addu v0, t0, a0
    sll v0, v0, 1
}


//------------------------------------------------------------------------------
// EntryPage(first cluster of a folder, index): the page of an entry, or 0
//------------------------------------------------------------------------------
fnc EntryPage(EE a0, EE a1) \s0
{
    s0 = a1
    setreg a2, :This
    lw a2, $0(a2)
    addiu a2, a2, :Card.Walk
    srl a1, a1, 1
    call Follow(a0, a1, a2)
    if (v0 == -1)
    {
        return 0
    }

    call ClusterPage(v0)
    andi t0, s0, 1
    addu v0, v0, t0
}


//------------------------------------------------------------------------------
// GetEntry(index): an entry of the folder in Dir in memory, or 0. Its page is in
// Found.
//------------------------------------------------------------------------------
fnc GetEntry(EE a0)
{
    setreg t0, :Dir
    lw t0, :Dir.First(t0)
    addu a1, a0, zero
    call EntryPage(t0, a1)
    if (v0 != zero)
    {
        setreg t0, :Found
        sw v0, $0(t0)
        call GetPage(v0, 0)
    }
}


//------------------------------------------------------------------------------
// Goes into a folder: 0, or Error.None if it is not there any more. What is known of
// a folder lies in the folder above it, for the root in its own ".".
//------------------------------------------------------------------------------
fnc EnterDir(EE a0) \s0,s1
{
    s0 = a0
    call EntryPage(s0, 0)
    beq v0, zero, :EnterDir.none
    s1 = v0

    call GetPage(s1, 0)
    beq v0, zero, :EnterDir.none
    nop

    setreg t0, :This
    lw t0, $0(t0)
    lw t0, :Card.Root(t0)
    beq t0, s0, :EnterDir.good
    lw a0, :Entry.Cluster(v0)

    lw a1, :Entry.Index(v0)
    call EntryPage(a0, a1)
    beq v0, zero, :EnterDir.none
    s1 = v0

    call GetPage(s1, 0)
    beq v0, zero, :EnterDir.none
    nop

    lhu t0, :Entry.Mode(v0)
    andi t0, t0, $8020
    ori t1, zero, $8020
    bne t0, t1, :EnterDir.none
    lw t0, :Entry.Cluster(v0)

    bne t0, s0, :EnterDir.none
    nop

    EnterDir.good:
        lw t1, :Entry.Length(v0)
        setreg t0, :Dir
        sw s0, :Dir.First(t0)
        sw s1, :Dir.Page(t0)
        sw t1, :Dir.Count(t0)
        return 0

    EnterDir.none:
        return :Error.None
}


//------------------------------------------------------------------------------
// The folder above; the root stays
//------------------------------------------------------------------------------
fnc GoUp(void)
{
    setreg t0, :Dir
    lw a0, :Dir.First(t0)
    setreg t1, :This
    lw t1, $0(t1)
    lw t1, :Card.Root(t1)
    if (a0 == t1)
    {
        return 0
    }

    call GetEntry(0)
    if (v0 == zero)
    {
        return :Error.None
    }

    lw a0, :Entry.Cluster(v0)
    call EnterDir(a0)
}


//------------------------------------------------------------------------------
// Resolve(path): goes into the folder that has its last part, and puts that into
// Leaf. 0, Error.None, or Error.NotEmpty if a file is used as a folder.
//------------------------------------------------------------------------------
fnc Resolve(EE a0) \s0
{
    s0 = a0
    setreg t0, :This
    lw t0, $0(t0)
    lbu t1, $0(s0)
    if (t1 == zero)
    {
        return :Error.None
    }

    lw a0, :Card.Here(t0)
    if (t1 == $2f)
    {
        lw a0, :Card.Root(t0)
    }

    call EnterDir(a0)
    if (v0 != zero)
    {
        return v0
    }

    Resolve.part:
        lbu t1, $0(s0)
        addiu t2, zero, $2f
        beq t1, t2, :Resolve.part
        addiu s0, s0, 1

        addiu s0, s0, -1
        setreg t0, :Leaf
        addiu t3, t0, 32
        addu t4, t0, zero
        while (t4 != t3)
        {
            sw zero, $0(t4)
            addiu t4, t4, 4
        }

    Resolve.letter:
        lbu t1, $0(s0)
        beq t1, zero, :Resolve.last
        nop

        beq t1, t2, :Resolve.folder
        addiu s0, s0, 1

        beq t0, t3, :Resolve.letter         // no room for more than 32
        nop

        sb t1, $0(t0)
        beq zero, zero, :Resolve.letter
        addiu t0, t0, 1

    Resolve.folder:
        call LeafKind()
        if (v0 == :Leaf.Dot)
        {
            beq zero, zero, :Resolve.part
            nop
        }

        if (v0 == :Leaf.Dots)
        {
            call GoUp()
            beq v0, zero, :Resolve.part
            nop

            return v0
        }

        call Find()
        if (v0 == zero)
        {
            return :Error.None
        }

        lhu t0, :Entry.Mode(v0)
        andi t0, t0, $20
        if (t0 == zero)
        {
            return :Error.NotEmpty
        }

        lw a0, :Entry.Cluster(v0)
        call EnterDir(a0)
        beq v0, zero, :Resolve.part
        nop

        return v0

    Resolve.last:
        return 0
}


//------------------------------------------------------------------------------
fnc LeafKind(void)
{
    setreg t0, :Leaf
    lw t0, $0(t0)
    addiu v0, zero, :Leaf.Nothing
    beq t0, zero, :LeafKind.end
    addiu t1, zero, $2e

    beq t0, t1, :LeafKind.end
    addiu v0, zero, :Leaf.Dot

    addiu t1, zero, $2e2e
    beq t0, t1, :LeafKind.end
    addiu v0, zero, :Leaf.Dots

    addiu v0, zero, :Leaf.Name

    LeafKind.end:
        nop
}


//------------------------------------------------------------------------------
// ResolveDir(path): goes into the folder that the whole path means
//------------------------------------------------------------------------------
fnc ResolveDir(EE a0)
{
    call Resolve(a0)
    if (v0 != zero)
    {
        return v0
    }

    call LeafKind()
    if (v0 == :Leaf.Dots)
    {
        call GoUp()
        return v0
    }

    if (v0 != :Leaf.Name)
    {
        return 0
    }

    call Find()
    if (v0 == zero)
    {
        return :Error.None
    }

    lhu t0, :Entry.Mode(v0)
    andi t0, t0, $20
    if (t0 == zero)
    {
        return :Error.NotEmpty
    }

    lw a0, :Entry.Cluster(v0)
    call EnterDir(a0)
}


//------------------------------------------------------------------------------
// Looks for the name in Leaf in the folder in Dir. Returns the entry in memory or 0;
// Found has its page, its index and the index of the first entry that is free (-1).
//------------------------------------------------------------------------------
fnc Find(void)
{
    addiu t0, zero, -1
    setreg t1, :Found
    sw t0, $8(t1)
    call FindAs(1)
}


//------------------------------------------------------------------------------
// FindAs(kind): 1 looks at entries in use, 0 at deleted ones
//------------------------------------------------------------------------------
fnc FindAs(EE a0) \s0,s1,s2
{
    s2 = a0
    addiu s0, zero, 2                       // behind "." and ".."

    FindAs.entry:
        setreg t0, :Dir
        lw t0, :Dir.Count(t0)
        slt t0, s0, t0
        beq t0, zero, :FindAs.none
        nop

        call GetEntry(s0)
        beq v0, zero, :FindAs.none
        s1 = v0

        lhu t0, :Entry.Mode(s1)
        srl t0, t0, 15
        bne t0, zero, :FindAs.used
        nop

        setreg t1, :Found
        lw t2, $8(t1)
        bgez t2, :FindAs.used
        nop

        sw s0, $8(t1)

    FindAs.used:
        bne t0, s2, :FindAs.next
        addiu a0, s1, :Entry.Name

        setreg a1, :Leaf
        jal :StrNcmp
        addiu a2, zero, 32

        beq v0, zero, :FindAs.found
        nop

    FindAs.next:
        beq zero, zero, :FindAs.entry
        addiu s0, s0, 1

    FindAs.found:
        setreg t1, :Found
        sw s0, $4(t1)
        return s1

    FindAs.none:
        return 0
}


//------------------------------------------------------------------------------
// AddEntry(mode, length, cluster): a new entry with the name in Leaf in the folder in
// Dir, after Find. Its page is in Found. 0 or an error.
//------------------------------------------------------------------------------
fnc AddEntry(EE a0, EE a1, EE a2) \s0,s1,s2,s3,s4
{
    s0 = a0
    s1 = a1
    s2 = a2
    setreg t0, :Found
    lw s3, $8(t0)
    addu s4, zero, zero
    bgez s3, :AddEntry.place
    nop

    setreg t0, :Dir
    lw s3, :Dir.Count(t0)
    addiu s4, zero, 1
    andi t1, s3, 1
    bne t1, zero, :AddEntry.place           // half of the last cluster is free
    lw a0, :Dir.First(t0)

    srl a1, s3, 1
    addiu a1, a1, -1
    setreg a2, :This
    lw a2, $0(a2)
    addiu a2, a2, :Card.Walk
    call Follow(a0, a1, a2)
    if (v0 == -1)
    {
        return :Error.Card
    }

    call Extend(v0)
    if (v0 == -1)
    {
        return :Error.Full
    }

    AddEntry.place:
        setreg t0, :Dir
        lw a0, :Dir.First(t0)
        call EntryPage(a0, s3)
        setreg t0, :Found
        sw v0, $0(t0)
        sw s3, $4(t0)
        call GetPage(v0, 2)
        if (v0 == zero)
        {
            return :Error.Card
        }

        call MakeEntry(v0, s0, s1, s2)

        setreg t0, :Dir                     // the folder has changed
        lw a0, :Dir.Page(t0)
        call GetPage(a0, 1)
        if (v0 == zero)
        {
            return :Error.Card
        }

        lw t0, :Entry.Length(v0)
        addu t0, t0, s4
        sw t0, :Entry.Length(v0)
        call Touch(v0)
        return 0
}


//------------------------------------------------------------------------------
// MakeEntry(place, mode, length, cluster): with the name in Leaf and the time in Time
//------------------------------------------------------------------------------
fnc MakeEntry(EE a0, EE a1, EE a2, EE a3)
{
    addiu t1, a0, 512
    addu t0, a0, zero
    while (t0 != t1)
    {
        sw zero, $0(t0)
        addiu t0, t0, 4
    }

    sh a1, :Entry.Mode(a0)
    sw a2, :Entry.Length(a0)
    sw a3, :Entry.Cluster(a0)
    setreg t0, :Time
    lw t1, $0(t0)
    lw t2, $4(t0)
    sw t1, $8(a0)                           // Entry.Created
    sw t2, $c(a0)
    sw t1, $18(a0)                          // Entry.Modified
    sw t2, $1c(a0)
    setreg t0, :Leaf
    addiu t1, t0, 32
    while (t0 != t1)
    {
        lw t2, $0(t0)
        addiu t0, t0, 4
        sw t2, :Entry.Name(a0)
        addiu a0, a0, 4
    }
}


//------------------------------------------------------------------------------
// 1 if a path has a * or a ? in it
//------------------------------------------------------------------------------
fnc HasWild(EE a0)
{
    addiu t1, zero, $2a
    addiu t2, zero, $3f

    HasWild.letter:
        lbu t0, $0(a0)
        beq t0, zero, :HasWild.end
        addu v0, zero, zero

        beq t0, t1, :HasWild.end
        addiu v0, zero, 1

        bne t0, t2, :HasWild.letter
        addiu a0, a0, 1

    HasWild.end:
        nop
}


//------------------------------------------------------------------------------
// Match(pattern, text): 1 if they agree; ? stands for a letter, * for any number.
// After a * that did not lead to the end it takes one letter more.
//------------------------------------------------------------------------------
fnc Match(EE a0, EE a1)
{
    addiu t5, zero, $2a
    addiu t6, zero, $3f
    addu t2, zero, zero                     // pattern behind the last *

    Match.letter:
        lbu t0, $0(a0)
        lbu t1, $0(a1)
        bne t0, t5, :Match.compare
        addiu a0, a0, 1

        addu t2, a0, zero
        beq zero, zero, :Match.letter
        addu t3, a1, zero

    Match.compare:
        beq t1, zero, :Match.end
        nop

        beq t0, t1, :Match.letter
        addiu a1, a1, 1

        beq t0, t6, :Match.letter
        nop

        beq t2, zero, :Match.no
        addu a0, t2, zero

        addiu t3, t3, 1
        beq zero, zero, :Match.letter
        addu a1, t3, zero

    Match.end:
        sltiu v0, t0, 1
        beq zero, zero, :Match.done
        nop

    Match.no:
        addu v0, zero, zero

    Match.done:
        nop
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


//==============================================================================
// What is there
//==============================================================================

//------------------------------------------------------------------------------
// 0 the card is still the same, -1 a new one, Error.Format, -11 none
//------------------------------------------------------------------------------
fnc Detect2(EE a0, EE a1)
{
    call Select(a0, a1)
    if (v0 == :Error.NoCard)
    {
        return -11
    }

    setreg t0, :This
    lw t0, $0(t0)
    lw v0, :Card.News(t0)
    sw zero, :Card.News(t0)
}


//------------------------------------------------------------------------------
// The same, but an unformatted card stays one and no card is Error.NoCard
//------------------------------------------------------------------------------
fnc Detect(EE a0, EE a1)
{
    call Select(a0, a1)
    if (v0 == zero)
    {
        setreg t0, :This
        lw t0, $0(t0)
        lw v0, :Card.News(t0)
        sw zero, :Card.News(t0)
    }
}


//------------------------------------------------------------------------------
fnc GetFormat(EE a0, EE a1)                             // 1 formatted, -2 not, 0 no card
{
    call Select(a0, a1)
    if (v0 == zero)
    {
        return 1
    }

    if (v0 == :Error.NoCard)
    {
        return 0
    }
}


//------------------------------------------------------------------------------
fnc GetType(EE a0, EE a1)                               // 2 = PlayStation 2, 0 = no card
{
    call Select(a0, a1)
    if (v0 == :Error.NoCard)
    {
        return 0
    }

    return 2
}


//------------------------------------------------------------------------------
fnc FreeClusters(EE a0, EE a1)
{
    call Select(a0, a1)
    if (v0 != zero)
    {
        return 0
    }

    call CountFree()
}


//------------------------------------------------------------------------------
// Places for page size (2 bytes), pages in a block (2), pages (4), flags (1)
//------------------------------------------------------------------------------
fnc GetSpec(EE a0, EE a1, EE a2, EE a3) \s0,s1
{
    s0 = a2
    s1 = a3
    call Select(a0, a1)
    if (v0 == :Error.NoCard)
    {
        return v0
    }

    addiu t0, zero, 512
    sh t0, $0(s0)
    addiu t0, zero, 16
    sh t0, $0(s1)
    setreg t0, :This
    lw t0, $0(t0)
    lw t0, :Card.Clusters(t0)
    sll t0, t0, 1
    lw t1, $30(sp)
    sw t0, $0(t1)
    lw t1, $34(sp)
    addiu t0, zero, $2b
    sb t0, $0(t1)
    return 0
}


//------------------------------------------------------------------------------
// How many entries a folder has room for before it needs another cluster
//------------------------------------------------------------------------------
fnc EntSpace(EE a0, EE a1, EE a2) \s0,s1
{
    s0 = a2
    call Select(a0, a1)
    if (v0 != zero)
    {
        return v0
    }

    call ResolveDir(s0)
    if (v0 != zero)
    {
        return v0
    }

    setreg t0, :Dir
    lw t0, :Dir.Count(t0)
    andi s1, t0, 1                          // half of the last cluster
    addiu s0, zero, 2

    EntSpace.entry:
        setreg t0, :Dir
        lw t0, :Dir.Count(t0)
        slt t0, s0, t0
        beq t0, zero, :EntSpace.end
        nop

        call GetEntry(s0)
        beq v0, zero, :EntSpace.end
        addiu s0, s0, 1

        lhu t0, :Entry.Mode(v0)             // deleted ones can be used again
        srl t0, t0, 15
        xori t0, t0, 1
        beq zero, zero, :EntSpace.entry
        addu s1, s1, t0

    EntSpace.end:
        return s1
}


//==============================================================================
// Files
//==============================================================================

//------------------------------------------------------------------------------
// Open(port, slot, name, mode): 1 read, 2 write, $200 make it new, $40 make a folder.
// The number of the file, for a folder 0, or an error.
//------------------------------------------------------------------------------
fnc Open(EE a0, EE a1, EE a2, EE a3) \s0,s1,s2,s3
{
    s0 = a2
    s1 = a3
    call Select(a0, a1)
    if (v0 != zero)
    {
        return v0
    }

    call HasWild(s0)
    if (v0 != zero)
    {
        return :Error.None
    }

    call Resolve(s0)
    if (v0 != zero)
    {
        return :Error.None
    }

    andi t0, s1, $40
    if (t0 != zero)
    {
        call MakeFolder()
        return v0
    }

    setreg s2, :Files                       // a free one
    addiu t1, s2, $9c

    Open.look:
        lw t0, :File.Used(s2)
        beq t0, zero, :Open.free
        nop

        addiu s2, s2, :File.Bytes
        bne s2, t1, :Open.look
        nop

        return :Error.Files

    Open.free:
        sw zero, :File.Place(s2)
        sw zero, :File.Changed(s2)
        sw zero, :File.Folder(s2)
        andi t0, s1, 3
        sw t0, :File.Mode(s2)
        addiu t0, zero, -1
        sw t0, $24(s2)                      // File.Walk

    call LeafKind()
    beq v0, zero, :Open.name
    nop

    call ResolveDir(s0)                     // the path means a folder
    if (v0 != zero)
    {
        return v0
    }

    Open.folder:
        setreg t0, :Dir
        lw t1, :Dir.First(t0)
        lw t2, :Dir.Page(t0)
        lw t3, :Dir.Count(t0)
        sw t1, :File.First(s2)
        sw t2, :File.Page(s2)
        sw t3, :File.Size(s2)
        addiu t0, zero, 1
        sw t0, :File.Folder(s2)
        beq zero, zero, :Open.done
        nop

    Open.name:
        call Find()
        beq v0, zero, :Open.new
        s3 = v0

    lhu t0, :Entry.Mode(s3)
    andi t0, t0, $20
    if (t0 != zero)
    {
        lw a0, :Entry.Cluster(s3)
        call EnterDir(a0)
        beq v0, zero, :Open.folder
        nop

        return v0
    }

    lhu t0, :Entry.Mode(s3)
    andi t1, s1, 3
    and t0, t0, t1
    if (t0 != t1)
    {
        return :Error.Denied
    }

    setreg t0, :Found
    lw a0, $0(t0)
    andi a1, s1, $202
    call InUse(a0, a1)
    if (v0 != zero)
    {
        return :Error.Denied
    }

    andi t0, s1, $200
    if (t0 == zero)
    {
        beq zero, zero, :Open.file
        nop
    }

    call Clock()                            // the old contents go
    lw a0, :Entry.Cluster(s3)
    call FreeChain(a0)
    setreg t0, :Found
    lw a0, $0(t0)
    call GetPage(a0, 1)
    if (v0 == zero)
    {
        return :Error.Card
    }

    call MakeEntry(v0, $8417, 0, -1)
    addiu t0, zero, 3
    sw t0, :File.Changed(s2)
    beq zero, zero, :Open.file
    nop

    Open.new:
        andi t0, s1, $200
        if (t0 == zero)
        {
            return :Error.None
        }

        call Clock()
        call AddEntry($8417, 0, -1)
        if (v0 != zero)
        {
            s3 = v0
            call Sync()
            return s3
        }

        addiu t0, zero, 3
        sw t0, :File.Changed(s2)

    Open.file:
        setreg t0, :Found
        lw a0, $0(t0)
        sw a0, :File.Page(s2)
        setreg t0, :Dir
        lw t0, :Dir.Page(t0)
        sw t0, :File.Above(s2)
        call GetPage(a0, 0)
        if (v0 == zero)
        {
            return :Error.Card
        }

        lw t0, :Entry.Length(v0)
        lw t1, :Entry.Cluster(v0)
        sw t0, :File.Size(s2)
        sw t1, :File.First(s2)

    Open.done:
        call Sync()
        if (v0 != zero)
        {
            return v0
        }

        setreg t0, :This
        lw t0, $0(t0)
        sw t0, :File.Card(s2)
        addiu t0, zero, 1
        sw t0, :File.Used(s2)
        setreg t0, :Files
        subu t0, s2, t0
        addiu t1, zero, :File.Bytes
        divu t0, t1
        mflo v0
}


//------------------------------------------------------------------------------
// InUse(page of an entry, bits): 1 if the file is open in a way that rules out another
// use: with 2 in the bits, open for writing; with $200, open at all
//------------------------------------------------------------------------------
fnc InUse(EE a0, EE a1)
{
    setreg t0, :This
    lw t0, $0(t0)
    setreg t1, :Files
    addiu t2, t1, $9c
    andi t5, a1, $200

    InUse.look:
        lw t3, :File.Used(t1)
        beq t3, zero, :InUse.next
        lw t3, :File.Card(t1)

        bne t3, t0, :InUse.next
        lw t3, :File.Page(t1)

        bne t3, a0, :InUse.next
        lw t3, :File.Folder(t1)

        bne t3, zero, :InUse.next
        lw t3, :File.Mode(t1)

        bne t5, zero, :InUse.yes            // it cannot be made new or go away
        andi t3, t3, 2

        and t3, t3, a1                      // one writer at a time
        beq t3, zero, :InUse.next
        nop

    InUse.yes:
        addiu v0, zero, 1
        beq zero, zero, :InUse.end
        nop

    InUse.next:
        addiu t1, t1, :File.Bytes
        bne t1, t2, :InUse.look
        addu v0, zero, zero

    InUse.end:
        nop
}


//------------------------------------------------------------------------------
// A new folder with the name in Leaf in the root
//------------------------------------------------------------------------------
fnc MakeFolder(void) \s0,s1
{
    call LeafKind()
    if (v0 != :Leaf.Name)
    {
        return :Error.None
    }

    call Find()
    if (v0 != zero)
    {
        return :Error.None
    }

    setreg t0, :This
    lw t0, $0(t0)
    lw t0, :Card.Root(t0)
    setreg t1, :Dir
    lw t1, :Dir.First(t1)
    if (t0 != t1)
    {
        return :Error.Denied
    }

    call Extend(-1)
    if (v0 == -1)
    {
        return :Error.Full
    }

    s0 = v0
    call Clock()
    call AddEntry($8427, 2, s0)
    s1 = v0
    if (s1 != zero)
    {
        call FreeChain(s0)
        call Sync()
        return s1
    }

    setreg t0, :Leaf                        // its first two entries
    addiu t1, t0, 32
    while (t0 != t1)
    {
        sw zero, $0(t0)
        addiu t0, t0, 4
    }

    addiu t2, zero, $2e
    sw t2, -$20(t0)
    call ClusterPage(s0)
    s0 = v0
    call GetPage(s0, 2)
    beq v0, zero, :MakeFolder.failed
    setreg t0, :Dir

    s1 = v0
    lw a3, :Dir.First(t0)
    call MakeEntry(s1, $8427, 0, a3)
    setreg t0, :Found
    lw t0, $4(t0)
    sw t0, :Entry.Index(s1)

    addiu a0, s0, 1
    call GetPage(a0, 2)
    beq v0, zero, :MakeFolder.failed
    s1 = v0

    addiu t2, zero, $2e2e
    setreg t0, :Leaf
    sw t2, $0(t0)
    call MakeEntry(s1, $8427, 0, 0)
    sw zero, $8(s1)                         // without a time
    sw zero, $c(s1)
    sw zero, $18(s1)
    sw zero, $1c(s1)

    call Sync()
    beq zero, zero, :MakeFolder.end
    nop

    MakeFolder.failed:
        addiu v0, zero, :Error.Card

    MakeFolder.end:
        nop
}


//------------------------------------------------------------------------------
// GetFile(number): the open file with its card in This, or an error
//------------------------------------------------------------------------------
fnc GetFile(EE a0) \s0
{
    sltiu t0, a0, :Files.Count
    if (t0 == zero)
    {
        return :Error.Denied
    }

    addiu t0, zero, :File.Bytes
    mult a0, t0
    mflo t0
    setreg s0, :Files
    addu s0, s0, t0
    lw t0, :File.Used(s0)
    if (t0 == zero)
    {
        return :Error.Denied
    }

    lw t0, :File.Card(s0)
    setreg t1, :This
    sw t0, $0(t1)
    call Identify()
    if (v0 == :Error.NoCard)
    {
        return v0
    }

    lw t0, :File.Used(s0)
    if (t0 == zero)
    {
        return :Error.Denied                // another card
    }

    return s0
}


//------------------------------------------------------------------------------
fnc Touch(EE a0)                                        // entry: it changed at Time
{
    setreg t0, :Time
    lw t1, $0(t0)
    lw t2, $4(t0)
    sw t1, $18(a0)                          // Entry.Modified
    sw t2, $1c(a0)
}


//------------------------------------------------------------------------------
// SaveFile(file, bits for its mode): what changed goes into its entry
//------------------------------------------------------------------------------
fnc SaveFile(EE a0, EE a1) \s0,s1
{
    s0 = a0
    s1 = a1
    lw t0, :File.Changed(s0)
    if (t0 != zero)
    {
        call Clock()
        lw a0, :File.Page(s0)
        call GetPage(a0, 1)
        if (v0 == zero)
        {
            return :Error.Card
        }

        lw t0, :Entry.Mode(v0)
        or t0, t0, s1
        sw t0, :Entry.Mode(v0)
        lw t0, :File.Size(s0)
        lw t1, :File.First(s0)
        sw t0, :Entry.Length(v0)
        sw t1, :Entry.Cluster(v0)

        lw t0, :File.Changed(s0)
        andi t1, t0, 1
        andi t0, t0, 2                      // a new one is not complete before it is closed
        sw t0, :File.Changed(s0)
        if (t1 != zero)
        {
            call Touch(v0)
            lw a0, :File.Above(s0)          // the folder has changed as well
            call GetPage(a0, 1)
            if (v0 != zero)
            {
                call Touch(v0)
            }
        }
    }

    call Sync()
}


//------------------------------------------------------------------------------
fnc Close(EE a0) \s0
{
    call GetFile(a0)
    if (v0 >= 0)
    {
        s0 = v0
        call SaveFile(s0, $80)              // the file is complete
        sw zero, :File.Used(s0)
    }
}


//------------------------------------------------------------------------------
fnc Flush(EE a0)
{
    call GetFile(a0)
    if (v0 >= 0)
    {
        call SaveFile(v0, 0)
    }
}


//------------------------------------------------------------------------------
fnc CloseAll(void) \s0
{
    for (s0 = 0; s0 < :Files.Count; s0 += 1)
    {
        call Close(s0)
    }

    return 0
}


//------------------------------------------------------------------------------
fnc Seek(EE a0, EE a1, EE a2) \s0,s1                    // file, offset, from where
{
    s0 = a1
    s1 = a2
    call GetFile(a0)
    if (v0 < 0)
    {
        return v0
    }

    lw t0, :File.Place(v0)
    sltiu t1, s1, 3
    beq t1, zero, :Seek.end                 // from nowhere: it stays
    nop

    if (s1 == zero)
    {
        addu t0, zero, zero
    }

    if (s1 == 2)
    {
        lw t0, :File.Size(v0)
    }

    addu t0, t0, s0
    if (t0 < 0)
    {
        addu t0, zero, zero
    }

    sw t0, :File.Place(v0)

    Seek.end:
        return t0
}


//------------------------------------------------------------------------------
// Read(file, buffer, size): how much was there
//------------------------------------------------------------------------------
fnc Read(EE a0, EE a1, EE a2) \s0,s1,s2,s3,s4
{
    s1 = a1
    s2 = a2
    call GetFile(a0)
    if (v0 < 0)
    {
        return v0
    }

    s0 = v0
    lw t0, :File.Folder(s0)
    lw t1, :File.Mode(s0)
    andi t1, t1, 1
    bne t0, zero, :Read.denied
    nop

    beq t1, zero, :Read.denied
    nop

    lw t0, :File.Size(s0)
    lw t1, :File.Place(s0)
    subu t0, t0, t1
    slt t1, t0, s2
    beq t1, zero, :Read.start
    addu s3, zero, zero

    addu s2, t0, zero                       // only up to the end

    Read.start:
        blez s2, :Read.end
        lw t0, :File.Place(s0)

        srl a1, t0, 10
        lw a0, :File.First(s0)
        addiu a2, s0, :File.Walk
        call Follow(a0, a1, a2)
        if (v0 == -1)
        {
            return :Error.Card
        }

        call ClusterPage(v0)
        lw t0, :File.Place(s0)
        srl t1, t0, 9
        andi t1, t1, 1
        addu a0, v0, t1
        call GetPage(a0, 0)
        if (v0 == zero)
        {
            return :Error.Card
        }

        addu a0, s0, zero
        jal :Portion                         // s4 bytes from there
        addu a1, s2, zero

        addu s4, v0, zero
        addu a1, v1, zero
        addu a0, s1, zero
        jal :MemCopy
        addu a2, s4, zero

        lw t0, :File.Place(s0)
        addu t0, t0, s4
        sw t0, :File.Place(s0)
        addu s1, s1, s4
        addu s3, s3, s4
        beq zero, zero, :Read.start
        subu s2, s2, s4

    Read.end:
        return s3

    Read.denied:
        return :Error.Denied
}


//------------------------------------------------------------------------------
// Portion(file, size), with a page in v0: the size up to the end of the page, and in
// v1 where the place of the file is in memory
//------------------------------------------------------------------------------
Portion:
    lw t0, :File.Place(a0)
    andi t0, t0, 511
    addu v1, v0, t0
    addiu t1, zero, 512
    subu v0, t1, t0
    slt t1, a1, v0
    beq t1, zero, :Portion.end
    nop

    addu v0, a1, zero

    Portion.end:
        jr ra
        nop


//------------------------------------------------------------------------------
// Write(file, buffer, size): the size. If the card is full the file is closed.
//------------------------------------------------------------------------------
fnc Write(EE a0, EE a1, EE a2) \s0,s1,s2,s3,s4,s5
{
    s1 = a1
    s2 = a2
    call GetFile(a0)
    if (v0 < 0)
    {
        return v0
    }

    s0 = v0
    lw t0, :File.Folder(s0)
    lw t1, :File.Mode(s0)
    andi t1, t1, 2
    bne t0, zero, :Write.denied
    nop

    beq t1, zero, :Write.denied
    lw t0, :File.Changed(s0)

    ori t0, t0, 1
    sw t0, :File.Changed(s0)
    lw s5, :File.Size(s0)
    addu s3, zero, zero

    Write.next:
        blez s2, :Write.end
        nop

        call Reach(s0)
        if (v0 == -1)
        {
            sw s5, :File.Size(s0)           // as if nothing had been written
            call SaveFile(s0, 0)
            sw zero, :File.Used(s0)
            return :Error.Full
        }

        call ClusterPage(v0)
        lw t0, :File.Place(s0)
        srl t1, t0, 9
        andi t1, t1, 1
        addu a0, v0, t1

        addiu a1, zero, 1
        andi t1, t0, 511                    // a whole page needs no reading
        bne t1, zero, :Write.page
        slti t1, s2, 512

        bne t1, zero, :Write.page
        nop

        addiu a1, zero, 2

    Write.page:
        call GetPage(a0, a1)
        if (v0 == zero)
        {
            return :Error.Card
        }

        addu a0, s0, zero
        jal :Portion
        addu a1, s2, zero

        addu s4, v0, zero
        addu a0, v1, zero
        addu a1, s1, zero
        jal :MemCopy
        addu a2, s4, zero

        lw t0, :File.Place(s0)
        addu t0, t0, s4
        sw t0, :File.Place(s0)
        lw t1, :File.Size(s0)
        slt t1, t1, t0
        beq t1, zero, :Write.inside
        addu s1, s1, s4

        sw t0, :File.Size(s0)

    Write.inside:
        addu s3, s3, s4
        beq zero, zero, :Write.next
        subu s2, s2, s4

    Write.end:
        return s3

    Write.denied:
        return :Error.Denied
}


//------------------------------------------------------------------------------
// Reach(file): the cluster of its place. The file gets as many as that needs; -1 if
// the card is full.
//------------------------------------------------------------------------------
fnc Reach(EE a0) \s0,s1
{
    s0 = a0
    lw t0, :File.First(s0)
    if (t0 == -1)
    {
        call Extend(-1)
        if (v0 == -1)
        {
            return v0
        }

        sw v0, :File.First(s0)
    }

    lw t0, :File.Place(s0)
    srl s1, t0, 10

    Reach.look:
        lw a0, :File.First(s0)
        addiu a2, s0, :File.Walk
        call Follow(a0, s1, a2)
        bgez v0, :Reach.end
        nop

        lw a0, $2c(s0)                      // where the walk came to the end
        call Extend(a0)
        bgez v0, :Reach.look
        nop

    Reach.end:
        nop
}


//==============================================================================
// Folders
//==============================================================================

//------------------------------------------------------------------------------
// Delete(port, slot, name, flags): with flag 1 a deleted file comes back
//------------------------------------------------------------------------------
fnc Delete(EE a0, EE a1, EE a2, EE a3) \s0,s1,s2,s3
{
    s0 = a2
    s1 = a3
    call Select(a0, a1)
    if (v0 != zero)
    {
        return v0
    }

    call Resolve(s0)
    if (v0 != zero)
    {
        return :Error.None
    }

    call LeafKind()
    if (v0 == :Leaf.Nothing)
    {
        return :Error.None
    }

    if (v0 != :Leaf.Name)
    {
        return :Error.Denied
    }

    call Find()
    andi t0, s1, 1
    if (t0 != zero)
    {
        if (v0 != zero)
        {
            return :Error.None
        }

        call Undelete()
        return v0
    }

    if (v0 == zero)
    {
        return :Error.None
    }

    s2 = v0
    setreg t0, :Found
    lw s3, $0(t0)
    lhu t0, :Entry.Mode(s2)
    andi t0, t0, 2
    if (t0 == zero)
    {
        return :Error.Denied
    }

    call InUse(s3, $200)
    if (v0 != zero)
    {
        return :Error.Denied
    }

    lhu t0, :Entry.Mode(s2)
    andi t0, t0, $20
    if (t0 != zero)
    {
        lw a0, :Entry.Cluster(s2)
        call HasEntries(a0)
        if (v0 != zero)
        {
            return :Error.NotEmpty
        }
    }

    call GetPage(s3, 1)
    if (v0 == zero)
    {
        return :Error.Card
    }

    lw t0, :Entry.Mode(v0)
    setreg t1, $ffff7fff
    and t0, t0, t1
    sw t0, :Entry.Mode(v0)
    lw a0, :Entry.Cluster(v0)
    call FreeChain(a0)
    call Sync()
}


//------------------------------------------------------------------------------
fnc HasEntries(EE a0) \s0                               // first cluster of a folder
{
    call EnterDir(a0)
    if (v0 != zero)
    {
        return 0
    }

    addiu s0, zero, 2

    HasEntries.look:
        setreg t0, :Dir
        lw t0, :Dir.Count(t0)
        slt t0, s0, t0
        beq t0, zero, :HasEntries.none
        nop

        call GetEntry(s0)
        beq v0, zero, :HasEntries.none
        addiu s0, s0, 1

        lhu t0, :Entry.Mode(v0)
        andi t0, t0, $8000
        beq t0, zero, :HasEntries.look
        nop

        return 1

    HasEntries.none:
        return 0
}


//------------------------------------------------------------------------------
// The deleted entry with the name in Leaf comes back if nothing took its clusters
//------------------------------------------------------------------------------
fnc Undelete(void) \s0,s1,s2,s3
{
    call FindAs(0)
    if (v0 == zero)
    {
        return :Error.None
    }

    setreg t0, :Found
    lw s0, $0(t0)
    lw s1, :Entry.Cluster(v0)
    lw s2, :Entry.Length(v0)
    lhu t0, :Entry.Mode(v0)
    andi t0, t0, $20
    if (t0 != zero)
    {
        sll s2, s2, 9
    }

    addiu s2, s2, 1023
    srl s2, s2, 10                          // clusters it should have
    addu s3, s1, zero

    Undelete.check:
        beq s2, zero, :Undelete.good
        nop

        call FatEntry(s3, 0)
        beq v0, zero, :Undelete.no
        nop

        lw s3, $0(v0)
        bltz s3, :Undelete.no
        addiu s2, s2, -1

        setreg t0, $7fffffff
        bne s3, t0, :Undelete.check
        nop

        bne s2, zero, :Undelete.no
        nop

    Undelete.good:
        call GetPage(s0, 1)
        lw t0, :Entry.Mode(v0)
        ori t0, t0, $8000
        sw t0, :Entry.Mode(v0)

    Undelete.take:
        if (s1 != -1)
        {
            call FatEntry(s1, 1)
            beq v0, zero, :Undelete.end
            lui t1, $8000

            lw t0, $0(v0)
            or t1, t0, t1
            sw t1, $0(v0)
            setreg t2, $7fffffff
            bne t0, t2, :Undelete.take
            addu s1, t0, zero
        }

    Undelete.end:
        call Sync()
        return v0

    Undelete.no:
        return :Error.None
}


//------------------------------------------------------------------------------
// ChDir(port, slot, name, place for the path of the new folder)
//------------------------------------------------------------------------------
fnc ChDir(EE a0, EE a1, EE a2, EE a3) \s0,s1,s2
{
    s0 = a2
    s1 = a3
    call Select(a0, a1)
    if (v0 != zero)
    {
        return v0
    }

    call ResolveDir(s0)
    if (v0 != zero)
    {
        return v0
    }

    setreg t0, :This
    lw t0, $0(t0)
    setreg t1, :Dir
    lw t1, :Dir.First(t1)
    sw t1, :Card.Here(t0)
    if (s1 == zero)
    {
        return 0
    }

    setreg s0, :Path                        // names from the last one up to the root
    addiu s0, s0, 255
    sb zero, $0(s0)

    ChDir.up:
        setreg t0, :This
        lw t0, $0(t0)
        lw t0, :Card.Root(t0)
        setreg t1, :Dir
        lw t2, :Dir.First(t1)
        beq t0, t2, :ChDir.root
        lw a0, :Dir.Page(t1)

        call GetPage(a0, 0)
        beq v0, zero, :ChDir.root
        s2 = v0

        addiu t0, s2, :Entry.Name
        addiu t1, t0, 32

    ChDir.size:
        lbu t2, $0(t0)
        beq t2, zero, :ChDir.copy
        nop

        addiu t0, t0, 1
        bne t0, t1, :ChDir.size
        nop

    ChDir.copy:
        addiu t1, s2, :Entry.Name
        while (t0 != t1)
        {
            addiu t0, t0, -1
            lbu t2, $0(t0)
            addiu s0, s0, -1
            sb t2, $0(s0)
        }

        addiu s0, s0, -1
        addiu t2, zero, $2f
        sb t2, $0(s0)
        setreg t0, :Path
        subu t0, s0, t0
        slti t0, t0, 40                     // no room for another name
        bne t0, zero, :ChDir.write
        nop

        call GoUp()
        beq v0, zero, :ChDir.up
        nop

    ChDir.root:
        lbu t0, $0(s0)
        bne t0, zero, :ChDir.write
        addiu t2, zero, $2f

        addiu s0, s0, -1
        sb t2, $0(s0)

    ChDir.write:
        lbu t0, $0(s0)
        addiu s0, s0, 1
        sb t0, $0(s1)
        bne t0, zero, :ChDir.write
        addiu s1, s1, 1

        return 0
}


//------------------------------------------------------------------------------
// SetInfo(port, slot, name, info, flags): 1 = time it was made, 2 = time it changed,
// 4 = mode, 8 = attribute, $10 = name. "Info" is as GetDir gives it.
//------------------------------------------------------------------------------
fnc SetInfo(EE a0, EE a1, EE a2, EE a3) \s0,s1,s2,s3
{
    lw s2, $38(sp)                          // flags
    s0 = a2
    s1 = a3
    call Select(a0, a1)
    if (v0 != zero)
    {
        return v0
    }

    call Resolve(s0)
    if (v0 != zero)
    {
        return :Error.None
    }

    lbu t0, $0(s0)
    beq t0, zero, :SetInfo.none
    nop

    call LeafKind()
    if (v0 != :Leaf.Name)
    {
        return :Error.Denied
    }

    call Find()
    beq v0, zero, :SetInfo.none
    setreg t0, :Found

    lw s3, $0(t0)
    andi t0, s2, $10
    if (t0 != zero)
    {
        addiu a1, s1, 32
        call SetLeaf(a1)
        call Find()
        bne v0, zero, :SetInfo.none
        nop

        call GetPage(s3, 1)
        beq v0, zero, :SetInfo.none
        addiu a0, v0, :Entry.Name

        setreg a1, :Leaf
        jal :MemCopy
        addiu a2, zero, 32
    }

    call GetPage(s3, 1)
    beq v0, zero, :SetInfo.none
    andi t0, s2, 1

    if (t0 != zero)
    {
        lw t1, $0(s1)
        lw t2, $4(s1)
        sw t1, $8(v0)                       // Entry.Created
        sw t2, $c(v0)
    }

    andi t0, s2, 2
    if (t0 != zero)
    {
        lw t1, $8(s1)
        lw t2, $c(s1)
        sw t1, $18(v0)                      // Entry.Modified
        sw t2, $1c(v0)
    }

    andi t0, s2, 8
    if (t0 != zero)
    {
        lw t1, $18(s1)
        sw t1, :Entry.Attribute(v0)
    }

    lw t1, :Entry.Mode(v0)
    andi t0, s2, 4
    beq t0, zero, :SetInfo.end
    andi t2, t1, $80                        // a complete file keeps its mode

    bne t2, zero, :SetInfo.end
    lhu t2, $14(s1)

    setreg t0, $ffffe7f0
    and t1, t1, t0
    andi t2, t2, $180f
    or t1, t1, t2
    sw t1, :Entry.Mode(v0)

    SetInfo.end:
        call Sync()
        return v0

    SetInfo.none:
        return :Error.None
}


//------------------------------------------------------------------------------
fnc SetLeaf(EE a0)                                      // name of up to 32 characters
{
    addu a1, a0, zero
    setreg a0, :Leaf
    jal :StrNcpy
    addiu a2, zero, 32
}


//------------------------------------------------------------------------------
// GetDir(port, slot, name, flags, most, table): entries that match the last part of the
// name. With flag 1 it goes on behind the last ones. How many it found, or an error.
//------------------------------------------------------------------------------
fnc GetDir(EE a0, EE a1, EE a2, EE a3) \s0,s1,s2,s3,s4,s5
{
    lw s2, $40(sp)
    lw s3, $44(sp)
    s0 = a2
    s1 = a3
    call Select(a0, a1)
    if (v0 != zero)
    {
        return v0
    }

    setreg s5, :List
    addu s4, zero, zero
    if (s1 == zero)
    {
        sw zero, $0(s5)
        call Resolve(s0)
        if (v0 != zero)
        {
            return v0
        }

        setreg t0, :This
        lw t0, $0(t0)
        setreg t1, :Dir
        lw t1, :Dir.First(t1)
        sw t0, $0(s5)
        sw t1, $4(s5)
        lw t0, :Card.Root(t0)
        xor t0, t0, t1
        sltiu t0, t0, 1
        sll t0, t0, 1
        sw t0, $8(s5)                       // the root does not show "." and ".."
        setreg a0, :Pattern
        setreg a1, :Leaf
        jal :MemCopy
        addiu a2, zero, 32
    }

    setreg t0, :This
    lw t0, $0(t0)
    lw t1, $0(s5)
    beq t0, t1, :GetDir.open
    nop

    return 0

    GetDir.open:
        lw a0, $4(s5)
        call EnterDir(a0)
        if (v0 != zero)
        {
            return v0
        }

    GetDir.entry:
        slt t0, s4, s2
        beq t0, zero, :GetDir.end
        lw a0, $8(s5)

        setreg t0, :Dir
        lw t0, :Dir.Count(t0)
        slt t0, a0, t0
        beq t0, zero, :GetDir.end
        nop

        call GetEntry(a0)
        beq v0, zero, :GetDir.end
        s0 = v0

        lw t0, $8(s5)
        addiu t0, t0, 1
        sw t0, $8(s5)
        lhu t0, :Entry.Mode(s0)
        andi t0, t0, $8000
        beq t0, zero, :GetDir.entry
        setreg a0, :Name

        addiu a1, s0, :Entry.Name
        jal :MemCopy
        addiu a2, zero, 32

        setreg a0, :Pattern
        setreg a1, :Name
        call Match(a0, a1)
        beq v0, zero, :GetDir.entry
        lw t0, $8(s5)

        slti t0, t0, 3
        beq t0, zero, :GetDir.row
        nop

        lw t0, $8(s5)                       // "." shows this folder, ".." the one above
        if (t0 == 2)
        {
            call GoUp()
        }

        setreg t0, :Dir
        lw a0, :Dir.Page(t0)
        call GetPage(a0, 0)
        s0 = v0
        lw a0, $4(s5)
        call EnterDir(a0)
        beq s0, zero, :GetDir.end
        nop

    GetDir.row:
        lw t0, $8(s0)
        lw t1, $c(s0)
        lw t2, $18(s0)
        lw t3, $1c(s0)
        sw t0, $0(s3)
        sw t1, $4(s3)
        sw t2, $8(s3)
        sw t3, $c(s3)
        lhu t0, :Entry.Mode(s0)
        lw t1, :Entry.Attribute(s0)
        lw t2, :Entry.Length(s0)
        sw t0, $14(s3)
        sw t1, $18(s3)
        sw zero, $1c(s3)
        andi t0, t0, $20
        beq t0, zero, :GetDir.size
        nop

        addu t2, zero, zero

    GetDir.size:
        sw t2, $10(s3)
        addiu a0, s3, 32
        setreg a1, :Name
        jal :MemCopy
        addiu a2, zero, 32

        addiu s3, s3, 64
        beq zero, zero, :GetDir.entry
        addiu s4, s4, 1

    GetDir.end:
        return s4
}


//==============================================================================
// Whole cards and single pages
//==============================================================================

//------------------------------------------------------------------------------
// Format(port, slot): what files held stays where it was, but nothing leads there
//------------------------------------------------------------------------------
fnc Format(EE a0, EE a1) \s0,s1,s2,s3
{
    call Select(a0, a1)
    if (v0 == :Error.NoCard)
    {
        return v0
    }

    call Forget()
    setreg t0, :This
    lw s0, $0(t0)

    for (s1 = 0; s1 < 16; s1 += 1)          // page 0 and the rest of its block
    {
        call GetPage(s1, 2)
        beq v0, zero, :Format.failed
        s2 = v0

        addu a0, s2, zero
        addiu a1, zero, $ff
        jal :MemSet
        addiu a2, zero, 512
    }

    call GetPage(0, 2)
    s2 = v0
    addu a0, s2, zero
    addu a1, zero, zero
    jal :MemSet
    addiu a2, zero, $180

    addu a0, s2, zero
    setreg a1, :FirstPage
    jal :MemCopy
    addiu a2, zero, $34

    lw t0, :Card.Clusters(s0)
    srl s3, t0, 8                           // clusters of the FAT
    sw t0, $30(s2)
    addiu t1, s3, 9                         // before it are 8, and one that lists them
    sw t1, $34(s2)
    addiu t2, t0, -16
    subu t2, t2, t1
    sw t2, $38(s2)
    srl t1, t0, 3
    addiu t1, t1, -1
    sw t1, $40(s2)                          // two spare blocks at the end
    addiu t1, t1, -1
    sw t1, $44(s2)
    addiu t1, zero, 8
    sw t1, $50(s2)
    addiu a0, s2, $d0
    addiu a1, zero, $ff
    jal :MemSet
    addiu a2, zero, 128

    addiu t0, zero, $2b02                   // kind of card, what it can do
    sh t0, $150(s2)
    addiu t0, zero, 1024
    sw t0, $154(s2)
    addiu t0, zero, 256
    sw t0, $158(s2)
    addiu t0, zero, 8
    sw t0, $15c(s2)
    addiu t0, zero, -1
    sw t0, $160(s2)
    sw t0, $17c(s2)
    lw t2, $38(s2)
    addiu t0, zero, 1000
    divu t2, t0
    mflo t1
    mult t1, t0
    mflo t1
    addiu t1, t1, 1
    sw t1, $170(s2)

    for (s1 = 16; s1 < 18; s1 += 1)         // cluster 8: where the FAT is
    {
        call GetPage(s1, 2)
        beq v0, zero, :Format.failed
        addiu t0, s1, -16

        sll t0, t0, 7
        addiu t3, v0, 512
        while (v0 != t3)
        {
            addiu t1, zero, -1
            slt t2, t0, s3
            beq t2, zero, :Format.list
            nop

            addiu t1, t0, 9

            Format.list:
                sw t1, $0(v0)
                addiu v0, v0, 4
                addiu t0, t0, 1
        }
    }

    addu s1, zero, zero                     // the FAT: all free but the root

    Format.fat:
        sll t0, s3, 1
        beq s1, t0, :Format.root
        addiu a0, s1, 18

        call GetPage(a0, 2)
        beq v0, zero, :Format.failed
        s2 = v0

        call GetPage(0, 0)
        lw t4, $38(v0)
        sll t0, s1, 7
        addiu t3, s2, 512
        while (s2 != t3)
        {
            setreg t1, $7fffffff
            beq t0, zero, :Format.used
            slt t2, t0, t4

            bne t2, zero, :Format.entry
            nop

            Format.used:
                addiu t1, zero, -1

            Format.entry:
                sw t1, $0(s2)
                addiu s2, s2, 4
                addiu t0, t0, 1
        }

        beq zero, zero, :Format.fat
        addiu s1, s1, 1

    Format.root:
        call Clock()
        call GetPage(0, 0)
        lw s1, $34(v0)
        sll s1, s1, 1
        setreg a0, :Text.Dots
        addiu a0, a0, 1
        call SetLeaf(a0)
        call GetPage(s1, 2)
        beq v0, zero, :Format.failed
        nop

        call MakeEntry(v0, $8427, 2, 0)
        setreg a0, :Text.Dots
        call SetLeaf(a0)
        addiu a0, s1, 1
        call GetPage(a0, 2)
        beq v0, zero, :Format.failed
        nop

        call MakeEntry(v0, $a426, 0, 0)
        call Sync()
        bne v0, zero, :Format.failed
        nop

        lw s1, :Card.Clusters(s0)           // the spare blocks
        srl s1, s1, 3
        addiu a0, s1, -1
        call Erase(a0)
        addiu a0, s1, -2
        call Erase(a0)

        call Learn()
        sw zero, :Card.News(s0)
        return v0

    Format.failed:
        call Forget()
        return :Error.Card
}

FirstPage:
    hexcode $796e6f53                       // "Sony PS2 Memory Card Format "
    hexcode $32535020
    hexcode $6d654d20
    hexcode $2079726f
    hexcode $64726143
    hexcode $726f4620
    hexcode $2074616d
    hexcode $2e322e31                       // "1.2.0.0"
    hexcode $00302e30
    hexcode 0
    hexcode $00020200                       // page size, pages in a cluster
    hexcode $ff000010                       // pages in a block
    hexcode 0


//------------------------------------------------------------------------------
fnc Unformat(EE a0, EE a1) \s0,s1
{
    call Select(a0, a1)
    if (v0 == :Error.NoCard)
    {
        return v0
    }

    call Forget()
    setreg t0, :This
    lw t0, $0(t0)
    lw s1, :Card.Clusters(t0)
    srl s1, s1, 3
    addu s0, zero, zero
    while (s0 != s1)
    {
        call Erase(s0)
        if (v0 == zero)
        {
            return :Error.Card
        }

        addiu s0, s0, 1
    }

    call Learn()
    return 0
}


//------------------------------------------------------------------------------
// Prepares This for a page that a program reads or writes itself: 0, or -1 if there is
// no such page. What is in memory goes to the card first.
//------------------------------------------------------------------------------
fnc Direct(EE a0, EE a1, EE a2) \s0                     // port, slot, page
{
    s0 = a2
    call Select(a0, a1)
    if (v0 == :Error.NoCard)
    {
        return v0
    }

    setreg t0, :This
    lw t0, $0(t0)
    lw t0, :Card.Clusters(t0)
    sll t0, t0, 1
    sltu t0, s0, t0
    if (t0 == zero)
    {
        return -1
    }

    call Sync()
    call DropBlocks()
    return 0
}


//------------------------------------------------------------------------------
fnc ReadPage(EE a0, EE a1, EE a2, EE a3) \s0,s1         // port, slot, page, buffer
{
    s0 = a2
    s1 = a3
    call Direct(a0, a1, a2)
    if (v0 != zero)
    {
        return v0
    }

    call LoadPage(s0, s1)
    if (v0 == zero)
    {
        return -2                           // more than one bit is wrong
    }

    return 0
}


//------------------------------------------------------------------------------
fnc WritePage(EE a0, EE a1, EE a2, EE a3) \s0,s1,s2     // port, slot, page, buffer, codes
{
    lw s2, $30(sp)
    s0 = a2
    s1 = a3
    call Direct(a0, a1, a2)
    if (v0 != zero)
    {
        return v0
    }

    call StorePage(s0, s1, s2)
    if (v0 == zero)
    {
        return -3
    }

    return 0
}


//------------------------------------------------------------------------------
fnc EraseBlock(EE a0, EE a1) \s0                        // port, block
{
    s0 = a1
    sll a2, a1, 4
    call Direct(a0, 0, a2)
    if (v0 != zero)
    {
        return v0
    }

    call Erase(s0)
    if (v0 == zero)
    {
        return -3
    }

    return 0
}


//------------------------------------------------------------------------------
fnc GetFat(EE a0, EE a1, EE a2, EE a3) \s0,s1           // port, slot, cluster, place
{
    s0 = a2
    s1 = a3
    call Select(a0, a1)
    if (v0 != zero)
    {
        return v0
    }

    call FatEntry(s0, 0)
    if (v0 == zero)
    {
        return :Error.Card
    }

    lw t0, $0(v0)
    sw t0, $0(s1)
    return 0
}


//------------------------------------------------------------------------------
fnc SetFat(EE a0, EE a1, EE a2, EE a3) \s0,s1           // port, slot, cluster, value
{
    s0 = a2
    s1 = a3
    call Select(a0, a1)
    if (v0 != zero)
    {
        return v0
    }

    call FatEntry(s0, 1)
    if (v0 == zero)
    {
        return :Error.Card
    }

    sw s1, $0(v0)
    setreg t0, :This
    lw t0, $0(t0)
    sw zero, :Card.Hint(t0)
    addiu t1, zero, -1
    sw t1, $58(t0)                          // Card.Walk
    call Sync()
}


//==============================================================================
// Device "mc" for ioman: the unit is the port
//==============================================================================

Device:                                     // name, type, version, description, functions
    hexcode :Text.Name
    hexcode $10000010
    hexcode 1
    hexcode :Text.Description
    hexcode :Functions

string Text.Name "mc"
string Text.Description "Memory cards"
string Text.Magic "Sony PS2 Memory Card Format "
string Text.Dots ".."

Functions:
    hexcode :Nothing                        // init
    hexcode :Nothing                        // deinit
    hexcode :Gate.DevFormat
    hexcode :Gate.DevOpen
    hexcode :Gate.DevClose
    hexcode :Gate.DevRead
    hexcode :Gate.DevWrite
    hexcode :Gate.DevSeek
    hexcode :NotThere                       // ioctl
    hexcode :Gate.DevRemove
    hexcode :Gate.DevMakeDir
    hexcode :Gate.DevRemove                 // rmdir
    hexcode :Gate.DevOpenDir
    hexcode :Gate.DevClose                  // dclose
    hexcode :Gate.DevReadDir
    hexcode :Gate.DevGetStat
    hexcode :Gate.DevSetStat
    hexcode :Gate.DevRename
    hexcode :NotThere                       // chdir
    hexcode :NotThere                       // sync
    hexcode :NotThere                       // mount
    hexcode :NotThere                       // umount
    hexcode :NotThere                       // lseek64
    hexcode :NotThere                       // devctl
    hexcode :NotThere                       // symlink
    hexcode :NotThere                       // readlink
    hexcode :NotThere                       // ioctl2

define Io.Unit          $04                 // the file as ioman knows it
define Io.Private       $0c                 // our number

NotThere:
    jr ra
    addiu v0, zero, -48


//------------------------------------------------------------------------------
// IoError(result): the same as ioman programs know it
//------------------------------------------------------------------------------
fnc IoError(EE a0)
{
    addu v0, a0, zero
    bgez v0, :IoError.end
    subu t0, zero, a0

    sltiu t1, t0, 13
    beq t1, zero, :IoError.end
    addiu v0, zero, -5

    sll t0, t0, 2
    setreg t1, :IoErrors
    addu t1, t1, t0
    lw v0, $0(t1)

    IoError.end:
        nop
}

IoErrors:
    hexcode 0
    hexcode -5
    hexcode -47                             // Error.Format
    hexcode -28                             // Error.Full
    hexcode -2                              // Error.None
    hexcode -13                             // Error.Denied
    hexcode -17                             // Error.NotEmpty
    hexcode -24                             // Error.Files
    hexcode -5                              // Error.Card
    hexcode -5
    hexcode -5
    hexcode -6
    hexcode -6                              // Error.NoCard


//------------------------------------------------------------------------------
fnc DevFormat(EE a0)
{
    lw a0, :Io.Unit(a0)
    call Format(a0, 0)
    call IoError(v0)
}


//------------------------------------------------------------------------------
// Flags: 1 read, 2 write, $200 make it new, $400 empty it if it is there
//------------------------------------------------------------------------------
fnc DevOpen(EE a0, EE a1, EE a2) \s0,s1,s2
{
    s0 = a0
    s1 = a1
    s2 = a2
    andi t0, s2, $600
    if (t0 == $400)
    {
        lw a0, :Io.Unit(s0)
        call Open(a0, 0, s1, 1)
        if (v0 < 0)
        {
            beq zero, zero, :DevOpen.end
            nop
        }

        call Close(v0)
        ori s2, s2, $200
    }

    lw a0, :Io.Unit(s0)
    andi a3, s2, $203
    call Open(a0, 0, s1, a3)
    if (v0 >= 0)
    {
        sw v0, :Io.Private(s0)
        return 0
    }

    DevOpen.end:
        call IoError(v0)
}


//------------------------------------------------------------------------------
fnc DevClose(EE a0)
{
    lw a0, :Io.Private(a0)
    call Close(a0)
    call IoError(v0)
}


//------------------------------------------------------------------------------
fnc DevRead(EE a0, EE a1, EE a2)
{
    lw a0, :Io.Private(a0)
    call Read(a0, a1, a2)
    call IoError(v0)
}


//------------------------------------------------------------------------------
fnc DevWrite(EE a0, EE a1, EE a2)
{
    lw a0, :Io.Private(a0)
    call Write(a0, a1, a2)
    call IoError(v0)
}


//------------------------------------------------------------------------------
fnc DevSeek(EE a0, EE a1, EE a2)
{
    lw a0, :Io.Private(a0)
    call Seek(a0, a1, a2)
    call IoError(v0)
}


//------------------------------------------------------------------------------
fnc DevRemove(EE a0, EE a1)
{
    addu a2, a1, zero
    lw a0, :Io.Unit(a0)
    call Delete(a0, 0, a2, 0)
    call IoError(v0)
}


//------------------------------------------------------------------------------
fnc DevMakeDir(EE a0, EE a1)
{
    addu a2, a1, zero
    lw a0, :Io.Unit(a0)
    call Open(a0, 0, a2, $40)
    call IoError(v0)
}


//------------------------------------------------------------------------------
fnc DevOpenDir(EE a0, EE a1) \s0,s1
{
    s0 = a0
    addu a2, a1, zero
    lw a0, :Io.Unit(a0)
    call Open(a0, 0, a2, 0)
    if (v0 < 0)
    {
        call IoError(v0)
        return v0
    }

    s1 = v0
    sw s1, :Io.Private(s0)
    call GetFile(s1)
    lw t0, :File.Folder(v0)
    if (t0 != zero)
    {
        return 0
    }

    call Close(s1)
    return -20                              // not a folder
}


//------------------------------------------------------------------------------
// DevReadDir(file, place): 64 bytes about an entry, then its name. Returns the length
// of the name, 0 at the end.
//------------------------------------------------------------------------------
fnc DevReadDir(EE a0, EE a1) \s0,s1,s2
{
    s1 = a1
    lw a0, :Io.Private(a0)
    call GetFile(a0)
    if (v0 < 0)
    {
        call IoError(v0)
        return v0
    }

    s0 = v0
    lw a0, :File.First(s0)
    call EnterDir(a0)
    if (v0 != zero)
    {
        call IoError(v0)
        return v0
    }

    setreg t0, :This                        // the root does not show "." and ".."
    lw t0, $0(t0)
    lw t0, :Card.Root(t0)
    lw t1, :File.First(s0)
    bne t0, t1, :DevReadDir.look
    lw t0, :File.Place(s0)

    slti t0, t0, 2
    beq t0, zero, :DevReadDir.look
    addiu t0, zero, 2

    sw t0, :File.Place(s0)

    DevReadDir.look:
        lw a0, :File.Place(s0)
        setreg t0, :Dir
        lw t0, :Dir.Count(t0)
        slt t0, a0, t0
        if (t0 == zero)
        {
            return 0
        }

        addiu t0, a0, 1
        sw t0, :File.Place(s0)
        call GetEntry(a0)
        if (v0 == zero)
        {
            return -5
        }

        s2 = v0
        lhu t0, :Entry.Mode(s2)
        andi t0, t0, $8000
        beq t0, zero, :DevReadDir.look
        nop

        call PutStat(s2, s1)
        addiu a0, s1, 64
        addiu a1, s2, :Entry.Name
        jal :MemCopy
        addiu a2, zero, 32

        sb zero, $60(s1)
        jal :StrLen
        addiu a0, s1, 64
}


//------------------------------------------------------------------------------
// PutStat(entry, place): mode, attribute, size, times made, read, changed, size (high)
//------------------------------------------------------------------------------
fnc PutStat(EE a0, EE a1)
{
    lhu t0, :Entry.Mode(a0)
    andi t1, t0, 7
    andi t2, t0, $20
    lw t3, :Entry.Length(a0)
    bne t2, zero, :PutStat.folder
    nop

    beq zero, zero, :PutStat.write
    ori t1, t1, $10                         // a file

    PutStat.folder:
        ori t1, t1, $20
        addu t3, zero, zero

    PutStat.write:
        sw t1, $0(a1)
        lw t0, :Entry.Attribute(a0)
        sw t0, $4(a1)
        sw t3, $8(a1)
        lw t0, $8(a0)                       // Entry.Created
        lw t1, $c(a0)
        sw t0, $c(a1)
        sw t1, $10(a1)
        sw zero, $14(a1)
        sw zero, $18(a1)
        lw t0, $18(a0)                      // Entry.Modified
        lw t1, $1c(a0)
        sw t0, $1c(a1)
        sw t1, $20(a1)
        sw zero, $24(a1)
}


//------------------------------------------------------------------------------
fnc DevGetStat(EE a0, EE a1, EE a2) \s0,s1              // file, name, place
{
    s0 = a1
    s1 = a2
    lw a0, :Io.Unit(a0)
    call Select(a0, 0)
    bne v0, zero, :DevGetStat.end
    nop

    call Resolve(s0)
    bne v0, zero, :DevGetStat.none
    nop

    call LeafKind()
    if (v0 != :Leaf.Name)
    {
        call ResolveDir(s0)
        bne v0, zero, :DevGetStat.none
        setreg t0, :Dir

        lw a0, :Dir.Page(t0)
        call GetPage(a0, 0)
    }
    else
    {
        call Find()
    }

    beq v0, zero, :DevGetStat.none
    nop

    call PutStat(v0, s1)
    return 0

    DevGetStat.none:
        addiu v0, zero, :Error.None

    DevGetStat.end:
        call IoError(v0)
}


//------------------------------------------------------------------------------
// DevSetStat(file, name, place, which): 1 mode, 2 attribute, 8 time made, $20 changed
//------------------------------------------------------------------------------
fnc DevSetStat(EE a0, EE a1, EE a2, EE a3)
{
    setreg t0, :Info
    lw t1, $c(a2)
    lw t2, $10(a2)
    sw t1, $0(t0)
    sw t2, $4(t0)
    lw t1, $1c(a2)
    lw t2, $20(a2)
    sw t1, $8(t0)
    sw t2, $c(t0)
    lw t1, $0(a2)
    andi t1, t1, 7
    sw t1, $14(t0)
    lw t1, $4(a2)
    sw t1, $18(t0)

    andi t1, a3, 1                          // the same as flags of SetInfo
    sll t1, t1, 2
    andi t2, a3, 2
    sll t2, t2, 2
    or t1, t1, t2
    andi t2, a3, 8
    srl t2, t2, 3
    or t1, t1, t2
    andi t2, a3, $20
    srl t2, t2, 4
    or t1, t1, t2

    lw a0, :Io.Unit(a0)
    addu a2, a1, zero
    addu a1, zero, zero
    addu a3, t0, zero
    addiu sp, sp, -$18
    jal :SetInfo
    sw t1, $10(sp)

    addiu sp, sp, $18
    call IoError(v0)
}


//------------------------------------------------------------------------------
fnc DevRename(EE a0, EE a1, EE a2) \s0,s1               // file, name, new name
{
    s0 = a0
    s1 = a1
    addu a0, a2, zero                       // only the last part of the new name counts
    addu a1, a2, zero

    DevRename.look:
        lbu t0, $0(a0)
        beq t0, zero, :DevRename.set
        addiu a0, a0, 1

        addiu t1, zero, $2f
        bne t0, t1, :DevRename.look
        nop

        beq zero, zero, :DevRename.look
        addu a1, a0, zero

    DevRename.set:
        setreg a0, :Info
        addiu a0, a0, 32
        jal :StrNcpy
        addiu a2, zero, 32

        lw a0, :Io.Unit(s0)
        addu a1, zero, zero
        addu a2, s1, zero
        setreg a3, :Info
        addiu sp, sp, -$18
        addiu t0, zero, $10
        jal :SetInfo
        sw t0, $10(sp)

        addiu sp, sp, $18
        call IoError(v0)
}


//==============================================================================
// Data
//==============================================================================

memalign 16
Out:                                        // 7 commands of 144 bytes
    addradd 1004

In:
    addradd 1004

Td:                                         // a transfer for sio2man
    hexcode 0
    hexcode $ff020405
    hexcode $ff020405
    hexcode $ff020405
    hexcode $ff020405
    hexcode $0005ffff
    hexcode $0005ffff
    hexcode $0005ffff
    hexcode $0005ffff
    hexcode 0                               // $24
    addradd 60                              // $28 the queue
    hexcode 0                               // $68
    hexcode 0
    hexcode 0
    hexcode 0
    hexcode 0
    hexcode :Out                            // $7c DMA: from, words for a command, how many
    hexcode $24
    hexcode 0
    hexcode :In                             // $88 the same for the answers
    hexcode $24
    hexcode 0
    hexcode 0                               // $94 commands so far

Lock:                                       // semaphore
    hexcode 0

This:                                       // the card that is worked on
    hexcode 0

Age:
    hexcode 0

State:
    hexcode 0

Dir:                                        // first cluster, page of its entry, entries
    addradd 8

Found:                                      // page, index, index of the first free entry
    addradd 8

Leaf:                                       // last part of a path
    addradd 32

Name:
    addradd 32

Pattern:
    addradd 32

List:                                       // card, folder, next index
    addradd 8

Time:
    addradd 4

Bcd:
    addradd 12

Codes:                                      // 16 for a page; 3 more in the last 4
    addradd 12

Info:
    addradd 60

CdLibrary:                                  // what QueryLibrary needs
    hexcode $41e00000
    hexcode 0
    hexcode 0
    hexcode $64766463                       // "cdvdman"
    hexcode $006e616d

Table:
    addradd 252

Path:
    addradd 252

Cards:                                      // 2 * Card.Size
    addradd 220

Files:                                      // Files.Count * File.Bytes
    addradd 152

Blocks:                                     // Blocks.Count * Block.Bytes
    addradd 140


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

MemCompare:
    hexcode $03e00008
    hexcode $2400000b

MemCopy:
    hexcode $03e00008
    hexcode $2400000c

MemSet:
    hexcode $03e00008
    hexcode $2400000e

StrLen:
    hexcode $03e00008
    hexcode $2400001b

StrNcmp:
    hexcode $03e00008
    hexcode $2400001d

StrNcpy:
    hexcode $03e00008
    hexcode $2400001e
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

DelDrv:
    hexcode $03e00008
    hexcode $24000015
    hexcode 0
    hexcode 0

    hexcode $41e00000
    hexcode 0
    hexcode $00000101
    hexcode $326f6973                       // "sio2man"
    hexcode $006e616d

TakePort:
    hexcode $03e00008
    hexcode $24000018

PortTransfer:
    hexcode $03e00008
    hexcode $24000019
    hexcode 0
    hexcode 0

    hexcode $41e00000
    hexcode 0
    hexcode $00000101
    hexcode $72636573                       // "secrman"
    hexcode $006e616d

AuthCard:
    hexcode $03e00008
    hexcode $24000006
    hexcode 0
    hexcode 0
