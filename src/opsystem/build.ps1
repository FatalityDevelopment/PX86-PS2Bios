# Compiles the browser into a standalone ELF with AsmBuilder.
#
#   build.ps1                          build\debug: the program and its label map
#   build.ps1 -Configuration Release   build\release: only the program
param([ValidateSet('Debug', 'Release')][string]$Configuration = 'Debug', [string]$Compiler = '')
$ErrorActionPreference = 'Stop'
$src = Join-Path $PSScriptRoot 'src'; $out = Join-Path $PSScriptRoot "build\$($Configuration.ToLower())"
if (!$Compiler) { $Compiler = Join-Path $PSScriptRoot '..\..\..\AsmBuilder\bin\Release\AsmBuilder.exe' }
if (!(Test-Path $Compiler)) { throw "AsmBuilder is not at $Compiler. Name its place with -Compiler" }
$Compiler = (Resolve-Path $Compiler).Path
New-Item -ItemType Directory -Force $out | Out-Null

function Build([string]$Name, [string]$Folder, [string[]]$Files) {
    $options = @('-q', '-strict', '-elf', "$out\$Name.elf")
    if ($Configuration -eq 'Debug') { $options += '-map', "$out\$Name.map" }
    & $Compiler @options @($Files | ForEach-Object { "$src\$Folder\$_.cds" })
    if ($LASTEXITCODE) { throw "$Name did not compile" }
}
# The pictures
& "$PSScriptRoot\assets.ps1"

# The programs for the IOP; Assets.cds embeds them
$iop = Join-Path $PSScriptRoot 'build\iop'
New-Item -ItemType Directory -Force $iop | Out-Null
& $Compiler -q -strict -iop -o "$iop\Starter.bin" "$src\iop\Starter.cds"
if ($LASTEXITCODE) { throw 'Starter did not compile' }
& "$PSScriptRoot\..\..\module.ps1" -Source "$src\iop\SoundChip.cds" -Out "$iop\SoundChip.irx" -Compiler $Compiler

Push-Location (Join-Path $PSScriptRoot 'assets\bin')   # the resource paths in Assets.cds start here
try {
    Build 'OpSystem' 'ee' @('Layout', 'Browser', 'Menu', 'Wheel', 'Orb', 'Rings', 'Lightning', 'Model', 'Things', 'Power', 'CardView', 'Saves', 'Icon', 'Files', 'FileWork', 'HostFile', 'Drive', 'Options', 'Partition', 'Work', 'Setup', 'SetupView', 'Net', 'NetView', 'Keyboard', 'Panel', 'Draw', 'Input', 'Padman', 'Disc', 'Card', 'Sound', 'Rpc', 'Gs', 'Assets')
}
finally { Pop-Location }
Get-ChildItem $out -Filter *.elf | ForEach-Object { '{0,-40} {1,8} bytes' -f $_.FullName.Substring($PSScriptRoot.Length + 1), $_.Length }
