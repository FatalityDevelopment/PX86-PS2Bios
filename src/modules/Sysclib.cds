/*******************************************************************************
 SYSCLIB - memory, text and number functions for IOP modules (library sysclib)

 The text functions accept address 0.
 ******************************************************************************/

ModuleId:
    hexcode :ModuleId.name
    hexcode $00000104

string ModuleId.name "sysclib"


//==============================================================================
// Start
//==============================================================================

//------------------------------------------------------------------------------
// Stays in memory if the library could be registered
//------------------------------------------------------------------------------
fnc Start(void)
{
    setreg a0, :Library
    jal :RegisterLibrary
    nop

    sltu v0, zero, v0
}


//------------------------------------------------------------------------------
// Library table; an entry is found by its place, counted from 0
//------------------------------------------------------------------------------
Library:
    hexcode $41c00000
    hexcode 0
    hexcode $00000104
    hexcode $63737973                       // "sysclib"
    hexcode $0062696c
    hexcode :Nothing                        // 0
    hexcode :Nothing                        // 1
    hexcode :Nothing                        // 2
    hexcode :Nothing                        // 3
    hexcode :SetJump                        // 4
    hexcode :LongJump                       // 5
    hexcode :ToUpper                        // 6
    hexcode :ToLower                        // 7
    hexcode :CharacterBits                  // 8
    hexcode :CharacterTable                 // 9
    hexcode :MemChr                         // 10
    hexcode :MemCmp                         // 11
    hexcode :MemCpy                         // 12
    hexcode :MemMove                        // 13
    hexcode :MemSet                         // 14
    hexcode :MemCmp                         // 15 bcmp
    hexcode :BCopy                          // 16
    hexcode :BZero                          // 17
    hexcode :Prnt                           // 18
    hexcode :Sprintf                        // 19
    hexcode :StrCat                         // 20
    hexcode :StrChr                         // 21
    hexcode :StrCmp                         // 22
    hexcode :StrCpy                         // 23
    hexcode :StrCspn                        // 24
    hexcode :StrChr                         // 25 index
    hexcode :StrRchr                        // 26 rindex
    hexcode :StrLen                         // 27
    hexcode :StrNcat                        // 28
    hexcode :StrNcmp                        // 29
    hexcode :StrNcpy                        // 30
    hexcode :StrPbrk                        // 31
    hexcode :StrRchr                        // 32
    hexcode :StrSpn                         // 33
    hexcode :StrStr                         // 34
    hexcode :StrTok                         // 35
    hexcode :StrToL                         // 36
    hexcode :AToB                           // 37
    hexcode :StrToUl                        // 38
    hexcode :Nothing                        // 39
    hexcode :WordCopy                       // 40
    hexcode :WordSet                        // 41
    hexcode :Vsprintf                       // 42
    hexcode :StrTokR                        // 43
    hexcode 0


//------------------------------------------------------------------------------
Nothing:
    jr ra
    addu v0, zero, zero


//==============================================================================
// Jumps between functions
//==============================================================================

//------------------------------------------------------------------------------
// SetJump(12 words)
//------------------------------------------------------------------------------
SetJump:
    sw ra, $0(a0)
    sw sp, $4(a0)
    sw fp, $8(a0)
    sw s0, $c(a0)
    sw s1, $10(a0)
    sw s2, $14(a0)
    sw s3, $18(a0)
    sw s4, $1c(a0)
    sw s5, $20(a0)
    sw s6, $24(a0)
    sw s7, $28(a0)
    sw gp, $2c(a0)
    jr ra
    addu v0, zero, zero


//------------------------------------------------------------------------------
// LongJump(12 words, value): SetJump returns once more, with the value as it is
//------------------------------------------------------------------------------
LongJump:
    lw ra, $0(a0)
    lw sp, $4(a0)
    lw fp, $8(a0)
    lw s0, $c(a0)
    lw s1, $10(a0)
    lw s2, $14(a0)
    lw s3, $18(a0)
    lw s4, $1c(a0)
    lw s5, $20(a0)
    lw s6, $24(a0)
    lw s7, $28(a0)
    lw gp, $2c(a0)
    jr ra
    addu v0, a1, zero


//==============================================================================
// Characters
//==============================================================================

ToUpper:
    sll v0, a0, 24
    sra v0, v0, 24
    addiu t0, v0, -$61
    sltiu t0, t0, 26
    beq t0, zero, :ToUpper.end
    nop

    addiu v0, v0, -$20

    ToUpper.end:
        jr ra
        nop


//------------------------------------------------------------------------------
ToLower:
    sll v0, a0, 24
    sra v0, v0, 24
    addiu t0, v0, -$41
    sltiu t0, t0, 26
    beq t0, zero, :ToLower.end
    nop

    addiu v0, v0, $20

    ToLower.end:
        jr ra
        nop


//------------------------------------------------------------------------------
CharacterBits:
    andi a0, a0, $ff
    setreg t0, :Characters
    addu t0, t0, a0
    jr ra
    lbu v0, $0(t0)


//------------------------------------------------------------------------------
CharacterTable:
    setreg v0, :Characters
    jr ra
    nop


//------------------------------------------------------------------------------
// 1 upper case, 2 lower case, 4 digit, 8 white space, $10 punctuation or space,
// $20 control, $40 hexadecimal letter
//------------------------------------------------------------------------------
Characters:
    hexcode $20202020                       // $00
    hexcode $20202020
    hexcode $08080820
    hexcode $20200808
    hexcode $20202020                       // $10
    hexcode $20202020
    hexcode $20202020
    hexcode $20202020
    hexcode $10101018                       // space
    hexcode $10101010
    hexcode $10101010
    hexcode $10101010
    hexcode $04040404                       // 0
    hexcode $04040404
    hexcode $10100404
    hexcode $10101010
    hexcode $41414110                       // @ A
    hexcode $01414141
    hexcode $01010101
    hexcode $01010101
    hexcode $01010101                       // P
    hexcode $01010101
    hexcode $10010101
    hexcode $10101010
    hexcode $42424210                       // ` a
    hexcode $02424242
    hexcode $02020202
    hexcode $02020202
    hexcode $02020202                       // p
    hexcode $02020202
    hexcode $10020202
    hexcode $20101010
    addradd 124                             // 128 to 255: nothing


//==============================================================================
// Memory
//==============================================================================

//------------------------------------------------------------------------------
// MemChr(memory, character, size): its address, or 0
//------------------------------------------------------------------------------
MemChr:
    beq a0, zero, :MemChr.none
    andi a1, a1, $ff

    addu a2, a0, a2

    MemChr.next:
        beq a0, a2, :MemChr.none
        nop

        lbu t0, $0(a0)
        bne t0, a1, :MemChr.next
        addiu a0, a0, 1

        jr ra
        addiu v0, a0, -1

    MemChr.none:
        jr ra
        addu v0, zero, zero


//------------------------------------------------------------------------------
// MemCmp(a, b, size): -1, 0 or 1
//------------------------------------------------------------------------------
MemCmp:
    addu a2, a0, a2

    MemCmp.next:
        beq a0, a2, :MemCmp.same
        lbu t0, $0(a0)

        lbu t1, $0(a1)
        addiu a0, a0, 1
        beq t0, t1, :MemCmp.next
        addiu a1, a1, 1

        sltu t0, t0, t1
        sll t0, t0, 1
        addiu v0, zero, 1
        jr ra
        subu v0, v0, t0

    MemCmp.same:
        jr ra
        addu v0, zero, zero


//------------------------------------------------------------------------------
// BCopy(from, to, size)
//------------------------------------------------------------------------------
BCopy:
    addu t0, a0, zero
    addu a0, a1, zero
    addu a1, t0, zero


//------------------------------------------------------------------------------
// MemMove(to, from, size): the two may overlap
//------------------------------------------------------------------------------
MemMove:
    sltu t0, a1, a0
    beq t0, zero, :MemCpy                   // to is below from
    addu t1, a1, a2

    sltu t0, a0, t1
    beq t0, zero, :MemCpy                   // to starts after the end of from
    addu v0, a0, zero

    addu t2, a0, a2                         // from the end down

    MemMove.next:
        lbu t0, -$1(t1)
        addiu t1, t1, -1
        addiu t2, t2, -1
        bne t1, a1, :MemMove.next
        sb t0, $0(t2)

    jr ra
    nop


//------------------------------------------------------------------------------
// MemCpy(to, from, size): upwards, whole words if both are on word boundaries
//------------------------------------------------------------------------------
MemCpy:
    beq a0, zero, :MemCpy.end
    addu v0, a0, zero

    or t0, a0, a1
    andi t0, t0, 3
    bne t0, zero, :MemCpy.bytes
    srl t1, a2, 2

    beq t1, zero, :MemCpy.bytes
    andi a2, a2, 3

    MemCpy.word:
        lw t0, $0(a1)
        addiu a1, a1, 4
        addiu t1, t1, -1
        sw t0, $0(a0)
        bne t1, zero, :MemCpy.word
        addiu a0, a0, 4

    MemCpy.bytes:
        beq a2, zero, :MemCpy.end
        nop

    MemCpy.byte:
        lbu t0, $0(a1)
        addiu a1, a1, 1
        addiu a2, a2, -1
        sb t0, $0(a0)
        bne a2, zero, :MemCpy.byte
        addiu a0, a0, 1

    MemCpy.end:
        jr ra
        nop


//------------------------------------------------------------------------------
// BZero(memory, size)
//------------------------------------------------------------------------------
BZero:
    addu a2, a1, zero
    addu a1, zero, zero


//------------------------------------------------------------------------------
// MemSet(memory, byte, size)
//------------------------------------------------------------------------------
MemSet:
    beq a0, zero, :MemSet.end
    addu v0, a0, zero

    andi a1, a1, $ff
    andi t0, a0, 3
    bne t0, zero, :MemSet.bytes
    srl t1, a2, 2

    beq t1, zero, :MemSet.bytes
    andi a2, a2, 3

    sll t0, a1, 8
    or t0, t0, a1
    sll t2, t0, 16
    or t0, t0, t2

    MemSet.word:
        sw t0, $0(a0)
        addiu t1, t1, -1
        bne t1, zero, :MemSet.word
        addiu a0, a0, 4

    MemSet.bytes:
        beq a2, zero, :MemSet.end
        nop

    MemSet.byte:
        sb a1, $0(a0)
        addiu a2, a2, -1
        bne a2, zero, :MemSet.byte
        addiu a0, a0, 1

    MemSet.end:
        jr ra
        nop


//------------------------------------------------------------------------------
// WordCopy(to, from, size in bytes)
//------------------------------------------------------------------------------
WordCopy:
    addu v0, a0, zero
    srl a2, a2, 2

    WordCopy.next:
        beq a2, zero, :WordCopy.end
        nop

        lw t0, $0(a1)
        addiu a1, a1, 4
        addiu a2, a2, -1
        sw t0, $0(a0)
        beq zero, zero, :WordCopy.next
        addiu a0, a0, 4

    WordCopy.end:
        jr ra
        nop


//------------------------------------------------------------------------------
// WordSet(memory, word, size in bytes)
//------------------------------------------------------------------------------
WordSet:
    addu v0, a0, zero
    srl a2, a2, 2

    WordSet.next:
        beq a2, zero, :WordSet.end
        addiu a2, a2, -1

        sw a1, $0(a0)
        beq zero, zero, :WordSet.next
        addiu a0, a0, 4

    WordSet.end:
        jr ra
        nop


//==============================================================================
// Text
//==============================================================================

StrLen:
    beq a0, zero, :StrLen.end
    addu v0, zero, zero

    StrLen.next:
        addu t0, a0, v0
        lbu t0, $0(t0)
        bne t0, zero, :StrLen.next
        addiu v0, v0, 1

    addiu v0, v0, -1

    StrLen.end:
        jr ra
        nop


//------------------------------------------------------------------------------
// StrCpy(to, from)
//------------------------------------------------------------------------------
StrCpy:
    beq a0, zero, :Nothing
    nop

    beq a1, zero, :Nothing
    addu v0, a0, zero

    StrCpy.next:
        lbu t0, $0(a1)
        addiu a1, a1, 1
        sb t0, $0(a0)
        bne t0, zero, :StrCpy.next
        addiu a0, a0, 1

    jr ra
    nop


//------------------------------------------------------------------------------
// StrNcpy(to, from, size): fills the rest with zeros
//------------------------------------------------------------------------------
StrNcpy:
    beq a0, zero, :Nothing
    nop

    beq a1, zero, :Nothing
    addu v0, a0, zero

    StrNcpy.next:
        blez a2, :StrNcpy.end
        lbu t0, $0(a1)

        sb t0, $0(a0)
        sltu t0, zero, t0                   // stays on the end mark
        addu a1, a1, t0
        addiu a2, a2, -1
        beq zero, zero, :StrNcpy.next
        addiu a0, a0, 1

    StrNcpy.end:
        jr ra
        nop


//------------------------------------------------------------------------------
// StrCat(text, more)
//------------------------------------------------------------------------------
StrCat:
    lui a2, $7fff                           // no limit


//------------------------------------------------------------------------------
// StrNcat(text, more, most characters)
//------------------------------------------------------------------------------
StrNcat:
    beq a0, zero, :Nothing
    nop

    beq a1, zero, :Nothing
    addu v0, a0, zero

    StrNcat.find:
        lbu t0, $0(a0)
        bne t0, zero, :StrNcat.find
        addiu a0, a0, 1

    addiu a0, a0, -1

    StrNcat.next:
        blez a2, :StrNcat.end
        lbu t0, $0(a1)

        beq t0, zero, :StrNcat.end
        addiu a1, a1, 1

        sb t0, $0(a0)
        addiu a2, a2, -1
        beq zero, zero, :StrNcat.next
        addiu a0, a0, 1

    StrNcat.end:
        jr ra
        sb zero, $0(a0)


//------------------------------------------------------------------------------
// StrCmp(a, b): difference of the first characters that are not the same
//------------------------------------------------------------------------------
StrCmp:
    lui a2, $7fff                           // no limit


//------------------------------------------------------------------------------
// StrNcmp(a, b, most characters). Address 0 comes before any text.
//------------------------------------------------------------------------------
StrNcmp:
    beq a0, zero, :StrNcmp.zero
    nop

    beq a1, zero, :StrNcmp.zero
    nop

    StrNcmp.next:
        blez a2, :Nothing
        lb t0, $0(a0)

        lb t1, $0(a1)
        addiu a0, a0, 1
        bne t0, t1, :StrNcmp.end
        addiu a1, a1, 1

        bne t0, zero, :StrNcmp.next
        addiu a2, a2, -1

    StrNcmp.end:
        jr ra
        subu v0, t0, t1

    StrNcmp.zero:
        sltu t0, zero, a0
        sltu t1, zero, a1
        jr ra
        subu v0, t0, t1


//------------------------------------------------------------------------------
// StrChr(text, character): the first one; the end mark can be searched too
//------------------------------------------------------------------------------
StrChr:
    beq a0, zero, :Nothing
    andi a1, a1, $ff

    StrChr.next:
        lbu t0, $0(a0)
        beq t0, a1, :StrChr.end
        addu v0, a0, zero

        bne t0, zero, :StrChr.next
        addiu a0, a0, 1

    addu v0, zero, zero

    StrChr.end:
        jr ra
        nop


//------------------------------------------------------------------------------
// StrRchr(text, character): the last one
//------------------------------------------------------------------------------
StrRchr:
    beq a0, zero, :Nothing
    andi a1, a1, $ff

    addu v0, zero, zero

    StrRchr.next:
        lbu t0, $0(a0)
        bne t0, a1, :StrRchr.other
        nop

        addu v0, a0, zero

        StrRchr.other:
            bne t0, zero, :StrRchr.next
            addiu a0, a0, 1

    jr ra
    nop


//------------------------------------------------------------------------------
// StrSpn(text, set): how many characters at the start are in the set
//------------------------------------------------------------------------------
StrSpn:
    addiu a2, zero, 1
    beq zero, zero, :CountSet
    nop


//------------------------------------------------------------------------------
// StrCspn(text, set): how many characters at the start are not in the set
//------------------------------------------------------------------------------
StrCspn:
    addu a2, zero, zero


//------------------------------------------------------------------------------
// CountSet(text, set, 1 in the set or 0 not in it). Keeps a0 and a1.
//------------------------------------------------------------------------------
CountSet:
    beq a0, zero, :Nothing
    addu v0, zero, zero

    CountSet.next:
        addu t0, a0, v0
        lbu t0, $0(t0)
        beq t0, zero, :CountSet.end
        addu t1, a1, zero

        beq a1, zero, :CountSet.known
        addu t3, zero, zero

        CountSet.search:
            lbu t2, $0(t1)
            beq t2, zero, :CountSet.known
            addiu t1, t1, 1

            bne t2, t0, :CountSet.search
            nop

            addiu t3, zero, 1

        CountSet.known:
            beq t3, a2, :CountSet.next
            addiu v0, v0, 1

        addiu v0, v0, -1

    CountSet.end:
        jr ra
        nop


//------------------------------------------------------------------------------
// StrPbrk(text, set): address of the first character that is in the set, or 0
//------------------------------------------------------------------------------
fnc StrPbrk(EE a0, EE a1)
{
    if (a0 == zero)
    {
        return 0
    }

    addu a2, zero, zero
    jal :CountSet
    nop

    addu v0, a0, v0
    lbu t0, $0(v0)
    if (t0 == zero)
    {
        return 0
    }
}


//------------------------------------------------------------------------------
// StrStr(text, part)
//------------------------------------------------------------------------------
StrStr:
    beq a0, zero, :Nothing
    nop

    beq a1, zero, :Nothing
    addu v0, a0, zero

    StrStr.next:
        addu t0, v0, zero
        addu t1, a1, zero

        StrStr.compare:
            lbu t2, $0(t1)
            beq t2, zero, :StrStr.end       // the whole part was there
            lbu t3, $0(t0)

            addiu t0, t0, 1
            beq t2, t3, :StrStr.compare
            addiu t1, t1, 1

        lbu t3, $0(v0)
        bne t3, zero, :StrStr.next
        addiu v0, v0, 1

    addu v0, zero, zero

    StrStr.end:
        jr ra
        nop


//------------------------------------------------------------------------------
// StrTok(text or 0 to go on, separators)
//------------------------------------------------------------------------------
StrTok:
    setreg a2, :StrTok.place


//------------------------------------------------------------------------------
// StrTokR(text or 0 to go on, separators, where to keep the place)
//------------------------------------------------------------------------------
fnc StrTokR(EE a0, EE a1, EE a2) \s0,s1,s2
{
    s0 = a0
    s1 = a1
    s2 = a2
    if (s0 == zero)
    {
        lw s0, $0(s2)
        if (s0 == zero)
        {
            return 0
        }
    }

    addu a0, s0, zero
    jal :StrSpn
    nop

    addu s0, s0, v0                         // start of the word
    lbu t0, $0(s0)
    if (t0 == zero)
    {
        sw zero, $0(s2)
        return 0
    }

    addu a0, s0, zero
    addu a1, s1, zero
    jal :StrCspn
    nop

    addu t0, s0, v0
    lbu t1, $0(t0)
    if (t1 != zero)
    {
        sb zero, $0(t0)
        addiu t0, t0, 1
    }
    else
    {
        addu t0, zero, zero
    }

    sw t0, $0(s2)
    return s0
}

StrTok.place:
    hexcode 0


//==============================================================================
// Numbers in text
//==============================================================================

//------------------------------------------------------------------------------
// AToB(text, where to store the number): address after the number
//------------------------------------------------------------------------------
fnc AToB(EE a0, EE a1) \s0
{
    addiu sp, sp, -$8
    s0 = a1
    addiu a1, sp, $10                       // above the 16 bytes a called function may use
    addiu a2, zero, 10
    jal :StrToL
    nop

    sw v0, $0(s0)
    lw v0, $10(sp)
    addiu sp, sp, $8
}


//------------------------------------------------------------------------------
// StrToUl(text, where to store its end or 0, base)
//------------------------------------------------------------------------------
StrToUl:
    beq zero, zero, :TextNumber
    addu a3, zero, zero


//------------------------------------------------------------------------------
// StrToL(text, where to store its end or 0, base): knows minus signs, not plus
//------------------------------------------------------------------------------
StrToL:
    addiu a3, zero, 1


//------------------------------------------------------------------------------
// TextNumber(text, end, base, 1 if minus signs count). A prefix 0x or 0b sets the
// base; without one, base 0 means 10. Numbers that are too large wrap around.
//------------------------------------------------------------------------------
TextNumber:
    addu v0, zero, zero
    addu t9, zero, zero                     // -1 for a negative number

    TextNumber.space:
        lbu t0, $0(a0)
        addiu t1, t0, -$9
        sltiu t1, t1, 5
        bne t1, zero, :TextNumber.space
        addiu a0, a0, 1

        addiu t1, zero, 32
        beq t0, t1, :TextNumber.space
        nop

    beq a3, zero, :TextNumber.prefix
    addiu t1, zero, 45

    TextNumber.sign:
        bne t0, t1, :TextNumber.prefix
        nop

        nor t9, t9, zero
        lbu t0, $0(a0)
        beq zero, zero, :TextNumber.sign
        addiu a0, a0, 1

    TextNumber.prefix:
        addiu a0, a0, -1
        addiu t1, zero, 48
        bne t0, t1, :TextNumber.base
        lbu t1, $1(a0)

        ori t1, t1, $20
        addiu t2, zero, 120                 // x
        beq t1, t2, :TextNumber.prefixed
        addiu t3, zero, 16

        addiu t2, zero, 98                  // b
        bne t1, t2, :TextNumber.base
        addiu t3, zero, 2

    TextNumber.prefixed:
        addu a2, t3, zero
        addiu a0, a0, 2

    TextNumber.base:
        sltiu t1, a2, 2
        beq t1, zero, :TextNumber.digit
        nop

        addiu a2, zero, 10

    TextNumber.digit:
        lbu t0, $0(a0)
        addiu t1, t0, -$30
        sltiu t2, t1, 10
        bne t2, zero, :TextNumber.value
        ori t0, t0, $20

        addiu t1, t0, -$61
        sltiu t2, t1, 26
        beq t2, zero, :TextNumber.end
        addiu t1, t1, 10

    TextNumber.value:
        sltu t2, t1, a2
        beq t2, zero, :TextNumber.end
        nop

        multu v0, a2
        mflo v0
        addu v0, v0, t1
        beq zero, zero, :TextNumber.digit
        addiu a0, a0, 1

    TextNumber.end:
        beq a1, zero, :TextNumber.done
        nop

        sw a0, $0(a1)

    TextNumber.done:
        xor v0, v0, t9
        jr ra
        subu v0, v0, t9


//==============================================================================
// Formatted text
//==============================================================================

//------------------------------------------------------------------------------
// Sprintf(to, format, ...)
//------------------------------------------------------------------------------
Sprintf:
    sw a2, $8(sp)
    sw a3, $c(sp)
    addiu a2, sp, 8


//------------------------------------------------------------------------------
// Vsprintf(to, format, arguments): number of characters
//------------------------------------------------------------------------------
fnc Vsprintf(EE a0, EE a1, EE a2)
{
    addiu sp, sp, -$8
    sw a0, $10(sp)                          // where the next character goes
    addu a3, a2, zero
    addu a2, a1, zero
    addiu a1, sp, $10
    call Prnt(:StoreCharacter, a1, a2, a3)
    addiu sp, sp, $8
}


//------------------------------------------------------------------------------
StoreCharacter:
    addiu t0, zero, $200
    beq a1, t0, :StoreCharacter.end
    lw t1, $0(a0)

    addiu t0, zero, $201
    bne a1, t0, :StoreCharacter.store
    nop

    addu a1, zero, zero

    StoreCharacter.store:
        sb a1, $0(t1)
        addiu t1, t1, 1
        sw t1, $0(a0)

    StoreCharacter.end:
        jr ra
        nop


//------------------------------------------------------------------------------
// Prnt(function, context, format, arguments): calls function(context, character)
// with $200 first, each character, and $201 last. Returns how many characters.
//
// % flags width .precision type: flags - + space # 0; * takes a value; h l L are
// skipped; types d D i u U x X p o O c s n %. The precision of a number counts
// its sign and prefix. An unknown type prints itself.
//------------------------------------------------------------------------------
define Prnt.Digits $10                      // characters, built from the end down
define Prnt.DigitsEnd $20
define Prnt.Prefix $20                      // sign, 0 or 0x
define Prnt.PrefixSize $24
define Prnt.Zeros $28
define Prnt.Size $2c

fnc Prnt(EE a0, EE a1, EE a2, EE a3) \s0,s1,s2,s3,s4,s5,s6,s7
{
    addiu sp, sp, -$20
    s0 = a2
    s1 = a3
    s2 = a0
    s3 = a1
    s4 = 0                                  // characters so far
    addu a0, s3, zero
    jalr s2
    addiu a1, zero, $200

    Prnt.next:
        lbu a1, $0(s0)
        beq a1, zero, :Prnt.end
        addiu s0, s0, 1

        addiu t0, zero, $25                 // %
        beq a1, t0, :Prnt.format
        nop

    Prnt.character:                         // in a1
        addu a0, s3, zero
        jalr s2
        addiu s4, s4, 1

        beq zero, zero, :Prnt.next
        nop

    Prnt.format:
        s5 = 0                              // 1 -  2 +  4 space  8 #  $10 0  $20 precision  $40 capitals  $80 signed
        s6 = 0                              // width
        s7 = 0                              // precision

    Prnt.flag:
        lbu a1, $0(s0)
        beq a1, zero, :Prnt.end
        addiu s0, s0, 1

        if (a1 == $2d)                      // -
        {
            ori s5, s5, 1
            goto :Prnt.flag
        }

        if (a1 == $2b)                      // +
        {
            ori s5, s5, 2
            goto :Prnt.flag
        }

        if (a1 == $20)
        {
            ori s5, s5, 4
            goto :Prnt.flag
        }

        if (a1 == $23)                      // #
        {
            ori s5, s5, 8
            goto :Prnt.flag
        }

        if (a1 == $30)                      // 0
        {
            ori s5, s5, $10
            goto :Prnt.flag
        }

        if (a1 == $68)                      // h
        {
            goto :Prnt.flag
        }

        ori t0, a1, $20
        if (t0 == $6c)                      // l L
        {
            goto :Prnt.flag
        }

        if (a1 == $2a)                      // *
        {
            lw s6, $0(s1)
            addiu s1, s1, 4
            if (s6 < 0)
            {
                subu s6, zero, s6
                ori s5, s5, 1
            }

            goto :Prnt.flag
        }

        if (a1 == $2e)                      // .
        {
            ori s5, s5, $20
            s7 = 0
            lbu t0, $0(s0)
            if (t0 == $2a)
            {
                addiu s0, s0, 1
                lw s7, $0(s1)
                addiu s1, s1, 4
                if (s7 < 0)
                {
                    andi s5, s5, $df
                }

                goto :Prnt.flag
            }

            addu a0, s0, zero
            jal :DecimalDigits
            nop

            addu s0, a0, zero
            s7 = v0
            goto :Prnt.flag
        }

        addiu t0, a1, -$31
        sltiu t0, t0, 9
        if (t0 != zero)                     // 1 to 9
        {
            addiu a0, s0, -1
            jal :DecimalDigits
            nop

            addu s0, a0, zero
            s6 = v0
            goto :Prnt.flag
        }

    // The type
        sw zero, :Prnt.PrefixSize(sp)
        sw zero, :Prnt.Zeros(sp)
        addiu t2, zero, 10                  // base
        if (a1 == $64)                      // d
        {
            goto :Prnt.signed
        }

        if (a1 == $69)                      // i
        {
            goto :Prnt.signed
        }

        if (a1 == $44)                      // D
        {
            goto :Prnt.signed
        }

        ori t0, a1, $20
        if (t0 == $75)                      // u U
        {
            goto :Prnt.number
        }

        addiu t2, zero, 8
        if (t0 == $6f)                      // o O
        {
            goto :Prnt.number
        }

        addiu t2, zero, 16
        if (a1 == $78)                      // x
        {
            goto :Prnt.number
        }

        if (a1 == $58)                      // X
        {
            ori s5, s5, $40
            goto :Prnt.number
        }

        if (a1 == $70)                      // p
        {
            andi s5, s5, $f7
            goto :Prnt.number
        }

        if (a1 == $63)                      // c
        {
            lw t0, $0(s1)
            addiu s1, s1, 4
            sb t0, :Prnt.Digits(sp)
            addiu s7, sp, :Prnt.Digits
            addiu t4, zero, 1
            goto :Prnt.text
        }

        if (a1 == $73)                      // s
        {
            goto :Prnt.string
        }

        if (a1 == $6e)                      // n
        {
            addiu s1, s1, 4
            goto :Prnt.next
        }

        goto :Prnt.character

    Prnt.string:
        lw t3, $0(s1)
        addiu s1, s1, 4
        if (t3 == zero)
        {
            setreg t3, :Text.Null
        }

        addu t4, zero, zero                 // length

        Prnt.length:
            andi t0, s5, $20
            beq t0, zero, :Prnt.measure
            addu t1, t3, t4

            beq t4, s7, :Prnt.measured
            nop

            Prnt.measure:
                lbu t0, $0(t1)
                bne t0, zero, :Prnt.length
                addiu t4, t4, 1

            addiu t4, t4, -1

        Prnt.measured:
            s7 = t3

    Prnt.text:                              // s7 text, t4 length; the flag 0 fills with zeros
        andi t0, s5, $11
        if (t0 == $10)
        {
            subu t0, s6, t4
            if (t0 > 0)
            {
                sw t0, :Prnt.Zeros(sp)
            }
        }

        goto :Prnt.put

    Prnt.signed:
        ori s5, s5, $80

    Prnt.number:
        lw t1, $0(s1)
        addiu s1, s1, 4
        addu t5, zero, zero                 // prefix characters
        andi t0, s5, $80
        if (t0 != zero)
        {
            addu t6, zero, zero
            if (t1 < 0)
            {
                subu t1, zero, t1
                addiu t6, zero, $2d
            }
            else
            {
                andi t0, s5, 4
                if (t0 != zero)
                {
                    addiu t6, zero, $20
                }

                andi t0, s5, 2
                if (t0 != zero)
                {
                    addiu t6, zero, $2b
                }
            }

            if (t6 != zero)
            {
                sb t6, :Prnt.Prefix(sp)
                addiu t5, zero, 1
            }
        }
        else
        {
            andi t0, s5, 8
            if (t0 != zero)
            {
                if (t1 != zero)
                {
                    addiu t0, zero, $30
                    sb t0, :Prnt.Prefix(sp)
                    andi t0, s5, $40
                    srl t0, t0, 1
                    addiu t6, zero, $78
                    subu t0, t6, t0         // x or X
                    sb t0, $21(sp)
                    if (t2 == 8)
                    {
                        addiu t5, zero, 1
                    }

                    if (t2 == 16)
                    {
                        addiu t5, zero, 2
                    }
                }
            }
        }

        sw t5, :Prnt.PrefixSize(sp)
        addiu t3, sp, :Prnt.DigitsEnd
        or t0, t1, s7
        if (t0 == zero)                     // value 0 with precision 0 has no digits
        {
            andi t0, s5, $20
            bne t0, zero, :Prnt.digits
            nop
        }

        Prnt.digit:
            divu t1, t2
            mfhi t0
            mflo t1
            sltiu t6, t0, 10
            bne t6, zero, :Prnt.store
            addiu t0, t0, $30

            andi t6, s5, $40
            srl t6, t6, 1
            addiu t0, t0, $27               // a to f
            subu t0, t0, t6

            Prnt.store:
                addiu t3, t3, -1
                bne t1, zero, :Prnt.digit
                sb t0, $0(t3)

        Prnt.digits:
            addiu t4, sp, :Prnt.DigitsEnd
            subu t4, t4, t3                 // how many
            addu t0, t4, t5
            andi t1, s5, $20
            if (t1 != zero)
            {
                subu t0, s7, t0
            }
            else
            {
                subu t0, s6, t0
                andi t1, s5, $11
                if (t1 != $10)
                {
                    addu t0, zero, zero
                }
            }

            if (t0 > 0)
            {
                sw t0, :Prnt.Zeros(sp)
            }

            s7 = t3

    Prnt.put:                               // spaces, prefix, zeros, text, spaces
        sw t4, :Prnt.Size(sp)
        lw t0, :Prnt.PrefixSize(sp)
        lw t1, :Prnt.Zeros(sp)
        addu t0, t0, t1
        addu t0, t0, t4
        subu s6, s6, t0
        bgtz s6, :Prnt.pad
        addu s4, s4, t0

        s6 = 0

        Prnt.pad:
            addu s4, s4, s6
            andi t0, s5, 1
            if (t0 == zero)
            {
                call PutRepeated(32, s6, s2, s3)
                s6 = 0
            }

            addiu a0, sp, :Prnt.Prefix
            lw a1, :Prnt.PrefixSize(sp)
            call PutText(a0, a1, s2, s3)
            lw a1, :Prnt.Zeros(sp)
            call PutRepeated(48, a1, s2, s3)
            lw a1, :Prnt.Size(sp)
            call PutText(s7, a1, s2, s3)
            call PutRepeated(32, s6, s2, s3)
            goto :Prnt.next

    Prnt.end:
        addu a0, s3, zero
        jalr s2
        addiu a1, zero, $201

        addu v0, s4, zero
        addiu sp, sp, $20
}

string Text.Null "(null)"


//------------------------------------------------------------------------------
// Decimal number at a0; leaves a0 after it
//------------------------------------------------------------------------------
DecimalDigits:
    addu v0, zero, zero

    DecimalDigits.next:
        lbu t0, $0(a0)
        addiu t0, t0, -$30
        sltiu t1, t0, 10
        beq t1, zero, :DecimalDigits.end
        sll t1, v0, 3

        sll v0, v0, 1
        addu v0, v0, t1
        addu v0, v0, t0
        beq zero, zero, :DecimalDigits.next
        addiu a0, a0, 1

    DecimalDigits.end:
        jr ra
        nop


//------------------------------------------------------------------------------
// PutRepeated(character, how many, function, context)
//------------------------------------------------------------------------------
fnc PutRepeated(EE a0, EE a1, EE a2, EE a3) \s0,s1,s2,s3
{
    s0 = a0
    s1 = a1
    s2 = a2
    s3 = a3
    while (s1 > 0)
    {
        addu a0, s3, zero
        jalr s2
        addu a1, s0, zero

        addiu s1, s1, -1
    }
}


//------------------------------------------------------------------------------
// PutText(text, how many characters, function, context)
//------------------------------------------------------------------------------
fnc PutText(EE a0, EE a1, EE a2, EE a3) \s0,s1,s2,s3
{
    s0 = a0
    s1 = a1
    s2 = a2
    s3 = a3
    while (s1 > 0)
    {
        addu a0, s3, zero
        jalr s2
        lbu a1, $0(s0)

        addiu s0, s0, 1
        addiu s1, s1, -1
    }
}


//==============================================================================
// Imports: magic, link, version, name, then a stub for each function
//==============================================================================

    hexcode $41e00000
    hexcode 0
    hexcode $00000101
    hexcode $64616f6c                       // "loadcore"
    hexcode $65726f63

RegisterLibrary:
    hexcode $03e00008
    hexcode $24000006
    hexcode 0
    hexcode 0
