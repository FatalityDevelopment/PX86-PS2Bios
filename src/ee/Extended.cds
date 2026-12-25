/*******************************************************************************
 EE kernel - extended system calls. No console has these: numbers from $100 on are
 ours. The call works as any other, with the number in v1 (negative from a handler).
 Programs cannot replace them with SetSyscall.

   $100  Unpack(blob, info, address)
   $101  UnpackExecPS2(path, argc, argv)
   $102  ExecRom(path, argc, argv)
 ******************************************************************************/


//==============================================================================
// Table
//==============================================================================

define Extended.End         $103            // the first number that is not used

ExtendedTable:
    hexcode :EnterUnpack                    // $100
    hexcode :UnpackExecPS2                  // $101
    hexcode :ExecRom                        // $102, see Loader.cds


//==============================================================================
// Unpack
//==============================================================================

//------------------------------------------------------------------------------
// Unpacks a program or a file that CD3_Compile packed.
//   blob     the packed data, or 0: it follows the info
//   info     what is in it, see below
//   address  0, or where the first section goes instead of its own address
// Returns the program's entry point, the size for a file without one, or -1.
//
// This can take longer than a system call should keep interrupts off. So the call
// itself only sends the caller to UnpackThread, in kernel mode, and that returns to
// the program. It needs 11 KB of the caller's stack. a0 to a2 stay as they are.
//------------------------------------------------------------------------------
define Info.Magic           $00             // "CDZ1"
define Info.Entry           $04             // 0 for a file
define Info.Count           $08             // sections
define Info.Bytes           $0c             // size of the blob
define Info.Sections        $10

define Section.Address      $00
define Section.Packed       $04             // bytes in the blob, padded to 16; as many as Size: not packed
define Section.Size         $08
define Section.Memory       $0c             // size with the zeros after it
define Section.Next         $10

fnc EnterUnpack(void)
{
    lui t0, $8007                           // what the system call saved, see Exception
    lw t1, -$30(t0)                         // where the program goes on
    ld t2, -$10(t0)                         // its stack
    mfc0 t3, status

    addiu t4, t2, -$20
    sw t1, $0(t4)
    sw t3, $4(t4)
    sd t2, $8(t4)
    sd ra, $10(t4)
    ld t5, -$20(t0)                         // its ra
    sd t5, $10(t4)
    sd t4, -$10(t0)

    setreg t1, :UnpackThread
    sw t1, -$30(t0)
    addiu t4, zero, -$19                    // kernel mode
    and t3, t3, t4
    mtc0 t3, status
}


//------------------------------------------------------------------------------
UnpackThread:
    call Unpack(a0, a1, a2)
    di
    mfc0 t0, status
    ori t0, t0, 2                           // as in an exception: eret leaves it
    mtc0 t0, status

    lw t1, $0(sp)
    mtc0 t1, epc
    lw t1, $4(sp)
    mtc0 t1, status
    ld ra, $10(sp)
    ld sp, $8(sp)
    eret


//------------------------------------------------------------------------------
fnc Unpack(EE a0, EE a1, EE a2) \s0,s1,s2,s3,s4,s5      // blob, info, address
{
    s0 = a0
    s1 = a1
    s2 = a2
    lw t0, :Info.Magic(s1)
    if (t0 != $315a4443)
    {
        return -1
    }

    lw s3, :Info.Count(s1)
    lw s5, :Info.Entry(s1)
    addiu s4, s1, :Info.Sections
    if (s0 == zero)
    {
        sll t0, s3, 4
        addu s0, s4, t0
    }

    s1 = 0                                  // bytes unpacked
    while (s3 != zero)
    {
        if (s2 == zero)
        {
            lw s2, :Section.Address(s4)
        }

        lw a1, :Section.Packed(s4)
        lw a3, :Section.Size(s4)
        addu s1, s1, a3
        call UnpackSection(s0, a1, s2, a3)
        if (v0 == zero)
        {
            return -1
        }

        lw t0, :Section.Size(s4)
        lw t1, :Section.Memory(s4)
        addu t2, s2, t0
        addu t1, s2, t1

        Unpack.clear:
            beq t2, t1, :Unpack.cleared
            nop

            sb zero, $0(t2)
            beq zero, zero, :Unpack.clear
            addiu t2, t2, 1

        Unpack.cleared:
            lw t0, :Section.Packed(s4)
            addiu t0, t0, 15
            srl t0, t0, 4
            sll t0, t0, 4
            addu s0, s0, t0
            addiu s4, s4, :Section.Next
            addiu s3, s3, -1
            s2 = 0
    }

    if (s5 != zero)
    {
        return s5
    }

    return s1
}


//==============================================================================
// Starting a packed program
//==============================================================================

//------------------------------------------------------------------------------
// LoadExecPS2 for a file that starts with the info and has the blob behind it, as
// CD3_Compile -pack game.elf -o game.pak writes it. The program gets the path as its
// first argument, then those given here. From the ROM it is unpacked right here;
// any other path goes to the loader, which reads the disc.
//
// ExecPS2 fills in the first thread's saved registers. The way out of this system call
// loads those and ends with eret: the program starts at its entry point in user mode
// with interrupts on, and nothing of the old one is left.
//
// Returns only for a ROM file that is missing or not a packed program: -1, and the
// caller goes on. If the data turns out to be damaged the caller is gone by then, and
// OpSystem starts.
//------------------------------------------------------------------------------
fnc UnpackExecPS2(EE a0, EE a1, EE a2) \s0,s1,s2        // path, argc, argv
{
    s0 = a0
    s1 = a1
    s2 = a2
    lwr t0, $0(a0)
    lwl t0, $3(a0)
    if (t0 != $306d6f72)                    // "rom0"
    {
        call LoadExecPS2(s0, s1, s2)
        return 0
    }

    addiu a0, s0, 5
    call FindRomFile(a0)
    if (v0 == zero)
    {
        return -1
    }

    lw t0, :Info.Magic(v0)
    if (t0 != $315a4443)
    {
        return -1
    }

    lw t0, :Info.Entry(v0)
    if (t0 == zero)
    {
        return -1
    }

    daddu t0, v0, zero
    daddu a0, s0, zero
    s0 = t0
    call ListArgs(a0, s1, s2)
    call KeepArgs(v0)                       // the program may be unpacked over them
    s1 = v0
    call Unpack(0, s0, 0)
    if (v0 == -1)
    {
        call Exit()
        return 0
    }

    daddu a0, v0, zero
    setreg a3, $8001c400
    call ExecPS2(a0, 0, s1, a3)
}


//------------------------------------------------------------------------------
// Copies the arguments listed at $8001c400 to the kernel, where ExecPS2 also puts them,
// and lists the copies instead. Returns how many there was room for.
//------------------------------------------------------------------------------
fnc KeepArgs(EE a0)                                     // argc
{
    setreg a1, $8001c400
    call StoreArgs(a0, a1)
    setreg t0, $80010900
    setreg t1, $8001c400
    lw v0, $0(t0)
    daddu t2, zero, zero

    KeepArgs.next:
        slt t3, t2, v0
        beq t3, zero, :KeepArgs.end
        sll t3, t2, 2

        addu t4, t0, t3
        lw t4, $4(t4)
        addu t4, t4, t0
        addu t3, t1, t3
        addiu t2, t2, 1
        beq zero, zero, :KeepArgs.next
        sw t4, $0(t3)

    KeepArgs.end:
        nop
}
