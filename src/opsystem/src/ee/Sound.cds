/*******************************************************************************
 Browser - the sounds of the menu

 Only the IOP reaches the sound chip, so SoundChip.irx, a module of this project, plays the
 sounds there. At the start UpdateSound copies it and the samples into IOP memory and gets it
 running, see Starter.cds. From then on a sound is one request to the module.

 The requests here have their own packet, arguments and answer, so a sound does not wait for
 a memory card or for the disc. The end of a call comes without a command: the channel from
 the IOP stops at every command, and MCSERV would lose the names of a list that it sends
 meanwhile. With a boot ROM the IOP is not the browser's, and the menu is silent.
 ******************************************************************************/

define Sound.Move           $01             // for PlaySound: one bit for each voice
define Sound.Select         $02
define Sound.Back           $04
define Sound.Done           $08
define Sound.Error          $10
define Sound.Start          $20
define Sound.Boot           $00010000       // while the items of the menu come up
define Sound.Ignite         $00020000       // the orb lights up, see Power.cds
define Sound.Collapse       $00040000

define Item.In              0               // for PlayItem
define Item.Out             1
define Item.First           6               // voices: five for things on their way in, then
define Item.Voices          5               // five for out, each with its own pitch

define Load.SetValue        2               // functions of LOADFILE
define Load.GetValue        3
define Memory.Allocate      1               // functions of Service.Memory
define Memory.Free          2
define Chip.Play            0               // functions of Service.SoundChip
define Chip.Load            1

define Copy.Starter         $0000           // where things are in the copy on the IOP
define Copy.Module          $0100
define Copy.Samples         $1000

define Setup.Tries          3000            // how long a frame may wait for answers


//==============================================================================
// Playing
//==============================================================================

//------------------------------------------------------------------------------
// May be called anywhere: only a0 changes
//------------------------------------------------------------------------------
fnc PlaySound(EE a0) \t8,t9                             // one of the Sound bits
{
    setreg t8, :Sound
    lw t9, :Sound.Wanted(t8)
    or t9, t9, a0
    sw t9, :Sound.Wanted(t8)
}


//------------------------------------------------------------------------------
// One thing goes into the orb or is shot out. The voices take turns, so that the sounds of a
// quick row overlap. Only a0 changes.
//------------------------------------------------------------------------------
fnc PlayItem(EE a0) \t7,t8,t9                           // Item.In or Item.Out
{
    setreg t8, :Sound
    sll t9, a0, 2
    addu t8, t8, t9
    addu a0, a0, t9                         // Item.Voices
    lw t9, :Sound.Turns(t8)
    addu a0, a0, t9
    addiu t9, t9, 1
    sltiu t7, t9, :Item.Voices
    bne t7, zero, :PlayItem.voice
    nop

    addu t9, zero, zero

    PlayItem.voice:
        sw t9, :Sound.Turns(t8)
        addiu a0, a0, :Item.First
        addiu t7, zero, 1
        sllv a0, t7, a0
        call PlaySound(a0)
}


//------------------------------------------------------------------------------
// Runs once a frame
//------------------------------------------------------------------------------
fnc UpdateSound(void) \s0,s1
{
    setreg s0, :Sound
    setreg t0, :Vars
    lw t0, :Var.Mailbox(t0)
    setreg t1, :Rpc
    lw t1, :Rpc.State(t1)
    if (t0 != zero)
    {
        return
    }

    if (t1 != 1)
    {
        return
    }

    call TakeSoundEnd()
    lw t0, :Sound.Step(s0)
    if (t0 >= :Sound.Ready)
    {
        lw a2, :Sound.Wanted(s0)
        lw t1, :Sound.Busy(s0)
        if (t0 == :Sound.Ready)
        {
            if (t1 != zero)
            {
                return
            }

            if (a2 != zero)
            {
                sw zero, :Sound.Wanted(s0)
                sw a2, :Sound.Args(s0)
                call SendSound(:Cmd.Call, :Sound.Chip, :Chip.Play)
            }
        }

        return
    }

    sw zero, :Sound.Wanted(s0)              // too early
    addiu s1, zero, :Setup.Tries

    UpdateSound.next:
        call TakeSoundEnd()
        lw t0, :Sound.Busy(s0)
        if (t0 == zero)
        {
            call NextSoundStep()
        }

        lw t0, :Sound.Step(s0)
        if (t0 >= :Sound.Ready)
        {
            return
        }

        call PollRpc()
        addiu s1, s1, -1
        bne s1, zero, :UpdateSound.next
        nop
}


//==============================================================================
// Start
//==============================================================================

fnc InitSound(void)
{
    call ClearQuads(:Sound, 16)
}


//------------------------------------------------------------------------------
// Goes on when an answer has come. Asks for a service until it is ready.
//------------------------------------------------------------------------------
fnc NextSoundStep(void) \s0
{
    setreg s0, :Sound
    lw t0, :Sound.Step(s0)
    setreg t1, :NextSoundStep.steps
    sll t2, t0, 2
    addu t1, t1, t2
    lw t1, $0(t1)
    addiu t0, t0, 1
    jr t1
    sw t0, :Sound.Step(s0)


    NextSoundStep.loadfile:
        call SendSound(:Cmd.Bind, :Sound.Loadfile, :Service.Loadfile)
        return

    NextSoundStep.memory:
        lw t0, :Sound.Loadfile(s0)
        beq t0, zero, :NextSoundStep.again
        nop

        call SendSound(:Cmd.Bind, :Sound.Memory, :Service.Memory)
        return

    NextSoundStep.allocate:
        lw t0, :Sound.Memory(s0)
        beq t0, zero, :NextSoundStep.again
        nop

        setreg t0, :Assets.Sounds
        lw t0, :Asset.Size(t0)
        addiu t0, t0, :Copy.Samples
        sw t0, :Sound.Args(s0)
        call SendSound(:Cmd.Call, :Sound.Memory, :Memory.Allocate)
        return

    NextSoundStep.function:
        lw t0, :Sound.Reply(s0)
        sw t0, :Sound.Copy(s0)
        beq t0, zero, :NextSoundStep.none
        nop

        lw a0, :Sound.Loadfile(s0)          // the function of the service
        addiu a0, a0, 4
        call GetIopValue(a0)
        return

    NextSoundStep.copy:
        setreg t0, :Assets.Starter          // fills in what Starter.cds needs
        lw t0, :Asset.Address(t0)
        lui t1, $2000
        or t0, t0, t1
        lw t1, :Sound.Loadfile(s0)
        sw t1, $0(t0)
        lw t1, :Sound.Reply(s0)
        sw t1, $4(t0)
        lw t1, :Sound.Copy(s0)
        addiu t1, t1, :Copy.Module
        sw t1, $8(t0)

        call CopyToIop(:Assets.Starter, :Copy.Starter)
        call CopyToIop(:Assets.SoundChip, :Copy.Module)
        call CopyToIop(:Assets.Sounds, :Copy.Samples)
        lw a0, :Sound.Loadfile(s0)
        addiu a0, a0, 4
        lw a2, :Sound.Copy(s0)
        addiu a2, a2, 16                    // Starter, after its data
        call SetIopValue(a0, 2, a2)
        return

    NextSoundStep.start:                    // runs the starter, then answers: the module's number
        lw a0, :Sound.Copy(s0)
        addiu a0, a0, 12
        call GetIopValue(a0)
        return

    NextSoundStep.chip:
        lw t0, :Sound.Reply(s0)
        bltz t0, :NextSoundStep.none
        nop

        call SendSound(:Cmd.Bind, :Sound.Chip, :Service.SoundChip)
        return

    NextSoundStep.samples:
        lw t0, :Sound.Chip(s0)
        beq t0, zero, :NextSoundStep.again
        nop

        lw t0, :Sound.Copy(s0)
        addiu t0, t0, :Copy.Samples
        sw t0, :Sound.Args(s0)
        setreg t0, :Assets.Sounds
        lw t0, :Asset.Size(t0)
        addiu t1, s0, :Sound.Args
        sw t0, $4(t1)
        call SendSound(:Cmd.Call, :Sound.Chip, :Chip.Load)
        return

    NextSoundStep.free:                     // the module has a place of its own
        lw t0, :Sound.Copy(s0)
        sw t0, :Sound.Args(s0)
        call SendSound(:Cmd.Call, :Sound.Memory, :Memory.Free)
        return

    NextSoundStep.again:                    // not ready: the step before this one asks again
        lw t0, :Sound.Step(s0)
        addiu t0, t0, -2
        sw t0, :Sound.Step(s0)
        return

    NextSoundStep.none:                     // no memory on the IOP, or the module did not start
        addiu t0, zero, :Sound.Off
        sw t0, :Sound.Step(s0)
}

NextSoundStep.steps:                        // the last one leads to Sound.Ready
    hexcode :NextSoundStep.loadfile
    hexcode :NextSoundStep.memory
    hexcode :NextSoundStep.allocate
    hexcode :NextSoundStep.function
    hexcode :NextSoundStep.copy
    hexcode :NextSoundStep.start
    hexcode :NextSoundStep.chip
    hexcode :NextSoundStep.samples
    hexcode :NextSoundStep.free


//------------------------------------------------------------------------------
fnc CopyToIop(EE a0, EE a1)                             // asset, one of the Copy offsets
{
    setreg t0, :Sound
    lw t0, :Sound.Copy(t0)
    addu t0, t0, a1
    setreg t1, :Rpc.Transfers
    lw t2, :Asset.Address(a0)
    sw t2, $0(t1)
    sw t0, $4(t1)
    lw t2, :Asset.Size(a0)
    addiu t2, t2, 15                        // whole blocks of 16 bytes
    srl t2, t2, 4
    sll t2, t2, 4
    sw t2, $8(t1)
    sw zero, $c(t1)
    call StartTransfers(1)
}


//==============================================================================
// Requests
//==============================================================================

fnc SetIopValue(EE a0, EE a1, EE a2)                    // address, size (1 = 2 bytes, 2 = 4), value
{
    setreg t0, :Sound
    sw a0, :Sound.Args(t0)
    addiu t1, t0, :Sound.Args
    sw a1, $4(t1)
    sw a2, $8(t1)
    call SendSound(:Cmd.Call, :Sound.Loadfile, :Load.SetValue)
}


//------------------------------------------------------------------------------
fnc GetIopValue(EE a0)                                  // address of 4 bytes
{
    setreg t0, :Sound
    sw a0, :Sound.Args(t0)
    addiu t1, t0, :Sound.Args
    addiu t2, zero, 2
    sw t2, $4(t1)
    call SendSound(:Cmd.Call, :Sound.Loadfile, :Load.GetValue)
}


//------------------------------------------------------------------------------
// Sends a request with 16 bytes of Sound.Args. As StartBind and StartCall, but beside theirs.
//------------------------------------------------------------------------------
fnc SendSound(EE a0, EE a1, EE a2) \s0,s1,s2            // command, service (offset from Sound),
{                                                       // its number or function
    setreg s0, :Sound
    s1 = a0
    addu s2, s0, a1
    setreg t0, :Sound.Tx
    sw a2, :Pkt.Service(t0)                 // also Pkt.Function
    addiu t1, zero, 64
    sw t1, :Pkt.Size(t0)
    sw zero, :Pkt.DataTo(t0)
    sw s1, :Pkt.Command(t0)
    sw zero, :Pkt.Option(t0)
    addiu t1, zero, 1
    sw t1, :Pkt.Record(t0)
    setreg t1, :Sound.Tx.Bus
    sw t1, :Pkt.Address(t0)
    setreg t1, :Sound.Bus
    sw t1, :Pkt.Client(t0)
    setreg t2, :Rpc
    lw t1, :Rpc.Serial(t2)
    addiu t1, t1, 1
    sw t1, :Rpc.Serial(t2)
    sw t1, :Pkt.Serial(t0)
    sw s2, :Sound.Service(s0)

    setreg t3, :Rpc.Transfers               // entries: from, to, bytes, flags
    addiu a0, zero, 1
    if (s1 == :Cmd.Call)
    {
        sw zero, :Sound.Reply(s0)
        setreg t1, $1040                    // the arguments go along with the packet
        sw t1, :Pkt.Size(t0)
        lw t1, $4(s2)
        sw t1, :Pkt.DataTo(t0)
        sw t1, $4(t3)
        addiu t1, zero, 16
        sw t1, :Pkt.ArgsSize(t0)
        sw t1, :Pkt.ReplySize(t0)
        sw t1, $8(t3)
        setreg t1, :Sound.Reply.Bus
        sw t1, :Pkt.ReplyTo(t0)
        sw zero, :Pkt.Mode(t0)              // no Cmd.End, see TakeSoundEnd
        lw t1, $0(s2)
        sw t1, :Pkt.Server(t0)
        setreg t1, :Sound.Args.Bus
        sw t1, $0(t3)
        sw zero, $c(t3)
        addiu t3, t3, $10
        addiu a0, zero, 2
    }

    setreg t1, :Sound.Tx.Bus
    sw t1, $0(t3)
    lw t1, :Rpc.Commands(t2)
    sw t1, $4(t3)
    addiu t1, zero, 64
    sw t1, $8(t3)
    addiu t1, zero, $44                     // interrupt the IOP at the end
    sw t1, $c(t3)
    call StartTransfers(a0)
    sw v0, :Sound.Busy(s0)
}


//------------------------------------------------------------------------------
// At the end of a call the IOP writes the answer, then an unused packet over Sound.Tx
//------------------------------------------------------------------------------
fnc TakeSoundEnd(void)
{
    setreg t0, :Sound.Tx
    lw t1, :Pkt.Record(t0)
    if (t1 == zero)
    {
        setreg t0, :Sound
        sw zero, :Sound.Busy(t0)
    }
}


//------------------------------------------------------------------------------
// Looks if the command in Rpc.Rx answers a bind from here
//------------------------------------------------------------------------------
fnc TakeSoundAnswer(void)
{
    setreg t0, :Rpc.Rx
    lbu t1, :Pkt.Size(t0)
    lw t2, :Pkt.Client(t0)
    setreg t3, :Sound.Bus
    if (t1 == zero)
    {
        return
    }

    lw t1, :Pkt.Command(t0)
    if (t2 != t3)
    {
        return
    }

    setreg t3, :Cmd.End
    if (t1 != t3)
    {
        return
    }

    setreg t2, :Sound
    sw zero, :Sound.Busy(t2)
    lw t2, :Sound.Service(t2)
    lw t1, :Pkt.NewServer(t0)
    sw t1, $0(t2)
    lw t1, :Pkt.NewBuffer(t0)
    sw t1, $4(t2)
}
