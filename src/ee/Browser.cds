/*******************************************************************************
 Browser - the system browser of the PX86 PS2 BIOS

 Start and main loop. It is a normal EE program: ExecPS2() or LoadExecPS2() starts it,
 and it runs in user mode like every program the EE kernel starts.
 ******************************************************************************/


//==============================================================================
// Start
//==============================================================================

address $00200000

Browser:
    daddu s0, a0, zero                      // a boot ROM may pass its mailbox
    daddu s1, a1, zero
    daddu s2, a2, zero
    daddu s3, a3, zero

    addiu a0, zero, 0                       // gp
    setreg a1, :Stack
    setreg a2, :Stack.Size
    setreg a3, :Args
    setreg t0, :Halt
    addiu v1, zero, :Sys.SetupThread
    syscall

    daddu sp, v0, zero
    call InitVars()
    call InitDraw()
    call InitWheel()
    call InitOrb()
    call InitLightning()
    call InitModels()
    call InitCards()
    call InitWork()
    call LookAtArgs()
    call ConnectMailbox(s0, s1, s2, s3)
    call Main()


//------------------------------------------------------------------------------
Halt:
    beq zero, zero, :Halt
    nop


//------------------------------------------------------------------------------
fnc Main(void)
{
    call InitVideo()
    call UploadTextures()

    while (1)
    {
        call DrawFrame()
        call WaitFinish()
        call WaitVsync()
        call ShowFrame()
        call ReadButtons()
        call UpdateMenu(v0)
        call PollRpc()
        call UpdateDisc()
        call UpdatePowerOn()
        call UpdateCards()
        call UpdateSetup()
        call UpdateWork()
        call CheckScreens()
        call UpdateThings()
        call UpdateSound()
        call UpdateStart()
    }
}


//------------------------------------------------------------------------------
fnc InitVars(void)
{
    setreg t0, :Vars
    addiu t1, t0, :Vars.Size

    InitVars.clear:
        addiu t0, t0, 4
        bne t0, t1, :InitVars.clear
        sw zero, -$4(t0)

    setreg t0, :Vars
    setreg t1, :Magic.Mailbox
    sw t1, :Mail.Magic(t0)
    addiu t1, zero, :Menu.Game              // the first place in Menu.Order
    sw t1, :Mail.Selected(t0)
    addiu t1, zero, :Intro.Frames
    sw t1, :Var.Intro(t0)

    setreg t0, :Rpc
    addiu t1, t0, :Rpc.Size

    InitVars.clearRpc:
        addiu t0, t0, 4
        bne t0, t1, :InitVars.clearRpc
        sw zero, -$4(t0)

    setreg t0, :Late
    setreg t1, :Late.end

    InitVars.clearLate:
        addiu t0, t0, 16
        bne t0, t1, :InitVars.clearLate
        sq zero, -$10(t0)

    call InitSound()
}


//==============================================================================
// Errors
//==============================================================================

//------------------------------------------------------------------------------
// Leaves the error number in the mailboxes and stops
//------------------------------------------------------------------------------
fnc Fail(EE a0)                                         // one of the Error numbers
{
    setreg t0, :Vars
    sw a0, :Mail.Error(t0)
    lw t1, :Var.Mailbox(t0)
    if (t1 != zero)
    {
        sw a0, :Mail.Error(t1)
    }

    setreg t0, :FailTexts
    sll t1, a0, 2
    addu t0, t0, t1
    lw a0, -$4(t0)
    call Print(a0)
    goto :Halt
}

FailTexts:
    hexcode :Text.FailGif
    hexcode :Text.FailFinish
    hexcode :Text.FailVsync

string Text.FailGif "Browser: the GIF channel does not finish\n"
string Text.FailFinish "Browser: the GS does not finish drawing\n"
string Text.FailVsync "Browser: no vertical blank\n"


//------------------------------------------------------------------------------
fnc Print(EE a0)                                        // text
{
    setreg t0, :Stdio
    while (1)
    {
        lbu t1, $0(a0)
        if (t1 == zero)
        {
            break
        }

        sb t1, $0(t0)
        addiu a0, a0, 1
    }
}

elf.entry :Browser
