/*******************************************************************************
 Browser - the keyboard on the screen, for every text that can be changed

 OpenKeyboard puts it over the open screen. It takes all buttons until it closes, and changes the
 text only when it is done:
   Cross types the key         Square deletes      Triangle is Shift
   L1, R1 move the cursor      Start is Done       Circle leaves the text as it was
 Shift counts for one character; pressed twice it stays. Its key says shift, Shift or SHIFT.

 For the name of a file Keys.Job is set after opening: the job starts when the name is done, and
 the characters that a name cannot have are grey.
 ******************************************************************************/

define Keys.Columns         10
define Keys.LastRow         4               // the row of the wide keys

define Key.Shift            0               // the wide keys
define Key.Space            1
define Key.Delete           2
define Key.Done             3

define Keys.Left            224             // of the first key, and from one to the next
define Keys.Top             190
define Keys.NextX           38
define Keys.NextY           36
define Keys.High            32

define Button.Start         $0008
define Button.L1            $0400
define Button.R1            $0800


//==============================================================================
// Text
//==============================================================================

//------------------------------------------------------------------------------
fnc OpenKeyboard(EE a0, EE a1, EE a2)                   // text, its title, most characters
{
    setreg t9, :Keys
    sw a0, :Keys.Target(t9)
    sw a1, :Keys.Title(t9)
    sw a2, :Keys.Most(t9)
    sw zero, :Keys.Shift(t9)
    sw zero, :Keys.Job(t9)
    addiu t0, zero, 1
    sw t0, :Keys.Open(t9)
    sw t0, :Keys.Row(t9)                    // the first letter
    sw zero, :Keys.Column(t9)
    setreg t1, :Keys.Text
    addiu t2, zero, :Keys.Room

    OpenKeyboard.next:                      // the cursor goes to the end
        lbu t0, $0(a0)
        beq t0, zero, :OpenKeyboard.end
        addiu t2, t2, -1

        beq t2, zero, :OpenKeyboard.end
        addiu a0, a0, 1

        sb t0, $0(t1)
        beq zero, zero, :OpenKeyboard.next
        addiu t1, t1, 1

    OpenKeyboard.end:
        sb zero, $0(t1)
        setreg t0, :Keys.Text
        subu t0, t1, t0
        sw t0, :Keys.Cursor(t9)
        call PlaySound(:Sound.Select)
}


//------------------------------------------------------------------------------
fnc CloseKeyboard(void)
{
    setreg t0, :Keys
    sw zero, :Keys.Open(t0)
}


//------------------------------------------------------------------------------
// Puts a character where the cursor is
//------------------------------------------------------------------------------
fnc TypeCharacter(EE a0) \s0                            // character
{
    s0 = a0
    call KeyAllowed(s0)
    if (v0 == zero)
    {
        call PlaySound(:Sound.Error)
        return
    }

    call TextEnd(:Keys.Text)
    setreg t9, :Keys
    setreg t0, :Keys.Text
    subu t1, v0, t0                         // t1 = length
    lw t2, :Keys.Most(t9)
    if (t1 >= t2)
    {
        call PlaySound(:Sound.Error)
        return
    }

    lw t2, :Keys.Cursor(t9)
    addu t3, t0, t2                         // t3 = place of the cursor

    TypeCharacter.next:                     // the rest goes one further, with the zero
        lbu t4, $0(v0)
        sb t4, $1(v0)
        bne v0, t3, :TypeCharacter.next
        addiu v0, v0, -1

    sb s0, $0(t3)
    addiu t2, t2, 1
    sw t2, :Keys.Cursor(t9)
    lw t0, :Keys.Shift(t9)
    if (t0 == 1)
    {
        sw zero, :Keys.Shift(t9)
    }

    call PlaySound(:Sound.Select)
}


//------------------------------------------------------------------------------
// Takes away the character before the cursor
//------------------------------------------------------------------------------
fnc DeleteCharacter(void)
{
    setreg t9, :Keys
    lw t0, :Keys.Cursor(t9)
    if (t0 == zero)
    {
        return
    }

    addiu t0, t0, -1
    sw t0, :Keys.Cursor(t9)
    setreg t1, :Keys.Text
    addu t1, t1, t0

    DeleteCharacter.next:
        lbu t2, $1(t1)
        sb t2, $0(t1)
        bne t2, zero, :DeleteCharacter.next
        addiu t1, t1, 1

    call PlaySound(:Sound.Back)
}


//------------------------------------------------------------------------------
// Gives the text back, without spaces at both ends. An empty one is not taken.
//------------------------------------------------------------------------------
fnc FinishText(void)
{
    setreg t0, :Keys.Text
    addiu t1, zero, 32

    FinishText.start:
        lbu t2, $0(t0)
        beq t2, t1, :FinishText.start
        addiu t0, t0, 1

    addiu t0, t0, -1
    if (t2 == zero)
    {
        call PlaySound(:Sound.Error)
        return
    }

    setreg t9, :Keys
    lw t3, :Keys.Target(t9)
    t4 = t3                                 // t4 = behind the last one that is no space

    FinishText.next:
        lbu t2, $0(t0)
        beq t2, zero, :FinishText.end
        addiu t0, t0, 1

        sb t2, $0(t3)
        beq t2, t1, :FinishText.next
        addiu t3, t3, 1

        beq zero, zero, :FinishText.next
        daddu t4, t3, zero

    FinishText.end:
        sb zero, $0(t4)
        sw zero, :Keys.Open(t9)
        lw t0, :Keys.Job(t9)
        if (t0 == zero)
        {
            call PlaySound(:Sound.Done)
            return
        }

        setreg t1, :Files
        addiu t2, zero, :Box.Busy
        sw t2, :Files.Box(t1)
        call StartJob(t0)
}


//------------------------------------------------------------------------------
// Returns 0 for a character that the name of a file cannot have
//------------------------------------------------------------------------------
fnc KeyAllowed(EE a0)                                   // character
{
    setreg t0, :Keys
    lw t0, :Keys.Job(t0)
    if (t0 == zero)
    {
        return 1
    }

    setreg t0, :Text.NotInNames

    KeyAllowed.next:
        lbu t1, $0(t0)
        beq t1, zero, :KeyAllowed.end
        addiu t0, t0, 1

        bne t1, a0, :KeyAllowed.next
        nop

        return 0

    KeyAllowed.end:
        return 1
}


//==============================================================================
// Buttons
//==============================================================================

//------------------------------------------------------------------------------
fnc ControlKeyboard(EE a0, EE a1) \s0,s1,s2             // pressed, held
{
    s1 = a0
    s2 = a1
    setreg s0, :Keys
    andi t0, s1, :Button.Circle
    if (t0 != zero)
    {
        call CloseKeyboard()
        call PlaySound(:Sound.Back)
        return
    }

    andi t0, s1, :Button.Start
    if (t0 != zero)
    {
        call FinishText()
        return
    }

    andi t0, s1, :Button.Square
    if (t0 != zero)
    {
        call DeleteCharacter()
        return
    }

    andi t0, s1, :Button.Triangle
    if (t0 != zero)
    {
        call PressKey(:Key.Shift)
        return
    }

    andi t0, s1, :Button.L1
    if (t0 != zero)
    {
        call MoveCursor(-1)
        return
    }

    andi t0, s1, :Button.R1
    if (t0 != zero)
    {
        call MoveCursor(1)
        return
    }

    andi t0, s1, :Button.Cross
    if (t0 != zero)
    {
        lw a0, :Keys.Row(s0)
        lw a1, :Keys.Column(s0)
        if (a0 == :Keys.LastRow)
        {
            call WideKey(a1)
            call PressKey(v0)
            return
        }

        call KeyAt(a0, a1)
        call TypeCharacter(v0)
        return
    }

    call RepeatButtons(s1, s2)
    if (v0 != zero)
    {
        call MoveKey(v0)
    }
}


//------------------------------------------------------------------------------
fnc PressKey(EE a0)                                     // one of the wide keys
{
    if (a0 == :Key.Space)
    {
        call TypeCharacter(32)
        return
    }

    if (a0 == :Key.Delete)
    {
        call DeleteCharacter()
        return
    }

    if (a0 == :Key.Done)
    {
        call FinishText()
        return
    }

    setreg t0, :Keys                        // off, for one character, on
    lw t1, :Keys.Shift(t0)
    addiu t1, t1, 1
    if (t1 == 3)
    {
        t1 = 0
    }

    sw t1, :Keys.Shift(t0)
    call PlaySound(:Sound.Move)
}


//------------------------------------------------------------------------------
fnc MoveCursor(EE a0) \s0                               // -1 or 1
{
    s0 = a0
    call TextEnd(:Keys.Text)
    setreg t0, :Keys.Text
    subu t1, v0, t0                         // t1 = length
    setreg t0, :Keys
    lw t2, :Keys.Cursor(t0)
    addu t2, t2, s0
    if (t2 < 0)
    {
        return
    }

    if (t2 <= t1)
    {
        sw t2, :Keys.Cursor(t0)
        call PlaySound(:Sound.Move)
    }
}


//------------------------------------------------------------------------------
// Goes to the key beside, above or below; behind the last one comes the first
//------------------------------------------------------------------------------
fnc MoveKey(EE a0) \s0,s1,s2                            // buttons
{
    s1 = a0
    setreg s0, :Keys
    andi t0, s1, :Button.Up
    if (t0 != zero)
    {
        lw t1, :Keys.Row(s0)
        addiu t1, t1, -1
        if (t1 < 0)
        {
            addiu t1, zero, :Keys.LastRow
        }

        sw t1, :Keys.Row(s0)
    }

    andi t0, s1, :Button.Down
    if (t0 != zero)
    {
        lw t1, :Keys.Row(s0)
        addiu t1, t1, 1
        if (t1 > :Keys.LastRow)
        {
            t1 = 0
        }

        sw t1, :Keys.Row(s0)
    }

    s2 = 0
    andi t0, s1, :Button.Left
    if (t0 != zero)
    {
        s2 = -1
    }

    andi t0, s1, :Button.Right
    if (t0 != zero)
    {
        s2 = 1
    }

    if (s2 != zero)
    {
        lw t0, :Keys.Row(s0)
        lw a0, :Keys.Column(s0)
        if (t0 == :Keys.LastRow)
        {
            call WideKey(a0)
            addu t0, v0, s2
            andi t0, t0, 3
            setreg t1, :Keys.Wide
            sll t0, t0, 4
            addu t1, t1, t0
            lw t1, $4(t1)
        }
        else
        {
            addu t1, a0, s2
            if (t1 < 0)
            {
                addiu t1, zero, 9           // Keys.Columns - 1
            }

            if (t1 >= :Keys.Columns)
            {
                t1 = 0
            }
        }

        sw t1, :Keys.Column(s0)
    }

    call PlaySound(:Sound.Move)
}


//------------------------------------------------------------------------------
fnc WideKey(EE a0)                                      // column; returns the wide key there
{
    addiu v0, zero, :Key.Done
    setreg t0, :Keys.Wide
    addiu t0, t0, 48                        // the last one

    WideKey.next:
        lw t1, $4(t0)
        if (a0 < t1)
        {
            addiu v0, v0, -1
            beq zero, zero, :WideKey.next
            addiu t0, t0, -16
        }
}


//------------------------------------------------------------------------------
fnc KeyAt(EE a0, EE a1)                                 // row, column; returns the character
{
    setreg t0, :Keys
    lw t0, :Keys.Shift(t0)
    setreg t1, :Text.Keys
    if (t0 != zero)
    {
        setreg t1, :Text.ShiftKeys
    }

    addiu t0, zero, :Keys.Columns
    mult a0, t0
    mflo t0
    addu t0, t0, a1
    addu t1, t1, t0
    lbu v0, $0(t1)
}

Keys.Wide:                                  // text, first column, left, width
    hexcode :Text.ShiftOff
    hexcode 0
    hexcode 224
    hexcode 73
    hexcode :Text.Space
    hexcode 2
    hexcode 300
    hexcode 149
    hexcode :Text.Delete
    hexcode 6
    hexcode 452
    hexcode 73
    hexcode :Text.Done
    hexcode 8
    hexcode 528
    hexcode 73

string Text.Keys "1234567890qwertyuiopasdfghjkl-zxcvbnm._/"
string Text.ShiftKeys "!@#$%^&*()QWERTYUIOPASDFGHJKL+ZXCVBNM:'?"
string Text.NotInNames "/:*?"
string Text.ShiftOff "shift"
string Text.Shift "Shift"
string Text.ShiftLock "SHIFT"
string Text.Space "Space"
string Text.Done "Done"
string Text.TypeKey "Type"


//==============================================================================
// Picture
//==============================================================================

//------------------------------------------------------------------------------
fnc DrawKeyboard(void) \s0,s1,s2,s3
{
    setreg s0, :Keys
    lw t0, :Keys.Open(s0)
    if (t0 == zero)
    {
        return
    }

    call DrawPlate(206, 110, 416, 288, $80200c05)
    call SetColor(:Color.White)
    call SetTextSize(82)
    setfpr f12, $43cf0000                   // 414
    setfpr f13, $42fe0000                   // 127
    lw a0, :Keys.Title(s0)
    call DrawTextMiddle(a0, f12, f13)
    call DrawTypedText()

    for (s1 = 0; s1 < :Keys.LastRow; s1++)
    {
        for (s2 = 0; s2 < :Keys.Columns; s2++)
        {
            call KeyAt(s1, s2)
            setreg t0, :Text.Line
            sb v0, $0(t0)
            sb zero, $1(t0)
            daddu a0, v0, zero
            call KeyAllowed(a0)
            xori s3, v0, 1
            sll s3, s3, 2                   // 4 = grey
            lw t0, :Keys.Row(s0)
            lw t1, :Keys.Column(s0)
            xor t0, t0, s1
            xor t1, t1, s2
            or t0, t0, t1
            sltiu t0, t0, 1
            or t0, t0, s3
            addiu t1, zero, :Keys.NextX
            mult s2, t1
            mflo a1
            addiu a1, a1, :Keys.Left
            call DrawKey(:Text.Line, a1, 35, s1, t0)
        }
    }

    lw a0, :Keys.Column(s0)
    call WideKey(a0)
    s2 = v0                                 // s2 = the wide key of this column
    setreg s3, :Keys.Wide
    for (s1 = 0; s1 < 4; s1++)
    {
        lw a0, $0(s3)
        lw t0, :Keys.Row(s0)
        xori t0, t0, :Keys.LastRow
        xor t1, s2, s1
        or t0, t0, t1
        sltiu t0, t0, 1
        if (s1 == :Key.Shift)
        {
            lw t1, :Keys.Shift(s0)
            if (t1 == 1)
            {
                setreg a0, :Text.Shift
            }

            if (t1 == 2)
            {
                setreg a0, :Text.ShiftLock
            }

            if (t1 != zero)
            {
                ori t0, t0, 2               // lit
            }
        }

        lw a1, $8(s3)
        lw a2, $c(s3)
        call DrawKey(a0, a1, a2, :Keys.LastRow, t0)
        addiu s3, s3, 16
    }
}


//------------------------------------------------------------------------------
// The text with its cursor, which blinks
//------------------------------------------------------------------------------
fnc DrawTypedText(void) \s0,f20
{
    call SetColor($60000000)
    call DrawRect(224, 150, 377, 28)
    call SetColor($60ff8428)
    call DrawRect(224, 177, 377, 1)
    call SetColor(:Color.White)
    call SetTextSize(82)
    call TextWidth(:Keys.Text)
    setfpr f1, $43b28000                    // 357: a long one gets smaller
    c.le.s f0, f1
    nop
    bc1t :DrawTypedText.fits
    nop

    setreg t0, :Pen
    lwc1 f2, :Pen.TextSize(t0)
    mul.s f2, f2, f1
    div.s f2, f2, f0
    swc1 f2, :Pen.TextSize(t0)

    DrawTypedText.fits:
    call DrawText(:Keys.Text, 234, 164)
    setreg s0, :Keys
    lw t0, :Keys.Blink(s0)
    addiu t0, t0, 1
    sw t0, :Keys.Blink(s0)
    andi t0, t0, 32
    if (t0 != zero)
    {
        return
    }

    lw a1, :Keys.Cursor(s0)
    setreg a0, :Keys.Text
    addu a1, a0, a1
    call PartWidth(a0, a1)
    cvt.w.s f0, f0
    mfc1 s0, f0
    call SetColor($80ffc070)
    addiu a0, s0, 235
    call DrawRect(a0, 154, 2, 20)
}


//------------------------------------------------------------------------------
fnc DrawKey(EE a0, EE a1, EE a2, EE a3, EE t0) \s0,s1,f20,f21,f22,f23
{                                                       // text, left, width, row, 1 = selected,
    s0 = a0                                 // 2 = lit, 4 = grey
    s1 = t0
    mtc1 a1, f20
    cvt.s.w f20, f20
    mtc1 a2, f22
    cvt.s.w f22, f22
    addiu t1, zero, :Keys.NextY
    mult a3, t1
    mflo t1
    addiu t1, t1, :Keys.Top
    mtc1 t1, f21
    cvt.s.w f21, f21
    addiu t1, zero, :Keys.High
    mtc1 t1, f23
    cvt.s.w f23, f23
    setreg a0, $60502810
    setreg a1, $60381a08
    andi t0, s1, 2
    if (t0 != zero)
    {
        setreg a0, $80a05020
        setreg a1, $80703010
    }

    andi t0, s1, 1
    if (t0 != zero)
    {
        setreg a0, $80ff7828
        setreg a1, $80c04810
    }

    call DrawShade(a0, a1, f20, f21, f22, f23)
    setreg a0, :Color.White
    andi t0, s1, 4
    if (t0 != zero)
    {
        setreg a0, :Color.Grey
    }

    call SetColor(a0)
    call SetTextSize(74)
    setfpr f0, :Float.Half
    mul.s f12, f22, f0
    add.s f12, f12, f20
    mul.s f13, f23, f0
    add.s f13, f13, f21
    call DrawTextMiddle(s0, f12, f13)
}
