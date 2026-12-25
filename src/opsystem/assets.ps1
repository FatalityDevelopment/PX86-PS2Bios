# Makes the files that Assets.cds embeds, assets\bin, from the pictures in assets\src.
#
#   assets.ps1          only pictures that are newer than what was made from them
#   assets.ps1 -All     all of them
#
# build.ps1 runs it first. A picture can be replaced by any other PNG of the same size.
param([switch]$All)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$from = Join-Path $PSScriptRoot 'assets\src'; $to = Join-Path $PSScriptRoot 'assets\bin'

# Returns the pixels, $aarrggbb each
function Pixels([string]$Name, [int]$Width, [int]$Height) {
    $picture = New-Object Drawing.Bitmap "$from\$Name.png"
    try {
        if ($picture.Width -ne $Width -or $picture.Height -ne $Height) {
            throw "$Name.png is $($picture.Width) x $($picture.Height), it must be $Width x $Height"
        }
        $area = New-Object Drawing.Rectangle 0, 0, $Width, $Height
        $data = $picture.LockBits($area, 'ReadOnly', 'Format32bppArgb')
        $pixels = New-Object 'int[]' ($Width * $Height)
        [Runtime.InteropServices.Marshal]::Copy($data.Scan0, $pixels, 0, $pixels.Length)
        $picture.UnlockBits($data)
    }
    finally { $picture.Dispose() }
    , $pixels
}

# 32 bits: red, green, blue, alpha from 0 to 128
function Convert-Texture([string]$Name, [int]$Width, [int]$Height) {
    $pixels = Pixels $Name $Width $Height
    $bytes = New-Object 'byte[]' ($pixels.Length * 4)
    $at = 0
    foreach ($p in $pixels) {
        $bytes[$at] = ($p -shr 16) -band 255
        $bytes[$at + 1] = ($p -shr 8) -band 255
        $bytes[$at + 2] = $p -band 255
        $bytes[$at + 3] = [int][Math]::Floor(((($p -shr 24) -band 255) * 128 + 127) / 255)
        $at += 4
    }
    , $bytes
}

# 16 bits: five each for red, green and blue, and the highest one set
function Get-Halves([string]$Name, [int]$Width, [int]$Height) {
    $pixels = Pixels $Name $Width $Height
    $halves = New-Object 'uint16[]' $pixels.Length
    $at = 0
    foreach ($p in $pixels) {
        $halves[$at++] = (($p -shr 19) -band 31) -bor (($p -shr 6) -band 0x3e0) -bor (($p -shl 7) -band 0x7c00) -bor 0x8000
    }
    , $halves
}

function Convert-Halves([string]$Name, [int]$Width, [int]$Height) {
    $halves = Get-Halves $Name $Width $Height
    $bytes = New-Object 'byte[]' ($halves.Length * 2)
    [Buffer]::BlockCopy($halves, 0, $bytes, 0, $bytes.Length)
    , $bytes
}

# The 3D icon keeps its shape and gets the picture: pairs of a count and a pixel
function Convert-Icon([string]$Name) {
    $halves = Get-Halves $Name 128 128
    $old = [IO.File]::ReadAllBytes("$to\$Name.bin")
    $points = [BitConverter]::ToInt32($old, 16); $shapes = [BitConverter]::ToInt32($old, 4)
    $picture = 20 + $points * (8 * $shapes + 16) + 36       # behind the points and one frame
    $packed = New-Object 'Collections.Generic.List[uint16]'
    for ($i = 0; $i -lt $halves.Length; $i += $count) {
        $count = 1
        while ($i + $count -lt $halves.Length -and $halves[$i + $count] -eq $halves[$i]) { $count++ }
        $packed.Add($count); $packed.Add($halves[$i])
    }
    $size = $packed.Count * 2
    $bytes = New-Object 'byte[]' (($picture + 4 + $size + 3) -band -4)
    [Buffer]::BlockCopy($old, 0, $bytes, 0, $picture)
    [Buffer]::BlockCopy([BitConverter]::GetBytes($size), 0, $bytes, $picture, 4)
    [Buffer]::BlockCopy($packed.ToArray(), 0, $bytes, $picture + 4, $size)
    , $bytes
}

function Update([string]$Name, [scriptblock]$Convert) {
    $made = "$to\$Name.bin"
    if (!$All -and (Test-Path $made) -and (Get-Item $made).LastWriteTime -ge (Get-Item "$from\$Name.png").LastWriteTime) { return }
    [byte[]]$bytes = & $Convert
    [IO.File]::WriteAllBytes($made, $bytes)
    "assets\bin\$Name.bin"
}
Update 'environment' { Convert-Halves 'environment' 768 512 }
Update 'font_atlas' { Convert-Texture 'font_atlas' 512 128 }
Update 'ui_atlas' { Convert-Texture 'ui_atlas' 512 64 }
Update 'chrome_logo' { Convert-Texture 'chrome_logo' 512 128 }
Update 'network_icon' { Convert-Icon 'network_icon' }
