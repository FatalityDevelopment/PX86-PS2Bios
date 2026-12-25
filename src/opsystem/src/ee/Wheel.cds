/*******************************************************************************
 Browser - the menu wheel: an arch around the orb with the items along its rim

 The rim is a circle around the middle of the orb, and the outer edge is a circle too, with
 round corners. Rows count from 0 at the top. The highlight moves from row to row; the wheel
 itself only turns when it is pushed past the first or the last one, and then rows have a
 fraction.
 ******************************************************************************/

define Wheel.Top            $42f40000       // 122
define Wheel.Bottom         $43b30000       // 358
define Wheel.Middle         $43700000       // 240, also of the orb
define Wheel.RimX           $42e40000       // 114, also of the orb
define Wheel.RimRadius      $42f40000       // 122
define Wheel.EdgeX          $439e0000       // 316
define Wheel.EdgeRadius     $430c0000       // 140

define Row.FirstY           $4314cccd       // 148.8, the middle of row 0
define Row.Height           $42366666       // 45.6
define Row.First            $bf19999a       // -0.6: where items fade in
define Row.Last             $40933333       // 4.6
define Row.FadeRate         $3fd55555       // 1 / 0.6
define Row.Floor            $40733333       // 3.8: from here on the floor mirrors the item
define Row.Bottom           $40800000       // 4

define Edge.Rim             0
define Edge.Outer           1

define Rim.Count            49              // points
define Outer.Count          67

define Color.Reflection     $00805f46       // alpha is added


//==============================================================================
// Shape
//==============================================================================

//------------------------------------------------------------------------------
// Makes the points of the rim and of the outer edge, from top to bottom
//------------------------------------------------------------------------------
fnc InitWheel(void) \s0
{
    setreg a0, :Wheel.Rim
    setreg a1, :Arc.Rim
    call AddArc(a0, a1)

    setreg s0, :Wheel.Outer
    setfpr f0, $4310fbe7                    // 144.984: the straight part at the top starts at the rim
    swc1 f0, $0(s0)
    setfpr f0, :Wheel.Top
    swc1 f0, $4(s0)
    addiu a0, s0, 8
    call AddArc(a0, :Arc.TopCorner)
    call AddArc(v0, :Arc.Outer)
    call AddArc(v0, :Arc.BottomCorner)
    setfpr f0, $4310fbe7                    // 144.984
    swc1 f0, $0(v0)
    setfpr f0, :Wheel.Bottom
    swc1 f0, $4(v0)
}


//------------------------------------------------------------------------------
// Adds the points of a part of a circle. Returns where the next one goes.
//------------------------------------------------------------------------------
fnc AddArc(EE a0, EE a1)                                // points, arc
{
    lw t0, $00(a1)                          // count
    lwc1 f0, $04(a1)                        // middle
    lwc1 f1, $08(a1)
    lwc1 f2, $0c(a1)                        // first point, from the middle
    lwc1 f3, $10(a1)
    lwc1 f4, $14(a1)                        // cosine and sine of the angle between points
    lwc1 f5, $18(a1)

    AddArc.next:
        add.s f6, f0, f2
        add.s f7, f1, f3
        swc1 f6, $0(a0)
        swc1 f7, $4(a0)
        mul.s f6, f2, f4                    // turn
        mul.s f7, f3, f5
        sub.s f6, f6, f7
        mul.s f7, f2, f5
        mul.s f3, f3, f4
        add.s f3, f3, f7
        mov.s f2, f6
        addiu t0, t0, -1
        bne t0, zero, :AddArc.next
        addiu a0, a0, 8

    daddu v0, a0, zero
}

//------------------------------------------------------------------------------
// Count, middle, first point from the middle, cosine and sine of the angle to the next one
//------------------------------------------------------------------------------
Arc.Rim:                                    // 75 degrees up to 75 down
    hexcode 49
    hexfloat 114
    hexfloat 240
    hexfloat 30.9839
    hexfloat -118
    hexfloat 0.99850155
    hexfloat 0.05472339

Arc.TopCorner:                              // radius 16
    hexcode 8
    hexfloat 386.512
    hexfloat 138
    hexfloat 0
    hexfloat -16
    hexfloat 0.99627031
    hexfloat 0.08628712

Arc.Outer:                                  // 55 degrees up to 55 down
    hexcode 49
    hexfloat 316
    hexfloat 240
    hexfloat 81.8979
    hexfloat -113.546
    hexfloat 0.99922337
    hexfloat 0.03940373

Arc.BottomCorner:                           // radius 16
    hexcode 8
    hexfloat 386.512
    hexfloat 342
    hexfloat 9.0971
    hexfloat 13.1622
    hexfloat 0.99627031
    hexfloat 0.08628712


//------------------------------------------------------------------------------
// Returns x of the rim or of the outer edge at y in f0. Keeps f12.
//------------------------------------------------------------------------------
fnc WheelEdge(EE a0, COP1 f12)                          // Edge.Rim or .Outer, y
{
    setfpr f0, :Wheel.Middle
    sub.s f1, f12, f0
    abs.s f1, f1                            // from the middle
    setfpr f2, :Wheel.RimX
    setfpr f3, :Wheel.RimRadius
    if (a0 != zero)
    {
        setfpr f2, :Wheel.EdgeX
        setfpr f3, :Wheel.EdgeRadius
        setfpr f0, $42e6526f                // 115.161: the round corners start here
        c.le.s f1, f0
        nop
        bc1t :WheelEdge.circle
        nop

        setfpr f0, $42cc0000                // 102
        sub.s f1, f1, f0
        setfpr f2, $43c14189                // 386.512
        setfpr f3, $41800000                // 16
    }

    WheelEdge.circle:
        mul.s f1, f1, f1
        mul.s f3, f3, f3
        sub.s f0, f3, f1
        mtc1 zero, f1
        max.s f0, f0, f1
        sqrt.s f0, f0
        add.s f0, f0, f2
}


//==============================================================================
// Wheel
//==============================================================================

//------------------------------------------------------------------------------
// The place in Menu.Order of row 0, the row of the highlight, rows turned, rows that the
// items still have to rise at the start. The highlight comes when they have arrived. The
// glass fades while the orb pulls the items in.
//------------------------------------------------------------------------------
fnc DrawWheel(EE a0, COP1 f12, COP1 f13, COP1 f14) \s0,s1,f20,f21,f22,f23
{
    s0 = a0
    mov.s f20, f12
    mov.s f21, f13
    mov.s f22, f14
    setreg t0, :Vars
    lw t0, :Var.View(t0)
    addiu t1, zero, 26
    subu a0, t1, t0
    call Progress(a0, 0, 20)
    mfc1 a0, f0
    call SetMaster(a0)
    call SetBlend(:Blend.Mix)
    call DrawGlass(:Glass.Wheel, :Wheel.Top, :Wheel.Bottom)

    add.s f12, f21, f22
    call DrawWheelLines(f12)
    call SetBlend(:Blend.Add)
    call DrawBands(:Wheel.Outer, :Outer.Count, :Bands.OuterGlow, 2)
    call DrawBands(:Wheel.Rim, :Rim.Count, :Bands.RimGlow, 2)
    call SetBlend(:Blend.Mix)
    call DrawBands(:Wheel.Outer, :Outer.Count, :Bands.Outer, 2)

    mtc1 zero, f0
    c.eq.s f22, f0
    nop
    bc1f :DrawWheel.rim
    nop

    call DrawHighlight(f20)

    DrawWheel.rim:
        call SetBlend(:Blend.Mix)
        call DrawBands(:Wheel.Rim, :Rim.Count, :Bands.Rim, 7)
        add.s f12, f21, f22
        call DrawLights(f12)

    call SetMaster(:Float.1)
    call SetBlend(:Blend.Mix)
    for (s1 = 0; s1 < :Menu.Count; s1++)
    {
        subu t0, s1, s0                     // row = (place - first place) mod 6
        if (t0 < 0)
        {
            addiu t0, t0, :Menu.Count
        }

        mtc1 t0, f23
        cvt.s.w f23, f23
        add.s f23, f23, f21
        add.s f12, f23, f22
        call DrawItem(s1, f12, f20)
        mtc1 zero, f0
        c.eq.s f21, f0
        nop
        bc1t :DrawWheel.next
        setfpr f0, $40c00000                // 6: Menu.Count

        sub.s f12, f23, f0                  // while it leaves at one end it comes in at
        call DrawItem(s1, f12, f20)         // the other
        setfpr f0, $40c00000
        add.s f12, f23, f0
        call DrawItem(s1, f12, f20)

        DrawWheel.next:
    }
}


//------------------------------------------------------------------------------
// Returns y of the middle of a row in f0
//------------------------------------------------------------------------------
fnc RowY(COP1 f12)                                      // row
{
    setfpr f0, :Row.Height
    mul.s f0, f0, f12
    setfpr f1, :Row.FirstY
    add.s f0, f0, f1
}


//------------------------------------------------------------------------------
// Fills the wheel between two heights with columns: rows of the table are two places
// between the rim (0) and the outer edge (1) with a color each
//------------------------------------------------------------------------------
fnc DrawGlass(EE a0, EE a1, EE a2) \s0,s1,f20,f21,f22,f23
{                                                       // table, y from, y to (floats)
    s0 = a0
    mtc1 a1, f22
    mtc1 a2, f23

    DrawGlass.column:
        call BeginShape(:Prim.Strip)
        mov.s f20, f22

        DrawGlass.next:
            call PutGlass(s0, f20)
            addiu a0, s0, 8
            call PutGlass(a0, f20)
            c.eq.s f20, f23
            nop
            bc1t :DrawGlass.end
            setfpr f0, $40400000            // 3

            add.s f20, f20, f0
            beq zero, zero, :DrawGlass.next
            min.s f20, f20, f23

        DrawGlass.end:
        addiu s0, s0, $10
        lw t0, $4(s0)
        bne t0, zero, :DrawGlass.column
        nop
}


//------------------------------------------------------------------------------
fnc PutGlass(EE a0, COP1 f12) \s0,f20                   // place and color, y
{
    s0 = a0
    call WheelEdge(:Edge.Rim, f12)
    mov.s f20, f0
    call WheelEdge(:Edge.Outer, f12)
    sub.s f0, f0, f20
    lwc1 f1, $0(s0)
    mul.s f0, f0, f1
    add.s f13, f20, f0
    lw t0, $4(s0)
    setreg t1, :Pen
    sw t0, :Pen.Color(t1)
    call PutColor(-1)
    call PutPlace(f13, f12)
}

Glass.Wheel:
    hexfloat 0
    hexcode $78602406
    hexfloat 0.14
    hexcode $78250d03
    hexfloat 0.14
    hexcode $78250d03
    hexfloat 0.82
    hexcode $781f0c03
    hexfloat 0.82
    hexcode $781f0c03
    hexfloat 1
    hexcode $765a2206
    hexfloat 0
    hexcode 0

Glass.Highlight:                            // goes on over the outer edge
    hexfloat 0
    hexcode $80ff9020
    hexfloat 0.12
    hexcode $7cf46f14
    hexfloat 0.12
    hexcode $7cf46f14
    hexfloat 0.25
    hexcode $78e84c06
    hexfloat 0.25
    hexcode $78e84c06
    hexfloat 0.45
    hexcode $72d24105
    hexfloat 0.45
    hexcode $72d24105
    hexfloat 0.67
    hexcode $6bb93505
    hexfloat 0.67
    hexcode $6bb93505
    hexfloat 0.9
    hexcode $64a02804
    hexfloat 0.9
    hexcode $64a02804
    hexfloat 1.1
    hexcode $4c982504
    hexfloat 1.1
    hexcode $4c982504
    hexfloat 1.32
    hexcode $33902203
    hexfloat 1.32
    hexcode $33902203
    hexfloat 1.54
    hexcode $19881f02
    hexfloat 1.54
    hexcode $19881f02
    hexfloat 1.75
    hexcode $00801c02
    hexfloat 0
    hexcode 0

Glass.HighlightLine:                        // along its top and bottom
    hexfloat 0
    hexcode $80fff0c8
    hexfloat 0.12
    hexcode $7effe5b6
    hexfloat 0.12
    hexcode $7effe5b6
    hexfloat 0.25
    hexcode $7cffdaa2
    hexfloat 0.25
    hexcode $7cffdaa2
    hexfloat 0.45
    hexcode $78ffc884
    hexfloat 0.45
    hexcode $78ffc884
    hexfloat 0.67
    hexcode $74ffb463
    hexfloat 0.67
    hexcode $74ffb463
    hexfloat 0.9
    hexcode $70ffa040
    hexfloat 0.9
    hexcode $70ffa040
    hexfloat 1.1
    hexcode $56ff9135
    hexfloat 1.1
    hexcode $56ff9135
    hexfloat 1.32
    hexcode $39ff8028
    hexfloat 1.32
    hexcode $39ff8028
    hexfloat 1.54
    hexcode $1cff701c
    hexfloat 1.54
    hexcode $1cff701c
    hexfloat 1.75
    hexcode $00ff6010
    hexfloat 0
    hexcode 0


//==============================================================================
// Bands: soft edges and lines along a path. Rows: distance to the right of the path, seen
// from the wheel to the outside, and color; the same again for the other side of the band
//==============================================================================

Bands.OuterGlow:
    hexfloat -9
    hexcode $00f04010
    hexfloat 0
    hexcode $34f04010
    hexfloat 0
    hexcode $34f04010
    hexfloat 5
    hexcode $00f04010

Bands.Outer:
    hexfloat -1.4
    hexcode $00f57828
    hexfloat 0
    hexcode $78ff8c38
    hexfloat 0
    hexcode $78ff8c38
    hexfloat 1.4
    hexcode $00f57828

Bands.RimGlow:
    hexfloat -20
    hexcode $00ff5a0f
    hexfloat -3
    hexcode $48ff5a0f
    hexfloat -3
    hexcode $48ff5a0f
    hexfloat 14
    hexcode $00ff5a0f

Bands.Rim:                                  // dark metal with a bright line on both sides
    hexfloat -8.4
    hexcode $00ff8030
    hexfloat -7.2
    hexcode $78ff9040
    hexfloat -7.2
    hexcode $78ff9040
    hexfloat -6
    hexcode $7e401808
    hexfloat -6
    hexcode $7e401808
    hexfloat -3
    hexcode $7e903810
    hexfloat -3
    hexcode $7e903810
    hexfloat -0.6
    hexcode $7e300f04
    hexfloat -0.6
    hexcode $7e300f04
    hexfloat 0.8
    hexcode $80ffc070
    hexfloat 0.8
    hexcode $80ffc070
    hexfloat 1.6
    hexcode $80ffc070
    hexfloat 1.6
    hexcode $80ffc070
    hexfloat 3
    hexcode $00ff7a20

Bands.Line:
    hexfloat -2.4
    hexcode $00ff8c3c
    hexfloat 0
    hexcode $60ff9d4a
    hexfloat 0
    hexcode $60ff9d4a
    hexfloat 2.4
    hexcode $00ff8c3c

Bands.LightGlow:
    hexfloat -12
    hexcode $00ff7114
    hexfloat -3
    hexcode $60ff7114
    hexfloat -3
    hexcode $60ff7114
    hexfloat 6
    hexcode $00ff7114

Bands.Light:
    hexfloat -5.4
    hexcode $00ffeecd
    hexfloat -4.2
    hexcode $80ffeecd
    hexfloat -4.2
    hexcode $80ffeecd
    hexfloat -2.2
    hexcode $80ffeecd
    hexfloat -2.2
    hexcode $80ffeecd
    hexfloat -1
    hexcode $00ffeecd


//==============================================================================
// Highlight
//==============================================================================

//------------------------------------------------------------------------------
// Lies behind the selected item. Its left end is the rim itself, so it fits every row.
//------------------------------------------------------------------------------
fnc DrawHighlight(COP1 f12) \f20,f21                    // row
{
    call RowY(f12)
    setfpr f1, $41ac0000                    // 21.5
    sub.s f20, f0, f1
    add.s f21, f0, f1
    call SetBlend(:Blend.Mix)
    mfc1 a1, f20
    mfc1 a2, f21
    call DrawGlass(:Glass.Highlight, a1, a2)
    call DrawHighlightLine(f20)
    call DrawHighlightLine(f21)
}


//------------------------------------------------------------------------------
// Bright in the middle, and soft up and down
//------------------------------------------------------------------------------
fnc DrawHighlightLine(COP1 f12) \s0,s1,f20,f21          // y
{
    mov.s f20, f12
    setfpr f21, $c0400000                   // -3
    call SetBlend(:Blend.Add)

    for (s0 = 0; s0 < 2; s0++)
    {
        setreg s1, :Glass.HighlightLine
        DrawHighlightLine.next:
            call DrawFadingRow(s1, f20, f21)
            addiu s1, s1, $10
            lw t0, $4(s1)
            bne t0, zero, :DrawHighlightLine.next
            nop

        neg.s f21, f21
    }
}


//------------------------------------------------------------------------------
fnc DrawFadingRow(EE a0, COP1 f12, COP1 f13) \s0,f20,f21
{                                                       // column, y, how far it fades out
    s0 = a0
    mov.s f20, f12
    add.s f21, f12, f13
    call BeginShape(:Prim.Strip)
    call PutGlass(s0, f20)
    addiu a0, s0, 8
    call PutGlass(a0, f20)
    call PutFaded(s0, f20, f21)
    addiu a0, s0, 8
    call PutFaded(a0, f20, f21)
}


//------------------------------------------------------------------------------
// Like PutGlass for the first y, but clear and at the second
//------------------------------------------------------------------------------
fnc PutFaded(EE a0, COP1 f12, COP1 f13) \s0,f20,f21
{
    s0 = a0
    mov.s f21, f13
    call WheelEdge(:Edge.Rim, f12)
    mov.s f20, f0
    call WheelEdge(:Edge.Outer, f12)
    sub.s f0, f0, f20
    lwc1 f1, $0(s0)
    mul.s f0, f0, f1
    add.s f12, f20, f0
    lw t0, $4(s0)
    setreg t1, :Pen
    sw t0, :Pen.Color(t1)
    call PutColor(:Color.Clear)
    call PutPlace(f12, f21)
}


//==============================================================================
// Items
//==============================================================================

fnc DrawItem(EE a0, COP1 f12, COP1 f13) \s0,s1,f20,f21,f22,f23,f24,f25,f26,f27
{                                                       // place in Menu.Order, row, row of the
    mov.s f20, f12                          // highlight
    mov.s f22, f13
    call ItemAt(a0)
    s0 = v0
    mov.s f13, f22
    setfpr f0, :Row.First
    c.le.s f20, f0
    nop
    bc1t :DrawItem.end
    setfpr f1, :Row.Last

    c.le.s f1, f20
    nop
    bc1t :DrawItem.end
    sub.s f0, f20, f0                       // distance from both ends

    sub.s f1, f1, f20
    min.s f0, f0, f1
    setfpr f1, :Row.FadeRate
    mul.s f0, f0, f1
    setfpr f1, :Float.1
    min.s f21, f0, f1                       // how visible it is, 0 to 1

    sub.s f0, f20, f13
    abs.s f0, f0
    sub.s f0, f1, f0
    mtc1 zero, f1
    max.s f22, f0, f1                       // how close to the highlight, 0 to 1
    call ItemEnabled(s0)
    if (v0 == zero)
    {
        mtc1 zero, f22
        setfpr f0, $3e99999a                // 0.3
        mul.s f21, f21, f0
    }

    setreg t0, :Pen                        // text size 0.78 to 0.87
    setfpr f0, $3db851ec                    // 0.09
    mul.s f0, f22, f0
    setfpr f1, $3f47ae14                    // 0.78
    add.s f27, f0, f1
    swc1 f27, :Pen.TextSize(t0)

    addiu t0, zero, 34                      // icon size, 6 % more when selected
    mtc1 t0, f0
    cvt.s.w f0, f0
    setfpr f1, $3d75c28f                    // 0.06
    mul.s f1, f22, f1
    setfpr f2, :Float.1
    add.s f1, f1, f2
    mul.s f23, f0, f1


    //---------------------------------------------------------------- place
    cvt.w.s f0, f20
    mfc1 a0, f0
    call PullRow(a0)
    mov.s f24, f0                           // shaken by the lightning
    call RowY(f20)
    add.s f26, f0, f24                      // y
    call WheelEdge(:Edge.Rim, f26)
    setfpr f1, $420c0000                    // 35
    add.s f24, f0, f1                       // middle of the icon
    setfpr f1, $41f00000                    // 30
    add.s f25, f24, f1                      // left end of the text


    //---------------------------------------------------------------- color
    setfpr f0, $43000000                    // 128
    mul.s f0, f21, f0
    setfpr f1, :Float.Half
    add.s f0, f0, f1
    cvt.w.s f0, f0
    mfc1 t0, f0
    sll t0, t0, 24
    setreg a0, $00807d7b                    // a selected item stands out by the highlight
    or a0, a0, t0
    call SetColor(a0)

    call DrawItemIcon(s0, f24, f26, f23)
    setreg s1, :Menu.Names
    sll t0, s0, 2
    addu s1, s1, t0
    lw s1, $0(s1)                           // text
    setfpr f0, :Float.1
    add.s f13, f26, f0
    call DrawTextAt(s1, f25, f13)


    //---------------------------------------------------------------- reflection
    setfpr f0, :Row.Floor
    c.le.s f20, f0
    nop
    bc1t :DrawItem.end
    setfpr f0, :Row.Bottom

    sub.s f0, f20, f0                       // strongest in the last row
    abs.s f0, f0
    setfpr f1, :Float.1
    sub.s f0, f1, f0
    mul.s f0, f0, f21
    setfpr f1, :Float.16
    mul.s f0, f0, f1
    setfpr f1, :Float.Half
    add.s f0, f0, f1
    cvt.w.s f0, f0
    mfc1 t0, f0
    beq t0, zero, :DrawItem.end
    sll t0, t0, 24

    setreg a0, :Color.Reflection
    or a0, a0, t0
    call SetColor(a0)
    call SetMirror(1)
    setfpr f26, $43bf0000                   // 382
    setfpr f0, $3f3851ec                    // 0.72
    mul.s f14, f23, f0
    call DrawItemIcon(s0, f24, f26, f14)

    setreg t0, :Pen
    setfpr f0, $3f4ccccd                    // 0.8
    mul.s f0, f27, f0
    swc1 f0, :Pen.TextSize(t0)
    call DrawTextAt(s1, f25, f26)
    call SetMirror(0)

    DrawItem.end:
        call SetPull(0)
}


//------------------------------------------------------------------------------
fnc DrawItemIcon(EE a0, COP1 f12, COP1 f13, COP1 f14)
{                                                       // item, middle x and y, size
    if (a0 == :Menu.Game)                   // the icons have the disc at 0
    {
        a0 = 0
    }

    if (a0 == :Menu.Files)                  // and the folder at 1
    {
        addiu a0, zero, 1
    }
    else
    {
        if (a0 == :Menu.Net)
        {
            addiu a0, zero, 5
        }
    }

    call DrawIcon(a0, f12, f13, f14)
}


//==============================================================================
// Into the orb
//==============================================================================

define Pull.Every           3               // frames from one row to the next
define Pull.Grab            6               // lightning holds the item before it goes
define Pull.Way             10

//------------------------------------------------------------------------------
// Sets the pull for the item in a row. Returns how far lightning shakes it in f0.
//------------------------------------------------------------------------------
fnc PullRow(EE a0) \s0                                  // row
{
    setreg t0, :Vars
    lw t0, :Var.View(t0)
    sll t1, a0, 1
    addu t1, t1, a0
    subu s0, t0, t1                         // frames since the strike
    call Progress(s0, :Pull.Grab, :Pull.Way)
    mul.s f0, f0, f0
    mfc1 a0, f0
    call SetPull(a0)
    mtc1 zero, f0
    if (s0 > 0)
    {
        call RandomSide()
        setfpr f1, $40200000                // 2.5
        mul.s f0, f0, f1
    }
}


//------------------------------------------------------------------------------
// The lightning that takes the items to the orb, and brings them back
//------------------------------------------------------------------------------
fnc DrawMenuStrikes(void) \s0,s1,s2,f20,f21
{
    setreg t0, :Vars
    lw s1, :Var.View(t0)
    if (s1 == zero)
    {
        return
    }

    for (s0 = 0; s0 <= :Menu.LastRow; s0++)
    {
        addiu t0, zero, :Pull.Every
        mult s0, t0
        mflo t0
        subu s2, s1, t0
        addiu t0, s2, -1
        sltiu t0, t0, 16                    // Pull.Grab + Pull.Way
        if (t0 != zero)
        {
            addiu t0, zero, 17
            subu a0, t0, s2
            call Progress(a0, 0, 5)
            mfc1 a0, f0
            call SetFade(a0)
            call PullRow(s0)
            mtc1 s0, f12
            cvt.s.w f12, f12
            call RowY(f12)
            mov.s f21, f0
            call WheelEdge(:Edge.Rim, f21)
            setfpr f1, $420c0000            // 35: the middle of its icon
            add.s f0, f0, f1
            mov.s f1, f21
            call PullPoint(f0, f1)
            mov.s f20, f0
            mov.s f21, f1
            call SetPull(0)
            call StrikeFromOrb(s0, f20, f21)
        }
    }

    call SetFade(:Float.1)
}


//==============================================================================
// Lines and lights
//==============================================================================

//------------------------------------------------------------------------------
// The lines between the rows. They fade out near the top and the bottom.
//------------------------------------------------------------------------------
fnc DrawWheelLines(COP1 f12) \s0,s1,f20                 // rows turned
{
    call FirstLine(f12)
    mov.s f20, f0
    call SetBlend(:Blend.Mix)

    for (s0 = 0; s0 < 9; s0++)
    {
        call FadeLine(f20)
        if (v0 != zero)
        {
            setreg s1, :Draw.Points
            call WheelEdge(:Edge.Rim, f20)
            swc1 f0, $0(s1)
            swc1 f20, $4(s1)
            call WheelEdge(:Edge.Outer, f20)
            swc1 f0, $8(s1)
            swc1 f20, $c(s1)
            call DrawBands(s1, 2, :Bands.Line, 2)
        }

        setfpr f0, :Row.Height
        add.s f20, f20, f0
    }

    call SetFade(:Float.1)
}


//------------------------------------------------------------------------------
// The lights where the lines meet the rim
//------------------------------------------------------------------------------
fnc DrawLights(COP1 f12) \s0,s1,s2,f20,f21              // rows turned
{
    call FirstLine(f12)
    mov.s f20, f0

    for (s0 = 0; s0 < 9; s0++)
    {
        call FadeLine(f20)
        if (v0 != zero)
        {
            setreg s1, :Draw.Points
            setfpr f0, $41000000            // 8
            sub.s f21, f20, f0
            for (s2 = 0; s2 < 5; s2++)      // points along the rim, 4 from one to the next
            {
                call WheelEdge(:Edge.Rim, f21)
                swc1 f0, $0(s1)
                swc1 f21, $4(s1)
                addiu s1, s1, 8
                setfpr f0, $40800000        // 4
                add.s f21, f21, f0
            }

            call SetBlend(:Blend.Add)
            call DrawBands(:Draw.Points, 5, :Bands.LightGlow, 2)
            call SetBlend(:Blend.Mix)
            call DrawBands(:Draw.Points, 5, :Bands.Light, 3)
        }

        setfpr f0, :Row.Height
        add.s f20, f20, f0
    }

    call SetFade(:Float.1)
}


//------------------------------------------------------------------------------
// Returns y of the first of nine lines in f0. Whole wheels of rows do not matter.
//------------------------------------------------------------------------------
fnc FirstLine(COP1 f12)                                 // rows turned
{
    cvt.w.s f0, f12
    cvt.s.w f0, f0
    sub.s f12, f12, f0
    setfpr f0, $bfc00000                    // -1.5
    add.s f12, f12, f0
    call RowY(f12)
}


//------------------------------------------------------------------------------
// Sets how visible a line is. Returns 0 if it is not.
//------------------------------------------------------------------------------
fnc FadeLine(COP1 f12)                                  // y
{
    setfpr f0, $43020000                    // 130: Wheel.Top + 8
    sub.s f0, f12, f0
    setfpr f1, $43af0000                    // 350: Wheel.Bottom - 8
    sub.s f1, f1, f12
    min.s f0, f0, f1
    setfpr f1, $3d4ccccd                    // 0.05
    mul.s f0, f0, f1
    setfpr f1, :Float.1
    min.s f0, f0, f1
    mtc1 zero, f1
    c.le.s f0, f1
    nop
    bc1t :FadeLine.hidden
    mfc1 a0, f0

    call SetFade(a0)
    return 1

    FadeLine.hidden:
        return 0
}
