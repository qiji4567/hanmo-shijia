# Uses Windows System.Drawing; pass an existing directory for the output PNGs.
param([string] $OutputDirectory = '.')

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$target = (Resolve-Path -LiteralPath $OutputDirectory).Path

function Draw-OakTwig([double] $x, [double] $y, [double] $angle, [double] $length, [int] $depth) {
    $dx = [Math]::Cos($angle)
    $dy = [Math]::Sin($angle)
    $endX = $x + $length * $dx
    $endY = $y + $length * $dy
    $width = [single] [Math]::Max(0.8, $depth * 1.25)
    $pen = [Drawing.Pen]::new([Drawing.Color]::FromArgb(255, 79, 77, 46), $width)
    $canvas.DrawLine($pen, [single] $x, [single] $y, [single] $endX, [single] $endY)
    $pen.Dispose()

    if ($depth -gt 0) {
        for ($i = 0; $i -lt 6; $i++) {
            $fraction = 0.18 + 0.14 * $i
            $side = 1 - 2 * ($i % 2)
            $childAngle = $angle + $side * (0.46 + 0.54 * $random.NextDouble())
            $childLength = $length * (0.51 + 0.21 * $random.NextDouble()) * (1 - 0.30 * $fraction)
            Draw-OakTwig ($x + $length * $fraction * $dx) ($y + $length * $fraction * $dy) $childAngle $childLength ($depth - 1)
        }
        return
    }

    for ($i = 0; $i -lt 7; $i++) {
        $fraction = 0.08 + 0.139 * $i
        $leafAngle = $angle + (1 - 2 * ($i % 2)) * (0.47 + 0.62 * $random.NextDouble())
        $leafX = $x + $length * $fraction * $dx
        $leafY = $y + $length * $fraction * $dy
        $u = [Math]::Cos($leafAngle)
        $v = [Math]::Sin($leafAngle)
        $leafLength = 9.0 + $random.NextDouble() * 15.0
        $leafWidth = $leafLength * (0.14 + 0.055 * $random.NextDouble())
        $base = [Drawing.PointF]::new($leafX, $leafY)
        $tip = [Drawing.PointF]::new($leafX + $u * $leafLength, $leafY + $v * $leafLength)
        $left = [Drawing.PointF]::new($leafX + $u * $leafLength * 0.55 - $v * $leafWidth, $leafY + $v * $leafLength * 0.55 + $u * $leafWidth)
        $right = [Drawing.PointF]::new($leafX + $u * $leafLength * 0.48 + $v * $leafWidth, $leafY + $v * $leafLength * 0.48 - $u * $leafWidth)
        $tone = $random.Next(90, 165)
        $brush = [Drawing.SolidBrush]::new([Drawing.Color]::FromArgb(255, $tone - 13, $tone + 15, $tone - 39))
        $canvas.FillPolygon($brush, [Drawing.PointF[]] @($base, $left, $tip))
        $brush.Color = [Drawing.Color]::FromArgb(255, $tone - 37, $tone - 11, $tone - 56)
        $canvas.FillPolygon($brush, [Drawing.PointF[]] @($base, $right, $tip))
        $brush.Dispose()
    }
}

function Write-Oak {
    $bitmap = [Drawing.Bitmap]::new(512, 512)
    $canvas = [Drawing.Graphics]::FromImage($bitmap)
    $canvas.SmoothingMode = [Drawing.Drawing2D.SmoothingMode]::AntiAlias
    $random = [Random]::new(71)
    try {
        Draw-OakTwig 257 498 -1.66 205 3
        Draw-OakTwig 255 492 -1.28 161 2
        $bitmap.Save((Join-Path $target 'oak_bough.png'), [Drawing.Imaging.ImageFormat]::Png)
    } finally {
        $canvas.Dispose()
        $bitmap.Dispose()
    }
}

function Write-Willow {
    $bitmap = [Drawing.Bitmap]::new(512, 768, [Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $canvas = [Drawing.Graphics]::FromImage($bitmap)
    $canvas.SmoothingMode = [Drawing.Drawing2D.SmoothingMode]::AntiAlias
    $random = [Random]::new(664)
    $twig = [Drawing.Pen]::new([Drawing.Color]::FromArgb(211, 87, 81, 48), 1.8)
    $colors = @(@(82,109,58), @(98,126,65), @(106,133,65), @(122,146,76), @(72,101,63), @(118,134,76))
    $brushes = @($colors | ForEach-Object { [Drawing.SolidBrush]::new([Drawing.Color]::FromArgb(255, $_[0], $_[1], $_[2])) })
    try {
        for ($branch = 0; $branch -lt 23; $branch++) {
            $baseX = 240 + $random.Next(-32, 33)
            $offset = ($branch - 11) * 17 + $random.Next(-12, 13)
            $length = $random.Next(425, 734)
            $phase = $random.NextDouble() * 6.28
            $rate = $random.NextDouble() * 0.56 + 0.5
            $start = $random.Next(4, 62)
            [float] $prevX = $baseX
            [float] $prevY = $start
            $brush = $brushes[$random.Next($brushes.Count)]
            for ($leaf = 1; $leaf -le 44; $leaf++) {
                $fraction = $leaf / 44
                [float] $x = $baseX + $offset * [Math]::Sin($fraction * 2.2) + [Math]::Sin($fraction * 5 * $rate + $phase) * 12 * $fraction
                [float] $y = $start + $length * $fraction
                $canvas.DrawLine($twig, $prevX, $prevY, $x, $y)
                $side = if ($leaf % 2) { 1 } else { -1 }
                [float] $dx = $side * $random.Next(8, 21) * (1 - 0.44 * $fraction)
                [float] $dy = $random.Next(17, 38) * (1 - 0.36 * $fraction)
                $outline = [Drawing.PointF[]] @(
                    [Drawing.PointF]::new($x, $y)
                    [Drawing.PointF]::new($x + $dx * 0.50 - $side * 2, $y + $dy * 0.44 + 1)
                    [Drawing.PointF]::new($x + $dx, $y + $dy)
                    [Drawing.PointF]::new($x + $dx * 0.61 + $side * 2.2, $y + $dy * 0.42)
                )
                $canvas.FillPolygon($brush, $outline)
                $prevX = $x
                $prevY = $y
            }
        }
        $bitmap.Save((Join-Path $target 'willow_spray.png'), [Drawing.Imaging.ImageFormat]::Png)
    } finally {
        $canvas.Dispose()
        $bitmap.Dispose()
        $twig.Dispose()
        foreach ($brush in $brushes) { $brush.Dispose() }
    }
}

Write-Oak
Write-Willow
