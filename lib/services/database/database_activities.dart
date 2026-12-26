part of 'database_helper.dart';

class _DatabaseActivities {
  final DatabaseHelper _owner;
  const _DatabaseActivities(this._owner);

  Object? _fallbackNonNullValue(String colName, Scadenza s) {
    final lower = colName.toLowerCase();
    if (lower.contains('data')) {
      return s.dataScadenza.toIso8601String();
    }
    if (lower.contains('ora')) {
      return s.oraSveglia.isNotEmpty ? s.oraSveglia : '09:00';
    }
    if (lower.contains('periodic')) {
      return s.periodicita.isNotEmpty ? s.periodicita : 'Una tantum';
    }
    if (lower.contains('titol')) {
      return s.titolo.isNotEmpty ? s.titolo : 'Attività';
    }
    if (lower.contains('categori')) {
      return s.categoria.isNotEmpty ? s.categoria : 'Altro';
    }
    if (lower.contains('minuti')) {
      return s.minutiAnticipoSveglia;
    }
    if (lower.contains('import')) {
      return s.importo ?? 0.0;
    }
    if (lower.contains('entrata')) {
      return s.isEntrata ? 1 : 0;
    }
    if (lower.contains('eseguita')) {
      return s.eseguita ? 1 : 0;
    }
    if (lower.contains('attiva') || lower.contains('sveglia')) {
      return 1;
    }
    if (lower.contains('synced')) {
      return 0;
    }
    return '';
  }

  Future<Map<String, Object?>> _sanitizeScadenzaMap(
    Database db,
    Scadenza s,
  ) async {
    final colsInfo = await _owner._ensureScadenzeColumns(db);
    return _mapScadenzaForColumns(colsInfo, s);
  }

  Map<String, Object?> _mapScadenzaForColumns(
    List<Map<String, Object?>> colsInfo,
    Scadenza s,
  ) {
    final rawMap = s.toMap()..remove('id');
    final sanitized = <String, Object?>{};

    for (final col in colsInfo) {
      final name = col['name']?.toString();
      if (name == null || name.isEmpty || name == 'id') continue;
      final notNull = (col['notnull'] as int? ?? 0) == 1;

      if (rawMap.containsKey(name) && rawMap[name] != null) {
        sanitized[name] = rawMap[name];
      } else if (notNull) {
        sanitized[name] = _fallbackNonNullValue(name, s);
      } else if (rawMap.containsKey(name)) {
        sanitized[name] = rawMap[name];
      }
    }

    sanitized['image_path'] = s.imagePath;
    sanitized['allegato_path'] = s.allegatoPath;
    return sanitized;
  }

  Scadenza _scadenzaFromDbRow(Map<String, dynamic> row) {
    final normalized = Map<String, dynamic>.from(row);
    normalized['allegato_path'] ??= row['allegatoPath'];
    normalized['image_path'] ??= row['imagePath'];
    return Scadenza.fromMap(normalized);
  }

  Future<int> insertScadenza(Scadenza s) async {
    final db = await _owner.database;
    final filteredMap = await _sanitizeScadenzaMap(db, s);
    final id = await db.insert('scadenze', filteredMap);
    _owner._notifyDbChanged();
    return id;
  }

  /// Salva tutte le occorrenze insieme: in caso di errore nessuna è inserita.
  Future<List<int>> insertScadenze(List<Scadenza> items) async {
    if (items.isEmpty) return [];
    final db = await _owner.database;
    final colsInfo = await _owner._ensureScadenzeColumns(db);
    final ids = await db.transaction((txn) async {
      final batch = txn.batch();
      for (final item in items) {
        batch.insert('scadenze', _mapScadenzaForColumns(colsInfo, item));
      }
      final results = await batch.commit();
      return results.cast<int>();
    });
    _owner._notifyDbChanged();
    return ids;
  }

  Future<int> restoreActivitiesFromBackup(List<Scadenza> items, {required bool replaceExisting}) async {
    if (items.isEmpty) throw const FormatException('Il backup non contiene attività.');
    final db = await _owner.database;
    final cols = await _owner._ensureScadenzeColumns(db);
    final rows = items.map((item) => _mapScadenzaForColumns(cols, item)).toList();
    final count = await restoreActivityRows(db, rows, replaceExisting: replaceExisting);
    _owner._notifyDbChanged();
    return count;
  }

  Future<Scadenza?> getScadenzaById(int id) async {
    final db = await _owner.database;
    final rows = await db.query(
      'scadenze',
      where: 'id = ? AND deleted_at IS NULL',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return _scadenzaFromDbRow(rows.first);
  }

  Future<List<Scadenza>> getAllScadenze({bool includeTrash = false}) async {
    final db = await _owner.database;
    final cols = await db.rawQuery('PRAGMA table_info(scadenze)');
    final hasSnake = cols.any((c) => c['name'] == 'data_scadenza');
    final orderCol = hasSnake ? 'data_scadenza' : 'dataScadenza';
    final rows = await db.query(
      'scadenze',
      where: includeTrash ? null : 'deleted_at IS NULL',
      orderBy: '$orderCol ASC, id ASC',
    );
    return rows.map(_scadenzaFromDbRow).toList();
  }

  Future<int> updateScadenza(Scadenza s) async {
    if (s.id == null) return 0;
    final db = await _owner.database;
    final filteredMap = await _sanitizeScadenzaMap(db, s);
    // L’ordine manuale cambia solo attraverso la Dashboard.
    filteredMap.remove('dashboard_order');
    final count = await db.update(
      'scadenze',
      filteredMap,
      where: 'id = ? AND deleted_at IS NULL',
      whereArgs: [s.id],
    );
    _owner._notifyDbChanged();
    return count;
  }

  Future<int> deleteScadenza(int id) async {
    final db = await _owner.database;
    final count = await db.update(
      'scadenze',
      {'deleted_at': DateTime.now().toUtc().toIso8601String(), 'synced': 0},
      where: 'id = ? AND deleted_at IS NULL',
      whereArgs: [id],
    );
    if (count > 0) _owner._notifyDbChanged();
    return count;
  }

  Future<List<Scadenza>> getCestino() async {
    final db = await _owner.database;
    final rows = await db.query(
      'scadenze',
      where: 'deleted_at IS NOT NULL',
      orderBy: 'deleted_at DESC, id DESC',
    );
    return rows.map(_scadenzaFromDbRow).toList();
  }

  Future<int> restoreScadenza(int id) async {
    final db = await _owner.database;
    final count = await db.update(
      'scadenze',
      {'deleted_at': null, 'synced': 0, 'eseguita': 0, 'attiva': 1},
      where: 'id = ? AND deleted_at IS NOT NULL',
      whereArgs: [id],
    );
    if (count > 0) _owner._notifyDbChanged();
    return count;
  }
}
