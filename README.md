# PX86-PS2Bios

An original PS2 boot ROM (ROM0) for [PX86](https://github.com/FatalityDevelopment/PX86), written in CodeDesigner source (`.cds`). It comes with every PX86 download.

**Official PX86 website, news and announcements: [px86.net](https://px86.net/)**

    powershell -File build.ps1                          # build\debug: the ROM and its parts
    powershell -File build.ps1 -Configuration Release   # build\release: the ROM, and a ZIP of it
    powershell -File build.ps1 -Publish                 # a release build, copied to release\

The ROM is `px86_ps2bios.bin` (4 MB). Of `build`, only the ROM in `build\release` is in the repository. The ZIP is the
download of a release: the ROM with a readme and the license.
Debug and release hold the same ROM. In `build\debug`, the folders `ee`, `iop`, `modules`, `opsystem`, `loader` and `reset`
have what was compiled from the folders of the same name in `src`, with label maps. `rom_contents.txt` lists each file in the ROM with its address,
size and source.

It needs [AsmBuilder](https://github.com/mbacker80/AsmBuilder), in a folder beside this one or named with `-Compiler path`.

## OpSystem

The program that runs after boot is the [browser](src/opsystem/README.md): the menus for discs, memory cards, files, network
and settings. Its source is in `src/opsystem`. `build.ps1 -OpSystem folder` takes another copy.

| | |
| --- | --- |
| ![The main menu](src/opsystem/screenshots/menu.png) | ![Memory Card](src/opsystem/screenshots/memory-card.png) |
| ![Files & Storage](src/opsystem/screenshots/files-and-storage.png) | ![Host Directory](src/opsystem/screenshots/host-directory.png) |
| ![Net Config](src/opsystem/screenshots/net-config.png) | ![System Settings](src/opsystem/screenshots/system-settings.png) |

The build compiles it and compresses it with `AsmBuilder -pack`, so the ROM holds an executable that unpacks itself.

## Boot sequence

1. Both processors start at `$bfc00000`. `Reset.cds` reads the processor ID and jumps through `StartTable`.
2. EE: prints the title on its stdio port and copies the EE kernel to `$80000000`. IOP: copies the IOP kernel to `$00000000`.
3. The IOP kernel fills in the console ID and settings if the NVM has none, reads the settings for the EE, starts the modules in the ROM and then tells the EE that it is ready.
4. The EE kernel sets up its side, waits for the IOP and takes over the settings.
5. With both processors ready, the EE kernel loads `OpSystem.elf` from ROM and starts it with the ExecPS2 system call. It is the first ExecPS2 after power on, where an emulator can step in to start a program itself.

ROM file names have at most 9 characters, so `OpSystem.elf` is stored as `OSDSYS`.

| Folder | Contents |
| --- | --- |
| `src/reset` | reset vector, ROM directory and file list |
| `src/ee` | EE kernel: threads, semaphores, interrupts, alarms, SIF, TLB, program loading, unpacking |
| `src/iop` | IOP kernel: sysmem, loadcore, intrman, dmacman, heaplib, vblank, secrman, excepman; NVM setup |
| `src/modules` | IOP modules in ROM: `TIMEMANI` (hardware timers), `SYSCLIB` (memory, text, numbers, printf), `THREADMAN` (threads), `STDIO`, `SIFMAN` (transfers to the EE), `SIFCMD` (commands and remote calls), `IOMAN` (files and devices), `MODLOAD` (loads modules), `ROMDRV` (device rom0), `LOADFILE` and `FILEIO` (modules, programs, files and IOP memory for the EE), `SIO2MAN` (the port of controllers and cards), `PADMAN` (controllers for the EE), `XSIO2MAN`, `XMTAPMAN` and `XPADMAN` (the port, multitaps and controllers for programs that use multitaps), `MCMAN` (memory cards), `MCSERV` (memory cards for the EE), `XMCMAN` and `XMCSERV` (the same with multitaps), `LIBSD` (the sound processor), `CLEARSPU` (silences it), `CDVDMAN` (the CD/DVD drive, devices cdrom and cdrom0), `CDVDFSV` (the drive for the EE), `DEV9` (the expansion bay), `ATAD` (the hard disk's commands), `HDD` (partitions, device hdd0), `PFS` (files on a partition, device pfs0), `FILEXIO` (all file calls for the EE), `SMAP` (the network adaptor), `PS2IP` (TCP/IP), `PS2IPS` (sockets for the EE), `USBD` (USB devices and hubs), `USBMASS` (USB sticks), `MASSFS` (files on them, device mass), `SSBUSC` (timing of the devices on the IOP's bus), `EESYNC` (tells the EE that the IOP has started) |
| `src/opsystem` | the browser, the program that runs after boot |
| `src/loader` | loads programs from a disc, and starts OpSystem again after them |

## Starting discs

- `LoadExecPS2()` of a program on the disc starts `LOADER` from ROM, below the memory that programs use. OpSystem starts games this way,
  and games start their other programs. The program gets its path and arguments, and may use memory from `$88000` on.
- The path `rom0:OSDSYS` starts OpSystem.
- The EE cannot reach the drive, so the loader restarts the IOP into a service that finds and reads files (`DiscService` in
  `src/iop/Disc.cds`). Requests and answers travel over the SIF's DMA channels. Then the IOP starts again with its modules.
- Games expect the IOP libraries for threads, files, SIF and CD/DVD to be running already. The ROM has its own.
  When the disc has an update image (`IOPRP*.IMG` or `DNAS*.IMG`), modules from the first one take their place at run time.
  The ROM file holds no Sony modules.
- `src/reset/IopConf.txt` gives the modules and their order. Each comes from the image, or else from ROM if it is there.
- When a game restarts the IOP (`rom0:UDNL cdrom0:\...\IOPRP300.IMG;1`), the IOP kernel starts again with that image. An image that is
  not on the disc is reported, and another update image of the disc is used if there is one. `rom0:UDNL` alone, or an empty command, starts the
  modules in the ROM. A list in the ROM can stand in the place of an image: `rom0:UDNL rom0:EELOADCNF` starts the console's usual modules.
- `Exit()` leads back to OpSystem, with the modules from ROM on the IOP. So does a program that cannot be loaded.

## Extended system calls

The EE kernel has system calls that no console has. Their numbers start at `$100`, in a table of their own; all numbers below
work as on a console. Programs cannot replace them with `SetSyscall`.

| `v1` | Call | |
| --- | --- | --- |
| `$100` | `Unpack(blob, info, address)` | Unpacks what the compiler made with `-pack` |
| `$101` | `UnpackExecPS2(path, argc, argv)` | `LoadExecPS2` for a packed program: loads it, unpacks it, starts it |
| `$102` | `ExecRom(path, argc, argv)` | starts a program from ROM without restarting the IOP |

    setreg a0, :Blob                        // or 0 if the data follows the info
    setreg a1, :Info
    addiu a2, zero, 0                       // 0: where the info says. Another address moves the first section
    addiu v1, zero, $100
    syscall                                 // v0: entry point of a program, size of a file, -1 if the data is damaged

The data is LZMA; the compiler's README describes the format. The call runs as a part of the calling thread, in kernel mode and with
interrupts on, so other threads and handlers go on meanwhile. It needs 11 KB of that thread's stack. An interrupt handler
can use it too, with `-$100`. An executable that the compiler packed makes this call itself when it starts;
`LoadExecPS2` loads it like any other.

`UnpackExecPS2` takes a program packed into one file with `AsmBuilder -pack game.elf -o game.pak`. The description is at the start of
that file: the marker `CDZ1`, the entry point, and where each section goes. The compressed data follows. The file has no code of
its own, and the program can use all memory from `$00100000` on.

    setreg a0, :Path                        // "rom0:NAME" or "cdrom0:\\GAME.PAK;1"
    addiu a1, zero, 0                       // arguments after the path
    setreg a2, :Arguments
    addiu v1, zero, $101
    syscall                                 // comes back only with -1: not in the ROM, or not a packed program

The program starts like after `LoadExecPS2`: through `eret` at its entry point, in user mode with interrupts on, as thread 1, with the
path as its first argument. Only ROM files are checked before the old program goes. From the disc, the loader reads the
file and says so on the serial port if it cannot. It tells packed programs by their marker, so `LoadExecPS2` starts them
from the disc too, and `BOOT2` in `SYSTEM.CNF` can name one.

## Interrupt handlers on the EE

Handlers run in kernel mode with both interrupt switches of the status register, `IE` and `EIE`, at 0, so a program can tell from
`IE` whether it is in one. `WaitSema` and `SleepThread` return -1 there instead of waiting, unless the semaphore is free or a
wakeup is pending: the thread that was interrupted stays as it is.

## IOP modules

Modules are relocatable: they have no address of their own, and the loader in `src/iop/Loader.cds` (or a game's own
MODLOAD) patches them for the place they get. `module.ps1` makes these IRX files. It compiles a module at two addresses;
the words that differ hold addresses, and they become the relocation table. A module's source has no `address` line,
starts at the label `Start`, and has its name and version at `ModuleId`. Imported functions are called with `jal`.

`THREADMAN` has the libraries thbase, thsemap, thevent, thmsgbx, thfpool and thvpool. Threads run by priority, 1 to 126,
and the best one that is ready always runs. A call goes through `FromThread` or `FromInterrupt`, which turn interrupts off
and run its `Do.` function; a thread that has to give way does so with a system call, and the IOP kernel then asks
`Switch` for the registers to go on with. The boot flow is the first thread. When all modules are started it drops
below every other thread. Time comes from one 32 bit hardware timer, which `TIMEMANI` hands out.

- A delay or an alarm takes at least 200 us, so threads of lower priority get their turn.
- How long a thread ran is added up when it stops, not while it runs. Idle time and time in the kernel show as 0.
- The interface has numbers for suspending threads and stopping the dispatch; both always answer -1.

`SSBUSC` starts first, because a module that uses it can only load after it. It answers -1 for a device without the
register asked for. `EESYNC` sets SIF flag `$40000` when all modules are started; the IOP kernel sets it when no `EESYNC` ran.

`SIFMAN` (library sifman) sends to the EE through DMA channel 9. Requests collect in one of two tables of 32 entries while
the channel sends the other. `SIFCMD` (library sifcmd) receives the EE's packets through channel 10, hands each to the
function for its command, and has the remote calls in both directions:

- When two callers use one server at once, both get their own answer.
- Functions that wait for the end of a transfer always run in order.
- Asking for an interrupt in the middle of a request does nothing; it would cut off the rest of the request.
- A request without parts is refused.

`CDVDMAN` (library cdvdman) reads by interrupt and DMA straight into the caller's memory, so other threads run meanwhile. It finds
files in ISO 9660 folders, streams, and passes clock, NVM and console ID calls to the disc controller. `CDVDFSV` answers the EE library's
requests for the drive, with the structure layout of its first versions.

`DEV9` (library dev9) hands out the interrupts and the DMA channel of the expansion bay to the drivers for what is in it. It only
stays when an adaptor is there. Programs load it when they need it.

`IOMAN` has 32 files and 16 devices; files 0 and 1 are the serial port. `MODLOAD` does its work on one thread, so modules
load one after the other, from any device or from memory. A module that needs a library nobody has is refused with -200, and a library that
is there already is not registered again. `LOADFILE` and `FILEIO` answer the common EE library, for programs that bring no
modules. Games with a newer library bring the two modules that belong to it: they talk to `FILEIO` in another way, and stop when
`LOADFILE` does not have exactly their version. Ours cannot stand in for those.

- What a program writes to `tty` appears on the serial port.
- `LOADFILE` answers for a program file that is cut off. It does not answer the question for its version.

Programs load `SIO2MAN`, `PADMAN`, `MCMAN` and `MCSERV` themselves when they need them, for example `rom0:SIO2MAN`, or
`XSIO2MAN`, `XMTAPMAN`, `XPADMAN`, `XMCMAN` and `XMCSERV` in their place. They do not start with the console.

- `SIO2MAN` lets one thread at a time use the port, through its registers or by DMA.
- `PADMAN` reads controllers in ports 1 and 2 in every vertical blank and sends their state to the EE. It speaks the protocol
  that the EE library uses with a module in ROM: analog mode, pressures and motors, but no multitap.
- `XSIO2MAN` (library sio2man 1.2) does what `SIO2MAN` does and chooses the slot of a multitap. `MCMAN` works with both.
- `XMTAPMAN` (library mtapman) finds multitaps in ports 1 and 2, for controllers and for cards, and answers the EE library libmtap.
- `XPADMAN` (library padman 1.2) reads up to eight controllers, four on each multitap, and speaks the newer protocol of the EE library.
- `MCMAN` has the library mcman and the device `mc0:` and `mc1:`. It keeps six blocks of 8 KB in memory while it works on them, and writes
  them back at the end of each call, except for writes to an open file, which wait until it is closed or flushed. It repairs single wrong
  bits. Folders are made in the root only, three files can be open at once, and a deleted file can come back until
  something takes its place.
- `MCSERV` answers both sets of function numbers that the EE library knows.
- `XMCMAN` and `XMCSERV` do the same with the library mcman 2.3: up to eight cards, four in each port through a multitap. Programs on the IOP
  can also check blocks, read clusters and change entries of folders. Files from `MCMAN` and `XMCMAN` are the same.

Programs load `CLEARSPU` and `LIBSD` themselves too. `CLEARSPU` stops both cores of the sound processor, sets everything to 0,
empties sound memory and leaves. `LIBSD` (library libsd 1.5) has the parameters, switches, addresses, notes, batches, transfers
to and from sound memory, blocks that play without voices, their handlers, and the effects.

Programs on the EE find IOP libraries by reading IOP memory from `$800`. `src/iop/Kernel.cds` keeps the module records, the
tables of sysmem and loadcore and loadcore's data in the places they expect.

## Console ID and settings

`src/iop/Nvm.cds` holds the iLink ID (`12-34-56-78-9a-bc-de-f0`) and the settings (USA, English, US Central time,
12 hour clock, 4:3). After power on it asks the disc controller for the stored values with S-commands `$12`, `$41`
and `$36`, and writes only what is blank, with `$13`, `$40`/`$42`/`$43` and `$3e`. It then reads the ID back and says on
the serial port if the controller did not store it. Everybody who uses this ROM unchanged has the same ID.

At power on, and before OpSystem starts again, the EE kernel gets the settings from the IOP kernel:
language, screen format, video output, digital sound, time zone, summer time, and date and time format. `GetOsdConfigParam` and
`GetOsdConfigParam2` answer with them. The IOP kernel reads them from the disc controller at that moment. If the block is not set up or its
sum is wrong, the EE gets the values above, and a block with a wrong sum stays in the NVM as it is. The EE kernel keeps the settings through
`ExecPS2`, `LoadExecPS2` and restarts of the IOP. What a program sets itself also stays, until `Exit()` or the next power on. Languages after
Portuguese do not fit the first call: it says English and version 2, and the second one has the real language.

The video standard is not a setting: the EE kernel starts in NTSC, and the `A` in ROMVER marks the console as American.

## Hard disk

`DEV9`, `ATAD`, `HDD`, `PFS` and `FILEXIO` do not start with the others; a program loads them by path. `rom0:HDD` takes `-o` (open partitions)
and `-n` (headers in memory), `rom0:PFS` takes `-m` (mounts), `-o` (open files) and `-n` (blocks in memory).

- Nothing formats a disk unless a program calls format. A disk without a known partition table is never written to.
- Changes to the partition table, folders and files go to a journal first. After a power failure the next start finishes or drops
  the last change. Zones can stay marked as used then; nothing frees them.
- Disks up to 128 GB, partitions up to 1/64 of the disk with 64 further parts, files of more than 4 GB.
- `FILEXIO` answers the EE library fileXio.
- Reading a sector that the disk cannot read waits for ever.

## Network

A program loads `DEV9`, `SMAP`, `PS2IP` and `PS2IPS` by path, in this order. `SMAP` sends and receives Ethernet frames. `PS2IP` (library
ps2ip) is a TCP/IP stack of our own: ARP, IPv4 with fragments, ICMP echo, UDP, TCP, DHCP and DNS. Without arguments it gets
its address from DHCP; with address, mask and gateway as arguments it uses those. `PS2IPS` answers the socket library of the EE.

- There are 16 sockets. A TCP connection takes 24 KB of IOP memory while it is open, other sockets 16 KB.
- The EE's requests are served one after the other, so one that waits holds up the rest.
- There is no loopback and no multicast. The functions for network drivers of another stack do nothing.
- Without an adaptor `PS2IP` stays, and connections fail at once.

## USB

Programs load `USBD`, `USBMASS` and `MASSFS` themselves, in this order. Without a USB controller all three leave.

- `USBD` (library usbd 1.2) drives the controller, two ports and hubs, and offers devices to drivers that register: control, bulk, interrupt
  and isochronous transfers. Buffers may start at any address.
- `USBMASS` (library usbmass 1.1) is the driver for sticks, disks and card readers: SCSI commands over bulk-only transport, with recovery
  from stalls and resets. It finds volumes in MBR and GPT tables, logical partitions, and sticks without a table.
  Sectors may have 512 bytes to 4 KB.
- `MASSFS` is the device `mass0:` to `mass7:` for FAT12, FAT16, FAT32 with long names, and exFAT, to read and write. Names are UTF-8. Up to 16
  files and folders can be open. It never formats.

A stick may be pulled out at any time. New clusters are marked before anything leads to them, contents are written before the size, and an
entry goes before its clusters are free. What a cut leaves is lost clusters, and the second copy of the table one write behind. A file
that is renamed at that moment can be lost, if its old and new entry are not in the same sector. One and a half seconds after the last
call everything is on the stick and it is marked as clean. Everything on a stick is checked before it is used: a volume that is damaged
is read only, and one whose first sector makes no sense is refused.

## Original work

No console BIOS was read, disassembled or copied. The code is our own.

## Source style

- `//====` boxes divide a file into sections; a `//----` line starts each function, with its description.
- Code is indented 4 spaces under its label or brace, and sub-labels (`Name.part:`) once more. A loop's indent ends after its branch.
- A blank line follows each branch and its delay slot. Delay slots hold useful instructions; a `nop` only stays where nothing fits.
- PX86 has no cache and no load delays, so there is no `sync`, cache or load delay code.
- Structure fields and kernel variables are `define` tables in `Layout.cds`.
