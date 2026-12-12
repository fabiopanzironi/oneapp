import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

class CategoryDatabaseHelper {
  CategoryDatabaseHelper._();
  static final CategoryDatabaseHelper instance = CategoryDatabaseHelper._();

  static const String _dbName = 'oneapp_categorie.db';
  static const int _dbVersion = 1;
  static const String tableCategorie = 'categorie';

  Database? _db;

  Future<Database> get database async {
    if (_db != null) return _db!;
    _db = await _initDb();
    return _db!;
  }

  Future<Database> _initDb() async {
    final dbPath = await getDatabasesPath();
    final path = p.join(dbPath, _dbName);

    return openDatabase(
      path,
      version: _dbVersion,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE $tableCategorie (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            nome TEXT NOT NULL UNIQUE,
            icona_path TEXT
          )
        ''');
      },
      onOpen: (db) async {
        await db.execute('''
          CREATE TABLE IF NOT EXISTS $tableCategorie (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            nome TEXT NOT NULL UNIQUE,
            icona_path TEXT
          )
        ''');
        final cols = await db.rawQuery("PRAGMA table_info($tableCategorie)");
        final hasIconCol = cols.any((c) => c['name']?.toString() == 'icona_path');
        if (!hasIconCol) {
          await db.execute('ALTER TABLE $tableCategorie ADD COLUMN icona_path TEXT');
        }
      },
    );
  }

  Future<void> upsertCategoria({
    required String nome,
    String? iconaPath,
  }) async {
    final cleaned = nome.trim();
    if (cleaned.isEmpty) return;

    final db = await database;
    final existing = await db.query(
      tableCategorie,
      where: 'LOWER(TRIM(nome)) = LOWER(TRIM(?))',
      whereArgs: [cleaned],
      limit: 1,
    );

    if (existing.isEmpty) {
      await db.insert(
        tableCategorie,
        {
          'nome': cleaned,
          'icona_path': (iconaPath != null && iconaPath.trim().isNotEmpty)
              ? iconaPath.trim()
              : null,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    } else {
      final id = existing.first['id'] as int;
      final currentIcon = existing.first['icona_path']?.toString();
      await db.update(
        tableCategorie,
        {
          'nome': cleaned,
          'icona_path': iconaPath != null
              ? (iconaPath.trim().isEmpty ? null : iconaPath.trim())
              : currentIcon,
        },
        where: 'id = ?',
        whereArgs: [id],
      );
    }
  }

  Future<void> setIconaCategoria(String nome, String? iconaPath) async {
    final cleaned = nome.trim();
    if (cleaned.isEmpty) return;
    await upsertCategoria(
      nome: cleaned,
      iconaPath: iconaPath ?? '',
    );
  }

  Future<String?> getIconaCategoria(String nome) async {
    final cleaned = nome.trim();
    if (cleaned.isEmpty) return null;
    final db = await database;
    final rows = await db.query(
      tableCategorie,
      columns: ['icona_path'],
      where: 'LOWER(TRIM(nome)) = LOWER(TRIM(?))',
      whereArgs: [cleaned],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    final val = rows.first['icona_path']?.toString().trim();
    return (val == null || val.isEmpty) ? null : val;
  }

  Future<Map<String, String>> getAllIconeCategorie() async {
    final db = await database;
    final rows = await db.query(
      tableCategorie,
      columns: ['nome', 'icona_path'],
    );
    final result = <String, String>{};
    for (final row in rows) {
      final nome = row['nome']?.toString().trim().toLowerCase() ?? '';
      final icon = row['icona_path']?.toString().trim() ?? '';
      if (nome.isNotEmpty && icon.isNotEmpty) {
        result[nome] = icon;
      }
    }
    return result;
  }

  Future<List<String>> getAllNomiCategorieOrdinati() async {
    final db = await database;
    final rows = await db.query(
      tableCategorie,
      columns: ['nome'],
      orderBy: 'LOWER(TRIM(nome)) ASC',
    );
    return rows
        .map((r) => r['nome']?.toString().trim() ?? '')
        .where((n) => n.isNotEmpty)
        .toList();
  }

  Future<void> deleteCategoriaByNome(String nome) async {
    final cleaned = nome.trim();
    if (cleaned.isEmpty) return;
    final db = await database;
    await db.delete(
      tableCategorie,
      where: 'LOWER(TRIM(nome)) = LOWER(TRIM(?))',
      whereArgs: [cleaned],
    );
  }
}
