# Ainapp - File aggiornati per test locale con Firebase Emulator

## Contenuto dello ZIP
- `lib/services/registration_service.dart`: aggiornato per supportare l'emulatore locale tramite `--dart-define=AINAPP_USE_EMULATOR=true` (in `kDebugMode`).
- `firebase_functions/index.js`: aggiornato per leggere le variabili da `.env.local` (`process.loadEnvFile` / `process.env`) invece di `defineSecret`.

## Come applicarli
1. Estrai lo ZIP nella cartella del progetto `C:\Applications\OneApp\flutter_app\` sovrascrivendo i due file (non include né sovrascrive `.env.local`).
2. Assicurati che l'emulatore sia avviato:
   ```powershell
   firebase emulators:start --only functions
   ```
3. Avvia Flutter puntando all'emulatore locale:
   ```powershell
   flutter run --dart-define=AINAPP_USE_EMULATOR=true
   ```
   (Per dispositivo fisico Android, aggiungi `--dart-define=AINAPP_EMULATOR_HOST=<IP_LAN_DEL_PC>`; per desktop/web/iOS simulator usa `127.0.0.1`.)
