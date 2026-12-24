import '../lib/services/voice/voice_activity_parser.dart';

void check(bool value, String label) {
  if (!value) throw StateError(label);
  print('OK $label');
}

void main() {
  final now = DateTime(2026, 12, 24, 12);
  String title(String text) => VoiceActivityParser.guidedTitle(text, now: now);
  DateTime? date(String text) => VoiceActivityParser.guidedDate(text, now: now);
  (int, int)? time(String text) => VoiceActivityParser.guidedTime(text);
  VoiceActivityDraft draft(String t, String d, String h) =>
      VoiceActivityParser.guidedDraft(
        titleAnswer: t,
        dateAnswer: d,
        timeAnswer: h,
        now: now,
      );
  check(
    title(
          'registra questa nuova attività per domani prenotare campo da tennis',
        ) ==
        'Campo da tennis',
    'whole command becomes subject',
  );
  check(
    title(
          'registra questa nuova attivita per domani prenenotare campo da tennis',
        ) ==
        'Campo da tennis',
    'dictated example with recognition typo',
  );
  check(title('campo da tennis') == 'Campo da tennis', 'title only');
  check(
    title('prenotare un campo da tennis') == 'Campo da tennis',
    'booking verb removed',
  );
  check(
    title('pagare bolletta') == 'Pagare bolletta',
    'meaningful payment action preserved',
  );
  check(title('visita medica') == 'Visita medica', 'normal title preserved');
  check(title('domani').isEmpty, 'date alone cannot become title');
  check(
    title('registra questa nuova attività per domani').isEmpty,
    'command without subject rejected',
  );
  check(
    title('il titolo è campo da tennis') == 'Campo da tennis',
    'title introduction removed',
  );
  check(date('non domani') == null, 'negative date rejected');
  check(time('alle nove.') == (9, 0), 'trailing punctuation accepted');
  check(title('non inserire attività').isEmpty, 'negative command not a title');
  check(date('domani') == DateTime(2026, 12, 25), 'tomorrow');
  check(date('per domani') == DateTime(2026, 12, 25), 'date with filler');
  check(date('il quindici gennaio') == DateTime(2027, 1, 15), 'next January');
  check(date('tra tre giorni') == DateTime(2026, 12, 27), 'relative days');
  check(date('lunedi') == DateTime(2026, 12, 28), 'weekday');
  check(date('domani dopodomani') == null, 'ambiguous date rejected');
  check(date('31/02/2027') == null, 'invalid date rejected');
  check(date('23/12/2026') == null, 'past date rejected');
  check(time('diciotto e trenta') == (18, 30), 'spoken hour and minutes');
  check(time('alle nove') == (9, 0), 'hour with prefix');
  check(time('18:30') == (18, 30), 'numeric time');
  check(time('sei e mezza di sera') == (18, 30), 'evening time');
  check(time('mezzogiorno') == (12, 0), 'noon');
  check(time('le otto e zero cinque') == (8, 5), 'single-digit minute');
  check(time('ore nove e un quarto') == (9, 15), 'quarter past');
  check(time('alle venticinque') == null, 'invalid hour');
  check(time('nove e sessanta') == null, 'invalid minute');
  check(time('alle nove oppure dieci') == null, 'ambiguous time');
  final d = draft(
    'registra questa nuova attività per domani prenotare campo da tennis',
    'domani',
    'diciotto e trenta',
  );
  check(
    d.complete &&
        d.title == 'Campo da tennis' &&
        d.date == DateTime(2026, 12, 25) &&
        d.hour == 18 &&
        d.minute == 30,
    'all three answers combine into a complete draft',
  );
  check(
    !draft('campo da tennis', 'oggi', 'nove').complete,
    'past time today rejected',
  );
  check(
    draft('campo da tennis', 'oggi', 'diciotto').complete,
    'future time today accepted',
  );
  check(
    !draft('campo da tennis', '', 'diciotto').complete,
    'missing date rejected',
  );
}
