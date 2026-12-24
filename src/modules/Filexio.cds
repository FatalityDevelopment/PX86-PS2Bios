/*******************************************************************************
 FILEXIO - the EE uses every call of ioman (SIF server $0b0b0b00)

 Names are fields of 512 bytes, data that the EE wants back goes to its address by DMA.
 ******************************************************************************/

ModuleId:
    hexcode :ModuleId.name
    hexcode $00000100

string ModuleId.name "FILEXIO_service"


//------------------------------------------------------------------------------
define Error.Memory     -12                 // results
define Error.Argument   -22

define Path             512                 // room for a name
define Data             2048                // for data of devctl and ioctl2

define Args.File        $00                 // requests to read and to write
define Args.Address     $04                 // on the EE
define Args.Size        $08
define Args.Ends        $0c                 // read: where the EE wants the ends
define Args.Head        $0c                 // write: how many bytes come along
define Args.HeadBytes   $10

define Ends.HeadSize    $00                 // bytes in front of and behind the part that lies
define Ends.TailSize    $04                 // on whole 64 bytes; the EE copies them itself
define Ends.HeadAddress $08
define Ends.TailAddress $0c
define Ends.Bytes       $90

define List.Bytes       192                 // of a folder or of the devices


//==============================================================================
// Start
//==============================================================================

fnc Start(void)
{
    setreg a0, :ServerParam
    jal :CreateThread
    nop

    if (v0 < 0)
    {
        return 1
    }

    addu a0, v0, zero
    jal :StartThread
    addu a1, zero, zero

    return 0
}

ServerParam:                                // attributes, option, entry, stack size, priority
    hexcode $02000000
    hexcode 0
    hexcode :Server
    hexcode $1000
    hexcode $28


//------------------------------------------------------------------------------
fnc Server(void)
{
    setreg a0, $4000
    call SetBuffer(a0)
    jal :InitRpc
    addu a0, zero, zero

    jal :GetThreadId
    nop

    setreg a0, :Queue
    jal :SetRpcQueue
    addu a1, v0, zero

    addiu sp, sp, -$20                      // server, number, function, buffer, cancel, buffer, queue
    sw zero, $10(sp)
    sw zero, $14(sp)
    setreg t0, :Queue
    sw t0, $18(sp)
    setreg a0, :ServerData
    setreg a1, $0b0b0b00
    setreg a2, :Answer
    setreg a3, :Request
    jal :RegisterRpc
    nop

    addiu sp, sp, $20
    setreg a0, :Queue
    jal :RpcLoop
    nop
}


//------------------------------------------------------------------------------
// Answer(function, request, size): address of the answer: one word, two for lseek64; 0 for
// an unknown function
//------------------------------------------------------------------------------
fnc Answer(EE a0, EE a1, EE a2)
{
    addiu t0, a0, -1
    sltiu t1, t0, 32
    beq t1, zero, :Answer.none
    sll t0, t0, 2

    setreg t1, :Functions
    addu t0, t0, t1
    lw t9, $0(t0)
    jalr t9
    addu a0, a1, zero

    setreg t0, :Result
    sw v0, $0(t0)
    sw v1, $4(t0)
    beq zero, zero, :Answer.end
    addu v0, t0, zero

    Answer.none:
        addu v0, zero, zero

    Answer.end:
        nop
}

Functions:                                  // a0 = request
    hexcode :DoOpenDir                      // 1
    hexcode :DoReadDir                      // 2
    hexcode :DoCloseDir                     // 3
    hexcode :DoMount                        // 4
    hexcode :DoUnmount                      // 5
    hexcode :DoList                         // 6
    hexcode :DoStop                         // 7
    hexcode :DoCopy                         // 8
    hexcode :DoOpen                         // 9
    hexcode :DoClose                        // 10
    hexcode :DoRead                         // 11
    hexcode :DoWrite                        // 12
    hexcode :DoLseek                        // 13
    hexcode :DoIoctl                        // 14
    hexcode :DoRemoveDir                    // 15
    hexcode :DoGetStat                      // 16
    hexcode :DoChangeStat                   // 17
    hexcode :DoFormat                       // 18
    hexcode :DoAddDrv                       // 19
    hexcode :DoDelDrv                       // 20
    hexcode :DoRename                       // 21
    hexcode :DoChangeDir                    // 22
    hexcode :DoSync                         // 23
    hexcode :DoDevctl                       // 24
    hexcode :DoLink                         // 25
    hexcode :DoReadLink                     // 26
    hexcode :DoIoctl2                       // 27
    hexcode :DoLseek64                      // 28
    hexcode :DoMakeDir                      // 29
    hexcode :DoRemove                       // 30
    hexcode :DoDevices                      // 31
    hexcode :DoSetBuffer                    // 32


//==============================================================================
// Requests that go to ioman as they are
//==============================================================================

DoOpenDir:
    j :OpenDir
    addu a1, zero, zero


//------------------------------------------------------------------------------
DoCloseDir:
    j :CloseDir
    lw a0, $0(a0)


//------------------------------------------------------------------------------
fnc DoMount(EE a0)                                      // partition, name, flags
{
    addiu sp, sp, -$18
    sw zero, $10(sp)
    lw a2, $400(a0)
    addu a1, a0, zero
    addiu a0, a0, :Path
    jal :Mount
    addu a3, zero, zero

    addiu sp, sp, $18
}


//------------------------------------------------------------------------------
DoUnmount:
    j :Unmount
    nop


//------------------------------------------------------------------------------
DoStop:                                     // the server stays, another program may want it
    jr ra
    addu v0, zero, zero


//------------------------------------------------------------------------------
DoOpen:                                     // name, flags, mode
    lw a1, $200(a0)
    j :Open
    lw a2, $204(a0)


//------------------------------------------------------------------------------
DoClose:
    j :Close
    lw a0, $0(a0)


//------------------------------------------------------------------------------
DoLseek:                                    // file, offset, from where
    lw a1, $4(a0)
    lw a2, $8(a0)
    j :Lseek
    lw a0, $0(a0)


//------------------------------------------------------------------------------
fnc DoLseek64(EE a0)                                    // file, offset (64 bits), from where
{
    addiu sp, sp, -$18
    lw t0, $c(a0)
    sw t0, $10(sp)
    lw a2, $4(a0)
    lw a3, $8(a0)
    jal :Lseek64
    lw a0, $0(a0)

    addiu sp, sp, $18
}


//------------------------------------------------------------------------------
DoIoctl:                                    // file, data (1 KB), command
    lw a1, $404(a0)
    addiu a2, a0, 4
    j :Ioctl
    lw a0, $0(a0)


//------------------------------------------------------------------------------
DoRemove:
    j :Remove
    nop


//------------------------------------------------------------------------------
DoMakeDir:                                  // name, mode
    j :MakeDir
    lw a1, $200(a0)


//------------------------------------------------------------------------------
DoRemoveDir:
    j :RemoveDir
    nop


//------------------------------------------------------------------------------
DoRename:                                   // old, new
    j :Rename
    addiu a1, a0, :Path


//------------------------------------------------------------------------------
DoLink:                                     // text, name
    j :SymbolicLink
    addiu a1, a0, :Path


//------------------------------------------------------------------------------
DoChangeDir:
    j :ChangeDir
    nop


//------------------------------------------------------------------------------
DoSync:                                     // device, flags
    j :Sync
    lw a1, $200(a0)


//------------------------------------------------------------------------------
fnc DoFormat(EE a0)                                     // device (128), partition, data (512), bytes
{
    addiu a1, a0, 128
    addiu a2, a0, 640
    lw a3, $480(a0)
    lbu t0, $0(a1)
    bne t0, zero, :DoFormat.data            // no name: the EE had no partition to give
    nop

    addu a1, zero, zero

    DoFormat.data:
        bgtz a3, :DoFormat.do
        nop

        addu a2, zero, zero
        addu a3, zero, zero

    DoFormat.do:
        jal :Format
        nop
}


//------------------------------------------------------------------------------
DoAddDrv:                                   // a device in IOP memory
    j :AddDrv
    lw a0, $0(a0)


//------------------------------------------------------------------------------
DoDelDrv:                                   // name
    j :DelDrv
    nop


//==============================================================================
// Requests whose result goes to the EE
//==============================================================================

//------------------------------------------------------------------------------
fnc DoReadDir(EE a0) \s0,s1,s2                          // file, EE address
{
    s0 = a0
    lw s2, $4(a0)
    setreg a1, :Entry
    addiu a1, a1, 24                        // so that an old form fits when it grows
    jal :ReadDir
    lw a0, $0(a0)

    s1 = v0
    if (s1 < 0)
    {
        return s1
    }

    lw a0, $0(s0)
    jal :GetDeviceType
    nop

    srl t0, v0, 28
    andi t0, t0, 1
    bne t0, zero, :DoReadDir.new
    nop

    setreg a0, :Entry                       // 40 bytes and the name become 64 and the name
    addiu a1, a0, 24
    jal :CopyMemory
    addiu a2, zero, 40

    call Grow(:Entry)
    call SendData(:Entry, s2, 320)
    return s1

    DoReadDir.new:
        setreg a0, :Entry
        addiu a0, a0, 24
        call SendData(a0, s2, 320)
        return s1
}


//------------------------------------------------------------------------------
// Grow(iox_stat_t): values of a device with the short form get what is new in the long one
//------------------------------------------------------------------------------
fnc Grow(EE a0)
{
    lw t0, $0(a0)
    andi t1, t0, 7                          // the rights count for everybody
    sll t2, t1, 3
    or t1, t1, t2
    sll t2, t2, 3
    or t1, t1, t2
    andi t2, t0, $20
    beq t2, zero, :Grow.file
    andi t2, t0, $10

    ori t1, t1, $1000

    Grow.file:
        beq t2, zero, :Grow.link
        andi t2, t0, $8

        ori t1, t1, $2000

    Grow.link:
        beq t2, zero, :Grow.mode
        nop

        ori t1, t1, $4000

    Grow.mode:
        sw t1, $0(a0)
        sw zero, $28(a0)
        sw zero, $2c(a0)
        sw zero, $30(a0)
        sw zero, $34(a0)
        sw zero, $38(a0)
        sw zero, $3c(a0)
}


//------------------------------------------------------------------------------
fnc DoGetStat(EE a0) \s0,s1,s2                          // name, EE address
{
    s0 = a0
    lw s2, $200(a0)
    setreg a0, :Entry                       // not every device fills it
    addu a1, zero, zero
    jal :FillMemory
    addiu a2, zero, 64

    addu a0, s0, zero
    setreg a1, :Entry
    jal :GetStat
    nop

    s1 = v0
    if (s1 >= 0)
    {
        call IsLong(s0)
        if (v0 == zero)
        {
            call Grow(:Entry)
        }

        call SendData(:Entry, s2, 64)
    }

    return s1
}


//------------------------------------------------------------------------------
fnc DoChangeStat(EE a0) \s0                             // name, EE address, which
{
    s0 = a0
    lw a1, $200(a0)
    addiu a2, zero, 64
    setreg a0, :Entry
    call FetchData(a0, a1, a2)
    if (v0 < 0)
    {
        return v0
    }

    call IsLong(s0)
    if (v0 == zero)
    {
        setreg t0, :Entry                   // the mode in the short form
        lw t1, $0(t0)
        srl t2, t1, 3
        srl t3, t1, 6
        or t2, t2, t3
        or t2, t2, t1
        andi t2, t2, 7
        srl t3, t1, 7                       // $1000 to $20
        andi t3, t3, $20
        or t2, t2, t3
        srl t3, t1, 9
        andi t3, t3, $10
        or t2, t2, t3
        sw t2, $0(t0)
    }

    addu a0, s0, zero
    setreg a1, :Entry
    jal :ChangeStat
    lw a2, $204(s0)
}


//------------------------------------------------------------------------------
// IsLong(name): 1 if its device has the long form of stat, 0 if not
//------------------------------------------------------------------------------
fnc IsLong(EE a0)
{
    lbu t0, $0(a0)
    addiu t1, zero, 32
    beq t0, t1, :IsLong.start
    addiu a0, a0, 1

    addiu a0, a0, -1
    addiu sp, sp, -$18
    sw a0, $10(sp)
    jal :GetDevices
    nop

    lw a0, $10(sp)
    addiu sp, sp, $18
    addiu t9, v0, 128

    IsLong.next:
        lw t0, $0(v0)
        beq t0, zero, :IsLong.skip
        nop

        lw t1, $0(t0)
        addu t2, a0, zero

    IsLong.letter:
        lbu t3, $0(t1)
        lbu t4, $0(t2)
        beq t3, zero, :IsLong.found
        addiu t1, t1, 1

        beq t3, t4, :IsLong.letter
        addiu t2, t2, 1

    IsLong.skip:
        addiu v0, v0, 4
        bne v0, t9, :IsLong.next
        nop

        return 0

    IsLong.found:                           // the unit's digits or : have to follow
        addiu t3, zero, 58
        beq t4, t3, :IsLong.type
        addiu t4, t4, -48

        sltiu t4, t4, 10
        beq t4, zero, :IsLong.skip
        nop

    IsLong.type:
        lw v0, $4(t0)
        srl v0, v0, 28
        andi v0, v0, 1
        beq zero, zero, :IsLong.end
        nop

    IsLong.start:
        call IsLong(a0)

    IsLong.end:
        nop
}


//------------------------------------------------------------------------------
fnc DoReadLink(EE a0) \s0,s1,s2                         // name, EE address, bytes
{
    lw s1, $200(a0)
    lw s2, $204(a0)
    sltiu t0, s2, :Data
    if (t0 == zero)
    {
        addiu s2, zero, :Data
    }

    setreg a1, :Entry
    jal :ReadLink
    addu a2, s2, zero

    s0 = v0
    if (s0 >= 0)
    {
        setreg a0, :Entry
        addu t0, a0, s0
        addu a2, s0, zero
        beq s0, s2, :DoReadLink.send
        nop

        sb zero, $0(t0)
        addiu a2, a2, 1

    DoReadLink.send:
        call SendData(a0, s1, a2)
    }

    return s0
}


//------------------------------------------------------------------------------
// What devctl and ioctl2 give goes to the EE with its address and size in front: the EE
// copies it from there, also after an error, when there is nothing
//------------------------------------------------------------------------------
fnc DoDevctl(EE a0) \s0,s1                              // name, data (2 KB each), command, bytes,
{                                                       // EE address, bytes, where it goes first
    s0 = a0
    addiu sp, sp, -$18
    jal :ClearOut
    nop

    setreg t0, :Out
    addiu t0, t0, 8
    sw t0, $10(sp)
    lw t0, $100c(s0)
    sw t0, $14(sp)
    addu a0, s0, zero
    lw a1, $1000(s0)
    addiu a2, s0, :Data
    jal :Devctl
    lw a3, $1004(s0)

    addiu sp, sp, $18
    addiu a0, s0, $1008
    call SendOut(a0, v0)
}


//------------------------------------------------------------------------------
fnc DoIoctl2(EE a0) \s0,s1                              // file, data (2 KB), then the same
{
    s0 = a0
    addiu sp, sp, -$18
    jal :ClearOut
    nop

    setreg t0, :Out
    addiu t0, t0, 8
    sw t0, $10(sp)
    lw t0, $810(s0)
    sw t0, $14(sp)
    lw a0, $0(s0)
    lw a1, $804(s0)
    addiu a2, s0, 4
    jal :Ioctl2
    lw a3, $808(s0)

    addiu sp, sp, $18
    addiu a0, s0, $80c
    call SendOut(a0, v0)
}


//------------------------------------------------------------------------------
ClearOut:                                   // the EE gets no left over bytes
    setreg t0, :Out
    addiu t1, t0, 2064

    ClearOut.next:
        sw zero, $0(t0)
        addiu t0, t0, 4
        bne t0, t1, :ClearOut.next
        nop

        jr ra
        nop


//------------------------------------------------------------------------------
// SendOut({EE address, bytes, where it goes first}, result): the result
//------------------------------------------------------------------------------
fnc SendOut(EE a0, EE a1) \s0
{
    s0 = a1
    lw a2, $4(a0)
    beq a2, zero, :SendOut.end
    nop

    setreg t0, :Out
    lw t1, $0(a0)
    sw t1, $0(t0)
    addu t2, a2, zero
    bgez s0, :SendOut.size
    nop

    addu t2, zero, zero

    SendOut.size:
        sw t2, $4(t0)
        lw a1, $8(a0)
        addiu a2, t2, 23
        srl a2, a2, 4
        sll a2, a2, 4
        addu a0, t0, zero
        call SendData(a0, a1, a2)

    SendOut.end:
        return s0
}


//==============================================================================
// Lists
//==============================================================================

//------------------------------------------------------------------------------
// The names of a folder: size, kind (the low byte of the short form: $20 folder, $10 file),
// name (128 characters), 192 bytes each. How many
//------------------------------------------------------------------------------
fnc DoList(EE a0) \s0,s1,s2,s3,s4                       // name, EE address, entries
{
    lw s1, $200(a0)
    lw s2, $204(a0)
    jal :OpenDir
    addu a1, zero, zero

    if (v0 < 0)
    {
        return v0
    }

    s0 = v0
    addu s3, zero, zero
    addu a0, s0, zero
    jal :GetDeviceType
    nop

    srl t0, v0, 28
    andi s4, t0, 1

    DoList.next:
        beq s3, s2, :DoList.end
        nop

        setreg a1, :Entry
        addu a0, s0, zero
        jal :ReadDir
        addiu a1, a1, 24

        blez v0, :DoList.end
        nop

        setreg a0, :Entry
        addiu a1, a0, 24
        bne s4, zero, :DoList.long
        nop

        jal :CopyMemory
        addiu a2, zero, 40

        call Grow(:Entry)
        setreg a1, :Entry
        beq zero, zero, :DoList.make
        nop

    DoList.long:
        setreg a1, :Entry
        addiu a1, a1, 24

    DoList.make:
        setreg t0, :Line
        lw t1, $8(a1)
        sw t1, $0(t0)
        lw t1, $0(a1)
        srl t1, t1, 12
        addiu t2, zero, $20
        addiu t3, zero, 1
        beq t1, t3, :DoList.kind
        nop

        addiu t2, zero, $10
        addiu t3, zero, 2
        beq t1, t3, :DoList.kind
        nop

        addiu t2, zero, $08

    DoList.kind:
        sb t2, $4(t0)
        addiu a0, t0, 5
        addiu a1, a1, 64
        call CopyName(a0, a1, 129)
        sll t0, s3, 7
        sll t1, s3, 6
        addu a1, t0, t1
        addu a1, a1, s1
        setreg a0, :Line
        addiu a2, zero, :List.Bytes
        call SendData(a0, a1, a2)
        beq zero, zero, :DoList.next
        addiu s3, s3, 1

    DoList.end:
        jal :CloseDir
        addu a0, s0, zero

        return s3
}


//------------------------------------------------------------------------------
fnc CopyName(EE a0, EE a1, EE a2)                       // to, from, room; the rest is cleared
{
    addiu a2, a2, -1

    CopyName.next:
        lbu t0, $0(a1)
        beq t0, zero, :CopyName.clear
        nop

        addiu a1, a1, 1

    CopyName.clear:
        sb t0, $0(a0)
        addiu a2, a2, -1
        bne a2, zero, :CopyName.next
        addiu a0, a0, 1

        sb zero, $0(a0)
}


//------------------------------------------------------------------------------
// The devices of ioman: name (16), type, version, description (128), 192 bytes each
//------------------------------------------------------------------------------
fnc DoDevices(EE a0) \s0,s1,s2,s3,s4                    // EE address, entries
{
    lw s1, $0(a0)
    lw s2, $4(a0)
    jal :GetDevices
    addu s3, zero, zero

    s0 = v0
    addiu s4, v0, 128

    DoDevices.next:
        beq s3, s2, :DoDevices.end
        nop

        lw t0, $0(s0)
        beq t0, zero, :DoDevices.skip
        nop

        lw t1, $4(t0)
        lw t2, $8(t0)
        setreg t3, :Line
        sw t1, $10(t3)
        sw t2, $14(t3)
        lw a1, $0(t0)
        addu a0, t3, zero
        call CopyName(a0, a1, 16)
        lw t0, $0(s0)
        lw a1, $c(t0)
        bne a1, zero, :DoDevices.text
        nop

        setreg a1, :Zero

    DoDevices.text:
        setreg a0, :Line
        addiu a0, a0, $18
        call CopyName(a0, a1, 128)
        sll t0, s3, 7
        sll t1, s3, 6
        addu a1, t0, t1
        addu a1, a1, s1
        setreg a0, :Line
        addiu a2, zero, :List.Bytes
        call SendData(a0, a1, a2)
        addiu s3, s3, 1

    DoDevices.skip:
        addiu s0, s0, 4
        bne s0, s4, :DoDevices.next
        nop

    DoDevices.end:
        return s3
}


//==============================================================================
// Reading and writing
//==============================================================================

//------------------------------------------------------------------------------
// SetBuffer(bytes): the memory between file and EE, on whole 64 bytes: 0 or an error
//------------------------------------------------------------------------------
fnc SetBuffer(EE a0) \s0,s1
{
    addiu s0, a0, 63
    srl s0, s0, 6
    sll s0, s0, 6
    blez a0, :SetBuffer.wrong
    nop

    addiu a0, zero, 1                       // from the top of memory
    addu a1, s0, zero
    jal :AllocMemory
    addu a2, zero, zero

    if (v0 == zero)
    {
        return :Error.Memory                // the old one stays
    }

    s1 = v0
    setreg t0, :Buffer
    lw a0, $0(t0)
    beq a0, zero, :SetBuffer.set
    nop

    jal :FreeMemory
    nop

    SetBuffer.set:
        setreg t0, :Buffer
        sw s1, $0(t0)
        setreg t0, :BufferSize
        sw s0, $0(t0)
        return 0

    SetBuffer.wrong:
        return :Error.Argument
}


//------------------------------------------------------------------------------
fnc DoSetBuffer(EE a0)
{
    lw a0, $0(a0)
    call SetBuffer(a0)
}


//------------------------------------------------------------------------------
fnc DoCopy(EE a0) \s0,s1,s2,s3,s4                       // from, to, mode: bytes
{
    s0 = a0
    jal :Open
    addiu a1, zero, 1

    if (v0 < 0)
    {
        return v0
    }

    s1 = v0
    addiu a0, s0, :Path
    addiu a1, zero, $602
    jal :Open
    lw a2, $400(s0)

    s2 = v0
    addu s3, v0, zero
    bltz s2, :DoCopy.close
    nop

    addu s3, zero, zero

    DoCopy.next:
        setreg a1, :Buffer
        lw a1, $0(a1)
        setreg a2, :BufferSize
        lw a2, $0(a2)
        jal :Read
        addu a0, s1, zero

        beq v0, zero, :DoCopy.done
        s4 = v0

        bltz v0, :DoCopy.error
        nop

        setreg a1, :Buffer
        lw a1, $0(a1)
        addu a0, s2, zero
        jal :Write
        addu a2, s4, zero

        bltz v0, :DoCopy.error
        nop

        beq v0, s4, :DoCopy.next
        addu s3, s3, v0

        addiu v0, zero, -28                 // no room for the rest

    DoCopy.error:
        s3 = v0

    DoCopy.done:
        jal :Close
        addu a0, s2, zero

    DoCopy.close:
        jal :Close
        addu a0, s1, zero

        return s3
}


//------------------------------------------------------------------------------
// The EE wants DMA on whole 64 bytes only: its cache works in lines of that size. What lies
// in front of the first ones and behind the last ones goes to it in the Ends structure.
//------------------------------------------------------------------------------
fnc DoRead(EE a0) \s0,s1,s2,s3,s4,s5
{
    s0 = a0
    s5 = 0                                  // bytes read
    setreg t0, :Ends
    sw zero, :Ends.HeadSize(t0)
    sw zero, :Ends.TailSize(t0)
    sw zero, :Ends.HeadAddress(t0)
    sw zero, :Ends.TailAddress(t0)
    lw s1, :Args.Address(s0)
    lw s2, :Args.Size(s0)
    subu s3, zero, s1
    andi s3, s3, 63
    beq s3, zero, :DoRead.next
    slt t0, s2, s3

    beq t0, zero, :DoRead.head
    nop

    addu s3, s2, zero

    DoRead.head:
        lw a0, :Args.File(s0)
        setreg a1, :Ends
        addiu a1, a1, $10
        jal :Read
        addu a2, s3, zero

        blez v0, :DoRead.first
        nop

        setreg t0, :Ends
        sw v0, :Ends.HeadSize(t0)
        sw s1, :Ends.HeadAddress(t0)
        addu s5, v0, zero
        addu s1, s1, v0
        bne v0, s3, :DoRead.end             // the file ends here
        subu s2, s2, v0

    DoRead.next:
        blez s2, :DoRead.end
        nop

        setreg s3, :BufferSize
        lw s3, $0(s3)
        slt t0, s2, s3
        beq t0, zero, :DoRead.chunk
        nop

        addu s3, s2, zero

    DoRead.chunk:
        lw a0, :Args.File(s0)
        setreg a1, :Buffer
        lw a1, $0(a1)
        jal :Read
        addu a2, s3, zero

        blez v0, :DoRead.first
        addu s4, v0, zero

        addu s5, s5, s4
        srl a2, s4, 6
        sll a2, a2, 6
        beq a2, zero, :DoRead.tail
        nop

        setreg a0, :Buffer
        lw a0, $0(a0)
        call SendData(a0, s1, a2)

    DoRead.tail:
        andi a2, s4, 63
        beq a2, zero, :DoRead.whole
        subu t1, s4, a2

        setreg t0, :Ends
        sw a2, :Ends.TailSize(t0)
        addu t2, s1, t1
        sw t2, :Ends.TailAddress(t0)
        setreg a1, :Buffer
        lw a1, $0(a1)
        addu a1, a1, t1
        jal :CopyMemory
        addiu a0, t0, $50

        beq zero, zero, :DoRead.end
        nop

    DoRead.whole:
        addu s1, s1, s4
        beq s4, s3, :DoRead.next
        subu s2, s2, s4

        beq zero, zero, :DoRead.end
        nop

    DoRead.first:                           // an error counts if nothing came before it
        bne s5, zero, :DoRead.end
        nop

        addu s5, v0, zero

    DoRead.end:
        lw a1, :Args.Ends(s0)
        beq a1, zero, :DoRead.done
        nop

        setreg a0, :Ends
        call SendData(a0, a1, :Ends.Bytes)

    DoRead.done:
        return s5
}


//------------------------------------------------------------------------------
// The request brings the bytes in front of the first whole 64; the rest is fetched
//------------------------------------------------------------------------------
fnc DoWrite(EE a0) \s0,s1,s2,s3,s4
{
    s0 = a0
    s4 = 0                                  // bytes written
    lw s1, :Args.Address(s0)
    lw s2, :Args.Size(s0)
    lw s3, :Args.Head(s0)
    beq s3, zero, :DoWrite.next
    addiu a1, s0, :Args.HeadBytes

    lw a0, :Args.File(s0)
    jal :Write
    addu a2, s3, zero

    bltz v0, :DoWrite.first
    nop

    addu s4, v0, zero
    bne v0, s3, :DoWrite.end
    addu s1, s1, s3

    subu s2, s2, s3

    DoWrite.next:
        blez s2, :DoWrite.end
        nop

        setreg s3, :BufferSize
        lw s3, $0(s3)
        slt t0, s2, s3
        beq t0, zero, :DoWrite.chunk
        nop

        addu s3, s2, zero

    DoWrite.chunk:
        setreg a0, :Buffer
        lw a0, $0(a0)
        call FetchData(a0, s1, s3)
        bltz v0, :DoWrite.first
        nop

        lw a0, :Args.File(s0)
        setreg a1, :Buffer
        lw a1, $0(a1)
        jal :Write
        addu a2, s3, zero

        bltz v0, :DoWrite.first
        nop

        addu s4, s4, v0
        addu s1, s1, v0
        beq v0, s3, :DoWrite.next
        subu s2, s2, v0

        beq zero, zero, :DoWrite.end
        nop

    DoWrite.first:
        bne s4, zero, :DoWrite.end
        nop

        addu s4, v0, zero

    DoWrite.end:
        return s4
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
fnc FetchData(EE a0, EE a1, EE a2)                      // to, EE address, bytes: 0 or an error
{
    addiu sp, sp, -$18
    sw zero, $10(sp)                        // wait for it
    addiu a3, a2, 15
    srl a3, a3, 4
    sll a3, a3, 4
    addu a2, a0, zero
    setreg a0, :Fetch
    jal :GetOtherData
    nop

    addiu sp, sp, $18
}


//==============================================================================
// Memory
//==============================================================================

Zero:
    hexcode 0

Buffer:
    hexcode 0

BufferSize:
    hexcode 0

State:
    hexcode 0

Transfer:                                   // address, EE address, size, attributes
    addradd 12

memalign 16
Result:
    addradd 12

Ends:                                       // sizes, addresses, the head's 64 bytes, the tail's
    addradd 140

Line:                                       // of a list
    addradd 188

Entry:                                      // values of a file and its name, or a text
    addradd 2060

Out:                                        // EE address, size, data
    addradd 2060

Fetch:                                      // for GetOtherData
    addradd 60

Queue:
    addradd 28

ServerData:
    addradd 76

memalign 16
Request:                                    // the largest, devctl, is $1014 bytes
    addradd 4124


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

CopyMemory:
    hexcode $03e00008
    hexcode $2400000c

FillMemory:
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

GetThreadId:
    hexcode $03e00008
    hexcode $24000014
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

GetOtherData:
    hexcode $03e00008
    hexcode $24000017
    hexcode 0
    hexcode 0

    hexcode $41e00000
    hexcode 0
    hexcode $00000101
    hexcode $616d6f69                       // "ioman"
    hexcode $0000006e

GetDevices:
    hexcode $03e00008
    hexcode $24000003

Open:
    hexcode $03e00008
    hexcode $24000004

Close:
    hexcode $03e00008
    hexcode $24000005

Read:
    hexcode $03e00008
    hexcode $24000006

Write:
    hexcode $03e00008
    hexcode $24000007

Lseek:
    hexcode $03e00008
    hexcode $24000008

Ioctl:
    hexcode $03e00008
    hexcode $24000009

Remove:
    hexcode $03e00008
    hexcode $2400000a

MakeDir:
    hexcode $03e00008
    hexcode $2400000b

RemoveDir:
    hexcode $03e00008
    hexcode $2400000c

OpenDir:
    hexcode $03e00008
    hexcode $2400000d

CloseDir:
    hexcode $03e00008
    hexcode $2400000e

ReadDir:
    hexcode $03e00008
    hexcode $2400000f

GetStat:
    hexcode $03e00008
    hexcode $24000010

ChangeStat:
    hexcode $03e00008
    hexcode $24000011

Format:
    hexcode $03e00008
    hexcode $24000012

AddDrv:
    hexcode $03e00008
    hexcode $24000014

DelDrv:
    hexcode $03e00008
    hexcode $24000015

GetDeviceType:
    hexcode $03e00008
    hexcode $24000016

Rename:
    hexcode $03e00008
    hexcode $24000019

ChangeDir:
    hexcode $03e00008
    hexcode $2400001a

Sync:
    hexcode $03e00008
    hexcode $2400001b

Mount:
    hexcode $03e00008
    hexcode $2400001c

Unmount:
    hexcode $03e00008
    hexcode $2400001d

Lseek64:
    hexcode $03e00008
    hexcode $2400001e

Devctl:
    hexcode $03e00008
    hexcode $2400001f

SymbolicLink:
    hexcode $03e00008
    hexcode $24000020

ReadLink:
    hexcode $03e00008
    hexcode $24000021

Ioctl2:
    hexcode $03e00008
    hexcode $24000022
    hexcode 0
    hexcode 0
