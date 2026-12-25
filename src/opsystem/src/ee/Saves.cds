/*******************************************************************************
 Browser - the game saves of a memory card

 The orb throws out the icon of each save as soon as it is read, two rows of four. The place
 of a save is its number mod 8, so a row that stays on the screen keeps its icons when the
 others change. Icon.cds reads and draws the icons.
 ******************************************************************************/

define Saves.Columns        4
define Saves.Places         8

define Hold.Wait            20              // frames until a held button repeats
define Hold.Every           4


//==============================================================================
// Buttons
//==============================================================================

//------------------------------------------------------------------------------
fnc OpenSaves(void)
{
    setreg t0, :Work
    lw t0, :Work.Job(t0)
    if (t0 != zero)                         // still busy with a card
    {
        return
    }

    setreg t0, :Files
    sw zero, :Files.Box(t0)
    call ResetIcons()
    setreg t0, :Card
    sw zero, :Card.Top(t0)
    sw zero, :Card.Save(t0)
    call OpenStage(:Stage.Saves)
}


//------------------------------------------------------------------------------
fnc ControlSaves(EE a0, EE a1) \s0,s1                   // pressed, held
{
    andi t0, a0, :Button.Cross
    if (t0 != zero)
    {
        call OpenSaveBox()
        return
    }

    call RepeatButtons(a0, a1)
    s1 = v0
    setreg s0, :Card
    call PickedSlot()
    lw t9, :Slot.Count(v0)
    lw t0, :Card.Save(s0)
    daddu t1, t0, zero
    andi t2, s1, :Button.Right
    if (t2 != zero)
    {
        addiu t1, t0, 1
    }

    andi t2, s1, :Button.Left
    if (t2 != zero)
    {
        addiu t1, t0, -1
    }

    andi t2, s1, :Button.Up
    if (t2 != zero)
    {
        addiu t1, t0, -4                    // Saves.Columns
    }

    andi t2, s1, :Button.Down
    if (t2 != zero)
    {
        addiu t1, t0, 4
        srl t3, t1, 2                       // a short last row: its last save
        addiu t4, t9, -1
        srl t5, t4, 2
        if (t1 >= t9)
        {
            if (t3 == t5)
            {
                t1 = t4
            }
        }
    }

    if (t1 < 0)
    {
        return
    }

    if (t1 < t9)
    {
        sw t1, :Card.Save(s0)
        if (t1 != t0)
        {
            call PlaySound(:Sound.Move)
        }
    }
}


//------------------------------------------------------------------------------
// Returns the direction buttons that count in this frame: a held one repeats
//------------------------------------------------------------------------------
fnc RepeatButtons(EE a0, EE a1)                         // pressed, held
{
    setreg t9, :Card
    andi v0, a0, $00f0
    andi a1, a1, $00f0
    if (v0 != zero)
    {
        sw zero, :Card.Hold(t9)
        return
    }

    if (a1 == zero)
    {
        sw zero, :Card.Hold(t9)
        return
    }

    lw t0, :Card.Hold(t9)
    addiu t0, t0, 1
    if (t0 >= :Hold.Wait)
    {
        addiu t0, t0, -4                    // Hold.Every
        v0 = a1
    }

    sw t0, :Card.Hold(t9)
}


//------------------------------------------------------------------------------
// Runs once a frame while the saves are open: the list may have changed, and the selected
// save must be on the screen
//------------------------------------------------------------------------------
fnc CheckSaves(void) \s0,s1
{
    setreg s0, :Card
    call PickedSlot()
    s1 = v0
    lw t0, :Slot.State(s1)
    if (t0 != :Slot.Ready)                  // another card, or its list is not here yet
    {
        setreg t0, :Files
        lw t1, :Files.Box(t0)
        if (t1 != :Box.Busy)                // the question was about a save that may be gone
        {
            if (t1 != :Box.Message)
            {
                sw zero, :Files.Box(t0)
            }
        }

        call ResetIcons()
        sw zero, :Card.Save(s0)
        sw zero, :Card.Top(s0)
        return
    }

    lw t0, :Card.Save(s0)
    lw t1, :Slot.Count(s1)
    if (t0 >= t1)
    {
        addiu t0, t1, -1
        if (t0 < 0)
        {
            t0 = 0
        }

        sw t0, :Card.Save(s0)
    }

    srl t0, t0, 2                           // start of its row
    sll t0, t0, 2
    lw t1, :Card.Top(s0)
    if (t0 < t1)
    {
        sw t0, :Card.Top(s0)
    }

    addiu t0, t0, -4
    if (t0 > t1)
    {
        sw t0, :Card.Top(s0)
    }
}


//==============================================================================
// Actions
//
// A save is a folder in the first folder of its card, so the jobs of Files & Storage do the
// work. They find it as their selected entry.
//==============================================================================

//------------------------------------------------------------------------------
// Returns 1 if there is a save that can be selected
//------------------------------------------------------------------------------
fnc SaveReady(void)
{
    call PickedSlot()
    lw t0, :Slot.State(v0)
    lw v0, :Slot.Count(v0)
    if (t0 != :Slot.Ready)
    {
        return 0
    }

    sltu v0, zero, v0
}


//------------------------------------------------------------------------------
// Returns 1 if the other slot has a card to copy to
//------------------------------------------------------------------------------
fnc OtherReady(void)
{
    setreg t0, :Card
    lw t1, :Card.Pick(t0)
    xori t1, t1, 1
    sll t1, t1, 4
    addu t0, t0, t1
    lw t0, $20(t0)                          // Slot.State
    xori v0, t0, :Slot.Ready
    sltiu v0, v0, 1
}


//------------------------------------------------------------------------------
// Returns the title of the selected save, or the name of its folder
//------------------------------------------------------------------------------
fnc SaveName(void) \s0
{
    setreg s0, :Card
    call PickedSlot()
    lw t0, :Slot.Titles(v0)
    lw a0, :Card.Pick(s0)
    lw a1, :Card.Save(s0)
    if (a1 < t0)
    {
        call TitleAt(a0, a1)
        return
    }

    call SaveAt(a0, a1)
    addiu v0, v0, :File.Name
}


//------------------------------------------------------------------------------
fnc OpenSaveBox(void) \s0,s1
{
    setreg s0, :Files
    setreg s1, :Card
    setreg t0, :Work
    lw t0, :Work.Job(t0)
    if (t0 != zero)
    {
        return
    }

    call SaveReady()
    if (v0 == zero)
    {
        return
    }

    lw a0, :Card.Pick(s1)
    sw a0, :Files.Place(s0)
    call CardChanges(a0)
    sw v0, :Files.Changes(s0)
    sw zero, :Files.Depth(s0)
    sw zero, :Files.Top(s0)
    sw zero, :Files.Pick(s0)
    setreg t0, :Files.Path
    sb zero, $0(t0)
    lw a0, :Card.Pick(s1)
    lw a1, :Card.Save(s1)
    call SaveAt(a0, a1)
    call CopyEntry(:Files.Dots, v0)

    addiu t0, zero, :Box.Save
    sw t0, :Files.Box(s0)
    call OtherReady()
    xori v0, v0, 1                          // Copy, or else Delete
    sw v0, :Files.BoxPick(s0)
    call PlaySound(:Sound.Select)
}


//------------------------------------------------------------------------------
fnc CopyEntry(EE a0, EE a1)                             // where to, from
{
    lq t1, $00(a1)
    lq t2, $10(a1)
    lq t3, $20(a1)
    lq t4, $30(a1)
    sq t1, $00(a0)
    sq t2, $10(a0)
    sq t3, $20(a0)
    sq t4, $30(a0)
}


//------------------------------------------------------------------------------
// Circle was looked at before
//------------------------------------------------------------------------------
fnc ControlSaveBox(EE a0) \s0,s1                        // pressed
{
    s1 = a0
    setreg s0, :Files
    call OtherReady()
    if (v0 == zero)                         // the other card may be gone by now
    {
        addiu t0, zero, 1
        sw t0, :Files.BoxPick(s0)
    }

    andi t0, s1, $0050                      // Up, Down
    if (t0 != zero)
    {
        if (v0 != zero)
        {
            lw t0, :Files.BoxPick(s0)
            xori t0, t0, 1
            sw t0, :Files.BoxPick(s0)
            call PlaySound(:Sound.Move)
        }

        return
    }

    andi t0, s1, :Button.Cross
    if (t0 == zero)
    {
        return
    }

    call PlaySound(:Sound.Select)
    lw t0, :Files.BoxPick(s0)
    if (t0 != zero)
    {
        addiu t0, zero, :Box.Delete
        sw t0, :Files.Box(s0)
        sw zero, :Files.BoxPick(s0)         // Cancel
        return
    }

    addiu t0, zero, :Clip.Once
    sw t0, :Clip.State(s0)
    lw t0, :Files.Place(s0)
    sw t0, :Clip.Place(s0)
    xori t0, t0, 1
    sw t0, :Files.Place(s0)
    lw t0, :Files.Changes(s0)
    sw t0, :Clip.Changes(s0)
    setreg t0, :Clip.Path
    sb zero, $0(t0)
    call CopyEntry(:Clip.Entry, :Files.Dots)
    addiu t0, zero, :Box.Busy
    sw t0, :Files.Box(s0)
    call StartJob(:Job.Paste)
}


//==============================================================================
// Pictures
//==============================================================================

//------------------------------------------------------------------------------
fnc DrawSaveBox(void) \s0
{
    setreg s0, :Files
    call DrawPlate(324, 204, 180, 72, $80301408)
    lw t0, :Files.BoxPick(s0)
    addiu t1, zero, 28
    mult t0, t1
    mflo a1
    addiu a1, a1, 213
    call DrawChoice(325, a1, 178)

    call OtherReady()
    setreg a0, :Color.Grey
    if (v0 != zero)
    {
        setreg a0, :Color.White
    }

    call SetColor(a0)
    call SetTextSize(78)
    setreg a0, :Text.CopyTo2
    setreg t0, :Card
    lw t0, :Card.Pick(t0)
    if (t0 != zero)
    {
        setreg a0, :Text.CopyTo1
    }

    call DrawText(a0, 346, 226)
    call SetColor(:Color.White)
    call DrawText(:Text.Delete, 346, 254)
}

string Text.CopyTo1 "Copy to Slot 1"
string Text.CopyTo2 "Copy to Slot 2"


//------------------------------------------------------------------------------
// The saves on the screen whose icons are ready
//------------------------------------------------------------------------------
fnc PlaceSaves(void) \s0,s1,s2
{
    setreg s0, :Card
    for (s1 = 0; s1 < :Saves.Places; s1++)
    {
        lw t0, :Card.Top(s0)
        addu s2, t0, s1                     // number of the save
        andi a0, s2, 7
        call IconAt(a0)
        lw t0, :Icon.Save(v0)
        if (t0 == s2)
        {
            andi t0, s1, 3
            mtc1 t0, f12
            cvt.s.w f12, f12
            setfpr f0, $42ce0000            // 103
            mul.s f12, f12, f0
            setfpr f0, $43840000            // 264
            add.s f12, f12, f0
            srl t0, s1, 2
            mtc1 t0, f13
            cvt.s.w f13, f13
            setfpr f0, $42bc0000            // 94
            mul.s f13, f13, f0
            setfpr f0, $433a0000            // 186
            add.s f13, f13, f0
            setfpr f14, $3f5c28f6           // 0.86
            setfpr f15, $3f4ccccd           // 0.8
            lw t0, :Card.Save(s0)
            if (t0 == s2)
            {
                setfpr f14, $3f970a3d       // 1.18
                setfpr f15, :Float.1
            }

            andi t0, s2, 7
            addiu a0, t0, :Thing.Saves
            call PlaceThing(a0, f12, f13, f14, f15)
        }
    }
}


//------------------------------------------------------------------------------
fnc DrawSave(EE a0, EE a1) \s0,s1,f20,f21,f22           // thing, its number
{
    s0 = a0
    addiu s1, a1, -8                        // Thing.Saves
    setreg a1, $43340000                    // 180
    call DrawThingGlow(s0, a1)
    call IconAt(s1)
    lw t0, :Icon.State(v0)
    if (t0 == :Icon.Missing)
    {
        call ThingModel(s0)
        setreg t0, :Model
        lwc1 f0, :Model.Scale(t0)
        setfpr f1, $3f19999a                // 0.6
        mul.s f0, f0, f1
        swc1 f0, :Model.Scale(t0)
        call DrawModel(:Model.Save)
        return
    }

    call ThingPlace(s0)
    mov.s f20, f0
    mov.s f21, f1
    setfpr f0, $42c00000                    // 96
    mul.s f22, f2, f0
    lwc1 f0, :Thing.Light(s0)               // grey, but solid
    setfpr f1, $43000000                    // 128
    mul.s f0, f0, f1
    cvt.w.s f0, f0
    mfc1 t0, f0
    sll t1, t0, 8
    or t0, t0, t1
    sll t1, t1, 8
    or t0, t0, t1
    lui t1, $8000
    or a0, t0, t1
    call SetColor(a0)
    call BeginImages(:Texture.SaveIcons)
    setfpr f0, :Float.Half
    mul.s f0, f22, f0
    sub.s f12, f20, f0
    sub.s f13, f21, f0
    andi t0, s1, 3
    mtc1 t0, f16
    cvt.s.w f16, f16
    srl t0, s1, 2
    mtc1 t0, f17
    cvt.s.w f17, f17
    setfpr f0, $42c00000                    // 96
    mul.s f16, f16, f0
    mul.s f17, f17, f0
    setfpr f0, :Float.1                     // nothing of the icons beside it
    add.s f16, f16, f0
    add.s f17, f17, f0
    setfpr f18, $42bc0000                   // 94
    call PutImage(f12, f13, f22, f22, f16, f17, f18, f18)
}


//------------------------------------------------------------------------------
// The slot above the icons; title, date and size of the selected save below them
//------------------------------------------------------------------------------
fnc DrawSavesText(void) \s0,s1,s2,s3,f20
{
    setreg s0, :Card
    setreg t0, :Vars
    lw t0, :Var.Stage(t0)
    a1 = 0
    if (t0 == :Stage.Saves)
    {
        addiu a1, zero, 16
    }

    addiu a0, s0, :Card.Fade
    call StepTo(a0, a1)
    lw t0, :Card.Fade(s0)
    if (t0 == zero)
    {
        return
    }

    call Progress(t0, 6, 10)
    mfc1 a0, f0
    call SetFade(a0)
    call PickedSlot()
    s1 = v0                                 // s1 = variables of the slot
    setreg t0, :Slot.Names
    lw t1, :Card.Pick(s0)
    sll t1, t1, 2
    addu t0, t0, t1
    lw a1, $0(t0)
    call AddText(:Text.Line, a1)
    call AddText(v0, :Text.Gap)
    lw a1, :Slot.Free(s1)
    call AddNumber(v0, a1)
    call AddText(v0, :Text.Free)
    call SetColor(:Color.CardText)
    call SetTextSize(76)
    setfpr f12, :Screen.Middle
    setfpr f13, $42f40000                   // 122
    call DrawTextMiddle(:Text.Line, f12, f13)

    lw s2, :Slot.Count(s1)
    lw t0, :Slot.State(s1)
    if (t0 != :Slot.Ready)
    {
        setreg a0, :Text.Reading
        beq zero, zero, :DrawSavesText.message
        nop
    }

    if (s2 == zero)
    {
        setreg a0, :Text.NoSaves
        beq zero, zero, :DrawSavesText.message
        nop
    }

    call DrawSavesBar(s2)
    lw s3, :Card.Save(s0)
    lw a0, :Card.Pick(s0)
    lw t0, :Slot.Titles(s1)
    if (s3 < t0)
    {
        call TitleAt(a0, s3)
        s2 = v0
    }
    else
    {
        call SaveAt(a0, s3)
        addiu s2, v0, :File.Name
    }

    call SetColor(:Color.White)
    call SetTextSize(84)
    setfpr f12, :Screen.Middle
    setfpr f13, $43ac8000                   // 345
    setfpr f14, $43c80000                   // 400
    call DrawTextMiddleFit(s2, f12, f13, f14)

    lw a0, :Card.Pick(s0)
    call SaveAt(a0, s3)
    daddu a1, v0, zero
    call AddDate(:Text.Line, a1)
    s2 = v0
    andi a0, s3, 7
    call IconAt(a0)
    lw t0, :Icon.Save(v0)
    if (t0 == s3)
    {
        lw s1, :Icon.Size(v0)
        call AddText(s2, :Text.Gap)
        call AddNumber(v0, s1)
        call AddText(v0, :Text.Kb)
    }

    call SetColor(:Color.CardText)
    call SetTextSize(66)
    setfpr f12, :Screen.Middle
    setfpr f13, $43b78000                   // 367
    call DrawTextMiddle(:Text.Line, f12, f13)
    call SetFade(:Float.1)
    return

    DrawSavesText.message:
        setfpr f12, :Screen.Middle
        setfpr f13, $43660000               // 230
        call DrawTextMiddle(a0, f12, f13)
        call SetFade(:Float.1)
}

string Text.Gap "     "
string Text.Kb " KB"
string Text.NoSaves "No saves"


//------------------------------------------------------------------------------
// Which rows are on the screen
//------------------------------------------------------------------------------
fnc DrawSavesBar(EE a0)                                 // saves
{
    if (a0 <= :Saves.Places)
    {
        return
    }

    addiu a1, a0, 3                         // rows
    srl a1, a1, 2
    setreg t0, :Card
    lw a0, :Card.Top(t0)
    srl a0, a0, 2
    call DrawBar(a0, a1, 2, 150, 170)
}


//------------------------------------------------------------------------------
fnc DrawBar(EE a0, EE a1, EE a2, EE a3, EE t0) \s0,s1,s2,s3,s4
{                                                       // first, all, seen, top, height
    s0 = a0
    s1 = a1
    s2 = a2
    s3 = a3
    s4 = t0
    call SetColor($30ff8428)
    call DrawRect(624, s3, 3, s4)
    mult s4, s0
    mflo t0
    divu t0, s1
    mflo t0
    addu a1, s3, t0
    mult s4, s2
    mflo t0
    divu t0, s1
    mflo t0
    addiu a3, t0, 1
    s0 = a1
    s1 = a3
    call SetColor(:Color.PanelEdge)
    call DrawRect(624, s0, 3, s1)
}


//------------------------------------------------------------------------------
// Adds the date and time an entry was changed: 2004-11-02 18:30
//------------------------------------------------------------------------------
fnc AddDate(EE a0, EE a1) \s0                           // where to, entry
{
    s0 = a1
    lbu t0, $d(s0)                          // month
    addiu t0, t0, -1
    sltiu t0, t0, 12
    if (t0 == zero)                         // none
    {
        sb zero, $0(a0)
        daddu v0, a0, zero
        return
    }

    lhu a1, $e(s0)                          // year
    call AddNumber(a0, a1)
    lbu a1, $d(s0)
    call AddTwo(v0, a1, 45)                 // -
    lbu a1, $c(s0)
    call AddTwo(v0, a1, 45)
    lbu a1, $b(s0)
    call AddTwo(v0, a1, 32)
    lbu a1, $a(s0)
    call AddTwo(v0, a1, 58)                 // :
}


//------------------------------------------------------------------------------
fnc AddTwo(EE a0, EE a1, EE a2)                         // where to, 0 to 99, character before it
{
    addiu t0, zero, 10
    divu a1, t0
    mflo t1
    mfhi t2
    addiu t1, t1, 48
    addiu t2, t2, 48
    sb a2, $0(a0)
    sb t1, $1(a0)
    sb t2, $2(a0)
    sb zero, $3(a0)
    addiu v0, a0, 3
}


//------------------------------------------------------------------------------
// Like DrawTextMiddle, but a text that is too wide becomes smaller
//------------------------------------------------------------------------------
fnc DrawTextMiddleFit(EE a0, COP1 f12, COP1 f13, COP1 f14) \s0,f20,f21,f22,f23
{                                                       // text, middle, width
    s0 = a0
    mov.s f20, f12
    mov.s f21, f13
    mov.s f22, f14
    call TextWidth(a0)
    setreg t0, :Pen
    lwc1 f23, :Pen.TextSize(t0)
    c.le.s f0, f22
    nop
    bc1t :DrawTextMiddleFit.draw
    nop

    mul.s f1, f23, f22
    div.s f1, f1, f0
    swc1 f1, :Pen.TextSize(t0)

    DrawTextMiddleFit.draw:
        call DrawTextMiddle(s0, f20, f21)
        setreg t0, :Pen
        swc1 f23, :Pen.TextSize(t0)
}
