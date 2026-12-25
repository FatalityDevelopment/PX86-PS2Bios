/*******************************************************************************
 EE kernel - ROM files and starting programs
 ******************************************************************************/


//==============================================================================
// First program
//==============================================================================

//------------------------------------------------------------------------------
// The first program: when both processors are ready, load OpSystem from ROM, then
// ExecPS2() it. An emulator that starts a game itself waits for this system call.
//------------------------------------------------------------------------------
StartOpSystem:
    call Print(:Text.Banner)
    call WaitForIop()
    call LoadRomElf(:Text.OpSystem)
    if (v0 == zero)
    {
        call Print(:Text.Missing)

        StartOpSystem.halt:
            beq zero, zero, :StartOpSystem.halt
            nop
    }

    daddu a0, v0, zero                      // entry
    daddu a1, zero, zero                    // gp: set by the program itself
    addiu a2, zero, 2                       // argc
    setreg a3, :OpSystemArgv
    addiu v1, zero, 7                       // ExecPS2
    syscall

OpSystemArgv:
    hexcode :Text.OpSystemPath
    hexcode :Text.PowerOn                   // only here: after a game OpSystem gets no arguments

string Text.OpSystemPath "rom0:OSDSYS"
string Text.PowerOn "PowerOn"
string Text.OpSystem "OSDSYS"
string Text.Loader "LOADER"
string Text.Banner "PX86 EE kernel\n"
string Text.Missing "OSDSYS is missing from the ROM\n"


//------------------------------------------------------------------------------
// Waits until the IOP has started its modules. By then the IOP kernel has left the
// settings from the NVM in its memory, at V.EeSettings (src/iop/Layout.cds).
//------------------------------------------------------------------------------
fnc WaitForIop(void)
{
    setreg t0, $b000f230                    // flags of the IOP

    WaitForIop.look:
        lw t1, $0(t0)
        lui t2, 4
        and t1, t1, t2
        beq t1, zero, :WaitForIop.look
        nop

    lui t0, $1c00                           // memory of the IOP
    lw t1, $5020(t0)
    lw t2, $5024(t0)
    lui t0, $8001
    sw t1, :K.OsdConfig(t0)
    sw t2, :K.OsdConfig2(t0)
}


//==============================================================================
// ROM files
//==============================================================================

//------------------------------------------------------------------------------
// Address of a file in the ROM directory, or 0; its size in v1
//------------------------------------------------------------------------------
fnc FindRomFile(EE a0)                                  // name
{
    setreg t0, $bfc00800                    // directory
    setreg t1, $bfc00000                    // where the current file starts
    while (1)
    {
        lbu t2, $0(t0)
        if (t2 == zero)
        {
            return 0
        }

        lw v1, $c(t0)                       // size
        daddu t3, zero, zero
        daddu t4, a0, zero

        FindRomFile.compare:
            lbu t4, $0(t4)
            addu t5, t0, t3
            lbu t5, $0(t5)
            bne t4, t5, :FindRomFile.next
            addiu t3, t3, 1

            beq t4, zero, :FindRomFile.found
            slti t4, t3, 10

            bne t4, zero, :FindRomFile.compare
            addu t4, a0, t3

        FindRomFile.found:
            return t1

        FindRomFile.next:
            addiu t2, v1, 15
            srl t2, t2, 4
            sll t2, t2, 4
            addu t1, t1, t2
            addiu t0, t0, $10
    }
}


//------------------------------------------------------------------------------
// Copies the segments of a ROM executable into memory. Returns its entry point, or 0.
//------------------------------------------------------------------------------
fnc LoadRomElf(EE a0) \s0,s1,s2,s3                      // name
{
    call FindRomFile(a0)
    if (v0 == zero)
    {
        return 0
    }

    s0 = v0
    lw t0, $0(s0)
    if (t0 != $464c457f)                    // "\x7fELF"
    {
        return 0
    }

    lw t0, $1c(s0)
    addu s1, s0, t0                         // program headers
    lhu s2, $2c(s0)
    while (s2 != zero)
    {
        lw t0, $0(s1)
        if (t0 == 1)
        {
            lw t1, $4(s1)
            addu a1, s0, t1
            lw a0, $8(s1)
            lw a2, $10(s1)
            lw s3, $14(s1)
            subu s3, s3, a2
            call CopyBytes(a0, a1, a2)
            while (s3 != zero)              // a0 is now the end of the copied part
            {
                sb zero, $0(a0)
                addiu a0, a0, 1
                addiu s3, s3, -1
            }
        }

        addiu s1, s1, $20
        addiu s2, s2, -1
    }

    lw v0, $18(s0)
}


//==============================================================================
// Starting programs
//==============================================================================

//------------------------------------------------------------------------------
// ExecPS2(entry, gp, argc, argv): replaces the running program. All threads,
// semaphores, handlers and alarms go away and the program starts as thread 1.
//------------------------------------------------------------------------------
fnc ExecPS2(EE a0, EE a1, EE a2, EE a3) \s0,s1          // entry, gp, argc, argv
{
    s0 = a0
    s1 = a1
    call StoreArgs(a2, a3)
    lui t0, $8001
    setreg t1, $8001c000                    // the old program's registers go nowhere
    sw t1, :K.Current(t0)
    addiu t2, zero, 1

    sw t2, :K.Resched(t0)
    sw zero, :K.Nest(t0)
    sw zero, :K.RootFunc(t0)
    sw zero, :K.VsyncFlag(t0)
    sw zero, :K.VsyncCsr(t0)
    sw zero, :K.TimerHandler(t0)
    sw zero, $0c0(t0)                       // ready bits 0 to 127; the idle thread's stays
    sw zero, $0c4(t0)
    sw zero, $0c8(t0)
    sw zero, $0cc(t0)

    addiu t1, t0, $100                      // ready queues 0 to 127
    addiu t2, t0, $500
    call ClearWords(t1, t2)
    lui t0, $8001
    addiu t1, t0, $600                      // handler lists
    addiu t2, t0, $680
    call ClearWords(t1, t2)
    lui t0, $8001
    addiu t1, t0, $700                      // exception handlers
    addiu t2, t0, $740
    call ClearWords(t1, t2)
    lui t0, $8001
    addiu t1, t0, $a80                      // line, SBUS and PGIF handlers, GS parameters
    addiu t2, t0, $b40
    call ClearWords(t1, t2)
    setreg t1, $80011400                    // handlers
    setreg t2, $80013000                    // and alarms
    call ClearWords(t1, t2)
    setreg t1, $80014000                    // semaphores
    setreg t2, $80018000
    call ClearWords(t1, t2)
    setreg t1, $800205b4                    // state of threads 1 to 255
    addiu t2, zero, 255

    ExecPS2.threads:
        sw zero, $0(t1)
        addiu t2, t2, -1
        bne t2, zero, :ExecPS2.threads
        addiu t1, t1, $300

    setreg t0, $b0001810                    // the old program's alarms stop
    sw zero, $0(t0)

    setreg t0, $b000f010                    // interrupt masks off, except the alarms' timer
    lw t1, $0(t0)
    xori t1, t1, $1000
    sw t1, $0(t0)
    addiu t1, zero, $1000
    sw t1, -$10(t0)

    setreg t0, $b000e010                    // and the SIF queue
    lw t1, $0(t0)
    setreg t2, $ffbf0000
    and t1, t1, t2
    sw t1, $0(t0)

    setreg a0, $80020300
    setreg a2, $01ffff00
    call InitContext(a0, s0, a2, s1)
    setreg t0, $80020300
    addiu t1, zero, 1

    sw t1, :Th.Id(t0)
    sw s0, :Th.Func(t0)
    sw s1, :Th.Gp(t0)
    sw zero, :Th.Priority(t0)
    sw zero, :Th.InitPriority(t0)
    sw zero, :Th.Wakeups(t0)

    call MakeReady(t0)
    return s0
}


//------------------------------------------------------------------------------
fnc ClearWords(EE a0, EE a1)                            // from, to
{
    ClearWords.next:
        addiu a0, a0, 4
        bne a0, a1, :ClearWords.next
        sw zero, -$4(a0)
}


//------------------------------------------------------------------------------
// Keeps the arguments in the kernel until the program calls SetupThread:
// argc, 16 offsets, 256 bytes of text. What does not fit is dropped.
//------------------------------------------------------------------------------
fnc StoreArgs(EE a0, EE a1)                             // argc, argv
{
    setreg t0, $80010900
    addiu t1, zero, $44                     // next free byte
    daddu t2, zero, zero                    // arguments stored

    StoreArgs.next:
        slt t3, t2, a0
        beq t3, zero, :StoreArgs.end
        slti t3, t2, 16

        beq t3, zero, :StoreArgs.end
        sll t3, t2, 2

        addu t4, a1, t3
        lw t4, $0(t4)
        beq t4, zero, :StoreArgs.end
        addu t5, t0, t3

        sw t1, $4(t5)

    StoreArgs.byte:
        slti t6, t1, $144
        beq t6, zero, :StoreArgs.end
        lbu t7, $0(t4)

        addu t6, t0, t1
        sb t7, $0(t6)
        addiu t1, t1, 1
        bne t7, zero, :StoreArgs.byte
        addiu t4, t4, 1

    beq zero, zero, :StoreArgs.next
    addiu t2, t2, 1

    StoreArgs.end:
        sw t2, $0(t0)
}


//------------------------------------------------------------------------------
// LoadExecPS2(path, argc, argv): runs a program from ROM. Any other path starts the
// loader (src/loader), which loads discs, with that path in front of the arguments.
// "rom0:OSDSYS" is the console's own menu, which many programs go back to by this name:
// that is OpSystem here. The loader restarts the IOP first, then starts it with ExecRom.
//------------------------------------------------------------------------------
fnc LoadExecPS2(EE a0, EE a1, EE a2) \s0,s1,s2          // path, argc, argv
{
    s0 = a0
    s1 = a1
    s2 = a2
    lwr t0, $0(a0)
    lwl t0, $3(a0)
    if (t0 == $306d6f72)                    // "rom0"
    {
        lwr t0, $5(s0)
        lwl t0, $8(s0)
        if (t0 == $5344534f)                // "OSDS"
        {
            call ExecOsd(s1, s2)
            return 0
        }

        call ExecRom(s0, s1, s2)
        if (v0 != zero)
        {
            return 0
        }
    }

    call StartLoader(s0, s1, s2)
}


//------------------------------------------------------------------------------
// Runs a program from ROM as it is there. Returns 0 if there is none of this name.
//------------------------------------------------------------------------------
fnc ExecRom(EE a0, EE a1, EE a2) \s0,s1                // path, argc, argv
{
    s0 = a1
    s1 = a2
    addiu a0, a0, 5
    call LoadRomElf(a0)
    if (v0 != zero)
    {
        daddu a0, v0, zero
        call ExecPS2(a0, 0, s0, s1)
        return 1
    }

    return 0
}


//------------------------------------------------------------------------------
fnc StartLoader(EE a0, EE a1, EE a2) \s1                // path, argc, argv
{
    call ListArgs(a0, a1, a2)
    s1 = v0
    call LoadRomElf(:Text.Loader)
    daddu a0, v0, zero
    setreg a3, $8001c400
    call ExecPS2(a0, 0, s1, a3)
}


//------------------------------------------------------------------------------
// Makes the argv at $8001c400: the path, then up to 15 arguments. Returns argc.
//------------------------------------------------------------------------------
fnc ListArgs(EE a0, EE a1, EE a2)                       // path, argc, argv
{
    setreg t0, $8001c400
    sw a0, $0(t0)
    addiu v0, zero, 1

    ListArgs.next:
        slt t1, a1, v0
        bne t1, zero, :ListArgs.end
        slti t1, v0, 16

        beq t1, zero, :ListArgs.end
        addiu t0, t0, 4

        lw t1, $0(a2)
        addiu a2, a2, 4
        addiu v0, v0, 1
        beq zero, zero, :ListArgs.next
        sw t1, $0(t0)

    ListArgs.end:
        nop
}


//------------------------------------------------------------------------------
// Exit and ExecOSD: back to OpSystem. The loader restarts the IOP before.
//------------------------------------------------------------------------------
fnc Exit(void)
{
    call StartLoader(:Text.OpSystemPath, 0, 0)
}


//------------------------------------------------------------------------------
fnc ExecOsd(EE a0, EE a1)                               // argc, argv
{
    daddu t0, a0, zero
    daddu t1, a1, zero
    call StartLoader(:Text.OpSystemPath, t0, t1)
}
