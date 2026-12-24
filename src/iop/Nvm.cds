/*******************************************************************************
 IOP kernel - console ID and system settings in the NVM

 The NVM belongs to the disc controller and is reached only through its
 S-commands, as on the console. What is missing there is filled in from the
 values below when the IOP starts. An ID or settings already there are kept.
 ******************************************************************************/


//==============================================================================
// Values for an empty NVM
//==============================================================================

IlinkId:                                    // 12-34-56-78-9a-bc-de-f0
    hexcode $78563412
    hexcode $f0debc9a

//------------------------------------------------------------------------------
// Second settings block. The bytes, from the first:
//   $30  digital sound on, 4:3 screen, RGB
//   $21  version 1, English
//   $b6  $80 set up, $20 month/day/year, $10 12 hour clock, $08 would be summer
//        time, and the upper 3 bits of the time zone
//   $98  time zone: -360 minutes (GMT-6)
//   $00
//   $75  city of the time zone: 117, United States - Central
//   the last byte is the sum of the others
//------------------------------------------------------------------------------
SettingsBlock:
    hexcode $98b62130
    hexcode $00007500
    hexcode $00000000
    hexcode $14000000

RegionBlock:                                // region bit 1 (USA), then "AAengAU"
    hexcode $41410002
    hexcode $41676e65
    hexcode $00000055
    hexcode 0

SettingsRead:                               // read, area 1, 2 blocks
    hexcode $00020100

SettingsWrite:                              // write, area 1, 2 blocks
    hexcode $00020101


//==============================================================================
// Disc controller
//==============================================================================

//------------------------------------------------------------------------------
// An S-command: parameters go to $bf402017, the number to $bf402016, the answer
// comes from $bf402018. Status bits: $80 busy, $40 nothing to read.
// Returns the size of the answer; up to 16 bytes of it are stored.
//------------------------------------------------------------------------------
fnc CdCommand(EE a0, EE a1, EE a2, EE a3)               // number, parameters, count, answer
{
    setreg t0, $bf402000

    CdCommand.ready:
        lbu t1, $17(t0)
        andi t2, t1, $80
        bne t2, zero, :CdCommand.ready
        andi t2, t1, $40

        bne t2, zero, :CdCommand.send       // drop what an earlier command left
        nop

        beq zero, zero, :CdCommand.ready
        lbu t2, $18(t0)

    CdCommand.send:
        while (a2 != zero)
        {
            lbu t1, $0(a1)
            sb t1, $17(t0)
            addiu a1, a1, 1
            addiu a2, a2, -1
        }

        sb a0, $16(t0)
        addu v0, zero, zero

    CdCommand.answer:
        lbu t1, $17(t0)
        andi t2, t1, $80
        bne t2, zero, :CdCommand.answer
        andi t2, t1, $40

        bne t2, zero, :CdCommand.end
        sltiu t2, v0, 16

        lbu t1, $18(t0)
        beq t2, zero, :CdCommand.answer
        addu t3, a3, v0

        sb t1, $0(t3)
        beq zero, zero, :CdCommand.answer
        addiu v0, v0, 1

    CdCommand.end:
        return v0
}


//==============================================================================
// Setup
//==============================================================================

fnc InitNvm(void)
{
    call InitIlinkId()
    call InitSettings()
    call InitRegion()
}


//------------------------------------------------------------------------------
// Reads the ID into V.CdResult as status and 8 bytes. Returns 1 if it is blank:
// all 00 or all ff.
//------------------------------------------------------------------------------
fnc IlinkIdBlank(void)
{
    call CdCommand($12, 0, 0, :V.CdResult)
    if (v0 != 9)
    {
        return 0
    }

    addiu t0, zero, :V.CdResult
    lbu t1, $0(t0)
    if (t1 != zero)                         // the controller refused
    {
        return 0
    }

    lwr t1, $1(t0)
    lwl t1, $4(t0)
    lwr t2, $5(t0)
    lwl t2, $8(t0)
    if (t1 != t2)
    {
        return 0
    }

    addiu t1, t1, 1
    sltiu v0, t1, 2
}


//------------------------------------------------------------------------------
fnc InitIlinkId(void)
{
    call IlinkIdBlank()
    if (v0 == zero)
    {
        return 0
    }

    call CdCommand($13, :IlinkId, 8, :V.CdResult)
    call IlinkIdBlank()                     // look instead of trusting the answer
    if (v0 == zero)
    {
        call Print(:Text.IdStored)
        return 0
    }

    call Print(:Text.IdRefused)
}


//------------------------------------------------------------------------------
// The first block holds settings for PlayStation discs; it goes back unchanged
//------------------------------------------------------------------------------
fnc InitSettings(void) \s0
{
    call CdCommand($40, :SettingsRead, 3, :V.CdResult)
    call CdCommand($41, 0, 0, :V.Settings)
    call CdCommand($41, 0, 0, :V.CdResult)
    s0 = v0
    addiu t0, zero, :V.CdResult
    lb t1, $2(t0)
    slt t1, t1, zero
    if (t1 != zero)                         // already set up
    {
        s0 = 0
    }

    call CdCommand($43, 0, 0, :V.CdResult)
    if (s0 != 16)
    {
        return 0
    }

    call CdCommand($40, :SettingsWrite, 3, :V.CdResult)
    call CdCommand($42, :V.Settings, 16, :V.CdResult)
    call CdCommand($42, :SettingsBlock, 16, :V.CdResult)
    call CdCommand($43, 0, 0, :V.CdResult)
    call Print(:Text.Settings)
}


//------------------------------------------------------------------------------
// Older disc controllers do not know these two commands and answer with one byte
//------------------------------------------------------------------------------
fnc InitRegion(void)
{
    call CdCommand($36, 0, 0, :V.CdResult)
    if (v0 != 15)
    {
        return 0
    }

    addiu t0, zero, :V.CdResult
    lbu t1, $0(t0)
    lbu t2, $3(t0)
    or t1, t1, t2
    if (t1 != zero)
    {
        return 0
    }

    call CdCommand($3e, :RegionBlock, 15, :V.CdResult)
}

string Text.IdStored "NVM: iLink ID stored\n"
string Text.IdRefused "NVM: the disc controller did not store the iLink ID\n"
string Text.Settings "NVM: settings stored\n"
