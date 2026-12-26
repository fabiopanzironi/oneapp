part of 'database_helper.dart';

class _DatabaseSchema {
  final DatabaseHelper _owner;
  const _DatabaseSchema(this._owner);

  Future<Database> _initDb() async {
    _owner._ensureFfiInitialized();

    final dbPath = kIsWeb
        ? DatabaseHelper._dbName
        : p.join(
            (await getApplicationDocumentsDirectory()).path,
            DatabaseHelper._dbName,
          );

    return openDatabase(
      dbPath,
      version: DatabaseHelper._dbVersion,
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
            note TEXT,
            maps_location TEXT,
            deleted_at TEXT,
            dashboard_order INTEGER
          )
        ''');

        await _createTasklists(db);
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
          await _addColumnIfMissing(
            db,
            'cards',
            'sortOrder',
            'INTEGER NOT NULL DEFAULT 0',
          );
          await db.execute('''
            CREATE TABLE IF NOT EXISTS categorie (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              nome TEXT NOT NULL UNIQUE
            )
          ''');
        }
        if (oldVersion < 5) {
          await _addColumnIfMissing(
            db,
            'cards',
            'sortOrder',
            'INTEGER NOT NULL DEFAULT 0',
          );
          await db.execute('''
            CREATE TABLE IF NOT EXISTS categorie (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              nome TEXT NOT NULL UNIQUE
            )
          ''');
        }
        if (oldVersion < 6) {
          await _addColumnIfMissing(
            db,
            'scadenze',
            'is_entrata',
            'INTEGER NOT NULL DEFAULT 0',
          );
          await _addColumnIfMissing(db, 'scadenze', 'data_scadenza', 'TEXT');
          await _addColumnIfMissing(
            db,
            'scadenze',
            'sveglia_anticipo_attiva',
            'INTEGER NOT NULL DEFAULT 1',
          );
          await _addColumnIfMissing(
            db,
            'scadenze',
            'minuti_anticipo_sveglia',
            'INTEGER NOT NULL DEFAULT 1440',
          );
          await _addColumnIfMissing(
            db,
            'scadenze',
            'sveglia_attiva',
            'INTEGER NOT NULL DEFAULT 1',
          );
          await _addColumnIfMissing(
            db,
            'scadenze',
            'ora_sveglia',
            "TEXT NOT NULL DEFAULT '09:00'",
          );
          await _addColumnIfMissing(db, 'scadenze', 'serie_id', 'TEXT');
          await _addColumnIfMissing(db, 'scadenze', 'image_path', 'TEXT');
          await _addColumnIfMissing(db, 'scadenze', 'allegato_path', 'TEXT');
        }
        if (oldVersion < 7) {
          await _addColumnIfMissing(db, 'scadenze', 'note', 'TEXT');
        }
        if (oldVersion < 8) {
          await _addColumnIfMissing(db, 'scadenze', 'deleted_at', 'TEXT');
        }
        if (oldVersion < 9) {
          await _addColumnIfMissing(db, 'scadenze', 'maps_location', 'TEXT');
        }
        if (oldVersion < 10) {
          await _createTasklists(db);
          await _addColumnIfMissing(db, 'scadenze', 'dashboard_order', 'INTEGER');
        }
        if (oldVersion < 11) {
          await _addColumnIfMissing(db, 'tasklists', 'image_path', 'TEXT');
          await _addColumnIfMissing(db, 'tasklists', 'background_color', 'INTEGER NOT NULL DEFAULT 4294967295');
          await _addColumnIfMissing(db, 'tasklists', 'foreground_color', 'INTEGER NOT NULL DEFAULT 4280361249');
        }
        if (oldVersion < 12) {
          await _addColumnIfMissing(db, 'tasklists', 'manual_order', 'INTEGER');
        }
      },
    );
  }

  Future<void> _createTasklists(Database db) async {
    await db.execute("CREATE TABLE IF NOT EXISTS tasklists (id INTEGER PRIMARY KEY AUTOINCREMENT, title TEXT NOT NULL, created_at TEXT NOT NULL, items TEXT NOT NULL DEFAULT '[]', completed INTEGER NOT NULL DEFAULT 0, deleted_at TEXT, image_path TEXT, background_color INTEGER NOT NULL DEFAULT 4294967295, foreground_color INTEGER NOT NULL DEFAULT 4280361249, manual_order INTEGER)");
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

  Future<Map<String, String>> _getTableColumns(
    Database db,
    String tableName,
  ) async {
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
}
