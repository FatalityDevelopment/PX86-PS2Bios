/*******************************************************************************
 SIFCMD - commands and remote calls between the IOP and the EE (library sifcmd)
 ******************************************************************************/

ModuleId:
    hexcode :ModuleId.name
    hexcode $00000101

string ModuleId.name "SIF_commands"


//==============================================================================
// Start
//==============================================================================

fnc Start(void) \s0
{
    setreg a0, :Library
    jal :QueryLibrary
    nop

    if (v0 != zero)
    {
        return 1                            // there is one already: leave
    }

    jal :SifCheckInit
    nop

    if (v0 == zero)
    {
        jal :SifInit
        nop
    }

    addiu sp, sp, -$20
    addiu t0, zero, 2                       // several threads may wait
    sw t0, $10(sp)
    sw zero, $14(sp)
    sw zero, $18(sp)
    jal :CreateEvent
    addiu a0, sp, $10

    addiu sp, sp, $20
    setreg s0, :V
    sw v0, :V.Event(s0)
    setreg t0, :SystemHandlers
    sw t0, :V.System(s0)
    addiu t0, zero, 32
    sw t0, :V.SystemCount(s0)

    setreg a0, :AbsentParam
    jal :CreateThread
    nop

    blez v0, :Start.full
    sw v0, :V.AbsentThread(s0)

    addu a0, v0, zero
    jal :StartThread
    addu a1, zero, zero

    addiu a0, zero, :Irq.Sif1
    addiu a1, zero, 1
    setreg a2, :OnReceived
    jal :RegisterIrq
    addu a3, zero, zero

    jal :EnableIrq
    addiu a0, zero, $22b                    // SIF1, at the end of a chain

    setreg a0, :Received
    jal :SifSetSubAddr
    nop

    setreg a0, :Library
    jal :RegisterLibrary
    nop

    return 0

    Start.full:                             // no memory for the thread
        return 1
}

AbsentParam:                                // attributes, option, entry, stack size, priority
    hexcode $02000000
    hexcode 0
    hexcode :AnswerAbsent
    hexcode $400
    hexcode $7e                             // the lowest


//------------------------------------------------------------------------------
// Library table; an entry is found by its place, counted from 0
//------------------------------------------------------------------------------
Library:
    hexcode $41c00000
    hexcode 0
    hexcode $00000101
    hexcode $63666973                       // "sifcmd"
    hexcode $0000646d
    hexcode :Nothing                        // 0
    hexcode :Nothing                        // 1
    hexcode :ExitCmd                        // 2
    hexcode :Nothing                        // 3
    hexcode :InitCmd                        // 4
    hexcode :ExitCmd                        // 5
    hexcode :GetSreg                        // 6
    hexcode :SetSreg                        // 7
    hexcode :SetCmdBuffer                   // 8
    hexcode :SetSysCmdBuffer                // 9
    hexcode :AddCmdHandler                  // 10
    hexcode :RemoveCmdHandler               // 11
    hexcode :SendCmd                        // 12
    hexcode :SendCmd                        // 13 from an interrupt
    hexcode :InitRpc                        // 14
    hexcode :BindRpc                        // 15
    hexcode :CallRpc                        // 16
    hexcode :RegisterRpc                    // 17
    hexcode :CheckStatRpc                   // 18
    hexcode :SetRpcQueue                    // 19
    hexcode :GetNextRequest                 // 20
    hexcode :ExecRequest                    // 21
    hexcode :RpcLoop                        // 22
    hexcode :GetOtherData                   // 23
    hexcode :RemoveRpc                      // 24
    hexcode :RemoveRpcQueue                 // 25
    hexcode :SetSif1Callback                // 26
    hexcode :ClearSif1Callback              // 27
    hexcode :SendCmdIntr                    // 28
    hexcode :SendCmdIntr                    // 29 from an interrupt
    hexcode 0


//------------------------------------------------------------------------------
Nothing:
    jr ra
    addu v0, zero, zero


//------------------------------------------------------------------------------
// Variables
//------------------------------------------------------------------------------
define Irq.Sif1         $2b

define Event.Commands   $100                // the EE said where it receives
define Event.Calls      $800                // the EE is ready for remote calls

V:
    addradd 68

define V.Event          $00
define V.EeBuffer       $04                 // where the EE receives packets
define V.System         $08                 // handlers of commands $80000000 and up
define V.SystemCount    $0c
define V.User           $10                 // handlers of commands from 0
define V.UserCount      $14
define V.Callback       $18                 // called for every packet
define V.CallbackArgument $1c
define V.CallsReady     $20                 // InitRpc was here
define V.CallNumber     $24                 // of the last call that went out
define V.Reply          $28                 // next place in Replies
define V.Queues         $2c                 // first queue of servers
define V.AbsentThread   $30                 // answers for servers that are not there
define V.AbsentIn       $34                 // next place in Absent: OnBind's
define V.AbsentOut      $38                 // and the thread's

SystemHandlers:                             // function, argument
    hexcode :OnChangeAddress                // 0
    hexcode 0
    hexcode :OnSetSreg                      // 1
    hexcode 0
    hexcode :OnInit                         // 2
    hexcode 0
    addradd 228


//==============================================================================
// Commands
//==============================================================================

//------------------------------------------------------------------------------
// A packet has 16 to 112 bytes and starts with this header. Extra data goes ahead of
// the packet, so it is there when the packet arrives.
//------------------------------------------------------------------------------
define Packet.Size      $00                 // bits 0 to 7 packet, 8 to 31 extra data
define Packet.Extra     $04                 // where the extra data goes
define Packet.Command   $08
define Packet.Option    $0c


//------------------------------------------------------------------------------
// Tells the EE to start, and waits until it said where it receives
//------------------------------------------------------------------------------
fnc InitCmd(void)
{
    jal :SifSetSMFlag
    lui a0, 2

    call WaitFor(:Event.Commands)
}


//------------------------------------------------------------------------------
fnc WaitFor(EE a1)                                      // event bits
{
    setreg a0, :V
    lw a0, :V.Event(a0)
    addu a2, zero, zero
    jal :WaitEvent
    addu a3, zero, zero

    return 0
}


//------------------------------------------------------------------------------
fnc ExitCmd(void)
{
    jal :DisableIrq
    addiu a0, zero, :Irq.Sif1

    jal :ReleaseIrq
    addiu a0, zero, :Irq.Sif1

    return 0
}


//------------------------------------------------------------------------------
GetSreg:                                    // number
    sll t0, a0, 2
    setreg t1, :Sregs
    addu t0, t0, t1
    jr ra
    lw v0, $0(t0)


//------------------------------------------------------------------------------
SetSreg:                                    // number, value
    sll t0, a0, 2
    setreg t1, :Sregs
    addu t0, t0, t1
    sw a1, $0(t0)
    jr ra
    addu v0, a1, zero


//------------------------------------------------------------------------------
SetCmdBuffer:                               // table, entries: returns the table before
    setreg t0, :V
    lw v0, :V.User(t0)
    sw a0, :V.User(t0)
    jr ra
    sw a1, :V.UserCount(t0)


//------------------------------------------------------------------------------
SetSysCmdBuffer:
    setreg t0, :V
    lw v0, :V.System(t0)
    sw a0, :V.System(t0)
    jr ra
    sw a1, :V.SystemCount(t0)


//------------------------------------------------------------------------------
// a0 = command: its place in the table in v0, or 0. Changes t0 to t2.
//------------------------------------------------------------------------------
FindHandler:
    setreg t0, :V
    bltz a0, :FindHandler.system
    sll t2, a0, 1

    lw v0, :V.User(t0)
    beq zero, zero, :FindHandler.check
    lw t1, :V.UserCount(t0)

    FindHandler.system:
        lw v0, :V.System(t0)
        lw t1, :V.SystemCount(t0)

    FindHandler.check:
        beq v0, zero, :FindHandler.end
        srl t0, t2, 1

        sltu t1, t0, t1
        beq t1, zero, :FindHandler.none
        sll t0, t0, 3

        jr ra
        addu v0, v0, t0

    FindHandler.none:
        addu v0, zero, zero

    FindHandler.end:
        jr ra
        nop


//------------------------------------------------------------------------------
fnc AddCmdHandler(EE a0, EE a1, EE a2)                  // command, function, argument
{
    jal :FindHandler
    nop

    if (v0 == zero)
    {
        return 0
    }

    sw a2, $4(v0)
    sw a1, $0(v0)
}


//------------------------------------------------------------------------------
fnc RemoveCmdHandler(EE a0)
{
    jal :FindHandler
    nop

    if (v0 == zero)
    {
        return 0
    }

    sw zero, $0(v0)
}


//------------------------------------------------------------------------------
SetSif1Callback:                            // function, argument
    setreg t0, :V
    sw a1, :V.CallbackArgument(t0)
    jr ra
    sw a0, :V.Callback(t0)


//------------------------------------------------------------------------------
ClearSif1Callback:
    setreg t0, :V
    jr ra
    sw zero, :V.Callback(t0)


//------------------------------------------------------------------------------
// Interrupt of channel 10: a packet came. It moves to the stack, so the EE can send
// the next one, and goes to the function for its command.
//------------------------------------------------------------------------------
fnc OnReceived(void) \s0
{
    addiu sp, sp, -$80
    setreg s0, :Received
    lbu t0, $0(s0)
    addiu t0, t0, 3
    srl t0, t0, 2
    sltiu t1, t0, 29
    bne t1, zero, :OnReceived.copy
    addiu t1, sp, $10

    addiu t0, zero, 28

    OnReceived.copy:
        beq t0, zero, :OnReceived.copied
        addiu t0, t0, -1

        lw t2, $0(s0)
        addiu s0, s0, 4
        sw t2, $0(t1)
        beq zero, zero, :OnReceived.copy
        addiu t1, t1, 4

    OnReceived.copied:
        setreg s0, :Received
        lbu t0, $0(s0)
        sw zero, $0(s0)
        jal :SifSetDChain
        addu s0, t0, zero                   // size

    sb zero, $10(sp)                        // functions see the size of the extra data only
    setreg t0, :V
    lw t9, :V.Callback(t0)
    if (t9 != zero)
    {
        jalr t9
        lw a0, :V.CallbackArgument(t0)
    }

    if (s0 != zero)
    {
        jal :FindHandler
        lw a0, $18(sp)

        if (v0 != zero)
        {
            lw t9, $0(v0)
            if (t9 != zero)
            {
                lw a1, $4(v0)
                jalr t9
                addiu a0, sp, $10
            }
        }
    }

    addiu sp, sp, $80
    return 1                                // the interrupt stays on
}


//------------------------------------------------------------------------------
// Commands of the system: the packet is in a0
//------------------------------------------------------------------------------
OnChangeAddress:
    lw t0, $10(a0)
    setreg t1, :V
    jr ra
    sw t0, :V.EeBuffer(t1)


//------------------------------------------------------------------------------
OnSetSreg:
    lw a1, $14(a0)
    j :SetSreg
    lw a0, $10(a0)


//------------------------------------------------------------------------------
fnc OnInit(EE a0) \s0
{
    setreg s0, :V
    lw t0, :Packet.Option(a0)
    if (t0 == zero)
    {
        lw t0, $10(a0)
        sw t0, :V.EeBuffer(s0)
        lw a0, :V.Event(s0)
        jal :iSetEvent
        addiu a1, zero, :Event.Commands

        jal :SifSetMSFlag
        lui a0, 2
    }
    else
    {
        lw a0, :V.Event(s0)
        jal :iSetEvent
        addiu a1, zero, :Event.Calls
    }
}


//------------------------------------------------------------------------------
// SendCmdIntr(command, packet, size, extra data, its EE address, its size, function,
// argument): the function is called when everything has gone out. Returns the id of
// the transfer, or 0.
//------------------------------------------------------------------------------
SendCmdIntr:
    lw t4, $10(sp)
    lw t5, $14(sp)
    lw t6, $18(sp)
    j :SendPacket
    lw t7, $1c(sp)


//------------------------------------------------------------------------------
SendCmd:
    lw t4, $10(sp)
    lw t5, $14(sp)
    addu t6, zero, zero


//------------------------------------------------------------------------------
// t4 = EE address of the extra data, t5 = its size, t6 = function, t7 = argument
//------------------------------------------------------------------------------
fnc SendPacket(EE a0, EE a1, EE a2, EE a3)
{
    addiu t0, a2, -16
    sltiu t0, t0, 97
    if (t0 == zero)
    {
        return 0
    }

    addiu sp, sp, -$30
    addiu t0, sp, $10                       // the transfers: extra data and packet
    sw a0, :Packet.Command(a1)
    sw zero, :Packet.Extra(a1)
    blez t5, :SendPacket.packet
    addu t1, a2, zero

    sw t4, :Packet.Extra(a1)
    sll t1, t5, 8
    or t1, t1, a2
    sw a3, $0(t0)
    sw t4, $4(t0)
    sw t5, $8(t0)
    sw zero, $c(t0)
    addiu t0, t0, $10

    SendPacket.packet:
        sw t1, :Packet.Size(a1)
        sw a1, $0(t0)
        setreg t1, :V
        lw t1, :V.EeBuffer(t1)
        sw t1, $4(t0)
        sw a2, $8(t0)
        addiu t1, zero, 4                   // interrupt on the EE
        sw t1, $c(t0)
        addiu t0, t0, $10
        addiu a0, sp, $10
        subu a1, t0, a0
        beq t6, zero, :SendPacket.plain
        srl a1, a1, 4

        addu a2, t6, zero
        jal :SifSetDmaIntr
        addu a3, t7, zero

        beq zero, zero, :SendPacket.end
        nop

    SendPacket.plain:
        jal :SifSetDma
        nop

    SendPacket.end:
        addiu sp, sp, $30
}


//==============================================================================
// Remote calls: both sides
//==============================================================================

//------------------------------------------------------------------------------
// Packets of remote calls have $40 bytes
//------------------------------------------------------------------------------
define Cmd.End          $80000008
define Cmd.Bind         $80000009
define Cmd.Call         $8000000a
define Cmd.Fetch        $8000000c

define P.Record         $10                 // place in the sender's list << 16, bit 1 = in use
define P.Address        $14                 // of the packet, at its sender
define P.Number         $18                 // of the call
define P.Client         $1c

define Bind.Server      $20

define Call.Function    $20
define Call.Size        $24
define Call.Result      $28
define Call.ResultSize  $2c
define Call.Reply       $30                 // 0: no packet back, free the caller's instead
define Call.Server      $34

define Fetch.From       $20
define Fetch.To         $24
define Fetch.Size       $28

define End.Command      $20                 // what has ended
define End.Server       $24
define End.Buffer       $28
define End.CancelBuffer $2c

define C.Packet         $00                 // client: the packet that is out
define C.Number         $04
define C.Sema           $08                 // semaphore of the waiting thread, or -1
define C.Mode           $0c
define C.Command        $10
define C.Buffer         $14                 // the server's
define C.CancelBuffer   $18
define C.Function       $1c                 // called at the end
define C.Argument       $20
define C.Server         $24

define S.Id             $00                 // server
define S.Function       $04
define S.Buffer         $08
define S.Size           $0c
define S.Cancel         $10
define S.CancelBuffer   $14
define S.CancelSize     $18
define S.Client         $1c
define S.Packet         $20
define S.Number         $24
define S.Result         $28
define S.ResultSize     $2c
define S.Reply          $30
define S.Record         $34
define S.Link           $38                 // next server of the queue
define S.Next           $3c                 // next one with a request
define S.Queue          $40

define Q.Thread         $00                 // queue
define Q.Active         $04
define Q.Servers        $08
define Q.First          $0c                 // servers with a request
define Q.Last           $10
define Q.Next           $14                 // next queue


//------------------------------------------------------------------------------
fnc InitRpc(void) \s0
{
    call InitCmd()
    setreg s0, :V
    lw t0, :V.CallsReady(s0)
    if (t0 == zero)
    {
        addiu t0, zero, 1
        sw t0, :V.CallsReady(s0)
        sw t0, :V.CallNumber(s0)
        call AddCmdHandler(:Cmd.End, :OnEnd, 0)
        call AddCmdHandler(:Cmd.Bind, :OnBind, 0)
        call AddCmdHandler(:Cmd.Call, :OnCall, 0)
        call AddCmdHandler(:Cmd.Fetch, :OnFetch, 0)

        setreg a1, :ReadyPacket             // sets register 0 of the EE to 1
        setreg a0, $80000001
        addiu a2, zero, 24
        addu t4, zero, zero
        addu t5, zero, zero
        jal :SendPacket
        addu t6, zero, zero
    }

    call WaitFor(:Event.Calls)
    return 0
}

ReadyPacket:
    addradd 12
    hexcode 0
    hexcode 1


//==============================================================================
// Calling the EE
//==============================================================================

//------------------------------------------------------------------------------
// Takes a packet for a client. Returns 0 if all are out.
//------------------------------------------------------------------------------
fnc TakePacket(EE a0) \s0,s1                            // client
{
    s0 = a0
    addiu sp, sp, -$18
    jal :CpuSuspend
    addiu a0, sp, $10

    setreg s1, :Packets
    addu t0, zero, zero

    TakePacket.look:
        lw t1, :P.Record(s1)
        andi t1, t1, 2
        beq t1, zero, :TakePacket.found
        addiu t0, t0, 1

        sltiu t1, t0, 32
        bne t1, zero, :TakePacket.look
        addiu s1, s1, $40

        beq zero, zero, :TakePacket.end
        addu s1, zero, zero

    TakePacket.found:
        addiu t0, t0, -1
        sll t0, t0, 16
        ori t0, t0, 6
        sw t0, :P.Record(s1)
        setreg t1, :V
        lw t0, :V.CallNumber(t1)
        addiu t0, t0, 1
        bne t0, zero, :TakePacket.number
        nop

        addiu t0, zero, 1

    TakePacket.number:
        sw t0, :V.CallNumber(t1)
        sw t0, :P.Number(s1)
        sw t0, :C.Number(s0)
        sw s1, :P.Address(s1)
        sw s1, :C.Packet(s0)
        sw s0, :P.Client(s1)

    TakePacket.end:
        jal :CpuResume
        lw a0, $10(sp)

        addiu sp, sp, $18
        return s1
}


//------------------------------------------------------------------------------
// Sends a client's packet, and waits for its end unless bit 0 of the mode is set.
// t3 = extra data, t4 = its EE address, t5 = its size. Returns 0, -2 or -3.
//------------------------------------------------------------------------------
fnc Request(EE a0, EE a1, EE a2) \s0,s1,s2,s3,s4,s5     // client, command, mode
{
    s0 = a0
    s1 = a1
    s2 = a2
    s3 = t3
    s4 = t4
    s5 = t5
    sw s2, :C.Mode(s0)
    addiu t0, zero, -1
    sw t0, :C.Sema(s0)
    andi t0, s2, 1
    if (t0 == zero)
    {
        addiu sp, sp, -$20
        sw zero, $10(sp)
        sw zero, $14(sp)
        sw zero, $18(sp)                    // starts at 0, at most 1
        addiu t0, zero, 1
        sw t0, $1c(sp)
        jal :CreateSema
        addiu a0, sp, $10

        addiu sp, sp, $20
        sw v0, :C.Sema(s0)
        if (v0 < 0)
        {
            lw t0, :C.Packet(s0)
            sw zero, :P.Record(t0)
            return -3
        }
    }

    lw s2, :C.Sema(s0)                      // the end of the call may start another one
    addu a0, s1, zero
    lw a1, :C.Packet(s0)
    addiu a2, zero, $40
    addu a3, s3, zero
    addu t4, s4, zero
    addu t5, s5, zero
    jal :SendPacket
    addu t6, zero, zero

    s3 = 0
    if (v0 == zero)
    {
        lw t0, :C.Packet(s0)
        sw zero, :P.Record(t0)
        s3 = -2
    }

    bltz s2, :Request.end
    nop

    bne s3, zero, :Request.delete
    nop

    jal :WaitSema
    addu a0, s2, zero

    Request.delete:
        jal :DeleteSema
        addu a0, s2, zero

    Request.end:
        return s3
}


//------------------------------------------------------------------------------
// BindRpc(client, server number, mode): finds the server; C.Server is 0 if there is none
//------------------------------------------------------------------------------
fnc BindRpc(EE a0, EE a1, EE a2) \s0,s1,s2
{
    s0 = a0
    s1 = a1
    s2 = a2
    sw zero, :C.Command(s0)
    sw zero, :C.Server(s0)
    call TakePacket(s0)
    if (v0 == zero)
    {
        return -1
    }

    sw s1, :Bind.Server(v0)
    addu t5, zero, zero
    call Request(s0, :Cmd.Bind, s2)
}


//------------------------------------------------------------------------------
// CallRpc(client, function number, mode, data, size, result, its size, function,
// argument): the function is called at the end
//------------------------------------------------------------------------------
CallRpc:
    lw t3, $10(sp)
    lw t4, $14(sp)
    lw t5, $18(sp)
    lw t6, $1c(sp)
    lw t7, $20(sp)

fnc CallServer(EE a0, EE a1, EE a2, EE a3) \s0,s1,s2,s3,s4,s5,s6
{
    s0 = a0
    s1 = a1
    s2 = a2
    s3 = a3
    s4 = t3
    s5 = t4
    s6 = t5
    sw t6, :C.Function(s0)
    sw t7, :C.Argument(s0)
    sw s1, :C.Command(s0)
    call TakePacket(s0)
    if (v0 == zero)
    {
        return -1
    }

    sw s1, :Call.Function(v0)
    sw s4, :Call.Size(v0)
    sw s5, :Call.Result(v0)
    sw s6, :Call.ResultSize(v0)
    lw t0, :C.Server(s0)
    sw t0, :Call.Server(v0)

    addiu t1, zero, 1                       // nobody needs an answer: no packet back
    andi t0, s2, 1
    if (t0 != zero)
    {
        lw t1, :C.Function(s0)
        sltu t1, zero, t1
    }

    sw t1, :Call.Reply(v0)
    addu t3, s3, zero
    lw t4, :C.Buffer(s0)
    addu t5, s4, zero
    call Request(s0, :Cmd.Call, s2)
}


//------------------------------------------------------------------------------
// GetOtherData(client, EE address, address here, size, mode)
//------------------------------------------------------------------------------
GetOtherData:
    lw t3, $10(sp)

fnc FetchData(EE a0, EE a1, EE a2, EE a3) \s0,s1,s2,s3,s4
{
    s0 = a0
    s1 = a1
    s2 = a2
    s3 = a3
    s4 = t3
    call TakePacket(s0)
    if (v0 == zero)
    {
        return -1
    }

    sw s1, $10(s0)
    sw s2, $14(s0)
    sw s3, $18(s0)
    sw s1, :Fetch.From(v0)
    sw s2, :Fetch.To(v0)
    sw s3, :Fetch.Size(v0)
    addu t5, zero, zero
    call Request(s0, :Cmd.Fetch, s4)
}


//------------------------------------------------------------------------------
// 1 while a request of this client is out
//------------------------------------------------------------------------------
CheckStatRpc:
    lw t0, :C.Packet(a0)
    beq t0, zero, :CheckStatRpc.end
    addu v0, zero, zero

    lw t1, :P.Record(t0)
    andi t1, t1, 2
    beq t1, zero, :CheckStatRpc.end
    lw t2, :C.Number(a0)

    lw t1, :P.Number(t0)
    xor t1, t1, t2
    sltiu v0, t1, 1

    CheckStatRpc.end:
        jr ra
        nop


//------------------------------------------------------------------------------
// Interrupt: the EE has finished a request
//------------------------------------------------------------------------------
fnc OnEnd(EE a0) \s0,s1
{
    lw t0, :P.Client(a0)
    lw s0, :C.Packet(t0)                    // the function below may use the client again
    lw s1, :C.Sema(t0)
    lw t1, :End.Command(a0)
    setreg t2, :Cmd.Bind
    if (t1 == t2)
    {
        lw t1, :End.Server(a0)
        sw t1, :C.Server(t0)
        lw t1, :End.Buffer(a0)
        sw t1, :C.Buffer(t0)
        lw t1, :End.CancelBuffer(a0)
        sw t1, :C.CancelBuffer(t0)
    }

    setreg t2, :Cmd.Call
    if (t1 == t2)
    {
        lw t9, :C.Function(t0)
        if (t9 != zero)
        {
            jalr t9
            lw a0, :C.Argument(t0)
        }
    }

    sw zero, :P.Record(s0)
    bltz s1, :OnEnd.end
    nop

    jal :iSignalSema
    addu a0, s1, zero

    OnEnd.end:
        v0 = 0
}


//==============================================================================
// Serving the EE
//==============================================================================

//------------------------------------------------------------------------------
fnc SetRpcQueue(EE a0, EE a1) \s0,s1                    // queue, thread
{
    s0 = a0
    s1 = a1
    addiu sp, sp, -$18
    jal :CpuSuspend
    addiu a0, sp, $10

    sw s1, :Q.Thread(s0)
    sw zero, :Q.Active(s0)
    sw zero, :Q.Servers(s0)
    sw zero, :Q.First(s0)
    sw zero, :Q.Last(s0)
    sw zero, :Q.Next(s0)
    setreg a0, :V
    addiu a0, a0, :V.Queues
    addiu a1, zero, :Q.Next
    jal :Append
    addu a2, s0, zero

    jal :CpuResume
    lw a0, $10(sp)

    addiu sp, sp, $18
    return 0
}


//------------------------------------------------------------------------------
// Lists: a0 = where the first item is stored, a1 = place of the link in an item,
// a2 = item. Interrupts are off. Remove returns the item, or 0 if it is not there.
//------------------------------------------------------------------------------
Append:
    lw t0, $0(a0)
    beq t0, zero, :Append.end
    nop

    beq zero, zero, :Append
    addu a0, t0, a1

    Append.end:
        jr ra
        sw a2, $0(a0)


//------------------------------------------------------------------------------
Remove:
    lw v0, $0(a0)
    beq v0, zero, :Remove.end
    nop

    beq v0, a2, :Remove.found
    addu t0, v0, a1

    beq zero, zero, :Remove
    addu a0, t0, zero

    Remove.found:
        lw t1, $0(t0)
        sw t1, $0(a0)

    Remove.end:
        jr ra
        nop


//------------------------------------------------------------------------------
// RegisterRpc(server, number, function, buffer, cancel function, its buffer, queue)
//------------------------------------------------------------------------------
RegisterRpc:
    lw t3, $10(sp)
    lw t4, $14(sp)
    lw t5, $18(sp)

fnc AddServer(EE a0, EE a1, EE a2, EE a3) \s0,s1
{
    s0 = a0
    s1 = t5
    sw a1, :S.Id(s0)
    sw a2, :S.Function(s0)
    sw a3, :S.Buffer(s0)
    sw zero, :S.Size(s0)
    sw t3, :S.Cancel(s0)
    sw t4, :S.CancelBuffer(s0)
    sw zero, :S.CancelSize(s0)
    sw zero, :S.Client(s0)
    sw zero, :S.Packet(s0)
    sw zero, :S.Number(s0)
    sw zero, :S.Link(s0)
    sw zero, :S.Next(s0)
    sw s1, :S.Queue(s0)

    addiu sp, sp, -$18
    jal :CpuSuspend
    addiu a0, sp, $10

    addiu a0, s1, :Q.Servers
    addiu a1, zero, :S.Link
    jal :Append
    addu a2, s0, zero

    jal :CpuResume
    lw a0, $10(sp)

    addiu sp, sp, $18
    return 0
}


//------------------------------------------------------------------------------
fnc RemoveRpc(EE a0, EE a1) \s0,s1                      // server, queue
{
    s0 = a0
    s1 = a1
    addiu sp, sp, -$18
    jal :CpuSuspend
    addiu a0, sp, $10

    addiu a0, s1, :Q.Servers
    addiu a1, zero, :S.Link
    jal :Remove
    addu a2, s0, zero

    s0 = v0
    jal :CpuResume
    lw a0, $10(sp)

    addiu sp, sp, $18
    return s0
}


//------------------------------------------------------------------------------
fnc RemoveRpcQueue(EE a0) \s0
{
    s0 = a0
    addiu sp, sp, -$18
    jal :CpuSuspend
    addiu a0, sp, $10

    setreg a0, :V
    addiu a0, a0, :V.Queues
    addiu a1, zero, :Q.Next
    jal :Remove
    addu a2, s0, zero

    s0 = v0
    jal :CpuResume
    lw a0, $10(sp)

    addiu sp, sp, $18
    return s0
}


//------------------------------------------------------------------------------
// The next server of a queue that has a request, or 0
//------------------------------------------------------------------------------
fnc GetNextRequest(EE a0) \s0,s1
{
    s0 = a0
    addiu sp, sp, -$18
    jal :CpuSuspend
    addiu a0, sp, $10

    lw s1, :Q.First(s0)
    sltu t0, zero, s1
    sw t0, :Q.Active(s0)
    if (s1 != zero)
    {
        lw t0, :S.Next(s1)
        sw t0, :Q.First(s0)
        sw zero, :S.Next(s1)
    }

    jal :CpuResume
    lw a0, $10(sp)

    addiu sp, sp, $18
    return s1
}


//------------------------------------------------------------------------------
// Runs a server's function and sends the result, then the packet that ends the call
//------------------------------------------------------------------------------
fnc ExecRequest(EE a0) \s0,s1,s2,s3,s4,s5
{
    s0 = a0
    lw s1, :S.Client(s0)                    // the next request may come while the function runs
    lw s2, :S.Packet(s0)
    lw s3, :S.Reply(s0)
    lw s4, :S.Result(s0)
    lw s5, :S.ResultSize(s0)
    lw a0, :S.Number(s0)
    lw a1, :S.Buffer(s0)
    lw t9, :S.Function(s0)
    jalr t9
    lw a2, :S.Size(s0)

    s0 = v0                                 // the result; 0 = none
    if (s0 == zero)
    {
        s5 = 0
    }

    call NewReply()
    sw s1, :P.Client(v0)
    setreg t0, :Cmd.Call
    sw t0, :End.Command(v0)
    s1 = v0
    if (s3 != zero)
    {
        ExecRequest.packet:
            setreg a0, :Cmd.End
            addu a1, s1, zero
            addiu a2, zero, $40
            addu a3, s0, zero
            addu t4, s4, zero
            addu t5, s5, zero
            jal :SendPacket
            addu t6, zero, zero

            bne v0, zero, :ExecRequest.end
            nop

            jal :DelayThread                // no room: try again
            addiu a0, zero, 100

            beq zero, zero, :ExecRequest.packet
            nop
    }

    addiu sp, sp, -$30                      // result, and a cleared packet over the caller's
    addiu t0, sp, $10
    blez s5, :ExecRequest.free
    nop

    sw s0, $0(t0)
    sw s4, $4(t0)
    sw s5, $8(t0)
    sw zero, $c(t0)
    addiu t0, t0, $10

    ExecRequest.free:
        sw s1, $0(t0)
        sw s2, $4(t0)
        addiu t1, zero, $40
        sw t1, $8(t0)
        sw zero, $c(t0)
        addiu t0, t0, $10
        addiu s2, sp, $10
        subu s3, t0, s2
        srl s3, s3, 4

    ExecRequest.send:
        addu a0, s2, zero
        jal :SifSetDma
        addu a1, s3, zero

        bne v0, zero, :ExecRequest.sent
        nop

        jal :DelayThread
        addiu a0, zero, 100

        beq zero, zero, :ExecRequest.send
        nop

    ExecRequest.sent:
        addiu sp, sp, $30

    ExecRequest.end:
        return 0
}


//------------------------------------------------------------------------------
fnc RpcLoop(EE a0) \s0                                  // queue; never returns
{
    s0 = a0

    RpcLoop.next:
        call GetNextRequest(s0)
        beq v0, zero, :RpcLoop.sleep
        nop

        call ExecRequest(v0)
        beq zero, zero, :RpcLoop.next
        nop

    RpcLoop.sleep:
        jal :SleepThread
        nop

        beq zero, zero, :RpcLoop.next
        nop
}


//------------------------------------------------------------------------------
// An empty packet to end a request with. They are used in turn; there are as many as
// SIFMAN's tables can hold.
//------------------------------------------------------------------------------
fnc NewReply(void) \s0
{
    addiu sp, sp, -$18
    jal :CpuSuspend
    addiu a0, sp, $10

    setreg t0, :V
    lw s0, :V.Reply(t0)
    addiu t1, s0, 1
    andi t1, t1, 63
    sw t1, :V.Reply(t0)
    jal :CpuResume
    lw a0, $10(sp)

    addiu sp, sp, $18
    sll s0, s0, 6
    setreg t0, :Replies
    addu v0, s0, t0
    addiu t0, v0, $40
    addu t1, v0, zero

    NewReply.clear:
        sw zero, $0(t1)
        addiu t1, t1, 4
        bne t1, t0, :NewReply.clear
        nop
}


//------------------------------------------------------------------------------
// Interrupt: the EE looks for a server. If it is there, the answer goes out now. If not,
// AnswerAbsent answers: a program that asks again at once would otherwise keep the IOP in
// interrupts, and the module with the server could never start.
//------------------------------------------------------------------------------
fnc OnBind(EE a0) \s0
{
    s0 = a0
    lw a0, :Bind.Server(s0)
    call FindServer(a0)
    setreg t0, :V
    lw t1, :V.AbsentIn(t0)
    if (v0 == zero)
    {
        lw t2, :V.AbsentOut(t0)
        subu t2, t1, t2
        sltiu t2, t2, 32
        if (t2 != zero)
        {
            addiu t2, t1, 1
            sw t2, :V.AbsentIn(t0)
            andi t1, t1, 31
            sll t1, t1, 4
            setreg t2, :Absent
            addu t1, t1, t2
            lw t2, :P.Address(s0)
            sw t2, $0(t1)
            lw t2, :P.Client(s0)
            sw t2, $4(t1)
            lw t2, :Bind.Server(s0)
            sw t2, $8(t1)
            jal :iWakeupThread
            lw a0, :V.AbsentThread(t0)

            return 0
        }
    }

    lw a0, :P.Address(s0)
    lw a1, :P.Client(s0)
    call AnswerBind(a0, a1, v0)
}


//------------------------------------------------------------------------------
// The thread for servers that were not there. It has the lowest priority, so it only runs
// when no other thread has work, and it looks once more: the server may be there by now.
//------------------------------------------------------------------------------
fnc AnswerAbsent(void) \s0
{
    while (1)
    {
        jal :SleepThread
        nop

        setreg s0, :V                       // one wakeup for each question
        lw t0, :V.AbsentOut(s0)
        andi t0, t0, 31
        sll t0, t0, 4
        setreg t1, :Absent
        addu s0, t0, t1

        addiu sp, sp, -$18
        jal :CpuSuspend
        addiu a0, sp, $10

        lw a0, $8(s0)
        call FindServer(a0)
        lw a0, $0(s0)
        lw a1, $4(s0)
        setreg t0, :V
        lw t1, :V.AbsentOut(t0)
        addiu t1, t1, 1
        sw t1, :V.AbsentOut(t0)
        call AnswerBind(a0, a1, v0)

        jal :CpuResume
        lw a0, $10(sp)

        addiu sp, sp, $18
    }
}


//------------------------------------------------------------------------------
// The server with this number, or 0; interrupts are off
//------------------------------------------------------------------------------
fnc FindServer(EE a0)
{
    setreg t0, :V
    lw t0, :V.Queues(t0)
    while (t0 != zero)
    {
        lw v0, :Q.Servers(t0)
        while (v0 != zero)
        {
            lw t1, :S.Id(v0)
            if (t1 == a0)
            {
                return v0
            }

            lw v0, :S.Link(v0)
        }

        lw t0, :Q.Next(t0)
    }

    return 0
}


//------------------------------------------------------------------------------
fnc AnswerBind(EE a0, EE a1, EE a2) \s0,s1,s2           // packet of the EE, its client, server or 0
{
    s0 = a0
    s1 = a1
    s2 = a2
    call NewReply()
    sw s0, :P.Address(v0)
    sw s1, :P.Client(v0)
    setreg t0, :Cmd.Bind
    sw t0, :End.Command(v0)
    if (s2 != zero)
    {
        sw s2, :End.Server(v0)
        lw t0, :S.Buffer(s2)
        sw t0, :End.Buffer(v0)
        lw t0, :S.CancelBuffer(s2)
        sw t0, :End.CancelBuffer(v0)
    }

    setreg a0, :Cmd.End
    addu a1, v0, zero
    addiu a2, zero, $40
    addu t5, zero, zero
    jal :SendPacket
    addu t6, zero, zero
}


//------------------------------------------------------------------------------
// Interrupt: a request for a server. Its data is in the server's buffer already.
//------------------------------------------------------------------------------
fnc OnCall(EE a0)
{
    lw t0, :Call.Server(a0)
    if (t0 == zero)
    {
        return 0
    }

    lw t1, :P.Record(a0)
    sw t1, :S.Record(t0)
    lw t1, :P.Address(a0)
    sw t1, :S.Packet(t0)
    lw t1, :P.Client(a0)
    sw t1, :S.Client(t0)
    lw t1, :Call.Function(a0)
    sw t1, :S.Number(t0)
    lw t1, :Call.Size(a0)
    sw t1, :S.Size(t0)
    lw t1, :Call.Result(a0)
    sw t1, :S.Result(t0)
    lw t1, :Call.ResultSize(a0)
    sw t1, :S.ResultSize(t0)
    lw t1, :Call.Reply(a0)
    sw t1, :S.Reply(t0)

    lw t1, :S.Queue(t0)
    lw t2, :Q.First(t1)
    if (t2 == zero)
    {
        sw t0, :Q.First(t1)
    }
    else
    {
        lw t2, :Q.Last(t1)
        sw t0, :S.Next(t2)
    }

    sw t0, :Q.Last(t1)
    lw a0, :Q.Thread(t1)
    lw t2, :Q.Active(t1)
    blez a0, :OnCall.end
    nop

    bne t2, zero, :OnCall.end
    nop

    jal :iWakeupThread
    nop

    OnCall.end:
        v0 = 0
}


//------------------------------------------------------------------------------
// Interrupt: the EE wants data from here
//------------------------------------------------------------------------------
fnc OnFetch(EE a0) \s0
{
    s0 = a0
    call NewReply()
    lw t0, :P.Address(s0)
    sw t0, :P.Address(v0)
    lw t0, :P.Client(s0)
    sw t0, :P.Client(v0)
    setreg t0, :Cmd.Fetch
    sw t0, :End.Command(v0)
    lw t0, :Fetch.From(s0)
    sw t0, $24(v0)
    lw t0, :Fetch.To(s0)
    sw t0, $28(v0)
    lw t0, :Fetch.Size(s0)
    sw t0, $2c(v0)

    setreg a0, :Cmd.End
    addu a1, v0, zero
    addiu a2, zero, $40
    lw a3, :Fetch.From(s0)
    lw t4, :Fetch.To(s0)
    lw t5, :Fetch.Size(s0)
    jal :SendPacket
    addu t6, zero, zero
}


//==============================================================================
// Memory
//==============================================================================

Sregs:
    addradd 124

memalign 16
Received:                                   // where the EE sends to
    addradd 124

Packets:                                    // 32 for requests to the EE
    addradd 2044

Replies:                                    // 64 for answers
    addradd 4092

Absent:                                     // 32 questions: packet, client, server
    addradd 508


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
    hexcode $00000101
    hexcode $72746e69                       // "intrman"
    hexcode $006e616d

RegisterIrq:
    hexcode $03e00008
    hexcode $24000004

ReleaseIrq:
    hexcode $03e00008
    hexcode $24000005

EnableIrq:
    hexcode $03e00008
    hexcode $24000006

DisableIrq:
    hexcode $03e00008
    hexcode $24000007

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
    hexcode $61626874                       // "thbase"
    hexcode $00006573

CreateThread:
    hexcode $03e00008
    hexcode $24000004

StartThread:
    hexcode $03e00008
    hexcode $24000006

SleepThread:
    hexcode $03e00008
    hexcode $24000018

iWakeupThread:
    hexcode $03e00008
    hexcode $2400001a

DelayThread:
    hexcode $03e00008
    hexcode $24000021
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

DeleteSema:
    hexcode $03e00008
    hexcode $24000005

iSignalSema:
    hexcode $03e00008
    hexcode $24000007

WaitSema:
    hexcode $03e00008
    hexcode $24000008
    hexcode 0
    hexcode 0

    hexcode $41e00000
    hexcode 0
    hexcode $00000101
    hexcode $6d666973                       // "sifman"
    hexcode $00006e61

SifInit:
    hexcode $03e00008
    hexcode $24000005

SifSetDChain:
    hexcode $03e00008
    hexcode $24000006

SifSetDma:
    hexcode $03e00008
    hexcode $24000007

SifSetMSFlag:
    hexcode $03e00008
    hexcode $24000016

SifSetSMFlag:
    hexcode $03e00008
    hexcode $24000018

SifSetSubAddr:
    hexcode $03e00008
    hexcode $2400001b

SifCheckInit:
    hexcode $03e00008
    hexcode $2400001d

SifSetDmaIntr:
    hexcode $03e00008
    hexcode $24000020
    hexcode 0
    hexcode 0
