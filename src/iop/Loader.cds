/*******************************************************************************
 IOP kernel - libraries, relocatable modules and the boot list (library loadcore)
 ******************************************************************************/


//==============================================================================
// Libraries
//==============================================================================

LoadcoreData:                               // programs on the EE read the address out of these two
    lui v0, 0
    addiu v0, v0, :V.Core
    jr ra
    nop


//------------------------------------------------------------------------------
fnc SysmemData(void)
{
    setreg v0, :V.MemFirst
}


//------------------------------------------------------------------------------
// A registered library is a list node: +0 the library registered before it, +4 the
// import tables linked to it, then version, mode, name and functions as in the file.
//------------------------------------------------------------------------------
fnc RegisterLibrary(EE a0) \s0,s1
{
    lw t0, $0(a0)
    if (t0 != $41c00000)
    {
        return -214
    }

    s0 = a0
    call FindLibrary(s0)
    if (v0 != zero)
    {
        return -212                         // there is one with this name and version already
    }

    lw t1, :V.Core(zero)
    sw t1, $0(s0)
    sw zero, $4(s0)
    sw s0, :V.Core(zero)
    lw s0, :V.Pending(zero)                 // retry the imports that wait for a library
    sw zero, :V.Pending(zero)
    while (s0 != zero)
    {
        lw s1, $4(s0)
        call LinkOne(s0)
        s0 = s1
    }

    return 0
}


//------------------------------------------------------------------------------
// Links an import table, or keeps it for later and returns 1
//------------------------------------------------------------------------------
fnc LinkOne(EE a0) \s0
{
    s0 = a0
    call FindLibrary(s0)
    if (v0 == zero)
    {
        lw t0, :V.Pending(zero)
        sw t0, $4(s0)
        sw s0, :V.Pending(zero)
        return 1
    }

    call LinkTable(s0, v0)
    return 0
}


//------------------------------------------------------------------------------
fnc RegisterManualLibrary(EE a0)
{
    call RegisterLibrary(a0)
}


//------------------------------------------------------------------------------
fnc ReleaseLibrary(EE a0)
{
    lw t0, $4(a0)
    if (t0 != zero)
    {
        return -215                         // still in use
    }

    setreg t0, :V.Core
    while (1)
    {
        lw t1, $0(t0)
        if (t1 == zero)
        {
            return -213
        }

        if (t1 == a0)
        {
            break
        }

        t0 = t1
    }

    lw t1, $0(a0)
    sw t1, $0(t0)

    setreg t1, $41c00000
    sw t1, $0(a0)
    return 0
}


//------------------------------------------------------------------------------
// Library for an import table (or any table with version and name in the same places)
//------------------------------------------------------------------------------
fnc FindLibrary(EE a0)
{
    lw t0, $c(a0)
    lw t1, $10(a0)
    lbu t2, $9(a0)                          // major version
    lw v0, :V.Core(zero)
    while (v0 != zero)
    {
        lw t3, $c(v0)
        bne t3, t0, :FindLibrary.next
        lw t4, $10(v0)

        bne t4, t1, :FindLibrary.next
        lbu t3, $9(v0)

        if (t3 == t2)
        {
            break
        }

        FindLibrary.next:
            lw v0, $0(v0)
    }
}


//------------------------------------------------------------------------------
// The function table of a library, or 0
//------------------------------------------------------------------------------
fnc QueryLibrary(EE a0)
{
    call FindLibrary(a0)
    if (v0 != zero)
    {
        addiu v0, v0, $14
    }
}


//==============================================================================
// Linking
//==============================================================================

//------------------------------------------------------------------------------
// Connects every import table between a0 and a0 + a1. Returns -200 if a library is
// missing: modload does not load the module then. While the IOP starts it stays, and the
// library may still come; until then the stubs just return.
//------------------------------------------------------------------------------
fnc LinkLibraries(EE a0, EE a1) \s0,s1,s2
{
    s0 = a0
    s2 = 0
    addu s1, a0, a1
    while (1)
    {
        sltu t0, s0, s1
        if (t0 == zero)
        {
            break
        }

        lw t0, $0(s0)
        if (t0 == $41e00000)
        {
            lw t0, $4(s0)
            lw t1, $14(s0)
            if (t1 != $03e00008)            // no functions: only a name for QueryLibrary
            {
                addiu t0, zero, 1
            }

            if (t0 == zero)
            {
                call LinkOne(s0)
                lhu t0, $a(s0)              // mode 1: this module can do without
                if (v0 != zero)
                {
                    if (t0 == zero)
                    {
                        addiu s2, zero, -200
                    }
                }
            }
        }

        addiu s0, s0, 4
    }

    return s2
}


//------------------------------------------------------------------------------
// Import table: magic, link, version, mode, name[8], then 8 byte stubs
// "jr ra / addiu zero, zero, number", which become "j function / addiu ...".
//------------------------------------------------------------------------------
fnc LinkTable(EE a0, EE a1)
{
    lw t0, $4(a1)
    sw t0, $4(a0)
    sw a0, $4(a1)
    addiu t1, a1, $14                       // functions
    addu t2, zero, zero                     // how many there are

    LinkTable.count:
        sll t3, t2, 2
        addu t3, t3, t1
        lw t3, $0(t3)
        bne t3, zero, :LinkTable.count
        addiu t2, t2, 1

    addiu t2, t2, -1
    addiu a0, a0, $14
    while (1)
    {
        lw t3, $0(a0)
        if (t3 == zero)
        {
            break
        }

        lhu t4, $4(a0)
        setreg t6, :Nothing
        sltu t5, t4, t2
        if (t5 != zero)
        {
            sll t5, t4, 2
            addu t5, t5, t1
            lw t6, $0(t5)
        }

        sll t6, t6, 4
        srl t6, t6, 6
        lui t5, $0800                       // j
        or t6, t6, t5
        sw t6, $0(a0)
        addiu a0, a0, 8
    }
}


//------------------------------------------------------------------------------
// The reverse, for a module that leaves memory. Libraries it registered and did not
// take back go too.
//------------------------------------------------------------------------------
fnc UnlinkLibraries(EE a0, EE a1) \s0
{
    addu a1, a0, a1
    addiu t0, zero, :V.Core

    UnlinkLibraries.own:
        lw t1, $0(t0)
        beq t1, zero, :UnlinkLibraries.imports
        sltu t2, t1, a0

        bne t2, zero, :UnlinkLibraries.next
        sltu t2, t1, a1

        beq t2, zero, :UnlinkLibraries.next
        lw t2, $0(t1)

        beq zero, zero, :UnlinkLibraries.own
        sw t2, $0(t0)

    UnlinkLibraries.next:
        beq zero, zero, :UnlinkLibraries.own
        addu t0, t1, zero

    UnlinkLibraries.imports:
    call UnlinkList(a0, a1, :V.Pending)
    lw s0, :V.Core(zero)
    while (s0 != zero)
    {
        addiu a2, s0, 4
        call UnlinkList(a0, a1, a2)
        lw s0, $0(s0)
    }

    return 0
}


//------------------------------------------------------------------------------
// Drops the import tables from a0 up to a1 out of the list whose head is at a2. Keeps a0 and a1.
//------------------------------------------------------------------------------
fnc UnlinkList(EE a0, EE a1, EE a2)
{
    while (1)
    {
        lw t2, $0(a2)
        if (t2 == zero)
        {
            break
        }

        sltu t3, t2, a0
        sltu t4, t2, a1
        xori t4, t4, 1
        or t3, t3, t4
        if (t3 == zero)
        {
            lw t3, $4(t2)
            sw t3, $0(a2)
        }
        else
        {
            addiu a2, t2, 4
        }
    }
}


//------------------------------------------------------------------------------
// Bit 0 of a table's mode keeps it from being linked
//------------------------------------------------------------------------------
fnc LockLink(EE a0)
{
    lhu t0, $a(a0)
    ori t0, t0, 1
    sh t0, $a(a0)
}


//------------------------------------------------------------------------------
fnc UnlockLink(EE a0)
{
    lhu t0, $a(a0)
    srl t0, t0, 1
    sll t0, t0, 1
    sh t0, $a(a0)
}


//==============================================================================
// Boot modes
//==============================================================================

fnc RegisterBootMode(EE a0)
{
    lw t0, :V.BootModeNext(zero)
    sltiu t1, t0, 16
    if (t1 == zero)
    {
        return 0
    }

    sll t1, t0, 2
    sll t2, t0, 4                           // up to 4 words each
    addiu t2, t2, :V.BootData
    sw t2, :V.BootModes(t1)
    addiu t0, t0, 1
    sw t0, :V.BootModeNext(zero)
    lbu t3, $3(a0)

    RegisterBootMode.copy:
        lw t4, $0(a0)
        sw t4, $0(t2)
        addiu a0, a0, 4
        addiu t2, t2, 4
        bgtz t3, :RegisterBootMode.copy
        addiu t3, t3, -1
}


//------------------------------------------------------------------------------
fnc QueryBootMode(EE a0)
{
    addu t0, zero, zero
    while (1)
    {
        sll t1, t0, 2
        lw v0, :V.BootModes(t1)
        if (v0 == zero)
        {
            break
        }

        lbu t2, $2(v0)
        if (t2 == a0)
        {
            break
        }

        addiu t0, t0, 1
    }
}


//==============================================================================
// Module list
//==============================================================================

fnc RegisterModule(EE a0)
{
    lw t0, :V.ModuleIndex(zero)
    addiu t0, t0, 1
    sw t0, :V.ModuleIndex(zero)
    sh t0, :Mod.Id(a0)
    lw t0, :V.ModuleCount(zero)
    addiu t0, t0, 1
    sw t0, :V.ModuleCount(zero)

    setreg t0, :V.ModuleList                // Mod.Next is the first field, so nodes work as heads
    while (1)
    {
        lw t1, $0(t0)
        if (t1 == zero)
        {
            break
        }

        t0 = t1
    }

    sw zero, $0(a0)
    sw a0, $0(t0)
    lw t0, :V.ModuleList(zero)
    sw t0, :Module.loadcore(zero)
}


//------------------------------------------------------------------------------
fnc ReleaseModule(EE a0)
{
    setreg t0, :V.ModuleList
    while (1)
    {
        lw t1, $0(t0)
        if (t1 == zero)
        {
            return 0
        }

        if (t1 == a0)
        {
            break
        }

        t0 = t1
    }

    lw t1, $0(a0)
    sw t1, $0(t0)
    lw t0, :V.ModuleList(zero)
    sw t0, :Module.loadcore(zero)
    lw t0, :V.ModuleCount(zero)
    addiu t0, t0, -1
    sw t0, :V.ModuleCount(zero)
}


//------------------------------------------------------------------------------
// Module whose text, data or bss contains address a0
//------------------------------------------------------------------------------
fnc FindModule(EE a0)
{
    lw v0, :V.ModuleList(zero)
    while (v0 != zero)
    {
        lw t0, :Mod.Text(v0)
        lw t1, :Mod.TextSize(v0)
        lw t2, :Mod.DataSize(v0)
        addu t1, t1, t2
        lw t2, :Mod.BssSize(v0)
        addu t1, t1, t2
        subu t0, a0, t0
        sltu t0, t0, t1
        if (t0 != zero)
        {
            break
        }

        lw v0, $0(v0)
    }
}


//==============================================================================
// Loading modules
//==============================================================================

//------------------------------------------------------------------------------
// ProbeExecutable(image, file): describes an IOP module. The module information
// segment is name, entry, gp, text, data and bss size, version, name string.
// Returns 4 for a relocatable module, 3 for a fixed one, or an error.
//------------------------------------------------------------------------------
fnc ProbeExecutable(EE a0, EE a1)
{
    lw t0, $0(a0)
    if (t0 != $464c457f)
    {
        return -201
    }

    lw t0, $1c(a0)
    addu t0, a0, t0                         // program headers
    lw t1, $0(t0)
    if (t1 != $70000080)
    {
        return -201
    }

    lhu t1, $10(a0)
    addiu t2, zero, 2
    beq t1, t2, :ProbeExecutable.type
    addiu v0, zero, 3

    addiu v0, zero, 4

    ProbeExecutable.type:
        sw v0, :File.Type(a1)
        lw t1, $4(t0)
        addu t1, a0, t1                     // module information
        lw t2, $0(t1)
        sw t2, :File.Id(a1)
        lw t2, $4(t1)
        sw t2, :File.Entry(a1)
        lw t2, $8(t1)
        sw t2, :File.Gp(a1)
        lw t2, $c(t1)
        sw t2, :File.TextSize(a1)
        lw t2, $10(t1)
        sw t2, :File.DataSize(a1)
        lw t2, $14(t1)
        sw t2, :File.BssSize(a1)
        lw t2, $28(t0)                      // the segment to load
        sw t2, :File.Text(a1)
        lw t2, $34(t0)
        sw t2, :File.MemSize(a1)
}


//------------------------------------------------------------------------------
// LoadExecutable(image, file): copies the module to File.Text, relocates it, and
// fills the Mod structure in front of it.
//------------------------------------------------------------------------------
fnc LoadExecutable(EE a0, EE a1) \s0,s1,s2,s3,s4
{
    s0 = a0
    s1 = a1
    lw t0, $1c(s0)
    addu s3, s0, t0
    addiu s3, s3, $20                       // program header of the segment
    lw s2, :File.Text(s1)
    lw t0, $4(s3)
    addu t0, s0, t0
    lw t1, $10(s3)
    addu t2, s2, zero
    addu t1, t2, t1                         // end of file data

    LoadExecutable.copy:
        lw t3, $0(t0)
        sw t3, $0(t2)
        addiu t2, t2, 4
        sltu t3, t2, t1
        bne t3, zero, :LoadExecutable.copy
        addiu t0, t0, 4

    lw t1, $14(s3)
    addu t1, s2, t1

    LoadExecutable.clear:
        sltu t3, t2, t1
        beq t3, zero, :LoadExecutable.cleared
        addiu t2, t2, 4

        beq zero, zero, :LoadExecutable.clear
        sw zero, -$4(t2)

    LoadExecutable.cleared:
        lw t0, :File.Type(s1)
        if (t0 == 4)
        {
            lw t0, $20(s0)
            addu s3, s0, t0                 // section headers
            lhu s4, $30(s0)
            while (s4 > 0)
            {
                lw t0, $4(s3)
                if (t0 == 9)                // relocations
                {
                    lw t0, $10(s3)
                    addu a0, s0, t0
                    lw a1, $14(s3)
                    call Relocate(a0, a1, s2)
                    if (v0 != zero)
                    {
                        return v0
                    }
                }

                addiu s3, s3, $28
                addiu s4, s4, -1
            }

            lw t0, :File.Entry(s1)
            addu t0, t0, s2
            sw t0, :File.Entry(s1)
            lw t0, :File.Gp(s1)
            addu t0, t0, s2
            sw t0, :File.Gp(s1)
            lw t0, :File.Id(s1)
            if (t0 != -1)
            {
                addu t0, t0, s2
                sw t0, :File.Id(s1)
            }
        }

        addiu t0, s2, -$30

        sw zero, :Mod.Next(t0)
        sw zero, :Mod.Name(t0)
        sw zero, :Mod.Version(t0)
        sw zero, :Mod.Id(t0)

        lw t1, :File.Id(s1)
        if (t1 != -1)
        {
            if (t1 != zero)
            {
                lw t2, $0(t1)
                sw t2, :Mod.Name(t0)
                lhu t2, $4(t1)
                sh t2, :Mod.Version(t0)
            }
        }

        lw t1, :File.Entry(s1)
        sw t1, :Mod.Entry(t0)
        lw t1, :File.Gp(s1)
        sw t1, :Mod.Gp(t0)
        sw s2, :Mod.Text(t0)
        lw t1, :File.TextSize(s1)
        sw t1, :Mod.TextSize(t0)
        lw t1, :File.DataSize(s1)
        sw t1, :Mod.DataSize(t0)
        lw t1, :File.BssSize(s1)
        sw t1, :Mod.BssSize(t0)
        return 0
}


//------------------------------------------------------------------------------
// Relocate(entries, bytes, base)
//------------------------------------------------------------------------------
fnc Relocate(EE a0, EE a1, EE a2)
{
    addu a1, a0, a1
    addu t9, zero, zero                     // high halves waiting for their low half, times 4
    while (1)
    {
        sltu t0, a0, a1
        if (t0 == zero)
        {
            break
        }

        lw t0, $0(a0)
        addu t0, t0, a2                     // place
        lbu t1, $4(a0)                      // type
        addiu a0, a0, 8
        lw t2, $0(t0)
        if (t1 == 2)                        // word
        {
            addu t2, t2, a2
            sw t2, $0(t0)
        }
        else if (t1 == 4)                   // jump
        {
            sll t3, t2, 6
            srl t3, t3, 4
            addu t3, t3, a2
            sll t3, t3, 4
            srl t3, t3, 6
            srl t2, t2, 26
            sll t2, t2, 26
            or t2, t2, t3
            sw t2, $0(t0)
        }
        else if (t1 == 5)                   // high half; several may share a low half
        {
            sw t0, :V.HighHalves(t9)
            addiu t9, t9, 4
            andi t9, t9, $ff
        }
        else if (t1 == 6)                   // low half
        {
            sll t3, t2, 16
            sra t3, t3, 16
            addu t4, t3, a2
            andi t4, t4, $ffff
            srl t2, t2, 16
            sll t2, t2, 16
            or t2, t2, t4
            sw t2, $0(t0)
            while (t9 != zero)
            {
                addiu t9, t9, -4
                lw t0, :V.HighHalves(t9)
                lw t2, $0(t0)
                sll t4, t2, 16
                addu t4, t4, t3
                addu t4, t4, a2
                setreg t5, 32768            // the low half is signed
                addu t4, t4, t5
                srl t4, t4, 16
                srl t2, t2, 16
                sll t2, t2, 16
                or t2, t2, t4
                sw t2, $0(t0)
            }
        }
        else
        {
            return -201
        }
    }

    return 0
}


//------------------------------------------------------------------------------
// LoadModule(image): places a module in memory, links and starts it. The entry
// returns 0 to stay (plus the address of a function to call after boot), 1 to go.
//------------------------------------------------------------------------------
fnc LoadModule(EE a0) \s0,s1,s2
{
    s0 = a0
    call ProbeExecutable(s0, :V.File)
    if (v0 != 4)
    {
        return -201
    }

    lw a1, $561c(zero)                      // V.File + File.MemSize
    addiu a1, a1, $30
    call AllocMemory(0, a1, 0)
    if (v0 == zero)
    {
        return -400
    }

    addiu s1, v0, $30
    sw s1, $560c(zero)                      // V.File + File.Text
    call LoadExecutable(s0, :V.File)
    if (v0 != zero)
    {
        return v0
    }

    addiu s2, s1, -$30
    lw a1, :Mod.TextSize(s2)
    call LinkLibraries(s1, a1)
    call RegisterModule(s2)
    addu a0, zero, zero
    addu a1, zero, zero
    addu a2, zero, zero
    lw gp, :Mod.Gp(s2)
    lw t0, :Mod.Entry(s2)
    jalr t0
    addu a3, s2, zero
    andi t0, v0, 3
    if (t0 == 1)
    {
        call ReleaseModule(s2)
        lw a1, :Mod.TextSize(s2)
        call UnlinkLibraries(s1, a1)
        call FreeMemory(s2)
        return 0
    }

    andi t0, v0, 2
    sll t0, t0, 3
    addiu t0, t0, 3
    sh t0, :Mod.State(s2)
    srl a0, v0, 2
    sll a0, a0, 2
    if (a0 != zero)
    {
        lw gp, :Mod.Gp(s2)
        call AddCallback(a0, 2, 0)
    }

    return 0
}


//==============================================================================
// Boot list and ROM files
//==============================================================================

//------------------------------------------------------------------------------
// Loads the modules named in the ROM file IOPCONF, or in the one that the restart
// command chose: one a line; # starts a comment line. A module comes from the image if it is there, else from ROM.
//------------------------------------------------------------------------------
fnc LoadModules(EE a0) \s0,s1,s2,s3                     // image or 0
{
    s3 = a0
    lw v0, :V.List(zero)
    lw v1, :V.ListSize(zero)
    if (v0 == zero)
    {
        call FindRomFile(:Text.Conf)
        if (v0 == zero)
        {
            return 0
        }
    }

    s0 = v0
    addu s1, v0, v1
    while (1)
    {
        setreg t0, :V.Name
        addu t1, zero, zero

        LoadModules.char:
            sltu t2, s0, s1
            beq t2, zero, :LoadModules.line
            lbu t3, $0(s0)

            addiu s0, s0, 1
            addiu t4, zero, 10
            beq t3, t4, :LoadModules.line
            sltiu t4, t3, 33

            bne t4, zero, :LoadModules.char
            sltiu t4, t1, 15

            beq t4, zero, :LoadModules.char
            sb t3, $0(t0)                   // the end mark replaces it if there was no room

            addiu t0, t0, 1
            beq zero, zero, :LoadModules.char
            addiu t1, t1, 1

        LoadModules.line:
            sb zero, $0(t0)
            lbu t3, :V.Name(zero)
            if (t3 == zero)
            {
                goto :LoadModules.more
            }

            if (t3 == $23)
            {
                goto :LoadModules.more
            }

            addu v0, zero, zero
            if (s3 != zero)
            {
                call FindFile(:V.Name, s3, s3)
            }

            if (v0 == zero)
            {
                call FindRomFile(:V.Name)
            }

            or t0, v0, s3
            if (t0 == zero)                 // no image: ROM modules are all optional
            {
                goto :LoadModules.more
            }

            s2 = -1
            if (v0 != zero)
            {
                call LoadModule(v0)
                s2 = v0
            }

            if (s2 != zero)
            {
                call Print(:Text.NoModule)
                call Print(:V.Name)
                call PutChar(32)
                call PrintHex(s2)
                call Print(:Text.Newline)
            }

        LoadModules.more:
            sltu t2, s0, s1
            if (t2 == zero)
            {
                break
            }
    }
}

string Text.Conf "IOPCONF"
string Text.NoModule "IOP kernel: cannot load "


//------------------------------------------------------------------------------
// Address of a file in the ROM, or 0; its size in v1
//------------------------------------------------------------------------------
fnc FindRomFile(EE a0)
{
    setreg a1, $bfc00800
    setreg a2, $bfc00000
    call FindFile(a0, a1, a2)
}


//------------------------------------------------------------------------------
fnc FindFile(EE a0, EE a1, EE a2)                       // name, directory, first file
{
    addu t0, a1, zero
    addu t1, a2, zero
    while (1)
    {
        lbu t2, $0(t0)
        if (t2 == zero)
        {
            return 0
        }

        lw v1, $c(t0)                       // size
        addu t3, zero, zero
        addu t4, a0, zero

        FindFile.compare:
            lbu t4, $0(t4)
            addu t5, t0, t3
            lbu t5, $0(t5)
            bne t4, t5, :FindFile.next
            addiu t3, t3, 1

            beq t4, zero, :FindFile.found
            slti t4, t3, 10

            bne t4, zero, :FindFile.compare
            addu t4, a0, t3

        FindFile.found:
            return t1

        FindFile.next:
            addiu t2, v1, 15
            srl t2, t2, 4
            sll t2, t2, 4
            addu t1, t1, t2
            addiu t0, t0, $10
    }
}


//==============================================================================
// After boot callbacks
//==============================================================================

//------------------------------------------------------------------------------
// AddCallback(function, priority, result): called as function(entry, 1) when all
// modules are in memory, priority 0 first. After boot it is called at once.
//------------------------------------------------------------------------------
fnc AddCallback(EE a0, EE a1, EE a2) \s0
{
    s0 = a2
    lw t0, :V.Booting(zero)
    if (t0 == zero)
    {
        addu t0, a0, zero
        addu a0, zero, zero
        jalr t0
        addu a1, zero, zero

        if (s0 != zero)
        {
            sw v0, $0(s0)
        }

        return 0
    }

    lw t0, :V.CallbackCount(zero)
    sltiu t1, t0, 16
    if (t1 == zero)
    {
        return 0
    }

    addiu t1, t0, 1
    sw t1, :V.CallbackCount(zero)
    sll t0, t0, 4
    sw a0, $5100(t0)                        // V.Callbacks: function, priority, gp
    andi a1, a1, 3
    sw a1, $5104(t0)
    sw gp, $5108(t0)
    return 1
}


//------------------------------------------------------------------------------
fnc RunCallbacks(void) \s0,s1
{
    sw zero, :V.Booting(zero)
    for (s1 = 0; s1 < 4; s1++)
    {
        s0 = 0
        while (1)
        {
            lw t0, :V.CallbackCount(zero)
            slt t0, s0, t0
            if (t0 == zero)
            {
                break
            }

            sll t0, s0, 4
            lw t1, $5104(t0)
            if (t1 == s1)
            {
                lw gp, $5108(t0)
                lw t1, $5100(t0)
                addiu a0, t0, $5100
                jalr t1
                addiu a1, zero, 1
            }

            addiu s0, s0, 1
        }
    }
}
