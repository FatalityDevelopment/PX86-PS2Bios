/*******************************************************************************
 MCSERV - memory cards for the EE (SIF server $80000400)

 There are two sets of function numbers: the older one, $70 to $80, and the newer one,
 1 to $33 and $fe. Programs with either library work, since both are answered here. They differ in
 a few answers, which Style tells apart.
 ******************************************************************************/

ModuleId:
    hexcode :ModuleId.name
    hexcode $00000101

string ModuleId.name "mcserv"


//------------------------------------------------------------------------------
define Chunk            4096                // most bytes that go between the EE and mcman at once

define Desc.File        $00                 // a request about a file; for single pages: the page
define Desc.Port        $04
define Desc.Slot        $08
define Desc.Size        $0c
define Desc.Offset      $10
define Desc.Origin      $14                 // for Write: how many bytes come along in Data
define Desc.Buffer      $18                 // on the EE
define Desc.Ends        $1c                 // on the EE: where more of the answer goes
define Desc.Data        $20                 // 16 bytes

define Path.Port        $00                 // a request with a name
define Path.Slot        $04
define Path.Flags       $08
define Path.Most        $0c
define Path.Address     $10                 // on the EE
define Path.Name        $14                 // 1024 bytes

define Ends.HeadSize    $0                  // bytes in front of and behind the part that lies on
define Ends.TailSize    $4                  // whole blocks; the EE copies them itself
define Ends.HeadAddress $8
define Ends.TailAddress $c
define Ends.Head        $10                 // then the tail; both are 16 bytes, or 64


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
    hexcode $68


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
    setreg a1, $80000400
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
// Answer(function, request, size): address of the answer
//------------------------------------------------------------------------------
fnc Answer(EE a0, EE a1, EE a2)
{
    setreg t0, :Functions
    setreg t1, :Functions.end

    Answer.look:
        lhu t2, $0(t0)
        beq t2, a0, :Answer.found
        lhu t3, $2(t0)

        addiu t0, t0, 8
        bne t0, t1, :Answer.look
        nop

        beq zero, zero, :Answer.end         // unknown: the last answer once more
        nop

    Answer.found:
        setreg t1, :Style
        sw t3, $0(t1)
        lw t9, $4(t0)
        jalr t9
        addu a0, a1, zero

        setreg t0, :Result
        sw v0, $0(t0)

    Answer.end:
        setreg v0, :Result
}


//------------------------------------------------------------------------------
Functions:                                  // number, 1 in the upper half for the first set
    hexcode $00000001
    hexcode :DoGetInfo
    hexcode $00000002
    hexcode :DoOpen
    hexcode $00000003
    hexcode :DoClose
    hexcode $00000004
    hexcode :DoSeek
    hexcode $00000005
    hexcode :DoRead
    hexcode $00000006
    hexcode :DoWrite
    hexcode $0000000a
    hexcode :DoFlush
    hexcode $0000000c
    hexcode :DoChDir
    hexcode $0000000d
    hexcode :DoGetDir
    hexcode $0000000e
    hexcode :DoSetInfo
    hexcode $0000000f
    hexcode :DoDelete
    hexcode $00000010
    hexcode :DoFormat
    hexcode $00000011
    hexcode :DoUnformat
    hexcode $00000012
    hexcode :DoEntSpace
    hexcode $00000014
    hexcode :DoNothing
    hexcode $00000033
    hexcode :DoNothing
    hexcode $00010070
    hexcode :DoInit
    hexcode $00010071
    hexcode :DoOpen
    hexcode $00010072
    hexcode :DoClose
    hexcode $00010073
    hexcode :DoRead
    hexcode $00010074
    hexcode :DoWrite
    hexcode $00010075
    hexcode :DoSeek
    hexcode $00010076
    hexcode :DoGetDir
    hexcode $00010077
    hexcode :DoFormat
    hexcode $00010078
    hexcode :DoGetInfo
    hexcode $00010079
    hexcode :DoDelete
    hexcode $0001007a
    hexcode :DoFlush
    hexcode $0001007b
    hexcode :DoChDir
    hexcode $0001007c
    hexcode :DoSetInfo
    hexcode $0001007d
    hexcode :DoErase
    hexcode $0001007e
    hexcode :DoReadPage
    hexcode $0001007f
    hexcode :DoWritePage
    hexcode $00010080
    hexcode :DoUnformat
    hexcode $000000fe
    hexcode :DoInit

Functions.end:
    hexcode 0


//==============================================================================
// Requests that go to mcman as they are
//==============================================================================

DoNothing:                                  // priority of the server, check a block
    jr ra
    addu v0, zero, zero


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
DoOpen:
    addiu a2, a0, :Path.Name
    lw a1, :Path.Slot(a0)
    lw a3, :Path.Flags(a0)
    j :Open
    lw a0, :Path.Port(a0)


//------------------------------------------------------------------------------
DoClose:
    j :Close
    lw a0, :Desc.File(a0)


//------------------------------------------------------------------------------
DoFlush:
    j :Flush
    lw a0, :Desc.File(a0)


//------------------------------------------------------------------------------
DoSeek:
    lw a1, :Desc.Offset(a0)
    lw a2, :Desc.Origin(a0)
    j :Seek
    lw a0, :Desc.File(a0)


//------------------------------------------------------------------------------
DoDelete:
    addiu a2, a0, :Path.Name
    lw a1, :Path.Slot(a0)
    lw a3, :Path.Flags(a0)
    j :Delete
    lw a0, :Path.Port(a0)


//------------------------------------------------------------------------------
DoEntSpace:
    addiu a2, a0, :Path.Name
    lw a1, :Path.Slot(a0)
    j :EntSpace
    lw a0, :Path.Port(a0)


//------------------------------------------------------------------------------
DoFormat:
    lw a1, :Desc.Slot(a0)
    j :Format
    lw a0, :Desc.Port(a0)


//------------------------------------------------------------------------------
DoUnformat:
    lw a1, :Desc.Slot(a0)
    j :Unformat
    lw a0, :Desc.Port(a0)


//------------------------------------------------------------------------------
DoErase:                                    // a block
    lw a1, :Desc.Offset(a0)
    addu a2, zero, zero
    addu a3, zero, zero
    j :EraseBlock
    lw a0, :Desc.Port(a0)


//==============================================================================
// Requests that bring something to the EE or fetch it
//==============================================================================

//------------------------------------------------------------------------------
// The kind of card, its free clusters and whether it is formatted. The first set of
// functions asks in the order kind, free, formatted, the other one the other way.
//------------------------------------------------------------------------------
fnc DoGetInfo(EE a0) \s0,s1,s2
{
    s0 = a0
    setreg s2, :Ends
    lw a1, :Desc.Slot(s0)
    jal :Detect
    lw a0, :Desc.Port(s0)

    s1 = v0
    lw a1, :Desc.Slot(s0)
    jal :GetType
    lw a0, :Desc.Port(s0)

    sw v0, $0(s2)
    sw zero, $4(s2)
    lw t0, :Desc.Offset(s0)
    if (t0 != zero)
    {
        lw a1, :Desc.Slot(s0)
        jal :FreeClusters
        lw a0, :Desc.Port(s0)

        sw v0, $4(s2)
    }

    lw a1, :Desc.Slot(s0)
    jal :GetFormat
    lw a0, :Desc.Port(s0)

    slt t0, zero, v0
    sw t0, $90(s2)
    lw a1, :Desc.Ends(s0)
    if (a1 != zero)
    {
        setreg t0, :Style
        lw t0, $0(t0)
        addiu a2, zero, 192
        beq t0, zero, :DoGetInfo.send
        nop

        addiu a2, zero, 64

        DoGetInfo.send:
            call SendData(s2, a1, a2)
    }

    return s1
}


//------------------------------------------------------------------------------
fnc DoChDir(EE a0) \s0,s1
{
    s0 = a0
    lw s1, :Path.Address(s0)
    addiu a2, s0, :Path.Name
    lw a1, :Path.Slot(s0)
    lw a0, :Path.Port(s0)
    setreg a3, :Buffer
    jal :ChDir
    lw a3, $0(a3)

    s0 = v0
    if (s0 == zero)
    {
        if (s1 != zero)
        {
            setreg a0, :Buffer
            jal :StrLen
            lw a0, $0(a0)

            addiu a2, v0, 16                // with its end, in whole 16 bytes
            srl a2, a2, 4
            sll a2, a2, 4
            setreg a0, :Buffer
            lw a0, $0(a0)
            call SendData(a0, s1, a2)
        }
    }

    return s0
}


//------------------------------------------------------------------------------
// Entries of 64 bytes, as many at a time as fit into the buffer
//------------------------------------------------------------------------------
fnc DoGetDir(EE a0) \s0,s1,s2,s3,s4
{
    s0 = a0
    lw s1, :Path.Address(s0)
    lw s2, :Path.Most(s0)
    lw s4, :Path.Flags(s0)
    addu s3, zero, zero                     // how many there were

    DoGetDir.next:
        subu t0, s2, s3
        slti t1, t0, 64                     // Chunk / 64
        bne t1, zero, :DoGetDir.size
        nop

        addiu t0, zero, 64

    DoGetDir.size:
        addiu sp, sp, -$20
        sw t0, $10(sp)
        sw t0, $18(sp)
        setreg t1, :Buffer
        lw t1, $0(t1)
        sw t1, $14(sp)
        lw a0, :Path.Port(s0)
        lw a1, :Path.Slot(s0)
        addiu a2, s0, :Path.Name
        jal :GetDir
        addu a3, s4, zero

        lw t0, $18(sp)
        addiu sp, sp, $20
        blez v0, :DoGetDir.last
        nop

        addu s4, v0, zero
        sll a2, s4, 6
        sll a1, s3, 6
        addu a1, a1, s1
        addu s3, s3, s4
        subu s4, t0, s4                     // 0: there may be more
        setreg a0, :Buffer
        lw a0, $0(a0)
        call SendData(a0, a1, a2)
        bne s4, zero, :DoGetDir.end
        slt t0, s3, s2

        bne t0, zero, :DoGetDir.next
        addiu s4, zero, 1                   // it goes on behind the last ones

        beq zero, zero, :DoGetDir.end
        nop

    DoGetDir.last:
        bne s3, zero, :DoGetDir.end
        nop

        addu s3, v0, zero

    DoGetDir.end:
        return s3
}


//------------------------------------------------------------------------------
fnc DoSetInfo(EE a0) \s0
{
    s0 = a0
    lw a1, :Path.Address(s0)
    setreg a0, :Buffer
    lw a0, $0(a0)
    call FetchData(a0, a1, 64)
    if (v0 < 0)
    {
        return v0
    }

    addiu sp, sp, -$18
    lw t0, :Path.Flags(s0)
    sw t0, $10(sp)
    lw a0, :Path.Port(s0)
    lw a1, :Path.Slot(s0)
    addiu a2, s0, :Path.Name
    setreg a3, :Buffer
    jal :SetInfo
    lw a3, $0(a3)

    addiu sp, sp, $18
}


//==============================================================================
// Reading and writing
//==============================================================================

//------------------------------------------------------------------------------
// Data reaches the EE by DMA in whole blocks only: 16 bytes for the first set of
// functions, 64 for the other. What lies in front of the first block and behind the
// last one goes there in the Ends structure.
//------------------------------------------------------------------------------
fnc DoRead(EE a0) \s0,s1,s2,s3,s4,s5
{
    s0 = a0
    addu s5, zero, zero                     // bytes read
    call ClearEnds()
    lw s1, :Desc.Buffer(s0)
    lw s2, :Desc.Size(s0)
    jal :BlockMask
    nop

    subu s3, zero, s1
    and s3, s3, v0
    beq s3, zero, :DoRead.next
    slt t0, s2, s3

    beq t0, zero, :DoRead.head
    nop

    addu s3, s2, zero

    DoRead.head:
        setreg a1, :Ends
        addiu a1, a1, :Ends.Head
        lw a0, :Desc.File(s0)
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
        setreg a1, :Buffer
        lw a1, $0(a1)
        lw a0, :Desc.File(s0)
        jal :Read
        addu a2, s3, zero

        blez v0, :DoRead.first
        addu s4, v0, zero

        addu s5, s5, s4
        call SendBlocks(s1, s4)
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
        call SendEnds(s0)
        return s5
}


//------------------------------------------------------------------------------
BlockMask:
    setreg t0, :Style
    lw t0, $0(t0)
    bne t0, zero, :BlockMask.end
    addiu v0, zero, 15

    addiu v0, zero, 63

    BlockMask.end:
        jr ra
        nop


//------------------------------------------------------------------------------
fnc ClearEnds(void)
{
    setreg t0, :Ends
    sw zero, :Ends.HeadSize(t0)
    sw zero, :Ends.TailSize(t0)
    sw zero, :Ends.HeadAddress(t0)
    sw zero, :Ends.TailAddress(t0)
}


//------------------------------------------------------------------------------
// SendEnds(request): to where the request wants them
//------------------------------------------------------------------------------
fnc SendEnds(EE a0)
{
    lw a1, :Desc.Ends(a0)
    if (a1 != zero)
    {
        jal :BlockMask
        nop

        sll a2, v0, 1                       // two blocks and 16 bytes
        addiu a2, a2, 18
        setreg a0, :Ends
        call SendData(a0, a1, a2)
    }
}


//------------------------------------------------------------------------------
// SendBlocks(EE address, size): the buffer, from an address with whole blocks. A rest
// goes into the tail.
//------------------------------------------------------------------------------
fnc SendBlocks(EE a0, EE a1) \s0,s1,s2
{
    s0 = a0
    jal :BlockMask
    nop

    and s2, a1, v0
    subu s1, a1, s2
    if (s1 != zero)
    {
        setreg a0, :Buffer
        lw a0, $0(a0)
        call SendData(a0, s0, s1)
    }

    if (s2 != zero)
    {
        jal :BlockMask
        nop

        setreg t0, :Ends
        sw s2, :Ends.TailSize(t0)
        addu t1, s0, s1
        sw t1, :Ends.TailAddress(t0)
        addu a0, t0, v0
        addiu a0, a0, 17                    // behind the head
        setreg a1, :Buffer
        lw a1, $0(a1)
        addu a1, a1, s1
        jal :MemCopy
        addu a2, s2, zero
    }
}


//------------------------------------------------------------------------------
// The request brings the bytes in front of the first whole 16; the rest is fetched
//------------------------------------------------------------------------------
fnc DoWrite(EE a0) \s0,s1,s2,s3,s4
{
    s0 = a0
    addu s4, zero, zero                     // bytes written
    lw s1, :Desc.Buffer(s0)
    lw s2, :Desc.Size(s0)
    lw s3, :Desc.Origin(s0)
    beq s3, zero, :DoWrite.next
    lw a0, :Desc.File(s0)

    addiu a1, s0, :Desc.Data
    jal :Write
    addu a2, s3, zero

    addu s4, v0, zero
    bne v0, s3, :DoWrite.end
    nop

    DoWrite.next:
        blez s2, :DoWrite.end
        addiu s3, zero, :Chunk

        slt t0, s2, s3
        beq t0, zero, :DoWrite.chunk
        nop

        addu s3, s2, zero

    DoWrite.chunk:
        setreg a0, :Buffer
        lw a0, $0(a0)
        call FetchData(a0, s1, s3)
        bltz v0, :DoWrite.failed
        nop

        setreg a1, :Buffer
        lw a1, $0(a1)
        lw a0, :Desc.File(s0)
        jal :Write
        addu a2, s3, zero

        bltz v0, :DoWrite.failed
        nop

        addu s4, s4, v0
        addu s1, s1, v0
        beq v0, s3, :DoWrite.next
        subu s2, s2, v0

        beq zero, zero, :DoWrite.end
        nop

    DoWrite.failed:
        addu s4, v0, zero

    DoWrite.end:
        return s4
}


//------------------------------------------------------------------------------
// A page of the card itself
//------------------------------------------------------------------------------
fnc DoReadPage(EE a0) \s0,s1,s2,s3
{
    s0 = a0
    call ClearEnds()
    setreg a3, :Buffer
    lw a3, $0(a3)
    lw a2, :Desc.File(s0)
    lw a1, :Desc.Slot(s0)
    jal :ReadPage
    lw a0, :Desc.Port(s0)

    s1 = v0
    if (s1 == zero)
    {
        lw s2, :Desc.Buffer(s0)
        jal :BlockMask
        subu s3, zero, s2

        and s3, s3, v0
        setreg t0, :Ends
        sw s3, :Ends.HeadSize(t0)
        sw s2, :Ends.HeadAddress(t0)
        addiu a0, t0, :Ends.Head
        setreg a1, :Buffer
        lw a1, $0(a1)
        jal :MemCopy
        addu a2, s3, zero

        setreg a0, :Buffer                  // the rest moves to the start of the buffer
        lw a0, $0(a0)
        addu a1, a0, s3
        addiu a2, zero, 512
        jal :MemMove
        subu a2, a2, s3

        addu a0, s2, s3
        addiu a1, zero, 512
        subu a1, a1, s3
        call SendBlocks(a0, a1)
    }

    call SendEnds(s0)
    return s1
}


//------------------------------------------------------------------------------
fnc DoWritePage(EE a0) \s0,s1
{
    s0 = a0
    lw a1, :Desc.Buffer(s0)
    setreg a0, :Buffer
    lw a0, $0(a0)
    call FetchData(a0, a1, 512)
    if (v0 < 0)
    {
        return v0
    }

    setreg t0, :Codes
    sw zero, $c(t0)
    for (s1 = 0; s1 < 4; s1 += 1)           // 3 bytes for each 128
    {
        setreg a0, :Buffer
        lw a0, $0(a0)
        sll t0, s1, 7
        addu a0, a0, t0
        setreg a1, :Codes
        addu a1, a1, s1
        sll t0, s1, 1
        jal :Checksum
        addu a1, a1, t0
    }

    addiu sp, sp, -$18
    setreg t0, :Codes
    sw t0, $10(sp)
    lw a0, :Desc.Port(s0)
    lw a1, :Desc.Slot(s0)
    lw a2, :Desc.File(s0)
    setreg a3, :Buffer
    jal :WritePage
    lw a3, $0(a3)

    addiu sp, sp, $18
}


//------------------------------------------------------------------------------
// FetchData(address, EE address, size): negative if it did not work
//------------------------------------------------------------------------------
fnc FetchData(EE a0, EE a1, EE a2)
{
    addiu sp, sp, -$18
    sw zero, $10(sp)                        // wait for it
    addiu a3, a2, 15
    srl a3, a3, 4
    sll a3, a3, 4
    addu a2, a0, zero
    setreg a0, :Fetch
    jal :GetOtherData
    nop

    addiu sp, sp, $18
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

Buffer:                                     // address of :Chunk bytes
    hexcode 0

Style:                                      // 1 = the first set of function numbers
    hexcode 0

State:
    hexcode 0

Codes:
    addradd 12

Transfer:                                   // address, EE address, size, attributes
    addradd 12

memalign 16
Result:                                     // and two versions
    addradd 12

Ends:                                       // the largest answer of this kind is 192 bytes
    addradd 188

memalign 16
Fetch:                                      // for GetOtherData
    addradd 60

Queue:
    addradd 28

ServerData:
    addradd 76

memalign 16
Request:
    addradd 1052


//==============================================================================
// Imports: magic, link, version, name, then a stub for each function
//==============================================================================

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
    hexcode $6d737973                       // "sysmem"
    hexcode $00006d65

AllocMemory:
    hexcode $03e00008
    hexcode $24000004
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

MemMove:
    hexcode $03e00008
    hexcode $2400000d
    hexcode 0
    hexcode 0

StrLen:
    hexcode $03e00008
    hexcode $2400001b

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
