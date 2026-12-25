/*******************************************************************************
 XMCSERV - memory cards for the EE, on top of XMCMAN

 This file has what differs from MCSERV. All the rest is in McservCommon.cds.
 ******************************************************************************/

ModuleId:
    hexcode :ModuleId.name
    hexcode $00000205

string ModuleId.name "mcserv"


//------------------------------------------------------------------------------
// The answer has the versions of this module and of XMCMAN behind the result; the EE
// library wants at least $205 and $206
//------------------------------------------------------------------------------
fnc DoInit(void)
{
    setreg t0, :ModuleId
    lw t1, $4(t0)
    setreg t0, :Result
    sw t1, $4(t0)
    jal :GetModule
    nop

    lhu t1, $4(v0)
    setreg t0, :Result
    sw t1, $8(t0)
    return 0
}


//------------------------------------------------------------------------------
DoCheck:                                    // a block
    lw a1, :Desc.Slot(a0)
    lw a2, :Desc.Offset(a0)
    j :CheckBlock
    lw a0, :Desc.Port(a0)


//------------------------------------------------------------------------------
fnc DoErase(EE a0)                                      // a block
{
    addiu sp, sp, -$18
    sw zero, $10(sp)
    lw a1, :Desc.Slot(a0)
    lw a2, :Desc.Offset(a0)
    addu a3, zero, zero
    jal :EraseBlock
    lw a0, :Desc.Port(a0)

    addiu sp, sp, $18
}


//==============================================================================
// Import
//==============================================================================

    hexcode $41e00000
    hexcode 0
    hexcode $00000203
    hexcode $616d636d                       // "mcman"
    hexcode $0000006e

Open:
    hexcode $03e00008
    hexcode $24000006

Close:
    hexcode $03e00008
    hexcode $24000007

Read:
    hexcode $03e00008
    hexcode $24000008

Write:
    hexcode $03e00008
    hexcode $24000009

Seek:
    hexcode $03e00008
    hexcode $2400000a

Format:
    hexcode $03e00008
    hexcode $2400000b

GetDir:
    hexcode $03e00008
    hexcode $2400000c

Delete:
    hexcode $03e00008
    hexcode $2400000d

Flush:
    hexcode $03e00008
    hexcode $2400000e

ChDir:
    hexcode $03e00008
    hexcode $2400000f

SetInfo:
    hexcode $03e00008
    hexcode $24000010

EraseBlock:
    hexcode $03e00008
    hexcode $24000011

ReadPage:
    hexcode $03e00008
    hexcode $24000012

WritePage:
    hexcode $03e00008
    hexcode $24000013

Checksum:
    hexcode $03e00008
    hexcode $24000014

Detect:
    hexcode $03e00008
    hexcode $24000015

GetFormat:
    hexcode $03e00008
    hexcode $24000016

EntSpace:
    hexcode $03e00008
    hexcode $24000017

Unformat:
    hexcode $03e00008
    hexcode $24000024

FreeClusters:
    hexcode $03e00008
    hexcode $24000026

GetType:
    hexcode $03e00008
    hexcode $24000027

GetModule:
    hexcode $03e00008
    hexcode $2400002a

CheckBlock:
    hexcode $03e00008
    hexcode $2400002d
    hexcode 0
    hexcode 0
