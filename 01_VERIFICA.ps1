param([switch]$BuildRelease)
$ErrorActionPreference = 'Stop'
Set-Location $PSScriptRoot

function Run-Flutter {
    param([string[]]$Arguments)
    & flutter @Arguments
    if ($LASTEXITCODE -ne 0) {
        throw "Flutter ha restituito un errore: flutter $($Arguments -join ' ')"
    }
}

if (-not (Test-Path '.\pubspec.yaml')) { throw 'pubspec.yaml principale mancante.' }
if ((Get-Content '.\pubspec.yaml' -Raw) -notmatch '(?m)^name:\s*ainapp\s*$') {
    throw 'pubspec.yaml principale errato: deve contenere name: ainapp.'
}
if ((Get-Content '.\ainapp_android_alerts\pubspec.yaml' -Raw) -notmatch '(?m)^name:\s*ainapp_android_alerts\s*$') {
    throw 'pubspec.yaml del plugin errato.'
}
if ((Test-Path '.\android\build.gradle') -or (Test-Path '.\android\src')) {
    throw 'Trovata una vecchia copia del plugin dentro android. Estrai in una cartella nuova.'
}

Run-Flutter -Arguments @('pub', 'get')
$config = Get-Content '.\.dart_tool\package_config.json' -Raw | ConvertFrom-Json
$names = $config.packages.name
foreach ($p in @('ainapp','ainapp_android_alerts','intl','sqflite','flutter_local_notifications','flutter_test')) {
    if ($names -notcontains $p) { throw "Dipendenza non risolta: $p" }
}
Write-Host 'Dipendenze verificate: package ainapp e plugin correttamente risolti.' -ForegroundColor Green
Run-Flutter -Arguments @('analyze')
Run-Flutter -Arguments @('test')

if ($BuildRelease) {
    if (-not (Test-Path '.\android\key.properties')) {
        throw 'Copia android/key.properties dalla tua copia privata e verifica il percorso del keystore esistente.'
    }
    Run-Flutter -Arguments @('build','appbundle','--release')
    $aab = '.\build\app\outputs\bundle\release\app-release.aab'
    if (-not (Test-Path $aab)) { throw 'Bundle non trovato.' }
    Write-Host "Bundle: $((Resolve-Path $aab).Path)" -ForegroundColor Green
}
