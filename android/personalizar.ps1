param(
    [Parameter(Mandatory = $true)][string]$Name,
    [Parameter(Mandatory = $true)][string]$Logo,
    [string]$Accent = "#3483FA",
    [string]$Dark = "#0B2447",
    [string]$Subtitle = "ATENDIMENTO",
    [string]$Tagline = "",
    [string]$LogoFile = "",
    [switch]$NoPush
)

$ErrorActionPreference = "Stop"
$root = "C:\Users\Eu\Documents\Projeto Padrão\suporte-ml"
$res = "$root\android\app\src\main\res"
$docs = "$root\docs"
Add-Type -AssemblyName System.Drawing

$logoBmp = $null
if ($LogoFile -ne "" -and (Test-Path $LogoFile)) {
    try { $logoBmp = [System.Drawing.Image]::FromFile((Resolve-Path $LogoFile)) } catch { Write-Host "aviso: nao abriu a logo" }
}

$Name = $Name.Trim()
$Logo = $Logo.Trim()
if ($Logo.Length -gt 2) { $Logo = $Logo.Substring(0, 2) }
if ([string]::IsNullOrWhiteSpace($Logo)) { $Logo = "S" }
if ($Tagline -eq "") { $Tagline = "Seu atendimento, ao vivo e seguro." }

Write-Host "Gerando ícone, nome e cores..."
$dens = @{ "mdpi" = 1; "hdpi" = 1.5; "xhdpi" = 2; "xxhdpi" = 3; "xxxhdpi" = 4 }

function New-Icon([string]$file, [int]$size, [bool]$transparent) {
    $bmp = New-Object System.Drawing.Bitmap $size, $size
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.SmoothingMode = 'AntiAlias'
    $g.TextRenderingHint = 'AntiAliasGridFit'
    if ($transparent) {
        $g.Clear([System.Drawing.Color]::Transparent)
    } else {
        $C = [System.Drawing.ColorTranslator]::FromHtml($Accent)
        $g.Clear($C)
    }
    $fg = [System.Drawing.ColorTranslator]::FromHtml($Dark)
    $fontSize = [Math]::Max(10, [int]($size * $(if ($Logo.Length -gt 1) { 0.30 } else { 0.40 })))
    $font = New-Object System.Drawing.Font("Segoe UI Emoji", $fontSize, [System.Drawing.FontStyle]::Bold, [System.Drawing.GraphicsUnit]::Pixel)
    $fmt = New-Object System.Drawing.StringFormat
    $fmt.Alignment = 'Center'
    $fmt.LineAlignment = 'Center'
    if ($logoBmp -ne $null) {
        $pad = $size * 0.22
        $box = $size - (2 * $pad)
        $ratio = [Math]::Min($box / $logoBmp.Width, $box / $logoBmp.Height)
        $w = [int]($logoBmp.Width * $ratio)
        $h = [int]($logoBmp.Height * $ratio)
        $x = [int](($size - $w) / 2)
        $y = [int](($size - $h) / 2)
        $g.DrawImage($logoBmp, $x, $y, $w, $h)
    } else {
        $rect = New-Object System.Drawing.RectangleF 0, ($size * 0.03), $size, $size
        $brush = New-Object System.Drawing.SolidBrush $fg
        $g.DrawString($Logo, $font, $brush, $rect, $fmt)
    }
    $bmp.Save($file, [System.Drawing.Imaging.ImageFormat]::Png)
    $g.Dispose(); $bmp.Dispose()
}

foreach ($d in $dens.Keys) {
    $scale = $dens[$d]
    foreach ($folder in @("mipmap-$d")) {
        New-Item -ItemType Directory -Force "$res\$folder" | Out-Null
        New-Icon "$res\$folder\ic_launcher_fg.png" ([int](108 * $scale)) $true
        New-Icon "$res\$folder\ic_launcher.png" ([int](48 * $scale)) $false
    }
}

# cor de fundo do ícone adaptativo e do círculo do app
New-Item -ItemType Directory -Force "$res\values" | Out-Null
$colorsFile = "$res\values\brand_colors.xml"
if (Test-Path $colorsFile) { Remove-Item $colorsFile -Force }
[IO.File]::WriteAllText($colorsFile, @"
<?xml version="1.0" encoding="utf-8"?>
<resources>
    <color name="brand_accent">$Accent</color>
</resources>
"@, (New-Object Text.UTF8Encoding $false))

[IO.File]::WriteAllText("$res\drawable\bg_logo_circle.xml", @"
<?xml version="1.0" encoding="utf-8"?>
<shape xmlns:android="http://schemas.android.com/apk/res/android" android:shape="oval">
    <solid android:color="$Accent" />
</shape>
"@, (New-Object Text.UTF8Encoding $false))

New-Item -ItemType Directory -Force "$res\mipmap-anydpi-v26" | Out-Null
[IO.File]::WriteAllText("$res\mipmap-anydpi-v26\ic_launcher.xml", @"
<?xml version="1.0" encoding="utf-8"?>
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@color/brand_accent" />
    <foreground android:drawable="@mipmap/ic_launcher_fg" />
</adaptive-icon>
"@, (New-Object Text.UTF8Encoding $false))

# nome do aplicativo
$strings = "$res\values\strings.xml"
$xml = [IO.File]::ReadAllText($strings, [Text.Encoding]::UTF8)
$safe = $Name.Replace("&", "&amp;").Replace("<", "&lt;")
$xml = [regex]::Replace($xml, '<string name="app_name">.*?</string>', "<string name=`"app_name`">$safe</string>")
[IO.File]::WriteAllText($strings, $xml, (New-Object Text.UTF8Encoding $false))

# marca do site/app
$brandPath = "$docs\brand.json"
$brand = @{ name = $Name; tagline = $Tagline; subtitle = $Subtitle; logo = $Logo; accent = $Accent; dark = $Dark; soft = "#EAF1FE"; footer = ""; whatsapp = ""; logoUrl = "" }
if ($logoBmp -ne $null) {
    $sq = New-Object System.Drawing.Bitmap 512, 512
    $sg = [System.Drawing.Graphics]::FromImage($sq)
    $sg.SmoothingMode = 'AntiAlias'
    $sg.Clear([System.Drawing.ColorTranslator]::FromHtml($Accent))
    $r3 = [Math]::Min(380 / $logoBmp.Width, 380 / $logoBmp.Height)
    $w3 = [int]($logoBmp.Width * $r3); $h3 = [int]($logoBmp.Height * $r3)
    $sg.DrawImage($logoBmp, [int]((512 - $w3) / 2), [int]((512 - $h3) / 2), $w3, $h3)
    $sq.Save("$docs\logo.png", [System.Drawing.Imaging.ImageFormat]::Png)
    $sg.Dispose(); $sq.Dispose()
    $brand.logoUrl = "logo.png"
}
if (Test-Path $brandPath) {
    try {
        $old = Get-Content $brandPath -Raw | ConvertFrom-Json
        foreach ($k in @("footer", "whatsapp", "tagline", "subtitle", "logoUrl")) {
            if ($old.$k -and -not $PSBoundParameters.ContainsKey($k)) {
                if ($k -eq "tagline" -and $PSBoundParameters.ContainsKey("Tagline")) { continue }
                if ($k -eq "subtitle" -and $PSBoundParameters.ContainsKey("Subtitle")) { continue }
                $brand[$k] = $old.$k
            }
        }
    } catch {}
}
[IO.File]::WriteAllText($brandPath, ($brand | ConvertTo-Json), (New-Object Text.UTF8Encoding $false))

# imagem de prévia do link (WhatsApp / redes)
try {
    $W = 1200; $H = 630
    $bmp = New-Object System.Drawing.Bitmap $W, $H
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.SmoothingMode = 'AntiAlias'
    $g.TextRenderingHint = 'AntiAliasGridFit'
    $bg = New-Object System.Drawing.Drawing2D.LinearGradientBrush((New-Object System.Drawing.Point 0, 0), (New-Object System.Drawing.Point $W, $H), [System.Drawing.ColorTranslator]::FromHtml($Dark), [System.Drawing.ColorTranslator]::FromHtml($Accent))
    $g.FillRectangle($bg, 0, 0, $W, $H)
    $accentBrush = New-Object System.Drawing.SolidBrush ([System.Drawing.ColorTranslator]::FromHtml($Accent))
    $g.FillEllipse($accentBrush, 90, 150, 300, 300)
    $f1 = New-Object System.Drawing.Font("Segoe UI", 110, [System.Drawing.FontStyle]::Bold)
    $sf = New-Object System.Drawing.StringFormat
    $sf.Alignment = 'Center'; $sf.LineAlignment = 'Center'
    $g.DrawString($Logo, $f1, [System.Drawing.Brushes]::White, (New-Object System.Drawing.RectangleF 90, 150, 300, 300), $sf)
    $f2 = New-Object System.Drawing.Font("Segoe UI", 52, [System.Drawing.FontStyle]::Bold)
    $g.DrawString($Name, $f2, [System.Drawing.Brushes]::White, 430, 200)
    $f3 = New-Object System.Drawing.Font("Segoe UI", 28, [System.Drawing.FontStyle]::Regular)
    $g.DrawString($Tagline, $f3, (New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb(235, 255, 255, 255))), 435, 300)
    $bmp.Save("$docs\preview.png", [System.Drawing.Imaging.ImageFormat]::Png)
    # favicon
    $f = 192
    $fb = New-Object System.Drawing.Bitmap $f, $f
    $fg = [System.Drawing.Graphics]::FromImage($fb)
    $fg.SmoothingMode = 'AntiAlias'
    $fg.Clear([System.Drawing.ColorTranslator]::FromHtml($Accent))
    $ff = New-Object System.Drawing.Font("Segoe UI Emoji", [int]($f * 0.44), [System.Drawing.FontStyle]::Bold, [System.Drawing.GraphicsUnit]::Pixel)
    $fsf = New-Object System.Drawing.StringFormat
    $fsf.Alignment = 'Center'; $fsf.LineAlignment = 'Center'
    if ($logoBmp -ne $null) {
        $pad2 = $f * 0.20
        $box2 = $f - (2 * $pad2)
        $r2 = [Math]::Min($box2 / $logoBmp.Width, $box2 / $logoBmp.Height)
        $w2 = [int]($logoBmp.Width * $r2); $h2 = [int]($logoBmp.Height * $r2)
        $fg.DrawImage($logoBmp, [int](($f - $w2) / 2), [int](($f - $h2) / 2), $w2, $h2)
    } else {
        $fg.DrawString($Logo, $ff, [System.Drawing.Brushes]::White, (New-Object System.Drawing.RectangleF 0, ($f * 0.04), $f, $f), $fsf)
    }
    $fb.Save("$docs\favicon.png", [System.Drawing.Imaging.ImageFormat]::Png)
    $fg.Dispose(); $fb.Dispose()
    $g.Dispose(); $bmp.Dispose()
} catch { Write-Host "aviso: nao gerou preview.png" }

Write-Host "Compilando APK..."
& "$root\android\build-apk.ps1"
$apk = "$root\dist\SuporteML.apk"
if (!(Test-Path $apk)) { throw "APK não gerado" }
Copy-Item $apk "$docs\SuporteML.apk" -Force
Copy-Item $apk "$root\SuporteML.apk" -Force

Write-Host ""
Write-Host "APK personalizado: $docs\SuporteML.apk"

if (-not $NoPush) {
    Write-Host "Publicando no GitHub..."
    Push-Location $root
    git add -A
    git -c user.name="dudunike" -c user.email="eduardoeustaquio369@gmail.com" commit -m "Personaliza app: $Name" | Out-Null
    git push | Out-Null
    Pop-Location
    Write-Host "Link do cliente: https://dudunike.github.io/suportetecnico/"
    Write-Host "Painel: https://dudunike.github.io/suportetecnico/painel.html"
}
Write-Host "Pronto."
