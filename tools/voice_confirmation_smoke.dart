import '../lib/services/voice/voice_activity_parser.dart';
import '../lib/services/voice/voice_confirmation.dart';

void check(bool result, String label) {
  if (!result) throw StateError(label);
  print('OK $label');
}

void main() {
  for (final text in ['Sì', 'si.', 'SI CONFERMO', 'confermo', 'sì sì']) {
    check(
      interpretVoiceConfirmation(text) == VoiceConfirmationAnswer.yes,
      'yes: $text',
    );
  }
  for (final text in [
    'no',
    'no, grazie',
    'annulla',
    'non confermo',
    'no non confermo',
  ]) {
    check(
      interpretVoiceConfirmation(text) == VoiceConfirmationAnswer.no,
      'no: $text',
    );
  }
  for (final text in [
    null,
    '',
    'forse',
    'sì ma no',
    'non dire sì',
    'sì però cambia data',
    'confermo domani',
    'si no',
    'rispondi sì oppure no',
  ]) {
    check(
      interpretVoiceConfirmation(text) == VoiceConfirmationAnswer.unknown,
      'unknown: $text',
    );
  }
  final draft = VoiceActivityParser.parse(
    'pagare bolletta domani alle nove e trenta categoria casa 75 euro',
    now: DateTime(2026, 12, 24, 12),
    categories: ['Casa', 'Altro'],
  );
  String summary(VoiceActivityDraft d) => buildVoiceActivitySummary(
    d,
    defaultCategory: 'Altro',
    defaultAmount: null,
    defaultIncome: false,
    periodicity: 'Una tantum',
    occurrences: 1,
    alarm: true,
    advance: 15,
    hasNotes: false,
    attachments: 0,
  );
  final spoken = summary(draft);
  for (final part in [
    'Pagare bolletta',
    '25 dicembre 2026',
    'ore 9 e 30',
    'Categoria: Casa',
    '75,00 euro',
    'Sveglia attiva',
    'Preavviso: 15 minuti prima',
    'Confermi l’inserimento? Rispondi sì oppure no.',
  ]) {
    check(spoken.contains(part), 'summary: $part');
  }
  final incomplete = VoiceActivityParser.parse(
    'pagare bolletta domani',
    now: DateTime(2026, 12, 24, 12),
    categories: ['Casa'],
  );
  final warning = summary(incomplete);
  check(
    !warning.contains('Confermi l’inserimento') &&
        warning.contains('Non posso inserire'),
    'incomplete never asks for confirmation',
  );
}
