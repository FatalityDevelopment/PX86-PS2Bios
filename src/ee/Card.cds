/*******************************************************************************
 Browser - the memory cards: free space and saves of both slots

 MCSERV and MCMAN, IOP modules of the ROM, answer for the cards. UpdateCards goes one step
 on each time an answer has come. A round looks at one slot, then at most reads one save's
 title; the next round takes the other slot. Nothing here writes to a card; FileWork.cds does.

 A save is a folder. Its title is in the file icon.sys, in Shift-JIS. If the font cannot
 show the title, the name of the folder takes its place.
 ******************************************************************************/

define Card.Open            $71             // functions of Service.Card
define Card.Close           $72
define Card.Read            $73
define Card.Write           $74
define Card.GetList         $76
define Card.GetInfo         $78
define Card.Remove          $79
define Card.SetInfo         $7c

define Open.Read            $0001           // flags of Card.Open
define Open.New             $0202           // makes a file to write to
define Open.Folder          $0040           // makes a folder

define Info.Dates           3               // flags of Card.SetInfo
define Info.All             7               // the attributes, too
define Info.Name            16

define Info.Type            $00             // what Card.GetInfo writes to Card.Info
define Info.Free            $04

define File.Size            $10             // entry of Card.GetList; dates of its start and last
define File.Attributes      $14             // change at $00 and $08; $20 = a folder
define File.Name            $20

define Icon.Magic           $00             // icon.sys
define Icon.SecondLine      $06             // where the title's second line starts
define Icon.Title           $c0             // 68 bytes
define Icon.Used            272             // bytes to read, a multiple of 16

define Card.AskEvery        15              // frames
define Card.AskIdle         40              // the same while the menu is on the screen
define Card.GiveUp          300


//==============================================================================
// Steps
//==============================================================================

//------------------------------------------------------------------------------
// Runs once a frame, from the start on: the menu must know if there is a card. Starts no
// round when a game is about to start, but always ends them: a file must not stay open, and
// UpdateDisc and UpdateStart wait for it. With a boot ROM the IOP is not the browser's to use.
//------------------------------------------------------------------------------
fnc UpdateCards(void) \s0,s1
{
    setreg t0, :Rpc
    lw t1, :Rpc.Busy(t0)
    if (t1 != zero)
    {
        return
    }

    setreg s0, :Card
    lw t0, :Card.Step(s0)
    if (t0 < 2)
    {
        setreg t1, :Work                    // a job in the background uses the IOP
        lw t1, :Work.Lock(t1)
        if (t1 != zero)
        {
            return
        }

        setreg t1, :Vars
        lw t2, :Var.Mailbox(t1)
        if (t2 != zero)
        {
            return
        }

        lw t1, :Var.Stage(t1)
        if (t1 == :Stage.Start)             // the IOP is left alone before a game starts
        {
            return
        }
    }

    lw s1, :Card.Slot(s0)                   // s1 = the slot's variables
    sll s1, s1, 4
    addu s1, s1, s0
    addiu s1, s1, :Card.Slots

    sll t0, t0, 2
    setreg t1, :UpdateCards.steps
    addu t0, t1, t0
    lw t0, $0(t0)
    jr t0
    nop


    //---------------------------------------------------------------- 0: connect
    UpdateCards.connect:
        call OpenRpc()
        if (v0 == zero)                     // the IOP is still starting: wait a while
        {
            lw t0, :Card.Pause(s0)
            addiu t0, t0, 1
            sw t0, :Card.Pause(s0)
            if (t0 != :Card.GiveUp)
            {
                return
            }
        }

        addiu a0, zero, 7
        if (v0 > 0)
        {
            sw zero, :Card.Pause(s0)
            call OpenService(:Service.Card, :Rpc.Card, :Card.Modules)
            addiu a0, zero, 8
        }

        call NextCardStep(a0)
        return

    UpdateCards.service:                    // MCSERV starts its service some time later
        setreg t0, :Rpc.Card
        lw t0, $0(t0)
        addiu a0, zero, 1
        if (t0 != zero)
        {
            sw zero, :Card.Pause(s0)
            call NextCardStep(a0)
            return
        }

        lw t0, :Card.Pause(s0)
        addiu t0, t0, 1
        sw t0, :Card.Pause(s0)
        if (t0 == :Card.GiveUp)
        {
            call NextCardStep(7)
            return
        }

        andi t0, t0, 7
        if (t0 == zero)
        {
            call StartBind(:Service.Card, :Rpc.Card)
        }

        return


    //---------------------------------------------------------------- 1 to 3: a slot
    UpdateCards.ask:
        lw t0, :Card.Pause(s0)
        if (t0 != zero)
        {
            addiu t0, t0, -1
            sw t0, :Card.Pause(s0)
            return
        }

        call ClearArgs()
        setreg t0, :Rpc.Args
        lw t1, :Card.Slot(s0)
        sw t1, $04(t0)                      // port
        addiu t1, zero, 1
        sw t1, $0c(t0)                      // the type is wanted
        sw t1, $10(t0)                      // the free space, too
        setreg t1, :Card.Info.Bus
        sw t1, $1c(t0)
        setreg t0, :Card.Info
        sw zero, :Info.Type(t0)
        sw zero, :Info.Free(t0)
        call StartCall(:Rpc.Card, :Card.GetInfo, 48, 4)
        call NextCardStep(2)
        return

    UpdateCards.info:                       // 0 = the same card, -1 = another one,
        setreg t0, :Rpc.Reply               // -2 = not formatted, below = none
        lw t0, $0(t0)
        setreg t1, :Card.Info
        lw t2, :Info.Type(t1)
        lw t3, :Info.Free(t1)
        addiu t4, zero, :Slot.Empty
        if (t2 == 1)                        // PlayStation card
        {
            addiu t4, zero, :Slot.Ps1
        }

        if (t2 == 3)                        // PocketStation
        {
            addiu t4, zero, :Slot.Ps1
        }

        if (t2 == 2)
        {
            if (t0 == -2)
            {
                addiu t4, zero, :Slot.Unformatted
            }

            if (t0 >= -1)
            {
                sw t3, :Slot.Free(s1)
                if (t0 != zero)
                {
                    lw a0, :Card.Slot(s0)
                    call CountChange(a0)
                }

                lw t5, :Slot.State(s1)
                if (t0 == zero)
                {
                    if (t5 == :Slot.Ready)
                    {
                        goto :UpdateCards.title
                    }
                }

                sw zero, :Slot.State(s1)    // Slot.Checking
                sw zero, :Slot.Count(s1)
                call StartList()
                call NextCardStep(3)
                return
            }
        }

        sw t4, :Slot.State(s1)
        sw zero, :Slot.Count(s1)
        goto :UpdateCards.endRound

    UpdateCards.list:
        setreg t0, :Rpc.Reply
        lw a0, $0(t0)
        addiu t1, zero, :Slot.Failed
        if (a0 >= 0)
        {
            call KeepFolders(a0)
            sw v0, :Slot.Count(s1)
            sw zero, :Slot.Titles(s1)
            addiu t1, zero, :Slot.Ready
        }

        sw t1, :Slot.State(s1)
        goto :UpdateCards.endRound


    //---------------------------------------------------------------- 4 to 6: a title
    UpdateCards.title:
        lw t0, :Slot.Titles(s1)
        lw t1, :Slot.Count(s1)
        if (t0 >= t1)
        {
            goto :UpdateCards.endRound
        }

        call StartIcon(t0)
        call NextCardStep(4)
        return

    UpdateCards.opened:
        sw zero, :Card.Got(s0)
        setreg t0, :Rpc.Reply
        lw t1, $0(t0)
        if (t1 < 0)                         // there is no icon.sys
        {
            goto :UpdateCards.setTitle
        }

        sw t1, :Card.File(s0)
        call ClearArgs()
        setreg t0, :Rpc.Args
        lw t1, :Card.File(s0)
        sw t1, $00(t0)
        addiu t1, zero, :Icon.Used
        sw t1, $0c(t0)
        setreg t1, :Card.Icon.Bus
        sw t1, $18(t0)
        setreg t1, :Card.Info.Bus           // bytes in front of the first 16 of memory: none
        sw t1, $1c(t0)
        call StartCall(:Rpc.Card, :Card.Read, 48, 4)
        call NextCardStep(5)
        return

    UpdateCards.read:
        setreg t0, :Rpc.Reply
        lw t0, $0(t0)
        sw t0, :Card.Got(s0)
        call ClearArgs()
        setreg t0, :Rpc.Args
        lw t1, :Card.File(s0)
        sw t1, $00(t0)
        call StartCall(:Rpc.Card, :Card.Close, 48, 4)
        call NextCardStep(6)
        return

    UpdateCards.setTitle:                   // also when the file was closed
        lw a0, :Slot.Titles(s1)
        call SetTitle(a0)
        lw t0, :Slot.Titles(s1)
        addiu t0, t0, 1
        sw t0, :Slot.Titles(s1)

    UpdateCards.endRound:                   // the other slot is next
        call NextCardStep(1)
        lw t0, :Card.Slot(s0)
        xori t0, t0, 1
        sw t0, :Card.Slot(s0)
        lw t1, :Slot.Titles(s1)
        lw t2, :Slot.Count(s1)
        setreg t3, :Vars
        lw t4, :Var.Panel(t3)
        addiu t3, zero, :Card.AskEvery
        if (t4 == zero)
        {
            addiu t3, zero, :Card.AskIdle
        }

        if (t1 < t2)                        // go on at once while titles are missing
        {
            t3 = 0
        }

        sw t3, :Card.Pause(s0)

    UpdateCards.nothing:
}

UpdateCards.steps:
    hexcode :UpdateCards.connect
    hexcode :UpdateCards.ask
    hexcode :UpdateCards.info
    hexcode :UpdateCards.list
    hexcode :UpdateCards.opened
    hexcode :UpdateCards.read
    hexcode :UpdateCards.setTitle
    hexcode :UpdateCards.nothing            // 7: there is no service
    hexcode :UpdateCards.service            // 8: comes after 0

Card.Modules:
    hexcode :Text.Sio2man
    hexcode :Text.Mcman
    hexcode :Text.Mcserv
    hexcode 0

string Text.Mcman "rom0:MCMAN"
string Text.Mcserv "rom0:MCSERV"


//------------------------------------------------------------------------------
fnc InitCards(void)
{
    setreg t0, :Card
    addiu t1, zero, :Slot.Empty
    sw t1, $20(t0)                          // Slot.State of both slots
    sw t1, $30(t0)
}


//------------------------------------------------------------------------------
// Returns which slots have a card: 1 = the first, 2 = the second, 3 = both, 0 = none
//------------------------------------------------------------------------------
// Another card is in a slot. Changes only t5 and t6.
//------------------------------------------------------------------------------
fnc CountChange(EE a0)                                  // slot
{
    setreg t5, :Card.Changes
    sll t6, a0, 2
    addu t5, t5, t6
    lw t6, $0(t5)
    addiu t6, t6, 1
    sw t6, $0(t5)
}


//------------------------------------------------------------------------------
fnc CardsIn(void)
{
    setreg t0, :Card
    lw t1, $20(t0)
    lw t2, $30(t0)
    v0 = 0
    if (t1 != :Slot.Empty)
    {
        addiu v0, v0, 1
    }

    if (t2 != :Slot.Empty)
    {
        addiu v0, v0, 2
    }
}


//------------------------------------------------------------------------------
fnc NextCardStep(EE a0)                                 // number in UpdateCards.steps
{
    setreg t0, :Card
    sw a0, :Card.Step(t0)
}


//==============================================================================
// Saves
//==============================================================================

//------------------------------------------------------------------------------
// Returns the place of a save in Card.Lists: its entry
//------------------------------------------------------------------------------
fnc SaveAt(EE a0, EE a1)                                // slot, number of the save
{
    setreg v0, :Card.Lists
    sll t0, a0, 15                          // Card.Most * 64
    addu v0, v0, t0
    sll t0, a1, 6
    addu v0, v0, t0
}


//------------------------------------------------------------------------------
// Returns the title of a save. It is there when Slot.Titles counts it.
//------------------------------------------------------------------------------
fnc TitleAt(EE a0, EE a1)                               // slot, number of the save
{
    setreg v0, :Save.Titles
    sll t0, a0, 15
    addu v0, v0, t0
    sll t0, a1, 6
    addu v0, v0, t0
}


//------------------------------------------------------------------------------
// Asks for the folders and files of the slot
//------------------------------------------------------------------------------
fnc StartList(void) \s0
{
    setreg s0, :Card
    lw s0, :Card.Slot(s0)
    call ClearArgs()
    call SaveAt(s0, 0)
    setreg t0, :Rpc.Args
    sw s0, $00(t0)
    addiu t1, zero, :Card.Most
    sw t1, $0c(t0)
    setreg t1, $1fffffff                    // the address for the IOP
    and t1, v0, t1
    sw t1, $10(t0)
    addiu t1, zero, $2a2f                   // "/*"
    sh t1, $14(t0)
    call StartCall(:Rpc.Card, :Card.GetList, 48, 4)
}


//------------------------------------------------------------------------------
// Drops everything from the list that is not a save. Returns how many are left.
//------------------------------------------------------------------------------
fnc KeepFolders(EE a0)                                  // length of the list
{
    daddu t9, a0, zero
    setreg t0, :Card
    lw a0, :Card.Slot(t0)
    call SaveAt(a0, 0)
    daddu t0, v0, zero                      // from
    daddu t1, v0, zero                      // to
    v0 = 0

    KeepFolders.next:
        blez t9, :KeepFolders.end
        addiu t9, t9, -1

        lhu t2, :File.Attributes(t0)
        andi t2, t2, $20
        beq t2, zero, :KeepFolders.skip
        lbu t2, :File.Name(t0)

        addiu t3, zero, 46                  // . and ..
        beq t2, t3, :KeepFolders.skip
        nop

        lq t2, $00(t0)
        lq t3, $10(t0)
        lq t4, $20(t0)
        lq t5, $30(t0)
        sq t2, $00(t1)
        sq t3, $10(t1)
        sq t4, $20(t1)
        sq t5, $30(t1)
        sb zero, $3f(t1)
        addiu t1, t1, 64
        addiu v0, v0, 1

    KeepFolders.skip:
        beq zero, zero, :KeepFolders.next
        addiu t0, t0, 64

    KeepFolders.end:
}


//------------------------------------------------------------------------------
// Starts to open /folder/icon.sys for reading
//------------------------------------------------------------------------------
fnc StartIcon(EE a0) \s0,s1                             // number of the save
{
    s1 = a0
    setreg s0, :Card
    lw s0, :Card.Slot(s0)
    call ClearArgs()
    call SaveAt(s0, s1)
    addiu s1, v0, :File.Name
    setreg t0, :Rpc.Args
    sw s0, $00(t0)
    addiu t1, zero, 1                       // read
    sw t1, $08(t0)
    addiu t1, zero, 47                      // /
    sb t1, $14(t0)
    addiu a0, t0, $15
    call AddText(a0, s1)
    call AddText(v0, :Text.IconFile)
    call StartCall(:Rpc.Card, :Card.Open, 80, 4)
}

string Text.IconFile "/icon.sys"


//------------------------------------------------------------------------------
// Sets the title of a save, or else the name of its folder
//------------------------------------------------------------------------------
fnc SetTitle(EE a0) \s0,s1                              // number of the save
{
    s1 = a0
    setreg t0, :Card
    lw a0, :Card.Slot(t0)
    call TitleAt(a0, s1)
    s0 = v0
    setreg t0, :Card
    lw t0, :Card.Got(t0)
    if (t0 == :Icon.Used)
    {
        call ConvertTitle(s0)
        if (v0 != zero)
        {
            return
        }
    }

    setreg t0, :Card
    lw a0, :Card.Slot(t0)
    call SaveAt(a0, s1)
    addiu a1, v0, :File.Name
    call AddText(s0, a1)
}


//------------------------------------------------------------------------------
// Writes the title in Card.Icon in the characters of the font. Returns 0 if it has others
// or is empty; the text is not complete then. It never gets longer than 36 bytes for a
// title in Shift-JIS, and stops at 60 for any other.
//------------------------------------------------------------------------------
fnc ConvertTitle(EE a0)                                 // where to
{
    setreg t0, :Card.Icon
    lw t1, :Icon.Magic(t0)
    setreg t2, $44325350                    // "PS2D"
    bne t1, t2, :ConvertTitle.failed
    lhu t9, :Icon.SecondLine(t0)

    addiu t0, t0, :Icon.Title
    addu t9, t0, t9                         // t9 = start of the second line
    addiu t8, t0, 68                        // t8 = end of the title
    daddu t7, a0, zero                      // t7 = where the text starts
    addiu t6, a0, 60

    ConvertTitle.next:
        beq t0, t8, :ConvertTitle.end
        nop

        beq a0, t6, :ConvertTitle.end
        nop

        bne t0, t9, :ConvertTitle.character
        nop

        beq a0, t7, :ConvertTitle.character
        addiu t1, zero, 32

        lbu t2, -$1(a0)                     // one space between the lines
        beq t2, t1, :ConvertTitle.character
        nop

        sb t1, $0(a0)
        addiu a0, a0, 1

    ConvertTitle.character:
        lbu t1, $0(t0)
        beq t1, zero, :ConvertTitle.end
        sltiu t2, t1, 127

        beq t2, zero, :ConvertTitle.wide
        addiu t0, t0, 1

        sltiu t2, t1, 32
        bne t2, zero, :ConvertTitle.failed
        nop

        beq zero, zero, :ConvertTitle.put
        nop

    ConvertTitle.wide:                      // two bytes
        lbu t2, $0(t0)
        addiu t0, t0, 1
        sll t1, t1, 8
        or t1, t1, t2
        setreg t3, :Card.Characters         // rows: first code, count, character

        ConvertTitle.find:
            lw t4, $0(t3)
            beq t4, zero, :ConvertTitle.failed
            lw t5, $4(t3)

            subu t4, t1, t4
            sltu t5, t4, t5
            beq t5, zero, :ConvertTitle.find
            addiu t3, t3, 12

        lw t1, -$4(t3)
        addu t1, t1, t4

    ConvertTitle.put:                       // no space at the start
        addiu t2, zero, 32
        bne t1, t2, :ConvertTitle.write
        nop

        beq a0, t7, :ConvertTitle.next
        nop

    ConvertTitle.write:
        sb t1, $0(a0)
        beq zero, zero, :ConvertTitle.next
        addiu a0, a0, 1

    ConvertTitle.end:
        sb zero, $0(a0)
        subu v0, a0, t7
        return v0

    ConvertTitle.failed:
        return 0
}

Card.Characters:                            // the wide forms of the font's characters
    hexcode $0000824f                       // 0 to 9
    hexcode 10
    hexcode 48
    hexcode $00008260                       // A to Z
    hexcode 26
    hexcode 65
    hexcode $00008281                       // a to z
    hexcode 26
    hexcode 97
    hexcode $00008140                       // space
    hexcode 1
    hexcode 32
    hexcode $00008143                       // ,
    hexcode 1
    hexcode 44
    hexcode $00008144                       // .
    hexcode 1
    hexcode 46
    hexcode $00008145                       // a dot in the middle: -
    hexcode 1
    hexcode 45
    hexcode $00008146                       // : ;
    hexcode 2
    hexcode 58
    hexcode $00008148                       // ?
    hexcode 1
    hexcode 63
    hexcode $00008149                       // !
    hexcode 1
    hexcode 33
    hexcode $0000814d                       // `
    hexcode 1
    hexcode 96
    hexcode $0000814f                       // ^ _
    hexcode 1
    hexcode 94
    hexcode $00008151
    hexcode 1
    hexcode 95
    hexcode $0000815b                       // - in four lengths
    hexcode 1
    hexcode 45
    hexcode $0000815c
    hexcode 1
    hexcode 45
    hexcode $0000815d
    hexcode 1
    hexcode 45
    hexcode $0000817c
    hexcode 1
    hexcode 45
    hexcode $0000815e                       // /
    hexcode 1
    hexcode 47
    hexcode $0000815f                       // \
    hexcode 1
    hexcode 92
    hexcode $00008160                       // ~
    hexcode 1
    hexcode 126
    hexcode $00008162                       // |
    hexcode 1
    hexcode 124
    hexcode $00008165                       // ' '
    hexcode 1
    hexcode 39
    hexcode $00008166
    hexcode 1
    hexcode 39
    hexcode $00008167                       // " "
    hexcode 1
    hexcode 34
    hexcode $00008168
    hexcode 1
    hexcode 34
    hexcode $00008169                       // ( )
    hexcode 2
    hexcode 40
    hexcode $0000816d                       // [
    hexcode 1
    hexcode 91
    hexcode $0000816e                       // ]
    hexcode 1
    hexcode 93
    hexcode $0000816f                       // {
    hexcode 1
    hexcode 123
    hexcode $00008170                       // }
    hexcode 1
    hexcode 125
    hexcode $0000817b                       // +
    hexcode 1
    hexcode 43
    hexcode $00008181                       // =
    hexcode 1
    hexcode 61
    hexcode $00008183                       // <
    hexcode 1
    hexcode 60
    hexcode $00008184                       // >
    hexcode 1
    hexcode 62
    hexcode $00008190                       // $
    hexcode 1
    hexcode 36
    hexcode $00008193                       // %
    hexcode 1
    hexcode 37
    hexcode $00008194                       // #
    hexcode 1
    hexcode 35
    hexcode $00008195                       // &
    hexcode 1
    hexcode 38
    hexcode $00008196                       // *
    hexcode 1
    hexcode 42
    hexcode $00008197                       // @
    hexcode 1
    hexcode 64
    hexcode 0


//==============================================================================
// Text
//==============================================================================

//------------------------------------------------------------------------------
// Copies a text. Returns where the next one can follow.
//------------------------------------------------------------------------------
fnc AddText(EE a0, EE a1)                               // where to, text
{
    AddText.next:
        lbu t0, $0(a1)
        addiu a1, a1, 1
        sb t0, $0(a0)
        bne t0, zero, :AddText.next
        addiu a0, a0, 1

    addiu v0, a0, -1
}


//------------------------------------------------------------------------------
// The same with a number, in decimal
//------------------------------------------------------------------------------
fnc AddNumber(EE a0, EE a1)                             // where to, number from 0 up
{
    daddu t0, a0, zero
    daddu t2, a1, zero
    addiu t1, zero, 10

    AddNumber.length:                       // t0 = the end
        divu t2, t1
        mflo t2
        bne t2, zero, :AddNumber.length
        addiu t0, t0, 1

    daddu v0, t0, zero
    sb zero, $0(v0)

    AddNumber.digit:                        // from the last one to the first
        divu a1, t1
        mfhi t3
        mflo a1
        addiu t0, t0, -1
        addiu t3, t3, 48
        bne t0, a0, :AddNumber.digit
        sb t3, $0(t0)
}
