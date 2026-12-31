import '../../models/tasklist.dart';
import 'database_helper.dart';

class TasklistRepository {
  static final instance = TasklistRepository();
  // New/unranked lists appear first in their original date order.
  static const _order =
      'manual_order IS NOT NULL ASC, manual_order ASC, created_at DESC, id DESC';
  Future<List<AinappTasklist>> all() async {
    final db = await DatabaseHelper.instance.database;
    return (await db.query(
      'tasklists',
      orderBy: _order,
    )).map(AinappTasklist.fromMap).toList();
  }

  /// Reorder the visible subset without moving hidden entries or editing dates.
  Future<void> reorder(List<int> visibleIds) async {
    if (visibleIds.length < 2) return;
    if (visibleIds.toSet().length != visibleIds.length) {
      throw ArgumentError('Identificativi duplicati');
    }
    final db = await DatabaseHelper.instance.database;
    await db.transaction((txn) async {
      final rows = await txn.query(
        'tasklists',
        columns: ['id', 'deleted_at'],
        orderBy: _order,
      );
      final visible = visibleIds.toSet();
      final eligible = rows
          .where((r) => r['deleted_at'] == null && visible.contains(r['id']))
          .length;
      if (eligible != visibleIds.length) {
        throw StateError('Le tasklist sono cambiate; ricarica l’elenco.');
      }
      var next = 0;
      final batch = txn.batch();
      for (var i = 0; i < rows.length; i++) {
        final id = rows[i]['id'] as int;
        final target = visible.contains(id) ? visibleIds[next++] : id;
        batch.update(
          'tasklists',
          {'manual_order': i},
          where: 'id = ?',
          whereArgs: [target],
        );
      }
      await batch.commit(noResult: true);
    });
  }

  Future<void> save(AinappTasklist list) async {
    final db = await DatabaseHelper.instance.database;
    if (list.id == null) {
      await db.insert('tasklists', list.toMap());
    } else {
      await db.update(
        'tasklists',
        list.toMap(),
        where: 'id = ?',
        whereArgs: [list.id],
      );
    }
  }

  /// Keep the title, icon, colors, date and manual position; clear only the items.
  Future<void> clearItems(int id) async {
    final db = await DatabaseHelper.instance.database;
    final changed = await db.update(
      'tasklists',
      {'items': '[]', 'completed': 0},
      where: 'id = ? AND deleted_at IS NULL',
      whereArgs: [id],
    );
    if (changed != 1) throw StateError('Tasklist non disponibile.');
  }

  Future<void> trash(int id) async {
    final db = await DatabaseHelper.instance.database;
    await db.update(
      'tasklists',
      {'deleted_at': DateTime.now().toIso8601String()},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> restore(int id) async {
    final db = await DatabaseHelper.instance.database;
    await db.transaction((txn) async {
      final rows = await txn.query(
        'tasklists',
        where: 'id = ? AND deleted_at IS NOT NULL',
        whereArgs: [id],
        limit: 1,
      );
      if (rows.isEmpty) return;
      final list = AinappTasklist.fromMap(rows.first);
      final values = <String, Object?>{'deleted_at': null, 'completed': 0};
      if (list.completed)
        values['items'] = list
            .copyWith(
              items: list.items.map((item) => TaskItem(item.text)).toList(),
            )
            .toMap()['items'];
      await txn.update('tasklists', values, where: 'id = ?', whereArgs: [id]);
    });
  }
}
