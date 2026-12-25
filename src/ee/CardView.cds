/*******************************************************************************
 Browser - the screens that take the place of the menu, and the memory cards on them

 Memory Card shows the cards; Cross opens one and shows its saves (Saves.cds). Files & Storage
 shows the media, then the cards or a list of files (Files.cds). Circle goes back one screen.
 Without any card the menu does not open Memory Card. Things.cds moves everything, and
 Card.cds reads the cards.
 ******************************************************************************/

define Glow.Icon            6               // the soft light in the icon texture

define Color.CardText       $80807a70

define Screen.Middle        $43d10000       // 418: of the part beside the orb


//==============================================================================
// Buttons
//==============================================================================

//------------------------------------------------------------------------------
fnc ControlScreen(EE a0, EE a1) \s0,s1,s2               // pressed, held
{
    s1 = a0
    s2 = a1
    setreg s0, :Vars
    lw t0, :Var.Stage(s0)
    if (t0 == :Stage.Start)
    {
        return
    }

    setreg t1, :Keys
    lw t1, :Keys.Open(t1)
    if (t1 != zero)
    {
        call ControlKeyboard(s1, s2)
        return
    }

    if (t0 == :Stage.List)                  // Circle also closes what lies over the list
    {
        call ControlList(s1, s2)
        return
    }

    if (t0 == :Stage.Media)                 // or over the media
    {
        setreg t1, :Files
        lw t1, :Files.Box(t1)
        if (t1 != zero)
        {
            call ControlBox(s1)
            return
        }
    }

    if (t0 == :Stage.Saves)                 // or over the saves
    {
        setreg t1, :Files
        lw t1, :Files.Box(t1)
        if (t1 != zero)
        {
            call ControlBox(s1)
            return
        }
    }

    if (t0 == :Stage.Settings)              // or the fields of a line
    {
        call ControlSettings(s1, s2)
        return
    }

    if (t0 >= :Stage.Net)                   // or a box or the form
    {
        call ControlNet(s1, s2)
        return
    }

    andi t1, s1, :Button.Circle
    if (t1 != zero)
    {
        setreg t1, :ControlScreen.back
        sll t0, t0, 2
        addu t1, t1, t0
        lw t1, $0(t1)
        call OpenStage(t1)
        return
    }

    lw t1, :Var.View(s0)                    // the menu is not gone yet
    if (t1 != :View.Wheel)
    {
        return
    }

    if (t0 == :Stage.Saves)
    {
        call ControlSaves(s1, s2)
        return
    }

    if (t0 == :Stage.Media)
    {
        call ControlMedia(s1)
        return
    }

    if (t0 != :Stage.Info)
    {
        call ControlCards(s1)
    }
}

ControlScreen.back:                         // in the order of the Stage numbers
    hexcode :Stage.Menu
    hexcode :Stage.Menu
    hexcode :Stage.Cards
    hexcode :Stage.Menu
    hexcode 0                               // these take Circle themselves
    hexcode 0
    hexcode 0
    hexcode :Stage.Menu


//------------------------------------------------------------------------------
fnc OpenStage(EE a0)                                    // one of the Stage numbers
{
    setreg t9, :Vars
    sw a0, :Var.Stage(t9)
    if (a0 == zero)
    {
        sw zero, :Var.Panel(t9)
    }

    setreg t9, :Sound                       // each row of things starts with the lowest pitch
    addiu t9, t9, :Sound.Turns
    sw zero, $0(t9)
    sw zero, $4(t9)
    if (a0 == :Stage.Start)
    {
        call PlaySound(:Sound.Start)
    }
}


//------------------------------------------------------------------------------
fnc ControlCards(EE a0) \s0,s1,s2                       // pressed
{
    s1 = a0
    setreg s0, :Card
    lw s2, :Card.Pick(s0)
    call CardsIn()
    if (v0 == 3)                            // both: Left or Up, Right or Down
    {
        andi t0, s1, $0090
        if (t0 != zero)
        {
            sw zero, :Card.Pick(s0)
        }

        addiu t1, zero, 1
        andi t0, s1, $0060
        if (t0 != zero)
        {
            sw t1, :Card.Pick(s0)
        }
    }

    lw t0, :Card.Pick(s0)
    if (t0 != s2)
    {
        call PlaySound(:Sound.Move)
    }

    andi t0, s1, :Button.Cross
    if (t0 == zero)
    {
        return
    }

    call PickedSlot()
    lw t0, :Slot.State(v0)
    if (t0 != :Slot.Ready)
    {
        return
    }

    call OpenSaves()
}


//------------------------------------------------------------------------------
// Returns the variables of the selected slot
//------------------------------------------------------------------------------
fnc PickedSlot(void)
{
    setreg t0, :Card
    lw t1, :Card.Pick(t0)
    sll t1, t1, 4
    addu v0, t0, t1
    addiu v0, v0, :Card.Slots
}


//------------------------------------------------------------------------------
// Runs once a frame. Cards come and go: selects one that is there, and leaves a screen that
// has lost its card.
//------------------------------------------------------------------------------
fnc CheckScreens(void) \s0,s1
{
    setreg s0, :Vars
    call PickedSlot()                       // look before the other card is picked instead
    lw t1, :Slot.State(v0)
    lw t0, :Var.Stage(s0)
    if (t0 == :Stage.Saves)
    {
        if (t1 >= :Slot.Empty)
        {
            call OpenStage(:Stage.Cards)
        }
    }

    call CardsIn()
    s1 = v0
    setreg t0, :Card
    if (s1 == 1)
    {
        sw zero, :Card.Pick(t0)
    }

    if (s1 == 2)
    {
        addiu t1, zero, 1
        sw t1, :Card.Pick(t0)
    }

    lw t0, :Var.Stage(s0)
    if (t0 == :Stage.Media)
    {
        call CheckOptions()
    }

    call CheckMedium()
    lw t0, :Var.Stage(s0)
    if (t0 == :Stage.Saves)
    {
        call CheckSaves()
    }

    lw t0, :Var.Stage(s0)
    if (t0 == :Stage.List)
    {
        call CheckList()
    }

    lw t0, :Var.Stage(s0)
    if (t0 >= :Stage.Net)
    {
        call CheckNet()
    }

    if (s1 == zero)
    {
        lw t0, :Var.Stage(s0)
        if (t0 == :Stage.Cards)
        {
            call OpenStage(:Stage.Menu)
        }
    }
}


//==============================================================================
// Pictures
//==============================================================================

//------------------------------------------------------------------------------
// The title of the screen; it comes and goes with its first thing
//------------------------------------------------------------------------------
fnc DrawTitle(void) \s0
{
    setreg t0, :Things                      // media
    lw t1, :Thing.Out(t0)
    setreg s0, :Text.Files
    if (t1 == zero)
    {
        lw t1, $180(t0)                     // cards
        lw t2, $1c0(t0)
        if (t1 < t2)
        {
            t1 = t2
        }

        setreg s0, :Text.MemoryCard
    }

    if (t1 == zero)
    {
        return
    }

    call Progress(t1, 4, 10)
    mfc1 a0, f0
    call SetFade(a0)
    call SetColor(:Color.White)
    call SetTextSize(100)
    setfpr f12, :Screen.Middle
    setfpr f13, $42f40000                   // 122
    call DrawTextMiddle(s0, f12, f13)
    call SetFade(:Float.1)
}


//------------------------------------------------------------------------------
// The cards beside each other, or the only one in the middle
//------------------------------------------------------------------------------
fnc PlaceCards(void) \s0,s1,f20
{
    call CardsIn()
    s1 = v0
    for (s0 = 0; s0 < 2; s0++)
    {
        addiu t0, s0, 1
        and t0, t0, s1
        if (t0 != zero)
        {
            setfpr f12, :Screen.Middle
            if (s1 == 3)
            {
                setfpr f0, $42bc0000        // 94
                if (s0 == zero)
                {
                    neg.s f0, f0
                }

                add.s f12, f12, f0
            }

            setfpr f13, $43600000           // 224
            setfpr f14, $3f6147ae           // 0.88
            setfpr f15, $3f000000           // 0.5
            setreg t0, :Card
            lw t0, :Card.Pick(t0)
            if (t0 == s0)
            {
                setfpr f14, $3f8ccccd       // 1.1
                setfpr f15, :Float.1
            }

            addiu a0, s0, :Thing.Cards
            call PlaceThing(a0, f12, f13, f14, f15)
        }
    }
}


//------------------------------------------------------------------------------
// Light behind a thing that is selected
//------------------------------------------------------------------------------
fnc DrawThingGlow(EE a0, EE a1) \s0,f20                 // thing, size (float)
{
    s0 = a0
    mtc1 a1, f20
    lwc1 f0, :Thing.Light(s0)               // from 0.6 on
    setfpr f1, $3f19999a                    // 0.6
    sub.s f0, f0, f1
    setfpr f1, $40200000                    // 2.5
    mul.s f0, f0, f1
    mtc1 zero, f1
    max.s f0, f0, f1
    mfc1 a0, f0
    call SetFade(a0)
    call SetBlend(:Blend.Add)
    call SetColor($58ff9040)
    call ThingPlace(s0)
    mul.s f14, f20, f2
    mov.s f12, f0
    mov.s f13, f1
    call DrawIcon(:Glow.Icon, f12, f13, f14)
    call SetBlend(:Blend.Mix)
    call SetFade(:Float.1)
}


//------------------------------------------------------------------------------
// A card with its number, state and free space
//------------------------------------------------------------------------------
fnc DrawSlot(EE a0, EE a1) \s0,s1,s2,f20,f21,f22        // thing, its number
{
    s0 = a0
    addiu s1, a1, -6                        // s1 = slot
    setreg a1, $43870000                    // 270
    call DrawThingGlow(s0, a1)
    call ThingModel(s0)
    call DrawModel(:Model.Card)
    call FadeThingText(s0)
    if (v0 == zero)
    {
        return
    }

    call ThingPlace(s0)
    mov.s f20, f0
    mov.s f21, f1
    mov.s f22, f2
    call DrawSlotNumber(s1, f22)


    //---------------------------------------------------------------- below the card
    setreg t0, :Card
    sll t1, s1, 4
    addu s2, t0, t1
    addiu s2, s2, :Card.Slots               // s2 = variables of the slot
    lw t0, :Slot.State(s2)
    if (t0 == :Slot.Empty)                  // it was taken out
    {
        return
    }

    setfpr f0, $42b00000                    // 88
    add.s f21, f21, f0
    call SetTextSize(84)
    setreg t0, :Slot.Names
    sll t1, s1, 2
    addu t0, t0, t1
    lw a0, $0(t0)
    call DrawTextMiddle(a0, f20, f21)

    call SetColor(:Color.CardText)
    call SetTextSize(66)
    call SlotText(s2)
    setfpr f0, $41b00000                    // 22
    add.s f21, f21, f0
    call DrawTextMiddle(v0, f20, f21)
    lw t0, :Slot.State(s2)
    if (t0 == :Slot.Ready)
    {
        call CountText(s2)
        setfpr f0, $41980000                // 19
        add.s f21, f21, f0
        call DrawTextMiddle(v0, f20, f21)
    }
}


//------------------------------------------------------------------------------
// In the window of the card that was drawn last
//------------------------------------------------------------------------------
fnc DrawSlotNumber(EE a0, COP1 f12) \s0                 // slot, scale
{
    s0 = a0
    setreg t0, :Pen
    setfpr f0, $3fd9999a                    // 1.7
    mul.s f0, f0, f12
    swc1 f0, :Pen.TextSize(t0)
    call SetColor(:Color.White)
    mtc1 zero, f12
    setfpr f13, $40c00000                   // 6
    setfpr f14, $41000000                   // 8
    call ModelPoint(f12, f13, f14)
    mov.s f12, f0
    mov.s f13, f1
    setreg t0, :Slot.Numbers
    sll t1, s0, 2
    addu t0, t0, t1
    lw a0, $0(t0)
    call DrawTextMiddle(a0, f12, f13)
}

Slot.Numbers:
    hexcode :Text.Number1
    hexcode :Text.Number2

Slot.Names:
    hexcode :Text.Slot1
    hexcode :Text.Slot2

string Text.Number1 "1"
string Text.Number2 "2"
string Text.Slot1 "Slot 1"
string Text.Slot2 "Slot 2"


//------------------------------------------------------------------------------
// Returns what is known of a slot, as text
//------------------------------------------------------------------------------
fnc SlotText(EE a0)                                     // its variables
{
    lw t0, :Slot.State(a0)
    if (t0 == :Slot.Ready)
    {
        lw a1, :Slot.Free(a0)
        call AddNumber(:Card.Line, a1)
        call AddText(v0, :Text.Free)
        setreg v0, :Card.Line
        return v0
    }

    if (t0 == :Slot.Unformatted)
    {
        call SetColor(:Color.Red)
        return :Text.Unformatted
    }

    setreg t1, :Slot.Texts
    sll t0, t0, 2
    addu t0, t0, t1
    lw v0, $0(t0)
}


//------------------------------------------------------------------------------
// Returns "1 save", "12 saves"
//------------------------------------------------------------------------------
fnc CountText(EE a0) \s0                                // variables of a slot
{
    lw s0, :Slot.Count(a0)
    call AddNumber(:Card.Line, s0)
    setreg a1, :Text.Saves
    if (s0 == 1)
    {
        setreg a1, :Text.Save
    }

    call AddText(v0, a1)
    setreg v0, :Card.Line
}

Slot.Texts:                                 // in the order of the Slot states
    hexcode :Text.Checking
    hexcode 0
    hexcode 0
    hexcode :Text.Unformatted
    hexcode :Text.Ps1Card
    hexcode :Text.Unreadable

string Text.Free " KB free"
string Text.Save " save"
string Text.Saves " saves"
string Text.Unformatted "Not Formatted"
string Text.Ps1Card "PlayStation card"
