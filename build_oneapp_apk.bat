@echo off
cd /d C:\Applications\OneApp\flutter_app
flutter build apk --release
set SRC=build\app\outputs\flutter-apk\app-release.apk
set DST=build\app\outputs\flutter-apk\oneapp.apk
if exist "%SRC%" (
  copy /Y "%SRC%" "%DST%" >nul
  echo APK generato: %CD%\%DST%
) else (
  echo Errore: file APK non trovato in %SRC%
  exit /b 1
)
