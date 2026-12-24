/*******************************************************************************
 SMAP - the network adaptor in the expansion bay: sends and receives Ethernet frames
 (library smapdrv, our own)

 One program at a time uses it, normally
 PS2IP, and calls it from one thread at a time. Without an adaptor it leaves.
 ******************************************************************************/

ModuleId:
    hexcode :ModuleId.name
    hexcode $00000101

string ModuleId.name "smap"


//------------------------------------------------------------------------------
define Spd              $b000               // high half of the adaptor's registers
define Spd.Parts        $04                 // bit 0: it has a network part
define Spd.Status       $28

define BdMode           $0102               // descriptors: 0 = as this processor stores them
define IntClear         $0128
define Tx.Control       $1000
define Tx.Write         $1004               // place in the buffer
define Tx.Count         $1010               // one more frame
define Tx.Data          $1100
define Rx.Control       $1030
define Rx.Read          $1034
define Rx.Count         $1040               // one frame less
define Rx.Data          $1200
define Tx.Descriptors   $3000
define Rx.Descriptors   $3200

define Mac.Mode0        $2000               // the MAC's registers have the high half first
define Mac.Mode1        $2004
define Mac.Send         $2008
define Mac.SendRequest  $200c
define Mac.Receive      $2010
define Mac.IntStatus    $2014
define Mac.IntEnable    $2018
define Mac.AddressHigh  $201c
define Mac.AddressLow   $2020
define Mac.PauseTimer   $202c
define Mac.Group        $2040               // four of them
define Mac.Gap          $2058
define Mac.Phy          $205c
define Mac.Threshold    $2060
define Mac.Watermark    $2064

define Bd.Status        $0                  // descriptor
define Bd.Zero          $2
define Bd.Length        $4
define Bd.Pointer       $6
define Bd.Count         64

define Ready            $8000               // to send: the frame is there. Received: the place is empty
define Rx.Bad           $02ff               // damaged, too long, or no room for all of it

define Irq.All          $7c
define Irq.Mac          $40
define Irq.First        2                   // of five
define Buffer.Size      $1000               // for sending

define Phy.Control      0
define Phy.State        1
define Phy.Mode         16
define Phy.Address      1

define V.Open           $00
define V.Function       $04                 // called when something came or went
define V.Argument       $08
define V.Link           $0c                 // 0 = none, or 1 to 4 as in GetLink
define V.Wanted         $10                 // from SetLink; 0 = whatever both sides can
define V.TxPut          $14                 // place in the buffer
define V.TxFree         $18                 // bytes
define V.TxNext         $1c                 // descriptors
define V.TxDone         $20
define V.TxUsed         $24
define V.RxNext         $28
define V.Address        $2c                 // of the network: 6 bytes and 2 for its sum
define V.Stats          $34

define S.Sent           $34                 // what GetStats gives starts here
define S.Received       $38
define S.NotSent        $3c                 // no link, a wrong length, or no room for too long
define S.Damaged        $40                 // received, but damaged or too long
define S.NoRoom         $44                 // times the adaptor had to drop something
define S.MacErrors      $48
define S.Resets         $4c                 // of the sending side, because it hung
define S.Links          $50                 // times the cable was plugged in
define S.Bytes          32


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

    lui t0, :Spd
    lhu t1, :Spd.Parts(t0)
    andi t1, t1, 1
    if (t1 == zero)
    {
        return 1
    }

    setreg a0, :V
    jal :GetNetworkId
    addiu a0, a0, :V.Address

    if (v0 != zero)
    {
        return 1                            // no address: such an adaptor cannot work
    }

    setreg a0, :Library
    jal :RegisterLibrary
    nop

    addiu a0, zero, 1
    setreg a1, :Close
    jal :SetStopHandler
    nop

    return 0
}


//------------------------------------------------------------------------------
// Library table; an entry is found by its place, counted from 0
//------------------------------------------------------------------------------
Library:
    hexcode $41c00000
    hexcode 0
    hexcode $00000101
    hexcode $70616d73                       // "smapdrv"
    hexcode $00767264
    hexcode :Nothing                        // 0
    hexcode :Nothing                        // 1
    hexcode :Close                          // 2
    hexcode :Nothing                        // 3
    hexcode :Open                           // 4
    hexcode :Close                          // 5
    hexcode :Send                           // 6
    hexcode :Receive                        // 7
    hexcode :GetAddress                     // 8
    hexcode :GetLink                        // 9
    hexcode :SetLink                        // 10
    hexcode :GetStats                       // 11
    hexcode 0


//------------------------------------------------------------------------------
Nothing:
    jr ra
    addu v0, zero, zero


//==============================================================================
// Switching on and off
//==============================================================================

//------------------------------------------------------------------------------
// Open(function, argument): function(argument) runs in the interrupt when a frame came,
// was sent or got lost. 0, or -1 if the adaptor is in use or does not answer.
//------------------------------------------------------------------------------
fnc Open(EE a0, EE a1) \s0,s1
{
    setreg s0, :V
    lw t0, :V.Open(s0)
    if (t0 != zero)
    {
        return -1
    }

    sw a0, :V.Function(s0)
    sw a1, :V.Argument(s0)
    sw zero, :V.Link(s0)
    lui a1, $2000                           // reset the MAC; the bit goes away by itself
    call MacWrite(:Mac.Mode0, a1)
    for (s1 = 0; s1 < 100; s1 += 1)
    {
        call MacRead(:Mac.Mode0)
        sll t0, v0, 2
        bgez t0, :Open.reset
        nop

        jal :DelayThread
        addiu a0, zero, 100
    }

    return -1

    Open.reset:
        lui t0, :Spd
        sb zero, :BdMode(t0)
        call ResetSender()
        call ResetReceiver()
        call SetRegisters()

    call PhyWrite(:Phy.Control, 32768)      // the PHY starts again
    if (v0 != zero)
    {
        return -1
    }

    jal :DelayThread
    addiu a0, zero, 500

    call Negotiate()
    for (s1 = 0; s1 < 5; s1 += 1)
    {
        addiu a0, s1, :Irq.First
        setreg a1, :OnInterrupt
        jal :SetHandler
        nop
    }

    lui t0, :Spd
    addiu t1, zero, :Irq.All
    sh t1, :IntClear(t0)
    addiu t1, zero, 1
    sw t1, :V.Open(s0)
    jal :WantInterrupts
    addiu a0, zero, :Irq.All

    lui a1, $1800                           // send and receive
    call MacWrite(:Mac.Mode0, a1)
    return 0
}


//------------------------------------------------------------------------------
fnc Close(void) \s0
{
    setreg t0, :V
    lw t1, :V.Open(t0)
    if (t1 != zero)
    {
        sw zero, :V.Open(t0)
        sw zero, :V.Link(t0)
        jal :StopInterrupts
        addiu a0, zero, :Irq.All

        call MacWrite(:Mac.Mode0, 0)
        for (s0 = 0; s0 < 5; s0 += 1)
        {
            addiu a0, s0, :Irq.First
            jal :SetHandler
            addu a1, zero, zero
        }
    }

    return 0
}


//------------------------------------------------------------------------------
fnc ResetSender(void)
{
    lui t0, :Spd
    addiu t1, zero, 1
    sb t1, :Tx.Control(t0)
    ori t2, t0, :Tx.Descriptors
    for (t1 = 0; t1 < :Bd.Count; t1 += 1)
    {
        sh zero, :Bd.Status(t2)
        sh zero, :Bd.Zero(t2)
        sh zero, :Bd.Length(t2)
        sh zero, :Bd.Pointer(t2)
        addiu t2, t2, 8
    }

    setreg t0, :V
    sw zero, :V.TxPut(t0)
    addiu t1, zero, :Buffer.Size
    sw t1, :V.TxFree(t0)
    sw zero, :V.TxNext(t0)
    sw zero, :V.TxDone(t0)
    sw zero, :V.TxUsed(t0)
}


//------------------------------------------------------------------------------
fnc ResetReceiver(void)
{
    lui t0, :Spd
    addiu t1, zero, 1
    sb t1, :Rx.Control(t0)
    ori t2, t0, :Rx.Descriptors
    ori t3, zero, :Ready
    for (t1 = 0; t1 < :Bd.Count; t1 += 1)
    {
        sh t3, :Bd.Status(t2)
        sh zero, :Bd.Zero(t2)
        sh zero, :Bd.Length(t2)
        sh zero, :Bd.Pointer(t2)
        addiu t2, t2, 8
    }

    setreg t0, :V
    sw zero, :V.RxNext(t0)
}


//------------------------------------------------------------------------------
fnc SetRegisters(void) \s0,s1
{
    call SetMode(4)                         // 100 Mbit, both ways at once, until GetLink knows it
    lui a1, $380f
    call MacWrite(:Mac.SendRequest, a1)
    lui a1, $4050                           // without the checksum; to this address or to all
    call MacWrite(:Mac.Receive, a1)
    lui a1, $01ff
    call MacWrite(:Mac.IntStatus, a1)
    lui a1, $01c0                           // pause, damaged and short frames
    call MacWrite(:Mac.IntEnable, a1)
    setreg s0, :V
    lbu a1, :V.Address(s0)
    lbu t1, :V.Address+1(s0)
    sll a1, a1, 8
    or a1, a1, t1
    call MacWrite(:Mac.AddressHigh, a1)
    lbu a1, :V.Address+2(s0)
    lbu t1, :V.Address+3(s0)
    sll a1, a1, 8
    or a1, a1, t1
    lbu t1, :V.Address+4(s0)
    sll a1, a1, 8
    or a1, a1, t1
    lbu t1, :V.Address+5(s0)
    sll a1, a1, 8
    or a1, a1, t1
    call MacWrite(:Mac.AddressLow, a1)
    ori a1, zero, $ffff
    call MacWrite(:Mac.PauseTimer, a1)
    for (s1 = 0; s1 < 16; s1 += 4)
    {
        ori a0, s1, :Mac.Group
        call MacWrite(a0, 0)
    }

    call MacWrite(:Mac.Gap, 4)
    lui a1, $6000                           // start after 832 bytes
    call MacWrite(:Mac.Threshold, a1)
    setreg a1, $08004000                    // receive buffer: pause at 128 lines, go on at 16
    call MacWrite(:Mac.Watermark, a1)
}


//==============================================================================
// Registers of the MAC and the PHY
//==============================================================================

//------------------------------------------------------------------------------
fnc MacWrite(EE a0, EE a1) \-none                       // register, value
{
    lui t0, :Spd
    addu t0, t0, a0
    srl t1, a1, 16
    sll t2, a1, 16
    or t1, t1, t2
    sw t1, $0(t0)
    lw zero, $0(t0)
}


//------------------------------------------------------------------------------
fnc MacRead(EE a0) \-none
{
    lui t0, :Spd
    addu t0, t0, a0
    lw t1, $0(t0)
    srl v0, t1, 16
    sll t2, t1, 16
    or v0, v0, t2
}


//------------------------------------------------------------------------------
// PhyDone(): waits for the PHY; its answer, or -1
//------------------------------------------------------------------------------
fnc PhyDone(void) \s0
{
    for (s0 = 0; s0 < 5000; s0 += 1)
    {
        call MacRead(:Mac.Phy)
        andi t0, v0, $8000
        if (t0 != zero)
        {
            return v0
        }
    }

    return -1
}


//------------------------------------------------------------------------------
fnc PhyRead(EE a0) \s0                                  // register; its value or -1
{
    s0 = a0
    call PhyDone()
    ori a1, s0, $1020                       // read, address 1
    call MacWrite(:Mac.Phy, a1)
    call PhyDone()
    if (v0 != -1)
    {
        srl v0, v0, 16
    }
}


//------------------------------------------------------------------------------
fnc PhyWrite(EE a0, EE a1) \s0                          // register, value; 0 or -1
{
    sll s0, a1, 16
    or s0, s0, a0
    ori s0, s0, $2020
    call PhyDone()
    call MacWrite(:Mac.Phy, s0)
    call PhyDone()
    if (v0 != -1)
    {
        return 0
    }
}


//------------------------------------------------------------------------------
// Tells the PHY what was wished for
//------------------------------------------------------------------------------
fnc Negotiate(void)
{
    setreg t0, :V
    lw t1, :V.Wanted(t0)
    sll t1, t1, 1
    setreg t2, :Modes
    addu t2, t2, t1
    lhu a1, $0(t2)
    call PhyWrite(:Phy.Control, a1)
}

Modes:                                      // both agree; 10 Mbit, 10 Mbit both ways; 100, 100 both ways
    hexcode $00001200
    hexcode $20000100
    hexcode $00002100


//------------------------------------------------------------------------------
fnc SetMode(EE a0)                                      // 1 to 4: speed for the MAC
{
    setreg a1, $01648000                    // ignore the end signal of 10 Mbit, 2 KB and 1 KB of buffer
    andi t0, a0, 1
    if (t0 == zero)
    {
        lui t1, $8000                       // both ways at once
        or a1, a1, t1
    }

    if (a0 < 3)
    {
        lui t1, $0040
        xor a1, a1, t1                      // 10 Mbit
    }

    call MacWrite(:Mac.Mode1, a1)
}


//==============================================================================
// State of the link
//==============================================================================

//------------------------------------------------------------------------------
// GetLink(): 0 = no cable, 1 = 10 Mbit, 2 = 10 Mbit both ways, 3 = 100, 4 = 100 both ways.
// It asks the PHY; a cable that was away for a moment gives 0 once.
//------------------------------------------------------------------------------
fnc GetLink(void) \s0,s1
{
    setreg s0, :V
    lw t0, :V.Open(s0)
    if (t0 == zero)
    {
        return 0
    }

    call PhyRead(:Phy.State)
    addiu t0, zero, $24                     // it has a link and both agreed
    lw t1, :V.Wanted(s0)
    if (t1 != zero)
    {
        addiu t0, zero, 4                   // nothing to agree on
    }

    and t1, v0, t0
    addu s1, zero, zero
    if (v0 != -1)
    {
        if (t1 == t0)
        {
            call PhyRead(:Phy.Mode)
            srl t0, v0, 2
            andi t0, t0, 1                  // both ways
            andi t1, v0, 2                  // 10 Mbit
            addiu s1, t0, 3
            subu s1, s1, t1
        }
    }

    lw t0, :V.Link(s0)
    if (s1 != t0)
    {
        sw s1, :V.Link(s0)
        if (s1 != zero)
        {
            lw t0, :S.Links(s0)
            addiu t0, t0, 1
            sw t0, :S.Links(s0)
            call MacWrite(:Mac.Mode0, 0)    // the mode only changes while it rests
            call SetMode(s1)
            lui a1, $1800
            call MacWrite(:Mac.Mode0, a1)
        }
    }

    return s1
}


//------------------------------------------------------------------------------
// SetLink(mode): 0 = as both sides can, or 1 to 4. 0, or -1 for something else
//------------------------------------------------------------------------------
fnc SetLink(EE a0) \s0
{
    sltiu t0, a0, 5
    if (t0 == zero)
    {
        return -1
    }

    setreg s0, :V
    sw a0, :V.Wanted(s0)
    lw t0, :V.Open(s0)
    if (t0 != zero)
    {
        sw zero, :V.Link(s0)
        call Negotiate()
    }

    return 0
}


//------------------------------------------------------------------------------
fnc GetAddress(EE a0) \-none                            // buffer for 6 bytes
{
    setreg t0, :V
    addiu t0, t0, :V.Address
    for (t1 = 0; t1 < 6; t1 += 1)
    {
        lbu t2, $0(t0)
        addiu t0, t0, 1
        sb t2, $0(a0)
        addiu a0, a0, 1
    }

    addu v0, zero, zero
}


//------------------------------------------------------------------------------
fnc GetStats(EE a0, EE a1) \-none                       // buffer, its bytes; the words S.*
{
    setreg t0, :V
    addiu t0, t0, :V.Stats
    if (a1 > :S.Bytes)
    {
        addiu a1, zero, :S.Bytes
    }

    addu v0, zero, zero
    while (a1 > 3)
    {
        lw t2, $0(t0)
        addiu t0, t0, 4
        sw t2, $0(a0)
        addiu a0, a0, 4
        addiu a1, a1, -4
    }
}


//==============================================================================
// Interrupts
//==============================================================================

fnc OnInterrupt(EE a0) \s0,s1
{
    setreg s0, :V
    lui t0, :Spd
    lhu s1, :Spd.Status(t0)
    andi s1, s1, :Irq.All
    beq s1, zero, :OnInterrupt.end          // the handler for another bit saw it already
    sh s1, :IntClear(t0)

    andi t1, s1, 8
    if (t1 != zero)
    {
        lw t2, :S.NoRoom(s0)
        addiu t2, t2, 1
        sw t2, :S.NoRoom(s0)
    }

    andi t1, s1, :Irq.Mac
    if (t1 != zero)
    {
        lw t2, :S.MacErrors(s0)
        addiu t2, t2, 1
        sw t2, :S.MacErrors(s0)
        call MacRead(:Mac.IntStatus)
        call MacWrite(:Mac.IntStatus, v0)
    }

    lw t9, :V.Function(s0)
    if (t9 != zero)
    {
        jalr t9
        lw a0, :V.Argument(s0)
    }

    OnInterrupt.end:
        nop
}


//==============================================================================
// Sending
//==============================================================================

//------------------------------------------------------------------------------
// Send(frame, bytes): 0, or -1 if it did not go. The frame starts with its two addresses;
// its checksum and what a short one needs to 60 bytes come from the adaptor. The frame
// may lie anywhere; it is not needed any more after the call.
//------------------------------------------------------------------------------
fnc Send(EE a0, EE a1) \s0,s1,s2,s3,s4
{
    setreg s0, :V
    s1 = a0
    s2 = a1
    lw t0, :V.Link(s0)
    beq t0, zero, :Send.not
    addiu t0, s2, -14

    sltiu t0, t0, 1501
    beq t0, zero, :Send.not
    addiu s3, s2, 3

    srl s3, s3, 2
    sll s3, s3, 2                           // whole words
    for (s4 = 0; s4 < 40; s4 += 1)
    {
        call TakeBack()
        lw t0, :V.TxFree(s0)
        lw t1, :V.TxUsed(s0)
        slt t0, t0, s3
        sltiu t1, t1, :Bd.Count
        xori t1, t1, 1
        or t0, t0, t1
        beq t0, zero, :Send.room
        nop

        jal :DelayThread
        addiu a0, zero, 200
    }

    call ResetSender()                      // the largest takes 0.12 ms: it hangs
    lw t0, :S.Resets(s0)
    addiu t0, t0, 1
    sw t0, :S.Resets(s0)

    Send.not:
        lw t0, :S.NotSent(s0)
        addiu t0, t0, 1
        sw t0, :S.NotSent(s0)
        return -1

    Send.room:
        lui t0, :Spd
        lw t1, :V.TxPut(s0)
        sw t1, :Tx.Write(t0)
        srl t3, s3, 2

    Send.word:                              // from any address
        lwr t2, $0(s1)
        lwl t2, $3(s1)
        addiu s1, s1, 4
        addiu t3, t3, -1
        bne t3, zero, :Send.word
        sw t2, :Tx.Data(t0)

    lw t3, :V.TxNext(s0)
    sll t4, t3, 1
    setreg t5, :Sizes
    addu t4, t4, t5
    sh s3, $0(t4)
    sll t4, t3, 3
    addu t4, t4, t0
    sh zero, :Tx.Descriptors+2(t4)
    sh s2, :Tx.Descriptors+4(t4)
    addiu t5, t1, $1000                     // the buffer starts there for the MAC
    sh t5, :Tx.Descriptors+6(t4)
    ori t5, zero, $8300                     // ready; with checksum, filled up to 60 bytes
    sh t5, :Tx.Descriptors(t4)
    addiu t3, t3, 1
    andi t3, t3, 63
    sw t3, :V.TxNext(s0)
    addu t1, t1, s3
    andi t1, t1, $fff
    sw t1, :V.TxPut(s0)
    lw t1, :V.TxFree(s0)
    subu t1, t1, s3
    sw t1, :V.TxFree(s0)
    lw t1, :V.TxUsed(s0)
    addiu t1, t1, 1
    sw t1, :V.TxUsed(s0)
    addiu t1, zero, 1
    sb t1, :Tx.Count(t0)
    lui a1, $8000
    call MacWrite(:Mac.Send, a1)
    lw t0, :S.Sent(s0)
    addiu t0, t0, 1
    sw t0, :S.Sent(s0)
    return 0
}

memalign 4
Sizes:                                      // what each descriptor takes in the buffer
    addradd 124


//------------------------------------------------------------------------------
// The room of what has been sent; changes t0 to t5
//------------------------------------------------------------------------------
fnc TakeBack(void) \-none
{
    setreg t0, :V
    lui t1, :Spd

    TakeBack.next:
        lw t2, :V.TxUsed(t0)
        beq t2, zero, :TakeBack.end
        lw t3, :V.TxDone(t0)

        sll t4, t3, 3
        addu t4, t4, t1
        lhu t4, :Tx.Descriptors(t4)
        andi t4, t4, $8000
        bne t4, zero, :TakeBack.end
        addiu t2, t2, -1

        sw t2, :V.TxUsed(t0)
        sll t4, t3, 1
        setreg t5, :Sizes
        addu t4, t4, t5
        lhu t4, $0(t4)
        lw t5, :V.TxFree(t0)
        addu t5, t5, t4
        sw t5, :V.TxFree(t0)
        addiu t3, t3, 1
        andi t3, t3, 63
        beq zero, zero, :TakeBack.next
        sw t3, :V.TxDone(t0)

    TakeBack.end:
        nop
}


//==============================================================================
// Receiving
//==============================================================================

//------------------------------------------------------------------------------
// Receive(buffer, size): the next frame; its length, 0 if there is none, -1 if there was
// one that is damaged or larger than the buffer. The size has to be a multiple of 4; up to
// 3 bytes after the frame change. A frame that nobody fetches waits in the adaptor.
//------------------------------------------------------------------------------
fnc Receive(EE a0, EE a1) \s0,s1
{
    setreg s0, :V
    lw t1, :V.Open(s0)
    beq t1, zero, :Receive.none
    lui t0, :Spd

    lw t1, :V.RxNext(s0)
    sll t2, t1, 3
    addu t2, t2, t0
    lhu t3, :Rx.Descriptors(t2)
    andi t4, t3, $8000
    bne t4, zero, :Receive.none
    lhu s1, :Rx.Descriptors+4(t2)

    lhu t4, :Rx.Descriptors+6(t2)
    andi t4, t4, $3ffc
    sw t4, :Rx.Read(t0)
    addiu t5, s1, 3
    srl t5, t5, 2                           // words
    andi t3, t3, :Rx.Bad
    bne t3, zero, :Receive.bad
    sll t6, t5, 2

    sltu t6, a1, t6
    bne t6, zero, :Receive.bad
    sltiu t6, s1, 14

    bne t6, zero, :Receive.bad
    sltiu t6, t5, 4

    Receive.four:                           // to any address
        bne t6, zero, :Receive.rest
        nop

        lw t6, :Rx.Data(t0)
        lw t7, :Rx.Data(t0)
        swr t6, $0(a0)
        swl t6, $3(a0)
        swr t7, $4(a0)
        swl t7, $7(a0)
        lw t6, :Rx.Data(t0)
        lw t7, :Rx.Data(t0)
        swr t6, $8(a0)
        swl t6, $b(a0)
        swr t7, $c(a0)
        swl t7, $f(a0)
        addiu a0, a0, 16
        addiu t5, t5, -4
        beq zero, zero, :Receive.four
        sltiu t6, t5, 4

    Receive.rest:
        beq t5, zero, :Receive.done
        addiu t5, t5, -1

        lw t6, :Rx.Data(t0)
        swr t6, $0(a0)
        swl t6, $3(a0)
        beq zero, zero, :Receive.rest
        addiu a0, a0, 4

    Receive.bad:                            // its place in the buffer gets free all the same
        sll t5, t5, 2
        addu t4, t4, t5
        andi t4, t4, $3ffc
        sw t4, :Rx.Read(t0)
        addiu s1, zero, -1
        lw t3, :S.Damaged(s0)
        addiu t3, t3, 1
        sw t3, :S.Damaged(s0)
        beq zero, zero, :Receive.free
        nop

    Receive.done:
        lw t3, :S.Received(s0)
        addiu t3, t3, 1
        sw t3, :S.Received(s0)

    Receive.free:
        sh zero, :Rx.Descriptors+4(t2)
        sh zero, :Rx.Descriptors+6(t2)
        ori t3, zero, $8000
        sh t3, :Rx.Descriptors(t2)
        addiu t3, zero, 1
        sb t3, :Rx.Count(t0)
        addiu t1, t1, 1
        andi t1, t1, 63
        sw t1, :V.RxNext(s0)
        return s1

    Receive.none:
        addu v0, zero, zero
}


//==============================================================================
// Data
//==============================================================================

memalign 4
V:
    addradd 96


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
    hexcode $00000109
    hexcode $39766564                       // "dev9"
    hexcode $00000000

SetHandler:
    hexcode $03e00008
    hexcode $24000004

WantInterrupts:
    hexcode $03e00008
    hexcode $24000007

StopInterrupts:
    hexcode $03e00008
    hexcode $24000008

GetNetworkId:
    hexcode $03e00008
    hexcode $24000009

SetStopHandler:
    hexcode $03e00008
    hexcode $2400000b
    hexcode 0
    hexcode 0

    hexcode $41e00000
    hexcode 0
    hexcode $00000101
    hexcode $61626874                       // "thbase"
    hexcode $00006573

DelayThread:
    hexcode $03e00008
    hexcode $24000021
    hexcode 0
    hexcode 0
