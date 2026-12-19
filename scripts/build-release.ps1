[CmdletBinding()]
param(
    [string]$AndroidSdk,
    [string]$JavaHome,
    [string]$NdkPath,
    [switch]$SkipFlutterBuild,
    [switch]$SkipChecks
)

$ErrorActionPreference = 'Stop'
$repoRoot = Split-Path $PSScriptRoot -Parent
$projectDir = Join-Path $repoRoot 'src\ReSDW.Launcher'
$project = Join-Path $projectDir 'ReSDW.Launcher.csproj'
$signingProps = Join-Path $projectDir 'signing.local.props'
if (-not (Test-Path $signingProps)) {
    throw "Missing release signing config: $signingProps. Copy signing.local.props.example and configure your release .jks keystore."
}

$tools = & (Join-Path $repoRoot 'src\flutter-ui\sync_to_launcher.ps1') @PSBoundParameters

& dotnet build $project -c Release "-p:AndroidSdkDirectory=$($tools.AndroidSdk)" "-p:JavaSdkDirectory=$($tools.JavaHome)"
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

$apk = Get-ChildItem -LiteralPath (Join-Path $projectDir 'bin\Release') -Filter '*-Signed.apk' -File -Recurse |
    Sort-Object LastWriteTimeUtc -Descending |
    Select-Object -First 1
if (-not $apk) { throw 'The Release build did not produce a signed APK.' }

Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem

function Get-ZipEntrySha256($file, $entryName) {
    $zip = [System.IO.Compression.ZipFile]::OpenRead($file)
    try {
        $entry = $zip.GetEntry($entryName)
        if (-not $entry) { throw "Missing $entryName in $file" }
        $stream = $entry.Open()
        $sha = [System.Security.Cryptography.SHA256]::Create()
        try {
            return [BitConverter]::ToString($sha.ComputeHash($stream)).Replace('-', '').ToLowerInvariant()
        }
        finally {
            $sha.Dispose()
            $stream.Dispose()
        }
    }
    finally {
        $zip.Dispose()
    }
}

$aar = Join-Path $projectDir 'ThirdParty\flutter\flutter_release.aar'
$aarHash = Get-ZipEntrySha256 $aar 'jni/arm64-v8a/libapp.so'
$apkHash = Get-ZipEntrySha256 $apk.FullName 'lib/arm64-v8a/libapp.so'
if ($aarHash -ne $apkHash) {
    throw "libapp.so SHA256 mismatch. AAR=$aarHash APK=$apkHash"
}
$apkSha = (Get-FileHash -Path $apk.FullName -Algorithm SHA256).Hash.ToLowerInvariant()
Write-Host "Signed APK $($apk.FullName)"
Write-Host "APK SizeBytes $($apk.Length)"
Write-Host "APK SHA256 $apkSha"
Write-Host "Verified libapp.so SHA256 $apkHash"
