/*******************************************************************************
 Browser - what comes out of the orb: media, memory cards, game saves, the list of
 files, the sheet of the settings

 A thing is in the orb or at its place on the screen. Lightning throws it out and pulls it
 back in. Var.Stage names the screen that is open; each frame SetGoals decides which things
 belong to it and where they stand, and MoveThing takes them there. Things that leave go
 first, one after the other, and the menu only comes back when the last one is gone.
 ******************************************************************************/

define Out.Full             14              // frames on the way
define Out.Every            4               // frames from one thing to the next

define View.Wheel           29              // frames until the orb has the whole menu


//==============================================================================
// Movement
//==============================================================================

//------------------------------------------------------------------------------
// Runs once a frame
//------------------------------------------------------------------------------
fnc UpdateThings(void) \s0,s1,s2,s3
{
    setreg s2, :Vars
    call SetGoals()

    setreg s0, :Things
    s3 = 0                                  // is something on its way in?
    for (s1 = 0; s1 < :Thing.Count; s1++)
    {
        lw t0, :Thing.Goal(s0)
        lw t1, :Thing.Out(s0)
        if (t0 == zero)
        {
            or s3, s3, t1
        }

        addiu s0, s0, :Thing.Next
    }

    lw t0, :Var.Wait(s2)
    if (t0 != zero)
    {
        addiu t0, t0, -1
        sw t0, :Var.Wait(s2)
    }

    setreg s0, :Things
    for (s1 = 0; s1 < :Thing.Count; s1++)
    {
        call MoveThing(s0, s3)
        addiu s0, s0, :Thing.Next
    }

    lw t0, :Var.Stage(s2)                   // the menu
    if (t0 != zero)
    {
        call StepMenu(:View.Wheel)
        return
    }

    if (s3 == zero)
    {
        call StepMenu(0)
    }
}


//------------------------------------------------------------------------------
// Moves the menu a frame further. PullRow takes the rows one after the other, 3 frames apart:
// row 0 leaves at 1, the last one at 13; on the way back that one comes at 28, row 0 at 16.
//------------------------------------------------------------------------------
fnc StepMenu(EE a0) \s0,s1                              // 0 or View.Wheel
{
    s0 = a0
    setreg s1, :Vars
    addiu s1, s1, :Var.View
    lw t0, $0(s1)
    if (t0 == s0)
    {
        return
    }

    call StepTo(s1, s0)
    lw t0, $0(s1)
    addiu t1, t0, -1
    addiu t2, zero, 3
    divu t1, t2
    mfhi t1
    if (t1 != zero)
    {
        return
    }

    if (s0 == zero)
    {
        if (t0 >= 16)
        {
            call PlayItem(:Item.Out)
        }

        return
    }

    if (t0 < 14)
    {
        call PlayItem(:Item.In)
    }
}


//------------------------------------------------------------------------------
fnc MoveThing(EE a0, EE a1)                             // thing, 1 = something is on its way in
{
    setreg t9, :Vars
    lw t0, :Thing.Out(a0)
    lw t1, :Thing.Goal(a0)
    addiu t2, zero, -1
    t3 = 0
    if (t1 != zero)
    {
        addiu t2, zero, 1
        addiu t3, zero, :Out.Full
    }

    beq t0, t3, :MoveThing.place            // it is where it belongs
    nop

    beq t0, zero, :MoveThing.start
    addiu t4, zero, :Out.Full

    bne t0, t4, :MoveThing.go
    nop

    MoveThing.start:                        // one after the other
        lw t4, :Var.Wait(t9)
        bne t4, zero, :MoveThing.place
        nop

        beq t1, zero, :MoveThing.first
        nop

        bne a1, zero, :MoveThing.place
        lw t4, :Var.View(t9)

        addiu t5, zero, :View.Wheel
        bne t4, t5, :MoveThing.place
        nop

    MoveThing.first:
        addiu t4, zero, :Out.Every
        sw t4, :Var.Wait(t9)
        daddu t4, a0, zero
        call PlayItem(t1)                   // Thing.Goal is Item.In or Item.Out
        daddu a0, t4, zero

    MoveThing.go:
        addu t0, t0, t2
        sw t0, :Thing.Out(a0)

    MoveThing.place:                        // four pairs: where it is, where it should be
        setfpr f2, $3e6147ae                // 0.22
        if (t0 == zero)                     // nobody sees it
        {
            setfpr f2, :Float.1
        }

        addiu t1, zero, 4

    MoveThing.next:
        lwc1 f0, :Thing.X(a0)
        lwc1 f1, :Thing.ToX(a0)
        sub.s f1, f1, f0
        mul.s f1, f1, f2
        add.s f0, f0, f1
        swc1 f0, :Thing.X(a0)
        addiu t1, t1, -1
        bne t1, zero, :MoveThing.next
        addiu a0, a0, 4
}


//------------------------------------------------------------------------------
fnc StepTo(EE a0, EE a1)                                // variable, goal
{
    lw t0, $0(a0)
    if (t0 < a1)
    {
        addiu t0, t0, 1
        sw t0, $0(a0)
        return
    }

    if (t0 > a1)
    {
        addiu t0, t0, -1
        sw t0, $0(a0)
    }
}


//==============================================================================
// Places
//==============================================================================

//------------------------------------------------------------------------------
// Which things the open screen shows, and where
//------------------------------------------------------------------------------
fnc SetGoals(void) \s0,s1,s2
{
    setreg s0, :Things
    for (s1 = 0; s1 < :Thing.Count; s1++)
    {
        sw zero, :Thing.Goal(s0)
        addiu s0, s0, :Thing.Next
    }

    setreg t0, :Vars
    lw s2, :Var.Stage(t0)
    if (s2 == :Stage.Cards)
    {
        call PlaceCards()
    }

    if (s2 == :Stage.Media)
    {
        call PlaceMedia()
    }

    if (s2 == :Stage.Saves)
    {
        call PlaceSaves()
    }

    if (s2 == :Stage.List)
    {
        call PlaceList()
    }

    if (s2 >= :Stage.Settings)              // or Stage.Info
    {
        call PlaceSheet()
    }
}


//------------------------------------------------------------------------------
// The thing belongs to the screen: middle, scale, and how bright it is
//------------------------------------------------------------------------------
fnc PlaceThing(EE a0, COP1 f12, COP1 f13, COP1 f14, COP1 f15)
{                                                       // number
    setreg t0, :Things
    sll t1, a0, 6                           // Thing.Next
    addu t0, t0, t1
    addiu t1, zero, 1
    sw t1, :Thing.Goal(t0)
    swc1 f12, :Thing.ToX(t0)
    swc1 f13, :Thing.ToY(t0)
    swc1 f14, :Thing.ToScale(t0)
    swc1 f15, :Thing.ToLight(t0)
}


//------------------------------------------------------------------------------
fnc ThingAt(EE a0)                                      // number; returns its variables
{
    setreg v0, :Things
    sll t0, a0, 6                           // Thing.Next
    addu v0, v0, t0
}


//------------------------------------------------------------------------------
// Returns how far a thing is out of the orb in f0. It flies a little too far and comes back.
//------------------------------------------------------------------------------
fnc ThingWay(EE a0)                                     // thing
{
    lwc1 f0, :Thing.Out(a0)
    cvt.s.w f0, f0
    setfpr f1, $3d924928                    // 0.0714286: 1 / Out.Full
    mul.s f0, f0, f1
    setfpr f1, :Float.1
    sub.s f0, f0, f1                        // t = -1 to 0
    mul.s f2, f0, f0
    setfpr f3, $40133333                    // 2.3
    mul.s f0, f0, f3
    setfpr f3, $3fa66666                    // 1.3
    add.s f0, f0, f3
    mul.s f0, f0, f2
    add.s f0, f0, f1                        // 1 + 1.3 t^2 + 2.3 t^3
    lw t0, :Thing.Out(a0)
    addiu t1, zero, :Out.Full
    bne t0, t1, :ThingWay.end
    nop

    mov.s f0, f1                            // exactly

    ThingWay.end:
}


//------------------------------------------------------------------------------
// Returns where a thing is now in f0, f1 and its scale in f2
//------------------------------------------------------------------------------
fnc ThingPlace(EE a0)                                   // thing
{
    call ThingWay(a0)
    lwc1 f2, :Thing.Scale(a0)
    mul.s f2, f2, f0
    setfpr f3, :Wheel.RimX
    lwc1 f4, :Thing.X(a0)
    sub.s f4, f4, f3
    mul.s f4, f4, f0
    setfpr f5, :Wheel.Middle
    lwc1 f1, :Thing.Y(a0)
    sub.s f1, f1, f5
    mul.s f1, f1, f0
    add.s f1, f1, f5
    add.s f0, f4, f3
}


//------------------------------------------------------------------------------
// Sets the place for DrawModel. The thing turns on its way out, and sways a little then.
//------------------------------------------------------------------------------
fnc ThingModel(EE a0) \s0,f20,f21,f22,f23,f24           // thing
{
    s0 = a0
    call ThingPlace(s0)
    mov.s f20, f0
    mov.s f21, f1
    mov.s f22, f2
    call Swing(11)
    setfpr f1, $3cf5c28f                    // 0.03
    mul.s f23, f0, f1
    call Swing(13)
    setfpr f1, $3ca3d70a                    // 0.02
    mul.s f24, f0, f1
    call ThingWay(s0)
    setfpr f1, :Float.1
    sub.s f0, f1, f0
    setfpr f1, $3e4ccccd                    // 0.2
    mul.s f0, f0, f1
    add.s f23, f23, f0
    call SetModel(f20, f21, f22, f23, f24)
    lwc1 f12, :Thing.Light(s0)
    call SetModelLight(f12)
}


//------------------------------------------------------------------------------
// Sets how visible the text of a thing is. It comes when the thing has arrived. Returns 0
// if it is not visible.
//------------------------------------------------------------------------------
fnc FadeThingText(EE a0) \s0                            // thing
{
    s0 = a0
    lw t0, :Thing.Out(s0)
    if (t0 < 10)
    {
        return 0
    }

    call Progress(t0, 9, 5)
    lwc1 f1, :Thing.Light(s0)
    mul.s f0, f0, f1
    mfc1 a0, f0
    call SetFade(a0)
    return 1
}


//==============================================================================
// Pictures
//==============================================================================

//------------------------------------------------------------------------------
fnc DrawThings(void) \s0,s1
{
    setreg s0, :Things
    for (s1 = 0; s1 < :Thing.Count; s1++)
    {
        lw t0, :Thing.Out(s0)
        if (t0 != zero)
        {
            setreg t0, :DrawThings.kinds
            sll t1, s1, 2
            addu t0, t0, t1
            lw t0, $0(t0)
            daddu a0, s0, zero              // thing, its number
            daddu a1, s1, zero
            jalr t0
            nop
        }

        addiu s0, s0, :Thing.Next
    }

    call SetFade(:Float.1)
    call SetBlend(:Blend.Mix)
}

DrawThings.kinds:                           // in the order of the Thing numbers
    hexcode :DrawMedium
    hexcode :DrawMedium
    hexcode :DrawMedium
    hexcode :DrawMedium
    hexcode :DrawMedium
    hexcode :DrawMedium
    hexcode :DrawSlot
    hexcode :DrawSlot
    hexcode :DrawSave
    hexcode :DrawSave
    hexcode :DrawSave
    hexcode :DrawSave
    hexcode :DrawSave
    hexcode :DrawSave
    hexcode :DrawSave
    hexcode :DrawSave
    hexcode :DrawList
    hexcode :DrawSheet


//------------------------------------------------------------------------------
// The lightning that holds the things on their way, and the light where it strikes
//------------------------------------------------------------------------------
fnc DrawThingStrikes(void) \s0,s1,f20,f21
{
    setreg s0, :Things
    for (s1 = 0; s1 < :Thing.Count; s1++)
    {
        lw t0, :Thing.Out(s0)
        addiu t1, t0, -1
        sltiu t1, t1, 13                    // Out.Full - 1
        if (t1 != zero)
        {
            addiu t1, zero, :Out.Full
            subu a0, t1, t0
            call Progress(a0, 0, 5)
            mfc1 a0, f0
            call SetFade(a0)
            call ThingPlace(s0)
            mov.s f20, f0
            mov.s f21, f1
            addiu a0, s1, 5                 // the first ones are for the menu
            call StrikeFromOrb(a0, f20, f21)
        }

        addiu s0, s0, :Thing.Next
    }

    call SetFade(:Float.1)
}


//------------------------------------------------------------------------------
// The orb lights up while it strikes. DrawStrike counts in Strike.Seen.
//------------------------------------------------------------------------------
fnc DrawOrbLight(void) \f20
{
    setreg t0, :Strike.Seen
    lw t1, $0(t0)
    sw zero, $0(t0)
    lwc1 f20, $4(t0)
    mtc1 zero, f1
    if (t1 != zero)
    {
        setfpr f1, $3f4ccccd                // 0.8
    }

    sub.s f1, f1, f20
    setfpr f0, $3e19999a                    // 0.15
    mul.s f1, f1, f0
    add.s f20, f20, f1
    swc1 f20, $4(t0)
    setfpr f0, $3ca3d70a                    // 0.02
    c.lt.s f20, f0
    nop
    bc1t :DrawOrbLight.end
    mfc1 a0, f20

    call SetFade(a0)
    call SetColor(:Color.White)
    call SetBlend(:Blend.Add)
    setfpr f12, :Wheel.RimX
    setfpr f13, :Wheel.Middle
    setfpr f14, $43910000                   // 290
    call DrawIcon(:Glow.Icon, f12, f13, f14)
    call SetBlend(:Blend.Mix)
    call SetFade(:Float.1)

    DrawOrbLight.end:
}


//==============================================================================
// Numbers
//==============================================================================

//------------------------------------------------------------------------------
// Returns (value - from) / length in f0, at least 0 and at most 1
//------------------------------------------------------------------------------
fnc Progress(EE a0, EE a1, EE a2)                       // value, from, length
{
    subu t0, a0, a1
    mtc1 t0, f0
    cvt.s.w f0, f0
    mtc1 a2, f1
    cvt.s.w f1, f1
    div.s f0, f0, f1
    mtc1 zero, f1
    max.s f0, f0, f1
    setfpr f1, :Float.1
    min.s f0, f0, f1
}


//------------------------------------------------------------------------------
// Slow at both ends: returns t * t * (3 - 2 * t) in f0
//------------------------------------------------------------------------------
fnc Smooth(COP1 f12)
{
    setfpr f0, $40400000                    // 3
    sub.s f0, f0, f12
    sub.s f0, f0, f12
    mul.s f1, f12, f12
    mul.s f0, f0, f1
}
