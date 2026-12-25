/*******************************************************************************
 IOP kernel - disc files, the disc service for the EE, and restarts

 After power on the IOP starts the modules from ROM. The EE cannot reach the drive,
 so to start a program from a disc the loader (src/loader) restarts the IOP with the
 command "rom0:DISC": the kernel stays in DiscService then, where the loader has it
 find and read files. The loader ends that with "rom0:UDNL cdrom0:": the IOP starts
 again, this time with the modules of the game's own update image, and leaves the drive
 to them. A program restarts the IOP the same way, naming the image it wants or a list
 of modules in ROM. "rom0:UDNL" alone, no text and "rom0:BOOT" start the modules from
 ROM, as after power on.

 Work memory (V.Disc, $8600 bytes):
   $0000  sectors as the drive sends them, 16 at most
   $8200  transfer chain to the EE, 17 of $10
   $8400  request from the EE
   $8500  reply to the EE
 ******************************************************************************/

define Req.Text             $00             // path or restart command, 96 bytes
define Req.Lsn              $60
define Req.Count            $64             // sectors, 16 at most
define Req.Data             $68             // EE address of the sectors
define Req.Reply            $6c             // EE address of the reply
define Req.Command          $7c             // the last word to arrive: 1 find, 2 read, 3 restart, 4 settings


//==============================================================================
// Drive
//==============================================================================

//------------------------------------------------------------------------------
// Waits until the drive knows the disc. Returns the size of a sector as the drive
// sends it, or 0 if there is no PlayStation 2 disc.
//------------------------------------------------------------------------------
fnc DiscReady(void)
{
    setreg t0, $bf402000

    DiscReady.wait:
        lbu t1, $f(t0)                      // disc type
        addiu t2, t1, -1
        sltiu t2, t2, 5                     // 1 to 5: still looking
        bne t2, zero, :DiscReady.wait
        addu v0, zero, zero

    if (t1 == $14)                          // DVD: 12 bytes, 2048 of data, 4 bytes
    {
        addiu v0, zero, 2064
    }

    addiu t1, t1, -$12
    sltiu t1, t1, 2
    if (t1 != zero)                         // CD
    {
        addiu v0, zero, 2048
    }

    sw v0, :V.SectorSize(zero)
}


//------------------------------------------------------------------------------
// Reads up to 16 sectors to V.Disc through DMA channel 3. Returns 1 if all came.
//------------------------------------------------------------------------------
fnc ReadSectors(EE a0, EE a1)                           // first sector, count
{
    lw t9, :V.SectorSize(zero)
    if (t9 == zero)
    {
        return 0
    }

    setreg t0, $bf402000
    lui t1, $bf80

    ReadSectors.ready:
        lbu t2, $5(t0)                      // $80 busy, $40 ready
        andi t2, t2, $c0
        addiu t3, zero, $40
        bne t2, t3, :ReadSectors.ready
        nop

    lbu t2, $6(t0)                          // forget an old error
    lw t2, $10f0(t1)                        // channel 3 on
    setreg t3, 32768
    or t2, t2, t3
    sw t2, $10f0(t1)
    lw t2, :V.Disc(zero)
    sw t2, $10b0(t1)

    addiu t2, zero, 32                      // CD: 16 blocks of 32 words a sector
    addiu t3, zero, 16
    addiu t4, zero, 6                       // read CD
    addiu t5, zero, 5                       // speed
    if (t9 != 2048)
    {
        addiu t2, zero, 12                  // DVD: 43 blocks of 12 words
        addiu t3, zero, 43
        addiu t4, zero, 8                   // read DVD
        addiu t5, zero, 3
    }

    mult t3, a1
    mflo t3
    sll t3, t3, 16
    or t3, t3, t2
    sw t3, $10b4(t1)
    setreg t3, $41000200
    sw t3, $10b8(t1)

    addiu t2, zero, 4

    ReadSectors.first:                      // parameters: first sector, count
        sb a0, $5(t0)
        srl a0, a0, 8
        addiu t2, t2, -1
        bne t2, zero, :ReadSectors.first
        nop

    addiu t2, zero, 4

    ReadSectors.count:
        sb a1, $5(t0)
        srl a1, a1, 8
        addiu t2, t2, -1
        bne t2, zero, :ReadSectors.count
        nop

    sb zero, $5(t0)                         // retries: the drive's own number
    sb t5, $5(t0)
    sb zero, $5(t0)                         // 2048 bytes of data a sector
    sb t4, $4(t0)

    ReadSectors.wait:
        lbu t2, $5(t0)
        andi t2, t2, $c0
        addiu t3, zero, $40
        bne t2, t3, :ReadSectors.wait
        lbu t4, $6(t0)                      // error; reading clears it

        bne t4, zero, :ReadSectors.failed
        nop

    ReadSectors.dma:
        lw t2, $10b8(t1)
        lui t3, $0100
        and t2, t2, t3
        bne t2, zero, :ReadSectors.dma
        nop

    addiu t2, zero, 7                       // take back the drive's interrupt
    sb t2, $8(t0)
    return 1

    ReadSectors.failed:
        sw zero, $10b8(t1)
        addiu t2, zero, 7
        sb t2, $8(t0)
        return 0
}


//------------------------------------------------------------------------------
// Where the data of a sector in V.Disc starts
//------------------------------------------------------------------------------
fnc SectorData(EE a0)                                   // number in V.Disc
{
    lw t0, :V.SectorSize(zero)
    mult t0, a0
    mflo t1
    lw v0, :V.Disc(zero)
    addu v0, v0, t1
    if (t0 != 2048)
    {
        addiu v0, v0, 12
    }
}


//------------------------------------------------------------------------------
// Reads any number of sectors. Returns 1 if all came.
//------------------------------------------------------------------------------
fnc ReadDisc(EE a0, EE a1, EE a2) \s0,s1,s2,s3,s4       // first sector, count, address
{
    s0 = a0
    s1 = a1
    s2 = a2
    while (s1 > 0)
    {
        addiu s3, zero, 16
        slt t0, s1, s3
        if (t0 != zero)
        {
            s3 = s1
        }

        call ReadSectors(s0, s3)
        if (v0 == zero)
        {
            return 0
        }

        for (s4 = 0; s4 < s3; s4++)
        {
            call SectorData(s4)
            addiu t1, v0, 2048

            ReadDisc.copy:
                lw t2, $0(v0)
                lw t3, $4(v0)
                addiu v0, v0, 8
                sw t2, $0(s2)
                sw t3, $4(s2)
                bne v0, t1, :ReadDisc.copy
                addiu s2, s2, 8
        }

        addu s0, s0, s3
        subu s1, s1, s3
    }

    return 1
}


//==============================================================================
// Files
//==============================================================================

//------------------------------------------------------------------------------
// Compares a name in a directory with one part of a path. Upper and lower case are
// the same, ";1" does not count, and * at the end fits anything.
//------------------------------------------------------------------------------
fnc SameName(EE a0, EE a1, EE a2)                       // name, length, part of a path
{
    addu a1, a0, a1

    SameName.next:
        lbu t1, $0(a2)
        addiu a2, a2, 1
        addiu t2, zero, $2a                 // *
        beq t1, t2, :SameName.same
        addu t0, zero, zero

        beq a0, a1, :SameName.path
        nop

        lbu t0, $0(a0)
        addiu a0, a0, 1
        xori t2, t0, $3b                    // ;
        bne t2, zero, :SameName.path
        nop

        addu t0, zero, zero

    SameName.path:
        addiu t2, t1, -$61                  // a to z
        sltiu t2, t2, 26
        beq t2, zero, :SameName.lower
        addiu t2, t0, -$61

        addiu t1, t1, -$20

    SameName.lower:
        sltiu t2, t2, 26
        beq t2, zero, :SameName.ends
        nop

        addiu t0, t0, -$20

    SameName.ends:                          // ; / and \ end a part like the end of the text
        addiu t2, zero, $3b
        beq t1, t2, :SameName.end
        addiu t2, zero, $2f
        beq t1, t2, :SameName.end
        addiu t2, zero, $5c
        bne t1, t2, :SameName.compare
        nop

    SameName.end:
        addu t1, zero, zero

    SameName.compare:
        bne t0, t1, :SameName.differs
        nop

        bne t0, zero, :SameName.next
        nop

    SameName.same:
        return 1

    SameName.differs:
        return 0
}


//------------------------------------------------------------------------------
// Looks for a name in one directory. Returns the first sector, and the size in v1; or 0.
//------------------------------------------------------------------------------
fnc FindEntry(EE a0, EE a1, EE a2) \s0,s1,s2,s3,s4      // directory's sector, size, name
{
    s0 = a0
    s1 = a1
    s2 = a2
    while (s1 > 0)
    {
        call ReadSectors(s0, 1)
        if (v0 == zero)
        {
            return 0
        }

        call SectorData(0)
        s3 = v0
        addiu s4, v0, 2048

        FindEntry.record:
            sltu t0, s3, s4
            beq t0, zero, :FindEntry.sector
            lbu t0, $0(s3)

            beq t0, zero, :FindEntry.sector // records do not cross sectors
            lbu a1, $20(s3)

            addiu a0, s3, $21
            call SameName(a0, a1, s2)
            if (v0 != zero)
            {
                lwr v0, $2(s3)
                lwl v0, $5(s3)
                lwr v1, $a(s3)
                lwl v1, $d(s3)
                return v0
            }

            lbu t0, $0(s3)
            beq zero, zero, :FindEntry.record
            addu s3, s3, t0

        FindEntry.sector:
            addiu s0, s0, 1
            addiu s1, s1, -2048
    }

    return 0
}


//------------------------------------------------------------------------------
// Reads the volume description (sector 16). Returns its address, or 0.
//------------------------------------------------------------------------------
fnc ReadVolume(void) \s0
{
    call DiscReady()
    call ReadSectors(16, 1)
    if (v0 == zero)
    {
        return 0
    }

    call SectorData(0)
    lw t0, $0(v0)
    if (t0 != $30444301)                    // 1, "CD0"
    {
        return 0
    }

    return v0
}


//------------------------------------------------------------------------------
// Finds a file by its path, with or without "cdrom0:". Returns the first sector,
// and the size in v1; or 0.
//------------------------------------------------------------------------------
fnc FindDiscFile(EE a0) \s0,s1                          // path
{
    s0 = a0
    s1 = a0

    FindDiscFile.device:                    // go on after the colon, if there is one
        lbu t0, $0(s1)
        addiu s1, s1, 1
        beq t0, zero, :FindDiscFile.root
        addiu t1, zero, $3a

        bne t0, t1, :FindDiscFile.device
        nop

        s0 = s1

    FindDiscFile.root:
        call ReadVolume()
        if (v0 == zero)
        {
            return 0
        }

        lwr a0, $9e(v0)                     // record of the root directory at $9c
        lwl a0, $a1(v0)
        lw v1, $a4(v0)
        srl v1, v1, 16
        lhu t0, $a8(v0)
        sll t0, t0, 16
        or v1, v1, t0

    FindDiscFile.part:                      // a0 = sector and v1 = size of the directory
        lbu t0, $0(s0)
        addiu t1, zero, $5c
        beq t0, t1, :FindDiscFile.slash
        addiu t1, zero, $2f

        bne t0, t1, :FindDiscFile.look
        nop

    FindDiscFile.slash:
        beq zero, zero, :FindDiscFile.part
        addiu s0, s0, 1

    FindDiscFile.look:
        beq t0, zero, :FindDiscFile.none
        addu a1, v1, zero

        call FindEntry(a0, a1, s0)
        beq v0, zero, :FindDiscFile.none
        addu a0, v0, zero

    FindDiscFile.skip:                      // to the next part; a file's name is the last
        lbu t0, $0(s0)
        beq t0, zero, :FindDiscFile.found
        addiu t1, zero, $3b

        beq t0, t1, :FindDiscFile.found
        addiu t1, zero, $5c

        beq t0, t1, :FindDiscFile.part
        addiu t1, zero, $2f

        beq t0, t1, :FindDiscFile.part
        nop

        beq zero, zero, :FindDiscFile.skip
        addiu s0, s0, 1

    FindDiscFile.found:
        return a0

    FindDiscFile.none:
        return 0
}


//------------------------------------------------------------------------------
// Looks in every directory for a name; the path table lists them all.
//------------------------------------------------------------------------------
fnc SearchDisc(EE a0) \s0,s1,s2,s3                      // name
{
    s0 = a0
    call ReadVolume()
    if (v0 == zero)
    {
        return 0
    }

    lw s3, $84(v0)                          // size of the path table
    lw s2, $8c(v0)                          // its sector
    addiu a1, s3, 2047
    srl a1, a1, 11
    sll a1, a1, 11
    call AllocMemory(0, a1, 0)
    if (v0 == zero)
    {
        return 0
    }

    s1 = v0
    addiu a1, s3, 2047
    srl a1, a1, 11
    call ReadDisc(s2, a1, s1)
    if (v0 == zero)
    {
        s3 = 0
    }

    s2 = s1
    addu s3, s1, s3                         // end of the table

    SearchDisc.directory:
        sltu t0, s2, s3
        beq t0, zero, :SearchDisc.end
        addu v0, zero, zero

        lwr a0, $2(s2)
        lwl a0, $5(s2)
        call ReadSectors(a0, 1)
        beq v0, zero, :SearchDisc.end
        nop

        call SectorData(0)
        lwr a1, $a(v0)                      // the first record describes the directory itself
        lwl a1, $d(v0)
        lwr a0, $2(s2)
        lwl a0, $5(s2)
        call FindEntry(a0, a1, s0)
        bne v0, zero, :SearchDisc.end
        lbu t0, $0(s2)

        addiu t0, t0, 9                     // entry: 8 bytes and the name, an even number
        srl t0, t0, 1
        sll t0, t0, 1
        beq zero, zero, :SearchDisc.directory
        addu s2, s2, t0

    SearchDisc.end:
        s2 = v0
        s3 = v1
        call FreeMemory(s1)
        addu v1, s3, zero
        return s2
}


//==============================================================================
// Module images
//==============================================================================

//------------------------------------------------------------------------------
// Follows the restart command. Its first word says what to do; each word after it is
//   cdrom0:path   an image on the disc. If it is not there, any image will do
//   cdrom0:       any image on the disc, or none
//   rom0:NAME     a file in ROM that lists the modules, in the place of IOPBTCONF
// Nothing else can be read here: it is reported, and the modules come from ROM.
// Returns the address of the image, or 0.
//------------------------------------------------------------------------------
fnc LoadImage(void) \s0,s1,s2
{
    s1 = 0                                  // image
    call NextWord(:V.Command)
    beq v0, zero, :LoadImage.end
    nop

    LoadImage.word:
        s2 = v0                             // the word after this one
        call NextWord(s2)
        beq v0, zero, :LoadImage.end
        addu s0, v0, zero                   // where that one ends

        lbu t0, $0(s2)
        beq t0, zero, :LoadImage.next       // two spaces
        nop

        lwr t0, $0(s2)
        lwl t0, $3(s2)
        if (t0 == $6f726463)                // "cdro"
        {
            call FindImage(s2)
            if (v0 != zero)
            {
                call ReadImage(v0, v1)
                s1 = v0
            }

            goto :LoadImage.next
        }

        if (t0 == $306d6f72)                // "rom0"
        {
            addiu a0, s2, 5
            call FindRomFile(a0)
            if (v0 != zero)
            {
                sw v0, :V.List(zero)
                sw v1, :V.ListSize(zero)
                goto :LoadImage.next
            }
        }

        call NoFile(s2)

    LoadImage.next:
        beq zero, zero, :LoadImage.word
        addu v0, s0, zero

    LoadImage.end:
        return s1
}


//------------------------------------------------------------------------------
// Cuts the text at a0 after its first word. Returns what follows, or 0 if a0 is at
// the end of the command.
//------------------------------------------------------------------------------
fnc NextWord(EE a0)
{
    lbu t0, $0(a0)
    beq t0, zero, :NextWord.end
    addu v0, zero, zero

    addiu t1, zero, 32

    NextWord.char:
        lbu t0, $0(a0)
        beq t0, zero, :NextWord.end
        addu v0, a0, zero

        bne t0, t1, :NextWord.char
        addiu a0, a0, 1

        sb zero, -$1(a0)
        addu v0, a0, zero

    NextWord.end:
        nop
}


//------------------------------------------------------------------------------
fnc NoFile(EE a0) \s0                                   // path
{
    s0 = a0
    call Print(:Text.NoFile)
    call Print(s0)
    call Print(:Text.Newline)
}


//------------------------------------------------------------------------------
// First sector of the image, and its size in v1; or 0
//------------------------------------------------------------------------------
fnc FindImage(EE a0) \s0                                // "cdrom0:" with or without a path
{
    s0 = a0
    call FindDiscFile(s0)
    bne v0, zero, :FindImage.end
    lbu t0, $7(s0)

    if (t0 != zero)
    {
        call NoFile(s0)
    }

    call SearchDisc(:Text.Image1)
    bne v0, zero, :FindImage.end
    nop

    call SearchDisc(:Text.Image2)
    bne v0, zero, :FindImage.end
    nop

    call SearchDisc(:Text.Image3)

    FindImage.end:
        nop
}


//------------------------------------------------------------------------------
// Address of the image in memory, or 0
//------------------------------------------------------------------------------
fnc ReadImage(EE a0, EE a1) \s0,s1                      // first sector, size
{
    s0 = a0
    addiu s1, a1, 2047
    srl s1, s1, 11
    sll a1, s1, 11
    call AllocMemory(1, a1, 0)
    if (v0 == zero)
    {
        return 0
    }

    a1 = s1
    s1 = v0
    call ReadDisc(s0, a1, s1)
    lw t0, $0(s1)
    if (t0 == $45534552)                    // "RESE": it starts with a ROM directory
    {
        return s1
    }

    call FreeMemory(s1)
    return 0
}

string Text.Image1 "IOPRP*"
string Text.Image2 "DNAS2*"
string Text.Image3 "DNAS3*"
string Text.NoFile "IOP kernel: not found: "


//------------------------------------------------------------------------------
// Loads the modules IOPBTCONF names, from the image or else from ROM
//------------------------------------------------------------------------------
fnc BootModules(void) \s0
{
    call OpenDisc()
    call LoadImage()
    s0 = v0
    lw a0, :V.Disc(zero)
    call FreeMemory(a0)
    call LoadModules(s0)
    if (s0 != zero)
    {
        call FreeMemory(s0)
    }

    lui t0, $bf80                           // the drive belongs to the modules now
    addiu t1, zero, -$5
    sw t1, $1070(t0)
    call HookRestart()
}


//------------------------------------------------------------------------------
fnc OpenDisc(void)
{
    setreg a1, 34304                        // $8600
    call AllocMemory(1, a1, 0)
    sw v0, :V.Disc(zero)
}


//==============================================================================
// Restarts
//==============================================================================

//------------------------------------------------------------------------------
// Has sifcmd call RestartHandler when the EE sends command $80000003. Returns 0
// if sifcmd is not there.
//------------------------------------------------------------------------------
fnc HookRestart(void)
{
    call QueryLibrary(:SifcmdTable)
    if (v0 == zero)
    {
        return 0
    }

    lw t0, $28(v0)                          // 10: sceSifAddCmdHandler(number, function, data)
    setreg a0, $80000003
    setreg a1, :RestartHandler
    jalr t0
    addu a2, zero, zero

    return 1
}

SifcmdTable:                                // library name for QueryLibrary
    hexcode $41e00000
    hexcode 0
    hexcode $00000101
    hexcode $63666973
    hexcode $0000646d


//------------------------------------------------------------------------------
// Packet: header $10, length of the command, flags, command. It lies on the
// interrupt stack, which the kernel clears when it starts, so the command moves to
// $10000. The modules there have had their time.
//------------------------------------------------------------------------------
RestartHandler:
    mtc0 zero, status
    lw t0, $10(a0)
    sltiu t1, t0, 80
    bne t1, zero, :RestartHandler.copy
    lui t2, 1

    addiu t0, zero, 79

    RestartHandler.copy:
        beq t0, zero, :RestartHandler.end
        lbu t1, $18(a0)

        addiu a0, a0, 1
        addiu t0, t0, -1
        sb t1, $0(t2)
        beq zero, zero, :RestartHandler.copy
        addiu t2, t2, 1

    RestartHandler.end:
        sb zero, $0(t2)
        lui a0, 1


//------------------------------------------------------------------------------
Restart:                                    // a0 = command text
    mtc0 zero, status
    setreg t9, $bfc007f0                    // the ROM copies this kernel again and starts it
    jr t9
    nop


//==============================================================================
// Service for the EE
//==============================================================================

//------------------------------------------------------------------------------
// The EE finds the address of the request in the SIF register it reads as 2. The
// answer goes out through DMA channel 9: the sectors, then a reply of 4 words:
//   find  first sector, size, sector size (0: no disc)
//   read  1 if all sectors came
//   settings  the two words for the EE kernel
//------------------------------------------------------------------------------
fnc DiscService(void) \s0,s1,s2,s3
{
    call OpenDisc()
    lw s0, :V.Disc(zero)
    setreg t0, 33792                        // $8400
    addu s0, s0, t0
    sw zero, :Req.Command(s0)
    lui s2, $bf80
    lw t0, $1570(s2)                        // DMA channels 9 and 10 on
    setreg t1, 34816                        // $8800
    or t0, t0, t1
    sw t0, $1570(s2)

    setreg t0, $bd000000
    sw s0, $10(t0)
    lui t1, 4                               // tell the EE that the IOP is up
    sw t1, $30(t0)

    DiscService.next:
        addiu t0, zero, 32                  // receive one request
        sw t0, $1534(s2)
        setreg t0, $41000300
        sw t0, $1538(s2)

    DiscService.wait:
        lw s1, :Req.Command(s0)
        beq s1, zero, :DiscService.wait
        nop

    DiscService.received:
        lw t0, $1538(s2)
        lui t1, $0100
        and t0, t0, t1
        bne t0, zero, :DiscService.received
        sw zero, :Req.Command(s0)

    if (s1 == 3)
    {
        a0 = s0
        goto :Restart
    }

    addu s3, zero, zero                     // sectors to send
    if (s1 == 1)
    {
        call FindDiscFile(s0)
        sw v0, $100(s0)
        sw v1, $104(s0)
        lw t0, :V.SectorSize(zero)
        sw t0, $108(s0)
    }

    if (s1 == 2)
    {
        lw a0, :Req.Lsn(s0)
        lw a1, :Req.Count(s0)
        call ReadSectors(a0, a1)
        sw v0, $100(s0)
        lw s3, :Req.Count(s0)
    }

    if (s1 == 4)
    {
        addiu a0, s0, $100
        call EeSettings(a0)
    }

    call SendReply(s0, s3)
    goto :DiscService.next
}


//------------------------------------------------------------------------------
// Chain entry: IOP address, words, then the tag for the EE's DMA channel 5
//------------------------------------------------------------------------------
fnc SendReply(EE a0, EE a1) \s0,s1,s2,s3                // request, sectors
{
    s0 = a0
    s1 = a1
    addiu s2, s0, -$200                     // chain
    for (s3 = 0; s3 < s1; s3++)
    {
        call SectorData(s3)
        sw v0, $0(s2)
        addiu t0, zero, 512
        sw t0, $4(s2)
        setreg t0, $10000080
        sw t0, $8(s2)
        lw t0, :Req.Data(s0)
        sll t1, s3, 11
        addu t0, t0, t1
        sw t0, $c(s2)
        addiu s2, s2, $10
    }

    addiu t0, s0, $100
    lui t1, $8000                           // the last one
    or t0, t0, t1
    sw t0, $0(s2)
    addiu t0, zero, 4
    sw t0, $4(s2)
    setreg t0, $90000001
    sw t0, $8(s2)
    lw t0, :Req.Reply(s0)
    sw t0, $c(s2)

    lui t1, $bf80
    addiu t0, s0, -$200
    sw t0, $152c(t1)
    addiu t0, zero, 32
    sw t0, $1524(t1)
    setreg t0, $01000701
    sw t0, $1528(t1)
    lui t2, $0100

    SendReply.wait:
        lw t0, $1528(t1)
        and t0, t0, t2
        bne t0, zero, :SendReply.wait
        nop
}
