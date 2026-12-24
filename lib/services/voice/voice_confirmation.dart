import 'voice_activity_parser.dart';

enum VoiceConfirmationAnswer { yes, no, unknown }

/// Strict whole utterance matching: unknown, contradictory and empty
/// responses never cause a database write.
VoiceConfirmationAnswer interpretVoiceConfirmation(String? transcript) {
  final answer = (transcript ?? '')
      .toLowerCase()
      .replaceAll('ì', 'i')
      .replaceAll('í', 'i')
      .replaceAll(RegExp(r'[.,!?;:]'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  const yes = {'si', 'si confermo', 'confermo', 'si salva', 'si si'};
  const no = {
    'no',
    'no grazie',
    'annulla',
    'no annulla',
    'non confermo',
    'no non confermo',
    'no no',
  };
  if (yes.contains(answer)) return VoiceConfirmationAnswer.yes;
  if (no.contains(answer)) return VoiceConfirmationAnswer.no;
  return VoiceConfirmationAnswer.unknown;
}

String formatVoiceAdvance(int minutes) {
  if (minutes == 10080) return '1 settimana prima';
  if (minutes > 0 && minutes % 1440 == 0) {
    final days = minutes ~/ 1440;
    return days == 1 ? '1 giorno prima' : '$days giorni prima';
  }
  if (minutes > 0 && minutes % 60 == 0) {
    final hours = minutes ~/ 60;
    return hours == 1 ? '1 ora prima' : '$hours ore prima';
  }
  return minutes == 1 ? '1 minuto prima' : '$minutes minuti prima';
}

String buildVoiceActivitySummary(
  VoiceActivityDraft draft, {
  required String defaultCategory,
  required double? defaultAmount,
  required bool defaultIncome,
  required String periodicity,
  required int occurrences,
  required bool alarm,
  required int? advance,
  required bool hasNotes,
  required int attachments,
}) {
  const months = [
    'gennaio',
    'febbraio',
    'marzo',
    'aprile',
    'maggio',
    'giugno',
    'luglio',
    'agosto',
    'settembre',
    'ottobre',
    'novembre',
    'dicembre',
  ];
  final date = draft.date;
  final hour = draft.hour;
  final minute = draft.minute;
  final amount = draft.amount ?? defaultAmount;
  final income = draft.isIncome ?? defaultIncome;
  final parts = <String>[
    if (draft.title.isNotEmpty) 'Attività: ${draft.title}.',
    if (date != null)
      'Scadenza: ${date.day} ${months[date.month - 1]} ${date.year}.',
    if (hour != null && minute != null)
      'Alle ore $hour${minute == 0 ? ' in punto' : ' e $minute'}.',
    'Categoria: ${draft.category ?? defaultCategory}.',
    if (amount != null)
      'Importo: ${amount.toStringAsFixed(2).replaceAll('.', ',')} euro, ${income ? 'entrata' : 'uscita'}.',
    if (periodicity != 'Una tantum')
      'Ripetizione: $periodicity, $occurrences occorrenze.',
    'Sveglia ${alarm ? 'attiva' : 'disattivata'}.',
    if (advance != null)
      'Preavviso: ${formatVoiceAdvance(advance)}.'
    else
      'Preavviso disattivato.',
    if (hasNotes) 'Sono presenti note.',
    if (attachments > 0) 'Allegati: $attachments.',
  ];
  if (!draft.complete) {
    return [
      ...parts,
      ...draft.issues,
      'Non posso inserire l’attività. Correggi i dati mancanti.',
    ].join(' ');
  }
  return [...parts, 'Confermi l’inserimento? Rispondi sì oppure no.'].join(' ');
}
