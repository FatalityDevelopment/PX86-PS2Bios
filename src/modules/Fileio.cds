/*******************************************************************************
 FILEIO - the EE uses the files of the IOP (SIF server $80000001) and its memory
 (SIF server $80000003)

 It is for programs without modules of their own. Games with a newer library bring the
 FILEIO that belongs to it.
 ******************************************************************************/

ModuleId:
    hexcode :ModuleId.name
    hexcode $00000101

string ModuleId.name "FILEIO_service"


//------------------------------------------------------------------------------
define Chunk            $4000               // read or written at once

define Args.File        $0                  // requests to read and to write
define Args.Address     $4                  // on the EE
define Args.Size        $8
define Args.Ends        $c                  // read: where the EE wants the ends
define Args.Head        $c                  // write: how many bytes come along
define Args.HeadBytes   $10

define Ends.HeadSize    $0                  // bytes in front of and behind the part that lies
define Ends.TailSize    $4                  // on whole 16 bytes; the EE copies them itself
define Ends.HeadAddress $8
define Ends.TailAddress $c
define Ends.Head        $10
define Ends.Tail        $20
define Ends.Bytes       $30


//==============================================================================
// Start
//==============================================================================

fnc Start(void)
{
    call Launch(:ServerParam)
    if (v0 == zero)
    {
        call Launch(:MemoryParam)
    }

    return v0
}


//------------------------------------------------------------------------------
// Creates and starts a thread; 1 if there is no room for it
//------------------------------------------------------------------------------
fnc Launch(EE a0)
{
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
    hexcode $60

MemoryParam:
    hexcode $02000000
    hexcode 0
    hexcode :MemoryServer
    hexcode $800
    hexcode $60


//------------------------------------------------------------------------------
fnc Server(void)
{
    addiu a0, zero, 1                       // from the top of memory
    addiu a1, zero, :Chunk
    jal :AllocMemory
    addu a2, zero, zero

    setreg t0, :Buffer
    sw v0, $0(t0)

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
    setreg a1, $80000001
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
// Answer(function, request, size): address of the answer, which is always one word,
// or 0 for an unknown function
//------------------------------------------------------------------------------
fnc Answer(EE a0, EE a1, EE a2)
{
    sltiu t0, a0, 17
    beq t0, zero, :Answer.none
    sll t0, a0, 2

    setreg t1, :Functions
    addu t0, t0, t1
    lw t9, $0(t0)
    jalr t9
    addu a0, a1, zero

    setreg t0, :Result
    sw v0, $0(t0)
    beq zero, zero, :Answer.end
    addu v0, t0, zero

    Answer.none:
        addu v0, zero, zero

    Answer.end:
        nop
}

Functions:                                  // a0 = request
    hexcode :DoOpen                         // 0
    hexcode :DoClose                        // 1
    hexcode :DoRead                         // 2
    hexcode :DoWrite                        // 3
    hexcode :DoLseek                        // 4
    hexcode :DoIoctl                        // 5
    hexcode :DoRemove                       // 6
    hexcode :DoMakeDir                      // 7
    hexcode :DoRemoveDir                    // 8
    hexcode :DoOpenDir                      // 9
    hexcode :DoCloseDir                     // 10
    hexcode :DoReadDir                      // 11
    hexcode :DoGetStat                      // 12
    hexcode :DoChangeStat                   // 13
    hexcode :DoFormat                       // 14
    hexcode :DoAddDrv                       // 15
    hexcode :DoDelDrv                       // 16


//==============================================================================
// Requests that go to ioman as they are
//==============================================================================

DoOpen:                                     // flags, name
    lw a1, $0(a0)
    addiu a0, a0, 4
    j :Open
    addiu a2, zero, $1ff


//------------------------------------------------------------------------------
DoClose:
    j :Close
    lw a0, $0(a0)


//------------------------------------------------------------------------------
DoLseek:                                    // file, offset, from where
    lw a1, $4(a0)
    lw a2, $8(a0)
    j :Lseek
    lw a0, $0(a0)


//------------------------------------------------------------------------------
DoIoctl:                                    // file, command, data
    lw a1, $4(a0)
    addiu a2, a0, 8
    j :Ioctl
    lw a0, $0(a0)


//------------------------------------------------------------------------------
DoRemove:
    j :Remove
    nop


//------------------------------------------------------------------------------
DoMakeDir:
    j :MakeDir
    addiu a1, zero, $1ff


//------------------------------------------------------------------------------
DoRemoveDir:
    j :RemoveDir
    nop


//------------------------------------------------------------------------------
DoOpenDir:
    j :OpenDir
    addu a1, zero, zero


//------------------------------------------------------------------------------
DoCloseDir:
    j :CloseDir
    lw a0, $0(a0)


//------------------------------------------------------------------------------
DoChangeStat:                               // which, values (40 bytes), name
    lw a2, $0(a0)
    addiu a1, a0, 4
    j :ChangeStat
    addiu a0, a0, $2c


//------------------------------------------------------------------------------
fnc DoFormat(EE a0)
{
    addu a1, zero, zero
    addu a2, zero, zero
    jal :Format
    addu a3, zero, zero
}


//------------------------------------------------------------------------------
DoAddDrv:                                   // a device in IOP memory
    j :AddDrv
    lw a0, $0(a0)


//------------------------------------------------------------------------------
DoDelDrv:                                   // name
    j :DelDrv
    nop


//==============================================================================
// Requests whose result goes to the EE
//==============================================================================

fnc DoReadDir(EE a0) \s0,s1                             // file, EE address
{
    lw s1, $4(a0)
    lw a0, $0(a0)
    setreg a1, :Entry
    jal :ReadDir
    nop

    s0 = v0
    if (s0 >= 0)
    {
        call SendData(:Entry, s1, 300)
    }

    return s0
}


//------------------------------------------------------------------------------
fnc DoGetStat(EE a0) \s0,s1                             // EE address, name
{
    lw s1, $0(a0)
    addiu a0, a0, 4
    setreg a1, :Entry
    jal :GetStat
    nop

    s0 = v0
    if (s0 >= 0)
    {
        call SendData(:Entry, s1, 40)
    }

    return s0
}


//==============================================================================
// Reading and writing
//==============================================================================

//------------------------------------------------------------------------------
// DMA puts data on whole 16 bytes only. What lies in front of the first ones and
// behind the last ones goes to the EE in the Ends structure.
//------------------------------------------------------------------------------
fnc DoRead(EE a0) \s0,s1,s2,s3,s4,s5
{
    s0 = a0
    s5 = 0                                  // bytes read
    setreg t0, :Ends
    sw zero, :Ends.HeadSize(t0)
    sw zero, :Ends.TailSize(t0)
    sw zero, :Ends.HeadAddress(t0)
    sw zero, :Ends.TailAddress(t0)
    lw s1, :Args.Address(s0)
    lw s2, :Args.Size(s0)
    subu s3, zero, s1
    andi s3, s3, 15
    beq s3, zero, :DoRead.next
    slt t0, s2, s3

    beq t0, zero, :DoRead.head
    nop

    addu s3, s2, zero

    DoRead.head:
        lw a0, :Args.File(s0)
        setreg a1, :Ends.Buffer
        jal :Read
        addu a2, s3, zero

        blez v0, :DoRead.first
        nop

        setreg t0, :Ends
        sw v0, :Ends.HeadSize(t0)
        sw s1, :Ends.HeadAddress(t0)
        addu s5, v0, zero
        addu s1, s1, v0
        bne v0, s3, :DoRead.end             // the file ends here
        subu s2, s2, v0

    DoRead.next:
        blez s2, :DoRead.end
        addiu s3, zero, :Chunk

        slt t0, s2, s3
        beq t0, zero, :DoRead.chunk
        nop

        addu s3, s2, zero

    DoRead.chunk:
        lw a0, :Args.File(s0)
        setreg a1, :Buffer
        lw a1, $0(a1)
        jal :Read
        addu a2, s3, zero

        blez v0, :DoRead.first
        addu s4, v0, zero

        addu s5, s5, s4
        srl a2, s4, 4
        sll a2, a2, 4
        beq a2, zero, :DoRead.tail
        nop

        setreg a0, :Buffer
        lw a0, $0(a0)
        call SendData(a0, s1, a2)

    DoRead.tail:
        andi a2, s4, 15
        beq a2, zero, :DoRead.whole
        subu t1, s4, a2

        setreg t0, :Ends
        sw a2, :Ends.TailSize(t0)
        addu t2, s1, t1
        sw t2, :Ends.TailAddress(t0)
        setreg a1, :Buffer
        lw a1, $0(a1)
        addu a1, a1, t1
        jal :MemCopy
        addiu a0, t0, :Ends.Tail

        beq zero, zero, :DoRead.end
        nop

    DoRead.whole:
        addu s1, s1, s4
        beq s4, s3, :DoRead.next
        subu s2, s2, s4

        beq zero, zero, :DoRead.end
        nop

    DoRead.first:                           // an error counts if nothing came before it
        bne s5, zero, :DoRead.end
        nop

        addu s5, v0, zero

    DoRead.end:
        lw a1, :Args.Ends(s0)
        beq a1, zero, :DoRead.done
        nop

        setreg a0, :Ends
        call SendData(a0, a1, :Ends.Bytes)

    DoRead.done:
        return s5
}


//------------------------------------------------------------------------------
// The request brings the bytes in front of the first whole 16; the rest is fetched
//------------------------------------------------------------------------------
fnc DoWrite(EE a0) \s0,s1,s2,s3,s4
{
    s0 = a0
    s4 = 0                                  // bytes written
    lw s1, :Args.Address(s0)
    lw s2, :Args.Size(s0)
    lw s3, :Args.Head(s0)
    beq s3, zero, :DoWrite.next
    addiu a1, s0, :Args.HeadBytes

    lw a0, :Args.File(s0)
    jal :Write
    addu a2, s3, zero

    bltz v0, :DoWrite.first
    nop

    addu s4, v0, zero
    bne v0, s3, :DoWrite.end
    addu s1, s1, s3

    subu s2, s2, s3

    DoWrite.next:
        blez s2, :DoWrite.end
        addiu s3, zero, :Chunk

        slt t0, s2, s3
        beq t0, zero, :DoWrite.chunk
        nop

        addu s3, s2, zero

    DoWrite.chunk:
        addiu sp, sp, -$18
        sw zero, $10(sp)                    // wait for it
        setreg a0, :Fetch
        addu a1, s1, zero
        setreg a2, :Buffer
        lw a2, $0(a2)
        addiu a3, s3, 15
        srl a3, a3, 4
        jal :GetOtherData
        sll a3, a3, 4

        addiu sp, sp, $18
        bltz v0, :DoWrite.first
        nop

        lw a0, :Args.File(s0)
        setreg a1, :Buffer
        lw a1, $0(a1)
        jal :Write
        addu a2, s3, zero

        bltz v0, :DoWrite.first
        nop

        addu s4, s4, v0
        addu s1, s1, v0
        beq v0, s3, :DoWrite.next
        subu s2, s2, v0

        beq zero, zero, :DoWrite.end
        nop

    DoWrite.first:
        bne s4, zero, :DoWrite.end
        nop

        addu s4, v0, zero

    DoWrite.end:
        return s4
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
// Memory of the IOP for the EE
//==============================================================================

fnc MemoryServer(void)
{
    jal :InitRpc
    addu a0, zero, zero

    jal :GetThreadId
    nop

    setreg a0, :MemoryQueue
    jal :SetRpcQueue
    addu a1, v0, zero

    addiu sp, sp, -$20                      // server, number, function, buffer, cancel, buffer, queue
    sw zero, $10(sp)
    sw zero, $14(sp)
    setreg t0, :MemoryQueue
    sw t0, $18(sp)
    setreg a0, :MemoryServerData
    setreg a1, $80000003
    setreg a2, :MemoryAnswer
    setreg a3, :MemoryRequest
    jal :RegisterRpc
    nop

    addiu sp, sp, $20
    setreg a0, :MemoryQueue
    jal :RpcLoop
    nop
}


//------------------------------------------------------------------------------
// MemoryAnswer(function, request, size): 1 = allocate, 2 = free, 3 = load a file.
// Returns the address of the answer, one word, or 0 for an unknown function
//------------------------------------------------------------------------------
fnc MemoryAnswer(EE a0, EE a1, EE a2)
{
    addiu t0, zero, 1
    beq a0, t0, :MemoryAnswer.allocate
    addiu t0, zero, 2

    beq a0, t0, :MemoryAnswer.free
    addiu t0, zero, 3

    beq a0, t0, :MemoryAnswer.load
    addu v0, zero, zero

    beq zero, zero, :MemoryAnswer.end
    nop

    MemoryAnswer.allocate:
        addu a0, zero, zero                 // the first place that is large enough
        lw a1, $0(a1)
        jal :AllocMemory
        addu a2, zero, zero

        beq zero, zero, :MemoryAnswer.store
        nop

    MemoryAnswer.free:
        jal :FreeMemory
        lw a0, $0(a1)

        beq v0, zero, :MemoryAnswer.store
        nop

        beq zero, zero, :MemoryAnswer.store
        addiu v0, zero, -1

    MemoryAnswer.load:
        lw a0, $0(a1)
        call LoadFile(a0, :MemoryRequest.name)

    MemoryAnswer.store:
        setreg t0, :MemoryResult
        sw v0, $0(t0)
        addu v0, t0, zero

    MemoryAnswer.end:
        nop
}


//------------------------------------------------------------------------------
// LoadFile(address, name): the whole file to an address; 0 or -1
//------------------------------------------------------------------------------
fnc LoadFile(EE a0, EE a1) \s0,s1,s2
{
    s0 = a0
    addu a0, a1, zero
    jal :Open
    addiu a1, zero, 1

    s1 = v0
    if (s1 < 0)
    {
        return -1
    }

    addu a0, s1, zero
    addu a1, zero, zero
    jal :Lseek
    addiu a2, zero, 2

    s2 = v0                                 // size
    addu a0, s1, zero
    addu a1, zero, zero
    jal :Lseek
    addu a2, zero, zero

    addu a0, s1, zero
    addu a1, s0, zero
    jal :Read
    addu a2, s2, zero

    subu s2, v0, s2                         // 0 when everything came
    jal :Close
    addu a0, s1, zero

    if (s2 != zero)
    {
        return -1
    }

    return 0
}


//==============================================================================
// Memory
//==============================================================================

Buffer:                                     // address of :Chunk bytes
    hexcode 0

State:
    hexcode 0

Transfer:                                   // address, EE address, size, attributes
    addradd 12

memalign 16
Result:
    addradd 12

Ends:
    addradd 12

Ends.Buffer:                                // the head's 16 bytes, then the tail's
    addradd 28

Entry:                                      // of a directory: status (40 bytes), name, 1 word
    addradd 300

memalign 16
Fetch:                                      // for GetOtherData
    addradd 60

Queue:
    addradd 28

ServerData:
    addradd 76

memalign 16
Request:                                    // the largest, ioctl, is $410 bytes
    addradd 1052

MemoryResult:
    addradd 4

MemoryQueue:
    addradd 28

MemoryServerData:
    addradd 76

memalign 16
MemoryRequest:                              // address or size
    addradd 0

MemoryRequest.name:
    addradd 252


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

MemCopy:
    hexcode $03e00008
    hexcode $2400000c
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

Write:
    hexcode $03e00008
    hexcode $24000007

Lseek:
    hexcode $03e00008
    hexcode $24000008

Ioctl:
    hexcode $03e00008
    hexcode $24000009

Remove:
    hexcode $03e00008
    hexcode $2400000a

MakeDir:
    hexcode $03e00008
    hexcode $2400000b

RemoveDir:
    hexcode $03e00008
    hexcode $2400000c

OpenDir:
    hexcode $03e00008
    hexcode $2400000d

CloseDir:
    hexcode $03e00008
    hexcode $2400000e

ReadDir:
    hexcode $03e00008
    hexcode $2400000f

GetStat:
    hexcode $03e00008
    hexcode $24000010

ChangeStat:
    hexcode $03e00008
    hexcode $24000011

Format:
    hexcode $03e00008
    hexcode $24000012

AddDrv:
    hexcode $03e00008
    hexcode $24000014

DelDrv:
    hexcode $03e00008
    hexcode $24000015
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

GetOtherData:
    hexcode $03e00008
    hexcode $24000017
    hexcode 0
    hexcode 0
