/*******************************************************************************
 SSBUSC - timing and places of the devices on the IOP's bus (library ssbusc)

 For a device without a register -1 comes back, and 0 when a value was stored.
 ******************************************************************************/

ModuleId:
    hexcode :ModuleId.name
    hexcode $00000101

string ModuleId.name "ssbusc_manager"


//==============================================================================
// Start
//==============================================================================

fnc Start(void)
{
    setreg a0, :Library
    jal :QueryLibrary
    nop

    if (v0 != zero)
    {
        return 1                            // there is one already: leave
    }

    setreg a0, :Library
    jal :RegisterLibrary
    nop

    return 0
}


//------------------------------------------------------------------------------
// Library table; an entry is found by its place, counted from 0
//------------------------------------------------------------------------------
Library:
    hexcode $41c00000
    hexcode 0
    hexcode $00000101
    hexcode $75627373                       // "ssbusc"
    hexcode $00006373
    hexcode :Nothing                        // 0
    hexcode :Nothing                        // 1
    hexcode :Nothing                        // 2
    hexcode :Nothing                        // 3
    hexcode :SetDelay                       // 4
    hexcode :GetDelay                       // 5
    hexcode :SetBaseAddress                 // 6
    hexcode :GetBaseAddress                 // 7
    hexcode :SetRecoveryTime                // 8
    hexcode :GetRecoveryTime                // 9
    hexcode :SetHoldTime                    // 10
    hexcode :GetHoldTime                    // 11
    hexcode :SetFloatTime                   // 12
    hexcode :GetFloatTime                   // 13
    hexcode :SetStrobeTime                  // 14
    hexcode :GetStrobeTime                  // 15
    hexcode :SetCommonDelay                 // 16
    hexcode :GetCommonDelay                 // 17
    hexcode 0


//------------------------------------------------------------------------------
Nothing:
    jr ra
    addu v0, zero, zero


//==============================================================================
// Registers of one device
//==============================================================================

//------------------------------------------------------------------------------
// Low halves of the addresses $bf80xxxx, 0 where a device has none
//------------------------------------------------------------------------------
Registers:
    hexcode $10001008                       // 0, base in the high half, delay in the low half
    hexcode $1400100c                       // 1 DVD ROM
    hexcode $00001010                       // 2 boot ROM
    hexcode $00000000                       // 3
    hexcode $14041014                       // 4 SPU
    hexcode $14081018                       // 5 CD/DVD
    hexcode $00000000                       // 6
    hexcode $00000000                       // 7
    hexcode $1004101c                       // 8
    hexcode $140c1414                       // 9 SPU2
    hexcode $00001418                       // 10 DEV9 I/O
    hexcode $1410141c                       // 11 DEV9 memory
    hexcode $00001420                       // 12 DEV9 controller


//------------------------------------------------------------------------------
// Find: a0 = device; t8 = address of its delay register, t9 = of its base register,
// each 0 if there is none. Keeps a0 and a1.
//------------------------------------------------------------------------------
Find:
    sltiu t0, a0, 13
    addu t8, zero, zero
    beq t0, zero, :Find.done
    addu t9, zero, zero

    sll t0, a0, 2
    setreg t1, :Registers
    addu t0, t0, t1
    lui t1, $bf80
    lhu t8, $0(t0)
    lhu t9, $2(t0)
    beq t8, zero, :Find.base
    nop

    or t8, t8, t1

    Find.base:
        beq t9, zero, :Find.done
        nop

        or t9, t9, t1

    Find.done:
        jr ra
        nop


//------------------------------------------------------------------------------
// SetDelay(device, value): timing and size of its window
//------------------------------------------------------------------------------
fnc SetDelay(EE a0, EE a1)
{
    jal :Find
    nop

    if (t8 == zero)
    {
        return -1
    }

    sw a1, $0(t8)
    return 0
}


//------------------------------------------------------------------------------
fnc GetDelay(EE a0)
{
    jal :Find
    nop

    if (t8 == zero)
    {
        return -1
    }

    lw v0, $0(t8)
}


//------------------------------------------------------------------------------
// SetBaseAddress(device, value): where its window lies
//------------------------------------------------------------------------------
fnc SetBaseAddress(EE a0, EE a1)
{
    jal :Find
    nop

    if (t9 == zero)
    {
        return -1
    }

    sw a1, $0(t9)
    return 0
}


//------------------------------------------------------------------------------
fnc GetBaseAddress(EE a0)
{
    jal :Find
    nop

    if (t9 == zero)
    {
        return -1
    }

    lw v0, $0(t9)
}


//==============================================================================
// Common delay register, $bf801020: four times of 4 bits, for all devices that use them
//==============================================================================

SetRecoveryTime:                            // a0 = 0 to 15 cycles
    beq zero, zero, :SetTime
    addu t0, zero, zero

SetHoldTime:
    beq zero, zero, :SetTime
    addiu t0, zero, 4

SetFloatTime:
    beq zero, zero, :SetTime
    addiu t0, zero, 8

SetStrobeTime:
    addiu t0, zero, 12

SetTime:                                    // t0 = its first bit; more than 4 bits are cut off
    lui t1, $bf80
    lw t2, $1020(t1)
    addiu t3, zero, 15
    sllv t3, t3, t0
    or t2, t2, t3
    xor t2, t2, t3                          // without the old time
    andi a0, a0, 15
    sllv a0, a0, t0
    or t2, t2, a0
    sw t2, $1020(t1)
    jr ra
    addu v0, zero, zero


//------------------------------------------------------------------------------
GetRecoveryTime:
    beq zero, zero, :GetTime
    addu t0, zero, zero

GetHoldTime:
    beq zero, zero, :GetTime
    addiu t0, zero, 4

GetFloatTime:
    beq zero, zero, :GetTime
    addiu t0, zero, 8

GetStrobeTime:
    addiu t0, zero, 12

GetTime:                                    // t0 = its first bit
    lui v0, $bf80
    lw v0, $1020(v0)
    srlv v0, v0, t0
    jr ra
    andi v0, v0, 15


//------------------------------------------------------------------------------
SetCommonDelay:                             // a0 = the whole register
    lui t0, $bf80
    sw a0, $1020(t0)
    jr ra
    addu v0, zero, zero


//------------------------------------------------------------------------------
GetCommonDelay:
    lui v0, $bf80
    jr ra
    lw v0, $1020(v0)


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
