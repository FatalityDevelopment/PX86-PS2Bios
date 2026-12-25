/*******************************************************************************
 Browser - memory layout, registers and structures

 $00200000  program and assets, about 1.5 MB (OpSystem.elf)
 $00f00000  variables, arguments and the buffers shared with the IOP
 $00f02000  packet of Draw.cds
 $00f12000  saves of the memory cards, points of the wheel
 $00f23000  what the orb is made of
 $00f3a000  lightning, models, things, icons, files, settings, network configurations
 $00f40000  titles of the saves, stack of the file work, sounds, lists of files
 $01000000  save icons
 $01f00000  stack
 The DMA channels and the IOP share the variables, so the program uses their addresses at
 $20000000, which bypass the cache of a real console.
 Structure fields are labels, used as :Field(register).
 ******************************************************************************/


//------------------------------------------------------------------------------
// Memory
//------------------------------------------------------------------------------
define Program              $00200000
define Vars                 $20f00000
define Args                 $00f00200       // argc, argv[16], text
define Stack                $01f00000
define Stack.Size           $00010000


//------------------------------------------------------------------------------
// System calls
//------------------------------------------------------------------------------
define Sys.LoadProgram      $06
define Sys.DisableDmac      $17
define Sys.SetupThread      $3c
define Sys.SetConfig        $4a
define Sys.SetConfig2       $6e
define Sys.SifDmaStat       $76
define Sys.SifSetDma        $77
define Sys.SifSetDChain     $78
define Sys.SifSetReg        $79
define Sys.SifGetReg        $7a


//------------------------------------------------------------------------------
// Hardware registers
//------------------------------------------------------------------------------
define Gif.Control          $10003000
define Gif.Mode             $10003010
define Dma.Gif              $1000a000       // channel 2
define Dma.FromIop          $1000c000       // channel 5
define Dma.Control          $1000e000
define Dma.Status           $1000e010
define Sif.IopFlags         $1000f230
define Stdio                $1000f180
define Gs                   $12000000
define Gs.Status            $12001000

define Dma.Address          $10             // offsets from a channel
define Dma.Count            $20
define Gs.Pmode             $00             // offsets from Gs
define Gs.Dispfb1           $70


//------------------------------------------------------------------------------
// Mailbox: how a boot ROM and the browser talk, see the README. The browser's own
// one is at Vars. Error holds one of the Error numbers.
//------------------------------------------------------------------------------
define Mail.Magic           $00
define Mail.Buttons         $04             // held buttons
define Mail.Request         $08             // menu item + 1; the boot ROM clears it
define Mail.Selected        $0c
define Mail.Result          $10             // reserved
define Mail.Error           $14

define Magic.Mailbox        $50584249       // "IBXP"
define Magic.Callback       $50584342       // "BCXP"

define Error.Gif            1               // the GIF channel does not finish
define Error.Finish         2               // the GS does not finish drawing
define Error.Vsync          3               // no vertical blank


//------------------------------------------------------------------------------
// Variables, offsets from Vars; the first $18 bytes are the browser's own mailbox
//------------------------------------------------------------------------------
define Var.Callback         $18             // the boot ROM's function that reads the pad, or 0
define Var.CallbackGp       $1c
define Var.Mailbox          $20             // the boot ROM's mailbox, or 0
define Var.Held             $24             // buttons held in the last frame
define Var.Step             $28             // 0 = all stands still, 1 to 7 = a movement
define Var.MoveRow          $2c             // rows that the highlight moves
define Var.Panel            $30             // 0 = closed, else picture number + 1
define Var.PowerOn          $34             // 1 = the console was switched on: the game in the drive starts
define Var.Buffer           $38             // screen buffer to draw in, 0 or 1
define Var.Act              $3c             // what the orb does, one of the Act numbers
define Var.ActFrame         $40             // frames since that began
define Var.Light            $44             // float: how bright the orb is while it lights up
define Var.Magnet           $48             // frames since the orb pulls its rings up
define Var.PadState         $50             // 0 = not tried, 1 = PADMAN works, below 0 = failed
define Var.Row              $5c             // row of the highlight, 0 to 4
define Var.First            $60             // the place in Menu.Order that is in row 0
define Var.MoveTurn         $64             // rows that the wheel turns meanwhile
define Var.Intro            $68             // frames until the items have arrived
define Var.View             $6c             // 0 = the menu, up to View.Wheel = it is in the orb
define Var.Stage            $70             // the open screen, one of the Stage numbers
define Var.Wait             $74             // frames until the next thing starts, see Things.cds
define Var.Medium           $78             // the selected medium of Files & Storage
define Var.Dark             $7c             // frames since the orb began to collapse, before a game starts
define Vars.Size            $200            // with Draw.Points, Disc and Card


//------------------------------------------------------------------------------
// Drawing
//------------------------------------------------------------------------------
define Draw.Points          $20f00080       // room for the points of a path, 8 bytes each
define Draw.Buffer          $20f02000
define Draw.Limit           $20f12000

define Pen                  $00f27c00       // state of Draw.cds; only the EE uses it
define Pen.End              $00             // where the next register write goes
define Pen.Color            $04
define Pen.Blend            $08
define Pen.TextSize         $0c             // float, 1 = 25 pixels high
define Pen.Mirror           $10
define Pen.Fade             $14             // float: how visible, 0 to 1
define Pen.Pull             $18             // float: how far into the orb, 0 to 1
define Pen.Floor            $1c             // 1 = everything is mirrored in the floor
define Pen.Master           $20             // float: fades everything, 0 to 1
define Pen.Zoom             $24             // float: size that the camera sees, 0 = no camera
define Pen.ShiftX           $28             // floats: where it sees the corner of the screen
define Pen.ShiftY           $2c

define Wheel.Rim            $20f22000       // points that InitWheel makes
define Wheel.Outer          $20f22200

define Orb.Pixels           $20f28000       // texture of 64 x 128
define Orb.Nodes            $00f23000       // from here on only the EE uses it: with the cache
define Orb.Weights          $00f25900
define Orb.Columns          $00f25a00
define Orb.RowIn            $00f25b00       // rows of 64 texels, 65 for RowWave
define Orb.RowWave          $00f25c00
define Orb.RowBefore        $00f25d80
define Orb.Lamps            $00f26000       // four tables of 256
define Orb.Path             $00f27240       // room for the 33 points of a path
define Orb.ForkPath         $00f27380
define Orb.Power            $00f27400
define Orb.Phases           $00f27540
define Orb.Random           $00f27580
define Orb.Fade             $00f27584
define Orb.Stride           $00f2758c       // 1 = draws all points around, 2 = every other one
define Orb.Half             $00f27588       // of the texture: which was made last
define Rings.Axes           $00f275c0
define Orb.Bolts            $00f30000
define Rings.Front          $00f275f0       // which half of each ring is in front, 0 or 1
define Rings.Drop           $00f275f8       // floats: how far each ring lies below the ball
define Rings.DropNow        $00f27600       // that of the ring in work
define Rings.Least          $00f27604       // float: how visible the rings are at least
define Rings.Corners        $00f31000       // 65 rows of 11 for each ring
define Orb.Outline          $00f37000       // 65 points
define Orb.Outline.end      $00f37410
define Rings.Edges          $00f38000       // 65 rows for each ring

define Late                 $00f3a000       // cleared at the start, up to Late.end
define Late.end             $00f40000
define Strike.Jags          $00f3a000       // $100 bytes for each strike
define Model                $00f3b700       // state of Model.cds
define Model.Fade           $00f3b740
define Model.Bands          $00f3b750
define Strike.Seen          $00f3b780       // strikes in this frame, then the light of the orb
define Model.Outline        $00f3b800       // up to 53 points of 16 bytes
define Model.Path           $00f3bb80       // the same on the screen, 8 bytes each
define Model.Arc            $00f3be00       // 52 directions

define Icons                $00f3c200       // eight, see Icon.cds
define Work                 $00f3c400
define Text.Line            $00f3c480       // room for a line of text
define Work.Entry           $20f3c580       // 64 bytes for MCSERV
define Work.Entry.Bus       $00f3c580
define Clip.Entry           $00f3c5c0       // what Paste brings
define Files                $00f3c600
define Disc.Path            $20f3c6c0       // text: the program that SYSTEM.CNF names, or empty
define Files.Dirs           $00f3c700       // the open folder and those above it, 16 bytes each
define Files.Path           $00f3c800       // 256 bytes
define Files.NewName        $00f3c900       // 32 bytes: for Job.Rename
define Clip.Path            $00f3cb00       // 256 bytes: the folder of Clip.Entry
define Work.Path            $00f3cc00       // 512 bytes
define Work.Path2           $00f3ce00       // 512 bytes

define Setup                $00f3d000       // state of Setup.cds
define Setup.Now            $00f3d040       // the local time: year from 2000 on, month, day, hour,
define Setup.Edit           $00f3d080       // minute, second. Fields that are open: 16 words
define Setup.Kernel         $00f3d0c0       // two words for the EE kernel
define Setup.Part           $00f3d0e0       // a part of a text, 32 bytes
define Setup.Data           $00f3d100       // answers of the disc controller: what is shown,
define Setup.New            $00f3d180       // what was just read,
define Setup.Sent           $00f3d200       // and what is written. 128 bytes each

define Keys                 $20f3d280       // state of Keyboard.cds
define Keys.Text            $20f3d2c0       // the text while it is changed
define Keys.Room            32              // bytes, as of Setup.Part
define Net                  $20f3d300       // state of NetView.cds
define Form                 $20f3d340       // the open configuration
define Form.Name            $20f3d380       // 48 bytes
define Form.File            $20f3d3b0       // its file, 16 bytes
define Net.Name             $20f3d3c0       // names of files, 32 bytes each
define Net.Name2            $20f3d3e0
define Net.List             $20f3d400       // Config.Most rows
define Net.Turns            $20f3d600       // 24 bytes, see NetCode
define Net.Index            $20f3e000       // the list of the card, $1000 bytes
define Net.File             $20f3f000       // a file, $600 bytes

define Host.Entry           $20f3f600       // 304 bytes that FILEIO writes: state, then name
define Host.Entry.Bus       $00f3f600
define Host.Short           $00f3f740       // 32 bytes: a name as the lists have it
define Things               $00f3f800
define Host.Path            $00f3fd00       // 512 bytes: a path for FILEIO
define Host.Name            $00f3ff00       // 256 bytes: what the next new file is called, or empty

define Blend.Mix            $44
define Blend.Add            $48

define Save.Titles          $00f40000       // for each slot Card.Most of 64 bytes
define Work.StackEnd        $00f58000       // it starts at $00f50000
define Files.Dots           $20f5ff80       // . and .., right before the entries of the open folder
define Files.List           $20f60000       // room for 2048 entries, as all lists of files
define Work.Nodes           $00f80000       // 2048 rows, see FileWork.cds
define Work.List            $20fb0000
define Work.Buffer          $20fe0000       // 64 KB
define Net.Check            $20fe8000       // its second half: what was written, read again
define Store                $20ff0000       // state of Drive.cds, 512 bytes with the next two
define Store.Mounts         $20ff0080       // names of the mounted partitions, 64 bytes each
define Store.Entry          $20ff0200       // 320 bytes that FILEXIO writes: state, then name
define Store.Entry.Bus      $00ff0200
define Store.Short          $20ff0380       // 32 bytes: a name as the lists have it
define Store.Ends           $20ff0400       // 144 bytes that FILEXIO writes after reading
define Store.Ends.Bus       $00ff0400
define Store.Path           $20ff0500       // 512 bytes: a path for FILEXIO
define Store.Info           $20ff0700       // 4 lines of 64 bytes for the information box
define Store.Long           $20ff0800       // 256 bytes: a whole name
define Store.Args           $20ff1000       // 4160 bytes: arguments for FILEXIO
define Store.Args.Bus       $00ff1000
define Store.Last           $00             // offsets from Store: the unit that was used last
define Store.First          $04             // where the first name in Store.Path is
define Store.ReadOnly       $0c             // 1 = partitions are only mounted to read
define Store.Rest           $10             // for a new partition, all in 128 MB: what is free
define Store.Max            $14             // the largest piece that HDD makes
define Store.Size           $18             // the selected size: 1, 2, 4 ..., the last is all of it
define Store.Zone           $08             // KB that the smallest file takes
define Icon.Files           $21000000       // eight of 256 KB
define Icon.Textures        $21200000       // eight of 32 KB

define Color.White          $80808080       // $aabbggrr, $80 = full
define Color.Red            $804848f8
define Color.Clear          $00ffffff       // for PutColor: the set color without its alpha


//------------------------------------------------------------------------------
// Menu
//------------------------------------------------------------------------------
define Menu.Disc            0               // no item: the info about the disc in the drive
define Menu.Game            1               // Game Disc
define Menu.MemoryCard      2
define Menu.Settings        3
define Menu.Info            4               // never a request
define Menu.Files           5               // never a request either
define Menu.Net             6               // nor this one
define Menu.Count           6
define Menu.LastRow         4
define Panel.Accepted       8               // added to a panel's number if a boot ROM took the request
define Wheel.Steps          8               // frames of a movement
define Intro.Frames         54

define Button.Up            $0010
define Button.Right         $0020
define Button.Down          $0040
define Button.Left          $0080
define Button.Triangle      $1000
define Button.Circle        $2000
define Button.Cross         $4000
define Button.Square        $8000


//------------------------------------------------------------------------------
// What the orb does from the start to the menu or a game, see Power.cds
//------------------------------------------------------------------------------
define Act.Dark             0               // the services of the IOP are not ready yet
define Act.Ignite           1               // the orb lights up, and stays lit until the disc is known
define Act.Back             2               // the camera moves back, the menu appears
define Act.Menu             3
define Act.Collapse         4               // the orb collapses, then the game starts


//------------------------------------------------------------------------------
// Things that come out of the orb, see Things.cds
//------------------------------------------------------------------------------
define Stage.Menu           0               // the open screen
define Stage.Cards          1               // Memory Card: the cards
define Stage.Saves          2               // the saves of one
define Stage.Media          3               // Files & Storage: the media
define Stage.List           4               // the list of files
define Stage.Start          5               // the orb takes the menu, then the game starts
define Stage.Settings       6               // System Settings
define Stage.Info           7               // BIOS Info
define Stage.Net            8               // Net Config: the configurations of a card
define Stage.NetForm        9               // the values of one

define Thing.Media          0               // numbers: six media, two cards, eight saves, the
define Thing.Cards          6
define Thing.Saves          8
define Thing.List           16              // list, and the sheet of the last four screens
define Thing.Sheet          17
define Thing.Count          18

define Thing.Out            $00             // 0 = in the orb, Out.Full = at its place
define Thing.Goal           $04             // 1 = it belongs to the open screen
define Thing.X              $08             // floats: where it is
define Thing.Y              $0c
define Thing.Scale          $10
define Thing.Light          $14             // how bright, 0 to 1
define Thing.ToX            $18             // where it goes: here all four again
define Thing.ToY            $1c
define Thing.ToScale        $20
define Thing.ToLight        $24
define Thing.Next           $40


//------------------------------------------------------------------------------
// Row of the asset table
//------------------------------------------------------------------------------
define Asset.Address        $00
define Asset.Size           $04

define Screen.Background    0               // pictures in the asset Assets.Screen
define Screen.Logo          1


//------------------------------------------------------------------------------
// Buffers shared with the IOP. It gets the addresses that end in Bus.
//------------------------------------------------------------------------------
define Rpc                  $20f01000
define Rpc.Tx               $20f01040       // command to the IOP, 64 bytes
define Rpc.Tx.Bus           $00f01040
define Rpc.Answer           $20f01080       // answer to Cmd.GetData, 64 bytes
define Rpc.Answer.Bus       $00f01080
define Rpc.Rx               $20f010c0       // command from the IOP, 128 bytes
define Rpc.Rx.Bus           $00f010c0
define Rpc.Transfers        $20f01140       // two entries for SifSetDma
define Rpc.Client.Bus       $00f01180       // names this program in requests
define Rpc.Args             $20f011c0       // 512 bytes
define Rpc.Args.Bus         $00f011c0
define Rpc.Reply            $20f013c0       // 128 bytes
define Rpc.Reply.Bus        $00f013c0
define Pad.Frames           $20f01440       // PADMAN writes two frames of 64 bytes in turn
define Pad.Frames.Bus       $00f01440

define Rpc.State            $00             // offsets from Rpc: 0 = not connected yet, 1 = ready
define Rpc.Commands         $04             // where the IOP takes commands
define Rpc.Service          $08             // the service of the last request
define Rpc.Serial           $0c
define Rpc.Busy             $10             // 1 = the answer to the last request is missing
define Rpc.From             $14             // where the arguments of the next call are, 0 = in Rpc.Args
define Rpc.Size             $540

define Rpc.Padman           $20f01018       // services
define Rpc.Loadfile         $20f01020
define Rpc.Drive            $20f01028
define Rpc.Reader           $20f01030
define Rpc.Card             $20f01038


//------------------------------------------------------------------------------
// Sounds
//------------------------------------------------------------------------------
define Sound                $20f58000
define Sound.Bus            $00f58000       // names the requests of Sound.cds
define Sound.Tx             $20f58080       // command to the IOP, 64 bytes
define Sound.Tx.Bus         $00f58080
define Sound.Args.Bus       $00f58040
define Sound.Reply.Bus      $00f580c0

define Sound.Step           $00             // offsets from Sound: one of the numbers below
define Sound.Wanted         $04             // sounds that shall start
define Sound.Busy           $08             // 1 = an answer is missing
define Sound.Service        $0c             // the service of the last request
define Sound.Copy           $10             // the memory on the IOP, until all is started
define Sound.Turns          $14             // the next voice for things on their way in, and out
define Sound.Loadfile       $20             // services
define Sound.Memory         $28
define Sound.Chip           $30
define Sound.Args           $40             // 16 bytes
define Sound.Reply          $c0             // 16 bytes

define Sound.Ready          9
define Sound.Off            10


//------------------------------------------------------------------------------
// Disc
//------------------------------------------------------------------------------
define Disc                 $20f00100
define Disc.Info            $20f01540       // 48 bytes that CDVDFSV writes after reading
define Disc.Info.Bus        $00f01540
define Disc.Position        $00f01580       // bytes read so far, also from CDVDFSV
define Disc.Sector          $20f01600       // 2048 bytes
define Disc.Sector.Bus      $00f01600

define Disc.Step            $00             // offsets from Disc: which answer is awaited
define Disc.Type            $04             // one of the Type numbers
define Disc.IdState         $08             // one of the Id numbers
define Disc.Pause           $0c             // frames until the drive is asked again
define Disc.Restart         $10             // 1 = another screen was open: look at the disc anew
define Disc.Block           $14             // the next sector of the directory
define Disc.Left            $18             // sectors of the directory left
define Disc.Length          $1c             // bytes of SYSTEM.CNF
define Disc.Tries           $20             // failed reads
define Disc.Id              $30             // text: ten characters and a zero
define Disc.Path.Size       64

define Type.None            $00             // as the drive reports them
define Type.Checking        $01             // 1 to 4 while it finds out
define Type.CheckingLast    $04
define Type.Ps1Cd           $10             // $10 to $14 are games
define Type.Ps1CdAudio      $11
define Type.Ps2Cd           $12
define Type.Ps2CdAudio      $13
define Type.Ps2Dvd          $14
define Type.AudioCd         $fd
define Type.VideoDvd        $fe

define Id.Reading           0
define Id.Found             1               // in Disc.Id
define Id.Missing           2               // the disc has none
define Id.Failed            3               // the disc cannot be read


//------------------------------------------------------------------------------
// Memory cards
//------------------------------------------------------------------------------
define Card                 $20f00140
define Card.Line            $20f00190       // room for a short text
define Card.Info            $20f015c0       // 64 bytes that MCSERV writes
define Card.Info.Bus        $00f015c0
define Card.Icon            $20f01e00       // the start of an icon.sys
define Card.Icon.Bus        $00f01e00
define Card.Lists           $20f12000       // for each slot room for Card.Most saves
define Card.Most            512

define Card.Step            $00             // offsets from Card: which answer is awaited
define Card.Slot            $04             // the slot it is about
define Card.Pause           $08             // frames until the next slot is looked at
define Card.File            $0c             // the open file
define Card.Got             $10             // bytes read from it
define Card.Top             $14             // the first save on the screen
define Card.Hold            $18             // frames since Up or Down is held
define Card.Pick            $1c             // the selected slot
define Card.Slots           $20             // variables of the two slots, 16 bytes each
define Card.Save            $40             // the selected save
define Card.Fade            $44             // frames that the text around the saves is there
define Card.Changes         $20f00188       // for each slot: how often its card was changed

define Slot.State           $00             // one of the numbers below
define Slot.Free            $04             // KB
define Slot.Count           $08             // saves
define Slot.Titles          $0c             // how many of them have their title

define Slot.Checking        0               // there is a card, its list is on the way
define Slot.Ready           1
define Slot.Empty           2               // no card, or not known yet
define Slot.Unformatted     3
define Slot.Ps1             4
define Slot.Failed          5               // the list cannot be read


//------------------------------------------------------------------------------
// Work in the background, see Work.cds
//------------------------------------------------------------------------------
define Work.Sleeping        $00             // offsets from Work: stack of the task that waits
define Work.Lock            $04             // 1 = a job uses the IOP
define Work.Job             $08             // one of the Job numbers
define Work.Icons           $0c             // counts how often the icons were dropped
define Work.Host            $10             // 0 = not looked for yet, 1 = there is a host folder, 2 = none
define Rpc.Host             $00f3c418       // a service: FILEIO
define Rpc.Drives           $00f3c420       // a service: FILEXIO
define Work.Drives          $28             // 1 = the modules for USB and the hard disk were loaded
define Work.Usb             $2c             // 1 = there is a stick that can be read
define Work.Hdd             $30             // one of the Hdd numbers
define Work.UsbWait         $34             // frames until the USB ports are looked at again
define Work.Pictures        $3c             // counts the pictures: see WaitPicture
define Work.HddFree         $40             // KB on the whole disk, -1 = not known
define Work.UsbFree         $44             // KB, -1 = not known
define Work.UsbChanges      $38             // how often a stick came or went

define Files.Place          $00             // offsets from Files: a slot, or one of the Place numbers
define Files.State          $04
define Files.Count          $08             // entries
define Files.Top            $0c             // the first one on the screen
define Files.Pick           $10             // the selected one
define Files.Depth          $14             // 0 = the first folder
define Files.Error          $18             // text for Files.Failed
define Files.Box            $1c             // what lies over the list
define Files.BoxPick        $20
define Files.Message        $24
define Files.Disc           $28             // tells discs apart
define Files.Changes        $2c             // of Card.Changes when the list was opened
define Clip.State           $30             // 0 = nothing, Clip.Copy or Clip.Cut
define Clip.Place           $34
define Clip.Disc            $38
define Work.Disc            $3c             // as Files.Disc, of the disc that was last opened
define Work.Count           $40             // nodes
define Work.Made            $44             // how many of them have a copy
define Work.Done            $48             // for the bar: KB, or files to delete
define Work.Total           $4c
define Work.Stop            $50             // 1 = Circle was pressed
define Clip.Changes         $54             // of Card.Changes when Copy or Cut was picked
define Work.From            $58             // place that CopyNode copies from
define Work.FromPath        $5c             // text: the folder there
define Work.OldName         $60             // text: what the first node is called there if not the same
define Work.Root            $64             // text: what NodePath calls the first node, or 0

define Place.Disc           2
define Place.Host           3               // from here on what has paths of ioman
define Place.Usb            4
define Place.Hdd            5

define Hdd.None             0               // Work.Hdd: no hard disk
define Hdd.Ready            1               // it has partitions
define Hdd.Empty            2               // it is not formatted

define Files.Reading        0               // states
define Files.Ready          1
define Files.Failed         2

define Box.None             0
define Box.Actions          1
define Box.Delete           2               // really?
define Box.Busy             3
define Box.Message          4
define Box.Format           6               // shall the hard disk be formatted?
define Box.Options          7               // of a medium, see Options.cds
define Box.Info             8
define Box.Size             9               // of a new partition
define Box.Save             5               // the actions of a save, in Memory Card

define Clip.Copy            1
define Clip.Cut             2
define Clip.Once            3               // a copy that Memory Card started: not kept

define Dir.Block            $00             // row of Files.Dirs: first sector and size on a disc
define Dir.Size             $04
define Dir.Top              $08             // where the list was when a folder in it was opened
define Dir.Pick             $0c

define Job.List             1
define Job.Paste            2
define Job.Delete           3
define Job.Setup            4
define Job.Clock            5
define Job.NetList          6
define Job.NetLoad          7
define Job.NetStore         8
define Job.NetDelete        9
define Job.Rename           10
define Job.Format           11
define Job.Info             12
define Job.Remove           13
define Job.Sizes            14
define Job.NewPart          15

define Icon.Save            $00             // offsets from an icon: number of its save, -1 = none
define Icon.State           $04
define Icon.Size            $08             // KB of the whole save
define Icon.Dirty           $0c             // 1 = not drawn yet
define Icon.Shapes          $10
define Icon.Count           $14             // points
define Icon.Angle           $18             // float: turns
define Icon.Time            $1c             // frames
define Icon.Length          $20             // frames of its animation
define Icon.Next            $40

define Icon.Model           1               // states
define Icon.Missing         2               // the save has none that can be read


//------------------------------------------------------------------------------
// Settings of the console, see Setup.cds
//------------------------------------------------------------------------------
define Rom                  $1fc00000       // the boot ROM

define Setup.State          $00             // offsets from Setup: 1 = Setup.Data is there
define Setup.Pick           $04             // the selected line
define Setup.Field          $08             // its selected field from 1 on, 0 = they are closed
define Setup.Dirty          $0c             // what has to be written, the bits below
define Setup.Wait           $10             // frames until then
define Setup.Sheet          $14             // which one is drawn
define Setup.Tick           $18             // frames until the clock is read
define Setup.From           $1c             // where the selected field is in Text.Line
define Setup.To             $20
define Setup.Rom            $24             // ROMVER in the boot ROM, 0 = not searched, -1 = none

define Dirty.Block          $01
define Dirty.Region         $02
define Dirty.Clock          $04
define Dirty.Ilink          $08
define Dirty.Read           $80             // nothing to write, only read

define Data.Block           $00             // offsets from Setup.Data: the settings block
define Data.Ps1Block        $10             // the one before it
define Data.Region          $20             // answers that start with a status
define Data.Ilink           $30
define Data.Console         $40
define Data.Model           $50             // text, 16 bytes
define Data.Controller      $60             // version: region, minor, major
define Data.Clock           $70


//------------------------------------------------------------------------------
// The keyboard on the screen, see Keyboard.cds
//------------------------------------------------------------------------------
define Keys.Open            $00             // offsets from Keys: 1 = it is there
define Keys.Row             $04             // the selected key
define Keys.Column          $08
define Keys.Shift           $0c             // 1 = for one character, 2 = until it is pressed again
define Keys.Cursor          $10             // characters before it
define Keys.Most            $14
define Keys.Target          $18             // where the text goes at the end
define Keys.Title           $1c
define Keys.Blink           $20             // counts frames
define Keys.Job             $24             // starts when the name of a file is done, or 0


//------------------------------------------------------------------------------
// Network configurations, see Net.cds
//------------------------------------------------------------------------------
define Net.State            $00             // offsets from Net: 1 = the list was read
define Net.Slot             $04
define Net.Pick             $08             // line: 0 = the slot, then the configurations
define Net.Count            $0c             // configurations
define Net.Error            $10             // text if the list cannot be read, or 0
define Net.Changes          $14             // of Card.Changes when it was read
define Net.Box              $18             // one of the Box numbers
define Net.BoxPick          $1c
define Net.Message          $20
define Net.Row              $24             // the selected row of the form
define Net.New              $28             // 1 = the form is for a new configuration

define Config.File          $30             // row of Net.List: name, then its file
define Config.Next          $40
define Config.Most          8               // more do not fit on the sheet

define Form.Auto            $00             // offsets from Form: 1 = the network gives the address
define Form.Address         $04             // $c0a80001 = 192.168.0.1
define Form.Mask            $08
define Form.Gateway         $0c
define Form.DnsAuto         $10
define Form.Dns1            $14
define Form.Dns2            $18


//------------------------------------------------------------------------------
// Commands between EE and IOP, and their packets
//------------------------------------------------------------------------------
define Cmd.SetBuffer        $80000000
define Cmd.SetSoftReg       $80000001
define Cmd.Init             $80000002
define Cmd.End              $80000008
define Cmd.Bind             $80000009
define Cmd.Call             $8000000a
define Cmd.GetData          $8000000c       // the IOP wants something from EE memory

define Pkt.Size             $00             // packet bytes, and data bytes << 8
define Pkt.DataTo           $04
define Pkt.Command          $08
define Pkt.Option           $0c
define Pkt.Record           $10
define Pkt.Address          $14
define Pkt.Serial           $18
define Pkt.Client           $1c

define Pkt.Service          $20             // Cmd.Bind

define Pkt.Function         $20             // Cmd.Call
define Pkt.ArgsSize         $24
define Pkt.ReplyTo          $28
define Pkt.ReplySize        $2c
define Pkt.Mode             $30
define Pkt.Server           $34

define Pkt.DataFrom         $20             // Cmd.GetData
define Pkt.DataPlace        $24
define Pkt.DataSize         $28

define Pkt.Answered         $20             // Cmd.End: the command it answers
define Pkt.NewServer        $24
define Pkt.NewBuffer        $28

define Service.Files        $80000001       // FILEIO
define Service.Drives       $0b0b0b00       // FILEXIO
define Service.Memory       $80000003       // memory of the IOP
define Service.Loadfile     $80000006
define Service.SoundChip    $50584253       // src/iop/SoundChip.cds
define Service.Padman       $8000010f
define Service.Drive        $80000593       // CDVDFSV
define Service.Reader       $80000595
define Service.Card         $80000400       // MCSERV
