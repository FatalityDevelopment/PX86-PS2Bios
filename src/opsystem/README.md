# PX86 PS2 BIOS Browser

The operating system of the PX86 PS2 BIOS. It starts game discs, manages memory cards, files and network
configurations, and sets up the console.

![The main menu](screenshots/menu.png)

## Game Disc

- Starts PlayStation 2 game discs, and the one in the drive when the console is switched on
- Shows the type of the disc and the ID of the game

## Memory Card

![Memory Card](screenshots/memory-card.png)

- Shows both memory cards with their free space and number of saves
- Shows every save with its 3D icon, title, date and size
- Copies saves from one card to the other, and deletes them

## Files & Storage

![Files & Storage](screenshots/files-and-storage.png)

- Browses the files and folders of both memory cards, a USB drive, the hard disk, the disc and the Host
  Directory, a folder of the computer that the emulator shares
- Reads and writes USB drives with FAT12, FAT16, FAT32 and exFAT, which can be plugged in at any time
- Opens the PFS partitions of the hard disk, deletes them, and creates new ones of any size
  up to all that is free
- Formats memory cards and the hard disk, after asking, and shows how far it is
- Shows the free space of cards and drives, more information about each, and takes a USB drive out safely
- Copies, cuts, pastes, renames and deletes files and whole folders
- Copies between the cards, the USB drive, the hard disk and the Host Directory, and from the disc to all
  of them
- Checks the free space before a copy, which can be stopped at any time

| Files | Actions |
| --- | --- |
| ![Host Directory](screenshots/host-directory.png) | ![Actions](screenshots/file-actions.png) |

## Net Config

![Net Config](screenshots/net-config.png)

- Creates, edits and deletes the network configurations that games use, on either memory card
- Sets the IP address, subnet mask, gateway and DNS servers automatically (DHCP) or by hand
- Keeps up to eight configurations on a card, each with its own name

## System Settings

![System Settings](screenshots/system-settings.png)

- System region and language
- Time zone, summer time, date and time, and their formats
- Screen size, video output and digital sound
- iLink ID

## BIOS Info

![BIOS Info](screenshots/bios-info.png)

- Versions of the BIOS and the operating system
- Region, language and time zone
- iLink ID, console ID and model
- Versions of the disc controller and the graphics chip

## On-screen keyboard

![The keyboard](screenshots/keyboard.png)

- Types the names of files, folders and network configurations with the controller
- Letters, digits and symbols, with Shift and Shift Lock

## Look and sound

- An orb of liquid with live lightning, turning rings and reflections, drawn in real time
- Menus that lightning pulls into the orb and throws out again
- Its own sounds, from the start of the console to every item that moves
- Original artwork, letters and sounds throughout

## Controls

| Button | Menus and lists | Keyboard |
| --- | --- | --- |
| D-pad | moves the selection, changes a value | moves the selection |
| Cross | selects | types |
| Circle | goes back, stops a copy | cancels |
| Square | disc info, deletes a network configuration | deletes a character |
| Triangle | file actions | Shift |
| L1, R1 | | move the cursor |
| Start | | done |

## Build

The build of the BIOS compiles the browser and puts it into the ROM. To build only the browser, run this in `src\opsystem`:

    .\build.ps1                          build\debug
    .\build.ps1 -Configuration Release   build\release

The result is one standalone program, `OpSystem.elf`. The latest one is in `build/release`. In PX86, start it
with "Launch File".

## Artwork

The pictures are PNG files in `assets/src`. Replace one with another of the same size and build: it is
converted to `assets/bin` and embedded.

| Picture | Size |
| --- | --- |
| `environment.png`: background | 768 x 512 |
| `chrome_logo.png`: logo | 512 x 128 |
| `font_atlas.png`: letters | 512 x 128 |
| `ui_atlas.png`: menu icons and buttons | 512 x 64 |
| `network_icon.png`: surface of the network configuration's 3D icon | 128 x 128 |

## License

GNU General Public License, version 3: see [LICENSE](../../LICENSE).
