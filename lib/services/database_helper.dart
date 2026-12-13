import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import '../models/fedelta_card.dart';
import '../models/scadenza.dart';

class DbSchemaCheckResult {
  final bool structureMatches;
  final List<String> differences;
  final int externalScadenzeCount;
  final int externalCardsCount;
  final int externalCategorieCount;

  const DbSchemaCheckResult({
    required this.structureMatches,
    required this.differences,
    required this.externalScadenzeCount,
    required this.externalCardsCount,
    required this.externalCategorieCount,
  });
}

class DbImportResult {
  final int scadenzeImported;
  final int cardsImported;
  final int categorieImported;

  const DbImportResult({
    required this.scadenzeImported,
    required this.cardsImported,
    required this.categorieImported,
  });
}

class DatabaseHelper {
  DatabaseHelper._();
  static final DatabaseHelper instance = DatabaseHelper._();

  static const String _dbName = 'oneapp_scadenze.db';
  static const int _dbVersion = 7;

  Database? _db;

  /// Notifier per forzare il refresh immediato delle liste attività dopo reset o importazione.
  final ValueNotifier<int> dbChangeNotifier = ValueNotifier<int>(0);

  void _notifyDbChanged() {
    dbChangeNotifier.value = dbChangeNotifier.value + 1;
  }

  Future<Database> get database async {
    if (_db != null && _db!.isOpen) return _db!;
    _db = await _initDb();
    return _db!;
  }

  void _ensureFfiInitialized() {
    if (!kIsWeb && (Platform.isWindows || Platform.isLinux || Platform.isMacOS)) {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    }
  }

  Future<Database> _initDb() async {
    _ensureFfiInitialized();

    final dbPath = kIsWeb
        ? _dbName
        : p.join((await getApplicationDocumentsDirectory()).path, _dbName);

    return openDatabase(
      dbPath,
      version: _dbVersion,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE scadenze (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            titolo TEXT NOT NULL,
            categoria TEXT NOT NULL,
            importo REAL,
            is_entrata INTEGER NOT NULL DEFAULT 0,
            periodicita TEXT NOT NULL,
            data_scadenza TEXT NOT NULL,
            sveglia_anticipo_attiva INTEGER NOT NULL DEFAULT 1,
            minuti_anticipo_sveglia INTEGER NOT NULL DEFAULT 1440,
            sveglia_attiva INTEGER NOT NULL DEFAULT 1,
            ora_sveglia TEXT NOT NULL,
            eseguita INTEGER NOT NULL DEFAULT 0,
            attiva INTEGER NOT NULL DEFAULT 1,
            serie_id TEXT,
            synced INTEGER NOT NULL DEFAULT 0,
            image_path TEXT,
            allegato_path TEXT,
            note TEXT
          )
        ''');

        await db.execute('''
          CREATE TABLE cards (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            nome TEXT NOT NULL,
            codice TEXT NOT NULL DEFAULT '',
            imagePath TEXT,
            sortOrder INTEGER NOT NULL DEFAULT 0
          )
        ''');

        await db.execute('''
          CREATE TABLE categorie (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            nome TEXT NOT NULL UNIQUE
          )
        ''');
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await _addColumnIfMissing(db, 'scadenze', 'image_path', 'TEXT');
          await _addColumnIfMissing(db, 'scadenze', 'allegato_path', 'TEXT');
        }
        if (oldVersion < 3) {
          await db.execute('''
            CREATE TABLE IF NOT EXISTS cards (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              nome TEXT NOT NULL,
              codice TEXT NOT NULL DEFAULT '',
              imagePath TEXT,
              sortOrder INTEGER NOT NULL DEFAULT 0
            )
          ''');
        }
        if (oldVersion < 4) {
          await _addColumnIfMissing(db, 'cards', 'sortOrder', 'INTEGER NOT NULL DEFAULT 0');
          await db.execute('''
            CREATE TABLE IF NOT EXISTS categorie (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              nome TEXT NOT NULL UNIQUE
            )
          ''');
        }
        if (oldVersion < 5) {
          await _addColumnIfMissing(db, 'cards', 'sortOrder', 'INTEGER NOT NULL DEFAULT 0');
          await db.execute('''
            CREATE TABLE IF NOT EXISTS categorie (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              nome TEXT NOT NULL UNIQUE
            )
          ''');
        }
        if (oldVersion < 6) {
          await _addColumnIfMissing(db, 'scadenze', 'is_entrata', 'INTEGER NOT NULL DEFAULT 0');
          await _addColumnIfMissing(db, 'scadenze', 'data_scadenza', 'TEXT');
          await _addColumnIfMissing(db, 'scadenze', 'sveglia_anticipo_attiva', 'INTEGER NOT NULL DEFAULT 1');
          await _addColumnIfMissing(db, 'scadenze', 'minuti_anticipo_sveglia', 'INTEGER NOT NULL DEFAULT 1440');
          await _addColumnIfMissing(db, 'scadenze', 'sveglia_attiva', 'INTEGER NOT NULL DEFAULT 1');
          await _addColumnIfMissing(db, 'scadenze', 'ora_sveglia', "TEXT NOT NULL DEFAULT '09:00'");
          await _addColumnIfMissing(db, 'scadenze', 'serie_id', 'TEXT');
          await _addColumnIfMissing(db, 'scadenze', 'image_path', 'TEXT');
          await _addColumnIfMissing(db, 'scadenze', 'allegato_path', 'TEXT');
        }
        if (oldVersion < 7) {
          await _addColumnIfMissing(db, 'scadenze', 'note', 'TEXT');
        }
      },
    );
  }

  Future<void> _addColumnIfMissing(
    Database db,
    String table,
    String column,
    String typeDef,
  ) async {
    final cols = await db.rawQuery('PRAGMA table_info($table)');
    final exists = cols.any((c) => c['name'] == column);
    if (!exists) {
      await db.execute('ALTER TABLE $table ADD COLUMN $column $typeDef');
    }
  }

  Future<Map<String, String>> _getTableColumns(Database db, String tableName) async {
    final tables = await db.rawQuery(
      "SELECT name FROM sqlite_master WHERE type='table' AND name=?",
      [tableName],
    );
    if (tables.isEmpty) return {};
    final info = await db.rawQuery('PRAGMA table_info($tableName)');
    final map = <String, String>{};
    for (final col in info) {
      final name = col['name']?.toString() ?? '';
      final type = (col['type']?.toString() ?? '').toUpperCase();
      if (name.isNotEmpty) {
        map[name] = type;
      }
    }
    return map;
  }

  Future<DbSchemaCheckResult> inspectExternalDatabase(String externalPath) async {
    _ensureFfiInitialized();
    final localDb = await database;
    final extDb = await openDatabase(externalPath, readOnly: true);

    try {
      final differences = <String>[];
      const expectedTables = ['scadenze', 'cards', 'categorie'];

      for (final table in expectedTables) {
        final localCols = await _getTableColumns(localDb, table);
        final extCols = await _getTableColumns(extDb, table);

        if (extCols.isEmpty) {
          differences.add('Tabella "$table" assente nel database da importare.');
          continue;
        }

        for (final entry in localCols.entries) {
          if (!extCols.containsKey(entry.key)) {
            differences.add('Tabella "$table": colonna locale "${entry.key}" assente nel file esterno.');
          } else if (extCols[entry.key] != entry.value &&
              extCols[entry.key]!.isNotEmpty &&
              entry.value.isNotEmpty) {
            differences.add(
              'Tabella "$table", colonna "${entry.key}": tipo locale ${entry.value}, tipo esterno ${extCols[entry.key]}.',
            );
          }
        }

        for (final extCol in extCols.keys) {
          if (!localCols.containsKey(extCol)) {
            differences.add('Tabella "$table": colonna extra "$extCol" presente nel file esterno (verrà ignorata).');
          }
        }
      }

      Future<int> countRows(String table) async {
        final cols = await _getTableColumns(extDb, table);
        if (cols.isEmpty) return 0;
        final res = await extDb.rawQuery('SELECT COUNT(*) AS cnt FROM $table');
        return Sqflite.firstIntValue(res) ?? 0;
      }

      return DbSchemaCheckResult(
        structureMatches: differences.isEmpty,
        differences: differences,
        externalScadenzeCount: await countRows('scadenze'),
        externalCardsCount: await countRows('cards'),
        externalCategorieCount: await countRows('categorie'),
      );
    } finally {
      await extDb.close();
    }
  }

  Object? _pickAliasedValue(
    Map<String, Object?> row,
    String targetCol,
    List<String> aliases,
  ) {
    if (row.containsKey(targetCol)) return row[targetCol];
    for (final alias in aliases) {
      if (row.containsKey(alias)) return row[alias];
    }
    return null;
  }

  Future<DbImportResult> importFromExternalDatabase(
    String externalPath, {
    bool replaceExisting = true,
  }) async {
    _ensureFfiInitialized();
    final localDb = await database;
    await _ensureScadenzeColumns(localDb);
    final extDb = await openDatabase(externalPath, readOnly: true);

    int importedScadenze = 0;
    int importedCards = 0;
    int importedCategorie = 0;

    try {
      final localScadInfo = await localDb.rawQuery('PRAGMA table_info(scadenze)');
      final extScadCols = await _getTableColumns(extDb, 'scadenze');
      final extCardCols = await _getTableColumns(extDb, 'cards');
      final extCatCols = await _getTableColumns(extDb, 'categorie');

      final extScadenzeRows =
          extScadCols.isEmpty ? <Map<String, Object?>>[] : await extDb.query('scadenze');
      final extCardsRows =
          extCardCols.isEmpty ? <Map<String, Object?>>[] : await extDb.query('cards');
      final extCatRows =
          extCatCols.isEmpty ? <Map<String, Object?>>[] : await extDb.query('categorie');

      await localDb.transaction((txn) async {
        if (replaceExisting) {
          if (extScadCols.isNotEmpty) await txn.delete('scadenze');
          if (extCardCols.isNotEmpty) await txn.delete('cards');
          if (extCatCols.isNotEmpty) await txn.delete('categorie');
        }

        for (final row in extCatRows) {
          final nome = (row['nome'] ?? row['name'] ?? '').toString().trim();
          if (nome.isEmpty) continue;
          await txn.insert(
            'categorie',
            {'nome': nome},
            conflictAlgorithm: ConflictAlgorithm.ignore,
          );
          importedCategorie++;
        }

        const aliasMap = <String, List<String>>{
          'is_entrata': ['isEntrata', 'entrata'],
          'data_scadenza': ['dataScadenza', 'scadenza', 'data'],
          'sveglia_anticipo_attiva': ['svegliaAnticipoAttiva'],
          'minuti_anticipo_sveglia': ['minutiAnticipoSveglia', 'giorniPreavviso'],
          'sveglia_attiva': ['svegliaAttiva'],
          'ora_sveglia': ['oraSveglia'],
          'serie_id': ['serieId'],
          'image_path': ['imagePath'],
          'allegato_path': ['allegatoPath'],
        };

        for (final row in extScadenzeRows) {
          final mapped = <String, Object?>{};
          for (final col in localScadInfo) {
            final colName = col['name']?.toString() ?? '';
            if (colName.isEmpty || colName == 'id') continue;
            final notNull = (col['notnull'] as int? ?? 0) == 1;
            final val = _pickAliasedValue(row, colName, aliasMap[colName] ?? const []);

            if (val != null) {
              mapped[colName] = val;
            } else if (notNull) {
              if (colName == 'titolo') {
                mapped[colName] = 'Attività importata';
              } else if (colName == 'categoria') {
                mapped[colName] = 'Altro';
              } else if (colName == 'periodicita') {
                mapped[colName] = 'Una tantum';
              } else if (colName == 'data_scadenza') {
                mapped[colName] = DateTime.now().toIso8601String();
              } else if (colName == 'ora_sveglia') {
                mapped[colName] = '09:00';
              } else if (colName == 'minuti_anticipo_sveglia') {
                mapped[colName] = 1440;
              } else if (colName == 'sveglia_anticipo_attiva' ||
                  colName == 'sveglia_attiva' ||
                  colName == 'attiva') {
                mapped[colName] = 1;
              } else {
                mapped[colName] = 0;
              }
            }
          }

          await txn.insert('scadenze', mapped);
          importedScadenze++;

          final cat = (mapped['categoria'] ?? '').toString().trim();
          if (cat.isNotEmpty) {
            await txn.insert(
              'categorie',
              {'nome': cat},
              conflictAlgorithm: ConflictAlgorithm.ignore,
            );
          }
        }

        for (final row in extCardsRows) {
          final nome = (row['nome'] ?? row['name'] ?? '').toString().trim();
          if (nome.isEmpty) continue;
          final codice = (row['codice'] ?? row['code'] ?? '').toString();
          final imagePath = row['imagePath'] ?? row['image_path'];
          final sortOrderRaw = row['sortOrder'] ?? row['sort_order'] ?? importedCards;
          final sortOrder = sortOrderRaw is int
              ? sortOrderRaw
              : int.tryParse(sortOrderRaw.toString()) ?? importedCards;

          await txn.insert('cards', {
            'nome': nome,
            'codice': codice,
            'imagePath': imagePath,
            'sortOrder': sortOrder,
          });
          importedCards++;
        }
      });

      _notifyDbChanged();

      return DbImportResult(
        scadenzeImported: importedScadenze,
        cardsImported: importedCards,
        categorieImported: importedCategorie,
      );
    } finally {
      await extDb.close();
    }
  }

  Future<void> resetDatabase() async {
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

  Future<void> _ensureScadenzeColumns(Database db) async {
    await _addColumnIfMissing(db, 'scadenze', 'is_entrata', 'INTEGER NOT NULL DEFAULT 0');
    await _addColumnIfMissing(db, 'scadenze', 'data_scadenza', 'TEXT');
    await _addColumnIfMissing(db, 'scadenze', 'sveglia_anticipo_attiva', 'INTEGER NOT NULL DEFAULT 1');
    await _addColumnIfMissing(db, 'scadenze', 'minuti_anticipo_sveglia', 'INTEGER NOT NULL DEFAULT 1440');
    await _addColumnIfMissing(db, 'scadenze', 'sveglia_attiva', 'INTEGER NOT NULL DEFAULT 1');
    await _addColumnIfMissing(db, 'scadenze', 'ora_sveglia', "TEXT NOT NULL DEFAULT '09:00'");
    await _addColumnIfMissing(db, 'scadenze', 'serie_id', 'TEXT');
    await _addColumnIfMissing(db, 'scadenze', 'image_path', 'TEXT');
    await _addColumnIfMissing(db, 'scadenze', 'allegato_path', 'TEXT');
    await _addColumnIfMissing(db, 'scadenze', 'note', 'TEXT');
  }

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

  Future<Map<String, Object?>> _sanitizeScadenzaMap(Database db, Scadenza s) async {
    await _ensureScadenzeColumns(db);
    final colsInfo = await db.rawQuery('PRAGMA table_info(scadenze)');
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
    final db = await database;
    final filteredMap = await _sanitizeScadenzaMap(db, s);
    final id = await db.insert('scadenze', filteredMap);
    _notifyDbChanged();
    return id;
  }

  Future<Scadenza?> getScadenzaById(int id) async {
    final db = await database;
    final rows = await db.query('scadenze', where: 'id = ?', whereArgs: [id], limit: 1);
    if (rows.isEmpty) return null;
    return _scadenzaFromDbRow(rows.first);
  }

  Future<List<Scadenza>> getAllScadenze() async {
    final db = await database;
    final cols = await db.rawQuery('PRAGMA table_info(scadenze)');
    final hasSnake = cols.any((c) => c['name'] == 'data_scadenza');
    final orderCol = hasSnake ? 'data_scadenza' : 'dataScadenza';
    final rows = await db.query('scadenze', orderBy: '$orderCol ASC, id ASC');
    return rows.map(_scadenzaFromDbRow).toList();
  }

  Future<int> updateScadenza(Scadenza s) async {
    if (s.id == null) return 0;
    final db = await database;
    final filteredMap = await _sanitizeScadenzaMap(db, s);
    final count = await db.update('scadenze', filteredMap, where: 'id = ?', whereArgs: [s.id]);
    _notifyDbChanged();
    return count;
  }

  Future<int> deleteScadenza(int id) async {
    final db = await database;
    final count = await db.delete('scadenze', where: 'id = ?', whereArgs: [id]);
    _notifyDbChanged();
    return count;
  }

  Future<void> resetAndReinitDatabase({
    required bool deleteActivities,
    required bool deleteCategories,
  }) async {
    if (!deleteActivities && !deleteCategories) return;

    _ensureFfiInitialized();
    final dbPath = kIsWeb
        ? _dbName
        : p.join((await getApplicationDocumentsDirectory()).path, _dbName);

    if (_db != null) {
      if (_db!.isOpen) {
        await _db!.close();
      }
      _db = null;
    }

    if (deleteActivities && deleteCategories && !kIsWeb) {
      for (final suffix in ['', '-wal', '-shm', '-journal']) {
        final f = File('$dbPath$suffix');
        if (await f.exists()) {
          await f.delete();
        }
      }
      _db = await _initDb();
      _notifyDbChanged();
      return;
    }

    final db = await database;
    await db.transaction((txn) async {
      if (deleteActivities) {
        await txn.delete('scadenze');
        await txn.execute("DELETE FROM sqlite_sequence WHERE name = 'scadenze'");
      }
      if (deleteCategories) {
        await txn.delete('categorie');
        await txn.execute("DELETE FROM sqlite_sequence WHERE name = 'categorie'");
      }
    });
    _notifyDbChanged();
  }

  Future<int> countAttivitaByCategoria(String categoriaNome) async {
    final db = await database;
    final clean = categoriaNome.trim();
    if (clean.isEmpty) return 0;
    final res = await db.rawQuery(
      'SELECT COUNT(*) AS cnt FROM scadenze WHERE LOWER(TRIM(categoria)) = LOWER(?)',
      [clean],
    );
    return Sqflite.firstIntValue(res) ?? 0;
  }

  Future<List<String>> getCategorieDb() async {
    final db = await database;
    final rows = await db.query('categorie', orderBy: 'LOWER(nome) ASC');
    return rows
        .map((r) => (r['nome'] as String?)?.trim() ?? '')
        .where((n) => n.isNotEmpty)
        .toList();
  }

  Future<void> insertCategoriaDb(String nome) async {
    final clean = nome.trim();
    if (clean.isEmpty) return;
    final db = await database;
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
    final db = await database;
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
    final db = await database;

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
    _notifyDbChanged();
    return true;
  }

  Future<int> insertCard(FedeltaCard card) async {
    final db = await database;
    final maxRes = await db.rawQuery(
      'SELECT COALESCE(MAX(sortOrder), -1) + 1 AS nextOrder FROM cards',
    );
    final nextOrder = Sqflite.firstIntValue(maxRes) ?? 0;
    final map = card.copyWith(sortOrder: card.sortOrder == 0 ? nextOrder : card.sortOrder).toMap()
      ..remove('id');
    return db.insert('cards', map);
  }

  Future<List<FedeltaCard>> getAllCards() async {
    final db = await database;
    final rows = await db.query('cards', orderBy: 'sortOrder ASC, id ASC');
    return rows.map(FedeltaCard.fromMap).toList();
  }

  Future<int> updateCard(FedeltaCard card) async {
    if (card.id == null) return 0;
    final db = await database;
    final map = card.toMap()..remove('id');
    return db.update('cards', map, where: 'id = ?', whereArgs: [card.id]);
  }

  Future<void> updateCardsOrder(List<FedeltaCard> orderedCards) async {
    final db = await database;
    await db.transaction((txn) async {
      for (int i = 0; i < orderedCards.length; i++) {
        final c = orderedCards[i];
        if (c.id != null) {
          await txn.update(
            'cards',
            {'sortOrder': i},
            where: 'id = ?',
            whereArgs: [c.id],
          );
        }
      }
    });
  }

  Future<int> deleteCard(int id) async {
    final db = await database;
    return db.delete('cards', where: 'id = ?', whereArgs: [id]);
  }
}
