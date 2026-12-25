/*******************************************************************************
 Browser - the 3D icons of game saves

 A save names its icon file in icon.sys. The file has a header, the points (three for each
 triangle) in one or more shapes, an animation and a texture of 128 x 128. The background
 work reads it; RenderIcon turns the model and draws it with a depth buffer into a picture,
 from where it goes to its place in Texture.SaveIcons. The selected icon is drawn anew in each
 frame, any other only once.
 ******************************************************************************/

define IconSys.File         260             // name of the icon file in icon.sys
define IconSys.Size         964

define IconFile.Magic       $00             // the icon file
define IconFile.Shapes      $04
define IconFile.Texture     $08             // which kind; bit 3 = packed
define IconFile.Count       $10             // points
define IconFile.Header      20
define IconFile.Animation   20              // bytes, then its frames

define Icon.Most            $00040000       // bytes of a file

define Turn.Speed           $3b888889       // 1 / 240 of a turn in a frame


//==============================================================================
// Table
//==============================================================================

//------------------------------------------------------------------------------
fnc IconAt(EE a0)                                       // place, 0 to 7; returns its variables
{
    setreg v0, :Icons
    sll t0, a0, 6                           // Icon.Next
    addu v0, v0, t0
}


//------------------------------------------------------------------------------
fnc ResetIcons(void)
{
    setreg t0, :Icons
    addiu t1, zero, 8
    addiu t2, zero, -1

    ResetIcons.next:
        sw t2, :Icon.Save(t0)
        addiu t1, t1, -1
        bne t1, zero, :ResetIcons.next
        addiu t0, t0, :Icon.Next

    setreg t0, :Work                        // what is being read now does not count
    lw t1, :Work.Icons(t0)
    addiu t1, t1, 1
    sw t1, :Work.Icons(t0)
}


//------------------------------------------------------------------------------
// Returns the place of the next icon to read, or -1. An old one must be in the orb first.
//------------------------------------------------------------------------------
fnc NextIcon(void) \s0,s1,s2
{
    setreg t0, :Vars
    lw t0, :Var.Stage(t0)
    if (t0 != :Stage.Saves)
    {
        return -1
    }

    call PickedSlot()
    lw t0, :Slot.State(v0)
    if (t0 != :Slot.Ready)
    {
        return -1
    }

    lw s2, :Slot.Count(v0)
    setreg t0, :Card
    lw s0, :Card.Top(t0)                    // s0 = save
    addiu s1, s0, 8                         // Saves.Places
    if (s1 < s2)
    {
        s2 = s1
    }

    NextIcon.next:
        if (s0 >= s2)
        {
            return -1
        }

        andi a0, s0, 7
        call IconAt(a0)
        lw t0, :Icon.Save(v0)
        beq t0, s0, :NextIcon.skip
        nop

        andi a0, s0, 7
        addiu a0, a0, :Thing.Saves
        call ThingAt(a0)
        lw t0, :Thing.Out(v0)
        bne t0, zero, :NextIcon.skip
        nop

        andi v0, s0, 7
        return v0

    NextIcon.skip:
        beq zero, zero, :NextIcon.next
        addiu s0, s0, 1
}


//==============================================================================
// Reading
//==============================================================================

//------------------------------------------------------------------------------
// Runs in the background
//------------------------------------------------------------------------------
fnc LoadIcon(EE a0) \s0,s1,s2,s3,s4,s5,s6               // place
{
    if (a0 < 0)
    {
        return
    }

    s0 = a0
    setreg t0, :Card
    lw s1, :Card.Pick(t0)                   // s1 = slot
    lw t1, :Card.Top(t0)
    subu t2, s0, t1
    andi t2, t2, 7
    addu s2, t1, t2                         // s2 = save
    setreg t0, :Work
    lw s3, :Work.Icons(t0)
    call IconAt(s0)
    s4 = v0                                 // s4 = variables of the icon
    call SaveAt(s1, s2)
    addiu s5, v0, :File.Name


    //---------------------------------------------------------------- size of the save
    call SavePath(s5, :Text.All)
    call CardList(s1, :Work.Path, :Work.Buffer, 128)
    setreg t0, :Work.Buffer
    s6 = 0

    LoadIcon.sum:
        blez v0, :LoadIcon.size
        lhu t1, :File.Attributes(t0)

        andi t1, t1, $20
        bne t1, zero, :LoadIcon.folder
        lw t1, :File.Size(t0)

        addiu t1, t1, 1023                  // a card gives space in KB
        srl t1, t1, 10
        addu s6, s6, t1

        LoadIcon.folder:
            addiu v0, v0, -1
            beq zero, zero, :LoadIcon.sum
            addiu t0, t0, 64

    LoadIcon.size:
        sw s6, :Icon.Size(s4)
        addiu s6, zero, :Icon.Missing


    //---------------------------------------------------------------- icon.sys
    call SavePath(s5, :Text.IconName)
    call ReadFile(s1, :Work.Path, :Work.Buffer, :IconSys.Size)
    if (v0 < :IconSys.Size)
    {
        goto :LoadIcon.done
    }

    setreg t0, :Work.Buffer
    lw t1, $0(t0)
    if (t1 != $44325350)                    // "PS2D"
    {
        goto :LoadIcon.done
    }

    lbu t1, :IconSys.File(t0)
    sb zero, $143(t0)                       // the name has 64 characters at most
    if (t1 == zero)
    {
        goto :LoadIcon.done
    }


    //---------------------------------------------------------------- icon file
    addiu a1, t0, :IconSys.File
    call SavePath(s5, a1)
    call IconData(s0)
    daddu a2, v0, zero
    call ReadFile(s1, :Work.Path, a2, :Icon.Most)
    daddu a1, v0, zero
    call ParseIcon(s0, a1)
    if (v0 != zero)
    {
        addiu s6, zero, :Icon.Model
    }

    LoadIcon.done:
        setreg t0, :Work
        lw t0, :Work.Icons(t0)
        if (t0 != s3)                       // another card was opened meanwhile
        {
            return
        }

        sw s6, :Icon.State(s4)
        addiu t0, zero, 1
        sw t0, :Icon.Dirty(s4)
        sw zero, :Icon.Time(s4)
        setfpr f0, $3d23d70a                // 0.04: turned a little to the side
        swc1 f0, :Icon.Angle(s4)
        sw s2, :Icon.Save(s4)
}

string Text.All "*"
string Text.IconName "icon.sys"


//------------------------------------------------------------------------------
// Puts /folder/file into Work.Path
//------------------------------------------------------------------------------
fnc SavePath(EE a0, EE a1) \s0                          // folder, file
{
    s0 = a1
    setreg t0, :Work.Path
    addiu t1, zero, 47                      // /
    sb t1, $0(t0)
    daddu a1, a0, zero
    addiu a0, t0, 1
    call AddText(a0, a1)
    addiu t1, zero, 47
    sb t1, $0(v0)
    addiu a0, v0, 1
    call AddText(a0, s0)
}


//------------------------------------------------------------------------------
// Reads a file from its start. Returns the bytes, or below 0.
//------------------------------------------------------------------------------
fnc ReadFile(EE a0, EE a1, EE a2, EE a3) \s0,s1,s2      // slot, path, where to, most
{
    s0 = a2
    s1 = a3
    call CardOpen(a0, a1, :Open.Read)
    if (v0 < 0)
    {
        return
    }

    s2 = v0
    addiu a2, s1, -32                       // CardRead rounds up
    call CardRead(s2, s0, a2)
    s0 = v0
    call CardClose(s2)
    return s0
}


//------------------------------------------------------------------------------
fnc IconData(EE a0)                                     // place; returns where its file is
{
    setreg v0, :Icon.Files
    sll t0, a0, 18                          // Icon.Most
    addu v0, v0, t0
}


//------------------------------------------------------------------------------
// Checks the file and unpacks its texture. Returns 0 if it is not an icon.
//------------------------------------------------------------------------------
fnc ParseIcon(EE a0, EE a1) \s0,s1,s2                   // place, bytes
{
    s0 = a0
    call IconAt(s0)
    s1 = v0
    call IconData(s0)
    s2 = v0
    addu t9, s2, a1                         // t9 = end of the file
    if (a1 < 256)
    {
        return 0
    }

    lw t0, :IconFile.Magic(s2)
    lw t1, :IconFile.Shapes(s2)
    lw t2, :IconFile.Count(s2)
    if (t0 != $00010000)
    {
        return 0
    }

    addiu t3, t1, -1
    sltiu t3, t3, 16
    beq t3, zero, :ParseIcon.bad
    addiu t3, t2, -3

    sltiu t3, t3, 12000
    beq t3, zero, :ParseIcon.bad
    nop

    sw t1, :Icon.Shapes(s1)
    sw t2, :Icon.Count(s1)
    sll t1, t1, 3                           // bytes of a point
    addiu t1, t1, 16
    mult t1, t2
    mflo t3
    addu t3, s2, t3
    addiu t3, t3, :IconFile.Header          // t3 = animation
    addiu t4, t3, :IconFile.Animation
    sltu t5, t4, t9
    beq t5, zero, :ParseIcon.bad
    lhu t5, $4(t3)                          // its frames
    lhu t6, $6(t3)

    sll t6, t6, 16
    or t5, t5, t6
    sw t5, :Icon.Length(s1)
    lhu t5, $10(t3)                         // how many shapes it shows

    ParseIcon.frame:
        blez t5, :ParseIcon.texture
        addiu t5, t5, -1

        sltu t6, t4, t9
        beq t6, zero, :ParseIcon.bad
        lhu t6, $4(t4)                      // keys

        sll t6, t6, 3
        addu t4, t4, t6
        beq zero, zero, :ParseIcon.frame
        addiu t4, t4, 8

    ParseIcon.texture:
        setreg t7, :Icon.Textures
        sll t6, s0, 15
        addu t7, t7, t6
        addiu t8, zero, $4000               // t8 = pixels to go
        lw t6, :IconFile.Texture(s2)
        andi t6, t6, 8
        beq t6, zero, :ParseIcon.plain
        nop

        addiu t4, t4, 4                     // after its size

    ParseIcon.run:                          // a code: how often the next pixel comes, or
        sltu t6, t4, t9                     // $10000 less how many follow
        beq t6, zero, :ParseIcon.end
        lhu t0, $0(t4)

        addiu t4, t4, 2
        ori t1, zero, $ff00
        sltu t1, t0, t1
        beq t1, zero, :ParseIcon.copy
        nop

        lhu t2, $0(t4)
        beq t0, zero, :ParseIcon.run
        addiu t4, t4, 2

        ParseIcon.repeat:
            sh t2, $0(t7)
            addiu t7, t7, 2
            addiu t8, t8, -1
            beq t8, zero, :ParseIcon.end
            addiu t0, t0, -1

            bne t0, zero, :ParseIcon.repeat
            nop

        beq zero, zero, :ParseIcon.run
        nop

        ParseIcon.copy:
            lhu t2, $0(t4)
            addiu t4, t4, 2
            sh t2, $0(t7)
            addiu t7, t7, 2
            addiu t8, t8, -1
            beq t8, zero, :ParseIcon.end
            addiu t0, t0, 1

            ori t1, zero, $ffff
            sltu t1, t1, t0
            beq t1, zero, :ParseIcon.copy
            nop

        beq zero, zero, :ParseIcon.run
        nop

    ParseIcon.plain:                        // the last 32 KB
        ori t4, zero, $8000
        subu t4, t9, t4
        sltu t6, t4, t3
        beq t6, zero, :ParseIcon.pixel
        nop

        ori t2, zero, $ffff                 // there is none: white

        ParseIcon.white:
            sh t2, $0(t7)
            addiu t8, t8, -1
            bne t8, zero, :ParseIcon.white
            addiu t7, t7, 2

        beq zero, zero, :ParseIcon.end
        nop

        ParseIcon.pixel:
            lhu t2, $0(t4)
            addiu t4, t4, 2
            sh t2, $0(t7)
            addiu t8, t8, -1
            bne t8, zero, :ParseIcon.pixel
            addiu t7, t7, 2

    ParseIcon.end:
        return 1

    ParseIcon.bad:
        return 0
}


//==============================================================================
// Drawing
//==============================================================================

define Frame.IconWork       $000201ac       // FRAME_1: 128 x 128 at block $3580
define Frame.SaveIcons      $000601d8       // 384 x 192 at block $3b00
define Depth.Icon           $0a0001fc       // ZBUF_1: 16 bit at block $3f80


//------------------------------------------------------------------------------
// Runs before anything of a frame is drawn
//------------------------------------------------------------------------------
fnc UpdateIcons(void) \s0,s1
{
    setreg t0, :Vars
    lw t0, :Var.Stage(t0)
    if (t0 != :Stage.Saves)
    {
        return
    }

    for (s0 = 0; s0 < 8; s0++)              // one that was just read
    {
        call IconAt(s0)
        lw t0, :Icon.Save(v0)
        if (t0 >= 0)
        {
            lw t0, :Icon.Dirty(v0)
            if (t0 != zero)
            {
                sw zero, :Icon.Dirty(v0)
                lw t0, :Icon.State(v0)
                if (t0 == :Icon.Model)
                {
                    call RenderIcon(s0)
                    return
                }
            }
        }
    }

    setreg t0, :Card                        // or else the selected one
    lw s1, :Card.Save(t0)
    andi s0, s1, 7
    call IconAt(s0)
    lw t0, :Icon.Save(v0)
    if (t0 != s1)
    {
        return
    }

    lw t0, :Icon.State(v0)
    if (t0 != :Icon.Model)
    {
        return
    }

    lwc1 f0, :Icon.Angle(v0)
    setfpr f1, :Turn.Speed
    add.s f0, f0, f1
    swc1 f0, :Icon.Angle(v0)
    lw t0, :Icon.Time(v0)
    addiu t0, t0, 1
    sw t0, :Icon.Time(v0)
    call RenderIcon(s0)
}


//------------------------------------------------------------------------------
fnc RenderIcon(EE a0) \s0,s1,f20,f21                    // place
{
    s0 = a0
    call IconAt(s0)
    s1 = v0
    setreg t0, :Icon.Asset
    setreg t1, :Icon.Textures
    sll t2, s0, 15
    addu t1, t1, t2
    sw t1, $0(t0)
    call UploadTexture(:Icon.TextureRow)

    //---------------------------------------------------------------- empty picture
    call Put(:Frame.IconWork, zero, :Reg.Frame)
    call Put(:Depth.Icon, zero, :Reg.Zbuf)
    call Put($007f0000, $007f0000, :Reg.Scissor)
    call Put($00030000, zero, :Reg.Test)    // every pixel
    call Put($06, zero, :Reg.Prim)
    call Put($00301004, $3f800000, :Reg.Rgbaq)
    call Put(zero, zero, :Reg.Xyz2)
    call Put($08000800, zero, :Reg.Xyz2)

    //---------------------------------------------------------------- triangles
    call Put($00050000, zero, :Reg.Test)    // the nearer pixel stays
    call Put(zero, zero, :Reg.Flush)
    call Put($dc20b680, 1, :Reg.Tex0)
    call Put($61, zero, :Reg.Tex1)
    call Put(zero, zero, :Reg.Clamp)
    call Put($11b, zero, :Reg.Prim)
    lwc1 f12, :Icon.Angle(s1)
    call Sine(f12)
    mov.s f20, f0
    lwc1 f12, :Icon.Angle(s1)
    setfpr f0, $3e800000                    // 0.25
    add.s f12, f12, f0
    call Sine(f12)
    mov.s f21, f0
    call IconData(s0)
    daddu a1, v0, zero
    call PutIconPoints(s1, a1, f20, f21)

    //---------------------------------------------------------------- to the others, smaller
    call Put(zero, zero, :Reg.Flush)
    call Put(:Frame.SaveIcons, zero, :Reg.Frame)
    call Put(zero, 1, :Reg.Zbuf)            // off again
    call Put($00030000, zero, :Reg.Test)
    andi t0, s0, 3
    addiu t1, zero, 96
    mult t0, t1
    mflo t2                                 // left
    srl t0, s0, 2
    mult t0, t1
    mflo t3                                 // top
    addiu t4, t2, 95
    addiu t5, t3, 95
    sll t4, t4, 16
    or a0, t2, t4
    sll t5, t5, 16
    or a1, t3, t5
    call Put(a0, a1, :Reg.Scissor)
    andi t0, s0, 3
    srl t1, s0, 2
    addiu t2, zero, $600                    // 96 pixels
    mult t0, t2
    mflo t0
    mult t1, t2
    mflo t1
    sll t1, t1, 16
    or s1, t0, t1
    call Put($dc00b580, 5, :Reg.Tex0)
    call Put(5, zero, :Reg.Clamp)
    call Put($116, zero, :Reg.Prim)
    call Put($80808080, $3f800000, :Reg.Rgbaq)
    call Put(zero, zero, :Reg.Uv)
    call Put(s1, zero, :Reg.Xyz2)
    call Put($08000800, zero, :Reg.Uv)
    setreg t0, $06000600
    addu a0, s1, t0
    call Put(a0, zero, :Reg.Xyz2)
    call Put(zero, zero, :Reg.Flush)
    call Put($027f0000, $01bf0000, :Reg.Scissor)
    call FlushDraw()
}

Icon.TextureRow:                            // as a row of Textures in Gs.cds: 16 bit
    hexcode :Icon.Asset
    hexcode $02023680
    hexcode 128
    hexcode 128

Icon.Asset:
    hexcode :Icon.Textures
    hexcode $8000


//------------------------------------------------------------------------------
// Three register writes for each point. Between two shapes it goes from one to the other.
//------------------------------------------------------------------------------
fnc PutIconPoints(EE a0, EE a1, COP1 f12, COP1 f13) \s0,s1,s2,s3,s4,f20,f21,f22,f23,f24,f25,f26,f27
{                                                       // icon, file, sine and cosine
    lw s1, :Icon.Count(a0)
    lw s2, :Icon.Shapes(a0)
    addiu s0, a1, :IconFile.Header          // s0 = point
    mov.s f20, f12
    mov.s f21, f13

    lw t0, :Icon.Length(a0)                 // frames for all shapes
    if (t0 < s2)
    {
        t0 = s2
    }

    lw t1, :Icon.Time(a0)
    mult t1, s2
    mflo t1
    divu t1, t0
    mflo t2                                 // shapes passed
    mfhi t3
    mtc1 t3, f22
    cvt.s.w f22, f22
    mtc1 t0, f0
    cvt.s.w f0, f0
    div.s f22, f22, f0                      // f22 = the way to the next shape
    divu t2, s2
    mfhi t2
    addiu t3, t2, 1
    if (t3 >= s2)
    {
        t3 = 0
    }

    sll s3, t2, 3                           // s3, s4 = where the two shapes are in a point
    sll s4, t3, 3
    sll s2, s2, 3                           // s2 = bytes of all shapes in a point

    setfpr f23, $3da3fffd                   // 0.0800781: 20.5 pixels for 4096, in sixteenths
    setfpr f24, $44800000                   // 1024: middle
    setfpr f25, $44e68000                   // 1844: the floor, y = 0
    setfpr f26, $47000000                   // 32768
    setfpr f27, $3e23d70a                   // 0.16: seen a little from above
    setreg t9, :Pen
    lw t8, :Pen.End(t9)

    PutIconPoints.next:
        addu t0, s0, s3
        addu t1, s0, s4
        lh t2, $0(t0)
        lh t3, $2(t0)
        lh t4, $4(t0)
        lh t5, $0(t1)
        lh t6, $2(t1)
        lh t7, $4(t1)
        mtc1 t2, f0
        mtc1 t3, f1
        mtc1 t4, f2
        mtc1 t5, f3
        mtc1 t6, f4
        mtc1 t7, f5
        cvt.s.w f0, f0
        cvt.s.w f1, f1
        cvt.s.w f2, f2
        cvt.s.w f3, f3
        cvt.s.w f4, f4
        cvt.s.w f5, f5
        sub.s f3, f3, f0
        sub.s f4, f4, f1
        sub.s f5, f5, f2
        mul.s f3, f3, f22
        mul.s f4, f4, f22
        mul.s f5, f5, f22
        add.s f0, f0, f3
        add.s f1, f1, f4
        add.s f2, f2, f5

        mul.s f3, f0, f21                   // turn
        mul.s f4, f2, f20
        add.s f3, f3, f4                    // f3 = x
        mul.s f4, f2, f21
        mul.s f5, f0, f20
        sub.s f4, f4, f5                    // f4 = depth
        mul.s f5, f4, f27
        sub.s f1, f1, f5
        mul.s f3, f3, f23
        add.s f3, f3, f24
        mul.s f1, f1, f23
        add.s f1, f1, f25
        sub.s f4, f26, f4                   // the front looks to where z is below 0
        mtc1 zero, f5
        max.s f3, f3, f5
        max.s f1, f1, f5
        max.s f4, f4, f5
        cvt.w.s f3, f3
        cvt.w.s f1, f1
        cvt.w.s f4, f4
        mfc1 t2, f3
        mfc1 t3, f1
        mfc1 t4, f4
        sll t3, t3, 16
        or t2, t2, t3
        sw t2, $20(t8)
        sw t4, $24(t8)

        addu t0, s0, s2                     // t0 = direction, place in the texture, color
        lh t2, $0(t0)
        lh t3, $2(t0)
        lh t4, $4(t0)
        mtc1 t2, f0
        mtc1 t3, f1
        mtc1 t4, f2
        cvt.s.w f0, f0
        cvt.s.w f1, f1
        cvt.s.w f2, f2
        mul.s f3, f0, f21
        mul.s f4, f2, f20
        add.s f3, f3, f4
        mul.s f4, f2, f21
        mul.s f5, f0, f20
        sub.s f4, f4, f5
        setfpr f5, $bc9374bc                // -0.018: light from above on the left, and in front
        mul.s f3, f3, f5
        setfpr f5, $bcf5c28f                // -0.03
        mul.s f1, f1, f5
        mul.s f4, f4, f5
        add.s f3, f3, f1
        add.s f3, f3, f4
        mtc1 zero, f5
        max.s f3, f3, f5
        cvt.w.s f3, f3
        mfc1 t5, f3
        addiu t5, t5, 175                   // t5 = brightness, 256 = the full color

        lhu t2, $8(t0)
        lhu t3, $a(t0)
        srl t2, t2, 1                       // 4096 = 128 texels
        srl t3, t3, 1
        andi t2, t2, $3fff
        andi t3, t3, $3fff
        sll t3, t3, 16
        or t2, t2, t3
        sw t2, $00(t8)
        sw zero, $04(t8)

        lbu t2, $c(t0)
        lbu t3, $d(t0)
        lbu t4, $e(t0)
        mult t2, t5
        mflo t2
        mult t3, t5
        mflo t3
        mult t4, t5
        mflo t4
        srl t2, t2, 8
        srl t3, t3, 8
        srl t4, t4, 8
        addiu t6, zero, 255
        pminw t2, t2, t6
        pminw t3, t3, t6
        pminw t4, t4, t6
        sll t3, t3, 8
        sll t4, t4, 16
        or t2, t2, t3
        or t2, t2, t4
        lui t3, $8000
        or t2, t2, t3
        sw t2, $10(t8)
        lui t3, $3f80
        sw t3, $14(t8)

        addiu t2, zero, :Reg.Uv
        addiu t3, zero, :Reg.Rgbaq
        addiu t4, zero, :Reg.Xyz2
        sd t2, $08(t8)
        sd t3, $18(t8)
        sd t4, $28(t8)
        addiu t8, t8, $30
        addiu s0, t0, $10
        sw t8, :Pen.End(t9)
        setreg t2, :Draw.Limit
        addiu t2, t2, -$40
        sltu t2, t8, t2
        bne t2, zero, :PutIconPoints.more
        addiu s1, s1, -1

        call FlushDraw()
        setreg t9, :Pen
        lw t8, :Pen.End(t9)

    PutIconPoints.more:
        bne s1, zero, :PutIconPoints.next
        nop
}


//------------------------------------------------------------------------------
// Places as in Draw.cds: 384 x 192, 96 x 96 each
//------------------------------------------------------------------------------
Texture.SaveIcons:
    hexcode $2401bb00
    hexcode 6
