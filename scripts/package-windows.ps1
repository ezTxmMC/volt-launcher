# Packages one Windows target (win-x64 or win-arm64) into a portable .zip and an NSIS .exe installer.
# Usage: pwsh scripts/package-windows.ps1 -Target win-x64 -Version 0.3.0 -Binary dist/win-x64/volt-launcher.exe -OutDir upload

param(
    [Parameter(Mandatory = $true)]
    [ValidateSet("win-x64", "win-arm64")]
    [string]$Target,

    [Parameter(Mandatory = $true)]
    [string]$Version,

    [Parameter(Mandatory = $true)]
    [string]$Binary,

    [Parameter(Mandatory = $true)]
    [string]$OutDir
)

$ErrorActionPreference = "Stop"
$CleanVersion = $Version.TrimStart("v")
$Root = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
$BinaryPath = (Resolve-Path $Binary).Path
New-Item -ItemType Directory -Force -Path $OutDir | Out-Null
$OutAbs = (Resolve-Path $OutDir).Path

$Stage = Join-Path ([System.IO.Path]::GetTempPath()) ("volt-win-stage-" + [System.Guid]::NewGuid().ToString("N"))
New-Item -ItemType Directory -Force -Path $Stage | Out-Null

try {
    Copy-Item $BinaryPath (Join-Path $Stage "volt-launcher.exe")
    Copy-Item -Recurse (Join-Path $Root "public") (Join-Path $Stage "public")
    Copy-Item -Recurse (Join-Path $Root "news") (Join-Path $Stage "news")
    Copy-Item (Join-Path $Root "packaging\windows\voltlauncher.ico") (Join-Path $Stage "voltlauncher.ico")

    $ZipOut = Join-Path $OutAbs "VoltLauncher-$CleanVersion-$Target.zip"
    if (Test-Path $ZipOut) { Remove-Item $ZipOut -Force }
    Compress-Archive -Path (Join-Path $Stage "*") -DestinationPath $ZipOut -CompressionLevel Optimal
    Write-Host "created $ZipOut"

    $ExeOut = Join-Path $OutAbs "VoltLauncher-$CleanVersion-$Target.exe"
    $IconFile = Join-Path $Root "packaging\windows\voltlauncher.ico"
    $NsiScript = Join-Path $Root "packaging\windows\installer.nsi"
    $Makensis = (Get-Command makensis -ErrorAction SilentlyContinue)
    if (-not $Makensis) {
        $Fallback = "C:\Program Files (x86)\NSIS\makensis.exe"
        if (Test-Path $Fallback) {
            $Makensis = $Fallback
        } else {
            throw "makensis not found on PATH or at $Fallback"
        }
    } else {
        $Makensis = $Makensis.Source
    }

    & $Makensis "/DAPP_VERSION=$CleanVersion" "/DSTAGE_DIR=$Stage" "/DICON_FILE=$IconFile" "/DOUT_FILE=$ExeOut" $NsiScript
    if ($LASTEXITCODE -ne 0) {
        throw "makensis failed with exit code $LASTEXITCODE"
    }
    Write-Host "created $ExeOut"
} finally {
    Remove-Item -Recurse -Force $Stage -ErrorAction SilentlyContinue
}
