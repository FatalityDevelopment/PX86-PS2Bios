/*******************************************************************************
 MCSERV - memory cards for the EE, on top of MCMAN

 This file has what differs from XMCSERV. All the rest is in McservCommon.cds.
 ******************************************************************************/

ModuleId:
    hexcode :ModuleId.name
    hexcode $00000101

string ModuleId.name "mcserv"


//------------------------------------------------------------------------------
DoInit:                                     // the answer has the versions behind the result
    setreg t0, :Result
    addiu t1, zero, $205
    addiu t2, zero, $206
    sw t1, $4(t0)
    sw t2, $8(t0)
    jr ra
    addu v0, zero, zero


//------------------------------------------------------------------------------
DoCheck:                                    // a block: mcman 1.1 cannot
    jr ra
    addu v0, zero, zero


//------------------------------------------------------------------------------
DoErase:                                    // a block
    lw a1, :Desc.Offset(a0)
    addu a2, zero, zero
    addu a3, zero, zero
    j :EraseBlock
    lw a0, :Desc.Port(a0)


//==============================================================================
// Import
//==============================================================================

    hexcode $41e00000
    hexcode 0
    hexcode $00000101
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
    hexcode 0
    hexcode 0
