import 'dart:convert';

import 'package:flutter/services.dart';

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
  static const String _prefMultiAlertStartupKey =
      'oneapp_multi_alarm_startup_v1';

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  final _initializing = InFlight<void>();
  bool _initialized = false;
  bool _tzInitialized = false;
  static const _native = MethodChannel('ainapp/android_alerts');
  bool get isAndroid =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
  Future<void> _androidQueue = Future<void>.value();
  final ValueNotifier<String?> androidError = ValueNotifier<String?>(null);

  Future<void> _syncAndroid() {
    final task = _androidQueue.then((_) async {
      try {
        await init();
        final all = await DatabaseHelper.instance.getAllScadenze();
        final repeat = await getRipetiSveglieScadute();
        final jobs = <Map<String, dynamic>>[];
        for (final s in all) {
          if (s.id == null || !s.attiva || s.eseguita) continue;
          final time = _parseOraSveglia(s.oraSveglia);
          final due = DateTime(
            s.dataScadenza.year,
            s.dataScadenza.month,
            s.dataScadenza.day,
            time.hour,
            time.minute,
          );
          void add(
            int offset,
            DateTime when,
            String title,
            String body, {
            bool alarm = false,
            bool daily = false,
            bool advance = false,
          }) {
            jobs.add({
              'id': _notificationIdFor(s.id!, offset: offset),
              'activityId': s.id,
              'title': title,
              'body': body,
              'year': when.year,
              'month': when.month,
              'day': when.day,
              'hour': when.hour,
              'minute': when.minute,
              'alarm': alarm,
              'daily': daily,
              if (advance)
                'advanceDue': {
                  'year': due.year,
                  'month': due.month,
                  'day': due.day,
                  'hour': due.hour,
                  'minute': due.minute,
                },
            });
          }

          // Una notifica ordinaria alla scadenza, anche senza sveglia.
          add(3, due, 'Scadenza: ${s.titolo}', _dueAlarmBody(s));
          if (s.svegliaAnticipoAttiva) {
            final when = notificationAdvanceTime(due, s.minutiAnticipoSveglia);
            add(1, when, s.titolo, _advanceAlarmBody(s, when), advance: true);
          }
          if (s.svegliaAttiva) {
            add(
              0,
              due,
              'Sveglia: ${s.titolo}',
              _dueAlarmBody(s),
              alarm: true,
              daily: repeat,
            );
          }
        }
        await _native.invokeMethod<void>('replace', jsonEncode(jobs));
        // Solo dopo che il nuovo scheduler ha accettato i dati.
        final prefs = await SharedPreferences.getInstance();
        if (!(prefs.getBool('ainapp_native_alerts_migrated_v1') ?? false)) {
          await _plugin.cancelAll();
          await prefs.setBool('ainapp_native_alerts_migrated_v1', true);
        }
        androidError.value = null;
      } catch (e) {
        androidError.value = 'Impossibile programmare gli avvisi Android: $e';
        debugPrint(androidError.value);
      }
    });
    _androidQueue = task;
    return task;
  }

  Future<List<Map<String, dynamic>>> pendingAndroidAlarms() async {
    if (!isAndroid) return [];
    try {
      final raw = await _native.invokeMethod<String>('pending');
      return (jsonDecode(raw ?? '[]') as List)
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList();
    } catch (e) {
      debugPrint('Lettura sveglie Android: $e');
      return [];
    }
  }

  Future<void> dismissAndroidAlarms(List<int> ids) async {
    await _native.invokeMethod<void>('dismiss', jsonEncode(ids));
  }

  Future<int> getDurationSeconds() async {
    if(isAndroid) return (await _native.invokeMethod<int>('getDuration') ?? 3).clamp(3,30).toInt();
    return 3;
  }
  Future<void> setDurationSeconds(int seconds) async {
    if(isAndroid) await _native.invokeMethod<void>('setDuration', seconds.clamp(3,30).toInt());
  }
  Future<List<Map<String,dynamic>>> notificationHistory() async {
    if(!isAndroid)return [];
    final raw=await _native.invokeMethod<String>('history');
    return (jsonDecode(raw??'[]') as List).map((e)=>Map<String,dynamic>.from(e as Map)).toList();
  }
  Future<void> markNotificationsSeen(List<String> keys) async {
    if(isAndroid)await _native.invokeMethod<void>('markSeen',jsonEncode(keys));
  }

  Future<bool> getAndroidLockscreenAlarmDetails() async {
    if (!isAndroid) return true;
    return await _native.invokeMethod<bool>('getLockscreenDetails') ?? true;
  }

  Future<void> setAndroidLockscreenAlarmDetails(bool enabled) async {
    if (!isAndroid) return;
    await _native.invokeMethod<void>('setLockscreenDetails', enabled);
  }

  Future<Map<String, bool>> androidStatus() async {
    if (!isAndroid) return {};
    try {
      return (await _native.invokeMapMethod<String, bool>('status')) ?? {};
    } catch (e) {
      debugPrint('Stato permessi Android: $e');
      return {};
    }
  }

  Future<void> requestAndroidNotificationsPermission() async {
    if (!isAndroid) return;
    await init();
    try {
      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      await android?.requestNotificationsPermission();
    } catch (e) {
      debugPrint('Richiesta notifiche Android: $e');
    }
  }

  Future<void> testAndroidNotification() async {
    if (!isAndroid) return;
    await _native.invokeMethod<void>('testNotification');
  }

  Future<void> openAndroidSettings(String kind) async {
    try {
      await _native.invokeMethod<void>('settings', kind);
    } catch (e) {
      debugPrint('Impostazioni Android: $e');
    }
  }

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
      const androidSettings = AndroidInitializationSettings(
        '@mipmap/ic_launcher',
      );
      const darwinSettings = DarwinInitializationSettings();
      const initSettings = InitializationSettings(
        android: androidSettings,
        iOS: darwinSettings,
        macOS: darwinSettings,
      );
      await _plugin.initialize(initSettings);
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
    if (isAndroid) return _syncAndroid();
    try {
      await init();
      await cancelAlarmForScadenza(s.id!);
      if (s.nelCestino || !s.attiva || s.eseguita) return;

      final ripetiScadute =
          ripetiScaduteOverride ?? await getRipetiSveglieScadute();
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
        final anticipoRaw = notificationAdvanceTime(
          baseScad,
          s.minutiAnticipoSveglia,
        );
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
            s.titolo,
            _advanceAlarmBody(s, anticipoRaw),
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
    if (isAndroid) return _syncAndroid();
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
    if (isAndroid) return _syncAndroid();
    try {
      final scadenze = await DatabaseHelper.instance.getAllScadenze(
        includeTrash: true,
      );
      final ripetiScadute = await getRipetiSveglieScadute();

      await init();
      for (final s in scadenze) {
        if (s.id == null) continue;
        if (s.nelCestino || !s.attiva || s.eseguita) {
          await cancelAlarmForScadenza(s.id!);
        } else {
          await scheduleAlarmForScadenza(
            s,
            ripetiScaduteOverride: ripetiScadute,
          );
        }
      }
    } catch (_) {}
  }
}
