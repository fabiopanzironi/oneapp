import 'package:flutter/material.dart';

String formatAttivitaTime(TimeOfDay time) =>
    '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';

double? parseAttivitaImporto(String text) =>
    double.tryParse(text.trim().replaceAll(',', '.'));

int? mesiPerPeriodicita(String periodicita) {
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
  final mesi = mesiPerPeriodicita(periodicita);
  return step == 0 || mesi == null ? base : aggiungiMesiClamped(base, mesi * step);
}
