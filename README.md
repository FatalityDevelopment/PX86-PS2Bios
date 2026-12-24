# PX86_PS2Bios

An original PS2 boot ROM (ROM0) for PX86, written in CodeDesigner 3 source (`.cds`).

    powershell -File build.ps1        # writes build\px86_ps2bios.bin (4 MB)

It needs `CD3_Compile.exe` from the CodeDesigner3.2a repository next to this one, or pass `-Compiler path`.

## Boot sequence

1. Both processors start at `$bfc00000`. `Reset.cds` reads the processor ID and jumps through `StartTable`.
2. EE: copies the EE kernel to `$80000000`. IOP: copies the IOP kernel to `$00000000`.
3. The IOP kernel starts the ROM modules listed in `src/reset/IopConf.txt` (none yet) and tells the EE it is up.
4. The EE kernel loads `OpSystem.elf` from ROM and starts it with the ExecPS2 system call.
5. `OpSystem.cds` is a stub: an endless loop.

ROM file names have at most 9 characters, so `OpSystem.elf` is stored as `OPSYSTEM`.

| Folder | Contents |
| --- | --- |
| `src/reset` | reset vector, ROM directory and file list |
| `src/ee` | EE kernel: threads, semaphores, interrupts, alarms, SIF, TLB, program loading |
| `src/iop` | IOP kernel: sysmem, loadcore, intrman, dmacman, heaplib, vblank, secrman |
| `src/opsystem` | the program that runs after boot |

## Original work

No console BIOS was read, disassembled or copied. The code is our own.

## Source style

- `//====` boxes divide a file into sections; a `//----` line starts each function, with its description.
- Code is indented 4 spaces under its label or brace, and sub-labels (`Name.part:`) once more. A loop's indent ends after its branch.
- A blank line follows each branch and its delay slot. Delay slots hold useful instructions; a `nop` only stays where nothing fits.
- PX86 has no cache and no load delays, so there is no `sync`, cache or load delay code.
- Structure fields and kernel variables are `define` tables in `Layout.cds`.
