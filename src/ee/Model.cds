/*******************************************************************************
 Browser - solid things on the screen: memory cards and the other media

 A model is a list of parts, from back to front: plates with round corners. Each has a front,
 sides if it is thick, and a bright edge. SetModel places and turns it, so the light runs over
 it when it moves. A plate as round as it is wide is a disc.
 ******************************************************************************/

define Part.Kind            $00             // row of a model; 0 ends it
define Part.X               $04             // middle
define Part.Y               $08
define Part.Width           $0c             // half of it
define Part.Height          $10
define Part.Round           $14             // radius of the corners
define Part.Back            $18             // depth of the back and the front, to the eye
define Part.Front           $1c
define Part.Top             $20             // colors of the front
define Part.Bottom          $24
define Part.Edge            $28             // color of the edge, 0 = none
define Part.Shine           $2c             // how much light runs over it
define Part.Next            $30

define Kind.Plate           1
define Kind.Liquid          2               // with the liquid of the orb behind glass

define Corner.Points        13              // directions of a round corner; small ones use every
define Arc.Count            52              // second or fourth of them

define Local.X              $00             // point of the outline of a part: place on the
define Local.Y              $04             // model, and where the side looks there
define Local.OutX           $08
define Local.OutY           $0c

define Model.X              $00             // offsets from Model
define Model.Y              $04
define Model.Scale          $08
define Model.CosYaw         $0c
define Model.SinYaw         $10
define Model.CosPitch       $14
define Model.SinPitch       $18
define Model.Shine          $1c             // where the shine is, from the turn
define Model.Light          $20             // float: how bright, 0 to 1; and the same as 0 to 256
define Model.LightInt       $24


//------------------------------------------------------------------------------
// The directions of the points around a plate
//------------------------------------------------------------------------------
fnc InitModels(void) \s0,s1,f20
{
    setreg s0, :Model.Arc
    for (s1 = 0; s1 < :Arc.Count; s1++)
    {
        addiu t1, zero, :Corner.Points
        divu s1, t1
        mfhi t0
        mflo t1                             // corner
        mtc1 t0, f0
        cvt.s.w f0, f0
        setfpr f1, $3caaaa99                // 0.0208333: a quarter of a turn in twelve steps
        mul.s f0, f0, f1
        mtc1 t1, f1
        cvt.s.w f1, f1
        setfpr f2, $3e800000                // 0.25
        mul.s f1, f1, f2
        add.s f20, f0, f1
        mov.s f12, f20
        call Sine(f12)
        swc1 f0, $4(s0)
        setfpr f0, $3e800000                // 0.25
        add.s f12, f20, f0
        call Sine(f12)
        swc1 f0, $0(s0)
        addiu s0, s0, 8
    }
}


//------------------------------------------------------------------------------
// Where the next model stands: middle, scale, turned to the side and up (in turns)
//------------------------------------------------------------------------------
fnc SetModel(COP1 f12, COP1 f13, COP1 f14, COP1 f15, COP1 f16) \s0,f20,f21
{
    setreg s0, :Model
    swc1 f12, :Model.X(s0)
    swc1 f13, :Model.Y(s0)
    swc1 f14, :Model.Scale(s0)
    mov.s f20, f15
    mov.s f21, f16
    setfpr f0, $41100000                    // 9
    mul.s f1, f15, f0
    sub.s f1, f1, f16
    swc1 f1, :Model.Shine(s0)
    mov.s f12, f20
    call Sine(f12)
    swc1 f0, :Model.SinYaw(s0)
    setfpr f0, $3e800000                    // 0.25
    add.s f12, f20, f0
    call Sine(f12)
    swc1 f0, :Model.CosYaw(s0)
    mov.s f12, f21
    call Sine(f12)
    swc1 f0, :Model.SinPitch(s0)
    setfpr f0, $3e800000                    // 0.25
    add.s f12, f21, f0
    call Sine(f12)
    swc1 f0, :Model.CosPitch(s0)
}


//------------------------------------------------------------------------------
fnc SetModelLight(COP1 f12)                             // how bright, 0 to 1
{
    setreg t0, :Model
    swc1 f12, :Model.Light(t0)
    setfpr f0, $43800000                    // 256
    mul.s f0, f12, f0
    cvt.w.s f0, f0
    swc1 f0, :Model.LightInt(t0)
}


//------------------------------------------------------------------------------
// Returns where a point of the model is on the screen in f0, f1. Changes only f0 to f9, t0.
//------------------------------------------------------------------------------
fnc ModelPoint(COP1 f12, COP1 f13, COP1 f14)            // x, y, depth
{
    setreg t0, :Model
    lwc1 f0, :Model.CosYaw(t0)
    lwc1 f1, :Model.SinYaw(t0)
    lwc1 f2, :Model.CosPitch(t0)
    lwc1 f3, :Model.SinPitch(t0)
    mul.s f4, f12, f0
    mul.s f5, f14, f1
    add.s f4, f4, f5                        // x
    mul.s f5, f14, f0
    mul.s f6, f12, f1
    sub.s f5, f5, f6                        // depth
    mul.s f6, f13, f2
    mul.s f7, f5, f3
    sub.s f6, f6, f7                        // y
    mul.s f5, f5, f2
    mul.s f7, f13, f3
    add.s f5, f5, f7
    setfpr f7, $43d20000                    // 420: the eye is as far away
    sub.s f8, f7, f5
    div.s f7, f7, f8
    lwc1 f8, :Model.Scale(t0)
    mul.s f7, f7, f8
    mul.s f0, f4, f7
    mul.s f1, f6, f7
    lwc1 f2, :Model.X(t0)
    lwc1 f3, :Model.Y(t0)
    add.s f0, f0, f2
    add.s f1, f1, f3
}


//------------------------------------------------------------------------------
fnc DrawModel(EE a0) \s0                                // first part
{
    s0 = a0
    call SetBlend(:Blend.Mix)
    setreg t0, :Pen
    lw t1, :Pen.Fade(t0)
    setreg t0, :Model.Fade                  // DrawPart comes back to it
    sw t1, $0(t0)

    DrawModel.next:
        call DrawPart(s0)
        addiu s0, s0, :Part.Next
        lw t0, :Part.Kind(s0)
        bne t0, zero, :DrawModel.next
        nop
}


//------------------------------------------------------------------------------
fnc DrawPart(EE a0) \s0,s1,s2,s3
{
    s0 = a0
    call MakeOutline(s0)
    s3 = v0                                 // s3 = points around it

    //---------------------------------------------------------------- sides
    lwc1 f0, :Part.Back(s0)
    lwc1 f1, :Part.Front(s0)
    c.eq.s f0, f1
    nop
    bc1t :DrawPart.front
    nop

    call BeginShape(:Prim.Strip)
    setreg s1, :Model.Outline
    for (s2 = 0; s2 < s3; s2++)
    {
        lwc1 f12, :Local.OutX(s1)           // light from above on the left
        lwc1 f13, :Local.OutY(s1)
        setfpr f0, $beb33333                // -0.35
        mul.s f0, f12, f0
        setfpr f1, $bf19999a                // -0.6
        mul.s f1, f13, f1
        add.s f0, f0, f1
        setfpr f1, $3f000000                // 0.5
        add.s f12, f0, f1
        mtc1 zero, f13
        lw a0, :Part.Bottom(s0)
        lw a1, :Part.Top(s0)
        call MixColors(a0, a1, f12, f13)
        call SetColor(v0)
        call PutColor(-1)
        lwc1 f12, :Local.X(s1)
        lwc1 f13, :Local.Y(s1)
        lwc1 f14, :Part.Back(s0)
        call ModelPoint(f12, f13, f14)
        call PutPlace(f0, f1)
        call PutColor(-1)
        lwc1 f12, :Local.X(s1)
        lwc1 f13, :Local.Y(s1)
        lwc1 f14, :Part.Front(s0)
        call ModelPoint(f12, f13, f14)
        call PutPlace(f0, f1)
        addiu s1, s1, $10
    }


    //---------------------------------------------------------------- front
    DrawPart.front:
        call BeginShape(:Prim.Strip)
        setreg s1, :Model.Outline
        for (s2 = 0; s2 < s3; s2++)
        {
            lwc1 f12, :Part.X(s0)
            lwc1 f13, :Part.Y(s0)
            call PutFront(s0, f12, f13)
            lwc1 f12, :Local.X(s1)
            lwc1 f13, :Local.Y(s1)
            call PutFront(s0, f12, f13)
            addiu s1, s1, $10
        }

    call FadeWithModel()
    lw t0, :Part.Kind(s0)
    if (t0 == :Kind.Liquid)
    {
        call SetBlend(:Blend.Add)
        call DrawGlassFront(s0, 0, s3)
        call DrawGlassFront(s0, 64, s3)
        call SetBlend(:Blend.Mix)
    }

    lw a1, :Part.Edge(s0)
    if (a1 != zero)
    {
        lwc1 f12, :Part.Front(s0)
        call DrawModelEdge(a1, s3, f12)
    }

    setreg t0, :Model.Fade
    lw a0, $0(t0)
    call SetFade(a0)
}


//------------------------------------------------------------------------------
// Light on a dark model is weaker; its plates stay solid
//------------------------------------------------------------------------------
fnc FadeWithModel(void)
{
    setreg t0, :Model
    lwc1 f0, :Model.Light(t0)
    setreg t0, :Model.Fade
    lwc1 f1, $0(t0)
    mul.s f0, f0, f1
    mfc1 a0, f0
    call SetFade(a0)
}


//------------------------------------------------------------------------------
// The outline of a plate: places on the model and directions. Returns how many points; the
// last one closes it.
//------------------------------------------------------------------------------
fnc MakeOutline(EE a0)                                  // part
{
    lwc1 f0, :Part.X(a0)
    lwc1 f1, :Part.Y(a0)
    lwc1 f4, :Part.Round(a0)
    lwc1 f2, :Part.Width(a0)
    lwc1 f3, :Part.Height(a0)
    sub.s f2, f2, f4                        // to the middle of the corners
    sub.s f3, f3, f4
    setreg t0, :Model.Arc
    setreg t1, :Model.Outline
    t2 = 0                                  // t2 = number of the direction
    addiu t4, zero, 8                       // t4 = bytes to the next one that is used
    addiu t5, zero, 1
    setfpr f5, $41400000                    // 12
    c.lt.s f4, f5
    nop
    bc1f :MakeOutline.next
    setfpr f5, $40600000                    // 3.5

    addiu t4, zero, 16
    addiu t5, zero, 2
    c.lt.s f4, f5
    nop
    bc1f :MakeOutline.next
    nop

    addiu t4, zero, 32
    addiu t5, zero, 4

    MakeOutline.next:
        mov.s f5, f2                        // corners: right below, left below, left above,
        mov.s f6, f3                        // right above
        sltiu t3, t2, 13
        bne t3, zero, :MakeOutline.put
        sltiu t3, t2, 26

        neg.s f5, f2
        bne t3, zero, :MakeOutline.put
        sltiu t3, t2, 39

        neg.s f6, f3
        bne t3, zero, :MakeOutline.put
        nop

        mov.s f5, f2

        MakeOutline.put:
            lwc1 f7, $0(t0)
            lwc1 f8, $4(t0)
            swc1 f7, :Local.OutX(t1)
            swc1 f8, :Local.OutY(t1)
            mul.s f7, f7, f4
            mul.s f8, f8, f4
            add.s f7, f7, f5
            add.s f8, f8, f6
            add.s f7, f7, f0
            add.s f8, f8, f1
            swc1 f7, :Local.X(t1)
            swc1 f8, :Local.Y(t1)
            addiu t1, t1, $10
            addiu t6, zero, :Corner.Points
            divu t2, t6
            mfhi t6
            addiu t7, zero, 12
            bne t6, t7, :MakeOutline.step
            nop

            addiu t0, t0, 8                 // the next corner starts with its first one
            beq zero, zero, :MakeOutline.more
            addiu t2, t2, 1

        MakeOutline.step:
            addu t0, t0, t4
            addu t2, t2, t5

        MakeOutline.more:
            sltiu t3, t2, :Arc.Count
            bne t3, zero, :MakeOutline.next
            nop

    setreg t0, :Model.Outline               // the first point again
    lq t2, $0(t0)
    sq t2, $0(t1)
    subu v0, t1, t0
    srl v0, v0, 4
    addiu v0, v0, 1
}


//------------------------------------------------------------------------------
// A point of the front, with its color
//------------------------------------------------------------------------------
fnc PutFront(EE a0, COP1 f12, COP1 f13) \s0,f20,f21     // part, x, y
{
    s0 = a0
    mov.s f20, f12
    mov.s f21, f13
    lwc1 f0, :Part.X(s0)
    lwc1 f1, :Part.Y(s0)
    lwc1 f2, :Part.Width(s0)
    lwc1 f3, :Part.Height(s0)
    sub.s f0, f20, f0
    div.s f0, f0, f2                        // -1 to 1, across and down
    sub.s f1, f21, f1
    div.s f1, f1, f3
    setfpr f4, $3f000000                    // 0.5
    mul.s f5, f1, f4
    add.s f12, f5, f4                       // 0 at the top, 1 at the bottom

    setfpr f4, $3f4ccccd                    // 0.8: the shine lies across it
    mul.s f0, f0, f4
    setfpr f4, $3ee66666                    // 0.45
    mul.s f1, f1, f4
    add.s f0, f0, f1
    setreg t0, :Model
    lwc1 f1, :Model.Shine(t0)
    sub.s f0, f0, f1
    abs.s f0, f0
    setfpr f1, :Float.1
    sub.s f0, f1, f0
    mtc1 zero, f1
    max.s f0, f0, f1
    mul.s f0, f0, f0
    lwc1 f1, :Part.Shine(s0)
    mul.s f13, f0, f1
    lw a0, :Part.Top(s0)
    lw a1, :Part.Bottom(s0)
    call MixColors(a0, a1, f12, f13)
    call SetColor(v0)
    call PutColor(-1)
    mov.s f12, f20
    mov.s f13, f21
    lwc1 f14, :Part.Front(s0)
    call ModelPoint(f12, f13, f14)
    call PutPlace(f0, f1)
}


//------------------------------------------------------------------------------
// Returns a color between two others, with light added to it
//------------------------------------------------------------------------------
fnc MixColors(EE a0, EE a1, COP1 f12, COP1 f13)         // colors, 0 to 1 between them, light
{
    setfpr f0, $43800000                    // 256
    mul.s f0, f12, f0
    cvt.w.s f0, f0
    mfc1 t0, f0
    cvt.w.s f0, f13
    mfc1 t1, f0
    v0 = 0
    t2 = 0
    setreg t5, :Model
    lw t5, :Model.LightInt(t5)

    MixColors.next:
        srlv t3, a0, t2
        andi t3, t3, 255
        srlv t4, a1, t2
        andi t4, t4, 255
        subu t4, t4, t3
        mult t4, t0
        mflo t4
        sra t4, t4, 8
        addu t3, t3, t4
        addiu t4, zero, 24                  // no light for alpha
        beq t2, t4, :MixColors.put
        nop

        addu t3, t3, t1
        mult t3, t5
        mflo t3
        sra t3, t3, 8
        sltiu t4, t3, 256
        bne t4, zero, :MixColors.put
        nop

        addiu t3, zero, 255

        MixColors.put:
            sllv t3, t3, t2
            or v0, v0, t3
            addiu t2, t2, 8
            sltiu t4, t2, 32
            bne t4, zero, :MixColors.next
            nop
}


//------------------------------------------------------------------------------
// A half of the orb's texture on the front of a plate
//------------------------------------------------------------------------------
fnc DrawGlassFront(EE a0, EE a1, EE a2) \s0,s1,s2,s3,f20
{                                                       // part, first row of texels, points
    s0 = a0
    s3 = a2
    addiu t0, a1, 32
    mtc1 t0, f20
    cvt.s.w f20, f20
    call SetColor($60808080)
    call BeginImages(:Texture.Orb)
    call Put($15c, zero, :Reg.Prim)         // strip, blended, textured, a color for each point
    setreg s1, :Model.Outline
    for (s2 = 0; s2 < s3; s2++)
    {
        lwc1 f12, :Part.X(s0)
        lwc1 f13, :Part.Y(s0)
        call PutGlassPoint(s0, f12, f13, f20)
        lwc1 f12, :Local.X(s1)
        lwc1 f13, :Local.Y(s1)
        call PutGlassPoint(s0, f12, f13, f20)
        addiu s1, s1, $10
    }
}


//------------------------------------------------------------------------------
fnc PutGlassPoint(EE a0, COP1 f12, COP1 f13, COP1 f14) \s0,f20,f21
{                                                       // part, x, y, middle row of texels
    s0 = a0
    mov.s f20, f12
    mov.s f21, f13
    lwc1 f0, :Part.X(s0)
    sub.s f0, f12, f0
    lwc1 f1, :Part.Y(s0)
    sub.s f1, f13, f1
    setfpr f2, $3f1eb852                    // 0.62
    mul.s f0, f0, f2
    mul.s f1, f1, f2
    setfpr f2, $42000000                    // 32
    add.s f0, f0, f2
    add.s f1, f1, f14
    call PutPoint(:Reg.Uv, f0, f1)
    mov.s f12, f20
    mov.s f13, f21
    lwc1 f14, :Part.Front(s0)
    call ModelPoint(f12, f13, f14)
    call PutPlace(f0, f1)
}


//------------------------------------------------------------------------------
// A soft bright line around the front
//------------------------------------------------------------------------------
fnc DrawModelEdge(EE a0, EE a1, COP1 f12) \s0,s1,s2,s3,f20
{                                                       // color, points, depth
    s3 = a1
    mov.s f20, f12
    setreg t0, :Model.Bands
    setreg t1, $00ffffff
    and t1, a0, t1
    setfpr f0, $bfb33333                    // -1.4
    setfpr f1, $3fb33333                    // 1.4
    swc1 f0, $00(t0)
    sw t1, $04(t0)
    sw zero, $08(t0)
    sw a0, $0c(t0)
    sw zero, $10(t0)
    sw a0, $14(t0)
    swc1 f1, $18(t0)
    sw t1, $1c(t0)

    setreg s0, :Model.Outline
    setreg s1, :Model.Path
    for (s2 = 0; s2 < s3; s2++)
    {
        lwc1 f12, :Local.X(s0)
        lwc1 f13, :Local.Y(s0)
        mov.s f14, f20
        call ModelPoint(f12, f13, f14)
        swc1 f0, $0(s1)
        swc1 f1, $4(s1)
        addiu s0, s0, $10
        addiu s1, s1, 8
    }

    call DrawBands(:Model.Path, s3, :Model.Bands, 2)
}


//==============================================================================
// Models: about 104 wide and 124 high
//==============================================================================

Model.Card:                                 // memory card
    hexcode 1                               // body
    hexfloat 0
    hexfloat 0
    hexfloat 51
    hexfloat 61
    hexfloat 9
    hexfloat -7
    hexfloat 5
    hexcode $80583a28
    hexcode $801c0e06
    hexcode $68ffa858
    hexfloat 70

    hexcode 1                               // raised front
    hexfloat 0
    hexfloat 1
    hexfloat 46
    hexfloat 55
    hexfloat 7
    hexfloat 5
    hexfloat 7
    hexcode $80402616
    hexcode $80120803
    hexcode $40ff9040
    hexfloat 60

    hexcode 1                               // connector
    hexfloat 0
    hexfloat -46
    hexfloat 34
    hexfloat 8
    hexfloat 3
    hexfloat 7
    hexfloat 7
    hexcode $80080301
    hexcode $80180a04
    hexcode $50c07038
    hexfloat 0

    hexcode 1                               // contact
    hexfloat -28
    hexfloat -46
    hexfloat 2.7
    hexfloat 5.4
    hexfloat 1
    hexfloat 7
    hexfloat 7.5
    hexcode $8090e8ff
    hexcode $80286ca8
    hexcode $00000000
    hexfloat 120

    hexcode 1                               // contact
    hexfloat -20
    hexfloat -46
    hexfloat 2.7
    hexfloat 5.4
    hexfloat 1
    hexfloat 7
    hexfloat 7.5
    hexcode $8090e8ff
    hexcode $80286ca8
    hexcode $00000000
    hexfloat 120

    hexcode 1                               // contact
    hexfloat -12
    hexfloat -46
    hexfloat 2.7
    hexfloat 5.4
    hexfloat 1
    hexfloat 7
    hexfloat 7.5
    hexcode $8090e8ff
    hexcode $80286ca8
    hexcode $00000000
    hexfloat 120

    hexcode 1                               // contact
    hexfloat -4
    hexfloat -46
    hexfloat 2.7
    hexfloat 5.4
    hexfloat 1
    hexfloat 7
    hexfloat 7.5
    hexcode $8090e8ff
    hexcode $80286ca8
    hexcode $00000000
    hexfloat 120

    hexcode 1                               // contact
    hexfloat 4
    hexfloat -46
    hexfloat 2.7
    hexfloat 5.4
    hexfloat 1
    hexfloat 7
    hexfloat 7.5
    hexcode $8090e8ff
    hexcode $80286ca8
    hexcode $00000000
    hexfloat 120

    hexcode 1                               // contact
    hexfloat 12
    hexfloat -46
    hexfloat 2.7
    hexfloat 5.4
    hexfloat 1
    hexfloat 7
    hexfloat 7.5
    hexcode $8090e8ff
    hexcode $80286ca8
    hexcode $00000000
    hexfloat 120

    hexcode 1                               // contact
    hexfloat 20
    hexfloat -46
    hexfloat 2.7
    hexfloat 5.4
    hexfloat 1
    hexfloat 7
    hexfloat 7.5
    hexcode $8090e8ff
    hexcode $80286ca8
    hexcode $00000000
    hexfloat 120

    hexcode 1                               // contact
    hexfloat 28
    hexfloat -46
    hexfloat 2.7
    hexfloat 5.4
    hexfloat 1
    hexfloat 7
    hexfloat 7.5
    hexcode $8090e8ff
    hexcode $80286ca8
    hexcode $00000000
    hexfloat 120

    hexcode 2                               // window
    hexfloat 0
    hexfloat 6
    hexfloat 37
    hexfloat 33
    hexfloat 7
    hexfloat 7
    hexfloat 8
    hexcode $80401404
    hexcode $80200802
    hexcode $80ffc070
    hexfloat 26

    hexcode 1                               // groove
    hexfloat 0
    hexfloat 46
    hexfloat 20
    hexfloat 1.1
    hexfloat 1
    hexfloat 7
    hexfloat 7
    hexcode $80060200
    hexcode $80080301
    hexcode $00000000
    hexfloat 0

    hexcode 1                               // groove
    hexfloat 0
    hexfloat 50.5
    hexfloat 20
    hexfloat 1.1
    hexfloat 1
    hexfloat 7
    hexfloat 7
    hexcode $80060200
    hexcode $80080301
    hexcode $00000000
    hexfloat 0

    hexcode 1                               // light
    hexfloat 34
    hexfloat 48
    hexfloat 2.2
    hexfloat 2.2
    hexfloat 2.2
    hexfloat 7
    hexfloat 8
    hexcode $80fff0b0
    hexcode $80ff9030
    hexcode $60ff8020
    hexfloat 0

    hexcode 0


Model.Usb:                                  // USB drive
    hexcode 1                               // plug
    hexfloat 0
    hexfloat -44
    hexfloat 15
    hexfloat 17
    hexfloat 2
    hexfloat -4
    hexfloat 4
    hexcode $80d8d0c8
    hexcode $80807468
    hexcode $60fff0e0
    hexfloat 110

    hexcode 1                               // hole
    hexfloat -6.5
    hexfloat -48
    hexfloat 3.4
    hexfloat 3.4
    hexfloat 0.6
    hexfloat 4
    hexfloat 4.2
    hexcode $80100a06
    hexcode $80201408
    hexcode $00000000
    hexfloat 0

    hexcode 1                               // hole
    hexfloat 6.5
    hexfloat -48
    hexfloat 3.4
    hexfloat 3.4
    hexfloat 0.6
    hexfloat 4
    hexfloat 4.2
    hexcode $80100a06
    hexcode $80201408
    hexcode $00000000
    hexfloat 0

    hexcode 1                               // body
    hexfloat 0
    hexfloat 16
    hexfloat 25
    hexfloat 45
    hexfloat 11
    hexfloat -7
    hexfloat 7
    hexcode $80583a28
    hexcode $801c0e06
    hexcode $68ffa858
    hexfloat 70

    hexcode 2                               // window
    hexfloat 0
    hexfloat 12
    hexfloat 15
    hexfloat 24
    hexfloat 8
    hexfloat 7
    hexfloat 8
    hexcode $80401404
    hexcode $80200802
    hexcode $80ffc070
    hexfloat 26

    hexcode 1                               // light
    hexfloat 0
    hexfloat 48
    hexfloat 2.6
    hexfloat 2.6
    hexfloat 2.6
    hexfloat 7
    hexfloat 8
    hexcode $80fff0b0
    hexcode $80ff9030
    hexcode $60ff8020
    hexfloat 0

    hexcode 0


Model.Hdd:                                  // hard disk
    hexcode 1                               // body
    hexfloat 0
    hexfloat 0
    hexfloat 49
    hexfloat 61
    hexfloat 6
    hexfloat -9
    hexfloat 5
    hexcode $80786a60
    hexcode $80302620
    hexcode $68ffc890
    hexfloat 60

    hexcode 1                               // frame
    hexfloat 0
    hexfloat 0
    hexfloat 45
    hexfloat 57
    hexfloat 5
    hexfloat 5
    hexfloat 6
    hexcode $80281a12
    hexcode $80100804
    hexcode $40c08050
    hexfloat 30

    hexcode 1                               // platter
    hexfloat -2
    hexfloat -14
    hexfloat 38
    hexfloat 38
    hexfloat 38
    hexfloat 6
    hexfloat 7
    hexcode $80e0d4c8
    hexcode $80786c62
    hexcode $70fff4e8
    hexfloat 150

    hexcode 1                               // track
    hexfloat -2
    hexfloat -14
    hexfloat 27
    hexfloat 27
    hexfloat 27
    hexfloat 7
    hexfloat 7
    hexcode $80b8aca2
    hexcode $80a09488
    hexcode $30fff0e0
    hexfloat 120

    hexcode 1                               // hub
    hexfloat -2
    hexfloat -14
    hexfloat 10
    hexfloat 10
    hexfloat 10
    hexfloat 7
    hexfloat 9
    hexcode $80f0e8e0
    hexcode $80685c54
    hexcode $70ffffff
    hexfloat 60

    hexcode 1                               // hub
    hexfloat -2
    hexfloat -14
    hexfloat 4
    hexfloat 4
    hexfloat 4
    hexfloat 9
    hexfloat 9
    hexcode $80302018
    hexcode $80181008
    hexcode $00000000
    hexfloat 0

    hexcode 1                               // arm
    hexfloat 24
    hexfloat 12
    hexfloat 3.4
    hexfloat 25
    hexfloat 3
    hexfloat 8
    hexfloat 11
    hexcode $80e8dcd0
    hexcode $80807468
    hexcode $50fff0e0
    hexfloat 70

    hexcode 1                               // pivot
    hexfloat 24
    hexfloat 36
    hexfloat 8
    hexfloat 8
    hexfloat 8
    hexfloat 7
    hexfloat 11
    hexcode $80d0c4b8
    hexcode $80605448
    hexcode $60fff0e0
    hexfloat 60

    hexcode 2                               // window
    hexfloat -12
    hexfloat 43
    hexfloat 26
    hexfloat 10
    hexfloat 4
    hexfloat 6
    hexfloat 7
    hexcode $80401404
    hexcode $80200802
    hexcode $80ffc070
    hexfloat 26

    hexcode 0


Model.Cd:                                   // disc
    hexcode 1                               // rim
    hexfloat 0
    hexfloat 0
    hexfloat 58
    hexfloat 58
    hexfloat 58
    hexfloat -1.5
    hexfloat 1.5
    hexcode $80e8d8d0
    hexcode $80907068
    hexcode $80fff0e0
    hexfloat 150

    hexcode 1                               // data
    hexfloat 0
    hexfloat 0
    hexfloat 54
    hexfloat 54
    hexfloat 54
    hexfloat 1.5
    hexfloat 1.5
    hexcode $80f0a878
    hexcode $80a878c0
    hexcode $30ffffff
    hexfloat 170

    hexcode 1                               // data
    hexfloat 0
    hexfloat 0
    hexfloat 38
    hexfloat 38
    hexfloat 38
    hexfloat 1.5
    hexfloat 1.5
    hexcode $80c0c880
    hexcode $80e09868
    hexcode $20ffffff
    hexfloat 170

    hexcode 2                               // ring
    hexfloat 0
    hexfloat 0
    hexfloat 21
    hexfloat 21
    hexfloat 21
    hexfloat 1.5
    hexfloat 1.5
    hexcode $80604030
    hexcode $80402018
    hexcode $80ffd8b0
    hexfloat 60

    hexcode 1                               // hole
    hexfloat 0
    hexfloat 0
    hexfloat 8
    hexfloat 8
    hexfloat 8
    hexfloat 1.5
    hexfloat 1.5
    hexcode $80140600
    hexcode $80140600
    hexcode $70ffd0a0
    hexfloat 0

    hexcode 0


Model.Host:                                 // the computer that has the host folder
    hexcode 1                               // stand
    hexfloat 0
    hexfloat 40
    hexfloat 9
    hexfloat 14
    hexfloat 2
    hexfloat -4
    hexfloat 2
    hexcode $80685c52
    hexcode $80382e28
    hexcode $40c08050
    hexfloat 30

    hexcode 1                               // foot
    hexfloat 0
    hexfloat 54
    hexfloat 30
    hexfloat 5
    hexfloat 4
    hexfloat -9
    hexfloat 5
    hexcode $80786a60
    hexcode $80302620
    hexcode $68ffc890
    hexfloat 60

    hexcode 1                               // body
    hexfloat 0
    hexfloat -9
    hexfloat 58
    hexfloat 43
    hexfloat 6
    hexfloat -6
    hexfloat 5
    hexcode $80786a60
    hexcode $80302620
    hexcode $68ffc890
    hexfloat 60

    hexcode 1                               // frame
    hexfloat 0
    hexfloat -9
    hexfloat 53
    hexfloat 38
    hexfloat 4
    hexfloat 5
    hexfloat 6
    hexcode $80281a12
    hexcode $80100804
    hexcode $40c08050
    hexfloat 30

    hexcode 2                               // screen
    hexfloat 0
    hexfloat -9
    hexfloat 49
    hexfloat 34
    hexfloat 3
    hexfloat 6
    hexfloat 7
    hexcode $80401404
    hexcode $80200802
    hexcode $80ffc070
    hexfloat 26

    hexcode 0


Model.Save:                                 // a save without an icon
    hexcode 1                           // body
    hexfloat 0
    hexfloat 0
    hexfloat 48
    hexfloat 58
    hexfloat 10
    hexfloat -8
    hexfloat 5
    hexcode $80806048
    hexcode $80301808
    hexcode $68ffb870
    hexfloat 80

    hexcode 2                           // window
    hexfloat 0
    hexfloat 0
    hexfloat 38
    hexfloat 48
    hexfloat 6
    hexfloat 5
    hexfloat 6
    hexcode $80401404
    hexcode $80200802
    hexcode $80ffc070
    hexfloat 26

    hexcode 1                           // line
    hexfloat 0
    hexfloat -20
    hexfloat 24
    hexfloat 3
    hexfloat 3
    hexfloat 6
    hexfloat 7
    hexcode $80ffd8b0
    hexcode $80e0a060
    hexcode $00000000
    hexfloat 0

    hexcode 1                           // line
    hexfloat 0
    hexfloat -4
    hexfloat 24
    hexfloat 3
    hexfloat 3
    hexfloat 6
    hexfloat 7
    hexcode $80ffd8b0
    hexcode $80e0a060
    hexcode $00000000
    hexfloat 0

    hexcode 1                           // line
    hexfloat -8
    hexfloat 12
    hexfloat 16
    hexfloat 3
    hexfloat 3
    hexfloat 6
    hexfloat 7
    hexcode $80ffd8b0
    hexcode $80e0a060
    hexcode $00000000
    hexfloat 0

    hexcode 0


//------------------------------------------------------------------------------
// The menu icon of Files & Storage, in the colors of the icon texture
//------------------------------------------------------------------------------
Model.Folder:
    hexcode 1                               // tab
    hexfloat -24
    hexfloat -32
    hexfloat 24
    hexfloat 12
    hexfloat 6
    hexfloat 0
    hexfloat 0
    hexcode $80f4e8e0
    hexcode $80d0bcac
    hexcode $00000000
    hexfloat 0

    hexcode 1                               // back
    hexfloat 0
    hexfloat -2
    hexfloat 49
    hexfloat 36
    hexfloat 7
    hexfloat 0
    hexfloat 0
    hexcode $80d8c8bc
    hexcode $80907c6c
    hexcode $00000000
    hexfloat 0

    hexcode 1                               // sheet
    hexfloat 0
    hexfloat -6
    hexfloat 41
    hexfloat 30
    hexfloat 3
    hexfloat 0
    hexfloat 0
    hexcode $80fffcf8
    hexcode $80f0e8e0
    hexcode $00000000
    hexfloat 0

    hexcode 1                               // front
    hexfloat 0
    hexfloat 9
    hexfloat 51
    hexfloat 27
    hexfloat 8
    hexfloat 0
    hexfloat 0
    hexcode $80fff4ec
    hexcode $80b09c8c
    hexcode $40ffffff
    hexfloat 0

    hexcode 0


Model.File:                                 // in the lists
    hexcode 1                           // sheet
    hexfloat 0
    hexfloat 0
    hexfloat 34
    hexfloat 46
    hexfloat 4
    hexfloat 0
    hexfloat 0
    hexcode $80f0dcc8
    hexcode $80b09478
    hexcode $00000000
    hexfloat 0

    hexcode 1                           // line
    hexfloat 0
    hexfloat -22
    hexfloat 22
    hexfloat 3.5
    hexfloat 0
    hexfloat 0
    hexfloat 0
    hexcode $80804830
    hexcode $80804830
    hexcode $00000000
    hexfloat 0

    hexcode 1                           // line
    hexfloat 0
    hexfloat -4
    hexfloat 22
    hexfloat 3.5
    hexfloat 0
    hexfloat 0
    hexfloat 0
    hexcode $80804830
    hexcode $80804830
    hexcode $00000000
    hexfloat 0

    hexcode 1                           // line
    hexfloat -6
    hexfloat 14
    hexfloat 16
    hexfloat 3.5
    hexfloat 0
    hexfloat 0
    hexfloat 0
    hexcode $80804830
    hexcode $80804830
    hexcode $00000000
    hexfloat 0

    hexcode 0
