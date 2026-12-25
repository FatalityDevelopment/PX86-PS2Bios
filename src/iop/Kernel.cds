/*******************************************************************************
 IOP kernel - vectors, contexts and startup

 A saved context is $98 bytes. Its layout is part of the interface with thread
 managers, which build contexts for new threads:
   $00 flags  $04 at  $08 v0 ... $3c t7  $40 s0 ... $5c s7  $60 t8  $64 t9
   $70 gp  $74 sp  $78 fp  $7c ra  $80 hi  $84 lo  $88 status  $8c pc  $90 interrupt enable
 ******************************************************************************/


//==============================================================================
// Vectors
//==============================================================================

address $00000080

j :Exception
nop


//==============================================================================
// Startup
//==============================================================================

address $00000400

KernelStart:                                // a0 = restart command, or 0 after power on
    setreg sp, 40960                        // $a000
    s0 = a0
    addiu t0, zero, $5000
    setreg t1, 40960

    KernelStart.clear:
        addiu t0, t0, 4
        bne t0, t1, :KernelStart.clear
        sw zero, -$4(t0)

    lui t0, $bf80
    sw zero, $1074(t0)                      // all interrupts masked
    sw zero, $1070(t0)
    sw zero, $1078(t0)
    sw zero, $10f4(t0)
    sw zero, $1574(t0)

    setreg t1, $07777777                    // DMA priorities, channels off
    sw t1, $10f0(t0)
    sw t1, $1570(t0)
    sw t1, $15f0(t0)
    addiu t1, zero, 1
    sw t1, $1578(t0)

    addiu t1, zero, 7

    KernelStart.channels:                   // what the modules before a restart left running
        sw zero, $1088(t0)
        sw zero, $1508(t0)
        addiu t1, t1, -1
        bne t1, zero, :KernelStart.channels
        addiu t0, t0, $10

    lui t0, $bf80
    sw zero, $1104(t0)                      // timers
    sw zero, $1114(t0)
    sw zero, $1124(t0)
    sw zero, $1484(t0)
    sw zero, $1494(t0)
    sw zero, $14a4(t0)
    sw zero, $1604(t0)                      // USB: it writes to memory by itself
    addiu t2, zero, $401                    // interrupts on in the processor, held by $1078
    mtc0 t2, status
    addiu t0, zero, 1
    sw t0, :V.Booting(zero)

    call Print(:Text.Banner)
    call InitMemory()
    call InitLibraries()
    call InitVblank()
    if (s0 == zero)
    {
        call InitNvm()
        call EeSettings(:V.EeSettings)
        goto :KernelStart.modules           // without a command: only modules from ROM
    }

    addiu t0, zero, :V.Command
    addiu t1, t0, 79

    KernelStart.command:
        lbu t2, $0(s0)
        addiu s0, s0, 1
        sb t2, $0(t0)
        beq t2, zero, :KernelStart.commanded
        addiu t0, t0, 1

        bne t0, t1, :KernelStart.command
        nop

    KernelStart.commanded:
        call Print(:Text.Restart)
        call Print(:V.Command)
        call Print(:Text.Newline)
        addiu t0, zero, :V.Command
        lw t0, $4(t0)
        if (t0 == $5349443a)                // "rom0:DISC": back to the service
        {
            call DiscService()              // does not come back: it ends in a restart
        }

    KernelStart.modules:
        call BootModules()

    s0 = v0
    call RunCallbacks()
    if (s0 == zero)
    {
        call DiscService()                  // the EE cannot send commands: stay available to the loader
    }

    call QueryLibrary(:EesyncTable)
    if (v0 == zero)                         // no EESYNC has told the EE that the IOP is up
    {
        setreg t0, $bd000030
        setreg t1, $00040000
        sw t1, $0(t0)
    }

    call IntOn(1)


//------------------------------------------------------------------------------
Idle:
    beq zero, zero, :Idle
    nop

EesyncTable:                                // library name for QueryLibrary
    hexcode $41e00000
    hexcode 0
    hexcode $00000101
    hexcode $79736565
    hexcode $0000636e

string Text.Banner "PX86 IOP kernel\n"
string Text.Restart "IOP kernel: "


//==============================================================================
// Fixed places. Programs on the EE find the IOP's libraries by reading $800 to
// $4800: $800 is the first module record, the second one is loadcore's. The table
// of loadcore lies within the last $200 bytes of its text, its first word leads to
// the table of sysmem at $830, and its function 3 starts with the two instructions
// that load the address of loadcore's data.
//==============================================================================

address $00000800

Module.sysmem:                              // module record
    hexcode :Module.loadcore
    hexcode :Text.sysmem
    hexcode $00030103                       // version 1.3, stays
    hexcode 1                               // number: searches through the records end at 0
    hexcode :KernelStart
    hexcode 0
    hexcode $400                            // text: the kernel up to here
    hexcode $400
    hexcode 0
    hexcode 0

address $00000830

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

Module.loadcore:                            // module record; the loaded modules follow
    hexcode 0
    hexcode :Text.loadcore
    hexcode $00030103                       // version 1.3, stays
    hexcode 2                               // number; loaded modules go on from here
    hexcode :KernelStart
    hexcode 0
    hexcode $800                            // text: up to the end of the tables
    hexcode $110
    hexcode 0
    hexcode 0

address $00000940                           // V.Core to V.ModuleIndex

hexcode 0
hexcode 0
hexcode 0
hexcode 0
hexcode :Module.sysmem                      // V.ModuleList
hexcode 2                                   // V.ModuleCount
hexcode 2                                   // V.ModuleIndex: the last number given
hexcode 0

string Text.sysmem "System_Memory_Manager"
string Text.loadcore "Module_Manager"


//==============================================================================
// Exceptions
//==============================================================================

Exception:
    mfc0 k0, cause
    andi k0, k0, $7c
    lw k0, :V.Exceptions(k0)                // never set for interrupts and system calls
    bne k0, zero, :Exception.installed
    addiu k0, sp, -$b8                      // the context goes on the interrupted stack

    sw at, $4(k0)
    sw v0, $8(k0)
    sw v1, $c(k0)
    sw a0, $10(k0)
    sw a1, $14(k0)
    sw a2, $18(k0)
    sw a3, $1c(k0)
    sw t0, $20(k0)
    sw t1, $24(k0)
    sw t2, $28(k0)
    sw t3, $2c(k0)
    sw t4, $30(k0)
    sw t5, $34(k0)
    sw t6, $38(k0)
    sw t7, $3c(k0)
    sw s0, $40(k0)
    sw s1, $44(k0)
    sw s2, $48(k0)
    sw s3, $4c(k0)
    sw s4, $50(k0)
    sw s5, $54(k0)
    sw s6, $58(k0)
    sw s7, $5c(k0)
    sw t8, $60(k0)
    sw t9, $64(k0)
    sw gp, $70(k0)
    sw sp, $74(k0)
    sw fp, $78(k0)
    sw ra, $7c(k0)

    mfhi t0
    mflo t1
    mfc0 t2, status
    mfc0 t3, epc

    sw t0, $80(k0)
    sw t1, $84(k0)
    sw t2, $88(k0)
    sw t3, $8c(k0)

    lui t4, $bf80
    lw t4, $1078(t4)                        // reading also turns interrupts off
    sw t4, $90(k0)
    addiu t0, zero, -2                      // flags: everything is saved
    sw t0, $0(k0)
    addu s0, k0, zero
    lw t0, :V.Nest(zero)
    bne t0, zero, :Exception.enter          // nested: stay below the context
    addu sp, k0, zero

    setreg sp, 36864                        // first level: change to the interrupt stack

    Exception.enter:
        addiu sp, sp, -$20
        addiu t0, t0, 1
        sw t0, :V.Nest(zero)
        mfc0 t0, cause
        andi t0, t0, $7c
        beq t0, zero, :Exception.interrupt
        addiu t1, zero, $20

        beq t0, t1, :Exception.syscall
        lw t0, $8c(s0)

        call Print(:Text.Fault)             // nothing can handle it: report and stop
        mfc0 a0, cause
        call PrintHex(a0)
        lw a0, $8c(s0)
        call PrintHex(a0)
        mfc0 a0, badvaddr
        call PrintHex(a0)
        lw a0, $88(s0)
        call PrintHex(a0)
        call Print(:Text.Registers)
        for (s1 = 0; s1 < 128; s1 += 4)
        {
            andi t0, s1, 31
            if (t0 == zero)
            {
                call Print(:Text.Newline)
            }

            addu t0, s0, s1
            lw a0, $0(t0)
            call PrintHex(a0)
        }

        call Print(:Text.Newline)

    Exception.halt:
        beq zero, zero, :Exception.halt
        nop

string Text.Fault "IOP kernel: exception; cause, pc, address, status: "
string Text.Registers "\nregisters, 8 a line, from zero (shown as fffffffe) to ra; k0 and k1 are not kept:"
string Text.Newline "\n"

    Exception.installed:                    // library excepman: the code follows two words
        mfc0 k0, cause
        andi k0, k0, $7c
        lw k0, :V.Exceptions(k0)
        addiu k0, k0, 8
        jr k0
        nop

    Exception.interrupt:
        call DispatchInterrupts()
        lw t0, :V.Nest(zero)
        addiu t0, t0, -1
        bne t0, zero, :Exception.leave
        sw t0, :V.Nest(zero)

        lw t0, :V.Preempt(zero)             // the thread manager decides if a switch is due
        beq t0, zero, :Exception.leave
        nop

        jalr t0
        nop
        beq v0, zero, :Exception.leave
        lw t0, :V.NewContext(zero)

    Exception.switch:                       // t0 = the thread manager's switch function
        beq t0, zero, :Exception.leave
        nop

        jalr t0
        addu a0, s0, zero

        beq zero, zero, :Exception.leave
        addu s0, v0, zero

    Exception.syscall:                      // t0 = pc
        addiu t0, t0, 4
        sw t0, $8c(s0)
        lw t0, :V.Nest(zero)
        addiu t0, t0, -1
        sw t0, :V.Nest(zero)
        lw t0, $8(s0)                       // v0 = $20: switch threads
        addiu t1, zero, $20
        bne t0, t1, :Exception.leave
        lw t0, $18(s0)                      // a2 = interrupt state for when this thread goes on

        sw t0, $90(s0)
        lw t0, $10(s0)                      // a0 = the wait's result, or where the thread
        sw t0, $8(s0)                       // manager stores what the thread waits for
        beq zero, zero, :Exception.switch
        lw t0, :V.NewContext(zero)

    Exception.leave:                        // s0 = context to continue
        addu k0, s0, zero
        lw t0, $80(k0)
        lw t1, $84(k0)
        mthi t0
        mtlo t1
        lw t0, $88(k0)
        setreg t1, $fffffffe                // off until rfe brings the old bits back
        and t0, t0, t1
        mtc0 t0, status
        lw t0, $90(k0)
        lui t1, $bf80
        sw t0, $1078(t1)

        lw at, $4(k0)
        lw v0, $8(k0)
        lw v1, $c(k0)
        lw a0, $10(k0)
        lw a1, $14(k0)
        lw a2, $18(k0)
        lw a3, $1c(k0)
        lw t0, $20(k0)
        lw t1, $24(k0)
        lw t2, $28(k0)
        lw t3, $2c(k0)
        lw t4, $30(k0)
        lw t5, $34(k0)
        lw t6, $38(k0)
        lw t7, $3c(k0)
        lw s0, $40(k0)
        lw s1, $44(k0)
        lw s2, $48(k0)
        lw s3, $4c(k0)
        lw s4, $50(k0)
        lw s5, $54(k0)
        lw s6, $58(k0)
        lw s7, $5c(k0)
        lw t8, $60(k0)
        lw t9, $64(k0)
        lw gp, $70(k0)
        lw sp, $74(k0)
        lw fp, $78(k0)
        lw ra, $7c(k0)
        lw k0, $8c(k0)

        jr k0
        rfe
