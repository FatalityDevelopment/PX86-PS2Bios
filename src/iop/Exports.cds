/*******************************************************************************
 IOP kernel - library tables. An entry is found by its place, counted from 0.
 Places without a function lead to Nothing, which returns 0.
 ******************************************************************************/


//==============================================================================
// Library tables
//==============================================================================

Lib.sysmem:
    hexcode $41c00000
    hexcode 0
    hexcode $00000103
    hexcode $6d737973                       // "sysmem"
    hexcode $00006d65
    hexcode :Nothing                        // 0
    hexcode :Nothing                        // 1
    hexcode :Nothing                        // 2
    hexcode :SysmemData                     // 3
    hexcode :AllocMemory                    // 4
    hexcode :FreeMemory                     // 5
    hexcode :MemorySize                     // 6
    hexcode :MaxFreeMemory                  // 7
    hexcode :TotalFreeMemory                // 8
    hexcode :BlockAddress                   // 9
    hexcode :BlockSize                      // 10
    hexcode :Nothing                        // 11
    hexcode :Nothing                        // 12
    hexcode :Nothing                        // 13
    hexcode :Kprintf                        // 14
    hexcode :Nothing                        // 15
    hexcode 0

Lib.loadcore:
    hexcode $41c00000
    hexcode 0
    hexcode $00000103
    hexcode $64616f6c                       // "loadcore"
    hexcode $65726f63
    hexcode :Nothing                        // 0
    hexcode :Nothing                        // 1
    hexcode :Nothing                        // 2
    hexcode :LoadcoreData                   // 3
    hexcode :Nothing                        // 4
    hexcode :Nothing                        // 5
    hexcode :RegisterLibrary                // 6
    hexcode :ReleaseLibrary                 // 7
    hexcode :LinkLibraries                  // 8
    hexcode :UnlinkLibraries                // 9
    hexcode :RegisterManualLibrary          // 10
    hexcode :QueryLibrary                   // 11
    hexcode :QueryBootMode                  // 12
    hexcode :RegisterBootMode               // 13
    hexcode :LockLink                       // 14
    hexcode :UnlockLink                     // 15
    hexcode :RegisterModule                 // 16
    hexcode :ReleaseModule                  // 17
    hexcode :Nothing                        // 18
    hexcode :Nothing                        // 19
    hexcode :AddCallback                    // 20
    hexcode :Nothing                        // 21
    hexcode :ProbeExecutable                // 22
    hexcode :LoadExecutable                 // 23
    hexcode :FindModule                     // 24
    hexcode :Nothing                        // 25
    hexcode :Nothing                        // 26
    hexcode :Nothing                        // 27
    hexcode 0

Lib.intrman:
    hexcode $41c00000
    hexcode 0
    hexcode $00000102
    hexcode $72746e69                       // "intrman"
    hexcode $006e616d
    hexcode :Nothing                        // 0
    hexcode :Nothing                        // 1
    hexcode :Nothing                        // 2
    hexcode :Nothing                        // 3
    hexcode :RegisterIrq                    // 4
    hexcode :ReleaseIrq                     // 5
    hexcode :EnableIrq                      // 6
    hexcode :DisableIrq                     // 7
    hexcode :CpuDisable                     // 8
    hexcode :CpuEnable                      // 9
    hexcode :Nothing                        // 10
    hexcode :Nothing                        // 11
    hexcode :Nothing                        // 12
    hexcode :Nothing                        // 13
    hexcode :CallInKernel                   // 14
    hexcode :Nothing                        // 15
    hexcode :Nothing                        // 16
    hexcode :CpuSuspend                     // 17
    hexcode :CpuResume                      // 18
    hexcode :CpuSuspend                     // 19
    hexcode :CpuResume                      // 20
    hexcode :Nothing                        // 21
    hexcode :Nothing                        // 22
    hexcode :InInterrupt                    // 23
    hexcode :InInterrupt                    // 24
    hexcode :Nothing                        // 25
    hexcode :Nothing                        // 26
    hexcode :Nothing                        // 27
    hexcode :SetNewContext                  // 28
    hexcode :ClearNewContext                // 29
    hexcode :SetPreempt                     // 30
    hexcode :ClearPreempt                   // 31
    hexcode 0

Lib.dmacman:
    hexcode $41c00000
    hexcode 0
    hexcode $00000102
    hexcode $63616d64                       // "dmacman"
    hexcode $006e616d
    hexcode :Nothing                        // 0
    hexcode :Nothing                        // 1
    hexcode :Nothing                        // 2
    hexcode :Nothing                        // 3
    hexcode :DmaSetMadr                     // 4
    hexcode :DmaGetMadr                     // 5
    hexcode :DmaSetBcr                      // 6
    hexcode :DmaGetBcr                      // 7
    hexcode :DmaSetChcr                     // 8
    hexcode :DmaGetChcr                     // 9
    hexcode :DmaSetTadr                     // 10
    hexcode :DmaGetTadr                     // 11
    hexcode :Nothing                        // 12
    hexcode :Nothing                        // 13
    hexcode :DmaSetDpcr                     // 14
    hexcode :DmaGetDpcr                     // 15
    hexcode :DmaSetDpcr2                    // 16
    hexcode :DmaGetDpcr2                    // 17
    hexcode :DmaSetDpcr3                    // 18
    hexcode :DmaGetDpcr3                    // 19
    hexcode :DmaSetDicr                     // 20
    hexcode :DmaGetDicr                     // 21
    hexcode :DmaSetDicr2                    // 22
    hexcode :DmaGetDicr2                    // 23
    hexcode :Nothing                        // 24
    hexcode :Nothing                        // 25
    hexcode :Nothing                        // 26
    hexcode :Nothing                        // 27
    hexcode :DmaRequest                     // 28
    hexcode :Nothing                        // 29
    hexcode :Nothing                        // 30
    hexcode :Nothing                        // 31
    hexcode :DmaStart                       // 32
    hexcode :DmaPriority                    // 33
    hexcode :DmaEnable                      // 34
    hexcode :DmaDisable                     // 35
    hexcode 0

Lib.heaplib:
    hexcode $41c00000
    hexcode 0
    hexcode $00000101
    hexcode $70616568                       // "heaplib"
    hexcode $0062696c
    hexcode :Nothing                        // 0
    hexcode :Nothing                        // 1
    hexcode :Nothing                        // 2
    hexcode :Nothing                        // 3
    hexcode :CreateHeap                     // 4
    hexcode :DeleteHeap                     // 5
    hexcode :HeapAlloc                      // 6
    hexcode :HeapFree                       // 7
    hexcode :HeapFreeSize                   // 8
    hexcode 0

Lib.vblank:
    hexcode $41c00000
    hexcode 0
    hexcode $00000101
    hexcode $616c6276                       // "vblank"
    hexcode $00006b6e
    hexcode :Nothing                        // 0
    hexcode :Nothing                        // 1
    hexcode :Nothing                        // 2
    hexcode :Nothing                        // 3
    hexcode :WaitVblankStart                // 4
    hexcode :WaitVblankEnd                  // 5
    hexcode :WaitVblankStart                // 6
    hexcode :WaitVblankEnd                  // 7
    hexcode :AddVblankHandler               // 8
    hexcode :RemoveVblankHandler            // 9
    hexcode 0

Lib.secrman:
    hexcode $41c00000
    hexcode 0
    hexcode $00000104
    hexcode $72636573                       // "secrman"
    hexcode $006e616d
    hexcode :Nothing                        // 0
    hexcode :Nothing                        // 1
    hexcode :Nothing                        // 2
    hexcode :Nothing                        // 3
    hexcode :SetMcCommand                   // 4
    hexcode :SetMcDevice                    // 5
    hexcode :AuthCard                       // 6
    hexcode :Nothing                        // 7
    hexcode 0

Lib.excepman:
    hexcode $41c00000
    hexcode 0
    hexcode $00000102
    hexcode $65637865                       // "excepman"
    hexcode $6e616d70
    hexcode :Nothing                        // 0
    hexcode :Nothing                        // 1
    hexcode :Nothing                        // 2
    hexcode :ExceptionTable                 // 3
    hexcode :AddException                   // 4
    hexcode :AddPriorityException           // 5
    hexcode :AddDefaultException            // 6
    hexcode :RemoveException                // 7
    hexcode :RemoveDefaultException         // 8
    hexcode 0


//==============================================================================
// Registration
//==============================================================================

fnc InitLibraries(void)
{
    call RegisterLibrary(:Lib.sysmem)
    call RegisterLibrary(:Lib.loadcore)
    call RegisterLibrary(:Lib.excepman)
    call RegisterLibrary(:Lib.intrman)
    call RegisterLibrary(:Lib.dmacman)
    call RegisterLibrary(:Lib.heaplib)
    call RegisterLibrary(:Lib.vblank)
    call RegisterLibrary(:Lib.secrman)
}


//------------------------------------------------------------------------------
fnc Nothing(void)
{
    return 0
}
