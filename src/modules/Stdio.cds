/*******************************************************************************
 STDIO - text input and output for IOP modules (library stdio)

 File 0 is the input and file 1 the output that ioman opens. A line end is sent as \r\n.
 ******************************************************************************/

ModuleId:
    hexcode :ModuleId.name
    hexcode $00000103

string ModuleId.name "stdio"


//==============================================================================
// Start
//==============================================================================

fnc Start(void)
{
    setreg a0, :Library
    jal :RegisterLibrary
    nop

    sltu v0, zero, v0                       // 0 stays, 1 leaves
}


//------------------------------------------------------------------------------
// Library table; an entry is found by its place, counted from 0
//------------------------------------------------------------------------------
Library:
    hexcode $41c00000
    hexcode 0
    hexcode $00000103
    hexcode $69647473                       // "stdio"
    hexcode $0000006f
    hexcode :Nothing                        // 0
    hexcode :Nothing                        // 1
    hexcode :Nothing                        // 2
    hexcode :Nothing                        // 3
    hexcode :Printf                         // 4
    hexcode :GetChar                        // 5
    hexcode :PutChar                        // 6
    hexcode :Puts                           // 7
    hexcode :Gets                           // 8
    hexcode :FdPrintf                       // 9
    hexcode :FdGetc                         // 10
    hexcode :FdPutc                         // 11
    hexcode :FdPuts                         // 12
    hexcode :FdGets                         // 13
    hexcode :VfdPrintf                      // 14
    hexcode 0


//------------------------------------------------------------------------------
Nothing:
    jr ra
    addu v0, zero, zero


//==============================================================================
// Output
//==============================================================================

//------------------------------------------------------------------------------
// Printf(format, ...)
//------------------------------------------------------------------------------
Printf:
    sw a1, $4(sp)
    sw a2, $8(sp)
    sw a3, $c(sp)
    addiu a2, sp, 4
    addu a1, a0, zero
    beq zero, zero, :VfdPrintf
    addiu a0, zero, 1


//------------------------------------------------------------------------------
// FdPrintf(file, format, ...)
//------------------------------------------------------------------------------
FdPrintf:
    sw a2, $8(sp)
    sw a3, $c(sp)
    addiu a2, sp, 8


//------------------------------------------------------------------------------
// VfdPrintf(file, format, arguments): number of characters, without the added \r.
// The text goes out in pieces of up to 64 characters.
//------------------------------------------------------------------------------
define Out.File $0
define Out.Count $4
define Out.Text $8
define Out.Room 64

fnc VfdPrintf(EE a0, EE a1, EE a2)
{
    if (a1 == zero)
    {
        return 0
    }

    addiu sp, sp, -$50
    sw a0, $10(sp)                          // Out.File
    sw zero, $14(sp)                        // Out.Count
    addu a3, a2, zero
    addu a2, a1, zero
    addiu a1, sp, $10
    setreg a0, :Collect
    jal :Prnt
    nop

    addiu sp, sp, $50
}


//------------------------------------------------------------------------------
// Collect(out, character): called by prnt, with $200 first and $201 last
//------------------------------------------------------------------------------
fnc Collect(EE a0, EE a1)
{
    if (a1 == $200)
    {
        return 0
    }

    if (a1 == $201)
    {
        call Flush(a0)
        return 0
    }

    if (a1 == 10)
    {
        call Add(a0, 13)
        addiu a1, zero, 10
    }

    call Add(a0, a1)
}


//------------------------------------------------------------------------------
// Add(out, character). Keeps a0.
//------------------------------------------------------------------------------
fnc Add(EE a0, EE a1) \s0
{
    s0 = a0
    lw t0, :Out.Count(s0)
    addu t1, s0, t0
    sb a1, :Out.Text(t1)
    addiu t0, t0, 1
    sw t0, :Out.Count(s0)
    if (t0 == :Out.Room)
    {
        call Flush(s0)
    }

    a0 = s0
}


//------------------------------------------------------------------------------
fnc Flush(EE a0)
{
    lw a2, :Out.Count(a0)
    if (a2 != zero)
    {
        sw zero, :Out.Count(a0)
        addiu a1, a0, :Out.Text
        jal :Write
        lw a0, :Out.File(a0)
    }
}


//------------------------------------------------------------------------------
PutChar:
    addiu a1, zero, 1


//------------------------------------------------------------------------------
// FdPutc(character, file): the character
//------------------------------------------------------------------------------
fnc FdPutc(EE a0, EE a1) \s0
{
    s0 = a0
    addiu sp, sp, -$8
    addiu a2, zero, 1
    addiu t0, sp, $10
    if (s0 == 10)
    {
        addiu t1, zero, 13
        sb t1, $0(t0)
        sb s0, $1(t0)
        addiu a2, zero, 2
    }
    else
    {
        sb s0, $0(t0)
    }

    addu a0, a1, zero
    jal :Write
    addu a1, t0, zero

    addiu sp, sp, $8
    return s0
}


//------------------------------------------------------------------------------
Puts:
    addiu a1, zero, 1


//------------------------------------------------------------------------------
// FdPuts(text, file): adds no line end. Address 0 prints <NULL>.
//------------------------------------------------------------------------------
fnc FdPuts(EE a0, EE a1) \s0,s1
{
    s0 = a0
    s1 = a1
    if (s0 == zero)
    {
        setreg s0, :Text.Null
    }

    while (1)
    {
        lbu a0, $0(s0)
        if (a0 == zero)
        {
            break
        }

        call FdPutc(a0, s1)
        addiu s0, s0, 1
    }

    return 0
}

string Text.Null "<NULL>"


//==============================================================================
// Input
//==============================================================================

GetChar:
    addu a0, zero, zero


//------------------------------------------------------------------------------
// FdGetc(file): a character, or -1 at the end
//------------------------------------------------------------------------------
fnc FdGetc(EE a0)
{
    addiu sp, sp, -$8
    addiu a1, sp, $10
    jal :Read
    addiu a2, zero, 1

    addiu t0, zero, 1
    beq v0, t0, :FdGetc.end
    lbu v0, $10(sp)

    addiu v0, zero, -1

    FdGetc.end:
    addiu sp, sp, $8
}


//------------------------------------------------------------------------------
Gets:
    addu a1, zero, zero


//------------------------------------------------------------------------------
// FdGets(where to, file): reads up to a line end, which is not stored. Backspace
// takes a character back. Returns the address, or 0 if there was nothing left.
//------------------------------------------------------------------------------
fnc FdGets(EE a0, EE a1) \s0,s1,s2
{
    s0 = a0
    s1 = a0                                 // next place
    s2 = a1
    while (1)
    {
        call FdGetc(s2)
        if (v0 < 0)
        {
            if (s1 == s0)
            {
                sb zero, $0(s1)
                return 0
            }

            break
        }

        if (v0 == 10)
        {
            break
        }

        if (v0 == 13)
        {
            break
        }

        if (v0 == 8)
        {
            if (s1 != s0)
            {
                addiu s1, s1, -1
            }
        }
        else
        {
            sb v0, $0(s1)
            addiu s1, s1, 1
        }
    }

    sb zero, $0(s1)
    return s0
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

    hexcode $41e00000
    hexcode 0
    hexcode $00000101
    hexcode $616d6f69                       // "ioman"
    hexcode $0000006e

Read:
    hexcode $03e00008
    hexcode $24000006

Write:
    hexcode $03e00008
    hexcode $24000007
    hexcode 0
    hexcode 0

    hexcode $41e00000
    hexcode 0
    hexcode $00000101
    hexcode $63737973                       // "sysclib"
    hexcode $0062696c

Prnt:
    hexcode $03e00008
    hexcode $24000012
    hexcode 0
    hexcode 0
