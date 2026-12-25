/*******************************************************************************
 Browser - the metal rings of the orb

 Each ring is a solid: a flat oval bent to a circle, that tumbles around the ball and spins
 on itself. Every point gets its light from the way its surface looks at that moment, so the
 shine runs over the metal as it turns. "Around" goes along the ring, "section" goes
 around the oval.
 ******************************************************************************/

define Ring.Steps           32              // around, for half a ring
define Ring.Faces           10              // of the oval

define Ring.Radius          $00             // row of Rings.Table
define Ring.Tumble          $04             // numbers of the phases that turn it
define Ring.Lean            $08
define Ring.Spin            $0c
define Ring.Metal           $10             // color: red, green, blue
define Ring.Lamps           $1c             // color of the lights in it: the same
define Ring.Next            $28

define Face.Out             $00             // row of Rings.Section: place and look of a corner
define Face.Up              $04
define Face.LookOut         $08
define Face.LookUp          $0c
define Face.Next            $10

define Axis.X               $00             // the ring's own axes on the screen, in Rings.Axes
define Axis.Y               $0c
define Axis.Z               $18

define Corner.X             $00             // a corner that MakeCorner has made
define Corner.Y             $04
define Corner.Color         $08
define Corner.Next          $10

define Edge.Corner          $00             // row of Rings.Edges: the outermost corner and
define Edge.X               $04             // where the soft edge ends; the same at $10 for
define Edge.Y               $08             // the other side
define Edge.Next            $20

define Reg.Xyz3             $0d             // a point that ends no triangle


//------------------------------------------------------------------------------
// The halves behind the ball (0) or in front of it (1). The large ring is farther away from
// the ball.
//------------------------------------------------------------------------------
fnc DrawRings(EE a0) \s0
{
    s0 = a0
    if (s0 == zero)
    {
        setreg a1, :Rings.Table
        addiu a1, a1, :Ring.Next
        call DrawRing(s0, a1)
        call DrawRing(s0, :Rings.Table)
    }
    else
    {
        call DrawRing(s0, :Rings.Table)
        setreg a1, :Rings.Table
        addiu a1, a1, :Ring.Next
        call DrawRing(s0, a1)
    }
}


//------------------------------------------------------------------------------
fnc DrawRing(EE a0, EE a1) \s0,s1,s2,s3,s4,s5,s6
{                                                       // half, ring
    setreg s2, :Rings.Corners
    setreg s0, :Rings.Edges
    setreg t0, :Rings.Front
    setreg t1, :Rings.Table
    if (a1 != t1)
    {
        addiu s2, s2, $2cb0                 // 65 * 11 * Corner.Next
        addiu s0, s0, $820                  // 65 * Edge.Next
        addiu t0, t0, 4
    }

    lw t0, $0(t0)
    if (a0 == t0)                           // the second half of the ring
    {
        addiu s2, s2, $1600                 // Ring.Steps * 11 * Corner.Next
        addiu s0, s0, $400                  // Ring.Steps * Edge.Next
    }

    setreg t0, :Orb.Stride
    lw s5, $0(t0)
    sll s6, s5, 7
    sll t0, s5, 5
    sll t1, s5, 4
    addu s6, s6, t0
    addu s6, s6, t1                         // s6 = from one row to the next: $b0 each

    for (s3 = 0; s3 < :Ring.Faces; s3++)    // a strip along the ring for each face
    {
        call BeginShape(:Prim.Strip)
        daddu s1, s2, zero
        s4 = 0
        while (s4 <= :Ring.Steps)
        {
            addiu a1, zero, :Reg.Xyz2
            if (s4 != zero)
            {
                call FaceSeen(s1, s6)
                addiu a1, zero, :Reg.Xyz2
                if (v0 == zero)
                {
                    addiu a1, zero, :Reg.Xyz3
                }
            }

            call PutCorners(s1, a1)
            addu s1, s1, s6
            addu s4, s4, s5
        }

        addiu s2, s2, :Corner.Next
    }

    call DrawEdge(s0)
    addiu a0, s0, $10
    call DrawEdge(a0)
}


//------------------------------------------------------------------------------
// Turns the rings and makes all their corners, for this frame
//------------------------------------------------------------------------------
fnc UpdateRings(void) \s0,s1,s2,s3,s4,f20
{
    setreg s0, :Rings.Table
    setreg s1, :Rings.Corners
    setreg s3, :Rings.Front
    setreg s4, :Rings.Edges

    UpdateRings.ring:
        setreg t0, :Rings.Drop
        setreg t1, :Rings.Table
        if (s0 != t1)
        {
            addiu t0, t0, 4
        }

        lw t0, $0(t0)
        setreg t1, :Rings.DropNow
        sw t0, $0(t1)
        call TurnRing(s0)
        setreg t0, :Rings.Axes              // which half is in front?
        lwc1 f0, $14(t0)                    // depth of the axis Y
        mtc1 zero, f1
        addiu t1, zero, 1
        c.lt.s f0, f1
        nop
        bc1t :UpdateRings.front
        nop

        t1 = 0

        UpdateRings.front:
            sw t1, $0(s3)
            addiu s3, s3, 4

        mtc1 zero, f20
        for (s2 = 0; s2 < 65; s2++)         // rows around, Ring.Faces + 1 corners each
        {
            mov.s f12, f20
            call MakeRow(s0, s1, f12)
            addiu s1, s1, $b0               // 11 * Corner.Next
            setfpr f0, $3c800000                                   // 0.015625: 0.5 / Ring.Steps
            add.s f20, f20, f0
        }

        addiu a0, s1, -$2cb0
        call FindEdges(a0, s4)
        addiu s4, s4, $820
        addiu s0, s0, :Ring.Next
        setreg t0, :Rings.Section
        bne s0, t0, :UpdateRings.ring
        nop
}


//------------------------------------------------------------------------------
// Sets the axes: it leans from side to side while it tumbles
//------------------------------------------------------------------------------
fnc TurnRing(EE a0) \s0,f20,f21,f22,f23
{
    s0 = a0
    lw a0, :Ring.Tumble(s0)
    call PhaseSines(a0)
    mov.s f20, f0                           // sine and cosine of the tumbling
    mov.s f21, f1
    lw a0, :Ring.Lean(s0)
    call PhaseSines(a0)
    mov.s f22, f0
    mov.s f23, f1

    setreg t0, :Rings.Axes
    mtc1 zero, f2
    swc1 f23, $00(t0)                       // X = cos lean, sin lean, 0
    swc1 f22, $04(t0)
    swc1 f2, $08(t0)
    mul.s f0, f22, f21                      // Y = X turned by 90 degrees, tumbled out of the
    neg.s f0, f0                            // screen
    swc1 f0, $0c(t0)
    mul.s f0, f23, f21
    swc1 f0, $10(t0)
    swc1 f20, $14(t0)
    mul.s f0, f22, f20                      // Z = across both
    swc1 f0, $18(t0)
    mul.s f0, f23, f20
    neg.s f0, f0
    swc1 f0, $1c(t0)
    swc1 f21, $20(t0)
}


//------------------------------------------------------------------------------
// Returns the sine of a phase in f0 and its cosine in f1
//------------------------------------------------------------------------------
fnc PhaseSines(EE a0) \f20                              // number of the phase
{
    setreg t0, :Orb.Phases
    sll t1, a0, 2
    addu t0, t0, t1
    lwc1 f12, $0(t0)
    call Sine(f12)
    mov.s f20, f0
    setfpr f0, $3e800000                    // 0.25
    add.s f12, f12, f0
    call Sine(f12)
    mov.s f1, f0
    mov.s f0, f20
}


//------------------------------------------------------------------------------
// The corners of the oval at one place of the ring
//------------------------------------------------------------------------------
fnc MakeRow(EE a0, EE a1, COP1 f12) \s0,s1,s2,s3,f20,f21,f22,f23,f24,f25,f26,f27,f28
{                                                       // ring, corners to write, turns around
    s0 = a0
    s1 = a1
    mov.s f22, f12
    call Sine(f12)
    mov.s f20, f0
    setfpr f0, $3e800000                    // 0.25
    add.s f12, f22, f0
    call Sine(f12)
    mov.s f21, f0

    lw t0, :Ring.Spin(s0)                   // three lights in the metal run around
    sll t0, t0, 2
    setreg t1, :Orb.Phases
    addu t0, t0, t1
    lwc1 f0, $0(t0)
    add.s f12, f22, f0
    setfpr f0, $40400000                    // 3
    mul.s f12, f12, f0
    call Sine(f12)
    mtc1 zero, f1
    max.s f0, f0, f1
    mul.s f0, f0, f0
    mul.s f0, f0, f0
    mul.s f28, f0, f0                       // f28 = how close one is

    setreg t0, :Rings.Axes                  // f22 to f24 = outward
    lwc1 f0, $00(t0)
    lwc1 f1, $0c(t0)
    mul.s f0, f0, f21
    mul.s f1, f1, f20
    add.s f22, f0, f1
    lwc1 f0, $04(t0)
    lwc1 f1, $10(t0)
    mul.s f0, f0, f21
    mul.s f1, f1, f20
    add.s f23, f0, f1
    lwc1 f1, $14(t0)
    mul.s f24, f1, f20
    lwc1 f25, $18(t0)                       // f25 to f27 = up
    lwc1 f26, $1c(t0)
    lwc1 f27, $20(t0)

    setreg s2, :Rings.Section
    for (s3 = 0; s3 <= :Ring.Faces; s3++)
    {
        call MakeCorner(s0, s1, s2)
        addiu s1, s1, :Corner.Next
        addiu s2, s2, :Face.Next
    }
}


//------------------------------------------------------------------------------
// Places a corner and gives it its light. Takes f22 to f28 from MakeRow.
//------------------------------------------------------------------------------
fnc MakeCorner(EE a0, EE a1, EE a2)                     // ring, corner to write, face
{
    //---------------------------------------------------------------- place
    lwc1 f0, :Ring.Radius(a0)
    lwc1 f1, :Face.Out(a2)
    add.s f0, f0, f1
    lwc1 f1, :Face.Up(a2)
    mul.s f2, f22, f0
    mul.s f3, f25, f1
    add.s f2, f2, f3                        // x
    mul.s f3, f23, f0
    mul.s f4, f26, f1
    add.s f3, f3, f4                        // y
    mul.s f4, f24, f0
    mul.s f5, f27, f1
    add.s f4, f4, f5                        // z, to the front
    setfpr f5, $43c80000                    // 400: the eye is as far away
    sub.s f4, f5, f4
    div.s f4, f5, f4
    mul.s f2, f2, f4
    mul.s f3, f3, f4
    setfpr f4, :Wheel.RimX
    add.s f2, f2, f4
    setfpr f4, :Wheel.Middle
    add.s f3, f3, f4
    setreg t0, :Rings.DropNow
    lwc1 f4, $0(t0)
    add.s f3, f3, f4
    swc1 f2, :Corner.X(a1)
    swc1 f3, :Corner.Y(a1)


    //---------------------------------------------------------------- where it looks
    lwc1 f0, :Face.LookOut(a2)
    lwc1 f1, :Face.LookUp(a2)
    mul.s f2, f22, f0
    mul.s f3, f25, f1
    add.s f2, f2, f3
    mul.s f3, f23, f0
    mul.s f4, f26, f1
    add.s f3, f3, f4
    mul.s f4, f24, f0
    mul.s f5, f27, f1
    add.s f4, f4, f5


    //---------------------------------------------------------------- light
    mtc1 zero, f15
    setfpr f5, $bed70a3d                    // -0.42: a lamp above on the left
    mul.s f5, f2, f5
    setfpr f6, $bf28f5c3                    // -0.66
    mul.s f6, f3, f6
    add.s f5, f5, f6
    setfpr f6, $3f1eb852                    // 0.62
    mul.s f6, f4, f6
    add.s f5, f5, f6
    max.s f5, f5, f15                       // f5 = how much it looks at the lamp
    mul.s f6, f5, f5
    mul.s f6, f6, f6
    mul.s f7, f6, f6
    mul.s f7, f7, f6                        // f7 = its shine: to the power of 12

    setfpr f8, $3f400000                    // 0.75: a second one on the right
    mul.s f8, f2, f8
    setfpr f9, $3e800000                    // 0.25
    mul.s f9, f3, f9
    add.s f8, f8, f9
    setfpr f9, $3f19999a                    // 0.6
    mul.s f9, f4, f9
    add.s f8, f8, f9
    max.s f8, f8, f15
    mul.s f8, f8, f8
    mul.s f8, f8, f8
    mul.s f8, f8, f8
    mul.s f8, f8, f8                        // to the power of 16
    setfpr f9, $3f333333                    // 0.7
    mul.s f8, f8, f9
    add.s f7, f7, f8

    setfpr f6, $3f4ccccd                    // 0.8: brightness of the metal: 0.12 to 0.92
    mul.s f5, f5, f6
    setfpr f6, $3df5c28f                    // 0.12
    add.s f5, f5, f6
    neg.s f6, f0                            // the inner side has the light of the ball
    max.s f6, f6, f15
    max.s f8, f0, f15                       // the lights are on the outer side
    mul.s f8, f8, f28


    //---------------------------------------------------------------- color
    setfpr f13, $437f0000                   // 255
    setfpr f14, $43520000                   // 210
    mul.s f7, f7, f14                       // white
    lwc1 f9, $10(a0)                        // red
    mul.s f9, f9, f5
    add.s f9, f9, f7
    lwc1 f10, $1c(a0)
    mul.s f10, f10, f8
    add.s f9, f9, f10
    min.s f9, f9, f13

    lwc1 f10, $14(a0)                       // green
    mul.s f10, f10, f5
    add.s f10, f10, f7
    lwc1 f11, $20(a0)
    mul.s f11, f11, f8
    add.s f10, f10, f11
    setfpr f11, $42a00000                   // 80
    mul.s f11, f11, f6
    add.s f10, f10, f11
    min.s f10, f10, f13

    lwc1 f11, $18(a0)                       // blue
    mul.s f11, f11, f5
    add.s f11, f11, f7
    lwc1 f12, $24(a0)
    mul.s f12, f12, f8
    add.s f11, f11, f12
    setfpr f12, $432a0000                   // 170
    mul.s f12, f12, f6
    add.s f11, f11, f12
    min.s f11, f11, f13

    cvt.w.s f9, f9
    cvt.w.s f10, f10
    cvt.w.s f11, f11
    mfc1 t0, f9
    mfc1 t1, f10
    mfc1 t2, f11
    sll t1, t1, 8
    sll t2, t2, 16
    or t0, t0, t1
    or t0, t0, t2
    lui t1, $8000
    or t0, t0, t1
    sw t0, :Corner.Color(a1)
}


//------------------------------------------------------------------------------
// Returns 1 if the face between this corner, the next one and the row before looks to the
// front: its corners then turn to the right
//------------------------------------------------------------------------------
fnc FaceSeen(EE a0, EE a1)                              // corner, from one row to the next
{
    subu t0, a0, a1                         // x and y of the corner in the row before
    lwc1 f0, $0(t0)
    lwc1 f1, $4(t0)
    lwc1 f2, $0(a0)
    lwc1 f3, $4(a0)
    lwc1 f4, $10(t0)                        // and of the one next to it
    lwc1 f5, $14(t0)
    sub.s f2, f2, f0
    sub.s f3, f3, f1
    sub.s f4, f4, f0
    sub.s f5, f5, f1
    mul.s f0, f2, f5
    mul.s f1, f3, f4
    c.lt.s f0, f1
    addiu v0, zero, 1
    bc1f :FaceSeen.end
    nop

    v0 = 0

    FaceSeen.end:
}


//------------------------------------------------------------------------------
fnc PutCorners(EE a0, EE a1) \s0,s1                     // corner, register of its point and
{                                                       // of the next one's
    s0 = a0
    s1 = a1
    setreg t0, :Pen
    lw t1, :Corner.Color(s0)
    sw t1, :Pen.Color(t0)
    call PutColor(-1)
    lwc1 f0, :Corner.X(s0)
    lwc1 f1, :Corner.Y(s0)
    call PutPlaceAs(s1, f0, f1)
    setreg t0, :Pen
    lw t1, $18(s0)
    sw t1, :Pen.Color(t0)
    call PutColor(-1)
    lwc1 f0, $10(s0)
    lwc1 f1, $14(s0)
    call PutPlaceAs(s1, f0, f1)
}


//------------------------------------------------------------------------------
// Finds the two rims of a ring as they look on the screen: in each row the corners that are
// farthest to both sides of its way. A second point a bit farther out ends the soft edge.
//------------------------------------------------------------------------------
fnc FindEdges(EE a0, EE a1)                             // corners of the ring, edges to write
{
    setfpr f12, $3fb33333                   // 1.4: width of the soft edge
    for (t0 = 0; t0 < 65; t0++)
    {
        addiu t1, a0, -$b0                  // the rows before and after; the last row is at
        addiu t2, a0, $b0                   // the place of the first
        if (t0 == 0)
        {
            addiu t1, a0, $2b50             // 63 rows on
        }

        if (t0 == 64)
        {
            addiu t2, a0, -$2b50
        }

        lwc1 f0, $0(t2)                     // the way: that of the outer and the inner side
        lwc1 f1, $50(t2)
        lwc1 f2, $0(t1)
        lwc1 f3, $50(t1)
        add.s f0, f0, f1
        add.s f2, f2, f3
        sub.s f2, f0, f2                    // dx
        lwc1 f0, $4(t2)
        lwc1 f1, $54(t2)
        lwc1 f3, $4(t1)
        lwc1 f4, $54(t1)
        add.s f0, f0, f1
        add.s f3, f3, f4
        sub.s f1, f0, f3                    // dy
        neg.s f2, f2
        mul.s f3, f1, f1
        mul.s f4, f2, f2
        add.s f3, f3, f4
        setfpr f4, $38d1b717                // 0.0001
        add.s f3, f3, f4
        sqrt.s f3, f3
        div.s f1, f1, f3                    // f1, f2 = to the side, 1 long
        div.s f2, f2, f3

        setfpr f5, $c7c35000                // -100000: the farthest to this side and to the other
        setfpr f6, $47c35000                // 100000
        daddu t3, a0, zero
        addiu t4, zero, :Ring.Faces

        FindEdges.corner:
            lwc1 f3, :Corner.X(t3)
            lwc1 f4, :Corner.Y(t3)
            mul.s f3, f3, f1
            mul.s f4, f4, f2
            add.s f3, f3, f4
            c.lt.s f5, f3
            nop
            bc1f :FindEdges.other
            nop

            mov.s f5, f3
            sw t3, :Edge.Corner(a1)

            FindEdges.other:
                c.lt.s f3, f6
                nop
                bc1f :FindEdges.next
                nop

            mov.s f6, f3
            sw t3, $10(a1)

            FindEdges.next:
                addiu t4, t4, -1
                bne t4, zero, :FindEdges.corner
                addiu t3, t3, :Corner.Next

        mul.s f1, f1, f12
        mul.s f2, f2, f12
        lw t3, :Edge.Corner(a1)
        lwc1 f3, :Corner.X(t3)
        lwc1 f4, :Corner.Y(t3)
        add.s f3, f3, f1
        add.s f4, f4, f2
        swc1 f3, :Edge.X(a1)
        swc1 f4, :Edge.Y(a1)
        lw t3, $10(a1)
        lwc1 f3, :Corner.X(t3)
        lwc1 f4, :Corner.Y(t3)
        sub.s f3, f3, f1
        sub.s f4, f4, f2
        swc1 f3, $14(a1)
        swc1 f4, $18(a1)
        addiu a0, a0, $b0
        addiu a1, a1, :Edge.Next
    }
}


//------------------------------------------------------------------------------
// The soft edge along one rim of half a ring: the metal fades out, so no steps show
//------------------------------------------------------------------------------
fnc DrawEdge(EE a0) \s0,s1,s2                           // first row
{
    s0 = a0
    setreg t0, :Orb.Stride
    lw s2, $0(t0)
    call BeginShape(:Prim.Strip)
    s1 = 0
    while (s1 <= :Ring.Steps)
    {
        lw t1, :Edge.Corner(s0)
        lw t2, :Corner.Color(t1)
        setreg t0, :Pen
        sw t2, :Pen.Color(t0)
        call PutColor(-1)
        lw t1, :Edge.Corner(s0)
        lwc1 f0, :Corner.X(t1)
        lwc1 f1, :Corner.Y(t1)
        call PutPlace(f0, f1)
        call PutColor(:Color.Clear)
        lwc1 f0, :Edge.X(s0)
        lwc1 f1, :Edge.Y(s0)
        call PutPlace(f0, f1)
        sll t0, s2, 5                       // Edge.Next
        addu s0, s0, t0
        addu s1, s1, s2
    }
}


//==============================================================================
// Tables
//==============================================================================

Rings.Table:
    hexfloat 77                             // steel, near the ball
    hexcode 5
    hexcode 6
    hexcode 7
    hexfloat 150
    hexfloat 160
    hexfloat 178
    hexfloat 20
    hexfloat 120
    hexfloat 200

    hexfloat 91                             // blue, outside
    hexcode 8
    hexcode 9
    hexcode 10
    hexfloat 46
    hexfloat 104
    hexfloat 196
    hexfloat 90
    hexfloat 190
    hexfloat 120

//------------------------------------------------------------------------------
// The oval, 9 wide and 5 thick: out, up, and where it looks: out, up
//------------------------------------------------------------------------------
Rings.Section:
    hexfloat 4.5
    hexfloat 0
    hexfloat 1
    hexfloat 0

    hexfloat 3.64058
    hexfloat 1.46946
    hexfloat 0.60743
    hexfloat 0.79438

    hexfloat 1.39058
    hexfloat 2.37764
    hexfloat 0.17764
    hexfloat 0.9841

    hexfloat -1.39058
    hexfloat 2.37764
    hexfloat -0.17764
    hexfloat 0.9841

    hexfloat -3.64058
    hexfloat 1.46946
    hexfloat -0.60743
    hexfloat 0.79438

    hexfloat -4.5
    hexfloat 0
    hexfloat -1
    hexfloat 0

    hexfloat -3.64058
    hexfloat -1.46946
    hexfloat -0.60743
    hexfloat -0.79438

    hexfloat -1.39058
    hexfloat -2.37764
    hexfloat -0.17764
    hexfloat -0.9841

    hexfloat 1.39058
    hexfloat -2.37764
    hexfloat 0.17764
    hexfloat -0.9841

    hexfloat 3.64058
    hexfloat -1.46946
    hexfloat 0.60743
    hexfloat -0.79438

    hexfloat 4.5
    hexfloat 0
    hexfloat 1
    hexfloat 0

