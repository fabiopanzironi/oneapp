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

  Future<void> insertCategoriaDb(String nome) async {
    final clean = nome.trim();
    if (clean.isEmpty) return;
    final db = await _owner.database;
    await db.insert(
      'categorie',
      {'nome': clean},
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
  }

  Future<bool> deleteCategoriaIfUnused(String nome) async {
    final clean = nome.trim();
    if (clean.isEmpty) return false;
    final count = await countAttivitaByCategoria(clean);
    if (count > 0) {
      return false;
    }
    final db = await _owner.database;
    await db.delete(
      'categorie',
      where: 'LOWER(TRIM(nome)) = LOWER(?)',
      whereArgs: [clean],
    );
    return true;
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
          {'nome': newClean},
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );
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
