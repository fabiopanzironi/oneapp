import 'package:flutter/material.dart';
import '../models/monthly_weekday_recurrence.dart';

String formatAttivitaTime(TimeOfDay time) =>
    '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';

double? parseAttivitaImporto(String text) {
  final value=double.tryParse(text.trim().replaceAll(',', '.'));
  return value == null || !value.isFinite || value < 0 ? null : value;
}

int? mesiPerPeriodicita(String periodicita) {
  if (MonthlyWeekdayRecurrence.fromLabel(periodicita) != null) return 1;
  switch (periodicita.toLowerCase()) {
    case 'mensile': return 1;
    case 'bimestrale': return 2;
    case 'trimestrale': return 3;
    case 'quadrimestrale': return 4;
    case 'semestrale': return 6;
    case 'annuale': return 12;
    default: return null;
  }
}

DateTime aggiungiMesiClamped(DateTime base, int mesi) {
  final target = DateTime(base.year, base.month + mesi, 1);
  final lastDay = DateTime(target.year, target.month + 1, 0).day;
  return DateTime(target.year, target.month,
      base.day > lastDay ? lastDay : base.day, base.hour, base.minute);
}

DateTime aggiungiPeriodo(DateTime base, String periodicita, int step) {
  final rule = MonthlyWeekdayRecurrence.fromLabel(periodicita);
  if (rule != null) return rule.occurrence(base, step);
  final mesi = mesiPerPeriodicita(periodicita);
  return step == 0 || mesi == null ? base : aggiungiMesiClamped(base, mesi * step);
}

/// Anticipo sul calendario locale: 1440 minuti = giorno precedente alla stessa ora,
/// anche nei passaggi tra ora solare e legale.
DateTime notificationAdvanceTime(DateTime due, int minutes) {
  final days = minutes ~/ 1440;
  final rest = minutes % 1440;
  return DateTime(due.year, due.month, due.day - days,
      due.hour, due.minute - rest);
}
