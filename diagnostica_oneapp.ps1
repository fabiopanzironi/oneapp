# Diagnostica, pulizia, verifica build e test post-fix per OneApp
# Eseguire da C:\Applications\oneapp\flutter_app con:
#   powershell -ExecutionPolicy Bypass -File .\diagnostica_oneapp.ps1

$ErrorActionPreference = "Continue"
$projectRoot = Get-Location
$reportFile = Join-Path $projectRoot "diagnostica_oneapp_report.txt"

function Write-Section($title) {
    $line = "=" * 72
    Add-Content -Path $reportFile -Value "`n$line`n$title`n$line"
    Write-Host "`n--- $title ---" -ForegroundColor Cyan
}

function Write-Line($msg) {
    Add-Content -Path $reportFile -Value $msg
    Write-Host $msg
}

"" | Set-Content -Path $reportFile -Encoding UTF8
Write-Line "Data/Ora: $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')"
Write-Line "Cartella corrente: $projectRoot"

Write-Section "1. Verifica file Gradle aggiornati (compileSdk 36 / targetSdk 36 / subprojects)"
foreach ($rel in @("android\build.gradle.kts", "android\app\build.gradle.kts", "android\settings.gradle.kts")) {
    $full = Join-Path $projectRoot $rel
    if (Test-Path $full) {
        Write-Line "=== $rel ==="
        Write-Line (Get-Content -Path $full -Raw)
    } else {
        Write-Line "=== $rel NON TROVATO ==="
    }
}

Write-Section "2. Stop daemon Gradle, flutter clean, flutter pub get"
$androidDir = Join-Path $projectRoot "android"
if (Test-Path (Join-Path $androidDir "gradlew.bat")) {
    Push-Location $androidDir
    try {
        $stopOut = (cmd /c "gradlew.bat --stop 2>&1" | Out-String).Trim()
        Write-Line "GRADLE STOP:`n$stopOut"
    } finally {
        Pop-Location
    }
}

Push-Location $projectRoot
try {
    $cleanOut = (cmd /c "flutter clean 2>&1" | Out-String).Trim()
    Write-Line "FLUTTER CLEAN:`n$cleanOut"

    $pubOut = (cmd /c "flutter pub get 2>&1" | Out-String).Trim()
    Write-Line "FLUTTER PUB GET:`n$pubOut"
} finally {
    Pop-Location
}

Write-Section "3. Verifica task checkDebugAarMetadata (:app e :file_picker)"
if (Test-Path (Join-Path $androidDir "gradlew.bat")) {
    Push-Location $androidDir
    try {
        $aarOut = (cmd /c "gradlew.bat :app:checkDebugAarMetadata :file_picker:checkDebugAarMetadata --stacktrace 2>&1" | Out-String).Trim()
        Write-Line $aarOut
    } finally {
        Pop-Location
    }
}

Write-Section "4. Analisi statica Flutter (flutter analyze)"
Push-Location $projectRoot
try {
    $analyzeOut = (cmd /c "flutter analyze 2>&1" | Out-String).Trim()
    Write-Line $analyzeOut
} finally {
    Pop-Location
}

Write-Section "5. Build APK Debug (flutter build apk --debug)"
Push-Location $projectRoot
try {
    $apkOut = (cmd /c "flutter build apk --debug --stacktrace 2>&1" | Out-String).Trim()
    Write-Line $apkOut
} finally {
    Pop-Location
}

Write-Section "6. Dispositivi collegati (flutter devices)"
Push-Location $projectRoot
try {
    $devOut = (cmd /c "flutter devices 2>&1" | Out-String).Trim()
    Write-Line $devOut
} finally {
    Pop-Location
}

Write-Host "`nReport completo salvato in: $reportFile" -ForegroundColor Green
