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
            riferimento TEXT,
            importo_pagato REAL,
            data_pagamento TEXT,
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
        await _createDocuments(db);
        await _createMeasurements(db);
        await db.execute('''
          CREATE TABLE cards (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            nome TEXT NOT NULL,
            codice TEXT NOT NULL DEFAULT '',
            imagePath TEXT,
            attachmentPaths TEXT,
            sortOrder INTEGER NOT NULL DEFAULT 0
          )
        ''');

        await db.execute('''
          CREATE TABLE categorie (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            nome TEXT NOT NULL UNIQUE,
            descrizione TEXT,
            usage_state INTEGER NOT NULL DEFAULT 0
          )
        ''');
        await _createCategoryUsageTriggers(db);
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 16) await _createMeasurements(db);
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
              nome TEXT NOT NULL UNIQUE,
            descrizione TEXT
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
              nome TEXT NOT NULL UNIQUE,
            descrizione TEXT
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
          await _addColumnIfMissing(
            db,
            'scadenze',
            'dashboard_order',
            'INTEGER',
          );
        }
        if (oldVersion < 11) {
          await _addColumnIfMissing(db, 'tasklists', 'image_path', 'TEXT');
          await _addColumnIfMissing(
            db,
            'tasklists',
            'background_color',
            'INTEGER NOT NULL DEFAULT 4294967295',
          );
          await _addColumnIfMissing(
            db,
            'tasklists',
            'foreground_color',
            'INTEGER NOT NULL DEFAULT 4280361249',
          );
        }
        if (oldVersion < 14) {
          await _createDocuments(db);
        }
        if (oldVersion < 15) {
          await _addColumnIfMissing(db, 'cards', 'attachmentPaths', 'TEXT');
          await _addColumnIfMissing(db, 'documents', 'attachmentPaths', 'TEXT');
        }
        if (oldVersion < 13) {
          await _addColumnIfMissing(db, 'scadenze', 'riferimento', 'TEXT');
          await _addColumnIfMissing(db, 'scadenze', 'importo_pagato', 'REAL');
          await _addColumnIfMissing(db, 'scadenze', 'data_pagamento', 'TEXT');
          await _addColumnIfMissing(db, 'categorie', 'descrizione', 'TEXT');
        }
        if (oldVersion < 12) {
          await _addColumnIfMissing(db, 'tasklists', 'manual_order', 'INTEGER');
        }
        if (oldVersion < 17) {
          // Older releases did not retain history after permanent deletion.
          await _addColumnIfMissing(
            db,
            'categorie',
            'usage_state',
            'INTEGER NOT NULL DEFAULT 2',
          );
          await db.execute(
            "UPDATE categorie SET usage_state=1 WHERE EXISTS (SELECT 1 FROM scadenze WHERE LOWER(TRIM(categoria))=LOWER(TRIM(nome)))",
          );
          await _createCategoryUsageTriggers(db);
        }
      },
    );
  }

  Future<void> _createCategoryUsageTriggers(Database db) async {
    // All activity writes, including imports and recurring activities, are tracked.
    for (final event in ['INSERT', 'UPDATE OF categoria']) {
      final name = event == 'INSERT' ? 'insert' : 'update';
      await db.execute("""
        CREATE TRIGGER IF NOT EXISTS category_usage_$name
        AFTER $event ON scadenze
        WHEN LENGTH(TRIM(NEW.categoria)) > 0
        BEGIN
          INSERT INTO categorie(nome, usage_state)
          SELECT TRIM(NEW.categoria), 1
          WHERE NOT EXISTS (SELECT 1 FROM categorie
            WHERE LOWER(TRIM(nome)) = LOWER(TRIM(NEW.categoria)));
          UPDATE categorie SET usage_state=1
            WHERE LOWER(TRIM(nome))=LOWER(TRIM(NEW.categoria));
        END
      """);
    }
  }

  Future<void> _createMeasurements(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS measurements (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        kind TEXT NOT NULL,
        name TEXT NOT NULL,
        unit TEXT NOT NULL,
        value REAL NOT NULL,
        second_value REAL,
        recorded_at TEXT NOT NULL,
        notes TEXT NOT NULL DEFAULT '',
        attachments TEXT NOT NULL DEFAULT '[]'
      )
    ''');
    await db.execute(
      'CREATE INDEX IF NOT EXISTS measurements_kind_date ON measurements(kind, recorded_at DESC)',
    );
  }

  Future<void> _createDocuments(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS documents (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        nome TEXT NOT NULL,
        codice TEXT NOT NULL DEFAULT '',
        imagePath TEXT,
        attachmentPaths TEXT,
        sortOrder INTEGER NOT NULL DEFAULT 0
      )
    ''');
  }

  Future<void> _createTasklists(Database db) async {
    await db.execute(
      "CREATE TABLE IF NOT EXISTS tasklists (id INTEGER PRIMARY KEY AUTOINCREMENT, title TEXT NOT NULL, created_at TEXT NOT NULL, items TEXT NOT NULL DEFAULT '[]', completed INTEGER NOT NULL DEFAULT 0, deleted_at TEXT, image_path TEXT, background_color INTEGER NOT NULL DEFAULT 4294967295, foreground_color INTEGER NOT NULL DEFAULT 4280361249, manual_order INTEGER)",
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
