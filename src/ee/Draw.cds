/*******************************************************************************
 Browser - draws text, icons, rectangles, lines and bands

 The functions collect GS register writes in one packet at Draw.Buffer. FlushDraw sends
 it; a full packet and DrawPicture do that too, so things appear in the order of the calls.

 SetColor, SetBlend, SetTextSize, SetMirror, SetFade, SetMaster, SetPull and SetFloor stay in
 force until they are called again. So does SetCamera, until ResetCamera.
 Positions are pixels on the 640 x 448 screen. Functions with COP1 arguments take parts of
 a pixel. f20 and up survive every call; f0 to f19 do not.
 ******************************************************************************/

define Reg.Prim             $00             // GS registers
define Reg.Rgbaq            $01
define Reg.Uv               $03
define Reg.Xyz2             $05
define Reg.Tex0             $06
define Reg.Clamp            $08
define Reg.Tex1             $14
define Reg.Offset           $18
define Reg.Flush            $3f             // forget the texture that was read
define Reg.Scissor          $40
define Reg.Alpha            $42
define Reg.Test             $47
define Reg.Frame            $4c
define Reg.Zbuf             $4e

define Prim.Rect            $046            // sprite, blended
define Prim.Image           $156            // sprite, blended, textured by pixel
define Prim.Strip           $04c            // triangle strip, blended, a color for each point

define Font.First           32              // characters in the texture: space to ~
define Font.Count           95
define Font.Columns         21              // cells of 24 x 25 pixels

define Float.Half           $3f000000
define Float.1              $3f800000
define Float.16             $41800000
define Float.24             $41c00000
define Float.25             $41c80000
define Float.64             $42800000
define Float.100            $42c80000


//==============================================================================
// Settings
//==============================================================================

fnc InitDraw(void)
{
    setreg t0, :Pen
    setreg t1, :Draw.Buffer
    addiu t1, t1, $10                       // room for the GIF tag
    sw t1, :Pen.End(t0)
    call SetColor(:Color.White)
    call SetBlend(:Blend.Mix)
    call SetTextSize(100)
    call SetMirror(0)
    call SetMaster(:Float.1)
    call SetPull(0)
    call SetFloor(0)
    setreg t0, :Pen
    sw zero, :Pen.Zoom(t0)
}


//------------------------------------------------------------------------------
fnc SetColor(EE a0)                                     // $aabbggrr, $80 = full
{
    setreg t0, :Pen
    sw a0, :Pen.Color(t0)
}


//------------------------------------------------------------------------------
fnc SetBlend(EE a0)                                     // Blend.Mix or Blend.Add
{
    setreg t0, :Pen
    sw a0, :Pen.Blend(t0)
}


//------------------------------------------------------------------------------
fnc SetTextSize(EE a0)                                  // percent; 100 = letters 25 pixels high
{
    mtc1 a0, f0
    cvt.s.w f0, f0
    setfpr f1, :Float.100
    div.s f0, f0, f1
    setreg t0, :Pen
    swc1 f0, :Pen.TextSize(t0)
}


//------------------------------------------------------------------------------
fnc SetMirror(EE a0)                                    // 1 = text and icons upside down
{
    setreg t0, :Pen
    sw a0, :Pen.Mirror(t0)
}


//------------------------------------------------------------------------------
fnc SetFade(EE a0)                                      // float: how visible, 0 to 1
{
    setreg t0, :Pen
    lw t1, :Pen.Master(t0)
    mtc1 a0, f18
    mtc1 t1, f19
    mul.s f18, f18, f19
    swc1 f18, :Pen.Fade(t0)
}


//------------------------------------------------------------------------------
// Fades everything that is drawn from now on, whatever SetFade says
//------------------------------------------------------------------------------
fnc SetMaster(EE a0)                                    // float: how visible, 0 to 1
{
    setreg t0, :Pen
    sw a0, :Pen.Master(t0)
    sw a0, :Pen.Fade(t0)
}


//------------------------------------------------------------------------------
// Draws everything but DrawRect nearer to the middle of the orb, and smaller
//------------------------------------------------------------------------------
fnc SetPull(EE a0)                                      // float: 0 = not at all, 1 = into it,
{                                                       // below 0 = away from it
    setreg t0, :Pen
    sw a0, :Pen.Pull(t0)
}


//------------------------------------------------------------------------------
// Draws points where the floor mirrors them, flat below the orb. Not for DrawRect, text and
// pictures.
//------------------------------------------------------------------------------
fnc SetFloor(EE a0)                                     // 1 = on, 0 = off
{
    setreg t0, :Pen
    sw a0, :Pen.Floor(t0)
}


//------------------------------------------------------------------------------
// Shows everything but DrawRect and DrawPicture larger, with the middle of the orb at another
// place. The GS counts from 1024 meanwhile, so that points may be left of and above the screen.
//------------------------------------------------------------------------------
fnc SetCamera(COP1 f12, COP1 f13, COP1 f14)             // size, x and y of the middle of the orb
{
    setreg t0, :Pen
    swc1 f12, :Pen.Zoom(t0)
    setfpr f2, $44800000                    // 1024
    add.s f13, f13, f2
    add.s f14, f14, f2
    setfpr f0, :Wheel.RimX
    mul.s f0, f0, f12
    sub.s f0, f13, f0
    swc1 f0, :Pen.ShiftX(t0)
    setfpr f1, :Wheel.Middle
    mul.s f1, f1, f12
    sub.s f1, f14, f1
    swc1 f1, :Pen.ShiftY(t0)
    call Put($4000, $4000, :Reg.Offset)
}


//------------------------------------------------------------------------------
fnc ResetCamera(void)
{
    setreg t0, :Pen
    sw zero, :Pen.Zoom(t0)
    call Put(0, 0, :Reg.Offset)
}


//==============================================================================
// Text
//==============================================================================

//------------------------------------------------------------------------------
fnc DrawText(EE a0, EE a1, EE a2)                       // text, left, middle of the line
{
    mtc1 a1, f12
    cvt.s.w f12, f12
    mtc1 a2, f13
    cvt.s.w f13, f13
    call DrawTextAt(a0, f12, f13)
}


//------------------------------------------------------------------------------
// The same with parts of a pixel. Returns the right end in f0. A character that the font
// does not have becomes a question mark.
//------------------------------------------------------------------------------
fnc DrawTextAt(EE a0, COP1 f12, COP1 f13) \s0,s1,f20,f21,f22,f23
{
    s0 = a0
    mov.s f20, f12                          // left
    setreg t0, :Pen
    lwc1 f21, :Pen.TextSize(t0)
    setfpr f1, :Float.25
    mul.s f22, f1, f21                      // height
    setfpr f1, :Float.Half
    mul.s f0, f22, f1
    sub.s f23, f13, f0                      // top
    call BeginImages(:Texture.Font)

    DrawTextAt.next:
        lbu s1, $0(s0)
        beq s1, zero, :DrawTextAt.end
        addiu s0, s0, 1

        addiu s1, s1, -32                   // Font.First
        beq s1, zero, :DrawTextAt.advance   // nothing to draw for a space
        sltiu t0, s1, :Font.Count

        bne t0, zero, :DrawTextAt.known
        nop

        addiu s1, zero, 31                  // ?

    DrawTextAt.known:
        addiu t0, zero, :Font.Columns
        divu s1, t0
        mfhi t1                             // column
        mflo t2                             // row
        mtc1 t1, f16
        cvt.s.w f16, f16
        mtc1 t2, f17
        cvt.s.w f17, f17
        setfpr f18, :Float.24
        setfpr f19, :Float.25
        mul.s f16, f16, f18
        mul.s f17, f17, f19
        setfpr f18, $41b80000               // 23: the last column is where the next cell blends in
        mul.s f14, f18, f21
        call PutImage(f20, f23, f14, f22, f16, f17, f18, f19)

    DrawTextAt.advance:
        setreg t0, :Font.Widths
        sll t1, s1, 2
        addu t0, t0, t1
        lwc1 f0, $0(t0)
        mul.s f0, f0, f21
        beq zero, zero, :DrawTextAt.next
        add.s f20, f20, f0

    DrawTextAt.end:
        mov.s f0, f20
}


//------------------------------------------------------------------------------
fnc DrawTextMiddle(EE a0, COP1 f12, COP1 f13) \s0,f20,f21
{                                                       // text, middle x and y
    s0 = a0
    mov.s f20, f12
    mov.s f21, f13
    call TextWidth(a0)
    setfpr f1, :Float.Half
    mul.s f0, f0, f1
    sub.s f12, f20, f0
    call DrawTextAt(s0, f12, f21)
}


//------------------------------------------------------------------------------
// Like DrawText, but a text that is too wide becomes smaller
//------------------------------------------------------------------------------
fnc DrawTextFit(EE a0, EE a1, EE a2, EE a3) \s0,s1,s2,f20
{                                                       // text, left, middle, width
    s0 = a0
    s1 = a1
    s2 = a2
    mtc1 a3, f20
    cvt.s.w f20, f20
    call TextWidth(a0)
    setreg t0, :Pen
    lwc1 f1, :Pen.TextSize(t0)
    c.le.s f0, f20
    nop
    bc1t :DrawTextFit.draw
    mov.s f2, f1

    mul.s f2, f1, f20
    div.s f2, f2, f0

    DrawTextFit.draw:
        mov.s f20, f1
        swc1 f2, :Pen.TextSize(t0)
        call DrawText(s0, s1, s2)
        setreg t0, :Pen
        swc1 f20, :Pen.TextSize(t0)
}


//------------------------------------------------------------------------------
// Returns the width of a text in f0, in the size that is set
//------------------------------------------------------------------------------
fnc TextWidth(EE a0)
{
    mtc1 zero, f0

    TextWidth.next:
        lbu t0, $0(a0)
        beq t0, zero, :TextWidth.end
        addiu a0, a0, 1

        addiu t0, t0, -32                   // Font.First
        sltiu t1, t0, :Font.Count
        if (t1 == zero)
        {
            addiu t0, zero, 31              // ?
        }

        sll t0, t0, 2
        setreg t1, :Font.Widths
        addu t0, t0, t1
        lwc1 f1, $0(t0)
        beq zero, zero, :TextWidth.next
        add.s f0, f0, f1

    TextWidth.end:
        setreg t0, :Pen
        lwc1 f1, :Pen.TextSize(t0)
        mul.s f0, f0, f1
}


//==============================================================================
// Pictures from textures
//==============================================================================

//------------------------------------------------------------------------------
fnc DrawIcon(EE a0, COP1 f12, COP1 f13, COP1 f14) \f20,f21,f22,f23
{                                                       // number, middle x and y, size
    setfpr f0, :Float.Half
    mul.s f0, f14, f0
    sub.s f20, f12, f0
    sub.s f21, f13, f0
    mov.s f22, f14
    mtc1 a0, f23
    cvt.s.w f23, f23
    setfpr f0, :Float.64
    mul.s f23, f23, f0
    call BeginImages(:Texture.Icons)

    mtc1 zero, f17
    setfpr f18, :Float.64
    call PutImage(f20, f21, f22, f22, f23, f17, f18, f18)
}


//------------------------------------------------------------------------------
// Draws a part of a texture. The place is eight floats: left, top, width and height on the
// screen, then in the texture.
//------------------------------------------------------------------------------
fnc DrawImage(EE a0, EE a1) \s0                         // texture, place
{
    s0 = a1
    call BeginImages(a0)
    lwc1 f12, $00(s0)
    lwc1 f13, $04(s0)
    lwc1 f14, $08(s0)
    lwc1 f15, $0c(s0)
    lwc1 f16, $10(s0)
    lwc1 f17, $14(s0)
    lwc1 f18, $18(s0)
    lwc1 f19, $1c(s0)
    call PutImage(f12, f13, f14, f15, f16, f17, f18, f19)
}


//------------------------------------------------------------------------------
fnc BeginImages(EE a0) \s0                              // texture
{
    s0 = a0
    lw a0, $0(s0)
    lw a1, $4(s0)
    call Put(a0, a1, :Reg.Tex0)
    call Put($61, zero, :Reg.Tex1)          // smooth when scaled
    call Put(5, zero, :Reg.Clamp)
    call BeginShape(:Prim.Image)
}


//------------------------------------------------------------------------------
// Left, top, width and height on the screen, then in the texture
//------------------------------------------------------------------------------
fnc PutImage(COP1 f12, COP1 f13, COP1 f14, COP1 f15, COP1 f16, COP1 f17, COP1 f18, COP1 f19)
{
    setreg t0, :Pen
    lw t0, :Pen.Mirror(t0)
    if (t0 != zero)
    {
        add.s f17, f17, f19
        neg.s f19, f19
    }

    setreg t0, :Pen
    lw t0, :Pen.Pull(t0)
    if (t0 != zero)                         // the middle moves, the size shrinks
    {
        setfpr f3, :Float.Half
        mul.s f0, f14, f3
        add.s f0, f0, f12
        mul.s f1, f15, f3
        add.s f1, f1, f13
        call PullPoint(f0, f1)
        setfpr f3, :Float.Half
        mul.s f14, f14, f2
        mul.s f15, f15, f2
        mul.s f4, f14, f3
        sub.s f12, f0, f4
        mul.s f4, f15, f3
        sub.s f13, f1, f4
    }

    setreg t0, :Pen
    lw t1, :Pen.Zoom(t0)
    if (t1 != zero)
    {
        lwc1 f2, :Pen.Zoom(t0)
        lwc1 f3, :Pen.ShiftX(t0)
        lwc1 f4, :Pen.ShiftY(t0)
        mul.s f12, f12, f2
        mul.s f13, f13, f2
        mul.s f14, f14, f2
        mul.s f15, f15, f2
        add.s f12, f12, f3
        add.s f13, f13, f4
    }

    call PutPoint(:Reg.Uv, f16, f17)
    call PutPoint(:Reg.Xyz2, f12, f13)
    add.s f0, f16, f18
    add.s f1, f17, f19
    call PutPoint(:Reg.Uv, f0, f1)
    add.s f0, f12, f14
    add.s f1, f13, f15
    call PutPoint(:Reg.Xyz2, f0, f1)
}


//==============================================================================
// Shapes
//==============================================================================

//------------------------------------------------------------------------------
fnc DrawRect(EE a0, EE a1, EE a2, EE a3) \s0,s1         // left, top, width, height
{
    addu a2, a0, a2
    addu a3, a1, a3
    sll s0, a1, 20                          // points are sixteenths: y << 16 | x
    sll t0, a0, 4
    or s0, s0, t0
    sll s1, a3, 20
    sll t0, a2, 4
    or s1, s1, t0
    call BeginShape(:Prim.Rect)
    call Put(s0, zero, :Reg.Xyz2)
    call Put(s1, zero, :Reg.Xyz2)
}


//------------------------------------------------------------------------------
// A rectangle that goes from one color to another
//------------------------------------------------------------------------------
fnc DrawShade(EE a0, EE a1, COP1 f12, COP1 f13, COP1 f14, COP1 f15) \s0,s1,f20,f21,f22,f23
{                                                       // colors at the top and at the bottom,
    s0 = a0                                             // left, top, width, height
    s1 = a1
    mov.s f20, f12
    mov.s f21, f13
    add.s f22, f12, f14
    add.s f23, f13, f15
    call SetColor(s0)
    call BeginShape(:Prim.Strip)
    call PutPlace(f20, f21)
    call PutPlace(f22, f21)
    call SetColor(s1)
    call PutColor(-1)
    call PutPlace(f20, f23)
    call PutPlace(f22, f23)
}


//------------------------------------------------------------------------------
fnc DrawLine(COP1 f12, COP1 f13, COP1 f14, COP1 f15, COP1 f16)
{                                                       // from x, y, to x, y, width
    setreg a0, :Draw.Points
    swc1 f12, $0(a0)
    swc1 f13, $4(a0)
    swc1 f14, $8(a0)
    swc1 f15, $c(a0)
    call DrawPath(a0, 2, f16)
}


//------------------------------------------------------------------------------
// A line through points, which are pairs of floats
//------------------------------------------------------------------------------
fnc DrawPath(EE a0, EE a1, COP1 f12) \s0,s1,s2,f20,f21,f22,f23,f24
{                                                       // points, count, width
    s0 = a0
    s1 = a1
    mov.s f24, f12
    call BeginShape(:Prim.Strip)

    for (s2 = 0; s2 < s1; s2++)
    {
        call PathEdge(s0, s1, s2, f24)
        mov.s f20, f0
        mov.s f21, f1
        mov.s f22, f2
        mov.s f23, f3
        add.s f0, f20, f22
        add.s f1, f21, f23
        call PutPlace(f0, f1)
        sub.s f0, f20, f22
        sub.s f1, f21, f23
        call PutPlace(f0, f1)
    }
}


//------------------------------------------------------------------------------
// The same, but the line fades out to both sides
//------------------------------------------------------------------------------
fnc DrawSoftPath(EE a0, EE a1, COP1 f12) \s0,s1,s2,s3,f20,f21,f24
{                                                       // points, count, width
    s0 = a0
    s1 = a1
    neg.s f24, f12                          // one side, then the other

    for (s3 = 0; s3 < 2; s3++)
    {
        call BeginShape(:Prim.Strip)
        for (s2 = 0; s2 < s1; s2++)
        {
            call PathEdge(s0, s1, s2, f24)
            add.s f20, f0, f2
            add.s f21, f1, f3
            mov.s f12, f0
            mov.s f13, f1
            call PutColor(-1)
            call PutPlace(f12, f13)
            call PutColor(:Color.Clear)
            call PutPlace(f20, f21)
        }

        neg.s f24, f24
    }
}


//------------------------------------------------------------------------------
// Bands along a path, each from one distance and color to another. Four words a band:
// distance to the left of the path as seen in its direction, color, and both again.
//------------------------------------------------------------------------------
fnc DrawBands(EE a0, EE a1, EE a2, EE a3) \s0,s1,s2,s3,s4,f20,f21,f22,f23
{                                                       // points, count, bands, their count
    s0 = a0
    s1 = a1
    s2 = a2
    s3 = a3

    DrawBands.next:
        call BeginShape(:Prim.Strip)
        for (s4 = 0; s4 < s1; s4++)
        {
            setfpr f12, $c0000000           // -2
            call PathEdge(s0, s1, s4, f12)
            mov.s f20, f0
            mov.s f21, f1
            mov.s f22, f2
            mov.s f23, f3
            call PutBand(s2, f20, f21, f22, f23)
            addiu a0, s2, 8
            call PutBand(a0, f20, f21, f22, f23)
        }

        addiu s3, s3, -1
        bne s3, zero, :DrawBands.next
        addiu s2, s2, $10
}


//------------------------------------------------------------------------------
fnc PutBand(EE a0, COP1 f12, COP1 f13, COP1 f14, COP1 f15)
{                                                       // distance and color, x, y, and the
    lwc1 f0, $0(a0)                                     // way to distance 1
    mul.s f14, f14, f0
    mul.s f15, f15, f0
    add.s f12, f12, f14
    add.s f13, f13, f15
    lw t0, $4(a0)
    setreg t1, :Pen
    sw t0, :Pen.Color(t1)
    call PutColor(-1)
    call PutPlaceAs(:Reg.Xyz2, f12, f13)
}


//------------------------------------------------------------------------------
// Returns a point of a path in f0, f1 and the way from there to the edge in f2, f3
//------------------------------------------------------------------------------
fnc PathEdge(EE a0, EE a1, EE a2, COP1 f12)             // points, count, number, width
{
    sll t0, a2, 3
    addu t0, a0, t0
    lwc1 f0, $0(t0)
    lwc1 f1, $4(t0)

    daddu t1, t0, zero                      // the direction is that from the point before
    if (a2 != zero)                         // to the point after
    {
        addiu t1, t0, -8
    }

    addiu t3, a1, -1
    daddu t2, t0, zero
    if (a2 != t3)
    {
        addiu t2, t0, 8
    }

    lwc1 f4, $0(t1)
    lwc1 f5, $4(t1)
    lwc1 f6, $0(t2)
    lwc1 f7, $4(t2)
    sub.s f6, f6, f4                        // dx
    sub.s f7, f7, f5                        // dy
    mul.s f4, f6, f6
    mul.s f5, f7, f7
    add.s f4, f4, f5
    sqrt.s f4, f4                           // length
    mtc1 zero, f5
    c.eq.s f4, f5
    nop
    bc1f :PathEdge.scale
    nop

    setfpr f4, :Float.1                     // all three points are the same

    PathEdge.scale:
        setfpr f5, :Float.Half
        mul.s f5, f12, f5
        div.s f5, f5, f4
        mul.s f2, f7, f5
        neg.s f2, f2
        mul.s f3, f6, f5
}


//==============================================================================
// Packet
//==============================================================================

//------------------------------------------------------------------------------
// Starts a shape with the color and blending that are set
//------------------------------------------------------------------------------
fnc BeginShape(EE a0) \s0                               // Prim.Rect, .Image or .Strip
{
    s0 = a0
    setreg t0, :Pen
    lw a0, :Pen.Blend(t0)
    call Put(a0, zero, :Reg.Alpha)
    call Put(s0, zero, :Reg.Prim)
    call PutColor(-1)
}


//------------------------------------------------------------------------------
// The color for the points that follow
//------------------------------------------------------------------------------
fnc PutColor(EE a0)                                     // which bits of the set color to use
{
    setreg t0, :Pen
    lw t1, :Pen.Color(t0)
    and a0, a0, t1
    lw t1, :Pen.Fade(t0)
    setreg t2, :Float.1
    if (t1 != t2)
    {
        mtc1 t1, f0
        srl t1, a0, 24                      // alpha
        mtc1 t1, f1
        cvt.s.w f1, f1
        mul.s f0, f0, f1
        cvt.w.s f0, f0
        mfc1 t1, f0
        sll t1, t1, 24
        sll a0, a0, 8
        srl a0, a0, 8
        or a0, a0, t1
    }

    lw t1, :Pen.End(t0)                     // as Put does it: there are thousands of these
    addiu t3, zero, :Reg.Rgbaq
    sw a0, $0(t1)
    sw t2, $4(t1)
    sd t3, $8(t1)
    addiu t1, t1, $10
    sw t1, :Pen.End(t0)
    setreg t2, :Draw.Limit
    if (t1 == t2)
    {
        call FlushDraw()
    }
}


//------------------------------------------------------------------------------
// A point of a shape on the screen, pulled to the orb as far as SetPull says
//------------------------------------------------------------------------------
fnc PutPlace(COP1 f0, COP1 f1)                          // x, y
{
    call PutPlaceAs(:Reg.Xyz2, f0, f1)
}


//------------------------------------------------------------------------------
fnc PutPlaceAs(EE a0, COP1 f0, COP1 f1)                 // register of the point, x, y
{
    setreg t0, :Pen
    lw t1, :Pen.Pull(t0)
    if (t1 != zero)
    {
        call PullPoint(f0, f1)
        setreg t0, :Pen
    }

    lw t1, :Pen.Floor(t0)
    if (t1 != zero)
    {
        setfpr f4, $43a30000                // 326: the floor
        sub.s f1, f4, f1
        setfpr f5, $3ec28f5c                // 0.38
        mul.s f1, f1, f5
        add.s f1, f1, f4
    }

    lw t1, :Pen.Zoom(t0)
    if (t1 != zero)
    {
        lwc1 f4, :Pen.Zoom(t0)
        lwc1 f5, :Pen.ShiftX(t0)
        lwc1 f6, :Pen.ShiftY(t0)
        mul.s f0, f0, f4
        mul.s f1, f1, f4
        add.s f0, f0, f5
        add.s f1, f1, f6
    }

    mtc1 zero, f4                           // as PutPoint and Put do it
    setfpr f5, :Float.16
    setfpr f6, :Float.Half
    max.s f0, f0, f4
    max.s f1, f1, f4
    mul.s f0, f0, f5
    mul.s f1, f1, f5
    add.s f0, f0, f6
    add.s f1, f1, f6
    cvt.w.s f0, f0
    cvt.w.s f1, f1
    mfc1 t2, f0
    mfc1 t3, f1
    sll t3, t3, 16
    or t2, t2, t3
    lw t1, :Pen.End(t0)
    sw t2, $0(t1)
    sw zero, $4(t1)
    sd a0, $8(t1)
    addiu t1, t1, $10
    sw t1, :Pen.End(t0)
    setreg t2, :Draw.Limit
    if (t1 == t2)
    {
        call FlushDraw()
    }
}


//------------------------------------------------------------------------------
// Returns where the pull takes a point in f0, f1, and its new size in f2. Uses f0 to f4.
//------------------------------------------------------------------------------
fnc PullPoint(COP1 f0, COP1 f1)                         // x, y
{
    setreg t0, :Pen
    lwc1 f3, :Pen.Pull(t0)
    setfpr f2, :Float.1
    sub.s f2, f2, f3
    setfpr f3, :Wheel.RimX
    setfpr f4, :Wheel.Middle
    sub.s f0, f0, f3
    sub.s f1, f1, f4
    mul.s f0, f0, f2
    mul.s f1, f1, f2
    add.s f0, f0, f3
    add.s f1, f1, f4
}


//------------------------------------------------------------------------------
// A point on the screen or in a texture. Below 0 it becomes 0.
//------------------------------------------------------------------------------
fnc PutPoint(EE a0, COP1 f0, COP1 f1)                   // Reg.Xyz2 or Reg.Uv, x, y
{
    mtc1 zero, f4
    max.s f0, f0, f4
    max.s f1, f1, f4
    setfpr f4, :Float.16
    mul.s f0, f0, f4
    mul.s f1, f1, f4
    setfpr f4, :Float.Half                  // round
    add.s f0, f0, f4
    add.s f1, f1, f4
    cvt.w.s f0, f0
    cvt.w.s f1, f1
    mfc1 t0, f0
    mfc1 t1, f1
    sll t1, t1, 16
    daddu a2, a0, zero
    or a0, t0, t1
    call Put(a0, zero, a2)
}


//------------------------------------------------------------------------------
// Adds one register write. Changes no COP1 register.
//------------------------------------------------------------------------------
fnc Put(EE a0, EE a1, EE a2)                            // value low, high, register
{
    setreg t0, :Pen
    lw t1, :Pen.End(t0)
    sw a0, $0(t1)
    sw a1, $4(t1)
    sw a2, $8(t1)
    sw zero, $c(t1)
    addiu t1, t1, $10
    sw t1, :Pen.End(t0)
    setreg t2, :Draw.Limit
    if (t1 == t2)
    {
        call FlushDraw()
    }
}


//------------------------------------------------------------------------------
// Sends what was drawn so far
//------------------------------------------------------------------------------
fnc FlushDraw(void)
{
    setreg t0, :Pen
    lw t1, :Pen.End(t0)
    setreg a0, :Draw.Buffer
    addiu t2, a0, $10
    sw t2, :Pen.End(t0)                    // empty again
    subu t2, t1, t2
    srl t2, t2, 4                           // count of register writes
    if (t2 != zero)
    {
        ori t3, t2, $8000                   // the same tag as in Gs.cds
        sw t3, $0(a0)
        lui t3, $1000
        sw t3, $4(a0)
        addiu t3, zero, $e
        sw t3, $8(a0)
        sw zero, $c(a0)
        addiu a1, t2, 1
        call SendGif(a0, a1)
    }
}


//==============================================================================
// Tables
//==============================================================================

//------------------------------------------------------------------------------
// TEX0: place, size and format as in Textures in Gs.cds
//------------------------------------------------------------------------------
Texture.Environment:                        // 768 x 512
    hexcode $68232300
    hexcode 2

Texture.Logo:
    hexcode $e4023700
    hexcode 5

Texture.Font:
    hexcode $e4022f00
    hexcode 5

Texture.Orb:                                // 64 x 128, see Orb.cds
    hexcode $d8007500
    hexcode 5

Texture.Icons:                              // 64 x 64 each, in the order of the menu
    hexcode $a4023300
    hexcode 5


//------------------------------------------------------------------------------
// How far each character moves the next one, in pixels at size 100
//------------------------------------------------------------------------------
Font.Widths:
    hexfloat 6                          // space
    hexfloat 4.1                        // !
    hexfloat 8.1                        // "
    hexfloat 14.1                       // #
    hexfloat 12.7                       // $
    hexfloat 17.1                       // %
    hexfloat 15.1                       // &
    hexfloat 4.1                        // '
    hexfloat 7.3                        // (
    hexfloat 7.3                        // )
    hexfloat 11.1                       // *
    hexfloat 13.1                       // +
    hexfloat 5.5                        // ,
    hexfloat 9.1                        // -
    hexfloat 4.1                        // .
    hexfloat 8.7                        // /
    hexfloat 12.7                       // 0
    hexfloat 12.7                       // 1
    hexfloat 12.7                       // 2
    hexfloat 12.7                       // 3
    hexfloat 11.3                       // 4
    hexfloat 12.7                       // 5
    hexfloat 12.7                       // 6
    hexfloat 12.7                       // 7
    hexfloat 12.7                       // 8
    hexfloat 12.7                       // 9
    hexfloat 4.1                        // :
    hexfloat 5.5                        // ;
    hexfloat 12.1                       // <
    hexfloat 13.1                       // =
    hexfloat 12.1                       // >
    hexfloat 11.5                       // ?
    hexfloat 18.1                       // @
    hexfloat 13.7                       // A
    hexfloat 13.7                       // B
    hexfloat 13.9                       // C
    hexfloat 14.5                       // D
    hexfloat 12.7                       // E
    hexfloat 12.5                       // F
    hexfloat 14.5                       // G
    hexfloat 14.1                       // H
    hexfloat 4.1                        // I
    hexfloat 10.5                       // J
    hexfloat 13.5                       // K
    hexfloat 12.1                       // L
    hexfloat 16.1                       // M
    hexfloat 14.1                       // N
    hexfloat 15.1                       // O
    hexfloat 13.5                       // P
    hexfloat 15.1                       // Q
    hexfloat 13.7                       // R
    hexfloat 13.1                       // S
    hexfloat 12.7                       // T
    hexfloat 14.1                       // U
    hexfloat 13.3                       // V
    hexfloat 17.7                       // W
    hexfloat 12.7                       // X
    hexfloat 12.7                       // Y
    hexfloat 13.5                       // Z
    hexfloat 7.1                        // [
    hexfloat 8.7                        // \
    hexfloat 7.1                        // ]
    hexfloat 12.1                       // ^
    hexfloat 13.1                       // _
    hexfloat 6.5                        // `
    hexfloat 12.1                       // a
    hexfloat 12.5                       // b
    hexfloat 11.5                       // c
    hexfloat 12.5                       // d
    hexfloat 12.5                       // e
    hexfloat 9.1                        // f
    hexfloat 12.5                       // g
    hexfloat 12.1                       // h
    hexfloat 4.1                        // i
    hexfloat 6.7                        // j
    hexfloat 11.7                       // k
    hexfloat 5.9                        // l
    hexfloat 17.1                       // m
    hexfloat 12.1                       // n
    hexfloat 12.7                       // o
    hexfloat 12.5                       // p
    hexfloat 12.5                       // q
    hexfloat 8.9                        // r
    hexfloat 11.3                       // s
    hexfloat 9.1                        // t
    hexfloat 12.1                       // u
    hexfloat 11.1                       // v
    hexfloat 15.1                       // w
    hexfloat 10.7                       // x
    hexfloat 12.1                       // y
    hexfloat 11.5                       // z
    hexfloat 8.1                        // {
    hexfloat 4.1                        // |
    hexfloat 8.1                        // }
    hexfloat 13.1                       // ~
