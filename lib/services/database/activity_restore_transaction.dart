import 'package:sqflite/sqflite.dart';

/// Inserts only activity records. Other tables are never cleared. Both modes
/// are atomic; if any insertion fails, SQLite rolls the entire restore back.
Future<int> restoreActivityRows(
  Database db,
  List<Map<String, Object?>> rows, {
  required bool replaceExisting,
}) => db.transaction(
  (txn) => restoreActivityRowsInTransaction(
    txn,
    rows,
    replaceExisting: replaceExisting,
  ),
);

Future<int> restoreActivityRowsInTransaction(
  DatabaseExecutor txn,
  List<Map<String, Object?>> rows, {
  required bool replaceExisting,
  bool allowEmpty = false,
}) async {
  if (rows.isEmpty && !allowEmpty)
    throw const FormatException('Il backup non contiene attività.');
  // Copy input, and reject malformed rows before entering a destructive operation.
  final incoming = rows
      .map((row) => Map<String, Object?>.from(row)..remove('id'))
      .toList();
  for (final row in incoming) {
    if (row['titolo'] is! String ||
        (row['titolo'] as String).trim().isEmpty ||
        row['categoria'] is! String ||
        (row['categoria'] as String).trim().isEmpty ||
        row['data_scadenza'] is! String ||
        DateTime.tryParse(row['data_scadenza'] as String) == null) {
      throw const FormatException('Il backup contiene attività non valide.');
    }
  }
  final categories = <String, String>{};
  for (final row in await txn.query('categorie', columns: ['nome'])) {
    final name = row['nome'] as String;
    categories[name.trim().toLowerCase()] = name;
  }
  final ranks = <int, int>{};
  final series = <String, String>{};
  final usedSeries = <String>{};
  if (replaceExisting) {
    await txn.delete('scadenze'); // No reset of sqlite_sequence, so IDs never collide with existing alerts.
  } else {
    final existing = await txn.query(
      'scadenze',
      columns: ['dashboard_order', 'serie_id'],
    );
    var largestRank = -1;
    for (final row in existing) {
      final rank = row['dashboard_order'];
      if (rank is int && rank > largestRank) largestRank = rank;
      final id = row['serie_id'];
      if (id is String && id.isNotEmpty) usedSeries.add(id);
    }
    final orderedRanks =
        incoming
            .map((r) => r['dashboard_order'])
            .whereType<int>()
            .toSet()
            .toList()
          ..sort();
    for (final rank in orderedRanks) {
      ranks[rank] = ++largestRank;
    }
  }
  final stamp = DateTime.now().microsecondsSinceEpoch;
  for (final row in incoming) {
    final name = (row['categoria'] as String).trim();
    final key = name.toLowerCase();
    final existing = categories[key];
    if (existing == null) {
      await txn.insert('categorie', {
        'nome': name,
      }, conflictAlgorithm: ConflictAlgorithm.ignore);
      categories[key] = name;
      row['categoria'] = name;
    } else {
      row['categoria'] = existing;
    }
    row['synced'] = 0;
    if (!replaceExisting) {
      final rank = row['dashboard_order'];
      if (rank is int) row['dashboard_order'] = ranks[rank];
      final id = row['serie_id'];
      if (id is String && id.isNotEmpty) {
        row['serie_id'] = series.putIfAbsent(id, () {
          var candidate = 'restore_${stamp}_${series.length}';
          while (usedSeries.contains(candidate)) {
            candidate = '${candidate}_1';
          }
          usedSeries.add(candidate);
          return candidate;
        });
      }
    }
    await txn.insert('scadenze', row);
  }
  return incoming.length;
}
