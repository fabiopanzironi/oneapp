param([switch]$Install)
$ErrorActionPreference = 'Stop'
Push-Location $PSScriptRoot
try {
    if (-not (Test-Path 'pubspec.yaml')) {
        throw 'Eseguire lo script dalla cartella del progetto Flutter.'
    }
    Get-Command flutter -ErrorAction Stop | Out-Null
    $before = 'build\app\outputs\flutter-apk\app-release.apk'
    $previousSize = $null
    if (Test-Path $before) {
        $previousSize = (Get-Item $before).Length
    }
    & flutter pub get
    if ($LASTEXITCODE -ne 0) { throw 'flutter pub get non riuscito.' }

    # Solo ARM64 e nessun offset automatico del versionCode per ABI.
    & flutter build apk --release --split-per-abi --target-platform=android-arm64 '-P' 'force-version-code-ignoring-abi=true'
    if ($LASTEXITCODE -ne 0) { throw 'Compilazione non riuscita.' }
    $apk = 'build\app\outputs\flutter-apk\app-arm64-v8a-release.apk'
    if (-not (Test-Path $apk)) { throw "APK ARM64 non trovato: $apk" }

    # Controllo dell'APK firmato, senza modificarlo.
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $zip = [IO.Compression.ZipFile]::OpenRead((Resolve-Path $apk).Path)
    try {
        $libs = @($zip.Entries | Where-Object { $_.FullName -match '^lib/([^/]+)/[^/]+\.so$' })
        if ($libs.Count -eq 0) { throw 'Nessuna libreria nativa trovata.' }
        $other = @($libs | Where-Object { $_.FullName -notmatch '^lib/arm64-v8a/' })
        if ($other.Count -gt 0) { throw 'APK non solo ARM64: verificare la configurazione ABI.' }
        if (-not ($libs | Where-Object { $_.FullName -eq 'lib/arm64-v8a/libflutter.so' })) {
            throw 'Manca il motore Flutter ARM64.'
        }
        if (-not ($zip.Entries | Where-Object { $_.FullName -eq 'assets/vosk-model-small-it-0.22.zip' })) {
            throw 'Il modello italiano Vosk offline non e presente nell APK.'
        }
        $nativeOriginal = ($libs | Measure-Object -Property Length -Sum).Sum
        $nativeCompressed = ($libs | Measure-Object -Property CompressedLength -Sum).Sum
        Write-Host ('Librerie native: {0:N1} MB non compresse / {1:N1} MB compresse' -f ($nativeOriginal / 1000000), ($nativeCompressed / 1000000))
        if ($nativeCompressed -ge $nativeOriginal) {
            Write-Warning 'La compressione delle librerie native non risulta efficace.'
        }
    } finally { $zip.Dispose() }
    $size = (Get-Item $apk).Length
    Write-Host ('APK compatto: {0:N1} MB' -f ($size / 1000000))
    if ($previousSize) {
        Write-Host ('APK universale precedente: {0:N1} MB; risparmio: {1:N1} MB' -f ($previousSize / 1000000), (($previousSize - $size) / 1000000))
    }
    Write-Host (Resolve-Path $apk).Path
    if ($Install) {
        Get-Command adb -ErrorAction Stop | Out-Null
        $abi = (& adb shell getprop ro.product.cpu.abilist)
        if ($LASTEXITCODE -ne 0 -or ($abi -join ',') -notmatch '(^|,)arm64-v8a(,|$)') {
            throw 'Dispositivo non rilevato o non compatibile ARM64. Nessuna installazione.'
        }
        & adb install -r $apk
        if ($LASTEXITCODE -ne 0) {
            throw 'Installazione non riuscita. Non disinstallare la versione esistente.'
        }
        Write-Host 'Installazione completata.'
    }
} finally {
    Pop-Location
}
