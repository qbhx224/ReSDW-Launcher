param(
    [switch]$SkipFlutterBuild
)

$ErrorActionPreference = "Stop"
$flutterDir = "f:\Users\Qbhx\Desktop\ReSDW pj\src\flutter-ui"
$outDir = "f:\Users\Qbhx\Desktop\ReSDW pj\src\ReSDW.Launcher\ThirdParty\flutter"
$nativeDir = Join-Path $outDir "native\arm64-v8a"
$gradleCache = if ($env:GRADLE_USER_HOME) { Join-Path $env:GRADLE_USER_HOME "caches\modules-2\files-2.1" } else { Join-Path $env:USERPROFILE ".gradle\caches\modules-2\files-2.1" }

if (-not $SkipFlutterBuild) {
    $env:ANDROID_HOME = "D:\Runtimes\Android\Sdk"
    $env:JAVA_HOME = "D:\IDEs\Android\jbr"
    $env:FLUTTER_STORAGE_BASE_URL = "https://storage.flutter-io.cn"
    $env:PUB_HOSTED_URL = "https://pub.flutter-io.cn"
    Push-Location $flutterDir
    try {
        flutter build aar --no-pub --no-debug --no-profile --target-platform android-arm64
        if ($LASTEXITCODE -ne 0) { throw "flutter build aar failed with exit code $LASTEXITCODE" }
    } finally {
        Pop-Location
    }
}

New-Item -ItemType Directory -Force -Path $outDir | Out-Null
New-Item -ItemType Directory -Force -Path $nativeDir | Out-Null

# 1. Copy compiled Flutter module AAR (libapp.so + flutter_assets + GLSL liquid glass shaders)
$appAar = Join-Path $flutterDir "build\host\outputs\repo\com\resdw\resdw_flutter_ui\flutter_release\1.0\flutter_release-1.0.aar"
if (-not (Test-Path $appAar)) { throw "Missing Flutter AAR: $appAar" }
Copy-Item $appAar (Join-Path $outDir "flutter_release.aar") -Force

# 2. Parse exact engine version from POM
$pomPath = Join-Path $flutterDir "build\host\outputs\repo\com\resdw\resdw_flutter_ui\flutter_release\1.0\flutter_release-1.0.pom"
[xml]$pom = Get-Content $pomPath
$engVer = ($pom.project.dependencies.dependency | Where-Object { $_.artifactId -eq "flutter_embedding_release" }).version
if (-not $engVer) { throw "Cannot determine flutter_embedding_release version from POM" }
Write-Host "Flutter Engine Version: $engVer"

# 3. Copy flutter_embedding_release JAR
$embJar = (Get-ChildItem (Join-Path $gradleCache "io.flutter\flutter_embedding_release\$engVer") -Recurse -Filter "*.jar" | Select-Object -First 1).FullName
Copy-Item $embJar (Join-Path $outDir "flutter_embedding_release.jar") -Force

# 4. Extract libflutter.so (arm64-v8a) from arm64_v8a_release JAR
Add-Type -AssemblyName System.IO.Compression.FileSystem
$armJar = (Get-ChildItem (Join-Path $gradleCache "io.flutter\arm64_v8a_release\$engVer") -Recurse -Filter "*.jar" | Select-Object -First 1).FullName
$z = [System.IO.Compression.ZipFile]::OpenRead($armJar)
try {
    $entry = $z.GetEntry("lib/arm64-v8a/libflutter.so")
    if (-not $entry) { throw "lib/arm64-v8a/libflutter.so not found in $armJar" }
    $soOut = Join-Path $nativeDir "libflutter.so"
    [System.IO.Compression.ZipFileExtensions]::ExtractToFile($entry, $soOut, $true)
} finally {
    $z.Dispose()
}

# 4b. Strip unstripped debug symbols from libflutter.so (165MB -> ~11.7MB, keeps 64KB ELF alignment)
$stripExe = "D:\Runtimes\Android\Sdk\ndk\28.2.13676358\toolchains\llvm\prebuilt\windows-x86_64\bin\llvm-strip.exe"
if (Test-Path $stripExe) {
    & $stripExe --strip-unneeded (Join-Path $nativeDir "libflutter.so")
}

# 5. Copy non-NuGet transitive AARs required by flutter_embedding_release
$extras = @(
    @{ Rel = "com.getkeepsafe.relinker\relinker\1.4.5"; Out = "relinker-1.4.5.aar" },
    @{ Rel = "androidx.window\window\1.2.0"; Out = "window-1.2.0.aar" },
    @{ Rel = "androidx.window\window-java\1.2.0"; Out = "window-java-1.2.0.aar" },
    @{ Rel = "androidx.exifinterface\exifinterface\1.4.1"; Out = "exifinterface-1.4.1.aar" }
)
foreach ($x in $extras) {
    $dir = Join-Path $gradleCache $x.Rel
    $file = Get-ChildItem $dir -Recurse -Include "*.aar","*.jar" | Where-Object { $_.Name -notlike "*-sources*" -and $_.Name -notlike "*-javadoc*" } | Select-Object -First 1
    if (-not $file) { throw "Missing transitive artifact under $dir" }
    Copy-Item $file.FullName (Join-Path $outDir $x.Out) -Force
}

Write-Host "Synced Flutter artifacts to $outDir :"
Get-ChildItem $outDir -Recurse -File | Select-Object Name, Length
