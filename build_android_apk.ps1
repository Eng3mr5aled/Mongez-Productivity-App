# Build Mongez (مُنجِز) Release Android APK for Phone & Samsung Tab
$ErrorActionPreference = "Stop"
$env:JAVA_HOME = "$env:USERPROFILE\dev\jdk17"
$env:ANDROID_HOME = "$env:LOCALAPPDATA\Android\Sdk"
$env:ANDROID_SDK_ROOT = $env:ANDROID_HOME
$env:PATH = "$env:JAVA_HOME\bin;$env:USERPROFILE\dev\flutter\bin;$env:ANDROID_HOME\platform-tools;$env:PATH"

Push-Location "$PSScriptRoot\mongez_app"
try {
    flutter build apk --release --no-pub
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
    $outDir = "$PSScriptRoot\releases"
    New-Item -ItemType Directory -Force -Path $outDir | Out-Null
    Copy-Item "build\app\outputs\flutter-apk\app-release.apk" "$outDir\Mongez-Android.apk" -Force
    Write-Host "`nSUCCESS! Ready to install on Android Phone & Samsung Tab:" -ForegroundColor Green
    Write-Host "  $outDir\Mongez-Android.apk" -ForegroundColor Cyan
} finally {
    Pop-Location
}
