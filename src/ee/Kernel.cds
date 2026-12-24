/*
 EE kernel - vectors, context switching and startup
*/
address $80000000                // TLB refill
j :Exception
nop
address $80000080                // performance counter
j :Exception
nop
address $80000100                // debug
j :Exception
nop
address $80000180                // everything else, system calls included
j :Exception
nop
address $80000200                // interrupts
j :Interrupt
nop

address $80000400
KernelStart:
setreg t0, $80010000             // clear variables, tables and stacks
setreg t1, $80074000
KernelStart.clear:
sq zero, $0(t0)
addiu t0, t0, $10
bne t0, t1, :KernelStart.clear
nop
setreg sp, $80070000
setreg t0, $70020c00             // coprocessors usable, user EI/DI allowed, INTC and DMAC lines on
mtc0 t0, status
sync.p
setreg t0, $00073003
mtc0 t0, config
sync.p
call InitTlb()
call InitSyscalls()
call InitHardware()
call InitThreads()
lui t0, $8001
lw k0, :K.Current(t0)
j :RestoreContext
nop

/* ---- interrupts ---- */
Interrupt:
lui k1, $8001
lw k0, :K.Nest(k1)
bne k0, zero, :Interrupt.nested
nop
lw k0, :K.Current(k1)            // first level: registers go to the running thread
sq ra, $1f0(k0)
jal :SaveContext
nop
setreg sp, $80060000
beq zero, zero, :Interrupt.saved
nop
Interrupt.nested:                // a handler enabled interrupts: registers go on the stack
addiu k0, sp, -$2c0
srl k0, k0, 4
sll k0, k0, 4
sq ra, $1f0(k0)
jal :SaveContext
nop
daddu sp, k0, zero
Interrupt.saved:
addiu sp, sp, -$40
daddu s0, k0, zero
lui s1, $8001
lw t0, :K.Nest(s1)
addiu t0, t0, 1
sw t0, :K.Nest(s1)
setreg t1, $fffeffe0             // kernel mode, exceptions allowed again, interrupts still off
mfc0 t0, status
and t0, t0, t1
ori t0, t0, 1
mtc0 t0, status
sync.p
call DispatchInterrupts()
di
sync.p
mfc0 t0, status
ori t0, t0, 2
mtc0 t0, status
sync.p
lw t0, :K.Nest(s1)
addiu t0, t0, -1
sw t0, :K.Nest(s1)
if (t0 == zero)
{
lw t1, :K.Resched(s1)
if (t1 <> zero)
{
call Reschedule()
}
lw s0, :K.Current(s1)
}
daddu k0, s0, zero
j :RestoreContext
nop

/* ---- system calls: v1 = number (negative from interrupt handlers), result in v0 ---- */
Exception:
mfc0 k0, cause
andi k0, k0, $7c
addiu k1, zero, $20
bne k0, k1, :Fault
nop
setreg k0, $80070000
sq sp, -$10(k0)
sq ra, -$20(k0)
mfc0 k1, epc
addiu k1, k1, 4
sw k1, -$30(k0)
addiu sp, k0, -$60
sll v1, v1, 0
bgez v1, :Exception.positive
nop
subu v1, zero, v1
Exception.positive:
sltiu k1, v1, $100
beq k1, zero, :Exception.done
nop
lui k1, $8001
sll v1, v1, 2
addu k1, k1, v1
lw k1, :K.Syscalls(k1)
jalr k1
nop
Exception.done:
lw k1, $30(sp)
mtc0 k1, epc
sync.p
lui k1, $8001
lw k0, :K.Resched(k1)
beq k0, zero, :Exception.return
nop
lw k0, :K.Nest(k1)
beq k0, zero, :Exception.switch
nop
Exception.return:
lq ra, $40(sp)
lq sp, $50(sp)
eret
nop
Exception.switch:
lw k0, :K.Current(k1)
lq ra, $40(sp)
sq ra, $1f0(k0)
lq sp, $50(sp)
jal :SaveContext
nop
setreg sp, $80070000
call Reschedule()
lui k1, $8001
lw k0, :K.Current(k1)
j :RestoreContext
nop

/* ---- any other exception: a handler the program installed, or stop with a report ---- */
Fault:                           // k0 = cause code * 4
lui k1, $8001
addu k1, k1, k0
lw k1, :K.ExceptionHandlers(k1)
beq k1, zero, :Fault.report
nop
jr k1
nop
Fault.report:
setreg k0, $8001c000
sq ra, $1f0(k0)
jal :SaveContext
nop
daddu s0, k0, zero
setreg sp, $80070000
call Print(:Text.Fault)
mfc0 a0, cause
call PrintHex(a0)
call Print(:Text.At)
lw a0, :Ctx.Epc(s0)
call PrintHex(a0)
call Print(:Text.Address)
mfc0 a0, badvaddr
call PrintHex(a0)
call Print(:Text.Newline)
setreg t0, $b20000e0             // red screen
setreg t1, $ff
sd t1, $0(t0)
Fault.halt:
beq zero, zero, :Fault.halt
nop
string Text.Fault "EE kernel: exception, cause "
string Text.At " at "
string Text.Address " address "
string Text.Newline "\n"

/* k0 = Ctx; ra is already saved. Keeps k0 and s registers. */
SaveContext:
sq at, $10(k0)
sq v0, $20(k0)
sq v1, $30(k0)
sq a0, $40(k0)
sq a1, $50(k0)
sq a2, $60(k0)
sq a3, $70(k0)
sq t0, $80(k0)
sq t1, $90(k0)
sq t2, $a0(k0)
sq t3, $b0(k0)
sq t4, $c0(k0)
sq t5, $d0(k0)
sq t6, $e0(k0)
sq t7, $f0(k0)
sq s0, $100(k0)
sq s1, $110(k0)
sq s2, $120(k0)
sq s3, $130(k0)
sq s4, $140(k0)
sq s5, $150(k0)
sq s6, $160(k0)
sq s7, $170(k0)
sq t8, $180(k0)
sq t9, $190(k0)
sq gp, $1c0(k0)
sq sp, $1d0(k0)
sq fp, $1e0(k0)
pmfhi t0
pmflo t1
sq t0, :Ctx.Hi(k0)
sq t1, :Ctx.Lo(k0)
mfsa t0
mfc0 t1, epc
mfc0 t2, status
cfc1 t3, 31
sw t0, :Ctx.Sa(k0)
sw t1, :Ctx.Epc(k0)
sw t2, :Ctx.Status(k0)
sw t3, :Ctx.Fcr31(k0)
swc1 f0, $220(k0)
swc1 f1, $224(k0)
swc1 f2, $228(k0)
swc1 f3, $22c(k0)
swc1 f4, $230(k0)
swc1 f5, $234(k0)
swc1 f6, $238(k0)
swc1 f7, $23c(k0)
swc1 f8, $240(k0)
swc1 f9, $244(k0)
swc1 f10, $248(k0)
swc1 f11, $24c(k0)
swc1 f12, $250(k0)
swc1 f13, $254(k0)
swc1 f14, $258(k0)
swc1 f15, $25c(k0)
swc1 f16, $260(k0)
swc1 f17, $264(k0)
swc1 f18, $268(k0)
swc1 f19, $26c(k0)
swc1 f20, $270(k0)
swc1 f21, $274(k0)
swc1 f22, $278(k0)
swc1 f23, $27c(k0)
swc1 f24, $280(k0)
swc1 f25, $284(k0)
swc1 f26, $288(k0)
swc1 f27, $28c(k0)
swc1 f28, $290(k0)
swc1 f29, $294(k0)
swc1 f30, $298(k0)
swc1 f31, $29c(k0)
mtc1 zero, f0
madd.s f0, f0, f0                // the accumulator can only be read through an addition
swc1 f0, :Ctx.Acc(k0)
jr ra
nop

/* k0 = Ctx. Leaves the exception. */
RestoreContext:
lwc1 f0, :Ctx.Acc(k0)
mtc1 zero, f1
adda.s f0, f1
lw t0, :Ctx.Sa(k0)
lw t1, :Ctx.Epc(k0)
lw t2, :Ctx.Status(k0)
lw t3, :Ctx.Fcr31(k0)
mtsa t0
ori t2, t2, 2                    // stay in the exception until eret
mtc0 t2, status
sync.p
mtc0 t1, epc
ctc1 t3, 31
lq t0, :Ctx.Hi(k0)
lq t1, :Ctx.Lo(k0)
pmthi t0
pmtlo t1
lwc1 f0, $220(k0)
lwc1 f1, $224(k0)
lwc1 f2, $228(k0)
lwc1 f3, $22c(k0)
lwc1 f4, $230(k0)
lwc1 f5, $234(k0)
lwc1 f6, $238(k0)
lwc1 f7, $23c(k0)
lwc1 f8, $240(k0)
lwc1 f9, $244(k0)
lwc1 f10, $248(k0)
lwc1 f11, $24c(k0)
lwc1 f12, $250(k0)
lwc1 f13, $254(k0)
lwc1 f14, $258(k0)
lwc1 f15, $25c(k0)
lwc1 f16, $260(k0)
lwc1 f17, $264(k0)
lwc1 f18, $268(k0)
lwc1 f19, $26c(k0)
lwc1 f20, $270(k0)
lwc1 f21, $274(k0)
lwc1 f22, $278(k0)
lwc1 f23, $27c(k0)
lwc1 f24, $280(k0)
lwc1 f25, $284(k0)
lwc1 f26, $288(k0)
lwc1 f27, $28c(k0)
lwc1 f28, $290(k0)
lwc1 f29, $294(k0)
lwc1 f30, $298(k0)
lwc1 f31, $29c(k0)
lq at, $10(k0)
lq v0, $20(k0)
lq v1, $30(k0)
lq a0, $40(k0)
lq a1, $50(k0)
lq a2, $60(k0)
lq a3, $70(k0)
lq t0, $80(k0)
lq t1, $90(k0)
lq t2, $a0(k0)
lq t3, $b0(k0)
lq t4, $c0(k0)
lq t5, $d0(k0)
lq t6, $e0(k0)
lq t7, $f0(k0)
lq s0, $100(k0)
lq s1, $110(k0)
lq s2, $120(k0)
lq s3, $130(k0)
lq s4, $140(k0)
lq s5, $150(k0)
lq s6, $160(k0)
lq s7, $170(k0)
lq t8, $180(k0)
lq t9, $190(k0)
lq gp, $1c0(k0)
lq sp, $1d0(k0)
lq fp, $1e0(k0)
lq ra, $1f0(k0)
sync.p
eret
nop
