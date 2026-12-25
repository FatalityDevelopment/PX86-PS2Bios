/*******************************************************************************
 Browser - the orb: a ball of liquid with lightning in it

 Nothing here is a finished picture, and nothing repeats: random numbers drive all of it.

 - Liquid.  Four grids of points swing at speeds of their own. Smooth surfaces through them
            make two fields of 64 x 64: light that drifts inside, and the ripples. The
            ripples bend the reflection of two lamps. Both are textures, new in every frame,
            that wrap a ball whose outline sways.
 - Bolts.   They strike from the middle to the surface, in front or behind, fork, flicker
            and die.

 The body is translucent: what lies behind it is drawn first and shows through. Rings.cds
 draws the metal rings around it. With the mirror of Draw.cds on, all of it is drawn once
 more, on the floor.
 ******************************************************************************/

define Orb.Radius           $42800000       // 64
define Orb.Segments         64              // of the outline; one point more, as it closes

define Node.Phase           $00             // a point of a grid: where it is in its swing, 0 to 1
define Node.Speed           $04             // per frame
define Node.Value           $08
define Node.Next            $10
define Node.Count           652             // of all grids

define Grid.Nodes           $00             // row of Orb.Grids
define Grid.Width           $04             // points in a row of the grid
define Grid.Shift           $08             // 1 << shift texels lie between two points
define Grid.Out             $0c             // row of texels to add to
define Grid.Gain            $10
define Grid.Next            $14

define Outline.Cos          $00             // point of the outline: direction, place
define Outline.Sin          $04
define Outline.X            $08             // from the middle
define Outline.Y            $0c
define Outline.Next         $10

define Bolt.Age             $00             // frames
define Bolt.Life            $04
define Bolt.StartX          $08
define Bolt.StartY          $0c
define Bolt.EndX            $10
define Bolt.EndY            $14
define Bolt.Front           $18             // 1 = strikes the near side
define Bolt.Forks           $20             // how far the ends of the two forks are from its own
define Bolt.Jags            $30             // 17 pairs, -1 to 1
define Bolt.ForkJags        $c0             // 9 pairs for each fork
define Bolt.Next            $180
define Bolt.Count           9


//==============================================================================
// Numbers
//==============================================================================

//------------------------------------------------------------------------------
// Returns 32 random bits. The same number comes again after 4 billion others.
//------------------------------------------------------------------------------
fnc Random(void)
{
    setreg t9, :Orb.Random
    lw v0, $0(t9)
    sll t8, v0, 13
    xor v0, v0, t8
    srl t8, v0, 17
    xor v0, v0, t8
    sll t8, v0, 5
    xor v0, v0, t8
    sw v0, $0(t9)
}


//------------------------------------------------------------------------------
// Returns a random number from -1 to 1 in f0. Changes only f0, f1, t8, t9 and v0.
//------------------------------------------------------------------------------
fnc RandomSide(void)
{
    call Random()
    sra v0, v0, 8
    mtc1 v0, f0
    cvt.s.w f0, f0
    setfpr f1, $34000000                    // 2 to the power of -23
    mul.s f0, f0, f1
}


//------------------------------------------------------------------------------
// Returns the sine of an angle in turns in f0. Keeps all but f0 to f3.
//------------------------------------------------------------------------------
fnc Sine(COP1 f12)
{
    add.s f0, f12, f12                      // to -0.5 to 0.5: whole turns do not matter
    cvt.w.s f1, f12
    cvt.s.w f1, f1
    sub.s f0, f12, f1
    add.s f1, f0, f0
    cvt.w.s f1, f1
    cvt.s.w f1, f1
    sub.s f0, f0, f1

    abs.s f1, f0                            // a parabola: 8 t - 16 t |t|
    setfpr f2, $3f000000                    // 0.5
    sub.s f1, f2, f1
    mul.s f0, f0, f1
    setfpr f2, $41800000                    // 16
    mul.s f0, f0, f2
    abs.s f1, f0                            // bent into a sine
    mul.s f1, f1, f0
    sub.s f1, f1, f0
    setfpr f2, $3e666666                    // 0.225
    mul.s f1, f1, f2
    add.s f0, f0, f1
}


//------------------------------------------------------------------------------
// Returns the sine of one of the swings of Orb.Speeds in f0
//------------------------------------------------------------------------------
fnc Swing(EE a0)                                        // number
{
    setreg t0, :Orb.Phases
    sll t1, a0, 2
    addu t0, t0, t1
    lwc1 f12, $0(t0)
    call Sine(f12)
}


//------------------------------------------------------------------------------
// Turns a frame. No two have a common period.
//------------------------------------------------------------------------------
Orb.Speeds:
    hexfloat 0.0021                         // 0 to 2: the outline
    hexfloat 0.0029
    hexfloat 0.0043
    hexfloat 0.0013                         // 3, 4: the light inside
    hexfloat 0.0017
    hexfloat 0.0019                         // 5 to 7: the inner ring tumbles, leans, spins
    hexfloat -0.00083
    hexfloat 0.0037
    hexfloat -0.0023                        // 8 to 10: the outer one
    hexfloat 0.00061
    hexfloat -0.0031
    hexfloat 0.0011                         // 11 to 15: lights
    hexfloat 0.0016
    hexfloat 0.0024
    hexfloat 0.0007
    hexfloat 0.0033
Orb.Speeds.end:


//==============================================================================
// Start
//==============================================================================

fnc InitOrb(void) \s0,s1,f20,f21,f22
{
    setreg t0, :Orb.Random
    setreg t1, $2f6b1d59
    sw t1, $0(t0)

    setreg s0, :Orb.Nodes
    for (s1 = 0; s1 < :Node.Count; s1++)
    {
        call RandomSide()
        swc1 f0, :Node.Phase(s0)
        call NewSpeed(s0)
        addiu s0, s0, :Node.Next
    }

    setreg s0, :Orb.Phases
    for (s1 = 0; s1 < 16; s1++)
    {
        call RandomSide()
        swc1 f0, $0(s0)
        addiu s0, s0, 4
    }

    setreg s0, :Orb.Outline                 // directions
    for (s1 = 0; s1 <= :Orb.Segments; s1++)
    {
        mtc1 s1, f20
        cvt.s.w f20, f20
        setfpr f0, $3c800000                        // 0.015625
        mul.s f20, f20, f0
        mov.s f12, f20
        call Sine(f12)
        swc1 f0, :Outline.Sin(s0)
        setfpr f0, $3e800000                // 0.25
        add.s f12, f20, f0
        call Sine(f12)
        swc1 f0, :Outline.Cos(s0)
        addiu s0, s0, :Outline.Next
    }

    call AddArc(:Orb.Power, :Arc.Power)
    call InitWeights()
    call InitLamps()

    setreg t0, :Orb.Half                    // the first frame makes the light inside
    addiu t1, zero, 1
    sw t1, $0(t0)
    setreg t0, :Orb.Pixels                  // until then the surface mirrors nothing
    addiu t1, zero, $800
    InitOrb.clear:
        sq zero, $0(t0)
        addiu t1, t1, -1
        bne t1, zero, :InitOrb.clear
        addiu t0, t0, $10

    setreg s0, :Orb.Bolts
    for (s1 = 0; s1 < :Bolt.Count; s1++)    // the first ones strike one after the other
    {
        sll t0, s1, 3
        subu t0, zero, t0
        sw t0, :Bolt.Age(s0)
        sw zero, :Bolt.Life(s0)
        addiu s0, s0, :Bolt.Next
    }
}


//------------------------------------------------------------------------------
fnc NewSpeed(EE a0)                                     // node
{
    call RandomSide()
    setfpr f1, $3c0b4396                    // 0.0085
    mul.s f0, f0, f1
    swc1 f0, :Node.Speed(a0)
}


//------------------------------------------------------------------------------
// How much four neighbors in a grid count for 16 places between the middle two: cubic
// curves, so the surfaces have no edges
//------------------------------------------------------------------------------
fnc InitWeights(void) \s0,s1
{
    setreg s0, :Orb.Weights
    setfpr f10, $3e2aaaad                   // 0.1666667
    setfpr f11, $40400000                   // 3
    setfpr f13, :Float.1

    for (s1 = 0; s1 < 16; s1++)
    {
        mtc1 s1, f0
        cvt.s.w f0, f0
        setfpr f1, $3d800000                // 0.0625
        mul.s f0, f0, f1                    // f
        mul.s f1, f0, f0                    // f * f
        mul.s f2, f1, f0                    // f * f * f
        sub.s f3, f13, f0
        mul.s f4, f3, f3
        mul.s f4, f4, f3                    // (1 - f) to the power of 3
        mul.s f4, f4, f10
        swc1 f4, $0(s0)

        mul.s f5, f2, f11                   // 3 f3 - 6 f2 + 4
        mul.s f6, f1, f11
        sub.s f5, f5, f6
        sub.s f5, f5, f6
        setfpr f6, $40800000                // 4
        add.s f5, f5, f6
        mul.s f5, f5, f10
        swc1 f5, $4(s0)

        mul.s f2, f2, f10
        swc1 f2, $c(s0)
        add.s f4, f4, f5                    // the four are 1 together
        add.s f4, f4, f2
        sub.s f4, f13, f4
        swc1 f4, $8(s0)
        addiu s0, s0, $10
    }
}


//------------------------------------------------------------------------------
// What the surface mirrors. For a direction of -1 to 1 in 256 steps, across and down, the
// tables have the brightness of two lamps, 0 to 255: a window above, a light below.
//------------------------------------------------------------------------------
fnc InitLamps(void) \s0,s1,s2,f20
{
    setreg s0, :Orb.Lamps
    setreg s1, :Orb.LampShapes

    InitLamps.lamp:
        for (s2 = 0; s2 < 256; s2++)
        {
            addiu t0, s2, -128
            mtc1 t0, f0
            cvt.s.w f0, f0
            setfpr f1, $3c000000            // 0.0078125
            mul.s f0, f0, f1                // direction
            lwc1 f1, $0(s1)                 // middle
            lwc1 f2, $4(s1)                 // half the size
            lwc1 f3, $8(s1)                 // 1 / the width of its soft edge
            sub.s f0, f0, f1
            abs.s f0, f0
            sub.s f0, f2, f0
            mul.s f0, f0, f3
            setfpr f1, :Float.1
            add.s f0, f0, f1
            min.s f0, f0, f1
            mtc1 zero, f1
            max.s f12, f0, f1
            call Smooth(f12)
            setfpr f1, $437f0000            // 255
            mul.s f0, f0, f1
            cvt.w.s f0, f0
            mfc1 t0, f0
            sw t0, $0(s0)
            addiu s0, s0, 4
        }

        addiu s1, s1, $c
        setreg t0, :Orb.LampShapes.end
        bne s1, t0, :InitLamps.lamp
        nop
}

Orb.LampShapes:
    hexfloat -0.36                          // the window, across
    hexfloat 0.2
    hexfloat 9
    hexfloat -0.52                          // down
    hexfloat 0.1
    hexfloat 9
    hexfloat 0.22                           // the light below
    hexfloat 0.34
    hexfloat 4
    hexfloat 0.68
    hexfloat 0.05
    hexfloat 8
Orb.LampShapes.end:


//==============================================================================
// Movement
//==============================================================================

//------------------------------------------------------------------------------
// One frame further; draws nothing on the screen
//------------------------------------------------------------------------------
fnc UpdateOrb(void) \s0,s1
{
    setreg s0, :Orb.Phases
    setreg s1, :Orb.Speeds

    UpdateOrb.phase:
        lwc1 f0, $0(s0)
        lwc1 f1, $0(s1)
        add.s f0, f0, f1
        cvt.w.s f1, f0
        cvt.s.w f1, f1
        sub.s f0, f0, f1
        swc1 f0, $0(s0)
        addiu s1, s1, 4
        setreg t0, :Orb.Speeds.end
        bne s1, t0, :UpdateOrb.phase
        addiu s0, s0, 4

    setreg s0, :Orb.Nodes
    for (s1 = 0; s1 < :Node.Count; s1++)
    {
        lwc1 f0, :Node.Phase(s0)
        lwc1 f1, :Node.Speed(s0)
        add.s f0, f0, f1
        cvt.w.s f1, f0
        cvt.s.w f1, f1
        sub.s f12, f0, f1
        swc1 f12, :Node.Phase(s0)
        call Sine(f12)
        swc1 f0, :Node.Value(s0)
        addiu s0, s0, :Node.Next
    }

    for (s1 = 0; s1 < 4; s1++)              // some points swing at another speed from now on
    {
        call Random()
        srl t0, v0, 8
        addiu t1, zero, :Node.Count
        divu t0, t1
        mfhi t0
        sll t0, t0, 4
        setreg a0, :Orb.Nodes
        addu a0, a0, t0
        call NewSpeed(a0)
    }

    call MoveOutline()
    call MakeLiquid()
    call UploadTexture(:Orb.Texture)
    call UpdateRings()

    setreg s0, :Orb.Bolts
    for (s1 = 0; s1 < :Bolt.Count; s1++)
    {
        call MoveBolt(s0)
        addiu s0, s0, :Bolt.Next
    }
}

Orb.Texture:                                // as a row of Textures in Gs.cds
    hexcode :Orb.Asset
    hexcode $00013500
    hexcode 64
    hexcode 128

Orb.Asset:
    hexcode :Orb.Pixels
    hexcode $8000


//------------------------------------------------------------------------------
// Waves with 2, 3 and 5 crests run around the ball
//------------------------------------------------------------------------------
fnc MoveOutline(void) \s0,s1,f20,f21,f22,f23,f24
{
    setreg t0, :Orb.Phases
    lwc1 f21, $0(t0)
    lwc1 f22, $4(t0)
    lwc1 f23, $8(t0)
    setreg s0, :Orb.Outline

    for (s1 = 0; s1 <= :Orb.Segments; s1++)
    {
        mtc1 s1, f20
        cvt.s.w f20, f20
        setfpr f0, $3d000000                        // 0.03125: 2 / Orb.Segments
        mul.s f12, f20, f0
        add.s f12, f12, f21
        call Sine(f12)
        setfpr f1, $3f8ccccd                // 1.1
        mul.s f24, f0, f1

        setfpr f0, $3d400000                // 0.046875
        mul.s f12, f20, f0
        sub.s f12, f12, f22
        call Sine(f12)
        setfpr f1, $3f666666                // 0.9
        mul.s f0, f0, f1
        add.s f24, f24, f0

        setfpr f0, $3da00000                // 0.078125
        mul.s f12, f20, f0
        add.s f12, f12, f23
        call Sine(f12)
        setfpr f1, $3f000000                // 0.5
        mul.s f0, f0, f1
        add.s f24, f24, f0
        setfpr f0, :Orb.Radius
        add.s f24, f24, f0

        lwc1 f0, :Outline.Cos(s0)
        lwc1 f1, :Outline.Sin(s0)
        mul.s f0, f0, f24
        mul.s f1, f1, f24
        swc1 f0, :Outline.X(s0)
        swc1 f1, :Outline.Y(s0)
        addiu s0, s0, :Outline.Next
    }
}


//==============================================================================
// Liquid
//==============================================================================

//------------------------------------------------------------------------------
// Makes a half of the texture, in turns: the light inside in the upper one, the mirroring
// surface in the lower one
//------------------------------------------------------------------------------
fnc MakeLiquid(void) \s0,s1,s2,s3
{
    setreg t0, :Orb.Half
    lw s2, $0(t0)
    xori s2, s2, 1
    sw s2, $0(t0)
    setreg s0, :Orb.Pixels
    setreg s3, :Orb.Grids
    if (s2 != zero)
    {
        addiu s0, s0, $4000
        addiu s3, s3, $28                   // 2 * Grid.Next
    }

    for (s1 = 0; s1 < 64; s1++)
    {
        lw t0, :Grid.Out(s3)                // the row of texels from 0
        addiu t1, zero, 16

        MakeLiquid.clear:
            sq zero, $0(t0)
            addiu t1, t1, -1
            bne t1, zero, :MakeLiquid.clear
            addiu t0, t0, $10

        call AddGridRow(s3, s1)
        addiu a0, s3, :Grid.Next
        call AddGridRow(a0, s1)
        if (s2 == zero)
        {
            call MakeGlowRow(s0)
        }
        else
        {
            call MakeMirrorRow(s0, s1)
        }

        addiu s0, s0, $100
    }
}

Orb.Grids:                                  // points, width, shift, row of texels, gain
    hexcode :Orb.Nodes
    hexcode 7
    hexcode 4
    hexcode :Orb.RowIn
    hexfloat 1.1

    hexcode $00f23310                       // 7 * 7 points later
    hexcode 11
    hexcode 3
    hexcode :Orb.RowIn
    hexfloat 0.9

    hexcode $00f23aa0                       // 11 * 11 later
    hexcode 11
    hexcode 3
    hexcode :Orb.RowWave
    hexfloat 1

    hexcode $00f24230                       // 11 * 11 later
    hexcode 19
    hexcode 2
    hexcode :Orb.RowWave
    hexfloat 0.28


//------------------------------------------------------------------------------
// Adds a grid's surface at one row of texels
//------------------------------------------------------------------------------
fnc AddGridRow(EE a0, EE a1)                            // grid, row of texels
{
    lw t0, :Grid.Nodes(a0)
    lw t1, :Grid.Width(a0)
    lw t2, :Grid.Shift(a0)
    lw t3, :Grid.Out(a0)
    lwc1 f12, :Grid.Gain(a0)
    addiu t4, zero, 1
    sllv t4, t4, t2                         // t4 = texels between two points
    addiu t5, t4, -1
    and t5, a1, t5                          // texels below the point above
    addiu t6, zero, 4
    subu t6, t6, t2
    sllv t5, t5, t6                         // in sixteenths
    sll t5, t5, 4
    setreg t7, :Orb.Weights
    addu t5, t5, t7
    lwc1 f4, $0(t5)
    lwc1 f5, $4(t5)
    lwc1 f6, $8(t5)
    lwc1 f7, $c(t5)
    mul.s f4, f4, f12
    mul.s f5, f5, f12
    mul.s f6, f6, f12
    mul.s f7, f7, f12

    sll t8, t1, 4                           // four rows of points
    srlv t5, a1, t2
    mult t5, t8
    mflo t5
    addu t5, t0, t5
    addu a1, t5, t8
    addu a2, a1, t8
    addu a3, a2, t8
    setreg t0, :Orb.Columns

    AddGridRow.column:                      // first down, for each column of points
        lwc1 f0, :Node.Value(t5)
        lwc1 f1, :Node.Value(a1)
        lwc1 f2, :Node.Value(a2)
        lwc1 f3, :Node.Value(a3)
        mul.s f0, f0, f4
        mul.s f1, f1, f5
        mul.s f2, f2, f6
        mul.s f3, f3, f7
        add.s f0, f0, f1
        add.s f2, f2, f3
        add.s f0, f0, f2
        swc1 f0, $0(t0)
        addiu t0, t0, 4
        addiu t5, t5, $10
        addiu a1, a1, $10
        addiu a2, a2, $10
        addiu t1, t1, -1
        bne t1, zero, :AddGridRow.column
        addiu a3, a3, $10

    setreg t0, :Orb.Columns
    addiu t1, zero, 64
    srlv t1, t1, t2                         // cells
    addiu t5, zero, 16
    sllv t5, t5, t6                         // from one weight to the next

    AddGridRow.cell:                        // then across
        lwc1 f8, $0(t0)
        lwc1 f9, $4(t0)
        lwc1 f10, $8(t0)
        lwc1 f11, $c(t0)
        addiu t0, t0, 4
        daddu t6, t7, zero
        daddu t8, t4, zero

        AddGridRow.texel:
            lwc1 f0, $0(t6)
            lwc1 f1, $4(t6)
            lwc1 f2, $8(t6)
            lwc1 f3, $c(t6)
            mul.s f0, f0, f8
            mul.s f1, f1, f9
            mul.s f2, f2, f10
            mul.s f3, f3, f11
            add.s f0, f0, f1
            add.s f2, f2, f3
            lwc1 f1, $0(t3)
            add.s f0, f0, f2
            add.s f0, f0, f1
            swc1 f0, $0(t3)
            addiu t3, t3, 4
            addiu t8, t8, -1
            bne t8, zero, :AddGridRow.texel
            addu t6, t6, t5

        addiu t1, t1, -1
        bne t1, zero, :AddGridRow.cell
        nop
}


//------------------------------------------------------------------------------
// Light inside the liquid: dark where the field is low, bright and cyan at its tops. Both
// ends are smooth.
//------------------------------------------------------------------------------
fnc MakeGlowRow(EE a0)                                  // where the texels go
{
    setreg t0, :Orb.RowIn
    addiu t1, zero, 64
    setfpr f4, $3eb33333                    // 0.35
    setfpr f5, $3f000000                    // 0.5
    setfpr f6, :Float.1
    setfpr f7, $43250000                    // 165
    setfpr f8, $42e60000                    // 115
    setfpr f9, $42340000                    // 45
    mtc1 zero, f10
    setfpr f11, $40400000                   // 3
    setreg t9, $80000000

    MakeGlowRow.next:
        lwc1 f0, $0(t0)
        add.s f0, f0, f4
        mul.s f0, f0, f5
        max.s f0, f0, f10
        min.s f0, f0, f6                    // t, 0 to 1
        add.s f1, f0, f0
        sub.s f1, f11, f1
        mul.s f1, f1, f0
        mul.s f1, f1, f0                    // s = t * t * (3 - 2 t)
        mul.s f3, f1, f1                    // s to the power of 2
        mul.s f2, f3, f3                    // and of 4
        mul.s f1, f1, f7                    // blue
        mul.s f3, f3, f8                    // green
        mul.s f2, f2, f9                    // red
        cvt.w.s f1, f1
        cvt.w.s f3, f3
        cvt.w.s f2, f2
        mfc1 t2, f1
        mfc1 t3, f3
        mfc1 t4, f2
        sll t2, t2, 16
        sll t3, t3, 8
        or t2, t2, t3
        or t2, t2, t4
        or t2, t2, t9
        sw t2, $0(a0)
        addiu a0, a0, 4
        addiu t1, t1, -1
        bne t1, zero, :MakeGlowRow.next
        addiu t0, t0, 4
}


//------------------------------------------------------------------------------
// What the surface mirrors: the slope of the ripples is added to the direction in which the
// ball itself looks at this texel, and the lamps are looked up there
//------------------------------------------------------------------------------
fnc MakeMirrorRow(EE a0, EE a1)                         // where the texels go, row
{
    setreg t0, :Orb.RowWave
    setreg t1, :Orb.RowBefore
    setreg t2, :Orb.Lamps
    addiu t3, a1, -32
    mtc1 t3, f4
    cvt.s.w f4, f4
    setfpr f5, $40800000                    // 4: direction in steps of the tables
    mul.s f4, f4, f5
    setfpr f6, $43000000                    // 128
    add.s f4, f4, f6                        // f4 = down
    setfpr f7, $c3000000                    // -128
    add.s f7, f7, f6                        // f7 = across, from 0
    setfpr f8, $440c0000                    // 560: how much the ripples bend
    mtc1 zero, f9
    setfpr f10, $437f0000                   // 255
    addiu t9, zero, 64

    MakeMirrorRow.next:
        lwc1 f0, $0(t0)
        lwc1 f1, $4(t0)
        lwc1 f2, $0(t1)
        swc1 f0, $0(t1)                     // the row above of the next row
        sub.s f1, f1, f0
        sub.s f2, f0, f2
        if (t9 == 1)                        // there is no texel on the right
        {
            mtc1 zero, f1
        }

        mul.s f1, f1, f8
        mul.s f2, f2, f8
        add.s f1, f1, f7
        add.s f2, f2, f4
        max.s f1, f1, f9
        min.s f1, f1, f10
        max.s f2, f2, f9
        min.s f2, f2, f10
        cvt.w.s f1, f1
        cvt.w.s f2, f2
        mfc1 t3, f1
        mfc1 t4, f2
        sll t3, t3, 2
        sll t4, t4, 2
        addu t3, t3, t2
        addu t4, t4, t2
        lw t5, $000(t3)                     // window
        lw t6, $400(t4)
        lw t7, $800(t3)                     // light below
        lw t8, $c00(t4)
        mult t5, t6
        mflo t5
        mult t7, t8
        mflo t7
        srl t5, t5, 8                       // 0 to 254
        srl t7, t7, 9                       // 0 to 127
        srl t6, t5, 2
        subu t6, t5, t6                     // red: 3/4 of the window
        srl t3, t7, 1
        addu t3, t3, t5                     // green: window, half the light
        srl t4, t5, 3
        subu t3, t3, t4
        addu t4, t5, t7                     // blue
        sltiu t8, t3, 256
        if (t8 == zero)
        {
            addiu t3, zero, 255
        }

        sltiu t8, t4, 256
        if (t8 == zero)
        {
            addiu t4, zero, 255
        }

        sll t3, t3, 8
        sll t4, t4, 16
        or t3, t3, t4
        or t3, t3, t6
        lui t4, $8000
        or t3, t3, t4
        sw t3, $0(a0)
        addiu a0, a0, 4
        addiu t0, t0, 4
        add.s f7, f7, f5
        addiu t9, t9, -1
        bne t9, zero, :MakeMirrorRow.next
        addiu t1, t1, 4
}


//==============================================================================
// Bolts
//==============================================================================

//------------------------------------------------------------------------------
fnc MoveBolt(EE a0) \s0,s1,s2,f20,f21                   // bolt
{
    s0 = a0
    lw t0, :Bolt.Age(s0)
    addiu t0, t0, 1
    sw t0, :Bolt.Age(s0)
    if (t0 < 0)                             // waits
    {
        return
    }

    lw t1, :Bolt.Life(s0)
    if (t0 >= t1)
    {
        call Strike(s0)
        return
    }

    addiu s1, s0, :Bolt.Jags                // the finer a corner, the more often it jumps
    for (s2 = 0; s2 < 35; s2++)
    {
        call Random()
        andi t1, v0, 15
        andi t0, s2, 1
        sll t0, t0, 3
        addiu t0, t0, 2                     // odd ones 10 times of 16, the others 2
        if (t1 < t0)
        {
            call RandomSide()
            swc1 f0, $0(s1)
            call RandomSide()
            swc1 f0, $4(s1)
        }

        addiu s1, s1, 8
    }

    call RandomSide()                       // the end creeps over the surface
    lwc1 f1, :Bolt.EndX(s0)
    add.s f0, f0, f1
    swc1 f0, :Bolt.EndX(s0)
    call RandomSide()
    lwc1 f1, :Bolt.EndY(s0)
    add.s f0, f0, f1
    swc1 f0, :Bolt.EndY(s0)
}


//------------------------------------------------------------------------------
// A new bolt in a random direction
//------------------------------------------------------------------------------
fnc Strike(EE a0) \s0,s1,f20,f21,f22
{
    s0 = a0
    call Random()
    andi t0, v0, 15
    subu t0, zero, t0
    sw t0, :Bolt.Age(s0)                    // up to a quarter of a second from now
    srl t1, v0, 8
    andi t1, t1, 31
    addiu t1, t1, 12
    sw t1, :Bolt.Life(s0)                   // 12 to 43 frames
    srl t1, v0, 16
    andi t1, t1, 3
    sltu t1, zero, t1                       // 3 of 4 are in front
    sw t1, :Bolt.Front(s0)

    call RandomSide()
    mov.s f20, f0                           // the direction
    mov.s f12, f0
    call Sine(f12)
    mov.s f21, f0
    setfpr f0, $3e800000                    // 0.25
    add.s f12, f20, f0
    call Sine(f12)
    mov.s f22, f0

    setfpr f1, $40000000                    // 2: from the core
    mul.s f0, f22, f1
    swc1 f0, :Bolt.StartX(s0)
    mul.s f0, f21, f1
    swc1 f0, :Bolt.StartY(s0)
    call RandomSide()
    setfpr f1, $41000000                    // 11
    mul.s f0, f0, f1
    setfpr f1, $42580000                    // 50
    add.s f1, f0, f1                        // to 46 to 62 from it
    mul.s f0, f22, f1
    swc1 f0, :Bolt.EndX(s0)
    mul.s f0, f21, f1
    swc1 f0, :Bolt.EndY(s0)

    addiu s1, s0, :Bolt.Forks
    call RandomFork(s1)
    addiu a0, s1, 8
    call RandomFork(a0)
    addiu s1, s0, :Bolt.Jags
    addiu s0, s1, $118                      // 35 pairs

    Strike.jag:
        call RandomSide()
        swc1 f0, $0(s1)
        addiu s1, s1, 4
        bne s1, s0, :Strike.jag
        nop
}


//------------------------------------------------------------------------------
fnc RandomFork(EE a0)                                   // x and y to set, -24 to 24
{
    call RandomSide()
    setfpr f2, $41c00000                    // 24
    mul.s f0, f0, f2
    swc1 f0, $0(a0)
    call RandomSide()
    mul.s f0, f0, f2
    swc1 f0, $4(a0)
}


//------------------------------------------------------------------------------
// The bolts that strike the far side (0) or the near one (1)
//------------------------------------------------------------------------------
fnc DrawBolts(EE a0) \s0,s1,s2
{
    s2 = a0
    setreg s0, :Orb.Bolts
    for (s1 = 0; s1 < :Bolt.Count; s1++)
    {
        lw t0, :Bolt.Front(s0)
        if (t0 == s2)
        {
            lw t0, :Bolt.Age(s0)
            if (t0 >= 0)
            {
                lw t1, :Bolt.Life(s0)
                if (t0 < t1)
                {
                    call DrawBolt(s0)
                }
            }
        }

        addiu s0, s0, :Bolt.Next
    }
}


//------------------------------------------------------------------------------
fnc DrawBolt(EE a0) \s0,s1,s2,f20
{
    s0 = a0
    lw t0, :Bolt.Age(s0)
    lw t1, :Bolt.Life(s0)
    subu t0, t1, t0
    call Progress(t0, 0, 6)                 // goes out in the last frames
    mov.s f20, f0
    call RandomSide()                       // and flickers
    abs.s f0, f0
    setfpr f1, $3f000000                    // 0.5
    mul.s f0, f0, f1
    setfpr f1, $3f000000                    // 0.5
    add.s f0, f0, f1
    mul.s f20, f20, f0
    lw t0, :Bolt.Front(s0)
    if (t0 == zero)
    {
        setfpr f1, $3f19999a                // 0.6
        mul.s f20, f20, f1
    }

    setreg t0, :Orb.Fade                    // the reflection is weaker
    lwc1 f0, $0(t0)
    mul.s f20, f20, f0
    mfc1 a0, f20
    call SetFade(a0)

    setreg s1, :Orb.Path
    lwc1 f0, :Bolt.StartX(s0)
    lwc1 f1, :Bolt.StartY(s0)
    call PutEnd(s1, f0, f1)
    lwc1 f0, :Bolt.EndX(s0)
    lwc1 f1, :Bolt.EndY(s0)
    addiu a0, s1, $80
    call PutEnd(a0, f0, f1)
    addiu a1, s0, :Bolt.Jags
    setfpr f12, :Float.1
    call BreakPath(s1, a1, 8, f12)
    call DrawBands(s1, 17, :Bands.Bolt, 2)
    setreg t0, :Pen
    lw t0, :Pen.Floor(t0)
    if (t0 != zero)                         // that is enough for the reflection
    {
        return
    }

    call DrawBands(s1, 17, :Bands.BoltGlow, 2)

    for (s2 = 0; s2 < 2; s2++)              // forks from its points 5 and 10
    {
        setreg s1, :Orb.Path
        sll t0, s2, 5
        sll t1, s2, 3
        addu t0, t0, t1
        addu t0, t0, s1
        lwc1 f0, $28(t0)
        lwc1 f1, $2c(t0)
        setreg s1, :Orb.ForkPath
        swc1 f0, $0(s1)
        swc1 f1, $4(s1)
        addu t0, s0, t1
        lwc1 f2, :Bolt.Forks(t0)
        lwc1 f3, $24(t0)
        lwc1 f0, :Bolt.EndX(s0)
        lwc1 f1, :Bolt.EndY(s0)
        setfpr f4, $3f4ccccd                // 0.8
        mul.s f0, f0, f4
        mul.s f1, f1, f4
        add.s f0, f0, f2
        add.s f1, f1, f3
        addiu a0, s1, $40
        call PutEnd(a0, f0, f1)
        sll t0, s2, 6
        sll t1, s2, 3
        addu t0, t0, t1
        addu a1, s0, t0
        addiu a1, a1, :Bolt.ForkJags
        setfpr f12, :Float.1
        call BreakPath(s1, a1, 4, f12)
        call DrawBands(s1, 9, :Bands.ForkGlow, 2)
        call DrawBands(s1, 9, :Bands.Fork, 2)
    }
}


//------------------------------------------------------------------------------
fnc PutEnd(EE a0, COP1 f0, COP1 f1)                     // point to write, x and y from the middle
{
    setfpr f2, :Wheel.RimX
    add.s f0, f0, f2
    setfpr f2, :Wheel.Middle
    add.s f1, f1, f2
    swc1 f0, $0(a0)
    swc1 f1, $4(a0)
}


//------------------------------------------------------------------------------
// Puts points between the first and the last one: always in the middle of two others, and
// away from there by up to as many pixels as there are steps to them, times the size
//------------------------------------------------------------------------------
fnc BreakPath(EE a0, EE a1, EE a2, COP1 f12)            // points, jags, middle point, size
{
    sll t9, a2, 1                           // number of the last point
    daddu t0, a2, zero                      // t0 = step

    BreakPath.step:
        mtc1 t0, f8
        cvt.s.w f8, f8
        mul.s f8, f8, f12
        daddu t1, t0, zero                  // t1 = point
        sll t2, t0, 3

        BreakPath.next:
            sll t3, t1, 3
            addu t4, a0, t3
            addu t5, a1, t3
            subu t6, t4, t2
            addu t7, t4, t2
            setfpr f9, $3f000000            // 0.5
            lwc1 f0, $0(t6)
            lwc1 f1, $0(t7)
            lwc1 f2, $0(t5)
            add.s f0, f0, f1
            mul.s f0, f0, f9
            mul.s f2, f2, f8
            add.s f0, f0, f2
            swc1 f0, $0(t4)
            lwc1 f0, $4(t6)
            lwc1 f1, $4(t7)
            lwc1 f2, $4(t5)
            add.s f0, f0, f1
            mul.s f0, f0, f9
            mul.s f2, f2, f8
            add.s f0, f0, f2
            swc1 f0, $4(t4)
            addu t1, t1, t0
            addu t1, t1, t0
            slt t3, t1, t9
            bne t3, zero, :BreakPath.next
            nop

        srl t0, t0, 1
        bne t0, zero, :BreakPath.step
        nop
}

Bands.BoltGlow:
    hexfloat -6.5
    hexcode $00ff4808
    hexfloat 0
    hexcode $54ff7020
    hexfloat 0
    hexcode $54ff7020
    hexfloat 6.5
    hexcode $00ff4808

Bands.Bolt:                                 // white in the middle
    hexfloat -1.5
    hexcode $00ffa040
    hexfloat 0
    hexcode $80fffff4
    hexfloat 0
    hexcode $80fffff4
    hexfloat 1.5
    hexcode $00ffa040

Bands.ForkGlow:
    hexfloat -4
    hexcode $00ff4808
    hexfloat 0
    hexcode $38ff6818
    hexfloat 0
    hexcode $38ff6818
    hexfloat 4
    hexcode $00ff4808

Bands.Fork:
    hexfloat -1
    hexcode $00ff9030
    hexfloat 0
    hexcode $68fff0d8
    hexfloat 0
    hexcode $68fff0d8
    hexfloat 1
    hexcode $00ff9030


//==============================================================================
// Picture
//==============================================================================

//------------------------------------------------------------------------------
// The orb and its rings, from back to front
//------------------------------------------------------------------------------
fnc DrawOrb(EE a0)                                      // float: how visible
{
    setreg t0, :Orb.Fade
    sw a0, $0(t0)
    setreg t0, :Pen
    lw t0, :Pen.Floor(t0)
    addiu t0, t0, 1
    setreg t1, :Orb.Stride                  // the reflection needs less
    sw t0, $0(t1)
    call SetRingFade()
    call SetBlend(:Blend.Mix)
    call DrawRings(0)

    call ResetFade()
    call SetBlend(:Blend.Mix)
    call DrawBody()
    call SetBlend(:Blend.Add)
    call DrawBolts(0)
    call ResetFade()
    call DrawLiquid(0)
    call DrawBolts(1)
    call DrawCore()
    call DrawPower()
    setreg t0, :Orb.Fade                    // the symbol must stay readable below the surface
    lwc1 f0, $0(t0)
    setfpr f1, $3f0ccccd                    // 0.55
    mul.s f0, f0, f1
    mfc1 a0, f0
    call SetFade(a0)
    call DrawLiquid(1)
    call ResetFade()
    call DrawSkin()

    call SetRingFade()
    call SetBlend(:Blend.Mix)
    call DrawRings(1)
    call SetFade(:Float.1)
}


//------------------------------------------------------------------------------
// The hot middle, where all bolts start. The floor does not mirror pictures.
//------------------------------------------------------------------------------
fnc DrawCore(void) \f20
{
    setreg t0, :Pen
    lw t0, :Pen.Floor(t0)
    if (t0 != zero)
    {
        return
    }

    call Swing(3)                           // it breathes with the light inside
    setfpr f1, $41000000                    // 8
    mul.s f20, f0, f1
    call SetBlend(:Blend.Add)
    call SetColor($60ffa040)
    setfpr f12, :Wheel.RimX
    setfpr f13, :Wheel.Middle
    setfpr f14, $42c00000                   // 96
    add.s f14, f14, f20
    call DrawIcon(:Glow.Icon, f12, f13, f14)
    call SetColor($60ffe8c0)
    setfpr f12, :Wheel.RimX
    setfpr f13, :Wheel.Middle
    setfpr f14, $42300000                   // 44
    add.s f14, f14, f20
    call DrawIcon(:Glow.Icon, f12, f13, f14)
}


//------------------------------------------------------------------------------
// As visible as the orb, but not less than Rings.Least
//------------------------------------------------------------------------------
fnc SetRingFade(void)
{
    setreg t0, :Orb.Fade
    lwc1 f0, $0(t0)
    setreg t0, :Rings.Least
    lwc1 f1, $0(t0)
    max.s f0, f0, f1
    mfc1 a0, f0
    call SetFade(a0)
}


//------------------------------------------------------------------------------
fnc ResetFade(void)
{
    setreg t0, :Orb.Fade
    lw a0, $0(t0)
    call SetFade(a0)
}


//------------------------------------------------------------------------------
// Returns the point of the outline to draw next
//------------------------------------------------------------------------------
fnc NextPoint(EE a0)
{
    setreg t0, :Orb.Stride
    lw t0, $0(t0)
    sll t0, t0, 4                           // Outline.Next
    addu v0, a0, t0
}


//------------------------------------------------------------------------------
// The body: clear in the middle, darker where one looks through more of the edge
//------------------------------------------------------------------------------
fnc DrawBody(void) \s0,s1,s2
{
    setreg s0, :Orb.Shades

    DrawBody.ring:
        call BeginShape(:Prim.Strip)
        setreg s1, :Orb.Outline
        while (s1 < :Orb.Outline.end)
        {
            call PutShade(s0, s1)
            addiu a0, s0, 8
            call PutShade(a0, s1)
            call NextPoint(s1)
            s1 = v0
        }

        addiu s0, s0, 8
        lw t0, $c(s0)
        bne t0, zero, :DrawBody.ring
        nop
}


//------------------------------------------------------------------------------
fnc PutShade(EE a0, EE a1) \s0,s1                       // place and color, point of the outline
{
    s0 = a0
    s1 = a1
    lw a0, $4(s0)
    call SetColor(a0)
    call PutColor(-1)
    lwc1 f0, $0(s0)
    call PutBall(s1, f0)
}


//------------------------------------------------------------------------------
// A point between the middle and the outline
//------------------------------------------------------------------------------
fnc PutBall(EE a0, COP1 f0)                             // point of the outline, 0 to 1
{
    lwc1 f1, :Outline.Y(a0)
    mul.s f1, f1, f0
    lwc1 f2, :Outline.X(a0)
    mul.s f0, f2, f0
    setfpr f2, :Wheel.RimX
    add.s f0, f0, f2
    setfpr f2, :Wheel.Middle
    add.s f1, f1, f2
    call PutPlace(f0, f1)
}

Orb.Shades:                                 // from the middle (0) to the outline (1)
    hexfloat 0
    hexcode $489c3004
    hexfloat 0.45
    hexcode $50702004
    hexfloat 0.75
    hexcode $60481202
    hexfloat 0.92
    hexcode $6c381002
    hexfloat 0.985
    hexcode $70802804
    hexfloat 1.01                           // smooth, without steps
    hexcode $00802804
    hexfloat 0
    hexcode 0


//------------------------------------------------------------------------------
// A half of the texture around the ball. The light inside floats to and fro, the surface
// stays and is not as bright.
//------------------------------------------------------------------------------
fnc DrawLiquid(EE a0) \s0,s1,s2,s3,f20,f21,f22,f23
{                                                       // 0 = inside, 1 = surface
    s3 = a0
    setfpr f22, $42000000                   // 32: f22, f23 = the texel in the middle
    setfpr f23, $42000000                   // 32
    if (s3 == zero)
    {
        call Swing(3)
        setfpr f1, $40800000                // 4
        mul.s f0, f0, f1
        add.s f22, f22, f0
        call Swing(4)
        setfpr f1, $40800000                // 4
        mul.s f0, f0, f1
        add.s f23, f23, f0
    }
    else
    {
        setfpr f23, $42c00000               // 96
    }

    call BeginImages(:Texture.Orb)
    setreg s0, :Orb.Wraps

    DrawLiquid.ring:
        call Put($15c, zero, :Reg.Prim)     // strip, blended, textured, a color for each point
        setreg s1, :Orb.Outline
        while (s1 < :Orb.Outline.end)
        {
            call PutWrap(s0, s1, f22, f23)
            addiu a0, s0, $c
            call PutWrap(a0, s1, f22, f23)
            call NextPoint(s1)
            s1 = v0
        }

        addiu s0, s0, $c
        lw t0, $14(s0)
        bne t0, zero, :DrawLiquid.ring
        nop
}


//------------------------------------------------------------------------------
fnc PutWrap(EE a0, EE a1, COP1 f12, COP1 f13) \s0,s1    // row of Orb.Wraps, point of the
{                                                       // outline, texel in the middle
    s0 = a0
    s1 = a1
    lw a0, $8(s0)
    call SetColor(a0)
    call PutColor(-1)
    lwc1 f2, $4(s0)
    lwc1 f0, :Outline.Cos(s1)
    lwc1 f1, :Outline.Sin(s1)
    mul.s f0, f0, f2
    mul.s f1, f1, f2
    add.s f0, f0, f12
    add.s f1, f1, f13
    call PutPoint(:Reg.Uv, f0, f1)
    lwc1 f0, $0(s0)
    call PutBall(s1, f0)
}

Orb.Wraps:                                  // place, texels from the middle, color: near the
    hexfloat 0                              // outline a ball shows more of itself
    hexfloat 0
    hexcode $80808080

    hexfloat 0.3
    hexfloat 5.3
    hexcode $80808080

    hexfloat 0.55
    hexfloat 10.1
    hexcode $80808080

    hexfloat 0.75
    hexfloat 14.7
    hexcode $80808080

    hexfloat 0.88
    hexfloat 18.7
    hexcode $80787470

    hexfloat 0.96
    hexfloat 22.4
    hexcode $80686058

    hexfloat 1
    hexfloat 27
    hexcode $80000000

    hexfloat 0
    hexfloat 0
    hexcode 0


//------------------------------------------------------------------------------
// The edge, where a liquid mirrors the most, and the light around the ball
//------------------------------------------------------------------------------
fnc DrawSkin(void) \s0,s1,s2,s3
{
    setreg s0, :Bands.Skin

    DrawSkin.band:
        call BeginShape(:Prim.Strip)
        setreg s1, :Orb.Outline
        while (s1 < :Orb.Outline.end)
        {
            call PutSkin(s0, s1)
            addiu a0, s0, 8
            call PutSkin(a0, s1)
            call NextPoint(s1)
            s1 = v0
        }

        addiu s0, s0, $10
        setreg t0, :Bands.Skin.end
        bne s0, t0, :DrawSkin.band
        nop
}


//------------------------------------------------------------------------------
fnc PutSkin(EE a0, EE a1)                               // distance and color, point of the outline
{
    lwc1 f12, :Outline.X(a1)
    lwc1 f13, :Outline.Y(a1)
    setfpr f0, :Wheel.RimX
    add.s f12, f12, f0
    setfpr f0, :Wheel.Middle
    add.s f13, f13, f0
    lwc1 f14, :Outline.Cos(a1)
    lwc1 f15, :Outline.Sin(a1)
    call PutBand(a0, f12, f13, f14, f15)
}

Bands.Skin:
    hexfloat -15
    hexcode $00ff6010
    hexfloat -3.5
    hexcode $30ff8020
    hexfloat -3.5
    hexcode $30ff8020
    hexfloat -0.8
    hexcode $78ffd080
    hexfloat -0.8
    hexcode $78ffd080
    hexfloat 0.7
    hexcode $28ff8020
    hexfloat 0.7
    hexcode $28ff8020
    hexfloat 13
    hexcode $00ff5008
Bands.Skin.end:


//------------------------------------------------------------------------------
// The power symbol in the middle of the liquid
//------------------------------------------------------------------------------
fnc DrawPower(void)
{
    call SetBlend(:Blend.Add)
    call DrawBands(:Orb.Power, 33, :Bands.PowerGlow, 2)
    call DrawBands(:Orb.Stem, 2, :Bands.PowerGlow, 2)
    call DrawCaps()
    call SetBlend(:Blend.Mix)
    call DrawBands(:Orb.Power, 33, :Bands.Power, 3)
    call DrawBands(:Orb.Stem, 2, :Bands.Power, 3)
    call SetBlend(:Blend.Add)
}

//------------------------------------------------------------------------------
// Half a disc of glow at each end of the two lines
//------------------------------------------------------------------------------
fnc DrawCaps(void) \s0,s1,f20,f21,f22
{
    setreg s0, :Power.Caps

    DrawCaps.next:
        lwc1 f20, $0(s0)
        lwc1 f21, $4(s0)
        lwc1 f22, $8(s0)
        call BeginShape(:Prim.Strip)
        for (s1 = 0; s1 < 9; s1++)
        {
            call SetColor($48ffa030)
            call PutColor(-1)
            call PutPlace(f20, f21)
            call SetColor($00ff7010)
            call PutColor(-1)
            mov.s f12, f22
            call Sine(f12)
            setfpr f1, $41200000            // 10
            mul.s f0, f0, f1
            add.s f13, f21, f0
            setfpr f0, $3e800000            // 0.25
            add.s f12, f22, f0
            call Sine(f12)
            setfpr f1, $41200000            // 10
            mul.s f0, f0, f1
            add.s f12, f20, f0
            call PutPlace(f12, f13)
            setfpr f0, $3d800000            // 0.0625: half a turn in 8 steps
            add.s f22, f22, f0
        }

        addiu s0, s0, $c
        setreg t0, :Power.Caps.end
        bne s0, t0, :DrawCaps.next
        nop
}

Power.Caps:                                 // x, y, first direction in turns
    hexfloat 114                            // stem: top, bottom
    hexfloat 207
    hexfloat 0.5
    hexfloat 114
    hexfloat 233
    hexfloat 0
    hexfloat 127.7658                       // circle: right, left
    hexfloat 220.3404
    hexfloat 0.3598090
    hexfloat 100.2342
    hexfloat 220.3404
    hexfloat 0.6401910
Power.Caps.end:

Orb.Stem:
    hexfloat 114
    hexfloat 207
    hexfloat 114
    hexfloat 233

Arc.Power:                                  // the open circle, as in Wheel.cds
    hexcode 33
    hexfloat 114
    hexfloat 240
    hexfloat 13.7658
    hexfloat -19.6596
    hexfloat 0.98751711
    hexfloat 0.15751177

Bands.PowerGlow:
    hexfloat -10
    hexcode $00ff7010
    hexfloat 0
    hexcode $48ffa030
    hexfloat 0
    hexcode $48ffa030
    hexfloat 10
    hexcode $00ff7010

Bands.Power:
    hexfloat -3.6
    hexcode $00ffd890
    hexfloat -2.3
    hexcode $7cfffce8
    hexfloat -2.3
    hexcode $7cfffce8
    hexfloat 2.3
    hexcode $7cfffce8
    hexfloat 2.3
    hexcode $7cfffce8
    hexfloat 3.6
    hexcode $00ffd890


//==============================================================================
// Lights
//==============================================================================

//------------------------------------------------------------------------------
// Soft lights that drift over the background, each on a path of its own
//------------------------------------------------------------------------------
fnc DrawFloorLights(void) \s0,f20,f21
{
    call SetBlend(:Blend.Add)
    setreg s0, :Floor.Lights

    DrawFloorLights.next:
        lw a0, $00(s0)                      // swing and middle, across and down
        call Swing(a0)
        lwc1 f1, $08(s0)
        mul.s f0, f0, f1
        lwc1 f1, $04(s0)
        add.s f20, f0, f1
        lw a0, $0c(s0)
        call Swing(a0)
        lwc1 f1, $14(s0)
        mul.s f0, f0, f1
        lwc1 f1, $10(s0)
        add.s f21, f0, f1
        lw a0, $20(s0)
        call SetColor(a0)
        call BeginImages(:Texture.Icons)
        lwc1 f14, $18(s0)
        lwc1 f15, $1c(s0)
        setfpr f2, $3f000000                // 0.5
        mul.s f0, f14, f2
        sub.s f12, f20, f0
        mul.s f1, f15, f2
        sub.s f13, f21, f1
        setfpr f16, $43c00000               // 384: the light in the icon texture
        mtc1 zero, f17
        setfpr f18, $42800000               // 64
        setfpr f19, $42800000               // 64
        call PutImage(f12, f13, f14, f15, f16, f17, f18, f19)
        addiu s0, s0, $24
        lw t0, $20(s0)
        bne t0, zero, :DrawFloorLights.next
        nop

    call SetBlend(:Blend.Mix)
}

Floor.Lights:                               // x: swing, middle, way; y; width, height, color
    hexcode 11
    hexfloat 510
    hexfloat 76
    hexcode 13
    hexfloat 93
    hexfloat 9
    hexfloat 68
    hexfloat 14
    hexcode $22806840

    hexcode 12
    hexfloat 80
    hexfloat 58
    hexcode 14
    hexfloat 63
    hexfloat 18
    hexfloat 58
    hexfloat 18
    hexcode $1680643a

    hexcode 13
    hexfloat 322
    hexfloat 245
    hexcode 11
    hexfloat 366
    hexfloat 25
    hexfloat 90
    hexfloat 8
    hexcode $2d806930

    hexcode 14
    hexfloat 300
    hexfloat 250
    hexcode 12
    hexfloat 372
    hexfloat 22
    hexfloat 90
    hexfloat 8
    hexcode $2d806930

    hexcode 15
    hexfloat 340
    hexfloat 230
    hexcode 14
    hexfloat 360
    hexfloat 20
    hexfloat 18
    hexfloat 26
    hexcode $1380632d

    hexcode 3
    hexfloat 114
    hexfloat 6
    hexcode 4
    hexfloat 368
    hexfloat 2
    hexfloat 168
    hexfloat 84
    hexcode $2080591d

    hexcode 11
    hexfloat 186
    hexfloat 8
    hexcode 12
    hexfloat 360
    hexfloat 1
    hexfloat 120
    hexfloat 22
    hexcode $1d807a44

    hexcode 12
    hexfloat 325
    hexfloat 160
    hexcode 15
    hexfloat 53
    hexfloat 0.5
    hexfloat 16
    hexfloat 16
    hexcode $1980715f

    hexcode 0
    hexcode 0
    hexcode 0
    hexcode 0
    hexcode 0
    hexcode 0
    hexcode 0
    hexcode 0
    hexcode 0

