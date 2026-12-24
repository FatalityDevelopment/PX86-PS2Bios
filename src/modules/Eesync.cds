/*******************************************************************************
 EESYNC - tells the EE that the IOP has finished starting (library eesync, which has
 no functions)

 It registers the library, stays, and sets flag $40000 of the SIF after the last module
 started, before the threads run freely. The IOP kernel sets the flag when no EESYNC is there.
 ******************************************************************************/

ModuleId:
    hexcode :ModuleId.name
    hexcode $00000101

string ModuleId.name "SyncEE"


//------------------------------------------------------------------------------
fnc Start(void)
{
    setreg a0, :Library
    jal :QueryLibrary
    nop

    if (v0 != zero)
    {
        return 1                            // there is one already: leave
    }

    setreg a0, :Lib.sifcmd                  // the EE could not send anything yet: the kernel
    jal :QueryLibrary                       // knows what to do
    nop

    if (v0 == zero)
    {
        return 1
    }

    setreg a0, :Library
    jal :RegisterLibrary
    nop

    setreg a0, :Finished
    addiu a1, zero, 2
    jal :AddCallback
    addu a2, zero, zero

    return 0
}


//------------------------------------------------------------------------------
// Called once, when all modules are started
//------------------------------------------------------------------------------
fnc Finished(void)
{
    jal :SetSMFlag
    lui a0, 4
}


//------------------------------------------------------------------------------
Library:
    hexcode $41c00000
    hexcode 0
    hexcode $00000101
    hexcode $79736565                       // "eesync"
    hexcode $0000636e
    hexcode :Nothing                        // 0
    hexcode :Nothing                        // 1
    hexcode :Nothing                        // 2
    hexcode :Nothing                        // 3
    hexcode 0

Lib.sifcmd:                                 // version and name for QueryLibrary; no magic, or it
    hexcode 0                               // would be linked as an import table
    hexcode 0
    hexcode $00000101
    hexcode $63666973
    hexcode $0000646d


//------------------------------------------------------------------------------
Nothing:
    jr ra
    addu v0, zero, zero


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

AddCallback:
    hexcode $03e00008
    hexcode $24000014
    hexcode 0
    hexcode 0

    hexcode $41e00000
    hexcode 0
    hexcode $00000101
    hexcode $6d666973                       // "sifman"
    hexcode $00006e61

SetSMFlag:
    hexcode $03e00008
    hexcode $24000018
    hexcode 0
    hexcode 0
