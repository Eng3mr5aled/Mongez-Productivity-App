# One-time setup to compile Mongez (مُنجِز) into a native Windows 11 64-bit .exe
# Uses official Microsoft tools only (Windows Settings + winget Visual Studio Build Tools).
Write-Host "=== Mongez Windows 11 64-bit Build Setup ===" -ForegroundColor Cyan

Write-Host "`nStep 1: Opening Windows Developer Settings..." -ForegroundColor Yellow
Write-Host "Please toggle 'Developer Mode' ON (required by Flutter Windows plugins)."
Start-Process "ms-settings:developers"
Read-Host "Press ENTER once Developer Mode is turned ON"

Write-Host "`nStep 2: Installing Visual Studio 2022 Build Tools (Desktop C++ workload) via winget..." -ForegroundColor Yellow
winget install --id Microsoft.VisualStudio.2022.BuildTools --exact --accept-package-agreements --accept-source-agreements --override "--wait --passive --add Microsoft.VisualStudio.Workload.VCTools --includeRecommended"

if ($LASTEXITCODE -eq 0) {
    Write-Host "`nStep 3: Building Mongez Windows 11 64-bit release app..." -ForegroundColor Green
    & "$PSScriptRoot\build_windows_app.ps1"
} else {
    Write-Host "`nVisual Studio Build Tools install did not complete (exit $LASTEXITCODE). Re-run after installation finishes." -ForegroundColor Red
}
