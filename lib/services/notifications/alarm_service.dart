import '../../utils/in_flight.dart';
import '../../utils/attivita_form_utils.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;
import '../../models/scadenza.dart';
import '../database/database_helper.dart';

part 'alarm_groups.dart';
part 'alarm_message_text.dart';
part 'alarm_notification_details.dart';

class AlarmService {
  AlarmService._();
  static final AlarmService instance = AlarmService._();

  static const String _prefRepeatExpiredKey = 'oneapp_repeat_expired_alarms_v1';
  static const String _prefMultiAlertStartupKey = 'oneapp_multi_alarm_startup_v1';

  final FlutterLocalNotificationsPlugin _plugin = FlutterLocalNotificationsPlugin();
  final _initializing = InFlight<void>();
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

  Future<void> init() =>
      _initialized || kIsWeb ? Future<void>.value() : _initializing.run(_init);

  Future<void> _init() async {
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
      final groupKey = 'oneapp_alarms_${_normalizeOra(s.oraSveglia)}';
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

        await _schedule(
          _notificationIdFor(s.id!, offset: 2),
          'Attività scaduta: ${s.titolo}',
          _expiredAlarmBody(s),
          nextDaily,
          groupKey,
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
          await _schedule(
            _notificationIdFor(s.id!, offset: 0),
            'Scadenza: ${s.titolo}',
            _dueAlarmBody(s),
            targetDt,
            groupKey,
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
          await _schedule(
            _notificationIdFor(s.id!, offset: 1),
            'Promemoria: ${s.titolo}',
            _advanceAlarmBody(s),
            anticipoDt,
            groupKey,
          );
        }
      }
    } catch (_) {}
  }

  Future<void> _schedule(
    int id,
    String title,
    String body,
    tz.TZDateTime when,
    String groupKey, {
    DateTimeComponents? matchDateTimeComponents,
  }) async {
    await _plugin.zonedSchedule(
      id,
      title,
      body,
      when,
      _buildNotificationDetails(body: body, groupKey: groupKey),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
      matchDateTimeComponents: matchDateTimeComponents,
    );
  }

  Future<void> cancelAlarmForScadenza(int scadenzaId) async {
    if (kIsWeb) return;
    try {
      await _plugin.cancel(_notificationIdFor(scadenzaId, offset: 0));
      await _plugin.cancel(_notificationIdFor(scadenzaId, offset: 1));
      await _plugin.cancel(_notificationIdFor(scadenzaId, offset: 2));
    } catch (_) {}
  }

  List<GruppoSveglieOrario> raggruppaSveglieAttiveOggiPerOrario(
    List<Scadenza> scadenze, {
    bool ripetiScadute = true,
  }) => _raggruppaSveglie(scadenze, ripetiScadute: ripetiScadute);

  Future<void> syncAllAlarmsFromDb() async {
    if (kIsWeb) return;
    try {
      final scadenze = await DatabaseHelper.instance.getAllScadenze();
      final ripetiScadute = await getRipetiSveglieScadute();

      await init();
      for (final s in scadenze) {
        if (s.id == null) continue;
        if (!s.attiva || s.eseguita) {
          await cancelAlarmForScadenza(s.id!);
        } else {
          await scheduleAlarmForScadenza(s, ripetiScaduteOverride: ripetiScadute);
        }
      }
    } catch (_) {}
  }
}
