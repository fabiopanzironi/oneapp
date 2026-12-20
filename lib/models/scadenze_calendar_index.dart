import 'scadenza.dart';

/// Snapshot read-only of filtered activities. One sort, then direct day/month lookup.
class ScadenzeCalendarIndex {
  final List<Scadenza> ordered;
  final Map<DateTime, List<Scadenza>> _days = {};
  final Map<DateTime, List<Scadenza>> _months = {};

  ScadenzeCalendarIndex(Iterable<Scadenza> items)
      : ordered = List.unmodifiable(items.toList()
          ..sort((a, b) => a.dataScadenza.compareTo(b.dataScadenza))) {
    for (final item in ordered) {
      final date = item.dataScadenza;
      (_days[DateTime(date.year, date.month, date.day)] ??= []).add(item);
      (_months[DateTime(date.year, date.month)] ??= []).add(item);
    }
    _days.updateAll((_, items) => List.unmodifiable(items));
    _months.updateAll((_, items) => List.unmodifiable(items));
  }

  List<Scadenza> day(DateTime date) =>
      _days[DateTime(date.year, date.month, date.day)] ?? const [];

  List<Scadenza> month(int year, int month) =>
      _months[DateTime(year, month)] ?? const [];
}
