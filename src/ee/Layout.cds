/*******************************************************************************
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
 ******************************************************************************/


//------------------------------------------------------------------------------
// Saved registers (Ctx) and thread. Register n is at n * 16.
//------------------------------------------------------------------------------
define Ctx.Hi               $200
define Ctx.Lo               $210
define Ctx.Fpr              $220
define Ctx.Fcr31            $2a0
define Ctx.Acc              $2a4
define Ctx.Sa               $2a8
define Ctx.Epc              $2ac
define Ctx.Status           $2b0
define Th.State             $2b4
define Th.Next              $2b8
define Th.Prev              $2bc
define Th.Func              $2c0
define Th.Stack             $2c4
define Th.StackSize         $2c8
define Th.Gp                $2cc
define Th.InitPriority      $2d0
define Th.Priority          $2d4
define Th.WaitType          $2d8
define Th.WaitId            $2dc
define Th.Wakeups           $2e0
define Th.Attr              $2e4
define Th.Option            $2e8
define Th.Id                $2ec


//------------------------------------------------------------------------------
// Semaphore. The first six words are what ReferSemaStatus returns.
//------------------------------------------------------------------------------
define Sema.Count           $00
define Sema.Max             $04
define Sema.Init            $08
define Sema.Waiting         $0c
define Sema.Attr            $10
define Sema.Option          $14
define Sema.Queue           $18
define Sema.Used            $20


//------------------------------------------------------------------------------
// Interrupt handler
//------------------------------------------------------------------------------
define Hnd.Next             $00
define Hnd.Func             $04
define Hnd.Arg              $08
define Hnd.Gp               $0c
define Hnd.Enabled          $10
define Hnd.Used             $14


//------------------------------------------------------------------------------
// Alarm
//------------------------------------------------------------------------------
define Alarm.Used           $00
define Alarm.Func           $04
define Alarm.Arg            $08
define Alarm.Gp             $0c
define Alarm.Start          $10
define Alarm.Time           $14


//------------------------------------------------------------------------------
// Kernel variables, offsets from $80010000
//------------------------------------------------------------------------------
define K.Current            $000
define K.Nest               $004
define K.Resched            $008
define K.RootFunc           $00c
define K.HeapEnd            $010
define K.StackBase          $014
define K.VsyncFlag          $018
define K.VsyncCsr           $01c
define K.GsImr              $020
define K.OsdConfig          $028
define K.TimerHandler       $02c
define K.OsdConfig2         $030
define K.AlarmHandler       $034            // timer 3; SetSyscall reaches it as number Syscall.Alarms
define K.Ready              $0c0
define K.Queues             $100
define K.IntcHeads          $600
define K.DmacHeads          $640
define K.SifRegs            $680
define K.ExceptionHandlers  $700
define K.SifHead            $740
define K.SifTail            $744
define K.SifSeq             $748
define K.SifDone            $74c
define K.SifEntry           $750
define K.SifRequests        $780
define K.Args               $900
define K.LineMask           $a80            // K.LineMask to K.PrintArgs is cleared for a new program
define K.LineHandlers       $a84            // 8 interrupt lines
define K.PgifHandler        $aa4
define K.GsVParam           $aa8
define K.GsHParam           $ab0
define K.SbusHandlers       $ac0
define K.PrintArgs          $b40
define K.Syscalls           $1000
define K.Handlers           $1400
define K.Alarms             $2800
