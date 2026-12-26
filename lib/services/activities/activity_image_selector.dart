/// Offline, deterministic selection from the actual bundled image catalog.
/// Never constructs a path for an image that is not present in the catalog.
class ActivityImageSelector {
  const ActivityImageSelector._();

  static String _fold(String value) => value
      .toLowerCase()
      .replaceAll(RegExp('[àá]'), 'a')
      .replaceAll(RegExp('[èé]'), 'e')
      .replaceAll(RegExp('[ìí]'), 'i')
      .replaceAll(RegExp('[òó]'), 'o')
      .replaceAll(RegExp('[ùú]'), 'u')
      .replaceAll(RegExp('[^a-z0-9]+'), ' ')
      .trim();

  static String _path(String value) => value.trim().replaceAll('\\', '/');

  static String _label(String path) => _fold(
    path
        .split('/')
        .last
        .replaceFirst(RegExp(r'\.[^.]+$'), '')
        .replaceFirst(RegExp(r'^\d+[_\- .]*'), ''),
  );

  static bool _has(String text, String phrase) =>
      ' $text '.contains(' ${_fold(phrase)} ');

  // Most specific topics first; each list contains real filename labels or
  // semantic alternatives. Missing alternatives are simply skipped.
  static const _rules = <(List<String>, List<String>)>[
    (['jogging'], ['jogging', 'corsa']),
    (['corsa', 'running'], ['corsa', 'scarpa da corsa']),
    (['pesi', 'manubri', 'palestra'], ['manubri', 'manubrio']),
    (['skateboard'], ['skateboard']),
    (['snowboard'], ['snowboard']),
    (['sci', 'sciare'], ['sci', 'maschera da sci']),
    (['carte da gioco', 'gioco a carte'], ['carte da gioco']),
    (['surf'], ['surf']),
    (['benzinaio', 'benzina', 'carburante'], ['benzina']),
    (['meccanico', 'officina', 'tagliando'], ['chiave inglese']),
    (['muratore', 'muratura'], ['muratore']),
    (
      ['dentista', 'odontoiatra', 'dentale', 'denti', 'dente'],
      ['dentista', 'dente', 'denti', 'primo soccorso', 'medico', 'salute'],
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
        'salute',
        'oculista',
        'cardiologo',
        'dermatologo',
      ],
      ['primo soccorso', 'medico', 'salute', 'farmacia', 'ospedale', 'croce'],
    ),
    (
      [
        'assicurazione',
        'assicurazioni',
        'polizza',
        'polizze',
        'rca',
        'rc auto',
      ],
      ['scudo', 'assicurazione', 'contratto'],
    ),
    (
      [
        'bollo auto',
        'revisione auto',
        'tagliando',
        'meccanico',
        'automobile',
        'auto',
        'macchina',
        'pneumatici',
        'carburante',
        'benzina',
        'parcheggio',
        'patente',
      ],
      ['auto', 'automobile', 'macchina', 'trasporti', 'chiave inglese'],
    ),
    (
      [
        'telefono',
        'telefonia',
        'cellulare',
        'smartphone',
        'ricarica telefonica',
        'sim',
        'internet',
        'fibra',
        'wifi',
      ],
      ['smartphone', 'telefono', 'cellulare', 'wifi', 'computer'],
    ),
    (
      [
        'bolletta luce',
        'energia elettrica',
        'elettricita',
        'elettrica',
        'luce',
        'lampadina',
      ],
      [
        'lampadina',
        'luce',
        'elettricita',
        'energia',
        'portafoglio',
        'ricevuta',
      ],
    ),
    (
      ['bolletta gas', 'gas', 'metano', 'riscaldamento', 'caldaia'],
      ['gas', 'fiamma', 'caldaia', 'ricevuta', 'portafoglio'],
    ),
    (
      ['bolletta acqua', 'acqua', 'idraulico'],
      ['acqua', 'rubinetto', 'goccia', 'ricevuta'],
    ),
    (
      ['affitto', 'locazione', 'contratto di affitto', 'rata mutuo'],
      ['contratto', 'casa', 'chiave', 'documento'],
    ),
    (
      ['condominio', 'condominiali', 'casa', 'abitazione', 'manutenzione casa'],
      ['casa', 'edificio', 'chiave', 'contratto'],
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
      ],
      ['documento', 'ricevuta', 'calcolatrice', 'portafoglio'],
    ),
    (
      ['compleanno', 'anniversario', 'regalo', 'festa', 'onomastico'],
      ['regalo', 'torta', 'compleanno', 'festa', 'cuore'],
    ),
    (
      ['veterinario', 'cane', 'gatto', 'animale', 'animali'],
      ['animale', 'cane', 'gatto', 'zampa', 'veterinario'],
    ),
    (
      ['treno', 'ferrovia', 'biglietto ferroviario'],
      ['treno', 'trasporti', 'biglietto'],
    ),
    (
      ['aereo', 'volo', 'aeroporto', 'biglietto aereo'],
      ['aereo', 'valigia', 'viaggio', 'biglietto'],
    ),
    (
      ['viaggio', 'vacanza', 'hotel', 'albergo', 'prenotazione hotel'],
      ['valigia', 'viaggio', 'hotel', 'aereo', 'mappa'],
    ),
    (
      ['ristorante', 'pranzo', 'cena', 'pizza', 'pizzeria', 'aperitivo'],
      ['ristorante', 'posate', 'piatto', 'pizza', 'cibo'],
    ),
    (
      ['spesa', 'supermercato', 'alimentari', 'acquisti', 'shopping'],
      ['carrello', 'spesa', 'borsa', 'shopping', 'portafoglio'],
    ),
    (
      [
        'palestra',
        'allenamento',
        'tennis',
        'padel',
        'partita',
        'sport',
        'calcio',
      ],
      ['sport', 'palestra', 'racchetta', 'pallone', 'peso'],
    ),
    (
      ['scuola', 'universita', 'esame', 'lezione', 'corso', 'studio'],
      ['libro', 'scuola', 'quaderno', 'matita', 'documento'],
    ),
    (
      ['riunione', 'meeting', 'lavoro', 'colloquio', 'ufficio', 'cliente'],
      ['valigetta', 'lavoro', 'ufficio', 'computer', 'calendario', 'cartella'],
    ),
    (
      [
        'passaporto',
        'carta identita',
        'carta di identita',
        'documento',
        'documenti',
        'rinnovo documento',
        'firma',
        'contratto',
      ],
      ['documento', 'contratto', 'cartella'],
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
      ['portafoglio', 'banca', 'soldi', 'carta credito', 'ricevuta'],
    ),
    (
      ['bolletta', 'fattura', 'ricevuta', 'pagamento', 'pagare'],
      ['ricevuta', 'portafoglio', 'documento'],
    ),
    (
      ['appuntamento', 'promemoria', 'ricordare'],
      ['calendario', 'agenda', 'orologio', 'sveglia'],
    ),
  ];

  static String? choose({
    required String title,
    required Iterable<String> systemImages,
    String? category,
    String? categoryImage,
    String? currentImage,
    bool userSelected = false,
  }) {
    // Includes a deliberately removed image (null): explicit user intent wins.
    if (userSelected) return currentImage;
    final available = <String, String>{};
    final paths =
        systemImages
            .map(_path)
            .where(
              (p) =>
                  p.startsWith('assets/images/') &&
                  RegExp(
                    r'\.(png|jpe?g|webp|gif|bmp)$',
                    caseSensitive: false,
                  ).hasMatch(p),
            )
            .toSet()
            .toList()
          ..sort();
    for (final path in paths) {
      final label = _label(path);
      if (label.isNotEmpty) available.putIfAbsent(label, () => path);
    }
    // If the device catalog could not be loaded, do not change the existing choice.
    if (paths.isEmpty) return currentImage;

    String? findLabel(String alias) {
      final clean = _fold(alias);
      if (available.containsKey(clean)) return available[clean];
      for (final entry in available.entries) {
        if (_has(entry.key, clean)) return entry.value;
      }
      return null;
    }

    String? matchText(String value, {bool allowGeneric = true}) {
      final text = _fold(value);
      if (text.isEmpty) return null;
      // Try exact descriptive filename matches before generic rules, but after
      // specific semantic rules; "pagare" alone must not outrank a subject.
      final matches =
          available.keys
              .where((label) => label.length >= 3 && _has(text, label))
              .toList()
            ..sort((a, b) {
              final length = b.length.compareTo(a.length);
              return length != 0 ? length : a.compareTo(b);
            });
      for (var i = 0; i < _rules.length; i++) {
        if (i == _rules.length - 2) {
          if (matches.isNotEmpty) return available[matches.first];
          if (!allowGeneric) return null;
        }
        final rule = _rules[i];
        if (!rule.$1.any((word) => _has(text, word))) continue;
        // Prefer a concrete icon mentioned in the interpreted title (e.g.
        // an existing "padel" icon instead of the generic sports icon).
        for (final label in matches) {
          if ([...rule.$1, ...rule.$2].any((alias) => _has(label, alias))) {
            return available[label];
          }
        }
        for (final alias in rule.$2) {
          final path = findLabel(alias);
          if (path != null) return path;
        }
      }
      return matches.isEmpty ? null : available[matches.first];
    }

    final titleMatch = matchText(title, allowGeneric: false);
    if (titleMatch != null) return titleMatch;
    final knownCategoryImage = categoryImage == null
        ? null
        : _path(categoryImage);
    final validCategoryImage =
        knownCategoryImage != null && paths.contains(knownCategoryImage);
    final categoryLabel = _fold(category ?? '');
    final genericCategory = const {
      '',
      'altro',
      'generico',
      'generale',
      'varie',
    }.contains(categoryLabel);
    if (!genericCategory) {
      if (validCategoryImage) return knownCategoryImage;
      final categoryMatch = matchText(category ?? '');
      if (categoryMatch != null) return categoryMatch;
    }
    final genericTitleMatch = matchText(title);
    if (genericTitleMatch != null) return genericTitleMatch;
    if (validCategoryImage) return knownCategoryImage;
    final neutralImage = findLabel('cartella') ?? findLabel('calendario');
    if (neutralImage != null) return neutralImage;
    final knownCurrentImage = currentImage == null ? null : _path(currentImage);
    return knownCurrentImage != null && paths.contains(knownCurrentImage)
        ? knownCurrentImage
        : null;
  }
}
