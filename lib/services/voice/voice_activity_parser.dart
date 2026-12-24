import '../../models/monthly_weekday_recurrence.dart';

/// Conservative, entirely local Italian command interpreter.
class VoiceActivityDraft {
  final String title;
  final DateTime? date;
  final int? hour;
  final int? minute;
  final String? category;
  final double? amount;
  final bool? isIncome;
  final bool? alarm;
  final bool? advanceEnabled;
  final int? advanceMinutes;
  final String? periodicity;
  final String? occurrenceId;
  final String? notes;
  final List<String> issues;
  const VoiceActivityDraft({
    required this.title,
    this.date,
    this.hour,
    this.minute,
    this.category,
    this.amount,
    this.isIncome,
    this.alarm,
    this.advanceEnabled,
    this.advanceMinutes,
    this.periodicity,
    this.occurrenceId,
    this.notes,
    required this.issues,
  });
  VoiceActivityDraft withCategory(String value) => VoiceActivityDraft(
    title: title,
    date: date,
    hour: hour,
    minute: minute,
    category: value,
    amount: amount,
    isIncome: isIncome,
    alarm: alarm,
    advanceEnabled: advanceEnabled,
    advanceMinutes: advanceMinutes,
    periodicity: periodicity,
    occurrenceId: occurrenceId,
    notes: notes,
    issues: issues,
  );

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
  // Longer expressions must be consumed before individual weekday tokens.
  static final _monthlyWeekdayPattern =
      r"\b(?:(?:il|la)\s+|l['’]\s*)?(prim[oa]|second[oa]|terz[oa]|quart[oa]|ultim[oa])\s+(" +
      _weekdays.join('|') +
      r')\s+(?:di\s+ogni\s+mese|ogni\s+mese|del\s+mese\s+(?:ogni mese|tutti i mesi)|di\s+tutti\s+i\s+mesi)\b';
  static int _ordinal(String word) {
    if (word.startsWith('prim')) return 1;
    if (word.startsWith('second')) return 2;
    if (word.startsWith('terz')) return 3;
    if (word.startsWith('quart')) return 4;
    return -1;
  }

  static int? _number(String? s) =>
      s == null ? null : int.tryParse(s) ?? _numbers[s];
  static final _num = r'(?:\d{1,7}|' + _numbers.keys.join('|') + ')';
  static String _capital(String s) =>
      s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

  /// Guided entry keeps each answer in its own field rather than joining
  /// questions and answers into one free-form sentence.
  static String guidedTitle(
    String answer, {
    required DateTime now,
    List<String> categories = const [],
  }) {
    final rawTitle = answer.trim().replaceFirst(
      RegExp(
        r"^(?:(?:il\s+)?titolo\s+(?:e|è)\s+|titolo\s*:\s*)",
        caseSensitive: false,
      ),
      '',
    );
    final cleaned = parse(rawTitle, now: now, categories: categories).title;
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

  static VoiceActivityDraft? _guidedDateDraft(
    String answer, {
    required DateTime now,
  }) {
    if (RegExp(r'\b(?:non|oppure)\b').hasMatch(_fold(answer))) return null;
    final parsed = parse(
      'Attività ${answer.trim()}',
      now: now,
      categories: const [],
    );
    final date = parsed.date;
    final today = DateTime(now.year, now.month, now.day);
    // Date-only answers must not silently ignore unrecognised qualifiers.
    final remainder = _fold(parsed.title)
        .replaceAll(RegExp(r'[^a-z0-9 ]'), ' ')
        .trim();
    final words = remainder.split(RegExp(r'\s+'));
    if (date == null ||
        date.isBefore(today) ||
        parsed.issues.any(
          (issue) => !const {
            'Manca un orario riconoscibile.',
            'Orario non valido.',
            'Sono stati indicati più orari.',
            'La data e l’orario risultano già trascorsi.',
          }.contains(issue),
        ) ||
        words.any(
          (word) => !const {
            'attivita',
            'per',
            'il',
            'la',
            'di',
            'del',
            'della',
            'direi',
            'va',
            'bene',
            'grazie',
            'e',
          }.contains(word),
        )) {
      return null;
    }
    return parsed;
  }

  static DateTime? guidedDate(String answer, {required DateTime now}) =>
      _guidedDateDraft(answer, now: now)?.date;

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
    List<String> categories = const [],
  }) {
    final title = guidedTitle(titleAnswer, now: now, categories: categories);
    final explicit = parse(titleAnswer, now: now, categories: categories);
    final category = explicit.issues.contains('Più categorie indicate.')
        ? null
        : explicit.category;
    final dateDraft = _guidedDateDraft(dateAnswer, now: now);
    var date = dateDraft?.date;
    final (int, int)? embeddedTime =
        dateDraft != null &&
            dateDraft.hour != null &&
            dateDraft.minute != null &&
            !dateDraft.issues.contains('Orario non valido.') &&
            !dateDraft.issues.contains('Sono stati indicati più orari.')
        ? (dateDraft.hour!, dateDraft.minute!)
        : null;
    final time = timeAnswer.trim().isEmpty
        ? embeddedTime
        : guidedTime(timeAnswer);
    final recurring = MonthlyWeekdayRecurrence.fromLabel(
      dateDraft?.periodicity,
    );
    if (recurring != null && date != null && time != null) {
      date = recurring.nextOnOrAfter(now, hour: time.$1, minute: time.$2);
      date = DateTime(date.year, date.month, date.day);
    }
    final issues = <String>[
      if (title.isEmpty) 'Manca il titolo.',
      if (date == null) 'Data non riconosciuta o già trascorsa.',
      if (date != null && date.year > 2040) 'Data fuori intervallo.',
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
      category: category,
      periodicity: dateDraft?.periodicity,
      issues: issues,
    );
  }

  /// Free dictation adds the supported activity settings to the conservative
  /// title/date/time/category/amount interpreter. Unclear commands are flagged
  /// instead of silently turning into a title or saving the wrong settings.
  static VoiceActivityDraft parseFree(
    String input, {
    required DateTime now,
    required List<String> categories,
  }) {
    var text = input.trim();
    final issues = <String>[
      if (RegExp(
        r'\bquint[oa]\s+(?:lunedi|martedi|mercoledi|giovedi|venerdi|sabato|domenica)\s+(?:di\s+)?ogni\s+mese\b',
      ).hasMatch(_fold(text)))
        'La quinta occorrenza del mese non è disponibile.',
    ];
    bool? alarm, advance;
    int? advanceMinutes;
    String? periodicity, occurrenceId, notes;
    void extract(String pattern, void Function(RegExpMatch) onMatch) {
      final folded = _fold(text);
      final protected = RegExp(_monthlyWeekdayPattern)
          .allMatches(folded)
          .toList();
      final matches = RegExp(pattern)
          .allMatches(folded)
          .where(
            (m) => !protected.any((p) => m.start < p.end && p.start < m.end),
          )
          .toList();
      for (final m in matches) {
        onMatch(m);
      }
      for (final m in matches.reversed) {
        text = text.replaceRange(m.start, m.end, ' ');
      }
    }

    // Notes are an explicitly marked final free-text field.
    final note = RegExp(r'\b(?:note|nota)(?:\s*[:=]\s*|\s+)(.+)$')
        .firstMatch(_fold(text));
    if (note != null) {
      notes = text.substring(note.end - note[1]!.length, note.end).trim();
      text = text.substring(0, note.start);
    }
    text = text.replaceAll(
      RegExp(r"\bun['’]ora\b", caseSensitive: false),
      'una ora',
    );
    void setAlarm(bool value) {
      if (alarm != null && alarm != value)
        issues.add('Indicazioni contrastanti per la sveglia.');
      alarm = value;
    }

    void setAdvance(bool value, [int? minutes]) {
      if ((advance != null && advance != value) ||
          (advanceMinutes != null &&
              minutes != null &&
              advanceMinutes != minutes)) {
        issues.add('Indicazioni contrastanti per il preavviso.');
      }
      advance = value;
      if (minutes != null) advanceMinutes = minutes;
    }

    extract(
      r'\b(?:senza\s+(?:la\s+|una\s+)?sveglia(?:\s+sonora)?|(?:disattiva|non attivare)\s+(?:la\s+)?sveglia|sveglia(?:\s+sonora)?\s+disattivat[ao])\b',
      (_) => setAlarm(false),
    );
    extract(
      r'\b(?:con\s+(?:la\s+|una\s+)?sveglia(?:\s+sonora)?|attiva\s+(?:la\s+)?sveglia|sveglia(?:\s+sonora)?\s+attiv[ao])\b',
      (_) => setAlarm(true),
    );
    extract(
      r'\b(?:senza\s+(?:preavviso|notific[ae](?:\s+anticipat[ae])?)|(?:disattiva|non attivare)\s+(?:il\s+|la\s+)?(?:preavviso|notifica anticipata)|(?:preavviso|notifica anticipata)\s+disattivat[ao])\b',
      (_) => setAdvance(false),
    );
    extract(
      r'\b(?:(?:con\s+(?:un\s+|una\s+)?)?(?:preavviso|anticipo|notifica(?:\s+anticipata)?|avvisami|ricordamelo)(?:\s+di)?\s+)(mezz[ao]\s+ora|(?:' +
          _num +
          r')\s+(?:minut[oi]|or[ae]|giorn[oi]|settiman[ae]))(?:\s+(?:prima|di anticipo))?\b',
      (m) {
        final parts = m[1]!.split(RegExp(r'\s+'));
        final n = _number(parts.first);
        final unit = parts.last;
        final minutes = parts.first.startsWith('mezz')
            ? 30
            : n == null
            ? 0
            : n *
                  (unit.startsWith('minut')
                      ? 1
                      : unit.startsWith('or')
                      ? 60
                      : unit.startsWith('giorn')
                      ? 1440
                      : 10080);
        if (!const {15, 30, 60, 180, 1440, 2880, 10080}.contains(minutes)) {
          issues.add(
            'Preavviso non disponibile: scegli un anticipo previsto dall’app.',
          );
        } else {
          setAdvance(true, minutes);
        }
      },
    );
    extract(
      r'\b(?:attiva\s+(?:il\s+|la\s+)?(?:preavviso|notifica anticipata)|(?:preavviso|notifica anticipata)\s+attiv[ao])\b',
      (_) => setAdvance(true),
    );
    void setPeriod(String value) {
      if (periodicity != null && periodicity != value)
        issues.add('Più frequenze indicate.');
      periodicity = value;
    }

    extract(
      r'\b(?:una\s+tantum|non\s+ricorrente|senza\s+ripetizione)\b',
      (_) => setPeriod('Una tantum'),
    );
    extract(
      r'\b(?:(?:ripeti|ripetizione|frequenza|ricorrente)(?:\s+con frequenza)?\s+)?(mensile|bimestrale|trimestrale|quadrimestrale|annuale)\b',
      (m) => setPeriod(_capital(m[1]!)),
    );
    extract(
      r'\b(?:ripeti\s+)?ogni\s+(mese|anno|due mesi|tre mesi|quattro mesi|2 mesi|3 mesi|4 mesi)\b',
      (m) {
        final value = m[1]!;
        setPeriod(
          value == 'mese'
              ? 'Mensile'
              : value == 'anno'
              ? 'Annuale'
              : value == 'due mesi' || value == '2 mesi'
              ? 'Bimestrale'
              : value == 'tre mesi' || value == '3 mesi'
              ? 'Trimestrale'
              : 'Quadrimestrale',
        );
      },
    );
    extract(r'\b(?:per\s+)?(' + _num + r')\s+(?:occorrenze|volte)\b', (m) {
      final n = _number(m[1]);
      if (n != 2 && n != 3 && n != 4) {
        issues.add('Numero di occorrenze non disponibile: scegli 2, 3 o 4.');
      } else {
        if (occurrenceId != null && occurrenceId != '$n')
          issues.add('Più durate di ripetizione indicate.');
        occurrenceId = '$n';
      }
    });
    extract(r'\bper\s+(sei mesi|6 mesi|un anno|1 anno|cinque anni|5 anni)\b', (
      m,
    ) {
      final value = m[1]!;
      final id = value.endsWith('mesi')
          ? '6_mesi'
          : value.endsWith('anni')
          ? '5_anni'
          : '1_anno';
      if (occurrenceId != null && occurrenceId != id)
        issues.add('Più durate di ripetizione indicate.');
      occurrenceId = id;
    });
    // Remove a connector left after extracting the final option, not action verbs.
    text = text.replaceAll(RegExp(r'\b(?:con|e|per)\s*[,.;]*\s*$'), '').trim();
    final base = parse(text, now: now, categories: categories);
    if (base.periodicity != null) {
      if (periodicity != null && periodicity != base.periodicity) {
        issues.add('Più frequenze indicate.');
      }
      periodicity = base.periodicity;
    }
    if (occurrenceId != null &&
        (periodicity == null || periodicity == 'Una tantum')) {
      issues.add('Indica una frequenza per la ripetizione.');
    }
    final title = base.title
        .replaceFirst(
          RegExp(
            r'^(?:prenotare|prenenotare|prenota|prenotazione)(?:\s+(?:il|la|un|una|del|della))?\s+',
            caseSensitive: false,
          ),
          '',
        )
        .replaceAll(RegExp(r'\b(?:per|con|e)\s*[,.;]*\s*$'), '')
        .replaceAll(RegExp(r'[\s,.;:-]+$'), '')
        .trim();
    return VoiceActivityDraft(
      title: _capital(title),
      date: base.date,
      hour: base.hour,
      minute: base.minute,
      category: base.category,
      amount: base.amount,
      isIncome: base.isIncome,
      alarm: alarm,
      advanceEnabled: advance,
      advanceMinutes: advanceMinutes,
      periodicity: periodicity,
      occurrenceId: occurrenceId,
      notes: notes,
      issues: [
        ...base.issues,
        ...issues,
        if (RegExp(
          r'^non\s+(?:registrare|registrar[el]o|registra|crea|salva|inserisci|aggiungi)\b',
        ).hasMatch(_fold(input.trim())))
          'La frase sembra negare l’inserimento.',
      ],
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
    MonthlyWeekdayRecurrence? monthlyWeekday;
    for (final m in matches(_monthlyWeekdayPattern)) {
      final rule = MonthlyWeekdayRecurrence(
        _ordinal(m[1]!),
        _weekdays.indexOf(m[2]!) + 1,
      );
      if (monthlyWeekday != null) issues.add('Più frequenze indicate.');
      monthlyWeekday = rule;
      dates.add(rule.nextOnOrAfter(today));
      mark(m);
    }
    // e.g. "tra quattro sabati": count the next strictly future Saturday as 1.
    final pluralWeekdays = [..._weekdays, 'sabati', 'domeniche'];
    for (final m in matches(
      r'\b(?:tra|fra)\s+(' +
          _num +
          r')\s+(' +
          pluralWeekdays.join('|') +
          r')\b',
    )) {
      final count = _number(m[1])!;
      final word = m[2]!;
      final weekday = word == 'sabati'
          ? DateTime.saturday
          : word == 'domeniche'
          ? DateTime.sunday
          : _weekdays.indexOf(word) + 1;
      if (count < 1 || count > 520) {
        issues.add('Intervallo di settimane non valido.');
      } else {
        var offset = (weekday - today.weekday + 7) % 7;
        if (offset == 0) offset = 7;
        dates.add(
          DateTime(now.year, now.month, now.day + offset + (count - 1) * 7),
        );
      }
      mark(m);
    }
    // A named weekday of a future calendar week denotes that weekday
    // within the week N weeks after the present Monday.
    final weekdayWeeksPattern =
        r'\b(?:(?:il|la)\s+)?(' +
        _weekdays.join('|') +
        r')\s+(?:tra|fra)\s+(' +
        _num +
        r')\s+settiman[ae]\b';
    final weeksWeekdayPattern =
        r'\b(?:tra|fra)\s+(' +
        _num +
        r')\s+settiman[ae]\s+(?:(?:il|la)\s+)?(' +
        _weekdays.join('|') +
        r')\b';
    void addRelativeWeekday(String weekdayName, int weeks) {
      final weekday = _weekdays.indexOf(weekdayName) + 1;
      if (weeks < 1 || weeks > 520) {
        issues.add('Intervallo di settimane non valido.');
        return;
      }
      dates.add(
        DateTime(
          now.year,
          now.month,
          now.day - (today.weekday - 1) + weeks * 7 + weekday - 1,
        ),
      );
    }

    for (final m in matches(weekdayWeeksPattern)) {
      addRelativeWeekday(m[1]!, _number(m[2])!);
      mark(m);
    }
    for (final m in matches(weeksWeekdayPattern)) {
      addRelativeWeekday(m[2]!, _number(m[1])!);
      mark(m);
    }
    // A weekday of the next month is a single date, not a recurrent event.
    for (final m in matches(
      r"\b(?:(?:il|la)\s+|l['’]\s*)?(prim[oa]|second[oa]|terz[oa]|quart[oa]|ultim[oa])\s+(" +
          _weekdays.join('|') +
          r')\s+(?:del\s+prossimo\s+mese|del\s+mese\s+prossimo|di\s+questo\s+mese|del\s+mese\s+corrente)\b',
    )) {
      final rule = MonthlyWeekdayRecurrence(
        _ordinal(m[1]!),
        _weekdays.indexOf(m[2]!) + 1,
      );
      final isNext = m[0]!.contains('prossimo');
      final date = rule.inMonth(now.year, now.month + (isNext ? 1 : 0));
      if (date.isBefore(today)) {
        issues.add('Data già trascorsa.');
      } else {
        dates.add(date);
      }
      mark(m);
    }
    // The next calendar week begins on Monday, not seven days from the
    // requested weekday. This is important even when today is Sunday.
    final weekPattern =
        r'(?:della\s+|la\s+|di\s+)?(?:prossima\s+settimana|settimana\s+prossima)';
    for (final m in matches(
      r'\b(?:il\s+|la\s+)?(' +
          _weekdays.join('|') +
          r')\s+' +
          weekPattern +
          r'\b',
    )) {
      final weekday = _weekdays.indexOf(m[1]!) + 1;
      dates.add(
        DateTime(
          now.year,
          now.month,
          now.day + (8 - today.weekday) + weekday - 1,
        ),
      );
      mark(m);
    }
    for (final m in matches(
      r'\b' +
          weekPattern +
          r'\s+(?:il\s+|la\s+)?(' +
          _weekdays.join('|') +
          r')\b',
    )) {
      final weekday = _weekdays.indexOf(m[1]!) + 1;
      dates.add(
        DateTime(
          now.year,
          now.month,
          now.day + (8 - today.weekday) + weekday - 1,
        ),
      );
      mark(m);
    }
    for (final m in matches(
      r'\b(?:tra|fra)\s+(' + _num + r')\s+settiman[ae]\b',
    )) {
      final count = _number(m[1])!;
      if (count > 520) {
        issues.add('Intervallo di settimane troppo grande.');
      } else {
        dates.add(DateTime(now.year, now.month, now.day + count * 7));
      }
      mark(m);
    }
    for (final m in matches(
      r'\b(?:(?:il|la)\s+)?(' +
          _weekdays.join('|') +
          r')(?:\s+(prossim[oa]))?\b',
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
        r"\b(?:alle\s+|all['’]\s*|ore\s+|le\s+|a\s+(?=mezzogiorno|mezzanotte))(" +
        _num +
        r')(?:(?:\s+e\s+|:|\.|\s+)(un quarto|mezza|mezzo|zero\s+' +
        _num +
        '|' +
        _num +
        r')\b(?!\s+euro))?' +
        r'(?:\s+(di mattina|del mattino|di sera|di pomeriggio|del pomeriggio))?(?:\s+in punto)?\b';
    for (final m in matches(timePattern)) {
      var h = _number(m[1])!;
      final min = m[2] == 'mezza' || m[2] == 'mezzo'
          ? 30
          : m[2] == 'un quarto'
          ? 15
          : _number(m[2]?.replaceFirst(RegExp(r'^zero\s+'), '')) ?? 0;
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
        r'\b(?:(?:nella|in|per la)\s+)?categoria\s+' +
            RegExp.escape(_fold(cat)) +
            r'\b',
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
      r'\b(categoria|euro|ogni|ripeti|ricorrente|mensile|annuale|settimana|settimane|prossimo mese|mese prossimo|sveglia|notifica|preavviso|anticipo|occorrenze|note|alle|ore|duemila[a-z]*|oppure|anche|dalle|fino)\b',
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
      if (due.isBefore(now)) {
        if (monthlyWeekday != null) {
          final next = monthlyWeekday.nextOnOrAfter(
            now,
            hour: times.single[0],
            minute: times.single[1],
          );
          dates[0] = DateTime(next.year, next.month, next.day);
          if (next.year > 2040) issues.add('Data fuori intervallo.');
        } else {
          issues.add('La data e l’orario risultano già trascorsi.');
        }
      }
    }
    return VoiceActivityDraft(
      title: _capital(title),
      date: dates.length == 1 ? dates.single : null,
      hour: times.length == 1 ? times.single[0] : null,
      minute: times.length == 1 ? times.single[1] : null,
      category: category,
      amount: amounts.length == 1 ? amounts.single : null,
      isIncome: income,
      periodicity: monthlyWeekday?.label,
      issues: issues,
    );
  }
}
