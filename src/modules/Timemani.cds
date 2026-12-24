/*******************************************************************************
 TIMEMANI - the six hardware timers of the IOP (library timrman)
 ******************************************************************************/

ModuleId:
    hexcode :ModuleId.name
    hexcode $00000101

string ModuleId.name "timer_manager"


//==============================================================================
// Start
//==============================================================================

fnc Start(void)
{
    setreg a0, :Library
    jal :QueryLibrary
    nop

    if (v0 != zero)
    {
        return 1                            // there is one already: leave
    }

    setreg a0, :Library
    jal :RegisterLibrary
    nop

    return 0
}


//------------------------------------------------------------------------------
// Library table; an entry is found by its place, counted from 0
//------------------------------------------------------------------------------
Library:
    hexcode $41c00000
    hexcode 0
    hexcode $00000103
    hexcode $726d6974                       // "timrman"
    hexcode $006e616d
    hexcode :Nothing                        // 0
    hexcode :Nothing                        // 1
    hexcode :Nothing                        // 2
    hexcode :GetTimers                      // 3
    hexcode :AllocTimer                     // 4
    hexcode :FindTimer                      // 5
    hexcode :FreeTimer                      // 6
    hexcode :SetMode                        // 7
    hexcode :GetStatus                      // 8
    hexcode :SetCounter                     // 9
    hexcode :GetCounter                     // 10
    hexcode :SetCompare                     // 11
    hexcode :GetCompare                     // 12
    hexcode :SetHoldMode                    // 13
    hexcode :GetHoldMode                    // 14
    hexcode :GetHoldReg                     // 15
    hexcode :GetIrq                         // 16
    hexcode :GetMode                        // 17
    hexcode :GetReader                      // 18
    hexcode :Nothing                        // 19
    hexcode :SetHandler                     // 20
    hexcode :SetOverflow                    // 21
    hexcode :Setup                          // 22
    hexcode :StartTimer                     // 23
    hexcode :StopTimer                      // 24
    hexcode 0


//------------------------------------------------------------------------------
Nothing:
    jr ra
    addu v0, zero, zero


//==============================================================================
// Timers
//==============================================================================

//------------------------------------------------------------------------------
// One timer. The registers are the counter, the mode at +4 and the compare value
// at +8. An identifier is $00540000 + the timer's place in the table.
//------------------------------------------------------------------------------
define Timer.Registers  $00
define Timer.Irq        $04
define Timer.Sources    $08                 // 1 system clock, 2 pixels, 4 lines, 8 hold
define Timer.Bits       $0c
define Timer.Scale      $10                 // largest divider
define Timer.Used       $14
define Timer.Ready      $18                 // set up: mode, with bit 30 to tell it from 0
define Timer.Running    $1c                 // mode with bit 31, or 0
define Timer.Compare    $20
define Timer.Function   $24
define Timer.Argument   $28
define Timer.Overflow   $2c
define Timer.OverflowArgument $30
define Timer.Size       $40


//------------------------------------------------------------------------------
// In the order they are given out
//------------------------------------------------------------------------------
Timers:
    hexcode $bf801120
    hexcode 6
    hexcode 1
    hexcode 16
    hexcode 8
    addradd 40

    hexcode $bf8014a0
    hexcode 16
    hexcode 1
    hexcode 32
    hexcode 256
    addradd 40

    hexcode $bf801490
    hexcode 15
    hexcode 1
    hexcode 32
    hexcode 256
    addradd 40

    hexcode $bf801480
    hexcode 14
    hexcode 5
    hexcode 32
    hexcode 1
    addradd 40

    hexcode $bf801100
    hexcode 4
    hexcode 11
    hexcode 16
    hexcode 1
    addradd 40

    hexcode $bf801110
    hexcode 5
    hexcode 13
    hexcode 16
    hexcode 1
    addradd 40


//------------------------------------------------------------------------------
GetTimers:
    setreg v0, :Timers
    jr ra
    nop


//------------------------------------------------------------------------------
// Place(identifier): t9 = the timer, or v0 = -151 and t9 = 0. Keeps a0 to a3.
//------------------------------------------------------------------------------
Place:
    lui t8, $0054
    subu t8, a0, t8
    sltiu t9, t8, 6
    beq t9, zero, :Place.unknown
    sll t8, t8, 6

    setreg t9, :Timers
    jr ra
    addu t9, t9, t8

    Place.unknown:
        addu t9, zero, zero
        jr ra
        addiu v0, zero, -151


//------------------------------------------------------------------------------
// AllocTimer(source, bits, divider): identifier, or -150
//------------------------------------------------------------------------------
fnc AllocTimer(EE a0, EE a1, EE a2) \s0,s1,s2,s3
{
    s0 = a0
    s1 = a1
    s2 = a2
    addiu sp, sp, -$8
    jal :CpuSuspend
    addiu a0, sp, $10

    setreg t0, :Timers
    addiu s3, zero, -150
    for (t1 = 0; t1 < 6; t1++)
    {
        lw t2, :Timer.Sources(t0)
        and t2, t2, s0
        beq t2, zero, :AllocTimer.next
        lw t2, :Timer.Bits(t0)

        bne t2, s1, :AllocTimer.next
        lw t2, :Timer.Scale(t0)

        slt t2, t2, s2
        bne t2, zero, :AllocTimer.next
        lw t2, :Timer.Used(t0)

        bne t2, zero, :AllocTimer.next
        addiu t2, zero, 1

        sw t2, :Timer.Used(t0)
        lui s3, $0054
        addu s3, s3, t1
        break

        AllocTimer.next:
            addiu t0, t0, :Timer.Size
    }

    jal :CpuResume
    lw a0, $10(sp)

    addiu sp, sp, $8
    return s3
}


//------------------------------------------------------------------------------
// FindTimer(source, bits, mode, mask): a timer in use whose mode fits, or -150
//------------------------------------------------------------------------------
FindTimer:
    setreg t0, :Timers
    addu t1, zero, zero

    FindTimer.look:
        lw t2, :Timer.Used(t0)
        beq t2, zero, :FindTimer.next
        lw t2, :Timer.Sources(t0)

        and t2, t2, a0
        beq t2, zero, :FindTimer.next
        lw t2, :Timer.Bits(t0)

        bne t2, a1, :FindTimer.next
        lw t2, :Timer.Registers(t0)

        lw t2, $4(t2)
        andi t2, t2, $e3ff                  // without the flags
        and t2, t2, a3
        and t3, a2, a3
        bne t2, t3, :FindTimer.next
        lui v0, $0054

        jr ra
        addu v0, v0, t1

    FindTimer.next:
        addiu t1, t1, 1
        sltiu t2, t1, 6
        bne t2, zero, :FindTimer.look
        addiu t0, t0, :Timer.Size

        jr ra
        addiu v0, zero, -150


//------------------------------------------------------------------------------
fnc FreeTimer(EE a0) \s0
{
    jal :Place
    s0 = a0

    if (t9 == zero)
    {
        return -151
    }

    lw t0, :Timer.Used(t9)
    if (t0 == zero)
    {
        return -151
    }

    call StopTimer(s0)
    jal :Place
    addu a0, s0, zero

    sw zero, :Timer.Used(t9)
    sw zero, :Timer.Ready(t9)
    sw zero, :Timer.Function(t9)
    sw zero, :Timer.Overflow(t9)
    lw t0, :Timer.Registers(t9)
    sw zero, $4(t0)
    return 0
}


//------------------------------------------------------------------------------
fnc GetIrq(EE a0)
{
    jal :Place
    nop

    if (t9 != zero)
    {
        lw v0, :Timer.Irq(t9)
    }
}


//==============================================================================
// Registers
//==============================================================================

fnc SetMode(EE a0, EE a1)
{
    jal :Place
    nop

    if (t9 != zero)
    {
        lw t0, :Timer.Registers(t9)
        sw a1, $4(t0)
    }
}


//------------------------------------------------------------------------------
fnc GetStatus(EE a0)
{
    jal :Place
    nop

    if (t9 != zero)
    {
        lw t0, :Timer.Registers(t9)
        lw v0, $4(t0)
    }
}


//------------------------------------------------------------------------------
// The mode, with bit 31 while StartTimer has it running
//------------------------------------------------------------------------------
fnc GetMode(EE a0)
{
    jal :Place
    nop

    if (t9 != zero)
    {
        lw v0, :Timer.Running(t9)
        if (v0 == zero)
        {
            lw t0, :Timer.Registers(t9)
            lw v0, $4(t0)
            andi v0, v0, $e3ff
        }
    }
}


//------------------------------------------------------------------------------
fnc SetCounter(EE a0, EE a1)
{
    jal :Place
    nop

    if (t9 != zero)
    {
        lw t0, :Timer.Registers(t9)
        sw a1, $0(t0)
    }
}


//------------------------------------------------------------------------------
fnc GetCounter(EE a0)
{
    jal :Place
    nop

    if (t9 != zero)
    {
        lw t0, :Timer.Registers(t9)
        lw v0, $0(t0)
    }
}


//------------------------------------------------------------------------------
fnc SetCompare(EE a0, EE a1)
{
    jal :Place
    nop

    if (t9 != zero)
    {
        lw t0, :Timer.Registers(t9)
        sw a1, $8(t0)
    }
}


//------------------------------------------------------------------------------
fnc GetCompare(EE a0)
{
    jal :Place
    nop

    if (t9 != zero)
    {
        lw t0, :Timer.Registers(t9)
        lw v0, $8(t0)
    }
}


//------------------------------------------------------------------------------
// GetReader(identifier): a function that returns this timer's counter. It takes no
// arguments.
//------------------------------------------------------------------------------
fnc GetReader(EE a0)
{
    jal :Place
    nop

    if (t9 != zero)
    {
        setreg t0, :Readers                 // $10 bytes each, Place left the timer's place * $40
        srl t8, t8, 2
        addu v0, t0, t8
    }
}

Readers:
    lui v0, $bf80
    jr ra
    lw v0, $1120(v0)
    nop

    lui v0, $bf80
    jr ra
    lw v0, $14a0(v0)
    nop

    lui v0, $bf80
    jr ra
    lw v0, $1490(v0)
    nop

    lui v0, $bf80
    jr ra
    lw v0, $1480(v0)
    nop

    lui v0, $bf80
    jr ra
    lw v0, $1100(v0)
    nop

    lui v0, $bf80
    jr ra
    lw v0, $1110(v0)
    nop


//==============================================================================
// Hold registers: $bf8014b0 and on hold what a counter showed when a signal came,
// $bf8014c0 has 4 bits of mode for each
//==============================================================================

//------------------------------------------------------------------------------
// SetHoldMode(number, mode)
//------------------------------------------------------------------------------
fnc SetHoldMode(EE a0, EE a1)
{
    sll a0, a0, 2
    addiu t0, zero, 15
    sllv t0, t0, a0
    andi a1, a1, 15
    sllv a1, a1, a0
    lui t1, $bf80
    lw t2, $14c0(t1)
    or t2, t2, t0
    xor t2, t2, t0                          // without the old mode
    or t2, t2, a1
    sw t2, $14c0(t1)
    return 0
}


//------------------------------------------------------------------------------
GetHoldMode:                                // a0 = number
    lui v0, $bf80
    lw v0, $14c0(v0)
    sll a0, a0, 2
    srlv v0, v0, a0
    jr ra
    andi v0, v0, 15


//------------------------------------------------------------------------------
GetHoldReg:                                 // a0 = number
    lui v0, $bf80
    sll a0, a0, 2
    addu v0, v0, a0
    jr ra
    lw v0, $14b0(v0)


//==============================================================================
// Timers that call a function
//==============================================================================

//------------------------------------------------------------------------------
// SetHandler(identifier, compare value, function, argument). The function returns
// the next compare value, or 0 to stop the timer.
//------------------------------------------------------------------------------
fnc SetHandler(EE a0, EE a1, EE a2, EE a3)
{
    jal :Place
    nop

    if (t9 == zero)
    {
        return -151
    }

    lw t0, :Timer.Running(t9)
    if (t0 != zero)
    {
        return -154
    }

    sw a1, :Timer.Compare(t9)
    sw a2, :Timer.Function(t9)
    sw a3, :Timer.Argument(t9)
    return 0
}


//------------------------------------------------------------------------------
// SetOverflow(identifier, function, argument). It returns 0 to stop the timer.
//------------------------------------------------------------------------------
fnc SetOverflow(EE a0, EE a1, EE a2)
{
    jal :Place
    nop

    if (t9 == zero)
    {
        return -151
    }

    lw t0, :Timer.Running(t9)
    if (t0 != zero)
    {
        return -154
    }

    sw a1, :Timer.Overflow(t9)
    sw a2, :Timer.OverflowArgument(t9)
    return 0
}


//------------------------------------------------------------------------------
// Setup(identifier, source, gate mode, divider)
//------------------------------------------------------------------------------
fnc Setup(EE a0, EE a1, EE a2, EE a3)
{
    jal :Place
    nop

    if (t9 == zero)
    {
        return -151
    }

    lw t0, :Timer.Running(t9)
    if (t0 != zero)
    {
        return -154
    }

    sw zero, :Timer.Ready(t9)
    lw t0, :Timer.Sources(t9)
    and t0, t0, a1
    if (t0 == zero)
    {
        return -152
    }

    sltiu t0, a2, 8                         // 0, or bit 0 with a gate mode
    if (t0 == zero)
    {
        return -405
    }

    andi t0, a2, 1
    if (t0 == zero)
    {
        if (a2 != zero)
        {
            return -405
        }
    }

    lw t0, :Timer.Scale(t9)
    slt t0, t0, a3
    if (t0 != zero)
    {
        return -153
    }

    lui t1, $4000
    or t1, t1, a2
    if (a1 != 1)
    {
        ori t1, t1, $100
    }

    if (a3 == 8)
    {
        lw t0, :Timer.Bits(t9)
        if (t0 == 16)
        {
            ori t1, t1, $200
        }
        else
        {
            ori t1, t1, $2000
        }
    }
    else
    {
        if (a3 == 16)
        {
            ori t1, t1, $4000
        }
        else
        {
            if (a3 == 256)
            {
                ori t1, t1, $6000
            }
            else
            {
                if (a3 != 1)
                {
                    return -153
                }
            }
        }
    }

    sw t1, :Timer.Ready(t9)
    return 0
}


//------------------------------------------------------------------------------
fnc StartTimer(EE a0) \s0,s1
{
    jal :Place
    nop

    if (t9 == zero)
    {
        return -151
    }

    s0 = t9
    lw t0, :Timer.Running(s0)
    if (t0 != zero)
    {
        return -154
    }

    lw s1, :Timer.Ready(s0)
    if (s1 == zero)
    {
        return -155
    }

    lui t0, $c000                           // bit 30 off, bit 31 on
    xor s1, s1, t0
    lw t0, :Timer.Function(s0)
    if (t0 != zero)
    {
        ori s1, s1, $58                     // interrupt at the compare value, again and again, from 0
    }

    lw t0, :Timer.Overflow(s0)
    if (t0 != zero)
    {
        ori s1, s1, $60                     // interrupt at the overflow
    }

    sw s1, :Timer.Running(s0)
    lw a0, :Timer.Irq(s0)
    addiu a1, zero, 1
    setreg a2, :OnTimer
    jal :RegisterIrq
    addu a3, s0, zero

    lw t0, :Timer.Registers(s0)
    lw t1, :Timer.Compare(s0)
    sw zero, $4(t0)
    sw zero, $0(t0)
    sw t1, $8(t0)
    jal :EnableIrq
    lw a0, :Timer.Irq(s0)

    lw t0, :Timer.Registers(s0)
    andi t1, s1, $ffff
    sw t1, $4(t0)
    return 0
}


//------------------------------------------------------------------------------
fnc StopTimer(EE a0) \s0
{
    jal :Place
    nop

    if (t9 == zero)
    {
        return -151
    }

    s0 = t9
    lw t0, :Timer.Running(s0)
    if (t0 == zero)
    {
        return -156
    }

    sw zero, :Timer.Running(s0)
    lw t0, :Timer.Registers(s0)
    sw zero, $4(t0)
    lw a0, :Timer.Irq(s0)
    jal :DisableIrq
    addu a1, zero, zero

    jal :ReleaseIrq
    lw a0, :Timer.Irq(s0)

    return 0
}


//------------------------------------------------------------------------------
// Interrupt of a running timer
//------------------------------------------------------------------------------
fnc OnTimer(EE a0) \s0,s1
{
    s0 = a0
    lw t0, :Timer.Registers(s0)
    lw s1, $4(t0)                           // reading clears the flags
    andi t0, s1, $800
    if (t0 != zero)
    {
        lw t0, :Timer.Function(s0)
        if (t0 != zero)
        {
            jalr t0
            lw a0, :Timer.Argument(s0)

            if (v0 == zero)
            {
                goto :OnTimer.stop
            }

            sw v0, :Timer.Compare(s0)
            lw t0, :Timer.Registers(s0)
            sw v0, $8(t0)
        }
    }

    andi t0, s1, $1000
    if (t0 != zero)
    {
        lw t0, :Timer.Overflow(s0)
        if (t0 != zero)
        {
            jalr t0
            lw a0, :Timer.OverflowArgument(s0)

            if (v0 == zero)
            {
                goto :OnTimer.stop
            }
        }
    }

    return 1

    OnTimer.stop:
        sw zero, :Timer.Running(s0)
        lw t0, :Timer.Registers(s0)
        sw zero, $4(t0)
        jal :ReleaseIrq
        lw a0, :Timer.Irq(s0)

        return 0                            // the kernel turns the interrupt off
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

QueryLibrary:
    hexcode $03e00008
    hexcode $2400000b
    hexcode 0
    hexcode 0

    hexcode $41e00000
    hexcode 0
    hexcode $00000101
    hexcode $72746e69                       // "intrman"
    hexcode $006e616d

RegisterIrq:
    hexcode $03e00008
    hexcode $24000004

ReleaseIrq:
    hexcode $03e00008
    hexcode $24000005

EnableIrq:
    hexcode $03e00008
    hexcode $24000006

DisableIrq:
    hexcode $03e00008
    hexcode $24000007

CpuSuspend:
    hexcode $03e00008
    hexcode $24000011

CpuResume:
    hexcode $03e00008
    hexcode $24000012
    hexcode 0
    hexcode 0
