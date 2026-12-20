part of 'alarm_service.dart';

class GruppoSveglieOrario {
  final String ora;
  final List<Scadenza> scadenze;

  const GruppoSveglieOrario({
    required this.ora,
    required this.scadenze,
  });

  int get count => scadenze.length;
  int get scaduteCount => scadenze.where((s) => s.isScaduta).length;
}

TimeOfDay _parseOraSveglia(String raw) {
  final parts = raw.trim().split(':');
  final h = parts.isNotEmpty ? (int.tryParse(parts[0]) ?? 9) : 9;
  final m = parts.length > 1 ? (int.tryParse(parts[1]) ?? 0) : 0;
  return TimeOfDay(hour: h.clamp(0, 23).toInt(), minute: m.clamp(0, 59).toInt());
}

String _normalizeOra(String raw) => formatAttivitaTime(_parseOraSveglia(raw));

/// Rileva le sveglie attive per oggi (comprese le scadute con allarme quotidiano) raggruppate per orario.
List<GruppoSveglieOrario> _raggruppaSveglie(
  List<Scadenza> scadenze, {
  bool ripetiScadute = true,
}) {
  final now = DateTime.now();
  final oggi = DateTime(now.year, now.month, now.day);

  final Map<String, List<Scadenza>> byOra = {};
  for (final s in scadenze) {
    if (s.eseguita || !s.attiva || !s.svegliaAttiva) continue;
    final d = DateTime(s.dataScadenza.year, s.dataScadenza.month, s.dataScadenza.day);
    if (d != oggi && !(d.isBefore(oggi) && ripetiScadute)) continue;
    final key = _normalizeOra(s.oraSveglia);
    byOra.putIfAbsent(key, () => []).add(s);
  }

  final gruppi = byOra.entries.map((entry) {
    final list = entry.value
      ..sort((a, b) => a.dataScadenza.compareTo(b.dataScadenza));
    return GruppoSveglieOrario(ora: entry.key, scadenze: list);
  }).toList()
    ..sort((a, b) => a.ora.compareTo(b.ora));

  return gruppi;
}
