/*******************************************************************************
 MCMAN - memory cards: library "mcman" 1.1 and device "mc", one card in each port

 This file has what differs from XMCMAN. All the rest is in McmanCommon.cds.
 ******************************************************************************/

ModuleId:
    hexcode :ModuleId.name
    hexcode $00000101

string ModuleId.name "mcman"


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


//==============================================================================
// What differs from XMCMAN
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


Cards:                                      // 2 * Card.Size
    addradd 220
