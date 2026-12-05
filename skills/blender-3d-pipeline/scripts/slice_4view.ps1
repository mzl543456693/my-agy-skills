param(
    [Parameter(Mandatory=$true)][string]$InputPath,
    [Parameter(Mandatory=$true)][string]$OutDir,
    [string]$Prefix = "view"
)

Add-Type -AssemblyName System.Drawing
New-Item -ItemType Directory -Force -Path $OutDir | Out-Null

$bmp = [System.Drawing.Bitmap]::new($InputPath)
$w = $bmp.Width
$h = $bmp.Height

# Detect non-white columns
$colHasInk = New-Object bool[] $w
for ($x = 0; $x -lt $w; $x++) {
    for ($y = 0; $y -lt $h; $y += 4) {
        $c = $bmp.GetPixel($x, $y)
        if ($c.R -lt 245 -or $c.G -lt 245 -or $c.B -lt 245) {
            $colHasInk[$x] = $true
            break
        }
    }
}

# Group contiguous ink regions (merge tiny gaps <= 20px)
$regions = @()
$inRegion = $false
$start = 0
$gap = 0
for ($x = 0; $x -lt $w; $x++) {
    if ($colHasInk[$x]) {
        if (-not $inRegion) {
            $inRegion = $true
            $start = $x
        }
        $gap = 0
    } else {
        if ($inRegion) {
            $gap++
            if ($gap -gt 20) {
                $regions += ,@($start, ($x - $gap))
                $inRegion = $false
            }
        }
    }
}
if ($inRegion) {
    $regions += ,@($start, ($w - 1 - $gap))
}

$regions = $regions | Where-Object { ($_[1] - $_[0]) -gt 50 }
Write-Output "$Prefix detected $($regions.Count) regions in ${w}x${h}"

$names = @("front", "left", "right", "back")
for ($i = 0; $i -lt [Math]::Min($regions.Count, 4); $i++) {
    $x0 = [Math]::Max(0, $regions[$i][0] - 12)
    $x1 = [Math]::Min($w - 1, $regions[$i][1] + 12)
    $cw = $x1 - $x0 + 1

    $yMin = $h
    $yMax = 0
    for ($y = 0; $y -lt $h; $y++) {
        for ($x = $x0; $x -le $x1; $x += 3) {
            $c = $bmp.GetPixel($x, $y)
            if ($c.R -lt 245 -or $c.G -lt 245 -or $c.B -lt 245) {
                if ($y -lt $yMin) { $yMin = $y }
                if ($y -gt $yMax) { $yMax = $y }
                break
            }
        }
    }
    $y0 = [Math]::Max(0, $yMin - 12)
    $y1 = [Math]::Min($h - 1, $yMax + 12)
    $ch = $y1 - $y0 + 1

    $side = [int]([Math]::Ceiling([Math]::Max($cw, $ch) * 1.12))
    $canvas = [System.Drawing.Bitmap]::new($side, $side)
    $g = [System.Drawing.Graphics]::FromImage($canvas)
    $g.Clear([System.Drawing.Color]::White)
    $dx = [int](($side - $cw) / 2)
    $dy = [int](($side - $ch) / 2)
    $srcRect = [System.Drawing.Rectangle]::new($x0, $y0, $cw, $ch)
    $dstRect = [System.Drawing.Rectangle]::new($dx, $dy, $cw, $ch)
    $g.DrawImage($bmp, $dstRect, $srcRect, [System.Drawing.GraphicsUnit]::Pixel)
    $g.Dispose()

    $outFile = Join-Path $OutDir "${Prefix}_$($names[$i]).png"
    $canvas.Save($outFile, [System.Drawing.Imaging.ImageFormat]::Png)
    $canvas.Dispose()
    Write-Output "Saved $outFile (${side}x${side}, crop=${cw}x${ch})"
}
$bmp.Dispose()
