/*******************************************************************************
 CDVDFSV - the EE uses the CD/DVD drive: SIF servers $80000592 (start), $80000593
 (controller), $80000595 (disc), $80000597 (files), $8000059a and $8000059c (disc ready)

 It works on top of CDVDMAN. The answer to the start command has no versions: the EE
 library then uses its first layout for the ends of a read.
 ******************************************************************************/

ModuleId:
    hexcode :ModuleId.name
    hexcode $00000101

string ModuleId.name "cdvd_ee_driver"


//------------------------------------------------------------------------------
define Half.Bytes       $4000               // read from the disc at once: 8 sectors
define Half.Space       $4040               // room in front of them for what is left over
define Half.Front       $40

define Read.Sector      $00                 // a request to read
define Read.Count       $04
define Read.Address     $08                 // on the EE
define Read.Mode        $0c                 // tries, speed, pattern (bytes)
define Read.Ends        $10                 // where the EE wants the ends
define Read.Place       $14                 // where it wants to see how far the read is

define Ends.HeadSize    $0                  // bytes in front of and behind the part that lies
define Ends.TailSize    $4                  // on whole 16 bytes; the EE copies them itself
define Ends.HeadAddress $8
define Ends.TailAddress $c
define Ends.Head        $10
define Ends.Tail        $20
define Ends.Bytes       $30


//==============================================================================
// Start
//==============================================================================

fnc Start(void)
{
    setreg a0, :Library
    jal :RegisterLibrary
    nop

    if (v0 != zero)
    {
        return 1                            // there is one already: leave
    }

    addiu a0, zero, 1                       // from the top of memory
    ori a1, zero, $8080                     // two of Half.Space
    jal :AllocMemory
    addu a2, zero, zero

    setreg t0, :Halves
    sw v0, $0(t0)
    addiu v0, v0, :Half.Space
    sw v0, $4(t0)

    call Launch(:StartThreadParam)
    call Launch(:ControlThreadParam)
    call Launch(:DiscThreadParam)
    return 0
}


//------------------------------------------------------------------------------
fnc Launch(EE a0)                                       // creates and starts a thread
{
    jal :CreateThread
    nop

    addu a0, v0, zero
    jal :StartThread
    addu a1, zero, zero
}

StartThreadParam:                           // attributes, option, entry, stack size, priority
    hexcode $02000000
    hexcode 0
    hexcode :StartServer
    hexcode $800
    hexcode $51

ControlThreadParam:
    hexcode $02000000
    hexcode 0
    hexcode :ControlServer
    hexcode $800
    hexcode $51

DiscThreadParam:
    hexcode $02000000
    hexcode 0
    hexcode :DiscServer
    hexcode $1000
    hexcode $51


//------------------------------------------------------------------------------
fnc StartServer(void)                                   // may wait for the disc
{
    call OpenQueue(:StartQueue)
    call Serve(:StartData, $80000592, :AnswerStart, :StartQueue)
    call Serve(:ReadyData, $8000059a, :AnswerReady, :StartQueue)
    call Serve(:ReadyData2, $8000059c, :AnswerReady, :StartQueue)
    setreg a0, :StartQueue
    jal :RpcLoop
    nop
}


//------------------------------------------------------------------------------
fnc ControlServer(void)                                 // is always there, so a break is possible
{
    call OpenQueue(:ControlQueue)
    call Serve(:ControlData, $80000593, :AnswerControl, :ControlQueue)
    setreg a0, :ControlQueue
    jal :RpcLoop
    nop
}


//------------------------------------------------------------------------------
fnc DiscServer(void)
{
    call OpenQueue(:DiscQueue)
    call Serve(:DiscData, $80000595, :AnswerDisc, :DiscQueue)
    call Serve(:SearchData, $80000597, :AnswerSearch, :DiscQueue)
    setreg a0, :DiscQueue
    jal :RpcLoop
    nop
}


//------------------------------------------------------------------------------
fnc OpenQueue(EE a0) \s0                                // for the thread that calls
{
    s0 = a0
    jal :InitRpc
    addu a0, zero, zero

    jal :GetThreadId
    nop

    addu a0, s0, zero
    jal :SetRpcQueue
    addu a1, v0, zero
}


//------------------------------------------------------------------------------
// Serve(data, number, function, queue): data has the server, then its request
//------------------------------------------------------------------------------
fnc Serve(EE a0, EE a1, EE a2, EE a3)
{
    addiu sp, sp, -$20                      // server, number, function, buffer, cancel, buffer, queue
    sw zero, $10(sp)
    sw zero, $14(sp)
    sw a3, $18(sp)
    jal :RegisterRpc
    addiu a3, a0, $50

    addiu sp, sp, $20
}


//==============================================================================
// Start, disc ready, files
//==============================================================================

fnc AnswerStart(EE a0, EE a1, EE a2)                    // mode
{
    lw a0, $0(a1)
    jal :CdInit
    nop

    setreg t0, :StartAnswer
    sw v0, $0(t0)
    sw zero, $4(t0)
    sw zero, $8(t0)
    sw zero, $c(t0)
    return t0
}


//------------------------------------------------------------------------------
fnc AnswerReady(EE a0, EE a1, EE a2)                    // mode
{
    lw a0, $0(a1)
    jal :CdDiskReady
    nop

    setreg t0, :StartAnswer
    sw v0, $0(t0)
    return t0
}


//------------------------------------------------------------------------------
// What there is of the file (32 bytes) goes to the EE. The size of a request tells how
// it is laid out: without attributes, with them, and with a layer.
//------------------------------------------------------------------------------
fnc AnswerSearch(EE a0, EE a1, EE a2) \s0
{
    addiu t0, a1, $120                      // where the EE's address is
    addiu t1, a1, $20                       // and the path
    addu t2, zero, zero
    slti t3, a2, $128
    bne t3, zero, :AnswerSearch.look
    nop

    addiu t0, t0, 4
    addiu t1, t1, 4
    slti t3, a2, $12c
    bne t3, zero, :AnswerSearch.look
    nop

    lw t2, $128(a1)

    AnswerSearch.look:
        lw s0, $0(t0)
        setreg a0, :SearchFile
        addiu t0, a0, $20                   // all zero if there is no such file

    AnswerSearch.clear:
        addiu t0, t0, -4
        bne t0, a0, :AnswerSearch.clear
        sw zero, $0(t0)

        addu a1, t1, zero
        jal :CdLayerSearchFile
        addu a2, t2, zero

        setreg t0, :DiscAnswer
        sw v0, $0(t0)
        call SendData(:SearchFile, s0, $20)
        setreg v0, :DiscAnswer
}


//==============================================================================
// Controller: a word for the result, a word for the status, then data
//==============================================================================

//------------------------------------------------------------------------------
// How a function of CDVDMAN gets its arguments
//------------------------------------------------------------------------------
define With.Status      0                   // place for the status
define With.Value       1                   // first word of the request, place for the status
define With.Data        2                   // place for data, place for the status
define With.Request     3                   // request, place for the status
define With.Call        4                   // request, answer


//------------------------------------------------------------------------------
fnc AnswerControl(EE a0, EE a1, EE a2) \s0
{
    setreg s0, :ControlAnswer
    sw zero, $0(s0)
    sw zero, $4(s0)
    sw zero, $8(s0)
    sw zero, $c(s0)
    sltiu t0, a0, 40
    beq t0, zero, :AnswerControl.end
    sll t0, a0, 3

    setreg t1, :Controls
    addu t0, t0, t1
    lw t9, $0(t0)
    beq t9, zero, :AnswerControl.end
    lw t2, $4(t0)

    addiu t1, zero, :With.Data
    beq t2, t1, :AnswerControl.data
    addiu t1, zero, :With.Value

    beq t2, t1, :AnswerControl.value
    addiu t1, zero, :With.Request

    beq t2, t1, :AnswerControl.request
    addiu t1, zero, :With.Call

    beq t2, t1, :AnswerControl.call
    nop

    beq zero, zero, :AnswerControl.go       // With.Status
    addiu a0, s0, 4

    AnswerControl.data:
        addiu a0, s0, 8
        beq zero, zero, :AnswerControl.go
        addiu a1, s0, 4

    AnswerControl.value:
        lw a0, $0(a1)
        beq zero, zero, :AnswerControl.go
        addiu a1, s0, 4

    AnswerControl.request:
        addu a0, a1, zero
        beq zero, zero, :AnswerControl.go
        addiu a1, s0, 4

    AnswerControl.call:
        addu a0, a1, zero
        addu a1, s0, zero

    AnswerControl.go:
        jalr t9
        nop

        sw v0, $0(s0)

    AnswerControl.end:
        return s0
}

Controls:                                   // function, With
    hexcode 0                               // 0
    hexcode 0
    hexcode :CdReadClock                    // 1
    hexcode 0
    hexcode :WriteClock                     // 2
    hexcode 4
    hexcode :CdGetDiskType                  // 3
    hexcode 0
    hexcode :CdGetError                     // 4
    hexcode 0
    hexcode :CdTrayReq                      // 5
    hexcode 1
    hexcode :CdRI                           // 6
    hexcode 2
    hexcode :CdWI                           // 7
    hexcode 3
    hexcode :ReadNvm                        // 8
    hexcode 4
    hexcode :WriteNvm                       // 9
    hexcode 4
    hexcode :DecSet                         // $a
    hexcode 4
    hexcode :ApplySCmd                      // $b
    hexcode 4
    hexcode :CdStatus                       // $c
    hexcode 0
    hexcode :CdSetHDMode                    // $d
    hexcode 1
    hexcode :OpenConfig                     // $e
    hexcode 4
    hexcode :CdCloseConfig                  // $f
    hexcode 0
    hexcode :CdReadConfig                   // $10
    hexcode 2
    hexcode :CdWriteConfig                  // $11
    hexcode 3
    hexcode :CdReadConsoleId                // $12
    hexcode 2
    hexcode :CdWriteConsoleId               // $13
    hexcode 3
    hexcode :CdMV                           // $14
    hexcode 2
    hexcode :CdCtrlADout                    // $15
    hexcode 1
    hexcode :CdBreak                        // $16
    hexcode 0
    hexcode :CdReadSubQ                     // $17
    hexcode 2
    hexcode :CdForbidDVDP                   // $18
    hexcode 0
    hexcode :CdAutoAdjust                   // $19
    hexcode 1
    hexcode :CdRM                           // $1a
    hexcode 2
    hexcode :CdWM                           // $1b
    hexcode 3
    hexcode :CdForbidRead                   // $1c
    hexcode 0
    hexcode :CdSpinCtrl                     // $1d
    hexcode 1
    hexcode :CdBootCertify                  // $1e
    hexcode 3
    hexcode :CdCancelPowerOff               // $1f
    hexcode 0
    hexcode :CdBlueLed                      // $20
    hexcode 1
    hexcode :CdPowerOff                     // $21
    hexcode 0
    hexcode :CdMmode                        // $22
    hexcode 1
    hexcode :SetPriority                    // $23
    hexcode 1
    hexcode 0                               // $24
    hexcode 0
    hexcode :SetTimeout                     // $25
    hexcode 4
    hexcode 0                               // $26
    hexcode 0
    hexcode :DualInfo                       // $27
    hexcode 4


//------------------------------------------------------------------------------
fnc WriteClock(EE a0, EE a1)
{
    addiu t0, a1, 4
    lwl t1, $3(a0)
    lwr t1, $0(a0)
    lwl t2, $7(a0)
    lwr t2, $4(a0)
    sw t1, $0(t0)
    sw t2, $4(t0)
    jal :CdWriteClock
    addu a0, t0, zero
}


//------------------------------------------------------------------------------
fnc ReadNvm(EE a0, EE a1)                               // address
{
    addu t0, a1, zero
    lw a0, $0(a0)
    addiu a1, t0, 8
    jal :CdReadNvm
    addiu a2, t0, 10
}


//------------------------------------------------------------------------------
fnc WriteNvm(EE a0, EE a1)                              // address, value
{
    addiu a2, a1, 10
    lhu a1, $4(a0)
    jal :CdWriteNvm
    lw a0, $0(a0)
}


//------------------------------------------------------------------------------
fnc DecSet(EE a0, EE a1)                                // 3 bytes
{
    lbu a1, $1(a0)
    lbu a2, $2(a0)
    jal :CdDecSet
    lbu a0, $0(a0)
}


//------------------------------------------------------------------------------
// The answer has no result: its 16 bytes are those of the controller
//------------------------------------------------------------------------------
fnc ApplySCmd(EE a0, EE a1) \s0                         // command, count, parameters
{
    addu a3, a1, zero
    s0 = a1
    addiu a1, a0, 4
    lhu a2, $2(a0)
    jal :CdApplySCmd
    lbu a0, $0(a0)

    lw v0, $0(s0)
}


//------------------------------------------------------------------------------
fnc OpenConfig(EE a0, EE a1)                            // 1 = write, area, blocks (bytes)
{
    addiu a3, a1, 4
    lbu a2, $2(a0)
    lbu a1, $0(a0)
    jal :CdOpenConfig
    lbu a0, $1(a0)
}


//------------------------------------------------------------------------------
fnc SetTimeout(EE a0, EE a1)
{
    lw a1, $4(a0)
    jal :CdSetTimeout
    lw a0, $0(a0)
}


//------------------------------------------------------------------------------
fnc DualInfo(EE a0, EE a1)
{
    addu t0, a1, zero
    addiu a0, t0, 4
    jal :CdDualInfo
    addiu a1, t0, 8
}


//------------------------------------------------------------------------------
fnc SetPriority(EE a0) \s0,s1                           // of the threads of the servers
{
    s0 = a0
    sltiu t0, a0, 124
    beq t0, zero, :SetPriority.bad
    addiu t0, a0, -9

    blez t0, :SetPriority.bad
    nop

    setreg s1, :Queues

    SetPriority.next:
        lw t0, $0(s1)
        beq t0, zero, :SetPriority.end
        addiu s1, s1, 4

        lw a0, $0(t0)                       // a queue starts with its thread
        jal :ChangePriority
        addu a1, s0, zero

        beq zero, zero, :SetPriority.next
        nop

    SetPriority.bad:
        return -403

    SetPriority.end:
        return 0
}

Queues:
    hexcode :StartQueue
    hexcode :ControlQueue
    hexcode :DiscQueue
    hexcode 0


//==============================================================================
// Disc
//==============================================================================

fnc AnswerDisc(EE a0, EE a1, EE a2) \s0
{
    setreg s0, :DiscAnswer
    sw zero, $0(s0)
    sw zero, $4(s0)
    sltiu t0, a0, 16
    beq t0, zero, :AnswerDisc.end
    sll t0, a0, 2

    setreg t1, :DiscFunctions
    addu t0, t0, t1
    lw t9, $0(t0)
    jalr t9
    addu a0, a1, zero

    setreg s0, :DiscAnswer
    sw v0, $0(s0)

    AnswerDisc.end:
        return s0
}

DiscFunctions:                              // a0 = request, a2 = its size
    hexcode :Nothing                        // 0
    hexcode :DoRead                         // 1
    hexcode :DoReadAudio                    // 2
    hexcode :DoReadRaw                      // 3
    hexcode :DoGetToc                       // 4
    hexcode :DoSeek                         // 5
    hexcode :DoStandby                      // 6
    hexcode :DoStop                         // 7
    hexcode :DoPause                        // 8
    hexcode :DoStream                       // 9
    hexcode :Nothing                        // $a sound stream
    hexcode :Nothing                        // $b key
    hexcode :DoCommand                      // $c
    hexcode :DoReadIop                      // $d
    hexcode :DoReady                        // $e
    hexcode :DoReadChain                    // $f


//------------------------------------------------------------------------------
Nothing:
    jr ra
    addu v0, zero, zero


//------------------------------------------------------------------------------
DoSeek:
    lw a0, $0(a0)
    setreg a1, :CdSeek
    beq zero, zero, :Finish
    nop


//------------------------------------------------------------------------------
DoStandby:
    setreg a1, :CdStandby
    beq zero, zero, :Finish
    nop


//------------------------------------------------------------------------------
DoStop:
    setreg a1, :CdStop
    beq zero, zero, :Finish
    nop


//------------------------------------------------------------------------------
DoPause:
    setreg a1, :CdPause


//------------------------------------------------------------------------------
fnc Finish(EE a0, EE a1) \s0                            // starts a command and waits for its end
{
    jalr a1
    nop

    s0 = v0
    jal :CdSync
    addu a0, zero, zero

    return s0
}


//------------------------------------------------------------------------------
fnc DoCommand(EE a0) \s0                                // command, count, parameters
{
    addiu a1, a0, 4
    lhu a2, $2(a0)
    jal :CdApplyNCmd
    lbu a0, $0(a0)

    s0 = v0
    jal :CdSync
    addu a0, zero, zero

    return s0
}


//------------------------------------------------------------------------------
DoReady:
    j :CdDiskReady
    addu a0, zero, zero


//------------------------------------------------------------------------------
fnc DoGetToc(EE a0) \s0,s1                              // EE address
{
    lw s0, $0(a0)
    setreg t0, :Halves
    lw a0, $0(t0)
    jal :CdGetToc
    nop

    s1 = v0
    jal :CdSync
    addu a0, zero, zero

    if (s1 != zero)
    {
        setreg t0, :Halves
        lw a0, $0(t0)
        call SendData(a0, s0, 2064)
    }

    jal :CdGetDiskType
    nop

    setreg t1, :DiscAnswer                  // 1 = a DVD
    xori t0, v0, $14
    beq t0, zero, :DoGetToc.dvd
    xori t0, v0, $fe

    bne t0, zero, :DoGetToc.end
    nop

    DoGetToc.dvd:
        addiu t0, zero, 1
        sw t0, $4(t1)

    DoGetToc.end:
        return s1
}


//------------------------------------------------------------------------------
fnc DoReadIop(EE a0) \s0,s1                             // into IOP memory
{
    lw t0, :Read.Sector(a0)
    lw a1, :Read.Count(a0)
    lw a2, :Read.Address(a0)
    addiu a3, a0, :Read.Mode
    jal :CdRead
    addu a0, t0, zero

    s0 = v0
    jal :CdSync
    addu a0, zero, zero

    return s0
}


//==============================================================================
// Reading to the EE
//==============================================================================

//------------------------------------------------------------------------------
// The read that runs, at Work
//------------------------------------------------------------------------------
define W.Function       $00                 // of CDVDMAN
define W.Sector         $04
define W.Left           $08                 // sectors not asked for yet
define W.Address        $0c                 // on the EE, for the next bytes
define W.Bytes          $10                 // in a sector
define W.Most           $14                 // sectors that fit into a half
define W.Skip           $18                 // bytes that go into the head
define W.Over           $1c                 // bytes in front of the next half
define W.Done           $20                 // bytes read
define W.Place          $24                 // where the EE wants to see them
define W.Mode           $28


//------------------------------------------------------------------------------
fnc DoReadAudio(EE a0)
{
    addiu t1, zero, 2352
    lbu t0, $e(a0)
    if (t0 == 1)
    {
        addiu t1, zero, 2368
    }

    if (t0 == 2)
    {
        addiu t1, zero, 2448
    }

    sw zero, :Read.Place(a0)
    setreg a1, :CdReadAudio
    addu a2, t1, zero
    jal :ReadUnaligned
    nop
}


//------------------------------------------------------------------------------
fnc DoReadRaw(EE a0)
{
    sw zero, :Read.Place(a0)
    setreg a1, :CdReadRaw
    jal :ReadUnaligned
    addiu a2, zero, 2064
}


//------------------------------------------------------------------------------
fnc DoRead(EE a0, EE a1, EE a2) \s0
{
    s0 = a0
    slti t0, a2, $18
    if (t0 != zero)
    {
        sw zero, :Read.Place(s0)            // the first libraries do not ask for it
    }

    lw a0, :Read.Mode(s0)
    call SectorBytes(a0)
    addu a0, s0, zero
    addu a2, v0, zero
    setreg a1, :CdRead
    jal :ReadUnaligned
    nop
}


//------------------------------------------------------------------------------
fnc SectorBytes(EE a0) \s0                              // of a mode, as the disc wants it
{
    s0 = a0
    jal :CdGetDiskType
    nop

    addiu t0, zero, $14
    beq v0, t0, :SectorBytes.data
    srl t1, s0, 16

    andi t1, t1, $ff
    addiu t0, zero, 1
    beq t1, t0, :SectorBytes.one
    addiu t0, zero, 2

    beq t1, t0, :SectorBytes.two
    nop

    SectorBytes.data:
        return 2048

    SectorBytes.one:
        return 2328

    SectorBytes.two:
        return 2340
}


//------------------------------------------------------------------------------
// ReadUnaligned(request, function, bytes in a sector): DMA puts data on whole 16 bytes
// only. What lies in front of the first ones and behind the last ones goes to the EE in
// the Ends structure. Returns how many bytes were read.
//------------------------------------------------------------------------------
fnc ReadUnaligned(EE a0, EE a1, EE a2) \s0,s1,s2
{
    s0 = a0
    setreg s1, :Work
    setreg s2, :Ends
    sw a1, :W.Function(s1)
    sw a2, :W.Bytes(s1)
    sw zero, :Ends.HeadSize(s2)
    sw zero, :Ends.TailSize(s2)
    sw zero, :Ends.HeadAddress(s2)
    sw zero, :Ends.TailAddress(s2)
    lw t0, :Read.Sector(s0)
    sw t0, :W.Sector(s1)
    lw t0, :Read.Count(s0)
    sw t0, :W.Left(s1)
    lw t1, :Read.Address(s0)
    sw t1, :W.Address(s1)
    lw t2, :Read.Mode(s0)
    sw t2, :W.Mode(s1)
    lw t2, :Read.Place(s0)
    sw t2, :W.Place(s1)
    sw zero, :W.Done(s1)
    beq t0, zero, :ReadUnaligned.go
    addu t2, zero, zero

    subu t2, zero, t1
    andi t2, t2, 15

    ReadUnaligned.go:
        sw t2, :W.Skip(s1)
        call ReadAll()
        lw t0, :W.Over(s1)                  // ReadAll copied them to Ends.Tail
        beq t0, zero, :ReadUnaligned.ends
        lw t1, :W.Address(s1)

        sw t0, :Ends.TailSize(s2)
        sw t1, :Ends.TailAddress(s2)

    ReadUnaligned.ends:
        lw a1, :Read.Ends(s0)
        beq a1, zero, :ReadUnaligned.end
        nop

        call SendData(s2, a1, :Ends.Bytes)

    ReadUnaligned.end:
        lw v0, :W.Done(s1)
}


//------------------------------------------------------------------------------
// ReadAll(): what Work says. While a half goes to the EE the disc fills the other one.
//------------------------------------------------------------------------------
fnc ReadAll(void) \s0,s1,s2,s3,s4
{
    setreg s0, :Work
    sw zero, :W.Over(s0)
    addiu t0, zero, :Half.Bytes
    lw t1, :W.Bytes(s0)
    divu t0, t1
    mflo t0
    sw t0, :W.Most(s0)
    s1 = 0                                  // half (0 or 4)
    call StartHalf(s1)
    s2 = v0                                 // sectors on their way

    ReadAll.next:
        blez s2, :ReadAll.end
        nop

        jal :CdSync
        addu a0, zero, zero

        jal :CdGetError
        nop

        bne v0, zero, :ReadAll.end
        addu s3, s2, zero

        lw t0, :W.Bytes(s0)
        multu s3, t0
        mflo s3                             // bytes in this half
        xori s4, s1, 4
        call StartHalf(s4)
        s2 = v0
        call Deliver(s1, s3)
        addu s1, s4, zero
        lw t0, :W.Done(s0)
        addu t0, t0, s3
        sw t0, :W.Done(s0)
        lw a1, :W.Place(s0)
        beq a1, zero, :ReadAll.next
        nop

        setreg a0, :Progress
        sw t0, $0(a0)
        call SendData(a0, a1, 16)
        beq zero, zero, :ReadAll.next
        nop

    ReadAll.end:
        lw a2, :W.Over(s0)
        beq a2, zero, :ReadAll.done
        nop

        setreg a1, :Halves                  // they wait in front of this half
        addu a1, a1, s1
        lw a1, $0(a1)
        addiu a1, a1, :Half.Front
        subu a1, a1, a2
        setreg a0, :Ends.TailPlace
        jal :MemCopy
        nop

    ReadAll.done:
        nop
}


//------------------------------------------------------------------------------
// StartHalf(half): sectors that are read into it now; 0 = nothing left, or an error
//------------------------------------------------------------------------------
fnc StartHalf(EE a0) \s0,s1,s2,s3
{
    setreg s0, :Work
    lw s1, :W.Left(s0)
    bne s1, zero, :StartHalf.some
    lw t0, :W.Done(s0)

    bne t0, zero, :StartHalf.none           // a read of nothing is up to the drive
    lw t0, :W.Over(s0)

    beq a0, zero, :StartHalf.some
    nop

    StartHalf.none:
        return 0

    StartHalf.some:
        setreg s2, :Halves
        addu s2, s2, a0
        lw s2, $0(s2)
        addiu s2, s2, :Half.Front
        lw t0, :W.Most(s0)
        sltu t1, t0, s1
        beq t1, zero, :StartHalf.count
        addiu s3, zero, 200                 // tries, while somebody else has the drive

        addu s1, t0, zero

    StartHalf.count:
        lw a0, :W.Sector(s0)
        addu a1, s1, zero
        addu a2, s2, zero
        lw t9, :W.Function(s0)
        jalr t9
        addiu a3, s0, :W.Mode

        bne v0, zero, :StartHalf.started
        addiu s3, s3, -1

        beq s3, zero, :StartHalf.none
        nop

        jal :CdSync
        addu a0, zero, zero

        jal :DelayThread
        addiu a0, zero, 1000

        beq zero, zero, :StartHalf.count
        nop

    StartHalf.started:
        lw t0, :W.Sector(s0)
        addu t0, t0, s1
        sw t0, :W.Sector(s0)
        lw t0, :W.Left(s0)
        subu t0, t0, s1
        sw t0, :W.Left(s0)
        if (s1 == zero)
        {
            jal :CdSync
            addu a0, zero, zero

            s1 = 0
        }

        return s1
}


//------------------------------------------------------------------------------
// Deliver(half, bytes): sends them on, behind those that were left over. What does not
// fill 16 bytes goes in front of the other half.
//------------------------------------------------------------------------------
fnc Deliver(EE a0, EE a1) \s0,s1,s2,s3
{
    setreg s0, :Work
    s3 = a0
    s2 = a1
    setreg s1, :Halves
    addu s1, s1, a0
    lw s1, $0(s1)
    addiu s1, s1, :Half.Front
    lw a2, :W.Skip(s0)
    beq a2, zero, :Deliver.over
    nop

    sw zero, :W.Skip(s0)                    // the head
    setreg t0, :Ends
    sw a2, :Ends.HeadSize(t0)
    lw t1, :W.Address(s0)
    sw t1, :Ends.HeadAddress(t0)
    addu t1, t1, a2
    sw t1, :W.Address(s0)
    addu a1, s1, zero
    addu s1, s1, a2
    subu s2, s2, a2
    jal :MemCopy
    addiu a0, t0, :Ends.Head

    Deliver.over:
        lw t0, :W.Over(s0)
        subu s1, s1, t0
        addu s2, s2, t0
        andi t0, s1, 3                      // DMA starts at a word
        beq t0, zero, :Deliver.send
        nop

        addu a1, s1, zero
        subu s1, s1, t0
        addu a0, s1, zero
        jal :MemMove
        addu a2, s2, zero

    Deliver.send:
        srl a2, s2, 4
        sll a2, a2, 4
        beq a2, zero, :Deliver.rest
        lw a1, :W.Address(s0)

        addu t0, a1, a2
        sw t0, :W.Address(s0)
        subu s2, s2, a2
        addu a0, s1, zero
        addu s1, s1, a2
        call SendData(a0, a1, a2)

    Deliver.rest:
        sw s2, :W.Over(s0)
        beq s2, zero, :Deliver.end
        xori t0, s3, 4

        setreg a0, :Halves
        addu a0, a0, t0
        lw a0, $0(a0)
        addiu a0, a0, :Half.Front
        subu a0, a0, s2
        addu a1, s1, zero
        jal :MemCopy
        addu a2, s2, zero

    Deliver.end:
        nop
}


//------------------------------------------------------------------------------
// DoReadChain(request): 64 entries of sector, count and address up to one of $ffffffff;
// bit 0 of an address: in IOP memory. Entry 65 has the mode and Read.Place.
//------------------------------------------------------------------------------
fnc DoReadChain(EE a0) \s0,s1,s2
{
    s0 = a0
    setreg s1, :Work
    setreg t0, :CdRead
    sw t0, :W.Function(s1)
    lw a0, $30c(s0)
    sw a0, :W.Mode(s1)
    call SectorBytes(a0)
    sw v0, :W.Bytes(s1)
    lw t0, $310(s0)
    sw t0, :W.Place(s1)
    addiu s2, s0, $300

    DoReadChain.next:
        lw t0, $0(s0)
        addiu t1, zero, -1
        beq t0, t1, :DoReadChain.end
        lw t2, $4(s0)

        beq t2, t1, :DoReadChain.end
        lw t3, $8(s0)

        beq t3, t1, :DoReadChain.end
        andi t1, t3, 1

        beq t2, zero, :DoReadChain.after
        nop

        bne t1, zero, :DoReadChain.iop
        nop

        sw t0, :W.Sector(s1)
        sw t2, :W.Left(s1)
        sw t3, :W.Address(s1)
        sw zero, :W.Done(s1)
        sw zero, :W.Skip(s1)
        call ReadAll()
        beq zero, zero, :DoReadChain.check
        nop

    DoReadChain.iop:
        addu a0, t0, zero
        addu a1, t2, zero
        addiu a2, t3, -1
        jal :CdRead
        addiu a3, s1, :W.Mode

        jal :CdSync
        addu a0, zero, zero

    DoReadChain.check:
        jal :CdGetError
        nop

        bne v0, zero, :DoReadChain.end
        nop

    DoReadChain.after:
        addiu s0, s0, 12
        bne s0, s2, :DoReadChain.next
        nop

    DoReadChain.end:
        return 1
}


//==============================================================================
// Streams
//==============================================================================

//------------------------------------------------------------------------------
fnc DoStream(EE a0)                                     // sector, count, address, command, mode
{
    lw t0, $c(a0)
    sltiu t1, t0, 10
    beq t1, zero, :DoStream.none
    sll t0, t0, 2

    setreg t1, :Streams
    addu t0, t0, t1
    lw t9, $0(t0)
    jalr t9
    nop

    beq zero, zero, :DoStream.end
    nop

    DoStream.none:
        addu v0, zero, zero

    DoStream.end:
        nop
}

Streams:
    hexcode :Nothing                        // 0
    hexcode :StreamStart                    // 1
    hexcode :StreamRead                     // 2
    hexcode :CdStStop                       // 3
    hexcode :StreamSeek                     // 4
    hexcode :StreamInit                     // 5
    hexcode :CdStStat                       // 6
    hexcode :CdStPause                      // 7
    hexcode :CdStResume                     // 8
    hexcode :StreamSeek                     // 9


//------------------------------------------------------------------------------
StreamStart:
    addiu a1, a0, $10
    j :CdStStart
    lw a0, $0(a0)


//------------------------------------------------------------------------------
StreamSeek:
    j :CdStSeek
    lw a0, $0(a0)


//------------------------------------------------------------------------------
StreamInit:                                 // sectors, banks, address in IOP memory
    lw a1, $4(a0)
    lw a2, $8(a0)
    j :CdStInit
    lw a0, $0(a0)


//------------------------------------------------------------------------------
// StreamRead(request): sectors that are there now, up to the count; the drive's error in
// the upper half
//------------------------------------------------------------------------------
fnc StreamRead(EE a0) \s0,s1,s2,s3
{
    lw s0, $4(a0)
    lw s1, $8(a0)
    s2 = 0
    setreg s3, :Work
    sw zero, :W.Done(s3)

    StreamRead.next:
        subu a0, s0, s2
        beq a0, zero, :StreamRead.end
        slti t0, a0, 8

        bne t0, zero, :StreamRead.count
        nop

        addiu a0, zero, 8

    StreamRead.count:
        setreg a1, :Halves
        lw a1, $0(a1)
        addu a2, zero, zero
        jal :CdStRead
        addiu a3, s3, :W.Done               // the error

        beq v0, zero, :StreamRead.end
        nop

        addu s2, s2, v0
        sll a2, v0, 11
        setreg a0, :Halves
        lw a0, $0(a0)
        addu a1, s1, zero
        addu s1, s1, a2
        call SendData(a0, a1, a2)
        beq zero, zero, :StreamRead.next
        nop

    StreamRead.end:
        lw t0, :W.Done(s3)
        sll t0, t0, 16
        or v0, s2, t0
}


//------------------------------------------------------------------------------
// Sends memory to the EE and waits until it is there: address, EE address, size
//------------------------------------------------------------------------------
fnc SendData(EE a0, EE a1, EE a2) \s0
{
    setreg t0, :Transfer
    sw a0, $0(t0)
    sw a1, $4(t0)
    sw a2, $8(t0)
    sw zero, $c(t0)

    SendData.start:                         // 0: no room in the queue yet
        setreg a0, :State
        jal :CpuSuspend
        nop

        setreg a0, :Transfer
        jal :SetDma
        addiu a1, zero, 1

        addu s0, v0, zero
        setreg t0, :State
        jal :CpuResume
        lw a0, $0(t0)

        beq s0, zero, :SendData.start
        nop

    SendData.wait:
        jal :DmaStat
        addu a0, s0, zero

        bgez v0, :SendData.wait
        nop
}


//------------------------------------------------------------------------------
// Library table; an entry is found by its place, counted from 0
//------------------------------------------------------------------------------
Library:
    hexcode $41c00000
    hexcode 0
    hexcode $00000101
    hexcode $64766463                       // "cdvdfsv"
    hexcode $00767366
    hexcode :Nothing                        // 0
    hexcode :Nothing                        // 1
    hexcode :Nothing                        // 2
    hexcode :Nothing                        // 3
    hexcode :Nothing                        // 4
    hexcode :SetPriority                    // 5
    hexcode 0


//==============================================================================
// Memory
//==============================================================================

Halves:                                     // addresses of the two
    addradd 4

Transfer:                                   // address, EE address, size, attributes
    addradd 12

State:                                      // interrupts before CpuSuspend
    hexcode 0

memalign 16
Work:
    addradd 44

memalign 16
Progress:                                   // W.Done on its way to the EE
    addradd 12

Ends:
    addradd 28

Ends.TailPlace:
    addradd 12

SearchFile:
    addradd 32

StartQueue:
    addradd 28

ControlQueue:
    addradd 28

DiscQueue:
    addradd 28

memalign 16
StartAnswer:
    addradd 12

DiscAnswer:
    addradd 44

ControlAnswer:                              // result, status, up to 1020 bytes
    addradd 1036

memalign 16
StartData:                                  // server, then the request
    addradd 92

ReadyData:
    addradd 92

ReadyData2:                                 // later libraries ask here
    addradd 92

ControlData:                                // the largest are blocks for the settings
    addradd 1116

DiscData:                                   // the largest is a chain of 66 entries
    addradd 876

SearchData:
    addradd 380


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
    hexcode $6d737973                       // "sysmem"
    hexcode $00006d65

AllocMemory:
    hexcode $03e00008
    hexcode $24000004
    hexcode 0
    hexcode 0

    hexcode $41e00000
    hexcode 0
    hexcode $00000101
    hexcode $72746e69                       // "intrman"
    hexcode $006e616d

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
    hexcode $63737973                       // "sysclib"
    hexcode $0062696c

MemCopy:
    hexcode $03e00008
    hexcode $2400000c

MemMove:
    hexcode $03e00008
    hexcode $2400000d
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

GetThreadId:
    hexcode $03e00008
    hexcode $24000014

DelayThread:
    hexcode $03e00008
    hexcode $24000021
    hexcode 0
    hexcode 0

    hexcode $41e00000
    hexcode 0
    hexcode $00000101
    hexcode $6d666973                       // "sifman"
    hexcode $00006e61

SetDma:
    hexcode $03e00008
    hexcode $24000007

DmaStat:
    hexcode $03e00008
    hexcode $24000008
    hexcode 0
    hexcode 0

    hexcode $41e00000
    hexcode 0
    hexcode $00000101
    hexcode $63666973                       // "sifcmd"
    hexcode $0000646d

InitRpc:
    hexcode $03e00008
    hexcode $2400000e

RegisterRpc:
    hexcode $03e00008
    hexcode $24000011

SetRpcQueue:
    hexcode $03e00008
    hexcode $24000013

RpcLoop:
    hexcode $03e00008
    hexcode $24000016
    hexcode 0
    hexcode 0

    hexcode $41e00000
    hexcode 0
    hexcode $00000101
    hexcode $64766463                       // "cdvdman"
    hexcode $006e616d

CdInit:
    hexcode $03e00008
    hexcode $24000004

CdStandby:
    hexcode $03e00008
    hexcode $24000005

CdRead:
    hexcode $03e00008
    hexcode $24000006

CdSeek:
    hexcode $03e00008
    hexcode $24000007

CdGetError:
    hexcode $03e00008
    hexcode $24000008

CdGetToc:
    hexcode $03e00008
    hexcode $24000009

CdSync:
    hexcode $03e00008
    hexcode $2400000b

CdGetDiskType:
    hexcode $03e00008
    hexcode $2400000c

CdDiskReady:
    hexcode $03e00008
    hexcode $2400000d

CdTrayReq:
    hexcode $03e00008
    hexcode $2400000e

CdStop:
    hexcode $03e00008
    hexcode $2400000f

CdReadRaw:
    hexcode $03e00008
    hexcode $24000014

CdRI:
    hexcode $03e00008
    hexcode $24000016

CdWI:
    hexcode $03e00008
    hexcode $24000017

CdReadClock:
    hexcode $03e00008
    hexcode $24000018

CdWriteClock:
    hexcode $03e00008
    hexcode $24000019

CdReadNvm:
    hexcode $03e00008
    hexcode $2400001a

CdWriteNvm:
    hexcode $03e00008
    hexcode $2400001b

CdStatus:
    hexcode $03e00008
    hexcode $2400001c

CdApplySCmd:
    hexcode $03e00008
    hexcode $2400001d

CdSetHDMode:
    hexcode $03e00008
    hexcode $2400001e

CdOpenConfig:
    hexcode $03e00008
    hexcode $2400001f

CdCloseConfig:
    hexcode $03e00008
    hexcode $24000020

CdReadConfig:
    hexcode $03e00008
    hexcode $24000021

CdWriteConfig:
    hexcode $03e00008
    hexcode $24000022

CdDecSet:
    hexcode $03e00008
    hexcode $24000024

CdPause:
    hexcode $03e00008
    hexcode $24000026

CdBreak:
    hexcode $03e00008
    hexcode $24000027

CdReadAudio:
    hexcode $03e00008
    hexcode $24000028

CdReadConsoleId:
    hexcode $03e00008
    hexcode $24000029

CdWriteConsoleId:
    hexcode $03e00008
    hexcode $2400002a

CdMV:
    hexcode $03e00008
    hexcode $2400002b

CdCtrlADout:
    hexcode $03e00008
    hexcode $2400002d

CdForbidDVDP:
    hexcode $03e00008
    hexcode $24000034

CdReadSubQ:
    hexcode $03e00008
    hexcode $24000035

CdApplyNCmd:
    hexcode $03e00008
    hexcode $24000036

CdAutoAdjust:
    hexcode $03e00008
    hexcode $24000037

CdStInit:
    hexcode $03e00008
    hexcode $24000038

CdStRead:
    hexcode $03e00008
    hexcode $24000039

CdStSeek:
    hexcode $03e00008
    hexcode $2400003a

CdStStart:
    hexcode $03e00008
    hexcode $2400003b

CdStStat:
    hexcode $03e00008
    hexcode $2400003c

CdStStop:
    hexcode $03e00008
    hexcode $2400003d

CdRM:
    hexcode $03e00008
    hexcode $24000040

CdWM:
    hexcode $03e00008
    hexcode $24000041

CdStPause:
    hexcode $03e00008
    hexcode $24000043

CdStResume:
    hexcode $03e00008
    hexcode $24000044

CdForbidRead:
    hexcode $03e00008
    hexcode $24000045

CdBootCertify:
    hexcode $03e00008
    hexcode $24000046

CdSpinCtrl:
    hexcode $03e00008
    hexcode $24000047

CdBlueLed:
    hexcode $03e00008
    hexcode $24000048

CdCancelPowerOff:
    hexcode $03e00008
    hexcode $24000049

CdPowerOff:
    hexcode $03e00008
    hexcode $2400004a

CdMmode:
    hexcode $03e00008
    hexcode $2400004b

CdSetTimeout:
    hexcode $03e00008
    hexcode $24000051

CdDualInfo:
    hexcode $03e00008
    hexcode $24000053

CdLayerSearchFile:
    hexcode $03e00008
    hexcode $24000054
    hexcode 0
    hexcode 0
