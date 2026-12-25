/*******************************************************************************
 Browser - the orb lights up at the start, and collapses when a game starts

 It begins in the middle of a dark screen: the rings lie flat on the ground below the orb. The
 orb flickers, and they twitch. Then it strikes and stays lit: its lightning grabs the rings,
 pulls them up around it and makes them orbit.
 Meanwhile the drive looks at the disc. As soon as that is known, the camera moves back out
 of the orb and the menu appears, or the orb collapses into a point and the game starts.
 Var.Act has the act that runs, UpdatePower goes on to the next one.

 Nothing starts before the services of the IOP are ready: the sound belongs to the light.
 The flicker is also in the sample of Sound.Ignite, so both have the same times.
 ******************************************************************************/

define Ignite.Full          94              // frames: from here on the orb stays lit
define Ignite.Frames        172             // the earliest end
define Back.Frames          80
define Back.Items           34              // the items of the menu start to come up
define Collapse.In          14              // frames: the orb falls into itself
define Collapse.Point       46              // it is a point; the flash

define Near.Size            $3fa66666       // 1.3: the orb while it lights up
define Near.X               $43a00000       // 320
define Near.Y               $434c0000       // 204

define Ground.Depth         $42ac0000       // 86: from the middle of the orb down to the ground
define Ground.Tumble        $3e43fe5d       // 0.1914 turns: a ring that lies flat, seen from here
define Magnet.Rise          36              // frames until a ring is up
define Magnet.Later         7               // the outer one follows
define Magnet.End           150             // from here on the rings turn as fast as always


//==============================================================================
// Acts
//==============================================================================

//------------------------------------------------------------------------------
// The kernel starts the browser with "PowerOn" behind its path when the console was
// switched on, and without it when a game has ended.
//------------------------------------------------------------------------------
fnc LookAtArgs(void)
{
    setreg t0, :Args
    lw t1, $0(t0)
    if (t1 == 2)
    {
        lw a0, $8(t0)
        call SameText(a0, :Text.PowerOn)
        setreg t0, :Vars
        sw v0, :Var.PowerOn(t0)
    }
}

string Text.PowerOn "PowerOn"


//------------------------------------------------------------------------------
// Runs once a frame
//------------------------------------------------------------------------------
fnc UpdatePower(void) \s0
{
    setreg s0, :Vars
    lw t0, :Var.Act(s0)
    if (t0 == :Act.Menu)
    {
        return
    }

    lw t1, :Var.Held(s0)
    if (t1 != zero)                         // a button leaves the disc to the user
    {
        sw zero, :Var.PowerOn(s0)
    }

    lw t1, :Var.ActFrame(s0)
    addiu t1, t1, 1
    sw t1, :Var.ActFrame(s0)
    call MoveRings()
    lw t0, :Var.Act(s0)
    lw t1, :Var.ActFrame(s0)

    if (t0 == :Act.Dark)
    {
        call ServicesReady()
        if (v0 != zero)
        {
            call PlaySound(:Sound.Ignite)
            call StartAct(:Act.Ignite)
        }

        return
    }

    if (t0 == :Act.Back)
    {
        if (t1 >= :Back.Frames)
        {
            call StartAct(:Act.Menu)
        }

        return
    }

    if (t0 == :Act.Collapse)                // UpdateStart does the rest
    {
        return
    }

    call UpdateLight()
    lw t1, :Var.ActFrame(s0)
    if (t1 < :Ignite.Frames)
    {
        return
    }

    call WhatNext()
    if (v0 == :Act.Back)
    {
        call PlaySound(:Sound.Boot)
        call StartAct(:Act.Back)
        return
    }

    if (v0 == :Act.Collapse)
    {
        addiu t0, zero, :Stage.Start        // as if the orb had the menu already
        sw t0, :Var.Stage(s0)
        addiu t0, zero, :View.Wheel
        sw t0, :Var.View(s0)
        call StartAct(:Act.Collapse)
    }
}


//------------------------------------------------------------------------------
fnc StartAct(EE a0)                                     // one of the Act numbers
{
    setreg t0, :Vars
    sw a0, :Var.Act(t0)
    sw zero, :Var.ActFrame(t0)
}


//------------------------------------------------------------------------------
// Returns 1 if the browser is connected to the drive, the cards and the sound chip. With a
// boot ROM the IOP is not the browser's, and there is nothing to wait for.
//------------------------------------------------------------------------------
fnc ServicesReady(void)
{
    setreg t0, :Vars
    lw t0, :Var.Mailbox(t0)
    if (t0 != zero)
    {
        return 1
    }

    call DriveReady()
    setreg t0, :Card
    lw t0, :Card.Step(t0)
    sltu t0, zero, t0
    and v0, v0, t0
    setreg t0, :Sound
    lw t0, :Sound.Step(t0)
    sltiu t0, t0, :Sound.Ready
    xori t0, t0, 1
    and v0, v0, t0
}


//------------------------------------------------------------------------------
// Returns what follows on the light: Act.Back, Act.Collapse, or 0 as long as the drive still
// looks at the disc. Only after power on a game starts by itself.
//------------------------------------------------------------------------------
fnc WhatNext(void)
{
    setreg t0, :Vars
    lw t1, :Var.PowerOn(t0)
    lw t2, :Var.Mailbox(t0)
    if (t1 == zero)
    {
        return :Act.Back
    }

    if (t2 != zero)
    {
        return :Act.Back
    }

    setreg t0, :Disc
    lw t1, :Disc.Type(t0)
    addiu t2, t1, -1                        // Type.Checking to Type.CheckingLast
    sltiu t2, t2, 4
    if (t2 != zero)
    {
        return 0
    }

    addiu t2, t1, -18                       // Type.Ps2Cd to Type.Ps2Dvd
    sltiu t2, t2, 3
    if (t2 == zero)
    {
        return :Act.Back
    }

    lw t1, :Disc.IdState(t0)
    if (t1 == :Id.Reading)
    {
        return 0
    }

    call GameReady()
    if (v0 == zero)
    {
        return :Act.Back
    }

    return :Act.Collapse
}


//------------------------------------------------------------------------------
// The light jumps up with the flicker, and goes out like a hot wire
//------------------------------------------------------------------------------
fnc UpdateLight(void) \f20
{
    setreg t0, :Vars
    lw t1, :Var.ActFrame(t0)
    setreg t2, :Power.Flicker
    mtc1 zero, f20

    UpdateLight.row:
        lw t3, $0(t2)
        if (t1 >= t3)
        {
            lwc1 f20, $4(t2)
            addiu t2, t2, 8
            setreg t4, :Power.Flicker.end
            bne t2, t4, :UpdateLight.row
            nop
        }

    if (t1 < :Ignite.Full)                  // never quite the same
    {
        call RandomSide()
        abs.s f0, f0
        setfpr f1, $3e99999a                // 0.3
        mul.s f0, f0, f1
        setfpr f1, :Float.1
        sub.s f0, f1, f0
        mul.s f20, f20, f0
    }

    setreg t0, :Vars
    lwc1 f1, :Var.Light(t0)
    sub.s f2, f20, f1
    setfpr f0, $3e8f5c29                    // 0.28
    mul.s f2, f2, f0
    add.s f1, f1, f2
    max.s f0, f1, f20
    swc1 f0, :Var.Light(t0)
}

Power.Flicker:                              // from this frame on: how bright. 1 at Ignite.Full
    hexcode 12
    hexfloat 0.35
    hexcode 15
    hexfloat 0.03
    hexcode 30
    hexfloat 0.5
    hexcode 34
    hexfloat 0.06
    hexcode 37
    hexfloat 0.6
    hexcode 42
    hexfloat 0.03
    hexcode 58
    hexfloat 0.7
    hexcode 61
    hexfloat 0.15
    hexcode 64
    hexfloat 0.8
    hexcode 70
    hexfloat 0.25
    hexcode 73
    hexfloat 0.9
    hexcode 78
    hexfloat 0.2
    hexcode 82
    hexfloat 0.5
    hexcode 90
    hexfloat 0.3
    hexcode 94
    hexfloat 1
Power.Flicker.end:


//==============================================================================
// Rings
//==============================================================================

//------------------------------------------------------------------------------
// Until the orb stays lit the rings lie on the ground and only twitch with the flicker. Then
// they rise. Their turning starts from there, much faster than usual at first; UpdateOrb adds
// the usual speed, this function what is missing or more.
//------------------------------------------------------------------------------
fnc MoveRings(void) \s0,s1,f20,f21
{
    setreg s0, :Vars
    lw t0, :Var.Act(s0)
    lw t1, :Var.ActFrame(s0)
    if (t0 == :Act.Ignite)
    {
        if (t1 < :Ignite.Full)
        {
            t0 = 0
        }
    }

    if (t0 == :Act.Dark)
    {
        lwc1 f20, :Var.Light(s0)
        call LayRing(0, f20)
        call LayRing(1, f20)
        lw t1, :Var.ActFrame(s0)            // a trace of them shows without any light
        lw t0, :Var.Act(s0)
        if (t0 == :Act.Dark)
        {
            t1 = 0
        }

        call Progress(t1, 0, 30)
        setfpr f1, $3e23d70a                // 0.16
        mul.s f0, f0, f1
        setreg t0, :Rings.Least
        swc1 f0, $0(t0)
        return
    }

    setreg t0, :Rings.Least
    sw zero, $0(t0)
    lw t0, :Var.Magnet(s0)
    if (t0 >= :Magnet.End)
    {
        return
    }

    addiu t0, t0, 1
    sw t0, :Var.Magnet(s0)

    for (s1 = 0; s1 < 2; s1++)              // up
    {
        addiu t0, zero, :Magnet.Later
        mult s1, t0
        mflo t0
        lw a0, :Var.Magnet(s0)
        subu a0, a0, t0
        call Progress(a0, 2, :Magnet.Rise)
        mov.s f12, f0
        call Smooth(f12)
        setfpr f1, :Float.1
        sub.s f0, f1, f0
        setfpr f1, :Ground.Depth
        mul.s f0, f0, f1
        setreg t0, :Rings.Drop
        sll t1, s1, 2
        addu t0, t0, t1
        swc1 f0, $0(t0)
    }

    lw a0, :Var.Magnet(s0)                  // f21 = times the usual speed, less 1
    call Progress(a0, 0, 24)
    mov.s f20, f0
    addiu t0, zero, :Magnet.End
    lw t1, :Var.Magnet(s0)
    subu a0, t0, t1
    call Progress(a0, 0, 126)               // Magnet.End - 24
    mul.s f0, f0, f0
    setfpr f1, $41100000                    // 9
    mul.s f0, f0, f1
    setfpr f1, :Float.1
    add.s f0, f0, f1
    mul.s f0, f0, f20
    sub.s f21, f0, f1

    for (s1 = 5; s1 < 11; s1++)             // Orb.Speeds of both rings
    {
        sll t0, s1, 2
        setreg t1, :Orb.Speeds
        addu t1, t1, t0
        lwc1 f0, $0(t1)
        mul.s f0, f0, f21
        setreg t1, :Orb.Phases
        addu t1, t1, t0
        lwc1 f1, $0(t1)
        add.s f1, f1, f0
        swc1 f1, $0(t1)
    }
}


//------------------------------------------------------------------------------
// Puts a ring on the ground. The brighter the orb, the more it shakes and hops.
//------------------------------------------------------------------------------
fnc LayRing(EE a0, COP1 f12) \s0,s1,f20                 // ring, light of the orb
{
    s0 = a0
    mov.s f20, f12
    addiu t0, zero, 3                       // tumble, lean and spin of the ring: from phase 5
    mult s0, t0
    mflo t0
    sll t0, t0, 2
    setreg s1, :Orb.Phases
    addu s1, s1, t0
    call RandomSide()
    mul.s f0, f0, f20
    setfpr f1, $3c449ba6                    // 0.012
    mul.s f0, f0, f1
    setfpr f1, :Ground.Tumble
    add.s f0, f0, f1
    swc1 f0, $14(s1)
    call RandomSide()
    mul.s f0, f0, f20
    setfpr f1, $3c23d70a                    // 0.01
    mul.s f0, f0, f1
    swc1 f0, $18(s1)

    call RandomSide()
    abs.s f0, f0
    mul.s f0, f0, f20
    setfpr f1, $41100000                    // 9
    mul.s f0, f0, f1
    setfpr f1, :Ground.Depth
    sub.s f0, f1, f0
    setreg t0, :Rings.Drop
    sll t1, s0, 2
    addu t0, t0, t1
    swc1 f0, $0(t0)
}


//==============================================================================
// Pictures
//==============================================================================

//------------------------------------------------------------------------------
// The whole frame, as long as there is no menu
//------------------------------------------------------------------------------
fnc DrawPowerScene(void)
{
    setreg t0, :Vars
    lw t0, :Var.Act(t0)
    if (t0 == :Act.Back)
    {
        call DrawBack()
        return
    }

    call Darken(128)
    setreg t0, :Vars
    lw t1, :Var.Act(t0)
    if (t1 == :Act.Dark)
    {
        return
    }

    setfpr f12, :Near.Size
    setfpr f13, :Near.X
    setfpr f14, :Near.Y
    call SetCamera(f12, f13, f14)
    setreg t0, :Vars
    lw t1, :Var.Act(t0)
    if (t1 == :Act.Ignite)
    {
        call DrawIgnition()
    }
    else
    {
        lw t1, :Var.Dark(t0)                // the light on the ground goes with the orb
        addiu t2, zero, :Collapse.Point
        subu a0, t2, t1
        call Progress(a0, 0, :Collapse.Point)
        mfc1 a0, f0
        call DrawGround(a0)
        setreg t0, :Vars
        lw a0, :Var.Dark(t0)
        call DrawCollapse(a0)
    }

    call ResetCamera()
}


//------------------------------------------------------------------------------
fnc Darken(EE a0)                                       // 0 = not at all, 128 = black
{
    if (a0 > 128)
    {
        a0 = 128
    }

    sll a0, a0, 24
    call SetColor(a0)
    call SetBlend(:Blend.Mix)
    call DrawRect(0, 0, 640, 448)
}


//------------------------------------------------------------------------------
fnc DrawReflection(void)
{
    setreg t0, :Vars
    lw t0, :Var.Dark(t0)
    if (t0 != zero)
    {
        return
    }

    call SetFloor(1)
    call DrawOrb($3e2e147b)                 // 0.17
    call SetFloor(0)
}


//------------------------------------------------------------------------------
fnc DrawIgnition(void) \s0,s1,s2,f20
{
    setreg s0, :Vars
    lwc1 f20, :Var.Light(s0)
    lw s1, :Var.ActFrame(s0)

    setfpr f0, $3f000000                    // 0.5: the light around it
    mul.s f0, f20, f0
    mfc1 a0, f0
    setfpr f12, $43a50000                   // 330
    call DrawGlow(a0, $60ff5030, f12)
    lw a0, :Var.Light(s0)
    call DrawGround(a0)
    lw a0, :Var.Light(s0)
    call DrawOrb(a0)

    setfpr f0, $3ee66666                    // 0.45: sparks jump off while it is bright
    c.lt.s f20, f0
    nop
    bc1t :DrawIgnition.flash
    nop

    if (s1 < 112)
    {
        srl s2, s1, 2                       // each one is there for 4 frames
        lw a0, :Var.Light(s0)
        call SetFade(a0)
        call StrikeAround(0, s2)
        if (s1 >= 60)
        {
            addiu a1, s2, 40
            call StrikeAround(1, a1)
        }

    }

    if (s1 < 126)                           // Ignite.Full + 32: until they are up
    {
        srl s2, s1, 2
        lw a0, :Var.Light(s0)
        call SetFade(a0)
        addiu a1, s2, 200
        call StrikeRing(4, a1, 1)
        if (s1 >= :Ignite.Full)
        {
            addiu a1, s2, 80
            call StrikeRing(2, a1, 0)
            addiu a1, s2, 121
            call StrikeRing(3, a1, 1)
        }
    }

    DrawIgnition.flash:
        if (s1 >= :Ignite.Full)
        {
            addiu t0, zero, 124             // Ignite.Full + 30
            subu a0, t0, s1
            call Progress(a0, 0, 30)
            mul.s f0, f0, f0
            mfc1 a0, f0
            setfpr f12, $44020000           // 520
            call DrawGlow(a0, $80ff5868, f12)
        }

        call DrawOrbLight()
}


//------------------------------------------------------------------------------
// The soft light, in the middle of the orb
//------------------------------------------------------------------------------
fnc DrawGlow(EE a0, EE a1, COP1 f12) \s0,f20            // float: how visible, color, size
{
    s0 = a1
    mov.s f20, f12
    call SetFade(a0)
    call SetColor(s0)
    call SetBlend(:Blend.Add)
    setfpr f12, :Wheel.RimX
    setfpr f13, :Wheel.Middle
    mov.s f14, f20
    call DrawIcon(:Glow.Icon, f12, f13, f14)
    call SetBlend(:Blend.Mix)
    call SetFade(:Float.1)
}


//------------------------------------------------------------------------------
// Returns a place around the orb in f12, f13. The same number is always the same direction.
//------------------------------------------------------------------------------
fnc PlaceAround(EE a0, COP1 f12) \f20,f21,f22           // number, distance
{
    mov.s f20, f12
    mtc1 a0, f21
    cvt.s.w f21, f21
    setfpr f0, $3ec3910c                    // 0.381966 turns: never the same direction again
    mul.s f21, f21, f0
    mov.s f12, f21
    call Sine(f12)
    mul.s f22, f0, f20
    setfpr f0, $3e800000                    // 0.25
    add.s f12, f21, f0
    call Sine(f12)
    mul.s f0, f0, f20
    setfpr f12, :Wheel.RimX
    add.s f12, f12, f0
    setfpr f13, :Wheel.Middle
    add.s f13, f13, f22
}


//------------------------------------------------------------------------------
// A strike from the orb into the dark
//------------------------------------------------------------------------------
fnc StrikeAround(EE a0, EE a1) \s0,s1,f20,f21           // number of the strike, of the direction
{
    s0 = a0
    s1 = a1
    setfpr f12, $42780000                   // 62: its surface
    call PlaceAround(s1, f12)
    mov.s f20, f12
    mov.s f21, f13
    setfpr f12, $42e00000                   // 112
    call PlaceAround(s1, f12)
    mov.s f14, f12
    mov.s f15, f13
    call DrawStrike(s0, f20, f21, f14, f15)
    call DrawSpark(f20, f21)
}


//------------------------------------------------------------------------------
// A strike from the orb to one of the rings, as long as they are below it
//------------------------------------------------------------------------------
fnc StrikeRing(EE a0, EE a1, EE a2) \s0,f20,f21,f22,f23 // number of the strike, of the direction,
{                                           // ring
    s0 = a0
    setreg t0, :Rings.Drop
    setfpr f12, $429a0000                   // 77 and 91, as in Rings.Table
    if (a2 != zero)
    {
        addiu t0, t0, 4
        setfpr f12, $42b60000               // 91
    }

    lwc1 f22, $0(t0)
    call PlaceAround(a1, f12)
    mov.s f20, f12
    setfpr f0, :Wheel.Middle                // flat on the ground
    sub.s f1, f13, f0
    setfpr f2, $3ebd70a4                    // 0.37
    mul.s f1, f1, f2
    add.s f21, f1, f22
    setfpr f1, :Wheel.RimX                  // from the surface of the ball: 60
    sub.s f22, f20, f1
    mul.s f2, f22, f22
    mul.s f3, f21, f21
    add.s f2, f2, f3
    sqrt.s f2, f2
    setfpr f3, $42700000                    // 60
    div.s f3, f3, f2
    mul.s f22, f22, f3
    mul.s f23, f21, f3
    add.s f22, f22, f1
    add.s f23, f23, f0
    add.s f21, f21, f0
    call DrawStrike(s0, f22, f23, f20, f21)
    call DrawSpark(f22, f23)
}


//------------------------------------------------------------------------------
// The light of the orb on the ground
//------------------------------------------------------------------------------
fnc DrawGround(EE a0)                                   // float: how bright
{
    call SetFade(a0)
    call SetColor($58ff5838)
    call SetBlend(:Blend.Add)
    call DrawImage(:Texture.Icons, :Ground.Light)
    call SetBlend(:Blend.Mix)
    call SetFade(:Float.1)
}

Ground.Light:                               // as Room.Background
    hexfloat -76
    hexfloat 268
    hexfloat 380
    hexfloat 128
    hexfloat 384
    hexfloat 0
    hexfloat 64
    hexfloat 64


//------------------------------------------------------------------------------
// Light over the end of a strike, as bright as SetFade says
//------------------------------------------------------------------------------
fnc DrawSpark(COP1 f12, COP1 f13) \f20,f21
{
    mov.s f20, f12
    mov.s f21, f13
    call SetColor($60ff6880)
    call SetBlend(:Blend.Add)
    setfpr f14, $42300000                   // 44
    call DrawIcon(:Glow.Icon, f20, f21, f14)
    setfpr f14, $41d00000                   // 26
    call DrawIcon(:Glow.Icon, f20, f21, f14)
    call SetBlend(:Blend.Mix)
}


//------------------------------------------------------------------------------
// The camera moves back out of the orb, and the light of the orb reaches the room
//------------------------------------------------------------------------------
fnc DrawBack(void) \s0
{
    setreg s0, :Vars
    call BackCamera($3feccccd)              // 1.85: what is behind the orb must fill the screen
    call SetFade(:Float.1)
    call SetColor(:Color.White)
    call SetBlend(:Blend.Mix)
    call DrawImage(:Texture.Environment, :Room.Background)
    call DrawFloorLights()
    call SetColor(:Color.White)
    call DrawImage(:Texture.Logo, :Room.Logo)

    call BackCamera($3e99999a)              // 0.3: Near.Size - 1
    call DrawReflection()
    call DrawMenu()
    call ResetCamera()

    lw t0, :Var.ActFrame(s0)
    addiu t1, zero, 64
    subu a0, t1, t0
    call Progress(a0, 0, 64)
    setfpr f1, $43000000                    // 128
    mul.s f0, f0, f1
    cvt.w.s f0, f0
    mfc1 a0, f0
    call Darken(a0)

    call BackCamera($3e99999a)              // 0.3
    lw t0, :Var.ActFrame(s0)                // the light on the ground gives way to the room
    addiu t1, zero, 24
    subu a0, t1, t0
    call Progress(a0, 0, 24)
    mfc1 a0, f0
    call DrawGround(a0)
    call DrawOrb(:Float.1)
    call DrawOrbLight()
    call ResetCamera()

    lw a0, :Var.ActFrame(s0)
    call Progress(a0, 50, 30)
    mfc1 a0, f0
    call SetMaster(a0)
    call DrawFooter()
    call SetMaster(:Float.1)
}

Room.Background:                            // on the screen: left, top, width, height; in the
    hexfloat 0                              // texture
    hexfloat 0
    hexfloat 640
    hexfloat 448
    hexfloat 0
    hexfloat 0
    hexfloat 768
    hexfloat 512

Room.Logo:
    hexfloat 136.5625
    hexfloat 12.8125
    hexfloat 384
    hexfloat 89.6875
    hexfloat 0
    hexfloat 0
    hexfloat 512
    hexfloat 128


//------------------------------------------------------------------------------
// Where the camera is in this frame of Act.Back
//------------------------------------------------------------------------------
fnc BackCamera(EE a0) \f20                              // float: how much larger all is at first
{
    mtc1 a0, f20
    setreg t0, :Vars
    lw a0, :Var.ActFrame(t0)
    call Progress(a0, 0, :Back.Frames)
    mov.s f12, f0
    call Smooth(f12)
    setfpr f1, :Float.1
    sub.s f0, f1, f0                        // f0 = the way that is left
    mul.s f12, f20, f0
    add.s f12, f12, f1
    setfpr f13, $434e0000                   // Near.X - Wheel.RimX
    mul.s f13, f13, f0
    setfpr f1, :Wheel.RimX
    add.s f13, f13, f1
    setfpr f14, $c2100000                   // Near.Y - Wheel.Middle
    mul.s f14, f14, f0
    setfpr f1, :Wheel.Middle
    add.s f14, f14, f1
    call SetCamera(f12, f13, f14)
}


//------------------------------------------------------------------------------
// The orb swells, then falls into itself and drags the lightning along. A flash is left.
//------------------------------------------------------------------------------
fnc DrawCollapse(EE a0) \s0,s1,s2,f20,f21               // frames since it began
{
    s0 = a0
    if (s0 >= :Collapse.Point)
    {
        goto :DrawCollapse.flash
    }

    call Progress(s0, 0, :Collapse.In)
    setfpr f1, $bdcccccd                    // -0.1
    mul.s f21, f0, f1
    call Progress(s0, :Collapse.In, 32)
    mov.s f20, f0                           // f20 = how far it has fallen
    mul.s f0, f20, f20
    mul.s f0, f0, f20
    setfpr f1, $3f8a3d71                    // 1.08: a little of it is left for the flash
    mul.s f0, f0, f1
    add.s f21, f21, f0
    mfc1 a0, f21
    call SetPull(a0)
    call DrawOrb(:Float.1)
    call SetPull(0)

    setfpr f0, $3f666666                    // 0.9: the core gets hot
    mul.s f0, f20, f0
    mfc1 a0, f0
    setfpr f1, $435c0000                    // 220
    mul.s f1, f1, f20
    setfpr f12, $43960000                   // 300
    sub.s f12, f12, f1
    call DrawGlow(a0, $80ff6078, f12)

    if (s0 >= 4)
    {
        srl s2, s0, 2
        for (s1 = 0; s1 < 4; s1++)
        {
            call StrikeInto(s1, s2, f20)
            addiu s2, s2, 30
        }
    }

    return

    DrawCollapse.flash:
        addiu t0, zero, 64                  // Collapse.Point + 18
        subu a0, t0, s0
        call Progress(a0, 0, 18)
        mul.s f20, f0, f0                   // f20 = what is left of the flash
        mtc1 zero, f1
        c.eq.s f20, f1
        nop
        bc1t :DrawCollapse.end
        nop

        mfc1 a0, f20
        setfpr f12, $43b40000               // 360
        mul.s f12, f12, f20
        call DrawGlow(a0, $80ff5870, f12)

        mfc1 a0, f20                        // and a line of light through it
        call SetFade(a0)
        call SetColor($80ff78a0)
        call SetBlend(:Blend.Add)
        call BeginImages(:Texture.Icons)
        setfpr f14, $441b0000               // 620
        mul.s f14, f14, f20
        setfpr f15, $41800000               // 16
        mul.s f15, f15, f20
        setfpr f2, $3f000000                // 0.5
        mul.s f0, f14, f2
        setfpr f12, :Wheel.RimX
        sub.s f12, f12, f0
        mul.s f0, f15, f2
        setfpr f13, :Wheel.Middle
        sub.s f13, f13, f0
        setfpr f16, $43c00000               // 384: the light in the icon texture
        mtc1 zero, f17
        setfpr f18, :Float.64
        setfpr f19, :Float.64
        call PutImage(f12, f13, f14, f15, f16, f17, f18, f19)
        call SetBlend(:Blend.Mix)
        call SetFade(:Float.1)

    DrawCollapse.end:
}


//------------------------------------------------------------------------------
// A strike from the dark into the orb. The further the orb has fallen, the nearer it starts.
//------------------------------------------------------------------------------
fnc StrikeInto(EE a0, EE a1, COP1 f12) \s0,s1,f20,f21,f22
{                                                       // number of the strike, of the direction,
    s0 = a0                                             // how far the orb has fallen
    s1 = a1
    setfpr f0, :Float.1
    sub.s f20, f0, f12                      // f20 = what is left of the orb
    mfc1 a0, f0
    call SetFade(a0)
    setfpr f12, $43480000                   // 200: it comes from outside the screen
    mul.s f12, f12, f20
    setfpr f0, $41c00000                    // 24
    add.s f12, f12, f0
    call PlaceAround(s1, f12)
    mov.s f21, f12
    mov.s f22, f13
    setfpr f12, $42380000                   // 46
    mul.s f12, f12, f20
    call PlaceAround(s1, f12)
    mov.s f14, f12
    mov.s f15, f13
    call DrawStrike(s0, f21, f22, f14, f15)
    call DrawSpark(f21, f22)
    call SetFade(:Float.1)
}
