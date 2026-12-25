# Compiles the sources into the 4 MB boot ROM with the CodeDesigner3.2a compiler.
#
#   build.ps1                          build\debug: the ROM, and what it is made of
#   build.ps1 -Configuration Release   build\release: the ROM, nothing else
#   build.ps1 -Publish                 a Release build, copied to release\, which is in the repository
#
# OpSystem is a repository of its own. Every build takes it from ..\PX86-PS2BiosBrowser as it is there now, and
# builds it first. Without that folder it takes the submodule src\opsystem ("git submodule update --init" gets it).
# -OpSystem folder takes another copy. It is compressed: the executable in the ROM unpacks itself.
#
# In build\debug the parts are in folders with the names of those in src that they come from, with their
# label maps. rom_contents.txt lists each file in the ROM with its source.
param([ValidateSet('Debug', 'Release')][string]$Configuration = 'Debug', [switch]$Publish,
    [string]$OpSystem = '', [string]$Rom = 'px86_ps2bios.bin', [string]$Compiler = '')
$ErrorActionPreference = 'Stop'
if ($Publish) {
    if ($OpSystem -or $Rom -ne 'px86_ps2bios.bin') { throw '-Publish is for the official ROM, without -OpSystem or -Rom' }
    $Configuration = 'Release'
}
$src = Join-Path $PSScriptRoot 'src'; $out = Join-Path $PSScriptRoot "build\$($Configuration.ToLower())"
if (!$OpSystem) {
    $OpSystem = Join-Path $PSScriptRoot '..\PX86-PS2BiosBrowser'
    if (!(Test-Path "$OpSystem\build.ps1")) { $OpSystem = "$src\opsystem" }
}
if (!(Test-Path "$OpSystem\build.ps1")) { throw "OpSystem is not in $OpSystem. Get it with: git submodule update --init" }
if (!$Compiler) { $Compiler = Join-Path $PSScriptRoot '..\CodeDesigner3.2a\bin\Release\net10.0\CD3_Compile.exe' }
$OpSystem = (Resolve-Path $OpSystem).Path; $Compiler = (Resolve-Path $Compiler).Path
"OpSystem from $OpSystem"

# A Release build makes its parts in a temporary folder
$parts = if ($Configuration -eq 'Release') { Join-Path ([IO.Path]::GetTempPath()) "px86_ps2bios_$([Guid]::NewGuid().ToString('N'))" } else { $out }
$folders = 'ee', 'iop', 'modules', 'opsystem', 'loader', 'reset'
foreach ($folder in $folders) {
    if (Test-Path "$parts\$folder") { Remove-Item -Recurse "$parts\$folder\*" }     # another program may have the folder open
    New-Item -ItemType Directory -Force "$parts\$folder" | Out-Null
}
New-Item -ItemType Directory -Force $out | Out-Null

function Build([string[]]$Options, [string]$Folder, [string[]]$Files) {
    & $Compiler -q @Options @($Files | ForEach-Object { Join-Path "$src\$Folder" "$_.cds" })
    if ($LASTEXITCODE) { throw "$Folder did not compile" }
}
Push-Location $parts   # the resource paths in Reset.cds start here
try {
    $ee = 'Layout', 'Kernel', 'Syscalls', 'Thread', 'Semaphore', 'Interrupt', 'Fault', 'Sif', 'System', 'Gs', 'Print', 'Loader', 'Extended', 'Lzma'
    $modules = 'Ssbusc', 'Timemani', 'Sysclib', 'Threadman', 'Stdio', 'Sifman', 'Sifcmd', 'Ioman', 'Modload', 'Romdrv', 'Loadfile', 'Fileio', 'Eesync',
        'Sio2man', 'Padman', 'Xsio2man', 'Xmtapman', 'Xpadman', 'Mcman', 'Mcserv', 'Xmcman', 'Xmcserv', 'Libsd', 'Clearspu', 'Dev9', 'Cdvdman', 'Cdvdfsv',
        'Atad', 'Hdd', 'Pfs', 'Filexio',
        'Smap', 'Ps2ip', 'Ps2ips',
        'Usbd', 'Usbmass', 'Massfs'
    $shared = @{ Sio2man = 'Sio2'; Xsio2man = 'Sio2'; Padman = 'Pads'; Xpadman = 'Pads'                      # source that two modules have in common
        Mcman = 'McmanCommon'; Xmcman = 'McmanCommon'; Mcserv = 'McservCommon'; Xmcserv = 'McservCommon' }
    Build @('-o', 'ee\EeKernel.bin', '-base', '0x80000000', '-map', 'ee\EeKernel.map') 'ee' $ee
    Build @('-iop', '-o', 'iop\IopKernel.bin', '-base', '0', '-map', 'iop\IopKernel.map') 'iop' @(Get-Content "$src\iop\files.txt")
    & "$OpSystem\build.ps1" -Compiler $Compiler | Out-Null
    Copy-Item "$OpSystem\build\debug\OpSystem.map" 'opsystem'
    & $Compiler -q -pack "$OpSystem\build\debug\OpSystem.elf" -elf 'opsystem\OpSystem.elf'
    if ($LASTEXITCODE) { throw 'OpSystem was not compressed' }
    Build @('-elf', 'loader\Loader.elf', '-map', 'loader\Loader.map') 'loader' @('Loader')
    foreach ($module in $modules) { & "$PSScriptRoot\module.ps1" -Source @(@($module, $shared[$module]) | Where-Object { $_ } | ForEach-Object { "$src\modules\$_.cds" }) -Out "$parts\modules\$($module.ToUpper()).irx" -Compiler $Compiler }
    Copy-Item "$src\reset\IopConf.txt" 'reset'
    Build @('-o', "$out\$Rom", '-base', '0xBFC00000', '-size', '0x400000', '-map', 'reset\Rom.map') 'reset' @('Reset')
}
finally {
    Pop-Location
    if ($parts -ne $out) { Remove-Item -Recurse -Force $parts }
}

# What is in the ROM: its directory at $800 has a name, 2 bytes, and a size for each file
$bytes = [IO.File]::ReadAllBytes("$out\$Rom"); $place = 0
function Commas([long]$Number) { $Number.ToString('N0', [Globalization.CultureInfo]::InvariantCulture) }
$from = @{ EELOADCNF = 'src\reset\IopConf.txt'; RESET = 'src\reset\Reset.cds'; ROMDIR = 'src\reset\Reset.cds'; ROMVER = 'src\reset\Reset.cds'
    EEKERNEL = 'src\ee\*.cds'; IOPKERNEL = 'src\iop\*.cds'; IOPCONF = 'src\reset\IopConf.txt'; OPSYSTEM = 'src\opsystem, compressed'; LOADER = 'src\loader\Loader.cds' }
foreach ($module in $modules) { $from[$module.ToUpper()] = "src\modules\$module.cds" + $(if ($shared[$module]) { ", $($shared[$module]).cds" }) }
$contents = for ($at = 0x800; $bytes[$at]; $at += 16) {
    $name = [Text.Encoding]::ASCII.GetString($bytes, $at, 10).TrimEnd([char]0); $size = [BitConverter]::ToInt32($bytes, $at + 12)
    '{0,-12} {1:x8} {2,11}  {3}' -f $name, (0xbfc00000L + $place), (Commas $size), $from[$name]
    $place += ($size + 15) -band -16
}
$last = $bytes.Length; while (!$bytes[$last - 1]) { $last-- }
if ($last -gt $place) {                # texts of Reset.cds, which the compiler puts behind the files
    $contents += '{0,-12} {1:x8} {2,11}  {3}' -f '(title)', (0xbfc00000L + $place), (Commas ($last - $place)), 'src\reset\Reset.cds'
    $place = ($last + 15) -band -16
}
$contents = @(('{0,-12} {1,-8} {2,11}  {3}' -f 'ROM file', 'address', 'bytes', 'made from'), '') + $contents + @('',
    ('{0,-21} {1,11}  bytes, with the padding between files' -f 'Content size', (Commas $place)),
    ('{0,-21} {1,11}  bytes of {2}' -f 'Free space', (Commas ($bytes.Length - $place)), (Commas $bytes.Length)))
if ($Configuration -eq 'Debug') { Set-Content -Encoding ascii "$out\rom_contents.txt" $contents }

if ($Publish) {
    $release = Join-Path $PSScriptRoot 'release'
    New-Item -ItemType Directory -Force $release | Out-Null
    Copy-Item "$out\$Rom" $release
    $out = $release
}
$contents
"$($out.Substring($PSScriptRoot.Length + 1))\$Rom, $($bytes.Length) bytes"
