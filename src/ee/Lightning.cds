/*******************************************************************************
 Browser - lightning between two places of the screen

 The orb reaches out with it: it grabs the menu, and throws out what comes instead. A strike
 keeps its shape for a few frames, but always some of its corners jump.
 ******************************************************************************/

define Strike.Count         23              // 6 for the rows of the menu, then one for each thing
define Strike.Corners       26              // 17 for the strike, 9 for its fork
define Strike.Fork          $88
define Strike.Reach         $42500000       // 52: where strikes leave the orb


//------------------------------------------------------------------------------
fnc InitLightning(void) \s0,s1
{
    setreg s0, :Strike.Jags
    for (s1 = 0; s1 < 1472; s1++)           // Strike.Count * $100 bytes
    {
        call RandomSide()
        swc1 f0, $0(s0)
        addiu s0, s0, 4
    }
}


//------------------------------------------------------------------------------
// One strike, as bright as SetFade says
//------------------------------------------------------------------------------
fnc DrawStrike(EE a0, COP1 f12, COP1 f13, COP1 f14, COP1 f15) \s0,s1,s2,f20,f21,f22,f23
{                                                       // number, from x and y, to x and y
    setreg t0, :Strike.Seen
    lw t1, $0(t0)
    addiu t1, t1, 1
    sw t1, $0(t0)
    mov.s f20, f12
    mov.s f21, f13
    sub.s f22, f14, f12                     // f22, f23 = the way
    sub.s f23, f15, f13
    setreg s0, :Strike.Jags
    sll t0, a0, 8
    addu s0, s0, t0

    s1 = s0
    for (s2 = 0; s2 < :Strike.Corners; s2++)
    {
        call Random()
        andi t0, v0, 3
        if (t0 == zero)
        {
            call RandomSide()
            swc1 f0, $0(s1)
            call RandomSide()
            swc1 f0, $4(s1)
        }

        addiu s1, s1, 8
    }

    setreg s1, :Orb.Path
    add.s f0, f20, f22
    add.s f1, f21, f23
    swc1 f20, $0(s1)
    swc1 f21, $4(s1)
    swc1 f0, $80(s1)
    swc1 f1, $84(s1)
    mul.s f0, f22, f22
    mul.s f1, f23, f23
    add.s f0, f0, f1
    sqrt.s f0, f0
    setfpr f1, $3c03126f                    // 0.008: a long one has larger corners
    mul.s f12, f0, f1
    setfpr f1, $3e800000                    // 0.25
    max.s f12, f12, f1
    call BreakPath(s1, s0, 8, f12)

    call SetBlend(:Blend.Add)
    call DrawBands(s1, 17, :Bands.StrikeGlow, 2)
    call DrawBands(s1, 17, :Bands.Strike, 2)


    call SetColor($60ffb060)                // light where it strikes
    add.s f12, f20, f22
    add.s f13, f21, f23
    setfpr f14, $428c0000                   // 70
    call DrawIcon(:Glow.Icon, f12, f13, f14)


    //---------------------------------------------------------------- fork
    setreg s1, :Orb.Path
    lwc1 f0, $30(s1)                        // from its point 6
    lwc1 f1, $34(s1)
    setreg s1, :Orb.ForkPath
    swc1 f0, $0(s1)
    swc1 f1, $4(s1)
    lwc1 f2, $0(s0)                         // to the side by a corner that nothing else uses
    setfpr f3, $3ee66666                    // 0.45
    mul.s f2, f2, f3
    setfpr f3, $3eae147b                    // 0.34
    mul.s f4, f22, f3
    mul.s f5, f23, f2
    sub.s f4, f4, f5
    add.s f0, f0, f4
    mul.s f4, f23, f3
    mul.s f5, f22, f2
    add.s f4, f4, f5
    add.s f1, f1, f4
    swc1 f0, $40(s1)
    swc1 f1, $44(s1)
    addiu a1, s0, :Strike.Fork
    setfpr f12, $3f333333                   // 0.7
    call BreakPath(s1, a1, 4, f12)
    call DrawBands(s1, 9, :Bands.ForkGlow, 2)
    call DrawBands(s1, 9, :Bands.Fork, 2)
    call SetBlend(:Blend.Mix)
}


//------------------------------------------------------------------------------
// The same from the surface of the orb
//------------------------------------------------------------------------------
fnc StrikeFromOrb(EE a0, COP1 f14, COP1 f15) \s0        // number, to x and y
{
    s0 = a0
    setfpr f12, :Wheel.RimX
    setfpr f13, :Wheel.Middle
    sub.s f0, f14, f12
    sub.s f1, f15, f13
    mul.s f2, f0, f0
    mul.s f3, f1, f1
    add.s f2, f2, f3
    sqrt.s f2, f2
    setfpr f3, :Strike.Reach
    c.lt.s f2, f3                           // it is in the orb already
    nop
    bc1t :StrikeFromOrb.end
    nop

    div.s f3, f3, f2
    mul.s f0, f0, f3
    mul.s f1, f1, f3
    add.s f12, f12, f0
    add.s f13, f13, f1
    call DrawStrike(s0, f12, f13, f14, f15)

    StrikeFromOrb.end:
}

Bands.StrikeGlow:
    hexfloat -11
    hexcode $00ff4408
    hexfloat 0
    hexcode $58ff7424
    hexfloat 0
    hexcode $58ff7424
    hexfloat 11
    hexcode $00ff4408

Bands.Strike:                               // white in the middle
    hexfloat -2.6
    hexcode $00ffa848
    hexfloat 0
    hexcode $80fffff8
    hexfloat 0
    hexcode $80fffff8
    hexfloat 2.6
    hexcode $00ffa848
