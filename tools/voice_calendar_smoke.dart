import '../lib/services/voice/voice_activity_parser.dart';
import '../lib/models/monthly_weekday_recurrence.dart';
import '../lib/services/voice/voice_confirmation.dart';

void check(bool valid, String label) {
  if (!valid) throw StateError(label);
  print('OK $label');
}

void main() {
  final today = DateTime(2026, 12, 24, 12);
  DateTime? date(String answer, [DateTime? now]) =>
      VoiceActivityParser.guidedDate(answer, now: now ?? today);
  VoiceActivityDraft draft(
    String answer, [
    String time = 'nove',
    DateTime? now,
  ]) => VoiceActivityParser.guidedDraft(
    titleAnswer: 'Riunione',
    dateAnswer: answer,
    timeAnswer: time,
    now: now ?? today,
  );
  check(date('dopodomani') == DateTime(2026, 12, 26), 'dopodomani');
  check(date('dopo domani') == DateTime(2026, 12, 26), 'dopo domani');
  check(date('tra tre giorni') == DateTime(2026, 12, 27), 'tra tre giorni');
  check(date('fra tre giorni') == DateTime(2026, 12, 27), 'fra tre giorni');
  check(
    date('lunedì della prossima settimana') == DateTime(2026, 12, 28),
    'lunedì della prossima settimana',
  );
  check(
    date('lunedì della settimana prossima') == DateTime(2026, 12, 28),
    'settimana prossima',
  );
  check(
    date('la prossima settimana lunedì') == DateTime(2026, 12, 28),
    'inverted week',
  );
  check(
    date('domenica della prossima settimana') == DateTime(2027, 1, 3),
    'next weekend across year',
  );
  check(
    date('lunedì della prossima settimana', DateTime(2026, 12, 27)) ==
        DateTime(2026, 12, 28),
    'Sunday to next Monday',
  );
  check(
    date('lunedì della prossima settimana', DateTime(2026, 12, 28)) ==
        DateTime(2027, 1, 4),
    'Monday to following Monday',
  );
  check(
    date('tra quattro sabati') == DateTime(2027, 1, 16),
    'tra quattro sabati',
  );
  check(
    date('tra quattro sabati', DateTime(2026, 12, 26, 12)) ==
        DateTime(2027, 1, 23),
    'exclude current Saturday',
  );
  check(date('fra due domeniche') == DateTime(2027, 1, 3), 'fra due domeniche');
  check(date('tra due lunedì') == DateTime(2027, 1, 4), 'tra due lunedì');
  check(date('tra due settimane') == DateTime(2027, 1, 7), 'tra due settimane');
  check(
    date('il primo lunedì di ogni mese') == DateTime(2027, 1, 4),
    'first monthly date',
  );
  final recurring = draft('il primo lunedì di ogni mese');
  check(
    recurring.complete && recurring.date == DateTime(2027, 1, 4),
    'wizard recurrence complete: ${recurring.issues}',
  );
  check(
    recurring.periodicity == 'Primo lunedì di ogni mese',
    'recurrence carried in draft',
  );
  final rule = MonthlyWeekdayRecurrence.fromLabel(recurring.periodicity)!;
  final base = DateTime(2027, 1, 4, 9);
  final expected = [
    DateTime(2027, 1, 4, 9),
    DateTime(2027, 2, 1, 9),
    DateTime(2027, 3, 1, 9),
    DateTime(2027, 4, 5, 9),
    DateTime(2027, 5, 3, 9),
    DateTime(2027, 6, 7, 9),
  ];
  for (var i = 0; i < expected.length; i++) {
    final actual = rule.occurrence(base, i);
    check(
      actual == expected[i] && actual.weekday == DateTime.monday,
      'occurrence ${i + 1}: $actual',
    );
  }
  check(
    rule.matchesDate(base) && !rule.matchesDate(DateTime(2027, 1, 5)),
    'date validation',
  );
  final onFirstMonday = DateTime(2027, 1, 4, 12);
  check(
    draft('il primo lunedì di ogni mese', 'nove', onFirstMonday).date ==
        DateTime(2027, 2, 1),
    'past time moves to next month',
  );
  check(
    draft('il primo lunedì di ogni mese', 'diciotto', onFirstMonday).date ==
        DateTime(2027, 1, 4),
    'future time same day',
  );
  check(
    date('la seconda domenica di ogni mese') == DateTime(2027, 1, 10),
    'second Sunday',
  );
  check(
    date('ultimo venerdì di ogni mese') == DateTime(2026, 12, 25),
    'last Friday',
  );
  check(
    date('quarto giovedì di ogni mese') == DateTime(2026, 12, 24),
    'fourth Thursday',
  );
  check(date('tra zero sabati') == null, 'invalid zero');
  check(
    date('tra quattro sabati oppure domani') == null,
    'ambiguous date blocked',
  );
  check(
    date('il quinto lunedì di ogni mese') == null,
    'unsupported fifth weekday not misinterpreted',
  );
  check(
    date('lunedì della prossima settimana domani') == null,
    'contradictory relative dates',
  );
  final free = VoiceActivityParser.parseFree(
    'riunione il primo lunedì di ogni mese alle nove per tre occorrenze',
    now: today,
    categories: const [],
  );
  check(
    free.complete &&
        free.title == 'Riunione' &&
        free.periodicity == recurring.periodicity &&
        free.occurrenceId == '3',
    'free mode recurrence: ${free.issues}',
  );
  check(
    !VoiceActivityParser.parseFree(
      'riunione il primo lunedì di ogni mese alle nove ogni anno',
      now: today,
      categories: const [],
    ).complete,
    'conflicting recurrence blocked',
  );
  final freePast = VoiceActivityParser.parseFree(
    'riunione il primo lunedì di ogni mese alle nove',
    now: onFirstMonday,
    categories: const [],
  );
  check(
    freePast.complete && freePast.date == DateTime(2027, 2, 1),
    'free mode next feasible date',
  );
  final summary = buildVoiceActivitySummary(
    recurring,
    defaultCategory: 'Altro',
    defaultAmount: null,
    defaultIncome: false,
    periodicity: recurring.periodicity!,
    occurrences: 6,
    alarm: true,
    advance: null,
    hasNotes: false,
    attachments: 0,
  );
  check(
    summary.contains('4 gennaio 2027') &&
        summary.contains('Primo lunedì di ogni mese') &&
        summary.contains('6 occorrenze'),
    'spoken date and recurrence',
  );
}
