/******************************************************************************
 XPADMAN - controllers for the EE, with multitaps (library padman 1.2, SIF servers
 $80000100 and $80000101)

 Two ports with four places each. The older PADMAN has most functions in common
 with it, they are in Pads.cds. The EE library reads most
 answers out of the frames instead of asking. Whether there is a multitap is known to XMTAPMAN; without that
 module only the first place of a port is there.
 ******************************************************************************/

ModuleId:
    hexcode :ModuleId.name
    hexcode $00000102

string ModuleId.name "xpadman"


//------------------------------------------------------------------------------
define Ports            2
define Slots            4
define Places           8
define Combs            4

define Frame.Data       $00                 // what the EE gets: 0, kind, buttons (0 = held), sticks, pressures
define Frame.Speeds     $20                 // 8 bytes, for the motors
define Frame.Order      $28
define Frame.MotorInfo  $30                 // 8 times 4 bytes
define Frame.ModeKinds  $50                 // 4 halfwords
define Frame.Number     $58
define Frame.Errors     $5c
define Frame.Length     $60
define Frame.Settings   $64                 // 0 = not known, 1 = the controller has none, 2 = it has
define Frame.Kind       $65
define Frame.Model      $66
define Frame.Ok         $67
define Frame.Modes      $68
define Frame.Mode       $69
define Frame.Motors     $6a
define Frame.Combs      $6b
define Frame.NewMode    $6d
define Frame.NewLock    $6e
define Frame.OrderSize  $6f
define Frame.State      $70
define Frame.Request    $71
define Frame.Task       $72                 // 1 = it reads buttons
define Frame.Bytes      $80
define Frame.Shift      7

define Pad.Frame        $00
define Pad.Open         $80
define Pad.Ee           $84                 // address of the two frames
define Pad.Port         $88
define Pad.Kind         $8c                 // $41 digital, $73 analog, $79 with pressures; 0 = not found
define Pad.Errors       $90
define Pad.Settings     $94                 // 1 = it takes commands for settings
define Pad.Modes        $98                 // how many it has, which is on, their kinds (4)
define Pad.Mode         $9c
define Pad.ModeKinds    $a0
define Pad.Motors       $b0                 // how many it has, 4 bytes on each (4)
define Pad.MotorInfo    $b4
define Pad.Mask         $c4                 // buttons with a pressure
define Pad.Speeds       $c8                 // 6 bytes that go out with every poll
define Pad.Order        $d0                 // which motor each of them is for
define Pad.Todo         $d8                 // settings the EE asked for: bits
define Pad.NewMode      $dc
define Pad.NewLock      $e0
define Pad.NewMask      $e4
define Pad.Slot         $e8
define Pad.Combs        $ec                 // motors that work together: how many lists, 4 bytes on each (4)
define Pad.CombInfo     $f0
define Pad.Size         $100

define Service.One      $80000100
define Service.Two      $80000101
define Command.First    1
define Command.Count    18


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

    call StartThreads()
    if (v0 != zero)
    {
        return 1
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
    hexcode $00000102
    hexcode $6d646170                       // "padman"
    hexcode $00006e61
    hexcode :LibNothing                     // 0
    hexcode :LibNothing                     // 1
    hexcode :LibNothing                     // 2
    hexcode :LibNothing                     // 3
    hexcode :LibInit                        // 4
    hexcode :LibEnd                         // 5
    hexcode :LibOpen                        // 6
    hexcode :LibClose                       // 7
    hexcode :LibGetData                     // 8
    hexcode :LibSetupFrame                  // 9
    hexcode :LibGetSettings                 // 10
    hexcode :LibInfoAct                     // 11
    hexcode :LibInfoComb                    // 12
    hexcode :LibInfoMode                    // 13
    hexcode :LibSetMode                     // 14
    hexcode :LibSpeeds                      // 15
    hexcode :LibOrder                       // 16
    hexcode :LibGetMask                     // 17
    hexcode :LibSetMask                     // 18
    hexcode 0


//==============================================================================
// The controllers
//==============================================================================

fnc PadThread(void) \s0,s1
{
    while (1)
    {
        jal :WaitVblank
        nop

        jal :UpdateSlots                    // multitaps come and go
        nop

        setreg s0, :Pads
        for (s1 = 0; s1 < :Places; s1 += 1)
        {
            lw t0, :Pad.Open(s0)
            if (t0 != zero)
            {
                call Serve(s0)
                call FillFrame(s0)
                lw t0, :Pad.Open(s0)        // it may have been closed meanwhile
                lw t1, :Pad.Ee(s0)
                beq t0, zero, :PadThread.next
                nop

                beq t1, zero, :PadThread.next
                nop

                call SendFrame(s0)
            }

            PadThread.next:
                addiu s0, s0, :Pad.Size
        }

        call SendStatus()
    }
}


//------------------------------------------------------------------------------
// Talk(pad): the transfer that is ready in Td, 1 if it took place. The port stays
// with this thread from the choice of the slot to the end of the transfer.
//------------------------------------------------------------------------------
fnc Talk(EE a0) \s0,s1
{
    s0 = a0
    jal :TakePort
    nop

    setreg a0, :Wanted
    lw t0, :Pad.Port(s0)
    lw t1, :Pad.Slot(s0)
    addiu t2, zero, -1                      // the other ports stay as they are
    sw t2, $0(a0)
    sw t2, $4(a0)
    sw t2, $8(a0)
    sw t2, $c(a0)
    sll t0, t0, 2
    addu s1, a0, t0
    sw t1, $0(s1)
    sltiu t1, t1, 1                         // what is there with an older SIO2MAN
    jal :ChangeSlot
    sw t1, $10(s1)

    lw s1, $10(s1)
    if (s1 != zero)
    {
        setreg a0, :Td
        jal :PortTransfer
        nop
    }

    jal :FreePort
    nop

    return s1
}


//------------------------------------------------------------------------------
// The parts of the frame that the older module has not got
//------------------------------------------------------------------------------
fnc FillFrame(EE a0)
{
    lw t0, :Pad.Speeds(a0)
    lw t1, :Pad.Speeds+$4(a0)
    lw t2, :Pad.Order(a0)
    lw t3, :Pad.Order+$4(a0)
    sw t0, :Frame.Speeds(a0)
    sw t1, :Frame.Speeds+$4(a0)
    sw t2, :Frame.Order(a0)
    sw t3, :Frame.Order+$4(a0)

    addu t0, a0, zero
    addu t1, a0, zero
    for (t2 = 0; t2 < 4; t2 += 1)
    {
        lw t3, :Pad.MotorInfo(t0)
        lw t4, :Pad.ModeKinds(t0)
        sw t3, :Frame.MotorInfo(t0)
        sh t4, :Frame.ModeKinds(t1)
        addiu t0, t0, 4
        addiu t1, t1, 2
    }

    lw t0, :Pad.Kind(a0)
    lw t1, :Pad.Modes(a0)
    lw t2, :Pad.Mode(a0)
    lw t3, :Pad.Motors(a0)
    sb t0, :Frame.Kind(a0)
    sb t1, :Frame.Modes(a0)
    sb t2, :Frame.Mode(a0)
    sb t3, :Frame.Motors(a0)
    if (t0 == zero)
    {
        sb zero, :Frame.Settings(a0)
    }

    lw t0, :Pad.Combs(a0)
    lw t1, :Pad.NewMode(a0)
    lw t2, :Pad.NewLock(a0)
    addiu t3, zero, 6
    sb t0, :Frame.Combs(a0)
    sb t1, :Frame.NewMode(a0)
    sb t2, :Frame.NewLock(a0)
    sb t3, :Frame.OrderSize(a0)
    lbu t0, :Frame.State(a0)
    xori t0, t0, :State.Stable
    sltiu t0, t0, 1
    sb t0, :Frame.Task(a0)
}


//------------------------------------------------------------------------------
// Tells the EE for each place whether there may be a controller: number, a word of
// bits for each port. A place that is not open counts if the port has it.
//------------------------------------------------------------------------------
fnc SendStatus(void) \s0,s1,s2,s3
{
    setreg t0, :StatusTo
    lw t0, $0(t0)
    if (t0 == zero)
    {
        return 0
    }

    setreg s0, :Pads
    setreg s3, :Status
    for (s1 = 0; s1 < :Ports; s1 += 1)
    {
        call SlotsOf(s1)
        addu s2, zero, zero
        for (t0 = 0; t0 < :Slots; t0 += 1)
        {
            slt t1, t0, v0
            lw t2, :Pad.Open(s0)
            if (t2 != zero)
            {
                lw t1, :Pad.Kind(s0)
                sltu t1, zero, t1
            }

            sllv t1, t1, t0
            or s2, s2, t1
            addiu s0, s0, :Pad.Size
        }

        sw s2, $4(s3)
        addiu s3, s3, 4
    }

    setreg a0, :Status
    lw t0, $0(a0)
    addiu t0, t0, 1
    sw t0, $0(a0)
    andi t0, t0, 1
    sll t0, t0, :Frame.Shift
    setreg a1, :StatusTo
    lw a1, $0(a1)
    addu a1, a1, t0
    call SendToEe(a0, a1, :Frame.Bytes)
}


//------------------------------------------------------------------------------
// SlotsOf(port): how many places it has now, at least 1
//------------------------------------------------------------------------------
fnc SlotsOf(EE a0)
{
    jal :GetSlotMax
    nop

    if (v0 <= 0)
    {
        return 1
    }
}


//==============================================================================
// Requests of the EE
//==============================================================================

Commands:                                   // a0 = controller or 0, a1 = words
    hexcode :DoOpen                         // 1
    hexcode :DoNothing                      // 2
    hexcode :DoInfoAct                      // 3
    hexcode :DoInfoComb                     // 4
    hexcode :DoInfoMode                     // 5
    hexcode :DoSetMode                      // 6
    hexcode :DoSpeeds                       // 7
    hexcode :DoOrder                        // 8
    hexcode :DoGetMask                      // 9
    hexcode :DoSetMask                      // $a
    hexcode :DoNothing                      // $b
    hexcode :DoPortMax                      // $c
    hexcode :DoSlotMax                      // $d
    hexcode :DoClose                        // $e
    hexcode :DoEnd                          // $f
    hexcode :DoInit                         // $10
    hexcode :DoNothing                      // $11
    hexcode :DoVersion                      // $12


//------------------------------------------------------------------------------
// List, place: list -1 asks how many lists of motors that work together there are,
// place -1 how many motors a list has
//------------------------------------------------------------------------------
fnc DoInfoComb(EE a0, EE a1)
{
    jal :Ready
    nop

    beq v0, zero, :DoInfoComb.end
    lw t0, $c(a1)

    lw t1, :Pad.Combs(a0)
    lw t2, $10(a1)
    if (t0 == -1)
    {
        beq zero, zero, :DoInfoComb.end
        addu v0, t1, zero
    }

    sltu v0, t0, t1
    sltiu t1, t0, :Combs
    and v0, v0, t1
    beq v0, zero, :DoInfoComb.end
    sll t0, t0, 2

    addu t0, t0, a0
    lbu v0, :Pad.CombInfo(t0)
    if (t2 != -1)
    {
        sltu t1, t2, v0
        sltiu t3, t2, 3
        and t1, t1, t3
        addu v0, zero, zero
        beq t1, zero, :DoInfoComb.end
        addu t0, t0, t2

        lbu v0, :Pad.CombInfo+$1(t0)
    }

    DoInfoComb.end:
        addiu v1, zero, $14
}


//------------------------------------------------------------------------------
fnc DoSlotMax(EE a0, EE a1)
{
    lw a0, $4(a1)
    sltiu v0, a0, :Ports
    if (v0 != zero)
    {
        call SlotsOf(a0)
    }

    addiu v1, zero, $c
}


//------------------------------------------------------------------------------
DoEnd:
    setreg t0, :StatusTo
    sw zero, $0(t0)
    setreg t0, :Pads
    addiu t1, zero, :Places

    DoEnd.next:
        sw zero, :Pad.Open(t0)
        addiu t1, t1, -1
        bgtz t1, :DoEnd.next
        addiu t0, t0, :Pad.Size

    addiu v0, zero, 1
    jr ra
    addiu v1, zero, $c


//------------------------------------------------------------------------------
// The place for SendStatus comes with it, two times 128 bytes
//------------------------------------------------------------------------------
fnc DoInit(EE a0, EE a1)
{
    jal :DoEnd
    nop

    setreg t0, :Status
    sw zero, $0(t0)
    setreg t0, :StatusTo
    lw t1, $10(a1)
    sw t1, $0(t0)
}


//------------------------------------------------------------------------------
DoVersion:
    addiu v0, zero, $102
    jr ra
    addiu v1, zero, $c


//==============================================================================
// Functions for the IOP. They make the words of a request: the function's place in
// Commands, port, slot, two arguments.
//==============================================================================

LibNothing:
    jr ra
    addu v0, zero, zero


//------------------------------------------------------------------------------
LibEnd:
    beq zero, zero, :Request.make
    addiu v1, zero, 14


//------------------------------------------------------------------------------
LibClose:
    beq zero, zero, :Request.make
    addiu v1, zero, 13


//------------------------------------------------------------------------------
LibInfoAct:                                 // motor, value
    beq zero, zero, :Request.make
    addiu v1, zero, 2


//------------------------------------------------------------------------------
LibInfoComb:                                // list, place
    beq zero, zero, :Request.make
    addiu v1, zero, 3


//------------------------------------------------------------------------------
LibInfoMode:                                // what, index
    beq zero, zero, :Request.make
    addiu v1, zero, 4


//------------------------------------------------------------------------------
LibSetMode:                                 // mode, lock
    beq zero, zero, :Request.make
    addiu v1, zero, 5


//------------------------------------------------------------------------------
LibGetMask:
    beq zero, zero, :Request.make
    addiu v1, zero, 8


//------------------------------------------------------------------------------
LibSetMask:
    beq zero, zero, :Request.make
    addiu v1, zero, 9


//------------------------------------------------------------------------------
Request.make:
    addiu sp, sp, -$30
    sw ra, $2c(sp)
    sw a0, $14(sp)
    sw a1, $18(sp)
    sw a2, $1c(sp)
    sw a3, $20(sp)
    addiu a0, sp, $10
    jal :Perform
    addu a1, v1, zero

    lw ra, $2c(sp)
    jr ra
    addiu sp, sp, $30


//------------------------------------------------------------------------------
fnc LibInit(EE a0)                                      // place for SendStatus, or 0
{
    addu a3, a0, zero
    addiu v1, zero, 15
    jal :Request.make
    nop
}


//------------------------------------------------------------------------------
// Port, slot, place for the frames on the EE or 0, where to put the address of what
// this module knows of the controller or 0
//------------------------------------------------------------------------------
fnc LibOpen(EE a0, EE a1, EE a2, EE a3) \s0,s1,s2
{
    s0 = a0
    s1 = a1
    s2 = a3
    addu a3, a2, zero
    addu v1, zero, zero
    jal :Request.make
    nop

    if (v0 != zero)
    {
        if (s2 != zero)
        {
            addu a0, s0, zero
            jal :FindPad
            addu a1, s1, zero

            sw v0, $0(s2)
            return 1
        }
    }
}


//------------------------------------------------------------------------------
// Six bytes at a2 become the two arguments
//------------------------------------------------------------------------------
LibSpeeds:
    beq zero, zero, :LibOrder.bytes
    addiu v1, zero, 6


//------------------------------------------------------------------------------
LibOrder:
    addiu v1, zero, 7

    LibOrder.bytes:
        lbu t0, $0(a2)
        lbu t1, $1(a2)
        lbu t2, $2(a2)
        lbu t3, $3(a2)
        lbu t4, $4(a2)
        lbu t5, $5(a2)
        sll t1, t1, 8
        sll t2, t2, 16
        sll t3, t3, 24
        or t0, t0, t1
        or t2, t2, t3
        or a2, t0, t2
        sll t5, t5, 8
        beq zero, zero, :Request.make
        or a3, t4, t5


//------------------------------------------------------------------------------
// Port, slot, buffer of 32 bytes: how many of them are valid
//------------------------------------------------------------------------------
fnc LibGetData(EE a0, EE a1, EE a2)
{
    jal :Opened
    nop

    if (v0 != zero)
    {
        addiu t0, v0, 32
        for (t1 = v0; t1 != t0; t1 += 1)
        {
            lbu t2, :Frame.Data(t1)
            sb t2, $0(a2)
            addiu a2, a2, 1
        }

        lw v0, :Frame.Length(v0)
    }
}


//------------------------------------------------------------------------------
fnc LibSetupFrame(EE a0, EE a1)                         // brings the frame up to date
{
    jal :Opened
    nop

    if (v0 != zero)
    {
        call FillFrame(v0)
        return 1
    }
}


//------------------------------------------------------------------------------
fnc LibGetSettings(EE a0, EE a1)                        // Frame.Settings
{
    jal :Opened
    nop

    if (v0 != zero)
    {
        lbu v0, :Frame.Settings(v0)
    }
}


//------------------------------------------------------------------------------
// Opened(port, slot): the controller, or 0 if the place is not open. Keeps a2 and a3.
//------------------------------------------------------------------------------
fnc Opened(EE a0, EE a1)
{
    jal :FindPad
    nop

    if (v0 != zero)
    {
        lw t0, :Pad.Open(v0)
        if (t0 == zero)
        {
            return 0
        }
    }
}


//==============================================================================
// Data
//==============================================================================

StatusTo:                                   // place on the EE for Status, or 0
    hexcode 0

Wanted:                                     // slots for the four ports, then whether they are there
    addradd 28

memalign 16
Status:
    addradd 124

memalign 16
Pads:                                       // Places times Pad.Size
    addradd 2044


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
    hexcode $00000102
    hexcode $326f6973                       // "sio2man"
    hexcode $006e616d

FreePort:
    hexcode $03e00008
    hexcode $2400001a

ChangeSlot:
    hexcode $03e00008
    hexcode $24000037

GetSlotMax:
    hexcode $03e00008
    hexcode $24000038

UpdateSlots:
    hexcode $03e00008
    hexcode $2400003a
    hexcode 0
    hexcode 0
