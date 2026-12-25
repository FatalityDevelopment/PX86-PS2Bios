/*******************************************************************************
 PS2IP - TCP/IP for programs: library "ps2ip" with sockets, DHCP and DNS

 Below it is the library smapdrv, which carries Ethernet frames. One thread takes what
 comes in and looks after the times; calls of programs work in their own thread. Both
 hold a lock while they touch the state here, and give it back before they wait.

 Everything that comes from the network may be wrong on purpose: each part checks the
 lengths it uses against what is really there before it reads or copies.
 Addresses and ports are kept in the order of the network.
 ******************************************************************************/

ModuleId:
    hexcode :ModuleId.name
    hexcode $00000206

string ModuleId.name "ps2ip"


//------------------------------------------------------------------------------
define Pcb.Count        24                  // sockets, and connections without one
define Fd.Count         16
define Wait.Count       12
define Arp.Count        16
define Queue.Count      6                   // frames that wait for an ARP answer
define Datagram.Max     8872                // six frames
define Second           1125                // of the times here: the system clock / 32768
define Frame.Size       1520

define P.Type           $00                 // a socket or connection: 0 = free, 1 TCP, 2 UDP, 3 raw
define P.State          $04
define P.Fd             $08                 // -1 = no program has it
define P.Parent         $0c                 // the listening one it came from, until accept
define P.Local          $10                 // addresses
define P.Peer           $14
define P.LocalPort      $18                 // 16 bits
define P.PeerPort       $1a
define P.Options        $1c
define P.Error          $20                 // of the last call
define P.Broken         $24                 // why the connection ended
define P.Rx             $28                 // rings; a place in them is a sequence number and size - 1
define P.RxSize         $2c
define P.Tx             $30
define P.TxSize         $34
define P.Una            $38                 // sent and not confirmed from here
define P.Next           $3c                 // to send next
define P.Max            $40                 // the end of what was ever sent
define P.TxEnd          $44                 // the end of what the program gave
define P.Window         $48                 // the peer's
define P.Wl1            $4c                 // sequence and confirmation of the segment it came with
define P.Wl2            $50
define P.MaxWindow      $54
define P.RcvNext        $58
define P.RcvRead        $5c                 // the program has read up to here
define P.RcvEdge        $60                 // the end of the window we told
define P.Mss            $64
define P.Cwnd           $68
define P.Ssthresh       $6c
define P.Srtt           $70                 // times 8
define P.Var            $74                 // times 4
define P.Rto            $78
define P.RttTime        $7c                 // 0 = nothing is being measured
define P.RttSeq         $80
define P.Dup            $84
define P.Recover        $88
define P.Retries        $8c
define P.Flags          $90
define P.FinSeq         $94                 // where the peer's data ends
define P.SendTime       $98                 // times when something has to happen, 0 = never
define P.AckTime        $9c
define P.WaitTime       $a0
define P.Early          $a4                 // four pieces after a gap: start and end
define P.RcvTimeout     $c4                 // ms, 0 = none
define P.SndTimeout     $c8
define P.Linger         $cc                 // seconds, -1 = off
define P.Backlog        $d0
define P.Order          $d4                 // accept gives the oldest
define P.Protocol       $d8                 // raw. TCP: questions if the peer still lives
define P.Serial         $dc                 // another one each time it is used
define P.Size           $e0

define Type.Tcp         1
define Type.Udp         2
define Type.Raw         3

define St.Closed        1
define St.Listen        2
define St.SynSent       3
define St.SynReceived   4
define St.Established   5
define St.FinWait1      6
define St.FinWait2      7
define St.CloseWait     8
define St.Closing       9
define St.LastAck       10
define St.TimeWait      11

define F.AckNow         1
define F.FinQueued      2                   // no more data from the program
define F.FinKnown       4                   // FinSeq is valid
define F.FinGot         8                   // all data of the peer is here
define F.NoRead         16                  // the program does not want more
define F.Segment        32                  // one segment is not confirmed yet

define F.KnownNow       5                   // two of them
define F.FinBoth        12
define F.GotNow         9
define F.NoMore         24                  // nothing more to read

define O.NonBlock       1
define O.Broadcast      2
define O.KeepAlive      4
define O.Reuse          8
define O.NoDelay        16

define E.Io             5                   // errors
define E.Bad            9
define E.Again          11
define E.Memory         12
define E.Invalid        22
define E.Files          23
define E.Pipe           32
define E.NotSupported   95
define E.Reset          104
define E.NoBuffers      105
define E.Family         106
define E.NoOption       109
define E.Refused        111
define E.AddressInUse   112
define E.Aborted        113
define E.NetUnreach     114
define E.NetDown        115
define E.TimedOut       116
define E.HostUnreach    118
define E.InProgress     119
define E.Already        120
define E.NoDestination  121
define E.TooLong        122
define E.Protocol       123
define E.NoAddress      125
define E.Connected      127
define E.NotConnected   128

define N.Now            $00                 // the state of everything else
define N.Event          $04
define N.Lock           $08
define N.Rx             $0c                 // frames start 2 bytes further: then the IP header is aligned
define N.Tx             $10
define N.Pcbs           $14
define N.Queue          $18
define N.Address        $1c
define N.Mask           $20
define N.Gateway        $24
define N.Link           $28
define N.Mac            $2c
define N.IpId           $34
define N.Serial         $38
define N.SecondTime     $3c
define N.Seconds        $40
define N.IcmpLeft       $44                 // errors we may still send this second
define N.AckLeft        $48                 // answers to segments that do not fit
define N.HeadSize       $4c                 // for SendDatagram
define N.Head           $50
define N.Resolver       $58                 // semaphore of the DNS client
define N.NextHop        $5c
define N.Dns            $60                 // two servers
define N.Clock          $68                 // 8 bytes
define N.Random.Left    $70
define N.ResultBits     $74
define N.Work           $78                 // memory of the DNS client
define N.Waits          $80                 // tables
define N.Arps           $84
define N.Parts          $88
define N.HostData       $8c
define N.Conflict       $7c                 // somebody has the address DHCP asks about

define Q.Address        $00                 // a frame that waits
define Q.Length         $04
define Q.Frame          $08
define Q.Size           1528

define A.Address        $00                 // ARP
define A.State          $04                 // 0 = free, 1 = asked, 2 = known
define A.Time           $08                 // when it was asked, or when it ends
define A.Mac            $0c
define A.Tries          $12
define A.Size           $14

define X.Peer           $00                 // a segment to send
define X.Ports          $04
define X.Seq            $08
define X.Ack            $0c
define X.Flags          $10
define X.Window         $14
define X.Length         $18                 // of the data, which is there already

define W.Sema           $00                 // a thread that waits
define W.Used           $04
define W.Pcb            $08                 // 0 = any
define W.Time           $0c
define W.Woken          $10
define W.Size           $14


//==============================================================================
// Start
//==============================================================================

fnc Start(EE a0, EE a1) \s0,s1,s2,s3
{
    s0 = a0
    s1 = a1
    setreg a0, :Library
    jal :QueryLibrary
    nop

    if (v0 != zero)
    {
        return 1                            // there is one already
    }

    setreg s2, :N
    setreg a1, 20608                        // two frames, those that wait, the sockets, DNS
    addu a0, zero, zero
    jal :AllocMemory
    addu a2, zero, zero

    if (v0 == zero)
    {
        return 1
    }

    s3 = v0
    addu a0, v0, zero
    setreg a2, 20608
    jal :MemSet
    addu a1, zero, zero

    sw s3, :N.Pcbs(s2)
    addiu t0, s3, 5376
    sw t0, :N.Rx(s2)
    addiu t0, t0, 1528
    sw t0, :N.Tx(s2)
    addiu t0, t0, 1528
    sw t0, :N.Work(s2)
    addiu t0, t0, 1792
    sw t0, :N.Queue(s2)
    addiu t0, t0, 9168
    sw t0, :N.Waits(s2)
    addiu t0, t0, 240
    sw t0, :N.Arps(s2)
    addiu t0, t0, 320
    sw t0, :N.Parts(s2)
    addiu t0, t0, 384
    sw t0, :N.HostData(s2)

    setreg a0, :EventParam
    jal :CreateEvent
    nop

    sw v0, :N.Event(s2)
    setreg a0, :LockParam
    jal :CreateSema
    nop

    sw v0, :N.Lock(s2)
    setreg a0, :LockParam
    jal :CreateSema
    nop

    sw v0, :N.Resolver(s2)
    jal :Link.GetAddress
    addiu a0, s2, :N.Mac

    call Lock()
    call SeedRandom()
    jal :Random
    nop

    sw v0, :N.IpId(s2)
    addu a0, s0, zero
    jal :Arguments
    addu a1, s1, zero

    call Unlock()

    setreg a0, :OnFrame
    lw a1, :N.Event(s2)
    jal :Link.Open
    addu v0, zero, zero                     // without SMAP the sockets say what is wrong

    if (v0 != zero)
    {
        lw a0, :N.Pcbs(s2)
        jal :FreeMemory
        nop

        return 1
    }

    setreg a0, :Library
    jal :RegisterLibrary
    nop

    setreg a0, :ThreadParam
    jal :CreateThread
    nop

    addu a0, v0, zero
    jal :StartThread
    addu a1, zero, zero

    setreg a0, :TickTime
    setreg a1, :OnTick
    jal :SetAlarm
    lw a2, :N.Event(s2)

    return 0
}

ThreadParam:
    hexcode $02000000
    hexcode 0
    hexcode :Main
    hexcode $1000
    hexcode $28

EventParam:
    hexcode 2
    hexcode 0
    hexcode 0

LockParam:
    hexcode 1
    hexcode 0
    hexcode 1
    hexcode 1

TickTime:                                   // 10 ms
    hexcode 368640
    hexcode 0


//------------------------------------------------------------------------------
// Module arguments: address, mask and gateway. Without them DHCP asks for them.
//------------------------------------------------------------------------------
fnc Arguments(EE a0, EE a1) \s0,s1
{
    s0 = a1
    setreg s1, :N
    if (a0 < 4)
    {
        call DhcpStart()
        return 0
    }

    lw a0, $4(s0)
    jal :ParseAddress
    nop

    sw v0, :N.Address(s1)
    lw a0, $8(s0)
    jal :ParseAddress
    nop

    sw v0, :N.Mask(s1)
    lw a0, $c(s0)
    jal :ParseAddress
    nop

    sw v0, :N.Gateway(s1)
}


//------------------------------------------------------------------------------
fnc OnFrame(EE a0)                                      // in the interrupt
{
    jal :iSetEvent
    addiu a1, zero, 1
}


//------------------------------------------------------------------------------
fnc OnTick(EE a0)
{
    jal :iSetEvent
    addiu a1, zero, 2

    setreg v0, 368640                       // again
}


//------------------------------------------------------------------------------
fnc Main(void) \s0,s1
{
    setreg s0, :N
    while (1)
    {
        lw a0, :N.Event(s0)
        addiu a1, zero, 3
        addiu a2, zero, $11                 // one of them; clear all
        jal :WaitEvent
        addiu a3, s0, :N.ResultBits

        call Lock()
        addiu s1, zero, 16

        Main.frame:
            lw a0, :N.Rx(s0)
            addiu a0, a0, 2
            addiu a1, zero, :Frame.Size
            jal :Link.Receive
            addu v0, zero, zero             // what a missing SMAP leaves: nothing came

            beq v0, zero, :Main.empty
            nop

            if (v0 > 0)
            {
                jal :FrameInput
                addu a0, v0, zero
            }

            addiu s1, s1, -1
            bne s1, zero, :Main.frame
            nop

            call Unlock()                   // others may be waiting for the lock
            call Lock()
            beq zero, zero, :Main.frame
            addiu s1, zero, 16

        Main.empty:
            lw t0, :N.ResultBits(s0)
            andi t0, t0, 2
            if (t0 != zero)
            {
                call Timers()
            }

            call Unlock()
    }
}


//==============================================================================
// Lock, time, waiting
//==============================================================================

//------------------------------------------------------------------------------
fnc Lock(void)
{
    setreg t0, :N
    jal :WaitSema
    lw a0, :N.Lock(t0)

    setreg a0, :N
    jal :GetSystemTime
    addiu a0, a0, :N.Clock

    setreg t0, :N
    lw t1, :N.Clock(t0)
    lw t2, :N.Clock+4(t0)
    srl t1, t1, 15
    sll t2, t2, 17
    or t1, t1, t2
    sw t1, :N.Now(t0)
}


//------------------------------------------------------------------------------
fnc Unlock(void)
{
    setreg t0, :N
    jal :SignalSema
    lw a0, :N.Lock(t0)
}


//------------------------------------------------------------------------------
// After(a0): the time so many units from now, never 0. v0; changes t8 and t9
//------------------------------------------------------------------------------
After:
    setreg t8, :N
    lw t8, :N.Now(t8)
    addu v0, t8, a0
    jr ra
    ori v0, v0, 1


//------------------------------------------------------------------------------
// AfterMs(a0): the same with ms; 0 for 0
//------------------------------------------------------------------------------
AfterMs:
    beq a0, zero, :AfterMs.none
    lui t8, $0800

    sltu t9, a0, t8
    bne t9, zero, :AfterMs.short
    nop

    addu a0, t8, zero

    AfterMs.short:
        srl t9, a0, 3
        beq zero, zero, :After
        addu a0, a0, t9

    AfterMs.none:
        jr ra
        addu v0, zero, zero


//------------------------------------------------------------------------------
// WaitChange(socket or 0, time or 0): gives the lock back until something happens to the
// socket, or to any. 0, 1 = the time is over, -1 = the socket is gone.
//------------------------------------------------------------------------------
fnc WaitChange(EE a0, EE a1) \s0,s1,s2,s3
{
    s0 = a0
    s1 = a1
    addu s3, zero, zero
    if (s0 != zero)
    {
        lw s3, :P.Serial(s0)
    }

    setreg s2, :N
    lw s2, :N.Waits(s2)
    addiu t0, zero, :Wait.Count

    WaitChange.find:
        lw t1, :W.Used(s2)
        beq t1, zero, :WaitChange.found
        addiu t0, t0, -1

        bne t0, zero, :WaitChange.find
        addiu s2, s2, :W.Size

    call Unlock()                           // too many: look again a little later
    jal :DelayThread
    addiu a0, zero, 5000

    call Lock()
    beq zero, zero, :WaitChange.after
    nop

    WaitChange.found:
        lw t1, :W.Sema(s2)
        if (t1 == zero)
        {
            setreg a0, :WaitParam
            jal :CreateSema
            nop

            blez v0, :WaitChange.after
            sw v0, :W.Sema(s2)
        }

        addiu t0, zero, 1
        sw t0, :W.Used(s2)
        sw s0, :W.Pcb(s2)
        sw s1, :W.Time(s2)
        sw zero, :W.Woken(s2)
        call Unlock()
        jal :WaitSema
        lw a0, :W.Sema(s2)

        call Lock()
        sw zero, :W.Used(s2)

    WaitChange.after:
        if (s0 != zero)
        {
            lw t0, :P.Serial(s0)
            if (t0 != s3)
            {
                return -1
            }

            lw t0, :P.Fd(s0)
            if (t0 < 0)
            {
                return -1
            }
        }

    if (s1 != zero)
    {
        setreg t0, :N
        lw t0, :N.Now(t0)
        if (t0 >= s1)
        {
            return 1
        }
    }

    return 0
}

WaitParam:
    hexcode 0
    hexcode 0
    hexcode 0
    hexcode 1


//------------------------------------------------------------------------------
// Wake(socket): the threads that wait for it. With 0 those whose time is over
//------------------------------------------------------------------------------
fnc Wake(EE a0) \s0,s1,s2
{
    s0 = a0
    setreg s1, :N
    lw s1, :N.Waits(s1)
    for (s2 = 0; s2 < :Wait.Count; s2 += 1)
    {
        lw t0, :W.Used(s1)
        lw t1, :W.Woken(s1)
        beq t0, zero, :Wake.next
        lw t2, :W.Pcb(s1)

        bne t1, zero, :Wake.next
        lw t3, :W.Time(s1)

        if (s0 == zero)
        {
            beq t3, zero, :Wake.next
            nop

            setreg t4, :N
            lw t4, :N.Now(t4)
            subu t4, t4, t3
            bltz t4, :Wake.next
            nop
        }
        else
        {
            beq t2, zero, :Wake.it
            nop

            bne t2, s0, :Wake.next
            nop
        }

        Wake.it:
            addiu t0, zero, 1
            sw t0, :W.Woken(s1)
            jal :SignalSema
            lw a0, :W.Sema(s1)

        Wake.next:
            addiu s1, s1, :W.Size
    }
}


//------------------------------------------------------------------------------
// What has to happen at a time, every 10 ms
//------------------------------------------------------------------------------
fnc Timers(void) \s0,s1,s2
{
    setreg s2, :N
    lw s0, :N.Pcbs(s2)
    for (s1 = 0; s1 < :Pcb.Count; s1 += 1)
    {
        lw t0, :P.Type(s0)
        if (t0 == :Type.Tcp)
        {
            jal :TcpTimers
            addu a0, s0, zero
        }

        addiu s0, s0, :P.Size
    }

    call Wake(0)
    lw t0, :N.Now(s2)
    lw t1, :N.SecondTime(s2)
    subu t1, t0, t1
    sltiu t1, t1, :Second
    if (t1 != zero)
    {
        return 0
    }

    sw t0, :N.SecondTime(s2)
    lw t1, :N.Seconds(s2)
    addiu t1, t1, 1
    sw t1, :N.Seconds(s2)
    addiu t1, zero, 20
    sw t1, :N.IcmpLeft(s2)
    addiu t1, zero, 100
    sw t1, :N.AckLeft(s2)
    call ArpTimer()
    call PartTimer()
    jal :Link.GetLink
    addu v0, zero, zero                     // without SMAP there is no link

    lw t0, :N.Link(s2)
    sw v0, :N.Link(s2)
    if (t0 == zero)
    {
        if (v0 != zero)
        {
            call LinkUp()
        }
    }

    call DhcpTimer()
}


//------------------------------------------------------------------------------
// The cable is there (again): it may be another network
//------------------------------------------------------------------------------
fnc LinkUp(void)
{
    setreg a0, :N
    lw a0, :N.Arps(a0)
    addu a1, zero, zero
    jal :MemSet
    addiu a2, zero, 320

    setreg t0, :D
    lw t0, :D.State(t0)
    if (t0 != zero)
    {
        call DhcpLink()
        return 0
    }

    call Announce()
}


//==============================================================================
// Numbers nobody can guess: ChaCha20
//==============================================================================

//------------------------------------------------------------------------------
// Block(key, four words, sixteen words for the result)
//------------------------------------------------------------------------------
fnc Block(EE a0, EE a1, EE a2) \s0
{
    setreg t0, :Block.words
    for (t1 = 0; t1 < 4; t1 += 1)           // constants, key, counter and nonce
    {
        lw t2, $0(t0)
        lw t3, $0(a0)
        lw t4, $10(a0)
        lw t5, $0(a1)
        sw t2, $0(a2)
        sw t3, $10(a2)
        sw t4, $20(a2)
        sw t5, $30(a2)
        addiu t0, t0, 4
        addiu a0, a0, 4
        addiu a1, a1, 4
        addiu a2, a2, 4
    }

    addiu a2, a2, -16
    setreg a0, :Block.state
    for (t1 = 0; t1 < 64; t1 += 4)
    {
        addu t2, a2, t1
        lw t3, $0(t2)
        addu t2, a0, t1
        sw t3, $0(t2)
    }

    addiu s0, zero, 10

    Block.round:
        setreg a1, :Block.order
        addiu a3, a1, 32

    Block.quarter:
        lbu t0, $0(a1)
        lbu t1, $1(a1)
        lbu t2, $2(a1)
        lbu t3, $3(a1)
        addu t0, t0, a2
        addu t1, t1, a2
        addu t2, t2, a2
        addu t3, t3, a2
        lw t4, $0(t0)
        lw t5, $0(t1)
        lw t6, $0(t2)
        lw t7, $0(t3)
        addu t4, t4, t5
        xor t7, t7, t4
        srl t8, t7, 16
        sll t7, t7, 16
        or t7, t7, t8
        addu t6, t6, t7
        xor t5, t5, t6
        srl t8, t5, 20
        sll t5, t5, 12
        or t5, t5, t8
        addu t4, t4, t5
        xor t7, t7, t4
        srl t8, t7, 24
        sll t7, t7, 8
        or t7, t7, t8
        addu t6, t6, t7
        xor t5, t5, t6
        srl t8, t5, 25
        sll t5, t5, 7
        or t5, t5, t8
        sw t4, $0(t0)
        sw t5, $0(t1)
        sw t6, $0(t2)
        addiu a1, a1, 4
        bne a1, a3, :Block.quarter
        sw t7, $0(t3)

    addiu s0, s0, -1
    bne s0, zero, :Block.round
    nop

    for (t1 = 0; t1 < 64; t1 += 4)
    {
        addu t2, a2, t1
        lw t3, $0(t2)
        addu t4, a0, t1
        lw t4, $0(t4)
        addu t3, t3, t4
        sw t3, $0(t2)
    }
}

Block.words:
    hexcode $61707865
    hexcode $3320646e
    hexcode $79622d32
    hexcode $6b206574

Block.order:                                // byte places of the words of each quarter round
    hexcode $30201000
    hexcode $34241404
    hexcode $38281808
    hexcode $3c2c1c0c
    hexcode $3c281400
    hexcode $302c1804
    hexcode $34201c08
    hexcode $3824100c

Block.state:
    addradd 60


//------------------------------------------------------------------------------
// The key is the clock, the address, the time and date, and later when frames come
//------------------------------------------------------------------------------
fnc SeedRandom(void) \s0
{
    setreg s0, :Key
    setreg t0, :N
    lw t1, :N.Clock(t0)
    lw t2, :N.Clock+4(t0)
    lw t3, :N.Mac(t0)
    lw t4, :N.Mac+4(t0)
    sw t1, $0(s0)
    sw t2, $4(s0)
    sw t3, $8(s0)
    sw t4, $c(s0)
    setreg a0, :Text.Cdvdman
    jal :QueryLibrary
    nop

    if (v0 != zero)
    {
        lw t9, $60(v0)                      // place 24 of its table: read the clock
        jalr t9
        addiu a0, s0, $10
    }

    jal :Random                             // other numbers than the first ones for the second key
    nop

    setreg s0, :IsnKey

    SeedRandom.next:
        jal :Random
        nop

        sw v0, $0(s0)
        addiu s0, s0, 4
        setreg t0, :IsnKey+32
        bne s0, t0, :SeedRandom.next
        nop
}

Text.Cdvdman:                               // as in an import table: the name is at 12
    hexcode 0
    hexcode 0
    hexcode $00000101
    hexcode $64766463
    hexcode $6e616d76


//------------------------------------------------------------------------------
// Random(): a word. Each block gives the next key and eight words
//------------------------------------------------------------------------------
fnc Random(void) \s0,s1
{
    setreg s0, :N
    setreg s1, :Key
    lw t0, :N.Random.Left(s0)
    if (t0 == zero)
    {
        lw t0, :N.Clock(s0)
        lw t1, $1c(s1)
        addu t1, t1, t0
        sw t1, $1c(s1)
        addiu a1, s0, :N.Head               // whatever is there
        setreg a2, :Pool
        jal :Block
        addu a0, s1, zero

        setreg t0, :Pool
        for (t1 = 0; t1 < 32; t1 += 4)
        {
            addu t2, t0, t1
            lw t3, $0(t2)
            addu t2, s1, t1
            sw t3, $0(t2)
        }

        addiu t0, zero, 8
    }

    addiu t0, t0, -1
    sw t0, :N.Random.Left(s0)
    sll t0, t0, 2
    setreg t1, :Pool+32
    addu t1, t1, t0
    lw v0, $0(t1)
    sw zero, $0(t1)
}

memalign 4
Key:
    addradd 28

IsnKey:
    addradd 28

Pool:
    addradd 60


//==============================================================================
// Helpers. They change only v0, t8, t9 and their arguments
//==============================================================================

Swap:                                       // the other order of bytes
    srl v0, a0, 24
    sll t8, a0, 24
    or v0, v0, t8
    andi t8, a0, $ff00
    sll t8, t8, 8
    or v0, v0, t8
    srl t8, a0, 8
    andi t8, t8, $ff00
    jr ra
    or v0, v0, t8


//------------------------------------------------------------------------------
Swap16:
    srl v0, a0, 8
    andi v0, v0, $ff
    sll t8, a0, 8
    andi t8, t8, $ff00
    jr ra
    or v0, v0, t8


//------------------------------------------------------------------------------
// Sum(address, bytes, sum so far): the Internet checksum before it is inverted; 16 bits.
// Also changes t6 and t7
//------------------------------------------------------------------------------
Sum:
    addu v0, zero, zero
    blez a1, :Sum.end
    andi a3, a0, 1

    beq a3, zero, :Sum.even                 // an odd address: turn the result around at the end
    andi t8, a0, 2

    lbu v0, $0(a0)
    addiu a0, a0, 1
    sll v0, v0, 8
    addiu a1, a1, -1
    andi t8, a0, 2

    Sum.even:
        beq t8, zero, :Sum.aligned
        slti t9, a1, 2

        bne t9, zero, :Sum.tail
        nop

        lhu t8, $0(a0)
        addiu a0, a0, 2
        addiu a1, a1, -2
        addu v0, v0, t8

    Sum.aligned:
        slti t9, a1, 16

    Sum.four:
        bne t9, zero, :Sum.words
        slti t9, a1, 4

        lw t6, $0(a0)
        lw t7, $4(a0)
        lw t8, $8(a0)
        lw t9, $c(a0)
        addu v0, v0, t6
        sltu t6, v0, t6
        addu v0, v0, t6
        addu v0, v0, t7
        sltu t7, v0, t7
        addu v0, v0, t7
        addu v0, v0, t8
        sltu t8, v0, t8
        addu v0, v0, t8
        addu v0, v0, t9
        sltu t9, v0, t9
        addu v0, v0, t9
        addiu a0, a0, 16
        addiu a1, a1, -16
        beq zero, zero, :Sum.four
        slti t9, a1, 16

    Sum.words:
        bne t9, zero, :Sum.tail
        nop

        lw t8, $0(a0)
        addiu a0, a0, 4
        addu v0, v0, t8
        sltu t8, v0, t8
        addu v0, v0, t8
        addiu a1, a1, -4
        beq zero, zero, :Sum.words
        slti t9, a1, 4

    Sum.tail:
        slti t9, a1, 2
        bne t9, zero, :Sum.last
        nop

        lhu t8, $0(a0)
        addiu a0, a0, 2
        addiu a1, a1, -2
        addu v0, v0, t8
        sltu t8, v0, t8
        addu v0, v0, t8
        beq zero, zero, :Sum.tail
        nop

    Sum.last:
        beq a1, zero, :Sum.fold
        nop

        lbu t8, $0(a0)
        addu v0, v0, t8
        sltu t8, v0, t8
        addu v0, v0, t8

    Sum.fold:
        srl t8, v0, 16
        andi v0, v0, $ffff
        addu v0, v0, t8
        srl t8, v0, 16
        addu v0, v0, t8
        andi v0, v0, $ffff
        beq a3, zero, :Sum.end
        srl t8, v0, 8

        sll v0, v0, 8
        andi v0, v0, $ff00
        or v0, v0, t8

    Sum.end:
        srl t8, a2, 16
        andi a2, a2, $ffff
        addu a2, a2, t8
        addu v0, v0, a2
        srl t8, v0, 16
        andi v0, v0, $ffff
        addu v0, v0, t8
        srl t8, v0, 16
        jr ra
        addu v0, v0, t8


//------------------------------------------------------------------------------
// PseudoSum(address, address, protocol, length): start for the sums of TCP and UDP
//------------------------------------------------------------------------------
PseudoSum:
    srl t8, a0, 16
    andi a0, a0, $ffff
    addu v0, a0, t8
    srl t8, a1, 16
    andi a1, a1, $ffff
    addu v0, v0, t8
    addu v0, v0, a1
    addu a2, a2, a3
    srl t8, a2, 8
    andi t8, t8, $ff
    addu v0, v0, t8
    sll a2, a2, 8
    andi a2, a2, $ff00
    jr ra
    addu v0, v0, a2


//------------------------------------------------------------------------------
// RingIn, RingOut (ring, size, place, address, t0 = bytes): between a ring and memory.
// They call MemCpy: all other registers of a call change
//------------------------------------------------------------------------------
RingIn:
    beq zero, zero, :RingCopy
    addu t1, zero, zero

RingOut:
    addiu t1, zero, 1

fnc RingCopy(EE a0, EE a1, EE a2, EE a3) \s0,s1,s2,s3,s4,s5
{
    s0 = a0
    s1 = a3
    s2 = t0
    s3 = t1
    addiu t2, a1, -1
    and s4, a2, t2                          // place in the ring
    subu s5, a1, s4                         // up to its end
    while (s2 > 0)
    {
        if (s5 > s2)
        {
            s5 = s2
        }

        addu a0, s0, s4
        addu a1, s1, zero
        if (s3 != zero)
        {
            addu a1, a0, zero
            addu a0, s1, zero
        }

        jal :MemCpy
        addu a2, s5, zero

        addu s1, s1, s5
        subu s2, s2, s5
        addu s4, zero, zero
        s5 = s2
    }
}


//------------------------------------------------------------------------------
// IsBroadcast(address): 1 if it means everybody here
//------------------------------------------------------------------------------
IsBroadcast:
    setreg t8, :N
    lw t9, :N.Mask(t8)
    lw t8, :N.Address(t8)
    addiu v0, a0, 1
    beq v0, zero, :IsBroadcast.yes
    nor t9, t9, zero                        // the part of the host

    beq t9, zero, :IsBroadcast.no
    or t8, t8, t9

    bne t8, a0, :IsBroadcast.no
    nop

    IsBroadcast.yes:
        jr ra
        addiu v0, zero, 1

    IsBroadcast.no:
        jr ra
        addu v0, zero, zero


//==============================================================================
// Ethernet and ARP
//==============================================================================

//------------------------------------------------------------------------------
fnc FrameInput(EE a0) \s0,s1                            // its length; it is in N.Rx
{
    s0 = a0
    setreg t0, :N
    lw s1, :N.Rx(t0)
    lw t1, :N.Clock(t0)                     // when it came is one more thing nobody knows
    setreg t2, :Key
    lw t3, $18(t2)
    sll t4, t3, 7
    srl t3, t3, 25
    or t3, t3, t4
    xor t3, t3, t1
    sw t3, $18(t2)
    lhu t1, $e(s1)
    addiu a1, s0, -14
    if (t1 == $0608)
    {
        jal :ArpInput
        addu a0, a1, zero

        return 0
    }

    if (t1 == 8)
    {
        addiu a0, s1, 16
        call IpInput(a0, a1)
    }
}


//------------------------------------------------------------------------------
fnc ArpInput(EE a0) \s0,s1,s2,s3                        // bytes
{
    setreg s0, :N
    lw s1, :N.Rx(s0)
    addiu s1, s1, 16
    slti t0, a0, 28
    bne t0, zero, :ArpInput.end
    lw t1, $0(s1)

    setreg t2, $00080100                    // Ethernet and IP
    bne t1, t2, :ArpInput.end
    lhu t1, $4(s1)

    addiu t2, zero, $0406
    bne t1, t2, :ArpInput.end
    lbu t1, $8(s1)

    andi t1, t1, 1                          // from many: nonsense
    bne t1, zero, :ArpInput.end
    nop

    lwr s2, $e(s1)                          // whose
    lwl s2, $11(s1)
    lw s3, $18(s1)                          // for whom
    lw t0, :N.Address(s0)
    setreg t1, :D
    lw t2, :D.State(t1)
    if (t2 == :Dhcp.Checking)               // is somebody using what DHCP offers?
    {
        lw t2, :D.Offer(t1)
        if (t2 == s2)
        {
            addiu t2, zero, 1
            sw t2, :N.Conflict(s0)
        }
    }

    beq t0, zero, :ArpInput.end
    nop

    beq s2, zero, :ArpInput.ask             // a question if an address is free
    nop

    beq s2, t0, :ArpInput.end
    lw t2, :N.Mask(s0)

    xor t1, s2, t0
    and t1, t1, t2
    bne t1, zero, :ArpInput.end             // not from here
    addu a0, s2, zero

    jal :IsBroadcast
    nop

    bne v0, zero, :ArpInput.end
    nop

    jal :FindArp
    addu a0, s2, zero

    if (v0 == zero)
    {
        lw t0, :N.Address(s0)
        bne s3, t0, :ArpInput.end           // not our business
        nop

        lhu t0, $6(s1)
        addiu t1, zero, $100
        bne t0, t1, :ArpInput.end           // an answer nobody asked for
        nop

        jal :NewArp
        addu a0, s2, zero
    }

    addiu a1, s1, 8
    jal :Learn
    addu a0, v0, zero


    ArpInput.ask:
        lhu t0, $6(s1)
        addiu t1, zero, $100
        bne t0, t1, :ArpInput.end
        lw t0, :N.Address(s0)

        bne s3, t0, :ArpInput.end
        addiu a1, s1, 8

        addiu a0, zero, $200
        lw a3, :N.Address(s0)
        jal :SendArp
        addu a2, s2, zero

    ArpInput.end:
        nop
}


//------------------------------------------------------------------------------
fnc FindArp(EE a0) \-none
{
    setreg v0, :N
    lw v0, :N.Arps(v0)
    addiu t0, zero, :Arp.Count

    FindArp.next:
        lw t1, :A.State(v0)
        beq t1, zero, :FindArp.other
        lw t1, :A.Address(v0)

        beq t1, a0, :FindArp.end
        nop

    FindArp.other:
        addiu t0, t0, -1
        bne t0, zero, :FindArp.next
        addiu v0, v0, :A.Size

    addu v0, zero, zero

    FindArp.end:
        nop
}


//------------------------------------------------------------------------------
// NewArp(address): a place in the table, asked for now: a free one, or the one that ends
// first. The gateway stays.
//------------------------------------------------------------------------------
fnc NewArp(EE a0) \s0
{
    s0 = a0
    setreg t0, :N
    lw t7, :N.Gateway(t0)
    lw t6, :N.Now(t0)
    setreg t0, :N
    lw t0, :N.Arps(t0)
    addu v0, zero, zero
    for (t1 = 0; t1 < :Arp.Count; t1 += 1)
    {
        lw t2, :A.State(t0)
        if (t2 == zero)
        {
            addu v0, t0, zero
            break
        }

        lw t3, :A.Address(t0)
        beq t3, t7, :NewArp.next
        lw t3, :A.Time(t0)

        subu t3, t3, t6
        if (v0 != zero)
        {
            subu t4, t3, t5
            bgez t4, :NewArp.next
            nop
        }

        addu v0, t0, zero
        addu t5, t3, zero

        NewArp.next:
            addiu t0, t0, :A.Size
    }

    sw s0, :A.Address(v0)
    addiu t0, zero, 1
    sw t0, :A.State(v0)
    sh zero, :A.Tries(v0)
    addiu t6, t6, :Second
    sw t6, :A.Time(v0)
}


//------------------------------------------------------------------------------
// Learn(entry, hardware address): now frames for it can go
//------------------------------------------------------------------------------
fnc Learn(EE a0, EE a1) \s0,s1,s2
{
    s0 = a0
    lhu t0, $0(a1)
    lhu t1, $2(a1)
    lhu t2, $4(a1)
    sh t0, :A.Mac(s0)
    sh t1, :A.Mac+2(s0)
    sh t2, :A.Mac+4(s0)
    addiu t0, zero, 2
    sw t0, :A.State(s0)
    setreg t0, :N
    lw s1, :N.Queue(t0)
    lw t1, :N.Now(t0)
    setreg t2, 337500                       // for 5 minutes
    addu t1, t1, t2
    sw t1, :A.Time(s0)
    for (s2 = 0; s2 < :Queue.Count; s2 += 1)
    {
        lw t0, :A.Address(s0)
        lw t1, :Q.Address(s1)
        if (t0 == t1)
        {
            sw zero, :Q.Address(s1)
            lhu t0, :A.Mac(s0)
            lhu t1, :A.Mac+2(s0)
            lhu t2, :A.Mac+4(s0)
            sh t0, :Q.Frame+2(s1)
            sh t1, :Q.Frame+4(s1)
            sh t2, :Q.Frame+6(s1)
            addiu a0, s1, :Q.Frame+2
            jal :Link.Send
            lw a1, :Q.Length(s1)
        }

        addiu s1, s1, :Q.Size
    }
}


//------------------------------------------------------------------------------
// SendArp(operation, hardware address or 0 = all, address, from which address)
//------------------------------------------------------------------------------
fnc SendArp(EE a0, EE a1, EE a2, EE a3) \s0
{
    setreg t0, :N
    lw s0, :N.Tx(t0)
    lhu t1, :N.Mac(t0)
    lhu t2, :N.Mac+2(t0)
    lhu t3, :N.Mac+4(t0)
    addiu t4, zero, -1
    addu t5, t4, zero
    addu t6, t4, zero
    if (a1 != zero)
    {
        lhu t4, $0(a1)
        lhu t5, $2(a1)
        lhu t6, $4(a1)
    }

    sh t4, $2(s0)
    sh t5, $4(s0)
    sh t6, $6(s0)
    sh t4, $22(s0)
    sh t5, $24(s0)
    sh t6, $26(s0)
    sh t1, $8(s0)
    sh t2, $a(s0)
    sh t3, $c(s0)
    sh t1, $18(s0)
    sh t2, $1a(s0)
    sh t3, $1c(s0)
    addiu t0, zero, $0608
    sh t0, $e(s0)
    setreg t0, $00080100
    sw t0, $10(s0)
    addiu t0, zero, $0406
    sh t0, $14(s0)
    sh a0, $16(s0)
    swr a3, $1e(s0)
    swl a3, $21(s0)
    sw a2, $28(s0)
    addiu a0, s0, 2
    jal :Link.Send
    addiu a1, zero, 42
}


//------------------------------------------------------------------------------
// Tells the others that we have this address (again)
//------------------------------------------------------------------------------
fnc Announce(void)
{
    setreg t0, :N
    lw a2, :N.Address(t0)
    if (a2 != zero)
    {
        addu a3, a2, zero
        addu a1, zero, zero
        jal :SendArp
        addiu a0, zero, $100
    }
}


//------------------------------------------------------------------------------
// Every second: what is not answered is asked again, three times; what is old goes
//------------------------------------------------------------------------------
fnc ArpTimer(void) \s0,s1,s2
{
    setreg s0, :N
    lw s0, :N.Arps(s0)
    setreg s2, :N
    for (s1 = 0; s1 < :Arp.Count; s1 += 1)
    {
        lw t0, :A.State(s0)
        beq t0, zero, :ArpTimer.next
        lw t1, :A.Time(s0)

        lw t2, :N.Now(s2)
        subu t2, t2, t1
        bltz t2, :ArpTimer.next
        lh t3, :A.Tries(s0)

        if (t0 == 1)
        {
            if (t3 < 3)
            {
                addiu t3, t3, 1
                sh t3, :A.Tries(s0)
                addiu t2, t1, :Second
                sw t2, :A.Time(s0)
                lw a2, :A.Address(s0)
                lw a3, :N.Address(s2)
                addu a1, zero, zero
                jal :SendArp
                addiu a0, zero, $100

                beq zero, zero, :ArpTimer.next
                nop
            }

            lw a0, :A.Address(s0)
            call Unreachable(a0)
        }

        sw zero, :A.State(s0)

        ArpTimer.next:
            addiu s0, s0, :A.Size
    }
}


//------------------------------------------------------------------------------
// Nobody has the address: frames for it go away, and connections that begin end
//------------------------------------------------------------------------------
fnc Unreachable(EE a0) \s0,s1,s2
{
    s0 = a0
    setreg t0, :N
    lw t1, :N.Queue(t0)
    for (t2 = 0; t2 < :Queue.Count; t2 += 1)
    {
        lw t3, :Q.Address(t1)
        if (t3 == s0)
        {
            sw zero, :Q.Address(t1)
        }

        addiu t1, t1, :Q.Size
    }

    lw s1, :N.Pcbs(t0)
    for (s2 = 0; s2 < :Pcb.Count; s2 += 1)
    {
        lw t0, :P.State(s1)
        if (t0 == :St.SynSent)
        {
            lw a0, :P.Peer(s1)
            call NextHop(a0)
            if (v0 == s0)
            {
                call Kill(s1, :E.HostUnreach)
            }
        }

        addiu s1, s1, :P.Size
    }
}


//==============================================================================
// IP
//==============================================================================

//------------------------------------------------------------------------------
fnc NextHop(EE a0) \-none                               // address; 0 = there is no way
{
    setreg t0, :N
    lw t1, :N.Address(t0)
    lw t2, :N.Mask(t0)
    xor t1, t1, a0
    and t1, t1, t2
    lw v0, :N.Gateway(t0)
    if (t1 == zero)
    {
        addu v0, a0, zero
    }
}


//------------------------------------------------------------------------------
// IpOut(to, protocol, bytes, fragment): sends what is in N.Tx after 36 bytes. 0 or an
// error. Fragment: its place / 8, and $2000 if more follow
//------------------------------------------------------------------------------
fnc IpOut(EE a0, EE a1, EE a2, EE a3) \s0,s1,s2,s3
{
    s0 = a0
    s2 = a2
    setreg s3, :N
    lw s1, :N.Tx(s3)
    lw t0, :N.Link(s3)
    if (t0 == zero)
    {
        return :E.NetDown
    }

    andi t0, a3, $1fff
    if (t0 == zero)
    {
        lw t0, :N.IpId(s3)
        addiu t0, t0, 1
        sw t0, :N.IpId(s3)
    }

    addiu t0, zero, $45
    sb t0, $10(s1)
    sb zero, $11(s1)
    addiu a0, s2, 20
    jal :Swap16
    nop

    sh v0, $12(s1)
    lw t0, :N.IpId(s3)
    sh t0, $14(s1)
    jal :Swap16
    addu a0, a3, zero

    sh v0, $16(s1)
    addiu t0, zero, 64
    sb t0, $18(s1)
    sb a1, $19(s1)
    sh zero, $1a(s1)
    lw t0, :N.Address(s3)
    sw t0, $1c(s1)
    sw s0, $20(s1)
    addiu a0, s1, 16
    addiu a1, zero, 20
    jal :Sum
    addu a2, zero, zero

    nor v0, v0, zero
    sh v0, $1a(s1)
    lhu t0, :N.Mac(s3)
    lhu t1, :N.Mac+2(s3)
    lhu t2, :N.Mac+4(s3)
    sh t0, $8(s1)
    sh t1, $a(s1)
    sh t2, $c(s1)
    addiu t0, zero, 8
    sh t0, $e(s1)
    addiu s2, s2, 34
    jal :IsBroadcast
    addu a0, s0, zero

    addiu t0, zero, -1
    addu t1, t0, zero
    addu t2, t0, zero
    bne v0, zero, :IpOut.send
    andi t3, s0, $f0

    if (t3 == 224)                          // to a group
    {
        addiu t0, zero, 1
        srl t1, s0, 8
        andi t1, t1, $7f
        sll t1, t1, 8
        ori t1, t1, $5e
        srl t2, s0, 16
        beq zero, zero, :IpOut.send
        nop
    }

    lw t0, :N.Address(s3)
    if (t0 == zero)
    {
        return :E.NetUnreach
    }

    jal :NextHop
    addu a0, s0, zero

    if (v0 == zero)
    {
        return :E.NetUnreach
    }

    s0 = v0
    jal :FindArp
    addu a0, s0, zero

    if (v0 == zero)
    {
        jal :NewArp
        addu a0, s0, zero

        addu a0, s0, zero
        jal :Queue
        addu a1, s2, zero

        lw a3, :N.Address(s3)
        addu a2, s0, zero
        addu a1, zero, zero
        jal :SendArp
        addiu a0, zero, $100

        return 0
    }

    lw t0, :A.State(v0)
    if (t0 == 1)
    {
        addu a0, s0, zero
        jal :Queue
        addu a1, s2, zero

        return 0
    }

    lhu t0, :A.Mac(v0)
    lhu t1, :A.Mac+2(v0)
    lhu t2, :A.Mac+4(v0)

    IpOut.send:
        sh t0, $2(s1)
        sh t1, $4(s1)
        sh t2, $6(s1)
        addiu a0, s1, 2
        jal :Link.Send
        addu a1, s2, zero

        return 0
}


//------------------------------------------------------------------------------
// Queue(next address, bytes): keeps the frame in N.Tx until ARP has the answer
//------------------------------------------------------------------------------
fnc Queue(EE a0, EE a1)
{
    setreg t2, :N
    lw t3, :N.Queue(t2)
    for (t4 = 0; t4 < :Queue.Count; t4 += 1)
    {
        lw t5, :Q.Address(t3)
        if (t5 == zero)
        {
            sw a0, :Q.Address(t3)
            sw a1, :Q.Length(t3)
            addu a2, a1, zero
            lw a1, :N.Tx(t2)
            addiu a0, t3, :Q.Frame
            jal :MemCpy
            addiu a2, a2, 2

            return 0
        }

        addiu t3, t3, :Q.Size
    }
}


//------------------------------------------------------------------------------
// SendDatagram(to, protocol, data, bytes): after the first N.HeadSize bytes of N.Head, in
// as many frames as it needs. 0 or an error
//------------------------------------------------------------------------------
fnc SendDatagram(EE a0, EE a1, EE a2, EE a3) \s0,s1,s2,s3,s4,s5,s6
{
    s0 = a0
    s1 = a1
    s2 = a2
    s3 = a3
    addu s4, zero, zero                     // place in the datagram
    setreg s5, :N

    SendDatagram.next:
        lw a0, :N.Tx(s5)
        addiu a0, a0, 36
        addiu s6, zero, 1480
        lw t2, :N.HeadSize(s5)
        if (s4 == zero)
        {
            lw t0, :N.Head(s5)
            lw t1, :N.Head+4(s5)
            sw t0, $0(a0)
            sw t1, $4(a0)
            addu a0, a0, t2
            subu s6, s6, t2
        }

        if (s6 > s3)
        {
            s6 = s3
        }

        addu a1, s2, zero
        jal :MemCpy
        addu a2, s6, zero

        addu s2, s2, s6
        subu s3, s3, s6
        lw t2, :N.HeadSize(s5)
        addu a2, s6, zero
        if (s4 == zero)
        {
            addu a2, a2, t2
        }

        addu s6, a2, zero
        srl a3, s4, 3
        if (s3 != zero)
        {
            ori a3, a3, $2000
        }

        addu a0, s0, zero
        jal :IpOut
        addu a1, s1, zero

        if (v0 != zero)
        {
            return v0
        }

        addu s4, s4, s6
        bne s3, zero, :SendDatagram.next
        nop

    return 0
}


//------------------------------------------------------------------------------
// IpInput(packet, bytes that came)
//------------------------------------------------------------------------------
fnc IpInput(EE a0, EE a1) \s0,s1,s2,s3
{
    s0 = a0
    s1 = a1
    slti t0, s1, 20
    bne t0, zero, :IpInput.end
    lbu t1, $0(s0)

    andi s2, t1, 15
    sll s2, s2, 2                           // bytes of the header
    srl t1, t1, 4
    addiu t0, zero, 4
    bne t1, t0, :IpInput.end
    slti t0, s2, 20

    bne t0, zero, :IpInput.end
    lhu a0, $2(s0)

    jal :Swap16
    nop

    s3 = v0
    slt t0, s1, s3                          // longer than what came
    bne t0, zero, :IpInput.end
    slt t0, s3, s2

    bne t0, zero, :IpInput.end
    addu a0, s0, zero

    addu a1, s2, zero
    jal :Sum
    addu a2, zero, zero

    ori t0, zero, $ffff
    bne v0, t0, :IpInput.end
    lw a0, $c(s0)                           // from: not many, not us, not this machine

    andi t0, a0, $f0
    sltiu t0, t0, 224
    beq t0, zero, :IpInput.end
    andi t0, a0, $ff

    beq t0, zero, :IpInput.end
    addiu t1, zero, 127

    beq t0, t1, :IpInput.end
    nop

    setreg t0, :N
    lw t1, :N.Address(t0)
    if (t1 != zero)
    {
        beq t1, a0, :IpInput.end
        nop
    }

    jal :IsBroadcast
    nop

    bne v0, zero, :IpInput.end
    lw a0, $10(s0)

    setreg t0, :N
    lw t1, :N.Address(t0)
    if (a0 != t1)
    {
        jal :IsBroadcast
        nop

        if (v0 == zero)
        {
            lbu t0, $9(s0)                  // an answer of DHCP can go to the address it offers
            addiu t1, zero, 17
            bne t0, t1, :IpInput.end
            nop

            setreg t0, :D
            lw t0, :D.State(t0)
            beq t0, zero, :IpInput.end
            sltiu t0, t0, :Dhcp.Bound

            beq t0, zero, :IpInput.end
            nop
        }
    }

    subu s3, s3, s2                         // bytes of data
    lhu a0, $6(s0)
    jal :Swap16
    nop

    andi t0, v0, $3fff
    if (t0 != zero)
    {
        addu a1, s0, s2
        addu a0, s0, zero
        addu a2, s3, zero
        jal :PartInput
        addu a3, v0, zero

        return 0
    }

    addu a1, s0, s2
    addu a0, s0, zero
    jal :Deliver
    addu a2, s3, zero

    IpInput.end:
        nop
}


//------------------------------------------------------------------------------
fnc Deliver(EE a0, EE a1, EE a2) \s0,s1,s2              // header, data, bytes
{
    s0 = a0
    s1 = a1
    s2 = a2
    addu a0, s0, zero
    addu a1, s1, zero
    jal :RawInput
    addu a2, s2, zero

    lbu t0, $9(s0)
    addu a0, s0, zero
    addu a1, s1, zero
    addu a2, s2, zero
    if (t0 == 6)
    {
        jal :TcpInput
        nop

        return 0
    }

    if (t0 == 17)
    {
        jal :UdpInput
        nop

        return 0
    }

    if (t0 == 1)
    {
        jal :IcmpInput
        nop
    }
}


//==============================================================================
// Datagrams that come in pieces
//==============================================================================

define G.Data           $00                 // memory for it, 0 = this place is free
define G.From           $04
define G.To             $08
define G.Id             $0c                 // number and protocol
define G.Total          $10                 // bytes, 0 = the last piece is not here
define G.Have           $14                 // units of 8 bytes
define G.Time           $18
define G.Header         $1c                 // of the first piece that came: 20 bytes
define G.Bits           $30                 // units that are here
define G.Size           $c0
define G.Second         $d8                 // G.Time of the second one
define Part.Max         8880

//------------------------------------------------------------------------------
// PartInput(header, data, bytes, place)
//------------------------------------------------------------------------------
fnc PartInput(EE a0, EE a1, EE a2, EE a3) \s0,s1,s2,s3,s4,s5
{
    s0 = a0
    s1 = a1
    s2 = a2
    s3 = a3
    andi s4, s3, $1fff
    sll s4, s4, 3
    addu t0, s4, s2
    addiu t1, zero, :Part.Max
    slt t0, t1, t0
    bne t0, zero, :PartInput.end
    andi t0, s3, $2000

    if (t0 != zero)                         // more follow: whole units
    {
        andi t0, s2, 7
        bne t0, zero, :PartInput.end
        nop
    }

    beq s2, zero, :PartInput.end
    nop

    lhu t0, $4(s0)
    lbu t1, $9(s0)
    sll t1, t1, 16
    or t0, t0, t1
    lw t1, $c(s0)
    lw t2, $10(s0)
    addu s5, zero, zero
    setreg t3, :N
    lw t3, :N.Parts(t3)
    for (t4 = 0; t4 < 2; t4 += 1)
    {
        lw t5, :G.Data(t3)
        if (t5 == zero)
        {
            addu s5, t3, zero               // free
        }
        else
        {
            lw t5, :G.Id(t3)
            bne t5, t0, :PartInput.other
            lw t5, :G.From(t3)

            bne t5, t1, :PartInput.other
            lw t5, :G.To(t3)

            bne t5, t2, :PartInput.other
            nop

            addu s5, t3, zero
            beq zero, zero, :PartInput.found
            nop

            PartInput.other:
                nop
        }

        addiu t3, t3, :G.Size
    }

    if (s5 == zero)                         // none is free: the older one has to go
    {
        setreg s5, :N
        lw s5, :N.Parts(s5)
        lw t4, :G.Time(s5)
        lw t5, :G.Second(s5)
        if (t5 < t4)
        {
            addiu s5, s5, :G.Size
        }
    }

    sw t0, :G.Id(s5)
    sw t1, :G.From(s5)
    sw t2, :G.To(s5)
    lw a0, :G.Data(s5)
    if (a0 != zero)
    {
        jal :FreeMemory
        nop
    }

    addu a0, zero, zero
    addiu a1, zero, :Part.Max
    jal :AllocMemory
    addu a2, zero, zero

    beq v0, zero, :PartInput.end
    sw v0, :G.Data(s5)

    addiu a0, s5, :G.Total
    addu a1, zero, zero
    jal :MemSet
    addiu a2, zero, 176

    addiu a0, s5, :G.Header
    addu a1, s0, zero
    jal :MemCpy
    addiu a2, zero, 20

    setreg t0, :N
    lw t0, :N.Seconds(t0)
    addiu t0, t0, 15
    sw t0, :G.Time(s5)

    PartInput.found:
        addu t0, s4, s2                     // the end of this piece
        lw t1, :G.Total(s5)
        andi t2, s3, $2000
        if (t2 == zero)
        {
            if (t1 != zero)
            {
                bne t1, t0, :PartInput.drop
                nop
            }

            addu t1, t0, zero
            sw t1, :G.Total(s5)
        }

        if (t1 != zero)
        {
            slt t2, t1, t0
            bne t2, zero, :PartInput.drop
            nop
        }

    lw a0, :G.Data(s5)
    addu a0, a0, s4
    addu a1, s1, zero
    jal :MemCpy
    addu a2, s2, zero

    srl t0, s4, 3
    addiu t1, s2, 7
    srl t1, t1, 3
    lw t2, :G.Have(s5)
    while (t1 > 0)
    {
        srl t3, t0, 3
        addu t3, t3, s5
        lbu t4, :G.Bits(t3)
        andi t5, t0, 7
        srlv t6, t4, t5
        andi t6, t6, 1
        if (t6 == zero)
        {
            addiu t6, zero, 1
            sllv t6, t6, t5
            or t4, t4, t6
            sb t4, :G.Bits(t3)
            addiu t2, t2, 1
        }

        addiu t0, t0, 1
        addiu t1, t1, -1
    }

    sw t2, :G.Have(s5)
    lw a2, :G.Total(s5)
    beq a2, zero, :PartInput.end
    addiu t0, a2, 7

    srl t0, t0, 3
    bne t0, t2, :PartInput.end              // something is missing; or bits lie behind the end
    addiu a0, a2, 20

    jal :Swap16
    nop

    sh v0, :G.Header+2(s5)
    sh zero, :G.Header+6(s5)
    addiu t0, zero, $45
    sb t0, :G.Header(s5)
    lw a2, :G.Total(s5)
    lw a1, :G.Data(s5)
    jal :Deliver
    addiu a0, s5, :G.Header

    PartInput.drop:
        jal :FreeMemory
        lw a0, :G.Data(s5)

        sw zero, :G.Data(s5)

    PartInput.end:
        nop
}


//------------------------------------------------------------------------------
fnc PartTimer(void) \s0,s1                              // after 15 s it is not worth the memory
{
    setreg s0, :N
    lw s0, :N.Parts(s0)
    for (s1 = 0; s1 < 2; s1 += 1)
    {
        lw a0, :G.Data(s0)
        if (a0 != zero)
        {
            setreg t0, :N
            lw t0, :N.Seconds(t0)
            lw t1, :G.Time(s0)
            if (t0 >= t1)
            {
                jal :FreeMemory
                sw zero, :G.Data(s0)
            }
        }

        addiu s0, s0, :G.Size
    }
}


//==============================================================================
// ICMP
//==============================================================================

fnc IcmpInput(EE a0, EE a1, EE a2) \s0,s1,s2            // header, data, bytes
{
    s0 = a0
    s1 = a1
    s2 = a2
    slti t0, s2, 8
    bne t0, zero, :IcmpInput.end
    addu a0, s1, zero

    addu a1, s2, zero
    jal :Sum
    addu a2, zero, zero

    ori t0, zero, $ffff
    bne v0, t0, :IcmpInput.end
    nop

    setreg t0, :N
    lw t0, :N.Address(t0)
    lw t1, $10(s0)
    bne t0, t1, :IcmpInput.end              // to all: no answer
    lbu t0, $0(s1)

    if (t0 == 8)
    {
        sb zero, $0(s1)                     // an echo is the same with another type and sum
        sh zero, $2(s1)
        addu a0, s1, zero
        addu a1, s2, zero
        jal :Sum
        addu a2, zero, zero

        nor v0, v0, zero
        sh v0, $2(s1)
        setreg t0, :N
        sw zero, :N.HeadSize(t0)
        lw a0, $c(s0)
        addiu a1, zero, 1
        addu a2, s1, zero
        jal :SendDatagram
        addu a3, s2, zero

        return 0
    }

    addiu t1, zero, 3
    bne t0, t1, :IcmpInput.end
    slti t0, s2, 36                         // its header, and 8 bytes of what we sent

    bne t0, zero, :IcmpInput.end
    lbu t0, $8(s1)

    addiu t1, zero, $45
    bne t0, t1, :IcmpInput.end
    lw t0, $14(s1)

    setreg t1, :N
    lw t1, :N.Address(t1)
    bne t0, t1, :IcmpInput.end
    lbu t2, $11(s1)

    addiu a0, zero, :Type.Udp
    if (t2 != 17)
    {
        addiu t3, zero, 6
        bne t2, t3, :IcmpInput.end
        addiu a0, zero, :Type.Tcp
    }

    lhu a1, $1c(s1)
    lw a2, $18(s1)
    jal :FindPeer
    lhu a3, $1e(s1)

    beq v0, zero, :IcmpInput.end
    lbu t0, $1(s1)                          // 2 and 3: nobody there; others: no way

    addiu a1, zero, :E.HostUnreach
    addiu t0, t0, -2
    sltiu t0, t0, 2
    if (t0 != zero)
    {
        addiu a1, zero, :E.Refused
    }

    lw t0, :P.Type(v0)
    if (t0 == :Type.Tcp)
    {
        lw t1, :P.State(v0)                 // one that works does not end because of this
        addiu t2, zero, :St.SynSent
        bne t1, t2, :IcmpInput.end
        nop

        lw t1, :P.Una(v0)                   // and it has to be about what we sent
        lw t2, $20(s1)
        addu t9, v0, zero
        jal :Swap
        addu a0, t2, zero

        bne v0, t1, :IcmpInput.end
        nop

        jal :Kill
        addu a0, t9, zero

        return 0
    }

    sw a1, :P.Broken(v0)
    jal :Wake
    addu a0, v0, zero


    IcmpInput.end:
        nop
}


//------------------------------------------------------------------------------
// FindPeer(type, own port, address, its port): the connected socket
//------------------------------------------------------------------------------
fnc FindPeer(EE a0, EE a1, EE a2, EE a3) \-none
{
    setreg t0, :N
    lw v0, :N.Pcbs(t0)
    addiu t0, zero, :Pcb.Count

    FindPeer.next:
        lw t1, :P.Type(v0)
        bne t1, a0, :FindPeer.other
        lhu t2, :P.LocalPort(v0)

        bne t2, a1, :FindPeer.other
        lw t1, :P.Peer(v0)

        bne t1, a2, :FindPeer.other
        lhu t2, :P.PeerPort(v0)

        beq t2, a3, :FindPeer.end
        nop

    FindPeer.other:
        addiu t0, t0, -1
        bne t0, zero, :FindPeer.next
        addiu v0, v0, :P.Size

    addu v0, zero, zero

    FindPeer.end:
        nop
}


//------------------------------------------------------------------------------
fnc PortUnreachable(EE a0, EE a1) \s0,s1                // header, data of the UDP datagram
{
    s0 = a0
    s1 = a1
    setreg t0, :N
    lw t1, $10(s0)
    lw t2, :N.Address(t0)
    bne t1, t2, :PortUnreachable.end
    lw t1, :N.IcmpLeft(t0)

    beq t1, zero, :PortUnreachable.end
    addiu t1, t1, -1

    sw t1, :N.IcmpLeft(t0)
    setreg t3, :Parcel                      // its header without options, and 8 bytes
    for (t1 = 0; t1 < 20; t1 += 4)
    {
        addu t2, s0, t1
        lw t2, $0(t2)
        addu t4, t3, t1
        sw t2, $8(t4)
    }

    addiu t1, zero, $45
    sb t1, $8(t3)
    lw t1, $0(s1)
    lw t2, $4(s1)
    sw t1, $1c(t3)
    sw t2, $20(t3)
    addiu t1, zero, $303
    sw t1, $0(t3)
    sw zero, $4(t3)
    addu a0, t3, zero
    addiu a1, zero, 36
    jal :Sum
    addu a2, zero, zero

    nor v0, v0, zero
    setreg a2, :Parcel
    sh v0, $2(a2)
    setreg t0, :N
    sw zero, :N.HeadSize(t0)
    lw a0, $c(s0)
    addiu a1, zero, 1
    jal :SendDatagram
    addiu a3, zero, 36

    PortUnreachable.end:
        nop
}


//==============================================================================
// UDP and raw sockets
//==============================================================================

//------------------------------------------------------------------------------
// Store(socket, data, bytes, address, t0 = port): one more datagram in the ring: length,
// port, address, data. If there is no room it is lost.
//------------------------------------------------------------------------------
fnc Store(EE a0, EE a1, EE a2, EE a3) \s0,s1,s2
{
    s0 = a0
    s1 = a1
    s2 = a2
    lw t1, :P.Rx(s0)
    beq t1, zero, :Store.end
    lw t2, :P.RcvNext(s0)

    lw t3, :P.RcvRead(s0)
    lw t4, :P.RxSize(s0)
    subu t3, t2, t3
    subu t3, t4, t3
    addiu t5, s2, 11                        // whole words
    srl t5, t5, 2
    sll t5, t5, 2
    slt t6, t3, t5
    bne t6, zero, :Store.end
    addu t6, t2, t5

    sw t6, :P.RcvNext(s0)
    setreg t6, :Record
    sh s2, $0(t6)
    sh t0, $2(t6)
    sw a3, $4(t6)
    addu a0, t1, zero
    addu a1, t4, zero
    addu a2, t2, zero
    addu a3, t6, zero
    addiu sp, sp, -$8
    sw t2, $0(sp)
    jal :RingIn
    addiu t0, zero, 8

    lw a2, $0(sp)
    addiu sp, sp, 8
    addiu a2, a2, 8
    lw a0, :P.Rx(s0)
    lw a1, :P.RxSize(s0)
    addu a3, s1, zero
    jal :RingIn
    addu t0, s2, zero

    jal :Wake
    addu a0, s0, zero


    Store.end:
        nop
}

memalign 4
Record:
    hexcode 0
    hexcode 0


//------------------------------------------------------------------------------
fnc UdpInput(EE a0, EE a1, EE a2) \s0,s1,s2             // header, data, bytes
{
    s0 = a0
    s1 = a1
    slti t0, a2, 8
    bne t0, zero, :UdpInput.end
    lhu a0, $4(s1)

    jal :Swap16
    nop

    s2 = v0                                 // its own length can be smaller
    slt t0, a2, s2
    bne t0, zero, :UdpInput.end
    slti t0, s2, 8

    bne t0, zero, :UdpInput.end
    lhu t0, $6(s1)

    if (t0 != zero)
    {
        lw a0, $c(s0)
        lw a1, $10(s0)
        addiu a2, zero, 17
        jal :PseudoSum
        addu a3, s2, zero

        addu a2, v0, zero
        addu a0, s1, zero
        jal :Sum
        addu a1, s2, zero

        ori t0, zero, $ffff
        bne v0, t0, :UdpInput.end
        nop
    }

    lw t0, $0(s1)
    setreg t1, $44004300                    // from a server to a DHCP client
    if (t0 == t1)
    {
        setreg t1, :D
        lw t1, :D.State(t1)
        if (t1 != zero)
        {
            addiu a0, s1, 8
            addiu a1, s2, -8
            jal :DhcpInput
            lw a2, $c(s0)

            return 0
        }
    }

    lhu a1, $2(s1)
    lw a2, $c(s0)
    lhu a3, $0(s1)
    jal :FindPeer                           // one that is connected comes first
    addiu a0, zero, :Type.Udp

    if (v0 == zero)
    {
        lhu a1, $2(s1)
        addu a2, zero, zero
        addu a3, zero, zero
        jal :FindPeer
        addiu a0, zero, :Type.Udp
    }

    if (v0 == zero)
    {
        addu a0, s0, zero
        jal :PortUnreachable
        addu a1, s1, zero

        return 0
    }

    addu a0, v0, zero
    addiu a1, s1, 8
    addiu a2, s2, -8
    lw a3, $c(s0)
    jal :Store
    lhu t0, $0(s1)

    UdpInput.end:
        nop
}


//------------------------------------------------------------------------------
// Raw sockets get the packet with its header
//------------------------------------------------------------------------------
fnc RawInput(EE a0, EE a1, EE a2) \s0,s1,s2,s3,s4
{
    s0 = a0
    s1 = a1
    s2 = a2
    setreg t0, :N
    lw s3, :N.Pcbs(t0)
    for (s4 = 0; s4 < :Pcb.Count; s4 += 1)
    {
        lw t0, :P.Type(s3)
        addiu t1, zero, :Type.Raw
        bne t0, t1, :RawInput.next
        lw t0, :P.Protocol(s3)

        lbu t1, $9(s0)
        bne t0, t1, :RawInput.next
        lw t0, :P.Peer(s3)

        if (t0 != zero)
        {
            lw t1, $c(s0)
            bne t0, t1, :RawInput.next
            nop
        }

        lw a0, :P.Rx(s3)
        beq a0, zero, :RawInput.next
        lw t2, :P.RcvNext(s3)

        lw t3, :P.RcvRead(s3)               // room for the length, 20 and the data
        lw t4, :P.RxSize(s3)
        subu t3, t2, t3
        subu t3, t4, t3
        addiu t5, s2, 32
        slt t3, t3, t5
        bne t3, zero, :RawInput.next
        addiu a2, t2, 28

        lw a1, :P.RxSize(s3)
        addu a3, s1, zero
        jal :RingIn
        addu t0, s2, zero

        addu a0, s3, zero
        addu a1, s0, zero
        addiu a2, zero, 20
        lw a3, $c(s0)
        jal :Store
        addu t0, zero, zero

        lw t0, :P.RcvNext(s3)               // Store counted 28; now the length and the rest
        addiu t0, t0, -28
        setreg t1, :Record
        addiu t2, s2, 20
        sh t2, $0(t1)
        lw a0, :P.Rx(s3)
        lw a1, :P.RxSize(s3)
        addu a2, t0, zero
        addu a3, t1, zero
        jal :RingIn
        addiu t0, zero, 2

        lw t0, :P.RcvNext(s3)
        addiu t1, s2, 3
        srl t1, t1, 2
        sll t1, t1, 2
        addu t0, t0, t1
        sw t0, :P.RcvNext(s3)

        RawInput.next:
            addiu s3, s3, :P.Size
    }
}


//------------------------------------------------------------------------------
// UdpSend(own port, to, port, data, t0 = bytes): 0 or an error
//------------------------------------------------------------------------------
fnc UdpSend(EE a0, EE a1, EE a2, EE a3) \s0,s1,s2,s3
{
    s0 = a1
    s1 = a3
    s2 = t0
    setreg s3, :N
    sh a0, :N.Head(s3)
    sh a2, :N.Head+2(s3)
    addiu a0, s2, 8
    jal :Swap16
    nop

    sh v0, :N.Head+4(s3)
    sh zero, :N.Head+6(s3)
    addiu t0, zero, 8
    sw t0, :N.HeadSize(s3)
    lw a0, :N.Address(s3)
    addu a1, s0, zero
    addiu a2, zero, 17
    jal :PseudoSum
    addiu a3, s2, 8

    addu a2, v0, zero
    addiu a0, s3, :N.Head
    jal :Sum
    addiu a1, zero, 8

    addu a2, v0, zero
    addu a0, s1, zero
    jal :Sum
    addu a1, s2, zero

    nor v0, v0, zero
    andi v0, v0, $ffff
    if (v0 == zero)
    {
        ori v0, zero, $ffff
    }

    sh v0, :N.Head+6(s3)
    addu a0, s0, zero
    addiu a1, zero, 17
    addu a2, s1, zero
    jal :SendDatagram
    addu a3, s2, zero
}


//==============================================================================
// DHCP
//==============================================================================

define D.State          $00                 // the numbers programs know
define D.Xid            $04
define D.Offer          $08
define D.Server         $0c
define D.Wait           $10                 // seconds until the next step
define D.Tries          $14
define D.T1             $18                 // seconds as in N.Seconds
define D.T2             $1c
define D.End            $20
define D.Mask           $24
define D.Router         $28
define D.Dns            $2c                 // two
define D.Lease          $34
define D.LeaseT1        $38
define D.LeaseT2        $3c

define Dhcp.Requesting  1
define Dhcp.Init        2
define Dhcp.Rebooting   3
define Dhcp.Rebinding   4
define Dhcp.Renewing    5
define Dhcp.Selecting   6
define Dhcp.Checking    8
define Dhcp.Bound       10

//------------------------------------------------------------------------------
fnc DhcpStart(void) \s0
{
    setreg a0, :D
    addu a1, zero, zero
    jal :MemSet
    addiu a2, zero, 64

    setreg s0, :D
    addiu t0, zero, :Dhcp.Init
    sw t0, :D.State(s0)
    addiu t0, zero, 1
    sw t0, :D.Wait(s0)
    call NoAddress()
}


//------------------------------------------------------------------------------
fnc NoAddress(void)                                     // connections with it end
{
    setreg t0, :N
    lw t1, :N.Address(t0)
    sw zero, :N.Address(t0)
    sw zero, :N.Mask(t0)
    sw zero, :N.Gateway(t0)
    if (t1 == zero)
    {
        return 0
    }

    call EndConnections()
}


//------------------------------------------------------------------------------
fnc EndConnections(void) \s0,s1
{
    setreg t0, :N
    lw s0, :N.Pcbs(t0)
    for (s1 = 0; s1 < :Pcb.Count; s1 += 1)
    {
        lw t0, :P.Type(s0)
        lw t1, :P.State(s0)
        if (t0 == :Type.Tcp)
        {
            if (t1 > :St.Listen)
            {
                call Kill(s0, :E.NetDown)
            }
        }

        addiu s0, s0, :P.Size
    }
}


//------------------------------------------------------------------------------
fnc DhcpLink(void)                                      // the cable is back: ask if the address is still right
{
    setreg t0, :D
    lw t1, :D.State(t0)
    addiu t2, zero, 1
    sw t2, :D.Wait(t0)
    sw zero, :D.Tries(t0)
    lw t3, :D.Offer(t0)
    addiu t2, zero, :Dhcp.Init
    if (t3 != zero)
    {
        if (t1 != :Dhcp.Init)
        {
            addiu t2, zero, :Dhcp.Rebooting
        }
    }

    sw t2, :D.State(t0)
}


//------------------------------------------------------------------------------
// Every second
//------------------------------------------------------------------------------
fnc DhcpTimer(void) \s0,s1,s2
{
    setreg s0, :D
    setreg s1, :N
    lw s2, :D.State(s0)
    beq s2, zero, :DhcpTimer.end
    lw t0, :N.Seconds(s1)

    if (s2 == :Dhcp.Bound)
    {
        lw t1, :D.T1(s0)
        subu t1, t0, t1
        bltz t1, :DhcpTimer.end
        addiu s2, zero, :Dhcp.Renewing

        sw s2, :D.State(s0)
        sw zero, :D.Wait(s0)
        sw zero, :D.Tries(s0)
    }

    if (s2 == :Dhcp.Renewing)
    {
        lw t1, :D.T2(s0)
        if (t0 >= t1)
        {
            addiu s2, zero, :Dhcp.Rebinding
            sw s2, :D.State(s0)
            sw zero, :D.Wait(s0)
        }
    }

    if (s2 == :Dhcp.Rebinding)
    {
        lw t1, :D.End(s0)
        if (t0 >= t1)                       // nobody made it longer: it is not ours any more
        {
            call DhcpStart()
            return 0
        }
    }

    lw t0, :N.Link(s1)
    beq t0, zero, :DhcpTimer.end
    lw t0, :D.Wait(s0)

    if (t0 > 0)
    {
        addiu t0, t0, -1
        bgtz t0, :DhcpTimer.end
        sw t0, :D.Wait(s0)
    }

    if (s2 == :Dhcp.Checking)
    {
        call DhcpUse()
        return 0
    }

    lw t0, :D.Tries(s0)
    if (s2 == :Dhcp.Requesting)
    {
        if (t0 > 3)
        {
            addiu s2, zero, :Dhcp.Init
        }
    }

    if (s2 == :Dhcp.Rebooting)
    {
        if (t0 > 1)                         // nobody answers: another network
        {
            call NoAddress()
            sw zero, :D.Tries(s0)
            addiu s2, zero, :Dhcp.Init
        }
    }

    lw t0, :D.Tries(s0)
    addiu t1, t0, 1
    if (t1 > 5)
    {
        addiu t1, zero, 5
    }

    sw t1, :D.Tries(s0)
    addiu t0, zero, 1                       // 2, 4, 8, 16, 32 seconds
    sllv t0, t0, t1
    if (s2 == :Dhcp.Renewing)
    {
        addiu t0, zero, 60
    }

    if (s2 == :Dhcp.Rebinding)
    {
        addiu t0, zero, 60
    }

    sw t0, :D.Wait(s0)
    if (s2 == :Dhcp.Init)
    {
        addiu s2, zero, :Dhcp.Selecting
        sw s2, :D.State(s0)
    }

    if (s2 == :Dhcp.Selecting)
    {
        call Random()
        ori v0, v0, 1
        sw v0, :D.Xid(s0)
        call DhcpSend(1)
        return 0
    }

    if (s2 != :Dhcp.Requesting)
    {
        call Random()
        ori v0, v0, 1
        sw v0, :D.Xid(s0)
    }

    call DhcpSend(3)

    DhcpTimer.end:
        nop
}


//------------------------------------------------------------------------------
// DhcpSend(kind): 1 = discover, 3 = request, 4 = decline
//------------------------------------------------------------------------------
fnc DhcpSend(EE a0) \s0,s1,s2,s3
{
    s2 = a0
    setreg s0, :D
    setreg s1, :N
    lw s3, :N.Rx(s1)                        // what came is done with: we are called at the end of it
    addiu s3, s3, 4
    addu a0, s3, zero
    addu a1, zero, zero
    jal :MemSet
    addiu a2, zero, 300

    setreg t0, $00060101                    // a question, Ethernet, 6 bytes of address
    sw t0, $0(s3)
    lw t0, :D.Xid(s0)
    sw t0, $4(s3)
    lw t0, :N.Address(s1)
    if (t0 == zero)
    {
        addiu t1, zero, $80                 // the answer to all: we have no address yet
        sb t1, $a(s3)
    }

    lw t1, :D.State(s0)
    if (t1 != :Dhcp.Rebooting)
    {
        sw t0, $c(s3)
    }

    lw t0, :N.Mac(s1)
    lhu t1, :N.Mac+4(s1)
    sw t0, $1c(s3)
    sh t1, $20(s3)
    setreg t0, $63538263
    sw t0, $ec(s3)
    addiu t0, zero, $135                    // 53, 1, kind
    sh t0, $f0(s3)
    sb s2, $f2(s3)
    addiu t0, zero, $73d                    // 61, 7: who we are
    sb t0, $f3(s3)
    addiu t0, zero, 7
    sb t0, $f4(s3)
    addiu t0, zero, 1
    sb t0, $f5(s3)
    lhu t0, :N.Mac(s1)
    lhu t1, :N.Mac+2(s1)
    lhu t2, :N.Mac+4(s1)
    sh t0, $f6(s3)
    sh t1, $f8(s3)
    sh t2, $fa(s3)
    addiu t3, s3, $fc
    if (s2 != 4)
    {
        setreg t0, $03010437                // 55, 4: mask, router, DNS servers, time
        sw t0, $0(t3)
        addiu t0, zero, $3306
        sh t0, $4(t3)
        addiu t3, t3, 6
    }

    lw t0, :D.State(s0)
    addu t1, zero, zero                     // is the address in an option?
    if (s2 == 4)
    {
        addiu t1, zero, 1
    }

    if (t0 == :Dhcp.Requesting)
    {
        addiu t1, zero, 1
    }

    addu t2, t1, zero                       // and the server
    if (t0 == :Dhcp.Rebooting)
    {
        addiu t1, zero, 1
    }

    if (t1 != zero)
    {
        addiu t0, zero, 50
        lw t1, :D.Offer(s0)
        addiu t4, zero, 4
        sb t0, $0(t3)
        sb t4, $1(t3)
        swr t1, $2(t3)
        swl t1, $5(t3)
        addiu t3, t3, 6
    }

    if (t2 != zero)
    {
        addiu t0, zero, 54
        lw t1, :D.Server(s0)
        addiu t4, zero, 4
        sb t0, $0(t3)
        sb t4, $1(t3)
        swr t1, $2(t3)
        swl t1, $5(t3)
        addiu t3, t3, 6
    }

    addiu t0, zero, 255
    sb t0, $0(t3)
    addiu a1, zero, -1
    lw t0, :D.State(s0)
    if (t0 == :Dhcp.Renewing)
    {
        lw a1, :D.Server(s0)
    }

    ori a0, zero, $4400
    ori a2, zero, $4300
    addu a3, s3, zero
    jal :UdpSend
    addiu t0, zero, 300
}


//------------------------------------------------------------------------------
fnc DhcpInput(EE a0, EE a1, EE a2) \s0,s1,s2,s3,s4      // message, bytes, from
{
    s0 = a0
    addu s1, a0, a1                         // its end
    s3 = a2
    slti t0, a1, 241
    bne t0, zero, :DhcpInput.end
    nop

    setreg s2, :D
    lw t0, $4(s0)                           // the number and the hardware address are ours?
    lw t1, :D.Xid(s2)
    bne t0, t1, :DhcpInput.end
    lbu t0, $0(s0)

    addiu t1, zero, 2
    bne t0, t1, :DhcpInput.end
    nop

    setreg t0, :N
    lw t1, :N.Mac(t0)
    lw t2, $1c(s0)
    bne t1, t2, :DhcpInput.end
    lhu t1, :N.Mac+4(t0)

    lhu t2, $20(s0)
    bne t1, t2, :DhcpInput.end
    lw t0, $ec(s0)

    setreg t1, $63538263
    bne t0, t1, :DhcpInput.end
    lw t0, :D.State(s2)

    addiu t2, zero, :Dhcp.Checking
    beq t0, t2, :DhcpInput.end              // nothing is asked now
    addiu t2, zero, :Dhcp.Bound

    beq t0, t2, :DhcpInput.end
    nop

    sw zero, :D.Mask(s2)
    sw zero, :D.Router(s2)
    sw zero, :D.Lease(s2)
    sw zero, :D.LeaseT1(s2)
    sw zero, :D.LeaseT2(s2)
    addu s4, zero, zero                     // kind
    addiu t0, s0, $f0

    DhcpInput.option:
        sltu t1, t0, s1
        beq t1, zero, :DhcpInput.done
        lbu t2, $0(t0)

        addiu t0, t0, 1
        beq t2, zero, :DhcpInput.option
        addiu t1, zero, 255

        beq t2, t1, :DhcpInput.done
        sltu t1, t0, s1

        beq t1, zero, :DhcpInput.done
        lbu t3, $0(t0)

        addiu t0, t0, 1
        addu t4, t0, t3                     // its end
        sltu t1, s1, t4
        bne t1, zero, :DhcpInput.end        // behind the message: nothing of it counts
        nop

        beq t3, zero, :DhcpInput.skip
        nop

        if (t2 == 53)
        {
            lbu s4, $0(t0)
        }

        slti t1, t3, 4
        bne t1, zero, :DhcpInput.skip
        nop

        lwr t5, $0(t0)
        lwl t5, $3(t0)
        if (t2 == 1)
        {
            sw t5, :D.Mask(s2)
        }

        if (t2 == 3)
        {
            sw t5, :D.Router(s2)
        }

        if (t2 == 54)
        {
            addu s3, t5, zero
        }

        if (t2 == 6)
        {
            sw t5, :D.Dns(s2)
            sw zero, :D.Dns+4(s2)
            slti t1, t3, 8
            if (t1 == zero)
            {
                lwr t5, $4(t0)
                lwl t5, $7(t0)
                sw t5, :D.Dns+4(s2)
            }
        }

        jal :Swap
        addu a0, t5, zero

        srl t1, v0, 31                      // a very long time: 68 years do
        if (t1 != zero)
        {
            lui v0, $7fff
        }

        if (t2 == 51)
        {
            sw v0, :D.Lease(s2)
        }

        if (t2 == 58)
        {
            sw v0, :D.LeaseT1(s2)
        }

        if (t2 == 59)
        {
            sw v0, :D.LeaseT2(s2)
        }

    DhcpInput.skip:
        beq zero, zero, :DhcpInput.option
        addu t0, t4, zero

    DhcpInput.done:
        lw t0, :D.State(s2)
        lw t1, $10(s0)                      // the address
        if (t0 == :Dhcp.Selecting)
        {
            addiu t2, zero, 2
            bne s4, t2, :DhcpInput.end
            nop

            jal :GoodAddress
            addu a0, t1, zero

            beq v0, zero, :DhcpInput.end
            lw t1, $10(s0)

            sw t1, :D.Offer(s2)
            sw s3, :D.Server(s2)
            addiu t0, zero, :Dhcp.Requesting
            sw t0, :D.State(s2)
            addiu t0, zero, 1
            sw t0, :D.Tries(s2)
            addiu t0, zero, 2
            sw t0, :D.Wait(s2)
            call DhcpSend(3)
            return 0
        }

        addiu t2, zero, :Dhcp.Requesting    // now only answers to a request
        beq t0, t2, :DhcpInput.answer
        addiu t2, zero, :Dhcp.Rebooting

        beq t0, t2, :DhcpInput.answer
        addiu t2, zero, :Dhcp.Rebinding

        beq t0, t2, :DhcpInput.answer
        addiu t2, zero, :Dhcp.Renewing

        bne t0, t2, :DhcpInput.end
        nop

    DhcpInput.answer:
        if (t0 == :Dhcp.Requesting)
        {
            lw t2, :D.Server(s2)
            bne t2, s3, :DhcpInput.end      // another server
            nop
        }

        if (s4 == 6)                        // no
        {
            call DhcpStart()
            return 0
        }

        addiu t2, zero, 5
        bne s4, t2, :DhcpInput.end
        nop

        jal :GoodAddress
        addu a0, t1, zero

        beq v0, zero, :DhcpInput.end
        lw t2, :D.Offer(s2)

        lw t1, $10(s0)
        bne t1, t2, :DhcpInput.end
        nop

        sw s3, :D.Server(s2)
        lw t0, :D.State(s2)
        setreg t2, :N
        lw t2, :N.Address(t2)
        if (t2 == t1)                       // we use it already
        {
            call DhcpUse()
            return 0
        }

    addiu t0, zero, :Dhcp.Checking
    sw t0, :D.State(s2)
    addiu t0, zero, 1
    sw t0, :D.Wait(s2)
    setreg t0, :N
    sw zero, :N.Conflict(t0)
    lw a2, :D.Offer(s2)
    addu a3, zero, zero
    addu a1, zero, zero
    jal :SendArp
    addiu a0, zero, $100

    DhcpInput.end:
        nop
}


//------------------------------------------------------------------------------
// GoodAddress(address): one that a machine can have
//------------------------------------------------------------------------------
fnc GoodAddress(EE a0) \-none
{
    andi t8, a0, $ff
    addiu t9, zero, 127
    addu v0, zero, zero
    beq t8, zero, :GoodAddress.end
    nop

    beq t8, t9, :GoodAddress.end
    sltiu v0, t8, 224

    GoodAddress.end:
        nop
}


//------------------------------------------------------------------------------
// The address is ours: from now on, or for longer
//------------------------------------------------------------------------------
fnc DhcpUse(void) \s0,s1
{
    setreg s0, :D
    setreg s1, :N
    lw t0, :D.State(s0)
    if (t0 == :Dhcp.Checking)
    {
        lw t0, :N.Conflict(s1)
        if (t0 != zero)
        {
            call DhcpSend(4)                // somebody else has it: say so and begin again
            call DhcpStart()
            addiu t0, zero, 10
            sw t0, :D.Wait(s0)
            return 0
        }
    }

    addiu t0, zero, :Dhcp.Bound
    sw t0, :D.State(s0)
    sw zero, :D.Tries(s0)
    lw t0, :D.Lease(s0)
    if (t0 == zero)
    {
        addiu t0, zero, 3600
    }

    if (t0 < 10)
    {
        addiu t0, zero, 10
    }

    lw t1, :D.LeaseT1(s0)                   // half of it, and seven eighths, if they make no sense
    lw t2, :D.LeaseT2(s0)
    beq t1, zero, :DhcpUse.own
    slt t3, t1, t2

    beq t3, zero, :DhcpUse.own
    slt t3, t2, t0

    bne t3, zero, :DhcpUse.times
    nop

    DhcpUse.own:
        srl t1, t0, 1
        srl t2, t0, 3
        subu t2, t0, t2

    DhcpUse.times:
        lw t3, :N.Seconds(s1)
        addu t0, t0, t3
        addu t1, t1, t3
        addu t2, t2, t3
        sw t0, :D.End(s0)
        sw t1, :D.T1(s0)
        sw t2, :D.T2(s0)

    lw t0, :D.Mask(s0)
    if (t0 == zero)                         // by the first byte, as it was once
    {
        setreg t0, $00ffffff
    }

    sw t0, :N.Mask(s1)
    lw t0, :D.Router(s0)
    sw t0, :N.Gateway(s1)
    lw t0, :D.Dns(s0)
    if (t0 != zero)
    {
        sw t0, :N.Dns(s1)
        lw t0, :D.Dns+4(s0)
        sw t0, :N.Dns+4(s1)
    }

    lw t0, :D.Offer(s0)
    lw t1, :N.Address(s1)
    sw t0, :N.Address(s1)
    if (t0 != t1)
    {
        call Announce()
    }
}

memalign 4
D:
    addradd 60


//==============================================================================
// TCP: what comes in
//==============================================================================

//------------------------------------------------------------------------------
fnc TcpInput(EE a0, EE a1, EE a2) \s0,s1,s2,s3,s4,s5,s6,s7
{                                           // s0 socket, s1 data, s2 its bytes, s3 sequence, s4 confirmation, s5 flags, s6 window
    s7 = a0
    s1 = a1
    s2 = a2
    slti t0, s2, 20
    bne t0, zero, :TcpInput.end
    lbu t1, $c(s1)

    srl t1, t1, 4
    sll s5, t1, 2                           // bytes of the header
    slti t0, s5, 20
    bne t0, zero, :TcpInput.end
    slt t0, s2, s5

    bne t0, zero, :TcpInput.end
    lw a0, $c(s7)

    lw a1, $10(s7)
    addiu a2, zero, 6
    jal :PseudoSum
    addu a3, s2, zero

    addu a2, v0, zero
    addu a0, s1, zero
    jal :Sum
    addu a1, s2, zero

    ori t0, zero, $ffff
    bne v0, t0, :TcpInput.end
    lw t0, $10(s7)

    setreg t1, :N
    lw t1, :N.Address(t1)
    beq t1, zero, :TcpInput.end
    nop

    bne t0, t1, :TcpInput.end               // to all: that is not for TCP
    nop

    jal :Swap
    lw a0, $4(s1)

    s3 = v0
    jal :Swap
    lw a0, $8(s1)

    s4 = v0
    jal :Swap16
    lhu a0, $e(s1)

    s6 = v0
    setreg t2, :Seg
    lw t0, $c(s7)
    lw t1, $0(s1)
    sw t0, :Seg.From(t2)
    sw t1, :Seg.Ports(t2)
    addu t3, s1, zero
    addu t0, s5, zero
    lbu s5, $d(s1)
    addu s1, s1, t0
    subu s2, s2, t0
    andi t0, s5, 2
    beq t0, zero, :TcpInput.find
    addiu t3, t3, 20

    addiu t0, zero, 536                     // options: only the size of segments is of interest
    sw t0, :Seg.Mss(t2)

    TcpInput.option:
        sltu t0, t3, s1
        beq t0, zero, :TcpInput.find
        lbu t1, $0(t3)

        beq t1, zero, :TcpInput.find
        addiu t0, zero, 1

        beq t1, t0, :TcpInput.option
        addiu t3, t3, 1

        sltu t0, t3, s1
        beq t0, zero, :TcpInput.find
        lbu t4, $0(t3)

        addiu t3, t3, -1
        slti t0, t4, 2
        bne t0, zero, :TcpInput.find
        addu t5, t3, t4

        sltu t0, s1, t5
        bne t0, zero, :TcpInput.find
        addiu t0, zero, 2

        bne t1, t0, :TcpInput.skip
        addiu t0, zero, 4

        bne t4, t0, :TcpInput.skip
        lbu t0, $2(t3)

        lbu t1, $3(t3)
        sll t0, t0, 8
        or t0, t0, t1
        if (t0 < 64)
        {
            addiu t0, zero, 64
        }

        sw t0, :Seg.Mss(t2)

    TcpInput.skip:
        beq zero, zero, :TcpInput.option
        addu t3, t5, zero

    TcpInput.find:
        setreg t2, :Seg
        lhu a1, :Seg.Ports+2(t2)
        lw a2, :Seg.From(t2)
        lhu a3, :Seg.Ports(t2)
        jal :FindPeer
        addiu a0, zero, :Type.Tcp

        s0 = v0
        beq s0, zero, :TcpInput.listener
        nop

        lw t0, :P.State(s0)
        addiu t1, zero, :St.Closed
        beq t0, t1, :TcpInput.listener
        addiu t1, zero, :St.TimeWait

        bne t0, t1, :TcpInput.known
        andi t1, s5, 2

        beq t1, zero, :TcpInput.known       // a new connection may take the place of one that is over
        lw t1, :P.RcvNext(s0)

        subu t1, s3, t1
        blez t1, :TcpInput.known
        nop

        jal :FreePcb
        addu a0, s0, zero


    TcpInput.listener:
        setreg t2, :Seg
        lhu a0, :Seg.Ports+2(t2)
        call FindListener(a0)
        s0 = v0
        bne s0, zero, :TcpInput.listen
        nop

    TcpInput.refuse:                        // nobody is there
        andi t0, s5, 4
        bne t0, zero, :TcpInput.end
        andi t0, s5, 16

        if (t0 != zero)
        {
            addu a0, s4, zero
            addu a1, zero, zero
            addiu a2, zero, 4
            call SendReset(a0, a1, a2)
            return 0
        }

        addu a0, zero, zero
        addu a1, s3, s2
        andi t0, s5, 1
        addu a1, a1, t0
        srl t0, s5, 1
        andi t0, t0, 1
        addu a1, a1, t0
        addiu a2, zero, $14
        call SendReset(a0, a1, a2)
        return 0

    TcpInput.listen:
        andi t0, s5, $14
        bne t0, zero, :TcpInput.refuse
        andi t0, s5, 2

        beq t0, zero, :TcpInput.end
        nop

        addu a0, s0, zero
        addu a1, s3, zero
        jal :NewConnection
        addu a2, s6, zero

        return 0

    TcpInput.known:
        if (t0 == :St.SynSent)
        {
            addu a0, s0, zero
            addu a1, s3, zero
            addu a2, s4, zero
            jal :SynSentInput
            addu a3, s5, zero

            beq v0, zero, :TcpInput.end
            nop

            addiu s3, s3, 1                 // it is open; there may be data already
            andi s5, s5, $fd
            sw s6, :P.Window(s0)
            sw s6, :P.MaxWindow(s0)
        }

    // ---- is it inside the window? What is outside goes
    lw t0, :P.RcvNext(s0)
    andi t1, s5, 4
    if (t1 != zero)
    {
        beq s3, t0, :TcpInput.reset
        subu t1, s3, t0

        bltz t1, :TcpInput.end
        lw t2, :P.RcvEdge(s0)

        subu t1, t2, s3
        blez t1, :TcpInput.end
        nop

        jal :Challenge
        addu a0, s0, zero

        return 0

        TcpInput.reset:
            addiu a1, zero, :E.Reset
            lw t1, :P.State(s0)
            if (t1 == :St.TimeWait)
            {
                return 0
            }

            jal :Kill
            addu a0, s0, zero

            return 0
    }

    andi t1, s5, 2
    if (t1 != zero)
    {
        lw t1, :P.State(s0)
        if (t1 == :St.SynReceived)          // our answer got lost
        {
            addiu t1, s3, 1
            if (t1 == t0)
            {
                jal :SendSyn
                addu a0, s0, zero

                return 0
            }
        }

        jal :Challenge
        addu a0, s0, zero

        return 0
    }

    andi t1, s5, 16
    beq t1, zero, :TcpInput.end
    subu t1, t0, s3                         // so much of it is old

    if (t1 > 0)
    {
        subu t2, s2, t1
        if (t2 < 0)
        {
            andi s5, s5, $fe                // all of it, with its FIN
            addu t1, s2, zero
        }

        addu s1, s1, t1
        subu s2, s2, t1
        addu s3, t0, zero
        lw t2, :P.Flags(s0)
        ori t2, t2, :F.AckNow
        sw t2, :P.Flags(s0)
    }

    lw t2, :P.RcvEdge(s0)
    addu t3, s3, s2
    subu t3, t3, t2                         // so much is behind the window
    if (t3 > 0)
    {
        andi s5, s5, $fe
        if (t3 > s2)
        {
            jal :Challenge
            addu a0, s0, zero

            return 0
        }

        subu s2, s2, t3
        lw t2, :P.Flags(s0)
        ori t2, t2, :F.AckNow
        sw t2, :P.Flags(s0)
    }

    jal :Alive
    addu a0, s0, zero


    // ---- what it confirms
    setreg t1, :Seg
    andi t0, s5, 1
    addu t0, t0, s2
    sw t0, :Seg.Length(t1)
    addu a0, s0, zero
    addu a1, s3, zero
    addu a2, s4, zero
    jal :AckInput
    addu a3, s6, zero

    beq v0, zero, :TcpInput.end
    lw t0, :P.State(s0)

    if (s2 > 0)
    {
        slti t1, t0, :St.Established
        bne t1, zero, :TcpInput.output
        slti t1, t0, :St.CloseWait

        beq t1, zero, :TcpInput.output
        lw t1, :P.Fd(s0)

        if (t1 < 0)
        {
            lw t1, :P.Parent(s0)
            if (t1 == zero)                 // the program closed it: nobody will read this
            {
                jal :Abort
                addu a0, s0, zero

                return 0
            }
        }

        addu a0, s0, zero
        addu a1, s1, zero
        addu a2, s2, zero
        jal :DataInput
        addu a3, s3, zero
    }

    andi t0, s5, 1
    if (t0 != zero)
    {
        lw t0, :P.State(s0)
        slti t1, t0, :St.Established
        bne t1, zero, :TcpInput.output
        lw t1, :P.Flags(s0)

        addu t2, s3, s2
        andi t3, t1, :F.FinKnown
        if (t3 == zero)
        {
            sw t2, :P.FinSeq(s0)
        }

        ori t1, t1, :F.KnownNow
        sw t1, :P.Flags(s0)
    }

    jal :FinInput
    addu a0, s0, zero


    TcpInput.output:
        call TcpOutput(s0, 0)

    TcpInput.end:
        nop
}

define Seg.From         $0                  // the segment that is being looked at
define Seg.Ports        $4
define Seg.Mss          $8
define Seg.Length       $c                  // data and FIN

memalign 4
Seg:
    addradd 12


//------------------------------------------------------------------------------
// Alive(socket): with SO_KEEPALIVE the peer is asked after two hours without a word
//------------------------------------------------------------------------------
fnc Alive(EE a0) \s0
{
    s0 = a0
    lw t0, :P.Options(s0)
    andi t0, t0, :O.KeepAlive
    beq t0, zero, :Alive.end
    lw t0, :P.State(s0)

    addiu t1, zero, :St.Established
    beq t0, t1, :Alive.set
    addiu t1, zero, :St.CloseWait

    bne t0, t1, :Alive.end
    nop

    Alive.set:
        sw zero, :P.Protocol(s0)
        setreg a0, 8100000
        jal :After
        nop

        sw v0, :P.WaitTime(s0)

    Alive.end:
        nop
}


//------------------------------------------------------------------------------
fnc FindListener(EE a0) \-none                          // port
{
    setreg t0, :N
    lw v0, :N.Pcbs(t0)
    addiu t0, zero, :Pcb.Count
    addiu t2, zero, :St.Listen

    FindListener.next:
        lw t1, :P.State(v0)
        bne t1, t2, :FindListener.other
        lhu t1, :P.LocalPort(v0)

        beq t1, a0, :FindListener.end
        nop

    FindListener.other:
        addiu t0, t0, -1
        bne t0, zero, :FindListener.next
        addiu v0, v0, :P.Size

    addu v0, zero, zero

    FindListener.end:
        nop
}


//------------------------------------------------------------------------------
fnc NewConnection(EE a0, EE a1, EE a2) \s0,s1,s2,s3     // listener, sequence, window
{
    s0 = a0
    s1 = a1
    s2 = a2
    setreg t0, :N
    lw t1, :N.Pcbs(t0)
    addu t2, zero, zero
    for (t3 = 0; t3 < :Pcb.Count; t3 += 1)
    {
        lw t4, :P.Type(t1)
        lw t5, :P.Parent(t1)
        if (t4 != zero)
        {
            if (t5 == s0)
            {
                addiu t2, t2, 1
            }
        }

        addiu t1, t1, :P.Size
    }

    lw t3, :P.Backlog(s0)
    if (t2 >= t3)
    {
        return 0                            // it will ask again
    }

    call NewPcb(:Type.Tcp)
    if (v0 == zero)
    {
        return 0
    }

    s3 = v0
    sw s0, :P.Parent(s3)
    lw t0, :P.Options(s0)
    lw t1, :P.RxSize(s0)
    lw t2, :P.TxSize(s0)
    sw t0, :P.Options(s3)
    sw t1, :P.RxSize(s3)
    sw t2, :P.TxSize(s3)
    setreg t2, :Seg
    lw t0, :Seg.From(t2)
    lhu t1, :Seg.Ports+2(t2)
    lhu t3, :Seg.Ports(t2)
    sw t0, :P.Peer(s3)
    sh t1, :P.LocalPort(s3)
    sh t3, :P.PeerPort(s3)
    jal :OpenPcb
    addu a0, s3, zero

    addiu t0, s1, 1
    sw t0, :P.RcvNext(s3)
    sw t0, :P.RcvRead(s3)
    sw t0, :P.RcvEdge(s3)
    sw s2, :P.Window(s3)
    sw s2, :P.MaxWindow(s3)
    sw s1, :P.Wl1(s3)
    jal :SetMss
    addu a0, s3, zero

    addiu t0, zero, :St.SynReceived
    sw t0, :P.State(s3)
    jal :SendSyn
    addu a0, s3, zero
}


//------------------------------------------------------------------------------
fnc SetMss(EE a0) \-none                                // from the peer's SYN; and the first window
{
    setreg t0, :Seg
    lw t1, :Seg.Mss(t0)
    if (t1 > 1460)
    {
        addiu t1, zero, 1460
    }

    sw t1, :P.Mss(a0)
    sll t2, t1, 2
    addiu t3, zero, 4380
    slt t4, t2, t3
    if (t4 == zero)
    {
        addu t2, t3, zero
    }

    sw t2, :P.Cwnd(a0)
}


//------------------------------------------------------------------------------
// OpenPcb(socket): numbers for a new connection
//------------------------------------------------------------------------------
fnc OpenPcb(EE a0) \s0
{
    s0 = a0
    setreg t0, :N
    lw t1, :N.Address(t0)
    sw t1, :P.Local(s0)
    setreg a1, :Tuple                       // the clock and a secret of the two ends
    lw t2, :P.Peer(s0)
    lw t3, :P.LocalPort(s0)
    sw t1, $0(a1)
    sw t2, $4(a1)
    sw t3, $8(a1)
    setreg a0, :IsnKey
    setreg a2, :Pool.isn
    call Block(a0, a1, a2)
    setreg t0, :Pool.isn
    lw t1, $0(t0)
    setreg t0, :N
    lw t2, :N.Clock(t0)
    lw t3, :N.Clock+4(t0)
    srl t2, t2, 7
    sll t3, t3, 25
    or t2, t2, t3
    addu t1, t1, t2
    sw t1, :P.Una(s0)
    sw t1, :P.Wl2(s0)
    addiu t1, t1, 1
    sw t1, :P.Next(s0)
    sw t1, :P.Max(s0)
    sw t1, :P.TxEnd(s0)
    setreg t1, $7fffffff
    sw t1, :P.Ssthresh(s0)
    addiu t1, zero, :Second
    sw t1, :P.Rto(s0)
    sw zero, :P.Srtt(s0)
    sw zero, :P.Retries(s0)
    sw zero, :P.Flags(s0)
    sw zero, :P.Dup(s0)
    lw t1, :N.Now(t0)
    ori t1, t1, 1
    sw t1, :P.RttTime(s0)
    lw t1, :P.Una(s0)
    sw t1, :P.RttSeq(s0)
}

memalign 4
Tuple:
    addradd 12

Pool.isn:
    addradd 60


//------------------------------------------------------------------------------
// SynSentInput(socket, sequence, confirmation, flags): 1 if it is open now
//------------------------------------------------------------------------------
fnc SynSentInput(EE a0, EE a1, EE a2, EE a3) \s0,s1,s2,s3
{
    s0 = a0
    s1 = a1
    s2 = a2
    s3 = a3
    lw t0, :P.Max(s0)
    andi t1, s3, 16
    if (t1 != zero)
    {
        if (s2 != t0)
        {
            andi t1, s3, 4
            if (t1 == zero)
            {
                addu a0, s2, zero
                addu a1, zero, zero
                addiu a2, zero, 4
                call SendReset(a0, a1, a2)
            }

            return 0
        }
    }

    andi t1, s3, 4
    if (t1 != zero)
    {
        andi t1, s3, 16
        if (t1 != zero)
        {
            call Kill(s0, :E.Refused)
        }

        return 0
    }

    andi t1, s3, 2
    if (t1 == zero)
    {
        return 0
    }

    addiu t0, s1, 1
    sw t0, :P.RcvNext(s0)
    sw t0, :P.RcvRead(s0)
    sw t0, :P.RcvEdge(s0)
    sw s1, :P.Wl1(s0)
    jal :SetMss
    addu a0, s0, zero

    andi t1, s3, 16
    if (t1 == zero)                         // both began at once
    {
        addiu t0, zero, :St.SynReceived
        sw t0, :P.State(s0)
        jal :SendSyn
        addu a0, s0, zero

        return 0
    }

    jal :Rtt
    addu a0, s0, zero

    sw s2, :P.Una(s0)
    sw s2, :P.Wl2(s0)
    sw zero, :P.SendTime(s0)
    sw zero, :P.Retries(s0)
    sw zero, :P.Error(s0)
    addiu t0, zero, :St.Established
    sw t0, :P.State(s0)
    lw t0, :P.Flags(s0)
    ori t0, t0, :F.AckNow
    sw t0, :P.Flags(s0)
    jal :Wake
    addu a0, s0, zero

    return 1
}


//------------------------------------------------------------------------------
// Rtt(socket): the time of the segment that was just confirmed
//------------------------------------------------------------------------------
fnc Rtt(EE a0)
{
    lw t0, :P.RttTime(a0)
    beq t0, zero, :Rtt.end
    sw zero, :P.RttTime(a0)

    setreg t1, :N
    lw t1, :N.Now(t1)
    subu t1, t1, t0
    if (t1 < 1)
    {
        addiu t1, zero, 1
    }

    lw t2, :P.Srtt(a0)
    lw t3, :P.Var(a0)
    if (t2 == zero)
    {
        sll t2, t1, 3
        sll t3, t1, 1
    }
    else
    {
        srl t4, t2, 3
        subu t4, t1, t4                     // how far it is off
        addu t2, t2, t4
        if (t4 < 0)
        {
            subu t4, zero, t4
        }

        srl t5, t3, 2
        subu t4, t4, t5
        addu t3, t3, t4
    }

    sw t2, :P.Srtt(a0)
    sw t3, :P.Var(a0)
    call SetRto(a0)

    Rtt.end:
        nop
}


//------------------------------------------------------------------------------
fnc SetRto(EE a0) \-none                                // how long to wait before sending again
{
    lw t2, :P.Srtt(a0)
    lw t3, :P.Var(a0)
    if (t2 != zero)
    {
        srl t2, t2, 3
        addu t2, t2, t3
        addiu t2, t2, 12                    // the clock of the timers
        if (t2 < 338)                       // 0.3 s
        {
            addiu t2, zero, 338
        }

        setreg t3, 67500                    // a minute
        if (t2 > t3)
        {
            addu t2, t3, zero
        }

        sw t2, :P.Rto(a0)
    }
}


//------------------------------------------------------------------------------
// AckInput(socket, sequence, confirmation, window): 0 = nothing more to do with this segment
//------------------------------------------------------------------------------
fnc AckInput(EE a0, EE a1, EE a2, EE a3) \s0,s1,s2,s3,s4
{
    s0 = a0
    s1 = a1
    s2 = a2
    s3 = a3
    lw t0, :P.State(s0)
    lw t1, :P.Max(s0)
    if (t0 == :St.SynReceived)
    {
        if (s2 != t1)
        {
            addu a0, s2, zero
            addu a1, zero, zero
            addiu a2, zero, 4
            call SendReset(a0, a1, a2)
            return 0
        }

        jal :AllocBuffers
        addu a0, s0, zero

        if (v0 == zero)
        {
            jal :Abort
            addu a0, s0, zero

            return 0
        }

        jal :Rtt
        addu a0, s0, zero

        addiu t0, zero, :St.Established
        sw t0, :P.State(s0)
        sw s2, :P.Una(s0)
        sw s1, :P.Wl1(s0)
        sw s2, :P.Wl2(s0)
        sw s3, :P.Window(s0)
        sw s3, :P.MaxWindow(s0)
        sw zero, :P.SendTime(s0)
        sw zero, :P.Retries(s0)
        sw zero, :P.Error(s0)
        setreg t0, :N
        lw t1, :N.Serial(t0)
        addiu t1, t1, 1
        sw t1, :N.Serial(t0)
        sw t1, :P.Order(s0)
        jal :Wake
        addu a0, s0, zero

        lw a0, :P.Parent(s0)
        if (a0 != zero)
        {
            call Wake(a0)
        }

        return 1
    }

    subu t2, s2, t1
    if (t2 > 0)                             // we never sent that
    {
        jal :Challenge
        addu a0, s0, zero

        return 0
    }

    lw t2, :P.Una(s0)
    subu s4, s2, t2
    if (s4 < 0)                             // old
    {
        return 1
    }

    if (s4 == zero)
    {
        lw t3, :P.Window(s0)
        if (t3 == zero)
        {
            sw zero, :P.Retries(s0)         // it lives, only has no room
        }

        beq t1, t2, :AckInput.window
        nop

        setreg t0, :Seg
        lw t0, :Seg.Length(t0)
        bne t0, zero, :AckInput.window
        nop

        bne t3, s3, :AckInput.window
        lw t0, :P.Dup(s0)

        addiu t0, t0, 1
        sw t0, :P.Dup(s0)
        lw t4, :P.Mss(s0)
        if (t0 == 3)                        // something got lost: send it again now
        {
            jal :HalfFlight
            addu a0, s0, zero

            lw t0, :P.Max(s0)
            sw t0, :P.Recover(s0)
            sw zero, :P.RttTime(s0)
            jal :SendAgain
            addu a0, s0, zero

            lw t0, :P.Ssthresh(s0)
            lw t4, :P.Mss(s0)
            sll t5, t4, 1
            addu t5, t5, t4
            addu t0, t0, t5
            sw t0, :P.Cwnd(s0)
            beq zero, zero, :AckInput.window
            nop
        }

        if (t0 > 3)
        {
            lw t0, :P.Cwnd(s0)
            addu t0, t0, t4
            sw t0, :P.Cwnd(s0)
        }

        beq zero, zero, :AckInput.window
        nop
    }

    // ---- something new is confirmed
    lw t0, :P.RttTime(s0)
    if (t0 != zero)
    {
        lw t0, :P.RttSeq(s0)
        subu t0, s2, t0
        if (t0 > 0)
        {
            jal :Rtt
            addu a0, s0, zero
        }
    }

    jal :SetRto
    addu a0, s0, zero

    sw zero, :P.Retries(s0)
    sw s2, :P.Una(s0)
    lw t0, :P.Next(s0)
    subu t0, s2, t0
    if (t0 > 0)
    {
        sw s2, :P.Next(s0)
    }

    lw t0, :P.Dup(s0)
    lw t4, :P.Mss(s0)
    lw t5, :P.Cwnd(s0)
    if (t0 >= 3)
    {
        lw t0, :P.Recover(s0)
        subu t0, s2, t0
        if (t0 < 0)                         // there is another gap
        {
            subu t5, t5, s4
            addu t5, t5, t4
            if (t5 < t4)
            {
                addu t5, t4, zero
            }

            sw t5, :P.Cwnd(s0)
            jal :SendAgain
            addu a0, s0, zero
        }
        else
        {
            lw t0, :P.Ssthresh(s0)
            sw t0, :P.Cwnd(s0)
            sw zero, :P.Dup(s0)
        }
    }
    else
    {
        sw zero, :P.Dup(s0)
        lw t0, :P.Ssthresh(s0)
        if (t5 < t0)
        {
            addu t0, s4, zero               // slow start
            if (t0 > t4)
            {
                addu t0, t4, zero
            }
        }
        else
        {
            multu t4, t4
            mflo t0
            divu t0, t5
            mflo t0
            addiu t0, t0, 1
        }

        addu t5, t5, t0
        setreg t0, 1000000
        if (t5 < t0)
        {
            sw t5, :P.Cwnd(s0)
        }
    }

    lw t0, :P.Max(s0)
    sw zero, :P.SendTime(s0)
    if (s2 != t0)
    {
        jal :After
        lw a0, :P.Rto(s0)

        sw v0, :P.SendTime(s0)
    }

    jal :Wake
    addu a0, s0, zero

    lw t0, :P.Flags(s0)
    andi t0, t0, :F.FinQueued
    beq t0, zero, :AckInput.window
    lw t0, :P.TxEnd(s0)

    addiu t0, t0, 1
    bne s2, t0, :AckInput.window
    lw t0, :P.State(s0)

    // ---- our end is confirmed too
    if (t0 == :St.FinWait1)
    {
        addiu t0, zero, :St.FinWait2
        sw t0, :P.State(s0)
        lw t0, :P.Fd(s0)
        if (t0 < 0)
        {
            setreg a0, 22500                // 20 s for the other end
            jal :After
            nop

            sw v0, :P.WaitTime(s0)
        }

        beq zero, zero, :AckInput.window
        nop
    }

    if (t0 == :St.Closing)
    {
        jal :EnterTimeWait
        addu a0, s0, zero

        return 0
    }

    if (t0 == :St.LastAck)
    {
        call Kill(s0, 0)
        return 0
    }

    AckInput.window:
        lw t0, :P.Wl1(s0)
        subu t0, t0, s1
        bltz t0, :AckInput.newer
        nop

        bne t0, zero, :AckInput.end
        lw t0, :P.Wl2(s0)

        subu t0, s2, t0
        bltz t0, :AckInput.end
        nop

    AckInput.newer:
        lw t0, :P.Window(s0)
        sw s3, :P.Window(s0)
        sw s1, :P.Wl1(s0)
        sw s2, :P.Wl2(s0)
        lw t1, :P.MaxWindow(s0)
        if (s3 > t1)
        {
            sw s3, :P.MaxWindow(s0)
        }

        bne t0, zero, :AckInput.end
        nop

        beq s3, zero, :AckInput.end         // room again: what was tried meanwhile did not get in
        lw t0, :P.Una(s0)

        sw t0, :P.Next(s0)
        sw zero, :P.SendTime(s0)
        jal :SetRto
        addu a0, s0, zero


    AckInput.end:
        return 1
}


//------------------------------------------------------------------------------
fnc HalfFlight(EE a0) \-none                            // Ssthresh = half of what is on its way, two segments at least
{
    lw t0, :P.Max(a0)
    lw t1, :P.Una(a0)
    lw t2, :P.Mss(a0)
    subu t0, t0, t1
    srl t0, t0, 1
    sll t2, t2, 1
    if (t0 < t2)
    {
        addu t0, t2, zero
    }

    sw t0, :P.Ssthresh(a0)
}


//------------------------------------------------------------------------------
// DataInput(socket, data, bytes, sequence): all of it is inside the window
//------------------------------------------------------------------------------
fnc DataInput(EE a0, EE a1, EE a2, EE a3) \s0,s1,s2,s3
{
    s0 = a0
    s1 = a1
    s2 = a2
    s3 = a3
    lw t0, :P.Flags(s0)
    lw t1, :P.RcvNext(s0)
    andi t2, t0, :F.NoRead
    if (t2 != zero)
    {
        ori t0, t0, :F.AckNow
        sw t0, :P.Flags(s0)
        if (s3 == t1)
        {
            addu t1, t1, s2
            sw t1, :P.RcvNext(s0)
            sw t1, :P.RcvRead(s0)
        }

        return 0
    }

    lw a0, :P.Rx(s0)
    lw a1, :P.RxSize(s0)
    addu a2, s3, zero
    addu a3, s1, zero
    jal :RingIn
    addu t0, s2, zero

    lw t0, :P.Flags(s0)
    lw t1, :P.RcvNext(s0)
    addu t2, s3, s2
    addiu t3, s0, :P.Early
    addiu t4, t3, 32
    if (s3 == t1)
    {
        addu t7, zero, zero                 // was there something behind it already?

        DataInput.again:
            addu t5, t3, zero

        DataInput.piece:
            lw t6, $0(t5)
            lw t8, $4(t5)
            beq t6, t8, :DataInput.other
            subu t9, t6, t2

            bgtz t9, :DataInput.other
            addiu t7, zero, 1

            sw t8, $0(t5)                   // it is joined
            subu t9, t8, t2
            blez t9, :DataInput.again
            nop

            beq zero, zero, :DataInput.again
            addu t2, t8, zero

        DataInput.other:
            addiu t5, t5, 8
            bne t5, t4, :DataInput.piece
            nop

        sw t2, :P.RcvNext(s0)
        andi t5, t0, :F.Segment
        or t5, t5, t7
        if (t5 != zero)                     // every second one gets an answer at once
        {
            ori t0, t0, :F.AckNow
            sw t0, :P.Flags(s0)
        }
        else
        {
            ori t0, t0, :F.Segment
            sw t0, :P.Flags(s0)
            jal :After
            addiu a0, zero, 45              // 40 ms

            sw v0, :P.AckTime(s0)
        }

        jal :Wake
        addu a0, s0, zero

        return 0
    }

    ori t0, t0, :F.AckNow
    sw t0, :P.Flags(s0)
    addu t1, s3, zero                       // the piece from t1 to t2, joined with those it touches
    addu t7, zero, zero                     // a free place
    addu t5, t3, zero

    DataInput.join:
        lw t6, $0(t5)
        lw t8, $4(t5)
        beq t6, t8, :DataInput.free
        subu t9, t6, t2

        bgtz t9, :DataInput.next
        subu t9, t1, t8

        bgtz t9, :DataInput.next
        subu t9, t6, t1

        if (t9 < 0)
        {
            addu t1, t6, zero
        }

        subu t9, t8, t2
        if (t9 > 0)
        {
            addu t2, t8, zero
        }

        sw t8, $0(t5)

    DataInput.free:
        addu t7, t5, zero

    DataInput.next:
        addiu t5, t5, 8
        bne t5, t4, :DataInput.join
        nop

    if (t7 != zero)                         // if all are taken it has to come again
    {
        sw t1, $0(t7)
        sw t2, $4(t7)
    }
}


//------------------------------------------------------------------------------
// FinInput(socket): the peer's end, if all data before it is here
//------------------------------------------------------------------------------
fnc FinInput(EE a0) \s0
{
    s0 = a0
    lw t0, :P.Flags(s0)
    andi t1, t0, :F.FinBoth
    addiu t2, zero, :F.FinKnown
    bne t1, t2, :FinInput.end
    lw t1, :P.FinSeq(s0)

    lw t2, :P.RcvNext(s0)
    bne t1, t2, :FinInput.end
    addiu t2, t2, 1

    sw t2, :P.RcvNext(s0)
    ori t0, t0, :F.GotNow
    sw t0, :P.Flags(s0)
    lw t0, :P.State(s0)
    if (t0 == :St.Established)
    {
        addiu t1, zero, :St.CloseWait
        sw t1, :P.State(s0)
    }

    if (t0 == :St.FinWait1)
    {
        addiu t1, zero, :St.Closing
        sw t1, :P.State(s0)
    }

    if (t0 == :St.FinWait2)
    {
        jal :EnterTimeWait
        addu a0, s0, zero
    }

    jal :Wake
    addu a0, s0, zero


    FinInput.end:
        nop
}


//------------------------------------------------------------------------------
fnc EnterTimeWait(EE a0) \s0
{
    s0 = a0
    addiu t0, zero, :St.TimeWait
    sw t0, :P.State(s0)
    sw zero, :P.SendTime(s0)
    sw zero, :P.AckTime(s0)
    setreg a0, 33750                        // 30 s
    jal :After
    nop

    sw v0, :P.WaitTime(s0)
    lw t0, :P.Fd(s0)
    if (t0 < 0)
    {
        jal :FreeBuffers
        addu a0, s0, zero
    }

    jal :Wake
    addu a0, s0, zero
}


//==============================================================================
// TCP: what goes out
//==============================================================================

//------------------------------------------------------------------------------
// TcpOutput(socket, force): sends what may go now. Force: at least something
//------------------------------------------------------------------------------
fnc TcpOutput(EE a0, EE a1) \s0,s1,s2,s3,s4
{
    s0 = a0
    s1 = a1

    TcpOutput.next:
        lw t0, :P.State(s0)
        slti t1, t0, :St.Established
        bne t1, zero, :TcpOutput.end
        addiu t1, zero, :St.FinWait2

        beq t0, t1, :TcpOutput.answer
        addiu t1, zero, :St.TimeWait

        beq t0, t1, :TcpOutput.answer
        lw s4, :P.Next(s0)

        lw t0, :P.TxEnd(s0)
        subu t1, t0, s4                     // t1: bytes that wait
        bltz t1, :TcpOutput.answer          // the end is sent already
        lw t2, :P.Window(s0)

        lw t3, :P.Cwnd(s0)
        lw t4, :P.Una(s0)
        subu t5, s4, t4                     // on their way
        if (t2 > t3)
        {
            addu t2, t3, zero
        }

        subu t2, t2, t5                     // room
        if (s1 != zero)
        {
            if (t2 < 1)
            {
                addiu t2, zero, 1
            }
        }

        lw t6, :P.Mss(s0)
        s2 = t1
        if (s2 > t6)
        {
            s2 = t6
        }

        if (s2 > t2)
        {
            s2 = t2
        }

        if (s2 < 0)
        {
            addu s2, zero, zero
        }

        addu s3, zero, zero                 // with the end?
        lw t7, :P.Flags(s0)
        andi t7, t7, :F.FinQueued
        if (t7 != zero)
        {
            if (s2 == t1)
            {
                addiu s3, zero, 1
                beq zero, zero, :TcpOutput.send
                nop
            }
        }

        beq s2, zero, :TcpOutput.wait
        nop

        beq s2, t6, :TcpOutput.send
        nop

        bne s1, zero, :TcpOutput.send
        lw t7, :P.Max(s0)

        subu t7, s4, t7                     // again
        bltz t7, :TcpOutput.send
        lw t7, :P.MaxWindow(s0)

        sll t8, s2, 1
        slt t7, t8, t7
        beq t7, zero, :TcpOutput.send
        nop

        bne s2, t1, :TcpOutput.wait
        lw t7, :P.Options(s0)

        beq t5, zero, :TcpOutput.send       // little pieces wait for what is on its way
        andi t7, t7, :O.NoDelay

        beq t7, zero, :TcpOutput.wait
        nop

    TcpOutput.send:
        addiu a3, zero, $10
        if (s2 == t1)
        {
            ori a3, a3, 8
        }

        or a3, a3, s3
        addu a0, s0, zero
        addu a1, s4, zero
        jal :SendSegment
        addu a2, s2, zero

        addu s1, zero, zero
        addu t0, s4, s2
        addu t0, t0, s3
        sw t0, :P.Next(s0)
        lw t1, :P.Max(s0)
        subu t2, t0, t1
        if (t2 > 0)
        {
            sw t0, :P.Max(s0)
            lw t2, :P.RttTime(s0)
            if (t2 == zero)
            {
                if (s4 == t1)               // sent for the first time: measure it
                {
                    setreg t2, :N
                    lw t2, :N.Now(t2)
                    ori t2, t2, 1
                    sw t2, :P.RttTime(s0)
                    sw s4, :P.RttSeq(s0)
                }
            }
        }

        lw t0, :P.SendTime(s0)
        if (t0 == zero)
        {
            jal :After
            lw a0, :P.Rto(s0)

            sw v0, :P.SendTime(s0)
        }

        bne s3, zero, :TcpOutput.end
        nop

        beq zero, zero, :TcpOutput.next
        nop

    TcpOutput.wait:                         // data, but the window is closed: ask when the time is over
        blez t1, :TcpOutput.answer
        lw t0, :P.SendTime(s0)

        bne t5, zero, :TcpOutput.answer
        nop

        bne t0, zero, :TcpOutput.answer
        nop

        jal :After
        lw a0, :P.Rto(s0)

        sw v0, :P.SendTime(s0)

    TcpOutput.answer:
        lw t0, :P.Flags(s0)
        andi t0, t0, :F.AckNow
        beq t0, zero, :TcpOutput.end
        nop

        jal :SendAck
        addu a0, s0, zero


    TcpOutput.end:
        nop
}


//------------------------------------------------------------------------------
fnc SendAck(EE a0)                                      // without data
{
    lw a1, :P.Max(a0)
    lw t0, :P.Window(a0)
    if (t0 == zero)
    {
        lw t0, :P.Una(a0)
        subu t1, a1, t0
        if (t1 == 1)                        // the byte that asks for the window does not count
        {
            addu a1, t0, zero
        }
    }

    addu a2, zero, zero
    jal :SendSegment
    addiu a3, zero, $10
}


//------------------------------------------------------------------------------
fnc SendAgain(EE a0)                                    // the first segment that is not confirmed
{
    lw a1, :P.Una(a0)
    lw t0, :P.TxEnd(a0)
    lw t1, :P.Max(a0)
    lw t2, :P.Mss(a0)
    lw t3, :P.Flags(a0)
    subu a2, t0, a1
    subu t4, t1, a1
    if (a2 > t2)
    {
        addu a2, t2, zero
    }

    if (a2 > t4)
    {
        addu a2, t4, zero
    }

    if (a2 < 0)
    {
        addu a2, zero, zero
    }

    addiu a3, zero, $10
    addu t4, a1, a2
    andi t3, t3, :F.FinQueued
    if (t3 != zero)
    {
        if (t4 == t0)
        {
            if (t1 != t0)
            {
                addiu a3, zero, $11
            }
        }
    }

    jal :SendSegment
    nop
}


//------------------------------------------------------------------------------
fnc SendSyn(EE a0) \s0
{
    s0 = a0
    setreg t0, :X
    lw t1, :P.Una(s0)
    sw t1, :X.Seq(t0)
    sw zero, :X.Ack(t0)
    lw t1, :P.State(s0)
    addiu t2, zero, 2
    lw t3, :P.RxSize(s0)
    if (t1 == :St.SynReceived)
    {
        lw t1, :P.RcvNext(s0)
        sw t1, :X.Ack(t0)
        addu t1, t1, t3
        sw t1, :P.RcvEdge(s0)
        addiu t2, zero, $12
    }

    sw t2, :X.Flags(t0)
    sw t3, :X.Window(t0)
    sw zero, :X.Length(t0)
    lw t1, :P.Peer(s0)
    lw t2, :P.LocalPort(s0)
    sw t1, :X.Peer(t0)
    sw t2, :X.Ports(t0)
    jal :After
    lw a0, :P.Rto(s0)

    sw v0, :P.SendTime(s0)
    call TcpSend()
}


//------------------------------------------------------------------------------
// SendSegment(socket, sequence, bytes from the ring, flags)
//------------------------------------------------------------------------------
fnc SendSegment(EE a0, EE a1, EE a2, EE a3) \s0,s1
{
    s0 = a0
    setreg s1, :X
    sw a1, :X.Seq(s1)
    sw a2, :X.Length(s1)
    sw a3, :X.Flags(s1)
    lw t1, :P.Peer(s0)
    lw t2, :P.LocalPort(s0)
    lw t3, :P.RcvNext(s0)
    sw t1, :X.Peer(s1)
    sw t2, :X.Ports(s1)
    sw t3, :X.Ack(s1)
    lw t0, :P.RcvRead(s0)                   // the window grows only by pieces worth it
    lw t1, :P.RxSize(s0)
    addu t0, t0, t1
    lw t2, :P.RcvEdge(s0)
    subu t4, t0, t2
    srl t5, t1, 1
    lw t6, :P.Mss(s0)
    if (t5 > t6)
    {
        addu t5, t6, zero
    }

    if (t4 >= t5)
    {
        sw t0, :P.RcvEdge(s0)
        addu t2, t0, zero
    }

    subu t2, t2, t3
    if (t2 < 0)
    {
        addu t2, zero, zero
    }

    sw t2, :X.Window(s1)
    lw t0, :P.Flags(s0)
    andi t0, t0, $ffde                      // nothing has to be confirmed now
    sw t0, :P.Flags(s0)
    sw zero, :P.AckTime(s0)
    if (a2 > 0)
    {
        addu t0, a2, zero
        addu a2, a1, zero
        lw a0, :P.Tx(s0)
        lw a1, :P.TxSize(s0)
        setreg t1, :N
        lw a3, :N.Tx(t1)
        jal :RingOut
        addiu a3, a3, 56
    }

    call TcpSend()
}


//------------------------------------------------------------------------------
// TcpSend(): the segment in X; its data is at 56 in N.Tx
//------------------------------------------------------------------------------
fnc TcpSend(void) \s0,s1,s2
{
    setreg s0, :X
    setreg t0, :N
    lw s1, :N.Tx(t0)
    addiu s1, s1, 36
    lw t0, :X.Ports(s0)
    sw t0, $0(s1)
    jal :Swap
    lw a0, :X.Seq(s0)

    sw v0, $4(s1)
    jal :Swap
    lw a0, :X.Ack(s0)

    sw v0, $8(s1)
    addiu s2, zero, 20
    lw t0, :X.Flags(s0)
    sb t0, $d(s1)
    andi t0, t0, 2
    if (t0 != zero)
    {
        addiu s2, zero, 24
        setreg t0, $b4050402                // the largest segment: 1460
        sw t0, $14(s1)
    }

    sll t0, s2, 2
    sb t0, $c(s1)
    jal :Swap16
    lw a0, :X.Window(s0)

    sh v0, $e(s1)
    sw zero, $10(s1)
    lw t0, :X.Length(s0)
    addu s2, s2, t0
    setreg t0, :N
    lw a0, :N.Address(t0)
    lw a1, :X.Peer(s0)
    addiu a2, zero, 6
    jal :PseudoSum
    addu a3, s2, zero

    addu a2, v0, zero
    addu a0, s1, zero
    jal :Sum
    addu a1, s2, zero

    nor v0, v0, zero
    sh v0, $10(s1)
    lw a0, :X.Peer(s0)
    addiu a1, zero, 6
    addu a2, s2, zero
    jal :IpOut
    addu a3, zero, zero
}

memalign 4
X:
    addradd 28


//------------------------------------------------------------------------------
// SendReset(sequence, confirmation, flags): answers the segment in Seg
//------------------------------------------------------------------------------
fnc SendReset(EE a0, EE a1, EE a2)
{
    setreg t0, :N
    lw t1, :N.AckLeft(t0)
    if (t1 == zero)
    {
        return 0
    }

    addiu t1, t1, -1
    sw t1, :N.AckLeft(t0)
    setreg t0, :X
    sw a0, :X.Seq(t0)
    sw a1, :X.Ack(t0)
    sw a2, :X.Flags(t0)
    sw zero, :X.Window(t0)
    sw zero, :X.Length(t0)
    setreg t1, :Seg
    lw t2, :Seg.From(t1)
    lhu t3, :Seg.Ports(t1)
    lhu t4, :Seg.Ports+2(t1)
    sw t2, :X.Peer(t0)
    sh t4, :X.Ports(t0)
    sh t3, :X.Ports+2(t0)
    call TcpSend()
}


//------------------------------------------------------------------------------
fnc Challenge(EE a0)                                    // tells where we are; not without end
{
    setreg t0, :N
    lw t1, :N.AckLeft(t0)
    if (t1 != zero)
    {
        addiu t1, t1, -1
        sw t1, :N.AckLeft(t0)
        jal :SendAck
        nop
    }
}


//------------------------------------------------------------------------------
fnc TcpTimers(EE a0) \s0,s1
{
    s0 = a0
    setreg t0, :N
    lw s1, :N.Now(t0)
    lw t0, :P.AckTime(s0)
    beq t0, zero, :TcpTimers.send
    subu t1, s1, t0

    bltz t1, :TcpTimers.send
    lw t2, :P.Flags(s0)

    sw zero, :P.AckTime(s0)
    ori t2, t2, :F.AckNow
    sw t2, :P.Flags(s0)
    call TcpOutput(s0, 0)

    TcpTimers.send:
        lw t0, :P.SendTime(s0)
        beq t0, zero, :TcpTimers.wait
        subu t1, s1, t0

        bltz t1, :TcpTimers.wait
        nop

        jal :Timeout
        addu a0, s0, zero


    TcpTimers.wait:
        lw t0, :P.WaitTime(s0)
        beq t0, zero, :TcpTimers.end
        subu t1, s1, t0

        bltz t1, :TcpTimers.end
        lw t2, :P.State(s0)

        sw zero, :P.WaitTime(s0)
        if (t2 == :St.TimeWait)
        {
            call Kill(s0, 0)
            return 0
        }

        if (t2 == :St.FinWait2)
        {
            call Kill(s0, 0)
            return 0
        }

        lw t0, :P.Protocol(s0)              // nothing for a long time: does the peer still live?
        addiu t0, t0, 1
        sw t0, :P.Protocol(s0)
        if (t0 > 9)
        {
            call Kill(s0, :E.TimedOut)
            return 0
        }

        setreg a0, 84375                    // 75 s for the answer
        jal :After
        nop

        sw v0, :P.WaitTime(s0)
        lw a1, :P.Una(s0)
        addiu a1, a1, -1                    // an old number: it has to answer that
        addu a0, s0, zero
        addu a2, zero, zero
        jal :SendSegment
        addiu a3, zero, $10

    TcpTimers.end:
        nop
}


//------------------------------------------------------------------------------
// Timeout(socket): the answer did not come in time
//------------------------------------------------------------------------------
fnc Timeout(EE a0) \s0
{
    s0 = a0
    sw zero, :P.SendTime(s0)
    lw t0, :P.Retries(s0)
    addiu t0, t0, 1
    sw t0, :P.Retries(s0)
    lw t1, :P.State(s0)
    addiu t2, zero, 12
    if (t1 < :St.Established)
    {
        addiu t2, zero, 4                   // half a minute in all
    }

    if (t0 > t2)
    {
        call Kill(s0, :E.TimedOut)
        return 0
    }

    sw zero, :P.RttTime(s0)
    lw t2, :P.Rto(s0)
    sll t2, t2, 1
    setreg t3, 67500
    if (t2 > t3)
    {
        addu t2, t3, zero
    }

    sw t2, :P.Rto(s0)
    if (t1 < :St.Established)
    {
        jal :SendSyn
        addu a0, s0, zero

        return 0
    }

    jal :HalfFlight
    addu a0, s0, zero

    lw t0, :P.Mss(s0)
    sw t0, :P.Cwnd(s0)
    sw zero, :P.Dup(s0)
    lw t0, :P.Una(s0)
    sw t0, :P.Next(s0)
    call TcpOutput(s0, 1)
}


//==============================================================================
// Sockets: places and memory
//==============================================================================

//------------------------------------------------------------------------------
// NewPcb(type): a free one, or one that only waits for its time to end; 0 if there is none
//------------------------------------------------------------------------------
fnc NewPcb(EE a0) \s0,s1
{
    s1 = a0
    setreg t0, :N
    lw t1, :N.Pcbs(t0)
    addu s0, zero, zero
    for (t2 = 0; t2 < :Pcb.Count; t2 += 1)
    {
        lw t3, :P.Type(t1)
        beq t3, zero, :NewPcb.free
        lw t3, :P.WaitTime(t1)

        beq t3, zero, :NewPcb.next
        lw t4, :P.Fd(t1)

        bgez t4, :NewPcb.next
        lw t4, :P.State(t1)

        addiu t5, zero, :St.CloseWait       // one that still works does not count
        beq t4, t5, :NewPcb.next
        addiu t5, zero, :St.Established

        beq t4, t5, :NewPcb.next
        nop

        if (s0 != zero)
        {
            lw t4, :P.WaitTime(s0)
            subu t4, t3, t4
            bgez t4, :NewPcb.next
            nop
        }

        s0 = t1

        NewPcb.next:
            addiu t1, t1, :P.Size
    }

    if (s0 == zero)
    {
        return 0
    }

    jal :FreePcb
    addu a0, s0, zero

    beq zero, zero, :NewPcb.clear
    nop

    NewPcb.free:
        s0 = t1

    NewPcb.clear:
        addu a0, s0, zero
        addu a1, zero, zero
        jal :MemSet
        addiu a2, zero, :P.Size

    sw s1, :P.Type(s0)
    addiu t0, zero, -1
    sw t0, :P.Fd(s0)
    sw t0, :P.Linger(s0)
    addiu t0, zero, :St.Closed
    sw t0, :P.State(s0)
    addiu t0, zero, 16384
    sw t0, :P.RxSize(s0)
    addiu t0, zero, 8192
    sw t0, :P.TxSize(s0)
    setreg t0, :N
    lw t1, :N.Serial(t0)
    addiu t1, t1, 1
    sw t1, :N.Serial(t0)
    sw t1, :P.Serial(s0)
    return s0
}


//------------------------------------------------------------------------------
fnc AllocBuffers(EE a0) \s0                             // 0 if there is no memory
{
    s0 = a0
    lw v0, :P.Rx(s0)
    if (v0 != zero)
    {
        return v0
    }

    lw a1, :P.RxSize(s0)
    lw t0, :P.Type(s0)
    if (t0 == :Type.Tcp)
    {
        lw t0, :P.TxSize(s0)
        addu a1, a1, t0
    }

    addu a0, zero, zero
    jal :AllocMemory
    addu a2, zero, zero

    sw v0, :P.Rx(s0)
    if (v0 != zero)
    {
        lw t0, :P.RxSize(s0)
        addu t0, v0, t0
        sw t0, :P.Tx(s0)
    }
}


//------------------------------------------------------------------------------
fnc FreeBuffers(EE a0) \s0
{
    s0 = a0
    lw a0, :P.Rx(s0)
    if (a0 != zero)
    {
        jal :FreeMemory
        sw zero, :P.Rx(s0)
    }
}


//------------------------------------------------------------------------------
fnc FreePcb(EE a0) \s0
{
    s0 = a0
    jal :FreeBuffers
    addu a0, s0, zero

    sw zero, :P.Type(s0)
    sw zero, :P.State(s0)
    sw zero, :P.Serial(s0)
    sw zero, :P.LocalPort(s0)
    jal :Wake
    addu a0, s0, zero
}


//------------------------------------------------------------------------------
// Kill(socket, error): the connection is over. A program that has it learns why
//------------------------------------------------------------------------------
fnc Kill(EE a0, EE a1) \s0
{
    s0 = a0
    lw t0, :P.Fd(s0)
    if (t0 < 0)
    {
        jal :FreePcb
        addu a0, s0, zero

        return 0
    }

    sw a1, :P.Broken(s0)
    addiu t0, zero, :St.Closed
    sw t0, :P.State(s0)
    sw zero, :P.SendTime(s0)
    sw zero, :P.AckTime(s0)
    sw zero, :P.WaitTime(s0)
    jal :Wake
    addu a0, s0, zero
}


//------------------------------------------------------------------------------
fnc Abort(EE a0) \s0                                    // and the peer learns it too
{
    s0 = a0
    lw a1, :P.Max(s0)
    addu a2, zero, zero
    jal :SendSegment
    addiu a3, zero, $14

    call Kill(s0, :E.Aborted)
}


//==============================================================================
// Library: sockets
//==============================================================================

//------------------------------------------------------------------------------
fnc GetPcb(EE a0) \-none                                // socket number; 0 if there is none
{
    addu v0, zero, zero
    sltiu t0, a0, :Fd.Count
    beq t0, zero, :GetPcb.end
    sll t0, a0, 2

    setreg t1, :Fds
    addu t0, t0, t1
    lw v0, $0(t0)

    GetPcb.end:
        nop
}


//------------------------------------------------------------------------------
// Begin(number): takes the lock; the socket, or 0 without the lock
//------------------------------------------------------------------------------
fnc Begin(EE a0) \s0
{
    s0 = a0
    call Lock()
    jal :GetPcb
    addu a0, s0, zero

    if (v0 == zero)
    {
        call Unlock()
        return 0
    }
}


//------------------------------------------------------------------------------
// End(socket or 0, error): gives the lock back and remembers the error. -1, or 0 without one
//------------------------------------------------------------------------------
fnc End(EE a0, EE a1) \s0
{
    s0 = a1
    if (a0 != zero)
    {
        if (a1 != zero)
        {
            sw a1, :P.Error(a0)
        }
    }

    call Unlock()
    if (s0 != zero)
    {
        return -1
    }

    return 0
}


//------------------------------------------------------------------------------
fnc GiveFd(EE a0) \-none                                // a number for the socket, or -1
{
    setreg t0, :Fds
    for (v0 = 0; v0 < :Fd.Count; v0 += 1)
    {
        lw t1, $0(t0)
        if (t1 == zero)
        {
            sw a0, $0(t0)
            sw v0, :P.Fd(a0)
            break
        }

        addiu t0, t0, 4
    }

    if (v0 == :Fd.Count)
    {
        addiu v0, zero, -1
    }
}


//------------------------------------------------------------------------------
// TakeAddress(address, bytes): v0 = 1 if it is one; the address in v1 and the port in t0
//------------------------------------------------------------------------------
fnc TakeAddress(EE a0, EE a1) \-none
{
    addu v0, zero, zero
    beq a0, zero, :TakeAddress.end
    sltiu t1, a1, 8

    bne t1, zero, :TakeAddress.end
    lbu t1, $1(a0)

    addiu t2, zero, 2
    bne t1, t2, :TakeAddress.end
    lwr v1, $4(a0)

    lwl v1, $7(a0)
    lbu t0, $2(a0)
    lbu t1, $3(a0)
    sll t1, t1, 8
    or t0, t0, t1
    addiu v0, zero, 1

    TakeAddress.end:
        nop
}


//------------------------------------------------------------------------------
// PutAddress(address of the result or 0, address of its size, IP address, port)
//------------------------------------------------------------------------------
fnc PutAddress(EE a0, EE a1, EE a2, EE a3)
{
    beq a0, zero, :PutAddress.end
    nop

    beq a1, zero, :PutAddress.end
    nop

    setreg t0, :Name
    addiu t1, zero, $210                    // 16 bytes, AF_INET
    sh t1, $0(t0)
    sh a3, $2(t0)
    sw a2, $4(t0)
    lw a2, $0(a1)
    addiu t1, zero, 16
    sw t1, $0(a1)
    sltiu t2, a2, 16
    if (t2 == zero)
    {
        addiu a2, zero, 16
    }

    jal :MemCpy
    addu a1, t0, zero

    PutAddress.end:
        nop
}

memalign 4
Name:
    addradd 12


//------------------------------------------------------------------------------
fnc PortUsed(EE a0, EE a1, EE a2) \-none                // type, port, 1 = connections do not count; 1 if it is
{
    setreg t0, :N
    lw t1, :N.Pcbs(t0)
    addiu t0, zero, :Pcb.Count
    addiu v0, zero, 1

    PortUsed.next:
        lw t2, :P.Type(t1)
        bne t2, a0, :PortUsed.other
        lhu t2, :P.LocalPort(t1)

        bne t2, a1, :PortUsed.other
        lhu t2, :P.PeerPort(t1)

        beq a2, zero, :PortUsed.end
        nop

        beq t2, zero, :PortUsed.end
        nop

    PortUsed.other:
        addiu t0, t0, -1
        bne t0, zero, :PortUsed.next
        addiu t1, t1, :P.Size

    addu v0, zero, zero

    PortUsed.end:
        nop
}


//------------------------------------------------------------------------------
// Ready(socket): gives it a port and memory if it has none. 0 or an error
//------------------------------------------------------------------------------
fnc Ready(EE a0) \s0,s1
{
    s0 = a0
    lw t0, :P.Type(s0)
    if (t0 != :Type.Tcp)
    {
        jal :AllocBuffers
        addu a0, s0, zero

        if (v0 == zero)
        {
            return :E.NoBuffers
        }

        lw t0, :P.Type(s0)
        if (t0 == :Type.Raw)
        {
            return 0
        }
    }

    lhu t0, :P.LocalPort(s0)
    if (t0 != zero)
    {
        return 0
    }

    Ready.port:                             // one that nobody can guess
        call Random()
        ori a0, v0, $c000
        jal :Swap16
        andi a0, a0, $ffff

        s1 = v0
        lw a0, :P.Type(s0)
        call PortUsed(a0, s1, 0)
        bne v0, zero, :Ready.port
        nop

    sh s1, :P.LocalPort(s0)
    return 0
}


//------------------------------------------------------------------------------
// socket(family, type, protocol)
//------------------------------------------------------------------------------
fnc Socket(EE a0, EE a1, EE a2) \s0,s1,s2
{
    s0 = a1
    s1 = a2
    if (a0 != 2)
    {
        return -1
    }

    addiu t0, s0, -1
    sltiu t0, t0, 3
    if (t0 == zero)
    {
        return -1
    }

    if (s0 != :Type.Raw)
    {
        addiu t0, zero, 6
        if (s0 == :Type.Udp)
        {
            addiu t0, zero, 17
        }

        beq s1, t0, :Socket.good
        nop

        bne s1, zero, :Socket.bad
        nop

        beq zero, zero, :Socket.good
        nop

        Socket.bad:
            return -1

        Socket.good:
            nop
    }

    call Lock()
    jal :NewPcb
    addu a0, s0, zero

    s2 = v0
    addiu s0, zero, -1
    if (s2 != zero)
    {
        jal :GiveFd
        addu a0, s2, zero

        s0 = v0
        if (s0 < 0)
        {
            jal :FreePcb
            addu a0, s2, zero
        }
        else
        {
            lw t0, :P.Type(s2)
            if (t0 == :Type.Raw)
            {
                sw s1, :P.Protocol(s2)
                jal :AllocBuffers
                addu a0, s2, zero
            }
        }
    }

    call Unlock()
    return s0
}


//------------------------------------------------------------------------------
// bind(socket, address, bytes)
//------------------------------------------------------------------------------
fnc Bind(EE a0, EE a1, EE a2) \s0,s1,s2
{
    s1 = a1
    s2 = a2
    call Begin(a0)
    s0 = v0
    if (s0 == zero)
    {
        return -1
    }

    addu a0, s1, zero
    jal :TakeAddress
    addu a1, s2, zero

    addiu a1, zero, :E.Invalid
    beq v0, zero, :Bind.fail
    s1 = v1

    s2 = t0
    lw t1, :P.State(s0)
    addiu t2, zero, :St.Closed
    bne t1, t2, :Bind.fail
    lhu t1, :P.LocalPort(s0)

    bne t1, zero, :Bind.fail
    addiu a1, zero, :E.NoAddress

    if (s1 != zero)                         // any, or the one we have
    {
        setreg t0, :N
        lw t0, :N.Address(t0)
        bne t0, s1, :Bind.fail
        nop
    }

    if (s2 != zero)
    {
        lw a0, :P.Type(s0)
        lw a2, :P.Options(s0)
        andi a2, a2, :O.Reuse
        jal :PortUsed
        addu a1, s2, zero

        addiu a1, zero, :E.AddressInUse
        bne v0, zero, :Bind.fail
        nop

        sh s2, :P.LocalPort(s0)
    }

    jal :Ready
    addu a0, s0, zero

    addu a1, v0, zero

    Bind.fail:
        jal :End
        addu a0, s0, zero

}


//------------------------------------------------------------------------------
// listen(socket, how many may wait)
//------------------------------------------------------------------------------
fnc Listen(EE a0, EE a1) \s0,s1
{
    s1 = a1
    call Begin(a0)
    s0 = v0
    if (s0 == zero)
    {
        return -1
    }

    lw t0, :P.Type(s0)
    addiu t1, zero, :Type.Tcp
    bne t0, t1, :Listen.fail
    addiu a1, zero, :E.NotSupported

    if (s1 < 1)
    {
        addiu s1, zero, 1
    }

    if (s1 > 8)
    {
        addiu s1, zero, 8
    }

    lw t0, :P.State(s0)
    addiu t1, zero, :St.Listen
    beq t0, t1, :Listen.set
    addiu t1, zero, :St.Closed

    bne t0, t1, :Listen.fail
    addiu a1, zero, :E.Invalid

    lw t0, :P.Peer(s0)
    bne t0, zero, :Listen.fail              // it was connected
    nop

    jal :Ready
    addu a0, s0, zero

    addu a1, v0, zero
    bne a1, zero, :Listen.fail
    addiu t0, zero, :St.Listen

    sw t0, :P.State(s0)

    Listen.set:
        sw s1, :P.Backlog(s0)
        addu a1, zero, zero

    Listen.fail:
        jal :End
        addu a0, s0, zero

}


//------------------------------------------------------------------------------
fnc Waiting(EE a0) \-none                               // the oldest connection that waits for accept, or 0
{
    setreg t0, :N
    lw t1, :N.Pcbs(t0)
    addu v0, zero, zero
    for (t0 = 0; t0 < :Pcb.Count; t0 += 1)
    {
        lw t2, :P.Type(t1)
        beq t2, zero, :Waiting.next
        lw t2, :P.Parent(t1)

        bne t2, a0, :Waiting.next
        lw t2, :P.State(t1)

        slti t2, t2, :St.Established
        bne t2, zero, :Waiting.next
        lw t2, :P.Order(t1)

        if (v0 != zero)
        {
            subu t4, t2, t3
            bgez t4, :Waiting.next
            nop
        }

        addu v0, t1, zero
        addu t3, t2, zero

        Waiting.next:
            addiu t1, t1, :P.Size
    }
}


//------------------------------------------------------------------------------
// accept(socket, address of the peer or 0, address of its size)
//------------------------------------------------------------------------------
fnc Accept(EE a0, EE a1, EE a2) \s0,s1,s2,s3,s4
{
    s1 = a1
    s2 = a2
    call Begin(a0)
    s0 = v0
    if (s0 == zero)
    {
        return -1
    }

    jal :AfterMs
    lw a0, :P.RcvTimeout(s0)

    s3 = v0

    Accept.look:
        lw t0, :P.State(s0)
        addiu t1, zero, :St.Listen
        bne t0, t1, :Accept.fail
        addiu a1, zero, :E.Invalid

        jal :Waiting
        addu a0, s0, zero

        s4 = v0
        bne s4, zero, :Accept.take
        lw t0, :P.Options(s0)

        andi t0, t0, :O.NonBlock
        bne t0, zero, :Accept.fail
        addiu a1, zero, :E.Again

        addu a0, s0, zero
        jal :WaitChange
        addu a1, s3, zero

        beq v0, zero, :Accept.look
        addiu a1, zero, :E.Again

        bgtz v0, :Accept.fail
        nop

        call Unlock()
        return -1

    Accept.take:
        jal :GiveFd
        addu a0, s4, zero

        s3 = v0
        addiu a1, zero, :E.Files
        bltz s3, :Accept.fail
        nop

        sw zero, :P.Parent(s4)
        lw t0, :P.Options(s4)
        andi t0, t0, $fffe                  // a call on the new one may wait
        sw t0, :P.Options(s4)
        jal :Alive
        addu a0, s4, zero

        lw a2, :P.Peer(s4)
        lhu a3, :P.PeerPort(s4)
        addu a0, s1, zero
        jal :PutAddress
        addu a1, s2, zero

        call Unlock()
        return s3

    Accept.fail:
        jal :End
        addu a0, s0, zero

}


//------------------------------------------------------------------------------
// connect(socket, address, bytes)
//------------------------------------------------------------------------------
fnc Connect(EE a0, EE a1, EE a2) \s0,s1,s2,s3
{
    s1 = a1
    s2 = a2
    call Begin(a0)
    s0 = v0
    if (s0 == zero)
    {
        return -1
    }

    addu a0, s1, zero
    jal :TakeAddress
    addu a1, s2, zero

    addiu a1, zero, :E.Invalid
    beq v0, zero, :Connect.fail
    s1 = v1

    s2 = t0
    lw t1, :P.Type(s0)
    if (t1 != :Type.Tcp)
    {
        sw s1, :P.Peer(s0)                  // 0 takes it away again
        if (s1 == zero)
        {
            addu s2, zero, zero
        }

        sh s2, :P.PeerPort(s0)
        lw t0, :P.RcvNext(s0)               // what others sent does not count any more
        sw t0, :P.RcvRead(s0)
        sw zero, :P.Broken(s0)
        jal :Ready
        addu a0, s0, zero

        addu a1, v0, zero
        beq zero, zero, :Connect.fail
        nop
    }

    lw t1, :P.State(s0)
    addiu t2, zero, :St.SynSent
    beq t1, t2, :Connect.fail
    addiu a1, zero, :E.Already

    addiu t2, zero, :St.Listen
    beq t1, t2, :Connect.fail
    addiu a1, zero, :E.Invalid

    addiu t2, zero, :St.Closed
    bne t1, t2, :Connect.fail
    addiu a1, zero, :E.Connected

    addiu a1, zero, :E.NoAddress
    beq s2, zero, :Connect.fail
    nop

    setreg t0, :N
    lw t0, :N.Address(t0)
    beq t0, s1, :Connect.fail               // this machine has no way to itself
    nop

    jal :GoodAddress
    addu a0, s1, zero

    addiu a1, zero, :E.NoAddress
    beq v0, zero, :Connect.fail
    addu a0, s1, zero

    jal :IsBroadcast
    nop

    addiu a1, zero, :E.NoAddress
    bne v0, zero, :Connect.fail
    nop

    setreg t0, :N
    lw t0, :N.Address(t0)
    beq t0, zero, :Connect.fail
    addiu a1, zero, :E.NetUnreach

    jal :NextHop
    addu a0, s1, zero

    addiu a1, zero, :E.NetUnreach
    beq v0, zero, :Connect.fail
    nop

    jal :Ready
    addu a0, s0, zero

    addu a1, v0, zero
    bne a1, zero, :Connect.fail
    nop

    jal :AllocBuffers
    addu a0, s0, zero

    addiu a1, zero, :E.NoBuffers
    beq v0, zero, :Connect.fail
    nop

    sw s1, :P.Peer(s0)
    sh s2, :P.PeerPort(s0)
    sw zero, :P.Broken(s0)
    addiu a0, s0, :P.Early
    addu a1, zero, zero
    jal :MemSet
    addiu a2, zero, 32

    jal :OpenPcb
    addu a0, s0, zero

    addiu t0, zero, 1460
    sw t0, :P.Mss(s0)
    addiu t0, zero, :St.SynSent
    sw t0, :P.State(s0)
    jal :SendSyn
    addu a0, s0, zero

    lw t0, :P.Options(s0)
    andi t0, t0, :O.NonBlock
    bne t0, zero, :Connect.fail
    addiu a1, zero, :E.InProgress

    jal :AfterMs
    lw a0, :P.SndTimeout(s0)

    s3 = v0

    Connect.wait:
        addu a0, s0, zero
        jal :WaitChange
        addu a1, s3, zero

        addiu a1, zero, :E.InProgress       // it goes on, as if it did not wait
        bgtz v0, :Connect.fail
        nop

        bltz v0, :Connect.gone
        lw t0, :P.State(s0)

        addiu t1, zero, :St.SynSent
        beq t0, t1, :Connect.wait
        addiu t1, zero, :St.SynReceived

        beq t0, t1, :Connect.wait
        addiu t1, zero, :St.Closed

        bne t0, t1, :Connect.fail
        addu a1, zero, zero

        lw a1, :P.Broken(s0)

    Connect.fail:
        jal :End
        addu a0, s0, zero

        return v0

    Connect.gone:
        call Unlock()
        return -1
}


//------------------------------------------------------------------------------
fnc Unread(EE a0) \-none                                // bytes the program can read; TCP
{
    lw t0, :P.Flags(a0)
    lw v0, :P.RcvNext(a0)
    lw t1, :P.RcvRead(a0)
    andi t0, t0, :F.FinGot
    if (t0 != zero)
    {
        lw v0, :P.FinSeq(a0)
    }

    subu v0, v0, t1
}


//------------------------------------------------------------------------------
Recv:                                       // recv(socket, buffer, bytes, flags)
    addiu sp, sp, -$20
    sw ra, $18(sp)
    sw zero, $10(sp)
    jal :RecvFrom
    sw zero, $14(sp)

    lw ra, $18(sp)
    jr ra
    addiu sp, sp, $20


//------------------------------------------------------------------------------
// recvfrom(socket, buffer, bytes, flags, address or 0, address of its size)
//------------------------------------------------------------------------------
fnc RecvFrom(EE a0, EE a1, EE a2, EE a3) \s0,s1,s2,s3,s4,s5,s6,s7
{
    lw s4, $48(sp)
    lw s5, $4c(sp)
    s1 = a1
    s2 = a2
    s3 = a3
    addu s6, zero, zero                     // bytes that are there
    call Begin(a0)
    s0 = v0
    if (s0 == zero)
    {
        return -1
    }

    addiu a1, zero, :E.Invalid
    bltz s2, :RecvFrom.fail
    lw t0, :P.Options(s0)

    andi t0, t0, :O.NonBlock
    if (t0 != zero)
    {
        ori s3, s3, 8
    }

    jal :AfterMs
    lw a0, :P.RcvTimeout(s0)

    s7 = v0

    RecvFrom.look:
        lw t0, :P.Type(s0)
        addiu t1, zero, :Type.Tcp
        bne t0, t1, :RecvFrom.datagram
        nop

        lw t0, :P.State(s0)
        addiu t1, zero, :St.Listen
        beq t0, t1, :RecvFrom.fail
        addiu a1, zero, :E.NotConnected

        jal :Unread
        addu a0, s0, zero

        subu t0, s2, s6
        if (t0 > v0)
        {
            addu t0, v0, zero
        }

        if (t0 > 0)
        {
            lw a0, :P.Rx(s0)
            lw a1, :P.RxSize(s0)
            lw a2, :P.RcvRead(s0)
            addu a3, s1, s6
            addu s6, s6, t0
            andi t1, s3, 1
            if (t1 == zero)
            {
                addu t1, a2, t0
                sw t1, :P.RcvRead(s0)
            }

            jal :RingOut
            nop

            jal :MoreWindow
            addu a0, s0, zero

            andi t0, s3, 3                  // all of it is wanted, and it goes away
            addiu t1, zero, 2
            bne t0, t1, :RecvFrom.address
            nop

            beq s6, s2, :RecvFrom.address
            nop
        }

        beq s2, zero, :RecvFrom.done
        lw t0, :P.Flags(s0)

        andi t0, t0, :F.NoMore
        bne t0, zero, :RecvFrom.done
        lw t0, :P.State(s0)

        addiu t1, zero, :St.Closed
        bne t0, t1, :RecvFrom.wait
        lw a1, :P.Broken(s0)

        bne s6, zero, :RecvFrom.done
        nop

        bne a1, zero, :RecvFrom.fail
        nop

        beq zero, zero, :RecvFrom.fail
        addiu a1, zero, :E.NotConnected

    RecvFrom.wait:
        andi t0, s3, 8
        if (t0 == zero)
        {
            addu a0, s0, zero
            jal :WaitChange
            addu a1, s7, zero

            beq v0, zero, :RecvFrom.look
            nop

            if (v0 < 0)
            {
                call Unlock()
                return -1
            }
        }

        bne s6, zero, :RecvFrom.done
        addiu a1, zero, :E.Again

        beq zero, zero, :RecvFrom.fail
        nop

    // ---- a datagram: as much of it as there is room for; the rest is gone
    RecvFrom.datagram:
        lw a1, :P.Broken(s0)
        bne a1, zero, :RecvFrom.fail
        sw zero, :P.Broken(s0)              // told once

        jal :Ready
        addu a0, s0, zero

        addu a1, v0, zero
        bne a1, zero, :RecvFrom.fail
        lw a2, :P.RcvRead(s0)

        lw t0, :P.RcvNext(s0)
        beq a2, t0, :RecvFrom.wait
        lw a0, :P.Rx(s0)

        lw a1, :P.RxSize(s0)
        setreg a3, :Record
        jal :RingOut
        addiu t0, zero, 8

        setreg t0, :Record
        lhu t1, $0(t0)
        lhu a3, $2(t0)
        lw a2, $4(t0)
        s6 = t1
        if (s6 > s2)
        {
            s6 = s2
        }

        addiu t1, t1, 11
        srl t1, t1, 2
        sll s7, t1, 2
        addu a0, s4, zero
        jal :PutAddress
        addu a1, s5, zero

        lw a0, :P.Rx(s0)
        lw a1, :P.RxSize(s0)
        lw a2, :P.RcvRead(s0)
        addiu a2, a2, 8
        addu a3, s1, zero
        jal :RingOut
        addu t0, s6, zero

        andi t0, s3, 1
        if (t0 == zero)
        {
            lw t0, :P.RcvRead(s0)
            addu t0, t0, s7
            sw t0, :P.RcvRead(s0)
        }

        beq zero, zero, :RecvFrom.done
        nop

    RecvFrom.address:
        lw a2, :P.Peer(s0)
        lhu a3, :P.PeerPort(s0)
        addu a0, s4, zero
        jal :PutAddress
        addu a1, s5, zero

    RecvFrom.done:
        call Unlock()
        return s6

    RecvFrom.fail:
        jal :End
        addu a0, s0, zero

}


//------------------------------------------------------------------------------
fnc MoreWindow(EE a0)                                   // tells the peer if there is much more room now
{
    lw t0, :P.RcvRead(a0)
    lw t1, :P.RxSize(a0)
    addu t0, t0, t1
    lw t2, :P.RcvEdge(a0)
    subu t0, t0, t2
    srl t1, t1, 1
    lw t2, :P.Mss(a0)
    sll t2, t2, 1
    if (t1 > t2)
    {
        addu t1, t2, zero
    }

    if (t0 >= t1)
    {
        lw t0, :P.State(a0)
        addiu t0, t0, -5
        sltiu t0, t0, 3                     // it can still send
        if (t0 != zero)
        {
            jal :SendAck
            nop
        }
    }
}


//------------------------------------------------------------------------------
Send:                                       // send(socket, data, bytes, flags)
    addiu sp, sp, -$20
    sw ra, $18(sp)
    sw zero, $10(sp)
    jal :SendTo
    sw zero, $14(sp)

    lw ra, $18(sp)
    jr ra
    addiu sp, sp, $20


//------------------------------------------------------------------------------
// sendto(socket, data, bytes, flags, address or 0, its size)
//------------------------------------------------------------------------------
fnc SendTo(EE a0, EE a1, EE a2, EE a3) \s0,s1,s2,s3,s4,s5,s6,s7
{
    lw s4, $48(sp)
    lw s5, $4c(sp)
    s1 = a1
    s2 = a2
    s3 = a3
    addu s6, zero, zero                     // bytes that are taken
    call Begin(a0)
    s0 = v0
    if (s0 == zero)
    {
        return -1
    }

    addiu a1, zero, :E.Invalid
    bltz s2, :SendTo.fail
    lw t0, :P.Type(s0)

    addiu t1, zero, :Type.Tcp
    bne t0, t1, :SendTo.datagram
    lw t0, :P.Options(s0)

    andi t0, t0, :O.NonBlock
    if (t0 != zero)
    {
        ori s3, s3, 8
    }

    jal :AfterMs
    lw a0, :P.SndTimeout(s0)

    s7 = v0

    SendTo.next:
        lw t0, :P.State(s0)
        addiu t1, zero, :St.SynSent
        beq t0, t1, :SendTo.wait
        addiu t1, zero, :St.SynReceived

        beq t0, t1, :SendTo.wait
        addiu t1, zero, :St.Established

        beq t0, t1, :SendTo.open
        addiu t1, zero, :St.CloseWait

        beq t0, t1, :SendTo.open
        addiu t1, zero, :St.Closed

        bne t0, t1, :SendTo.fail
        addiu a1, zero, :E.Pipe

        lw a1, :P.Broken(s0)
        bne a1, zero, :SendTo.fail
        nop

        beq zero, zero, :SendTo.fail
        addiu a1, zero, :E.NotConnected

    SendTo.open:
        beq s6, s2, :SendTo.done
        lw t0, :P.TxEnd(s0)

        lw t1, :P.Una(s0)
        lw t2, :P.TxSize(s0)
        subu t1, t0, t1
        subu t1, t2, t1                     // room
        subu t3, s2, s6
        if (t3 > t1)
        {
            addu t3, t1, zero
        }

        blez t3, :SendTo.wait
        addu t1, t0, t3

        sw t1, :P.TxEnd(s0)
        lw a0, :P.Tx(s0)
        addu a1, t2, zero
        addu a2, t0, zero
        addu a3, s1, s6
        addu s6, s6, t3
        jal :RingIn
        addu t0, t3, zero

        call TcpOutput(s0, 0)
        beq zero, zero, :SendTo.next
        nop

    SendTo.wait:
        andi t0, s3, 8
        if (t0 == zero)
        {
            addu a0, s0, zero
            jal :WaitChange
            addu a1, s7, zero

            beq v0, zero, :SendTo.next
            nop

            if (v0 < 0)
            {
                call Unlock()
                return -1
            }
        }

        bne s6, zero, :SendTo.done
        addiu a1, zero, :E.Again

        beq zero, zero, :SendTo.fail
        nop

    SendTo.datagram:
        addiu t0, zero, :Datagram.Max
        slt t0, t0, s2
        bne t0, zero, :SendTo.fail
        addiu a1, zero, :E.TooLong

        lw v1, :P.Peer(s0)
        lhu t0, :P.PeerPort(s0)
        if (s4 != zero)
        {
            addu a0, s4, zero
            jal :TakeAddress
            addu a1, s5, zero

            addiu a1, zero, :E.Invalid
            beq v0, zero, :SendTo.fail
            nop
        }

        beq v1, zero, :SendTo.fail
        addiu a1, zero, :E.NoDestination

        s4 = v1
        s5 = t0
        jal :Ready
        addu a0, s0, zero

        addu a1, v0, zero
        bne a1, zero, :SendTo.fail
        lw t0, :P.Type(s0)

        if (t0 == :Type.Raw)
        {
            setreg t0, :N
            sw zero, :N.HeadSize(t0)
            addu a0, s4, zero
            lbu a1, :P.Protocol(s0)
            addu a2, s1, zero
            jal :SendDatagram
            addu a3, s2, zero
        }
        else
        {
            beq s5, zero, :SendTo.fail
            addiu a1, zero, :E.NoDestination

            lhu a0, :P.LocalPort(s0)
            addu a1, s4, zero
            addu a2, s5, zero
            addu a3, s1, zero
            jal :UdpSend
            addu t0, s2, zero
        }

        addu a1, v0, zero
        bne a1, zero, :SendTo.fail
        s6 = s2

    SendTo.done:
        call Unlock()
        return s6

    SendTo.fail:
        jal :End
        addu a0, s0, zero

}


//------------------------------------------------------------------------------
// EndSending(socket): the end follows what is still to be sent
//------------------------------------------------------------------------------
fnc EndSending(EE a0) \s0
{
    s0 = a0
    lw t0, :P.State(s0)
    addiu t1, zero, :St.FinWait1
    addiu t2, zero, :St.Established
    beq t0, t2, :EndSending.now
    addiu t2, zero, :St.CloseWait

    bne t0, t2, :EndSending.end
    addiu t1, zero, :St.LastAck

    EndSending.now:
        sw t1, :P.State(s0)
        lw t0, :P.Flags(s0)
        ori t0, t0, :F.FinQueued
        sw t0, :P.Flags(s0)
        call TcpOutput(s0, 0)
        jal :Wake
        addu a0, s0, zero


    EndSending.end:
        nop
}


//------------------------------------------------------------------------------
// shutdown(socket, 0 = no more reading, 1 = no more writing, 2 = both)
//------------------------------------------------------------------------------
fnc Shutdown(EE a0, EE a1) \s0,s1
{
    s1 = a1
    call Begin(a0)
    s0 = v0
    if (s0 == zero)
    {
        return -1
    }

    lw t0, :P.Type(s0)
    addiu t1, zero, :Type.Tcp
    bne t0, t1, :Shutdown.fail
    addiu a1, zero, :E.NotSupported

    lw t0, :P.State(s0)
    slti t0, t0, :St.Established
    bne t0, zero, :Shutdown.fail
    addiu a1, zero, :E.NotConnected

    sltiu t0, s1, 3
    beq t0, zero, :Shutdown.fail
    addiu a1, zero, :E.Invalid

    if (s1 != 1)
    {
        lw t0, :P.Flags(s0)
        ori t0, t0, :F.NoRead
        sw t0, :P.Flags(s0)
        jal :Unread
        addu a0, s0, zero

        lw t0, :P.RcvRead(s0)
        addu t0, t0, v0
        sw t0, :P.RcvRead(s0)
        jal :Wake
        addu a0, s0, zero
    }

    if (s1 != zero)
    {
        jal :EndSending
        addu a0, s0, zero
    }

    addu a1, zero, zero

    Shutdown.fail:
        jal :End
        addu a0, s0, zero

}


//------------------------------------------------------------------------------
// close(socket)
//------------------------------------------------------------------------------
fnc CloseSocket(EE a0) \s0,s1,s2,s3
{
    s1 = a0
    jal :Begin
    addu a0, s1, zero

    s0 = v0
    if (s0 == zero)
    {
        return -1
    }

    lw t0, :P.Type(s0)
    lw t1, :P.State(s0)
    lw s2, :P.Linger(s0)
    if (t0 == :Type.Tcp)
    {
        if (t1 >= :St.Established)
        {
            if (s2 > 0)                     // wait until the peer has all, but not for ever
            {
                jal :EndSending
                addu a0, s0, zero

                sll a0, s2, 10
                jal :After
                nop

                s3 = v0

                CloseSocket.linger:
                    lw t0, :P.State(s0)
                    lw t1, :P.Una(s0)
                    lw t2, :P.TxEnd(s0)
                    addiu t3, zero, :St.Closed
                    beq t0, t3, :CloseSocket.now
                    subu t1, t1, t2

                    bgtz t1, :CloseSocket.now
                    nop

                    addu a0, s0, zero
                    jal :WaitChange
                    addu a1, s3, zero

                    beq v0, zero, :CloseSocket.linger
                    nop

                    if (v0 < 0)
                    {
                        call Unlock()
                        return -1
                    }
            }
        }
    }

    CloseSocket.now:
        sll t0, s1, 2
        setreg t1, :Fds
        addu t0, t0, t1
        sw zero, $0(t0)
        addiu t0, zero, -1
        sw t0, :P.Fd(s0)
        call Wake(s0)                       // others that wait for it
        lw t0, :P.Type(s0)
        lw t1, :P.State(s0)
        addiu t2, zero, :Type.Tcp
        bne t0, t2, :CloseSocket.free
        slti t2, t1, :St.SynReceived

        if (t1 == :St.Listen)
        {
            jal :CloseWaiting
            addu a0, s0, zero

            beq zero, zero, :CloseSocket.free
            nop
        }

        bne t2, zero, :CloseSocket.free
        nop

        beq s2, zero, :CloseSocket.reset    // SO_LINGER with 0: at once
        nop

        jal :Unread
        addu a0, s0, zero

        bne v0, zero, :CloseSocket.reset    // something was not read: the peer must know
        lw t0, :P.State(s0)

        if (t0 == :St.SynReceived)
        {
            CloseSocket.reset:
                jal :Abort
                addu a0, s0, zero

                call Unlock()
                return 0
        }

        jal :EndSending
        addu a0, s0, zero

        lw t0, :P.State(s0)
        if (t0 == :St.FinWait2)
        {
            setreg a0, 22500
            jal :After
            nop

            sw v0, :P.WaitTime(s0)
        }

        if (t0 == :St.TimeWait)
        {
            jal :FreeBuffers
            addu a0, s0, zero
        }

        call Unlock()
        return 0

    CloseSocket.free:
        jal :FreePcb
        addu a0, s0, zero

        call Unlock()
        return 0
}


//------------------------------------------------------------------------------
fnc CloseWaiting(EE a0) \s0,s1,s2                       // connections nobody will accept
{
    s0 = a0
    setreg t0, :N
    lw s1, :N.Pcbs(t0)
    for (s2 = 0; s2 < :Pcb.Count; s2 += 1)
    {
        lw t0, :P.Type(s1)
        lw t1, :P.Parent(s1)
        if (t0 != zero)
        {
            if (t1 == s0)
            {
                jal :Abort
                addu a0, s1, zero
            }
        }

        addiu s1, s1, :P.Size
    }
}


//------------------------------------------------------------------------------
// State of a socket for select: 1 = a read does not wait, 2 = a write does not
//------------------------------------------------------------------------------
fnc Poll(EE a0) \s0,s1
{
    s0 = a0
    lw t0, :P.Type(s0)
    lw t1, :P.State(s0)
    lw t2, :P.Broken(s0)
    addu s1, zero, zero
    if (t0 != :Type.Tcp)
    {
        addiu s1, zero, 2
        lw t0, :P.RcvNext(s0)
        lw t1, :P.RcvRead(s0)
        bne t0, t1, :Poll.read
        nop

        bne t2, zero, :Poll.read
        nop

        return s1
    }

    if (t1 == :St.Listen)
    {
        jal :Waiting
        addu a0, s0, zero

        bne v0, zero, :Poll.read
        nop

        return 0
    }

    if (t1 == :St.Closed)
    {
        return 3
    }

    if (t1 < :St.Established)
    {
        return 0
    }

    lw t0, :P.TxEnd(s0)
    lw t1, :P.Una(s0)
    lw t2, :P.TxSize(s0)
    lw t3, :P.Flags(s0)
    subu t0, t0, t1
    slt t0, t0, t2
    andi t1, t3, :F.FinQueued
    or t0, t0, t1
    if (t0 != zero)
    {
        addiu s1, zero, 2
    }

    andi t0, t3, :F.NoMore
    bne t0, zero, :Poll.read
    nop

    jal :Unread
    addu a0, s0, zero

    bne v0, zero, :Poll.read
    nop

    return s1

    Poll.read:
        ori v0, s1, 1
}


//------------------------------------------------------------------------------
// select(highest number + 1, read, write, exceptions, time or 0): sets of 16 bits
//------------------------------------------------------------------------------
fnc Select(EE a0, EE a1, EE a2, EE a3) \s0,s1,s2,s3,s4,s5,s6,s7
{
    lw t0, $48(sp)
    s0 = a0
    s1 = a1
    s2 = a2
    s3 = a3
    addu s4, t0, zero
    call Lock()
    if (s0 > :Fd.Count)
    {
        addiu s0, zero, :Fd.Count
    }

    if (s4 != zero)
    {
        lw t0, $0(s4)                       // seconds
        lw t1, $4(s4)
        addiu t2, zero, 1000
        setreg t3, 100000
        if (t0 > t3)
        {
            addu t0, t3, zero
        }

        multu t0, t2
        mflo t0
        addiu t1, t1, 999
        divu t1, t2
        mflo t1
        addu a0, t0, t1
        addiu s4, zero, -1                  // no time at all
        if (a0 != zero)
        {
            jal :AfterMs
            nop

            s4 = v0
        }
    }

    Select.look:
        addu s5, zero, zero                 // how many
        addu s6, zero, zero                 // which: read, and write 16 further
        for (s7 = 0; s7 < s0; s7 += 1)
        {
            addu a0, zero, zero
            jal :GetBit
            addu a1, s1, zero

            addiu a0, zero, 1
            jal :GetBit
            addu a1, s2, zero

            addiu a0, zero, 2
            jal :GetBit
            addu a1, s3, zero

            if (t0 != zero)
            {
                sw t0, $8(sp)
                jal :GetPcb
                addu a0, s7, zero

                if (v0 == zero)
                {
                    call Unlock()
                    return -1
                }

                jal :Poll
                addu a0, v0, zero

                lw t0, $8(sp)
                and v0, v0, t0
                andi t1, v0, 1
                srl t2, v0, 1
                addu s5, s5, t1
                addu s5, s5, t2
                sll t2, t2, 16
                or t1, t1, t2
                sllv t1, t1, s7
                or s6, s6, t1
            }
        }

        bne s5, zero, :Select.done
        addiu t0, zero, -1

        beq s4, t0, :Select.done
        nop

        addiu a0, zero, 0
        jal :WaitChange
        addu a1, s4, zero

        beq v0, zero, :Select.look
        nop

    Select.done:
        call Unlock()
        jal :PutBits
        addu a0, s1, zero

        srl s6, s6, 16
        jal :PutBits
        addu a0, s2, zero

        addu s6, zero, zero
        jal :PutBits
        addu a0, s3, zero

        return s5
}


//------------------------------------------------------------------------------
// GetBit(which, set or 0): t0 gets that bit if socket s7 is in the set
//------------------------------------------------------------------------------
GetBit:
    if (a0 == zero)
    {
        addu t0, zero, zero
    }

    beq a1, zero, :GetBit.end
    srl t1, s7, 3

    addu t1, t1, a1
    lbu t1, $0(t1)
    andi t2, s7, 7
    srlv t1, t1, t2
    andi t1, t1, 1
    sllv t1, t1, a0
    or t0, t0, t1

    GetBit.end:
        jr ra
        nop


//------------------------------------------------------------------------------
PutBits:                                    // s6 into the set a0
    beq a0, zero, :PutBits.end
    srl t0, s6, 8

    sb s6, $0(a0)
    sb t0, $1(a0)

    PutBits.end:
        jr ra
        nop


//------------------------------------------------------------------------------
// ioctl(socket, command, argument): FIONREAD and FIONBIO
//------------------------------------------------------------------------------
fnc Ioctl(EE a0, EE a1, EE a2) \s0,s1,s2
{
    s1 = a1
    s2 = a2
    call Begin(a0)
    s0 = v0
    if (s0 == zero)
    {
        return -1
    }

    beq s2, zero, :Ioctl.fail
    addiu a1, zero, :E.Invalid

    setreg t0, $4004667f
    if (s1 == t0)
    {
        lw t0, :P.Type(s0)
        if (t0 == :Type.Tcp)
        {
            jal :Unread
            addu a0, s0, zero
        }
        else
        {
            addu v0, zero, zero             // of the next datagram
            lw a2, :P.RcvRead(s0)
            lw t0, :P.RcvNext(s0)
            if (a2 != t0)
            {
                lw a0, :P.Rx(s0)
                lw a1, :P.RxSize(s0)
                setreg a3, :Record
                jal :RingOut
                addiu t0, zero, 2

                setreg t0, :Record
                lhu v0, $0(t0)
            }
        }

        sw v0, $0(s2)
        beq zero, zero, :Ioctl.fail
        addu a1, zero, zero
    }

    setreg t0, $8004667e
    bne s1, t0, :Ioctl.fail
    addiu a1, zero, :E.Invalid

    lw a1, $0(s2)
    jal :NonBlock
    addu a0, s0, zero

    addu a1, zero, zero

    Ioctl.fail:
        jal :End
        addu a0, s0, zero

}


//------------------------------------------------------------------------------
fnc NonBlock(EE a0, EE a1) \-none
{
    lw t0, :P.Options(a0)
    ori t0, t0, :O.NonBlock
    if (a1 == zero)
    {
        xori t0, t0, :O.NonBlock
    }

    sw t0, :P.Options(a0)
}


//------------------------------------------------------------------------------
// fcntl(socket, 3 = get flags, 4 = set, flags): only "does not wait"
//------------------------------------------------------------------------------
fnc Fcntl(EE a0, EE a1, EE a2) \s0,s1,s2
{
    s1 = a1
    s2 = a2
    call Begin(a0)
    s0 = v0
    if (s0 == zero)
    {
        return -1
    }

    if (s1 == 3)
    {
        lw s1, :P.Options(s0)
        andi s1, s1, :O.NonBlock
        call Unlock()
        return s1
    }

    addiu a1, zero, :E.Invalid
    if (s1 == 4)
    {
        andi a1, s2, 1
        jal :NonBlock
        addu a0, s0, zero

        addu a1, zero, zero
    }

    jal :End
    addu a0, s0, zero
}


//------------------------------------------------------------------------------
fnc GetPeerName(EE a0, EE a1, EE a2) \s0,s1,s2          // socket, address, address of its size
{
    s1 = a1
    s2 = a2
    call Begin(a0)
    s0 = v0
    if (s0 == zero)
    {
        return -1
    }

    lw a2, :P.Peer(s0)
    beq a2, zero, :GetPeerName.fail
    addiu a1, zero, :E.NotConnected

    lhu a3, :P.PeerPort(s0)
    addu a0, s1, zero
    jal :PutAddress
    addu a1, s2, zero

    addu a1, zero, zero

    GetPeerName.fail:
        jal :End
        addu a0, s0, zero

}


//------------------------------------------------------------------------------
fnc GetSockName(EE a0, EE a1, EE a2) \s0,s1,s2
{
    s1 = a1
    s2 = a2
    call Begin(a0)
    s0 = v0
    if (s0 == zero)
    {
        return -1
    }

    setreg t0, :N
    lw a2, :N.Address(t0)
    lw t0, :P.State(s0)
    if (t0 == :St.Listen)
    {
        addu a2, zero, zero
    }

    lhu a3, :P.LocalPort(s0)
    addu a0, s1, zero
    jal :PutAddress
    addu a1, s2, zero

    call End(s0, 0)
}


//------------------------------------------------------------------------------
// Option(level, name): the bit in P.Options, 0 for others
//------------------------------------------------------------------------------
fnc Option(EE a0, EE a1) \-none
{
    addu v0, zero, zero
    if (a0 == 6)
    {
        if (a1 == 1)
        {
            addiu v0, zero, :O.NoDelay
        }
    }

    if (a0 == $fff)
    {
        if (a1 == 4)
        {
            addiu v0, zero, :O.Reuse
        }

        if (a1 == 8)
        {
            addiu v0, zero, :O.KeepAlive
        }

        if (a1 == $20)
        {
            addiu v0, zero, :O.Broadcast
        }
    }
}


//------------------------------------------------------------------------------
// setsockopt(socket, level, name, value, its size)
//------------------------------------------------------------------------------
fnc SetSockOpt(EE a0, EE a1, EE a2, EE a3) \s0,s1,s2,s3,s4
{
    lw s4, $38(sp)
    s1 = a1
    s2 = a2
    s3 = a3
    call Begin(a0)
    s0 = v0
    if (s0 == zero)
    {
        return -1
    }

    beq s3, zero, :SetSockOpt.fail
    addiu a1, zero, :E.Invalid

    slti t0, s4, 4
    bne t0, zero, :SetSockOpt.fail
    nop

    addu a0, s1, zero
    jal :Option
    addu a1, s2, zero

    if (v0 != zero)
    {
        lw t0, :P.Options(s0)
        or t0, t0, v0
        lw t1, $0(s3)
        if (t1 == zero)
        {
            xor t0, t0, v0
        }

        sw t0, :P.Options(s0)
        jal :Alive
        addu a0, s0, zero

        beq zero, zero, :SetSockOpt.fail
        addu a1, zero, zero
    }

    addiu t0, zero, $fff
    bne s1, t0, :SetSockOpt.fail
    addiu a1, zero, :E.NoOption

    if (s2 == $80)                          // linger
    {
        slti t0, s4, 8
        bne t0, zero, :SetSockOpt.fail
        addiu a1, zero, :E.Invalid

        lw t0, $0(s3)
        lw t1, $4(s3)
        if (t1 > 32000)
        {
            addiu t1, zero, 32000
        }

        if (t0 == zero)
        {
            addiu t1, zero, -1
        }

        sw t1, :P.Linger(s0)
        beq zero, zero, :SetSockOpt.fail
        addu a1, zero, zero
    }

    addiu t0, s2, -$1001
    sltiu t0, t0, 2
    if (t0 != zero)                         // sizes: a power of 2 from 2 to 32 KB, before the memory is there
    {
        lw t0, $0(s3)
        addiu t1, zero, 2048
        for (t2 = 0; t2 < 4; t2 += 1)
        {
            if (t1 < t0)
            {
                sll t1, t1, 1
            }
        }

        lw t0, :P.Rx(s0)
        if (t0 == zero)
        {
            if (s2 == $1001)
            {
                sw t1, :P.TxSize(s0)
            }
            else
            {
                sw t1, :P.RxSize(s0)
            }
        }

        beq zero, zero, :SetSockOpt.fail
        addu a1, zero, zero
    }

    addiu t0, s2, -$1005
    sltiu t0, t0, 2
    if (t0 != zero)                         // times: ms, or seconds and microseconds
    {
        lw t0, $0(s3)
        slti t1, s4, 8
        if (t1 == zero)
        {
            lw t2, $4(s3)
            slti t1, s4, 16
            if (t1 == zero)
            {
                lw t2, $8(s3)               // of the EE: 64 bits each
            }

            addiu t1, zero, 1000
            multu t0, t1
            mflo t0
            addiu t2, t2, 999
            divu t2, t1
            mflo t2
            addu t0, t0, t2
        }

        if (s2 == $1005)
        {
            sw t0, :P.SndTimeout(s0)
        }
        else
        {
            sw t0, :P.RcvTimeout(s0)
        }

        beq zero, zero, :SetSockOpt.fail
        addu a1, zero, zero
    }

    SetSockOpt.fail:
        jal :End
        addu a0, s0, zero

}


//------------------------------------------------------------------------------
// getsockopt(socket, level, name, value, address of its size)
//------------------------------------------------------------------------------
fnc GetSockOpt(EE a0, EE a1, EE a2, EE a3) \s0,s1,s2,s3,s4
{
    lw s4, $38(sp)
    s1 = a1
    s2 = a2
    s3 = a3
    call Begin(a0)
    s0 = v0
    if (s0 == zero)
    {
        return -1
    }

    beq s3, zero, :GetSockOpt.fail
    addiu a1, zero, :E.Invalid

    beq s4, zero, :GetSockOpt.fail
    nop

    lw t0, $0(s4)
    slti t0, t0, 4
    bne t0, zero, :GetSockOpt.fail
    nop

    addu a0, s1, zero
    jal :Option
    addu a1, s2, zero

    if (v0 != zero)
    {
        lw t0, :P.Options(s0)
        and t0, t0, v0
        sltu t0, zero, t0
        beq zero, zero, :GetSockOpt.word
        nop
    }

    addiu t0, zero, $fff
    bne s1, t0, :GetSockOpt.fail
    addiu a1, zero, :E.NoOption

    if (s2 == $1007)                        // the error, once
    {
        lw t0, :P.Broken(s0)
        if (t0 == zero)
        {
            lw t0, :P.Error(s0)
            lw t1, :P.State(s0)
            if (t1 >= :St.Established)
            {
                if (t0 == :E.InProgress)
                {
                    addu t0, zero, zero
                }
            }
        }

        sw zero, :P.Error(s0)
        beq zero, zero, :GetSockOpt.word
        nop
    }

    if (s2 == $1008)
    {
        lw t0, :P.Type(s0)
        beq zero, zero, :GetSockOpt.word
        nop
    }

    if (s2 == $1001)
    {
        lw t0, :P.TxSize(s0)
        beq zero, zero, :GetSockOpt.word
        nop
    }

    if (s2 == $1002)
    {
        lw t0, :P.RxSize(s0)
        beq zero, zero, :GetSockOpt.word
        nop
    }

    if (s2 == $80)
    {
        lw t2, :P.Linger(s0)
        slt t0, t2, zero
        xori t0, t0, 1
        beq zero, zero, :GetSockOpt.two
        nop
    }

    addiu t0, s2, -$1005
    sltiu t0, t0, 2
    beq t0, zero, :GetSockOpt.fail
    lw t0, :P.SndTimeout(s0)

    if (s2 == $1006)
    {
        lw t0, :P.RcvTimeout(s0)
    }

    lw t1, $0(s4)
    slti t1, t1, 8
    bne t1, zero, :GetSockOpt.word
    addiu t1, zero, 1000

    divu t0, t1
    mflo t0
    mfhi t2
    multu t2, t1
    mflo t2

    GetSockOpt.two:
        lw t1, $0(s4)
        slti t1, t1, 8
        bne t1, zero, :GetSockOpt.word
        addiu t1, zero, 8

        lw t3, $0(s4)
        slti t3, t3, 16
        if (t3 == zero)
        {
            addiu t1, zero, 16              // as the EE has them
            sw zero, $4(s3)
            sw zero, $c(s3)
            sw t0, $0(s3)
            sw t2, $8(s3)
            beq zero, zero, :GetSockOpt.size
            nop
        }

        sw t0, $0(s3)
        sw t2, $4(s3)
        beq zero, zero, :GetSockOpt.size
        nop

    GetSockOpt.word:
        sw t0, $0(s3)
        addiu t1, zero, 4

    GetSockOpt.size:
        sw t1, $0(s4)
        addu a1, zero, zero

    GetSockOpt.fail:
        jal :End
        addu a0, s0, zero

}


//==============================================================================
// Library: settings
//==============================================================================

//------------------------------------------------------------------------------
// ps2ip_setconfig(settings): 1, or 0 if it is not our interface or makes no sense
//------------------------------------------------------------------------------
fnc SetConfig(EE a0) \s0,s1,s2
{
    s0 = a0
    beq s0, zero, :SetConfig.no
    nop

    jal :IsName
    addu a0, s0, zero

    beq v0, zero, :SetConfig.no
    nop

    call Lock()
    setreg s1, :N
    setreg s2, :D
    lw t0, $10(s0)
    lw t1, :D.State(s2)
    if (t0 != zero)
    {
        if (t1 == zero)
        {
            call EndConnections()
            call DhcpStart()
        }
    }
    else
    {
        lw t0, $4(s0)
        lw t2, :N.Address(s1)
        if (t0 != t2)
        {
            call EndConnections()
        }

        sw zero, :D.State(s2)
        lw t0, $4(s0)
        lw t1, $8(s0)
        lw t2, $c(s0)
        sw t0, :N.Address(s1)
        sw t1, :N.Mask(s1)
        sw t2, :N.Gateway(s1)
        call Announce()
    }

    call Unlock()
    return 1

    SetConfig.no:
        return 0
}


//------------------------------------------------------------------------------
// ps2ip_getconfig(name, settings): 1, or 0 if it is not our interface
//------------------------------------------------------------------------------
fnc GetConfig(EE a0, EE a1) \s0,s1,s2
{
    s0 = a1
    beq a0, zero, :GetConfig.no
    nop

    beq s0, zero, :GetConfig.no
    nop

    call IsName(a0)
    beq v0, zero, :GetConfig.no
    nop

    call Lock()
    setreg s1, :N
    setreg s2, :D
    setreg t0, $00306d73                    // "sm0"
    sw t0, $0(s0)
    lw t0, :N.Address(s1)
    lw t1, :N.Mask(s1)
    lw t2, :N.Gateway(s1)
    sw t0, $4(s0)
    sw t1, $8(s0)
    sw t2, $c(s0)
    lw t0, :D.State(s2)
    sltu t1, zero, t0
    sw t1, $10(s0)
    sw t0, $14(s0)
    lw t0, :N.Mac(s1)
    lhu t1, :N.Mac+4(s1)
    sw t0, $18(s0)
    sw t1, $1c(s0)
    call Unlock()
    return 1

    GetConfig.no:
        return 0
}


//------------------------------------------------------------------------------
fnc IsName(EE a0) \-none                                // of our interface: "sm0"
{
    lbu t0, $0(a0)
    lbu t1, $1(a0)
    lbu t2, $2(a0)
    xori t0, t0, $73
    xori t1, t1, $6d
    xori t2, t2, $30
    or t0, t0, t1
    or t0, t0, t2
    sltiu v0, t0, 1
}


//------------------------------------------------------------------------------
fnc SetDns(EE a0, EE a1) \-none                         // 0 or 1, address of the address
{
    andi a0, a0, $ff
    addu t0, zero, zero
    if (a1 != zero)
    {
        lw t0, $0(a1)
    }

    if (a0 < 2)
    {
        setreg t1, :N
        sll t2, a0, 2
        addu t1, t1, t2
        sw t0, :N.Dns(t1)
    }

    addu v0, zero, zero
}


//------------------------------------------------------------------------------
fnc GetDns(EE a0) \-none                                // 0 or 1; the address of the address
{
    andi a0, a0, $ff
    setreg v0, :Zero
    if (a0 < 2)
    {
        setreg v0, :N
        sll t0, a0, 2
        addu v0, v0, t0
        addiu v0, v0, :N.Dns
    }
}

Zero:
    hexcode 0


//------------------------------------------------------------------------------
fnc Callback(EE a0, EE a1)                              // tcpip_callback(function, argument)
{
    addu t9, a0, zero
    jalr t9
    addu a0, a1, zero

    return 0
}


//------------------------------------------------------------------------------
// ParseAddress(text): v0 = address, v1 = 1 if it is one: four numbers
//------------------------------------------------------------------------------
fnc ParseAddress(EE a0) \-none
{
    addu v0, zero, zero
    addu v1, zero, zero
    addu t0, zero, zero                     // place of the byte: 0, 8, 16, 24

    ParseAddress.number:
        addu t1, zero, zero
        addu t2, zero, zero

    ParseAddress.digit:
        lbu t3, $0(a0)
        addiu t4, t3, -48
        sltiu t5, t4, 10
        beq t5, zero, :ParseAddress.next
        sll t5, t1, 3

        sll t1, t1, 1
        addu t1, t1, t5
        addu t1, t1, t4
        sltiu t5, t1, 256
        beq t5, zero, :ParseAddress.bad
        addiu t2, t2, 1

        beq zero, zero, :ParseAddress.digit
        addiu a0, a0, 1

    ParseAddress.next:
        beq t2, zero, :ParseAddress.bad
        sllv t1, t1, t0

        or v0, v0, t1
        addiu t0, t0, 8
        addiu t1, zero, 32
        beq t0, t1, :ParseAddress.end
        addiu t4, zero, 46

        beq t3, t4, :ParseAddress.number
        addiu a0, a0, 1

    ParseAddress.bad:
        beq zero, zero, :ParseAddress.out
        addu v0, zero, zero

    ParseAddress.end:
        bne t3, zero, :ParseAddress.bad
        nop

        addiu v1, zero, 1

    ParseAddress.out:
        nop
}


//------------------------------------------------------------------------------
fnc AddressOf(EE a0)                                    // ipaddr_addr(text): -1 if it is none
{
    call ParseAddress(a0)
    if (v1 == zero)
    {
        return -1
    }
}


//------------------------------------------------------------------------------
fnc TextToAddress(EE a0, EE a1)                         // ip4addr_aton(text, address of the result): 1 or 0
{
    call ParseAddress(a0)
    if (v1 != zero)
    {
        if (a1 != zero)
        {
            sw v0, $0(a1)
        }
    }

    return v1
}


//------------------------------------------------------------------------------
fnc AddressToText(EE a0)                                // ip4addr_ntoa: always into the same place
{
    setreg a1, :Name.text
    jal :AddressToBuffer
    addiu a2, zero, 16
}

memalign 4
Name.text:
    addradd 12


//------------------------------------------------------------------------------
// ip4addr_ntoa_r(address of the address, buffer, size): the buffer, or 0 if it is too small
//------------------------------------------------------------------------------
fnc AddressToBuffer(EE a0, EE a1, EE a2) \s0
{
    s0 = a1
    if (a2 < 16)
    {
        return 0
    }

    lbu a2, $0(a0)
    lbu a3, $1(a0)
    lbu t0, $2(a0)
    lbu t1, $3(a0)
    addiu sp, sp, -$18
    sw t0, $10(sp)
    sw t1, $14(sp)
    setreg a1, :Text.Address
    jal :Sprintf
    addu a0, s0, zero

    addiu sp, sp, $18
    return s0
}

string Text.Address "%d.%d.%d.%d"


//==============================================================================
// DNS
//==============================================================================

define Work.Message     $000                // in N.Work
define Work.Wanted      $400                // names as in a message, small letters
define Work.Name        $500
define Message.Size     1024

//------------------------------------------------------------------------------
// Resolve(name): v0 = 0 and the address in Resolve.address, or an error of h_errno. The
// caller has N.Resolver.
//------------------------------------------------------------------------------
fnc Resolve(EE a0) \s0,s1,s2,s3,s4,s5
{
    s0 = a0
    jal :ParseAddress
    addu a0, s0, zero

    if (v1 != zero)
    {
        setreg t0, :Resolve.address
        sw v0, $0(t0)
        return 0
    }

    setreg s1, :N
    lw s2, :N.Work(s1)
    jal :EncodeName
    addu a0, s0, zero

    if (v0 == zero)
    {
        return 210                          // not a name
    }

    for (s3 = 0; s3 < 6; s3 += 1)
    {
        andi t0, s3, 1                      // the two servers in turn
        sll t0, t0, 2
        addu t0, t0, s1
        lw t1, :N.Dns(t0)
        if (t1 == zero)
        {
            lw t1, :N.Dns(s1)
        }

        if (t1 == zero)
        {
            return 213
        }

        setreg t2, :Resolve.server
        sw t1, $4(t2)
        call Socket(2, 2, 0)
        s4 = v0
        if (s4 < 0)
        {
            return 213
        }

        setreg a1, :Resolve.server
        call Connect(s4, a1, 16)
        if (v0 != zero)
        {
            jal :CloseSocket
            addu a0, s4, zero

            return 213
        }

        call Lock()
        call Random()
        setreg t0, :Resolve.id
        andi v0, v0, $ffff
        sw v0, $0(t0)
        call Unlock()
        sll a0, s3, 9
        addiu a0, a0, 1000                  // 1 to 3.5 s
        setreg a3, :Resolve.id+4
        sw a0, $0(a3)
        addiu sp, sp, -$18
        addiu t0, zero, 4
        sw t0, $10(sp)
        addu a0, s4, zero
        addiu a1, zero, $fff
        jal :SetSockOpt
        addiu a2, zero, $1006

        addiu sp, sp, $18
        setreg t0, :Resolve.id              // one question; the server shall do all of it
        lw t0, $0(t0)
        lui t1, 1
        or t0, t0, t1
        sw t0, $0(s2)
        addiu t0, zero, $100
        sw t0, $4(s2)
        sw zero, $8(s2)
        addiu a0, s2, 12
        addiu a1, s2, :Work.Wanted
        setreg t0, :Resolve.size
        lw s5, $0(t0)
        jal :MemCpy
        addu a2, s5, zero

        addiu t0, s5, 12
        addu t0, t0, s2
        sb zero, $0(t0)
        addiu t1, zero, 1
        sb t1, $1(t0)
        sb zero, $2(t0)
        sb t1, $3(t0)
        addiu a2, s5, 16
        addu a1, s2, zero
        addu a0, s4, zero
        jal :Send
        addu a3, zero, zero

        addiu s5, zero, 16                  // answers that are not for us do not keep us here

        Resolve.read:
            addu a0, s4, zero
            addu a1, s2, zero
            addiu a2, zero, :Message.Size
            jal :Recv
            addu a3, zero, zero

            blez v0, :Resolve.next
            nop

            jal :Answer
            addu a0, v0, zero

            if (v0 != 1)
            {
                if (v0 != 213)              // this server cannot: the next one
                {
                    s5 = v0
                    jal :CloseSocket
                    addu a0, s4, zero

                    return s5
                }

                beq zero, zero, :Resolve.next
                nop
            }

            addiu s5, s5, -1
            bne s5, zero, :Resolve.read
            nop

        Resolve.next:
            jal :CloseSocket
            addu a0, s4, zero

    }

    return 213
}

memalign 4
Resolve.address:
    hexcode 0

Resolve.server:
    hexcode $35000210                       // port 53
    hexcode 0
    hexcode 0
    hexcode 0

Resolve.id:
    hexcode 0
    hexcode 0

Resolve.size:                               // of the name we want
    hexcode 0


//------------------------------------------------------------------------------
// EncodeName(text): into Work.Wanted: each part with its length before it. 1, or 0
//------------------------------------------------------------------------------
fnc EncodeName(EE a0) \-none
{
    setreg t0, :N
    lw t0, :N.Work(t0)
    addiu t0, t0, :Work.Wanted
    addiu t1, t0, 1                         // next byte
    addiu t7, t0, 254
    addu v0, zero, zero

    EncodeName.part:
        addu t2, zero, zero

    EncodeName.next:
        lbu t3, $0(a0)
        addiu a0, a0, 1
        beq t3, zero, :EncodeName.done
        addiu t4, zero, 46

        beq t3, t4, :EncodeName.dot
        addiu t4, t3, -65

        sltiu t4, t4, 26
        if (t4 != zero)
        {
            addiu t3, t3, 32
        }

        sltu t4, t1, t7
        beq t4, zero, :EncodeName.end
        addiu t2, t2, 1

        sltiu t4, t2, 64
        beq t4, zero, :EncodeName.end
        sb t3, $0(t1)

        beq zero, zero, :EncodeName.next
        addiu t1, t1, 1

    EncodeName.dot:
        beq t2, zero, :EncodeName.end
        sb t2, $0(t0)

        addu t0, t1, zero
        beq zero, zero, :EncodeName.part
        addiu t1, t1, 1

    EncodeName.done:
        if (t2 != zero)
        {
            sb t2, $0(t0)
            addu t0, t1, zero
        }

        sb zero, $0(t0)
        setreg t1, :N
        lw t1, :N.Work(t1)
        addiu t1, t1, :Work.Wanted
        subu t2, t0, t1
        beq t2, zero, :EncodeName.end
        addiu t2, t2, 1

        setreg t1, :Resolve.size
        sw t2, $0(t1)
        addiu v0, zero, 1

    EncodeName.end:
        nop
}


//------------------------------------------------------------------------------
// ReadName(place in the message, its end, result): the name without references, in small
// letters. v0 = the place after it, or 0 if it is damaged
//------------------------------------------------------------------------------
fnc ReadName(EE a0, EE a1, EE a2) \-none
{
    setreg t0, :N
    lw t0, :N.Work(t0)                      // the message
    addiu t7, a2, 254
    addu v0, zero, zero                     // the place after it, when it is known
    addiu t6, zero, 32                      // references at most

    ReadName.part:
        sltu t1, a0, a1
        beq t1, zero, :ReadName.bad
        lbu t2, $0(a0)

        addiu a0, a0, 1
        beq t2, zero, :ReadName.done
        andi t3, t2, $c0

        beq t3, zero, :ReadName.copy
        addiu t4, zero, $c0

        bne t3, t4, :ReadName.bad
        sltu t1, a0, a1

        beq t1, zero, :ReadName.bad
        lbu t3, $0(a0)

        addiu t6, t6, -1
        beq t6, zero, :ReadName.bad         // in a circle
        nop

        if (v0 == zero)
        {
            addiu v0, a0, 1
        }

        andi t2, t2, $3f
        sll t2, t2, 8
        or t2, t2, t3
        beq zero, zero, :ReadName.part
        addu a0, t0, t2

    ReadName.copy:
        addu t3, a0, t2
        sltu t1, t3, a1
        beq t1, zero, :ReadName.bad
        addu t3, a2, t2

        sltu t1, t3, t7
        beq t1, zero, :ReadName.bad
        sb t2, $0(a2)

        addiu a2, a2, 1

    ReadName.byte:
        lbu t3, $0(a0)
        addiu a0, a0, 1
        addiu t4, t3, -65
        sltiu t4, t4, 26
        if (t4 != zero)
        {
            addiu t3, t3, 32
        }

        sb t3, $0(a2)
        addiu a2, a2, 1
        addiu t2, t2, -1
        bne t2, zero, :ReadName.byte
        nop

        beq zero, zero, :ReadName.part
        nop

    ReadName.done:
        sb zero, $0(a2)
        bne v0, zero, :ReadName.end
        nop

        beq zero, zero, :ReadName.end
        addu v0, a0, zero

    ReadName.bad:
        addu v0, zero, zero

    ReadName.end:
        nop
}


//------------------------------------------------------------------------------
fnc SameName(void) \-none                               // is the name just read the one we want?
{
    setreg t0, :N
    lw t0, :N.Work(t0)
    addiu t1, t0, :Work.Wanted
    addiu t0, t0, :Work.Name
    setreg t2, :Resolve.size
    lw t2, $0(t2)
    addu v0, zero, zero

    SameName.next:
        lbu t3, $0(t0)
        lbu t4, $0(t1)
        bne t3, t4, :SameName.end
        addiu t0, t0, 1

        addiu t2, t2, -1
        bne t2, zero, :SameName.next
        addiu t1, t1, 1

    addiu v0, zero, 1

    SameName.end:
        nop
}


//------------------------------------------------------------------------------
// Answer(bytes): looks at the message. 0 = Resolve.address has it, 1 = not an answer to
// us, 210 = there is no such name, 213 = the server cannot tell
//------------------------------------------------------------------------------
fnc Answer(EE a0) \s0,s1,s2,s3,s4,s5
{
    setreg t0, :N
    lw s0, :N.Work(t0)
    addu s1, s0, a0                         // its end
    slti t0, a0, 12
    bne t0, zero, :Answer.other
    lhu t0, $0(s0)

    setreg t1, :Resolve.id
    lw t1, $0(t1)
    bne t0, t1, :Answer.other
    lbu t0, $2(s0)

    andi t0, t0, $f8                        // an answer to a plain question
    addiu t1, zero, $80
    bne t0, t1, :Answer.other
    lhu t0, $4(s0)

    addiu t1, zero, $100                    // with our question
    bne t0, t1, :Answer.other
    addiu a0, s0, 12

    addiu a2, s0, :Work.Name
    jal :ReadName
    addu a1, s1, zero

    s2 = v0
    beq s2, zero, :Answer.other
    nop

    call SameName()
    beq v0, zero, :Answer.other
    addiu t0, s2, 4

    sltu t0, s1, t0
    bne t0, zero, :Answer.other
    lbu t0, $3(s0)

    addiu s2, s2, 4
    andi t0, t0, 15
    if (t0 == 3)
    {
        return 210
    }

    if (t0 != zero)
    {
        return 213
    }

    addiu s4, zero, 8                       // names that stand for others: so often
    s5 = s2

    Answer.again:
        s2 = s5
        lbu s3, $6(s0)
        lbu t0, $7(s0)
        sll s3, s3, 8
        or s3, s3, t0                       // records

    Answer.record:
        beq s3, zero, :Answer.none
        addiu s3, s3, -1

        addiu a2, s0, :Work.Name
        addu a0, s2, zero
        jal :ReadName
        addu a1, s1, zero

        s2 = v0
        beq s2, zero, :Answer.none
        addiu t0, s2, 10

        sltu t0, s1, t0
        bne t0, zero, :Answer.none
        lbu t0, $8(s2)

        lbu t1, $9(s2)
        sll t0, t0, 8
        or t0, t0, t1                       // bytes of its data
        addiu t1, s2, 10
        addu t1, t1, t0
        sltu t2, s1, t1
        bne t2, zero, :Answer.none
        nop

        sw t0, $8(sp)
        sw t1, $c(sp)
        call SameName()
        lw t0, $8(sp)
        lw t1, $c(sp)
        beq v0, zero, :Answer.next
        lbu t2, $0(s2)

        lbu t3, $1(s2)
        lbu t4, $2(s2)
        lbu t5, $3(s2)
        or t2, t2, t4
        bne t2, zero, :Answer.next
        addiu t4, zero, 1

        bne t5, t4, :Answer.next            // the Internet
        nop

        if (t3 == 1)
        {
            addiu t4, zero, 4
            bne t0, t4, :Answer.next
            lwr t2, $a(s2)

            lwl t2, $d(s2)
            setreg t3, :Resolve.address
            sw t2, $0(t3)
            return 0
        }

        if (t3 == 5)                        // another name for it: that is the one we want now
        {
            addiu a0, s2, 10
            addiu a2, s0, :Work.Wanted
            jal :ReadName
            addu a1, s1, zero

            beq v0, zero, :Answer.none
            addiu t0, s0, :Work.Wanted

            addu t1, t0, zero

            Answer.size:
                lbu t2, $0(t1)
                addu t1, t1, t2
                bne t2, zero, :Answer.size
                addiu t1, t1, 1

            subu t1, t1, t0
            setreg t2, :Resolve.size
            sw t1, $0(t2)
            addiu s4, s4, -1
            bne s4, zero, :Answer.again
            nop

            return 213
        }

    Answer.next:
        beq zero, zero, :Answer.record
        addu s2, t1, zero

    Answer.none:                            // the name is there, but it has no address
        return 210

    Answer.other:
        return 1
}


//------------------------------------------------------------------------------
fnc Resolving(EE a0) \s0,s1                             // Resolve with its lock
{
    s0 = a0
    beq s0, zero, :Resolving.none
    nop

    setreg t0, :N
    jal :WaitSema
    lw a0, :N.Resolver(t0)

    jal :Resolve
    addu a0, s0, zero

    s1 = v0
    setreg t0, :Resolve.address
    lw s0, $0(t0)
    setreg t0, :N
    jal :SignalSema
    lw a0, :N.Resolver(t0)

    addu v1, s0, zero
    beq zero, zero, :Resolving.end
    addu v0, s1, zero

    Resolving.none:
        addiu v0, zero, 210

    Resolving.end:
        nop
}


//------------------------------------------------------------------------------
// FillHost(result, memory for it, name, address): lists behind the address, then the name
//------------------------------------------------------------------------------
fnc FillHost(EE a0, EE a1, EE a2, EE a3)
{
    sw a3, $0(a1)
    sw a1, $4(a1)                           // the list of addresses
    sw zero, $8(a1)                         // its end; also the list of other names
    addiu t0, a1, 12
    sw t0, $0(a0)
    addiu t0, a1, 8
    sw t0, $4(a0)
    addiu t0, zero, 2
    sw t0, $8(a0)
    addiu t0, zero, 4
    sw t0, $c(a0)
    addiu t0, a1, 4
    sw t0, $10(a0)
    addiu t0, a1, 12
    addiu t1, a1, 267

    FillHost.next:
        lbu t2, $0(a2)
        addiu a2, a2, 1
        sb t2, $0(t0)
        beq t2, zero, :FillHost.end
        addiu t0, t0, 1

        bne t0, t1, :FillHost.next
        nop

        sb zero, $0(t0)

    FillHost.end:
        nop
}


//------------------------------------------------------------------------------
fnc GetHostByName(EE a0) \s0
{
    s0 = a0
    jal :Resolving
    addu a0, s0, zero

    if (v0 != zero)
    {
        return 0
    }

    setreg a0, :Host
    setreg a1, :N
    lw a1, :N.HostData(a1)
    addu a2, s0, zero
    jal :FillHost
    addu a3, v1, zero

    setreg v0, :Host
}

memalign 4
Host:
    addradd 16


//------------------------------------------------------------------------------
// gethostbyname_r(name, result, buffer, its size, address of the result's address, of the
// error): 0 or an error
//------------------------------------------------------------------------------
fnc GetHostByNameR(EE a0, EE a1, EE a2, EE a3) \s0,s1,s2,s3,s4,s5
{
    lw s4, $40(sp)
    lw s5, $44(sp)
    s0 = a0
    s1 = a1
    s2 = a2
    s3 = a3
    if (s4 != zero)
    {
        sw zero, $0(s4)
    }

    addiu v0, zero, 210
    beq s0, zero, :GetHostByNameR.end
    nop

    jal :StrLen
    addu a0, s0, zero

    addiu t0, v0, 13
    slt t0, s3, t0
    if (t0 != zero)
    {
        return 34                           // ERANGE
    }

    jal :Resolving
    addu a0, s0, zero

    if (v0 == zero)
    {
        addu a0, s1, zero
        addu a1, s2, zero
        addu a2, s0, zero
        jal :FillHost
        addu a3, v1, zero

        if (s4 != zero)
        {
            sw s1, $0(s4)
        }

        addu v0, zero, zero
    }

    GetHostByNameR.end:
        if (s5 != zero)
        {
            sw v0, $0(s5)
        }
}


//------------------------------------------------------------------------------
// getaddrinfo(name or 0, port as text or 0, wishes or 0, address of the result): 0 or an error
//------------------------------------------------------------------------------
fnc GetAddrInfo(EE a0, EE a1, EE a2, EE a3) \s0,s1,s2,s3,s4
{
    s0 = a0
    s2 = a2
    s3 = a3
    beq s3, zero, :GetAddrInfo.fail
    nop

    sw zero, $0(s3)
    or t0, a0, a1
    beq t0, zero, :GetAddrInfo.fail
    addu s1, zero, zero                     // port

    if (a1 != zero)
    {
        GetAddrInfo.digit:
            lbu t0, $0(a1)
            beq t0, zero, :GetAddrInfo.port
            addiu t0, t0, -48

            sltiu t1, t0, 10
            beq t1, zero, :GetAddrInfo.service
            sll t1, s1, 3

            sll s1, s1, 1
            addu s1, s1, t1
            addu s1, s1, t0
            srl t1, s1, 16
            beq t1, zero, :GetAddrInfo.digit
            addiu a1, a1, 1

        GetAddrInfo.service:
            return 201

        GetAddrInfo.port:
            nop
    }

    if (s2 != zero)
    {
        lw t0, $4(s2)
        if (t0 != zero)
        {
            if (t0 != 2)
            {
                return 204
            }
        }
    }

    addu v1, zero, zero                     // no name: any address
    if (s0 != zero)
    {
        jal :Resolving
        addu a0, s0, zero

        bne v0, zero, :GetAddrInfo.fail
        nop
    }

    s4 = v1
    addu a0, zero, zero
    addiu a1, zero, 64
    jal :AllocMemory
    addu a2, zero, zero

    if (v0 == zero)
    {
        return 203
    }

    sw v0, $0(s3)
    s3 = v0
    addu a0, s3, zero
    addu a1, zero, zero
    jal :MemSet
    addiu a2, zero, 64

    addiu t0, zero, 2
    sw t0, $4(s3)
    if (s2 != zero)
    {
        lw t0, $8(s2)
        lw t1, $c(s2)
        sw t0, $8(s3)
        sw t1, $c(s3)
    }

    addiu t0, zero, 16
    sw t0, $10(s3)
    addiu t0, s3, 32
    sw t0, $14(s3)
    addiu t0, zero, $210
    sh t0, $20(s3)
    jal :Swap16
    addu a0, s1, zero

    sh v0, $22(s3)
    sw s4, $24(s3)
    return 0

    GetAddrInfo.fail:
        return 200
}


//------------------------------------------------------------------------------
fnc FreeAddrInfo(EE a0) \s0
{
    s0 = a0
    while (s0 != zero)
    {
        addu a0, s0, zero
        jal :FreeMemory
        lw s0, $1c(s0)
    }

    return 0
}


//------------------------------------------------------------------------------
Nothing:
    jr ra
    addu v0, zero, zero


//------------------------------------------------------------------------------
// Library table. What works with the insides of another stack
// (netif_*, pbuf_*, ps2ip_input) does nothing
//------------------------------------------------------------------------------
Library:
    hexcode $41c00000
    hexcode 0
    hexcode $00000206
    hexcode $69327370                       // "ps2ip"
    hexcode $00000070
    hexcode :Nothing                    // 0
    hexcode :Nothing                    // 1
    hexcode :Nothing                    // 2
    hexcode :Nothing                    // 3
    hexcode :Accept                     // 4
    hexcode :Bind                       // 5
    hexcode :CloseSocket                // 6
    hexcode :Connect                    // 7
    hexcode :Listen                     // 8
    hexcode :Recv                       // 9
    hexcode :RecvFrom                   // 10
    hexcode :Send                       // 11
    hexcode :SendTo                     // 12
    hexcode :Socket                     // 13
    hexcode :Select                     // 14
    hexcode :Ioctl                      // 15
    hexcode :GetPeerName                // 16
    hexcode :GetSockName                // 17
    hexcode :GetSockOpt                 // 18
    hexcode :SetSockOpt                 // 19
    hexcode :SetConfig                  // 20
    hexcode :GetConfig                  // 21
    hexcode :Nothing                    // 22
    hexcode :Nothing                    // 23
    hexcode :AddressOf                  // 24
    hexcode :Nothing                    // 25
    hexcode :Nothing                    // 26
    hexcode :Nothing                    // 27
    hexcode :Nothing                    // 28
    hexcode :Nothing                    // 29
    hexcode :Nothing                    // 30
    hexcode :Nothing                    // 31
    hexcode :Nothing                    // 32
    hexcode :Nothing                    // 33
    hexcode :Nothing                    // 34
    hexcode :Nothing                    // 35
    hexcode :Nothing                    // 36
    hexcode :Nothing                    // 37
    hexcode :Nothing                    // 38
    hexcode :Nothing                    // 39
    hexcode :Nothing                    // 40
    hexcode :Nothing                    // 41
    hexcode :Nothing                    // 42
    hexcode :TextToAddress              // 43
    hexcode :AddressToText              // 44
    hexcode :AddressToBuffer            // 45
    hexcode :Shutdown                   // 46
    hexcode :Fcntl                      // 47
    hexcode :GetHostByName              // 48
    hexcode :GetHostByNameR             // 49
    hexcode :FreeAddrInfo               // 50
    hexcode :GetAddrInfo                // 51
    hexcode :SetDns                     // 52
    hexcode :GetDns                     // 53
    hexcode :Nothing                    // 54
    hexcode :Nothing                    // 55
    hexcode :Callback                   // 56
    hexcode :Nothing                    // 57
    hexcode 0


//==============================================================================
// Data
//==============================================================================

memalign 4
N:
    addradd 140

Fds:
    addradd 60

Parcel:
    addradd 36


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
    hexcode 0
    hexcode 0

    hexcode $41e00000
    hexcode 0
    hexcode $00010101                       // mode 1: it also loads without an adaptor
    hexcode $70616d73                       // "smapdrv"
    hexcode $00767264

Link.Open:
    hexcode $03e00008
    hexcode $24000004

Link.Send:
    hexcode $03e00008
    hexcode $24000006

Link.Receive:
    hexcode $03e00008
    hexcode $24000007

Link.GetAddress:
    hexcode $03e00008
    hexcode $24000008

Link.GetLink:
    hexcode $03e00008
    hexcode $24000009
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
    hexcode $63737973                       // "sysclib"
    hexcode $0062696c

MemCpy:
    hexcode $03e00008
    hexcode $2400000c

MemSet:
    hexcode $03e00008
    hexcode $2400000e

Sprintf:
    hexcode $03e00008
    hexcode $24000013

StrLen:
    hexcode $03e00008
    hexcode $2400001b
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

DelayThread:
    hexcode $03e00008
    hexcode $24000021

GetSystemTime:
    hexcode $03e00008
    hexcode $24000022

SetAlarm:
    hexcode $03e00008
    hexcode $24000023
    hexcode 0
    hexcode 0

    hexcode $41e00000
    hexcode 0
    hexcode $00000101
    hexcode $76656874                       // "thevent"
    hexcode $00746e65

CreateEvent:
    hexcode $03e00008
    hexcode $24000004

iSetEvent:
    hexcode $03e00008
    hexcode $24000007

WaitEvent:
    hexcode $03e00008
    hexcode $2400000a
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
