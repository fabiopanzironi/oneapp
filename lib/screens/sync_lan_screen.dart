import 'dart:convert';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../main.dart';
import '../models/scadenza.dart';
import '../services/database_helper.dart';
import '../widgets/oneapp_top_header.dart';

class SyncLanScreen extends StatefulWidget {
  const SyncLanScreen({super.key});

  @override
  State<SyncLanScreen> createState() => _SyncLanScreenState();
}

class _SyncLanScreenState extends State<SyncLanScreen> {
  bool _importing = false;
  bool _exporting = false;
  bool _importedOk = false;
  String? _statusMessage;
  String? _lastExportPath;

  Future<void> _esportaDatabase() async {
    setState(() {
      _exporting = true;
      _statusMessage = null;
    });

    try {
      final scadenze = await DatabaseHelper.instance.getAllScadenze();
      final payload = {
        'exportedAt': DateTime.now().toIso8601String(),
        'count': scadenze.length,
        'scadenze': scadenze.map((s) => s.toMap()).toList(),
      };
      final jsonText = const JsonEncoder.withIndent('  ').convert(payload);

      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/oneapp_database_export.json');
      await file.writeAsString(jsonText, flush: true);
      _lastExportPath = file.path;

      await Share.shareXFiles(
        [XFile(file.path)],
        text: 'Export database OneApp',
      );

      if (!mounted) return;
      setState(() {
        _exporting = false;
        _importedOk = true;
        _statusMessage = 'Database esportato correttamente (${scadenze.length} record)';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _exporting = false;
        _importedOk = false;
        _statusMessage = 'Errore durante l\'esportazione: $e';
      });
    }
  }

  List<dynamic> _estraiListaScadenze(dynamic decoded) {
    if (decoded is List) return decoded;
    if (decoded is Map) {
      for (final key in ['scadenze', 'items', 'records', 'data', 'rows']) {
        final val = decoded[key];
        if (val is List) return val;
      }
    }
    return const [];
  }

  dynamic _parseDataScadenza(dynamic rawVal) {
    if (rawVal == null) return DateTime.now().toIso8601String();
    if (rawVal is int) return rawVal;
    if (rawVal is DateTime) return rawVal.toIso8601String();
    final str = rawVal.toString().trim();
    if (str.isEmpty) return DateTime.now().toIso8601String();
    final asInt = int.tryParse(str);
    if (asInt != null) return asInt;
    // Supporta formato dd/MM/yyyy o yyyy-MM-dd
    final slashMatch = RegExp(r'^(\d{1,2})/(\d{1,2})/(\d{4})$').firstMatch(str);
    if (slashMatch != null) {
      final d = int.parse(slashMatch.group(1)!);
      final m = int.parse(slashMatch.group(2)!);
      final y = int.parse(slashMatch.group(3)!);
      return DateTime(y, m, d).toIso8601String();
    }
    return str;
  }

  double? _parseImporto(dynamic rawVal) {
    if (rawVal == null) return null;
    if (rawVal is num) return rawVal.toDouble();
    final cleaned = rawVal
        .toString()
        .replaceAll('€', '')
        .replaceAll(' ', '')
        .replaceAll(',', '.')
        .trim();
    if (cleaned.isEmpty) return null;
    return double.tryParse(cleaned);
  }

  int _parseBoolInt(dynamic rawVal, {int fallback = 0}) {
    if (rawVal == null) return fallback;
    if (rawVal is bool) return rawVal ? 1 : 0;
    if (rawVal is num) return rawVal != 0 ? 1 : 0;
    final s = rawVal.toString().toLowerCase().trim();
    if (s == 'true' || s == '1' || s == 'si' || s == 'sì') return 1;
    if (s == 'false' || s == '0' || s == 'no') return 0;
    return fallback;
  }

  Map<String, dynamic> _normalizzaRecord(Map<String, dynamic> raw) {
    final map = <String, dynamic>{};

    // Copia chiavi originali mantenendo compatibilità con snake_case e camelCase
    raw.forEach((k, v) {
      map[k.toString()] = v;
    });

    final titolo = (map['titolo'] ?? map['title'] ?? map['nome'] ?? map['descrizione'] ?? 'Scadenza importata')
        .toString()
        .trim();
    map['titolo'] = titolo.isEmpty ? 'Scadenza importata' : titolo;

    final categoria = (map['categoria'] ?? map['category'] ?? 'Generale').toString().trim();
    map['categoria'] = categoria.isEmpty ? 'Generale' : categoria;

    final rawData = map['dataScadenza'] ??
        map['data_scadenza'] ??
        map['scadenza'] ??
        map['data'] ??
        map['dueDate'] ??
        map['date'];
    final parsedDate = _parseDataScadenza(rawData);
    map['dataScadenza'] = parsedDate;
    map['data_scadenza'] = parsedDate;

    final rawImporto = map['importo'] ?? map['amount'] ?? map['valore'];
    final parsedImporto = _parseImporto(rawImporto);
    if (parsedImporto != null) {
      map['importo'] = parsedImporto;
    }

    final rawImg = map['imagePath'] ?? map['image_path'] ?? map['icona'] ?? map['icon'] ?? map['immagine'];
    if (rawImg != null && rawImg.toString().trim().isNotEmpty) {
      map['imagePath'] = rawImg.toString().trim();
      map['image_path'] = rawImg.toString().trim();
    }

    final rawAllegato = map['allegatoPath'] ?? map['allegato_path'];
    if (rawAllegato != null && rawAllegato.toString().trim().isNotEmpty) {
      map['allegatoPath'] = rawAllegato.toString().trim();
      map['allegato_path'] = rawAllegato.toString().trim();
    }

    final rawOra = map['oraSveglia'] ?? map['ora_sveglia'] ?? map['ora'];
    if (rawOra != null && rawOra.toString().trim().isNotEmpty) {
      map['oraSveglia'] = rawOra.toString().trim();
      map['ora_sveglia'] = rawOra.toString().trim();
    }

    final rawPeriodicita = map['periodicita'] ?? map['ricorrenza'] ?? map['frequenza'];
    if (rawPeriodicita != null && rawPeriodicita.toString().trim().isNotEmpty) {
      map['periodicita'] = rawPeriodicita.toString().trim();
    }

    map['eseguita'] = _parseBoolInt(map['eseguita'] ?? map['completata'] ?? map['done'], fallback: 0);
    map['attiva'] = _parseBoolInt(map['attiva'] ?? map['attivo'] ?? map['active'], fallback: 1);
    map['isEntrata'] = _parseBoolInt(map['isEntrata'] ?? map['is_entrata'] ?? map['entrata'], fallback: 0);

    // Rimuove id per generare un nuovo record pulito evitando conflitti di chiave primaria
    map.remove('id');
    return map;
  }

  Future<int> _salvaRecordNelDb(Map<String, dynamic> rawMap) async {
    final normalized = _normalizzaRecord(rawMap);
    final dbHelper = DatabaseHelper.instance;

    // 1. Tentativo tramite modello Scadenza + insertScadenza
    try {
      final scadenza = Scadenza.fromMap(normalized);
      final dynamic result = await dbHelper.insertScadenza(scadenza);
      if (result is int && result > 0) return 1;
      return 1;
    } catch (_) {
      // 2. Fallback diretto sulla tabella SQLite filtrando le colonne reali
      final db = await dbHelper.database;
      final tableInfo = await db.rawQuery("PRAGMA table_info(scadenze)");
      final validCols = tableInfo
          .map((row) => row['name']?.toString())
          .whereType<String>()
          .where((name) => name != 'id')
          .toSet();

      final filtered = <String, dynamic>{};
      for (final entry in normalized.entries) {
        if (validCols.contains(entry.key) && entry.value != null) {
          filtered[entry.key] = entry.value;
        }
      }

      if (filtered.isNotEmpty) {
        final id = await db.insert('scadenze', filtered);
        return id > 0 ? 1 : 0;
      }
      return 0;
    }
  }

  Future<String?> _risolviFileDaImportare() async {
    try {
      final picked = await FilePicker.platform.pickFiles(
        type: FileType.any,
        dialogTitle: 'Seleziona il file JSON del database',
      );
      if (picked != null && picked.files.isNotEmpty) {
        final single = picked.files.single;
        if (single.path != null && single.path!.isNotEmpty) {
          return single.path!;
        }
      }
    } catch (_) {
      // Fallback se il picker solleva eccezioni su certi dispositivi o permessi
    }

    if (_lastExportPath != null && await File(_lastExportPath!).exists()) {
      return _lastExportPath!;
    }

    final tempDir = await getTemporaryDirectory();
    final tempExport = File('${tempDir.path}/oneapp_database_export.json');
    if (await tempExport.exists()) {
      return tempExport.path;
    }

    return null;
  }

  Future<void> _reimportaDatabase() async {
    setState(() {
      _importing = true;
      _importedOk = false;
      _statusMessage = null;
    });

    try {
      final filePath = await _risolviFileDaImportare();
      if (filePath == null) {
        if (!mounted) return;
        setState(() {
          _importing = false;
          _importedOk = false;
          _statusMessage = 'Nessun file selezionato o trovato da importare.';
        });
        return;
      }

      final content = await File(filePath).readAsString();
      if (content.trim().isEmpty) {
        if (!mounted) return;
        setState(() {
          _importing = false;
          _importedOk = false;
          _statusMessage = 'Il file selezionato è vuoto.';
        });
        return;
      }

      final decoded = jsonDecode(content);
      final rawList = _estraiListaScadenze(decoded);

      if (rawList.isEmpty) {
        if (!mounted) return;
        setState(() {
          _importing = false;
          _importedOk = false;
          _statusMessage = 'Nessun record trovato nel file JSON.';
        });
        return;
      }

      int insertedCount = 0;
      for (final item in rawList) {
        if (item is Map) {
          final mapItem = item.map((k, v) => MapEntry(k.toString(), v));
          insertedCount += await _salvaRecordNelDb(mapItem);
        }
      }

      final allAfter = await DatabaseHelper.instance.getAllScadenze();

      if (!mounted) return;
      setState(() {
        _importing = false;
        _importedOk = insertedCount > 0;
        _statusMessage = insertedCount > 0
            ? 'database importato correttamente ($insertedCount record inseriti, totale DB: ${allAfter.length})'
            : 'Nessun record valido importato.';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _importing = false;
        _importedOk = false;
        _statusMessage = 'Errore durante l\'importazione: $e';
      });
    }
  }

  Widget _buildEsitoIcona() {
    if (!_importedOk) {
      return const Icon(
        Icons.error_outline,
        color: kAppDanger,
        size: 28,
      );
    }

    return Image.asset(
      'assets/03_occhiolino.png',
      width: 32,
      height: 32,
      fit: BoxFit.contain,
      errorBuilder: (_, __, ___) => Image.asset(
        'assets/03_occhiolino',
        width: 32,
        height: 32,
        fit: BoxFit.contain,
        errorBuilder: (_, __, ___) => const Icon(
          Icons.check_circle,
          color: Color(0xFF2E7D32),
          size: 28,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final busy = _importing || _exporting;

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: const OneAppTopHeader(
        subtitle: 'Database',
      ),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Gestione Database SQLite',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            const Text(
              'Esporta o reimporta i dati del database locale.',
              style: TextStyle(color: Colors.black54),
            ),
            const SizedBox(height: 20),
            ElevatedButton.icon(
              onPressed: busy ? null : _esportaDatabase,
              icon: _exporting
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.upload_file),
              label: Text(_exporting ? 'Esportazione in corso...' : 'Esporta database'),
            ),
            const SizedBox(height: 12),
            ElevatedButton.icon(
              onPressed: busy ? null : _reimportaDatabase,
              icon: _importing
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.file_download_done),
              label: Text(_importing ? 'Importazione in corso...' : 'Reimporta database'),
            ),
            if (_statusMessage != null) ...[
              const SizedBox(height: 20),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: _importedOk
                      ? const Color(0xFFE8F5E9)
                      : const Color(0xFFFFEBEE),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: _importedOk
                        ? const Color(0xFF2E7D32)
                        : kAppDanger,
                  ),
                ),
                child: Row(
                  children: [
                    _buildEsitoIcona(),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _statusMessage!,
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: _importedOk ? const Color(0xFF1B5E20) : kAppDanger,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
