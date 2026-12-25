# Compiles IOP module sources into a relocatable module (IRX).
#
# A module has no address of its own. The compiler needs one, so the source is compiled at two:
# every word that differs holds an address, and how it differs says which kind. Those words go into
# the relocation table, and the file holds them as if the module started at 0.
#
# The source must define Start (entry) and ModuleId (address of the name, version). If it has the label
# Variables, all behind it is memory: the file only holds its size, and it is cleared when the module is loaded.
param([Parameter(Mandatory)][string[]]$Source, [Parameter(Mandatory)][string]$Out, [string]$Compiler)
$ErrorActionPreference = 'Stop'
if (!$Compiler) { $Compiler = Join-Path $PSScriptRoot '..\CodeDesigner3.2a\bin\Release\net10.0\CD3_Compile.exe' }
$one = 0x00110000; $two = 0x00244000                # low halves differ by $4000: no carry below 32 KB
$temp = [IO.Path]::ChangeExtension($Out, $null).TrimEnd('.')

function Compile([int]$Address, [string]$Name) {
    Set-Content -Encoding ascii "$Name.cds" ('address ${0:x8}' -f $Address)
    & $Compiler -q -iop -o "$Name.bin" -base ('0x{0:x8}' -f $Address) -map "$Name.map" "$Name.cds" @Source
    if ($LASTEXITCODE) { throw "$Out did not compile" }
    $bytes = [IO.File]::ReadAllBytes("$Name.bin")
    $words = New-Object 'uint32[]' ($bytes.Length / 4)
    [Buffer]::BlockCopy($bytes, 0, $words, 0, $bytes.Length)
    , $words
}
$a = Compile $one "$temp.1"; $b = Compile $two "$temp.2"
$labels = @{}; Get-Content "$temp.1.map" | ForEach-Object { $labels[$_.Substring(9)] = [Convert]::ToInt64($_.Substring(0, 8), 16) - $one }
Remove-Item "$temp.1.*", "$temp.2.*"
if ($a.Length -ne $b.Length) { throw "$Out changes size with its address" }
if ($a.Length -ge 8192) { throw "$Out is over 32 KB" }
if ($null -eq $labels['Start'] -or $null -eq $labels['ModuleId']) { throw "$Out needs the labels Start and ModuleId" }

$relocations = New-Object 'Collections.Generic.List[uint32]'
$high = $false
for ($i = 0; $i -lt $a.Length; $i++) {
    if ($a[$i] -eq $b[$i]) { continue }
    $difference = [int64]$b[$i] - $a[$i]; $op = $a[$i] -shr 26
    if ($difference -eq ($two - $one)) { $type = 2; $a[$i] -= $one }                                  # word
    elseif ($difference -eq ($two - $one) / 4 -and ($op -eq 2 -or $op -eq 3)) { $type = 4; $a[$i] -= $one / 4 }   # jump
    elseif ($difference -eq 0x13 -and $op -eq 15) { $type = 5; $a[$i] -= 0x11; $high = $true }         # lui
    elseif ($difference -eq 0x4000 -and $op -eq 13 -and $high) {                                      # ori after lui
        # The relocation rule for low halves expects a signed addition, so ori becomes addiu
        $type = 6; $a[$i] = ($a[$i] -band 0x03ffffff) -bor 0x24000000; $high = $false
    }
    else { throw ('{0}: no relocation for {1:x8} at {2:x}' -f $Out, $a[$i], ($i * 4)) }
    $relocations.Add($i * 4); $relocations.Add($type)
}

# Name for the module information segment
$text = New-Object 'byte[]' ($a.Length * 4); [Buffer]::BlockCopy($a, 0, $text, 0, $text.Length)
$at = $a[$labels['ModuleId'] / 4]; $end = $at; while ($text[$end]) { $end++ }
$title = [Text.Encoding]::ASCII.GetString($text, $at, $end - $at)

# Memory behind the label Variables
$bss = 0
if ($null -ne $labels['Variables']) {
    $bss = $text.Length - $labels['Variables']
    for ($i = $labels['Variables']; $i -lt $text.Length; $i++) { if ($text[$i]) { throw "$Out has a value behind Variables" } }
    $text = $text[0..($labels['Variables'] - 1)]
}

$stream = New-Object IO.MemoryStream; $w = New-Object IO.BinaryWriter $stream
function Words { foreach ($v in $args) { $w.Write([uint32]$v) } }
function Halves { foreach ($v in $args) { $w.Write([uint16]$v) } }
$info = 26 + $title.Length + 1; $textAt = (0x74 + $info + 15) -band -16
$relocationsAt = $textAt + $text.Length; $sectionsAt = $relocationsAt + $relocations.Count * 4
Words 0x464c457f 0x00010101 0 0
Halves 0xff80 8                                     # relocatable IOP module, MIPS
Words 1 $labels['Start'] 0x34 $sectionsAt 1
Halves 0x34 0x20 2 0x28 4 0
Words 0x70000080 0x74 0 0 $info 0 4 4               # segment 0: module information
Words 1 $textAt 0 0 $text.Length ($text.Length + $bss) 7 16   # segment 1: the module
Words $labels['ModuleId'] $labels['Start'] 0 $text.Length 0 $bss
Halves $a[$labels['ModuleId'] / 4 + 1]
$w.Write([Text.Encoding]::ASCII.GetBytes($title + "`0"))
while ($stream.Length -lt $textAt) { $w.Write([byte]0) }
$w.Write([byte[]]$text)
foreach ($v in $relocations) { $w.Write($v) }
Words 0 0 0 0 0 0 0 0 0 0
Words 0 0x70000080 0 0 0x74 $info 0 0 4 0           # .iopmod
Words 0 1 7 0 $textAt $text.Length 0 0 16 0         # .text
Words 0 9 0 0 $relocationsAt ($relocations.Count * 4) 0 2 4 8
[IO.File]::WriteAllBytes($Out, $stream.ToArray())
