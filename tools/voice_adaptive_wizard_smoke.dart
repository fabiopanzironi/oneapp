import '../lib/services/voice/voice_activity_parser.dart';

void check(bool valid, String label) {
  if (!valid) throw StateError(label);
  print('OK $label');
}

void main() {
  final today = DateTime(2026, 12, 24, 12);
  VoiceActivityDraft draft(String answer, [String time = '', DateTime? now]) =>
      VoiceActivityParser.guidedDraft(
        titleAnswer: 'Campo da tennis',
        dateAnswer: answer,
        timeAnswer: time,
        now: now ?? today,
      );
  void checkTime(String text, DateTime expected, int hour, int minute) {
    final d = draft(text);
    check(
      d.complete && d.date == expected && d.hour == hour && d.minute == minute,
      '$text -> ${d.date} ${d.hour}:${d.minute}; ${d.issues}',
    );
  }

  checkTime(
    'per lunedì tra due settimane alle dieci',
    DateTime(2027, 1, 4),
    10,
    0,
  );
  checkTime(
    'per lunedì fra due settimane alle 18:30',
    DateTime(2027, 1, 4),
    18,
    30,
  );
  checkTime('tra due settimane lunedì alle nove', DateTime(2027, 1, 4), 9, 0);
  checkTime(
    'per la prima domenica del prossimo mese alle nove e trenta',
    DateTime(2027, 1, 3),
    9,
    30,
  );
  checkTime(
    'la prima domenica del mese prossimo alle sei di sera',
    DateTime(2027, 1, 3),
    18,
    0,
  );
  checkTime(
    'l’ultimo venerdì del prossimo mese alle nove in punto',
    DateTime(2027, 1, 29),
    9,
    0,
  );
  checkTime('domani alle nove e zero cinque', DateTime(2026, 12, 25), 9, 5);
  checkTime('dopodomani alle 14:30', DateTime(2026, 12, 26), 14, 30);
  checkTime(
    'lunedì della prossima settimana alle dieci e un quarto',
    DateTime(2026, 12, 28),
    10,
    15,
  );
  checkTime(
    'il primo lunedì di ogni mese alle nove',
    DateTime(2027, 1, 4),
    9,
    0,
  );
  check(
    draft('la prima domenica del prossimo mese alle nove').periodicity == null,
    'next month is one-off',
  );
  check(
    draft('il primo lunedì di ogni mese alle nove').periodicity ==
        'Primo lunedì di ogni mese',
    'recurrence still supported',
  );
  final dateOnly = draft('lunedì tra due settimane');
  check(
    dateOnly.date == DateTime(2027, 1, 4) &&
        !dateOnly.complete &&
        dateOnly.hour == null,
    'date-only asks for time',
  );
  final separate = draft('la prima domenica del prossimo mese', 'le otto');
  check(
    separate.complete &&
        separate.hour == 8 &&
        separate.date == DateTime(2027, 1, 3),
    'third step still works',
  );
  check(
    !draft('domani alle venticinque').complete,
    'invalid time not accepted as complete',
  );
  check(
    draft('domani alle venticinque', 'alle nove').complete,
    'invalid time corrected in step 3',
  );
  check(
    !draft('domani alle nove alle dieci').complete,
    'ambiguous time not accepted',
  );
  check(
    draft('domani alle nove alle dieci', 'alle undici').complete,
    'ambiguous time clarified',
  );
  check(!draft('oggi alle nove').complete, 'past time not accepted');
  check(
    draft('oggi alle nove', 'alle diciotto').complete,
    'past time corrected',
  );
  check(
    !draft('domani o lunedì alle nove').complete,
    'multiple dates rejected',
  );
  check(
    !draft('la quinta domenica del prossimo mese alle nove').complete,
    'unsupported ordinal rejected',
  );
  final free = VoiceActivityParser.parseFree(
    'prenotare campo da tennis lunedì tra due settimane alle sedici',
    now: today,
    categories: const [],
  );
  check(
    free.complete &&
        free.date == DateTime(2027, 1, 4) &&
        free.title == 'Campo da tennis',
    'same date in free mode',
  );
  final freeSunday = VoiceActivityParser.parseFree(
    'riunione la prima domenica del prossimo mese alle nove',
    now: today,
    categories: const [],
  );
  check(
    freeSunday.complete &&
        freeSunday.date == DateTime(2027, 1, 3) &&
        freeSunday.periodicity == null,
    'one-off Sunday in free mode',
  );
}
