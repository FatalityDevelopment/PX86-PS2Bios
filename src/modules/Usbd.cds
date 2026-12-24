/*******************************************************************************
 USBD - the USB host: library usbd 1.2

 Drives the host controller (OHCI 1.0a, registers at $1f801600, interrupt 22), finds
 out what is plugged into its two ports and into hubs, and offers each device to the
 drivers that registered. They talk to a device through pipes, one for each endpoint.

 The controller works through lists in memory: an endpoint descriptor for each pipe,
 with a list of transfer descriptors. It hands back those that are done, and an
 interrupt says so.

 Two threads: one looks after ports and devices and calls the probe, connect and
 disconnect functions of drivers. The other calls the functions that wait for the end
 of transfers.
 ******************************************************************************/

ModuleId:
    hexcode :ModuleId.name
    hexcode $00000102

string ModuleId.name "usbd"


define Error.None       0
define Error.Stall      4
define Error.Device     $101
define Error.Pipe       $102
define Error.Length     $103
define Error.Driver     $104
define Error.Space      $112               // no room for one more transfer
define Error.Aborted    $122
define Host             $bf801600          // the registers

define Hc.Revision      $00
define Hc.Control       $04
define Hc.Command       $08
define Hc.Status        $0c
define Hc.IntrOn        $10
define Hc.IntrOff       $14
define Hc.Area          $18
define Hc.PeriodNow     $1c
define Hc.ControlHead   $20
define Hc.ControlNow    $24
define Hc.BulkHead      $28
define Hc.BulkNow       $2c
define Hc.DoneHead      $30
define Hc.Interval      $34
define Hc.Remaining     $38
define Hc.Frame         $3c
define Hc.Periodic      $40
define Hc.LowLimit      $44
define Hc.RootA         $48
define Hc.RootB         $4c
define Hc.RootStatus    $50
define Hc.Port          $54
define HcSize           92

// A pipe; the first four words are the controller's endpoint descriptor
define Pipe.Flags       $00                // address, endpoint, direction, $2000 low speed, $4000 skip, $8000
                                           // isochronous, packet size << 16
define Pipe.Tail        $04                // the empty descriptor at the end of its list
define Pipe.Head        $08                // bit 0: halted by an error, bit 1: data toggle
define Pipe.Next        $0c
define Pipe.Prev        $10
define Pipe.Owner       $14                // device; 0 = the pipe is free
define Pipe.Kind        $18                // 0 control, 1 isochronous, 2 bulk, 3 interrupt
define Pipe.First       $1c                // its transfers, the oldest first
define Pipe.Last        $20
define Pipe.Id          $24
define Pipe.Due         $28                // isochronous: first frame that is not taken
define Pipe.Spare       $2c
define PipeSize         48

// A transfer descriptor: 16 bytes for the controller, 32 if it is isochronous
define Td.TdFlags       $00
define Td.TdNow         $04
define Td.TdNext        $08
define Td.TdEnd         $0c
define Td.TdPacket      $10
define TdSize           32

// A transfer
define Req.Follow       $00
define Req.Line         $04
define Req.Call         $08
define Req.Arg          $0c
define Req.Gp           $10
define Req.Size         $14
define Req.Buffer       $18
define Req.Final        $1c
define Req.Many         $20
define Req.Setup        $24
define Req.Spare2       $2c
define ReqSize          48

// A device
define Dev.State        $00                // 0 = free, 1 = being looked at, 2 = ready
define Dev.Number       $04                // from 1; also its address on the bus
define Dev.Above        $08                // the hub it is plugged into, 0 = the controller
define Dev.Plug         $0c                // port there, from 1
define Dev.Depth        $10
define Dev.Slow         $14                // $2000 for low speed
define Dev.Ldd          $18                // its driver
define Dev.Private      $1c
define Dev.Zero         $20                // pipe to endpoint 0
define Dev.Facts        $24                // its descriptors, one behind the other
define Dev.FactsEnd     $28
define Dev.Reports      $2c                // report descriptors: number, length, contents
define Dev.ReportsEnd   $30
define Dev.Ports        $34                // a hub: number of ports
define Dev.Change       $38                // pipe that says which ports changed
define Dev.News         $3c                // 1 = look at all ports, 2 = something changed
define Dev.Failed       $40                // times the question for changes went wrong
define Dev.Bits         $44
define DevSize          76

// What a driver registers
define Ldd.LddNext      $00
define Ldd.LddPrev      $04
define Ldd.LddName      $08
define Ldd.Probe        $0c
define Ldd.Connect      $10
define Ldd.Disconnect   $14
define Ldd.LddSpare     $18
define Ldd.LddGp        $2c
define LddSize          48

define Devices.Count    16
define Pipes.Count      48
define Tds.Count        160
define Reqs.Count       96
define Drivers.Count    16
define Memory.Size      $4700

define My.Hcca          $00                // 256 bytes for the controller: list heads for 32 frames, frame number, what is done
define My.Tree          $04                // 63 endpoint descriptors without a pipe: 32 for each 32nd frame, 16 for
                                           // each 16th, ... 1
define My.Lists         $08                // two more: where the lists of control and bulk pipes start
define My.Pipes         $0c
define My.Tds           $10
define My.Reqs          $14
define My.Owners        $18                // the transfer of each transfer descriptor
define My.Work          $1c                // 4 KB to look at new devices
define My.FreeTds       $20
define My.FreeReqs      $24
define My.DoneFirst     $28                // what the controller has given back
define My.DoneLast      $2c
define My.Events        $30                // for the port thread: 1 ports, 2 hubs, 4 drivers
define My.DoneEvent     $34                // for the other
define My.AskEvent      $38                // 1 = the answer is there, 2 = it took too long
define My.AskResult     $3c
define My.AskCount      $40
define My.PortThread    $44
define My.DoneThread    $48
define My.CloseLock     $4c
define My.Turn          $50
define My.Generation    $54
define My.Loader        $58
define My.LoaderNew     $5c
define My.Clock         $60
define My.Setup1        $68
define My.Bits1         $70
define My.Loads         $74
define My.Answer        $78
define My.Drivers       $94
define My.DriverNew     $d4
define My.Devices       $e4                // Devices.Count * DevSize


//==============================================================================
// Start
//==============================================================================

//------------------------------------------------------------------------------
fnc Start(void) \s0
{
    setreg s0, :My
    setreg a0, :Library                     // there is one already: leave
    jal :QueryLibrary
    nop

    bne v0, zero, :Start.end
    addiu v0, zero, 1

    jal :StartHost
    nop

    beq v0, zero, :Start.end
    addiu v0, zero, 1

    setreg a0, :Library
    jal :RegisterLibrary
    nop

    setreg a0, :LockParam
    jal :CreateSema
    nop

    setreg a0, :EventParam
    jal :CreateEvent
    sw v0, :My.CloseLock(s0)

    setreg a0, :EventParam
    jal :CreateEvent
    sw v0, :My.Events(s0)

    setreg a0, :EventParam
    jal :CreateEvent
    sw v0, :My.DoneEvent(s0)

    setreg a0, :PortThreadParam
    jal :CreateThread
    sw v0, :My.AskEvent(s0)

    setreg a0, :DoneThreadParam
    jal :CreateThread
    sw v0, :My.PortThread(s0)

    sw v0, :My.DoneThread(s0)
    lw a0, :My.DoneThread(s0)
    jal :StartThread
    addiu a1, zero, 0

    lw a0, :My.PortThread(s0)
    jal :StartThread
    addiu a1, zero, 0

    addiu a0, zero, 22
    addiu a1, zero, 1
    setreg a2, :OnInterrupt
    jal :RegisterIntrHandler
    addiu a3, zero, 0

    jal :EnableIntr
    addiu a0, zero, 22

    setreg v0, $bf801600
    setreg v1, $80000052                    // on: done, controller error, ports
    sw v1, :Hc.IntrOn(v0)
    addu v0, zero, zero

    Start.end:
        nop
}

LockParam:
    hexcode 0
    hexcode 0
    hexcode 1
    hexcode 1

EventParam:
    hexcode 2
    hexcode 0
    hexcode 0

PortThreadParam:
    hexcode $2000000
    hexcode 0
    hexcode :PortMain
    hexcode $1000
    hexcode $1e

DoneThreadParam:
    hexcode $2000000
    hexcode 0
    hexcode :DoneMain
    hexcode $1000
    hexcode $24

Library:
    hexcode $41c00000
    hexcode 0
    hexcode $102
    hexcode $64627375                       // "usbd"
    hexcode 0
    hexcode :Nothing                        // 0
    hexcode :Nothing                        // 1
    hexcode :Nothing                        // 2
    hexcode :Nothing                        // 3
    hexcode :RegisterLdd                    // 4
    hexcode :UnregisterLdd                  // 5
    hexcode :ScanDescriptor                 // 6
    hexcode :SetPrivate                     // 7
    hexcode :GetPrivate                     // 8
    hexcode :OpenPipe                       // 9
    hexcode :ClosePipe                      // 10
    hexcode :TransferPipe                   // 11
    hexcode :OpenPipe                       // 12 the same: buffers need no alignment here
    hexcode :GetLocation                    // 13
    hexcode :RegisterLoader                 // 14
    hexcode :UnregisterLoader               // 15
    hexcode :SetPriorities                  // 16
    hexcode :GetReport                      // 17
    hexcode :ManyPackets                    // 18
    hexcode 0


//------------------------------------------------------------------------------
Nothing:
    jr ra
    addu v0, zero, zero


//==============================================================================
// The controller
//==============================================================================

//------------------------------------------------------------------------------
// Resets it and builds the lists. 0 if there is none or no memory
//------------------------------------------------------------------------------
fnc StartHost(void) \s0,s1,s2,s3,s4,s5
{
    // s1 = n, s2 = t, s3 = m, s4 = hc
    setreg s0, :My
    setreg s4, $bf801600
    lw v0, :Hc.Revision(s4)
    andi v1, v0, 255
    addiu v0, zero, 16
    bne v1, v0, :StartHost.end
    addu v0, zero, zero

    lui v0, $8000
    sw v0, :Hc.IntrOff(s4)
    addiu v0, zero, 1                       // takes 10 microseconds
    sw v0, :Hc.Command(s4)
    addiu s1, zero, $2710

    StartHost.loop:
        lw v0, :Hc.Command(s4)
        andi v0, v0, 1
        beq v0, zero, :StartHost.done
        addiu s1, s1, -1

        bne s1, zero, :StartHost.loop
        addu v0, zero, zero

    beq zero, zero, :StartHost.end
    nop

    StartHost.done:
        addiu a0, zero, 1                   // starts at a multiple of 256
        addiu a1, zero, :Memory.Size
        jal :AllocMemory
        addiu a2, zero, 0

        addu s3, v0, zero
        beq s3, zero, :StartHost.end
        addu v0, zero, zero

        addu a0, s3, zero
        addiu a1, zero, 0
        jal :MemSet
        addiu a2, zero, :Memory.Size

        sw s3, :My.Hcca(s0)
        addiu v0, s3, $100
        sw v0, :My.Tree(s0)
        addiu v0, s3, $4f0
        sw v0, :My.Lists(s0)
        addiu v0, s3, $510
        sw v0, :My.Pipes(s0)
        addiu v0, s3, $e10
        sw v0, :My.Reqs(s0)
        addiu v0, s3, $2010
        sw v0, :My.Owners(s0)
        addiu v0, s3, $2300
        sw v0, :My.Tds(s0)
        addiu v0, s3, $3700
        sw v0, :My.Work(s0)

        // each descriptor of the tree leads to the one that stands for twice as many frames
        addiu s1, zero, 1

    StartHost.loop2:
        sltiu v0, s1, 63
        beq v0, zero, :StartHost.done2
        nop

        lw v1, :My.Tree(s0)
        sll v0, s1, 4
        addu s2, v1, v0
        addiu v0, zero, $4000
        sw v0, $0(s2)
        lw s5, :My.Tree(s0)
        jal :TreeAbove
        addu a0, s1, zero

        sll v0, v0, 4
        addu v0, s5, v0
        sw v0, $c(s2)
        beq zero, zero, :StartHost.loop2
        addiu s1, s1, 1

    StartHost.done2:
        lw v1, :My.Tree(s0)
        addiu v0, zero, $4000
        sw v0, $0(v1)
        lw v1, :My.Lists(s0)
        addiu v0, zero, $4000
        sw v0, $0(v1)
        lw v1, :My.Lists(s0)
        addiu v0, zero, $4000
        sw v0, $10(v1)
        addiu s1, zero, 0

    StartHost.loop3:
        sltiu v0, s1, 32
        beq v0, zero, :StartHost.done3
        sll v0, s1, 2

        addu t0, s3, v0
        lw v1, :My.Tree(s0)
        addiu v0, s1, 31
        sll v0, v0, 4
        addu v0, v1, v0
        sw v0, $0(t0)
        beq zero, zero, :StartHost.loop3
        addiu s1, s1, 1

    StartHost.done3:
        addiu s1, zero, 0

    StartHost.loop4:
        sltiu v0, s1, :Tds.Count
        beq v0, zero, :StartHost.done4
        nop

        lw v1, :My.Tds(s0)
        sll v0, s1, 5
        addu v0, v1, v0
        lw v1, :My.FreeTds(s0)
        sw v1, :Td.TdNext(v0)
        sw v0, :My.FreeTds(s0)
        beq zero, zero, :StartHost.loop4
        addiu s1, s1, 1

    StartHost.done4:
        addiu s1, zero, 0

    StartHost.loop5:
        sltiu v0, s1, :Reqs.Count
        beq v0, zero, :StartHost.done5
        nop

        lw t0, :My.Reqs(s0)
        sll v1, s1, 5
        sll v0, s1, 4
        addu v0, v1, v0
        addu v0, t0, v0
        lw v1, :My.FreeReqs(s0)
        sw v1, :Req.Follow(v0)
        sw v0, :My.FreeReqs(s0)
        beq zero, zero, :StartHost.loop5
        addiu s1, s1, 1

    StartHost.done5:
        lui t0, $bf80                       // the bus lets it reach memory
        lui v0, $bf80
        lw v1, $1570(v0)
        lui v0, $800
        or v0, v1, v0
        sw v0, $1570(t0)
        lui v1, $bf80
        addiu v0, zero, 1
        sw v0, $1680(v1)
        sw zero, :Hc.Control(s4)            // resets the bus: at least 50 ms
        sw s3, :Hc.Area(s4)
        lw v0, :My.Lists(s0)
        sw v0, :Hc.ControlHead(s4)
        lw v0, :My.Lists(s0)
        addiu v0, v0, 16
        sw v0, :Hc.BulkHead(s4)
        setreg v0, $27782edf
        sw v0, :Hc.Interval(s4)
        addiu v0, zero, $2a2f
        sw v0, :Hc.Periodic(s4)
        lui v0, $1                          // power for the ports
        sw v0, :Hc.RootStatus(s4)
        addiu v0, zero, 1

    StartHost.end:
        nop
}


//------------------------------------------------------------------------------
// Place above n in the tree: level L has its descriptors from 2^L - 1 on
//------------------------------------------------------------------------------
TreeAbove:
    addiu v0, zero, 1

    TreeAbove.loop:
        sll v1, v0, 1
        addiu v1, v1, -1
        sltu v1, a0, v1
        bne v1, zero, :TreeAbove.done
        nop

        beq zero, zero, :TreeAbove.loop
        sll v0, v0, 1

    TreeAbove.done:
        subu v1, a0, v0
        addiu t0, v1, 1
        srl v1, v0, 1
        addiu v1, v1, -1
        and v1, t0, v1
        srl v0, v0, 1
        addu v0, v1, v0
        jr ra
        addiu v0, v0, -1


//------------------------------------------------------------------------------
// Interrupt 22
//------------------------------------------------------------------------------
fnc OnInterrupt(void) \s0,s1,s2
{
    // s1 = hc, s2 = s
    setreg s0, :My
    setreg s1, $bf801600
    lw s2, :Hc.Status(s1)
    andi v0, s2, 2
    beq v0, zero, :OnInterrupt.skip
    nop

    lw v1, :My.Hcca(s0)
    lw t0, $84(v1)                          // the last one first; turn them around
    addiu v0, zero, -16
    and v0, t0, v0
    sw zero, $84(v1)
    addiu v1, zero, 2
    sw v1, :Hc.Status(s1)
    addiu v1, zero, 0
    addu t0, v0, zero

    OnInterrupt.loop:
        beq v0, zero, :OnInterrupt.done
        nop

        lw t2, :Td.TdNext(v0)
        addiu t1, zero, -16
        and t1, t2, t1
        sw v1, :Td.TdNext(v0)
        addu v1, v0, zero
        beq zero, zero, :OnInterrupt.loop
        addu v0, t1, zero

    OnInterrupt.done:
        beq v1, zero, :OnInterrupt.skip
        nop

        lw v0, :My.DoneFirst(s0)
        bne v0, zero, :OnInterrupt.skip3
        nop

        beq zero, zero, :OnInterrupt.join
        sw v1, :My.DoneFirst(s0)

    OnInterrupt.skip3:
        lw v0, :My.DoneLast(s0)
        sw v1, $8(v0)

    OnInterrupt.join:
        sw t0, :My.DoneLast(s0)
        lw a0, :My.DoneEvent(s0)
        jal :iSetEvent
        addiu a1, zero, 1

    OnInterrupt.skip:
        andi v0, s2, 64
        beq v0, zero, :OnInterrupt.skip4
        addiu v0, zero, 64

        sw v0, :Hc.Status(s1)
        lw a0, :My.Events(s0)
        jal :iSetEvent
        addiu a1, zero, 1

    OnInterrupt.skip4:
        andi v0, s2, 61
        sw v0, :Hc.Status(s1)
        lui v0, $8000                       // off and on: what came meanwhile interrupts again
        sw v0, :Hc.IntrOff(s1)
        lui v0, $8000
        sw v0, :Hc.IntrOn(s1)
        addiu v0, zero, 1
}


//------------------------------------------------------------------------------
// Stops the lists of control and bulk pipes until the controller has left them, so that a pipe can be taken away
//------------------------------------------------------------------------------
fnc StopLists(void) \s0,s1,s2
{
    // s0 = n, s1 = hc, s2 = from
    setreg v0, :My
    jal :WaitSema
    lw a0, :My.CloseLock(v0)

    setreg s1, $bf801600
    lw v1, :Hc.Control(s1)
    addiu v0, zero, -49
    and v0, v1, v0
    sw v0, :Hc.Control(s1)
    lw s2, :Hc.Frame(s1)
    addiu s0, zero, 0

    StopLists.loop:
        jal :DelayThread
        addiu a0, zero, $3e8

        addiu s0, s0, 1
        addiu v0, zero, 20
        beq s0, v0, :StopLists.end
        nop

        lw v0, :Hc.Frame(s1)
        subu v0, v0, s2
        andi v0, v0, $ffff
        sltiu v0, v0, 2
        bne v0, zero, :StopLists.loop
        nop

    StopLists.end:
        nop
}


//------------------------------------------------------------------------------
fnc StartLists(void)
{
    setreg v1, :My
    setreg v0, $bf801600
    sw zero, :Hc.ControlNow(v0)
    sw zero, :Hc.BulkNow(v0)
    lw t0, :Hc.Control(v0)
    ori t0, t0, 48
    sw t0, :Hc.Control(v0)
    addiu t0, zero, 6
    sw t0, :Hc.Command(v0)
    jal :SignalSema
    lw a0, :My.CloseLock(v1)
}


//==============================================================================
// Pipes
//==============================================================================

//------------------------------------------------------------------------------
// The pipe of a number, or 0
//------------------------------------------------------------------------------
GetPipe:
    setreg v1, :My
    andi v0, a0, 255
    addiu v0, v0, -1
    sltiu t0, v0, :Pipes.Count
    bne t0, zero, :GetPipe.skip
    nop

    jr ra
    addu v0, zero, zero

    GetPipe.skip:
        lw t0, :My.Pipes(v1)
        sll v1, v0, 5
        sll v0, v0, 4
        addu v0, v1, v0
        addu v0, t0, v0
        lw v1, :Pipe.Id(v0)
        bne v1, a0, :GetPipe.skip3
        nop

        lw v1, :Pipe.Owner(v0)
        bne v1, zero, :GetPipe.skip2
        nop

    GetPipe.skip3:
        jr ra
        addu v0, zero, zero

    GetPipe.skip2:
        jr ra
        nop


//------------------------------------------------------------------------------
// The device of a number, or 0
//------------------------------------------------------------------------------
GetDevice:
    setreg v0, :My
    addiu a0, a0, -1
    sltiu v1, a0, :Devices.Count
    bne v1, zero, :GetDevice.skip
    nop

    jr ra
    addu v0, zero, zero

    GetDevice.skip:
        addiu v0, v0, :My.Devices
        addiu v1, zero, :DevSize
        multu a0, v1
        mflo v1
        addu v0, v0, v1
        lw v1, :Dev.State(v0)
        bne v1, zero, :GetDevice.skip2
        nop

        jr ra
        addu v0, zero, zero

    GetDevice.skip2:
        jr ra
        nop


//------------------------------------------------------------------------------
fnc NewTd(EE a0) \s0
{
    // s0 = td
    setreg v0, :My
    lw s0, :My.FreeTds(v0)
    beq s0, zero, :NewTd.skip
    addu a1, a0, zero

    lw v1, :Td.TdNext(s0)
    sw v1, :My.FreeTds(v0)
    jal :SetOwner
    addu a0, s0, zero

    NewTd.skip:
        addu v0, s0, zero
}


//------------------------------------------------------------------------------
fnc DropTd(EE a0) \s0,s1
{
    // s1 = td
    addu s1, a0, zero
    setreg s0, :My
    addu a0, s1, zero
    jal :SetOwner
    addiu a1, zero, 0

    lw v0, :My.FreeTds(s0)
    sw v0, :Td.TdNext(s1)
    sw s1, :My.FreeTds(s0)
}


//------------------------------------------------------------------------------
SetOwner:
    setreg v0, :My
    lw v1, :My.Owners(v0)
    lw v0, :My.Tds(v0)
    subu v0, a0, v0
    srl v0, v0, 3
    addu v0, v1, v0
    jr ra
    sw a1, $0(v0)


//------------------------------------------------------------------------------
// A pipe to an endpoint: 0 if there is no room
//------------------------------------------------------------------------------
fnc NewPipe(EE a0, EE a1, EE a2, EE a3) \s0,s1,s2,s3,s4,s5,s6,s7,fp
{
    // s1 = p, s2 = n, s3 = interval, s4 = kind, s5 = td, s6 = flags, s7 = s, fp = d
    addu fp, a0, zero
    addu s6, a1, zero
    addu s4, a2, zero
    setreg s0, :My
    jal :Hold
    addu s3, a3, zero

    addu s7, v0, zero
    lw s1, :My.Pipes(s0)
    addiu s2, zero, 1
    addiu s5, zero, 0

    NewPipe.loop:
        lw v0, :Pipe.Owner(s1)
        beq v0, zero, :NewPipe.done
        sltiu v0, s2, 49

        beq v0, zero, :NewPipe.done
        nop

        addiu s1, s1, :PipeSize
        beq zero, zero, :NewPipe.loop
        addiu s2, s2, 1

    NewPipe.done:
        sltiu v0, s2, 49
        beq v0, zero, :NewPipe.skip
        addiu a0, zero, 0

        jal :NewTd
        nop

        addu s5, v0, zero

    NewPipe.skip:
        bne s5, zero, :NewPipe.skip2
        addu a0, s7, zero

        jal :Release
        nop

        beq zero, zero, :NewPipe.end
        addu v0, zero, zero

    NewPipe.skip2:
        lw v0, :My.Generation(s0)
        addiu v1, v0, $100
        setreg v0, $007fff00
        and v0, v1, v0
        sw v0, :My.Generation(s0)
        addu a0, s1, zero
        addiu a1, zero, 0
        jal :MemSet
        addiu a2, zero, :PipeSize

        lw v0, :My.Generation(s0)
        addu v0, v0, s2
        sw v0, :Pipe.Id(s1)
        sw fp, :Pipe.Owner(s1)
        sw s4, :Pipe.Kind(s1)
        sw s5, :Pipe.Tail(s1)
        addiu v0, zero, 1
        bne s4, v0, :NewPipe.skip3
        sw s5, :Pipe.Head(s1)

        ori s6, s6, $8000

    NewPipe.skip3:
        lw v0, :Dev.Slow(fp)
        or v0, s6, v0
        sw v0, :Pipe.Flags(s1)
        addiu v1, zero, 2
        bne s4, v1, :NewPipe.skip4
        lw v0, :My.Lists(s0)

        lw v0, :My.Lists(s0)
        addiu v0, v0, 16

    NewPipe.skip4:
        addiu v1, zero, 1
        bne s4, v1, :NewPipe.skip5
        nop

        lw v0, :My.Tree(s0)

    NewPipe.skip5:
        addiu v1, zero, 3
        bne s4, v1, :NewPipe.skip6
        nop

        addiu v0, zero, 1

    NewPipe.loop2:
        sltiu v1, v0, 32
        beq v1, zero, :NewPipe.done2
        sll v1, v0, 1

        sltu v1, s3, v1
        bne v1, zero, :NewPipe.done2
        nop

        beq zero, zero, :NewPipe.loop2
        sll v0, v0, 1

    NewPipe.done2:
        lw v1, :My.Turn(s0)
        addiu v1, v1, 1
        sw v1, :My.Turn(s0)
        lw t1, :My.Tree(s0)
        addiu t0, v0, -1
        lw v1, :My.Turn(s0)
        addiu v0, v0, -1
        and v0, v1, v0
        addu v0, t0, v0
        sll v0, v0, 4
        addu v0, t1, v0

    NewPipe.skip6:
        addiu t0, zero, 1                   // behind all others
        bne s4, t0, :NewPipe.skip7
        lw v1, $c(v0)

    NewPipe.loop3:
        lw v1, $c(v0)
        beq v1, zero, :NewPipe.done3
        nop

        beq zero, zero, :NewPipe.loop3
        lw v0, $c(v0)

    NewPipe.done3:
        addiu v1, zero, 0

    NewPipe.skip7:
        sw v1, :Pipe.Next(s1)
        beq v1, zero, :NewPipe.skip8
        sw v0, :Pipe.Prev(s1)

        lw t0, :My.Tree(s0)
        sltu t0, v1, t0
        bne t0, zero, :NewPipe.skip9
        nop

        lw t0, :My.Lists(s0)
        sltu t0, v1, t0
        bne t0, zero, :NewPipe.skip8
        nop

    NewPipe.skip9:
        sw s1, :Pipe.Prev(v1)

    NewPipe.skip8:
        sw s1, $c(v0)
        jal :Release
        addu a0, s7, zero

        addu v0, s1, zero

    NewPipe.end:
        nop
}


//------------------------------------------------------------------------------
// Takes all transfers of a pipe away, without telling who waits. The controller must have left it.
//------------------------------------------------------------------------------
fnc EmptyPipe(EE a0)
{
    setreg t1, :My
    lw v0, :Pipe.First(a0)

    EmptyPipe.loop:
        beq v0, zero, :EmptyPipe.done
        nop

        lw v1, :Req.Follow(v0)
        addiu t0, zero, 0

    EmptyPipe.loop2:
        sltiu t2, t0, :Tds.Count
        beq t2, zero, :EmptyPipe.done2
        nop

        lw t3, :My.Owners(t1)
        sll t2, t0, 2
        addu t2, t3, t2
        lw t2, $0(t2)
        bne t2, v0, :EmptyPipe.skip
        nop

        lw t3, :My.Owners(t1)
        sll t2, t0, 2
        addu t2, t3, t2
        sw zero, $0(t2)

    EmptyPipe.skip:
        beq zero, zero, :EmptyPipe.loop2
        addiu t0, t0, 1

    EmptyPipe.done2:
        lw t0, :My.FreeReqs(t1)
        sw t0, :Req.Follow(v0)
        sw v0, :My.FreeReqs(t1)
        beq zero, zero, :EmptyPipe.loop
        addu v0, v1, zero

    EmptyPipe.done:
        sw zero, :Pipe.First(a0)
        jal :DropTds
        sw zero, :Pipe.Last(a0)
}


//------------------------------------------------------------------------------
// The list of a pipe that stands still becomes empty, its error and toggle go away
//------------------------------------------------------------------------------
fnc DropTds(EE a0) \s0,s1
{
    // s0 = n, s1 = p
    addu s1, a0, zero
    lw v1, :Pipe.Head(s1)
    addiu v0, zero, -16
    and a0, v1, v0

    DropTds.loop:
        lw v0, :Pipe.Tail(s1)
        beq a0, v0, :DropTds.done
        nop

        jal :DropTd
        lw s0, :Td.TdNext(a0)

        beq zero, zero, :DropTds.loop
        addu a0, s0, zero

    DropTds.done:
        sw a0, :Pipe.Head(s1)
}


//------------------------------------------------------------------------------
// Empties the pipes of a device and closes them. which: 0 all, or only this pipe. keep: 1 = they stay open
//------------------------------------------------------------------------------
fnc ClosePipes(EE a0, EE a1, EE a2) \s0,s1,s2,s3,s4,s5,s6
{
    // s1 = p, s2 = which, s3 = keep, s4 = end, s5 = d, s6 = s
    addu s5, a0, zero
    addu s2, a1, zero
    setreg s0, :My
    jal :Hold
    addu s3, a2, zero

    addu s6, v0, zero
    lw s1, :My.Pipes(s0)
    addiu s4, s1, $900

    ClosePipes.loop:
        sltu v0, s1, s4
        beq v0, zero, :ClosePipes.done
        nop

        lw v0, :Pipe.Owner(s1)
        bne v0, s5, :ClosePipes.skip
        nop

        beq s2, zero, :ClosePipes.skip2
        nop

        bne s2, s1, :ClosePipes.skip
        nop

    ClosePipes.skip2:
        lw v0, :Pipe.Flags(s1)
        ori v0, v0, $4000
        bne s3, zero, :ClosePipes.skip
        sw v0, :Pipe.Flags(s1)

        lw v1, :Pipe.Prev(s1)
        lw v0, :Pipe.Next(s1)
        sw v0, $c(v1)
        lw v0, :Pipe.Next(s1)
        beq v0, zero, :ClosePipes.skip
        nop

        lw v1, :My.Tree(s0)
        sltu v1, v0, v1
        bne v1, zero, :ClosePipes.skip5
        nop

        lw v1, :My.Lists(s0)
        sltu v1, v0, v1
        bne v1, zero, :ClosePipes.skip
        nop

    ClosePipes.skip5:
        lw v1, :Pipe.Prev(s1)
        sw v1, :Pipe.Prev(v0)

    ClosePipes.skip:
        beq zero, zero, :ClosePipes.loop
        addiu s1, s1, :PipeSize

    ClosePipes.done:
        jal :Release
        addu a0, s6, zero

        jal :StopLists
        nop

        jal :Hold
        nop

        addu s6, v0, zero
        lw s1, :My.Pipes(s0)

    ClosePipes.loop2:
        sltu v0, s1, s4
        beq v0, zero, :ClosePipes.done2
        nop

        lw v0, :Pipe.Owner(s1)
        bne v0, s5, :ClosePipes.skip6
        nop

        beq s2, zero, :ClosePipes.skip7
        nop

        bne s2, s1, :ClosePipes.skip6
        nop

    ClosePipes.skip7:
        jal :EmptyPipe
        addu a0, s1, zero

        beq s3, zero, :ClosePipes.skip8
        nop

        lw v1, :Pipe.Flags(s1)
        addiu v0, zero, -16385
        and v0, v1, v0
        beq zero, zero, :ClosePipes.skip6
        sw v0, :Pipe.Flags(s1)

    ClosePipes.skip8:
        jal :DropTd
        lw a0, :Pipe.Tail(s1)

        sw zero, :Pipe.Owner(s1)
        sw zero, :Pipe.Id(s1)

    ClosePipes.skip6:
        beq zero, zero, :ClosePipes.loop2
        addiu s1, s1, :PipeSize

    ClosePipes.done2:
        jal :Release
        addu a0, s6, zero

        jal :StartLists
        nop
}


//==============================================================================
// Transfers
//==============================================================================

//------------------------------------------------------------------------------
// TransferPipe(pipe, data, size, option, function, argument). Option: the request of a control pipe, or how many
// frames an isochronous one leaves out
//------------------------------------------------------------------------------
fnc TransferPipe(EE a0, EE a1, EE a2, EE a3) \s0,s1,s2,s3,s4,s5,s6,s7,fp
{
    // s0 = id/q, s1 = p, s2 = size, s3 = data, s4 = s, s5 = option/out, s6 = kind,
    // s7 = gp, fp = arg
    addiu sp, sp, -32
    addu s0, a0, zero
    addu s3, a1, zero
    addu s2, a2, zero
    addu s5, a3, zero
    lw v0, $68(sp)
    sw v0, $18(sp)
    jal :CallerGp
    lw fp, $6c(sp)

    jal :Hold
    addu s7, v0, zero

    addu s4, v0, zero
    jal :GetPipe
    addu a0, s0, zero

    addu s1, v0, zero
    bne s1, zero, :TransferPipe.skip
    addu a0, s4, zero

    jal :Release
    nop

    beq zero, zero, :TransferPipe.end
    addiu v0, zero, :Error.Pipe

    TransferPipe.skip:
        addiu v1, zero, $2000
        andi v0, s3, $fff
        subu v0, v1, v0
        sltu v0, v0, s2
        bne v0, zero, :TransferPipe.skip3
        lw s6, :Pipe.Kind(s1)

        addiu v0, zero, 1
        bne s6, v0, :TransferPipe.skip2
        nop

        lw v0, :Pipe.Flags(s1)
        srl v0, v0, 16
        andi v0, v0, $7ff
        sltu v0, v0, s2
        beq v0, zero, :TransferPipe.skip2
        nop

    TransferPipe.skip3:
        jal :Release
        addu a0, s4, zero

        beq zero, zero, :TransferPipe.end
        addiu v0, zero, :Error.Length

    TransferPipe.skip2:
        addu a0, s1, zero
        lw a1, $18(sp)
        addu a2, fp, zero
        jal :NewReq
        addu a3, s7, zero

        addu s0, v0, zero
        bne s0, zero, :TransferPipe.skip4
        addu a0, s4, zero

        jal :Release
        nop

        beq zero, zero, :TransferPipe.end
        addiu v0, zero, :Error.Space

    TransferPipe.skip4:
        setreg v0, $1fffffff
        and s3, s3, v0
        sw s2, :Req.Size(s0)
        bne s6, zero, :TransferPipe.skip5
        sw s3, :Req.Buffer(s0)

        jal :Load
        addu a0, s5, zero

        sw v0, :Req.Setup(s0)
        jal :Load
        addiu a0, s5, 4

        sw v0, $28(s0)
        lbu v0, :Req.Setup(s0)
        andi v0, v0, 128
        sltiu s5, v0, 1
        addiu v0, zero, 8
        sw v0, $10(sp)
        addu a0, s1, zero
        addu a1, s0, zero
        lui a2, $f220
        jal :AddTd
        addiu a3, s0, :Req.Setup

        beq s2, zero, :TransferPipe.skip6
        nop

        beq s5, zero, :TransferPipe.skip7
        nop

        sw s2, $10(sp)
        addu a0, s1, zero
        addu a1, s0, zero
        lui a2, $f328
        jal :AddTd
        addu a3, s3, zero

        beq zero, zero, :TransferPipe.skip6
        nop

    TransferPipe.skip7:
        sw s2, $10(sp)
        addu a0, s1, zero
        addu a1, s0, zero
        lui a2, $f334
        jal :AddTd
        addu a3, s3, zero

    TransferPipe.skip6:
        bne s5, zero, :TransferPipe.skip9
        nop

        bne s2, zero, :TransferPipe.skip8
        nop

    TransferPipe.skip9:
        sw zero, $10(sp)
        addu a0, s1, zero
        addu a1, s0, zero
        lui a2, $f310
        jal :AddTd
        addiu a3, zero, 0

        beq zero, zero, :TransferPipe.join3
        nop

    TransferPipe.skip8:
        sw zero, $10(sp)
        addu a0, s1, zero
        addu a1, s0, zero
        lui a2, $f308
        jal :AddTd
        addiu a3, zero, 0

        beq zero, zero, :TransferPipe.join3
        nop

    TransferPipe.skip5:
        addiu v0, zero, 1
        bne s6, v0, :TransferPipe.skip10
        nop

        sw s3, $10(sp)
        sw s2, $14(sp)
        addu a0, s1, zero
        addu a1, s0, zero
        addu a2, s5, zero
        jal :Packets
        addiu a3, zero, 1

        beq zero, zero, :TransferPipe.join3
        nop

    TransferPipe.skip10:
        sw s2, $10(sp)
        addu a0, s1, zero
        addu a1, s0, zero
        lui a2, $f004
        jal :AddTd
        addu a3, s3, zero

    TransferPipe.join3:
        jal :Begin
        addu a0, s1, zero

        jal :Release
        addu a0, s4, zero

        addu v0, zero, zero

    TransferPipe.end:
        addiu sp, sp, 32
}


//------------------------------------------------------------------------------
// Tells the controller that a list has something
//------------------------------------------------------------------------------
Begin:
    setreg v0, $bf801600
    lw v1, :Pipe.Kind(a0)
    bne v1, zero, :Begin.skip
    addiu v1, zero, 2

    sw v1, :Hc.Command(v0)

    Begin.skip:
        lw t0, :Pipe.Kind(a0)
        addiu v1, zero, 2
        bne t0, v1, :Begin.end
        nop

        addiu v1, zero, 4
        jr ra
        sw v1, :Hc.Command(v0)

    Begin.end:
        jr ra
        nop


//------------------------------------------------------------------------------
// A transfer at the end of a pipe's list, if there is also room for its descriptors: 0 if not
//------------------------------------------------------------------------------
NewReq:
    setreg t1, :My
    lw v0, :My.FreeReqs(t1)
    beq v0, zero, :NewReq.skip2
    lw v1, :My.FreeTds(t1)

    bne v1, zero, :NewReq.skip
    nop

    NewReq.skip2:
        jr ra
        addu v0, zero, zero

    NewReq.skip:
        addiu t0, zero, 2

    NewReq.loop:
        beq t0, zero, :NewReq.done
        nop

        lw v1, :Td.TdNext(v1)
        bne v1, zero, :NewReq.skip3
        nop

        jr ra
        addu v0, zero, zero

    NewReq.skip3:
        beq zero, zero, :NewReq.loop
        addiu t0, t0, -1

    NewReq.done:
        lw v1, :Req.Follow(v0)
        sw v1, :My.FreeReqs(t1)
        sw zero, :Req.Follow(v0)
        sw a0, :Req.Line(v0)
        sw a1, :Req.Call(v0)
        sw a2, :Req.Arg(v0)
        sw a3, :Req.Gp(v0)
        sw zero, :Req.Many(v0)
        lw v1, :Pipe.First(a0)
        bne v1, zero, :NewReq.skip4
        nop

        beq zero, zero, :NewReq.join
        sw v0, :Pipe.First(a0)

    NewReq.skip4:
        lw v1, :Pipe.Last(a0)
        sw v0, $0(v1)

    NewReq.join:
        jr ra
        sw v0, :Pipe.Last(a0)


//------------------------------------------------------------------------------
// The empty descriptor at the end of the list gets the work, and a new empty one follows
//------------------------------------------------------------------------------
fnc AddTd(EE a0, EE a1, EE a2, EE a3) \s0,s1,s2,s3,s4,s5,s6
{
    // s0 = td, s1 = new, s2 = q, s3 = size, s4 = p, s5 = data, s6 = flags
    addu s4, a0, zero
    addu s2, a1, zero
    addu s6, a2, zero
    addu s5, a3, zero
    lw s3, $40(sp)
    jal :NewTd
    addu a0, s2, zero

    addu s1, v0, zero
    lw s0, :Pipe.Tail(s4)
    addu a0, s0, zero
    jal :SetOwner
    addu a1, s2, zero

    addu a0, s1, zero
    jal :SetOwner
    addiu a1, zero, 0

    bne s3, zero, :AddTd.skip
    sw s6, :Td.TdFlags(s0)

    sw zero, :Td.TdNow(s0)
    beq zero, zero, :AddTd.join
    sw zero, :Td.TdEnd(s0)

    AddTd.skip:
        sw s5, :Td.TdNow(s0)
        addu v0, s5, s3
        addiu v0, v0, -1
        sw v0, :Td.TdEnd(s0)

    AddTd.join:
        sw s1, :Td.TdNext(s0)
        sw s0, :Req.Final(s2)
        sw s1, :Pipe.Tail(s4)
}


//------------------------------------------------------------------------------
// Packets for frames one after the other, at most 8. sizes: address of 16 bit sizes, or the size itself if it is one packet
//------------------------------------------------------------------------------
fnc Packets(EE a0, EE a1, EE a2, EE a3) \s0,s1,s2,s3,s4,s5,s6,s7
{
    // s0 = sizes, s1 = td, s2 = q, s3 = data, s4 = count, s5 = now, s6 = p, s7 = new
    addu s6, a0, zero
    addu s2, a1, zero
    addu s4, a3, zero
    lw s3, $48(sp)
    lw s0, $4c(sp)
    setreg v0, $bf801600
    lw v1, :Hc.Frame(v0)
    addiu v1, v1, 1
    andi s5, v1, $ffff
    lw v1, :Pipe.Due(s6)
    subu v1, v1, s5
    andi t0, v1, $ffff
    ori v1, zero, $8000
    sltu v1, t0, v1
    beq v1, zero, :Packets.skip
    nop

    lw v1, :Pipe.Due(s6)
    beq v1, zero, :Packets.skip
    nop

    lw s5, :Pipe.Due(s6)

    Packets.skip:
        addu v1, s5, a2
        andi s5, v1, $ffff
        lw v1, :Hc.Frame(v0)
        subu v1, s5, v1
        andi v1, v1, $ffff
        sltiu v1, v1, 2
        beq v1, zero, :Packets.skip2
        nop

        lw v0, :Hc.Frame(v0)
        addiu v0, v0, 2
        andi s5, v0, $ffff

    Packets.skip2:
        addu v0, s5, s4
        andi v1, v0, $ffff
        lui v0, $1
        or v0, v1, v0
        sw v0, :Pipe.Due(s6)
        jal :NewTd
        addu a0, s2, zero

        addu s7, v0, zero
        lw s1, :Pipe.Tail(s6)
        addu a0, s1, zero
        jal :SetOwner
        addu a1, s2, zero

        addu a0, s7, zero
        jal :SetOwner
        addiu a1, zero, 0

        addiu v0, s4, -1
        sll v1, v0, 24
        lui v0, $f000
        or v0, v1, v0
        or v0, v0, s5
        sw v0, :Td.TdFlags(s1)
        addiu v0, zero, -4096
        and v0, s3, v0
        sw v0, :Td.TdNow(s1)
        addu t0, s3, zero
        addiu v1, zero, 0

    Packets.loop:
        sltu v0, v1, s4
        beq v0, zero, :Packets.done
        addu v0, s0, zero

        lw t1, :Req.Many(s2)
        beq t1, zero, :Packets.skip3
        nop

        sll v0, v1, 1
        addu v0, s0, v0
        lhu v0, $0(v0)
        andi v0, v0, $7ff

    Packets.skip3:
        addiu t2, s1, 16
        sll t1, v1, 1
        addu t3, t2, t1
        andi t1, t0, $fff
        ori t2, t1, $e000
        xor t1, t0, s3
        srl t1, t1, 12
        andi t1, t1, 1
        sll t1, t1, 12
        or t1, t2, t1
        sh t1, $0(t3)
        addu t0, t0, v0
        beq zero, zero, :Packets.loop
        addiu v1, v1, 1

    Packets.done:
        addiu v0, t0, -1
        sw v0, :Td.TdEnd(s1)
        sw s7, :Td.TdNext(s1)
        sw s1, :Req.Final(s2)
        sw s7, :Pipe.Tail(s6)
}


//------------------------------------------------------------------------------
// ManyPackets(pipe, request, function, argument): the request has data, frames to wait, count and up to 8 sizes
//------------------------------------------------------------------------------
fnc ManyPackets(EE a0, EE a1, EE a2, EE a3) \s0,s1,s2,s3,s4,s5,s6
{
    // s0 = r, s1 = s, s2 = id/p, s3 = data, s4 = gp, s5 = call, s6 = arg
    addiu sp, sp, -24
    addu s2, a0, zero
    addu s0, a1, zero
    addu s5, a2, zero
    jal :CallerGp
    addu s6, a3, zero

    jal :Hold
    addu s4, v0, zero

    addu s1, v0, zero
    jal :GetPipe
    addu a0, s2, zero

    addu s2, v0, zero
    beq s2, zero, :ManyPackets.skip2
    nop

    lw v1, :Pipe.Kind(s2)
    addiu v0, zero, 1
    beq v1, v0, :ManyPackets.skip
    nop

    ManyPackets.skip2:
        jal :Release
        addu a0, s1, zero

        beq zero, zero, :ManyPackets.end
        addiu v0, zero, :Error.Pipe

    ManyPackets.skip:
        lw t0, $8(s0)
        addiu v0, zero, 0
        addiu t1, t0, -1
        sltiu t1, t1, 8
        bne t1, zero, :ManyPackets.loop
        addiu v1, zero, 0

        jal :Release
        addu a0, s1, zero

        beq zero, zero, :ManyPackets.end
        addiu v0, zero, :Error.Length

    ManyPackets.loop:
        beq t0, zero, :ManyPackets.done
        addiu t0, t0, -1

        addiu t1, s0, 12
        sll t2, t0, 1
        addu t1, t1, t2
        lhu t1, $0(t1)
        andi t1, t1, $7ff
        sltu t2, v1, t1
        beq t2, zero, :ManyPackets.loop
        addu v0, v0, t1

        beq zero, zero, :ManyPackets.loop
        addu v1, t1, zero

    ManyPackets.done:
        lw t1, $0(s0)
        setreg t0, $1fffffff
        beq v0, zero, :ManyPackets.skip6
        and s3, t1, t0

        lw t0, :Pipe.Flags(s2)
        srl t0, t0, 16
        andi t0, t0, $7ff
        sltu v1, t0, v1
        bne v1, zero, :ManyPackets.skip6
        addiu t0, zero, $2000

        andi v1, s3, $fff
        subu v1, t0, v1
        sltu v0, v1, v0
        beq v0, zero, :ManyPackets.skip5
        nop

    ManyPackets.skip6:
        jal :Release
        addu a0, s1, zero

        beq zero, zero, :ManyPackets.end
        addiu v0, zero, :Error.Length

    ManyPackets.skip5:
        addu a0, s2, zero
        addu a1, s5, zero
        addu a2, s6, zero
        jal :NewReq
        addu a3, s4, zero

        bne v0, zero, :ManyPackets.skip7
        addu a0, s1, zero

        jal :Release
        nop

        beq zero, zero, :ManyPackets.end
        addiu v0, zero, :Error.Space

    ManyPackets.skip7:
        addiu v1, zero, 1
        sw v1, :Req.Many(v0)
        lw v1, $0(s0)
        sw v1, :Req.Buffer(v0)
        lw v1, $4(s0)
        sw v1, :Req.Setup(v0)
        lw v1, $8(s0)
        sw v1, $28(v0)
        addiu v1, s0, 12
        sw s3, $10(sp)
        sw v1, $14(sp)
        addu a0, s2, zero
        addu a1, v0, zero
        lw a2, $4(s0)
        jal :Packets
        lw a3, $8(s0)

        jal :Release
        addu a0, s1, zero

        addu v0, zero, zero

    ManyPackets.end:
        addiu sp, sp, 24
}


//------------------------------------------------------------------------------
// The thread for what is done
//------------------------------------------------------------------------------
fnc DoneMain(void) \s0
{
    setreg s0, :My

    DoneMain.loop:
        lw a0, :My.DoneEvent(s0)
        addiu a1, zero, 1
        addiu a2, zero, 17
        jal :WaitEvent
        addiu a3, s0, :My.Loads

    DoneMain.loop2:
        jal :Hold
        nop

        lw a0, :My.DoneFirst(s0)
        bne a0, zero, :DoneMain.skip
        nop

        jal :Release
        addu a0, v0, zero

        beq zero, zero, :DoneMain.loop
        nop

    DoneMain.skip:
        lw v1, :Td.TdNext(a0)
        sw v1, :My.DoneFirst(s0)
        jal :Finish
        addu a1, v0, zero

        beq zero, zero, :DoneMain.loop2
        nop
}


//------------------------------------------------------------------------------
// One descriptor is done. s: how interrupts were; they are off
//------------------------------------------------------------------------------
fnc Finish(EE a0, EE a1) \s0,s1,s2,s3,s4,s5,s6,s7,fp
{
    // s1 = q, s2 = call/td, s3 = others, s4 = s, s5 = gp/p, s6 = arg, s7 = count,
    // fp = result
    addiu sp, sp, -24
    addu s2, a0, zero
    setreg s0, :My
    lw v1, :My.Owners(s0)
    lw v0, :My.Tds(s0)
    subu v0, s2, v0
    srl v0, v0, 3
    addu v0, v1, v0
    lw s1, $0(v0)
    bne s1, zero, :Finish.skip              // its pipe was closed
    addu s4, a1, zero

    jal :DropTd
    addu a0, s2, zero

    jal :Release
    addu a0, s4, zero

    beq zero, zero, :Finish.end
    nop

    Finish.skip:
        lw s5, :Req.Line(s1)
        lw v0, :Td.TdFlags(s2)
        srl fp, v0, 28
        lw v1, :Pipe.Kind(s5)
        addiu v0, zero, 1
        bne v1, v0, :Finish.skip2
        addiu s3, zero, 0

        lw v1, :Req.Many(s1)
        bne v1, zero, :Finish.skip3
        lhu v0, :Td.TdPacket(s2)

        srl v1, v0, 8
        andi fp, v1, 240
        lw v1, :Pipe.Flags(s5)
        andi t0, v1, $1800
        addiu v1, zero, $1000
        bne t0, v1, :Finish.join2
        lw s7, :Req.Size(s1)

        beq zero, zero, :Finish.join2
        andi s7, v0, $7ff

    Finish.skip3:
        // a request like the one that was given, with what the controller says of each packet
        lw v0, :Req.Buffer(s1)
        sw v0, :My.Answer(s0)
        lw v0, :Req.Setup(s1)
        sw v0, $7c(s0)
        lw v0, $28(s1)
        sw v0, $80(s0)
        addiu a0, s0, 132
        addiu a1, s2, :Td.TdPacket
        jal :MemCopy
        addiu a2, zero, 16

        beq zero, zero, :Finish.join2
        addiu s7, s0, :My.Answer

    Finish.skip2:
        lw v0, :Pipe.Kind(s5)
        bne v0, zero, :Finish.skip6
        nop

        lw v0, :Req.Final(s1)
        beq s2, v0, :Finish.skip5
        nop

        lw v1, :Td.TdFlags(s2)
        lui v0, $18
        and v0, v1, v0
        beq v0, zero, :Finish.skip5
        nop

    Finish.skip6:
        lw s6, :Req.Size(s1)
        jal :Rest
        addu a0, s2, zero

        subu v0, s6, v0
        sw v0, :Req.Size(s1)

    Finish.skip5:
        beq fp, zero, :Finish.join2
        lw s7, :Req.Size(s1)

        addiu s7, zero, 0
        lw s3, :Req.Follow(s1)
        sw zero, :Req.Follow(s1)
        sw s1, :Pipe.Last(s5)
        jal :DropTds
        addu a0, s5, zero                   // the controller has stopped at the error

    Finish.join2:
        bne fp, zero, :Finish.skip8
        nop

        lw v0, :Req.Final(s1)
        beq s2, v0, :Finish.skip8
        addu a0, s2, zero

        jal :DropTd
        nop

        jal :Release
        addu a0, s4, zero

        beq zero, zero, :Finish.end
        nop

    Finish.skip8:
        jal :DropTd
        addu a0, s2, zero

        lw v0, :Req.Follow(s1)
        sw v0, :Pipe.First(s5)
        lw v0, :Pipe.First(s5)
        bne v0, zero, :Finish.skip9
        nop

        sw zero, :Pipe.Last(s5)

    Finish.skip9:
        lw s2, :Req.Call(s1)
        lw s6, :Req.Arg(s1)
        lw s5, :Req.Gp(s1)
        lw v0, :My.FreeReqs(s0)
        sw v0, :Req.Follow(s1)
        sw s1, :My.FreeReqs(s0)
        jal :Release
        addu a0, s4, zero

        beq s2, zero, :Finish.loop
        nop

        sw s5, $10(sp)
        addu a0, fp, zero
        addu a1, s7, zero
        addu a2, s6, zero
        jal :WithGp
        addu a3, s2, zero

    Finish.loop:
        beq s3, zero, :Finish.end
        nop

        jal :Hold
        nop

        addu s4, v0, zero
        addu s1, s3, zero
        lw s3, :Req.Follow(s1)
        lw s2, :Req.Call(s1)
        lw s6, :Req.Arg(s1)
        lw s5, :Req.Gp(s1)
        lw v0, :My.FreeReqs(s0)
        sw v0, :Req.Follow(s1)
        sw s1, :My.FreeReqs(s0)
        jal :Release
        addu a0, s4, zero

        beq s2, zero, :Finish.loop
        nop

        sw s5, $10(sp)
        addiu a0, zero, :Error.Aborted
        addiu a1, zero, 0
        addu a2, s6, zero
        jal :WithGp
        addu a3, s2, zero

        beq zero, zero, :Finish.loop
        nop

    Finish.end:
        addiu sp, sp, 24
}


//------------------------------------------------------------------------------
// Bytes that a descriptor did not get to
//------------------------------------------------------------------------------
Rest:
    lw v0, :Td.TdNow(a0)
    bne v0, zero, :Rest.skip
    lw v1, :Td.TdEnd(a0)

    jr ra
    addu v0, zero, zero

    Rest.skip:
        xor t0, v0, v1
        srl t0, t0, 12
        bne t0, zero, :Rest.skip2
        nop

        subu v0, v1, v0
        jr ra
        addiu v0, v0, 1

    Rest.skip2:
        addiu t0, zero, $1000
        andi v0, v0, $fff
        subu v0, t0, v0
        andi v1, v1, $fff
        addu v0, v0, v1
        jr ra
        addiu v0, v0, 1


//==============================================================================
// The other calls
//==============================================================================

//------------------------------------------------------------------------------
fnc RegisterLdd(EE a0) \s0,s1,s2,s3
{
    // s1 = free, s2 = l, s3 = s
    setreg s0, :My
    jal :Hold
    addu s2, a0, zero

    addu s3, v0, zero
    addiu v0, zero, 0
    addiu s1, zero, 0

    RegisterLdd.loop:
        sltiu v1, v0, :Drivers.Count
        beq v1, zero, :RegisterLdd.done
        addiu t0, s0, :My.Drivers

        sll v1, v0, 2
        addu v1, t0, v1
        lw v1, $0(v1)
        bne v1, s2, :RegisterLdd.skip
        addu a0, s3, zero

        jal :Release
        nop

        beq zero, zero, :RegisterLdd.end
        addiu v0, zero, :Error.Driver

    RegisterLdd.skip:
        addiu t0, s0, :My.Drivers
        sll v1, v0, 2
        addu v1, t0, v1
        lw v1, $0(v1)
        bne v1, zero, :RegisterLdd.skip2
        nop

        bne s1, zero, :RegisterLdd.skip2
        addiu t0, s0, :My.Drivers

        sll v1, v0, 2
        addu s1, t0, v1

    RegisterLdd.skip2:
        beq zero, zero, :RegisterLdd.loop
        addiu v0, v0, 1

    RegisterLdd.done:
        beq s1, zero, :RegisterLdd.skip4
        nop

        bne s2, zero, :RegisterLdd.skip3
        nop

    RegisterLdd.skip4:
        jal :Release
        addu a0, s3, zero

        beq zero, zero, :RegisterLdd.end
        addiu v0, zero, :Error.Driver

    RegisterLdd.skip3:
        jal :CallerGp
        nop

        sw v0, :Ldd.LddGp(s2)
        addiu v1, s0, :My.DriverNew
        addiu v0, s0, :My.Drivers
        subu v0, s1, v0
        srl v0, v0, 2
        addu v1, v1, v0
        addiu v0, zero, 1
        sb v0, $0(v1)
        sw s2, $0(s1)
        jal :Release
        addu a0, s3, zero

        lw a0, :My.Events(s0)
        jal :SetEvent
        addiu a1, zero, 4

        addu v0, zero, zero

    RegisterLdd.end:
        nop
}


//------------------------------------------------------------------------------
fnc UnregisterLdd(EE a0) \s0,s1,s2
{
    // s0 = n, s1 = d, s2 = l
    addu s2, a0, zero
    setreg v0, :My
    addiu s0, zero, 0

    UnregisterLdd.loop:
        sltiu v1, s0, :Drivers.Count
        beq v1, zero, :UnregisterLdd.done
        addiu t0, v0, :My.Drivers

        sll v1, s0, 2
        addu v1, t0, v1
        lw v1, $0(v1)
        beq v1, s2, :UnregisterLdd.done
        nop

        beq zero, zero, :UnregisterLdd.loop
        addiu s0, s0, 1

    UnregisterLdd.done:
        addiu v1, zero, :Drivers.Count
        beq s0, v1, :UnregisterLdd.skip2
        nop

        bne s2, zero, :UnregisterLdd.skip
        nop

    UnregisterLdd.skip2:
        beq zero, zero, :UnregisterLdd.end
        addiu v0, zero, :Error.Driver

    UnregisterLdd.skip:
        addiu v0, v0, :My.Drivers
        sll v1, s0, 2
        addu v0, v0, v1
        sw zero, $0(v0)
        addiu s0, zero, 1

    UnregisterLdd.loop2:
        sltiu v0, s0, 17
        beq v0, zero, :UnregisterLdd.done2
        addu a0, s0, zero

        jal :GetDevice
        nop

        addu s1, v0, zero
        beq s1, zero, :UnregisterLdd.skip3
        nop

        lw v0, :Dev.Ldd(s1)
        bne v0, s2, :UnregisterLdd.skip3
        nop

        sw zero, :Dev.Ldd(s1)
        addu a0, s1, zero
        addiu a1, zero, 0
        jal :ClosePipes
        addiu a2, zero, 0

        addu a0, s1, zero
        lw v0, :Dev.Facts(s1)
        jal :OpenZero
        lbu a1, $7(v0)

    UnregisterLdd.skip3:
        beq zero, zero, :UnregisterLdd.loop2
        addiu s0, s0, 1

    UnregisterLdd.done2:
        addu v0, zero, zero

    UnregisterLdd.end:
        nop
}


//------------------------------------------------------------------------------
fnc RegisterLoader(EE a0) \s0,s1
{
    // s1 = l
    setreg s0, :My
    lw v0, :My.Loader(s0)
    bne v0, zero, :RegisterLoader.skip2
    addu s1, a0, zero

    bne s1, zero, :RegisterLoader.skip
    nop

    RegisterLoader.skip2:
        beq zero, zero, :RegisterLoader.end
        addiu v0, zero, :Error.Driver

    RegisterLoader.skip:
        jal :CallerGp
        nop

        sw v0, :Ldd.LddGp(s1)
        sw s1, :My.Loader(s0)
        addiu v0, zero, 1
        sw v0, :My.LoaderNew(s0)
        lw a0, :My.Events(s0)
        jal :SetEvent
        addiu a1, zero, 4

        addu v0, zero, zero

    RegisterLoader.end:
        nop
}


//------------------------------------------------------------------------------
UnregisterLoader:
    setreg v0, :My
    sw zero, :My.Loader(v0)
    jr ra
    addu v0, zero, zero


//------------------------------------------------------------------------------
// ScanDescriptor(device, the one before or 0, type or 0 for any): the next one, or 0
//------------------------------------------------------------------------------
fnc ScanDescriptor(EE a0, EE a1, EE a2) \s0,s1
{
    // s0 = at, s1 = type
    addu s0, a1, zero
    jal :GetDevice
    addu s1, a2, zero

    beq v0, zero, :ScanDescriptor.skip2
    nop

    lw v1, :Dev.Facts(v0)
    bne v1, zero, :ScanDescriptor.skip
    nop

    ScanDescriptor.skip2:
        beq zero, zero, :ScanDescriptor.end
        addu v0, zero, zero

    ScanDescriptor.skip:
        bne s0, zero, :ScanDescriptor.skip3
        nop

        beq zero, zero, :ScanDescriptor.loop
        lw s0, :Dev.Facts(v0)

    ScanDescriptor.skip3:
        lw v1, :Dev.Facts(v0)
        sltu v1, s0, v1
        bne v1, zero, :ScanDescriptor.skip5
        nop

        lw v1, :Dev.FactsEnd(v0)
        sltu v1, s0, v1
        bne v1, zero, :ScanDescriptor.skip4
        nop

    ScanDescriptor.skip5:
        beq zero, zero, :ScanDescriptor.end
        addu v0, zero, zero

    ScanDescriptor.skip4:
        lbu v1, $0(s0)
        addu s0, s0, v1

    ScanDescriptor.loop:
        lw v1, :Dev.FactsEnd(v0)
        sltu v1, s0, v1
        beq v1, zero, :ScanDescriptor.done
        nop

        beq s1, zero, :ScanDescriptor.skip7
        nop

        lbu v1, $1(s0)
        bne v1, s1, :ScanDescriptor.skip6
        nop

    ScanDescriptor.skip7:
        beq zero, zero, :ScanDescriptor.end
        addu v0, s0, zero

    ScanDescriptor.skip6:
        lbu v1, $0(s0)
        beq zero, zero, :ScanDescriptor.loop
        addu s0, s0, v1

    ScanDescriptor.done:
        addu v0, zero, zero

    ScanDescriptor.end:
        nop
}


//------------------------------------------------------------------------------
fnc SetPrivate(EE a0, EE a1) \s0
{
    // s0 = value
    jal :GetDevice
    addu s0, a1, zero

    bne v0, zero, :SetPrivate.skip
    nop

    beq zero, zero, :SetPrivate.end
    addiu v0, zero, :Error.Device

    SetPrivate.skip:
        sw s0, :Dev.Private(v0)
        addu v0, zero, zero

    SetPrivate.end:
        nop
}


//------------------------------------------------------------------------------
fnc GetPrivate(EE a0)
{
    jal :GetDevice
    nop

    bne v0, zero, :GetPrivate.skip
    nop

    beq zero, zero, :GetPrivate.end
    addu v0, zero, zero

    GetPrivate.skip:
        lw v0, :Dev.Private(v0)

    GetPrivate.end:
        nop
}


//------------------------------------------------------------------------------
// OpenPipe(device, endpoint descriptor or 0 for endpoint 0): its number, or -1
//------------------------------------------------------------------------------
fnc OpenPipe(EE a0, EE a1) \s0,s1
{
    // s0 = e, s1 = id
    addu s1, a0, zero
    addu s0, a1, zero
    jal :GetDevice
    addu a0, s1, zero

    bne v0, zero, :OpenPipe.skip
    nop

    beq zero, zero, :OpenPipe.end
    addiu v0, zero, -1

    OpenPipe.skip:
        bne s0, zero, :OpenPipe.skip2
        nop

        lw v0, :Dev.Zero(v0)
        beq zero, zero, :OpenPipe.end
        lw v0, :Pipe.Id(v0)

    OpenPipe.skip2:
        lbu v1, $2(s0)
        andi t0, v1, 15
        sll t0, t0, 7
        or t1, s1, t0
        lbu t0, $4(s0)
        lbu t2, $5(s0)
        andi t2, t2, 7
        sll t2, t2, 8
        or t0, t0, t2
        sll t0, t0, 16
        or t0, t1, t0
        andi v1, v1, 128
        beq v1, zero, :OpenPipe.skip3
        ori a1, t0, $800

        addiu a1, a1, $800

    OpenPipe.skip3:
        srl v1, a1, 16
        andi v1, v1, $7ff
        bne v1, zero, :OpenPipe.skip4
        nop

        beq zero, zero, :OpenPipe.end
        addiu v0, zero, -1

    OpenPipe.skip4:
        addu a0, v0, zero
        lbu v0, $3(s0)
        andi a2, v0, 3
        jal :NewPipe
        lbu a3, $6(s0)

        bne v0, zero, :OpenPipe.skip5
        nop

        beq zero, zero, :OpenPipe.end
        addiu v0, zero, -1

    OpenPipe.skip5:
        lw v0, :Pipe.Id(v0)

    OpenPipe.end:
        nop
}


//------------------------------------------------------------------------------
fnc ClosePipe(EE a0)
{
    jal :GetPipe
    nop

    bne v0, zero, :ClosePipe.skip
    nop

    beq zero, zero, :ClosePipe.end
    addiu v0, zero, :Error.Pipe

    ClosePipe.skip:
        lw a0, :Pipe.Owner(v0)
        addu a1, v0, zero                   // endpoint 0 stays open for the next one who asks
        lw v1, :Dev.Zero(a0)
        xor v0, v0, v1
        jal :ClosePipes
        sltiu a2, v0, 1

        addu v0, zero, zero

    ClosePipe.end:
        nop
}


//------------------------------------------------------------------------------
// The ports on the way to a device, from the controller on: 7 bytes
//------------------------------------------------------------------------------
fnc GetLocation(EE a0, EE a1) \s0
{
    // s0 = path
    jal :GetDevice
    addu s0, a1, zero

    bne v0, zero, :GetLocation.skip
    nop

    beq zero, zero, :GetLocation.end
    addiu v0, zero, :Error.Device

    GetLocation.skip:
        addiu v1, zero, 0

    GetLocation.loop:
        sltiu t0, v1, 7
        beq t0, zero, :GetLocation.loop2
        addu t0, s0, v1

        sb zero, $0(t0)
        beq zero, zero, :GetLocation.loop
        addiu v1, v1, 1

    GetLocation.loop2:
        beq v0, zero, :GetLocation.done2
        nop

        lw v1, :Dev.Depth(v0)
        addu t0, s0, v1
        lw v1, :Dev.Plug(v0)
        sb v1, $0(t0)
        beq zero, zero, :GetLocation.loop2
        lw v0, :Dev.Above(v0)

    GetLocation.done2:
        addu v0, zero, zero

    GetLocation.end:
        nop
}


//------------------------------------------------------------------------------
// Priorities of the threads for ports and drivers, and for what is done
//------------------------------------------------------------------------------
fnc SetPriorities(EE a0, EE a1) \s0,s1
{
    // s1 = done
    addu v0, a0, zero
    setreg s0, :My
    addiu v1, v0, -9
    sltiu v1, v1, 115
    beq v1, zero, :SetPriorities.skip2
    addu s1, a1, zero

    addiu v1, s1, -9
    sltiu v1, v1, 115
    bne v1, zero, :SetPriorities.skip
    nop

    SetPriorities.skip2:
        beq zero, zero, :SetPriorities.end
        addu v0, zero, zero

    SetPriorities.skip:
        lw a0, :My.PortThread(s0)
        jal :ChangePriority
        addu a1, v0, zero

        lw a0, :My.DoneThread(s0)
        jal :ChangePriority
        addu a1, s1, zero

        addu v0, zero, zero

    SetPriorities.end:
        nop
}


//------------------------------------------------------------------------------
// GetReport(device, configuration, interface, address of a pointer, address of a length): the report descriptor of a HID interface
//------------------------------------------------------------------------------
fnc GetReport(EE a0, EE a1, EE a2, EE a3) \s0,s1,s2,s3
{
    // s0 = size, s1 = to, s2 = face, s3 = config
    addu s3, a1, zero
    addu s2, a2, zero
    addu s1, a3, zero
    jal :GetDevice
    lw s0, $38(sp)

    bne v0, zero, :GetReport.skip
    nop

    beq zero, zero, :GetReport.end
    addiu v0, zero, :Error.Device

    GetReport.skip:
        lw v1, :Dev.Reports(v0)

    GetReport.loop:
        beq v1, zero, :GetReport.done
        nop

        lw t0, :Dev.ReportsEnd(v0)
        sltu t0, v1, t0
        beq t0, zero, :GetReport.done
        nop

        lw t1, $0(v1)
        sll t0, s3, 8
        or t0, t0, s2
        bne t1, t0, :GetReport.skip2
        nop

        addiu v0, v1, 8
        sw v0, $0(s1)
        lw v0, $4(v1)
        sw v0, $0(s0)
        beq zero, zero, :GetReport.end
        addu v0, zero, zero

    GetReport.skip2:
        lw t0, $4(v1)
        addiu t1, t0, 11
        addiu t0, zero, -4
        and t0, t1, t0
        beq zero, zero, :GetReport.loop
        addu v1, v1, t0

    GetReport.done:
        addiu v0, zero, :Error.Device

    GetReport.end:
        nop
}


//==============================================================================
// Ports and devices
//==============================================================================

//------------------------------------------------------------------------------
// The thread that looks after them
//------------------------------------------------------------------------------
fnc PortMain(void) \s0,s1,s2
{
    // s1 = n, s2 = first/hc
    setreg s0, :My
    setreg s2, $bf801600
    jal :DelayThread
    ori a0, zero, $ea60

    addiu v0, zero, 191                     // go: all lists
    sw v0, :Hc.Control(s2)
    lw v0, :Hc.Interval(s2)                 // some lose it in a reset of the bus
    sw v0, :Hc.Interval(s2)
    addiu s1, zero, 0

    PortMain.loop:
        sltiu v0, s1, 2
        beq v0, zero, :PortMain.done
        addiu v1, s2, :Hc.Port

        sll v0, s1, 2
        addu v1, v1, v0
        addiu v0, zero, $100
        sw v0, $0(v1)
        beq zero, zero, :PortMain.loop
        addiu s1, s1, 1

    PortMain.done:
        jal :DelayThread
        addiu a0, zero, $4e20

        lui s2, $1

    PortMain.loop2:
        addiu s1, zero, 1

    PortMain.loop3:
        sltiu v0, s1, 3
        beq v0, zero, :PortMain.done3
        addiu a0, zero, 0

        addu a1, s1, zero
        jal :LookAt
        addu a2, s2, zero

        beq zero, zero, :PortMain.loop3
        addiu s1, s1, 1

    PortMain.done3:
        addiu s2, zero, 0
        addiu s1, zero, 1

    PortMain.loop4:
        sltiu v0, s1, 17
        beq v0, zero, :PortMain.done4
        addu a0, s1, zero

        jal :GetDevice
        nop

        beq v0, zero, :PortMain.skip
        nop

        lw v1, :Dev.News(v0)
        beq v1, zero, :PortMain.skip
        addu a0, v0, zero

        jal :LookAtHub
        nop

    PortMain.skip:
        beq zero, zero, :PortMain.loop4
        addiu s1, s1, 1

    PortMain.done4:
        jal :OfferNew
        nop

        lw a0, :My.Events(s0)
        addiu a1, zero, 7
        addiu a2, zero, 17
        jal :WaitEvent
        addiu a3, s0, :My.Bits1

        beq zero, zero, :PortMain.loop2
        nop
}


//------------------------------------------------------------------------------
// What a port says: bit 0 something is plugged in, 1 on, 4 reset, 9 low speed; 16 to 20 changes. -1 if the hub does not answer
//------------------------------------------------------------------------------
fnc PortStatus(EE a0, EE a1) \s0
{
    addiu sp, sp, -24
    setreg s0, :My
    setreg v0, $bf801600
    bne a0, zero, :PortStatus.skip
    addu a3, a1, zero

    addiu v0, v0, :Hc.Port
    addiu v1, a3, -1
    sll v1, v1, 2
    addu v0, v0, v1
    beq zero, zero, :PortStatus.end
    lw v0, $0(v0)

    PortStatus.skip:
        addiu v0, zero, 4
        sw v0, $10(sp)
        addiu a1, zero, 163
        jal :Ask
        addiu a2, zero, 0

        bne v0, zero, :PortStatus.end
        addiu v0, zero, -1

        lw v0, :My.Work(s0)
        lw v0, $0(v0)

    PortStatus.end:
        addiu sp, sp, 24
}


//------------------------------------------------------------------------------
// Clears a change (16 to 20), or switches a port off (1)
//------------------------------------------------------------------------------
fnc PortClear(EE a0, EE a1, EE a2)
{
    addiu sp, sp, -24
    setreg v0, $bf801600
    bne a0, zero, :PortClear.skip
    addu a3, a1, zero

    addiu v1, zero, 1
    bne a2, v1, :PortClear.skip2
    nop

    addiu v0, v0, :Hc.Port
    addiu v1, a3, -1
    sll v1, v1, 2
    addu v1, v0, v1
    addiu v0, zero, 1
    beq zero, zero, :PortClear.end
    sw v0, $0(v1)

    PortClear.skip2:
        addiu v0, v0, :Hc.Port
        addiu v1, a3, -1
        sll v1, v1, 2
        addu v1, v0, v1
        addiu v0, zero, 1
        sllv v0, v0, a2
        beq zero, zero, :PortClear.end
        sw v0, $0(v1)

    PortClear.skip:
        sw zero, $10(sp)
        jal :Ask
        addiu a1, zero, $123

    PortClear.end:
        addiu sp, sp, 24
}


//------------------------------------------------------------------------------
// A port may have changed
//------------------------------------------------------------------------------
fnc LookAt(EE a0, EE a1, EE a2) \s0,s1,s2,s3,s4
{
    // s0 = n, s1 = s, s2 = port, s3 = hub, s4 = first
    addu s3, a0, zero
    addu s2, a1, zero
    addu s4, a2, zero
    addu a0, s3, zero
    jal :PortStatus
    addu a1, s2, zero

    addu s1, v0, zero
    addiu v0, zero, -1
    beq s1, v0, :LookAt.end
    nop

    addiu s0, zero, 16

    LookAt.loop:
        sltiu v0, s0, 21
        beq v0, zero, :LookAt.done
        srlv v0, s1, s0

        andi v0, v0, 1
        beq v0, zero, :LookAt.skip2
        addu a0, s3, zero

        addu a1, s2, zero
        jal :PortClear
        addu a2, s0, zero

    LookAt.skip2:
        beq zero, zero, :LookAt.loop
        addiu s0, s0, 1

    LookAt.done:
        or s1, s1, s4
        addu a0, s3, zero
        jal :DeviceAt
        addu a1, s2, zero

        beq v0, zero, :LookAt.skip3
        lui v1, $1

        and v1, s1, v1
        beq v1, zero, :LookAt.skip3
        addu a0, v0, zero

        jal :Detach
        nop

        addiu v0, zero, 0

    LookAt.skip3:
        beq v0, zero, :LookAt.skip4
        andi v1, s1, 1

        bne v1, zero, :LookAt.skip4
        addu a0, v0, zero

        jal :Detach
        nop

        addiu v0, zero, 0

    LookAt.skip4:
        bne v0, zero, :LookAt.end
        nop

        andi v0, s1, 1
        beq v0, zero, :LookAt.end
        nop

        lui v0, $1
        and v0, s1, v0
        beq v0, zero, :LookAt.end
        nop

        addu a0, s3, zero
        jal :Attach
        addu a1, s2, zero

    LookAt.end:
        nop
}


//------------------------------------------------------------------------------
fnc DeviceAt(EE a0, EE a1) \s0,s1,s2
{
    // s0 = n, s1 = port, s2 = hub
    addu s2, a0, zero
    addu s1, a1, zero
    addiu s0, zero, 1

    DeviceAt.loop:
        sltiu v0, s0, 17
        beq v0, zero, :DeviceAt.done
        addu a0, s0, zero

        jal :GetDevice
        nop

        beq v0, zero, :DeviceAt.skip
        nop

        lw v1, :Dev.Above(v0)
        bne v1, s2, :DeviceAt.skip
        nop

        lw v1, :Dev.Plug(v0)
        bne v1, s1, :DeviceAt.skip
        nop

        beq zero, zero, :DeviceAt.end
        nop

    DeviceAt.skip:
        beq zero, zero, :DeviceAt.loop
        addiu s0, s0, 1

    DeviceAt.done:
        addu v0, zero, zero

    DeviceAt.end:
        nop
}


//------------------------------------------------------------------------------
// A new device: up to three attempts to get to know it
//------------------------------------------------------------------------------
fnc Attach(EE a0, EE a1) \s0,s1,s2,s3,s4,s5
{
    // s0 = d/n, s1 = s, s2 = port, s3 = hub, s4 = tries, s5 = hc
    addiu sp, sp, -24
    addu s3, a0, zero
    addu s2, a1, zero
    setreg s5, $bf801600
    setreg a0, $000186a0                    // until the plug sits
    jal :DelayThread
    addiu s4, zero, 3

    Attach.loop:
        bne s3, zero, :Attach.skip
        addiu v1, s5, :Hc.Port

        addiu v0, s2, -1
        sll v0, v0, 2
        addu v1, v1, v0
        addiu v0, zero, 16
        beq zero, zero, :Attach.join
        sw v0, $0(v1)

    Attach.skip:
        sw zero, $10(sp)
        addu a0, s3, zero
        addiu a1, zero, $323
        addiu a2, zero, 4
        jal :Ask
        addu a3, s2, zero

        bne v0, zero, :Attach.end
        nop

    Attach.join:
        addiu s0, zero, 20

    Attach.loop2:
        jal :DelayThread
        addiu a0, zero, $2710

        addu a0, s3, zero
        jal :PortStatus
        addu a1, s2, zero

        addiu s0, s0, -1
        beq s0, zero, :Attach.skip3
        addu s1, v0, zero

        lui v0, $11
        and v0, s1, v0
        beq v0, zero, :Attach.loop2
        nop

    Attach.skip3:
        addiu v0, zero, -1                  // it is gone, or another one is there: that gives a new event
        beq s1, v0, :Attach.end
        nop

        andi v0, s1, 1
        beq v0, zero, :Attach.end
        nop

        lui v0, $1
        and v0, s1, v0
        bne v0, zero, :Attach.end
        nop

        addu a0, s3, zero
        addu a1, s2, zero
        jal :PortClear
        addiu a2, zero, 20

        jal :DelayThread
        addiu a0, zero, $4e20

        andi v0, s1, 2
        beq v0, zero, :Attach.skip6
        addu a0, s3, zero

        addu a1, s2, zero
        sll v0, s1, 4
        jal :NewDevice
        andi a2, v0, $2000

        addu s0, v0, zero
        bne s0, zero, :Attach.skip7
        addu a0, s3, zero

        addu a1, s2, zero
        jal :PortClear
        addiu a2, zero, 1

        beq zero, zero, :Attach.end
        nop

    Attach.skip7:
        jal :Meet
        addu a0, s0, zero

        beq v0, zero, :Attach.skip8
        addiu v0, zero, 2

        sw v0, :Dev.State(s0)
        lw v0, :Dev.Ports(s0)
        beq v0, zero, :Attach.skip9
        addiu v0, zero, 1

        sw v0, :Dev.News(s0)
        jal :LookAtHub
        addu a0, s0, zero

        beq zero, zero, :Attach.end
        nop

    Attach.skip9:
        jal :Offer
        addu a0, s0, zero

        beq zero, zero, :Attach.end
        nop

    Attach.skip8:
        jal :Forget
        addu a0, s0, zero

    Attach.skip6:
        addiu s4, s4, -1
        bne s4, zero, :Attach.loop
        addu a0, s3, zero

    addu a1, s2, zero
    jal :PortClear
    addiu a2, zero, 1

    Attach.end:
        addiu sp, sp, 24
}


//------------------------------------------------------------------------------
fnc NewDevice(EE a0, EE a1, EE a2) \s0,s1,s2,s3,s4
{
    // s0 = d, s1 = n, s2 = hub, s3 = slow, s4 = port
    addu s2, a0, zero
    addu s4, a1, zero
    addu s3, a2, zero
    setreg v0, :My
    addiu s1, zero, 0

    NewDevice.loop:
        sltiu v1, s1, :Devices.Count
        beq v1, zero, :NewDevice.done
        addiu v1, v0, :My.Devices

        addiu t0, zero, :DevSize
        multu s1, t0
        mflo t0
        addu s0, v1, t0
        lw v1, :Dev.State(s0)
        bne v1, zero, :NewDevice.skip
        addu a0, s0, zero

        addiu a1, zero, 0
        jal :MemSet
        addiu a2, zero, :DevSize

        addiu v0, s1, 1
        sw v0, :Dev.Number(s0)
        sw s2, :Dev.Above(s0)
        sw s4, :Dev.Plug(s0)
        beq s2, zero, :NewDevice.skip2
        sw s3, :Dev.Slow(s0)

        lw v0, :Dev.Depth(s2)
        addiu v0, v0, 1
        sw v0, :Dev.Depth(s0)

    NewDevice.skip2:
        lw v0, :Dev.Depth(s0)               // more hubs than allowed
        sltiu v0, v0, 6
        beq v0, zero, :NewDevice.end
        addu v0, zero, zero

        addu a0, s0, zero
        lui a1, $8
        addiu a2, zero, 0
        jal :NewPipe
        addiu a3, zero, 0

        sw v0, :Dev.Zero(s0)
        lw v0, :Dev.Zero(s0)
        beq v0, zero, :NewDevice.end
        addu v0, zero, zero

        addiu v0, zero, 1
        sw v0, :Dev.State(s0)
        beq zero, zero, :NewDevice.end
        addu v0, s0, zero

    NewDevice.skip:
        beq zero, zero, :NewDevice.loop
        addiu s1, s1, 1

    NewDevice.done:
        addu v0, zero, zero

    NewDevice.end:
        nop
}


//------------------------------------------------------------------------------
// Endpoint 0 of a device that has its address
//------------------------------------------------------------------------------
fnc OpenZero(EE a0, EE a1) \s0
{
    // s0 = d
    addu s0, a0, zero
    addu a0, s0, zero
    lw v0, :Dev.Number(s0)
    sll v1, a1, 16
    or a1, v0, v1
    addiu a2, zero, 0
    jal :NewPipe
    addiu a3, zero, 0

    sw v0, :Dev.Zero(s0)
}


//------------------------------------------------------------------------------
// Frees a device: what it had is closed
//------------------------------------------------------------------------------
fnc Forget(EE a0) \s0,s1
{
    // s0 = d/s, s1 = f
    addu s0, a0, zero
    addu a0, s0, zero
    addiu a1, zero, 0
    jal :ClosePipes
    addiu a2, zero, 0

    lw s1, :Dev.Facts(s0)
    sw zero, :Dev.Facts(s0)
    beq s1, zero, :Forget.end
    sw zero, :Dev.State(s0)

    jal :Hold
    nop

    addu s0, v0, zero
    jal :FreeMemory
    addu a0, s1, zero

    jal :Release
    addu a0, s0, zero

    Forget.end:
        nop
}


//------------------------------------------------------------------------------
// A device is gone, and all that was plugged into it
//------------------------------------------------------------------------------
fnc Detach(EE a0) \s0,s1
{
    // s0 = l/n, s1 = d
    addiu sp, sp, -24
    addu s1, a0, zero
    lw v0, :Dev.Ports(s1)
    beq v0, zero, :Detach.skip
    addiu s0, zero, 1

    Detach.loop:
        sltiu v0, s0, 17
        beq v0, zero, :Detach.skip
        addu a0, s0, zero

        jal :GetDevice
        nop

        beq v0, zero, :Detach.skip2
        nop

        lw v1, :Dev.Above(v0)
        bne v1, s1, :Detach.skip2
        addu a0, v0, zero

        jal :Detach
        nop

    Detach.skip2:
        beq zero, zero, :Detach.loop
        addiu s0, s0, 1

    Detach.skip:
        lw s0, :Dev.Ldd(s1)
        addu a0, s1, zero
        addiu a1, zero, 0
        jal :ClosePipes
        addiu a2, zero, 0

        beq s0, zero, :Detach.skip3
        nop

        lw v0, :Ldd.Disconnect(s0)
        beq v0, zero, :Detach.skip3
        nop

        lw v0, :Ldd.LddGp(s0)
        sw v0, $10(sp)
        lw a0, :Dev.Number(s1)
        addiu a1, zero, 0
        addiu a2, zero, 0
        jal :WithGp
        lw a3, :Ldd.Disconnect(s0)

    Detach.skip3:
        jal :Forget
        addu a0, s1, zero

        addiu sp, sp, 24
}


//------------------------------------------------------------------------------
// Address and descriptors: 1 if all went well
//------------------------------------------------------------------------------
fnc Meet(EE a0) \s0,s1,s2,s3,s4,s5,s6,s7,fp
{
    // s1 = s/size, s2 = n/x, s3 = a, s4 = count/r/space, s5 = at/config, s6 = d,
    // s7 = face, fp = end
    addiu sp, sp, -24
    addu s6, a0, zero
    setreg s0, :My
    lw s3, :My.Work(s0)
    addiu v0, zero, 8                       // the first 8 bytes have the size of its packets
    sw v0, $10(sp)
    addu a0, s6, zero
    addiu a1, zero, $680
    addiu a2, zero, $100
    jal :Ask
    addiu a3, zero, 0

    bne v0, zero, :Meet.skip2
    nop

    lw v1, :My.AskCount(s0)
    addiu v0, zero, 8
    beq v1, v0, :Meet.skip
    nop

    Meet.skip2:
        beq zero, zero, :Meet.end
        addu v0, zero, zero

    Meet.skip:
        lbu v1, $1(s3)
        addiu v0, zero, 1
        bne v1, v0, :Meet.skip4
        lbu s1, $7(s3)

        addiu v0, zero, 8
        beq s1, v0, :Meet.skip3
        addiu v0, zero, 16

        beq s1, v0, :Meet.skip3
        addiu v0, zero, 32

        beq s1, v0, :Meet.skip3
        addiu v0, zero, 64

        beq s1, v0, :Meet.skip3
        nop

    Meet.skip4:
        beq zero, zero, :Meet.end
        addu v0, zero, zero

    Meet.skip3:
        sw zero, $10(sp)
        addu a0, s6, zero
        addiu a1, zero, $500
        lw a2, :Dev.Number(s6)
        jal :Ask
        addiu a3, zero, 0

        bne v0, zero, :Meet.end
        addu v0, zero, zero

        jal :DelayThread
        addiu a0, zero, $1388

        lw v0, :Dev.Zero(s6)
        lw v1, :Pipe.Flags(v0)
        andi t0, v1, $ff80
        lw v1, :Dev.Number(s6)
        or v1, t0, v1
        sll t0, s1, 16
        or v1, v1, t0
        sw v1, :Pipe.Flags(v0)
        addiu v0, zero, 18
        sw v0, $10(sp)
        addu a0, s6, zero
        addiu a1, zero, $680
        addiu a2, zero, $100
        jal :Ask
        addiu a3, zero, 0

        bne v0, zero, :Meet.skip7
        nop

        lw v1, :My.AskCount(s0)
        addiu v0, zero, 18
        bne v1, v0, :Meet.skip7
        nop

        lbu v1, $0(s3)
        addiu v0, zero, 18
        beq v1, v0, :Meet.skip6
        nop

    Meet.skip7:
        beq zero, zero, :Meet.end
        addu v0, zero, zero

    Meet.skip6:
        // all configurations behind the device descriptor
        addiu a0, s3, $800
        addu a1, s3, zero
        jal :MemCopy
        addiu a2, zero, 18

        addiu s5, zero, 18
        addiu s2, zero, 0
        lbu s4, $11(s3)

    Meet.loop:
        sltu v0, s2, s4
        beq v0, zero, :Meet.done
        sltiu v0, s2, 8

        beq v0, zero, :Meet.done
        addiu v0, zero, 9

        sw v0, $10(sp)
        addu a0, s6, zero
        addiu a1, zero, $680
        addiu a2, s2, $200
        jal :Ask
        addiu a3, zero, 0

        bne v0, zero, :Meet.end
        addu v0, zero, zero

        lhu s1, $2(s3)
        sltiu v0, s1, 9
        bne v0, zero, :Meet.skip10
        addu v0, s5, s1

        sltiu v0, v0, $801
        beq v0, zero, :Meet.skip10
        sltiu v0, s1, $801

        bne v0, zero, :Meet.skip9
        nop

    Meet.skip10:
        bne s2, zero, :Meet.done
        addu v0, zero, zero

        beq zero, zero, :Meet.end
        nop

    Meet.skip9:
        sw s1, $10(sp)
        addu a0, s6, zero
        addiu a1, zero, $680
        addiu a2, s2, $200
        jal :Ask
        addiu a3, zero, 0

        bne v0, zero, :Meet.skip13
        nop

        lw v0, :My.AskCount(s0)
        sltiu v0, v0, 9
        beq v0, zero, :Meet.skip12
        nop

    Meet.skip13:
        beq zero, zero, :Meet.end
        addu v0, zero, zero

    Meet.skip12:
        addu a0, s3, zero
        jal :Sound
        lw a1, :My.AskCount(s0)

        addu s1, v0, zero
        addiu v0, s3, $800
        addu a0, v0, s5
        addu a1, s3, zero
        jal :MemCopy
        addu a2, s1, zero

        addu s5, s5, s1
        beq zero, zero, :Meet.loop
        addiu s2, s2, 1

    Meet.done:
        // room for them, and for the report descriptors of keyboards and the like
        addiu s2, s3, $800
        addu fp, s2, s5
        addiu s7, zero, 0
        addiu v1, s5, 3
        addiu v0, zero, -4
        and s4, v1, v0

    Meet.loop2:
        sltu v0, s2, fp
        beq v0, zero, :Meet.done2
        addu a0, s2, zero

        jal :ReportSize
        nop

        addu s1, v0, zero
        beq s1, zero, :Meet.skip14
        addiu v1, s1, 11

        addiu v0, zero, -4
        and v0, v1, v0
        addu s4, s4, v0

    Meet.skip14:
        lbu v0, $0(s2)
        beq zero, zero, :Meet.loop2
        addu s2, s2, v0

    Meet.done2:
        jal :Hold
        nop

        addu s1, v0, zero
        addiu a0, zero, 0
        addu a1, s4, zero
        jal :AllocMemory
        addiu a2, zero, 0

        sw v0, $14(sp)
        jal :Release
        addu a0, s1, zero

        lw v0, $14(sp)
        beq v0, zero, :Meet.end
        addu v0, zero, zero

        lw a0, $14(sp)
        addiu a1, s3, $800
        jal :MemCopy
        addu a2, s5, zero

        lw v0, $14(sp)
        sw v0, :Dev.Facts(s6)
        lw v0, $14(sp)
        addu v0, v0, s5
        sw v0, :Dev.FactsEnd(s6)
        addiu v1, s5, 3
        addiu v0, zero, -4
        and v0, v1, v0
        lw v1, $14(sp)
        addu s4, v1, v0
        sw s4, :Dev.Reports(s6)
        lw s2, $14(sp)
        lw v0, $14(sp)
        addu fp, v0, s5
        addiu s5, zero, 0

    Meet.loop3:
        sltu v0, s2, fp
        beq v0, zero, :Meet.done3
        nop

        lbu v1, $1(s2)
        addiu v0, zero, 2
        bne v1, v0, :Meet.skip16
        nop

        lbu s5, $5(s2)

    Meet.skip16:
        lbu v1, $1(s2)
        addiu v0, zero, 4
        bne v1, v0, :Meet.skip17
        nop

        lbu s7, $2(s2)

    Meet.skip17:
        jal :ReportSize
        addu a0, s2, zero

        addu s1, v0, zero
        beq s1, zero, :Meet.skip18
        nop

        sw s1, $10(sp)
        addu a0, s6, zero
        addiu a1, zero, $681
        addiu a2, zero, $2200
        jal :Ask
        addu a3, s7, zero

        bne v0, zero, :Meet.skip18
        nop

        lw v0, :My.AskCount(s0)
        beq v0, zero, :Meet.skip18
        sll v0, s5, 8

        or v0, v0, s7
        sw v0, $0(s4)
        lw v0, :My.AskCount(s0)
        sw v0, $4(s4)
        addiu a0, s4, 8
        addu a1, s3, zero
        jal :MemCopy
        lw a2, :My.AskCount(s0)

        lw v0, :My.AskCount(s0)
        addiu v1, v0, 11
        addiu v0, zero, -4
        and v0, v1, v0
        addu s4, s4, v0

    Meet.skip18:
        lbu v0, $0(s2)
        beq zero, zero, :Meet.loop3
        addu s2, s2, v0

    Meet.done3:
        sw s4, :Dev.ReportsEnd(s6)
        lw v0, $14(sp)
        lbu v1, $4(v0)
        addiu v0, zero, 9
        bne v1, v0, :Meet.skip19
        addu a0, s6, zero

        jal :StartHub
        nop

        beq zero, zero, :Meet.end
        nop

    Meet.skip19:
        addiu v0, zero, 1

    Meet.end:
        addiu sp, sp, 24
}


//------------------------------------------------------------------------------
// Bytes of a configuration up to the first descriptor that makes no sense
//------------------------------------------------------------------------------
Sound:
    addiu v0, zero, 0

    Sound.loop:
        addiu v1, v0, 2
        sltu v1, a1, v1
        bne v1, zero, :Sound.done
        addu v1, a0, v0

        lbu v1, $0(v1)
        sltiu v1, v1, 2
        bne v1, zero, :Sound.done
        addu v1, a0, v0

        lbu v1, $0(v1)
        addu v1, v0, v1
        sltu v1, a1, v1
        bne v1, zero, :Sound.done
        addu v1, a0, v0

        lbu v1, $0(v1)
        beq zero, zero, :Sound.loop
        addu v0, v0, v1

    Sound.done:
        jr ra
        nop


//------------------------------------------------------------------------------
// Size of the report descriptor that a HID descriptor announces, 0 for other descriptors
//------------------------------------------------------------------------------
ReportSize:
    lbu v0, $0(a0)
    sltiu v0, v0, 9
    bne v0, zero, :ReportSize.skip
    nop

    lbu v1, $1(a0)
    addiu v0, zero, 33
    bne v1, v0, :ReportSize.skip
    nop

    lbu v1, $6(a0)
    addiu v0, zero, 34
    bne v1, v0, :ReportSize.skip
    nop

    lbu v0, $7(a0)
    lbu v1, $8(a0)
    sll v1, v1, 8
    or v0, v0, v1
    sltiu v1, v0, $801
    beq v1, zero, :ReportSize.skip
    nop

    jr ra
    nop

    ReportSize.skip:
        jr ra
        addu v0, zero, zero


//==============================================================================
// Hubs
//==============================================================================

//------------------------------------------------------------------------------
fnc StartHub(EE a0) \s0,s1,s2,s3,s4
{
    // s0 = n, s1 = d, s2 = ports, s3 = f, s4 = wait
    addiu sp, sp, -24
    addu s1, a0, zero
    setreg s0, :My
    lw s3, :Dev.Facts(s1)
    sw zero, $10(sp)
    addu a0, s1, zero
    addiu a1, zero, $900
    lbu a2, $17(s3)
    jal :Ask
    addiu a3, zero, 0

    bne v0, zero, :StartHub.end
    addu v0, zero, zero

    addiu v0, zero, 9
    sw v0, $10(sp)
    addu a0, s1, zero
    addiu a1, zero, $6a0
    addiu a2, zero, $2900
    jal :Ask
    addiu a3, zero, 0

    bne v0, zero, :StartHub.end
    addu v0, zero, zero

    lw v0, :My.Work(s0)
    lbu s2, $2(v0)
    lw v0, :My.Work(s0)
    lbu s4, $5(v0)
    beq s2, zero, :StartHub.end
    addu v0, zero, zero

    sltiu v0, s2, 32
    bne v0, zero, :StartHub.skip4
    nop

    addiu s2, zero, 31

    StartHub.skip4:
        addiu s0, zero, 1

    StartHub.loop:
        sltu v0, s2, s0
        bne v0, zero, :StartHub.done
        nop

        sw zero, $10(sp)
        addu a0, s1, zero
        addiu a1, zero, $323
        addiu a2, zero, 8
        jal :Ask
        addu a3, s0, zero

        beq zero, zero, :StartHub.loop
        addiu s0, s0, 1

    StartHub.done:
        addiu v0, zero, $7d0
        multu s4, v0
        mflo v0
        jal :DelayThread
        addiu a0, v0, $4e20

        addu a0, s3, zero
        lw a1, :Dev.FactsEnd(s1)
        jal :ScanType
        addiu a2, zero, 5

        addu s3, v0, zero
        beq s3, zero, :StartHub.end
        addu v0, zero, zero

        addiu v0, zero, 2
        sw v0, :Dev.State(s1)
        lw a0, :Dev.Number(s1)
        jal :OpenPipe
        addu a1, s3, zero

        jal :GetPipe
        addu a0, v0, zero

        bne v0, zero, :StartHub.skip6
        nop

        beq zero, zero, :StartHub.end
        addu v0, zero, zero

    StartHub.skip6:
        sw v0, :Dev.Change(s1)
        sw s2, :Dev.Ports(s1)
        addiu v0, zero, 1

    StartHub.end:
        addiu sp, sp, 24
}


//------------------------------------------------------------------------------
ScanType:

    ScanType.loop:
        sltu v0, a0, a1
        beq v0, zero, :ScanType.done
        nop

        lbu v0, $1(a0)
        beq v0, a2, :ScanType.end
        addu v0, a0, zero

        lbu v0, $0(a0)
        beq zero, zero, :ScanType.loop
        addu a0, a0, v0

    ScanType.done:
        jr ra
        addu v0, zero, zero

    ScanType.end:
        jr ra
        nop


//------------------------------------------------------------------------------
// All ports of a hub, then the question for the next change
//------------------------------------------------------------------------------
fnc LookAtHub(EE a0) \s0,s1,s2
{
    // s0 = n, s1 = d, s2 = first
    addiu sp, sp, -24
    addu s1, a0, zero
    lw v1, :Dev.News(s1)
    addiu v0, zero, 1
    bne v1, v0, :LookAtHub.skip
    addiu s2, zero, 0

    lui s2, $1

    LookAtHub.skip:
        sw zero, :Dev.News(s1)
        addiu s0, zero, 1

    LookAtHub.loop:
        lw v0, :Dev.Ports(s1)
        sltu v0, v0, s0
        bne v0, zero, :LookAtHub.done
        addu a0, s1, zero

        addu a1, s0, zero
        jal :LookAt
        addu a2, s2, zero

        lw v1, :Dev.State(s1)
        addiu v0, zero, 2
        bne v1, v0, :LookAtHub.end
        nop

        beq zero, zero, :LookAtHub.loop
        addiu s0, s0, 1

    LookAtHub.done:
        setreg v0, :OnHubChange
        sw v0, $10(sp)
        sw s1, $14(sp)
        lw v0, :Dev.Change(s1)
        lw a0, :Pipe.Id(v0)
        addiu a1, s1, :Dev.Bits
        lw v0, :Dev.Ports(s1)
        srl v0, v0, 3
        addiu a2, v0, 1
        jal :TransferPipe
        addiu a3, zero, 0

    LookAtHub.end:
        addiu sp, sp, 24
}


//------------------------------------------------------------------------------
fnc OnHubChange(EE a0, EE a1, EE a2)
{
    setreg v0, :My
    bne a0, zero, :OnHubChange.skip
    nop

    beq zero, zero, :OnHubChange.join
    sw zero, :Dev.Failed(a2)

    OnHubChange.skip:
        lw v1, :Dev.Failed(a2)
        addiu v1, v1, 1
        sw v1, :Dev.Failed(a2)

    OnHubChange.join:
        lw v1, :Dev.Failed(a2)
        sltiu v1, v1, 9
        beq v1, zero, :OnHubChange.end
        nop

        addiu v1, zero, 2
        sw v1, :Dev.News(a2)
        lw a0, :My.Events(v0)
        jal :SetEvent
        addiu a1, zero, 2

    OnHubChange.end:
        nop
}


//==============================================================================
// Requests of our own
//==============================================================================

//------------------------------------------------------------------------------
// Ask(device, request << 8 | type, value, index, size): sends or gets up to 4 KB at Work. 0 or an error
//------------------------------------------------------------------------------
fnc Ask(EE a0, EE a1, EE a2, EE a3) \s0,s1,s2,s3
{
    // s1 = a/r, s2 = d, s3 = size
    addiu sp, sp, -24
    addu s2, a0, zero
    setreg s0, :My
    lw s3, $50(sp)
    addiu s1, s0, :My.Setup1
    sll v0, a2, 16
    or v0, a1, v0
    sw v0, $0(s1)
    sll v0, s3, 16
    or v0, a3, v0
    sw v0, $4(s1)
    lw a0, :My.AskEvent(s0)
    jal :ClearEvent
    addiu a1, zero, 0

    setreg a0, $000f4240
    jal :ToClock
    addiu a1, s0, :My.Clock

    addiu a0, s0, :My.Clock
    setreg a1, :OnLate
    jal :SetAlarm
    addiu a2, zero, 0

    setreg v0, :OnAnswer
    sw v0, $10(sp)
    sw zero, $14(sp)
    lw v0, :Dev.Zero(s2)
    lw a0, :Pipe.Id(v0)
    lw a1, :My.Work(s0)
    addu a2, s3, zero
    jal :TransferPipe
    addu a3, s1, zero

    addu s1, v0, zero
    bne s1, zero, :Ask.skip
    nop

    lw a0, :My.AskEvent(s0)
    addiu a1, zero, 3
    addiu a2, zero, 17
    jal :WaitEvent
    addiu a3, s0, :My.Bits1

    lw v0, :My.Bits1(s0)
    andi v0, v0, 1
    beq v0, zero, :Ask.skip2
    nop

    beq zero, zero, :Ask.skip
    lw s1, :My.AskResult(s0)

    Ask.skip2:
        addu a0, s2, zero
        lw a1, :Dev.Zero(s2)
        jal :ClosePipes
        addiu a2, zero, 1

        addiu s1, zero, :Error.Aborted

    Ask.skip:
        setreg a0, :OnLate
        jal :CancelAlarm
        addiu a1, zero, 0

        addu v0, s1, zero
        addiu sp, sp, 24
}


//------------------------------------------------------------------------------
fnc OnAnswer(EE a0, EE a1)
{
    setreg v0, :My
    sw a0, :My.AskResult(v0)
    sw a1, :My.AskCount(v0)
    lw a0, :My.AskEvent(v0)
    jal :SetEvent
    addiu a1, zero, 1
}


//------------------------------------------------------------------------------
fnc OnLate(void)
{
    setreg v0, :My
    lw a0, :My.AskEvent(v0)
    jal :iSetEvent
    addiu a1, zero, 2

    addu v0, zero, zero
}


//==============================================================================
// Drivers
//==============================================================================

//------------------------------------------------------------------------------
// Offers a device to all drivers until one takes it
//------------------------------------------------------------------------------
fnc Offer(EE a0) \s0,s1,s2
{
    // s1 = n, s2 = d
    addu s2, a0, zero
    setreg s0, :My
    addiu s1, zero, 0

    Offer.loop:
        sltiu v0, s1, :Drivers.Count
        beq v0, zero, :Offer.done
        addiu v1, s0, :My.Drivers

        sll v0, s1, 2
        addu v0, v1, v0
        lw a1, $0(v0)
        beq a1, zero, :Offer.skip
        addu a0, s2, zero

        jal :Try
        nop

        bne v0, zero, :Offer.end
        nop

    Offer.skip:
        beq zero, zero, :Offer.loop
        addiu s1, s1, 1

    Offer.done:
        lw v0, :My.Loader(s0)
        beq v0, zero, :Offer.end
        nop

        addu a0, s2, zero
        jal :Try
        lw a1, :My.Loader(s0)

    Offer.end:
        nop
}


//------------------------------------------------------------------------------
// Offers all devices without a driver to those that came since the last time
//------------------------------------------------------------------------------
fnc OfferNew(void) \s0,s1
{
    // s1 = n
    setreg s0, :My
    addiu s1, zero, 0

    OfferNew.loop:
        sltiu v0, s1, :Drivers.Count
        beq v0, zero, :OfferNew.done
        addiu v1, s0, :My.Drivers

        sll v0, s1, 2
        addu v0, v1, v0
        lw a0, $0(v0)
        addiu v0, s0, :My.DriverNew
        addu v0, v0, s1
        lbu v0, $0(v0)
        beq v0, zero, :OfferNew.skip
        addiu v0, s0, :My.DriverNew

        addu v0, v0, s1
        beq a0, zero, :OfferNew.skip
        sb zero, $0(v0)

        jal :OfferAll
        nop

    OfferNew.skip:
        beq zero, zero, :OfferNew.loop
        addiu s1, s1, 1

    OfferNew.done:
        lw v0, :My.LoaderNew(s0)
        beq v0, zero, :OfferNew.end
        nop

        sw zero, :My.LoaderNew(s0)
        lw v0, :My.Loader(s0)
        beq v0, zero, :OfferNew.end
        nop

        jal :OfferAll
        lw a0, :My.Loader(s0)

    OfferNew.end:
        nop
}


//------------------------------------------------------------------------------
fnc OfferAll(EE a0) \s0,s1
{
    // s0 = n, s1 = l
    addu s1, a0, zero
    addiu s0, zero, 1

    OfferAll.loop:
        sltiu v0, s0, 17
        beq v0, zero, :OfferAll.end
        nop

        jal :GetDevice
        addu a0, s0, zero

        beq v0, zero, :OfferAll.skip
        nop

        lw t0, :Dev.State(v0)
        addiu v1, zero, 2
        bne t0, v1, :OfferAll.skip
        nop

        lw v1, :Dev.Ldd(v0)
        bne v1, zero, :OfferAll.skip
        nop

        lw v1, :Dev.Ports(v0)
        bne v1, zero, :OfferAll.skip
        addu a0, v0, zero

        jal :Try
        addu a1, s1, zero

    OfferAll.skip:
        beq zero, zero, :OfferAll.loop
        addiu s0, s0, 1

    OfferAll.end:
        nop
}


//------------------------------------------------------------------------------
// 1 if the driver takes the device
//------------------------------------------------------------------------------
fnc Try(EE a0, EE a1) \s0,s1
{
    // s0 = l, s1 = d
    addiu sp, sp, -24
    addu s0, a1, zero
    lw v0, :Ldd.Probe(s0)
    beq v0, zero, :Try.skip2
    addu s1, a0, zero

    lw v0, :Ldd.LddGp(s0)
    sw v0, $10(sp)
    lw a0, :Dev.Number(s1)
    addiu a1, zero, 0
    addiu a2, zero, 0
    jal :WithGp
    lw a3, :Ldd.Probe(s0)

    bne v0, zero, :Try.skip
    nop

    Try.skip2:
        beq zero, zero, :Try.end
        addu v0, zero, zero

    Try.skip:
        sw s0, :Dev.Ldd(s1)
        lw v0, :Ldd.Connect(s0)
        beq v0, zero, :Try.skip3
        nop

        lw v0, :Ldd.LddGp(s0)
        sw v0, $10(sp)
        lw a0, :Dev.Number(s1)
        addiu a1, zero, 0
        addiu a2, zero, 0
        jal :WithGp
        lw a3, :Ldd.Connect(s0)

        beq v0, zero, :Try.skip3
        nop

        sw zero, :Dev.Ldd(s1)
        beq zero, zero, :Try.end
        addu v0, zero, zero

    Try.skip3:
        addiu v0, zero, 1

    Try.end:
        addiu sp, sp, 24
}


//==============================================================================
// Small ones
//==============================================================================

//------------------------------------------------------------------------------
// Interrupts off; returns what Release needs
//------------------------------------------------------------------------------
fnc Hold(void)
{
    addiu sp, sp, -$18
    jal :CpuSuspend
    addiu a0, sp, $10

    lw v0, $10(sp)
    addiu sp, sp, $18
}


//------------------------------------------------------------------------------
//------------------------------------------------------------------------------
Release:
    j :CpuResume
    nop


//------------------------------------------------------------------------------
CallerGp:
    jr ra
    addu v0, gp, zero


//------------------------------------------------------------------------------
Load:                                       // a word at any address
    lwr v0, $0(a0)
    jr ra
    lwl v0, $3(a0)


//------------------------------------------------------------------------------
// WithGp(three arguments, function, gp): calls a function of another module
//------------------------------------------------------------------------------
fnc WithGp(EE a0, EE a1, EE a2, EE a3) \gp
{
    lw gp, $28(sp)
    addu t9, a3, zero
    jalr t9
    nop
}


//==============================================================================
// Memory
//==============================================================================

memalign 16
My:
    addradd 1760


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

RegisterIntrHandler:
    hexcode $03e00008
    hexcode $24000004

ReleaseIntrHandler:
    hexcode $03e00008
    hexcode $24000005

EnableIntr:
    hexcode $03e00008
    hexcode $24000006

CpuSuspend:
    hexcode $03e00008
    hexcode $24000011

CpuResume:
    hexcode $03e00008
    hexcode $24000012
    hexcode 0
    hexcode 0

    hexcode $41e00000
    hexcode 0
    hexcode $00000101
    hexcode $6d737973                       // "sysmem"
    hexcode $00006d65

AllocMemory:
    hexcode $03e00008
    hexcode $24000004

FreeMemory:
    hexcode $03e00008
    hexcode $24000005
    hexcode 0
    hexcode 0

    hexcode $41e00000
    hexcode 0
    hexcode $00000101
    hexcode $63737973                       // "sysclib"
    hexcode $0062696c

MemCopy:
    hexcode $03e00008
    hexcode $2400000c

MemSet:
    hexcode $03e00008
    hexcode $2400000e
    hexcode 0
    hexcode 0

    hexcode $41e00000
    hexcode 0
    hexcode $00000101
    hexcode $61626874                       // "thbase"
    hexcode $00006573

CreateThread:
    hexcode $03e00008
    hexcode $24000004

StartThread:
    hexcode $03e00008
    hexcode $24000006

ChangePriority:
    hexcode $03e00008
    hexcode $2400000e

DelayThread:
    hexcode $03e00008
    hexcode $24000021

SetAlarm:
    hexcode $03e00008
    hexcode $24000023

CancelAlarm:
    hexcode $03e00008
    hexcode $24000025

ToClock:
    hexcode $03e00008
    hexcode $24000027
    hexcode 0
    hexcode 0

    hexcode $41e00000
    hexcode 0
    hexcode $00000101
    hexcode $65736874                       // "thsemap"
    hexcode $0070616d

CreateSema:
    hexcode $03e00008
    hexcode $24000004

SignalSema:
    hexcode $03e00008
    hexcode $24000006

WaitSema:
    hexcode $03e00008
    hexcode $24000008
    hexcode 0
    hexcode 0

    hexcode $41e00000
    hexcode 0
    hexcode $00000101
    hexcode $76656874                       // "thevent"
    hexcode $00746e65

CreateEvent:
    hexcode $03e00008
    hexcode $24000004

SetEvent:
    hexcode $03e00008
    hexcode $24000006

iSetEvent:
    hexcode $03e00008
    hexcode $24000007

ClearEvent:
    hexcode $03e00008
    hexcode $24000008

WaitEvent:
    hexcode $03e00008
    hexcode $2400000a
    hexcode 0
    hexcode 0
