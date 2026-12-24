/*******************************************************************************
 Browser - commands and remote calls to IOP modules (libraries sifcmd and loadfile)

 One request at a time; those of Sound.cds go beside it. Bind and RemoteCall wait for the answer. StartBind and StartCall do
 not: Rpc.Busy is 1 until PollRpc, which the main loop calls once a frame, has the answer.

 A service is two words that Bind fills in: the server on the IOP, or 0 if there is none,
 and its buffer.

 Commands from the IOP arrive in Rpc.Rx through DMA channel 5. The browser looks for them
 itself instead of taking interrupts, so nothing else in the program may use the SIF.
 ******************************************************************************/


//==============================================================================
// System calls
//==============================================================================

fnc GetSifReg(EE a0)                                    // number
{
    addiu v1, zero, :Sys.SifGetReg
    syscall
}


//------------------------------------------------------------------------------
fnc SetSifReg(EE a0, EE a1)                             // number, value
{
    addiu v1, zero, :Sys.SifSetReg
    syscall
}


//==============================================================================
// Connecting
//==============================================================================

//------------------------------------------------------------------------------
// Connects to the IOP the first time. Returns 1 if remote calls work, 0 if the IOP does
// not take commands yet, or below 0 if connecting failed.
//------------------------------------------------------------------------------
fnc OpenRpc(void) \s0
{
    setreg s0, :Rpc
    lw t0, :Rpc.State(s0)
    if (t0 == zero)
    {
        setreg t0, :Sif.IopFlags
        lw t0, $0(t0)
        lui t1, 2
        and t0, t0, t1
        if (t0 != zero)
        {
            call ConnectIop()
            sw v0, :Rpc.State(s0)
        }
    }

    lw v0, :Rpc.State(s0)
}


//------------------------------------------------------------------------------
// Tells the IOP where this program takes commands. Returns 1, or what failed: -1 command
// address, -2 receive buffer, -3 start of remote calls.
//------------------------------------------------------------------------------
fnc ConnectIop(void) \s0,s1
{
    addiu a0, zero, 5                       // no interrupts from channel 5
    addiu v1, zero, :Sys.DisableDmac
    syscall

    setreg s1, :Cmd.SetBuffer               // an earlier program was connected
    call GetSifReg(:Cmd.SetBuffer)
    s0 = v0
    if (s0 == zero)
    {
        setreg s1, :Cmd.Init                // the first one
        call GetSifReg(2)
        s0 = v0
        if (s0 == zero)
        {
            return -1
        }

        call SetSifReg(:Cmd.SetBuffer, s0)
    }

    setreg t0, $001fffff
    and s0, s0, t0
    setreg t0, :Rpc
    sw s0, :Rpc.Commands(t0)
    call StartReceiving()

    call ClearCommand()
    setreg t0, :Rpc.Tx
    addiu t1, zero, 20
    sw t1, :Pkt.Size(t0)
    sw s1, :Pkt.Command(t0)
    setreg t1, :Rpc.Rx.Bus
    sw t1, $10(t0)
    call SendCommand(0)
    if (v0 == zero)
    {
        return -2
    }

    call GetSifReg(:Cmd.Init)               // have remote calls been started?
    if (v0 == zero)
    {
        call ClearCommand()
        setreg t0, :Rpc.Tx
        addiu t1, zero, 16
        sw t1, :Pkt.Size(t0)
        setreg t1, :Cmd.Init
        sw t1, :Pkt.Command(t0)
        addiu t1, zero, 1
        sw t1, :Pkt.Option(t0)
        call SendCommand(0)
        if (v0 == zero)
        {
            return -3
        }

        call WaitCommand(:Cmd.SetSoftReg)
        if (v0 == zero)
        {
            return -3
        }

        call SetSifReg(:Cmd.Init, 1)
    }

    return 1
}


//==============================================================================
// Remote calls
//==============================================================================

//------------------------------------------------------------------------------
// Finds a service on the IOP. Returns 0 if there is none.
//------------------------------------------------------------------------------
fnc Bind(EE a0, EE a1) \s0                              // number of the service, service to fill in
{
    s0 = a1
    call StartBind(a0, a1)
    call WaitAnswer()
    lw v0, $0(s0)
}


//------------------------------------------------------------------------------
// Finds a service. If its module does not run yet, LOADFILE loads modules from ROM first.
// Returns 0 if there is no such service then either.
//------------------------------------------------------------------------------
fnc OpenService(EE a0, EE a1, EE a2) \s0,s1,s2          // number, service to fill in, names of
{                                                       // modules, ended by 0
    s0 = a0
    s1 = a1
    s2 = a2
    call Bind(s0, s1)
    if (v0 != zero)
    {
        return 1
    }

    call BindSoon(:Service.Loadfile, :Rpc.Loadfile)
    if (v0 == zero)
    {
        return 0
    }

    while (1)
    {
        lw a0, $0(s2)
        if (a0 == zero)
        {
            break
        }

        call LoadModule(a0)
        addiu s2, s2, 4
    }

    call BindSoon(s0, s1)
    if (v0 != zero)
    {
        addiu v0, zero, 1
    }
}


//------------------------------------------------------------------------------
// Bind for a service that is about to start: the modules on the IOP can only offer theirs
// after this program has connected. Tries for about a tenth of a second. Returns 0 if there
// is none.
//------------------------------------------------------------------------------
fnc BindSoon(EE a0, EE a1) \s0,s1,s2                    // number of the service, service to fill in
{
    s0 = a0
    s1 = a1
    addiu s2, zero, 100

    BindSoon.try:
        call Bind(s0, s1)
        bne v0, zero, :BindSoon.end
        lui t0, 1

    BindSoon.wait:
        bne t0, zero, :BindSoon.wait
        addiu t0, t0, -1

        addiu s2, s2, -1
        bne s2, zero, :BindSoon.try
        nop

        daddu v0, zero, zero

    BindSoon.end:
        nop
}


//------------------------------------------------------------------------------
// Returns 0 if LOADFILE does not answer. What it answers does not matter: a module that
// runs already is an error to it, and a missing one shows when its service is bound.
//------------------------------------------------------------------------------
fnc LoadModule(EE a0) \s0                               // path
{
    s0 = a0
    call ClearArgs()
    setreg t0, :Rpc.Args

    LoadModule.path:
        lbu t1, $0(s0)
        addiu s0, s0, 1
        sb t1, $8(t0)
        bne t1, zero, :LoadModule.path
        addiu t0, t0, 1

    call RemoteCall(:Rpc.Loadfile, 0, 512, 16)
}


//------------------------------------------------------------------------------
// Calls a function of a service with Rpc.Args. The answer is in Rpc.Reply. Returns 0 if
// none came.
//------------------------------------------------------------------------------
fnc RemoteCall(EE a0, EE a1, EE a2, EE a3)              // service, function, bytes of arguments,
{                                                       // of the answer
    call StartCall(a0, a1, a2, a3)
    call WaitAnswer()
}


//------------------------------------------------------------------------------
fnc StartBind(EE a0, EE a1) \s0,s1                      // number of the service, service to fill in
{
    s0 = a0
    s1 = a1
    sw zero, $0(s1)
    sw zero, $4(s1)
    call RequestHeader(:Cmd.Bind)
    setreg t0, :Rpc.Tx
    sw s0, :Pkt.Service(t0)
    setreg t0, :Rpc
    sw s1, :Rpc.Service(t0)
    call SendCommand(0)
    setreg t0, :Rpc
    sw v0, :Rpc.Busy(t0)
}


//------------------------------------------------------------------------------
fnc StartCall(EE a0, EE a1, EE a2, EE a3) \s0,s1,s2,s3  // as RemoteCall
{
    s0 = a1
    s1 = a2
    s2 = a3
    s3 = a0
    setreg t0, :Rpc.Reply                   // no old answer if this one does not come
    sw zero, $0(t0)
    call RequestHeader(:Cmd.Call)
    setreg t0, :Rpc.Tx
    setreg t1, :Rpc
    sw s3, :Rpc.Service(t1)
    sll t2, s1, 8                           // the arguments go along with the packet
    ori t2, t2, 64
    sw t2, :Pkt.Size(t0)
    lw t2, $4(s3)
    sw t2, :Pkt.DataTo(t0)

    sw s0, :Pkt.Function(t0)
    sw s1, :Pkt.ArgsSize(t0)
    setreg t2, :Rpc.Reply.Bus
    sw t2, :Pkt.ReplyTo(t0)
    sw s2, :Pkt.ReplySize(t0)
    addiu t2, zero, 1                       // send Cmd.End when done
    sw t2, :Pkt.Mode(t0)
    lw t2, $0(s3)
    sw t2, :Pkt.Server(t0)

    call SendCommand(s1)
    setreg t0, :Rpc
    sw v0, :Rpc.Busy(t0)
}


//------------------------------------------------------------------------------
// Returns 0 if no answer comes
//------------------------------------------------------------------------------
fnc WaitAnswer(void)
{
    setreg t0, :Rpc
    lw v0, :Rpc.Busy(t0)
    if (v0 != zero)
    {
        call WaitCommand(:Cmd.End)
        setreg t0, :Rpc
        sw zero, :Rpc.Busy(t0)
    }
}


//------------------------------------------------------------------------------
// Takes a command from the IOP if one came
//------------------------------------------------------------------------------
fnc PollRpc(void)
{
    setreg t0, :Rpc
    lw t0, :Rpc.State(t0)
    if (t0 != 1)
    {
        return
    }

    setreg t0, :Dma.FromIop
    lw t0, $0(t0)
    andi t0, t0, $100
    if (t0 == zero)
    {
        call CheckCommand(:Cmd.GetData)
        if (v0 != zero)
        {
            call SendData()
            return
        }

        call CheckCommand(:Cmd.End)
        if (v0 != zero)
        {
            setreg t0, :Rpc
            sw zero, :Rpc.Busy(t0)
        }

        call KeepReceiving()
    }
}


//------------------------------------------------------------------------------
// While a call runs, the service may ask for something from EE memory (MCSERV does for what it
// writes): send that, and Cmd.End after it. Rpc.Tx stays as it is, for the end of the call.
//------------------------------------------------------------------------------
fnc SendData(void)
{
    call ClearQuads(:Rpc.Answer, 4)
    setreg t0, :Rpc.Rx
    setreg t1, :Rpc.Answer
    setreg t2, :Rpc.Transfers
    lw t3, :Pkt.DataFrom(t0)
    sw t3, $0(t2)
    lw t3, :Pkt.DataPlace(t0)
    sw t3, $4(t2)
    sw t3, :Pkt.DataTo(t1)
    lw t3, :Pkt.DataSize(t0)
    sw t3, $8(t2)
    sw zero, $c(t2)
    sll t3, t3, 8
    ori t3, t3, 64
    sw t3, :Pkt.Size(t1)

    setreg t3, :Cmd.End
    sw t3, :Pkt.Command(t1)
    setreg t3, :Cmd.GetData
    sw t3, :Pkt.Answered(t1)
    lw t3, :Pkt.Address(t0)
    sw t3, :Pkt.Address(t1)
    lw t3, :Pkt.Client(t0)
    sw t3, :Pkt.Client(t1)

    setreg t3, :Rpc.Answer.Bus
    sw t3, $10(t2)
    setreg t3, :Rpc
    lw t3, :Rpc.Commands(t3)
    sw t3, $14(t2)
    addiu t3, zero, 64
    sw t3, $18(t2)
    addiu t3, zero, $44                     // interrupt the IOP at the end
    sw t3, $1c(t2)
    call KeepReceiving()
    call StartTransfers(2)
}


//------------------------------------------------------------------------------
// The part that Cmd.Bind and Cmd.Call have in common
//------------------------------------------------------------------------------
fnc RequestHeader(EE a0) \s0                            // command
{
    s0 = a0
    call ClearCommand()
    setreg t0, :Rpc.Tx
    addiu t1, zero, 64
    sw t1, :Pkt.Size(t0)
    sw s0, :Pkt.Command(t0)
    addiu t1, zero, 1
    sw t1, :Pkt.Record(t0)
    setreg t1, :Rpc.Tx.Bus
    sw t1, :Pkt.Address(t0)
    setreg t1, :Rpc.Client.Bus
    sw t1, :Pkt.Client(t0)

    setreg t2, :Rpc
    lw t1, :Rpc.Serial(t2)
    addiu t1, t1, 1
    sw t1, :Rpc.Serial(t2)
    sw t1, :Pkt.Serial(t0)
}


//==============================================================================
// Sending
//==============================================================================

fnc ClearCommand(void)
{
    call ClearQuads(:Rpc.Tx, 4)
}


//------------------------------------------------------------------------------
fnc ClearArgs(void)
{
    call ClearQuads(:Rpc.Args, 32)
}


//------------------------------------------------------------------------------
fnc ClearQuads(EE a0, EE a1)                            // address, count of 16 bytes
{
    ClearQuads.next:
        sq zero, $0(a0)
        addiu a1, a1, -1
        bne a1, zero, :ClearQuads.next
        addiu a0, a0, $10
}


//------------------------------------------------------------------------------
// Sends Rpc.Tx, and before it a0 bytes of Rpc.Args to the server's buffer. Returns 0 if
// the transfer does not start or end.
//------------------------------------------------------------------------------
fnc SendCommand(EE a0)                                  // bytes of arguments, or 0
{
    setreg t0, :Rpc.Transfers               // entries: from, to, bytes, flags
    setreg t1, :Rpc
    addiu a1, zero, 1
    if (a0 != zero)
    {
        setreg t2, :Rpc.Args.Bus
        sw t2, $0(t0)
        lw t2, :Rpc.Service(t1)
        lw t2, $4(t2)
        sw t2, $4(t0)
        sw a0, $8(t0)
        sw zero, $c(t0)
        addiu t0, t0, $10
        addiu a1, zero, 2
    }

    setreg t2, :Rpc.Tx.Bus
    sw t2, $0(t0)
    lw t2, :Rpc.Commands(t1)
    sw t2, $4(t0)
    setreg t3, :Rpc.Tx
    lbu t2, :Pkt.Size(t3)
    sw t2, $8(t0)
    addiu t2, zero, $44                     // interrupt the IOP at the end
    sw t2, $c(t0)
    call StartTransfers(a1)
}


//------------------------------------------------------------------------------
// Sends the entries of Rpc.Transfers. Returns 0 if that does not start or end.
//------------------------------------------------------------------------------
fnc StartTransfers(EE a0) \s0,s1                        // how many
{
    daddu a1, a0, zero
    setreg a0, :Rpc.Transfers
    addiu v1, zero, :Sys.SifSetDma
    syscall
    if (v0 == zero)
    {
        return 0
    }

    s0 = v0
    lui s1, 2                               // tries

    StartTransfers.wait:
        daddu a0, s0, zero
        addiu v1, zero, :Sys.SifDmaStat
        syscall
        bltz v0, :StartTransfers.sent
        addiu s1, s1, -1

        bne s1, zero, :StartTransfers.wait
        nop

    return 0

    StartTransfers.sent:
        return 1
}


//==============================================================================
// Receiving
//==============================================================================

//------------------------------------------------------------------------------
// Waits for a command from the IOP and drops all others. Returns 0 if it does not come.
// Cmd.End only counts when it answers the request in Rpc.Tx.
//------------------------------------------------------------------------------
fnc WaitCommand(EE a0) \s0,s1                           // command
{
    s0 = a0
    lui s1, $0080                           // tries

    WaitCommand.look:
        setreg t0, :Dma.FromIop
        lw t0, $0(t0)
        andi t0, t0, $100
        bne t0, zero, :WaitCommand.next     // nothing came yet
        nop

        call CheckCommand(s0)
        daddu t0, v0, zero
        if (t0 != zero)
        {
            call KeepReceiving()
            return 1
        }

        call KeepReceiving()

    WaitCommand.next:
        addiu s1, s1, -1
        bne s1, zero, :WaitCommand.look
        nop

    return 0
}


//------------------------------------------------------------------------------
// Is the command in Rpc.Rx the expected one? An answer to Cmd.Bind also fills in the
// service.
//------------------------------------------------------------------------------
fnc CheckCommand(EE a0)                                 // command
{
    setreg t0, :Rpc.Rx
    lbu t1, :Pkt.Size(t0)
    beq t1, zero, :CheckCommand.other
    lw t1, :Pkt.Command(t0)

    bne t1, a0, :CheckCommand.other
    nop

    if (a0 == :Cmd.End)
    {
        lw t1, :Pkt.Client(t0)
        setreg t2, :Rpc.Client.Bus
        bne t1, t2, :CheckCommand.other
        lw t1, :Pkt.Answered(t0)

        setreg t2, :Rpc.Tx
        lw t2, :Pkt.Command(t2)
        bne t1, t2, :CheckCommand.other
        nop

        if (t1 == :Cmd.Bind)
        {
            setreg t2, :Rpc
            lw t2, :Rpc.Service(t2)
            lw t1, :Pkt.NewServer(t0)
            sw t1, $0(t2)
            lw t1, :Pkt.NewBuffer(t0)
            sw t1, $4(t2)
        }
    }

    return 1

    CheckCommand.other:
        return 0
}


//------------------------------------------------------------------------------
// The channel stops after every command: forget that one and start it again
//------------------------------------------------------------------------------
fnc KeepReceiving(void)
{
    setreg t0, :Dma.FromIop
    lw t0, $0(t0)
    andi t0, t0, $100
    if (t0 == zero)
    {
        call TakeSoundAnswer()
        setreg t0, :Rpc.Rx
        sb zero, :Pkt.Size(t0)
        call StartReceiving()
    }
}


//------------------------------------------------------------------------------
fnc StartReceiving(void)
{
    setreg t0, :Dma.Status
    addiu t1, zero, $20                     // the channel's old interrupt
    sw t1, $0(t0)
    setreg t0, :Dma.FromIop
    lw t0, $0(t0)
    andi t0, t0, $100
    if (t0 == zero)
    {
        addiu v1, zero, :Sys.SifSetDChain
        syscall
    }
}
