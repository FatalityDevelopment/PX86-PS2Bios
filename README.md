# PX86-PS2Bios

An original PS2 boot ROM (ROM0) for PX86, written in CodeDesigner 3 source (`.cds`).

    powershell -File build.ps1                          # build\debug: the ROM, its parts and label maps
    powershell -File build.ps1 -Configuration Release   # build\release: only the ROM
    powershell -File build.ps1 -Publish                 # a release build, copied to release\

The ROM is `px86_ps2bios.bin` (4 MB). `build` stays out of the repository; `release` holds the official ROM and is in it.
Debug and release run the same code.

It needs `CD3_Compile.exe` from [CodeDesigner3.2a](https://github.com/mbacker80/CodeDesigner3.2a): give its location with `-Compiler path`.

## Boot sequence

1. Both processors start at `$bfc00000`. `Reset.cds` reads the processor ID and jumps through `StartTable`.
2. EE: prints the title on its stdio port and copies the EE kernel to `$80000000`. IOP: copies the IOP kernel to `$00000000`.
3. The IOP kernel fills in the console ID and settings if the NVM has none, tells the EE it is up and waits in its disc service.
4. The EE kernel loads `OpSystem.elf` from ROM and starts it with the ExecPS2 system call.
5. OpSystem reads `SYSTEM.CNF` and loads the program that `BOOT2` names, restarts the IOP with modules, and runs the program with ExecPS2. Without a disc it says so and halts.

ROM file names have at most 9 characters, so `OpSystem.elf` is stored as `OPSYSTEM`.

| Folder | Contents |
| --- | --- |
| `src/reset` | reset vector, ROM directory and file list |
| `src/ee` | EE kernel: threads, semaphores, interrupts, alarms, SIF, TLB, program loading |
| `src/iop` | IOP kernel: sysmem, loadcore, intrman, dmacman, heaplib, vblank, secrman, excepman; NVM setup |
| `src/modules` | IOP modules in ROM: `TIMEMANI` (hardware timers), `SYSCLIB` (memory, text, numbers, printf), `THREADMAN` (threads), `STDIO`, `SIFMAN` (transfers to the EE), `SIFCMD` (commands and remote calls), `IOMAN` (files and devices), `MODLOAD` (loads modules), `ROMDRV` (device rom0), `LOADFILE` and `FILEIO` (modules, programs, files and IOP memory for the EE), `SIO2MAN` (the port of controllers and cards), `PADMAN` (controllers for the EE), `MCMAN` (memory cards), `MCSERV` (memory cards for the EE) |
| `src/opsystem` | the program that runs after boot |

## Starting discs

- The EE cannot reach the drive, so OpSystem asks the IOP kernel to find and read files (`DiscService` in `src/iop/Disc.cds`).
  Requests and answers travel over the SIF's DMA channels.
- Games expect the IOP libraries for threads, files, SIF and CD/DVD to be running already. The ROM has the
  modules listed above so far. It loads the rest, such as CD/DVD, from the first update image (`IOPRP*.IMG` or
  `DNAS*.IMG`) on the disc, at run time. The ROM file holds no Sony modules.
- `src/reset/IopConf.txt` gives the modules and their order. Each comes from the image, or else from ROM if it is there.
- When a game restarts the IOP (`rom0:UDNL cdrom0:\...\IOPRP300.IMG;1`), the IOP kernel starts again with that image.
- `LoadExecPS2()` of a program on the disc goes through OpSystem too; the program gets its path and arguments.
  `Exit()` starts the disc again.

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

`SIFMAN` (library sifman) sends to the EE through DMA channel 9. Requests collect in one of two tables of 32 entries while
the channel sends the other. `SIFCMD` (library sifcmd) receives the EE's packets through channel 10, hands each to the
function for its command, and has the remote calls in both directions:

- When two callers use one server at once, both get their own answer.
- Functions that wait for the end of a transfer always run in order.
- Asking for an interrupt in the middle of a request does nothing; it would cut off the rest of the request.
- A request without parts is refused.

`IOMAN` has 32 files and 16 devices; files 0 and 1 are the serial port. `MODLOAD` does its work on one thread, so modules
load one after the other. `LOADFILE` and `FILEIO` answer the common EE library, for programs that bring no
modules. Games with a newer library bring the two modules that belong to it: they talk to `FILEIO` in another way, and stop when
`LOADFILE` does not have exactly their version. Ours cannot stand in for those.

- What a program writes to `tty` appears on the serial port.
- `LOADFILE` answers for a program file that is cut off. It does not answer the question for its version.

Programs load `SIO2MAN`, `PADMAN`, `MCMAN` and `MCSERV` themselves when they need them, for example `rom0:SIO2MAN`. They do not
start with the console.

- `SIO2MAN` lets one thread at a time use the port, through its registers or by DMA.
- `PADMAN` reads controllers in ports 1 and 2 in every vertical blank and sends their state to the EE. It speaks the protocol
  that the EE library uses with a module in ROM: analog mode, pressures and motors, but no multitap.
- `MCMAN` has the library mcman and the device `mc0:` and `mc1:`. It keeps six blocks of 8 KB in memory while it works on them, and writes
  them back at the end of each call, except for writes to an open file, which wait until it is closed or flushed. It repairs single wrong
  bits. Folders are made in the root only, three files can be open at once, and a deleted file can come back until
  something takes its place.
- `MCSERV` answers both sets of function numbers that the EE library knows.

Programs on the EE find IOP libraries by reading IOP memory from `$800`. `src/iop/Kernel.cds` keeps the module records, the
tables of sysmem and loadcore and loadcore's data in the places they expect.

## Console ID and settings

`src/iop/Nvm.cds` holds the iLink ID (`12-34-56-78-9a-bc-de-f0`) and the settings (USA, English, US Central time,
12 hour clock, 4:3). After power on it asks the disc controller for the stored values with S-commands `$12`, `$41`
and `$36`, and writes only what is blank, with `$13`, `$40`/`$42`/`$43` and `$3e`. It then reads the ID back and says on
the serial port if the controller did not store it. Everybody who uses this ROM unchanged has the same ID.
The video standard is not a setting: the EE kernel starts in NTSC, and the `A` in ROMVER marks the console as American.

## Original work

No console BIOS was read, disassembled or copied. The code is our own.

## Source style

- `//====` boxes divide a file into sections; a `//----` line starts each function, with its description.
- Code is indented 4 spaces under its label or brace, and sub-labels (`Name.part:`) once more. A loop's indent ends after its branch.
- A blank line follows each branch and its delay slot. Delay slots hold useful instructions; a `nop` only stays where nothing fits.
- PX86 has no cache and no load delays, so there is no `sync`, cache or load delay code.
- Structure fields and kernel variables are `define` tables in `Layout.cds`.
