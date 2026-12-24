import '../lib/services/voice/voice_activity_parser.dart';
import '../lib/services/voice/voice_confirmation.dart';

void check(bool valid, String label) {
  if (!valid) throw StateError(label);
  print('OK $label');
}

void main() {
  final now = DateTime(2026, 12, 24, 12);
  VoiceActivityDraft parse(String text) => VoiceActivityParser.parseFree(
    text,
    now: now,
    categories: ['Sport', 'Luce', 'Lavoro', 'Altro'],
  );
  final tennis = parse(
    'registra questa nuova attività per domani prenotare campo da tennis alle sedici',
  );
  check(tennis.complete, 'free booking complete: ${tennis.issues}');
  check(tennis.title == 'Campo da tennis', 'clean title: ${tennis.title}');
  check(
    tennis.date == DateTime(2026, 12, 25) && tennis.hour == 16,
    'date and time',
  );
  final full = parse(
    'pagare bolletta domani alle nove e trenta categoria Luce uscita di 75 euro con sveglia e preavviso di un’ora ogni mese per tre occorrenze note contattare il fornitore',
  );
  check(full.complete, 'full settings: ${full.issues}');
  check(full.title == 'Pagare bolletta', 'no settings in title: ${full.title}');
  check(full.amount == 75 && full.isIncome == false, 'amount and expense');
  check(full.category == 'Luce', 'explicit category');
  check(
    full.alarm == true &&
        full.advanceEnabled == true &&
        full.advanceMinutes == 60,
    'alarm and advance',
  );
  check(
    full.periodicity == 'Mensile' && full.occurrenceId == '3',
    'recurrence',
  );
  check(full.notes == 'contattare il fornitore', 'notes');
  final copied = full.withCategory('Altro');
  check(
    copied.advanceMinutes == full.advanceMinutes &&
        copied.notes == full.notes &&
        copied.periodicity == full.periodicity &&
        copied.occurrenceId == full.occurrenceId &&
        copied.alarm == full.alarm &&
        copied.advanceEnabled == full.advanceEnabled &&
        copied.amount == full.amount,
    'changing category preserves free settings',
  );
  final silent = parse(
    'riunione domani alle dieci senza sveglia senza preavviso',
  );
  check(
    silent.complete && silent.alarm == false && silent.advanceEnabled == false,
    'disable both alarms',
  );
  final day = parse('pagare bolletta domani alle nove preavviso di un giorno');
  check(day.complete && day.advanceMinutes == 1440, 'one day advance');
  final week = parse('riunione domani alle nove notifica una settimana prima');
  check(week.complete && week.advanceMinutes == 10080, 'one week advance');
  final annual = parse(
    'assicurazione domani alle nove ogni anno per cinque anni',
  );
  check(
    annual.complete &&
        annual.periodicity == 'Annuale' &&
        annual.occurrenceId == '5_anni',
    'recurring horizon',
  );
  check(!parse('riunione domani').complete, 'missing time blocks save');
  check(
    !parse('riunione domani alle nove preavviso di dieci minuti').complete,
    'unsupported advance blocks save',
  );
  check(
    !parse('riunione domani alle nove con sveglia senza sveglia').complete,
    'contradictory alarm blocks save',
  );
  check(
    !parse('riunione domani alle nove per tre volte').complete,
    'missing recurrence blocks save',
  );
  check(
    !parse('riunione domani alle nove categoria inesistente').complete,
    'unknown category blocks save',
  );
  check(formatVoiceAdvance(1440) == '1 giorno prima', 'no 1440-minute summary');
  check(formatVoiceAdvance(10080) == '1 settimana prima', 'week summary');
  check(formatVoiceAdvance(180) == '3 ore prima', 'hour summary');
  check(formatVoiceAdvance(30) == '30 minuti prima', 'minute summary');
  String summary(int? advance) => buildVoiceActivitySummary(
    full,
    defaultCategory: 'Altro',
    defaultAmount: null,
    defaultIncome: false,
    periodicity: full.periodicity!,
    occurrences: 3,
    alarm: true,
    advance: advance,
    hasNotes: true,
    attachments: 0,
  );
  check(
    summary(1440).contains('Preavviso: 1 giorno prima') &&
        !summary(1440).contains('1440'),
    'spoken day advance',
  );
  check(
    summary(null).contains('Preavviso disattivato'),
    'spoken disabled advance',
  );
}
