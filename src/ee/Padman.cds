/*******************************************************************************
 Browser - reads the pad in port 1 through PADMAN, an IOP module of the ROM

 PADMAN writes to memory by itself once a port is open.
 ******************************************************************************/

define Frame.Count          $00
define Frame.State          $04             // 6 = the pad works
define Frame.Buttons        $0a             // 0 while held
define Frame.Length         $28
define Frame.Next           $40


//------------------------------------------------------------------------------
// Returns the buttons; those in the browser's own mailbox while there is no pad
//------------------------------------------------------------------------------
fnc ReadPadman(void) \s0
{
    setreg s0, :Vars
    lw t0, :Var.PadState(s0)
    if (t0 == zero)
    {
        call OpenRpc()
        if (v0 > 0)
        {
            call ConnectPadman()
        }

        sw v0, :Var.PadState(s0)
    }

    lw t0, :Var.PadState(s0)
    if (t0 == 1)
    {
        setreg t0, :Pad.Frames
        lw t1, :Frame.Count(t0)
        lw t2, $40(t0)                      // the count of the second frame
        subu t1, t2, t1
        if (t1 > 0)
        {
            addiu t0, t0, :Frame.Next
        }

        lw t1, :Frame.Length(t0)
        sltiu t1, t1, 4
        bne t1, zero, :ReadPadman.none
        lbu t1, :Frame.State(t0)

        addiu t2, zero, 6
        bne t1, t2, :ReadPadman.none
        lhu v0, :Frame.Buttons(t0)

        xori v0, v0, $ffff
        return v0
    }

    ReadPadman.none:
        setreg t0, :Vars
        lw v0, :Mail.Buttons(t0)
}


//------------------------------------------------------------------------------
// Returns 1, or what failed: -5 the service, -9 opening the port
//------------------------------------------------------------------------------
fnc ConnectPadman(void)
{
    call OpenService(:Service.Padman, :Rpc.Padman, :Padman.Modules)
    if (v0 == zero)
    {
        return -5
    }

    call ClearArgs()                        // port 0, slot 0
    setreg t0, :Rpc.Args
    setreg t1, $80000100                    // open
    sw t1, $0(t0)
    setreg t1, :Pad.Frames.Bus
    sw t1, $10(t0)
    call RemoteCall(:Rpc.Padman, 1, 128, 128)
    if (v0 == zero)
    {
        return -9
    }

    setreg t0, :Rpc.Reply
    lw t1, $c(t0)
    if (t1 <= 0)
    {
        return -9
    }

    return 1
}

Padman.Modules:
    hexcode :Text.Sio2man
    hexcode :Text.Padman
    hexcode 0

string Text.Sio2man "rom0:SIO2MAN"
string Text.Padman "rom0:PADMAN"
