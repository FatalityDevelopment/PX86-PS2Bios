/*******************************************************************************
 EE kernel - system call table. Numbers without a function do nothing and return 0:
   $05 $08          ways back from handlers in user mode; ours run in the kernel
   $27 $28 $50-$54  thread dispatch switch, event flags, xlaunch: no console has them
   $60-$62 $64 $68  caches: PX86 has none
   $7d $7e          PSMode, MachineType: 0 is a retail console
   $85-$87          memory modes and ExecPSX: only the PSX (DESR) has them
   the rest         reserved
 Numbers follow the PS2's system call interface; programs may replace any entry.
 ******************************************************************************/


//==============================================================================
// Setup
//==============================================================================

fnc InitSyscalls(void)
{
    setreg t0, :SyscallTable
    setreg t1, $80011000
    addiu t2, zero, 256

    InitSyscalls.next:
        lw t3, $0(t0)
        sw t3, $0(t1)
        addiu t0, t0, 4
        addiu t2, t2, -1
        bne t2, zero, :InitSyscalls.next
        addiu t1, t1, 4

    setreg t0, :RunAlarms
    lui t1, $8001
    sw t0, :K.AlarmHandler(t1)
}


//==============================================================================
// Table
//==============================================================================

SyscallTable:
    hexcode :ReturnZero                     // $00
    hexcode :ResetEE                        // $01
    hexcode :SetGsCrt                       // $02
    hexcode :ReturnZero                     // $03
    hexcode :Exit                           // $04
    hexcode :ReturnZero                     // $05
    hexcode :LoadExecPS2                    // $06
    hexcode :ExecPS2                        // $07
    hexcode :ReturnZero                     // $08
    hexcode :ReturnZero                     // $09
    hexcode :AddSbusHandler                 // $0a
    hexcode :RemoveSbusHandler              // $0b
    hexcode :InterruptIop                   // $0c
    hexcode :SetTlbHandler                  // $0d
    hexcode :SetCommonHandler               // $0e
    hexcode :SetLineHandler                 // $0f

    hexcode :AddIntcHandler                 // $10
    hexcode :RemoveIntcHandler              // $11
    hexcode :AddDmacHandler                 // $12
    hexcode :RemoveDmacHandler              // $13
    hexcode :EnableIntc                     // $14
    hexcode :DisableIntc                    // $15
    hexcode :EnableDmac                     // $16
    hexcode :DisableDmac                    // $17
    hexcode :SetAlarm                       // $18
    hexcode :ReleaseAlarm                   // $19
    hexcode :EnableIntc                     // $1a
    hexcode :DisableIntc                    // $1b
    hexcode :EnableDmac                     // $1c
    hexcode :DisableDmac                    // $1d
    hexcode :SetAlarm                       // $1e
    hexcode :ReleaseAlarm                   // $1f

    hexcode :CreateThread                   // $20
    hexcode :DeleteThread                   // $21
    hexcode :StartThread                    // $22
    hexcode :ExitThread                     // $23
    hexcode :ExitDeleteThread               // $24
    hexcode :TerminateThread                // $25
    hexcode :TerminateThread                // $26
    hexcode :ReturnZero                     // $27
    hexcode :ReturnZero                     // $28
    hexcode :ChangeThreadPriority           // $29
    hexcode :ChangeThreadPriority           // $2a
    hexcode :RotateThreadReadyQueue         // $2b
    hexcode :RotateThreadReadyQueue         // $2c
    hexcode :ReleaseWaitThread              // $2d
    hexcode :ReleaseWaitThread              // $2e
    hexcode :GetThreadId                    // $2f

    hexcode :ReferThreadStatus              // $30
    hexcode :ReferThreadStatus              // $31
    hexcode :SleepThread                    // $32
    hexcode :WakeupThread                   // $33
    hexcode :WakeupThread                   // $34
    hexcode :CancelWakeupThread             // $35
    hexcode :CancelWakeupThread             // $36
    hexcode :SuspendThread                  // $37
    hexcode :SuspendThread                  // $38
    hexcode :ResumeThread                   // $39
    hexcode :ResumeThread                   // $3a
    hexcode :ReturnZero                     // $3b
    hexcode :SetupThread                    // $3c
    hexcode :SetupHeap                      // $3d
    hexcode :EndOfHeap                      // $3e
    hexcode :ReturnZero                     // $3f

    hexcode :CreateSema                     // $40
    hexcode :DeleteSema                     // $41
    hexcode :SignalSema                     // $42
    hexcode :SignalSema                     // $43
    hexcode :WaitSema                       // $44
    hexcode :PollSema                       // $45
    hexcode :PollSema                       // $46
    hexcode :ReferSemaStatus                // $47
    hexcode :ReferSemaStatus                // $48
    hexcode :DeleteSema                     // $49
    hexcode :SetOsdConfig                   // $4a
    hexcode :GetOsdConfig                   // $4b
    hexcode :GetGsHParam                    // $4c
    hexcode :GetGsVParam                    // $4d
    hexcode :SetGsHParam                    // $4e
    hexcode :SetGsVParam                    // $4f

    hexcode :ReturnZero                     // $50
    hexcode :ReturnZero                     // $51
    hexcode :ReturnZero                     // $52
    hexcode :ReturnZero                     // $53
    hexcode :ReturnZero                     // $54
    hexcode :PutTlbEntry                    // $55
    hexcode :SetTlbEntry                    // $56
    hexcode :GetTlbEntry                    // $57
    hexcode :ProbeTlbEntry                  // $58
    hexcode :ExpandScratchPad               // $59
    hexcode :CopyBytes                      // $5a
    hexcode :GetSyscall                     // $5b
    hexcode :EnableHandler                  // $5c
    hexcode :DisableHandler                 // $5d
    hexcode :EnableHandler                  // $5e
    hexcode :DisableHandler                 // $5f

    hexcode :ReturnZero                     // $60
    hexcode :ReturnZero                     // $61
    hexcode :ReturnZero                     // $62
    hexcode :GetCop0                        // $63
    hexcode :ReturnZero                     // $64
    hexcode :ReturnZero                     // $65
    hexcode :CpuConfig                      // $66
    hexcode :GetCop0                        // $67
    hexcode :ReturnZero                     // $68
    hexcode :ReturnZero                     // $69
    hexcode :CpuConfig                      // $6a
    hexcode :SifStopDma                     // $6b
    hexcode :SetTimerHandler                // $6c
    hexcode :SetTimer                       // $6d
    hexcode :SetOsdConfig2                  // $6e
    hexcode :GetOsdConfig2                  // $6f

    hexcode :GsGetImr                       // $70
    hexcode :GsPutImr                       // $71
    hexcode :SetPgifHandler                 // $72
    hexcode :SetVSyncFlag                   // $73
    hexcode :SetSyscall                     // $74
    hexcode :PrintFormatted                 // $75
    hexcode :SifDmaStat                     // $76
    hexcode :SifSetDma                      // $77
    hexcode :SifSetDChain                   // $78
    hexcode :SifSetReg                      // $79
    hexcode :SifGetReg                      // $7a
    hexcode :ExecOsd                        // $7b
    hexcode :Deci2Call                      // $7c
    hexcode :ReturnZero                     // $7d
    hexcode :ReturnZero                     // $7e
    hexcode :GetMemorySize                  // $7f

    hexcode :GetGsOffset                    // $80
    hexcode :ReturnZero                     // $81
    hexcode :InitTlb                        // $82
    hexcode :FindAddress                    // $83
    hexcode :ReturnZero                     // $84
    hexcode :ReturnZero                     // $85
    hexcode :ReturnZero                     // $86
    hexcode :ReturnZero                     // $87
    hexcode :ReturnZero                     // $88
    hexcode :ReturnZero                     // $89
    hexcode :ReturnZero                     // $8a
    hexcode :ReturnZero                     // $8b
    hexcode :ReturnZero                     // $8c
    hexcode :ReturnZero                     // $8d
    hexcode :ReturnZero                     // $8e
    hexcode :ReturnZero                     // $8f

    hexcode :ReturnZero                     // $90
    hexcode :ReturnZero                     // $91
    hexcode :ReturnZero                     // $92
    hexcode :ReturnZero                     // $93
    hexcode :ReturnZero                     // $94
    hexcode :ReturnZero                     // $95
    hexcode :ReturnZero                     // $96
    hexcode :ReturnZero                     // $97
    hexcode :ReturnZero                     // $98
    hexcode :ReturnZero                     // $99
    hexcode :ReturnZero                     // $9a
    hexcode :ReturnZero                     // $9b
    hexcode :ReturnZero                     // $9c
    hexcode :ReturnZero                     // $9d
    hexcode :ReturnZero                     // $9e
    hexcode :ReturnZero                     // $9f

    hexcode :ReturnZero                     // $a0
    hexcode :ReturnZero                     // $a1
    hexcode :ReturnZero                     // $a2
    hexcode :ReturnZero                     // $a3
    hexcode :ReturnZero                     // $a4
    hexcode :ReturnZero                     // $a5
    hexcode :ReturnZero                     // $a6
    hexcode :ReturnZero                     // $a7
    hexcode :ReturnZero                     // $a8
    hexcode :ReturnZero                     // $a9
    hexcode :ReturnZero                     // $aa
    hexcode :ReturnZero                     // $ab
    hexcode :ReturnZero                     // $ac
    hexcode :ReturnZero                     // $ad
    hexcode :ReturnZero                     // $ae
    hexcode :ReturnZero                     // $af

    hexcode :ReturnZero                     // $b0
    hexcode :ReturnZero                     // $b1
    hexcode :ReturnZero                     // $b2
    hexcode :ReturnZero                     // $b3
    hexcode :ReturnZero                     // $b4
    hexcode :ReturnZero                     // $b5
    hexcode :ReturnZero                     // $b6
    hexcode :ReturnZero                     // $b7
    hexcode :ReturnZero                     // $b8
    hexcode :ReturnZero                     // $b9
    hexcode :ReturnZero                     // $ba
    hexcode :ReturnZero                     // $bb
    hexcode :ReturnZero                     // $bc
    hexcode :ReturnZero                     // $bd
    hexcode :ReturnZero                     // $be
    hexcode :ReturnZero                     // $bf

    hexcode :ReturnZero                     // $c0
    hexcode :ReturnZero                     // $c1
    hexcode :ReturnZero                     // $c2
    hexcode :ReturnZero                     // $c3
    hexcode :ReturnZero                     // $c4
    hexcode :ReturnZero                     // $c5
    hexcode :ReturnZero                     // $c6
    hexcode :ReturnZero                     // $c7
    hexcode :ReturnZero                     // $c8
    hexcode :ReturnZero                     // $c9
    hexcode :ReturnZero                     // $ca
    hexcode :ReturnZero                     // $cb
    hexcode :ReturnZero                     // $cc
    hexcode :ReturnZero                     // $cd
    hexcode :ReturnZero                     // $ce
    hexcode :ReturnZero                     // $cf

    hexcode :ReturnZero                     // $d0
    hexcode :ReturnZero                     // $d1
    hexcode :ReturnZero                     // $d2
    hexcode :ReturnZero                     // $d3
    hexcode :ReturnZero                     // $d4
    hexcode :ReturnZero                     // $d5
    hexcode :ReturnZero                     // $d6
    hexcode :ReturnZero                     // $d7
    hexcode :ReturnZero                     // $d8
    hexcode :ReturnZero                     // $d9
    hexcode :ReturnZero                     // $da
    hexcode :ReturnZero                     // $db
    hexcode :ReturnZero                     // $dc
    hexcode :ReturnZero                     // $dd
    hexcode :ReturnZero                     // $de
    hexcode :ReturnZero                     // $df

    hexcode :ReturnZero                     // $e0
    hexcode :ReturnZero                     // $e1
    hexcode :ReturnZero                     // $e2
    hexcode :ReturnZero                     // $e3
    hexcode :ReturnZero                     // $e4
    hexcode :ReturnZero                     // $e5
    hexcode :ReturnZero                     // $e6
    hexcode :ReturnZero                     // $e7
    hexcode :ReturnZero                     // $e8
    hexcode :ReturnZero                     // $e9
    hexcode :ReturnZero                     // $ea
    hexcode :ReturnZero                     // $eb
    hexcode :ReturnZero                     // $ec
    hexcode :ReturnZero                     // $ed
    hexcode :ReturnZero                     // $ee
    hexcode :ReturnZero                     // $ef

    hexcode :ReturnZero                     // $f0
    hexcode :ReturnZero                     // $f1
    hexcode :ReturnZero                     // $f2
    hexcode :ReturnZero                     // $f3
    hexcode :ReturnZero                     // $f4
    hexcode :ReturnZero                     // $f5
    hexcode :ReturnZero                     // $f6
    hexcode :ReturnZero                     // $f7
    hexcode :ReturnZero                     // $f8
    hexcode :ReturnZero                     // $f9
    hexcode :ReturnZero                     // $fa
    hexcode :ReturnZero                     // $fb
    hexcode :SetAlarm                       // $fc
    hexcode :SetAlarm                       // $fd
    hexcode :ReleaseAlarm                   // $fe
    hexcode :ReleaseAlarm                   // $ff
