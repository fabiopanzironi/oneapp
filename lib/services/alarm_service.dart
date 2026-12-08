import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;
import '../models/scadenza.dart';
import 'database_helper.dart';

class AlarmService {
  AlarmService._();
  static final AlarmService instance = AlarmService._();

  final FlutterLocalNotificationsPlugin _plugin = FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  bool get _isAndroid => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  Future<void> init() async {
    if (_initialized) return;
    if (!_isAndroid) {
      _initialized = true;
      return;
    }

    tz.initializeTimeZones();
    try {
      tz.setLocalLocation(tz.getLocation('Europe/Rome'));
    } catch (_) {
      tz.setLocalLocation(tz.UTC);
    }

    const androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');
    const initSettings = InitializationSettings(android: androidSettings);
    await _plugin.initialize(initSettings);

    final androidImpl = _plugin
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    await androidImpl?.requestNotificationsPermission();
    await androidImpl?.requestExactAlarmsPermission();

    _initialized = true;
  }

  DateTime _parseDateWithTime(DateTime day, String hhMm) {
    final parts = hhMm.split(':');
    final hour = parts.isNotEmpty ? (int.tryParse(parts[0]) ?? 9) : 9;
    final minute = parts.length > 1 ? (int.tryParse(parts[1]) ?? 0) : 0;
    return DateTime(day.year, day.month, day.day, hour, minute);
  }

  String _formatAnticipoLabel(int minuti) {
    if (minuti < 60) {
      return 'tra $minuti minuti';
    }
    if (minuti % 1440 == 0) {
      final giorni = minuti ~/ 1440;
      return giorni == 1 ? 'domani' : 'tra $giorni giorni';
    }
    if (minuti % 60 == 0) {
      final ore = minuti ~/ 60;
      return ore == 1 ? 'tra 1 ora' : 'tra $ore ore';
    }
    final giorni = (minuti / 1440).round();
    return giorni <= 1 ? 'domani' : 'tra $giorni giorni';
  }

  AndroidNotificationDetails _buildAndroidDetails() {
    return const AndroidNotificationDetails(
      'oneapp_scadenze_channel',
      'Sveglie Scadenze OneApp',
      channelDescription: 'Notifiche e sveglie per le scadenze programmate',
      importance: Importance.max,
      priority: Priority.high,
      playSound: true,
      enableVibration: true,
      category: AndroidNotificationCategory.alarm,
      fullScreenIntent: true,
    );
  }

  Future<void> _scheduleSingleAlarm({
    required int notifId,
    required DateTime when,
    required String title,
    required String body,
  }) async {
    final now = DateTime.now();
    if (!when.isAfter(now)) return;
    final tzScheduled = tz.TZDateTime.from(when, tz.local);
    final details = NotificationDetails(android: _buildAndroidDetails());
    await _plugin.zonedSchedule(
      notifId,
      title,
      body,
      tzScheduled,
      details,
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
    );
  }

  Future<void> scheduleAlarmForScadenza(Scadenza s) async {
    await init();
    if (!_isAndroid || s.id == null) return;

    final baseId = s.id!;
    final preavvisoId = baseId + 500000;
    await cancelAlarmForScadenza(baseId);

    if (!s.attiva || s.eseguita) return;

    final scadenzaDt = _parseDateWithTime(s.dataScadenza, s.oraSveglia);

    // Sveglia 1: promemoria anticipato calcolato da minutiAnticipoSveglia
    if (s.svegliaAnticipoAttiva) {
      final minuti = s.minutiAnticipoSveglia < 1 ? 1440 : s.minutiAnticipoSveglia;
      final preavvisoDt = scadenzaDt.subtract(Duration(minutes: minuti));
      final labelAnticipo = _formatAnticipoLabel(minuti);
      await _scheduleSingleAlarm(
        notifId: preavvisoId,
        when: preavvisoDt,
        title: 'Promemoria scadenza ($labelAnticipo): ${s.titolo}',
        body: '${s.categoria} • ${s.importoFormattato}',
      );
    }

    // Sveglia 2: giorno di scadenza all'orario scelto
    if (s.svegliaAttiva) {
      await _scheduleSingleAlarm(
        notifId: baseId,
        when: scadenzaDt,
        title: 'Scadenza: ${s.titolo}',
        body: '${s.categoria} • ${s.importoFormattato}',
      );
    }
  }

  Future<void> cancelAlarmForScadenza(int id) async {
    if (!_isAndroid) return;
    await _plugin.cancel(id);
    await _plugin.cancel(id + 500000);
    await _plugin.cancel(id + 100000);
  }

  Future<void> syncAllAlarmsFromDb() async {
    await init();
    if (!_isAndroid) return;

    final scadenze = await DatabaseHelper.instance.getAllScadenze();
    final now = DateTime.now();

    for (final s in scadenze) {
      if (s.id == null) continue;
      if (!s.attiva || s.eseguita) {
        await cancelAlarmForScadenza(s.id!);
        continue;
      }

      if (!s.svegliaAttiva) {
        await _plugin.cancel(s.id!);
      } else {
        final target = _parseDateWithTime(s.dataScadenza, s.oraSveglia);
        if (!target.isAfter(now) &&
            s.dataScadenza.year == now.year &&
            s.dataScadenza.month == now.month &&
            s.dataScadenza.day == now.day) {
          await _showImmediateAlert(s);
        } else if (target.isAfter(now)) {
          await scheduleAlarmForScadenza(s);
        }
      }

      if (!s.svegliaAnticipoAttiva) {
        await _plugin.cancel(s.id! + 500000);
      } else {
        await scheduleAlarmForScadenza(s);
      }
    }
  }

  Future<void> _showImmediateAlert(Scadenza s) async {
    if (!_isAndroid || s.id == null) return;
    final details = NotificationDetails(android: _buildAndroidDetails());
    await _plugin.show(
      s.id! + 100000,
      'Scadenza di oggi: ${s.titolo}',
      '${s.categoria} • ${s.importoFormattato}',
      details,
    );
  }
}