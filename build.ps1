# Compiles the sources into build\px86_ps2bios.bin with the CodeDesigner3.2a compiler.
param([string]$OpSystem = 'src\opsystem\OpSystem.cds', [string]$Rom = 'px86_ps2bios.bin',
    [string]$Compiler = (Join-Path $PSScriptRoot '..\CodeDesigner3.2a\bin\Release\net10.0\CD3_Compile.exe'))
$ErrorActionPreference = 'Stop'
$src = Join-Path $PSScriptRoot 'src'; $out = Join-Path $PSScriptRoot 'build'
New-Item -ItemType Directory -Force $out | Out-Null
Push-Location $PSScriptRoot   # the resource paths in Reset.cds start here
function Build([string[]]$Options, [string]$Folder, [string[]]$Files) {
    & $Compiler -q @Options @($Files | ForEach-Object { Join-Path "$src\$Folder" "$_.cds" })
    if ($LASTEXITCODE) { Pop-Location; throw "$Folder did not compile" }
}
Build @('-o', "$out\EeKernel.bin", '-base', '0x80000000', '-map', "$out\EeKernel.map") 'ee' @('Layout', 'Kernel', 'Syscalls', 'Thread', 'Semaphore', 'Interrupt', 'Fault', 'Sif', 'System', 'Gs', 'Print', 'Loader')
Build @('-iop', '-o', "$out\IopKernel.bin", '-base', '0', '-map', "$out\IopKernel.map") 'iop' @(Get-Content "$src\iop\files.txt")
& $Compiler -q -elf "$out\OpSystem.elf" $OpSystem
if ($LASTEXITCODE) { Pop-Location; throw 'OpSystem did not compile' }
foreach ($module in 'Sysclib', 'Stdio') { & "$PSScriptRoot\module.ps1" -Source "$src\modules\$module.cds" -Out "$out\$($module.ToUpper()).irx" -Compiler $Compiler }
Build @('-o', "$out\$Rom", '-base', '0xBFC00000', '-size', '0x400000', '-map', "$out\Rom.map") 'reset' @('Reset')
Pop-Location
Get-Item "$out\*.bin", "$out\*.elf", "$out\*.irx" | ForEach-Object { '{0,-20} {1,8} bytes' -f $_.Name, $_.Length }
