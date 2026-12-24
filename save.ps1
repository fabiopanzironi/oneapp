$zipName = "flutter_src_$(Get-Date -Format 'yyyyMMdd_HHmm').zip"
$excludeDirs = @(
  '\\\.dart_tool\\',
  '\\build\\',
  '\\\.git\\',
  '\\\.idea\\',
  '\\\.vscode\\',
  '\\assets\\',
  '\\ios\\Pods\\',
  '\\ios\\\.symlinks\\',
  '\\ios\\Flutter\\ephemeral\\',
  '\\android\\\.gradle\\',
  '\\macos\\Flutter\\ephemeral\\',
  '\\linux\\flutter\\ephemeral\\',
  '\\windows\\flutter\\ephemeral\\'
)
$excludeRegex = ($excludeDirs -join '|')

$tempDir = Join-Path $env:TEMP ("flutter_zip_" + [guid]::NewGuid().ToString())
New-Item -ItemType Directory -Path $tempDir | Out-Null

Get-ChildItem -Recurse -File | Where-Object {
  $_.FullName -notmatch $excludeRegex -and
  $_.Name -notmatch '\.(iml|lock|apk|aab|ipa|xcuserstate|png|jpg|jpeg|webp|gif|svg|ttf|otf|mp3|wav|mp4)$' -and
  $_.Name -ne 'env' -and
  $_.Name -notmatch '^\.env($|\.)' -and
  $_.Name -ne $zipName
} | ForEach-Object {
  $rel = $_.FullName.Substring((Get-Location).Path.Length).TrimStart('\','/')
  $dest = Join-Path $tempDir $rel
  $destDir = Split-Path $dest -Parent
  if (-not (Test-Path $destDir)) { New-Item -ItemType Directory -Path $destDir -Force | Out-Null }
  Copy-Item $_.FullName -Destination $dest
}

Compress-Archive -Path "$tempDir\*" -DestinationPath $zipName -Force
Remove-Item -Recurse -Force $tempDir
Write-Host "Creato: $zipName"