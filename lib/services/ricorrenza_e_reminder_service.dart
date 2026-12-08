import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;
import 'package:uuid/uuid.dart';
import '../models/scadenza.dart';

class RicorrenzaService {
  static DateTime _addMonthsSafe(DateTime base, int monthsToAdd) {
    final targetMonthTotal = (base.month - 1) + monthsToAdd;
    final targetYear = base.year + (targetMonthTotal ~/ 12);
    final targetMonth = (targetMonthTotal % 12) + 1;
    final lastDayOfTargetMonth = DateTime(targetYear, targetMonth + 1, 0).day;
    final safeDay = base.day > lastDayOfTargetMonth ? lastDayOfTargetMonth : base.day;
    return DateTime(targetYear, targetMonth, safeDay);
  }

  static DateTime? calcolaProssimaData(DateTime base, String ricorrenza) {
    switch (ricorrenza) {
      case 'mensile':
        return _addMonthsSafe(base, 1);
      case 'bimestrale':
        return _addMonthsSafe(base, 2);
      case 'trimestrale':
        return _addMonthsSafe(base, 3);
      case 'semestrale':
        return _addMonthsSafe(base, 6);
      case 'annuale':
        return _addMonthsSafe(base, 12);
      default:
        return null;
    }
  }

  static List<Scadenza> completa(Scadenza corrente) {
    final now = DateTime.now().toUtc();
    final completata = corrente.copyWith(
      stato: 'completata',
      completataIl: now,
      updatedAt: now,
    );

    final prossimaData = calcolaProssimaData(corrente.dataScadenza, corrente.ricorrenza);
    if (prossimaData == null) {
      return [completata];
    }

    final nuova = Scadenza(
      id: const Uuid().v4(),
      titolo: corrente.titolo,
      categoria: corrente.categoria,
      direzione: corrente.direzione,
      importo: corrente.importo,
      dataScadenza: prossimaData,
      ricorrenza: corrente.ricorrenza,
      giorniPreavviso: corrente.giorniPreavviso,
      reminderGiornaliero: corrente.reminderGiornaliero,
      stato: 'aperta',
      note: corrente.note,
      updatedAt: now,
      isDeleted: false,
    );

    return [completata, nuova];
  }
}

class ReminderService {
  final FlutterLocalNotificationsPlugin _plugin = FlutterLocalNotificationsPlugin();

  Future<void> init() async {
    if (kIsWeb) return;
    tzdata.initializeTimeZones();
    const androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');
    const iosSettings = DarwinInitializationSettings();
    await _plugin.initialize(
      const InitializationSettings(android: androidSettings, iOS: iosSettings),
    );

    final androidImpl = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    await androidImpl?.requestNotificationsPermission();
  }

  Future<void> aggiornaReminderGiornalieri(List<Scadenza> tutte) async {
    if (kIsWeb) return;
    await _plugin.cancelAll();

    final attive = tutte.where((s) => s.richiedeReminderOggi).toList();
    for (int i = 0; i < attive.length; i++) {
      final item = attive[i];
      final now = tz.TZDateTime.now(tz.local);
      var scheduled = tz.TZDateTime(tz.local, now.year, now.month, now.day, 9, 0);
      if (scheduled.isBefore(now)) {
        scheduled = scheduled.add(const Duration(days: 1));
      }

      final importoTxt = item.importo != null ? ' - €${item.importo!.toStringAsFixed(2)}' : '';
      await _plugin.zonedSchedule(
        i + 1,
        'OneApp • Scadenza: ${item.titolo}',
        'Scadenza ${item.dataScadenza.day.toString().padLeft(2, '0')}/${item.dataScadenza.month.toString().padLeft(2, '0')}/${item.dataScadenza.year}$importoTxt',
        scheduled,
        const NotificationDetails(
          android: AndroidNotificationDetails(
            'oneapp_daily_scadenze',
            'OneApp Reminder Giornalieri',
            importance: Importance.max,
            priority: Priority.high,
          ),
          iOS: DarwinNotificationDetails(),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
        matchDateTimeComponents: DateTimeComponents.time,
      );
    }
  }
}
