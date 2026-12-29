# Build Mongez (مُنجِز) Native Windows 11 64-bit Desktop App
# Prerequisite (one-time, requires Admin):
#   1. Enable Windows Developer Mode: start ms-settings:developers
#   2. Install Visual Studio Build Tools C++ workload:
#      winget install Microsoft.VisualStudio.2022.BuildTools --override "--wait --passive --add Microsoft.VisualStudio.Workload.VCTools --includeRecommended"
$ErrorActionPreference = "Stop"
$env:PATH = "$env:USERPROFILE\dev\flutter\bin;$env:PATH"

Push-Location "$PSScriptRoot\mongez_app"
try {
    flutter pub get
    flutter build windows --release
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
    $outDir = "$PSScriptRoot\releases\Mongez-Windows-x64"
    if (Test-Path $outDir) { Remove-Item $outDir -Recurse -Force }
    New-Item -ItemType Directory -Force -Path $outDir | Out-Null
    Copy-Item "build\windows\x64\runner\Release\*" $outDir -Recurse -Force
    Write-Host "`nSUCCESS! Mongez Windows 11 x64 ready:" -ForegroundColor Green
    Write-Host "  $outDir\mongez.exe" -ForegroundColor Cyan
} finally {
    Pop-Location
}
