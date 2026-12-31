import '../../utils/in_flight.dart';

import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../../models/fedelta_card.dart';
import '../../models/measurement.dart';
import '../../models/scadenza.dart';
import 'activity_restore_transaction.dart';
import '../backup/app_data_backup.dart';

part 'database_results.dart';
part 'database_import.dart';
part 'database_schema.dart';
part 'database_activities.dart';
part 'database_categories.dart';
part 'database_cards.dart';

class DatabaseHelper {
  DatabaseHelper._();
  static final DatabaseHelper instance = DatabaseHelper._();

  static const String _dbName = 'ainapp_scadenze.db';
  static const int _dbVersion = 17;

  Database? _db;
  final _opening = InFlight<Database>();

  /// Notifier per forzare il refresh immediato delle liste attività dopo reset o importazione.
  final ValueNotifier<int> dbChangeNotifier = ValueNotifier<int>(0);

  void _notifyDbChanged() {
    dbChangeNotifier.value = dbChangeNotifier.value + 1;
  }

  Future<Database> get database async {
    if (_db != null && _db!.isOpen) return _db!;
    return _opening.run(() async {
      final db = await _initDb();
      _db = db;
      return db;
    });
  }

  void _ensureFfiInitialized() {
    if (!kIsWeb &&
        (Platform.isWindows || Platform.isLinux || Platform.isMacOS)) {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    }
  }

  Future<Database> _initDb() => _DatabaseSchema(this)._initDb();

  Future<void> _addColumnIfMissing(
    Database db,
    String table,
    String column,
    String typeDef,
  ) =>
      _DatabaseSchema(this)._addColumnIfMissing(db, table, column, typeDef);

  Future<Map<String, String>> _getTableColumns(Database db, String tableName) =>
      _DatabaseSchema(this)._getTableColumns(db, tableName);

  Future<DbSchemaCheckResult> inspectExternalDatabase(String externalPath) =>
      _DatabaseImport(this).inspectExternalDatabase(externalPath);

  Future<DbImportResult> importFromExternalDatabase(
    String externalPath, {
    bool replaceExisting = true,
  }) =>
      _DatabaseImport(
        this,
      ).importFromExternalDatabase(externalPath,
          replaceExisting: replaceExisting);

  Future<void> resetDatabase() async {
    await _opening.pending;
    try {
      if (_db != null && _db!.isOpen) {
        await _db!.close();
      }
    } catch (_) {}
    _db = null;

    if (!kIsWeb) {
      final docsDir = await getApplicationDocumentsDirectory();
      final dbFile = File(p.join(docsDir.path, _dbName));
      for (final suffix in ['', '-wal', '-shm', '-journal']) {
        final target = File('${dbFile.path}$suffix');
        if (await target.exists()) {
          await target.delete();
        }
      }

      try {
        final sqfliteDir = await getDatabasesPath();
        final altFile = File(p.join(sqfliteDir, _dbName));
        for (final suffix in ['', '-wal', '-shm', '-journal']) {
          final target = File('${altFile.path}$suffix');
          if (await target.exists()) {
            await target.delete();
          }
        }
      } catch (_) {}
    }

    _db = await _initDb();
    _notifyDbChanged();
  }

  Future<List<Map<String, Object?>>> _ensureScadenzeColumns(Database db) async {
    const requiredColumns = <String, String>{
      'is_entrata': 'INTEGER NOT NULL DEFAULT 0',
      'data_scadenza': 'TEXT',
      'sveglia_anticipo_attiva': 'INTEGER NOT NULL DEFAULT 1',
      'minuti_anticipo_sveglia': 'INTEGER NOT NULL DEFAULT 1440',
      'sveglia_attiva': 'INTEGER NOT NULL DEFAULT 1',
      'ora_sveglia': "TEXT NOT NULL DEFAULT '09:00'",
      'serie_id': 'TEXT',
      'image_path': 'TEXT',
      'allegato_path': 'TEXT',
      'note': 'TEXT',
      'maps_location': 'TEXT',
      'deleted_at': 'TEXT',
      'dashboard_order': 'INTEGER',
      'riferimento': 'TEXT',
      'importo_pagato': 'REAL',
      'data_pagamento': 'TEXT',
    };
    final columns = await db.rawQuery('PRAGMA table_info(scadenze)');
    final names = columns.map((row) => row['name']).toSet();
    final missing = requiredColumns.entries.where(
      (e) => !names.contains(e.key),
    );
    if (missing.isEmpty) return columns;
    // Recheck missing columns before ALTER to remain compatible with concurrent callers.
    for (final entry in missing) {
      await _addColumnIfMissing(db, 'scadenze', entry.key, entry.value);
    }
    return db.rawQuery('PRAGMA table_info(scadenze)');
  }

  Future<int> insertScadenza(Scadenza s) =>
      _DatabaseActivities(this).insertScadenza(s);
  Future<List<int>> insertScadenze(List<Scadenza> items) =>
      _DatabaseActivities(this).insertScadenze(items);
  Future<int> restoreActivitiesFromBackup(
    List<Scadenza> items, {
    required bool replaceExisting,
  }) =>
      _DatabaseActivities(this)
          .restoreActivitiesFromBackup(items, replaceExisting: replaceExisting);
  Future<int> restoreAppData(
    AppDataBackup backup, {
    required bool replaceExisting,
  }) async {
    final db = await database;
    final cols = await _ensureScadenzeColumns(db);
    final rows = backup.activities
        .map(
          (item) =>
              _DatabaseActivities(this)._mapScadenzaForColumns(cols, item),
        )
        .toList();
    final count = await db.transaction((txn) async {
      final oldUsage = <String, int>{
        for (final row in await txn.query('categorie'))
          (row['nome'] as String).trim().toLowerCase():
              row['usage_state'] as int? ?? 2,
      };
      if (backup.currentFormat && replaceExisting) {
        await txn.delete('categorie');
      }
      final restored = await restoreActivityRowsInTransaction(
        txn,
        rows,
        replaceExisting: replaceExisting,
        allowEmpty: backup.currentFormat,
      );
      for (final entry in backup.descriptions.entries) {
        await txn.insert(
            'categorie',
            {
              'nome': entry.key.trim(),
              'usage_state': backup.categoryUsage[entry.key] ?? 2,
            },
            conflictAlgorithm: ConflictAlgorithm.ignore);
        await txn.update(
          'categorie',
          {'descrizione': entry.value},
          where: 'LOWER(nome) = LOWER(?)',
          whereArgs: [entry.key.trim()],
        );
        final prior = oldUsage[entry.key.trim().toLowerCase()];
        final incoming = backup.categoryUsage[entry.key] ?? 2;
        final usage = prior == 1 || incoming == 1
            ? 1
            : prior == 2 || incoming == 2
                ? 2
                : 0;
        if (usage != 0)
          await txn.rawUpdate(
            'UPDATE categorie SET usage_state=CASE WHEN usage_state=1 OR ?=1 THEN 1 ELSE 2 END WHERE LOWER(nome)=LOWER(?)',
            [usage, entry.key.trim()],
          );
      }
      await AppDataBackup.restoreExtras(
        txn,
        backup.extra,
        overwrite: replaceExisting,
      );
      return restored;
    });
    _notifyDbChanged();
    return count;
  }

  Future<Scadenza?> getScadenzaById(int id) =>
      _DatabaseActivities(this).getScadenzaById(id);
  Future<List<Scadenza>> getAllScadenze({bool includeTrash = false}) =>
      _DatabaseActivities(this).getAllScadenze(includeTrash: includeTrash);
  Future<List<Scadenza>> getCestino() => _DatabaseActivities(this).getCestino();
  Future<int> restoreScadenza(int id) =>
      _DatabaseActivities(this).restoreScadenza(id);
  Future<int> updateScadenza(Scadenza s) =>
      _DatabaseActivities(this).updateScadenza(s);
  Future<void> saveDashboardOrder(
    List<int> ids, {
    Scadenza? rescheduled,
  }) async {
    final db = await database;
    await db.transaction((txn) async {
      final batch = txn.batch();
      for (var i = 0; i < ids.length; i++) {
        final values = <String, Object?>{'dashboard_order': i, 'synced': 0};
        if (rescheduled != null && rescheduled.id == ids[i]) {
          values['data_scadenza'] = rescheduled.dataScadenza.toIso8601String();
          // Lo spostamento non cambia l’orario originario.
        }
        batch.update(
          'scadenze',
          values,
          where: 'id = ? AND deleted_at IS NULL',
          whereArgs: [ids[i]],
        );
      }
      await batch.commit(noResult: true);
    });
    _notifyDbChanged();
  }

  Future<int> disableExpiredAlarms(DateTime now) async {
    final db = await database;
    final count = await db.transaction((txn) async {
      final rows = await txn.query(
        'scadenze',
        where:
            'deleted_at IS NULL AND eseguita=0 AND attiva=1 AND sveglia_attiva=1',
      );
      final ids = rows
          .map((r) => Scadenza.fromMap(r))
          .where((s) => s.hasExpiredAlarm(now))
          .map((s) => s.id!)
          .toList();
      final batch = txn.batch();
      for (final id in ids)
        batch.update(
          'scadenze',
          {'sveglia_attiva': 0, 'synced': 0},
          where: 'id=?',
          whereArgs: [id],
        );
      await batch.commit(noResult: true);
      return ids.length;
    });
    if (count > 0) _notifyDbChanged();
    return count;
  }

  Future<int> deleteScadenza(int id) =>
      _DatabaseActivities(this).deleteScadenza(id);

  Future<void> resetAndReinitDatabase({
    required bool deleteActivities,
    required bool deleteCategories,
  }) async {
    if (!deleteActivities && !deleteCategories) return;
    await _opening.pending;

    _ensureFfiInitialized();
    final db = await database;
    await db.transaction((txn) async {
      if (deleteActivities) {
        await txn.delete('scadenze');
        await txn.execute(
          "DELETE FROM sqlite_sequence WHERE name = 'scadenze'",
        );
      }
      if (deleteCategories) {
        await txn.delete('categorie');
        await txn.execute(
          "DELETE FROM sqlite_sequence WHERE name = 'categorie'",
        );
      }
    });
    _notifyDbChanged();
  }

  Future<int> countAttivitaByCategoria(String categoriaNome) =>
      _DatabaseCategories(this).countAttivitaByCategoria(categoriaNome);
  Future<String> getCategoryDescription(String name) async {
    final db = await database;
    final rows = await db.query(
      'categorie',
      columns: ['descrizione'],
      where: 'LOWER(nome) = LOWER(?)',
      whereArgs: [name.trim()],
      limit: 1,
    );
    return rows.isEmpty ? '' : (rows.first['descrizione'] as String? ?? '');
  }

  Future<void> setCategoryDescription(String name, String description) async {
    final db = await database;
    await _DatabaseCategories(this).insertCategoriaDb(name, usageState: 2);
    await db.update(
      'categorie',
      {'descrizione': description.trim()},
      where: 'LOWER(nome) = LOWER(?)',
      whereArgs: [name.trim()],
    );
    _notifyDbChanged();
  }

  Future<List<String>> getCategorieDb() =>
      _DatabaseCategories(this).getCategorieDb();
  Future<void> insertCategoriaDb(String nome) =>
      _DatabaseCategories(this).insertCategoriaDb(nome);
  Future<List<String>> neverUsedCategories() =>
      _DatabaseCategories(this).neverUsedCategories();
  Future<List<String>> deleteNeverUsedCategories(List<String> confirmed) =>
      _DatabaseCategories(this).deleteNeverUsedCategories(confirmed);
  Future<bool> deleteCategoriaIfUnused(String nome) =>
      _DatabaseCategories(this).deleteCategoriaIfUnused(nome);
  Future<bool> renameCategoriaDb(String oldName, String newName) =>
      _DatabaseCategories(this).renameCategoriaDb(oldName, newName);

  // Sezioni separate, stesso modello di dati e operazioni.
  Future<int> insertCard(FedeltaCard card, {bool documents = false}) =>
      _DatabaseCards(this, documents: documents).insertCard(card);
  Future<List<FedeltaCard>> getAllCards({bool documents = false}) =>
      _DatabaseCards(this, documents: documents).getAllCards();
  Future<int> updateCard(FedeltaCard card, {bool documents = false}) =>
      _DatabaseCards(this, documents: documents).updateCard(card);
  Future<void> updateCardsOrder(
    List<FedeltaCard> orderedCards, {
    bool documents = false,
  }) =>
      _DatabaseCards(this, documents: documents).updateCardsOrder(orderedCards);
  Future<int> deleteCard(int id, {bool documents = false}) =>
      _DatabaseCards(this, documents: documents).deleteCard(id);
}
