/*******************************************************************************
 PADMAN - controllers for the EE (SIF servers $8000010f and $8000011f)

 Once a port is open, a frame with the state and the buttons goes to
 the EE in every vertical blank, to two places by turns. The EE takes the one with
 the higher number.

 A port holds one controller; there is no multitap.
 ******************************************************************************/

ModuleId:
    hexcode :ModuleId.name
    hexcode $00000101

string ModuleId.name "padman"


//------------------------------------------------------------------------------
define Ports            2
define Tries            10                  // without an answer, then nothing is plugged in

define Frame.Number     $00                 // what the EE gets
define Frame.State      $04
define Frame.Request    $05
define Frame.Ok         $06
define Frame.Data       $08                 // 32 bytes: 0, kind, buttons (0 = held), sticks, pressures
define Frame.Length     $28
define Frame.Settings   $2d                 // 1 = the controller has none, 2 = it has
define Frame.Model      $2e
define Frame.Errors     $30
define Frame.Bytes      $40

define Pad.Frame        $00
define Pad.Open         $40
define Pad.Ee           $44                 // address of the two frames
define Pad.Port         $48
define Pad.Kind         $4c                 // $41 digital, $73 analog, $79 with pressures; 0 = not found
define Pad.Errors       $50
define Pad.Settings     $54                 // 1 = it takes commands for settings
define Pad.Modes        $58                 // how many it has, which is on, their kinds (4)
define Pad.Mode         $5c
define Pad.ModeKinds    $60
define Pad.Motors       $70                 // how many it has, 4 bytes on each (4)
define Pad.MotorInfo    $74
define Pad.Mask         $84                 // buttons with a pressure
define Pad.Speeds       $88                 // 6 bytes that go out with every poll
define Pad.Order        $90                 // which motor each of them is for
define Pad.Todo         $98                 // settings the EE asked for: bits
define Pad.NewMode      $9c
define Pad.NewLock      $a0
define Pad.NewMask      $a4
define Pad.Size         $b0

define Todo.Mode        1
define Todo.Order       2
define Todo.Mask        4

define State.None       0
define State.Find       1
define State.Settings   5
define State.Stable     6

define Request.Done     0
define Request.Failed   1
define Request.Busy     2


//==============================================================================
// Start
//==============================================================================

fnc Start(void)
{
    call Launch(:PadParam)
    if (v0 == zero)
    {
        call Launch(:ServerParam)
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

PadParam:                                   // attributes, option, entry, stack size, priority
    hexcode $02000000
    hexcode 0
    hexcode :PadThread
    hexcode $800
    hexcode $20

ServerParam:
    hexcode $02000000
    hexcode 0
    hexcode :Server
    hexcode $800
    hexcode $28


//==============================================================================
// The controllers
//==============================================================================

fnc PadThread(void) \s0,s1
{
    while (1)
    {
        jal :WaitVblank
        nop

        setreg s0, :Pads
        for (s1 = 0; s1 < :Ports; s1 += 1)
        {
            lw t0, :Pad.Open(s0)
            if (t0 != zero)
            {
                call Serve(s0)
                call SendFrame(s0)
            }

            addiu s0, s0, :Pad.Size
        }
    }
}


//------------------------------------------------------------------------------
// One vertical blank of a controller
//------------------------------------------------------------------------------
fnc Serve(EE a0) \s0
{
    s0 = a0
    lw t0, :Pad.Kind(s0)
    if (t0 == zero)
    {
        call Find(s0)
        return 0
    }

    lbu t0, :Frame.State(s0)
    if (t0 == :State.Settings)
    {
        call Learn(s0)
        return 0
    }

    lw t0, :Pad.Todo(s0)
    if (t0 != zero)
    {
        call Change(s0)
    }

    call Poll(s0)
}


//------------------------------------------------------------------------------
// Looks for a controller
//------------------------------------------------------------------------------
fnc Find(EE a0) \s0
{
    s0 = a0
    call Prepare($42)
    call Exchange(s0, 9)
    if (v0 == zero)
    {
        lw t0, :Pad.Errors(s0)
        if (t0 >= :Tries)
        {
            sb zero, :Frame.State(s0)       // State.None
            sb zero, :Frame.Request(s0)
        }
        else
        {
            addiu t0, t0, 1
            sw t0, :Pad.Errors(s0)
        }

        return 0
    }

    setreg t0, :Reply
    lbu t0, $1(t0)
    sw t0, :Pad.Kind(s0)
    addiu t0, zero, :State.Settings
    sb t0, :Frame.State(s0)
    addiu t0, zero, :Request.Busy
    sb t0, :Frame.Request(s0)
    sw zero, :Pad.Errors(s0)
}


//------------------------------------------------------------------------------
// Asks a new controller what it can do. One that does not know the question stays
// as it is.
//------------------------------------------------------------------------------
fnc Learn(EE a0) \s0,s1,s2,s3
{
    s0 = a0
    sw zero, :Pad.Settings(s0)
    sw zero, :Pad.Modes(s0)
    sw zero, :Pad.Mode(s0)
    sw zero, :Pad.Motors(s0)
    sw zero, :Pad.Mask(s0)
    addiu t0, zero, 1
    sb t0, :Frame.Settings(s0)
    sb t0, :Frame.Model(s0)

    call Ask(s0, $43, 1, 0)
    call Ask(s0, $45, 0, 0)
    beq v0, zero, :Learn.known
    nop

    addiu t0, zero, 1
    sw t0, :Pad.Settings(s0)
    addiu t0, zero, 2
    sb t0, :Frame.Settings(s0)
    setreg s1, :Reply
    lbu t0, $3(s1)
    lbu t1, $4(s1)
    lbu t2, $5(s1)
    lbu t3, $6(s1)
    sb t0, :Frame.Model(s0)
    sw t1, :Pad.Modes(s0)
    sw t2, :Pad.Mode(s0)
    sw t3, :Pad.Motors(s0)

    addiu s3, s0, :Pad.ModeKinds
    for (s2 = 0; s2 < 4; s2 += 1)
    {
        sw zero, $0(s3)
        lw t0, :Pad.Modes(s0)
        if (s2 < t0)
        {
            call Ask(s0, $4c, s2, 0)
            lbu t0, $6(s1)
            sw t0, $0(s3)
        }

        addiu s3, s3, 4
    }

    addiu s3, s0, :Pad.MotorInfo
    for (s2 = 0; s2 < 4; s2 += 1)
    {
        sw zero, $0(s3)
        lw t0, :Pad.Motors(s0)
        if (s2 < t0)
        {
            call Ask(s0, $46, s2, 0)
            lbu t0, $5(s1)
            lbu t1, $6(s1)
            lbu t2, $7(s1)
            lbu t3, $8(s1)
            sb t0, $0(s3)
            sb t1, $1(s3)
            sb t2, $2(s3)
            sb t3, $3(s3)
        }

        addiu s3, s3, 4
    }

    call AskMask(s0)
    call Ask(s0, $43, 0, 0)

    Learn.known:
        addiu t0, zero, :State.Stable
        sb t0, :Frame.State(s0)
        sb zero, :Frame.Request(s0)
        call Poll(s0)
}


//------------------------------------------------------------------------------
// Which buttons have a pressure
//------------------------------------------------------------------------------
fnc AskMask(EE a0) \s0
{
    s0 = a0
    sw zero, :Pad.Mask(s0)
    call Ask(s0, $41, 0, 0)
    if (v0 != zero)
    {
        setreg t0, :Reply
        lbu t1, $3(t0)
        lbu t2, $4(t0)
        lbu t3, $5(t0)
        sll t2, t2, 8
        sll t3, t3, 16
        or t1, t1, t2
        or t1, t1, t3
        sw t1, :Pad.Mask(s0)
    }
}


//------------------------------------------------------------------------------
// Settings the EE asked for
//------------------------------------------------------------------------------
fnc Change(EE a0) \s0,s1,s2
{
    s0 = a0
    lw s1, :Pad.Todo(s0)
    sw zero, :Pad.Todo(s0)
    addiu s2, zero, :Request.Failed
    call Ask(s0, $43, 1, 0)

    andi t0, s1, :Todo.Mode
    if (t0 != zero)
    {
        lw a2, :Pad.NewMode(s0)
        lw a3, :Pad.NewLock(s0)
        call Ask(s0, $44, a2, a3)
        if (v0 != zero)
        {
            s2 = zero
            lw t0, :Pad.NewMode(s0)
            sw t0, :Pad.Mode(s0)
        }
    }

    andi t0, s1, :Todo.Mask
    if (t0 != zero)
    {
        call Prepare($4f)
        lw t0, :Pad.NewMask(s0)             // 12 pressures, behind the buttons and the sticks
        sll t0, t0, 6
        ori t0, t0, $3f
        setreg t1, :Request
        sb t0, $3(t1)
        srl t0, t0, 8
        sb t0, $4(t1)
        srl t0, t0, 8
        sb t0, $5(t1)
        call Exchange(s0, 9)
        if (v0 != zero)
        {
            s2 = zero
        }
    }

    andi t0, s1, :Todo.Order
    if (t0 != zero)
    {
        call Prepare($4d)
        addiu a0, s0, :Pad.Order
        call PutSix(a0)
        call Exchange(s0, 9)
        if (v0 != zero)
        {
            s2 = zero
        }
    }

    call AskMask(s0)
    call Ask(s0, $43, 0, 0)

    lw t0, :Pad.Todo(s0)
    if (t0 == zero)                         // nothing new in the meantime
    {
        sb s2, :Frame.Request(s0)
    }
}


//------------------------------------------------------------------------------
// Reads buttons and sticks. The kind says how many halfwords follow; when it
// changes, the next vertical blank asks for the right number.
//------------------------------------------------------------------------------
fnc Poll(EE a0) \s0,s1
{
    s0 = a0
    call Prepare($42)
    addiu a0, s0, :Pad.Speeds
    call PutSix(a0)
    lw s1, :Pad.Kind(s0)
    andi s1, s1, 15
    if (s1 == zero)
    {
        addiu s1, zero, 16
    }

    sll s1, s1, 1
    addiu s1, s1, 3
    slti t0, s1, 32
    if (t0 == zero)
    {
        addiu s1, zero, 31
    }

    call Exchange(s0, s1)
    if (v0 == zero)
    {
        lw t0, :Pad.Errors(s0)
        addiu t0, t0, 1
        sw t0, :Pad.Errors(s0)
        if (t0 >= 3)                        // unplugged
        {
            call Forget(s0)
        }

        return 0
    }

    sw zero, :Pad.Errors(s0)
    setreg t1, :Reply
    lbu t0, $1(t1)
    lw t2, :Pad.Kind(s0)
    if (t0 == $f3)                          // it still waits for settings
    {
        call Ask(s0, $43, 0, 0)
        return 0
    }

    if (t0 != t2)
    {
        sw t0, :Pad.Kind(s0)                // another mode: its button, or a setting
        srl t0, t0, 4
        addiu t1, s0, :Pad.ModeKinds
        for (t2 = 0; t2 < 4; t2 += 1)
        {
            lw t3, $0(t1)
            addiu t1, t1, 4
            if (t3 == t0)
            {
                sw t2, :Pad.Mode(s0)
            }
        }

        return 0
    }

    sb zero, $8(s0)                         // Frame.Data
    sb t0, $9(s0)
    addiu t0, s0, $a
    addiu t2, s0, $28
    addiu s1, s1, -3
    while (t0 != t2)
    {
        addu t3, zero, zero
        if (s1 > 0)
        {
            lbu t3, $3(t1)
        }

        sb t3, $0(t0)
        addiu t0, t0, 1
        addiu t1, t1, 1
        addiu s1, s1, -1
    }

    addiu t0, zero, 32
    sw t0, :Frame.Length(s0)
    addiu t0, zero, 1
    sb t0, :Frame.Ok(s0)
}


//------------------------------------------------------------------------------
// Back to looking for a controller, with no button held
//------------------------------------------------------------------------------
fnc Forget(EE a0)
{
    sw zero, :Pad.Kind(a0)
    sw zero, :Pad.Errors(a0)
    sw zero, :Pad.Todo(a0)
    sw zero, :Pad.Settings(a0)
    sw zero, :Frame.Length(a0)
    sb zero, :Frame.Ok(a0)
    addiu t0, zero, :State.Find
    sb t0, :Frame.State(a0)
    addiu t0, zero, :Request.Busy
    sb t0, :Frame.Request(a0)

    addiu t1, zero, -1                      // no controller has kind $ff
    sw t1, $8(a0)
    sb zero, $8(a0)
    sw t1, $c(a0)
    sw t1, $10(a0)
    sw t1, $14(a0)
    sw t1, $18(a0)
    sw t1, $1c(a0)
    sw t1, $20(a0)
    sw t1, $24(a0)

    sw zero, :Pad.Speeds(a0)
    sw zero, $8c(a0)
    sw t1, :Pad.Order(a0)
    sw t1, $94(a0)
}


//------------------------------------------------------------------------------
fnc SendFrame(EE a0) \s0
{
    s0 = a0
    lw t0, :Frame.Number(s0)
    addiu t0, t0, 1
    sw t0, :Frame.Number(s0)
    lw t1, :Pad.Errors(s0)
    sb t1, :Frame.Errors(s0)

    andi t0, t0, 1
    sll t0, t0, 6
    lw t1, :Pad.Ee(s0)
    addu t1, t1, t0
    setreg t2, :Transfer
    sw s0, $0(t2)
    sw t1, $4(t2)
    addiu t0, zero, :Frame.Bytes
    sw t0, $8(t2)
    sw zero, $c(t2)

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

    beq s0, zero, :SendFrame.end            // no room: the next one will do
    nop

    SendFrame.wait:
        jal :DmaStat
        addu a0, s0, zero

        bgez v0, :SendFrame.wait
        nop

    SendFrame.end:
        nop
}


//==============================================================================
// Commands to a controller: 1, command, 0, arguments. The answer has the kind in
// byte 1 ($f3 while it takes settings) and values from byte 3.
//==============================================================================

//------------------------------------------------------------------------------
// Ask(pad, command, argument, argument): 1 if the controller answered to a command
// for settings. "Enter settings" itself still answers with buttons.
//------------------------------------------------------------------------------
fnc Ask(EE a0, EE a1, EE a2, EE a3) \s0,s1,s2
{
    s0 = a0
    s1 = a2
    s2 = a3
    call Prepare(a1)
    setreg t0, :Request
    sb s1, $3(t0)
    sb s2, $4(t0)
    call Exchange(s0, 9)
    if (v0 != zero)
    {
        setreg t0, :Reply
        lbu t0, $1(t0)
        xori t0, t0, $f3
        sltiu v0, t0, 1
    }
}


//------------------------------------------------------------------------------
fnc Prepare(EE a0)
{
    setreg t0, :Request
    addiu t1, t0, 32
    addu t2, t0, zero
    while (t2 != t1)
    {
        sw zero, $0(t2)
        addiu t2, t2, 4
    }

    addiu t1, zero, 1
    sb t1, $0(t0)
    sb a0, $1(t0)
}


//------------------------------------------------------------------------------
// Six bytes as arguments
//------------------------------------------------------------------------------
fnc PutSix(EE a0)
{
    setreg t0, :Request
    addiu t1, a0, 6
    while (a0 != t1)
    {
        lbu t2, $0(a0)
        addiu a0, a0, 1
        sb t2, $3(t0)
        addiu t0, t0, 1
    }
}


//------------------------------------------------------------------------------
// Exchange(pad, bytes): 1 if there was an answer
//------------------------------------------------------------------------------
fnc Exchange(EE a0, EE a1) \s0
{
    setreg s0, :Td
    lw t0, :Pad.Port(a0)
    sll t1, a1, 8
    sll t2, a1, 18
    or t0, t0, t1
    or t0, t0, t2
    ori t0, t0, $40
    sw t0, $28(s0)                          // the only command
    sw a1, $6c(s0)
    sw a1, $70(s0)

    jal :TakePort
    nop

    jal :PortTransfer
    addu a0, s0, zero

    lw t0, $0(s0)
    andi t0, t0, $f000
    if (t0 != $1000)
    {
        return 0
    }

    return 1
}


//==============================================================================
// Requests of the EE
//==============================================================================

fnc Server(void)
{
    jal :InitRpc
    addu a0, zero, zero

    jal :GetThreadId
    nop

    setreg a0, :Queue
    jal :SetRpcQueue
    addu a1, v0, zero

    call AddServer(:ServerData1, $8000010f)
    call AddServer(:ServerData2, $8000011f)
    setreg a0, :Queue
    jal :RpcLoop
    nop
}


//------------------------------------------------------------------------------
fnc AddServer(EE a0, EE a1)
{
    addiu sp, sp, -$20                      // server, number, function, buffer, cancel, buffer, queue
    sw zero, $10(sp)
    sw zero, $14(sp)
    setreg t0, :Queue
    sw t0, $18(sp)
    setreg a2, :Answer
    setreg a3, :Words
    jal :RegisterRpc
    nop

    addiu sp, sp, $20
}


//------------------------------------------------------------------------------
// Answer(function, words, size): the words come back, with the result in one of
// them. Word 0 is the command, 1 the port, 2 the slot.
//------------------------------------------------------------------------------
fnc Answer(EE a0, EE a1) \s0,s1
{
    s1 = a1
    lw t0, $0(s1)
    setreg t1, $80000100
    subu t0, t0, t1
    sltiu t1, t0, 15
    beq t1, zero, :Answer.end
    sll t0, t0, 2

    setreg t1, :Commands
    addu t0, t0, t1
    lw t9, $0(t0)

    lw t0, $4(s1)
    lw t1, $8(s1)
    sltiu t2, t0, :Ports
    sltiu t1, t1, 1
    and t1, t1, t2
    addu s0, zero, zero                     // no such port
    beq t1, zero, :Answer.call
    addiu t2, zero, :Pad.Size

    mult t0, t2
    mflo t0
    setreg s0, :Pads
    addu s0, s0, t0

    Answer.call:
        addu a0, s0, zero
        jalr t9
        addu a1, s1, zero

        addu t0, s1, v1                     // the function says where its result goes
        sw v0, $0(t0)

    Answer.end:
        return s1
}

Commands:                                   // a0 = controller or 0, a1 = words
    hexcode :DoOpen                         // $80000100
    hexcode :DoNothing                      // $80000101
    hexcode :DoInfoAct                      // $80000102
    hexcode :DoNothing                      // $80000103 motors that work together: none
    hexcode :DoInfoMode                     // $80000104
    hexcode :DoSetMode                      // $80000105
    hexcode :DoSpeeds                       // $80000106
    hexcode :DoOrder                        // $80000107
    hexcode :DoGetMask                      // $80000108
    hexcode :DoSetMask                      // $80000109
    hexcode :DoNothing                      // $8000010a
    hexcode :DoPortMax                      // $8000010b
    hexcode :DoSlotMax                      // $8000010c
    hexcode :DoClose                        // $8000010d
    hexcode :DoEnd                          // $8000010e


//------------------------------------------------------------------------------
DoNothing:
    addu v0, zero, zero
    jr ra
    addiu v1, zero, $14


//------------------------------------------------------------------------------
fnc DoOpen(EE a0, EE a1) \s0
{
    s0 = a0
    if (s0 != zero)
    {
        sw zero, :Pad.Open(s0)
        lw t0, $10(a1)
        sw t0, :Pad.Ee(s0)
        lw t1, $4(a1)
        sw t1, :Pad.Port(s0)
        sw s0, $14(a1)
        sw zero, :Frame.Number(s0)
        call Forget(s0)
        addiu t0, zero, 1
        sw t0, :Pad.Open(s0)
    }

    sltu v0, zero, s0
    addiu v1, zero, $c
}


//------------------------------------------------------------------------------
fnc DoClose(EE a0)
{
    if (a0 != zero)
    {
        sw zero, :Pad.Open(a0)
    }

    sltu v0, zero, a0
    addiu v1, zero, $c
}


//------------------------------------------------------------------------------
DoEnd:
    setreg t0, :Pads
    sw zero, :Pad.Open(t0)
    sw zero, $f0(t0)                        // the second one
    addiu v0, zero, 1
    jr ra
    addiu v1, zero, $c


//------------------------------------------------------------------------------
DoPortMax:
    addiu v0, zero, :Ports
    jr ra
    addiu v1, zero, $c


//------------------------------------------------------------------------------
DoSlotMax:
    addiu v0, zero, 1
    jr ra
    addiu v1, zero, $c


//------------------------------------------------------------------------------
// Ready(pad): 1 if there is one that is in use and takes settings. Keeps a1.
//------------------------------------------------------------------------------
Ready:
    beq a0, zero, :Ready.end
    addu v0, zero, zero

    lw t0, :Pad.Open(a0)
    beq t0, zero, :Ready.end
    lbu t0, :Frame.State(a0)

    addiu t1, zero, :State.Stable
    bne t0, t1, :Ready.end
    nop

    lw v0, :Pad.Settings(a0)

    Ready.end:
        jr ra
        nop


//------------------------------------------------------------------------------
// Motor, value: motor -1 asks how many there are
//------------------------------------------------------------------------------
fnc DoInfoAct(EE a0, EE a1)
{
    jal :Ready
    nop

    beq v0, zero, :DoInfoAct.end
    lw t0, $c(a1)

    lw t1, :Pad.Motors(a0)
    lw t2, $10(a1)
    if (t0 == -1)
    {
        beq zero, zero, :DoInfoAct.end
        addu v0, t1, zero
    }

    addu v0, zero, zero
    sltiu t3, t0, 4
    beq t3, zero, :DoInfoAct.end
    sltiu t3, t2, 4

    beq t3, zero, :DoInfoAct.end
    sll t0, t0, 2

    addu t0, t0, t2
    addu t0, t0, a0
    lbu v0, :Pad.MotorInfo(t0)

    DoInfoAct.end:
        addiu v1, zero, $14
}


//------------------------------------------------------------------------------
// What, index: 1 = kind now, 2 = kind of the mode that is on, 3 = its number,
// 4 = kind of a mode, or with index -1 how many there are
//------------------------------------------------------------------------------
fnc DoInfoMode(EE a0, EE a1)
{
    beq a0, zero, :DoInfoMode.end
    addu v0, zero, zero

    lbu t0, :Frame.State(a0)
    if (t0 != :State.Stable)
    {
        beq zero, zero, :DoInfoMode.end
        nop
    }

    lw t0, $c(a1)
    lw t1, $10(a1)
    if (t0 == 1)
    {
        lw v0, :Pad.Kind(a0)
        beq zero, zero, :DoInfoMode.end
        srl v0, v0, 4
    }

    lw t2, :Pad.Settings(a0)
    beq t2, zero, :DoInfoMode.end
    lw t2, :Pad.Mode(a0)

    if (t0 == 3)
    {
        beq zero, zero, :DoInfoMode.end
        addu v0, t2, zero
    }

    if (t0 == 2)
    {
        beq zero, zero, :DoInfoMode.kind
        addu t1, t2, zero
    }

    if (t0 != 4)
    {
        beq zero, zero, :DoInfoMode.end
        nop
    }

    if (t1 == -1)
    {
        lw v0, :Pad.Modes(a0)
        beq zero, zero, :DoInfoMode.end
        nop
    }

    DoInfoMode.kind:
        sltiu t2, t1, 4
        beq t2, zero, :DoInfoMode.end
        sll t1, t1, 2

        addu t1, t1, a0
        lw v0, :Pad.ModeKinds(t1)

    DoInfoMode.end:
        addiu v1, zero, $14
}


//------------------------------------------------------------------------------
// Later(pad, bit): the settings change in the next vertical blank
//------------------------------------------------------------------------------
Later:
    lw t0, :Pad.Todo(a0)
    addiu t1, zero, :Request.Busy
    or t0, t0, a1
    sb t1, :Frame.Request(a0)
    jr ra
    sw t0, :Pad.Todo(a0)


//------------------------------------------------------------------------------
fnc DoSetMode(EE a0, EE a1)                             // mode, lock (3 = the button does nothing)
{
    jal :Ready
    nop

    beq v0, zero, :DoSetMode.end
    lw t0, $c(a1)

    lw t1, :Pad.Modes(a0)
    sltu v0, t0, t1
    beq v0, zero, :DoSetMode.end
    lw t1, $10(a1)

    sw t0, :Pad.NewMode(a0)
    sw t1, :Pad.NewLock(a0)
    jal :Later
    addiu a1, zero, :Todo.Mode

    addiu v0, zero, 1

    DoSetMode.end:
        addiu v1, zero, $14
}


//------------------------------------------------------------------------------
fnc DoSpeeds(EE a0, EE a1)                              // 6 bytes
{
    jal :Ready
    nop

    if (v0 != zero)
    {
        lw t0, $c(a1)
        lw t1, $10(a1)
        sw t0, :Pad.Speeds(a0)
        sw t1, $8c(a0)
    }

    addiu v1, zero, $14
}


//------------------------------------------------------------------------------
fnc DoOrder(EE a0, EE a1)                               // 6 bytes
{
    jal :Ready
    nop

    if (v0 != zero)
    {
        lw t0, $c(a1)
        lw t1, $10(a1)
        sw t0, :Pad.Order(a0)
        sw t1, $94(a0)
        jal :Later
        addiu a1, zero, :Todo.Order

        addiu v0, zero, 1
    }

    addiu v1, zero, $14
}


//------------------------------------------------------------------------------
fnc DoGetMask(EE a0)
{
    jal :Ready
    nop

    if (v0 != zero)
    {
        lw v0, :Pad.Mask(a0)
    }

    addiu v1, zero, $c
}


//------------------------------------------------------------------------------
fnc DoSetMask(EE a0, EE a1)                             // 12 bits, all = every button with a pressure
{
    jal :Ready
    nop

    if (v0 != zero)
    {
        lw t0, $c(a1)
        andi t0, t0, $fff
        sw t0, :Pad.NewMask(a0)
        jal :Later
        addiu a1, zero, :Todo.Mask

        addiu v0, zero, 1
    }

    addiu v1, zero, $10
}


//==============================================================================
// Data
//==============================================================================

memalign 16
Pads:                                       // two times Pad.Size
    addradd 348

Transfer:                                   // from, to, size, attributes
    addradd 12

State:
    addradd 0

Td:                                         // a transfer for sio2man, with one command
    hexcode 0
    hexcode $ff060505
    hexcode $ff060505
    hexcode $ff060505
    hexcode $ff060505
    hexcode $0002012c
    hexcode $0002012c
    hexcode $0002012c
    hexcode $0002012c
    addradd 76                              // to $74
    hexcode :Request
    hexcode :Reply
    addradd 20

Request:
    addradd 28

Reply:
    addradd 28

Queue:
    addradd 28

ServerData1:
    addradd 76

ServerData2:
    addradd 76

memalign 16
Words:
    addradd 124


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
    hexcode $616c6276                       // "vblank"
    hexcode $00006b6e

WaitVblank:
    hexcode $03e00008
    hexcode $24000004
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

    hexcode $41e00000
    hexcode 0
    hexcode $00000101
    hexcode $326f6973                       // "sio2man"
    hexcode $006e616d

TakePort:
    hexcode $03e00008
    hexcode $24000017

PortTransfer:
    hexcode $03e00008
    hexcode $24000019
    hexcode 0
    hexcode 0
