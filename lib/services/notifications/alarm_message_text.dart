part of 'alarm_service.dart';

String _notificationDate(DateTime date) =>
    '${date.day.toString().padLeft(2, '0')}/'
    '${date.month.toString().padLeft(2, '0')}/${date.year}';

String _dueAlarmBody(Scadenza s) => [
  'Categoria: ${s.categoria}',
  if (s.importo != null)
    'Importo: ${s.importo!.toStringAsFixed(2).replaceAll('.', ',')} €',
  'Scadenza: ${_notificationDate(s.dataScadenza)}',
  'Ore ${_normalizeOra(s.oraSveglia)}',
].join('\n');

String _advanceAlarmBody(Scadenza s, DateTime reference) {
  final due = DateTime(s.dataScadenza.year, s.dataScadenza.month, s.dataScadenza.day);
  final today = DateTime(reference.year, reference.month, reference.day);
  final tomorrow = DateTime(reference.year, reference.month, reference.day + 1);
  final prefix = due == tomorrow ? 'Scade domani,'
      : due == today ? 'Scade oggi,'
      : 'Scade il';
  return '$prefix ${_notificationDate(due)} ${_normalizeOra(s.oraSveglia)}';
}

String _expiredAlarmBody(Scadenza s) {
  final delay = s.giorniRitardo;
  return [
    delay == 1 ? 'Scaduta da 1 giorno' : 'Scaduta da $delay giorni',
    'Sveglia giornaliera: ore ${_normalizeOra(s.oraSveglia)}',
  ].join('\n');
}
