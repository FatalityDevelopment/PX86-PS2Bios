/*
 IOP kernel - DMA registers (library dmacman) and the card services (library secrman)
*/
/* a0 = channel 0 to 12: register block in v1. Only changes t8. */
DmaPlace:
sll v1, a0, 4
lui t8, $bf80
addu v1, v1, t8
sltiu t8, a0, 7
bne t8, zero, :DmaPlace.low
nop
jr ra
addiu v1, v1, $1490              // channel 7 is at $1500
DmaPlace.low:
jr ra
addiu v1, v1, $1080

fnc DmaSetMadr(EE a0, EE a1)
{
jal :DmaPlace
nop
sw a1, $0(v1)
}
fnc DmaGetMadr(EE a0)
{
jal :DmaPlace
nop
lw v0, $0(v1)
}
fnc DmaSetBcr(EE a0, EE a1)
{
jal :DmaPlace
nop
sw a1, $4(v1)
}
fnc DmaGetBcr(EE a0)
{
jal :DmaPlace
nop
lw v0, $4(v1)
}
fnc DmaSetChcr(EE a0, EE a1)
{
jal :DmaPlace
nop
sw a1, $8(v1)
}
fnc DmaGetChcr(EE a0)
{
jal :DmaPlace
nop
lw v0, $8(v1)
}
fnc DmaSetTadr(EE a0, EE a1)
{
jal :DmaPlace
nop
sw a1, $c(v1)
}
fnc DmaGetTadr(EE a0)
{
jal :DmaPlace
nop
lw v0, $c(v1)
}

/* DmaRequest(channel, address, words a block, blocks, direction): direction 1 = from memory */
fnc DmaRequest(EE a0, EE a1, EE a2, EE a3)
{
jal :DmaPlace
nop
lw t0, $28(sp)                   // the fifth argument is on the caller's stack
sw a1, $0(v1)
andi a2, a2, $ffff
sll a3, a3, 16
or a3, a3, a2
sw a3, $4(v1)
andi t0, t0, 1
ori t0, t0, $200
sw t0, $8(v1)
return 1
}
fnc DmaStart(EE a0)
{
jal :DmaPlace
nop
lw t0, $8(v1)
lui t1, $0100
or t0, t0, t1
sw t0, $8(v1)
}

/* Priority registers: 4 bits a channel, the top one switches it on. v1 = register, t9 = shift */
DmaControl:
lui v1, $bf80
sltiu t8, a0, 7
bne t8, zero, :DmaControl.low
sll t9, a0, 2
ori v1, v1, $1570
jr ra
addiu t9, t9, -28
DmaControl.low:
jr ra
ori v1, v1, $10f0

fnc DmaPriority(EE a0, EE a1)
{
jal :DmaControl
nop
andi a1, a1, 7
sllv a1, a1, t9
addiu t0, zero, 7
sllv t0, t0, t9
nor t0, t0, zero
lw t1, $0(v1)
and t1, t1, t0
or t1, t1, a1
sw t1, $0(v1)
}
fnc DmaEnable(EE a0)
{
jal :DmaControl
nop
addiu t0, zero, 8
sllv t0, t0, t9
lw t1, $0(v1)
or t1, t1, t0
sw t1, $0(v1)
}
fnc DmaDisable(EE a0)
{
jal :DmaControl
nop
addiu t0, zero, 8
sllv t0, t0, t9
nor t0, t0, zero
lw t1, $0(v1)
and t1, t1, t0
sw t1, $0(v1)
}
fnc DmaSetDpcr(EE a0)
{
lui t0, $bf80
sw a0, $10f0(t0)
}
fnc DmaGetDpcr(void)
{
lui t0, $bf80
lw v0, $10f0(t0)
}
fnc DmaSetDpcr2(EE a0)
{
lui t0, $bf80
sw a0, $1570(t0)
}
fnc DmaGetDpcr2(void)
{
lui t0, $bf80
lw v0, $1570(t0)
}
fnc DmaSetDpcr3(EE a0)
{
lui t0, $bf80
sw a0, $15f0(t0)
}
fnc DmaGetDpcr3(void)
{
lui t0, $bf80
lw v0, $15f0(t0)
}
fnc DmaSetDicr(EE a0)
{
lui t0, $bf80
sw a0, $10f4(t0)
}
fnc DmaGetDicr(void)
{
lui t0, $bf80
lw v0, $10f4(t0)
}
fnc DmaSetDicr2(EE a0)
{
lui t0, $bf80
sw a0, $1574(t0)
}
fnc DmaGetDicr2(void)
{
lui t0, $bf80
lw v0, $1574(t0)
}

/* Memory cards: they are always accepted, without the card's authentication exchange */
fnc SetMcCommand(EE a0)
{
sw a0, :V.McCommand(zero)
}
fnc SetMcDevice(EE a0)
{
sw a0, :V.McDevice(zero)
}
fnc AuthCard(void)
{
return 1
}
