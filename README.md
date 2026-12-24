# PX86 PS2 BIOS Browser

The operating system of the PX86 PS2 BIOS: what the console shows when it is switched on. It starts game
discs, manages memory cards, files and network configurations, and sets up the console.

It is written in CDS for the CodeDesigner 3.2a compiler. The result, `OpSystem.elf`, is one standalone
program with everything embedded, and runs in user mode like any EE program.

![The main menu](screenshots/menu.png)

| | |
| --- | --- |
| ![Memory Card](screenshots/memory-card.png) | ![Files & Storage](screenshots/files-and-storage.png) |
| ![Net Config](screenshots/net-config.png) | ![System Settings](screenshots/system-settings.png) |

## Build

    .\build.ps1                          build\debug, with label maps
    .\build.ps1 -Configuration Release   build\release

The compiler is expected in `..\CodeDesigner3.2a`; `-Compiler path` takes another one.
Start `OpSystem.elf` in PX86 with "Launch File". A finished one is in `build/release`, the only part of
`build` that is in the repository.

## Source

| File | Contents |
| --- | --- |
| `src/ee/Layout.cds` | memory map, registers, structures, numbers |
| `src/ee/Browser.cds` | start, main loop, errors |
| `src/ee/Menu.cds` | what the buttons do, what a frame shows |
| `src/ee/Wheel.cds` | the menu wheel: glass arch, highlight, items, lines and lights |
| `src/ee/Orb.cds` | the ball of liquid and its lightning, the lights on the floor |
| `src/ee/Rings.cds` | the metal rings around the ball |
| `src/ee/Lightning.cds` | the lightning that reaches out of the ball |
| `src/ee/Model.cds` | small 3D models: cards, drives, disc, folder, file |
| `src/ee/Things.cds` | how lightning throws things out of the ball and takes them back |
| `src/ee/CardView.cds` | the memory cards, which screen is open |
| `src/ee/Saves.cds` | the saves of a card |
| `src/ee/Icon.cds` | reads and renders the 3D icons of the saves |
| `src/ee/Files.cds` | Files & Storage: cards and drives, lists, actions |
| `src/ee/FileWork.cds` | lists, copies and deletes files |
| `src/ee/HostFile.cds` | the files of the Host Directory |
| `src/ee/Work.cds` | runs file work next to the menu, calls to MCSERV |
| `src/ee/Setup.cds` | reads and writes the settings of the console, region, time |
| `src/ee/SetupView.cds` | System Settings and BIOS Info |
| `src/ee/Net.cds` | reads, writes and deletes network configurations |
| `src/ee/NetView.cds` | Net Config: the list and the form |
| `src/ee/Keyboard.cds` | the keyboard on the screen, for every text that can be changed |
| `src/ee/Panel.cds` | the panels and the line at the bottom |
| `src/ee/Draw.cds` | draws text, icons, rectangles, lines and bands |
| `src/ee/Disc.cds` | what is in the disc drive, the info about it, starting the game |
| `src/ee/Card.cds` | what is on the memory cards |
| `src/ee/Input.cds` | where the buttons come from, the mailbox |
| `src/ee/Padman.cds` | the pad through PADMAN |
| `src/ee/Sound.cds` | the sounds |
| `src/ee/Rpc.cds` | commands and remote calls to the IOP |
| `src/ee/Gs.cds` | video mode, textures, GIF |
| `src/ee/Assets.cds` | asset table and the embedded files |
| `src/iop/SoundChip.cds` | the IOP module that plays the sounds |
| `src/iop/Starter.cds` | gets the module running from memory |

`build.ps1` compiles the IOP programs first, SoundChip through `module.ps1`, which makes a relocatable
module (IRX) of it. `Assets.cds` embeds both.

## Assets

| Folder | Contents |
| --- | --- |
| `assets/src` | the pictures, as PNG |
| `assets/bin` | what gets embedded into the program |

To change a picture, replace its PNG with another one of the same size and build. `build.ps1` first runs
`assets.ps1`, which converts every picture that is newer than its file in `assets/bin`; `assets.ps1 -All`
converts all of them.

| Picture | Size | Contents |
| --- | --- | --- |
| `environment.png` | 768 x 512 | the background, without transparency; 5 bits per color |
| `chrome_logo.png` | 512 x 128 | the logo |
| `font_atlas.png` | 512 x 128 | the letters; their places and widths are in `Draw.cds` |
| `ui_atlas.png` | 512 x 64 | icons of 64 x 64: disc, folder, card, gear, info, globe, glow; then the four buttons, 32 x 32 each |
| `network_icon.png` | 128 x 128 | what covers the 3D icon of a network configuration |

These files in `assets/bin` have no picture:

| File | Contents |
| --- | --- |
| `screen.bin` | the GIF packets that put the background and the logo on the screen |
| `sounds.bin` | the sounds as blocks of the SPU2, after two tables: where in its memory the sound of each voice starts, and how fast it plays |
| `network_sys.bin` | the `icon.sys` of a network configuration |
| `network_icon.bin` | the shape of its 3D icon; the picture goes into it |

The rest is not a picture: the orb, its rings and lightning, the menu wheel, the panels and the 3D models
(cards, drives, disc, screen, and the folders and files in lists) are drawn by the code in every frame. The models
are tables in `Model.cds`.

Everything here is original work of this project, the letters too.

## Drawing

    call SetColor(:Color.White)             // $aabbggrr, $80 = full
    call SetTextSize(71)                    // percent
    call DrawText(:Text.Hello, 200, 209)    // left, middle of the line
    call DrawRect(180, 154, 418, 1)         // left, top, width, height

| Function | Draws |
| --- | --- |
| `DrawText`, `DrawTextAt` | text; `DrawTextAt` takes floats and returns the right end in `f0` |
| `DrawRect` | a filled rectangle |
| `DrawLine`, `DrawPath` | a line of any width, through two or more points |
| `DrawSoftPath` | a line that fades out to both sides |
| `DrawTextMiddle`, `DrawTextFit` | text around a point; text cut to a width |
| `DrawBands` | strips along a path, each from one color to another |
| `DrawShade` | a rectangle that changes its color from top to bottom |
| `DrawIcon` | a menu icon, by number |
| `DrawImage` | a part of a texture |

`SetColor`, `SetBlend`, `SetTextSize`, `SetMirror`, `SetFade` (how visible), `SetMaster` (the same, on
top of every `SetFade`), `SetPull` (how far into the orb; `DrawRect` ignores it) and `SetFloor` (mirrored in the floor) stay in force until the next call. Things
appear in the order of the calls, also between calls of `DrawPicture`. Call these functions from
`DrawFrame`, or from what it calls: every frame is drawn anew.

## Mailbox

A boot ROM can start the browser with a mailbox: six words in EE memory, on a multiple of 4.

| Offset | Contents |
| --- | --- |
| `$00` | `$50584249` |
| `$04` | held buttons, 1 = held |
| `$08` | request: menu item + 1; the boot ROM clears it |
| `$0c` | selected item |
| `$10` | reserved |
| `$14` | error: 1 GIF, 2 GS drawing, 3 vertical blank |

- `a0` = mailbox, `a1` = `$50584249`: the boot ROM writes the buttons to `$04`.
- `a0` = mailbox, `a1` = `$50584342`, `a2` = function, `a3` = its gp: the browser calls the
  function every frame with the mailbox in `a0`, and it returns the buttons.

Without a mailbox the browser reads the pad itself, and nothing is a request: it starts the disc, shows
the cards and changes the settings itself. Items: 0 Info about the disc (Square on Game Disc),
1 Start Game (Cross on Game Disc; also the number of the selected item), 2 Memory Card,
3 System Settings, 4 BIOS Info (never a request), 5 Files & Storage and 6 Net Config (never requests;
grey with a mailbox, as the IOP belongs to the boot ROM then).

## Game Disc

While the main menu or the first screen of Files & Storage is open, the browser asks the drive through CDVDFSV, a module of the console's ROM.

- **Cross** starts the game: the orb takes the menu, the screen gets dark, and the EE kernel loads the
  program that `SYSTEM.CNF` names (`LoadExecPS2`). It is grey until a PlayStation 2 disc is in and read.
  Other discs are not started.
- **Square** shows if a disc is in, its type, and the game ID.

Both are grey without a drive that the browser can reach.

## Memory Card

The browser asks for both cards all the time through MCSERV, a module of the console's ROM, except
while a boot ROM is connected. A slot without a card is not shown. Without
any card the item is grey, and Up and Down skip it.

Cross opens the screen, then the saves of a card; Circle goes back. Each save shows its own 3D icon,
which the browser renders from the save's files, and the selected one turns. Below are its title from
`icon.sys`, date and size. Cross on a save opens its actions: Copy, to the card in the other slot, and
Delete, which asks first. A PS1 card is shown as one, without its contents.

## Files & Storage

![Host Directory](screenshots/host-directory.png)

| Place | Contents |
| --- | --- |
| Memory Card 1, Memory Card 2 | the files of the card in that slot, and its free space |
| USB Drive, HDD | grey: the console's ROM has no driver for them |
| CD Drive | the files of the disc; it can only be copied from |
| Host Directory | a folder of the computer that the emulator shares, in PX86 the `Host` folder of the PlayStation 2 |

What is not there is grey, and the selection skips it: a slot without a card, the drive without a disc with
files, the Host Directory where nothing shares one. With none of them, Files & Storage itself is grey.

| Button | Does |
| --- | --- |
| Cross | opens a folder, or the actions of a file; `..` goes one folder up, `.` reads the folder again |
| Triangle | actions: Copy, Cut, Paste, Rename, Delete |
| Left, Right | ten lines up or down |
| Circle | one folder up; stops a copy, also that of Rename |

![The actions of a file](screenshots/file-actions.png)

**This writes to memory cards and to the Host Directory.** Nothing is written before the names and the free space are checked.
A copy that fails or is stopped is taken away again, and Cut deletes the original only after a whole
copy. Paste refuses if the card or disc of the original was changed. Delete asks first. Do not pull
out a card while something is copied to it or deleted from it.

Rename opens the keyboard with the name of the file or folder. The card module of some consoles, such as the SCPH-70012,
cannot change a name; the file is copied to the new name there and the original deleted after that, so it needs
as much free space. A game finds its save by the name of the folder.

The Host Directory is reached through FILEIO, a module of the console's ROM (`host:`). Names there can be longer
than the 31 characters that a list shows; the whole name is kept when something is copied within the Host Directory.
If two names in a folder begin with the same 31 characters, neither can be changed or copied. A file of
4 GB or more cannot be copied.

## Net Config

The network configurations of a memory card, in either slot: Left and Right on the first line choose the
card. Cross opens a configuration or makes a new one, Square deletes one after asking. The item is grey
without a formatted PlayStation 2 card.

A configuration has a name, and its IP address, subnet mask, gateway and DNS servers are automatic (DHCP) or
set by hand. Cross opens the fields of an address as in System Settings, and a keyboard for the name, up to 20 characters.
**Nothing is written before Save**, and Circle leaves everything as it was. A card shows up to eight.

On the keyboard Cross types, Square deletes, Triangle is Shift (once for one character, twice to lock it), L1 and
R1 move the cursor, Start is Done and Circle leaves the name as it was.

![The keyboard](screenshots/keyboard.png)

They are in the folder `BWNETCNF`, where games look for them: a list, and for each configuration an
interface (`ifc000.dat`) and a combination of it with the network adaptor (`net000.cnf`). Lines that the form
does not know stay in the files. What is written is read again and compared, and the list comes last. With the last
configuration the whole folder goes. The `.dat` files are encoded with the iLink ID: a configuration that was
made with another ID cannot be opened, only deleted.

## System Settings

Region, language, time zone, summer time, date and time and their formats, screen size, video output, digital
sound and the iLink ID. Left and Right change a value; it is stored a moment later, or when the screen
closes. Cross opens the fields of the date, the time and the iLink ID: Left and Right pick one, Up and
Down change it, Cross stores all, Circle leaves everything as it was.

The settings are in the console's NVM. The browser passes the commands `$12`/`$13` (iLink ID), `$36`/`$3e`
(region), `$40` to `$43` (settings block) and `$08`/`$09` (clock) to the disc controller, through function 11
of CDVDFSV. After writing it reads everything back; if the console did not take a value, the old one
shows again and the error sound plays. A changed settings block also goes to the EE kernel, which is
where games ask for the language.

The clock runs in Japanese time, as on every console: the time on the screen follows from the time zone and
summer time. A region changes the region bit, both region letters and the language of the region data; the rest of
it stays. Consoles without that data do not show the line.

## BIOS Info

![BIOS Info](screenshots/bios-info.png)

Version, date and region of the boot ROM from its ROMVER, the version of OpSystem, region, language, time
zone, iLink ID, console ID, model, and the versions of the disc controller and the graphics chip. Lines the
console has nothing for are left out. With a mailbox only the ROM, OpSystem and the graphics chip are shown.

## Sound

`call PlaySound(:Sound.Move)` plays one of seven sounds: Move, Select, Back, Done, Error, Start,
Boot. Boot plays by itself as soon as the module runs, while the items of the menu come up.
`call PlayItem(:Item.In)` is for one thing that the orb sucks in, `Item.Out` for one that it shoots out.
Each has five voices with a pitch of their own that take turns, so a quick row of things overlaps. Both
may be called anywhere and only change `a0`.

SoundChip, the browser's own IOP module, plays them on the SPU2, and each sound is one request to it. At
the start `UpdateSound` copies the module and the samples into IOP memory. LOADFILE, a module of the
console's ROM, only loads modules from files, so `Starter.cds` takes the place of its function for one
request and has MODLOAD load the module from memory. If that does not work, the menu is silent. It is
silent with a boot ROM too, as the IOP belongs to the boot ROM then.

## Orb

Nothing in it is a finished picture. Random numbers swing four grids of points; the surfaces through
them are the light in the liquid and the ripples that bend its reflections. Half of that texture is
made in each frame. The bolts, the rings with their light, and the reflection in the floor are made
in every frame.

## License

GNU General Public License, version 3: see `LICENSE`.
