import '../lib/services/voice/voice_activity_parser.dart';
import '../lib/services/voice/voice_category_selector.dart';
import '../lib/services/voice/voice_confirmation.dart';

void check(bool value, String label) {
  if (!value) throw StateError(label);
  print('OK $label');
}

void main() {
  const list = [
    'Condominio',
    'Gas',
    'Luce',
    'Telefono',
    'Affitto',
    'Assicurazioni',
    'Tasse e Imposte',
    'Auto e Trasporti',
    'Salute e Spese Mediche',
    'Altro',
    'Sport',
    'Lavoro',
    'Tempo libero',
  ];
  String choose(
    String title, {
    Iterable<String> categories = list,
    String? explicit,
    String? manual,
    String? current,
  }) => VoiceCategorySelector.choose(
    title: title,
    categories: categories,
    explicitCategory: explicit,
    manuallySelectedCategory: manual,
    currentCategory: current,
  );
  final expected = <String, String>{
    'Campo da tennis': 'Sport',
    'Partita a padel': 'Sport',
    'Visita dal dentista': 'Salute e Spese Mediche',
    'Ecografia': 'Salute e Spese Mediche',
    'Pagare bolletta luce': 'Luce',
    'Pagare bolletta gas': 'Gas',
    'Ricarica telefono': 'Telefono',
    'Pagare condominio': 'Condominio',
    'Pagare affitto': 'Affitto',
    'Rinnovare assicurazione auto': 'Assicurazioni',
    'Pagare TARI': 'Tasse e Imposte',
    'Tagliando auto': 'Auto e Trasporti',
    'Riunione lavoro': 'Lavoro',
    'Attività indefinita': 'Altro',
  };
  for (final entry in expected.entries) {
    check(choose(entry.key) == entry.value, '${entry.key} -> ${entry.value}');
  }
  check(
    choose('Campo da tennis', categories: ['Tempo libero', 'Altro']) ==
        'Tempo libero',
    'broader existing category',
  );
  check(
    choose('Campo da tennis', categories: ['Padel', 'Sport', 'Altro']) ==
        'Sport',
    'avoid wrong specific sport',
  );
  check(
    choose('Campo da tennis', categories: ['Tennis', 'Sport', 'Altro']) ==
        'Tennis',
    'prefer exact subject',
  );
  check(
    choose('Riunione', categories: ['Lavoro', 'Altro'], manual: 'Altro') ==
        'Altro',
    'manual choice preserved',
  );
  check(
    choose('Campo da tennis', explicit: 'sport', manual: 'Lavoro') == 'Sport',
    'spoken category wins',
  );
  check(
    choose('Campo da tennis', explicit: 'Inesistente') == 'Sport',
    'unknown explicit category not invented',
  );
  check(
    choose('Campo da tennis', categories: ['Lavoro', 'Altro']) == 'Altro',
    'unknown topic chooses Altro',
  );
  check(
    choose('Qualcosa', categories: ['Casa', 'Lavoro'], current: 'Lavoro') ==
        'Lavoro',
    'no generic category uses current',
  );
  check(
    choose('Visita medica', categories: ['SALUTE', 'Altro']) == 'SALUTE',
    'original configured spelling',
  );
  check(
    choose('Giardinaggio', categories: ['Giardinaggio', 'Altro']) ==
        'Giardinaggio',
    'custom exact category',
  );
  check(
    choose('Campo da tennis', categories: []) == 'Altro',
    'empty list fallback',
  );

  final now = DateTime(2026, 12, 24, 12);
  final guided = VoiceActivityParser.guidedDraft(
    titleAnswer: 'prenotare campo da tennis nella categoria sport',
    dateAnswer: 'domani',
    timeAnswer: 'diciotto e trenta',
    now: now,
    categories: list,
  );
  check(
    guided.complete &&
        guided.title == 'Campo da tennis' &&
        guided.category == 'Sport',
    'explicit category separated from title',
  );
  final interpreted = guided.withCategory(
    choose(guided.title, explicit: guided.category),
  );
  final edited = interpreted.withCategory('Lavoro');
  String summary(VoiceActivityDraft d) => buildVoiceActivitySummary(
    d,
    defaultCategory: 'Altro',
    defaultAmount: null,
    defaultIncome: false,
    periodicity: 'Una tantum',
    occurrences: 1,
    alarm: false,
    advance: null,
    hasNotes: false,
    attachments: 0,
  );
  check(
    summary(interpreted).contains('Categoria: Sport.'),
    'spoken summary uses actual category',
  );
  check(
    summary(edited).contains('Categoria: Lavoro.') &&
        !summary(edited).contains('Categoria: Sport.'),
    'changed category spoken',
  );
  check(
    edited.title == guided.title &&
        edited.date == guided.date &&
        edited.hour == guided.hour &&
        edited.minute == guided.minute &&
        edited.complete,
    'changing category preserves all other data',
  );
}
