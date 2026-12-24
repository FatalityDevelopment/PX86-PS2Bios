/*******************************************************************************
 Starter - gets SoundChip.irx running from memory

 The LOADFILE of the console's ROM only loads modules from files, but MODLOAD below it can
 also load one from memory. Sound.cds copies this next to the module and enters it as the
 function of the LOADFILE service. The next request, whatever it is, comes here once: this
 enters the old function again, loads and starts the module, and passes the request on.

 It runs wherever it was copied to, so it only branches and has no addresses of its own.
 ******************************************************************************/

define Start.Service        $00             // the service, on the IOP
define Start.Function       $04             // its function
define Start.Module         $08             // where the file SoundChip.irx is
define Start.Id             $0c             // the number that the module gets, or below 0

define Library.Name         $0c             // table of a library: name, then its functions
define Library.StartModule  $34             // number 8 of modload
define Library.LoadBuffer   $3c             // number 10


address $00000000

Starter.data:                               // filled in by Sound.cds
    hexcode 0
    hexcode 0
    hexcode 0
    hexcode -1


Starter:                                    // function, request, size
    addiu sp, sp, -$38
    sw ra, $34(sp)
    sw s0, $30(sp)
    sw s1, $2c(sp)
    sw a0, $28(sp)
    sw a1, $24(sp)
    sw a2, $20(sp)
    hexcode $04110001                       // bal to the line after the next: ra = here
    nop

    addiu s0, ra, -$34                      // s0 = Starter.data
    lw t0, :Start.Service(s0)
    lw t1, :Start.Function(s0)
    sw t1, $4(t0)


//------------------------------------------------------------------------------
// Looks for the table of modload by its name. The modules that use modload have the name
// too, but not a function near it.
//------------------------------------------------------------------------------
    addiu s1, zero, $400
    lui t4, $0008                           // it is one of the first modules in memory
    setreg t2, $6c646f6d                    // "modload"
    setreg t3, $0064616f

    Starter.look:
        lw t5, :Library.Name(s1)
        bne t5, t2, :Starter.next
        lw t5, $10(s1)

        bne t5, t3, :Starter.next
        lw t5, :Library.LoadBuffer(s1)

        subu t5, t5, s1
        addiu t5, t5, $4000
        srl t5, t5, 15
        beq t5, zero, :Starter.load
        nop

    Starter.next:
        addiu s1, s1, 4
        bne s1, t4, :Starter.look
        nop

    beq zero, zero, :Starter.end
    nop


Starter.load:
    lw t5, :Library.LoadBuffer(s1)
    lw a0, :Start.Module(s0)
    jalr t5
    nop

    bltz v0, :Starter.end
    sw v0, :Start.Id(s0)

    addu a0, v0, zero
    sw zero, $18(sp)
    addiu a1, sp, $18                       // no name, no arguments
    addu a2, zero, zero
    addu a3, zero, zero
    addiu t0, sp, $1c
    sw t0, $10(sp)
    lw t5, :Library.StartModule(s1)
    jalr t5
    nop


Starter.end:
    lw t5, :Start.Function(s0)
    lw a0, $28(sp)
    lw a1, $24(sp)
    lw a2, $20(sp)
    lw s1, $2c(sp)
    lw s0, $30(sp)
    lw ra, $34(sp)
    jr t5
    addiu sp, sp, $38
