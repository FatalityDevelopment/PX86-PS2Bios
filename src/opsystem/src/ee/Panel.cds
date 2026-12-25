/*******************************************************************************
 Browser - the panel that Cross opens, and the line at the bottom of the screen
 ******************************************************************************/

define Panel.Left           200             // of the text
define Panel.Line           23              // from one line to the next

define Color.PanelBack      $70190903
define Color.PanelEdge      $80ff8428
define Color.PanelText      $80807a70


//==============================================================================
// Panel
//==============================================================================

//------------------------------------------------------------------------------
// What is in the drive (0, Menu.Disc), or that a boot ROM took a request: the number of the menu
// item plus Panel.Accepted
//------------------------------------------------------------------------------
fnc DrawPanel(EE a0) \s0,s1,s2
{
    s0 = a0
    call SetColor(:Color.PanelBack)
    call DrawRect(179, 154, 420, 176)
    call SetColor(:Color.PanelEdge)
    call DrawRect(180, 154, 418, 1)
    call DrawRect(180, 329, 418, 1)

    s1 = s0
    if (s0 >= :Panel.Accepted)
    {
        addiu s0, s0, -8                    // Panel.Accepted
    }

    call SetColor(:Color.White)
    call SetTextSize(103)
    setreg t0, :Menu.Names
    sll t1, s0, 2
    addu t0, t0, t1
    lw a0, $0(t0)
    call DrawText(a0, :Panel.Left, 178)

    call SetColor(:Color.PanelText)
    call SetTextSize(71)
    if (s1 < :Panel.Accepted)
    {
        call DrawDisc()
        return
    }

    setreg s1, :Panel.Requested             // list of lines, ended by 0
    addiu s2, zero, 209
    while (1)
    {
        lw a0, $0(s1)
        if (a0 == zero)
        {
            break
        }

        call DrawText(a0, :Panel.Left, s2)
        addiu s1, s1, 4
        addiu s2, s2, :Panel.Line
    }
}


Panel.Requested:
    hexcode :Text.Requested1
    hexcode :Text.Requested2
    hexcode :Text.Return
    hexcode 0

string Text.Requested1 "Action requested."
string Text.Requested2 "The boot ROM handles this operation."
string Text.Return "Press Circle to return."


//==============================================================================
// Footer
//==============================================================================

define Color.Credit         $80807975
define Hint.Right           $441a8000       // float 618: where the last word ends
define Hint.Middle          $43d18000       // float 419

define Hint.Cross           0               // the buttons
define Hint.Circle          1
define Hint.Square          2
define Hint.Triangle        3

//------------------------------------------------------------------------------
// Who made it, and what the buttons do now, from right to left
//------------------------------------------------------------------------------
fnc DrawFooter(void) \s0,s1,f20
{
    call SetColor(:Color.Credit)
    call SetTextSize(51)
    call DrawText(:Text.CreatedBy, 25, 415)
    call DrawText(:Text.Visit, 25, 429)

    call SetTextSize(67)
    setreg s0, :Vars
    setfpr f20, :Hint.Right
    lw s1, :Var.Stage(s0)
    if (s1 == :Stage.Start)
    {
        return
    }

    setreg t0, :Keys
    lw t0, :Keys.Open(t0)
    if (t0 != zero)
    {
        call DrawHint(:Hint.Circle, :Text.Cancel, f20)
        mov.s f12, f0
        call DrawHint(:Hint.Cross, :Text.TypeKey, f12)
        mov.s f12, f0
        call DrawHint(:Hint.Square, :Text.Delete, f12)
        mov.s f12, f0
        call DrawHint(:Hint.Triangle, :Text.Shift, f12)
        return
    }

    lw t0, :Var.Panel(s0)
    or t0, t0, s1
    if (t0 != zero)                         // nothing to go back to from the menu
    {
        setreg a1, :Text.Back
        setreg t0, :Setup
        lw t0, :Setup.Field(t0)
        if (s1 == :Stage.NetForm)
        {
            addiu t0, zero, 1
        }

        if (t0 != zero)
        {
            setreg a1, :Text.Cancel
        }

        if (s1 >= :Stage.Net)
        {
            setreg t0, :Net
            lw t0, :Net.Box(t0)
            if (t0 == :Box.Busy)            // nothing can stop it
            {
                return
            }

            if (t0 == :Box.Message)
            {
                setreg a1, :Text.Back
            }
        }

        call DrawHint(:Hint.Circle, a1, f20)
        mov.s f20, f0
        if (s1 == zero)
        {
            return
        }
    }

    lw t0, :Mail.Selected(s0)
    xori t0, t0, 1                          // Menu.Game
    or t0, t0, s1
    if (t0 == zero)
    {
        call GameReady()
        call FadeHint(v0)
        call DrawHint(:Hint.Cross, :Text.StartGame, f20)
        mov.s f20, f0
        call InfoReady()
        call FadeHint(v0)
        call DrawHint(:Hint.Square, :Text.ShowInfo, f20)
        call SetFade(:Float.1)
        return
    }

    if (s1 == :Stage.Info)
    {
        return
    }

    if (s1 >= :Stage.Net)
    {
        call NetHint()
        if (v0 != zero)
        {
            daddu a1, v0, zero
            call DrawHint(:Hint.Cross, a1, f20)
            mov.s f20, f0
        }

        if (s1 == :Stage.Net)
        {
            call NetDeleteReady()
            if (v0 != zero)
            {
                call DrawHint(:Hint.Square, :Text.Delete, f20)
            }
        }

        return
    }

    setreg a1, :Text.Select
    if (s1 == :Stage.Settings)
    {
        call SettingHint()
        a1 = v0
    }

    if (s1 == :Stage.Saves)
    {
        call SaveReady()
        if (v0 == zero)
        {
            return
        }

        setreg a1, :Text.Select
    }

    call DrawHint(:Hint.Cross, a1, f20)
    if (s1 == :Stage.Media)
    {
        mov.s f20, f0
        setreg t0, :Files
        lw t0, :Files.Box(t0)
        if (t0 != zero)                     // the options are open, or what they led to
        {
            return
        }

        call DrawHint(:Hint.Triangle, :Text.Options, f20)
        return
    }

    if (s1 == :Stage.List)
    {
        mov.s f20, f0
        call FirstAction()
        if (v0 < 0)
        {
            return
        }

        call DrawHint(:Hint.Triangle, :Text.Options, f20)
    }
}


//------------------------------------------------------------------------------
fnc SettingHint(void)                                   // returns what Cross does to the line
{
    setreg t0, :Setup
    lw t0, :Setup.Field(t0)
    if (t0 != zero)
    {
        setreg v0, :Text.Store
        return
    }

    call PickedSetting()
    lw t0, :Setting.Kind(v0)
    setreg v0, :Text.Change
    if (t0 >= :Kind.Date)
    {
        setreg v0, :Text.Edit
    }
}


//------------------------------------------------------------------------------
fnc FadeHint(EE a0)                                     // 0 = the button does nothing now
{
    if (a0 != zero)
    {
        call SetFade(:Float.1)
        return
    }

    call SetFade($3e99999a)                 // 0.3, as an item that cannot be selected
}


//------------------------------------------------------------------------------
// A button and its word. Returns where the next word to the left ends.
//------------------------------------------------------------------------------
fnc DrawHint(EE a0, EE a1, COP1 f12)                    // button, text, right end
{
    setfpr f13, :Hint.Middle
    call DrawHintAt(a0, a1, f12, f13)
}


//------------------------------------------------------------------------------
fnc DrawHintAt(EE a0, EE a1, COP1 f12, COP1 f13) \s0,s1,f20,f21,f22
{                                                       // the same, and the middle of the line
    mov.s f22, f13
    s0 = a0
    s1 = a1
    mov.s f20, f12
    call TextWidth(s1)
    sub.s f20, f20, f0                      // left end of the word
    call SetColor(:Color.White)
    mov.s f13, f22
    call DrawTextAt(s1, f20, f13)
    setfpr f0, $41600000                    // 14
    sub.s f21, f20, f0                      // middle of the button
    call BeginImages(:Texture.Icons)
    setfpr f0, $41080000                    // 8.5
    sub.s f12, f21, f0
    setfpr f13, $41100000                   // 9
    sub.s f13, f22, f13
    setfpr f14, $41880000                   // 17
    setfpr f15, $41880000                   // 17
    andi t0, s0, 1                          // two rows of two, from 448 on
    sll t0, t0, 5
    addiu t0, t0, 448
    mtc1 t0, f16
    cvt.s.w f16, f16
    srl t0, s0, 1
    sll t0, t0, 5
    mtc1 t0, f17
    cvt.s.w f17, f17
    setfpr f18, $42000000                   // 32
    setfpr f19, $42000000                   // 32
    call PutImage(f12, f13, f14, f15, f16, f17, f18, f19)
    setfpr f0, $41c00000                    // 24
    sub.s f0, f21, f0
}

string Text.CreatedBy "Created by: Gtlcpimp"
string Text.Visit "Visit github.com/FatalityDevelopment"
string Text.Select "Select"
string Text.Back "Back"
string Text.Options "Options"
string Text.Change "Change"
string Text.Edit "Edit"
string Text.Store "Save"
string Text.StartGame "Start Game"
string Text.ShowInfo "Info"
