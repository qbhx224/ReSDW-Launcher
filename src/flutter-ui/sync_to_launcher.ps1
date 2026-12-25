[CmdletBinding()]
param(
    [string]$AndroidSdk,
    [string]$JavaHome,
    [string]$NdkPath,
    [switch]$SkipFlutterBuild,
    [switch]$SkipChecks
)

$ErrorActionPreference = 'Stop'
$flutterDir = $PSScriptRoot
$repoRoot = Split-Path (Split-Path $flutterDir -Parent) -Parent
$outDir = Join-Path $repoRoot 'src\ReSDW.Launcher\ThirdParty\flutter'
$nativeDir = Join-Path $outDir 'native\arm64-v8a'
$gradleHome = if ($env:GRADLE_USER_HOME) { $env:GRADLE_USER_HOME } else { Join-Path $env:USERPROFILE '.gradle' }
$gradleCache = Join-Path $gradleHome 'caches\modules-2\files-2.1'

function Resolve-ToolDirectory($explicitPath, $candidates, $requiredItem, $parameter) {
    if ($explicitPath) {
        $candidates = @($explicitPath)
    }
    foreach ($candidate in $candidates) {
        if ($candidate -and (Test-Path -LiteralPath (Join-Path $candidate $requiredItem))) {
            return (Resolve-Path -LiteralPath $candidate).Path
        }
    }
    throw "Cannot locate $requiredItem. Supply -$parameter with a valid directory."
}

$adb = Get-Command adb -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
$java = Get-Command java -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
$sdkOptions = @($env:ANDROID_HOME, $env:ANDROID_SDK_ROOT, (Join-Path $env:LOCALAPPDATA 'Android\Sdk'))
if ($adb) { $sdkOptions += Split-Path (Split-Path $adb.Source -Parent) -Parent }
$javaOptions = @($env:JAVA_HOME, (Join-Path $env:ProgramFiles 'Android\Android Studio\jbr'))
if ($java) { $javaOptions += Split-Path (Split-Path $java.Source -Parent) -Parent }
$AndroidSdk = Resolve-ToolDirectory $AndroidSdk $sdkOptions 'platforms' 'AndroidSdk'
$JavaHome = Resolve-ToolDirectory $JavaHome $javaOptions 'bin\javac.exe' 'JavaHome'

if (-not $NdkPath) { $NdkPath = $env:ANDROID_NDK_HOME }
if (-not $NdkPath) {
    $ndkRoot = Join-Path $AndroidSdk 'ndk'
    if (Test-Path -LiteralPath $ndkRoot -PathType Container) {
        $latestNdk = Get-ChildItem -LiteralPath $ndkRoot -Directory |
            Where-Object { $_.Name -match '^\d+\.\d+\.\d+(?:\.\d+)?$' } |
            Sort-Object { [version]$_.Name } -Descending |
            Select-Object -First 1
        if ($latestNdk) { $NdkPath = $latestNdk.FullName }
    }
}

function Invoke-Flutter([string[]]$commandArgs) {
    & $flutter @commandArgs | Out-Host
    if ($LASTEXITCODE -ne 0) {
        throw "flutter $($commandArgs -join ' ') failed with exit code $LASTEXITCODE"
    }
}

if (-not ($SkipFlutterBuild -and $SkipChecks)) {
    $flutterCommand = Get-Command flutter -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    $flutter = if ($flutterCommand) { $flutterCommand.Source } elseif ($env:FLUTTER_ROOT) { Join-Path $env:FLUTTER_ROOT 'bin\flutter.bat' }
    if (-not $flutter -or -not (Test-Path -LiteralPath $flutter -PathType Leaf)) {
        throw 'Flutter was not found. Add flutter to PATH or set FLUTTER_ROOT.'
    }
    $previousAndroidHome = $env:ANDROID_HOME
    $previousAndroidSdkRoot = $env:ANDROID_SDK_ROOT
    $previousJavaHome = $env:JAVA_HOME
    $env:ANDROID_HOME = $AndroidSdk
    $env:ANDROID_SDK_ROOT = $AndroidSdk
    $env:JAVA_HOME = $JavaHome
    Push-Location -LiteralPath $flutterDir
    try {
        if (-not (Test-Path -LiteralPath '.dart_tool\package_config.json' -PathType Leaf)) {
            Invoke-Flutter @('pub', 'get')
        }
        New-Item -ItemType Directory -Force -Path 'build' | Out-Null
        Invoke-Flutter @('gen-l10n')
        if (-not $SkipChecks) {
            Invoke-Flutter @('analyze')
            Invoke-Flutter @('test')
        }
        if (-not $SkipFlutterBuild) {
            Invoke-Flutter @('build', 'aar', '--no-debug', '--no-profile', '--target-platform', 'android-arm64')
        }
    }
    finally {
        Pop-Location
        $env:ANDROID_HOME = $previousAndroidHome
        $env:ANDROID_SDK_ROOT = $previousAndroidSdkRoot
        $env:JAVA_HOME = $previousJavaHome
    }
}

function Get-GradleArtifact($group, $artifact, $version, $extension) {
    $directory = Join-Path $gradleCache "$group\$artifact\$version"
    $name = "$artifact-$version.$extension"
    if (Test-Path -LiteralPath $directory -PathType Container) {
        $file = Get-ChildItem -LiteralPath $directory -Recurse -File -Filter $name |
            Select-Object -First 1
        if ($file) { return $file.FullName }
    }
    throw "Missing Gradle artifact $name under $directory. Build the Flutter AAR first."
}

$moduleRepo = Join-Path $flutterDir 'build\host\outputs\repo\org\qbhx\resdw_flutter_ui\flutter_release\1.0'
$appAar = Join-Path $moduleRepo 'flutter_release-1.0.aar'
if (-not (Test-Path -LiteralPath $appAar -PathType Leaf)) { throw "Missing Flutter AAR: $appAar" }
[xml]$pom = Get-Content -LiteralPath (Join-Path $moduleRepo 'flutter_release-1.0.pom') -Raw
$engineVersion = ($pom.project.dependencies.dependency | Where-Object { $_.artifactId -eq 'flutter_embedding_release' }).version
if (-not $engineVersion) { throw 'Cannot determine flutter_embedding_release version from POM.' }

$artifacts = [ordered]@{
    'flutter_release.aar' = $appAar
    'flutter_embedding_release.jar' = (Get-GradleArtifact 'io.flutter' 'flutter_embedding_release' $engineVersion 'jar')
    'relinker-1.4.5.aar' = (Get-GradleArtifact 'com.getkeepsafe.relinker' 'relinker' '1.4.5' 'aar')
    'window-1.2.0.aar' = (Get-GradleArtifact 'androidx.window' 'window' '1.2.0' 'aar')
    'window-java-1.2.0.aar' = (Get-GradleArtifact 'androidx.window' 'window-java' '1.2.0' 'aar')
    'window-extensions-core-1.0.0.aar' = (Get-GradleArtifact 'androidx.window.extensions.core' 'core' '1.0.0' 'aar')
    'exifinterface-1.4.1.aar' = (Get-GradleArtifact 'androidx.exifinterface' 'exifinterface' '1.4.1' 'aar')
}
$armJar = Get-GradleArtifact 'io.flutter' 'arm64_v8a_release' $engineVersion 'jar'

New-Item -ItemType Directory -Force -Path $nativeDir | Out-Null
Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem
$soOut = Join-Path $nativeDir 'libflutter.so'
$zip = [System.IO.Compression.ZipFile]::OpenRead($armJar)
try {
    $entry = $zip.GetEntry('lib/arm64-v8a/libflutter.so')
    if (-not $entry) { throw "lib/arm64-v8a/libflutter.so not found in $armJar" }
    [System.IO.Compression.ZipFileExtensions]::ExtractToFile($entry, $soOut, $true)
}
finally {
    $zip.Dispose()
}

$stripExe = if ($NdkPath) { Join-Path $NdkPath 'toolchains\llvm\prebuilt\windows-x86_64\bin\llvm-strip.exe' }
if ($stripExe -and (Test-Path -LiteralPath $stripExe -PathType Leaf)) {
    & $stripExe --strip-unneeded $soOut | Out-Host
    if ($LASTEXITCODE -ne 0) { throw "llvm-strip failed with exit code $LASTEXITCODE" }
}
else {
    Write-Warning 'Android NDK llvm-strip.exe was not found. libflutter.so was copied with its debug symbols.'
}

foreach ($artifact in $artifacts.GetEnumerator()) {
    $dest = Join-Path $outDir $artifact.Key
    $srcHash = (Get-FileHash -LiteralPath $artifact.Value -Algorithm SHA256).Hash
    $destHash = if (Test-Path -LiteralPath $dest -PathType Leaf) {
        (Get-FileHash -LiteralPath $dest -Algorithm SHA256).Hash
    }
    if ($srcHash -ne $destHash) {
        Copy-Item -LiteralPath $artifact.Value -Destination $dest -Force
        (Get-Item -LiteralPath $dest).LastWriteTimeUtc = [DateTime]::UtcNow
    }
}
Write-Host "Synced Flutter engine $engineVersion and Release AAR to $outDir"
[pscustomobject]@{ AndroidSdk = $AndroidSdk; JavaHome = $JavaHome }
