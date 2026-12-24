# Compiles the sources into the 4 MB boot ROM with the CodeDesigner3.2a compiler.
#
#   build.ps1                          build\debug: the ROM, its parts and label maps
#   build.ps1 -Configuration Release   build\release: only the ROM
#   build.ps1 -Publish                 a Release build, copied to release\, which is in the repository
param([ValidateSet('Debug', 'Release')][string]$Configuration = 'Debug', [switch]$Publish,
    [string]$OpSystem = '', [string]$Rom = 'px86_ps2bios.bin', [string]$Compiler = '')
$ErrorActionPreference = 'Stop'
if ($Publish) {
    if ($OpSystem -or $Rom -ne 'px86_ps2bios.bin') { throw '-Publish is for the official ROM, without -OpSystem or -Rom' }
    $Configuration = 'Release'
}
$src = Join-Path $PSScriptRoot 'src'; $out = Join-Path $PSScriptRoot "build\$($Configuration.ToLower())"
if (!$OpSystem) { $OpSystem = "$src\opsystem\OpSystem.cds" }
if (!$Compiler) { $Compiler = Join-Path $PSScriptRoot '..\CodeDesigner3.2a\bin\Release\net10.0\CD3_Compile.exe' }
$OpSystem = (Resolve-Path $OpSystem).Path; $Compiler = (Resolve-Path $Compiler).Path
New-Item -ItemType Directory -Force $out | Out-Null

function Build([string[]]$Options, [string]$Folder, [string[]]$Files) {
    & $Compiler -q @Options @($Files | ForEach-Object { Join-Path "$src\$Folder" "$_.cds" })
    if ($LASTEXITCODE) { throw "$Folder did not compile" }
}
Push-Location $out   # the resource paths in Reset.cds start here
try {
    Build @('-o', 'EeKernel.bin', '-base', '0x80000000', '-map', 'EeKernel.map') 'ee' @('Layout', 'Kernel', 'Syscalls', 'Thread', 'Semaphore', 'Interrupt', 'Fault', 'Sif', 'System', 'Gs', 'Print', 'Loader')
    Build @('-iop', '-o', 'IopKernel.bin', '-base', '0', '-map', 'IopKernel.map') 'iop' @(Get-Content "$src\iop\files.txt")
    & $Compiler -q -elf 'OpSystem.elf' $OpSystem
    if ($LASTEXITCODE) { throw 'OpSystem did not compile' }
    foreach ($module in 'Timemani', 'Sysclib', 'Threadman', 'Stdio', 'Sifman', 'Sifcmd', 'Ioman', 'Modload', 'Romdrv', 'Loadfile', 'Fileio', 'Sio2man', 'Padman', 'Mcman', 'Mcserv') { & "$PSScriptRoot\module.ps1" -Source "$src\modules\$module.cds" -Out "$out\$($module.ToUpper()).irx" -Compiler $Compiler }
    Build @('-o', $Rom, '-base', '0xBFC00000', '-size', '0x400000', '-map', 'Rom.map') 'reset' @('Reset')
    if ($Configuration -eq 'Release') { Remove-Item 'EeKernel.*', 'IopKernel.*', 'OpSystem.elf', '*.irx', 'Rom.map' }
}
finally { Pop-Location }

if ($Publish) {
    $release = Join-Path $PSScriptRoot 'release'
    New-Item -ItemType Directory -Force $release | Out-Null
    Copy-Item "$out\$Rom" $release
    $out = $release
}
Get-ChildItem $out -File | Where-Object { $_.Extension -in '.bin', '.elf', '.irx' } | ForEach-Object { '{0,-40} {1,8} bytes' -f $_.FullName.Substring($PSScriptRoot.Length + 1), $_.Length }
