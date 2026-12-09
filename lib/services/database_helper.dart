import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import '../models/fedelta_card.dart';
import '../models/scadenza.dart';

class DatabaseHelper {
  DatabaseHelper._();
  static final DatabaseHelper instance = DatabaseHelper._();

  static const String _dbName = 'oneapp_scadenze.db';
  static const int _dbVersion = 6;

  Database? _db;

  Future<Database> get database async {
    if (_db != null && _db!.isOpen) return _db!;
    _db = await _initDb();
    return _db!;
  }

  Future<Database> _initDb() async {
    if (!kIsWeb && (Platform.isWindows || Platform.isLinux || Platform.isMacOS)) {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    }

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
            isEntrata INTEGER NOT NULL DEFAULT 0,
            periodicita TEXT NOT NULL,
            dataScadenza TEXT NOT NULL,
            svegliaAnticipoAttiva INTEGER NOT NULL DEFAULT 1,
            minutiAnticipoSveglia INTEGER NOT NULL DEFAULT 1440,
            svegliaAttiva INTEGER NOT NULL DEFAULT 1,
            oraSveglia TEXT NOT NULL,
            eseguita INTEGER NOT NULL DEFAULT 0,
            attiva INTEGER NOT NULL DEFAULT 1,
            serieId TEXT,
            synced INTEGER NOT NULL DEFAULT 0,
            imagePath TEXT,
            allegatoPath TEXT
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
          await _addColumnIfMissing(db, 'scadenze', 'imagePath', 'TEXT');
          await _addColumnIfMissing(db, 'scadenze', 'allegatoPath', 'TEXT');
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

  Future<void> resetDatabase() async {
    try {
      if (_db != null && _db!.isOpen) {
        await _db!.close();
      }
    } catch (_) {}
    _db = null;

    if (kIsWeb) return;

    final docsDir = await getApplicationDocumentsDirectory();
    final dbFile = File(p.join(docsDir.path, _dbName));
    for (final suffix in ['', '-wal', '-shm', '-journal']) {
      final target = File('${dbFile.path}$suffix');
      if (await target.exists()) {
        await target.delete();
      }
    }

    // Prova anche a eliminare eventuale DB in cartella sqflite predefinita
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

    _db = await _initDb();
  }

  // --- SCADENZE / ATTIVITÀ ---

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
    await _addColumnIfMissing(db, 'scadenze', 'isEntrata', 'INTEGER NOT NULL DEFAULT 0');
    await _addColumnIfMissing(db, 'scadenze', 'dataScadenza', 'TEXT');
    await _addColumnIfMissing(db, 'scadenze', 'svegliaAnticipoAttiva', 'INTEGER NOT NULL DEFAULT 1');
    await _addColumnIfMissing(db, 'scadenze', 'minutiAnticipoSveglia', 'INTEGER NOT NULL DEFAULT 1440');
    await _addColumnIfMissing(db, 'scadenze', 'svegliaAttiva', 'INTEGER NOT NULL DEFAULT 1');
    await _addColumnIfMissing(db, 'scadenze', 'oraSveglia', "TEXT NOT NULL DEFAULT '09:00'");
    await _addColumnIfMissing(db, 'scadenze', 'serieId', 'TEXT');
    await _addColumnIfMissing(db, 'scadenze', 'imagePath', 'TEXT');
    await _addColumnIfMissing(db, 'scadenze', 'allegatoPath', 'TEXT');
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
    return sanitized;
  }

  Future<int> insertScadenza(Scadenza s) async {
    final db = await database;
    final filteredMap = await _sanitizeScadenzaMap(db, s);
    return db.insert('scadenze', filteredMap);
  }

  Future<List<Scadenza>> getAllScadenze() async {
    final db = await database;
    final rows = await db.query('scadenze', orderBy: 'dataScadenza ASC, id ASC');
    return rows.map(Scadenza.fromMap).toList();
  }

  Future<int> updateScadenza(Scadenza s) async {
    if (s.id == null) return 0;
    final db = await database;
    final filteredMap = await _sanitizeScadenzaMap(db, s);
    return db.update('scadenze', filteredMap, where: 'id = ?', whereArgs: [s.id]);
  }

  Future<int> deleteScadenza(int id) async {
    final db = await database;
    return db.delete('scadenze', where: 'id = ?', whereArgs: [id]);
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

  // --- CATEGORIE ---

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

  // --- CARDS ---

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
