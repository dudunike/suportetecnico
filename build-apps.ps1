# build-apps.ps1 - gera APK + AAB (Play Store) para varios apps a partir de apps.json
#
# Uso:
#   powershell -ExecutionPolicy Bypass -File .\build-apps.ps1
#   ... -Only assistencia-prime       (so um app)
#   ... -SkipApk                      (so AAB)
#   ... -SkipAab                      (so APK)
#
param(
    [string]$Config = "",
    [string]$Only = "",
    [switch]$SkipApk,
    [switch]$SkipAab,
    [string]$OutRoot = ""
)

$ErrorActionPreference = "Stop"

$root    = Split-Path -Parent $MyInvocation.MyCommand.Path
$srcMain = Join-Path $root "android\app\src\main"
$sdk     = "C:\Users\Eu\android-toolchain\sdk"
$bt      = "$sdk\build-tools\34.0.0"
$aj      = "$sdk\platforms\android-36\android.jar"
$jdk     = "C:\Users\Eu\android-toolchain\jdk\jdk-17.0.21.1+2"
$libs    = "C:\Users\Eu\android-toolchain\libs"
$bundletool = "$libs\bundletool.jar"
$base    = "C:\supbuild-multi"

if (-not $Config)  { $Config  = Join-Path $root "apps.json" }
if (-not $OutRoot) { $OutRoot = Join-Path $root "dist" }

$env:JAVA_HOME = $jdk
$env:ANDROID_HOME = $sdk
$env:PATH = "$jdk\bin;$env:PATH"

if (-not (Test-Path $aj))       { throw "SDK 36 nao encontrado: $aj`nRode: sdkmanager ""platforms;android-36""" }
if (-not (Test-Path $bundletool)) { throw "bundletool nao encontrado: $bundletool" }

$cfg = Get-Content $Config -Raw -Encoding UTF8 | ConvertFrom-Json
$def = $cfg.defaults
$utf8 = New-Object Text.UTF8Encoding $false
Add-Type -AssemblyName System.Drawing
Add-Type -AssemblyName System.IO.Compression.FileSystem

function Check([string]$label) {
    if ($LASTEXITCODE -ne 0) { throw "Falhou: $label (exit $LASTEXITCODE)" }
}

function Cfg($app, $name, $fallback) {
    if ($app.PSObject.Properties.Name -contains $name -and $app.$name -ne $null -and "$($app.$name)" -ne "") { return $app.$name }
    if ($def.PSObject.Properties.Name -contains $name -and $def.$name -ne $null -and "$($def.$name)" -ne "") { return $def.$name }
    return $fallback
}

function New-Icon([System.Drawing.Image]$logoBmp, [string]$path, [string]$logo, [int]$size, [bool]$transparent, [string]$accent, [string]$dark, [string]$fillBg = "") {
    $bmp = New-Object System.Drawing.Bitmap $size, $size
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.SmoothingMode = 'AntiAlias'
    $g.TextRenderingHint = 'AntiAliasGridFit'
    if ($fillBg -ne "") {
        $g.Clear([System.Drawing.ColorTranslator]::FromHtml($fillBg))
        if ($logoBmp -ne $null) {
            $ratio = [Math]::Max($size / $logoBmp.Width, $size / $logoBmp.Height)
            $w = [int]($logoBmp.Width * $ratio)
            $h = [int]($logoBmp.Height * $ratio)
            $g.InterpolationMode = 'HighQualityBicubic'
            $g.DrawImage($logoBmp, [int](($size - $w) / 2), [int](($size - $h) / 2), $w, $h)
        }
        $bmp.Save($path, [System.Drawing.Imaging.ImageFormat]::Png)
        $g.Dispose(); $bmp.Dispose()
        return
    }
    if ($transparent) { $g.Clear([System.Drawing.Color]::Transparent) }
    else { $g.Clear([System.Drawing.ColorTranslator]::FromHtml($accent)) }
    if ($logoBmp -ne $null) {
        $pad = $size * 0.22
        $box = $size - (2 * $pad)
        $ratio = [Math]::Min($box / $logoBmp.Width, $box / $logoBmp.Height)
        $w = [int]($logoBmp.Width * $ratio)
        $h = [int]($logoBmp.Height * $ratio)
        $g.DrawImage($logoBmp, [int](($size - $w) / 2), [int](($size - $h) / 2), $w, $h)
    } else {
        $fg = [System.Drawing.ColorTranslator]::FromHtml($dark)
        if ($transparent) { $fg = [System.Drawing.Color]::White }
        $fontSize = [Math]::Max(10, [int]($size * $(if ($logo.Length -gt 1) { 0.30 } else { 0.40 })))
        $font = New-Object System.Drawing.Font("Segoe UI Emoji", $fontSize, [System.Drawing.FontStyle]::Bold, [System.Drawing.GraphicsUnit]::Pixel)
        $fmt = New-Object System.Drawing.StringFormat
        $fmt.Alignment = 'Center'
        $fmt.LineAlignment = 'Center'
        $rect = New-Object System.Drawing.RectangleF 0, ($size * 0.03), $size, $size
        $brush = New-Object System.Drawing.SolidBrush $fg
        $g.DrawString($logo, $font, $brush, $rect, $fmt)
        $brush.Dispose(); $font.Dispose(); $fmt.Dispose()
    }
    $bmp.Save($path, [System.Drawing.Imaging.ImageFormat]::Png)
    $g.Dispose(); $bmp.Dispose()
}

function Set-AppName([string]$stringsPath, [string]$name) {
    $xml = [IO.File]::ReadAllText($stringsPath, [Text.Encoding]::UTF8)
    $safe = $name.Replace("&", "&amp;").Replace("<", "&lt;")
    $xml = [regex]::Replace($xml, '<string name="app_name">.*?</string>', "<string name=`"app_name`">$safe</string>")
    [IO.File]::WriteAllText($stringsPath, $xml, $utf8)
}

function Set-BrandDefaults([string]$brandPath, [string]$name, [string]$logo, [string]$accent, [string]$dark, [string]$tagline) {
    if (-not (Test-Path $brandPath)) { return }
    $t = [IO.File]::ReadAllText($brandPath, [Text.Encoding]::UTF8)
    $t = [regex]::Replace($t, 'DEF_NAME = ".*?";',  'DEF_NAME = "' + $name.Replace('\','\\').Replace('"','\"') + '";')
    $t = [regex]::Replace($t, 'DEF_LOGO = ".*?";',  'DEF_LOGO = "' + $logo.Replace('\','\\').Replace('"','\"') + '";')
    $t = [regex]::Replace($t, 'DEF_ACCENT = ".*?";', 'DEF_ACCENT = "' + $accent + '";')
    $t = [regex]::Replace($t, 'DEF_DARK = ".*?";',   'DEF_DARK = "' + $dark + '";')
    $t = [regex]::Replace($t, 'DEF_TAG = ".*?";',    'DEF_TAG = "' + $tagline.Replace('\','\\').Replace('"','\"') + '";')
    [IO.File]::WriteAllText($brandPath, $t, $utf8)
}

function Build-App($app) {
    $id      = $app.id
    $pkg     = $app.package
    $name    = $app.name
    $logo    = if ("$($app.logo)" -ne "") { ([string]$app.logo).Trim() } else { "S" }
    if ($logo.Length -gt 2) { $logo = $logo.Substring(0, 2) }
    $accent  = Cfg $app "accent" "#3483FA"
    $dark    = Cfg $app "dark" "#0B2447"
    $iconBg  = [string](Cfg $app "iconBg" $accent)
    $iconFill = $false
    if ($app.PSObject.Properties.Name -contains "iconFill" -and "$($app.iconFill)" -eq "True") { $iconFill = $true }
    $tagline = Cfg $app "tagline" "Seu atendimento, ao vivo e seguro."
    $vc      = [int](Cfg $app "versionCode" 1)
    $vn      = [string](Cfg $app "versionName" "1.0.0")
    $minSdk  = [int](Cfg $app "minSdk" 26)
    $target  = [int](Cfg $app "targetSdk" 36)
    $server  = [string](Cfg $app "serverUrl" "")
    $brand   = [string](Cfg $app "brandUrl" "https://dudunike.github.io/suportetecnico/brand.json")
    $ks      = [string](Cfg $app "keystore" "android/app/suporte-ml.jks")
    $ksPass  = [string](Cfg $app "storePassword" "suporte2026")
    $keyPass = [string](Cfg $app "keyPassword" $ksPass)
    $alias   = [string](Cfg $app "keyAlias" "suporteml")
    if (-not [IO.Path]::IsPathRooted($ks)) { $ks = Join-Path $root $ks }
    if (-not (Test-Path $ks)) { throw "[$id] keystore nao encontrada: $ks" }

    Write-Host ""
    Write-Host "==== $name ($id) -> $pkg ===="

    $work = Join-Path $base $id
    if (Test-Path $work) { Remove-Item $work -Recurse -Force }
    New-Item -ItemType Directory -Force "$work\gen", "$work\classes", "$work\dex", "$work\javares", "$work\aab" | Out-Null
    $src = Join-Path $work "src"
    Copy-Item $srcMain $src -Recurse -Force

    # 1) troca o pacote em todos os .java e move a pasta
    $oldPkg = "com.suporteml.app"
    Get-ChildItem "$src\java" -Recurse -Filter *.java | ForEach-Object {
        $t = [IO.File]::ReadAllText($_.FullName, [Text.Encoding]::UTF8).Replace($oldPkg, $pkg)
        [IO.File]::WriteAllText($_.FullName, $t, $utf8)
    }
    $oldDir = "$src\java\com\suporteml\app"
    $pkgDir = Join-Path "$src\java" ($pkg -replace '\.', '\')
    if ($pkgDir -ne $oldDir) {
        $tmpJava = "$work\javatmp"
        New-Item -ItemType Directory -Force $tmpJava | Out-Null
        Get-ChildItem $oldDir -Filter *.java | ForEach-Object { Move-Item $_.FullName (Join-Path $tmpJava $_.Name) -Force }
        Remove-Item "$src\java\com" -Recurse -Force
        New-Item -ItemType Directory -Force $pkgDir | Out-Null
        Get-ChildItem $tmpJava -Filter *.java | ForEach-Object { Move-Item $_.FullName (Join-Path $pkgDir $_.Name) -Force }
        Remove-Item $tmpJava -Recurse -Force
    } else {
        New-Item -ItemType Directory -Force $pkgDir | Out-Null
    }

    # 2) manifesto
    $mf = [IO.File]::ReadAllText("$src\AndroidManifest.xml", [Text.Encoding]::UTF8)
    $mf = $mf.Replace('${applicationId}', $pkg)
    $mf = $mf.Replace('<manifest xmlns:android="http://schemas.android.com/apk/res/android">',
                      '<manifest xmlns:android="http://schemas.android.com/apk/res/android" package="' + $pkg + '">')
    [IO.File]::WriteAllText("$src\AndroidManifest.xml", $mf, $utf8)

    # 3) nome, cores, icone, marca padrao
    Set-AppName "$src\res\values\strings.xml" $name
    [IO.File]::WriteAllText("$src\res\values\brand_colors.xml", @"
<?xml version="1.0" encoding="utf-8"?>
<resources>
    <color name="brand_accent">$accent</color>
    <color name="icon_bg">$iconBg</color>
</resources>
"@, $utf8)
    [IO.File]::WriteAllText("$src\res\mipmap-anydpi-v26\ic_launcher.xml", @"
<?xml version="1.0" encoding="utf-8"?>
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@color/icon_bg" />
    <foreground android:drawable="@mipmap/ic_launcher_fg" />
</adaptive-icon>
"@, $utf8)
    [IO.File]::WriteAllText("$src\res\drawable\bg_logo_circle.xml", @"
<?xml version="1.0" encoding="utf-8"?>
<shape xmlns:android="http://schemas.android.com/apk/res/android" android:shape="oval">
    <solid android:color="$accent" />
</shape>
"@, $utf8)
    Set-BrandDefaults (Join-Path $pkgDir "Brand.java") $name $logo $accent $dark $tagline

    $logoBmp = $null
    $logoFile = [string]$app.logoFile
    if ($logoFile -ne "") {
        if (-not [IO.Path]::IsPathRooted($logoFile)) { $logoFile = Join-Path $root $logoFile }
        if (Test-Path $logoFile) { try { $logoBmp = [System.Drawing.Image]::FromFile($logoFile) } catch { } }
    }
    $dens = @{ "mdpi" = 1; "hdpi" = 1.5; "xhdpi" = 2; "xxhdpi" = 3; "xxxhdpi" = 4 }
    foreach ($d in $dens.Keys) {
        $scale = $dens[$d]
        New-Item -ItemType Directory -Force "$src\res\mipmap-$d" | Out-Null
        if ($iconFill) {
            New-Icon $logoBmp "$src\res\mipmap-$d\ic_launcher_fg.png" $logo ([int](108 * $scale)) $false $iconBg $dark $iconBg
            New-Icon $logoBmp "$src\res\mipmap-$d\ic_launcher.png"    $logo ([int](48  * $scale)) $false $iconBg $dark $iconBg
        } else {
            New-Icon $logoBmp "$src\res\mipmap-$d\ic_launcher_fg.png" $logo ([int](108 * $scale)) $true  $iconBg $dark
            New-Icon $logoBmp "$src\res\mipmap-$d\ic_launcher.png"    $logo ([int](48  * $scale)) $false $iconBg $dark
        }
    }
    if ($logoBmp -ne $null) { $logoBmp.Dispose() }

    # 4) BuildConfig
    $escServer = $server.Replace('\','\\').Replace('"','\"')
    $escBrand  = $brand.Replace('\','\\').Replace('"','\"')
    [IO.File]::WriteAllText((Join-Path $pkgDir "BuildConfig.java"), @"
package $pkg;
public final class BuildConfig {
  public static final boolean DEBUG = false;
  public static final String APPLICATION_ID = "$pkg";
  public static final String BUILD_TYPE = "release";
  public static final String SERVER_URL = "$escServer";
  public static final String BRAND_URL = "$escBrand";
  public static final int VERSION_CODE = $vc;
  public static final String VERSION_NAME = "$vn";
}
"@, $utf8)

    # 5) recursos + R.java
    Write-Host "  recursos..."
    & "$bt\aapt2.exe" compile --dir "$src\res" -o "$work\res.zip"; Check "aapt2 compile"
    & "$bt\aapt2.exe" link -o "$work\unsigned.apk" -I $aj --manifest "$src\AndroidManifest.xml" `
        --java "$work\gen" --min-sdk-version $minSdk --target-sdk-version $target `
        --version-code $vc --version-name $vn -R "$work\res.zip" --auto-add-overlay; Check "aapt2 link (apk)"
    & "$bt\aapt2.exe" link --proto-format -o "$work\proto.apk" -I $aj --manifest "$src\AndroidManifest.xml" `
        --min-sdk-version $minSdk --target-sdk-version $target `
        --version-code $vc --version-name $vn -R "$work\res.zip" --auto-add-overlay; Check "aapt2 link (proto)"

    # 6) java
    Write-Host "  java..."
    $srcs = @()
    $srcs += Get-ChildItem "$src\java" -Recurse -Filter *.java | ForEach-Object { $_.FullName }
    $srcs += Get-ChildItem "$work\gen" -Recurse -Filter *.java | ForEach-Object { $_.FullName }
    & "$jdk\bin\javac.exe" -encoding UTF-8 -source 11 -target 11 -nowarn `
        -classpath "$aj;$libs\paho.jar;$libs\slf4j-api.jar" -d "$work\classes" $srcs; Check "javac"

    # 7) dex
    Write-Host "  dex..."
    $classFiles = @(Get-ChildItem "$work\classes" -Recurse -Filter *.class | ForEach-Object { $_.FullName })
    & "$bt\d8.bat" --lib $aj --min-api $minSdk --output "$work\dex" @classFiles "$libs\paho.jar"; Check "d8"

    # 8) recursos java do paho (META-INF/services etc.)
    $jar = [IO.Compression.ZipFile]::OpenRead("$libs\paho.jar")
    try {
        foreach ($entry in $jar.Entries) {
            $isService = $entry.FullName.StartsWith("META-INF/services/")
            if ($entry.FullName.EndsWith(".class")) { continue }
            if ($entry.FullName.StartsWith("META-INF") -and -not $isService) { continue }
            if ([string]::IsNullOrEmpty($entry.Name)) { continue }
            $dest = Join-Path "$work\javares" $entry.FullName
            New-Item -ItemType Directory -Force (Split-Path $dest) | Out-Null
            [IO.Compression.ZipFileExtensions]::ExtractToFile($entry, $dest, $true)
        }
    } finally { $jar.Dispose() }

    $outDir = Join-Path $OutRoot $id
    New-Item -ItemType Directory -Force $outDir | Out-Null
    $artifacts = @()

    # 9) APK
    if (-not $SkipApk) {
        Write-Host "  apk..."
        $zip = [IO.Compression.ZipFile]::Open("$work\unsigned.apk", 'Update')
        try {
            [void][IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zip, "$work\dex\classes.dex", "classes.dex", 'Optimal')
            foreach ($f in Get-ChildItem "$work\javares" -Recurse -File) {
                $rel = $f.FullName.Substring("$work\javares".Length + 1).Replace('\', '/')
                [void][IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zip, $f.FullName, $rel, 'Optimal')
            }
        } finally { $zip.Dispose() }
        & "$bt\zipalign.exe" -f 4 "$work\unsigned.apk" "$work\aligned.apk"; Check "zipalign"
        $apkOut = Join-Path $outDir ("$id-$vn.apk")
        & "$jdk\bin\java.exe" -jar "$bt\lib\apksigner.jar" sign `
            --ks $ks --ks-pass "pass:$ksPass" --key-pass "pass:$keyPass" --ks-key-alias $alias `
            --out $apkOut "$work\aligned.apk"; Check "apksigner"
        $artifacts += $apkOut
    }

    # 10) AAB
    if (-not $SkipAab) {
        Write-Host "  aab..."
        $mod = "$work\aab\base"
        New-Item -ItemType Directory -Force "$mod\manifest", "$mod\dex", "$mod\root" | Out-Null
        [IO.Compression.ZipFile]::ExtractToDirectory("$work\proto.apk", "$work\proto")
        Copy-Item "$work\proto\AndroidManifest.xml" "$mod\manifest\AndroidManifest.xml" -Force
        Copy-Item "$work\proto\resources.pb" "$mod\resources.pb" -Force
        if (Test-Path "$work\proto\res") { Copy-Item "$work\proto\res" "$mod\res" -Recurse -Force }
        Copy-Item "$work\dex\classes.dex" "$mod\dex\classes.dex" -Force
        foreach ($f in Get-ChildItem "$work\javares" -Recurse -File) {
            $rel = $f.FullName.Substring("$work\javares".Length + 1)
            $dest = Join-Path "$mod\root" $rel
            New-Item -ItemType Directory -Force (Split-Path $dest) | Out-Null
            Copy-Item $f.FullName $dest -Force
        }
        $modZip = "$work\module.zip"
        if (Test-Path $modZip) { Remove-Item $modZip -Force }
        $zip = [IO.Compression.ZipFile]::Open($modZip, 'Create')
        try {
            foreach ($f in Get-ChildItem $mod -Recurse -File) {
                $rel = $f.FullName.Substring($mod.Length + 1).Replace('\', '/')
                [void][IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zip, $f.FullName, $rel, 'Optimal')
            }
        } finally { $zip.Dispose() }
        $aabOut = Join-Path $outDir ("$id-$vn.aab")
        & "$jdk\bin\java.exe" -jar $bundletool build-bundle --modules="$modZip" --output="$aabOut" --overwrite; Check "bundletool build-bundle"
        & "$jdk\bin\jarsigner.exe" -keystore $ks -storepass $ksPass -keypass $keyPass `
            -sigalg SHA256withRSA -digestalg SHA-256 $aabOut $alias; Check "jarsigner (aab)"
        & "$jdk\bin\java.exe" -jar $bundletool validate --bundle="$aabOut"; Check "bundletool validate"
        $artifacts += $aabOut
    }

    $info = @(
        "app: $name",
        "id: $id",
        "package: $pkg",
        "versionName: $vn",
        "versionCode: $vc",
        "minSdk: $minSdk",
        "targetSdk: $target",
        "brandUrl: $brand"
    ) -join "`r`n"
    [IO.File]::WriteAllText((Join-Path $outDir "info.txt"), $info, $utf8)

    Write-Host "  OK -> $outDir"
    return $artifacts
}

$built = @()
foreach ($app in $cfg.apps) {
    if ($Only -ne "" -and $app.id -ne $Only) { continue }
    if (-not $app.id)       { throw "app sem id em apps.json" }
    if (-not $app.package)  { throw "app '$($app.id)' sem package em apps.json" }
    if ($app.package -notmatch '^[a-z][a-z0-9_]*(\.[a-z][a-z0-9_]*)+$') { throw "package invalido em '$($app.id)': $($app.package)" }
    $r = Build-App $app
    $built += $r
}

Write-Host ""
Write-Host "Pronto. $($built.Count) arquivo(s):"
$built | ForEach-Object { Write-Host "  $_" }
