/// Conservative, entirely local Italian command interpreter.
class VoiceActivityDraft {
  final String title;
  final DateTime? date;
  final int? hour;
  final int? minute;
  final String? category;
  final double? amount;
  final bool? isIncome;
  final List<String> issues;
  const VoiceActivityDraft({
    required this.title,
    this.date,
    this.hour,
    this.minute,
    this.category,
    this.amount,
    this.isIncome,
    required this.issues,
  });
  bool get complete =>
      title.isNotEmpty &&
      date != null &&
      hour != null &&
      minute != null &&
      issues.isEmpty;
}

class VoiceActivityParser {
  static const _months = [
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
  static const _weekdays = [
    'lunedi',
    'martedi',
    'mercoledi',
    'giovedi',
    'venerdi',
    'sabato',
    'domenica',
  ];
  static const _units = [
    'zero',
    'uno',
    'due',
    'tre',
    'quattro',
    'cinque',
    'sei',
    'sette',
    'otto',
    'nove',
    'dieci',
    'undici',
    'dodici',
    'tredici',
    'quattordici',
    'quindici',
    'sedici',
    'diciassette',
    'diciotto',
    'diciannove',
  ];
  static const _tens = [
    'venti',
    'trenta',
    'quaranta',
    'cinquanta',
    'sessanta',
    'settanta',
    'ottanta',
    'novanta',
  ];
  static final _numbers = <String, int>{
    'un': 1,
    'una': 1,
    'mezzogiorno': 12,
    'mezzanotte': 0,
    for (var i = 0; i < _units.length; i++) _units[i]: i,
    for (var i = 0; i < _tens.length; i++) _tens[i]: (i + 2) * 10,
    for (var i = 0; i < _tens.length; i++)
      for (var j = 1; j < 10; j++)
        (j == 1 || j == 8
                    ? _tens[i].substring(0, _tens[i].length - 1)
                    : _tens[i]) +
                _units[j]:
            (i + 2) * 10 + j,
    'cento': 100,
    'duecento': 200,
    'trecento': 300,
    'quattrocento': 400,
    'cinquecento': 500,
    'mille': 1000,
  };
  static String _fold(String s) => s
      .toLowerCase()
      .replaceAll('à', 'a')
      .replaceAll('è', 'e')
      .replaceAll('é', 'e')
      .replaceAll('ì', 'i')
      .replaceAll('ò', 'o')
      .replaceAll('ù', 'u');
  static int? _number(String? s) =>
      s == null ? null : int.tryParse(s) ?? _numbers[s];
  static final _num = r'(?:\d{1,7}|' + _numbers.keys.join('|') + ')';
  static String _capital(String s) =>
      s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

  /// Guided entry keeps each answer in its own field rather than joining
  /// questions and answers into one free-form sentence.
  static String guidedTitle(String answer, {required DateTime now}) {
    final rawTitle = answer.trim().replaceFirst(
      RegExp(
        r"^(?:(?:il\s+)?titolo\s+(?:e|è)\s+|titolo\s*:\s*)",
        caseSensitive: false,
      ),
      '',
    );
    final cleaned = parse(rawTitle, now: now, categories: const []).title;
    if (RegExp(
          r'^non\s+(creare|salvare|inserire|aggiungere|registrare)',
          caseSensitive: false,
        ).hasMatch(cleaned) ||
        const {
          'per',
          'si',
          'no',
          'annulla',
          'annullare',
          'attivita',
          'titolo',
          'non lo so',
        }.contains(_fold(cleaned).trim()))
      return '';
    // A booking request is represented by its subject, not its command.
    final subject = cleaned
        .replaceFirst(
          RegExp(
            r'^(?:prenotare|prenenotare|prenota|prenotazione)(?:\s+(?:il|la|un|una|del|della))?\s+',
            caseSensitive: false,
          ),
          '',
        )
        .trim();
    return _capital(subject);
  }

  static DateTime? guidedDate(String answer, {required DateTime now}) {
    if (RegExp(r'\b(?:non|oppure)\b').hasMatch(_fold(answer))) return null;
    final parsed = parse(
      'Attività ${answer.trim()}',
      now: now,
      categories: const [],
    );
    final date = parsed.date;
    final today = DateTime(now.year, now.month, now.day);
    if (date == null ||
        date.isBefore(today) ||
        parsed.issues.any(
          (issue) => issue != 'Manca un orario riconoscibile.',
        )) {
      return null;
    }
    return date;
  }

  static (int, int)? guidedTime(String answer) {
    final input = _fold(answer.trim())
        .replaceAll(RegExp(r'[.!?;,]+$'), '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    final pattern = RegExp(
      r"^(?:alle\s+|all['’]\s*|ore\s+|le\s+|a\s+)?(" +
          _num +
          r')(?:(?:\s+e\s+|:|\.|\s+)(un quarto|mezza|mezzo|zero\s+' +
          _num +
          '|' +
          _num +
          r'))?' +
          r'(?:\s+(di mattina|del mattino|di sera|di pomeriggio|del pomeriggio))?' +
          r'(?:\s+in punto)?$',
    );
    final match = pattern.firstMatch(input);
    if (match == null) return null;
    var hour = _number(match[1])!;
    final minuteText = match[2];
    final minute = minuteText == 'mezza' || minuteText == 'mezzo'
        ? 30
        : minuteText == 'un quarto'
        ? 15
        : _number(minuteText?.replaceFirst(RegExp(r'^zero\s+'), '')) ?? 0;
    final period = match[3] ?? '';
    if ((period.contains('sera') || period.contains('pomeriggio')) && hour < 12)
      hour += 12;
    if (period.contains('mattin') && hour == 12) hour = 0;
    if (hour < 0 || hour > 23 || minute < 0 || minute > 59) return null;
    return (hour, minute);
  }

  static VoiceActivityDraft guidedDraft({
    required String titleAnswer,
    required String dateAnswer,
    required String timeAnswer,
    required DateTime now,
  }) {
    final title = guidedTitle(titleAnswer, now: now);
    final date = guidedDate(dateAnswer, now: now);
    final time = guidedTime(timeAnswer);
    final issues = <String>[
      if (title.isEmpty) 'Manca il titolo.',
      if (date == null) 'Data non riconosciuta o già trascorsa.',
      if (time == null) 'Orario non riconosciuto o non valido.',
      if (date != null &&
          time != null &&
          DateTime(
            date.year,
            date.month,
            date.day,
            time.$1,
            time.$2,
          ).isBefore(now))
        'La data e l’orario risultano già trascorsi.',
    ];
    return VoiceActivityDraft(
      title: title,
      date: date,
      hour: time?.$1,
      minute: time?.$2,
      issues: issues,
    );
  }

  static VoiceActivityDraft parse(
    String input, {
    required DateTime now,
    required List<String> categories,
  }) {
    final original = input.trim();
    final work = _fold(original);
    final issues = <String>[];
    final used = List<bool>.filled(work.length, false);
    bool available(RegExpMatch m) =>
        !used.sublist(m.start, m.end).contains(true);
    void mark(RegExpMatch m) {
      for (var i = m.start; i < m.end; i++) {
        used[i] = true;
      }
    }

    List<RegExpMatch> matches(String pattern) =>
        RegExp(pattern).allMatches(work).where(available).toList();
    final today = DateTime(now.year, now.month, now.day);
    final dates = <DateTime>[];
    void addDate(int y, int m, int d, {bool roll = false}) {
      if (y < 2020 || y > 2040 || m < 1 || m > 12 || d < 1 || d > 31) {
        issues.add('Data non valida o fuori intervallo.');
        return;
      }
      var dt = DateTime(y, m, d);
      if (dt.month != m || dt.day != d) {
        issues.add('Data non valida.');
        return;
      }
      if (roll && dt.isBefore(today)) dt = DateTime(y + 1, m, d);
      if (dt.month != m || dt.day != d || dt.year < 2020 || dt.year > 2040) {
        issues.add('Data fuori intervallo o non valida.');
        return;
      }
      dates.add(dt);
    }

    for (final m in matches(
      r'\b(?:il\s+)?(\d{1,2})[/\-](\d{1,2})(?:[/\-](\d{4}|\d{2}))?\b',
    )) {
      final year = m[3] == null ? now.year : int.parse(m[3]!);
      addDate(
        year < 100 ? 2000 + year : year,
        int.parse(m[2]!),
        int.parse(m[1]!),
        roll: m[3] == null,
      );
      mark(m);
    }
    for (final m in matches(
      r'\b(?:il\s+)?(' +
          _num +
          r')\s+(' +
          _months.join('|') +
          r')(?:\s+(\d{4}|duemila(?:venti|trenta|quaranta|[a-z]+)))?\b',
    )) {
      final yearText = m[3];
      final year = yearText == null
          ? now.year
          : int.tryParse(yearText) ??
                (yearText.startsWith('duemila')
                    ? 2000 + (_number(yearText.substring(7)) ?? -9999)
                    : -1);
      addDate(
        year,
        _months.indexOf(m[2]!) + 1,
        _number(m[1])!,
        roll: yearText == null,
      );
      mark(m);
    }
    for (final m in matches(r'\b(oggi|domani|dopodomani|dopo domani)\b')) {
      final offset = m[1] == 'oggi'
          ? 0
          : m[1] == 'domani'
          ? 1
          : 2;
      dates.add(DateTime(now.year, now.month, now.day + offset));
      mark(m);
    }
    for (final m in matches(r'\b(?:tra|fra)\s+(' + _num + r')\s+giorni?\b')) {
      final days = _number(m[1])!;
      if (days > 3650) {
        issues.add('Intervallo di giorni troppo grande.');
      } else {
        dates.add(DateTime(now.year, now.month, now.day + days));
      }
      mark(m);
    }
    for (final m in matches(
      r'\b(?:il\s+)?(' + _weekdays.join('|') + r')(?:\s+(prossim[oa]))?\b',
    )) {
      var offset = (_weekdays.indexOf(m[1]!) + 1 - today.weekday + 7) % 7;
      if (offset == 0 && m[2] != null) offset = 7;
      dates.add(DateTime(now.year, now.month, now.day + offset));
      mark(m);
    }

    final amounts = <double>[];
    bool? income;
    for (final m in matches(
      r'\b(?:(entrata|uscita|importo)(?:\s+di)?\s+)?(\d+(?:[,.]\d{1,2})?|' +
          _num +
          r')\s+euro\b',
    )) {
      final value =
          double.tryParse(m[2]!.replaceAll(',', '.')) ??
          _number(m[2])?.toDouble();
      if (value != null && value.isFinite) amounts.add(value);
      if (m[1] != null && m[1] != 'importo') income = m[1] == 'entrata';
      mark(m);
    }

    final times = <List<int>>[];
    final timePattern =
        r"\b(?:alle\s+|all['’]|ore\s+|a\s+(?=mezzogiorno|mezzanotte))(" +
        _num +
        r')(?:(?:\s+e\s+|:|\.|\s+)(un quarto|mezza|mezzo|' +
        _num +
        r')\b(?!\s+euro))?' +
        r'(?:\s+(di mattina|del mattino|di sera|di pomeriggio|del pomeriggio))?\b';
    for (final m in matches(timePattern)) {
      var h = _number(m[1])!;
      final min = m[2] == 'mezza' || m[2] == 'mezzo'
          ? 30
          : m[2] == 'un quarto'
          ? 15
          : _number(m[2]) ?? 0;
      final period = m[3] ?? '';
      if ((period.contains('sera') || period.contains('pomeriggio')) && h < 12)
        h += 12;
      if (period.contains('mattin') && h == 12) h = 0;
      if (h > 23 || min > 59) {
        issues.add('Orario non valido.');
      } else {
        times.add([h, min]);
      }
      mark(m);
    }
    for (final m in matches(r'\b(\d{1,2}):(\d{2})\b')) {
      final h = int.parse(m[1]!), min = int.parse(m[2]!);
      if (h > 23 || min > 59) {
        issues.add('Orario non valido.');
      } else {
        times.add([h, min]);
      }
      mark(m);
    }
    String? category;
    final sorted = [...categories]
      ..sort((a, b) => b.length.compareTo(a.length));
    for (final cat in sorted) {
      for (final m in matches(
        r'\bcategoria\s+' + RegExp.escape(_fold(cat)) + r'\b',
      )) {
        if (category != null) issues.add('Più categorie indicate.');
        category = cat;
        mark(m);
      }
    }

    final remainder = StringBuffer();
    for (var i = 0; i < original.length; i++) {
      remainder.write(used[i] ? ' ' : original[i]);
    }
    var title = remainder.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
    title = title.replaceFirst(
      RegExp(
        r"^(?:per favore\s+)?(?:crea|aggiungi|inserisci|registra)\s+(?:(?:questa|questo|una|un|la|il)\s+)?(?:(?:nuov[ao]\s+)?(?:attivit[aà]|scadenza|promemoria)(?:\s+|$)(?:per\s+)?)?",
        caseSensitive: false,
      ),
      '',
    );
    title = title.replaceFirst(
      RegExp(r'^ricordami(?:\s+|$)(?:di\s+)?', caseSensitive: false),
      '',
    );
    title = title.replaceAll(RegExp(r'^[\s,.;:-]+|[\s,.;:-]+$'), '');
    final remaining = _fold(title);
    if (RegExp(
      r'\b(categoria|euro|ogni|ripeti|ricorrente|mensile|annuale|settimana|sveglia|notifica|note|alle|ore|duemila[a-z]*|oppure|anche|dalle|fino)\b',
    ).hasMatch(remaining)) {
      issues.add(
        'Alcune indicazioni non sono interpretabili con certezza: controlla i campi.',
      );
    }
    if (dates.any((d) => d.year < 2020 || d.year > 2040))
      issues.add('Data fuori intervallo.');
    if (dates.length > 1) issues.add('Sono state indicate più date.');
    if (times.length > 1) issues.add('Sono stati indicati più orari.');
    if (amounts.length > 1) issues.add('Sono stati indicati più importi.');
    if (RegExp(r'^non\s+(creare|salvare|inserire|aggiungere)')
        .hasMatch(remaining))
      issues.add('La frase sembra negare l’inserimento.');
    if (title.isEmpty) issues.add('Manca il titolo.');
    if (dates.isEmpty) issues.add('Manca una data riconoscibile.');
    if (times.isEmpty) issues.add('Manca un orario riconoscibile.');
    if (dates.length == 1 && times.length == 1) {
      final day = dates.single;
      final due = DateTime(
        day.year,
        day.month,
        day.day,
        times.single[0],
        times.single[1],
      );
      if (due.isBefore(now))
        issues.add('La data e l’orario risultano già trascorsi.');
    }
    return VoiceActivityDraft(
      title: _capital(title),
      date: dates.length == 1 ? dates.single : null,
      hour: times.length == 1 ? times.single[0] : null,
      minute: times.length == 1 ? times.single[1] : null,
      category: category,
      amount: amounts.length == 1 ? amounts.single : null,
      isIncome: income,
      issues: issues,
    );
  }
}
