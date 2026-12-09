import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import '../models/scadenza.dart';

class AlarmService {
  AlarmService._();
  static final AlarmService instance = AlarmService._();

  final FlutterLocalNotificationsPlugin _plugin = FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  Future<void> init() async {
    if (_initialized || kIsWeb) return;
    try {
      const androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');
      const darwinSettings = DarwinInitializationSettings();
      const initSettings = InitializationSettings(
        android: androidSettings,
        iOS: darwinSettings,
        macOS: darwinSettings,
      );
      await _plugin.initialize(initSettings);
      _initialized = true;
    } catch (_) {
      // Non blocca il salvataggio su database se il plugin notifiche non è inizializzato su desktop/emulatore
      _initialized = false;
    }
  }

  AndroidNotificationDetails _buildAndroidDetails() {
    return const AndroidNotificationDetails(
      'oneapp_scadenze_channel',
      'Scadenze e Sveglie OneApp',
      channelDescription: 'Notifiche e sveglie per scadenze e attività',
      importance: Importance.max,
      priority: Priority.high,
      playSound: true,
    );
  }

  NotificationDetails _buildNotificationDetails() {
    return NotificationDetails(
      android: _buildAndroidDetails(),
      iOS: const DarwinNotificationDetails(presentAlert: true, presentSound: true),
      macOS: const DarwinNotificationDetails(presentAlert: true, presentSound: true),
    );
  }

  int _notificationIdFor(int scadenzaId, {bool anticipo = false}) {
    return anticipo ? (scadenzaId * 10 + 1) : (scadenzaId * 10);
  }

  Future<void> scheduleAlarmForScadenza(Scadenza s) async {
    if (kIsWeb || s.id == null) return;
    try {
      await init();
      await cancelAlarmForScadenza(s.id!);
      if (!s.attiva || s.eseguita) return;

      final details = _buildNotificationDetails();
      final now = DateTime.now();

      if (s.svegliaAttiva && s.dataScadenza.isAfter(now)) {
        await _plugin.show(
          _notificationIdFor(s.id!, anticipo: false),
          'Scadenza: ${s.titolo}',
          '${s.categoria} • ${s.importoFormattato}',
          details,
        );
      }

      if (s.svegliaAnticipoAttiva) {
        final anticipoDt = s.dataScadenza.subtract(Duration(minutes: s.minutiAnticipoSveglia));
        if (anticipoDt.isAfter(now)) {
          await _plugin.show(
            _notificationIdFor(s.id!, anticipo: true),
            'Promemoria: ${s.titolo}',
            'In scadenza il ${s.dataScadenza.day.toString().padLeft(2, '0')}/${s.dataScadenza.month.toString().padLeft(2, '0')}/${s.dataScadenza.year}',
            details,
          );
        }
      }
    } catch (_) {
      // Ignora errori del plugin notifiche affinché il salvataggio della scadenza vada sempre a buon fine
    }
  }

  Future<void> cancelAlarmForScadenza(int scadenzaId) async {
    if (kIsWeb) return;
    try {
      await _plugin.cancel(_notificationIdFor(scadenzaId, anticipo: false));
      await _plugin.cancel(_notificationIdFor(scadenzaId, anticipo: true));
    } catch (_) {
      // Ignora errori del plugin notifiche
    }
  }

  Future<void> syncAllAlarmsFromDb() async {
    if (kIsWeb) return;
    await init();
  }
}
