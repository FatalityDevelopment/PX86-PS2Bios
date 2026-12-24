/*******************************************************************************
 MODLOAD - loading, starting and stopping modules (library modload)

 One thread does all the work, so a module's start has the same stack and priority
 whoever asked for it.
 ******************************************************************************/

ModuleId:
    hexcode :ModuleId.name
    hexcode $00000106

string ModuleId.name "Module_loader"


//------------------------------------------------------------------------------
define Load.Priority    1
define Start.Priority   8                   // while the start of a module runs

define Mod.Next         $00                 // loadcore's description of a module
define Mod.Name         $04
define Mod.Version      $08
define Mod.State        $0a
define Mod.Id           $0c
define Mod.Entry        $10
define Mod.Gp           $14
define Mod.Text         $18
define Mod.TextSize     $1c
define Mod.DataSize     $20
define Mod.BssSize      $24

define State.Loaded     $1                  // Mod.State; $10 = may be stopped
define State.Starting   $2
define State.Resident   $3
define State.Removable  $13
define State.Stopping   $14
define State.Stopped    $16

define File.Text        $0c                 // loadcore's description of a file
define File.MemSize     $1c

define Ask.Function     $00                 // what the thread is to do
define Ask.Arguments    $04                 // 5
define Ask.Result       $18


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

    jal :LoadcoreData
    nop

    setreg t0, :Loadcore
    sw v0, $0(t0)

    setreg a0, :Sema.One
    jal :CreateSema
    nop

    setreg t0, :Free
    sw v0, $0(t0)

    setreg a0, :Sema.None
    jal :CreateSema
    nop

    setreg t0, :Work
    sw v0, $0(t0)

    setreg a0, :Sema.None
    jal :CreateSema
    nop

    setreg t0, :Done
    sw v0, $0(t0)

    setreg a0, :LoaderParam
    jal :CreateThread
    nop

    setreg t0, :Loader.Id
    sw v0, $0(t0)
    addu a0, v0, zero
    jal :StartThread
    addu a1, zero, zero

    setreg a0, :Library
    jal :RegisterLibrary
    nop

    return 0
}

Sema.One:                                   // attributes, option, first count, most
    hexcode 0
    hexcode 0
    hexcode 1
    hexcode 1

Sema.None:
    hexcode 0
    hexcode 0
    hexcode 0
    hexcode 1

LoaderParam:                                // attributes, option, entry, stack size, priority
    hexcode $02000000
    hexcode 0
    hexcode :Loader
    hexcode $1000
    hexcode :Load.Priority


//------------------------------------------------------------------------------
// Library table; an entry is found by its place, counted from 0
//------------------------------------------------------------------------------
Library:
    hexcode $41c00000
    hexcode 0
    hexcode $00000106
    hexcode $6c646f6d                       // "modload"
    hexcode $0064616f
    hexcode :Nothing                        // 0
    hexcode :Nothing                        // 1
    hexcode :Nothing                        // 2
    hexcode :Nothing                        // 3
    hexcode :ReBootStart                    // 4
    hexcode :LoadModuleAddress              // 5
    hexcode :LoadModule                     // 6
    hexcode :LoadStartModule                // 7
    hexcode :StartModule                    // 8
    hexcode :LoadBufferAddress              // 9
    hexcode :LoadBuffer                     // 10
    hexcode :LoadStartKelf                  // 11
    hexcode :SetSecurityCallbacks           // 12
    hexcode :SetPathCallback                // 13
    hexcode :GetLoadfileCallbacks           // 14
    hexcode :IsIllegalDevice                // 15
    hexcode :ModuleIds                      // 16
    hexcode :ModuleStatus                   // 17
    hexcode :ModuleIdsByName                // 18
    hexcode :Nothing                        // 19
    hexcode :StopModule                     // 20
    hexcode :UnloadModule                   // 21
    hexcode :SearchByName                   // 22
    hexcode :SearchByAddress                // 23
    hexcode :Nothing                        // 24
    hexcode :Nothing                        // 25
    hexcode :Nothing                        // 26
    hexcode :Nothing                        // 27
    hexcode :AllocMemory                    // 28
    hexcode 0


//------------------------------------------------------------------------------
Nothing:
    jr ra
    addu v0, zero, zero


//------------------------------------------------------------------------------
// ReBootStart(command, flags): the kernel in the ROM starts anew and reads the
// command before it uses any memory but its own
//------------------------------------------------------------------------------
ReBootStart:
    mtc0 zero, status
    setreg t9, $bfc007f0
    jr t9
    nop


//==============================================================================
// Encrypted modules: there are no keys for them, so none is loaded
//==============================================================================

LoadStartKelf:
    jr ra
    addiu v0, zero, -1


//------------------------------------------------------------------------------
// The module for memory card security gives functions here, for LOADFILE to fetch
//------------------------------------------------------------------------------
SetSecurityCallbacks:                       // card file, disk file, loadfile
    setreg t0, :LoadfileCallback
    jr ra
    sw a2, $0(t0)


//------------------------------------------------------------------------------
SetPathCallback:
    setreg t0, :PathCallback
    jr ra
    sw a0, $0(t0)


//------------------------------------------------------------------------------
GetLoadfileCallbacks:                       // place for the path one, for the loadfile one
    setreg t0, :PathCallback
    lw t1, $0(t0)
    sw t1, $0(a0)
    setreg t0, :LoadfileCallback
    lw t1, $0(t0)
    jr ra
    sw t1, $0(a1)


//==============================================================================
// Calls that the thread does
//==============================================================================

LoadModule:                                 // name
    addu a1, zero, zero
    addu a2, zero, zero


//------------------------------------------------------------------------------
LoadModuleAddress:                          // name, address, offset
    setreg t4, :DoLoad
    j :Ask
    nop


//------------------------------------------------------------------------------
LoadBuffer:                                 // file in memory
    addu a1, zero, zero
    addu a2, zero, zero


//------------------------------------------------------------------------------
LoadBufferAddress:                          // file in memory, address, offset
    setreg t4, :DoLoadBuffer
    j :Ask
    nop


//------------------------------------------------------------------------------
LoadStartModule:                            // name, bytes of arguments, arguments, result
    setreg t4, :DoLoadStart
    j :Ask
    nop


//------------------------------------------------------------------------------
StartModule:                                // identifier, name, bytes, arguments, result
    lw t5, $10(sp)
    setreg t4, :DoStart
    j :Ask
    nop


//------------------------------------------------------------------------------
StopModule:                                 // identifier, bytes, arguments, result
    setreg t4, :DoStop
    j :Ask
    nop


//------------------------------------------------------------------------------
UnloadModule:                               // identifier
    setreg t4, :DoUnload


//------------------------------------------------------------------------------
// t4 = function, t5 = fifth argument. The thread itself gets here when the start of
// a module loads another one.
//------------------------------------------------------------------------------
fnc Ask(EE a0, EE a1, EE a2, EE a3) \s0
{
    addiu sp, sp, -$30
    addiu s0, sp, $10
    sw t4, $0(s0)
    sw a0, $4(s0)
    sw a1, $8(s0)
    sw a2, $c(s0)
    sw a3, $10(s0)
    sw t5, $14(s0)
    jal :QueryIntrContext
    nop

    bne v0, zero, :Ask.end
    addiu v0, zero, -100

    jal :GetThreadId
    nop

    setreg t0, :Loader.Id
    lw t0, $0(t0)
    beq v0, t0, :Ask.here
    nop

    setreg t0, :Free
    jal :WaitSema
    lw a0, $0(t0)

    setreg t0, :Request
    sw s0, $0(t0)
    setreg t0, :Work
    jal :SignalSema
    lw a0, $0(t0)

    setreg t0, :Done
    jal :WaitSema
    lw a0, $0(t0)

    setreg t0, :Free
    jal :SignalSema
    lw a0, $0(t0)

    beq zero, zero, :Ask.end
    lw v0, :Ask.Result(s0)

    Ask.here:
        call Do(s0)

    Ask.end:
        addiu sp, sp, $30
}


//------------------------------------------------------------------------------
fnc Loader(void)
{
    Loader.next:
        setreg t0, :Work
        jal :WaitSema
        lw a0, $0(t0)

        setreg t0, :Request
        lw a0, $0(t0)
        call Do(a0)

        addu a0, zero, zero
        jal :ChangePriority
        addiu a1, zero, :Load.Priority

        setreg t0, :Done
        jal :SignalSema
        lw a0, $0(t0)

        beq zero, zero, :Loader.next
        nop
}


//------------------------------------------------------------------------------
fnc Do(EE a0) \s0                                       // request
{
    s0 = a0
    lw t9, :Ask.Function(s0)
    lw a0, $4(s0)
    lw a1, $8(s0)
    lw a2, $c(s0)
    lw a3, $10(s0)
    jalr t9
    lw t5, $14(s0)

    sw v0, :Ask.Result(s0)
}


//==============================================================================
// Loading
//==============================================================================

fnc DoLoad(EE a0, EE a1, EE a2) \s0,s1,s2               // name, address, offset
{
    s1 = a1
    s2 = a2
    call ReadFile(a0)
    if (v0 < 0)
    {
        return v0
    }

    s0 = v0
    call PlaceModule(s0, s1, s2)
    s1 = v0
    jal :FreeMemory                         // before the module takes any for itself
    addu a0, s0, zero

    if (s1 < 0)
    {
        return s1
    }

    call LinkModule(s1)
}


//------------------------------------------------------------------------------
fnc DoLoadBuffer(EE a0, EE a1, EE a2)                   // file in memory, address, offset
{
    call PlaceModule(a0, a1, a2)
    if (v0 < 0)
    {
        return v0
    }

    call LinkModule(v0)
}


//------------------------------------------------------------------------------
fnc DoLoadStart(EE a0, EE a1, EE a2, EE a3) \s0,s1,s2,s3
{
    s0 = a0
    s1 = a1
    s2 = a2
    s3 = a3
    call DoLoad(s0, 0, 0)
    if (v0 < 0)
    {
        return v0
    }

    addu t5, s3, zero
    call DoStart(v0, s0, s1, s2)
}


//------------------------------------------------------------------------------
// Address of the file in memory, or an error
//------------------------------------------------------------------------------
fnc ReadFile(EE a0) \s0,s1,s2,s3
{
    s0 = a0
    call IsIllegalDevice(s0)
    if (v0 != zero)
    {
        return -201
    }

    addu a0, s0, zero
    addiu a1, zero, 1
    jal :Open
    addiu a2, zero, 1

    if (v0 < 0)
    {
        return -203
    }

    s0 = v0
    addu a0, s0, zero
    addu a1, zero, zero
    jal :Lseek
    addiu a2, zero, 2

    s1 = v0
    s3 = -204
    blez s1, :ReadFile.close
    addu s2, zero, zero

    addu a0, s0, zero
    addu a1, zero, zero
    jal :Lseek
    addu a2, zero, zero

    addiu a0, zero, 1                       // from the top of memory
    addu a1, s1, zero
    jal :AllocMemory
    addu a2, zero, zero

    s3 = -400
    beq v0, zero, :ReadFile.close
    addu s2, v0, zero

    addu a0, s0, zero
    addu a1, s2, zero
    jal :Read
    addu a2, s1, zero

    bne v0, s1, :ReadFile.close
    addiu s3, zero, -204

    addu s3, s2, zero
    addu s2, zero, zero

    ReadFile.close:
        jal :Close
        addu a0, s0, zero

        if (s2 != zero)
        {
            jal :FreeMemory
            addu a0, s2, zero
        }

        return s3
}


//------------------------------------------------------------------------------
// Puts a module in memory (0: anywhere). Returns its description or an error.
//------------------------------------------------------------------------------
fnc PlaceModule(EE a0, EE a1, EE a2) \s0,s1,s2
{
    s0 = a0
    s1 = a1
    s2 = a2
    setreg a1, :File
    jal :ProbeExecutable
    nop

    if (v0 < 0)
    {
        return -201
    }

    if (v0 == 3)                            // it was made for one address
    {
        setreg t0, :File
        lw s1, :File.Text(t0)
        addiu s1, s1, -$30
        s2 = 0
    }

    addu a0, zero, zero
    if (s1 != zero)
    {
        if (s2 != zero)
        {
            return -400
        }

        addiu a0, zero, 2
    }

    setreg t0, :File
    lw a1, :File.MemSize(t0)
    addiu a1, a1, $30
    jal :AllocMemory
    addu a2, s1, zero

    if (v0 == zero)
    {
        return -400
    }

    s1 = v0
    setreg a1, :File
    addiu t0, s1, $30
    sw t0, :File.Text(a1)
    jal :LoadExecutable
    addu a0, s0, zero

    if (v0 < 0)
    {
        s2 = v0
        jal :FreeMemory
        addu a0, s1, zero

        return s2
    }

    return s1
}


//------------------------------------------------------------------------------
fnc LinkModule(EE a0) \s0,s1                            // description
{
    s0 = a0
    lw a0, :Mod.Text(s0)
    jal :LinkLibraries
    lw a1, :Mod.TextSize(s0)

    if (v0 < 0)
    {
        s1 = v0
        call DropModule(s0)
        return s1
    }

    jal :RegisterModule
    addu a0, s0, zero

    addiu t0, zero, :State.Loaded
    sh t0, :Mod.State(s0)
    lw v0, :Mod.Id(s0)
}


//------------------------------------------------------------------------------
// Takes a module out of memory that the list no longer has
//------------------------------------------------------------------------------
fnc DropModule(EE a0) \s0                               // description
{
    s0 = a0
    lw a0, :Mod.Text(s0)
    jal :UnlinkLibraries
    lw a1, :Mod.TextSize(s0)

    jal :FreeMemory
    addu a0, s0, zero
}


//------------------------------------------------------------------------------
// 0 if modules may come from this path: spaces, a device name, a unit or ":"
//------------------------------------------------------------------------------
fnc IsIllegalDevice(EE a0)
{
    addiu t1, zero, 32

    IsIllegalDevice.space:
        lbu t0, $0(a0)
        beq t0, t1, :IsIllegalDevice.space
        addiu a0, a0, 1

    addiu a0, a0, -1
    setreg t2, :BootDevices

    IsIllegalDevice.next:
        addu t3, a0, zero
        lbu t0, $0(t2)
        beq t0, zero, :IsIllegalDevice.none
        nop

    IsIllegalDevice.compare:                // each name in the list ends with a 0
        lbu t0, $0(t2)
        lbu t1, $0(t3)
        beq t0, zero, :IsIllegalDevice.end
        addiu t2, t2, 1

        beq t0, t1, :IsIllegalDevice.compare
        addiu t3, t3, 1

    IsIllegalDevice.skip:
        lbu t0, $0(t2)
        bne t0, zero, :IsIllegalDevice.skip
        addiu t2, t2, 1

        beq zero, zero, :IsIllegalDevice.next
        nop

    IsIllegalDevice.end:                    // 0 to 9 and ":" follow each other
        addiu t1, t1, -48
        sltiu t0, t1, 11
        beq t0, zero, :IsIllegalDevice.next
        nop

        return 0

    IsIllegalDevice.none:
        return 1
}

BootDevices:
    hexcode $006d6f72                       // "rom"
    hexcode $6f726463                       // "cdrom"
    hexcode $6f68006d                       // "host"
    hexcode $00007473


//==============================================================================
// Starting and stopping
//==============================================================================

fnc DoStart(EE a0, EE a1, EE a2, EE a3) \s0,s1,s2       // identifier, name, bytes, arguments; t5 = result
{
    s0 = a1
    s1 = a2
    s2 = t5
    call FindId(a0)
    if (v0 == zero)
    {
        return -202
    }

    lhu t0, :Mod.State(v0)
    if (t0 != :State.Loaded)
    {
        return -206
    }

    addiu t0, zero, :State.Starting
    sh t0, :Mod.State(v0)
    addu t5, a3, zero
    a1 = s0
    s0 = v0
    call CallEntry(s0, a1, s1, 1)
    if (s2 != zero)
    {
        sw v0, $0(s2)
    }

    lw s1, :Mod.Id(s0)
    andi t0, v0, 1
    if (t0 != zero)                         // it does not stay
    {
        jal :ReleaseModule
        addu a0, s0, zero

        call DropModule(s0)
        return s1
    }

    andi t0, v0, 2
    sll t0, t0, 3
    addiu t0, t0, :State.Resident
    sh t0, :Mod.State(s0)
    return s1
}


//------------------------------------------------------------------------------
// Stopping calls the entry again, with the number of arguments below zero. 1 means
// that the module can go.
//------------------------------------------------------------------------------
fnc DoStop(EE a0, EE a1, EE a2, EE a3) \s0,s1           // identifier, bytes, arguments, result
{
    s1 = a3
    call FindId(a0)
    if (v0 == zero)
    {
        return -202
    }

    s0 = v0
    lhu t0, :Mod.State(s0)
    if (t0 == :State.Loaded)
    {
        return -207
    }

    if (t0 == :State.Stopped)
    {
        return -208
    }

    if (t0 != :State.Removable)
    {
        return -211
    }

    addiu t0, zero, :State.Stopping
    sh t0, :Mod.State(s0)
    addu t5, a2, zero
    addu t0, a1, zero
    call CallEntry(s0, :Text.Other, t0, -1)
    if (s1 != zero)
    {
        sw v0, $0(s1)
    }

    andi t0, v0, 3
    if (t0 != 1)
    {
        addiu t0, zero, :State.Removable
        sh t0, :Mod.State(s0)
        return -209
    }

    addiu t0, zero, :State.Stopped
    sh t0, :Mod.State(s0)
    lw v0, :Mod.Id(s0)
}

string Text.Other "other"


//------------------------------------------------------------------------------
fnc DoUnload(EE a0) \s0,s1                              // identifier
{
    s1 = a0
    call FindId(s1)
    if (v0 == zero)
    {
        return -202
    }

    s0 = v0
    lhu t0, :Mod.State(s0)
    addiu t1, zero, :State.Loaded
    beq t0, t1, :DoUnload.go
    addiu t1, zero, :State.Stopped

    beq t0, t1, :DoUnload.go
    andi t0, t0, $10

    if (t0 != zero)
    {
        return -210
    }

    return -211

    DoUnload.go:
        jal :ReleaseModule
        addu a0, s0, zero

        call DropModule(s0)
        return s1
}


//------------------------------------------------------------------------------
// Calls entry(count, texts, 0, description). The first text is the name, the others
// are the bytes at t5, cut at each 0. All are copied to the stack.
//------------------------------------------------------------------------------
fnc CallEntry(EE a0, EE a1, EE a2, EE a3) \s0,s1,s2,s3,s4,s5,s6,s7
{
    s0 = a0
    s1 = a1
    s2 = a2
    s3 = a3
    s4 = t5
    s7 = sp
    if (s1 == zero)
    {
        setreg s1, :Text.None
    }

    jal :StrLen
    addu a0, s1, zero

    addiu s5, v0, 1                         // bytes of the name
    addiu s6, zero, 1                       // number of texts
    addu t0, s4, zero
    addu t1, s4, s2
    addu t2, zero, zero

    CallEntry.count:
        beq t0, t1, :CallEntry.counted
        nop

        lbu t2, $0(t0)
        bne t2, zero, :CallEntry.count
        addiu t0, t0, 1

        beq zero, zero, :CallEntry.count
        addiu s6, s6, 1

    CallEntry.counted:
        beq t2, zero, :CallEntry.room
        nop

        addiu s6, s6, 1                     // the last one has no end mark

    CallEntry.room:                         // argument area, list, name, the others
        sll t0, s6, 2
        addu t0, t0, s5
        addu t0, t0, s2
        addiu t0, t0, $24
        srl t0, t0, 3
        sll t0, t0, 3
        subu sp, sp, t0

        sll t0, s6, 2
        addiu t0, t0, $14
        addu a0, sp, t0
        sw a0, $10(sp)
        addu a1, s1, zero
        jal :MemCopy
        addu a2, s5, zero

        lw a0, $10(sp)
        addu a0, a0, s5
        addu s1, a0, zero                   // texts after the name
        addu a1, s4, zero
        jal :MemCopy
        addu a2, s2, zero

        addu t0, s1, s2
        sb zero, $0(t0)
        addiu t1, sp, $14
        addiu t2, s6, -1

    CallEntry.list:
        beq t2, zero, :CallEntry.listed
        nop

        sw s1, $0(t1)
        addiu t1, t1, 4

    CallEntry.end:
        lbu t0, $0(s1)
        bne t0, zero, :CallEntry.end
        addiu s1, s1, 1

        beq zero, zero, :CallEntry.list
        addiu t2, t2, -1

    CallEntry.listed:
        sw zero, $0(t1)
        addu a0, zero, zero
        jal :ChangePriority
        addiu a1, zero, :Start.Priority

        lw gp, :Mod.Gp(s0)
        lw t9, :Mod.Entry(s0)
        multu s6, s3
        mflo a0
        addiu a1, sp, $10
        addu a2, zero, zero
        jalr t9
        addu a3, s0, zero

        addu s1, v0, zero
        addu a0, zero, zero                 // the module may have changed it
        jal :ChangePriority
        addiu a1, zero, :Start.Priority

        addu sp, s7, zero
        return s1
}

Text.None:
    hexcode 0


//==============================================================================
// Looking modules up
//==============================================================================

FirstModule:                                // in v0; changes nothing else
    setreg v0, :Loadcore
    lw v0, $0(v0)
    jr ra
    lw v0, $10(v0)


//------------------------------------------------------------------------------
fnc FindId(EE a0)                                       // its description or 0; keeps a1 to a3
{
    jal :FirstModule
    nop

    while (v0 != zero)
    {
        lhu t0, :Mod.Id(v0)
        if (t0 == a0)
        {
            break
        }

        lw v0, $0(v0)
    }
}


//------------------------------------------------------------------------------
fnc ModuleIds(EE a0, EE a1, EE a2)                      // buffer, room, number of modules
{
    addu a3, a2, zero
    addu a2, a1, zero
    addu a1, a0, zero
    call ModuleIdsByName(0, a1, a2, a3)
}


//------------------------------------------------------------------------------
// The number of identifiers stored; a3 may point to where the number of all goes
//------------------------------------------------------------------------------
fnc ModuleIdsByName(EE a0, EE a1, EE a2, EE a3) \s0,s1,s2,s3,s4,s5,s6
{
    s0 = a0
    s1 = a1
    s2 = a2
    s3 = a3
    s4 = 0
    s6 = 0
    jal :FirstModule
    nop

    s5 = v0
    while (s5 != zero)
    {
        beq s0, zero, :ModuleIdsByName.take
        nop

        call HasName(s5, s0)
        beq v0, zero, :ModuleIdsByName.next
        nop

        ModuleIdsByName.take:
            addiu s4, s4, 1
            slt t0, s6, s2
            beq t0, zero, :ModuleIdsByName.next
            lhu t0, :Mod.Id(s5)

            sw t0, $0(s1)
            addiu s1, s1, 4
            addiu s6, s6, 1

        ModuleIdsByName.next:
            lw s5, $0(s5)
    }

    if (s3 != zero)
    {
        sw s4, $0(s3)
    }

    return s6
}


//------------------------------------------------------------------------------
fnc HasName(EE a0, EE a1)                               // description, name
{
    lw a0, :Mod.Name(a0)
    if (a0 == zero)
    {
        return 0
    }

    jal :StrCmp
    nop

    sltiu v0, v0, 1
}


//------------------------------------------------------------------------------
fnc SearchByName(EE a0) \s0,s1,s2                       // the one loaded last
{
    s0 = a0
    s2 = -202
    jal :FirstModule
    nop

    s1 = v0
    while (s1 != zero)
    {
        call HasName(s1, s0)
        if (v0 != zero)
        {
            lhu s2, :Mod.Id(s1)
        }

        lw s1, $0(s1)
    }

    return s2
}


//------------------------------------------------------------------------------
fnc SearchByAddress(EE a0)
{
    jal :FindModule
    nop

    if (v0 == zero)
    {
        return -202
    }

    lhu v0, :Mod.Id(v0)
}


//------------------------------------------------------------------------------
// ModuleStatus(identifier, place): name (56 bytes), version, state, identifier,
// entry, gp, text, sizes of text, data and bss
//------------------------------------------------------------------------------
fnc ModuleStatus(EE a0, EE a1) \s0,s1
{
    s1 = a1
    call FindId(a0)
    if (v0 == zero)
    {
        return -202
    }

    s0 = v0
    lw a1, :Mod.Name(s0)
    if (a1 == zero)
    {
        setreg a1, :Text.None
    }

    addu a0, s1, zero
    jal :StrNcpy
    addiu a2, zero, 56

    sb zero, $37(s1)
    lhu t0, :Mod.Version(s0)
    sh t0, $38(s1)
    lhu t0, :Mod.State(s0)
    sh t0, $3a(s1)
    lhu t0, :Mod.Id(s0)
    sw t0, $3c(s1)
    lw t0, :Mod.Entry(s0)
    sw t0, $40(s1)
    lw t0, :Mod.Gp(s0)
    sw t0, $44(s1)
    lw t0, :Mod.Text(s0)
    sw t0, $48(s1)
    lw t0, :Mod.TextSize(s0)
    sw t0, $4c(s1)
    lw t0, :Mod.DataSize(s0)
    sw t0, $50(s1)
    lw t0, :Mod.BssSize(s0)
    sw t0, $54(s1)
    return 0
}


//==============================================================================
// Memory
//==============================================================================

Loadcore:                                   // loadcore's own data; +$10 is the first module
    hexcode 0

Loader.Id:
    hexcode 0

Free:                                       // semaphores: the thread is free
    hexcode 0

Work:                                       // it has a request
    hexcode 0

Done:
    hexcode 0

Request:
    hexcode 0

PathCallback:
    hexcode 0

LoadfileCallback:
    hexcode 0

File:
    addradd 60


//==============================================================================
// Imports: magic, link, version, name, then a stub for each function
//==============================================================================

    hexcode $41e00000
    hexcode 0
    hexcode $00000101
    hexcode $64616f6c                       // "loadcore"
    hexcode $65726f63

LoadcoreData:
    hexcode $03e00008
    hexcode $24000003

RegisterLibrary:
    hexcode $03e00008
    hexcode $24000006

LinkLibraries:
    hexcode $03e00008
    hexcode $24000008

UnlinkLibraries:
    hexcode $03e00008
    hexcode $24000009

QueryLibrary:
    hexcode $03e00008
    hexcode $2400000b

RegisterModule:
    hexcode $03e00008
    hexcode $24000010

ReleaseModule:
    hexcode $03e00008
    hexcode $24000011

ProbeExecutable:
    hexcode $03e00008
    hexcode $24000016

LoadExecutable:
    hexcode $03e00008
    hexcode $24000017

FindModule:
    hexcode $03e00008
    hexcode $24000018
    hexcode 0
    hexcode 0

    hexcode $41e00000
    hexcode 0
    hexcode $00000101
    hexcode $6d737973                       // "sysmem"
    hexcode $00006d65

AllocMemory:
    hexcode $03e00008
    hexcode $24000004

FreeMemory:
    hexcode $03e00008
    hexcode $24000005
    hexcode 0
    hexcode 0

    hexcode $41e00000
    hexcode 0
    hexcode $00000101
    hexcode $72746e69                       // "intrman"
    hexcode $006e616d

QueryIntrContext:
    hexcode $03e00008
    hexcode $24000017
    hexcode 0
    hexcode 0

    hexcode $41e00000
    hexcode 0
    hexcode $00000101
    hexcode $63737973                       // "sysclib"
    hexcode $0062696c

MemCopy:
    hexcode $03e00008
    hexcode $2400000c

StrCmp:
    hexcode $03e00008
    hexcode $24000016

StrLen:
    hexcode $03e00008
    hexcode $2400001b

StrNcpy:
    hexcode $03e00008
    hexcode $2400001e
    hexcode 0
    hexcode 0

    hexcode $41e00000
    hexcode 0
    hexcode $00000101
    hexcode $616d6f69                       // "ioman"
    hexcode $0000006e

Open:
    hexcode $03e00008
    hexcode $24000004

Close:
    hexcode $03e00008
    hexcode $24000005

Read:
    hexcode $03e00008
    hexcode $24000006

Lseek:
    hexcode $03e00008
    hexcode $24000008
    hexcode 0
    hexcode 0

    hexcode $41e00000
    hexcode 0
    hexcode $00000101
    hexcode $61626874                       // "thbase"
    hexcode $00006573

CreateThread:
    hexcode $03e00008
    hexcode $24000004

StartThread:
    hexcode $03e00008
    hexcode $24000006

ChangePriority:
    hexcode $03e00008
    hexcode $2400000e

GetThreadId:
    hexcode $03e00008
    hexcode $24000014
    hexcode 0
    hexcode 0

    hexcode $41e00000
    hexcode 0
    hexcode $00000101
    hexcode $65736874                       // "thsemap"
    hexcode $0070616d

CreateSema:
    hexcode $03e00008
    hexcode $24000004

SignalSema:
    hexcode $03e00008
    hexcode $24000006

WaitSema:
    hexcode $03e00008
    hexcode $24000008
    hexcode 0
    hexcode 0
