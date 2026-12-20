Ainapp - Fix R8 / ProGuard release crash (flutter_local_notifications)

Copia i file mantenendo la struttura delle cartelle all'interno di android/app/:
- android/app/proguard-rules.pro
- android/app/build.gradle.kts

Poi, da C:\Applications\OneApp\flutter_app:
1. Disinstalla Ainapp dal telefono Android.
2. Esegui:
   flutter clean
   flutter run --release
