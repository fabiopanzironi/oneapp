# Ainapp - Passaggio 4: crea android/key.properties.
# Eseguire dal progetto Flutter. Non modifica build.gradle.kts.
[CmdletBinding()]
param([string]$ProjectPath = (Get-Location).Path)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

function ConvertFrom-Secret([Security.SecureString]$Secret) {
    $ptr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($Secret)
    try { [Runtime.InteropServices.Marshal]::PtrToStringBSTR($ptr) }
    finally { [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($ptr) }
}

function ConvertTo-JavaPropertyValue([string]$Value) {
    $sb = New-Object Text.StringBuilder
    foreach ($ch in $Value.ToCharArray()) {
        $n = [int]$ch
        if ($n -lt 33 -or $n -gt 126 -or $n -eq 92 -or
            $n -eq 61 -or $n -eq 58 -or $n -eq 35 -or $n -eq 33) {
            [void]$sb.Append(('\u{0:X4}' -f $n))
        } else {
            [void]$sb.Append($ch)
        }
    }
    $sb.ToString()
}

try {
    $root = (Resolve-Path -LiteralPath $ProjectPath).Path
    if (-not (Test-Path -LiteralPath (Join-Path $root 'pubspec.yaml') -PathType Leaf) -or
        -not (Test-Path -LiteralPath (Join-Path $root 'android/app/build.gradle.kts') -PathType Leaf)) {
        throw 'Avvia lo script dalla cartella principale del progetto Flutter (dove si trova pubspec.yaml).'
    }

    $keystore = Join-Path $env:USERPROFILE 'Ainapp-firma/ainapp-release.jks'
    if (-not (Test-Path -LiteralPath $keystore -PathType Leaf)) {
        throw "Certificato non trovato: $keystore"
    }
    $target = Join-Path $root 'android/key.properties'
    if (Test-Path -LiteralPath $target) {
        Write-Host "Il file esiste gia: $target" -ForegroundColor Yellow
        Write-Host 'Non e stato modificato. Controllalo prima di procedere.'
        exit 0
    }

    Write-Host 'AINAPP - Configurazione della firma Android' -ForegroundColor Cyan
    Write-Host "Progetto: $root"
    Write-Host "Certificato: $keystore"
    $store = Read-Host 'Password del keystore' -AsSecureString
    if ($store.Length -eq 0) { throw 'La password non puo essere vuota.' }
    $key = Read-Host 'Password della chiave (Invio se uguale alla precedente)' -AsSecureString
    if ($key.Length -eq 0) { $key = $store }

    $utf8 = New-Object Text.UTF8Encoding($false)
    $ignore = Join-Path $root '.gitignore'
    $rules = @('/android/key.properties', '*.jks', '*.keystore')
    $existing = @()
    if (Test-Path -LiteralPath $ignore -PathType Leaf) {
        $existing = @(Get-Content -LiteralPath $ignore)
    }
    $missing = @($rules | Where-Object { $_ -notin $existing })
    if ($missing.Count -gt 0) {
        $addition = [Environment]::NewLine + '# Ainapp - firma Android' + [Environment]::NewLine +
            ($missing -join [Environment]::NewLine) + [Environment]::NewLine
        [IO.File]::AppendAllText($ignore, $addition, $utf8)
    }

    $storeValue = ConvertTo-JavaPropertyValue (ConvertFrom-Secret $store)
    $keyValue = ConvertTo-JavaPropertyValue (ConvertFrom-Secret $key)
    $storeFile = ConvertTo-JavaPropertyValue ($keystore.Replace('\','/'))
    $lines = @(
        ('storePassword=' + $storeValue)
        ('keyPassword=' + $keyValue)
        'keyAlias=ainapp'
        ('storeFile=' + $storeFile)
    )

    # CreateNew impedisce di sovrascrivere una configurazione esistente.
    $stream = [IO.File]::Open($target, [IO.FileMode]::CreateNew, [IO.FileAccess]::Write, [IO.FileShare]::None)
    try {
        $writer = New-Object IO.StreamWriter($stream, $utf8)
        try { $writer.WriteLine(($lines -join [Environment]::NewLine)) }
        finally { $writer.Dispose() }
    } finally { $stream.Dispose() }

    Write-Host ''
    Write-Host "OK: creato $target" -ForegroundColor Green
    Write-Host 'Regole .gitignore verificate.'
    Write-Host 'Nessuna modifica a build.gradle.kts.'
    Write-Host 'Non condividere key.properties: contiene le password.'
} catch {
    Write-Host ("ERRORE: " + $_.Exception.Message) -ForegroundColor Red
    exit 1
} finally {
    Remove-Variable store,key,storeValue,keyValue,lines -ErrorAction SilentlyContinue
}
