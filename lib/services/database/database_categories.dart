part of 'database_helper.dart';

class _DatabaseCategories {
  final DatabaseHelper _owner;
  const _DatabaseCategories(this._owner);

  Future<int> countAttivitaByCategoria(String categoriaNome) async {
    final db = await _owner.database;
    final clean = categoriaNome.trim();
    if (clean.isEmpty) return 0;
    final res = await db.rawQuery(
      'SELECT COUNT(*) AS cnt FROM scadenze WHERE LOWER(TRIM(categoria)) = LOWER(?)',
      [clean],
    );
    return Sqflite.firstIntValue(res) ?? 0;
  }

  Future<List<String>> getCategorieDb() async {
    final db = await _owner.database;
    final rows = await db.query('categorie', orderBy: 'LOWER(nome) ASC');
    return rows
        .map((r) => (r['nome'] as String?)?.trim() ?? '')
        .where((n) => n.isNotEmpty)
        .toList();
  }

  Future<void> insertCategoriaDb(String nome, {int usageState = 0}) async {
    final clean = nome.trim();
    if (clean.isEmpty) return;
    final db = await _owner.database;
    await db.rawInsert(
        'INSERT INTO categorie(nome, usage_state) SELECT ?, ? WHERE NOT EXISTS (SELECT 1 FROM categorie WHERE LOWER(TRIM(nome))=LOWER(?))',
        [clean, usageState, clean]);
  }

  static const _neverUsed =
      "usage_state=0 AND NOT EXISTS (SELECT 1 FROM scadenze WHERE LOWER(TRIM(categoria))=LOWER(TRIM(categorie.nome))) AND NOT EXISTS (SELECT 1 FROM categorie AS sibling WHERE LOWER(TRIM(sibling.nome))=LOWER(TRIM(categorie.nome)) AND sibling.usage_state<>0)";

  Future<List<String>> neverUsedCategories() async {
    final db = await _owner.database;
    final rows = await db.query(
      'categorie',
      columns: ['nome'],
      where: _neverUsed,
    );
    return rows.map((r) => r['nome'] as String).toList();
  }

  /// Rechecks the exact confirmed names inside a single transaction.
  Future<List<String>> deleteNeverUsedCategories(List<String> confirmed) async {
    final db = await _owner.database;
    final removed = await db.transaction((txn) async {
      final names = <String>[];
      for (final name in confirmed) {
        final count = await txn.delete(
          'categorie',
          where: 'LOWER(TRIM(nome)) = LOWER(?) AND $_neverUsed',
          whereArgs: [name],
        );
        if (count > 0) names.add(name);
      }
      return names;
    });
    if (removed.isNotEmpty) _owner._notifyDbChanged();
    return removed;
  }

  Future<bool> deleteCategoriaIfUnused(String nome) async {
    final clean = nome.trim();
    if (clean.isEmpty) return false;
    final db = await _owner.database;
    return db.transaction((txn) async {
      final rows = await txn.rawQuery(
        'SELECT COUNT(*) FROM scadenze WHERE LOWER(TRIM(categoria))=LOWER(?)',
        [clean],
      );
      if ((Sqflite.firstIntValue(rows) ?? 0) > 0) return false;
      await txn.delete(
        'categorie',
        where: 'LOWER(TRIM(nome)) = LOWER(?)',
        whereArgs: [clean],
      );
      return true;
    });
  }

  Future<bool> renameCategoriaDb(String oldName, String newName) async {
    final oldClean = oldName.trim();
    final newClean = newName.trim();
    if (oldClean.isEmpty || newClean.isEmpty) return false;
    final db = await _owner.database;

    if (oldClean.toLowerCase() != newClean.toLowerCase()) {
      final dup = await db.query(
        'categorie',
        where: 'LOWER(TRIM(nome)) = LOWER(?)',
        whereArgs: [newClean],
        limit: 1,
      );
      if (dup.isNotEmpty) {
        return false;
      }
    }

    await db.transaction((txn) async {
      final updatedRows = await txn.update(
        'categorie',
        {'nome': newClean},
        where: 'LOWER(TRIM(nome)) = LOWER(?)',
        whereArgs: [oldClean],
      );
      if (updatedRows == 0) {
        await txn.insert(
            'categorie',
            {
              'nome': newClean,
              'usage_state': 2,
            },
            conflictAlgorithm: ConflictAlgorithm.ignore);
      }
      await txn.update(
        'scadenze',
        {'categoria': newClean},
        where: 'LOWER(TRIM(categoria)) = LOWER(?)',
        whereArgs: [oldClean],
      );
    });
    _owner._notifyDbChanged();
    return true;
  }
}
