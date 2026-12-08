import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';
import '../models/scadenza.dart';

/// Database locale SQLite creato automaticamente al primo avvio dell'app su telefono.
/// Su Web effettua fallback automatico su SharedPreferences per compatibilità completa.
class LocalDatabaseService {
  static final LocalDatabaseService instance = LocalDatabaseService._();
  LocalDatabaseService._();

  static const _dbName = 'oneapp_scadenze.db';
  static const _dbVersion = 1;
  static const _tableScadenze = 'scadenze';
  static const _webFallbackKey = 'oneapp_web_scadenze_v1';

  Database? _db;

  Future<Database> get database async {
    if (_db != null) return _db!;
    _db = await _initDatabase();
    return _db!;
  }

  Future<Database> _initDatabase() async {
    final dbFolder = await getDatabasesPath();
    final dbPath = p.join(dbFolder, _dbName);

    return openDatabase(
      dbPath,
      version: _dbVersion,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE $_tableScadenze (
            id TEXT PRIMARY KEY,
            titolo TEXT NOT NULL,
            categoria TEXT NOT NULL,
            direzione TEXT NOT NULL,
            importo REAL,
            data_scadenza TEXT NOT NULL,
            ricorrenza TEXT NOT NULL DEFAULT 'una_tantum',
            giorni_preavviso INTEGER NOT NULL DEFAULT 7,
            reminder_giornaliero INTEGER NOT NULL DEFAULT 1,
            stato TEXT NOT NULL DEFAULT 'aperta',
            completata_il TEXT,
            note TEXT,
            updated_at TEXT NOT NULL,
            is_deleted INTEGER NOT NULL DEFAULT 0
          )
        ''');
        await db.execute('CREATE INDEX idx_scadenze_stato_data ON $_tableScadenze (stato, data_scadenza)');
        await db.execute('CREATE INDEX idx_scadenze_updated_at ON $_tableScadenze (updated_at)');
      },
    );
  }

  /// Inizializza il DB al primo avvio e restituisce i record salvati senza inserire dati demo.
  Future<List<Scadenza>> initAndLoadAll() async {
    if (kIsWeb) {
      return _initAndLoadWeb();
    }

    await database;
    return getAllScadenze();
  }

  Future<List<Scadenza>> getAllScadenze() async {
    if (kIsWeb) return _initAndLoadWeb();
    final db = await database;
    final rows = await db.query(_tableScadenze, orderBy: 'data_scadenza ASC');
    return rows.map((r) => Scadenza.fromDbMap(r)).toList();
  }

  Future<void> upsertScadenza(Scadenza item) async {
    if (kIsWeb) {
      final list = await _initAndLoadWeb();
      final idx = list.indexWhere((e) => e.id == item.id);
      if (idx >= 0) {
        list[idx] = item;
      } else {
        list.add(item);
      }
      await _saveWeb(list);
      return;
    }

    final db = await database;
    await db.insert(
      _tableScadenze,
      item.toDbMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> upsertMany(List<Scadenza> items) async {
    if (items.isEmpty) return;
    if (kIsWeb) {
      final current = await _initAndLoadWeb();
      final map = {for (final e in current) e.id: e};
      for (final item in items) {
        map[item.id] = item;
      }
      await _saveWeb(map.values.toList());
      return;
    }

    final db = await database;
    final batch = db.batch();
    for (final item in items) {
      batch.insert(_tableScadenze, item.toDbMap(), conflictAlgorithm: ConflictAlgorithm.replace);
    }
    await batch.commit(noResult: true);
  }

  Future<void> softDeleteScadenza(Scadenza item) async {
    final deleted = item.copyWith(isDeleted: true, updatedAt: DateTime.now().toUtc());
    await upsertScadenza(deleted);
  }

  Future<List<Scadenza>> _initAndLoadWeb() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_webFallbackKey);
    if (raw == null) {
      await _saveWeb(const []);
      return const [];
    }
    return (jsonDecode(raw) as List).map((e) => Scadenza.fromJson(e)).toList();
  }

  Future<void> _saveWeb(List<Scadenza> items) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_webFallbackKey, jsonEncode(items.map((e) => e.toJson()).toList()));
  }
}