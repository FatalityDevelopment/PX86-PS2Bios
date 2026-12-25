/*******************************************************************************
 Browser - the screens of Net Config: the network configurations of a card, and the form that
 Cross opens for one. Both are on the sheet of SetupView.cds. The work is in Net.cds.

 Nothing is written before Save in the form, or Delete in the box that asks.
 ******************************************************************************/

define Row.Name             0               // rows of the form
define Row.Auto             1
define Row.Address          2
define Row.Mask             3
define Row.Gateway          4
define Row.DnsAuto          5
define Row.Dns1             6
define Row.Dns2             7
define Row.Save             8
define Row.Count            9

define Name.Most            20              // characters
define Address.Fields       12              // digits


//==============================================================================
// Buttons
//==============================================================================

//------------------------------------------------------------------------------
fnc OpenNet(void) \s0
{
    setreg s0, :Net
    sw zero, :Net.State(s0)
    sw zero, :Net.Pick(s0)
    sw zero, :Net.Count(s0)
    sw zero, :Net.Box(s0)
    setreg t0, :Card
    lw a0, :Card.Pick(t0)                   // the card that Memory Card has, if it can be used
    call NetSlot(a0)
    setreg t0, :Card
    lw t0, :Card.Pick(t0)
    if (v0 == zero)
    {
        xori t0, t0, 1
    }

    sw t0, :Net.Slot(s0)
    call OpenSheet(:Stage.Net)
}


//------------------------------------------------------------------------------
// Returns 1 if a slot has a card for PlayStation 2 that is formatted
//------------------------------------------------------------------------------
fnc NetSlot(EE a0)                                      // slot
{
    setreg t0, :Card
    sll t1, a0, 4
    addu t0, t0, t1
    lw v0, $20(t0)                          // Slot.State: Slot.Checking or .Ready
    sltiu v0, v0, 2
}


//------------------------------------------------------------------------------
fnc NetReady(void)                                      // is there a card for Net Config?
{
    call NetSlot(0)
    if (v0 == zero)
    {
        call NetSlot(1)
    }
}


//------------------------------------------------------------------------------
// Runs once a frame while one of the two screens is open: the card may be gone or another one,
// and the list has to be read
//------------------------------------------------------------------------------
fnc CheckNet(void) \s0,s1
{
    setreg t0, :Work
    lw t0, :Work.Job(t0)
    if (t0 != zero)
    {
        return
    }

    setreg s0, :Net
    lw s1, :Net.Slot(s0)
    call NetSlot(s1)
    if (v0 == zero)
    {
        call NetReady()
        if (v0 == zero)
        {
            call CloseNetFields()
            call OpenStage(:Stage.Menu)
            return
        }

        xori s1, s1, 1
        call PickNetSlot(s1)
    }

    lw a0, :Net.Slot(s0)
    call CardChanges(a0)
    lw t0, :Net.Changes(s0)
    if (t0 != v0)
    {
        lw a0, :Net.Slot(s0)
        call PickNetSlot(a0)
    }

    lw t0, :Net.State(s0)
    if (t0 != zero)
    {
        return
    }

    setreg t0, :Setup                       // the iLink ID is needed for the files
    lw t1, :Setup.State(t0)
    lw t0, :Setup.Dirty(t0)
    if (t1 != zero)
    {
        if (t0 == zero)
        {
            call StartJob(:Job.NetList)
        }
    }
}


//------------------------------------------------------------------------------
// Shows the list of a slot, from the start
//------------------------------------------------------------------------------
fnc PickNetSlot(EE a0) \s0                              // slot
{
    setreg s0, :Net
    sw a0, :Net.Slot(s0)
    sw zero, :Net.State(s0)
    sw zero, :Net.Pick(s0)
    sw zero, :Net.Count(s0)
    call CardChanges(a0)
    sw v0, :Net.Changes(s0)
    call CloseNetFields()
    call TurnNetSheet(:Stage.Net)
}


//------------------------------------------------------------------------------
fnc CloseNetFields(void)
{
    setreg t0, :Setup
    sw zero, :Setup.Field(t0)
    call CloseKeyboard()
}


//------------------------------------------------------------------------------
// Takes all buttons on both screens
//------------------------------------------------------------------------------
fnc ControlNet(EE a0, EE a1) \s0,s1,s2                  // pressed, held
{
    s1 = a0
    s2 = a1
    setreg s0, :Net
    lw t0, :Net.Box(s0)
    if (t0 != zero)
    {
        call ControlNetBox(s1)
        return
    }

    setreg t0, :Vars
    lw t0, :Var.Stage(t0)
    if (t0 == :Stage.NetForm)
    {
        call ControlForm(s1, s2)
        return
    }

    andi t0, s1, :Button.Circle
    if (t0 != zero)
    {
        call OpenStage(:Stage.Menu)
        return
    }

    lw t0, :Net.State(s0)
    if (t0 == zero)                         // not read yet
    {
        return
    }

    call RepeatButtons(s1, s2)
    s2 = v0
    lw t0, :Net.Pick(s0)
    daddu t1, t0, zero
    andi t2, s2, :Button.Up
    if (t2 != zero)
    {
        addiu t1, t1, -1
    }

    andi t2, s2, :Button.Down
    if (t2 != zero)
    {
        addiu t1, t1, 1
    }

    if (t1 != t0)
    {
        call NetRows()
        if (t1 < 0)
        {
            addiu t1, v0, -1
        }

        if (t1 >= v0)
        {
            t1 = 0
        }

        sw t1, :Net.Pick(s0)
        call PlaySound(:Sound.Move)
        return
    }

    if (t0 == zero)                         // the line of the slot
    {
        andi t1, s2, $00a0                  // Left, Right
        andi t2, s1, :Button.Cross
        or t1, t1, t2
        if (t1 != zero)
        {
            lw t0, :Net.Slot(s0)
            xori s2, t0, 1
            call NetSlot(s2)
            if (v0 != zero)
            {
                call PickNetSlot(s2)
                call PlaySound(:Sound.Move)
            }
        }

        return
    }

    lw t1, :Net.Count(s0)
    if (t0 > t1)                            // New Configuration
    {
        andi t1, s1, :Button.Cross
        if (t1 != zero)
        {
            call PlaySound(:Sound.Select)
            call NewForm()
        }

        return
    }

    andi t1, s1, :Button.Cross
    if (t1 != zero)
    {
        call PlaySound(:Sound.Select)
        call StartNetJob(:Job.NetLoad)
        return
    }

    andi t1, s1, :Button.Square
    if (t1 != zero)
    {
        call PlaySound(:Sound.Select)
        sw zero, :Net.BoxPick(s0)           // Cancel
        addiu t1, zero, :Box.Delete
        sw t1, :Net.Box(s0)
    }
}


//------------------------------------------------------------------------------
// Returns how many lines the list has: the slot, the configurations, and New Configuration if
// the list was read and has room. Changes only t8, t9 and v0.
//------------------------------------------------------------------------------
fnc NetRows(void)
{
    setreg t9, :Net
    lw t8, :Net.Count(t9)
    addiu v0, t8, 1
    lw t9, :Net.Error(t9)
    if (t9 == zero)
    {
        if (t8 != :Config.Most)
        {
            addiu v0, v0, 1
        }
    }
}


//------------------------------------------------------------------------------
fnc StartNetJob(EE a0)                                  // one of the Job numbers
{
    setreg t0, :Net
    addiu t1, zero, :Box.Busy
    sw t1, :Net.Box(t0)
    call StartJob(a0)
}


//------------------------------------------------------------------------------
fnc ControlNetBox(EE a0) \s0,s1                         // pressed
{
    s1 = a0
    setreg s0, :Net
    lw t0, :Net.Box(s0)
    if (t0 == :Box.Busy)
    {
        return
    }

    andi t1, s1, :Button.Circle
    if (t1 != zero)
    {
        sw zero, :Net.Box(s0)
        call PlaySound(:Sound.Back)
        return
    }

    if (t0 == :Box.Delete)
    {
        andi t1, s1, $00f0
        if (t1 != zero)
        {
            lw t1, :Net.BoxPick(s0)
            xori t1, t1, 1
            sw t1, :Net.BoxPick(s0)
            call PlaySound(:Sound.Move)
        }
    }

    andi t1, s1, :Button.Cross
    if (t1 == zero)
    {
        return
    }

    sw zero, :Net.Box(s0)
    if (t0 != :Box.Delete)
    {
        call PlaySound(:Sound.Back)
        return
    }

    call PlaySound(:Sound.Select)
    lw t1, :Net.BoxPick(s0)
    if (t1 != zero)
    {
        call StartNetJob(:Job.NetDelete)
    }
}


//------------------------------------------------------------------------------
fnc PickedConfig(void)                                  // returns its place in Net.List
{
    setreg t0, :Net
    lw t0, :Net.Pick(t0)
    addiu t0, t0, -1
    setreg v0, :Net.List
    sll t0, t0, 6                           // Config.Next
    addu v0, v0, t0
}


//==============================================================================
// Form
//==============================================================================

//------------------------------------------------------------------------------
fnc NewForm(void) \s0
{
    setreg s0, :Form
    call AddText(:Form.Name, :Text.NetworkName)
    setreg t0, :Net
    addiu t1, zero, 1
    sw t1, :Net.New(t0)
    lw a1, :Net.Count(t0)
    addiu a1, a1, 1
    call AddNumber(v0, a1)
    addiu t0, zero, 1
    sw t0, :Form.Auto(s0)
    sw t0, :Form.DnsAuto(s0)
    sw zero, :Form.Mask(s0)
    sw zero, :Form.Dns2(s0)
    call SuggestAddresses()
    call TurnNetSheet(:Stage.NetForm)
}


//------------------------------------------------------------------------------
// Shows one of the two screens on the sheet that is already there
//------------------------------------------------------------------------------
fnc TurnNetSheet(EE a0)                                 // Stage.Net or Stage.NetForm
{
    setreg t0, :Vars
    sw a0, :Var.Stage(t0)
    setreg t0, :Setup
    addiu t1, a0, -6                        // Stage.Settings
    sw t1, :Setup.Sheet(t0)
    setreg t0, :Net
    sw zero, :Net.Box(t0)
    sw zero, :Net.Row(t0)
}


//------------------------------------------------------------------------------
fnc ControlForm(EE a0, EE a1) \s0,s1,s2                 // pressed, held
{
    s1 = a0
    s2 = a1
    setreg s0, :Net
    setreg t0, :Setup
    lw t0, :Setup.Field(t0)
    if (t0 != zero)
    {
        call ControlFormField(s1, s2)
        return
    }

    andi t0, s1, :Button.Circle             // everything stays as it was
    if (t0 != zero)
    {
        call TurnNetSheet(:Stage.Net)
        call PlaySound(:Sound.Back)
        return
    }

    call RepeatButtons(s1, s2)
    s2 = v0
    andi t0, s2, :Button.Up
    if (t0 != zero)
    {
        call PickFormRow(-1)
        return
    }

    andi t0, s2, :Button.Down
    if (t0 != zero)
    {
        call PickFormRow(1)
        return
    }

    lw a0, :Net.Row(s0)
    call FormSwitch(a0)
    if (v0 != zero)                         // automatic or manual
    {
        andi t0, s2, $00a0                  // Left, Right
        andi t1, s1, :Button.Cross
        or t0, t0, t1
        if (t0 != zero)
        {
            lw t0, $0(v0)
            xori t0, t0, 1
            sw t0, $0(v0)
            call PlaySound(:Sound.Move)
        }

        return
    }

    andi t0, s1, :Button.Cross
    if (t0 == zero)
    {
        return
    }

    lw t0, :Net.Row(s0)
    if (t0 != :Row.Save)
    {
        if (t0 == :Row.Name)
        {
            call OpenKeyboard(:Form.Name, :Text.NetName, :Name.Most)
            return
        }

        call OpenFormFields()
        return
    }

    call FormError()
    if (v0 != zero)
    {
        call ShowNetMessage(v0)
        return
    }

    call PlaySound(:Sound.Select)
    call StartNetJob(:Job.NetStore)
}


//------------------------------------------------------------------------------
// Goes to the next row that counts; behind the last one comes the first
//------------------------------------------------------------------------------
fnc PickFormRow(EE a0) \s0,s1                           // -1 or 1
{
    s1 = a0
    setreg s0, :Net

    PickFormRow.next:
        lw t0, :Net.Row(s0)
        addu t0, t0, s1
        if (t0 < 0)
        {
            addiu t0, zero, :Row.Save
        }

        if (t0 == :Row.Count)
        {
            t0 = 0
        }

        sw t0, :Net.Row(s0)
        daddu a0, t0, zero
        call FormRowOpen(a0)
        beq v0, zero, :PickFormRow.next
        nop

    call PlaySound(:Sound.Move)
}


//------------------------------------------------------------------------------
// Returns 0 for an address that the network gives by itself
//------------------------------------------------------------------------------
fnc FormRowOpen(EE a0)                                  // row
{
    setreg t0, :Form
    lw t1, :Form.Auto(t0)
    lw t2, :Form.DnsAuto(t0)
    addiu t3, a0, -2                        // Row.Address
    sltiu t3, t3, 3
    if (t3 != zero)
    {
        xori v0, t1, 1
        return
    }

    addiu t3, a0, -6                        // Row.Dns1
    sltiu t3, t3, 2
    if (t3 != zero)
    {
        xori v0, t2, 1
        return
    }

    return 1
}


//------------------------------------------------------------------------------
fnc FormSwitch(EE a0)                                   // row; returns its variable, or 0
{
    v0 = 0
    if (a0 == :Row.Auto)
    {
        setreg v0, :Form
        addiu v0, v0, :Form.Auto
    }

    if (a0 == :Row.DnsAuto)
    {
        setreg v0, :Form
        addiu v0, v0, :Form.DnsAuto
    }
}


//------------------------------------------------------------------------------
fnc FormAddress(EE a0)                                  // row; returns the place of its address
{
    setreg t0, :FormAddress.places
    sll t1, a0, 2
    addu t0, t0, t1
    lw t0, $0(t0)
    setreg v0, :Form
    addu v0, v0, t0
}

FormAddress.places:
    hexcode 0
    hexcode 0
    hexcode :Form.Address
    hexcode :Form.Mask
    hexcode :Form.Gateway
    hexcode 0
    hexcode :Form.Dns1
    hexcode :Form.Dns2


//------------------------------------------------------------------------------
// Returns a text if the addresses cannot work, else 0
//------------------------------------------------------------------------------
fnc FormError(void)
{
    setreg t0, :Form
    lw t1, :Form.Auto(t0)
    if (t1 != zero)
    {
        return 0
    }

    lw t1, :Form.Address(t0)
    srl t1, t1, 24                          // 1 to 223, not 127
    addiu t2, t1, -1
    sltiu t2, t2, 223
    beq t2, zero, :FormError.address
    addiu t2, zero, 127

    beq t1, t2, :FormError.address
    nop

    lw t1, :Form.Mask(t0)
    beq t1, zero, :FormError.mask
    nor t1, t1, zero                        // only ones, then only zeros

    addiu t2, t1, 1
    and t1, t1, t2
    bne t1, zero, :FormError.mask
    nop

    lw t1, :Form.Gateway(t0)
    beq t1, zero, :FormError.none           // there need not be one
    lw t2, :Form.Address(t0)

    xor t1, t1, t2                          // it must be in the same network
    lw t2, :Form.Mask(t0)
    and t1, t1, t2
    bne t1, zero, :FormError.gateway
    nop

    FormError.none:
        return 0

    FormError.address:
        return :Text.BadAddress

    FormError.mask:
        return :Text.BadMask

    FormError.gateway:
        return :Text.BadGateway
}


//==============================================================================
// Fields of a row
//==============================================================================

//------------------------------------------------------------------------------
// Setup.Edit gets the digits of the address
//------------------------------------------------------------------------------
fnc OpenFormFields(void) \s0
{
    setreg s0, :Net
    call PlaySound(:Sound.Select)
    setreg t0, :Setup
    addiu t1, zero, 1
    sw t1, :Setup.Field(t0)
    setreg t9, :Setup.Edit
    lw a0, :Net.Row(s0)
    call FormAddress(a0)
    lw t0, $0(v0)
    addiu t1, zero, 4
    addiu t4, zero, 10

    OpenFormFields.part:
        srl t2, t0, 24
        sll t0, t0, 8
        divu t2, t4
        mfhi t3
        mflo t2
        sw t3, $8(t9)
        divu t2, t4
        mfhi t3
        mflo t2
        sw t3, $4(t9)
        sw t2, $0(t9)
        addiu t1, t1, -1
        bne t1, zero, :OpenFormFields.part
        addiu t9, t9, 12
}


//------------------------------------------------------------------------------
fnc ControlFormField(EE a0, EE a1) \s0,s1,s2,s3         // pressed, held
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
        call KeepFormFields()
        sw zero, :Setup.Field(s0)
        call PlaySound(:Sound.Done)
        return
    }

    call RepeatButtons(s1, s2)
    s2 = v0
    lw t0, :Setup.Field(s0)
    daddu t1, t0, zero
    andi t2, s2, :Button.Left
    if (t2 != zero)
    {
        addiu t1, t1, -1
    }

    andi t2, s2, :Button.Right
    if (t2 != zero)
    {
        addiu t1, t1, 1
    }

    if (t1 != t0)
    {
        if (t1 == zero)
        {
            addiu t1, zero, :Address.Fields
        }

        if (t1 > :Address.Fields)
        {
            addiu t1, zero, 1
        }

        sw t1, :Setup.Field(s0)
        call PlaySound(:Sound.Move)
        return
    }

    s3 = 0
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
        call StepFormField(s3)
        call PlaySound(:Sound.Move)
    }
}


//------------------------------------------------------------------------------
fnc StepFormField(EE a0) \s0                            // -1 or 1
{
    setreg t0, :Setup
    lw t0, :Setup.Field(t0)
    addiu t0, t0, -1                        // t0 = field from 0 on
    setreg t1, :Setup.Edit
    sll t2, t0, 2
    addu s0, t1, t2                         // s0 = its word
    lw t3, $0(s0)
    addiu t4, zero, 3
    divu t0, t4
    mfhi t4                                 // t4 = 0: hundreds
    sll t5, t4, 2
    subu t5, s0, t5                         // t5 = first digit of the number
    addiu t6, zero, 9
    if (t4 == zero)
    {
        addiu t6, zero, 2
    }

    addu t3, t3, a0
    if (t3 < 0)
    {
        t3 = t6
    }

    if (t3 > t6)
    {
        t3 = 0
    }

    sw t3, $0(s0)
    lw t0, $0(t5)                           // not more than 255
    lw t1, $4(t5)
    lw t2, $8(t5)
    addiu t4, zero, 10
    mult t0, t4
    mflo t0
    addu t0, t0, t1
    mult t0, t4
    mflo t0
    addu t0, t0, t2
    if (t0 > 255)
    {
        addiu t0, zero, 2
        sw t0, $0(t5)
        addiu t0, zero, 5
        sw t0, $4(t5)
        sw t0, $8(t5)
    }
}


//------------------------------------------------------------------------------
// Takes the digits into the form
//------------------------------------------------------------------------------
fnc KeepFormFields(void)
{
    setreg t9, :Setup.Edit
    setreg t0, :Net
    lw a0, :Net.Row(t0)
    call FormAddress(a0)
    addiu t1, zero, 4
    addiu t4, zero, 10
    t0 = 0

    KeepFormFields.part:
        lw t2, $0(t9)
        mult t2, t4
        mflo t2
        lw t3, $4(t9)
        addu t2, t2, t3
        mult t2, t4
        mflo t2
        lw t3, $8(t9)
        addu t2, t2, t3
        sll t0, t0, 8
        or t0, t0, t2
        addiu t1, t1, -1
        bne t1, zero, :KeepFormFields.part
        addiu t9, t9, 12

    sw t0, $0(v0)
}


//==============================================================================
// Pictures
//==============================================================================

//------------------------------------------------------------------------------
// The slot, a line for each configuration, New Configuration
//------------------------------------------------------------------------------
fnc DrawNetList(void) \s0,s1,s2,s3
{
    setreg s0, :Net
    lw t0, :Net.Slot(s0)
    setreg t1, :Slot.Names
    sll t0, t0, 2
    addu t1, t1, t0
    lw a1, $0(t1)
    call AddText(:Text.Line, a1)
    lw t0, :Net.Slot(s0)
    xori a0, t0, 1
    call NetSlot(a0)                        // is there another one to choose?
    lw t0, :Net.Pick(s0)
    sltiu a2, t0, 1
    call DrawNetLine(:Text.MemoryCard, :Sheet.Top, a2, v0)

    lw t0, :Net.State(s0)
    if (t0 == zero)
    {
        call DrawListText(:Text.Reading)
        return
    }

    lw t0, :Net.Error(s0)
    if (t0 != zero)
    {
        daddu a0, t0, zero
        call DrawListText(a0)
        return
    }

    call NetRows()
    s1 = v0
    addiu s2, zero, 192
    for (s3 = 1; s3 < s1; s3++)
    {
        setreg t0, :Text.Line               // no value
        sb zero, $0(t0)
        addiu t0, s3, -1
        setreg a0, :Net.List
        sll t0, t0, 6                       // Config.Next
        addu a0, a0, t0
        lw t0, :Net.Count(s0)
        if (s3 > t0)
        {
            setreg a0, :Text.NewNet
        }

        lw t0, :Net.Pick(s0)
        xor t0, t0, s3
        sltiu a2, t0, 1
        call DrawNetLine(a0, s2, a2, 0)
        addiu s2, s2, :Sheet.Line
    }
}


//------------------------------------------------------------------------------
// A line of the sheet with its value, which is in Text.Line
//------------------------------------------------------------------------------
fnc DrawNetLine(EE a0, EE a1, EE a2, EE a3) \s0,s1,s2,s3
{                                                       // label, middle, 1 = selected, 1 = has arrows
    s0 = a0
    s1 = a1
    s2 = a2
    s3 = a3
    if (s2 != zero)
    {
        call DrawPicked(s1)
    }

    call SetColor(:Color.White)
    call SetTextSize(66)
    call DrawText(s0, 220, s1)
    and s3, s3, s2
    call DrawValue(s1, s2, 0, s3)
}


//------------------------------------------------------------------------------
fnc DrawForm(void) \s0,s1,s2,s3
{
    setreg s0, :Net
    addiu s1, zero, :Sheet.Top
    for (s2 = 0; s2 < :Row.Save; s2++)
    {
        lw t0, :Net.Row(s0)
        xor t0, t0, s2
        sltiu s3, t0, 1                     // s3 = it is selected
        if (s3 != zero)
        {
            call DrawPicked(s1)
        }

        call FormRowOpen(s2)
        call FadeHint(v0)
        call SetColor(:Color.White)
        call SetTextSize(66)
        setreg t0, :DrawForm.labels
        sll t1, s2, 2
        addu t0, t0, t1
        lw a0, $0(t0)
        call DrawText(a0, 220, s1)
        call FormText(s2, s3)
        call FormSwitch(s2)
        sltu a3, zero, v0
        and a3, a3, s3
        setreg t0, :Setup
        lw a2, :Setup.Field(t0)
        if (s3 == zero)
        {
            a2 = 0
        }

        call DrawValue(s1, s3, a2, a3)
        call SetFade(:Float.1)
        addiu s1, s1, 23
    }

    addiu s1, s1, 6
    lw t0, :Net.Row(s0)
    if (t0 == :Row.Save)
    {
        addiu a1, s1, -13
        call DrawChoice(339, a1, 150)
    }

    call SetColor(:Color.White)
    call SetTextSize(74)
    setfpr f12, $43cf0000                   // 414
    mtc1 s1, f13
    cvt.s.w f13, f13
    call DrawTextMiddle(:Text.Store, f12, f13)
}

DrawForm.labels:                            // in the order of the Row numbers
    hexcode :Text.NetName
    hexcode :Text.NetAuto
    hexcode :Text.NetAddress
    hexcode :Text.NetMask
    hexcode :Text.NetGateway
    hexcode :Text.NetDnsAuto
    hexcode :Text.NetDns1
    hexcode :Text.NetDns2


//------------------------------------------------------------------------------
// Writes the value of a row to Text.Line, and marks its field if they are open
//------------------------------------------------------------------------------
fnc FormText(EE a0, EE a1) \s0,s1,s2,s3                 // row, 1 = it is selected
{
    s0 = a0
    setreg s3, :Text.Line
    setreg t0, :Setup
    lw t0, :Setup.Field(t0)
    if (a1 != zero)
    {
        if (t0 != zero)
        {
            for (s1 = 0; s1 < :Address.Fields; s1++)
            {
                addiu t0, zero, 3
                divu s1, t0
                mfhi t0
                if (t0 == zero)
                {
                    if (s1 != zero)
                    {
                        addiu t0, zero, 46  // .
                        sb t0, $0(s3)
                        addiu s3, s3, 1
                    }
                }

                setreg t0, :Setup.Edit
                sll t1, s1, 2
                addu t0, t0, t1
                lw t0, $0(t0)
                addiu t0, t0, 48
                sb t0, $0(s3)
                sb zero, $1(s3)
                addiu s2, s3, 1
                call MarkField(s1, s3, s2)
                s3 = s2
            }

            return
        }
    }

    if (s0 == :Row.Name)
    {
        call AddText(s3, :Form.Name)
        sb zero, $18(s3)                    // more has no room
        return
    }

    call FormSwitch(s0)
    if (v0 != zero)
    {
        lw t0, $0(v0)
        setreg a1, :Text.Manual
        if (t0 != zero)
        {
            setreg a1, :Text.Automatic
        }

        call AddText(s3, a1)
        return
    }

    call FormRowOpen(s0)
    if (v0 == zero)
    {
        call AddText(s3, :Text.Automatic)
        return
    }

    call FormAddress(s0)
    lw a1, $0(v0)
    call AddAddress(s3, a1)
}


//------------------------------------------------------------------------------
// What lies over the sheet: a question, a message, or that work goes on
//------------------------------------------------------------------------------
fnc DrawNetBox(void) \s0,s1
{
    setreg s0, :Net
    lw s1, :Net.Box(s0)
    if (s1 == zero)
    {
        return
    }

    call SetColor($50000000)                // the sheet goes back
    call DrawRect(206, 110, 416, 289)
    call DrawPlate(232, 196, 364, 100, $80301408)
    if (s1 == :Box.Delete)
    {
        call PickedConfig()
        lw a1, :Net.BoxPick(s0)
        call DrawAsk(v0, a1)
        return
    }

    lw a0, :Net.Message(s0)
    if (s1 == :Box.Busy)
    {
        setreg t0, :Work
        lw t0, :Work.Job(t0)
        setreg a0, :Text.Reading
        if (t0 == :Job.NetStore)
        {
            setreg a0, :Text.Saving
        }

        if (t0 == :Job.NetDelete)
        {
            setreg a0, :Text.Deleting
        }
    }

    call DrawBoxText(a0, 246)
}


//------------------------------------------------------------------------------
// Returns what Cross does now, or 0
//------------------------------------------------------------------------------
fnc NetHint(void)
{
    setreg t9, :Net
    lw t0, :Net.Box(t9)
    if (t0 != zero)
    {
        setreg v0, :Text.Select
        if (t0 == :Box.Message)
        {
            setreg v0, :Text.Ok
        }

        if (t0 == :Box.Busy)
        {
            v0 = 0
        }

        return
    }

    setreg t0, :Vars
    lw t0, :Var.Stage(t0)
    if (t0 == :Stage.Net)
    {
        lw t0, :Net.Pick(t9)
        lw t1, :Net.Count(t9)
        if (t0 == zero)
        {
            lw t0, :Net.Slot(t9)
            xori a0, t0, 1
            call NetSlot(a0)
            if (v0 != zero)
            {
                setreg v0, :Text.Change
            }

            return
        }

        setreg v0, :Text.Edit
        if (t0 > t1)
        {
            setreg v0, :Text.Create
        }

        return
    }

    setreg t0, :Setup
    lw t0, :Setup.Field(t0)
    if (t0 != zero)
    {
        return :Text.Ok
    }

    lw a0, :Net.Row(t9)
    if (a0 == :Row.Save)
    {
        return :Text.Store
    }

    call FormSwitch(a0)
    if (v0 != zero)
    {
        return :Text.Change
    }

    return :Text.Edit
}


//------------------------------------------------------------------------------
fnc NetDeleteReady(void)                                // returns 1 if Square deletes something
{
    setreg t0, :Net
    lw t1, :Net.Box(t0)
    if (t1 != zero)
    {
        return 0
    }

    lw t1, :Net.Pick(t0)
    if (t1 == zero)
    {
        return 0
    }

    lw t0, :Net.Count(t0)
    slt v0, t0, t1
    xori v0, v0, 1
}

string Text.Net "Net Config"
string Text.NewNet "New Configuration"
string Text.EditNet "Edit Configuration"
string Text.NetworkName "Network "
string Text.NetName "Name"
string Text.NetAuto "IP Settings"
string Text.NetAddress "IP Address"
string Text.NetMask "Subnet Mask"
string Text.NetGateway "Default Gateway"
string Text.NetDnsAuto "DNS Settings"
string Text.NetDns1 "Primary DNS"
string Text.NetDns2 "Secondary DNS"
string Text.Automatic "Automatic"
string Text.Manual "Manual"
string Text.Create "Create"
string Text.Ok "OK"
string Text.Saving "Saving..."
string Text.BadAddress "The IP address cannot be used"
string Text.BadMask "The subnet mask cannot be used"
string Text.BadGateway "The gateway is not in the same network"
