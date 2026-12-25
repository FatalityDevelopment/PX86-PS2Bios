/*******************************************************************************
 PADMAN - controllers for the EE (SIF servers $8000010f and $8000011f)

 Once a port is open, a frame with the state and the buttons goes to
 the EE in every vertical blank, to two places by turns. The EE takes the one with
 the higher number.

 A port holds one controller; there is no multitap.
 ******************************************************************************/

ModuleId:
    hexcode :ModuleId.name
    hexcode $00000101

string ModuleId.name "padman"


//------------------------------------------------------------------------------
define Ports            2
define Slots            1
define Combs            0                   // motors that work together: not asked for

define Frame.Number     $00                 // what the EE gets
define Frame.State      $04
define Frame.Request    $05
define Frame.Ok         $06
define Frame.Data       $08                 // 32 bytes: 0, kind, buttons (0 = held), sticks, pressures
define Frame.Length     $28
define Frame.Settings   $2d                 // 1 = the controller has none, 2 = it has
define Frame.Model      $2e
define Frame.Errors     $30
define Frame.Bytes      $40
define Frame.Shift      6

define Pad.Frame        $00
define Pad.Open         $40
define Pad.Ee           $44                 // address of the two frames
define Pad.Port         $48
define Pad.Kind         $4c                 // $41 digital, $73 analog, $79 with pressures; 0 = not found
define Pad.Errors       $50
define Pad.Settings     $54                 // 1 = it takes commands for settings
define Pad.Modes        $58                 // how many it has, which is on, their kinds (4)
define Pad.Mode         $5c
define Pad.ModeKinds    $60
define Pad.Motors       $70                 // how many it has, 4 bytes on each (4)
define Pad.MotorInfo    $74
define Pad.Mask         $84                 // buttons with a pressure
define Pad.Speeds       $88                 // 6 bytes that go out with every poll
define Pad.Order        $90                 // which motor each of them is for
define Pad.Todo         $98                 // settings the EE asked for: bits
define Pad.NewMode      $9c
define Pad.NewLock      $a0
define Pad.NewMask      $a4
define Pad.Slot         $a8
define Pad.Combs        $ac
define Pad.CombInfo     $b0
define Pad.Size         $b0

define Service.One      $8000010f
define Service.Two      $8000011f
define Command.First    $80000100
define Command.Count    15


//==============================================================================
// Start
//==============================================================================

fnc Start(void)
{
    call StartThreads()
}


//==============================================================================
// The controllers
//==============================================================================

fnc PadThread(void) \s0,s1
{
    while (1)
    {
        jal :WaitVblank
        nop

        setreg s0, :Pads
        for (s1 = 0; s1 < :Ports; s1 += 1)
        {
            lw t0, :Pad.Open(s0)
            if (t0 != zero)
            {
                call Serve(s0)
                call SendFrame(s0)
            }

            addiu s0, s0, :Pad.Size
        }
    }
}


//------------------------------------------------------------------------------
// Talk(pad): the transfer that is ready in Td, 1 if it took place
//------------------------------------------------------------------------------
fnc Talk(EE a0)
{
    jal :TakePort
    nop

    setreg a0, :Td
    jal :PortTransfer
    nop

    return 1
}


//==============================================================================
// Requests of the EE
//==============================================================================

Commands:                                   // a0 = controller or 0, a1 = words
    hexcode :DoOpen                         // $80000100
    hexcode :DoNothing                      // $80000101
    hexcode :DoInfoAct                      // $80000102
    hexcode :DoNothing                      // $80000103 motors that work together: none
    hexcode :DoInfoMode                     // $80000104
    hexcode :DoSetMode                      // $80000105
    hexcode :DoSpeeds                       // $80000106
    hexcode :DoOrder                        // $80000107
    hexcode :DoGetMask                      // $80000108
    hexcode :DoSetMask                      // $80000109
    hexcode :DoNothing                      // $8000010a
    hexcode :DoPortMax                      // $8000010b
    hexcode :DoSlotMax                      // $8000010c
    hexcode :DoClose                        // $8000010d
    hexcode :DoEnd                          // $8000010e


//------------------------------------------------------------------------------
DoEnd:
    setreg t0, :Pads
    sw zero, :Pad.Open(t0)
    sw zero, :Pad.Size+$40(t0)              // the second one
    addiu v0, zero, 1
    jr ra
    addiu v1, zero, $c


//------------------------------------------------------------------------------
DoSlotMax:
    addiu v0, zero, 1
    jr ra
    addiu v1, zero, $c


//==============================================================================
// Data
//==============================================================================

memalign 16
Pads:                                       // two times Pad.Size
    addradd 348
