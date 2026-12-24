/*******************************************************************************
 EE kernel - unpacks LZMA data

 A byte (pb * 5 + lp) * 9 + lc, then the stream, without an end marker. lc + lp may be
 2 at most, which keeps the probabilities under 10 KB. They are on the stack.

 Registers in this file:
   s0 next input byte    s1 end of the input    s2 next output byte    s3 end of the output
   s4 range              s5 code                s6 probabilities       s7 start of the output
   t0 the last bit       t1 state * 2           t2 to t5 the last four distances - 1
   t6 position state * 2, t7 length, t8 and t9 what the bit readers work on
 ******************************************************************************/

define Lz.IsMatch           $0000           // halfwords: 12 states of 16 position states
define Lz.IsRep             $0180           // 12 states
define Lz.IsRep0            $0198
define Lz.IsRep1            $01b0
define Lz.IsRep2            $01c8
define Lz.IsLong            $01e0           // 12 states of 16
define Lz.Slot              $0360           // 4 lengths of 64
define Lz.Special           $0560
define Lz.Align             $0660
define Lz.Length            $0680           // 2 choices, 16 of 8, 16 of 8, 256
define Lz.RepLength         $0a84
define Lz.Literal           $0e88           // up to 4 of 768
define Lz.Lc                $2690
define Lz.LpMask            $2694
define Lz.PbMask            $2698
define Lz.Size              $26a0
define Lz.Room              -$26a0


//==============================================================================
// Unpacking
//==============================================================================

//------------------------------------------------------------------------------
// Unpacks a section. If both sizes are the same it is not compressed. Returns 1 if the
// input was sound and gave exactly the size asked for.
//------------------------------------------------------------------------------
fnc UnpackSection(EE a0, EE a1, EE a2, EE a3) \s0,s1,s2,s3,s4,s5,s6,s7  // from, bytes, to, size
{
    if (a1 == a3)
    {
        daddu t0, a0, zero
        daddu a0, a2, zero
        daddu a1, t0, zero
        daddu a2, a3, zero
        call CopyBytes(a0, a1, a2)
        return 1
    }

    sltiu t0, a1, 6
    if (t0 != zero)
    {
        return 0
    }

    addu s1, a0, a1
    addiu s0, a0, 6
    s2 = a2
    addu s3, a2, a3
    s7 = a2
    addiu sp, sp, :Lz.Room
    daddu s6, sp, zero

    lbu t0, $0(a0)                          // the three settings
    sltiu t1, t0, 225
    beq t1, zero, :Unlz.bad
    addiu t1, zero, 9

    divu t0, t1
    mflo t0
    mfhi t2
    sw t2, :Lz.Lc(s6)
    addiu t1, zero, 5
    divu t0, t1
    mflo t0
    mfhi t3
    addu t4, t2, t3
    sltiu t4, t4, 3
    beq t4, zero, :Unlz.bad
    addiu t4, zero, 1

    sllv t5, t4, t3
    addiu t5, t5, -1
    sw t5, :Lz.LpMask(s6)
    sllv t5, t4, t0
    addiu t5, t5, -1
    sw t5, :Lz.PbMask(s6)

    lbu s5, $2(a0)                          // the stream's first byte is always 0
    lbu t0, $3(a0)
    sll s5, s5, 8
    or s5, s5, t0
    lbu t0, $4(a0)
    sll s5, s5, 8
    or s5, s5, t0
    lbu t0, $5(a0)
    sll s5, s5, 8
    or s5, s5, t0
    addiu s4, zero, -1

    setreg t0, $04000400                    // all probabilities start at one half
    daddu t1, s6, zero
    addiu t2, s6, :Lz.Lc

    Unlz.clear:
        sw t0, $0(t1)
        addiu t1, t1, 4
        bne t1, t2, :Unlz.clear
        nop

    daddu t1, zero, zero
    daddu t2, zero, zero
    daddu t3, zero, zero
    daddu t4, zero, zero
    daddu t5, zero, zero

    //--------------------------------------------------------------------------
    // Literal or copy?
    //--------------------------------------------------------------------------
    Unlz.next:
        beq s2, s3, :Unlz.end
        sltu t0, s1, s0

        bne t0, zero, :Unlz.bad             // the input ended too early
        subu t8, s2, s7                     // position

        lw t6, :Lz.PbMask(s6)
        and t6, t6, t8
        sll t6, t6, 1
        sll a0, t1, 4
        addu a0, a0, t6
        jal :Lz.Bit
        addu a0, a0, s6

        bne t0, zero, :Unlz.copy
        daddu t0, zero, zero

        beq t8, zero, :Unlz.first
        lw t9, :Lz.LpMask(s6)

        lbu t0, -$1(s2)                     // the byte before

    Unlz.first:
        and t9, t9, t8
        lw t7, :Lz.Lc(s6)
        sllv t9, t9, t7
        addiu a0, zero, 8
        subu a0, a0, t7
        srlv t0, t0, a0
        addu t9, t9, t0
        sll t7, t9, 1                       // * 768 * 2
        addu t7, t7, t9
        sll t7, t7, 9
        addu t7, t7, s6
        addiu t7, t7, :Lz.Literal
        slti t0, t1, 14
        bne t0, zero, :Unlz.literal
        addiu t8, zero, 1

        subu t9, s2, t2                     // after a copy: the byte that would follow it
        lbu t9, -$1(t9)

    Unlz.matched:
        sll t9, t9, 1
        andi v0, t9, $100                   // its next bit chooses the table
        addiu a0, v0, $100
        addu a0, a0, t8
        sll a0, a0, 1
        jal :Lz.Bit
        addu a0, a0, t7

        sll t8, t8, 1
        or t8, t8, t0
        srl v0, v0, 8
        bne v0, t0, :Unlz.literal
        sltiu v0, t8, $100

        bne v0, zero, :Unlz.matched
        nop

    Unlz.literal:
        sltiu v0, t8, $100
        beq v0, zero, :Unlz.byte
        sll a0, t8, 1

        jal :Lz.Bit
        addu a0, a0, t7

        sll t8, t8, 1
        beq zero, zero, :Unlz.literal
        or t8, t8, t0

    Unlz.byte:
        sb t8, $0(s2)
        addiu s2, s2, 1
        slti t0, t1, 20                     // states 0 to 3 lead to 0, 4 to 9 to three less, others to six less
        bne t0, zero, :Unlz.state
        addiu t1, t1, -6

        beq zero, zero, :Unlz.next
        addiu t1, t1, -6

    Unlz.state:
        bgez t1, :Unlz.next
        nop

        beq zero, zero, :Unlz.next
        daddu t1, zero, zero

    //--------------------------------------------------------------------------
    // Copies: with one of the last four distances?
    //--------------------------------------------------------------------------
    Unlz.copy:
        addu a0, s6, t1
        jal :Lz.Bit
        addiu a0, a0, :Lz.IsRep

        beq t0, zero, :Unlz.new
        addu a0, s6, t1

        jal :Lz.Bit
        addiu a0, a0, :Lz.IsRep0

        bne t0, zero, :Unlz.older
        sll a0, t1, 4

        addu a0, a0, t6
        addu a0, a0, s6
        jal :Lz.Bit
        addiu a0, a0, :Lz.IsLong

        bne t0, zero, :Unlz.repeat
        slti t0, t1, 14

        addiu t1, zero, 22                  // a single byte
        beq t0, zero, :Unlz.move
        addiu t7, zero, 1

        beq zero, zero, :Unlz.move
        addiu t1, zero, 18

    Unlz.older:
        addu a0, s6, t1
        jal :Lz.Bit
        addiu a0, a0, :Lz.IsRep1

        beq t0, zero, :Unlz.second
        daddu t9, t3, zero

        addu a0, s6, t1
        jal :Lz.Bit
        addiu a0, a0, :Lz.IsRep2

        beq t0, zero, :Unlz.third
        daddu t9, t4, zero

        daddu t9, t5, zero
        daddu t5, t4, zero

    Unlz.third:
        daddu t4, t3, zero

    Unlz.second:
        daddu t3, t2, zero
        daddu t2, t9, zero

    Unlz.repeat:
        slti t0, t1, 14
        addiu t1, zero, 22
        beq t0, zero, :Unlz.length
        addiu t8, s6, :Lz.RepLength

        beq zero, zero, :Unlz.length
        addiu t1, zero, 16

    Unlz.new:
        daddu t5, t4, zero
        daddu t4, t3, zero
        daddu t3, t2, zero
        slti t0, t1, 14
        addiu t1, zero, 20
        beq t0, zero, :Unlz.length
        addiu t8, s6, :Lz.Length

        addiu t1, zero, 14

    //--------------------------------------------------------------------------
    // Length
    //--------------------------------------------------------------------------
    Unlz.length:
        jal :Lz.Bit
        daddu a0, t8, zero

        bne t0, zero, :Unlz.longer
        sll t9, t6, 3

        addu t8, t8, t9                     // 2 to 9
        addiu t8, t8, 4
        addiu t7, zero, -6
        beq zero, zero, :Unlz.tree
        addiu t9, zero, 3

    Unlz.longer:
        jal :Lz.Bit
        addiu a0, t8, 2

        bne t0, zero, :Unlz.longest
        sll t9, t6, 3

        addu t8, t8, t9                     // 10 to 17
        addiu t8, t8, $104
        addiu t7, zero, 2
        beq zero, zero, :Unlz.tree
        addiu t9, zero, 3

    Unlz.longest:
        addiu t8, t8, $204                  // 18 to 273
        addiu t7, zero, -238
        addiu t9, zero, 8

    Unlz.tree:
        jal :Lz.Tree
        nop

        addu t7, t7, v0
        addiu t0, zero, 14                  // was the distance a new one?
        beq t1, t0, :Unlz.distance
        addiu t0, zero, 20

        bne t1, t0, :Unlz.move
        nop

    //--------------------------------------------------------------------------
    // Distance
    //--------------------------------------------------------------------------
    Unlz.distance:
        addiu t8, t7, -2
        slti t0, t8, 4
        bne t0, zero, :Unlz.slot
        addiu t9, zero, 6

        addiu t8, zero, 3

    Unlz.slot:
        sll t8, t8, 7
        addu t8, t8, s6
        jal :Lz.Tree
        addiu t8, t8, :Lz.Slot

        addiu v0, v0, -64
        slti t0, v0, 4
        bne t0, zero, :Unlz.move
        daddu t2, v0, zero

        andi t2, v0, 1
        ori t2, t2, 2
        srl t9, v0, 1
        addiu t9, t9, -1                    // bits that follow
        sllv t2, t2, t9
        slti t0, v0, 14
        beq t0, zero, :Unlz.far
        subu t8, t2, v0

        sll t8, t8, 1
        addu t8, t8, s6
        beq zero, zero, :Unlz.reverse
        addiu t8, t8, :Lz.Special

    Unlz.far:
        addiu t9, t9, -4
        daddu t8, zero, zero

    Unlz.direct:                            // bits without a probability
        jal :Lz.Normalize
        nop

        srl s4, s4, 1
        subu s5, s5, s4
        sra t0, s5, 31
        and a2, s4, t0
        addu s5, s5, a2
        sll t8, t8, 1
        addu t8, t8, t0
        addiu t8, t8, 1
        addiu t9, t9, -1
        bne t9, zero, :Unlz.direct
        nop

        sll t8, t8, 4
        addu t2, t2, t8
        addiu t8, s6, :Lz.Align
        addiu t9, zero, 4

    Unlz.reverse:                           // the lowest bit comes first
        addiu v0, zero, 1
        addiu t6, zero, 1

    Unlz.bit:
        sll a0, t6, 1
        jal :Lz.Bit
        addu a0, a0, t8

        sll t6, t6, 1
        or t6, t6, t0
        subu t0, zero, t0
        and t0, t0, v0
        addu t2, t2, t0
        addiu t9, t9, -1
        bne t9, zero, :Unlz.bit
        sll v0, v0, 1

    //--------------------------------------------------------------------------
    Unlz.move:
        subu t0, s2, s7
        sltu t0, t2, t0
        beq t0, zero, :Unlz.bad             // before the start
        subu t0, s3, s2

        sltu t0, t0, t7
        bne t0, zero, :Unlz.bad             // more than was asked for
        subu t8, s2, t2

        addu t7, s2, t7

    Unlz.one:
        lbu t0, -$1(t8)
        addiu t8, t8, 1
        addiu s2, s2, 1
        bne s2, t7, :Unlz.one
        sb t0, -$1(s2)

        beq zero, zero, :Unlz.next
        nop

    //--------------------------------------------------------------------------
    Unlz.end:                               // sound data ends here, with nothing left in the code
        jal :Lz.Normalize
        nop

        bne s0, s1, :Unlz.bad
        nop

        beq s5, zero, :Unlz.leave
        addiu v0, zero, 1

    Unlz.bad:
        daddu v0, zero, zero

    Unlz.leave:
        addiu sp, sp, :Lz.Size
}


//==============================================================================
// Bits
//==============================================================================

//------------------------------------------------------------------------------
// Reads another byte if the range got small. Changes a2.
//------------------------------------------------------------------------------
Lz.Normalize:
    srl a2, s4, 24
    bne a2, zero, :Lz.Normalize.end
    nop

    lbu a2, $0(s0)
    addiu s0, s0, 1
    sll s4, s4, 8
    sll s5, s5, 8
    or s5, s5, a2

    Lz.Normalize.end:
        jr ra
        nop


//------------------------------------------------------------------------------
// Reads a bit to t0 and adapts its probability at a0. Changes a1 to a3.
//------------------------------------------------------------------------------
Lz.Bit:
    srl a2, s4, 24
    bne a2, zero, :Lz.Bit.ready
    lhu a1, $0(a0)

    lbu a2, $0(s0)
    addiu s0, s0, 1
    sll s4, s4, 8
    sll s5, s5, 8
    or s5, s5, a2

    Lz.Bit.ready:
        srl a2, s4, 11
        mult a2, a2, a1                     // the part of the range that means 0
        sltu a3, s5, a2
        beq a3, zero, :Lz.Bit.one
        addiu t0, zero, 1

        daddu s4, a2, zero
        addiu a2, zero, 2048
        subu a2, a2, a1
        srl a2, a2, 5
        addu a1, a1, a2
        sh a1, $0(a0)
        jr ra
        daddu t0, zero, zero

    Lz.Bit.one:
        subu s4, s4, a2
        subu s5, s5, a2
        srl a2, a1, 5
        subu a1, a1, a2
        jr ra
        sh a1, $0(a0)


//------------------------------------------------------------------------------
// Reads t9 bits, each with the probability at t8 that the bits before it choose. Gives
// them in v0, with a 1 in front. Changes v1.
//------------------------------------------------------------------------------
Lz.Tree:
    daddu v1, ra, zero
    addiu v0, zero, 1

    Lz.Tree.next:
        sll a0, v0, 1
        jal :Lz.Bit
        addu a0, a0, t8

        sll v0, v0, 1
        addiu t9, t9, -1
        bne t9, zero, :Lz.Tree.next
        or v0, v0, t0

    jr v1
    nop
