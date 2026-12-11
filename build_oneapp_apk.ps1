Set-Location "C:\Applications\OneApp\flutter_app"
flutter build apk --release
$src = "build\app\outputs\flutter-apk\app-release.apk"
$dst = "build\app\outputs\flutter-apk\oneapp.apk"
if (Test-Path $src) {
  Copy-Item -Path $src -Destination $dst -Force
  Write-Host "APK generato: $(Resolve-Path $dst)"
} else {
  Write-Error "File APK non trovato in $src"
  exit 1
}
