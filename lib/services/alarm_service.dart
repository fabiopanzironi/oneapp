import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;
import '../models/scadenza.dart';
import 'database_helper.dart';

class GruppoSveglieOrario {
  final String ora;
  final List<Scadenza> scadenze;

  const GruppoSveglieOrario({
    required this.ora,
    required this.scadenze,
  });

  int get count => scadenze.length;
  int get scaduteCount => scadenze.where((s) => s.isScaduta).length;
}

class AlarmService {
  AlarmService._();
  static final AlarmService instance = AlarmService._();

  static const String _prefRepeatExpiredKey = 'oneapp_repeat_expired_alarms_v1';
  static const String _prefMultiAlertStartupKey = 'oneapp_multi_alarm_startup_v1';

  final FlutterLocalNotificationsPlugin _plugin = FlutterLocalNotificationsPlugin();
  bool _initialized = false;
  bool _tzInitialized = false;

  Future<bool> getRipetiSveglieScadute() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_prefRepeatExpiredKey) ?? true;
  }

  Future<void> setRipetiSveglieScadute(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_prefRepeatExpiredKey, value);
    await syncAllAlarmsFromDb();
  }

  Future<bool> getAllertaMultiplaAvvio() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_prefMultiAlertStartupKey) ?? true;
  }

  Future<void> setAllertaMultiplaAvvio(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_prefMultiAlertStartupKey, value);
  }

  Future<void> init() async {
    if (_initialized || kIsWeb) return;
    try {
      if (!_tzInitialized) {
        tzdata.initializeTimeZones();
        _tzInitialized = true;
      }
      const androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');
      const darwinSettings = DarwinInitializationSettings();
      const initSettings = InitializationSettings(
        android: androidSettings,
        iOS: darwinSettings,
        macOS: darwinSettings,
      );
      await _plugin.initialize(initSettings);
      final androidImpl = _plugin
          .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      await androidImpl?.requestNotificationsPermission();
      _initialized = true;
    } catch (_) {
      _initialized = false;
    }
  }

  AndroidNotificationDetails _buildAndroidDetails({String? groupKey}) {
    return AndroidNotificationDetails(
      'oneapp_scadenze_channel',
      'Scadenze e Sveglie OneApp',
      channelDescription: 'Notifiche e sveglie per scadenze, ritardi e attività',
      importance: Importance.max,
      priority: Priority.high,
      playSound: true,
      groupKey: groupKey,
    );
  }

  NotificationDetails _buildNotificationDetails({String? groupKey}) {
    return NotificationDetails(
      android: _buildAndroidDetails(groupKey: groupKey),
      iOS: const DarwinNotificationDetails(presentAlert: true, presentSound: true),
      macOS: const DarwinNotificationDetails(presentAlert: true, presentSound: true),
    );
  }

  int _notificationIdFor(int scadenzaId, {int offset = 0}) {
    return scadenzaId * 10 + offset;
  }

  TimeOfDay _parseOraSveglia(String raw) {
    final parts = raw.trim().split(':');
    final h = parts.isNotEmpty ? (int.tryParse(parts[0]) ?? 9) : 9;
    final m = parts.length > 1 ? (int.tryParse(parts[1]) ?? 0) : 0;
    return TimeOfDay(hour: h.clamp(0, 23), minute: m.clamp(0, 59));
  }

  String _normalizeOra(String raw) {
    final t = _parseOraSveglia(raw);
    return '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
  }

  Future<void> scheduleAlarmForScadenza(
    Scadenza s, {
    bool? ripetiScaduteOverride,
  }) async {
    if (kIsWeb || s.id == null) return;
    try {
      await init();
      await cancelAlarmForScadenza(s.id!);
      if (!s.attiva || s.eseguita) return;

      final ripetiScadute = ripetiScaduteOverride ?? await getRipetiSveglieScadute();
      final details = _buildNotificationDetails(groupKey: 'oneapp_alarms_${_normalizeOra(s.oraSveglia)}');
      final now = tz.TZDateTime.now(tz.local);
      final ora = _parseOraSveglia(s.oraSveglia);

      // 1) Se scaduta (anche da più giorni) e aveva la sveglia attiva -> ripeti ogni giorno a quell'orario
      if (s.svegliaAttiva && s.isScaduta && ripetiScadute) {
        var nextDaily = tz.TZDateTime(
          tz.local,
          now.year,
          now.month,
          now.day,
          ora.hour,
          ora.minute,
        );
        if (!nextDaily.isAfter(now)) {
          nextDaily = nextDaily.add(const Duration(days: 1));
        }
        final ritardo = s.giorniRitardo;
        final ritardoTxt = ritardo == 1 ? 'scaduta da 1 giorno' : 'scaduta da $ritardo giorni';

        await _plugin.zonedSchedule(
          _notificationIdFor(s.id!, offset: 2),
          'Allarme scaduto: ${s.titolo}',
          'Attività $ritardoTxt • Sveglia ore ${_normalizeOra(s.oraSveglia)}',
          nextDaily,
          details,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          uiLocalNotificationDateInterpretation:
              UILocalNotificationDateInterpretation.absoluteTime,
          matchDateTimeComponents: DateTimeComponents.time,
        );
        return;
      }

      // 2) Sveglia alla data/ora di scadenza (oggi o futura)
      if (s.svegliaAttiva) {
        final targetDt = tz.TZDateTime(
          tz.local,
          s.dataScadenza.year,
          s.dataScadenza.month,
          s.dataScadenza.day,
          ora.hour,
          ora.minute,
        );
        if (targetDt.isAfter(now)) {
          await _plugin.zonedSchedule(
            _notificationIdFor(s.id!, offset: 0),
            'Scadenza: ${s.titolo}',
            '${s.categoria}${s.importo != null ? ' • ${s.importoFormattato}' : ''} • Ore ${_normalizeOra(s.oraSveglia)}',
            targetDt,
            details,
            androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
            uiLocalNotificationDateInterpretation:
                UILocalNotificationDateInterpretation.absoluteTime,
          );
        }
      }

      // 3) Promemoria anticipato
      if (s.svegliaAnticipoAttiva) {
        final baseScad = DateTime(
          s.dataScadenza.year,
          s.dataScadenza.month,
          s.dataScadenza.day,
          ora.hour,
          ora.minute,
        );
        final anticipoRaw = baseScad.subtract(Duration(minutes: s.minutiAnticipoSveglia));
        final anticipoDt = tz.TZDateTime(
          tz.local,
          anticipoRaw.year,
          anticipoRaw.month,
          anticipoRaw.day,
          anticipoRaw.hour,
          anticipoRaw.minute,
        );
        if (anticipoDt.isAfter(now)) {
          await _plugin.zonedSchedule(
            _notificationIdFor(s.id!, offset: 1),
            'Promemoria: ${s.titolo}',
            'In scadenza il ${s.dataScadenza.day.toString().padLeft(2, '0')}/${s.dataScadenza.month.toString().padLeft(2, '0')}/${s.dataScadenza.year}',
            anticipoDt,
            details,
            androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
            uiLocalNotificationDateInterpretation:
                UILocalNotificationDateInterpretation.absoluteTime,
          );
        }
      }
    } catch (_) {}
  }

  Future<void> cancelAlarmForScadenza(int scadenzaId) async {
    if (kIsWeb) return;
    try {
      await _plugin.cancel(_notificationIdFor(scadenzaId, offset: 0));
      await _plugin.cancel(_notificationIdFor(scadenzaId, offset: 1));
      await _plugin.cancel(_notificationIdFor(scadenzaId, offset: 2));
    } catch (_) {}
  }

  /// Rileva le sveglie attive per oggi (comprese le scadute con allarme quotidiano) raggruppate per orario.
  List<GruppoSveglieOrario> raggruppaSveglieAttiveOggiPerOrario(
    List<Scadenza> scadenze, {
    bool ripetiScadute = true,
  }) {
    final now = DateTime.now();
    final oggi = DateTime(now.year, now.month, now.day);

    final rilevanti = scadenze.where((s) {
      if (s.eseguita || !s.attiva || !s.svegliaAttiva) return false;
      final d = DateTime(s.dataScadenza.year, s.dataScadenza.month, s.dataScadenza.day);
      final isOggi = d.year == oggi.year && d.month == oggi.month && d.day == oggi.day;
      final isScadutaConRipetizione = d.isBefore(oggi) && ripetiScadute;
      return isOggi || isScadutaConRipetizione;
    }).toList();

    final Map<String, List<Scadenza>> byOra = {};
    for (final s in rilevanti) {
      final key = _normalizeOra(s.oraSveglia);
      byOra.putIfAbsent(key, () => []).add(s);
    }

    final gruppi = byOra.entries.map((entry) {
      final list = List<Scadenza>.from(entry.value)
        ..sort((a, b) => a.dataScadenza.compareTo(b.dataScadenza));
      return GruppoSveglieOrario(ora: entry.key, scadenze: list);
    }).toList()
      ..sort((a, b) => a.ora.compareTo(b.ora));

    return gruppi;
  }

  Future<void> syncAllAlarmsFromDb() async {
    try {
      final scadenze = await DatabaseHelper.instance.getAllScadenze();
      final ripetiScadute = await getRipetiSveglieScadute();

      if (!kIsWeb) {
        await init();
        for (final s in scadenze) {
          if (s.id == null) continue;
          if (!s.attiva || s.eseguita) {
            await cancelAlarmForScadenza(s.id!);
          } else {
            await scheduleAlarmForScadenza(s, ripetiScaduteOverride: ripetiScadute);
          }
        }
      }
    } catch (_) {}
  }
}
