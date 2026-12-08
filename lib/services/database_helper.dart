import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';
import '../models/fedelta_card.dart';
import '../models/scadenza.dart';

class DatabaseHelper {
  DatabaseHelper._();
  static final DatabaseHelper instance = DatabaseHelper._();

  static const _prefsTimeout = Duration(seconds: 4);
  static const _webScadenzeKey = 'oneapp_web_scadenze_v1';
  static const _webCardsKey = 'oneapp_web_cards_v1';
  static const _webNextScadenzaIdKey = 'oneapp_web_next_scadenza_id_v1';
  static const _webNextCardIdKey = 'oneapp_web_next_card_id_v1';

  Database? _db;
  List<Scadenza> _memScadenze = [];
  List<FedeltaCard> _memCards = [];
  int _memNextScadenzaId = 1;
  int _memNextCardId = 1;
  bool _useMemoryFallback = false;

  Future<Database> get database async {
    _db ??= await _initDb();
    return _db!;
  }

  Future<Database> _initDb() async {
    final dir = await getApplicationDocumentsDirectory();
    final path = p.join(dir.path, 'oneapp.db');
    return openDatabase(
      path,
      version: 3,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE scadenze (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        titolo TEXT NOT NULL,
        categoria TEXT NOT NULL,
        importo REAL,
        is_entrata INTEGER NOT NULL DEFAULT 0,
        periodicita TEXT NOT NULL,
        data_scadenza TEXT NOT NULL,
        sveglia_anticipo_attiva INTEGER NOT NULL DEFAULT 0,
        minuti_anticipo_sveglia INTEGER NOT NULL DEFAULT 1440,
        sveglia_attiva INTEGER NOT NULL DEFAULT 0,
        ora_sveglia TEXT NOT NULL DEFAULT '09:00',
        eseguita INTEGER NOT NULL DEFAULT 0,
        attiva INTEGER NOT NULL DEFAULT 1,
        serie_id TEXT,
        synced INTEGER NOT NULL DEFAULT 0,
        image_path TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE carte_fedelta (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        nome TEXT NOT NULL,
        codice TEXT NOT NULL,
        image_path TEXT
      )
    ''');
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      await db.execute(
        'ALTER TABLE scadenze ADD COLUMN sveglia_anticipo_attiva INTEGER NOT NULL DEFAULT 0',
      );
      await db.execute(
        'ALTER TABLE scadenze ADD COLUMN minuti_anticipo_sveglia INTEGER NOT NULL DEFAULT 1440',
      );
    }
    if (oldVersion < 3) {
      await db.execute(
        'ALTER TABLE scadenze ADD COLUMN image_path TEXT',
      );
    }
  }

  DateTime _startOfToday() {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  int _compareScadenze(Scadenza a, Scadenza b) {
    final cmp = a.dataScadenza.compareTo(b.dataScadenza);
    if (cmp != 0) return cmp;
    return (a.id ?? 0).compareTo(b.id ?? 0);
  }

  Future<SharedPreferences?> _tryGetPrefs() async {
    if (_useMemoryFallback) return null;
    try {
      return await SharedPreferences.getInstance().timeout(_prefsTimeout);
    } catch (_) {
      _useMemoryFallback = true;
      return null;
    }
  }

  Future<int> _webNextId(String key) async {
    final prefs = await _tryGetPrefs();
    if (prefs == null) {
      return key == _webNextScadenzaIdKey
          ? _memNextScadenzaId++
          : _memNextCardId++;
    }
    final current = prefs.getInt(key) ?? 1;
    await prefs.setInt(key, current + 1);
    return current;
  }

  Future<List<Scadenza>> _webGetScadenze() async {
    final prefs = await _tryGetPrefs();
    if (prefs != null) {
      try {
        final raw = prefs.getString(_webScadenzeKey);
        if (raw != null && raw.isNotEmpty) {
          final decoded = jsonDecode(raw);
          if (decoded is List) {
            _memScadenze = decoded
                .whereType()
                .map((e) => Scadenza.fromMap(Map<String, dynamic>.from(e)))
                .toList();
          }
        }
      } catch (_) {
        _useMemoryFallback = true;
      }
    }
    return List<Scadenza>.from(_memScadenze)..sort(_compareScadenze);
  }

  Future<void> _webSaveScadenze(List<Scadenza> items) async {
    _memScadenze = List<Scadenza>.from(items);
    final prefs = await _tryGetPrefs();
    if (prefs == null) return;
    try {
      await prefs.setString(
        _webScadenzeKey,
        jsonEncode(items.map((e) => e.toMap()).toList()),
      );
    } catch (_) {
      _useMemoryFallback = true;
    }
  }

  Future<int> insertScadenza(Scadenza s) async {
    if (kIsWeb) {
      final id = await _webNextId(_webNextScadenzaIdKey);
      final items = await _webGetScadenze();
      items.add(s.copyWith(id: id));
      await _webSaveScadenze(items);
      return id;
    }
    final db = await database;
    return db.insert('scadenze', s.toMap()..remove('id'));
  }

  Future<List<Scadenza>> getAllScadenze() async {
    if (kIsWeb) {
      return _webGetScadenze();
    }
    final db = await database;
    final rows = await db.query('scadenze', orderBy: 'data_scadenza ASC, id ASC');
    return rows.map((r) => Scadenza.fromMap(r)).toList();
  }

  Future<int> updateScadenza(Scadenza s) async {
    final id = s.id;
    if (id == null) return 0;
    if (kIsWeb) {
      final items = await _webGetScadenze();
      final idx = items.indexWhere((e) => e.id == id);
      if (idx == -1) return 0;
      items[idx] = s;
      await _webSaveScadenze(items);
      return 1;
    }
    final db = await database;
    return db.update(
      'scadenze',
      s.toMap()..remove('id'),
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<int> deleteScadenza(int id) async {
    if (kIsWeb) {
      final items = await _webGetScadenze();
      final before = items.length;
      items.removeWhere((e) => e.id == id);
      await _webSaveScadenze(items);
      return before - items.length;
    }
    final db = await database;
    return db.delete('scadenze', where: 'id = ?', whereArgs: [id]);
  }

  Future<int> disattivaSerieNonScadute(String serieId, {required bool attiva}) async {
    final threshold = _startOfToday();
    if (kIsWeb) {
      final items = await _webGetScadenze();
      int count = 0;
      for (int i = 0; i < items.length; i++) {
        final item = items[i];
        if (item.serieId == serieId && !item.dataScadenza.isBefore(threshold)) {
          items[i] = item.copyWith(
            attiva: attiva,
            svegliaAttiva: attiva,
            svegliaAnticipoAttiva: attiva,
          );
          count++;
        }
      }
      await _webSaveScadenze(items);
      return count;
    }
    final db = await database;
    return db.update(
      'scadenze',
      {
        'attiva': attiva ? 1 : 0,
        'sveglia_attiva': attiva ? 1 : 0,
        'sveglia_anticipo_attiva': attiva ? 1 : 0,
      },
      where: 'serie_id = ? AND data_scadenza >= ?',
      whereArgs: [serieId, threshold.toIso8601String()],
    );
  }

  Future<int> eliminaSerieNonScadute(String serieId) async {
    final threshold = _startOfToday();
    if (kIsWeb) {
      final items = await _webGetScadenze();
      final before = items.length;
      items.removeWhere(
        (item) => item.serieId == serieId && !item.dataScadenza.isBefore(threshold),
      );
      await _webSaveScadenze(items);
      return before - items.length;
    }
    final db = await database;
    return db.delete(
      'scadenze',
      where: 'serie_id = ? AND data_scadenza >= ?',
      whereArgs: [serieId, threshold.toIso8601String()],
    );
  }

  Future<List<FedeltaCard>> _webGetCards() async {
    final prefs = await _tryGetPrefs();
    if (prefs != null) {
      try {
        final raw = prefs.getString(_webCardsKey);
        if (raw != null && raw.isNotEmpty) {
          final decoded = jsonDecode(raw);
          if (decoded is List) {
            _memCards = decoded
                .whereType()
                .map((e) => FedeltaCard.fromMap(Map<String, dynamic>.from(e)))
                .toList();
          }
        }
      } catch (_) {
        _useMemoryFallback = true;
      }
    }
    return List<FedeltaCard>.from(_memCards)
      ..sort((a, b) => (b.id ?? 0).compareTo(a.id ?? 0));
  }

  Future<void> _webSaveCards(List<FedeltaCard> cards) async {
    _memCards = List<FedeltaCard>.from(cards);
    final prefs = await _tryGetPrefs();
    if (prefs == null) return;
    try {
      await prefs.setString(
        _webCardsKey,
        jsonEncode(cards.map((e) => e.toMap()).toList()),
      );
    } catch (_) {
      _useMemoryFallback = true;
    }
  }

  Future<int> insertCard(FedeltaCard card) async {
    if (kIsWeb) {
      final id = await _webNextId(_webNextCardIdKey);
      final cards = await _webGetCards();
      cards.add(
        FedeltaCard(
          id: id,
          nome: card.nome,
          codice: card.codice,
          imagePath: card.imagePath,
        ),
      );
      await _webSaveCards(cards);
      return id;
    }
    final db = await database;
    return db.insert('carte_fedelta', card.toMap()..remove('id'));
  }

  Future<List<FedeltaCard>> getAllCards() async {
    if (kIsWeb) {
      return _webGetCards();
    }
    final db = await database;
    final rows = await db.query('carte_fedelta', orderBy: 'id DESC');
    return rows.map((r) => FedeltaCard.fromMap(r)).toList();
  }

  Future<int> updateCard(FedeltaCard card) async {
    final id = card.id;
    if (id == null) return 0;
    if (kIsWeb) {
      final cards = await _webGetCards();
      final idx = cards.indexWhere((e) => e.id == id);
      if (idx == -1) return 0;
      cards[idx] = card;
      await _webSaveCards(cards);
      return 1;
    }
    final db = await database;
    return db.update(
      'carte_fedelta',
      card.toMap()..remove('id'),
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<int> deleteCard(int id) async {
    if (kIsWeb) {
      final cards = await _webGetCards();
      final before = cards.length;
      cards.removeWhere((e) => e.id == id);
      await _webSaveCards(cards);
      return before - cards.length;
    }
    final db = await database;
    return db.delete('carte_fedelta', where: 'id = ?', whereArgs: [id]);
  }
}