/*
 IOP kernel - memory layout and structures

 $0000  exception vectors, code and constants (IopKernel.bin, under $5000)
 $5000  variables          (V.* are addresses: lw t0, :V.Nest(zero))
 $5800  memory block nodes 576 of $10
 $8000  interrupt stack, down from $9000
 $9000  boot stack, down from $a000
 $a000  free memory
*/
address $5000
V.Nest:
address $5004
V.NewContext:
address $5008
V.Preempt:
address $500c
V.MemFirst:
address $5010
V.MemSpare:
address $5014
V.Booting:
address $5018
V.CallbackCount:
address $501c
V.VblankEvent:
address $5020
V.Core:                          // the structure GetLoadcoreInternalData returns
address $5028
V.Pending:                       // import tables whose library is not there yet
address $5030
V.ModuleList:
address $5034
V.ModuleCount:
address $5038
V.ModuleIndex:
address $5080
V.BootModes:
address $50c0
V.BootModeNext:
address $50c4
V.McCommand:
address $50c8
V.McDevice:
address $5100
V.Callbacks:
address $5200
V.Irq:
address $5400
V.Vblank:
address $5500
V.BootData:
address $5600
V.File:
address $5640
V.Name:

address $5700
V.HighHalves:                    // up to 64, while a module is relocated

// Memory block
address $0
Mem.Next:
address $4
Mem.Address:
address $8
Mem.Size:
address $c
Mem.Used:

// Loaded module, $30 bytes in front of its code
address $00
Mod.Next:
address $04
Mod.Name:
address $08
Mod.Version:
address $0c
Mod.Id:
address $10
Mod.Entry:
address $14
Mod.Gp:
address $18
Mod.Text:
address $1c
Mod.TextSize:
address $20
Mod.DataSize:
address $24
Mod.BssSize:

// Executable description (ProbeExecutableObject)
address $00
File.Type:
address $04
File.Entry:
address $08
File.Gp:
address $0c
File.Text:
address $10
File.TextSize:
address $14
File.DataSize:
address $18
File.BssSize:
address $1c
File.MemSize:
address $20
File.Id:
