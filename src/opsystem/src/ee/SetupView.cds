/*******************************************************************************
 Browser - the screens System Settings and BIOS Info

 Both are a sheet that comes out of the orb, as Net Config is: a line for each value. In System Settings Left and
 Right change a value, and it is stored by itself. Date, time and iLink ID have several fields:
 Cross opens them and stores them, Circle leaves them as they were.
 ******************************************************************************/

define Sheet.Settings       0
define Sheet.Info           1
define Sheet.Net            2
define Sheet.NetForm        3
define Sheet.Top            164             // middle of the first line
define Sheet.Line           20
define Sheet.Value          $43fc8000       // float 505: middle of the values

define Setting.Label        $00             // row of the table
define Setting.Kind         $04
define Setting.Byte         $08             // Kind.Choice: where it is in the settings block
define Setting.Shift        $0c
define Setting.Mask         $10
define Setting.Count        $14
define Setting.Names        $18
define Setting.Rows         12
define Setting.Region       0
define Setting.Language     1
define Setting.Zone         2
define Setting.Ilink        11

define Kind.Choice          0
define Kind.Region          1
define Kind.Zone            2
define Kind.Date            3               // from here on with fields
define Kind.Time            4
define Kind.Ilink           5

define Color.Field          $80ff8c28


//==============================================================================
// Buttons
//==============================================================================

//------------------------------------------------------------------------------
fnc OpenSheet(EE a0) \s0                                // Stage.Settings, .Info or .Net
{
    setreg s0, :Setup
    addiu t0, a0, -6                        // Stage.Settings
    sw t0, :Setup.Sheet(s0)
    sw zero, :Setup.Field(s0)
    lw t0, :Setup.Dirty(s0)
    ori t0, t0, :Dirty.Read
    sw t0, :Setup.Dirty(s0)
    sw zero, :Setup.Wait(s0)
    call OpenStage(a0)
    call SkipHidden(1)
}


//------------------------------------------------------------------------------
fnc ControlSettings(EE a0, EE a1) \s0,s1,s2             // pressed, held
{
    s1 = a0
    s2 = a1
    setreg s0, :Setup
    lw t0, :Setup.Field(s0)
    if (t0 != zero)
    {
        call ControlField(s1, s2)
        return
    }

    andi t0, s1, :Button.Circle
    if (t0 != zero)
    {
        call OpenStage(:Stage.Menu)
        return
    }

    lw t0, :Setup.State(s0)
    if (t0 == zero)                         // not read yet
    {
        return
    }

    call RepeatButtons(s1, s2)
    s2 = v0
    andi t0, s2, :Button.Up
    if (t0 != zero)
    {
        call PickSetting(-1)
        return
    }

    andi t0, s2, :Button.Down
    if (t0 != zero)
    {
        call PickSetting(1)
        return
    }

    andi t0, s2, :Button.Left
    if (t0 != zero)
    {
        call StepSetting(-1)
        return
    }

    andi t0, s2, :Button.Right
    if (t0 != zero)
    {
        call StepSetting(1)
        return
    }

    andi t0, s1, :Button.Cross
    if (t0 != zero)
    {
        call PickedSetting()
        lw t0, :Setting.Kind(v0)
        if (t0 >= :Kind.Date)
        {
            call OpenFields()
            return
        }

        call StepSetting(1)
    }
}


//------------------------------------------------------------------------------
fnc PickSetting(EE a0) \s0                              // -1 = up, 1 = down
{
    s0 = a0
    setreg t0, :Setup
    lw t1, :Setup.Pick(t0)
    addu t1, t1, a0
    sw t1, :Setup.Pick(t0)
    call SkipHidden(s0)
    call PlaySound(:Sound.Move)
}


//------------------------------------------------------------------------------
// Goes on until the selected line is there; behind the last one comes the first
//------------------------------------------------------------------------------
fnc SkipHidden(EE a0) \s0,s1                            // -1 or 1
{
    s1 = a0
    setreg s0, :Setup

    SkipHidden.next:
        lw t0, :Setup.Pick(s0)
        if (t0 < 0)
        {
            addiu t0, zero, 11              // Setting.Rows - 1
        }

        if (t0 >= :Setting.Rows)
        {
            t0 = 0
        }

        sw t0, :Setup.Pick(s0)
        call SettingShown(t0)
        bne v0, zero, :SkipHidden.end
        lw t0, :Setup.Pick(s0)

        addu t0, t0, s1
        beq zero, zero, :SkipHidden.next
        sw t0, :Setup.Pick(s0)

    SkipHidden.end:
}


//------------------------------------------------------------------------------
// Returns 0 for the region if the console has none that can be set
//------------------------------------------------------------------------------
fnc SettingShown(EE a0)                                 // row
{
    if (a0 == :Setting.Region)
    {
        call PickedRegion()
        return v0
    }

    return 1
}


//------------------------------------------------------------------------------
fnc SettingAt(EE a0)                                    // row; returns its place in the table
{
    setreg v0, :Settings
    sll t0, a0, 5
    addu v0, v0, t0
}


//------------------------------------------------------------------------------
fnc PickedSetting(void)
{
    setreg t0, :Setup
    lw a0, :Setup.Pick(t0)
    call SettingAt(a0)
}


//------------------------------------------------------------------------------
fnc StepSetting(EE a0) \s0,s1                           // -1 or 1
{
    s1 = a0
    call PickedSetting()
    s0 = v0
    lw t0, :Setting.Kind(s0)
    if (t0 >= :Kind.Date)
    {
        return
    }

    call PlaySound(:Sound.Move)
    lw t0, :Setting.Kind(s0)
    if (t0 == :Kind.Region)
    {
        call StepRegion(s1)
        return
    }

    if (t0 == :Kind.Zone)
    {
        call StepZone(s1)
        return
    }

    call ChoiceOf(s0)
    addu t0, v0, s1
    lw t1, :Setting.Count(s0)
    if (t0 < 0)
    {
        addiu t0, t1, -1
    }

    if (t0 >= t1)
    {
        t0 = 0
    }

    setreg t2, :Setup.Data
    lw t1, :Setting.Byte(s0)
    addu t2, t2, t1
    lw t3, :Setting.Shift(s0)
    lw t4, :Setting.Mask(s0)
    sllv t0, t0, t3
    sllv t4, t4, t3
    nor t4, t4, zero
    lbu t1, $0(t2)
    and t1, t1, t4
    or t1, t1, t0
    sb t1, $0(t2)
    call BlockChanged()
}


//------------------------------------------------------------------------------
fnc ChoiceOf(EE a0)                                     // place in the table; returns the number
{
    setreg t0, :Setup.Data
    lw t1, :Setting.Byte(a0)
    addu t0, t0, t1
    lbu v0, $0(t0)
    lw t1, :Setting.Shift(a0)
    srlv v0, v0, t1
    lw t1, :Setting.Mask(a0)
    and v0, v0, t1
    lw t1, :Setting.Count(a0)
    if (v0 >= t1)
    {
        v0 = 0
    }
}


//==============================================================================
// Fields
//==============================================================================

//------------------------------------------------------------------------------
// Date and time: Setup.Edit is as Setup.Now. iLink ID: 16 digits.
//------------------------------------------------------------------------------
fnc OpenFields(void)
{
    call PlaySound(:Sound.Select)
    setreg t0, :Setup
    addiu t1, zero, 1
    sw t1, :Setup.Field(t0)
    setreg t1, :Setup.Edit
    lw t2, :Setup.Pick(t0)
    if (t2 != :Setting.Ilink)
    {
        setreg t2, :Setup.Now
        lq t3, $00(t2)
        lq t4, $10(t2)
        sq t3, $00(t1)
        sq t4, $10(t1)
        return
    }

    setreg t2, :Setup.Data
    addiu t2, t2, $31                       // Data.Ilink, after the status
    addiu t3, zero, 8

    OpenFields.next:
        lbu t4, $0(t2)
        srl t5, t4, 4
        andi t4, t4, $0f
        sw t5, $0(t1)
        sw t4, $4(t1)
        addiu t1, t1, 8
        addiu t3, t3, -1
        bne t3, zero, :OpenFields.next
        addiu t2, t2, 1
}


//------------------------------------------------------------------------------
fnc ControlField(EE a0, EE a1) \s0,s1,s2,s3             // pressed, held
{
    s1 = a0
    s2 = a1
    setreg s0, :Setup
    andi t0, s1, :Button.Circle
    if (t0 != zero)
    {
        sw zero, :Setup.Field(s0)
        call PlaySound(:Sound.Back)
        return
    }

    andi t0, s1, :Button.Cross
    if (t0 != zero)
    {
        call StoreFields()
        sw zero, :Setup.Field(s0)
        sw zero, :Setup.Wait(s0)
        call PlaySound(:Sound.Done)
        return
    }

    call RepeatButtons(s1, s2)
    s2 = v0
    s3 = 0
    andi t0, s2, :Button.Left
    if (t0 != zero)
    {
        addiu s3, zero, -1
    }

    andi t0, s2, :Button.Right
    if (t0 != zero)
    {
        addiu s3, zero, 1
    }

    if (s3 != zero)                         // the next field
    {
        call FieldCount()
        lw t0, :Setup.Field(s0)
        addu t0, t0, s3
        if (t0 == zero)
        {
            t0 = v0
        }

        if (t0 > v0)
        {
            addiu t0, zero, 1
        }

        sw t0, :Setup.Field(s0)
        call PlaySound(:Sound.Move)
        return
    }

    andi t0, s2, :Button.Up
    if (t0 != zero)
    {
        addiu s3, zero, 1
    }

    andi t0, s2, :Button.Down
    if (t0 != zero)
    {
        addiu s3, zero, -1
    }

    if (s3 != zero)
    {
        call StepField(s3)
        call PlaySound(:Sound.Move)
    }
}


//------------------------------------------------------------------------------
fnc FieldCount(void)                                    // of the selected line
{
    call PickedSetting()
    lw t0, :Setting.Kind(v0)
    addiu v0, zero, 3
    if (t0 == :Kind.Time)
    {
        addiu v0, zero, 2
    }

    if (t0 == :Kind.Ilink)
    {
        addiu v0, zero, 16
    }
}


//------------------------------------------------------------------------------
// Returns which word of Setup.Edit a field shows. Dates have three orders.
//------------------------------------------------------------------------------
fnc FieldAt(EE a0, EE a1)                               // kind, field from 0 on
{
    daddu v0, a1, zero
    if (a0 == :Kind.Time)
    {
        addiu v0, v0, 3
    }

    if (a0 == :Kind.Date)
    {
        setreg t0, :Setup.Data
        lbu t0, $2(t0)
        srl t0, t0, 5
        andi t0, t0, 3
        sll t0, t0, 2
        setreg t1, :Date.Orders
        addu t1, t1, t0
        addu t1, t1, a1
        lbu v0, $0(t1)
    }
}

Date.Orders:                                // 0 year, 1 month, 2 day
    hexcode $00020100
    hexcode $00000201
    hexcode $00000102
    hexcode $00020100


//------------------------------------------------------------------------------
fnc StepField(EE a0) \s0,s1,s2                          // -1 or 1
{
    s1 = a0
    setreg s0, :Setup.Edit
    call PickedSetting()
    lw s2, :Setting.Kind(v0)
    setreg t0, :Setup
    lw a1, :Setup.Field(t0)
    addiu a1, a1, -1
    call FieldAt(s2, a1)
    sll t0, v0, 2
    addu t0, s0, t0                         // t0 = the word
    addiu t2, zero, 0                       // t2 to t3 = what it can be
    addiu t3, zero, 15
    if (s2 != :Kind.Ilink)
    {
        setreg t1, :Field.Limits
        sll t4, v0, 3
        addu t1, t1, t4
        lw t2, $0(t1)
        lw t3, $4(t1)
    }

    lw t1, $0(t0)
    addu t1, t1, s1
    if (t1 < t2)
    {
        t1 = t3
    }

    if (t1 > t3)
    {
        t1 = t2
    }

    sw t1, $0(t0)
    if (s2 != :Kind.Date)
    {
        return
    }

    lw a0, $0(s0)                           // the month may be shorter
    lw a1, $4(s0)
    call MonthDays(a0, a1)
    lw t0, $8(s0)
    if (t0 > v0)
    {
        sw v0, $8(s0)
        if (s1 > 0)
        {
            setreg t2, :Setup
            lw a1, :Setup.Field(t2)
            addiu a1, a1, -1
            call FieldAt(s2, a1)
            if (v0 == 2)                    // the day itself went past the end
            {
                addiu t1, zero, 1
                sw t1, $8(s0)
            }
        }
    }
}

Field.Limits:                               // year, month, day, hour, minute: from, to
    hexcode 0
    hexcode 99
    hexcode 1
    hexcode 12
    hexcode 1
    hexcode 31
    hexcode 0
    hexcode 23
    hexcode 0
    hexcode 59


//------------------------------------------------------------------------------
fnc StoreFields(void)
{
    call PickedSetting()
    lw t0, :Setting.Kind(v0)
    if (t0 != :Kind.Ilink)
    {
        if (t0 == :Kind.Time)
        {
            setreg t1, :Setup.Edit
            sw zero, $14(t1)                // seconds
        }

        call SetLocalTime(:Setup.Edit)
        return
    }

    setreg t0, :Setup.Data
    addiu t0, t0, $31                       // Data.Ilink, after the status
    setreg t1, :Setup.Edit
    addiu t2, zero, 8

    StoreFields.next:
        lw t3, $0(t1)
        lw t4, $4(t1)
        sll t3, t3, 4
        or t3, t3, t4
        sb t3, $0(t0)
        addiu t1, t1, 8
        addiu t2, t2, -1
        bne t2, zero, :StoreFields.next
        addiu t0, t0, 1

    call MarkDirty(:Dirty.Ilink)
}


//==============================================================================
// Values as text
//==============================================================================

//------------------------------------------------------------------------------
// Writes the value of a line to Text.Line. If its fields are open, Setup.From and .To are where
// the selected one is in it.
//------------------------------------------------------------------------------
fnc SettingText(EE a0, EE a1) \s0,s1,s2,s3,s4           // place in the table, 1 = fields open
{
    s0 = a0
    setreg s4, :Setup.Now
    if (a1 != zero)
    {
        setreg s4, :Setup.Edit
    }

    setreg s3, :Text.Line
    lw t0, :Setting.Kind(s0)
    if (t0 == :Kind.Choice)
    {
        call ChoiceOf(s0)
        lw t0, :Setting.Names(s0)
        sll t1, v0, 2
        addu t0, t0, t1
        lw a1, $0(t0)
        call AddText(s3, a1)
        return
    }

    if (t0 == :Kind.Region)
    {
        call PickedRegion()
        lw a1, :Region.Name(v0)
        call AddText(s3, a1)
        return
    }

    if (t0 == :Kind.Zone)
    {
        call AddZone(s3)
        return
    }

    if (t0 == :Kind.Ilink)
    {
        if (a1 == zero)
        {
            setreg a1, :Setup.Data
            addiu a1, a1, $31               // Data.Ilink, after the status
            call AddId(s3, a1)
            return
        }

        for (s1 = 0; s1 < 16; s1++)
        {
            andi t0, s1, 1
            sltu t1, zero, s1
            sltu t0, t0, t1
            if (t0 != zero)                 // before every second one, but not the first
            {
                addiu t0, zero, 45          // -
                sb t0, $0(s3)
                addiu s3, s3, 1
            }

            s2 = s3
            sll t0, s1, 2
            addu t0, s4, t0
            lw a1, $0(t0)
            call AddDigit(s3, a1)
            s3 = v0
            call MarkField(s1, s2, s3)
        }

        return
    }

    if (t0 == :Kind.Date)
    {
        for (s1 = 0; s1 < 3; s1++)
        {
            if (s1 != zero)
            {
                addiu t0, zero, 47          // /
                sb t0, $0(s3)
                addiu s3, s3, 1
            }

            s2 = s3
            call FieldAt(:Kind.Date, s1)
            sll t0, v0, 2
            addu t0, s4, t0
            lw a1, $0(t0)
            if (v0 == zero)
            {
                addiu a1, a1, 2000
                call AddNumber(s3, a1)
            }
            else
            {
                call AddTwoDigits(s3, a1)
            }

            s3 = v0
            call MarkField(s1, s2, s3)
        }

        return
    }


    //---------------------------------------------------------------- time
    s2 = s3
    setreg t0, :Setup.Data
    lbu t0, $2(t0)
    andi s0, t0, $10                        // 12 hour clock
    lw a1, $c(s4)
    if (s0 != zero)
    {
        if (a1 >= 12)
        {
            addiu a1, a1, -12
        }

        if (a1 == zero)
        {
            addiu a1, zero, 12
        }
    }

    call AddTwoDigits(s3, a1)
    s3 = v0
    call MarkField(0, s2, s3)
    lw a1, $10(s4)
    addiu s2, s3, 1
    call AddTwo(s3, a1, 58)                 // :
    s3 = v0
    call MarkField(1, s2, s3)
    setreg t0, :Setup.Now
    if (s4 == t0)
    {
        lw a1, $14(s4)
        call AddTwo(s3, a1, 58)
        s3 = v0
    }

    if (s0 != zero)
    {
        setreg a1, :Text.Am
        lw t0, $c(s4)
        if (t0 >= 12)
        {
            setreg a1, :Text.Pm
        }

        call AddText(s3, a1)
    }
}


//------------------------------------------------------------------------------
fnc MarkField(EE a0, EE a1, EE a2)                      // field from 0 on, where it starts, ends
{
    setreg t0, :Setup
    lw t1, :Setup.Field(t0)
    addiu t1, t1, -1
    if (t1 == a0)
    {
        sw a1, :Setup.From(t0)
        sw a2, :Setup.To(t0)
    }
}


//------------------------------------------------------------------------------
fnc AddTwoDigits(EE a0, EE a1) \s0                      // where to, 0 to 99
{
    s0 = a0
    call AddTwo(a0, a1, 48)
    lb t0, $1(s0)                           // without the character before them
    lb t1, $2(s0)
    sb t0, $0(s0)
    sb t1, $1(s0)
    sb zero, $2(s0)
    addiu v0, s0, 2
}


//------------------------------------------------------------------------------
fnc AddDigit(EE a0, EE a1)                              // where to, 0 to 15
{
    addiu t0, a1, 48
    if (a1 >= 10)
    {
        addiu t0, a1, 55                    // A to F
    }

    sb t0, $0(a0)
    sb zero, $1(a0)
    addiu v0, a0, 1
}


//------------------------------------------------------------------------------
fnc AddHex(EE a0, EE a1) \s0                            // where to, a byte
{
    s0 = a1
    srl a1, a1, 4
    call AddDigit(a0, a1)
    andi a1, s0, $0f
    call AddDigit(v0, a1)
}


//------------------------------------------------------------------------------
fnc AddId(EE a0, EE a1) \s0,s1                          // where to, 8 bytes
{
    s0 = a1
    v0 = a0
    for (s1 = 0; s1 < 8; s1++)
    {
        if (s1 != zero)
        {
            addiu t0, zero, 45              // -
            sb t0, $0(v0)
            addiu v0, v0, 1
        }

        lbu a1, $0(s0)
        call AddHex(v0, a1)
        addiu s0, s0, 1
    }
}


//------------------------------------------------------------------------------
fnc AddZone(EE a0) \s0,s1                               // where to
{
    s1 = a0
    call ZoneMinutes()
    s0 = v0
    call AddText(s1, :Text.Gmt)
    addiu t0, zero, 43                      // +
    daddu t1, s0, zero
    if (s0 < 0)
    {
        addiu t0, zero, 45                  // -
        subu t1, zero, s0
    }

    addiu t2, zero, 60
    divu t1, t2
    mflo a1
    mfhi s1
    daddu a2, t0, zero
    call AddTwo(v0, a1, a2)
    call AddTwo(v0, s1, 58)                 // :
    setreg t0, :Zones

    AddZone.find:                           // a place there
        lw t1, $0(t0)
        lw a1, $4(t0)
        beq a1, zero, :AddZone.end
        nop

        bne t1, s0, :AddZone.find
        addiu t0, t0, 8

    s0 = a1
    call AddText(v0, :Text.Spaces)
    call AddText(v0, s0)

    AddZone.end:
}


//==============================================================================
// Pictures
//==============================================================================

//------------------------------------------------------------------------------
fnc PlaceSheet(void)
{
    setfpr f12, $43cf0000                   // 414
    setfpr f13, $437a0000                   // 250
    setfpr f14, :Float.1
    setfpr f15, :Float.1
    call PlaceThing(:Thing.Sheet, f12, f13, f14, f15)
}


//------------------------------------------------------------------------------
fnc DrawSheet(EE a0, EE a1) \s0,s1                      // thing, its number
{
    call ThingWay(a0)
    setfpr f1, :Float.1
    sub.s f0, f1, f0
    mfc1 a0, f0
    call SetPull(a0)
    call DrawPlate(206, 110, 416, 288, :Color.Panel)
    setfpr f12, $434e0000                   // 206
    setfpr f13, $43100000                   // 144
    setfpr f14, $43d00000                   // 416
    setfpr f15, :Float.1
    call DrawShade($40ff8428, $40ff8428, f12, f13, f14, f15)

    setreg s0, :Setup
    lw s0, :Setup.Sheet(s0)
    setreg t0, :DrawSheet.titles
    sll t1, s0, 3
    addu s1, t0, t1
    lw a0, $0(s1)
    if (s0 == :Sheet.NetForm)
    {
        setreg t0, :Net
        lw t0, :Net.New(t0)
        if (t0 != zero)
        {
            setreg a0, :Text.NewNet
        }
    }

    s0 = a0
    call SetColor(:Color.White)
    call SetTextSize(82)
    setfpr f12, $43cf0000                   // 414
    setfpr f13, $42fe0000                   // 127
    call DrawTextMiddle(s0, f12, f13)
    call LocalTime()
    lw t0, $4(s1)
    jalr t0
    nop

    call SetPull(0)
}

DrawSheet.titles:                           // title, function; in the order of the Sheet numbers
    hexcode :Text.Settings
    hexcode :DrawSettings
    hexcode :Text.Info
    hexcode :DrawInfo
    hexcode :Text.Net
    hexcode :DrawNetList
    hexcode :Text.EditNet
    hexcode :DrawForm


//------------------------------------------------------------------------------
fnc DrawSettings(void) \s0,s1,s2
{
    setreg t0, :Setup
    lw t0, :Setup.State(t0)
    if (t0 == zero)
    {
        call DrawListText(:Text.Reading)
        return
    }

    addiu s1, zero, :Sheet.Top
    for (s0 = 0; s0 < :Setting.Rows; s0++)
    {
        call SettingShown(s0)
        if (v0 != zero)
        {
            call DrawSetting(s0, s1)
            addiu s1, s1, :Sheet.Line
        }
    }
}


//------------------------------------------------------------------------------
fnc DrawSetting(EE a0, EE a1) \s0,s1,s2,s3              // row, middle of the line
{
    s1 = a1
    setreg t0, :Setup
    lw t1, :Setup.Pick(t0)
    xor t1, t1, a0
    sltiu s2, t1, 1                         // s2 = it is selected
    lw s3, :Setup.Field(t0)                 // s3 = its fields are open
    if (s2 == zero)
    {
        s3 = 0
    }

    call SettingAt(a0)
    s0 = v0
    if (s2 != zero)
    {
        call DrawPicked(s1)
    }

    call SetColor(:Color.White)
    call SetTextSize(66)
    lw a0, :Setting.Label(s0)
    call DrawText(a0, 220, s1)

    call SettingText(s0, s3)
    lw t0, :Setting.Kind(s0)
    slti a3, t0, :Kind.Date
    and a3, a3, s2
    call DrawValue(s1, s2, s3, a3)
}


//------------------------------------------------------------------------------
// The light behind a line that is selected
//------------------------------------------------------------------------------
fnc DrawPicked(EE a0)                                   // middle of the line
{
    mtc1 a0, f13
    cvt.s.w f13, f13
    setfpr f12, $434f0000                   // 207
    setfpr f0, $41200000                    // 10
    sub.s f13, f13, f0
    setfpr f14, $43cf0000                   // 414
    setfpr f15, $41a00000                   // 20
    call DrawShade($70e85010, $70a02c06, f12, f13, f14, f15)
}


//------------------------------------------------------------------------------
// The value in Text.Line on the right of a line
//------------------------------------------------------------------------------
fnc DrawValue(EE a0, EE a1, EE a2, EE a3) \s1,s2,s3,s4,f20,f21
{                                                       // middle of the line, 1 = selected,
    s1 = a0                                 // not 0 = its fields are open, 1 = has arrows
    s2 = a1
    s3 = a2
    s4 = a3
    mtc1 s1, f20
    cvt.s.w f20, f20
    call SetTextSize(62)
    call TextWidth(:Text.Line)
    setfpr f1, :Float.Half
    mul.s f0, f0, f1
    setfpr f1, :Sheet.Value
    sub.s f21, f1, f0                       // f21 = left end of the value
    if (s3 != zero)
    {
        call DrawField(f21, f20)
    }

    setreg a0, :Color.PanelText
    if (s2 != zero)
    {
        setreg a0, :Color.White
    }

    call SetColor(a0)
    call DrawTextAt(:Text.Line, f21, f20)
    if (s4 != zero)
    {
        call SetColor($80ffc070)
        call DrawText(:Text.Less, 396, s1)
        call DrawText(:Text.More, 606, s1)
    }
}


//------------------------------------------------------------------------------
// The light behind the field that Up and Down change
//------------------------------------------------------------------------------
fnc DrawField(COP1 f12, COP1 f13) \s0,s1,f20,f21,f22    // left end of the value, middle
{
    mov.s f20, f12
    mov.s f21, f13
    setreg s0, :Setup
    lw a1, :Setup.From(s0)
    call PartWidth(:Text.Line, a1)
    add.s f20, f20, f0
    lw a0, :Setup.From(s0)
    lw a1, :Setup.To(s0)
    call PartWidth(a0, a1)
    setfpr f1, $40000000                    // 2
    sub.s f12, f20, f1
    add.s f14, f0, f1
    add.s f14, f14, f1
    setfpr f1, $41000000                    // 8
    sub.s f13, f21, f1
    setfpr f15, $41800000                   // 16
    call DrawShade(:Color.Field, :Color.Field, f12, f13, f14, f15)
}


//------------------------------------------------------------------------------
fnc PartWidth(EE a0, EE a1)                             // text, its end; returns the width in f0
{
    setreg t0, :Setup.Part

    PartWidth.next:
        beq a0, a1, :PartWidth.end
        nop

        lbu t1, $0(a0)
        sb t1, $0(t0)
        addiu a0, a0, 1
        beq zero, zero, :PartWidth.next
        addiu t0, t0, 1

    PartWidth.end:
    sb zero, $0(t0)
    call TextWidth(:Setup.Part)
}


//==============================================================================
// BIOS Info
//==============================================================================

//------------------------------------------------------------------------------
// The lines that have something to say. With a boot ROM the disc controller is not the
// browser's, so only the ROM and the graphics chip are.
//------------------------------------------------------------------------------
fnc DrawInfo(void) \s0,s1
{
    setreg s0, :Info.Lines
    addiu s1, zero, :Sheet.Top

    DrawInfo.next:
        lw t0, $4(s0)
        beq t0, zero, :DrawInfo.end
        nop

        setreg a0, :Text.Line
        sb zero, $0(a0)
        jalr t0
        nop

        setreg t0, :Text.Line
        lbu t0, $0(t0)
        if (t0 != zero)
        {
            call SetColor(:Color.PanelText)
            call SetTextSize(66)
            lw a0, $0(s0)
            call DrawText(a0, 220, s1)
            call SetColor(:Color.White)
            call DrawText(:Text.Line, 404, s1)
            addiu s1, s1, 21
        }

        beq zero, zero, :DrawInfo.next
        addiu s0, s0, 8

    DrawInfo.end:
}

Info.Lines:                                 // label, function that writes the text to a0
    hexcode :Text.BiosVersion
    hexcode :InfoBios
    hexcode :Text.BiosDate
    hexcode :InfoDate
    hexcode :Text.OpVersion
    hexcode :InfoOpSystem
    hexcode :Text.Region
    hexcode :InfoRegion
    hexcode :Text.Language
    hexcode :InfoLanguage
    hexcode :Text.TimeZone
    hexcode :InfoZone
    hexcode :Text.IlinkId
    hexcode :InfoIlink
    hexcode :Text.ConsoleId
    hexcode :InfoConsole
    hexcode :Text.Model
    hexcode :InfoModel
    hexcode :Text.Controller
    hexcode :InfoController
    hexcode :Text.GsChip
    hexcode :InfoGs
    hexcode 0
    hexcode 0


//------------------------------------------------------------------------------
// ROMVER has four digits of the version, the region, the kind of console, and the date
//------------------------------------------------------------------------------
fnc InfoBios(EE a0) \s0,s1                              // where to
{
    s0 = a0
    call RomVersion()
    s1 = v0
    if (s1 == zero)
    {
        return
    }

    lbu t0, $0(s1)
    if (t0 != 48)                           // no 0 in front
    {
        sb t0, $0(s0)
        addiu s0, s0, 1
    }

    lbu t0, $1(s1)
    sb t0, $0(s0)
    addiu t0, zero, 46                      // .
    sb t0, $1(s0)
    lbu t0, $2(s1)
    sb t0, $2(s0)
    lbu t0, $3(s1)
    sb t0, $3(s0)
    sb zero, $4(s0)
    addiu s0, s0, 4
    lbu a0, $4(s1)
    call RegionOf(a0)
    if (v0 != zero)
    {
        lw s1, :Region.Name(v0)
        call AddText(s0, :Text.Spaces)
        call AddText(v0, s1)
    }
}


//------------------------------------------------------------------------------
fnc InfoDate(EE a0) \s0                                 // where to
{
    s0 = a0
    call RomVersion()
    if (v0 == zero)
    {
        return
    }

    addiu t0, v0, 6
    addiu t1, zero, 8                       // yyyymmdd

    InfoDate.next:
        lbu t2, $0(t0)
        sb t2, $0(s0)
        addiu t0, t0, 1
        addiu s0, s0, 1
        addiu t1, t1, -1
        addiu t2, zero, 45                  // -
        if (t1 == 4)
        {
            sb t2, $0(s0)
            addiu s0, s0, 1
        }

        if (t1 == 2)
        {
            sb t2, $0(s0)
            addiu s0, s0, 1
        }

        bne t1, zero, :InfoDate.next
        nop

    sb zero, $0(s0)
}


//------------------------------------------------------------------------------
fnc InfoOpSystem(EE a0)
{
    call AddText(a0, :Text.OpSystem)
}


//------------------------------------------------------------------------------
fnc InfoRegion(EE a0)
{
    call SetupRead()
    if (v0 != zero)
    {
        call PickedRegion()
        if (v0 != zero)
        {
            call InfoSetting(:Setting.Region)
        }
    }
}


//------------------------------------------------------------------------------
fnc InfoLanguage(EE a0)
{
    call InfoSetting(:Setting.Language)
}


//------------------------------------------------------------------------------
fnc InfoZone(EE a0)
{
    call InfoSetting(:Setting.Zone)
}


//------------------------------------------------------------------------------
fnc InfoIlink(EE a0)
{
    call InfoSetting(:Setting.Ilink)
}


//------------------------------------------------------------------------------
fnc InfoSetting(EE a0) \s0                              // row of System Settings
{
    s0 = a0
    call SetupRead()
    if (v0 != zero)
    {
        call SettingAt(s0)
        call SettingText(v0, 0)
    }
}


//------------------------------------------------------------------------------
fnc SetupRead(void)                                     // returns 1 if Setup.Data is there
{
    setreg v0, :Setup
    lw v0, :Setup.State(v0)
}


//------------------------------------------------------------------------------
// Not there if nobody ever wrote one: all bytes $00 or $ff
//------------------------------------------------------------------------------
fnc InfoConsole(EE a0)                                  // where to
{
    setreg t0, :Setup
    lw t0, :Setup.State(t0)
    setreg a1, :Setup.Data
    addiu a1, a1, $40                       // Data.Console
    lbu t1, $0(a1)                          // status
    addiu a1, a1, 1
    if (t0 == zero)
    {
        return
    }

    if (t1 != zero)
    {
        return
    }

    lbu t0, $0(a1)
    addiu t1, zero, 7
    daddu t2, a1, zero

    InfoConsole.next:
        lbu t3, $1(t2)
        bne t3, t0, :InfoConsole.add
        addiu t1, t1, -1

        bne t1, zero, :InfoConsole.next
        addiu t2, t2, 1

    addiu t0, t0, 1
    andi t0, t0, $ff
    if (t0 < 2)
    {
        return
    }

    InfoConsole.add:
        call AddId(a0, a1)
}


//------------------------------------------------------------------------------
fnc InfoModel(EE a0)                                    // where to
{
    setreg t0, :Setup.Data
    addiu t0, t0, :Data.Model
    addiu t1, zero, 16

    InfoModel.next:
        lbu t2, $0(t0)
        addiu t3, t2, -33                   // only characters that can be seen
        sltiu t3, t3, 94
        beq t3, zero, :InfoModel.end
        addiu t0, t0, 1

        sb t2, $0(a0)
        addiu t1, t1, -1
        bne t1, zero, :InfoModel.next
        addiu a0, a0, 1

    InfoModel.end:
    sb zero, $0(a0)
}


//------------------------------------------------------------------------------
fnc InfoController(EE a0) \s0                           // where to
{
    setreg t0, :Setup
    lw t0, :Setup.State(t0)
    setreg s0, :Setup.Data
    if (t0 == zero)
    {
        return
    }

    lbu a1, $62(s0)                         // Data.Controller: region, minor and major version
    call AddNumber(a0, a1)
    lbu a1, $61(s0)
    call AddTwo(v0, a1, 46)                 // .
}


//------------------------------------------------------------------------------
fnc InfoGs(EE a0) \s0                                   // where to
{
    setreg s0, :Gs.Status
    lw s0, $0(s0)
    call AddText(a0, :Text.GsId)
    srl a1, s0, 24
    call AddHex(v0, a1)
    call AddText(v0, :Text.GsRevision)
    srl a1, s0, 16
    andi a1, a1, $ff
    call AddHex(v0, a1)
}


//------------------------------------------------------------------------------
// Returns where the text ROMVER is in the boot ROM, or 0. The directory of the ROM starts with
// its own first file, RESET; rows: name, 2 bytes, size.
//------------------------------------------------------------------------------
fnc RomVersion(void)
{
    setreg t9, :Setup
    lw v0, :Setup.Rom(t9)
    if (v0 != zero)
    {
        if (v0 < 0)
        {
            return 0
        }

        return
    }

    addiu t0, zero, -1                      // looks only once
    sw t0, :Setup.Rom(t9)
    setreg t0, :Rom
    setreg t1, $45534552                    // RESE
    addiu t2, zero, $54                     // T
    addiu t3, zero, $4000

    RomVersion.find:
        lw t4, $0(t0)
        lw t5, $4(t0)
        bne t4, t1, :RomVersion.findNext
        nop

        beq t5, t2, :RomVersion.found
        nop

        RomVersion.findNext:
        addiu t3, t3, -1
        bne t3, zero, :RomVersion.find
        addiu t0, t0, 16

    return 0

    RomVersion.found:
    setreg v0, :Rom
    setreg t1, $564d4f52                    // ROMV
    setreg t2, $00005245                    // ER

    RomVersion.next:
        lw t4, $0(t0)
        beq t4, zero, :RomVersion.none
        lw t5, $4(t0)

        bne t4, t1, :RomVersion.skip
        nop

        beq t5, t2, :RomVersion.end
        nop

        RomVersion.skip:
        lw t4, $c(t0)
        addiu t4, t4, 15
        srl t4, t4, 4
        sll t4, t4, 4
        addu v0, v0, t4
        beq zero, zero, :RomVersion.next
        addiu t0, t0, 16

    RomVersion.none:
    return 0

    RomVersion.end:
    sw v0, :Setup.Rom(t9)
}


//==============================================================================
// Settings
//==============================================================================

Settings:                                   // Setting.Rows rows
    hexcode :Text.Region
    hexcode :Kind.Region
    hexcode 0
    hexcode 0
    hexcode 0
    hexcode 0
    hexcode 0
    hexcode 0

    hexcode :Text.Language
    hexcode :Kind.Choice
    hexcode 1
    hexcode 0
    hexcode $1f
    hexcode 12
    hexcode :Names.Language
    hexcode 0

    hexcode :Text.TimeZone
    hexcode :Kind.Zone
    hexcode 0
    hexcode 0
    hexcode 0
    hexcode 0
    hexcode 0
    hexcode 0

    hexcode :Text.SummerTime
    hexcode :Kind.Choice
    hexcode 2
    hexcode 3
    hexcode 1
    hexcode 2
    hexcode :Names.Off
    hexcode 0

    hexcode :Text.Date
    hexcode :Kind.Date
    hexcode 0
    hexcode 0
    hexcode 0
    hexcode 0
    hexcode 0
    hexcode 0

    hexcode :Text.Time
    hexcode :Kind.Time
    hexcode 0
    hexcode 0
    hexcode 0
    hexcode 0
    hexcode 0
    hexcode 0

    hexcode :Text.DateFormat
    hexcode :Kind.Choice
    hexcode 2
    hexcode 5
    hexcode 3
    hexcode 3
    hexcode :Names.Date
    hexcode 0

    hexcode :Text.TimeFormat
    hexcode :Kind.Choice
    hexcode 2
    hexcode 4
    hexcode 1
    hexcode 2
    hexcode :Names.Time
    hexcode 0

    hexcode :Text.Screen
    hexcode :Kind.Choice
    hexcode 0
    hexcode 1
    hexcode 3
    hexcode 3
    hexcode :Names.Screen
    hexcode 0

    hexcode :Text.Video
    hexcode :Kind.Choice
    hexcode 0
    hexcode 3
    hexcode 1
    hexcode 2
    hexcode :Names.Video
    hexcode 0

    hexcode :Text.Digital
    hexcode :Kind.Choice
    hexcode 0
    hexcode 0
    hexcode 1
    hexcode 2
    hexcode :Names.On
    hexcode 0

    hexcode :Text.IlinkId
    hexcode :Kind.Ilink
    hexcode 0
    hexcode 0
    hexcode 0
    hexcode 0
    hexcode 0
    hexcode 0

Names.Language:
    hexcode :Text.Japanese
    hexcode :Text.English
    hexcode :Text.French
    hexcode :Text.Spanish
    hexcode :Text.German
    hexcode :Text.Italian
    hexcode :Text.Dutch
    hexcode :Text.Portuguese
    hexcode :Text.Russian
    hexcode :Text.Korean
    hexcode :Text.Chinese1
    hexcode :Text.Chinese2

Names.On:                                   // 0 = on; Names.Off starts at the second one
    hexcode :Text.On
Names.Off:
    hexcode :Text.Off
    hexcode :Text.On

Names.Date:
    hexcode :Text.DateYear
    hexcode :Text.DateMonth
    hexcode :Text.DateDay

Names.Time:
    hexcode :Text.Hours24
    hexcode :Text.Hours12

Names.Screen:
    hexcode :Text.Screen43
    hexcode :Text.ScreenFull
    hexcode :Text.Screen169

Names.Video:
    hexcode :Text.Rgb
    hexcode :Text.Component

string Text.Region "System Region"
string Text.Language "Language"
string Text.TimeZone "Time Zone"
string Text.SummerTime "Summer Time"
string Text.Date "Date"
string Text.Time "Time"
string Text.DateFormat "Date Format"
string Text.TimeFormat "Time Format"
string Text.Screen "Screen Size"
string Text.Video "Video Output"
string Text.Digital "Digital Sound"
string Text.IlinkId "iLink ID"
string Text.Japanese "Japanese"
string Text.English "English"
string Text.French "French"
string Text.Spanish "Spanish"
string Text.German "German"
string Text.Italian "Italian"
string Text.Dutch "Dutch"
string Text.Portuguese "Portuguese"
string Text.Russian "Russian"
string Text.Korean "Korean"
string Text.Chinese1 "Traditional Chinese"
string Text.Chinese2 "Simplified Chinese"
string Text.On "On"
string Text.Off "Off"
string Text.DateYear "Year / Month / Day"
string Text.DateMonth "Month / Day / Year"
string Text.DateDay "Day / Month / Year"
string Text.Hours24 "24 hours"
string Text.Hours12 "12 hours"
string Text.Screen43 "4:3"
string Text.ScreenFull "Full Screen"
string Text.Screen169 "16:9"
string Text.Rgb "RGB"
string Text.Component "Component"
string Text.Am " AM"
string Text.Pm " PM"
string Text.Gmt "GMT"
string Text.Spaces "  "
string Text.Less "<"
string Text.More ">"
string Text.BiosVersion "BIOS Version"
string Text.BiosDate "BIOS Date"
string Text.OpVersion "OpSystem Version"
string Text.OpSystem "0.1"
string Text.ConsoleId "Console ID"
string Text.Model "Model"
string Text.Controller "Disc Controller"
string Text.GsChip "Graphics Chip"
string Text.GsId "ID "
string Text.GsRevision ", revision "
