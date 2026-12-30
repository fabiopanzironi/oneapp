part of 'database_helper.dart';

class _DatabaseCards {
  final DatabaseHelper _owner;
  final bool documents;
  const _DatabaseCards(this._owner, {this.documents = false});
  String get _table => documents ? 'documents' : 'cards';

  Future<int> insertCard(FedeltaCard card) async {
    final db = await _owner.database;
    final maxRes = await db.rawQuery(
      'SELECT COALESCE(MAX(sortOrder), -1) + 1 AS nextOrder FROM $_table',
    );
    final nextOrder = Sqflite.firstIntValue(maxRes) ?? 0;
    final map = card.copyWith(sortOrder: card.sortOrder == 0 ? nextOrder : card.sortOrder).toMap()
      ..remove('id');
    return db.insert(_table, map);
  }

  Future<List<FedeltaCard>> getAllCards() async {
    final db = await _owner.database;
    final rows = await db.query(_table, orderBy: 'sortOrder ASC, id ASC');
    return rows.map(FedeltaCard.fromMap).toList();
  }

  Future<int> updateCard(FedeltaCard card) async {
    if (card.id == null) return 0;
    final db = await _owner.database;
    // The dedicated reorder operation is the only writer of sortOrder.
    final map = card.toMap()..remove('id')..remove('sortOrder');
    return db.update(_table, map, where: 'id = ?', whereArgs: [card.id]);
  }

  Future<void> updateCardsOrder(List<FedeltaCard> orderedCards) async {
    final db = await _owner.database;
    await db.transaction((txn) async {
      final batch = txn.batch();
      for (int i = 0; i < orderedCards.length; i++) {
        final c = orderedCards[i];
        if (c.id != null) {
          batch.update(
            _table,
            {'sortOrder': i},
            where: 'id = ?',
            whereArgs: [c.id],
          );
        }
      }
      await batch.commit(noResult: true);
    });
  }

  Future<int> deleteCard(int id) async {
    final db = await _owner.database;
    return db.delete(_table, where: 'id = ?', whereArgs: [id]);
  }
}
