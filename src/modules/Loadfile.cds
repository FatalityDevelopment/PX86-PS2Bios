/*******************************************************************************
 LOADFILE - the EE asks for modules and programs (SIF server $80000006)
 ******************************************************************************/

ModuleId:
    hexcode :ModuleId.name
    hexcode $00000201

string ModuleId.name "LoadModuleByEE"


//------------------------------------------------------------------------------
define Chunk            $8000               // of a program on its way to the EE

define Load.Length      $0                  // a request for a module; $0 and $4 take the
define Load.Result      $4                  // answer: identifier or error, start's result
define Load.Path        $8
define Load.Arguments   $104

define Elf.Magic        $464c457f
define Elf.Type         $10                 // 2 = program; the word with the processor, 8
define Elf.Entry        $18
define Elf.Programs     $1c                 // place of the program headers
define Elf.Sections     $20
define Elf.ProgramSize  $2a
define Elf.ProgramCount $2c
define Elf.SectionSize  $2e
define Elf.SectionCount $30
define Elf.Names        $32                 // the section with the names


//==============================================================================
// Start
//==============================================================================

fnc Start(void)
{
    setreg a0, :ServerParam
    jal :CreateThread
    nop

    if (v0 < 0)
    {
        return 1
    }

    addu a0, v0, zero
    jal :StartThread
    addu a1, zero, zero

    return 0
}

ServerParam:                                // attributes, option, entry, stack size, priority
    hexcode $02000000
    hexcode 0
    hexcode :Server
    hexcode $1000
    hexcode $58


//------------------------------------------------------------------------------
fnc Server(void)
{
    jal :InitRpc
    addu a0, zero, zero

    jal :GetThreadId
    nop

    setreg a0, :Queue
    jal :SetRpcQueue
    addu a1, v0, zero

    addiu sp, sp, -$20                      // server, number, function, buffer, cancel, buffer, queue
    sw zero, $10(sp)
    sw zero, $14(sp)
    setreg t0, :Queue
    sw t0, $18(sp)
    setreg a0, :ServerData
    setreg a1, $80000006
    setreg a2, :Answer
    setreg a3, :Request
    jal :RegisterRpc
    nop

    addiu sp, sp, $20
    setreg a0, :Queue
    jal :RpcLoop
    nop
}


//------------------------------------------------------------------------------
// Answer(function, request, size): address of the answer, 0 for an unknown function
//------------------------------------------------------------------------------
fnc Answer(EE a0, EE a1, EE a2)
{
    sltiu t0, a0, 11
    beq t0, zero, :Answer.none
    sll t0, a0, 2

    setreg t1, :Functions
    addu t0, t0, t1
    lw t9, $0(t0)
    jalr t9
    addu a0, a1, zero

    beq zero, zero, :Answer.end
    nop

    Answer.none:
        addu v0, zero, zero

    Answer.end:
        nop
}

Functions:
    hexcode :LoadModule                     // 0
    hexcode :LoadProgram                    // 1
    hexcode :SetValue                       // 2
    hexcode :GetValue                       // 3
    hexcode :LoadEncrypted                  // 4
    hexcode :LoadEncryptedProgram           // 5
    hexcode :LoadFromMemory                 // 6
    hexcode :Stop                           // 7
    hexcode :Unload                         // 8
    hexcode :FindByName                     // 9
    hexcode :FindByAddress                  // 10


//==============================================================================
// Modules. a0 = request in all functions; the answer goes back in its place.
//==============================================================================

fnc LoadModule(EE a0) \s0
{
    s0 = a0
    addiu a0, s0, :Load.Path
    lw a1, :Load.Length(s0)
    addiu a2, s0, :Load.Arguments
    setreg a3, :Result                      // stays as it was if the module does not start
    jal :LoadStartModule
    nop

    call Results(s0, v0)
}


//------------------------------------------------------------------------------
fnc LoadEncrypted(EE a0) \s0
{
    s0 = a0
    addiu a0, s0, :Load.Path
    lw a1, :Load.Length(s0)
    addiu a2, s0, :Load.Arguments
    setreg a3, :Result
    jal :LoadStartKelf
    nop

    call Results(s0, v0)
}


//------------------------------------------------------------------------------
fnc LoadFromMemory(EE a0) \s0                           // address, length of the arguments
{
    s0 = a0
    lw a0, $0(s0)
    jal :LoadModuleBuffer
    nop

    bltz v0, :LoadFromMemory.end
    nop

    addiu sp, sp, -$18
    setreg t0, :Result
    sw t0, $10(sp)
    addu a0, v0, zero
    setreg a1, :Text.Name
    lw a2, $4(s0)
    jal :StartModule
    addiu a3, s0, :Load.Arguments

    addiu sp, sp, $18

    LoadFromMemory.end:
        call Results(s0, v0)
}

string Text.Name "LBbyEE"                   // the module sees this as its name


//------------------------------------------------------------------------------
fnc Stop(EE a0) \s0                                     // identifier, length of the arguments
{
    s0 = a0
    lw a0, $0(s0)
    lw a1, $4(s0)
    addiu a2, s0, :Load.Arguments
    setreg a3, :Result
    jal :StopModule
    nop

    call Results(s0, v0)
}


//------------------------------------------------------------------------------
fnc Results(EE a0, EE a1)
{
    sw a1, $0(a0)
    setreg t0, :Result
    lw t0, $0(t0)
    sw t0, :Load.Result(a0)
    return a0
}


//------------------------------------------------------------------------------
fnc Unload(EE a0) \s0
{
    s0 = a0
    jal :UnloadModule
    lw a0, $0(s0)

    sw v0, $0(s0)
    return s0
}


//------------------------------------------------------------------------------
fnc FindByName(EE a0) \s0
{
    s0 = a0
    jal :SearchByName
    addiu a0, s0, :Load.Path

    sw v0, $0(s0)
    return s0
}


//------------------------------------------------------------------------------
fnc FindByAddress(EE a0) \s0
{
    s0 = a0
    jal :SearchByAddress
    lw a0, $0(s0)

    sw v0, $0(s0)
    return s0
}


//==============================================================================
// IOP memory: address, size (0 = 1 byte, 1 = 2, 2 = 4), value
//==============================================================================

fnc SetValue(EE a0)
{
    lw t0, $0(a0)
    lw t1, $4(a0)
    lw t2, $8(a0)
    if (t1 == 0)
    {
        sb t2, $0(t0)
    }

    if (t1 == 1)
    {
        sh t2, $0(t0)
    }

    if (t1 == 2)
    {
        sw t2, $0(t0)
    }

    sw zero, $0(a0)
    return a0
}


//------------------------------------------------------------------------------
fnc GetValue(EE a0)
{
    lw t0, $0(a0)
    lw t1, $4(a0)
    addu t2, zero, zero
    if (t1 == 0)
    {
        lbu t2, $0(t0)
    }

    if (t1 == 1)
    {
        lhu t2, $0(t0)
    }

    if (t1 == 2)
    {
        lw t2, $0(t0)
    }

    sw t2, $0(a0)
    return a0
}


//==============================================================================
// Programs for the EE. The answer: entry (0 = failed), gp, 0, 0.
//==============================================================================

LoadEncryptedProgram:                       // no keys for these
    sw zero, $0(a0)
    sw zero, $4(a0)
    sw zero, $8(a0)
    sw zero, $c(a0)
    jr ra
    addu v0, a0, zero


//------------------------------------------------------------------------------
// Request: 2 words, path, section. "all" loads the whole program and gives its entry.
//------------------------------------------------------------------------------
fnc LoadProgram(EE a0) \s0,s1,s2
{
    s0 = a0
    s2 = 0
    addiu a0, s0, :Load.Path
    jal :IsIllegalDevice
    nop

    bne v0, zero, :LoadProgram.end
    addiu a0, s0, :Load.Path

    jal :Open
    addiu a1, zero, 1

    bltz v0, :LoadProgram.end
    addu s1, v0, zero

    setreg t0, :File
    sw s1, $0(t0)
    addiu a0, zero, 1                       // from the top of memory
    setreg a1, :Chunk
    jal :AllocMemory
    addu a2, zero, zero

    beq v0, zero, :LoadProgram.close
    setreg t0, :Buffer

    sw v0, $0(t0)
    call ReadProgram(s0)
    s2 = v0
    setreg t0, :Buffer
    jal :FreeMemory
    lw a0, $0(t0)

    LoadProgram.close:
        jal :Close
        addu a0, s1, zero

    LoadProgram.end:
        sw s2, $0(s0)
        sw zero, $4(s0)
        sw zero, $8(s0)
        sw zero, $c(s0)
        return s0
}


//------------------------------------------------------------------------------
// The entry address, or 0
//------------------------------------------------------------------------------
fnc ReadProgram(EE a0) \s0,s1,s2
{
    addiu s2, a0, :Load.Arguments           // section
    call ReadPart(0, :Header, 52)
    if (v0 == zero)
    {
        return 0
    }

    setreg s0, :Header
    lw t0, $0(s0)
    if (t0 != :Elf.Magic)
    {
        return 0
    }

    lw t0, :Elf.Type(s0)
    if (t0 != $00080002)
    {
        return 0
    }

    addu a0, s2, zero
    setreg a1, :Text.All
    jal :StrCmp
    nop

    if (v0 != zero)
    {
        call SendSection(s2)
        return 0
    }

    s1 = 0
    while (1)
    {
        lhu t0, :Elf.ProgramCount(s0)
        beq s1, t0, :ReadProgram.done
        nop

        lhu a1, :Elf.ProgramSize(s0)
        lw a0, :Elf.Programs(s0)
        multu a1, s1
        mflo t0
        addu a0, a0, t0
        call ReadPart(a0, :Part, 32)
        if (v0 == zero)
        {
            return 0
        }

        setreg t0, :Part                    // type, place, address, address, size in the file
        lw t1, $0(t0)
        if (t1 == 1)
        {
            lw a0, $4(t0)
            lw a1, $8(t0)
            lw a2, $10(t0)
            call SendPart(a0, a1, a2)
            if (v0 == zero)
            {
                return 0
            }
        }

        addiu s1, s1, 1
    }

    ReadProgram.done:
        lw v0, :Elf.Entry(s0)
}

string Text.All "all"


//------------------------------------------------------------------------------
// Sends the section with this name
//------------------------------------------------------------------------------
fnc SendSection(EE a0) \s0,s1,s2,s3
{
    s0 = a0
    setreg s1, :Header
    lhu a0, :Elf.Names(s1)
    call ReadSection(a0)
    if (v0 == zero)
    {
        return 0
    }

    setreg t0, :Part
    lw s3, $10(t0)                          // place of the names
    s2 = 0
    while (1)
    {
        lhu t0, :Elf.SectionCount(s1)
        beq s2, t0, :SendSection.none
        nop

        call ReadSection(s2)
        if (v0 == zero)
        {
            return 0
        }

        setreg t0, :Part
        lw a0, $0(t0)
        addu a0, a0, s3
        call IsNameAt(a0, s0)
        if (v0 != zero)
        {
            setreg t0, :Part                // name, type, flags, address, place, size
            lw a0, $10(t0)
            lw a1, $c(t0)
            lw a2, $14(t0)
            call SendPart(a0, a1, a2)
            return v0
        }

        addiu s2, s2, 1
    }

    SendSection.none:
        return 0
}


//------------------------------------------------------------------------------
fnc ReadSection(EE a0)                                  // number of a section header, to Part
{
    setreg t1, :Header
    lhu t0, :Elf.SectionSize(t1)
    multu t0, a0
    mflo t0
    lw a0, :Elf.Sections(t1)
    addu a0, a0, t0
    call ReadPart(a0, :Part, 40)
}


//------------------------------------------------------------------------------
// 1 if the file has this name at a place, end mark included. The rest of the file
// may be shorter than the piece this reads.
//------------------------------------------------------------------------------
fnc IsNameAt(EE a0, EE a1) \s0
{
    s0 = a1
    addu a1, a0, zero
    setreg t0, :File
    lw a0, $0(t0)
    jal :Lseek
    addu a2, zero, zero

    setreg a1, :Name                        // an end mark follows it
    setreg t0, :File
    lw a0, $0(t0)
    jal :Read
    addiu a2, zero, 252

    blez v0, :IsNameAt.end
    addu t1, v0, zero

    setreg a0, :Name
    addu t0, a0, t1
    sb zero, $0(t0)
    jal :StrCmp
    addu a1, s0, zero

    beq zero, zero, :IsNameAt.end
    sltiu v0, v0, 1

    IsNameAt.end:
        slt v0, zero, v0
}


//------------------------------------------------------------------------------
// Reads part of the file: place, address, size. 1 if all of it came.
//------------------------------------------------------------------------------
fnc ReadPart(EE a0, EE a1, EE a2) \s0,s1,s2
{
    s0 = a1
    s1 = a2
    addu a1, a0, zero
    setreg s2, :File
    lw s2, $0(s2)
    addu a0, s2, zero
    jal :Lseek
    addu a2, zero, zero

    addu a0, s2, zero
    addu a1, s0, zero
    jal :Read
    addu a2, s1, zero

    xor v0, v0, s1
    sltiu v0, v0, 1
}


//------------------------------------------------------------------------------
// Sends part of the file to the EE: place, EE address, size. 1 if all went.
//------------------------------------------------------------------------------
fnc SendPart(EE a0, EE a1, EE a2) \s0,s1,s2,s3,s4
{
    s0 = a0
    s1 = a1
    s2 = a2
    while (s2 != zero)
    {
        setreg s3, :Chunk
        sltu t0, s2, s3
        beq t0, zero, :SendPart.read
        nop

        addu s3, s2, zero

        SendPart.read:
            setreg t0, :Buffer
            lw s4, $0(t0)
            call ReadPart(s0, s4, s3)
            if (v0 == zero)
            {
                return 0
            }

            addu t0, s4, s3
            addiu t1, t0, 15                // clear what DMA adds to fill 16 bytes
            srl t1, t1, 4
            sll t1, t1, 4

        SendPart.clear:
            beq t0, t1, :SendPart.send
            nop

            sb zero, $0(t0)
            beq zero, zero, :SendPart.clear
            addiu t0, t0, 1

        SendPart.send:
            call SendData(s4, s1, s3)
            addu s0, s0, s3
            addu s1, s1, s3
            subu s2, s2, s3
    }

    return 1
}


//------------------------------------------------------------------------------
// Sends memory to the EE and waits until it is there: address, EE address, size
//------------------------------------------------------------------------------
fnc SendData(EE a0, EE a1, EE a2) \s0
{
    setreg t0, :Transfer
    sw a0, $0(t0)
    sw a1, $4(t0)
    sw a2, $8(t0)
    sw zero, $c(t0)

    SendData.start:                         // 0: no room in the queue yet
        setreg a0, :State
        jal :CpuSuspend
        nop

        setreg a0, :Transfer
        jal :SetDma
        addiu a1, zero, 1

        addu s0, v0, zero
        setreg t0, :State
        jal :CpuResume
        lw a0, $0(t0)

        beq s0, zero, :SendData.start
        nop

    SendData.wait:
        jal :DmaStat
        addu a0, s0, zero

        bgez v0, :SendData.wait
        nop
}


//==============================================================================
// Memory
//==============================================================================

Result:                                     // of the start of a module
    hexcode 0

File:
    hexcode 0

Buffer:
    hexcode 0

State:
    hexcode 0

Transfer:                                   // address, EE address, size, attributes
    addradd 12

Header:
    addradd 48

Part:
    addradd 36

Name:
    addradd 252

memalign 16
Queue:
    addradd 28

ServerData:
    addradd 76

memalign 16
Request:                                    // the largest is $200 bytes
    addradd 524


//==============================================================================
// Imports: magic, link, version, name, then a stub for each function
//==============================================================================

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

CpuSuspend:
    hexcode $03e00008
    hexcode $24000011

CpuResume:
    hexcode $03e00008
    hexcode $24000012
    hexcode 0
    hexcode 0

    hexcode $41e00000
    hexcode 0
    hexcode $00000101
    hexcode $63737973                       // "sysclib"
    hexcode $0062696c

StrCmp:
    hexcode $03e00008
    hexcode $24000016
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
    hexcode $6c646f6d                       // "modload"
    hexcode $0064616f

LoadStartModule:
    hexcode $03e00008
    hexcode $24000007

StartModule:
    hexcode $03e00008
    hexcode $24000008

LoadModuleBuffer:
    hexcode $03e00008
    hexcode $2400000a

LoadStartKelf:
    hexcode $03e00008
    hexcode $2400000b

IsIllegalDevice:
    hexcode $03e00008
    hexcode $2400000f

StopModule:
    hexcode $03e00008
    hexcode $24000014

UnloadModule:
    hexcode $03e00008
    hexcode $24000015

SearchByName:
    hexcode $03e00008
    hexcode $24000016

SearchByAddress:
    hexcode $03e00008
    hexcode $24000017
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

GetThreadId:
    hexcode $03e00008
    hexcode $24000014
    hexcode 0
    hexcode 0

    hexcode $41e00000
    hexcode 0
    hexcode $00000101
    hexcode $6d666973                       // "sifman"
    hexcode $00006e61

SetDma:
    hexcode $03e00008
    hexcode $24000007

DmaStat:
    hexcode $03e00008
    hexcode $24000008
    hexcode 0
    hexcode 0

    hexcode $41e00000
    hexcode 0
    hexcode $00000101
    hexcode $63666973                       // "sifcmd"
    hexcode $0000646d

InitRpc:
    hexcode $03e00008
    hexcode $2400000e

RegisterRpc:
    hexcode $03e00008
    hexcode $24000011

SetRpcQueue:
    hexcode $03e00008
    hexcode $24000013

RpcLoop:
    hexcode $03e00008
    hexcode $24000016
    hexcode 0
    hexcode 0
