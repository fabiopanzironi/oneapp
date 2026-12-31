import 'scadenza.dart';

/// Snapshot read-only of filtered activities. One sort, then direct day/month lookup.
class ScadenzeCalendarIndex {
  final List<Scadenza> ordered;
  final Map<DateTime, List<Scadenza>> _days = {};
  final Map<DateTime, List<Scadenza>> _months = {};

  ScadenzeCalendarIndex(Iterable<Scadenza> items)
      : ordered = List.unmodifiable(
          items.toList()
            ..sort((a, b) {
              final da = DateTime(
                a.dataScadenza.year,
                a.dataScadenza.month,
                a.dataScadenza.day,
              );
              final db = DateTime(
                b.dataScadenza.year,
                b.dataScadenza.month,
                b.dataScadenza.day,
              );
              final date = da.compareTo(db);
              if (date != 0) return date;
              int minutes(String value) {
                final parts = value.split(':');
                return (int.tryParse(parts.first) ?? 0) * 60 +
                    (parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0);
              }

              final time =
                  minutes(a.oraSveglia).compareTo(minutes(b.oraSveglia));
              if (time != 0) return time;
              final timestamp = a.dataScadenza.compareTo(b.dataScadenza);
              return timestamp != 0
                  ? timestamp
                  : (a.id ?? 0).compareTo(b.id ?? 0);
            }),
        ) {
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
