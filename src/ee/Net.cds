/*******************************************************************************
 Browser - the network configurations of a memory card: reads, writes and deletes them. All of
 it runs in the background, see Work.cds.

 They are in the folder BWNETCNF. The file of the same name is a list, a line for each file:
   0,1,net000.cnf,Combination1       a combination: names an interface and a device
   1,1,ifc000.dat,Home               an interface: the addresses. This is a configuration here
   2,1,dev000.dat,...                a device: the network adaptor
 The other files are text, too, but files that end in .dat are encoded with the iLink ID, so
 only the console that made them can read them. Lines this program does not know stay.

 The list is written last, so a file that failed is not in it. Everything is read again and
 compared. Functions that can fail return 0, or a text that says why.
 ******************************************************************************/

define Net.IndexRoom        $1000           // bytes of the buffers
define Net.FileRoom         $0600
define Net.CheckRoom        $8000

define Error.NoFile         -4              // what MCSERV returns if a file is not there

define Net.Space            8               // KB that a change may take, and a new folder
define Net.FolderSpace      48


//==============================================================================
// Jobs
//==============================================================================

//------------------------------------------------------------------------------
// Reads the list of the selected card
//------------------------------------------------------------------------------
fnc ListNet(void) \s0
{
    setreg s0, :Net
    sw zero, :Net.Count(s0)
    lw a0, :Net.Slot(s0)
    call ReadIndex(a0)
    sw v0, :Net.Error(s0)
    if (v0 == zero)
    {
        call KeepConfigs()
        sw v0, :Net.Count(s0)
    }

    addiu t0, zero, 1
    sw t0, :Net.State(s0)
}


//------------------------------------------------------------------------------
// Reads the selected configuration and opens its form
//------------------------------------------------------------------------------
fnc LoadNet(void) \s0,s1
{
    setreg s0, :Net
    call PickedConfig()
    s1 = v0
    addiu a1, s1, :Config.File
    call AddText(:Form.File, a1)
    call AddText(:Form.Name, s1)
    lw a0, :Net.Slot(s0)
    call ReadConfig(a0, :Form.File)
    if (v0 != zero)
    {
        call ShowNetMessage(v0)
        return
    }

    call TakeForm()
    sw zero, :Net.New(s0)
    call TurnNetSheet(:Stage.NetForm)
}


//------------------------------------------------------------------------------
// Writes the form to the card
//------------------------------------------------------------------------------
fnc StoreNet(void) \s0,s1,s2,s3
{
    setreg s0, :Net
    lw s1, :Net.Slot(s0)
    lw s3, :Net.New(s0)
    xori s3, s3, 1                          // s3 = 0: a new one
    lw a1, :Net.Changes(s0)
    call SameCard(s1, a1)
    setreg s2, :Text.OtherCard              // s2 = why it failed
    beq v0, zero, :StoreNet.end
    nop

    call ReadIndex(s1)
    s2 = v0
    bne s2, zero, :StoreNet.end
    nop

    if (s3 != zero)
    {
        call ReadConfig(s1, :Form.File)
        s2 = v0
        bne s2, zero, :StoreNet.end
        nop
    }
    else
    {
        call AddText(:Net.File, :Text.NetHeader)
        call AddText(v0, :Text.NewConfig)
    }

    call CardFree(s1)
    setreg t0, :Net.Index
    lbu t0, $0(t0)
    addiu t1, zero, :Net.Space
    if (t0 == zero)
    {
        addiu t1, zero, :Net.FolderSpace
    }

    setreg s2, :Text.Full
    slt t1, v0, t1
    bne t1, zero, :StoreNet.end
    nop

    call WriteForm(s1, s3)
    s2 = v0
    call ForgetSlot(s1)

    StoreNet.end:
        if (s2 != zero)
        {
            call ShowNetMessage(s2)
            return
        }

        call ListNet()
        if (s3 == zero)                     // a new one comes last
        {
            lw t0, :Net.Count(s0)
            sw t0, :Net.Pick(s0)
        }

        call EndNet()
}


//------------------------------------------------------------------------------
// Deletes the selected configuration, and the combinations that use it. With the last one the
// whole folder goes.
//------------------------------------------------------------------------------
fnc DeleteNet(void) \s0,s1,s2,s3,s4
{
    setreg s0, :Net
    lw s1, :Net.Slot(s0)
    lw a1, :Net.Changes(s0)
    call SameCard(s1, a1)
    setreg s2, :Text.OtherCard              // s2 = why it failed
    beq v0, zero, :DeleteNet.end
    nop

    call PickedConfig()
    addiu a1, v0, :Config.File
    call AddText(:Form.File, a1)
    call ReadIndex(s1)
    s2 = v0
    bne s2, zero, :DeleteNet.end
    nop


    //---------------------------------------------------------------- the list without it
    setreg s3, :Net.Index                   // s3 = line, s4 = where to
    setreg s4, :Work.Buffer
    sb zero, $0(s4)

    DeleteNet.line:
        lbu t0, $0(s3)
        beq t0, zero, :DeleteNet.write
        nop

        call LineGoes(s1, s3)
        if (v0 == zero)
        {
            call CopyLine(s4, s3)
            s4 = v0
        }

        call LineAfter(s3)
        s3 = v0
        beq zero, zero, :DeleteNet.line
        nop

    DeleteNet.write:
        call CountLines(:Work.Buffer, 49)   // 1: are there others?
        if (v0 == zero)
        {
            call RemoveNetFolder(s1)
            s2 = v0
            beq zero, zero, :DeleteNet.done
            nop
        }

        setreg t0, :Work.Buffer
        subu a3, s4, t0
        call WriteNetFile(s1, :Text.NetFolder, :Work.Buffer, a3)
        s2 = v0
        bne s2, zero, :DeleteNet.done
        setreg s3, :Net.Index


    //---------------------------------------------------------------- the files
    DeleteNet.file:
        lbu t0, $0(s3)
        beq t0, zero, :DeleteNet.done
        nop

        call LineGoes(s1, s3)
        if (v0 != zero)
        {
            lbu t0, $0(s3)
            if (t0 == 48)                   // a combination; the interface is still needed
            {
                call LineFile(s3)
                call CopyField(:Net.Name, v0, 32)
                call NetPath(:Net.Name)
                call CardDelete(s1, :Work.Path)
            }
        }

        call LineAfter(s3)
        s3 = v0
        beq zero, zero, :DeleteNet.file
        nop

    DeleteNet.done:
        if (s2 == zero)
        {
            call NetPath(:Form.File)        // it may be gone with the folder
            call CardDelete(s1, :Work.Path)
        }

        call ForgetSlot(s1)

    DeleteNet.end:
        if (s2 != zero)
        {
            call ShowNetMessage(s2)
            return
        }

        call ListNet()
        call EndNet()
}


//------------------------------------------------------------------------------
// The work is done: back to the list
//------------------------------------------------------------------------------
fnc EndNet(void)
{
    call TurnNetSheet(:Stage.Net)
    call PlaySound(:Sound.Done)
}


//------------------------------------------------------------------------------
fnc ShowNetMessage(EE a0)                               // text
{
    setreg t0, :Net
    sw a0, :Net.Message(t0)
    addiu t1, zero, :Box.Message
    sw t1, :Net.Box(t0)
    call PlaySound(:Sound.Error)
}


//==============================================================================
// Files
//==============================================================================

//------------------------------------------------------------------------------
// Puts the path of a file in the folder into Work.Path
//------------------------------------------------------------------------------
fnc NetPath(EE a0)                                      // name
{
    daddu a1, a0, zero
    call SavePath(:Text.NetFolder, a1)
}


//------------------------------------------------------------------------------
// Reads the list into Net.Index. It is empty if there is none.
//------------------------------------------------------------------------------
fnc ReadIndex(EE a0)                                    // slot
{
    setreg t0, :Net.Index
    sb zero, $0(t0)
    call ReadNetFile(a0, :Text.NetFolder, :Net.Index, :Net.IndexRoom)
    if (v0 == :Error.NoFile)
    {
        return 0
    }

    if (v0 < 0)
    {
        return :Text.CannotRead
    }

    return 0
}


//------------------------------------------------------------------------------
// Reads a file as text. Returns its bytes, or below 0; a file that fills the buffer is too big.
//------------------------------------------------------------------------------
fnc ReadNetFile(EE a0, EE a1, EE a2, EE a3) \s0,s1,s2   // slot, name, where to, bytes of the buffer
{
    s0 = a0
    s1 = a2
    s2 = a3
    daddu a0, a1, zero
    call NetPath(a0)
    call ReadFile(s0, :Work.Path, s1, s2)
    if (v0 < 0)
    {
        return
    }

    addiu t0, s2, -32
    if (v0 >= t0)
    {
        return -1
    }

    addu t0, s1, v0
    sb zero, $0(t0)
}


//------------------------------------------------------------------------------
// Reads the text of a configuration into Net.File
//------------------------------------------------------------------------------
fnc ReadConfig(EE a0, EE a1) \s0                        // slot, name
{
    s0 = a1
    call ReadNetFile(a0, a1, :Net.File, :Net.FileRoom)
    if (v0 < 0)
    {
        return :Text.CannotRead
    }

    daddu a1, v0, zero
    call IsEncoded(s0)
    if (v0 != zero)
    {
        call NetCode(:Net.File, a1, 0)
    }

    call StartsWith(:Net.File, :Text.NetHeader)
    if (v0 == zero)
    {
        return :Text.OtherConsole
    }

    return 0
}


//------------------------------------------------------------------------------
// Returns 1 for a name that ends in .dat. Changes only t0, t1 and v0.
//------------------------------------------------------------------------------
fnc IsEncoded(EE a0)                                    // name
{
    t1 = 0

    IsEncoded.next:                         // t1 = the last four characters
        lbu t0, $0(a0)
        beq t0, zero, :IsEncoded.end
        addiu a0, a0, 1

        ori t0, t0, $20                     // capitals, too
        sll t1, t1, 8
        beq zero, zero, :IsEncoded.next
        or t1, t1, t0

    IsEncoded.end:
        setreg t0, $2e646174                // ".dat"
        xor v0, t1, t0
        sltiu v0, v0, 1
}


//------------------------------------------------------------------------------
// Writes a file, reads it again and compares. The text may be up to 32 KB, in Work.Buffer or
// Net.File.
//------------------------------------------------------------------------------
fnc WriteNetFile(EE a0, EE a1, EE a2, EE a3) \s0,s1,s2,s3
{                                                       // slot, name, from, bytes
    s0 = a0
    s1 = a2
    s2 = a3
    daddu a0, a1, zero
    call NetPath(a0)
    call CardOpen(s0, :Work.Path, :Open.New)
    if (v0 < 0)
    {
        return :Text.CannotWrite
    }

    s3 = v0
    call CardWrite(s3, s1, s2)
    subu t0, v0, s2
    daddu a0, s3, zero
    s3 = t0
    call CardClose(a0)
    or s3, s3, v0
    if (s3 != zero)
    {
        return :Text.CannotWrite
    }

    call ReadFile(s0, :Work.Path, :Net.Check, :Net.CheckRoom)
    bne v0, s2, :WriteNetFile.other
    setreg t0, :Net.Check

    WriteNetFile.compare:
        beq s2, zero, :WriteNetFile.end
        addiu s2, s2, -1

        lbu t1, $0(t0)
        lbu t2, $0(s1)
        addiu t0, t0, 1
        beq t1, t2, :WriteNetFile.compare
        addiu s1, s1, 1

    WriteNetFile.other:
        return :Text.CannotWrite

    WriteNetFile.end:
        return 0
}


//------------------------------------------------------------------------------
// Deletes the folder and all that is in it
//------------------------------------------------------------------------------
fnc RemoveNetFolder(EE a0) \s0,s1                       // slot
{
    s0 = a0
    setreg s1, :Text.NoText                 // the path of the folder it is in
    call AddText(:Work.Path, :Text.Slash)
    call AddText(v0, :Text.NetFolder)
    call CardList(s0, :Work.Path, :Work.List, 1)
    if (v0 <= 0)
    {
        return :Text.CannotRead
    }

    call CollectTree(s0, s1, :Work.List)
    if (v0 != zero)
    {
        return
    }

    call FindProtected()
    if (v0 != zero)
    {
        return
    }

    call DeleteNodes(s0, s1)
}


//==============================================================================
// Writing a configuration
//==============================================================================

//------------------------------------------------------------------------------
// The interface, for a new one also what goes with it, then the list. Net.Index and Net.File
// are what is there now.
//------------------------------------------------------------------------------
fnc WriteForm(EE a0, EE a1) \s0,s1,s2,s3                // slot, 0 = a new one
{
    s0 = a0
    s1 = a1
    setreg t0, :Net.Index
    lbu s3, $0(t0)                          // s3 = 0: there is no folder yet
    if (s3 == zero)
    {
        call NewNetFolder(s0)
        bne v0, zero, :WriteForm.failed
        nop
    }

    if (s1 == zero)
    {
        call FreeName(:Form.File, :Text.Interface, :Text.Encoded)
    }

    call MakeConfig()
    s2 = v0
    call NetCode(:Work.Buffer, s2, 1)
    call WriteNetFile(s0, :Form.File, :Work.Buffer, s2)
    bne v0, zero, :WriteForm.failed
    nop

    if (s1 == zero)
    {
        call NewCombination(s0)
        bne v0, zero, :WriteForm.failed
        nop
    }
    else
    {
        call RenameConfig()
    }

    call TextEnd(:Work.Buffer)
    setreg t0, :Work.Buffer
    subu a3, v0, t0
    addiu t0, zero, :Net.IndexRoom
    addiu t0, t0, -32
    slt t0, a3, t0
    if (t0 == zero)                         // it could not be read again
    {
        return :Text.TooMany
    }

    call WriteNetFile(s0, :Text.NetFolder, :Work.Buffer, a3)
    bne v0, zero, :WriteForm.failed
    nop

    return 0

    WriteForm.failed:
        s2 = v0
        if (s3 == zero)                     // take the new folder back
        {
            call RemoveNetFolder(s0)
        }

        return s2
}


//------------------------------------------------------------------------------
// Makes the folder with its picture for the list of saves
//------------------------------------------------------------------------------
fnc NewNetFolder(EE a0) \s0                             // slot
{
    s0 = a0
    call AddText(:Work.Path, :Text.Slash)
    call AddText(v0, :Text.NetFolder)
    call CardOpen(s0, :Work.Path, :Open.Folder)
    if (v0 != zero)
    {
        return :Text.CannotWrite
    }

    call WriteNetAsset(s0, :Text.IconName, :Assets.NetSys)
    if (v0 == zero)
    {
        call WriteNetAsset(s0, :Text.NetIcon, :Assets.NetIcon)
    }
}


//------------------------------------------------------------------------------
fnc WriteNetAsset(EE a0, EE a1, EE a2)                  // slot, name, asset
{
    lw t0, :Asset.Address(a2)
    lw a3, :Asset.Size(a2)
    setreg t1, :Work.Buffer
    addu t2, t0, a3

    WriteNetAsset.next:
        lw t3, $0(t0)
        addiu t0, t0, 4
        sltu t4, t0, t2
        sw t3, $0(t1)
        bne t4, zero, :WriteNetAsset.next
        addiu t1, t1, 4

    call WriteNetFile(a0, a1, :Work.Buffer, a3)
}


//------------------------------------------------------------------------------
// Writes the text of the form to Work.Buffer: the lines of Net.File that it does not replace,
// then its own. Returns the bytes.
//------------------------------------------------------------------------------
fnc MakeConfig(void) \s0,s1,s2
{
    setreg s0, :Net.File
    setreg s1, :Work.Buffer

    MakeConfig.line:
        lbu t0, $0(s0)
        beq t0, zero, :MakeConfig.own
        nop

        call LineKind(s0)
        if (v0 < 0)
        {
            call CopyLine(s1, s0)
            s1 = v0
        }

        call LineAfter(s0)
        s0 = v0
        beq zero, zero, :MakeConfig.line
        nop

    MakeConfig.own:
    setreg s0, :Form
    lw t0, :Form.Auto(s0)
    if (t0 != zero)
    {
        call AddText(s1, :Line.Dhcp)
        call AddText(v0, :Text.LineEnd)
        s1 = v0
    }
    else
    {
        call AddText(s1, :Line.NoDhcp)
        call AddText(v0, :Text.LineEnd)
        lw a2, :Form.Address(s0)
        call AddSetting(v0, :Line.Address, a2, :Text.QuoteEnd)
        lw a2, :Form.Mask(s0)
        call AddSetting(v0, :Line.Mask, a2, :Text.QuoteEnd)
        s1 = v0
        lw a2, :Form.Gateway(s0)
        if (a2 != zero)
        {
            call AddSetting(s1, :Line.Route, a2, :Text.RouteEnd)
            s1 = v0
        }
    }

    lw t0, :Form.DnsAuto(s0)
    if (t0 == zero)
    {
        lw a2, :Form.Dns1(s0)
        if (a2 != zero)
        {
            call AddSetting(s1, :Line.Dns, a2, :Text.LineEnd)
            s1 = v0
        }

        lw a2, :Form.Dns2(s0)
        if (a2 != zero)
        {
            call AddSetting(s1, :Line.Dns, a2, :Text.LineEnd)
            s1 = v0
        }
    }

    setreg t0, :Work.Buffer
    subu v0, s1, t0
}


//------------------------------------------------------------------------------
// Adds a line with an address
//------------------------------------------------------------------------------
fnc AddSetting(EE a0, EE a1, EE a2, EE a3) \s0,s1       // where to, start of the line, address,
{                                                       // its end
    s0 = a2
    s1 = a3
    call AddText(a0, a1)
    addiu t1, zero, 32                      // a space, for the two in quotes a quote after it
    sb t1, $0(v0)
    addiu v0, v0, 1
    setreg t0, :Text.QuoteEnd
    if (s1 == t0)
    {
        addiu t1, zero, 34
        sb t1, $0(v0)
        addiu v0, v0, 1
    }

    call AddAddress(v0, s0)
    call AddText(v0, s1)
}


//------------------------------------------------------------------------------
fnc AddAddress(EE a0, EE a1) \s0,s1                     // where to, address
{
    s0 = a1
    v0 = a0
    for (s1 = 0; s1 < 4; s1++)
    {
        if (s1 != zero)
        {
            addiu t0, zero, 46              // .
            sb t0, $0(v0)
            addiu v0, v0, 1
        }

        srl a1, s0, 24
        andi a1, a1, $ff
        sll s0, s0, 8
        call AddNumber(v0, a1)
    }
}


//------------------------------------------------------------------------------
// Writes the combination of a new interface, and the device if there is none. The new list is in
// Work.Buffer then.
//------------------------------------------------------------------------------
fnc NewCombination(EE a0) \s0,s1,s2                     // slot
{
    s0 = a0
    s2 = 0                                  // s2 = 1: the device is new
    setreg s1, :Net.Index                   // the first device in the list

    NewCombination.find:
        lbu t0, $0(s1)
        beq t0, zero, :NewCombination.device
        nop

        call LineType(s1)
        if (v0 == 50)
        {
            call LineFile(s1)
            call CopyField(:Net.Name, v0, 32)
            beq zero, zero, :NewCombination.write
            nop
        }

        call LineAfter(s1)
        s1 = v0
        beq zero, zero, :NewCombination.find
        nop

    NewCombination.device:
        s2 = 1
        call AddText(:Net.Name, :Text.DeviceFile)
        call AddText(:Work.Buffer, :Text.NetHeader)
        call AddText(v0, :Text.NewDevice)
        setreg t0, :Work.Buffer
        subu s1, v0, t0
        call NetCode(:Work.Buffer, s1, 1)
        call WriteNetFile(s0, :Net.Name, :Work.Buffer, s1)
        bne v0, zero, :NewCombination.end
        nop

    NewCombination.write:                   // interface "a + b" "a" "b"
        call AddText(:Work.Buffer, :Text.NetHeader)
        call AddText(v0, :Text.Combine)
        call AddText(v0, :Form.File)
        call AddText(v0, :Text.Plus)
        call AddText(v0, :Net.Name)
        call AddText(v0, :Text.QuoteNext)
        call AddText(v0, :Form.File)
        call AddText(v0, :Text.QuoteNext)
        call AddText(v0, :Net.Name)
        call AddText(v0, :Text.QuoteEnd)
        call AddText(v0, :Text.LineEnd)
        setreg t0, :Work.Buffer
        subu s1, v0, t0
        call FreeName(:Net.Name2, :Text.Combination, :Text.Plain)
        call WriteNetFile(s0, :Net.Name2, :Work.Buffer, s1)
        bne v0, zero, :NewCombination.end
        nop


    //---------------------------------------------------------------- the list
    call CountLines(:Net.Index, 48)
    s0 = v0
    call AddText(:Work.Buffer, :Net.Index)
    call EndLine(:Work.Buffer, v0)
    call AddText(v0, :Text.ListCombination)
    call AddText(v0, :Net.Name2)
    call AddText(v0, :Text.CombinationName)
    addiu a1, s0, 1
    call AddNumber(v0, a1)
    call AddText(v0, :Text.LineEnd)
    call AddText(v0, :Text.ListInterface)
    call AddText(v0, :Form.File)
    call AddText(v0, :Text.Comma)
    call AddText(v0, :Form.Name)
    call AddText(v0, :Text.LineEnd)
    if (s2 != zero)
    {
        call AddText(v0, :Text.ListDevice)
    }

    v0 = 0

    NewCombination.end:
}


//------------------------------------------------------------------------------
// Copies the list to Work.Buffer, with the name of the form for its interface
//------------------------------------------------------------------------------
fnc RenameConfig(void) \s0,s1
{
    setreg s0, :Net.Index
    setreg s1, :Work.Buffer

    RenameConfig.next:
        lbu t0, $0(s0)
        beq t0, zero, :RenameConfig.end
        nop

        call IsConfig(s0, :Form.File)
        if (v0 != zero)
        {
            call AddText(s1, :Text.ListInterface)
            call AddText(v0, :Form.File)
            call AddText(v0, :Text.Comma)
            call AddText(v0, :Form.Name)
            call AddText(v0, :Text.LineEnd)
        }
        else
        {
            call CopyLine(s1, s0)
        }

        s1 = v0
        call LineAfter(s0)
        s0 = v0
        beq zero, zero, :RenameConfig.next
        nop

    RenameConfig.end:
        sb zero, $0(s1)
}


//------------------------------------------------------------------------------
// Makes a name that is not in the list: the start, three digits, the end
//------------------------------------------------------------------------------
fnc FreeName(EE a0, EE a1, EE a2) \s0,s1,s2,s3          // where to, start, end
{
    s0 = a0
    s1 = a1
    s2 = a2
    s3 = 0

    FreeName.next:
        call AddText(s0, s1)
        addiu t0, zero, 100
        divu s3, t0
        mflo t0
        mfhi a1
        addiu a2, t0, 48
        call AddTwo(v0, a1, a2)
        call AddText(v0, s2)
        call FindText(:Net.Index, s0)
        bne v0, zero, :FreeName.next
        addiu s3, s3, 1
}


//==============================================================================
// Reading a configuration
//==============================================================================

//------------------------------------------------------------------------------
// Fills the form from the lines of Net.File
//------------------------------------------------------------------------------
fnc TakeForm(void) \s0,s1,s2
{
    setreg s0, :Form
    addiu t0, zero, 1
    sw t0, :Form.Auto(s0)
    sw t0, :Form.DnsAuto(s0)
    sw zero, :Form.Address(s0)
    sw zero, :Form.Mask(s0)
    sw zero, :Form.Gateway(s0)
    sw zero, :Form.Dns1(s0)
    sw zero, :Form.Dns2(s0)
    setreg s1, :Net.File

    TakeForm.next:
        lbu t0, $0(s1)
        beq t0, zero, :TakeForm.end
        nop

        call LineKind(s1)
        s2 = v0                             // number in Net.Lines; v1 = what follows
        if (s2 == zero)
        {
            addiu t0, zero, 1
            sw t0, :Form.Auto(s0)
        }

        if (s2 == 1)
        {
            sw zero, :Form.Auto(s0)
        }

        if (s2 > 1)
        {
            call ReadAddress(v1)
            if (s2 == 2)
            {
                sw v0, :Form.Address(s0)
            }

            if (s2 == 3)
            {
                sw v0, :Form.Mask(s0)
            }

            if (s2 == 4)
            {
                lw t0, :Form.Dns1(s0)
                sw zero, :Form.DnsAuto(s0)
                if (t0 == zero)
                {
                    sw v0, :Form.Dns1(s0)
                }
                else
                {
                    sw v0, :Form.Dns2(s0)
                }
            }

            if (s2 > 4)
            {
                sw v0, :Form.Gateway(s0)
            }
        }

        call LineAfter(s1)
        s1 = v0
        beq zero, zero, :TakeForm.next
        nop

    TakeForm.end:
        call SuggestAddresses()
}


//------------------------------------------------------------------------------
// What the form starts with when automatic is switched off
//------------------------------------------------------------------------------
fnc SuggestAddresses(void)
{
    setreg t9, :Form
    lw t0, :Form.Auto(t9)
    if (t0 != zero)
    {
        setreg t0, $c0a80002                // 192.168.0.2
        sw t0, :Form.Address(t9)
        setreg t0, $c0a80001
        sw t0, :Form.Gateway(t9)
        sw zero, :Form.Mask(t9)
    }

    lw t0, :Form.Mask(t9)
    if (t0 == zero)
    {
        setreg t0, $ffffff00
        sw t0, :Form.Mask(t9)
    }

    lw t0, :Form.DnsAuto(t9)
    if (t0 != zero)
    {
        setreg t0, $c0a80001
        sw t0, :Form.Dns1(t9)
    }
}


//------------------------------------------------------------------------------
// Returns which line of Net.Lines this is, or -1, and in v1 what follows
//------------------------------------------------------------------------------
fnc LineKind(EE a0) \s0,s1,s2                           // line
{
    s0 = a0
    setreg s1, :Net.Lines
    s2 = 0

    LineKind.space:
        lbu t0, $0(s0)
        addiu t1, zero, 32
        beq t0, t1, :LineKind.space
        addiu s0, s0, 1

    addiu s0, s0, -1

    LineKind.next:
        lw a1, $0(s1)
        if (a1 == zero)
        {
            return -1
        }

        call StartsWith(s0, a1)
        if (v0 != zero)
        {
            lbu t0, $0(v0)                  // the word ends there
            if (t0 < 33)
            {
                daddu v1, v0, zero
                return s2
            }
        }

        addiu s1, s1, 4
        beq zero, zero, :LineKind.next
        addiu s2, s2, 1
}

Net.Lines:
    hexcode :Line.Dhcp
    hexcode :Line.NoDhcp
    hexcode :Line.Address
    hexcode :Line.Mask
    hexcode :Line.Dns
    hexcode :Line.Route
    hexcode :Line.Route2
    hexcode 0

string Line.Dhcp "dhcp"
string Line.NoDhcp "-dhcp"
string Line.Address "address"
string Line.Mask "netmask"
string Line.Dns "nameserver add"
string Line.Route "route add -net 0.0.0.0 gw"
string Line.Route2 "route add -net default gw"


//------------------------------------------------------------------------------
// Returns the address in a text, after spaces and a quote; 0 if it is none
//------------------------------------------------------------------------------
fnc ReadAddress(EE a0)
{
    ReadAddress.start:
        lbu t0, $0(a0)
        addiu t1, zero, 32
        beq t0, t1, :ReadAddress.start
        addiu a0, a0, 1

    addiu t1, zero, 34                      // "
    beq t0, t1, :ReadAddress.parts
    nop

    addiu a0, a0, -1

    ReadAddress.parts:
    v0 = 0
    addiu t9, zero, 4

    ReadAddress.part:
        t2 = 0                              // t2 = number, t3 = its digits
        t3 = 0

        ReadAddress.digit:
            lbu t0, $0(a0)
            addiu t0, t0, -48
            sltiu t1, t0, 10
            beq t1, zero, :ReadAddress.partEnd
            sll t1, t2, 3

            sll t2, t2, 1
            addu t2, t2, t1
            addu t2, t2, t0
            addiu t3, t3, 1
            sltiu t1, t3, 4
            bne t1, zero, :ReadAddress.digit
            addiu a0, a0, 1

        beq zero, zero, :ReadAddress.none
        nop

        ReadAddress.partEnd:
        beq t3, zero, :ReadAddress.none
        sltiu t1, t2, 256

        beq t1, zero, :ReadAddress.none
        sll v0, v0, 8

        or v0, v0, t2
        addiu t9, t9, -1
        beq t9, zero, :ReadAddress.end
        addiu a0, a0, 1

        addiu t1, zero, -2                  // . less 48
        beq t0, t1, :ReadAddress.part
        nop

    ReadAddress.none:
        return 0

    ReadAddress.end:
}


//==============================================================================
// Lines of a text
//==============================================================================

//------------------------------------------------------------------------------
fnc LineAfter(EE a0)                                    // line; returns the next one
{
    addiu t1, zero, 10

    LineAfter.next:
        lbu t0, $0(a0)
        beq t0, zero, :LineAfter.end
        daddu v0, a0, zero

        bne t0, t1, :LineAfter.next
        addiu a0, a0, 1

    addiu v0, v0, 1

    LineAfter.end:
}


//------------------------------------------------------------------------------
// Copies a line and ends it. Returns where the next one can follow.
//------------------------------------------------------------------------------
fnc CopyLine(EE a0, EE a1)                              // where to, line
{
    CopyLine.next:
        lbu t0, $0(a1)
        addiu a1, a1, 1
        beq t0, zero, :CopyLine.end
        addiu t1, zero, 10

        beq t0, t1, :CopyLine.end
        nop

        sb t0, $0(a0)
        beq zero, zero, :CopyLine.next
        addiu a0, a0, 1

    CopyLine.end:
        sb t1, $0(a0)
        sb zero, $1(a0)
        addiu v0, a0, 1
}


//------------------------------------------------------------------------------
// Adds a line end if the last line has none
//------------------------------------------------------------------------------
fnc EndLine(EE a0, EE a1)                               // start of the text, its end
{
    daddu v0, a1, zero
    if (a0 != a1)
    {
        lbu t0, -$1(a1)
        addiu t1, zero, 10
        if (t0 != t1)
        {
            sb t1, $0(a1)
            sb zero, $1(a1)
            addiu v0, a1, 1
        }
    }
}


//------------------------------------------------------------------------------
fnc TextEnd(EE a0)                                      // returns where the zero is
{
    daddu v0, a0, zero

    TextEnd.next:
        lbu t0, $0(v0)
        bne t0, zero, :TextEnd.next
        addiu v0, v0, 1

    addiu v0, v0, -1
}


//------------------------------------------------------------------------------
// Returns what follows if a text starts with another one, else 0
//------------------------------------------------------------------------------
fnc StartsWith(EE a0, EE a1)                            // text, start
{
    StartsWith.next:
        lbu t1, $0(a1)
        beq t1, zero, :StartsWith.end
        lbu t0, $0(a0)

        addiu a1, a1, 1
        beq t0, t1, :StartsWith.next
        addiu a0, a0, 1

    return 0

    StartsWith.end:
        daddu v0, a0, zero
}


//------------------------------------------------------------------------------
// Returns 1 if a text has another one in it
//------------------------------------------------------------------------------
fnc FindText(EE a0, EE a1) \s0,s1
{
    s0 = a0
    s1 = a1

    FindText.next:
        lbu t0, $0(s0)
        if (t0 == zero)
        {
            return 0
        }

        call StartsWith(s0, s1)
        if (v0 != zero)
        {
            return 1
        }

        beq zero, zero, :FindText.next
        addiu s0, s0, 1
}


//==============================================================================
// Lines of the list
//==============================================================================

//------------------------------------------------------------------------------
// Returns the character of the type if it is a line with a file, else 0
//------------------------------------------------------------------------------
fnc LineType(EE a0) \s0                                 // line
{
    lbu s0, $0(a0)
    lbu t0, $1(a0)
    if (t0 != 44)                           // ,
    {
        return 0
    }

    call LineFile(a0)
    if (v0 != zero)
    {
        v0 = s0
    }
}


//------------------------------------------------------------------------------
fnc LineFile(EE a0)                                     // line; returns its third field, or 0
{
    addiu t9, zero, 2

    LineFile.next:
        lbu t0, $0(a0)
        addiu a0, a0, 1
        if (t0 < 32)
        {
            return 0
        }

        addiu t1, zero, 44                  // ,
        bne t0, t1, :LineFile.next
        nop

        addiu t9, t9, -1
        bne t9, zero, :LineFile.next
        nop

    daddu v0, a0, zero
}


//------------------------------------------------------------------------------
// Copies up to the next comma or the end of the line. Returns the bytes; v1 = what follows.
//------------------------------------------------------------------------------
fnc CopyField(EE a0, EE a1, EE a2)                      // where to, field, room
{
    daddu t9, a0, zero
    addiu a2, a2, -1

    CopyField.next:
        lbu t0, $0(a1)
        sltiu t1, t0, 32
        bne t1, zero, :CopyField.end
        addiu t1, zero, 44                  // ,

        beq t0, t1, :CopyField.end
        nop

        beq a2, zero, :CopyField.end
        addiu a2, a2, -1

        sb t0, $0(a0)
        addiu a1, a1, 1
        beq zero, zero, :CopyField.next
        addiu a0, a0, 1

    CopyField.end:
        sb zero, $0(a0)
        subu v0, a0, t9
        daddu v1, a1, zero
}


//------------------------------------------------------------------------------
fnc CountLines(EE a0, EE a1) \s0,s1,s2                  // list, character of the type
{
    s0 = a0
    s1 = a1
    s2 = 0

    CountLines.next:
        lbu t0, $0(s0)
        if (t0 == zero)
        {
            return s2
        }

        call LineType(s0)
        if (v0 == s1)
        {
            addiu s2, s2, 1
        }

        call LineAfter(s0)
        beq zero, zero, :CountLines.next
        daddu s0, v0, zero
}


//------------------------------------------------------------------------------
// Returns 1 if a line is the interface with that file
//------------------------------------------------------------------------------
fnc IsConfig(EE a0, EE a1) \s0,s1                       // line, name of the file
{
    s0 = a0
    s1 = a1
    call LineType(s0)
    if (v0 != 49)
    {
        return 0
    }

    call LineFile(s0)
    call CopyField(:Net.Name2, v0, 32)
    call SameText(:Net.Name2, s1)
}


//------------------------------------------------------------------------------
// Returns 1 if a line goes when Form.File is deleted: it is it, or a combination with it
//------------------------------------------------------------------------------
fnc LineGoes(EE a0, EE a1) \s0,s1                       // slot, line
{
    s0 = a0
    s1 = a1
    call LineType(s1)
    if (v0 == 48)
    {
        call LineFile(s1)
        call CopyField(:Net.Name2, v0, 32)
        call ReadNetFile(s0, :Net.Name2, :Net.File, :Net.FileRoom)
        if (v0 < 0)
        {
            return 0
        }

        call FindText(:Net.File, :Form.File)
        return
    }

    call IsConfig(s1, :Form.File)
}


//------------------------------------------------------------------------------
// Fills Net.List from the list. Returns how many there are.
//------------------------------------------------------------------------------
fnc KeepConfigs(void) \s0,s1,s2
{
    setreg s0, :Net.Index
    setreg s1, :Net.List
    s2 = 0

    KeepConfigs.next:
        lbu t0, $0(s0)
        beq t0, zero, :KeepConfigs.end
        nop

        call LineType(s0)
        if (v0 == 49)
        {
            call LineFile(s0)
            addiu a0, s1, :Config.File
            call CopyField(a0, v0, 16)
            if (v0 != zero)
            {
                lbu t0, $0(v1)
                if (t0 == 44)               // its name
                {
                    addiu a1, v1, 1
                    call CopyField(s1, a1, :Config.File)
                }
                else
                {
                    addiu a1, s1, :Config.File
                    call AddText(s1, a1)
                }

                addiu s1, s1, :Config.Next
                addiu s2, s2, 1
                if (s2 == :Config.Most)
                {
                    return s2
                }
            }
        }

        call LineAfter(s0)
        beq zero, zero, :KeepConfigs.next
        daddu s0, v0, zero

    KeepConfigs.end:
        return s2
}


//==============================================================================
// Encoding
//==============================================================================

//------------------------------------------------------------------------------
// Every 16 bits are turned to the left and inverted; how far, 24 numbers in turn say, three
// from each byte of the iLink ID. An odd last byte is turned by itself.
//------------------------------------------------------------------------------
fnc NetCode(EE a0, EE a1, EE a2)                        // text, bytes, 1 = encode, 0 = decode
{
    setreg t0, :Setup.Data
    addiu t0, t0, $31                       // Data.Ilink, after the status
    setreg t1, :Net.Turns
    addiu t2, zero, 8

    NetCode.turns:
        lbu t3, $0(t0)
        srl t4, t3, 5
        addiu t4, t4, 1
        sb t4, $0(t1)
        srl t4, t3, 2
        andi t4, t4, 7
        addiu t4, t4, 1
        sb t4, $1(t1)
        andi t4, t3, 3
        addiu t4, t4, 1
        sb t4, $2(t1)
        addiu t0, t0, 1
        addiu t2, t2, -1
        bne t2, zero, :NetCode.turns
        addiu t1, t1, 3

    t9 = 0                                  // t9 = number of the turn

    NetCode.next:
        blez a1, :NetCode.end
        setreg t1, :Net.Turns

        addu t1, t1, t9
        lbu t1, $0(t1)                      // t1 = how far
        addiu t9, t9, 1
        if (t9 == 24)
        {
            t9 = 0
        }

        lbu t2, $0(a0)                      // t2 = the bits, t3 = how many
        addiu t3, zero, 8
        ori t6, zero, $ff
        if (a1 != 1)
        {
            lbu t4, $1(a0)
            sll t4, t4, 8
            or t2, t2, t4
            addiu t3, zero, 16
            ori t6, zero, $ffff
        }

        if (a2 == zero)
        {
            xor t2, t2, t6
            subu t1, t3, t1                 // the rest of a whole turn
        }

        subu t4, t3, t1
        sllv t5, t2, t1
        srlv t4, t2, t4
        or t2, t5, t4
        and t2, t2, t6
        if (a2 != zero)
        {
            xor t2, t2, t6
        }

        sb t2, $0(a0)
        if (a1 != 1)
        {
            srl t2, t2, 8
            sb t2, $1(a0)
        }

        addiu a1, a1, -2
        beq zero, zero, :NetCode.next
        addiu a0, a0, 2

    NetCode.end:
}


//==============================================================================
// Texts of the files
//==============================================================================

string Text.NetFolder "BWNETCNF"
string Text.NetIcon "network.ico"
string Text.NetHeader "# <Sony Computer Entertainment Inc.>"
string Text.NewConfig "\n\ntype nic\n"
string Text.NewDevice "\n\ntype nic\nvendor \"SCE\"\nproduct \"Ethernet (Network Adaptor)\"\nphy_config auto\n"
string Text.Combine "\n\ninterface \""
string Text.Plus " + "
string Text.QuoteNext "\" \""
string Text.QuoteEnd "\"\n"
string Text.RouteEnd " netmask 0.0.0.0\n"
string Text.LineEnd "\n"
string Text.Interface "ifc"
string Text.Combination "net"
string Text.Encoded ".dat"
string Text.Plain ".cnf"
string Text.DeviceFile "dev000.dat"
string Text.ListCombination "0,1,"
string Text.ListInterface "1,1,"
string Text.ListDevice "2,1,dev000.dat,SCE/Ethernet (Network Adaptor)\n"
string Text.CombinationName ",Combination"
string Text.Comma ","
string Text.Slash "/"
string Text.NoText ""
string Text.OtherConsole "It was made on another console"
