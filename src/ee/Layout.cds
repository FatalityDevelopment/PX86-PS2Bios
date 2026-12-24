/*
 EE kernel - memory layout and structures

 $80000000  vectors, code and constants (EeKernel.bin, under 64 KB)
 $80010000  variables      (K.* offsets, reached through lui rX, $8001)
 $80014000  semaphores     256 of $40
 $80018000  SIF DMA chains 256 of $40
 $8001c000  scratch thread: takes the registers of a program that is replaced
 $80020000  threads        256 of $300; each starts with its saved registers
 $80050000  interrupt stack, down from $80060000
 $80060000  system call stack, down from $80070000
 $80074000  free: programs install their own kernel extensions here
 Structure fields are labels, used as :Field(register).
*/

// Saved registers (Ctx) and thread. Register n is at n * 16.
address $200
Ctx.Hi:
address $210
Ctx.Lo:
address $220
Ctx.Fpr:
address $2a0
Ctx.Fcr31:
address $2a4
Ctx.Acc:
address $2a8
Ctx.Sa:
address $2ac
Ctx.Epc:
address $2b0
Ctx.Status:
address $2b4
Th.State:
address $2b8
Th.Next:
address $2bc
Th.Prev:
address $2c0
Th.Func:
address $2c4
Th.Stack:
address $2c8
Th.StackSize:
address $2cc
Th.Gp:
address $2d0
Th.InitPriority:
address $2d4
Th.Priority:
address $2d8
Th.WaitType:
address $2dc
Th.WaitId:
address $2e0
Th.Wakeups:
address $2e4
Th.Attr:
address $2e8
Th.Option:
address $2ec
Th.Id:

// Semaphore. The first six words are what ReferSemaStatus returns.
address $00
Sema.Count:
address $04
Sema.Max:
address $08
Sema.Init:
address $0c
Sema.Waiting:
address $10
Sema.Attr:
address $14
Sema.Option:
address $18
Sema.Queue:
address $20
Sema.Used:

// Interrupt handler
address $00
Hnd.Next:
address $04
Hnd.Func:
address $08
Hnd.Arg:
address $0c
Hnd.Gp:
address $10
Hnd.Enabled:
address $14
Hnd.Used:

// Alarm
address $00
Alarm.Used:
address $04
Alarm.Func:
address $08
Alarm.Arg:
address $0c
Alarm.Gp:
address $10
Alarm.Start:
address $14
Alarm.Time:

// Kernel variables, offsets from $80010000
address $000
K.Current:
address $004
K.Nest:
address $008
K.Resched:
address $00c
K.RootFunc:
address $010
K.HeapEnd:
address $014
K.StackBase:
address $018
K.VsyncFlag:
address $01c
K.VsyncCsr:
address $020
K.GsImr:
address $028
K.OsdConfig:
address $02c
K.TimerHandler:
address $030
K.OsdConfig2:
address $0c0
K.Ready:
address $100
K.Queues:
address $600
K.IntcHeads:
address $640
K.DmacHeads:
address $680
K.SifRegs:
address $700
K.ExceptionHandlers:
address $740
K.SifHead:
address $744
K.SifTail:
address $748
K.SifSeq:
address $74c
K.SifDone:
address $750
K.SifEntry:
address $780
K.SifRequests:
address $900
K.Args:
address $1000
K.Syscalls:
address $1400
K.Handlers:
address $2800
K.Alarms:
