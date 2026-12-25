/*******************************************************************************
 Browser - where the buttons come from. The first of these that is there counts:
   the boot ROM's callback   the boot ROM's mailbox   PADMAN
 Buttons are bits that are 1 while held, in the order of the PS2 pad.
 ******************************************************************************/


//------------------------------------------------------------------------------
fnc ReadButtons(void) \s0
{
    setreg t0, :Vars
    lw s0, :Var.Mailbox(t0)
    if (s0 != zero)
    {
        lw t9, :Var.Callback(t0)
        if (t9 != zero)
        {
            lw gp, :Var.CallbackGp(t0)      // this program does not use gp itself
            daddu a0, s0, zero
            jalr t9
            nop

            sw v0, :Mail.Buttons(s0)
        }

        lw v0, :Mail.Buttons(s0)
        return v0
    }

    call ReadPadman()
}


//------------------------------------------------------------------------------
// Takes what the boot ROM passed at the start: its mailbox and Magic.Mailbox, or its
// mailbox, Magic.Callback, a function that reads the pad and the gp for it.
//------------------------------------------------------------------------------
fnc ConnectMailbox(EE a0, EE a1, EE a2, EE a3)          // mailbox, magic, callback, its gp
{
    if (a1 != :Magic.Mailbox)
    {
        if (a1 != :Magic.Callback)
        {
            return
        }
    }

    andi t0, a0, 3
    if (t0 != zero)
    {
        return
    }

    setreg t0, $00100000                    // $00100000 to $01ffffe0
    subu t0, a0, t0
    setreg t1, $01efffe1
    sltu t0, t0, t1
    if (t0 == zero)
    {
        return
    }

    lui t0, $2000
    or t0, a0, t0
    lw t1, :Mail.Magic(t0)
    if (t1 != :Magic.Mailbox)
    {
        return
    }

    setreg t9, :Vars
    sw t0, :Var.Mailbox(t9)
    if (a1 != :Magic.Callback)
    {
        return
    }

    andi t0, a2, 3
    if (t0 != zero)
    {
        return
    }

    setreg t0, $00100000                    // $00100000 to $02000000
    subu t0, a2, t0
    setreg t1, $01f00000
    sltu t0, t0, t1
    if (t0 != zero)
    {
        sw a2, :Var.Callback(t9)
        sw a3, :Var.CallbackGp(t9)
    }
}
