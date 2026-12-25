/*******************************************************************************
 PX86 PS2 BIOS - reset vector and ROM contents

 Both processors start at $bfc00000. The processor ID picks a row of StartTable,
 so a firmware update can move either kernel without touching this code.
 ******************************************************************************/


//==============================================================================
// Reset vector
//==============================================================================

address $bfc00000

Reset:
    mfc0 t0, prid
    srl t0, t0, 8
    andi t0, t0, $ff
    addiu t1, zero, $2e                     // $2e = R5900 (EE); anything else is the IOP
    setreg t2, :StartTable
    beq t0, t1, :Reset.jump
    lw t9, $0(t2)                           // first row: EE

    lw t9, $4(t2)                           // second row: IOP

    Reset.jump:
        jr t9
        nop

StartTable:
    hexcode :EeStart
    hexcode :IopStart


//==============================================================================
// Kernel start
//==============================================================================

EeStart:
    setreg t0, $70400000                    // coprocessors on, ROM exception vectors, interrupts off
    mtc0 t0, status
    mtc0 zero, cause
    mtc0 zero, compare
    setreg t0, :Text.Title
    setreg t1, $b000f180                    // EE stdio port
    lbu t2, $0(t0)

    EeStart.title:
        sb t2, $0(t1)
        addiu t0, t0, 1
        lbu t2, $0(t0)
        bne t2, zero, :EeStart.title
        nop

    setreg t0, :EeKernel
    setreg t1, :EeKernel.end
    setreg t2, $a0000000

    EeStart.copy:
        lw t3, $0(t0)
        lw t4, $4(t0)
        addiu t0, t0, 8
        sw t3, $0(t2)
        sw t4, $4(t2)
        sltu t5, t0, t1
        bne t5, zero, :EeStart.copy
        addiu t2, t2, 8

    setreg t9, $80000400                    // EE kernel entry
    jr t9
    nop


//------------------------------------------------------------------------------
IopStart:
    mtc0 zero, status
    mtc0 zero, cause
    addiu a0, zero, 0                       // power on: no restart command


//------------------------------------------------------------------------------
IopRestart:                                 // a0 = restart command or 0, kept for the kernel
    setreg t0, :IopKernel
    setreg t1, :IopKernel.end
    setreg t2, $a0000000

    IopStart.copy:
        lw t3, $0(t0)
        addiu t0, t0, 4
        sw t3, $0(t2)
        bne t0, t1, :IopStart.copy
        addiu t2, t2, 4

    addiu t9, zero, $0400                   // IOP kernel entry
    jr t9
    nop


//==============================================================================
// Early exceptions
//==============================================================================

//------------------------------------------------------------------------------
// An exception before a kernel is running has nowhere to go: stop there.
//------------------------------------------------------------------------------
address $bfc00180

RomFault:
    beq zero, zero, :RomFault
    nop


address $bfc00200

beq zero, zero, :RomFault
nop


address $bfc00380

beq zero, zero, :RomFault
nop


address $bfc00400

beq zero, zero, :RomFault
nop


//==============================================================================
// Title, printed by the EE before it loads its kernel
//==============================================================================

string Text.Title "###################\n## PX86 PS2 Bios ##\n###################\n"


//==============================================================================
// Fixed entry for the IOP kernel
//==============================================================================

address $bfc007f0

beq zero, zero, :IopRestart                 // a0 = restart command
nop


//==============================================================================
// ROM directory
//==============================================================================

//------------------------------------------------------------------------------
// ROM directory: 16 bytes a file (name[10], zero, size), then the files in the
// same order, each on a 16 byte boundary. There is room for 63 files. Names have at most 9 characters.
//------------------------------------------------------------------------------
address $bfc00800

RomDirectory:
    print "RESET"
    hexcode 0
    hexcode $00000800

    print "ROMDIR"
    hexcode 0
    hexcode $00000400

    print "ROMVER"
    hexcode 0
    hexcode $00000010

    print "KERNEL"
    hexcode 0
    hexcode :EeKernel.size

    print "IOPKERNEL"
    hexcode :IopKernel.size

    print "IOPBTCONF"
    hexcode :IopConf.size

    print "EELOADCNF"
    hexcode :EeLoadCnf.size

    print "OSDSYS"
    hexcode 0
    hexcode :OpSystem.size

    print "LOADER"
    hexcode 0
    hexcode :Loader.size

    print "TIMEMANI"
    hexcode :Timemani.size

    print "SYSCLIB"
    hexcode 0
    hexcode :Sysclib.size

    print "THREADMAN"
    hexcode :Threadman.size

    print "STDIO"
    hexcode 0
    hexcode :Stdio.size

    print "SIFMAN"
    hexcode 0
    hexcode :Sifman.size

    print "SIFCMD"
    hexcode 0
    hexcode :Sifcmd.size

    print "IOMAN"
    hexcode 0
    hexcode :Ioman.size

    print "MODLOAD"
    hexcode 0
    hexcode :Modload.size

    print "ROMDRV"
    hexcode 0
    hexcode :Romdrv.size

    print "LOADFILE"
    hexcode :Loadfile.size

    print "FILEIO"
    hexcode 0
    hexcode :Fileio.size

    print "SIO2MAN"
    hexcode 0
    hexcode :Sio2man.size

    print "PADMAN"
    hexcode 0
    hexcode :Padman.size

    print "XSIO2MAN"
    hexcode :Xsio2man.size

    print "XMTAPMAN"
    hexcode :Xmtapman.size

    print "XPADMAN"
    hexcode 0
    hexcode :Xpadman.size

    print "MCMAN"
    hexcode 0
    hexcode :Mcman.size

    print "MCSERV"
    hexcode 0
    hexcode :Mcserv.size

    print "XMCMAN"
    hexcode 0
    hexcode :Xmcman.size

    print "XMCSERV"
    hexcode 0
    hexcode :Xmcserv.size

    print "SSBUSC"
    hexcode 0
    hexcode :Ssbusc.size

    print "EESYNC"
    hexcode 0
    hexcode :Eesync.size

    print "LIBSD"
    hexcode 0
    hexcode :Libsd.size

    print "CLEARSPU"
    hexcode :Clearspu.size

    print "DEV9"
    hexcode 0
    hexcode :Dev9.size

    print "CDVDMAN"
    hexcode 0
    hexcode :Cdvdman.size

    print "CDVDFSV"
    hexcode 0
    hexcode :Cdvdfsv.size

    print "ATAD"
    hexcode 0
    hexcode :Atad.size

    print "HDD"
    hexcode 0
    hexcode 0
    hexcode :Hdd.size

    print "PFS"
    hexcode 0
    hexcode 0
    hexcode :Pfs.size

    print "FILEXIO"
    hexcode 0
    hexcode :Filexio.size

    print "SMAP"
    hexcode 0
    hexcode :Smap.size

    print "PS2IP"
    hexcode 0
    hexcode :Ps2ip.size

    print "PS2IPS"
    hexcode 0
    hexcode :Ps2ips.size

    print "USBD"
    hexcode 0
    hexcode :Usbd.size

    print "USBMASS"
    hexcode 0
    hexcode :Usbmass.size

    print "MASSFS"
    hexcode 0
    hexcode :Massfs.size

    hexcode 0
    hexcode 0
    hexcode 0
    hexcode 0


//==============================================================================
// ROM contents
//==============================================================================

address $bfc00c00

print "0100AC20261223\n"


address $bfc00c10

resource %next EeKernel "ee/EeKernel.bin"
resource %next IopKernel "iop/IopKernel.bin"
resource %next IopConf "reset/IopConf.txt"
resource %next EeLoadCnf "reset/IopConf.txt"  // for programs that restart the IOP: the same modules
resource %next OpSystem "opsystem/OpSystem.elf"
resource %next Loader "loader/Loader.elf"
resource %next Timemani "modules/TIMEMANI.irx"
resource %next Sysclib "modules/SYSCLIB.irx"
resource %next Threadman "modules/THREADMAN.irx"
resource %next Stdio "modules/STDIO.irx"
resource %next Sifman "modules/SIFMAN.irx"
resource %next Sifcmd "modules/SIFCMD.irx"
resource %next Ioman "modules/IOMAN.irx"
resource %next Modload "modules/MODLOAD.irx"
resource %next Romdrv "modules/ROMDRV.irx"
resource %next Loadfile "modules/LOADFILE.irx"
resource %next Fileio "modules/FILEIO.irx"
resource %next Sio2man "modules/SIO2MAN.irx"
resource %next Padman "modules/PADMAN.irx"
resource %next Xsio2man "modules/XSIO2MAN.irx"
resource %next Xmtapman "modules/XMTAPMAN.irx"
resource %next Xpadman "modules/XPADMAN.irx"
resource %next Mcman "modules/MCMAN.irx"
resource %next Mcserv "modules/MCSERV.irx"
resource %next Xmcman "modules/XMCMAN.irx"
resource %next Xmcserv "modules/XMCSERV.irx"
resource %next Ssbusc "modules/SSBUSC.irx"
resource %next Eesync "modules/EESYNC.irx"
resource %next Libsd "modules/LIBSD.irx"
resource %next Clearspu "modules/CLEARSPU.irx"
resource %next Dev9 "modules/DEV9.irx"
resource %next Cdvdman "modules/CDVDMAN.irx"
resource %next Cdvdfsv "modules/CDVDFSV.irx"
resource %next Atad "modules/ATAD.irx"
resource %next Hdd "modules/HDD.irx"
resource %next Pfs "modules/PFS.irx"
resource %next Filexio "modules/FILEXIO.irx"
resource %next Smap "modules/SMAP.irx"
resource %next Ps2ip "modules/PS2IP.irx"
resource %next Ps2ips "modules/PS2IPS.irx"
resource %next Usbd "modules/USBD.irx"
resource %next Usbmass "modules/USBMASS.irx"
resource %next Massfs "modules/MASSFS.irx"
