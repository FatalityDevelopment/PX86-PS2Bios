/*******************************************************************************
 PS2IPS - the EE uses the sockets of PS2IP (SIF server $0b0125f2)

 One request is served after the
 other, as the EE's library sends them; one that waits keeps the others waiting.
 ******************************************************************************/

ModuleId:
    hexcode :ModuleId.name
    hexcode $00000101

string ModuleId.name "ps2ip_service"


//------------------------------------------------------------------------------
define Line             $40                 // a cache line of the EE
define Chunk            $4000               // received or sent at once
define ChunkRoom        $4080               // and a line in front of and behind it
define Chunk.Lines      $3fc0               // without the last line

define Io.Socket        $0                  // requests to receive and to send
define Io.Size          $4
define Io.Flags         $8
define Io.Address       $c                  // on the EE
define Io.Ends          $10                 // receiving: where the EE wants the ends
define Io.Peer          $10                 // sending: an address of 16 bytes
define Io.Head          $20                 // sending: how many bytes come along
define Io.HeadBytes     $24

define Ends.HeadSize    $0                  // bytes in front of and behind the whole lines;
define Ends.TailSize    $4                  // the EE copies them itself
define Ends.HeadAddress $8
define Ends.TailAddress $c
define Ends.Head        $10
define Ends.Tail        $50
define Ends.Bytes       $90

define Named.Peer       $4                  // requests with an address: socket or result, address, size
define Named.Size       $14

define Pick.Time        $4                  // select: highest number + 1 or result, time or 0,
define Pick.Seconds     $8                  // seconds, microseconds, sets or 0, sets of 16 bits
define Pick.Which       $10
define Pick.Sets        $1c

define Peer.Bytes       16
define Option.Most      128


//==============================================================================
// Start
//==============================================================================

fnc Start(void)
{
    addiu a0, zero, 1                       // from the top of memory
    addiu a1, zero, :ChunkRoom
    jal :AllocMemory
    addu a2, zero, zero

    beq v0, zero, :Start.fail
    addiu t0, v0, 63

    srl t0, t0, 6                           // whole lines
    sll t0, t0, 6
    setreg t1, :Buffer
    sw t0, $0(t1)
    setreg t1, :Memory
    sw v0, $0(t1)
    setreg a0, :ServerParam
    jal :CreateThread
    nop

    bltz v0, :Start.free
    addu a0, v0, zero

    jal :StartThread
    addu a1, zero, zero

    return 0

    Start.free:
        setreg a0, :Memory
        jal :FreeMemory
        lw a0, $0(a0)

    Start.fail:
        return 1
}

ServerParam:                                // attributes, option, entry, stack size, priority
    hexcode $02000000
    hexcode 0
    hexcode :Server
    hexcode $1000
    hexcode $40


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
    setreg a1, $0b0125f2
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
// Answer(function, request, size): address of the answer, or 0 for an unknown function.
// Without another one the answer is the function's result
//------------------------------------------------------------------------------
fnc Answer(EE a0, EE a1, EE a2)
{
    addiu t0, a0, -1
    sltiu t1, t0, 21
    beq t1, zero, :Answer.none
    sll t0, t0, 2

    setreg t1, :Functions
    addu t0, t0, t1
    lw t9, $0(t0)
    jalr t9
    addu a0, a1, zero

    setreg t0, :Reply
    beq zero, zero, :Answer.end
    sw v0, $0(t0)

    Answer.none:
        addu t0, zero, zero

    Answer.end:
        addu v0, t0, zero
}

Functions:                                  // a0 = request
    hexcode :DoAccept                       // 1
    hexcode :DoBind                         // 2
    hexcode :DoClose                        // 3
    hexcode :DoConnect                      // 4
    hexcode :DoListen                       // 5
    hexcode :DoRecv                         // 6
    hexcode :DoRecvFrom                     // 7
    hexcode :DoSend                         // 8
    hexcode :DoSendTo                       // 9
    hexcode :DoSocket                       // 10
    hexcode :DoSetConfig                    // 11
    hexcode :DoGetConfig                    // 12
    hexcode :DoSelect                       // 13
    hexcode :DoIoctl                        // 14
    hexcode :DoGetSockName                  // 15
    hexcode :DoGetPeerName                  // 16
    hexcode :DoGetSockOpt                   // 17
    hexcode :DoSetSockOpt                   // 18
    hexcode :DoGetHost                      // 19
    hexcode :DoSetDns                       // 20
    hexcode :DoGetDns                       // 21


//==============================================================================
// Requests that go to PS2IP as they are
//==============================================================================

DoClose:
    j :Close
    lw a0, $0(a0)


//------------------------------------------------------------------------------
DoListen:                                   // socket, how many may wait
    lw a1, $4(a0)
    j :Listen
    lw a0, $0(a0)


//------------------------------------------------------------------------------
DoSocket:                                   // family, type, protocol
    lw a1, $4(a0)
    lw a2, $8(a0)
    j :Socket
    lw a0, $0(a0)


//------------------------------------------------------------------------------
DoBind:
    lw a2, :Named.Size(a0)
    addiu a1, a0, :Named.Peer
    j :Bind
    lw a0, $0(a0)


//------------------------------------------------------------------------------
DoConnect:
    lw a2, :Named.Size(a0)
    addiu a1, a0, :Named.Peer
    j :Connect
    lw a0, $0(a0)


//------------------------------------------------------------------------------
DoSetConfig:
    j :SetConfig
    nop


//------------------------------------------------------------------------------
DoSetDns:                                   // address, which one
    addu a1, a0, zero
    j :SetDns
    lbu a0, $4(a0)


//------------------------------------------------------------------------------
fnc DoSetSockOpt(EE a0)                                 // socket, level, name, size, value
{
    lw t0, $c(a0)
    sltiu t1, t0, :Option.Most+1
    if (t1 == zero)
    {
        return -1
    }

    addiu sp, sp, -$18
    sw t0, $10(sp)
    lw a1, $4(a0)
    lw a2, $8(a0)
    addiu a3, a0, $10
    jal :SetSockOpt
    lw a0, $0(a0)

    addiu sp, sp, $18
}


//==============================================================================
// Requests with a longer answer: its first word is the result
//==============================================================================

DoAccept:                                   // the answer: socket, address, size
    setreg t9, :Accept
    beq zero, zero, :Named
    nop


//------------------------------------------------------------------------------
DoGetSockName:
    setreg t9, :GetSockName
    beq zero, zero, :Named
    nop


//------------------------------------------------------------------------------
DoGetPeerName:
    setreg t9, :GetPeerName


//------------------------------------------------------------------------------
// Named(request; t9 = function(socket, address, address of its size))
//------------------------------------------------------------------------------
fnc Named(EE a0)
{
    setreg a1, :Reply.Peer
    sw zero, $0(a1)
    sw zero, $4(a1)
    sw zero, $8(a1)
    sw zero, $c(a1)
    addiu a2, a1, 16
    addiu t0, zero, :Peer.Bytes
    sw t0, $0(a2)
    jalr t9
    lw a0, $0(a0)
}


//------------------------------------------------------------------------------
// The answer: name, address, mask, gateway, DHCP, its state, hardware address. It has no
// result; everything is 0 for an unknown name
//------------------------------------------------------------------------------
fnc DoGetConfig(EE a0) \s0
{
    s0 = a0
    sb zero, $7(s0)
    setreg a0, :Reply
    addu a1, zero, zero
    jal :MemSet
    addiu a2, zero, 32

    addu a0, s0, zero
    setreg a1, :Reply
    jal :GetConfig
    nop

    setreg t0, :Reply
    lw v0, $0(t0)
}


//------------------------------------------------------------------------------
fnc DoSelect(EE a0) \s0,s1
{
    s0 = a0
    setreg s1, :Reply
    addu a0, s1, zero
    addu a1, s0, zero
    jal :MemCopy
    addiu a2, zero, 36

    lw a0, $0(s0)
    slti t0, a0, 17                         // the sets have 16 bits
    if (t0 == zero)
    {
        addiu a0, zero, 16
    }

    addiu t0, s1, :Pick.Sets
    lw a1, :Pick.Which(s1)
    if (a1 != zero)
    {
        addu a1, t0, zero
    }

    lw a2, :Pick.Which+4(s1)
    if (a2 != zero)
    {
        addiu a2, t0, 2
    }

    lw a3, :Pick.Which+8(s1)
    if (a3 != zero)
    {
        addiu a3, t0, 4
    }

    lw t1, :Pick.Time(s1)
    if (t1 != zero)
    {
        addiu t1, s1, :Pick.Seconds
    }

    addiu sp, sp, -$18
    jal :Select
    sw t1, $10(sp)

    addiu sp, sp, $18
}


//------------------------------------------------------------------------------
fnc DoIoctl(EE a0)                                      // socket, command, address or 0, value
{
    setreg t0, :Reply
    lw a1, $4(a0)
    lw t1, $8(a0)
    lw t2, $c(a0)
    sw a1, $4(t0)
    sw t1, $8(t0)
    sw t2, $c(t0)
    lw a0, $0(a0)
    jal :Ioctl
    addiu a2, t0, $c
}


//------------------------------------------------------------------------------
fnc DoGetSockOpt(EE a0)                                 // the answer: result, size, value
{
    setreg t0, :Reply
    addiu t1, zero, :Option.Most
    sw t1, $4(t0)
    addiu t1, t0, 4
    addiu sp, sp, -$18
    sw t1, $10(sp)
    lw a1, $4(a0)
    lw a2, $8(a0)
    addiu a3, t0, 8
    jal :GetSockOpt
    lw a0, $0(a0)

    addiu sp, sp, $18
}


//------------------------------------------------------------------------------
// The answer: 0 or 1, family and size of the address (2 bytes each), address
//------------------------------------------------------------------------------
fnc DoGetHost(EE a0)                                    // name of up to 256 bytes
{
    jal :GetHostByName
    sb zero, $ff(a0)

    setreg t0, :Reply
    beq v0, zero, :DoGetHost.none
    nop

    lw t1, $8(v0)
    lw t2, $c(v0)
    sh t1, $4(t0)
    sh t2, $6(t0)
    lw t1, $10(v0)
    lw t1, $0(t1)
    lw t1, $0(t1)
    sw t1, $8(t0)
    return 0

    DoGetHost.none:
        sw zero, $4(t0)
        sw zero, $8(t0)
        return 1
}


//------------------------------------------------------------------------------
fnc DoGetDns(EE a0)                                     // which one; the answer is the address
{
    jal :GetDns
    lbu a0, $0(a0)

    lw v0, $0(v0)
}


//==============================================================================
// Receiving
//==============================================================================

DoRecv:
    beq zero, zero, :Take
    addu a1, zero, zero


//------------------------------------------------------------------------------
DoRecvFrom:
    addiu a1, zero, 1


//------------------------------------------------------------------------------
// Take(request, 1 = the sender's address is wanted): DMA writes whole lines, so nothing
// else in the EE's memory is touched. What lies in front of the first and behind the last
// one goes to the EE in the Ends structure, which it reads after every call
//------------------------------------------------------------------------------
fnc Take(EE a0, EE a1) \s0,s1,s2,s3,s4
{
    s0 = a0
    s1 = a1
    setreg a0, :Ends
    addu a1, zero, zero
    jal :MemSet
    addiu a2, zero, :Ends.Bytes

    setreg a0, :Reply
    addu a1, zero, zero
    jal :MemSet
    addiu a2, zero, 20

    lw s2, :Io.Address(s0)
    subu t0, zero, s2
    andi s3, t0, 63                         // bytes up to the first line
    setreg t1, :Buffer
    lw t1, $0(t1)
    addiu t1, t1, :Line
    subu s4, t1, s3
    lw a2, :Io.Size(s0)
    slti t0, a2, :Chunk+1
    if (t0 == zero)
    {
        addiu a2, zero, :Chunk
    }

    addiu sp, sp, -$20
    sw zero, $10(sp)
    sw zero, $14(sp)
    if (s1 != zero)
    {
        setreg t0, :Reply.Peer
        sw t0, $10(sp)
        addiu t0, t0, 16
        sw t0, $14(sp)
        addiu t1, zero, :Peer.Bytes
        sw t1, $0(t0)
    }

    lw a3, :Io.Flags(s0)
    addu a1, s4, zero
    jal :RecvFrom
    lw a0, :Io.Socket(s0)

    addiu sp, sp, $20
    s1 = v0
    blez s1, :Take.ends
    slt t0, s1, s3

    if (t0 != zero)
    {
        addu s3, s1, zero
    }

    setreg t0, :Ends
    sw s3, :Ends.HeadSize(t0)
    sw s2, :Ends.HeadAddress(t0)
    addiu a0, t0, :Ends.Head
    addu a1, s4, zero
    jal :MemCopy
    addu a2, s3, zero

    addu s2, s2, s3
    addu s4, s4, s3
    subu t0, s1, s3
    andi s3, t0, 63
    subu a2, t0, s3                         // whole lines
    if (a2 != zero)
    {
        addu a0, s4, zero
        addu a1, s2, zero
        addu s2, s2, a2
        addu s4, s4, a2
        call SendData(a0, a1, a2)
    }

    setreg t0, :Ends
    sw s3, :Ends.TailSize(t0)
    sw s2, :Ends.TailAddress(t0)
    addiu a0, t0, :Ends.Tail
    addu a1, s4, zero
    jal :MemCopy
    addu a2, s3, zero

    Take.ends:
        lw a1, :Io.Ends(s0)
        if (a1 != zero)
        {
            setreg a0, :Ends
            call SendData(a0, a1, :Ends.Bytes)
        }

        return s1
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
// Sending
//==============================================================================

DoSend:
    beq zero, zero, :Give
    addu a1, zero, zero


//------------------------------------------------------------------------------
DoSendTo:
    addiu a1, a0, :Io.Peer


//------------------------------------------------------------------------------
// Give(request, address or 0): the request brings the bytes in front of the first line of
// the EE; the rest is fetched. A datagram goes out in one piece or not at all
//------------------------------------------------------------------------------
fnc Give(EE a0, EE a1) \s0,s1,s2,s3,s4,s5,s6
{
    s0 = a0
    s1 = a1
    s2 = 0                                  // bytes sent
    lw s3, :Io.Size(s0)                     // bytes left
    lw s4, :Io.Address(s0)
    lw s5, :Io.Head(s0)
    bltz s3, :Give.bad
    slti t0, s3, :Chunk+1

    if (t0 == zero)
    {
        call IsStream(s0)
        if (v0 == zero)
        {
            Give.bad:
                return -1
        }
    }

    sltu t0, s3, s5
    if (t0 != zero)
    {
        addu s5, s3, zero
    }

    sltiu t0, s5, :Line+1
    beq t0, zero, :Give.bad
    nop

    Give.next:                              // s5 bytes from the request, then lines of the EE
        setreg t0, :Buffer
        lw t0, $0(t0)
        addiu t0, t0, :Line
        subu a0, t0, s5
        addiu a1, s0, :Io.HeadBytes
        jal :MemCopy
        addu a2, s5, zero

        addiu s6, s5, :Chunk.Lines          // what follows starts with a whole line again
        slt t0, s3, s6
        if (t0 != zero)
        {
            addu s6, s3, zero
        }

        subu a3, s6, s5
        if (a3 != zero)
        {
            addiu a3, a3, 15
            srl a3, a3, 4
            sll a3, a3, 4
            addiu sp, sp, -$18
            sw zero, $10(sp)                // wait for it
            setreg a0, :Fetch
            addu a1, s4, s5
            setreg a2, :Buffer
            lw a2, $0(a2)
            jal :GetOtherData
            addiu a2, a2, :Line

            addiu sp, sp, $18
            bltz v0, :Give.stop
            nop
        }

        lw a0, :Io.Socket(s0)
        setreg a1, :Buffer
        lw a1, $0(a1)
        addiu a1, a1, :Line
        subu a1, a1, s5
        addu a2, s6, zero
        lw a3, :Io.Flags(s0)
        addiu t0, zero, :Peer.Bytes
        addiu sp, sp, -$18
        sw s1, $10(sp)
        jal :SendTo
        sw t0, $14(sp)

        addiu sp, sp, $18
        bltz v0, :Give.stop
        nop

        addu s2, s2, v0
        addu s4, s4, v0
        subu s3, s3, v0
        bne v0, s6, :Give.end               // no more room, and it does not wait
        addu s5, zero, zero

        bne s3, zero, :Give.next
        nop

    Give.end:
        return s2

    Give.stop:                              // an error counts if nothing went out before it
        bne s2, zero, :Give.end
        nop

        return -1
}


//------------------------------------------------------------------------------
fnc IsStream(EE a0)                                     // 1 if the request's socket is one
{
    addiu sp, sp, -$20
    addiu t0, zero, 4
    sw t0, $18(sp)
    addiu t0, sp, $18
    sw t0, $10(sp)
    addiu a1, zero, $fff                    // the type
    addiu a2, zero, $1008
    addiu a3, sp, $1c
    jal :GetSockOpt
    lw a0, :Io.Socket(a0)

    lw t0, $1c(sp)
    addiu sp, sp, $20
    xori t0, t0, 1
    or t0, t0, v0
    sltiu v0, t0, 1
}


//==============================================================================
// Memory
//==============================================================================

memalign 4
Memory:                                     // as allocated
    hexcode 0

Buffer:                                     // the first whole line in it
    hexcode 0

State:
    hexcode 0

Transfer:                                   // address, EE address, size, attributes
    addradd 12

memalign 16
Ends:
    addradd 140

memalign 16
Fetch:                                      // for GetOtherData
    addradd 60

Queue:
    addradd 28

ServerData:
    addradd 76

memalign 16
Request:                                    // the EE's largest is 256 bytes, its buffer 512
    addradd 508

Reply:                                      // the EE's largest is 136 bytes
    addradd 0

Reply.Peer:
    addradd 504


//==============================================================================
// Imports: magic, link, version, name, then a stub for each function
//==============================================================================

    hexcode $41e00000
    hexcode 0
    hexcode $00000206
    hexcode $69327370                       // "ps2ip"
    hexcode $00000070

Accept:
    hexcode $03e00008
    hexcode $24000004

Bind:
    hexcode $03e00008
    hexcode $24000005

Close:
    hexcode $03e00008
    hexcode $24000006

Connect:
    hexcode $03e00008
    hexcode $24000007

Listen:
    hexcode $03e00008
    hexcode $24000008

RecvFrom:
    hexcode $03e00008
    hexcode $2400000a

SendTo:
    hexcode $03e00008
    hexcode $2400000c

Socket:
    hexcode $03e00008
    hexcode $2400000d

Select:
    hexcode $03e00008
    hexcode $2400000e

Ioctl:
    hexcode $03e00008
    hexcode $2400000f

GetPeerName:
    hexcode $03e00008
    hexcode $24000010

GetSockName:
    hexcode $03e00008
    hexcode $24000011

GetSockOpt:
    hexcode $03e00008
    hexcode $24000012

SetSockOpt:
    hexcode $03e00008
    hexcode $24000013

SetConfig:
    hexcode $03e00008
    hexcode $24000014

GetConfig:
    hexcode $03e00008
    hexcode $24000015

GetHostByName:
    hexcode $03e00008
    hexcode $24000030

SetDns:
    hexcode $03e00008
    hexcode $24000034

GetDns:
    hexcode $03e00008
    hexcode $24000035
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

MemSet:
    hexcode $03e00008
    hexcode $2400000e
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
