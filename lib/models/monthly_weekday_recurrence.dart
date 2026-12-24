/// Calendar-based monthly recurrence, stored as the existing periodicity text.
/// The ordinal weekday is independent of the day number of the first date.
class MonthlyWeekdayRecurrence {
  final int ordinal; // 1..4; -1 is the last weekday in the month.
  final int weekday; // DateTime.monday .. DateTime.sunday.

  const MonthlyWeekdayRecurrence(this.ordinal, this.weekday)
    : assert(ordinal == -1 || (ordinal >= 1 && ordinal <= 4)),
      assert(weekday >= 1 && weekday <= 7);

  static const _ordinals = {
    1: 'Primo',
    2: 'Secondo',
    3: 'Terzo',
    4: 'Quarto',
    -1: 'Ultimo',
  };
  static const weekdays = [
    'lunedì',
    'martedì',
    'mercoledì',
    'giovedì',
    'venerdì',
    'sabato',
    'domenica',
  ];

  String get label {
    var word = _ordinals[ordinal]!;
    if (weekday == DateTime.sunday)
      word = '${word.substring(0, word.length - 1)}a';
    return '$word ${weekdays[weekday - 1]} di ogni mese';
  }

  static MonthlyWeekdayRecurrence? fromLabel(String? value) {
    if (value == null) return null;
    for (final ordinal in _ordinals.keys) {
      for (var weekday = 1; weekday <= 7; weekday++) {
        final rule = MonthlyWeekdayRecurrence(ordinal, weekday);
        if (rule.label.toLowerCase() == value.trim().toLowerCase()) return rule;
      }
    }
    return null;
  }

  /// Exact ordinal weekday in the month, preserving local clock time.
  DateTime inMonth(int year, int month, {int hour = 0, int minute = 0}) {
    final first = DateTime(year, month, 1);
    if (ordinal == -1) {
      final last = DateTime(year, month + 1, 0);
      final day = last.day - (last.weekday - weekday + 7) % 7;
      return DateTime(last.year, last.month, day, hour, minute);
    }
    final day = 1 + (weekday - first.weekday + 7) % 7 + (ordinal - 1) * 7;
    return DateTime(first.year, first.month, day, hour, minute);
  }

  DateTime nextOnOrAfter(DateTime reference, {int hour = 0, int minute = 0}) {
    final candidate = inMonth(
      reference.year,
      reference.month,
      hour: hour,
      minute: minute,
    );
    return candidate.isBefore(reference)
        ? inMonth(
            reference.year,
            reference.month + 1,
            hour: hour,
            minute: minute,
          )
        : candidate;
  }

  DateTime occurrence(DateTime base, int offset) => inMonth(
    base.year,
    base.month + offset,
    hour: base.hour,
    minute: base.minute,
  );

  bool matchesDate(DateTime date) =>
      inMonth(date.year, date.month).day == date.day;
}
