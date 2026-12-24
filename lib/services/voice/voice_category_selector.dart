/// Local category interpretation. Returns only an actual configured category
/// (or the application's ordinary "Altro" fallback if no categories exist).
class VoiceCategorySelector {
  const VoiceCategorySelector._();

  static String _fold(String value) => value
      .toLowerCase()
      .replaceAll(RegExp('[àá]'), 'a')
      .replaceAll(RegExp('[èé]'), 'e')
      .replaceAll(RegExp('[ìí]'), 'i')
      .replaceAll(RegExp('[òó]'), 'o')
      .replaceAll(RegExp('[ùú]'), 'u')
      .replaceAll(RegExp('[^a-z0-9]+'), ' ')
      .trim();

  static bool _has(String value, String phrase) =>
      ' $value '.contains(' ${_fold(phrase)} ');

  static const _generic = {
    'altro',
    'varie',
    'generico',
    'generale',
    'altre spese',
  };

  // Each topic lists Italian title cues and preferred labels/synonyms found
  // in user-defined categories. Specific topics precede broad alternatives.
  static const _topics = <(List<String>, List<String>)>[
    (
      ['dentista', 'odontoiatra', 'dentale', 'denti', 'dente'],
      [
        'dentista',
        'odontoiatria',
        'salute',
        'spese mediche',
        'medicina',
        'sanita',
        'medico',
        'benessere',
      ],
    ),
    (
      [
        'visita medica',
        'visita specialistica',
        'medico',
        'medica',
        'ospedale',
        'farmacia',
        'farmaci',
        'analisi del sangue',
        'ecografia',
        'radiografia',
        'fisioterapia',
        'vaccino',
        'ricetta medica',
        'oculista',
        'cardiologo',
        'dermatologo',
        'salute',
        'esami del sangue',
      ],
      [
        'salute',
        'spese mediche',
        'medicina',
        'sanita',
        'medico',
        'farmacia',
        'benessere',
      ],
    ),
    (
      [
        'assicurazione',
        'assicurazioni',
        'polizza',
        'polizze',
        'rc auto',
        'rca',
      ],
      [
        'assicurazioni',
        'assicurazione',
        'polizza',
        'polizze',
        'auto',
        'trasporti',
        'spese',
      ],
    ),
    (
      [
        'bollo auto',
        'tagliando',
        'revisione',
        'meccanico',
        'auto',
        'automobile',
        'macchina',
        'pneumatici',
        'benzina',
        'carburante',
        'parcheggio',
        'patente',
        'moto',
        'motorino',
      ],
      ['auto', 'automobile', 'trasporti', 'veicoli', 'moto', 'mobilita'],
    ),
    (
      [
        'telefono',
        'telefonia',
        'cellulare',
        'smartphone',
        'ricarica telefonica',
        'internet',
        'fibra',
        'wifi',
        'sim',
      ],
      [
        'telefono',
        'telefonia',
        'cellulare',
        'internet',
        'fibra',
        'utenze',
        'bollette',
      ],
    ),
    (
      [
        'bolletta luce',
        'energia elettrica',
        'elettricita',
        'elettrica',
        'luce',
        'enel',
      ],
      ['luce', 'elettricita', 'energia', 'utenze', 'bollette', 'casa'],
    ),
    (
      ['bolletta gas', 'gas', 'metano', 'riscaldamento', 'caldaia'],
      ['gas', 'riscaldamento', 'utenze', 'bollette', 'casa'],
    ),
    (
      ['bolletta acqua', 'acqua', 'idraulico'],
      ['acqua', 'utenze', 'bollette', 'casa', 'manutenzione'],
    ),
    (
      ['affitto', 'locazione', 'rata mutuo'],
      ['affitto', 'locazione', 'mutuo', 'casa', 'abitazione'],
    ),
    (
      ['condominio', 'condominiali', 'manutenzione casa', 'casa', 'abitazione'],
      ['condominio', 'casa', 'abitazione', 'manutenzione', 'utenze'],
    ),
    (
      [
        'tasse',
        'imposte',
        'tassa',
        'fisco',
        'f24',
        'imu',
        'tari',
        '730',
        'tributi',
        'tributo',
        'dichiarazione redditi',
      ],
      ['tasse', 'imposte', 'tributi', 'fisco', 'finanze', 'amministrazione'],
    ),
    (
      [
        'tennis',
        'padel',
        'palestra',
        'allenamento',
        'partita',
        'sport',
        'calcio',
        'nuoto',
        'calcetto',
        'corsa',
        'yoga',
      ],
      [
        'tennis',
        'padel',
        'sport',
        'palestra',
        'fitness',
        'attivita fisica',
        'tempo libero',
        'hobby',
      ],
    ),
    (
      ['compleanno', 'anniversario', 'regalo', 'festa', 'onomastico'],
      [
        'compleanni',
        'eventi',
        'ricorrenze',
        'famiglia',
        'regali',
        'tempo libero',
      ],
    ),
    (
      ['veterinario', 'cane', 'gatto', 'animale', 'animali'],
      ['animali', 'animali domestici', 'veterinario', 'pet'],
    ),
    (
      ['treno', 'ferrovia', 'biglietto ferroviario', 'bus', 'autobus', 'metro'],
      ['trasporti', 'mobilita', 'viaggi', 'auto'],
    ),
    (
      ['aereo', 'volo', 'aeroporto', 'viaggio', 'vacanza', 'hotel', 'albergo'],
      ['viaggi', 'vacanze', 'turismo', 'trasporti', 'tempo libero'],
    ),
    (
      ['ristorante', 'pranzo', 'cena', 'pizza', 'pizzeria', 'aperitivo'],
      ['ristoranti', 'ristorazione', 'alimentazione', 'tempo libero', 'spesa'],
    ),
    (
      ['supermercato', 'spesa', 'alimentari', 'acquisti', 'shopping'],
      ['spesa', 'acquisti', 'shopping', 'alimentari', 'alimentazione', 'spese'],
    ),
    (
      ['scuola', 'universita', 'esame', 'lezione', 'corso', 'studio'],
      ['scuola', 'universita', 'formazione', 'studio', 'istruzione'],
    ),
    (
      [
        'riunione',
        'meeting',
        'lavoro',
        'colloquio',
        'ufficio',
        'cliente',
        'consegna lavoro',
      ],
      ['lavoro', 'ufficio', 'professionale', 'azienda', 'business'],
    ),
    (
      [
        'passaporto',
        'carta identita',
        'carta di identita',
        'documento',
        'documenti',
        'firma',
        'contratto',
      ],
      ['documenti', 'burocrazia', 'amministrazione', 'pratiche'],
    ),
    (
      [
        'stipendio',
        'bonifico',
        'banca',
        'incasso',
        'rata',
        'mutuo',
        'rimborso',
      ],
      ['finanze', 'banca', 'denaro', 'pagamenti', 'spese', 'entrate'],
    ),
    (
      ['bolletta', 'fattura', 'ricevuta', 'pagamento', 'pagare'],
      ['bollette', 'utenze', 'pagamenti', 'finanze', 'spese'],
    ),
  ];

  static String choose({
    required String title,
    required Iterable<String> categories,
    String? explicitCategory,
    String? manuallySelectedCategory,
    String? currentCategory,
  }) {
    final actual = <String, String>{};
    for (final raw in categories) {
      final label = raw.trim();
      final key = _fold(label);
      if (key.isNotEmpty) actual.putIfAbsent(key, () => label);
    }

    String? existing(String? value) =>
        value == null ? null : actual[_fold(value)];

    // Spoken explicit and manual choices have priority over inference.
    final explicit = existing(explicitCategory);
    if (explicit != null) return explicit;
    final manual = existing(manuallySelectedCategory);
    if (manual != null) return manual;
    final text = _fold(title);
    final choices = actual.keys.where((key) => !_generic.contains(key));

    String? bestTopic(List<String> aliases) {
      String? best;
      var bestScore = -1;
      var tied = false;
      for (final category in choices) {
        var score = -1;
        for (var i = 0; i < aliases.length; i++) {
          final alias = _fold(aliases[i]);
          if (const {'tennis', 'padel', 'palestra'}.contains(alias) &&
              !_has(text, alias))
            continue;
          if (!_has(category, alias)) continue;
          var candidate = 100 - i * 3;
          if (category == alias) candidate += 8;
          if (_has(text, category)) candidate += 35;
          if (_has(text, alias)) candidate += 12;
          if (candidate > score) score = candidate;
        }
        if (score < 0) continue;
        if (score > bestScore) {
          best = category;
          bestScore = score;
          tied = false;
        } else if (score == bestScore && category != best) {
          tied = true;
        }
      }
      return best == null || tied ? null : actual[best];
    }

    // Prefer a custom category with the exact subject if no stronger topic
    // fits (for example "Lettura" or "Giardinaggio").
    String? exactTitleMatch() {
      final direct =
          choices.where((key) => key.length >= 3 && _has(text, key)).toList()
            ..sort((a, b) => b.length.compareTo(a.length));
      if (direct.isEmpty) return null;
      if (direct.length > 1 && direct[0].length == direct[1].length)
        return null;
      return actual[direct.first];
    }

    for (var i = 0; i < _topics.length; i++) {
      if (i == _topics.length - 1) {
        final exact = exactTitleMatch();
        if (exact != null) return exact;
      }
      final topic = _topics[i];
      if (!topic.$1.any((cue) => _has(text, cue))) continue;
      final match = bestTopic(topic.$2);
      if (match != null) return match;
    }

    for (final fallback in [
      'altro',
      'varie',
      'generico',
      'generale',
      'altre spese',
    ]) {
      if (actual.containsKey(fallback)) return actual[fallback]!;
    }
    return existing(currentCategory) ??
        (actual.isEmpty ? 'Altro' : actual.values.first);
  }
}
