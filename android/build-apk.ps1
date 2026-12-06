param(
    [string]$ServerUrl = "",
    [string]$OutDir = "C:\Users\Eu\Documents\Projeto Padrão\suporte-ml\dist"
)

$ErrorActionPreference = "Stop"
$orig = "C:\Users\Eu\Documents\Projeto Padrão\suporte-ml\android"
$bt = "C:\Users\Eu\android-toolchain\sdk\build-tools\34.0.0"
$aj = "C:\Users\Eu\android-toolchain\sdk\platforms\android-34\android.jar"
$jdk = "C:\Users\Eu\android-toolchain\jdk\jdk-17.0.21.1+2"
$libs = "C:\Users\Eu\android-toolchain\libs"
$base = "C:\supbuild"
$work = "$base\work"
$app = "$base\src"

$env:JAVA_HOME = $jdk
$env:PATH = "$jdk\bin;$env:PATH"

function Check($label) {
    if ($LASTEXITCODE -ne 0) { throw "Falhou: $label (exit $LASTEXITCODE)" }
}

if (Test-Path $base) { Remove-Item $base -Recurse -Force }
New-Item -ItemType Directory -Force $work, "$work\gen", "$work\classes", "$work\dex", $OutDir | Out-Null
Copy-Item "$orig\app\src\main" $app -Recurse -Force
Copy-Item "$orig\app\suporte-ml.jks" "$base\app.jks" -Force

Write-Host "1/7 manifesto"
$mf = Get-Content "$app\AndroidManifest.xml" -Raw -Encoding UTF8
$mf = $mf -replace '\$\{applicationId\}', 'com.suporteml.app'
$mf = $mf -replace '<manifest xmlns:android="http://schemas.android.com/apk/res/android">',
    '<manifest xmlns:android="http://schemas.android.com/apk/res/android" package="com.suporteml.app">'
[IO.File]::WriteAllText("$work\AndroidManifest.xml", $mf, [Text.UTF8Encoding]::new($false))

Write-Host "2/7 BuildConfig"
$esc = $ServerUrl.Replace('\', '\\').Replace('"', '\"')
$bc = @"
package com.suporteml.app;
public final class BuildConfig {
  public static final boolean DEBUG = false;
  public static final String APPLICATION_ID = "com.suporteml.app";
  public static final String BUILD_TYPE = "release";
  public static final String SERVER_URL = "$esc";
  public static final String BRAND_URL = "https://dudunike.github.io/suportetecnico/brand.json";
  public static final int VERSION_CODE = 10;
  public static final String VERSION_NAME = "1.5.0";
}
"@
New-Item -ItemType Directory -Force "$work\gen\com\suporteml\app" | Out-Null
[IO.File]::WriteAllText("$work\gen\com\suporteml\app\BuildConfig.java", $bc, [Text.UTF8Encoding]::new($false))

Write-Host "3/7 recursos"
& "$bt\aapt2.exe" compile --dir "$app\res" -o "$work\res.zip"
Check "aapt2 compile"
& "$bt\aapt2.exe" link -o "$work\unsigned.apk" -I $aj --manifest "$work\AndroidManifest.xml" `
    --java "$work\gen" --min-sdk-version 26 --target-sdk-version 34 `
    --version-code 10 --version-name 1.5.0 -R "$work\res.zip" --auto-add-overlay
Check "aapt2 link"

Write-Host "4/7 java"
$srcs = @()
$srcs += Get-ChildItem "$app\java" -Recurse -Filter *.java | ForEach-Object { $_.FullName }
$srcs += Get-ChildItem "$work\gen" -Recurse -Filter *.java | ForEach-Object { $_.FullName }
& "$jdk\bin\javac.exe" -encoding UTF-8 -source 11 -target 11 -nowarn `
    -classpath "$aj;$libs\paho.jar" `
    -d "$work\classes" $srcs
Check "javac"

Write-Host "5/7 dex"
$classFiles = @(Get-ChildItem "$work\classes" -Recurse -Filter *.class | ForEach-Object { $_.FullName })
& "$bt\d8.bat" --lib $aj --min-api 26 --output "$work\dex" @classFiles "$libs\paho.jar"
Check "d8"

Write-Host "6/7 empacotando"
Add-Type -AssemblyName System.IO.Compression.FileSystem

# recursos embutidos nos jars (ex.: bundle de mensagens do Paho) precisam ir para o APK
$javaRes = "$work\javares"
New-Item -ItemType Directory -Force $javaRes | Out-Null
$jar = [IO.Compression.ZipFile]::OpenRead("$libs\paho.jar")
try {
    foreach ($entry in $jar.Entries) {
        $isService = $entry.FullName.StartsWith("META-INF/services/")
        if ($entry.FullName.EndsWith(".class")) { continue }
        if ($entry.FullName.StartsWith("META-INF") -and -not $isService) { continue }
        if ([string]::IsNullOrEmpty($entry.Name)) { continue }
        $dest = Join-Path $javaRes $entry.FullName
        New-Item -ItemType Directory -Force (Split-Path $dest) | Out-Null
        [IO.Compression.ZipFileExtensions]::ExtractToFile($entry, $dest, $true)
    }
} finally { $jar.Dispose() }

$zip = [IO.Compression.ZipFile]::Open("$work\unsigned.apk", 'Update')
try {
    [void][IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zip, "$work\dex\classes.dex", "classes.dex", 'Optimal')
    foreach ($f in Get-ChildItem $javaRes -Recurse -File) {
        $rel = $f.FullName.Substring($javaRes.Length + 1).Replace('\', '/')
        [void][IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zip, $f.FullName, $rel, 'Optimal')
    }
} finally { $zip.Dispose() }
& "$bt\zipalign.exe" -f 4 "$work\unsigned.apk" "$work\aligned.apk"
Check "zipalign"

Write-Host "7/7 assinando"
& "$jdk\bin\java.exe" -jar "$bt\lib\apksigner.jar" sign `
    --ks "$base\app.jks" --ks-pass "pass:suporte2026" --key-pass "pass:suporte2026" `
    --ks-key-alias suporteml --out "$work\SuporteML.apk" "$work\aligned.apk"
Check "apksigner"

Copy-Item "$work\SuporteML.apk" "$OutDir\SuporteML.apk" -Force
Copy-Item "$work\SuporteML.apk" "C:\Users\Eu\Documents\Projeto Padrão\suporte-ml\docs\SuporteML-1.5.0.apk" -Force
Write-Host ""
Write-Host "APK: $OutDir\SuporteML.apk"
Get-Item "$OutDir\SuporteML.apk" | Select-Object FullName, Length
