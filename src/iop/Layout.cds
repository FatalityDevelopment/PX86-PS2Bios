/*******************************************************************************
 IOP kernel - memory layout and structures

 $0000  exception vectors, code and constants (IopKernel.bin, under $5000)
 $0800  tables that programs on the EE look for, see Kernel.cds
 $0940  V.Core to V.ModuleIndex, also read by programs on the EE
 $5000  variables          (V.* are addresses: lw t0, :V.Nest(zero))
 $5800  memory block nodes 576 of $10
 $8000  interrupt stack, down from $9000
 $9000  boot stack, down from $a000
 $a000  free memory
 ******************************************************************************/

define V.Nest               $5000
define V.NewContext         $5004
define V.Preempt            $5008
define V.MemFirst           $500c
define V.MemSpare           $5010
define V.Booting            $5014
define V.CallbackCount      $5018
define V.VblankEvent        $501c
define V.Core               $0940           // the structure GetLoadcoreInternalData returns
define V.Pending            $0948           // import tables whose library is not there yet
define V.ModuleList         $0950
define V.ModuleCount        $0954
define V.ModuleIndex        $0958
define V.EeSettings         $5020           // two words for the EE kernel, which reads them here (src/ee/Loader.cds)
define V.DefaultHandler     $503c
define V.Exceptions         $5040           // first handler of each of the 16 causes
define V.BootModes          $5080
define V.BootModeNext       $50c0
define V.McCommand          $50c4
define V.McDevice           $50c8
define V.CdResult           $50d0           // 16 bytes
define V.Settings           $50e0           // 16 bytes
define V.CdStatus           $50f0           // 16 bytes
define V.Callbacks          $5100
define V.Irq                $5200
define V.Vblank             $5400
define V.BootData           $5500
define V.File               $5600
define V.Name               $5640
define V.Disc               $5650           // work memory of Disc.cds
define V.SectorSize         $5654
define V.List               $5658           // the list of modules a restart command names, or 0
define V.ListSize           $565c
define V.Command            $5680           // restart command, 80 bytes
define V.HighHalves         $5700           // up to 64, while a module is relocated


//------------------------------------------------------------------------------
// Memory block
//------------------------------------------------------------------------------
define Mem.Next             $0
define Mem.Address          $4
define Mem.Size             $8
define Mem.Used             $c


//------------------------------------------------------------------------------
// Loaded module, $30 bytes in front of its code
//------------------------------------------------------------------------------
define Mod.Next             $00
define Mod.Name             $04
define Mod.Version          $08
define Mod.State            $0a             // 3 = it stays; $13 = it stays and can be stopped
define Mod.Id               $0c
define Mod.Entry            $10
define Mod.Gp               $14
define Mod.Text             $18
define Mod.TextSize         $1c
define Mod.DataSize         $20
define Mod.BssSize          $24


//------------------------------------------------------------------------------
// Executable description (ProbeExecutableObject)
//------------------------------------------------------------------------------
define File.Type            $00
define File.Entry           $04
define File.Gp              $08
define File.Text            $0c
define File.TextSize        $10
define File.DataSize        $14
define File.BssSize         $18
define File.MemSize         $1c
define File.Id              $20
