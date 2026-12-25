/*******************************************************************************
 Browser - the menu: what the buttons do and what a frame shows
 ******************************************************************************/


//==============================================================================
// Buttons
//==============================================================================

//------------------------------------------------------------------------------
// Takes the held buttons once a frame. A movement ends first; buttons pressed meanwhile are
// lost.
//------------------------------------------------------------------------------
fnc UpdateMenu(EE a0) \s0,s1                            // held buttons
{
    setreg s0, :Vars
    lw t0, :Var.Held(s0)
    sw a0, :Var.Held(s0)
    xor t0, t0, a0
    and s1, t0, a0                          // pressed since the last frame

    lw t1, :Var.Act(s0)
    if (t1 != :Act.Menu)
    {
        lw t2, :Var.ActFrame(s0)
        if (t1 != :Act.Back)                // Power.cds has the screen
        {
            return
        }

        if (t2 < :Back.Items)
        {
            return
        }
    }

    lw t0, :Var.Intro(s0)
    if (t0 != zero)
    {
        addiu t0, t0, -1
        sw t0, :Var.Intro(s0)
        return
    }

    lw t0, :Var.Step(s0)
    if (t0 != zero)
    {
        call MoveOn()
        return
    }

    lw t0, :Var.Stage(s0)
    if (t0 != zero)
    {
        lw a1, :Var.Held(s0)
        call ControlScreen(s1, a1)
        return
    }

    lw t0, :Var.View(s0)
    if (t0 != zero)                         // the wheel comes back
    {
        return
    }

    andi t0, s1, :Button.Circle
    if (t0 != zero)
    {
        lw t1, :Var.Panel(s0)
        sw zero, :Var.Panel(s0)
        if (t1 != zero)
        {
            call PlaySound(:Sound.Back)
        }

        return
    }

    lw t0, :Var.Panel(s0)
    if (t0 != zero)                         // an open panel only takes Circle
    {
        return
    }

    lw a0, :Mail.Selected(s0)
    call ItemEnabled(a0)
    if (v0 == zero)                         // the last card was taken out
    {
        call StartMove(1)
        return
    }

    andi t0, s1, :Button.Up
    if (t0 != zero)
    {
        call StartMove(-1)
        return
    }

    andi t0, s1, :Button.Down
    if (t0 != zero)
    {
        call StartMove(1)
        return
    }

    andi t0, s1, :Button.Square
    if (t0 != zero)
    {
        call OpenInfo()
        return
    }

    andi t0, s1, :Button.Cross
    if (t0 != zero)
    {
        call SelectItem()
    }
}


//------------------------------------------------------------------------------
// Goes to the next item that can be selected. The highlight moves as far as there are rows;
// the wheel turns for the rest.
//------------------------------------------------------------------------------
fnc StartMove(EE a0) \s0,s1,s2                          // -1 = up, 1 = down
{
    s1 = a0                                 // the direction
    s2 = a0                                 // how far
    setreg s0, :Vars

    StartMove.next:
        lw t0, :Var.First(s0)
        lw t1, :Var.Row(s0)
        addu a0, t0, t1
        addu a0, a0, s2
        call ItemAt(a0)
        call ItemEnabled(v0)
        bne v0, zero, :StartMove.found      // Game Disc always can be
        nop

        beq zero, zero, :StartMove.next
        addu s2, s2, s1

    StartMove.found:
    call PlaySound(:Sound.Move)
    lw t0, :Var.Row(s0)
    addu t1, t0, s2                         // the new row
    if (t1 < 0)
    {
        t1 = 0
    }

    if (t1 > :Menu.LastRow)
    {
        addiu t1, zero, :Menu.LastRow
    }

    subu t1, t1, t0
    sw t1, :Var.MoveRow(s0)
    subu t1, s2, t1
    sw t1, :Var.MoveTurn(s0)
    addiu t0, zero, 1
    sw t0, :Var.Step(s0)
}


//------------------------------------------------------------------------------
// Returns 0 for Memory Card and Net Config if there is no card for them, and for System Settings
// without a drive, whose controller has them. A boot ROM decides for itself, but then the
// drive and the cards are not the browser's, so there are no files.
//------------------------------------------------------------------------------
fnc ItemEnabled(EE a0)                                  // item
{
    setreg t0, :Vars
    lw t0, :Var.Mailbox(t0)
    if (a0 == :Menu.MemoryCard)
    {
        if (t0 == zero)
        {
            call CardsIn()
            return v0
        }
    }

    if (a0 == :Menu.Settings)
    {
        if (t0 == zero)
        {
            call DriveReady()
            return v0
        }
    }

    if (a0 == :Menu.Net)                    // needs a card, and the iLink ID
    {
        if (t0 != zero)
        {
            return 0
        }

        call NetReady()
        if (v0 != zero)
        {
            call DriveReady()
        }

        return v0
    }

    if (a0 == :Menu.Files)                  // needs the IOP, and something that has files
    {
        if (t0 != zero)
        {
            return 0
        }

        call FirstMedium()
        slt v0, v0, zero
        xori v0, v0, 1
        return v0
    }

    return 1
}


//------------------------------------------------------------------------------
fnc WrapPlace(EE a0)                                    // place in Menu.Order, from -6 on
{
    daddu v0, a0, zero
    if (v0 < 0)
    {
        addiu v0, v0, :Menu.Count
    }

    while (v0 >= :Menu.Count)
    {
        addiu v0, v0, -6                    // Menu.Count
    }
}


//------------------------------------------------------------------------------
fnc ItemAt(EE a0)                                       // the same; returns the item
{
    call WrapPlace(a0)
    setreg t0, :Menu.Order
    sll t1, v0, 2
    addu t0, t0, t1
    lw v0, $0(t0)
}


//------------------------------------------------------------------------------
// The next step of a movement; the last one changes the selected item
//------------------------------------------------------------------------------
fnc MoveOn(void) \s0
{
    setreg s0, :Vars
    lw t0, :Var.Step(s0)
    addiu t0, t0, 1
    if (t0 != :Wheel.Steps)
    {
        sw t0, :Var.Step(s0)
        return
    }

    sw zero, :Var.Step(s0)
    lw t0, :Var.Row(s0)
    lw t1, :Var.MoveRow(s0)
    addu t0, t0, t1
    sw t0, :Var.Row(s0)
    lw t0, :Var.First(s0)
    lw t1, :Var.MoveTurn(s0)
    addu a0, t0, t1
    call WrapPlace(a0)
    sw v0, :Var.First(s0)

    lw t0, :Var.Row(s0)
    addu a0, v0, t0
    call ItemAt(a0)
    sw v0, :Mail.Selected(s0)
    lw t1, :Var.Mailbox(s0)
    if (t1 != zero)
    {
        sw v0, :Mail.Selected(t1)
    }
}


//------------------------------------------------------------------------------
// Every item but Info, Files and Net is a request to the boot ROM if there is one, and a panel says
// so. Without a boot ROM, Game Disc starts the game, and the others have screens of their own.
//------------------------------------------------------------------------------
fnc SelectItem(void)
{
    setreg t9, :Vars
    lw t0, :Mail.Selected(t9)
    lw t1, :Var.Mailbox(t9)
    if (t0 == :Menu.Game)
    {
        if (t1 == zero)
        {
            call GameReady()
            if (v0 == zero)
            {
                call PlaySound(:Sound.Error)
                return
            }

            call OpenStage(:Stage.Start)
            return
        }
    }

    call PlaySound(:Sound.Select)

    addiu t1, t0, 1
    sw t1, :Var.Panel(t9)
    if (t0 == :Menu.Info)
    {
        call OpenSheet(:Stage.Info)
        return
    }

    if (t0 == :Menu.Net)
    {
        call OpenNet()
        return
    }

    if (t0 == :Menu.Files)
    {
        sw zero, :Var.Medium(t9)            // CheckMedium finds one that can be opened
        call SetBox(:Box.None)
        call OpenStage(:Stage.Media)
        return
    }

    lw t2, :Var.Mailbox(t9)
    if (t2 != zero)
    {
        sw t0, :Mail.Selected(t2)
        daddu a0, t0, zero
        call SendRequest(a0)
        return
    }

    sw t1, :Mail.Request(t9)
    if (t0 == :Menu.MemoryCard)
    {
        call OpenStage(:Stage.Cards)
        return
    }

    call OpenSheet(:Stage.Settings)
}


//------------------------------------------------------------------------------
// Tells the boot ROM what was picked, and shows that
//------------------------------------------------------------------------------
fnc SendRequest(EE a0)                                  // one of the Menu numbers
{
    setreg t9, :Vars
    lw t2, :Var.Mailbox(t9)
    addiu t1, a0, 1
    sw t1, :Mail.Request(t9)
    sw t1, :Mail.Request(t2)
    addiu t1, t1, :Panel.Accepted
    sw t1, :Var.Panel(t9)
}


//------------------------------------------------------------------------------
// Square on Game Disc: what is in the drive
//------------------------------------------------------------------------------
fnc OpenInfo(void)
{
    call InfoReady()
    if (v0 == zero)
    {
        return
    }

    call PlaySound(:Sound.Select)
    setreg t9, :Vars
    lw t0, :Var.Mailbox(t9)
    if (t0 != zero)
    {
        call SendRequest(:Menu.Disc)
        return
    }

    addiu t0, zero, 1                       // Menu.Disc + 1
    sw t0, :Var.Panel(t9)
}


//------------------------------------------------------------------------------
// Returns 1 if Square does something: on Game Disc, with a drive or a boot ROM
//------------------------------------------------------------------------------
fnc InfoReady(void)
{
    setreg t0, :Vars
    lw t1, :Mail.Selected(t0)
    if (t1 != :Menu.Game)
    {
        return 0
    }

    lw t1, :Var.Mailbox(t0)
    if (t1 != zero)
    {
        return 1
    }

    call DriveReady()
}


//==============================================================================
// Frame
//==============================================================================

//------------------------------------------------------------------------------
// Draws from back to front. The GS signals FINISH after the last part.
//------------------------------------------------------------------------------
fnc DrawFrame(void) \s0
{
    setreg s0, :Vars
    call UpdateIcons()
    lw a0, :Var.Buffer(s0)
    call SelectBuffer(a0)

    call UpdateOrb()
    lw t0, :Var.Act(s0)
    if (t0 != :Act.Menu)
    {
        call DrawPowerScene()
        goto :DrawFrame.end
    }

    call DrawPicture(:Assets.Screen, :Screen.Background)
    call DrawFloorLights()
    call DrawReflection()
    call DrawPicture(:Assets.Screen, :Screen.Logo)

    call DrawMenu()
    call DrawThings()
    lw t0, :Var.Dark(s0)
    if (t0 == zero)                         // else DrawCollapse does it
    {
        call DrawOrb(:Float.1)
    }

    call DrawMenuStrikes()
    call DrawThingStrikes()
    call DrawOrbLight()
    call DrawTitle()
    call DrawSavesText()
    call DrawBox()
    call DrawNetBox()
    call DrawKeyboard()
    call DrawFooter()

    lw t0, :Var.Panel(s0)
    lw t1, :Var.Stage(s0)
    if (t0 != zero)
    {
        if (t1 == zero)
        {
            addiu a0, t0, -1
            call DrawPanel(a0)
        }
    }

    lw t0, :Var.Dark(s0)
    if (t0 != zero)
    {
        sll a0, t0, 2                       // alpha: 4 a frame
        call Darken(a0)
        lw a0, :Var.Dark(s0)
        call DrawCollapse(a0)
    }

    DrawFrame.end:
        call FlushDraw()
        call SendGif(:Packet.Finish, 2)
}


//------------------------------------------------------------------------------
// The wheel, where its movements have it
//------------------------------------------------------------------------------
fnc DrawMenu(void) \s0,f20,f21,f22
{
    setreg s0, :Vars
    lw a0, :Var.View(s0)
    if (a0 >= :View.Wheel)
    {
        return
    }

    lw a0, :Var.Step(s0)
    call Progress(a0, 0, :Wheel.Steps)
    mov.s f12, f0
    call Smooth(f12)
    lwc1 f20, :Var.Row(s0)
    cvt.s.w f20, f20
    lwc1 f1, :Var.MoveRow(s0)
    cvt.s.w f1, f1
    mul.s f1, f1, f0
    add.s f20, f20, f1                      // f20 = row of the highlight
    lwc1 f1, :Var.MoveTurn(s0)
    cvt.s.w f1, f1
    mul.s f1, f1, f0
    neg.s f21, f1                           // f21 = rows turned

    lw a0, :Var.Intro(s0)                   // the items come up from below the wheel
    call Progress(a0, 0, :Intro.Frames)
    mul.s f1, f0, f0
    setfpr f2, $40b33333                    // 5.6
    mul.s f22, f1, f2                       // f22 = rows left to rise
    lw a0, :Var.First(s0)
    call DrawWheel(a0, f20, f21, f22)
}


//------------------------------------------------------------------------------
// Puts the finished frame on the screen; the next one goes into the other buffer
//------------------------------------------------------------------------------
fnc ShowFrame(void) \s0
{
    setreg s0, :Vars
    lw a0, :Var.Buffer(s0)
    call ShowBuffer(a0)

    lw t0, :Var.Buffer(s0)
    xori t0, t0, 1
    sw t0, :Var.Buffer(s0)
}


//==============================================================================
// Items
//==============================================================================

Menu.Order:                                 // from top to bottom; the numbers belong to the mailbox
    hexcode :Menu.Game
    hexcode :Menu.MemoryCard
    hexcode :Menu.Files
    hexcode :Menu.Net
    hexcode :Menu.Settings
    hexcode :Menu.Info

Menu.Names:
    hexcode :Text.Game                      // the info about it
    hexcode :Text.Game
    hexcode :Text.MemoryCard
    hexcode :Text.Settings
    hexcode :Text.Info
    hexcode :Text.Files
    hexcode :Text.Net

string Text.Game "Game Disc"
string Text.MemoryCard "Memory Card"
string Text.Settings "System Settings"
string Text.Info "BIOS Info"
string Text.Files "Files & Storage"
