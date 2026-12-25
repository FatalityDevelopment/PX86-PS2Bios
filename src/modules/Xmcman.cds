/*******************************************************************************
 XMCMAN - memory cards: library "mcman" 2.3 and device "mc", up to four cards in each
 port through a multitap

 This file has what differs from MCMAN. All the rest is in McmanCommon.cds. The
 device has the cards in slot 0 of each port, as with MCMAN.
 ******************************************************************************/

ModuleId:
    hexcode :ModuleId.name
    hexcode $00000206

string ModuleId.name "mcman"


//------------------------------------------------------------------------------
define Sio.Release      26                  // sio2man 1.2: gives the port back
define Sio.ChangeSlot   55                  // chooses slots of the multitaps
define Sio.Count        60                  // functions of sio2man 1.2, with the end of its table

define Wanted.Good      $10                 // four slots, then four results

define Handle.Cluster   $00                 // a cluster in memory, as programs know it
define Handle.Data      $04
define Handle.Slot      $08                 // 2 bytes
define Handle.Write     $0a                 // 1 byte: the program changed it
define Handle.Port      $0b                 // 1 byte
define Handle.Read      $0c                 // 1 byte


//------------------------------------------------------------------------------
Library:
    hexcode $41c00000
    hexcode 0
    hexcode $00000203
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
    hexcode :Nothing                        // 24 replace a bad block: there are no spare ones in use
    hexcode :Gate.CloseAll                  // 25
    hexcode :Nothing                        // 26
    hexcode :Nothing                        // 27
    hexcode :Nothing                        // 28
    hexcode :NoPs1                          // 29 PlayStation 1: read a page
    hexcode :NoPs1                          // 30 PlayStation 1: write a page
    hexcode :Nothing                        // 31
    hexcode :Nothing                        // 32
    hexcode :Nothing                        // 33
    hexcode :Nothing                        // 34
    hexcode :Nothing                        // 35
    hexcode :Gate.Unformat                  // 36
    hexcode :Nothing                        // 37 only returns
    hexcode :Gate.FreeClusters              // 38
    hexcode :Gate.GetType                   // 39
    hexcode :Nothing                        // 40 PlayStation 1: a flag
    hexcode :Nothing                        // 41
    hexcode :GetModule                      // 42
    hexcode :Gate.GetSpec                   // 43
    hexcode :Gate.GetFat                    // 44
    hexcode :Gate.CheckBlock                // 45
    hexcode :Gate.SetFat                    // 46
    hexcode :Gate.ReadDirEntry              // 47
    hexcode :WriteFlagOff                   // 48
    hexcode :Gate.CreateEntries             // 49
    hexcode :Gate.ReadCluster               // 50
    hexcode :Gate.FlushCache                // 51
    hexcode :Gate.SetEntryState             // 52
    hexcode :Nothing                        // 53
    hexcode 0


//==============================================================================
// Port and cards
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

    call TakeFlags()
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


Gate.CheckBlock:
    setreg t8, :CheckBlock
    beq zero, zero, :Gate
    nop

Gate.ReadDirEntry:
    setreg t8, :ReadDirEntry
    beq zero, zero, :Gate
    nop

Gate.CreateEntries:
    setreg t8, :CreateEntries
    beq zero, zero, :Gate
    nop

Gate.ReadCluster:
    setreg t8, :ReadCluster
    beq zero, zero, :Gate
    nop

Gate.FlushCache:
    setreg t8, :FlushCache
    beq zero, zero, :Gate
    nop

Gate.SetEntryState:
    setreg t8, :SetEntryState
    beq zero, zero, :Gate
    nop


//------------------------------------------------------------------------------
// The functions of sio2man: where they are and how many. The older sio2man ends before
// those for the multitap.
//------------------------------------------------------------------------------
fnc FindSio(void) \s0
{
    setreg s0, :Sio
    lw t0, $0(s0)
    if (t0 == zero)
    {
        setreg a0, :SioLibrary
        jal :QueryLibrary
        nop

        sw v0, $0(s0)
        addu t1, zero, zero

        FindSio.next:
            lw t0, $0(v0)
            addiu v0, v0, 4
            bne t0, zero, :FindSio.next
            addiu t1, t1, 1

        sw t1, $4(s0)                       // with the end
    }
}


//------------------------------------------------------------------------------
// Sends the commands; 1 if there is a card. A slot that cannot be chosen has none.
//------------------------------------------------------------------------------
fnc Send(void) \s0,s1,s2
{
    setreg t0, :Td
    lw t1, $94(t0)
    sw t1, $84(t0)
    sw t1, $90(t0)

    setreg s0, :This
    lw s0, $0(s0)
    lw s1, :Card.Slot(s0)
    setreg t0, :Sio
    lw t0, $4(t0)
    slti s2, t0, :Sio.Count                 // 1: no slots
    beq s2, zero, :Send.take
    nop

    if (s1 != zero)
    {
        return 0
    }

    Send.take:
        jal :TakePort
        nop

        bne s2, zero, :Send.transfer
        nop

        setreg a0, :Wanted
        addiu t0, zero, -1                  // the other ports stay
        addiu t1, a0, :Wanted.Good
        addu t2, a0, zero
        while (t2 != t1)
        {
            sw t0, $0(t2)
            sw zero, :Wanted.Good(t2)
            addiu t2, t2, 4
        }

        lw t0, :Card.Port(s0)
        sll t0, t0, 2
        addu t0, t0, a0
        sw s1, $0(t0)
        setreg t1, :Sio
        lw t1, $0(t1)
        lw t9, $dc(t1)                      // Sio.ChangeSlot * 4
        jalr t9
        nop

        beq s1, zero, :Send.transfer
        lw t0, :Card.Port(s0)

        sll t0, t0, 2
        setreg t1, :Wanted
        addu t0, t0, t1
        lw t0, :Wanted.Good(t0)
        beq t0, zero, :Send.release
        addu s1, zero, zero

    Send.transfer:
        setreg a0, :Td
        jal :PortTransfer
        nop

        setreg t0, :Td
        lw t0, $0(t0)
        andi t0, t0, $f000
        xori t0, t0, $1000
        sltiu s1, t0, 1

    Send.release:
        setreg t1, :Sio
        lw t0, $4(t1)
        slti t0, t0, 28                     // Sio.Release and the end
        bne t0, zero, :Send.end
        lw t1, $0(t1)

        lw t9, $68(t1)                      // Sio.Release * 4
        jalr t9
        nop

    Send.end:
        return s1
}


//------------------------------------------------------------------------------
// Select(port, slot): makes it the card for the functions below. 0, Error.Format or
// Error.NoCard.
//------------------------------------------------------------------------------
fnc Select(EE a0, EE a1) \s0
{
    sltiu t0, a0, 2
    beq t0, zero, :Select.none
    sltiu t0, a1, 4

    beq t0, zero, :Select.none
    sll t0, a0, 2

    addu t0, t0, a1
    addiu t1, zero, :Card.Size
    mult t0, t1
    mflo t0
    setreg s0, :Cards
    addu s0, s0, t0
    addiu t0, a0, 2
    sw t0, :Card.Port(s0)
    sw a1, :Card.Slot(s0)
    setreg t0, :This
    sw s0, $0(t0)
    call FindSio()
    call Identify()
    return v0

    Select.none:
        return :Error.NoCard
}


//==============================================================================
// Blocks and clusters
//==============================================================================

//------------------------------------------------------------------------------
fnc EraseBlock(EE a0, EE a1, EE a2) \s0                 // port, slot, block
{
    s0 = a2
    sll a2, a2, 4
    call Direct(a0, a1, a2)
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
// 0 if all pages of a block can be read, -1 if there is no such block
//------------------------------------------------------------------------------
fnc CheckBlock(EE a0, EE a1, EE a2) \s0,s1              // port, slot, block
{
    sll s0, a2, 4
    call Direct(a0, a1, s0)
    if (v0 != zero)
    {
        return v0
    }

    for (s1 = 0; s1 < 16; s1 += 1)
    {
        addu a0, s0, s1
        call GetPage(a0, 0)
        if (v0 == zero)
        {
            return :Error.Card
        }
    }

    return 0
}


//------------------------------------------------------------------------------
NoPs1:                                      // PlayStation 1 cards count as no card
    jr ra
    addiu v0, zero, :Error.NoCard


//------------------------------------------------------------------------------
// ReadCluster(port, slot, cluster of the card, place for the address of its handle).
// The program may change the data; if it sets Handle.Write, that goes to the card with
// the next call that writes. Both are good for the next few calls.
//------------------------------------------------------------------------------
fnc ReadCluster(EE a0, EE a1, EE a2, EE a3) \s0,s1,s2,s3
{
    s0 = a2
    s1 = a3
    call Select(a0, a1)
    if (v0 == :Error.NoCard)
    {
        return v0
    }

    setreg s2, :This
    lw s2, $0(s2)
    lw t0, :Card.Clusters(s2)
    sltu t0, s0, t0
    if (t0 == zero)
    {
        return -1
    }

    sll a0, s0, 1
    addiu a0, a0, 1
    call GetPage(a0, 0)
    beq v0, zero, :ReadCluster.failed
    sll a0, s0, 1

    call GetPage(a0, 0)
    beq v0, zero, :ReadCluster.failed
    s3 = v0

    setreg t0, :Blocks                      // the block that has it
    setreg t1, :Handles
    srl t2, s0, 3

    ReadCluster.look:
        lw t3, :Block.Card(t0)
        bne t3, s2, :ReadCluster.next
        lw t3, :Block.Number(t0)

        beq t3, t2, :ReadCluster.found
        andi t2, s0, 7

        srl t2, s0, 3

    ReadCluster.next:
        addiu t0, t0, :Block.Bytes
        beq zero, zero, :ReadCluster.look
        addiu t1, t1, $80                   // 8 handles for each block

    ReadCluster.found:
        sll t2, t2, 4
        addu t1, t1, t2
        lw t2, :Card.Slot(s2)
        lw t3, :Card.Port(s2)
        addiu t3, t3, -2
        sw s0, :Handle.Cluster(t1)
        sw s3, :Handle.Data(t1)
        sh t2, :Handle.Slot(t1)
        sb zero, :Handle.Write(t1)
        sb t3, :Handle.Port(t1)
        sb zero, :Handle.Read(t1)
        setreg t0, :First
        sw t1, $0(t0)
        sw t1, $0(s1)
        return 0

    ReadCluster.failed:
        return :Error.Card
}


//------------------------------------------------------------------------------
// The last handle that ReadCluster gave: its cluster is not to be written
//------------------------------------------------------------------------------
WriteFlagOff:
    setreg t0, :First
    lw t0, $0(t0)
    beq t0, zero, :WriteFlagOff.end
    nop

    sb zero, :Handle.Write(t0)

    WriteFlagOff.end:
        jr ra
        nop


//------------------------------------------------------------------------------
// Before every call: the blocks of clusters that a program changed are to be written.
// A handle whose block is not there any more does not count.
//------------------------------------------------------------------------------
fnc TakeFlags(void)
{
    setreg t0, :Handles
    setreg t1, :Blocks
    addiu t2, t1, $90                       // Blocks.Count * Block.Bytes

    TakeFlags.block:
        addiu t3, t0, $80

    TakeFlags.handle:
        lbu t4, :Handle.Write(t0)
        beq t4, zero, :TakeFlags.next
        sb zero, :Handle.Write(t0)

        lw t4, :Handle.Cluster(t0)
        lw t5, :Block.Number(t1)
        srl t4, t4, 3
        bne t4, t5, :TakeFlags.next
        lw t6, :Block.Card(t1)

        beq t6, zero, :TakeFlags.next
        lbu t4, :Handle.Port(t0)

        lw t5, :Card.Port(t6)
        addiu t4, t4, 2
        bne t4, t5, :TakeFlags.next
        lhu t4, :Handle.Slot(t0)

        lw t5, :Card.Slot(t6)
        bne t4, t5, :TakeFlags.next
        addiu t4, zero, 1

        sw t4, :Block.Dirty(t1)

    TakeFlags.next:
        addiu t0, t0, 16
        bne t0, t3, :TakeFlags.handle
        nop

        addiu t1, t1, :Block.Bytes
        bne t1, t2, :TakeFlags.block
        nop
}


//------------------------------------------------------------------------------
fnc FlushCache(EE a0, EE a1)                            // port, slot
{
    call Select(a0, a1)
    if (v0 == :Error.NoCard)
    {
        return v0
    }

    call Sync()
}


//==============================================================================
// Entries of folders by their place. A folder is given by its first cluster, counted
// as the FAT does.
//==============================================================================

//------------------------------------------------------------------------------
// ReadDirEntry(port, slot, folder, index, place for the address of the entry)
//------------------------------------------------------------------------------
fnc ReadDirEntry(EE a0, EE a1, EE a2, EE a3) \s0,s1,s2
{
    lw s2, $30(sp)
    s0 = a2
    s1 = a3
    call Select(a0, a1)
    if (v0 != zero)
    {
        return v0
    }

    call EntryPage(s0, s1)
    if (v0 == zero)
    {
        return :Error.None
    }

    call GetPage(v0, 0)
    if (v0 == zero)
    {
        return :Error.Card
    }

    sw v0, $0(s2)
    return 0
}


//------------------------------------------------------------------------------
// CreateEntries(port, slot, folder above, index there, cluster, time): writes "." and
// ".." of a new folder into its first cluster
//------------------------------------------------------------------------------
fnc CreateEntries(EE a0, EE a1, EE a2, EE a3) \s0,s1,s2,s3
{
    lw s2, $38(sp)
    lw s3, $3c(sp)
    s0 = a2
    s1 = a3
    call Select(a0, a1)
    if (v0 != zero)
    {
        return v0
    }

    setreg t0, :This
    lw t0, $0(t0)
    lw t0, :Card.End(t0)
    sltu t0, s2, t0
    if (t0 == zero)
    {
        return :Error.None
    }

    call Clock()
    if (s3 != zero)
    {
        setreg a0, :Time
        addu a1, s3, zero
        jal :MemCopy
        addiu a2, zero, 8
    }

    call ClusterPage(s2)
    s2 = v0
    setreg a0, :Text.Dots
    addiu a0, a0, 1
    call SetLeaf(a0)
    call GetPage(s2, 2)
    beq v0, zero, :CreateEntries.failed
    s3 = v0

    call MakeEntry(s3, $8427, 0, s0)
    sw s1, :Entry.Index(s3)

    setreg a0, :Text.Dots
    call SetLeaf(a0)
    addiu a0, s2, 1
    call GetPage(a0, 2)
    beq v0, zero, :CreateEntries.failed
    s3 = v0

    call MakeEntry(s3, $8427, 0, 0)
    sw zero, $8(s3)                         // without a time
    sw zero, $c(s3)
    sw zero, $18(s3)
    sw zero, $1c(s3)
    call Sync()
    return v0

    CreateEntries.failed:
        return :Error.Card
}


//------------------------------------------------------------------------------
// SetEntryState(port, slot, folder, index, flags): 0 deletes a file, 1 brings it back,
// as the flags of Delete. Its name and whether it may be deleted do not matter.
//------------------------------------------------------------------------------
fnc SetEntryState(EE a0, EE a1, EE a2, EE a3) \s0,s1,s2
{
    lw s2, $30(sp)
    s0 = a2
    s1 = a3
    call Select(a0, a1)
    if (v0 != zero)
    {
        return v0
    }

    slti t0, s1, 2                          // "." and ".." stay
    if (t0 != zero)
    {
        return :Error.Denied
    }

    call EnterDir(s0)
    if (v0 != zero)
    {
        return v0
    }

    setreg t0, :Dir
    lw t0, :Dir.Count(t0)
    slt t0, s1, t0
    beq t0, zero, :SetEntryState.none
    nop

    call GetEntry(s1)
    beq v0, zero, :SetEntryState.none
    lhu t0, :Entry.Mode(v0)

    srl t0, t0, 15
    sltu t1, zero, s2
    if (t0 == t1)
    {
        return 0                            // it is so already
    }

    if (s2 != zero)
    {
        call Revive(v0)
        return v0
    }

    setreg t0, :Found
    lw a0, $0(t0)
    call InUse(a0, $200)
    if (v0 != zero)
    {
        return :Error.Denied
    }

    setreg t0, :Found
    lw a0, $0(t0)
    call GetPage(a0, 1)
    beq v0, zero, :SetEntryState.none
    lw t0, :Entry.Mode(v0)

    setreg t1, $ffff7fff
    and t0, t0, t1
    sw t0, :Entry.Mode(v0)
    lw a0, :Entry.Cluster(v0)
    call FreeChain(a0)
    call Sync()
    return v0

    SetEntryState.none:
        return :Error.None
}


//==============================================================================
// Data
//==============================================================================

Sio:                                        // functions of sio2man, how many
    addradd 4

Wanted:                                     // slots
    addradd 28

First:                                      // the last handle
    hexcode 0

SioLibrary:                                 // what QueryLibrary needs
    hexcode $41e00000
    hexcode 0
    hexcode $00000101
    hexcode $326f6973                       // "sio2man"
    hexcode $006e616d

Cards:                                      // 8 * Card.Size
    addradd 892

Handles:                                    // Blocks.Count * 8 of 16 bytes
    addradd 764
