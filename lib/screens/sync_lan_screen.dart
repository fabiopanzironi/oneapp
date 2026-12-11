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
  bool _backingUp = false;
  bool _importedOk = false;
  String? _statusMessage;
  List<Scadenza> _recordAttuali = [];

  @override
  void initState() {
    super.initState();
    _aggiornaListaRecord();
  }

  Future<List<Scadenza>> _aggiornaListaRecord() async {
    final lista = await DatabaseHelper.instance.getAllScadenze();
    if (!mounted) return lista;
    setState(() {
      _recordAttuali = List<Scadenza>.from(lista);
    });
    return lista;
  }

  Future<void> _eseguiBackup() async {
    setState(() {
      _backingUp = true;
      _statusMessage = null;
    });

    try {
      final scadenze = await _aggiornaListaRecord();
      if (scadenze.isEmpty) {
        if (!mounted) return;
        setState(() {
          _backingUp = false;
          _importedOk = false;
          _recordAttuali = [];
          _statusMessage = 'Non ci sono record da salvare nel backup.';
        });
        return;
      }

      final payload = {
        'backupAt': DateTime.now().toIso8601String(),
        'count': scadenze.length,
        'scadenze': scadenze.map((s) => s.toMap()).toList(),
      };
      final jsonText = const JsonEncoder.withIndent('  ').convert(payload);

      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/oneapp_database_backup.json');
      await file.writeAsString(jsonText, flush: true);

      await Share.shareXFiles(
        [XFile(file.path)],
        text: 'Backup database OneApp',
      );

      final aggiornati = await _aggiornaListaRecord();

      if (!mounted) return;
      setState(() {
        _backingUp = false;
        _importedOk = true;
        _recordAttuali = List<Scadenza>.from(aggiornati);
        _statusMessage = 'Backup completato (${aggiornati.length} record).';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _backingUp = false;
        _importedOk = false;
        _statusMessage = 'Errore durante il backup: $e';
      });
    }
  }

  Future<bool?> _chiediAvvisoBackupPrimaDiImport() async {
    if (!mounted) return false;
    return showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: const Text('Backup consigliato prima dell\'import'),
        content: const Text(
          'Prima di procedere con l\'importazione, ti consigliamo di fare prima il backup del database attuale.\n\n'
          'Vuoi annullare per fare prima il backup oppure procedere con l\'import?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Annulla'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Procedi con import'),
          ),
        ],
      ),
    );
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

    map.remove('id');
    return map;
  }

  Future<int> _salvaRecordNelDb(Map<String, dynamic> rawMap) async {
    final normalized = _normalizzaRecord(rawMap);
    final dbHelper = DatabaseHelper.instance;

    try {
      final scadenza = Scadenza.fromMap(normalized);
      final dynamic result = await dbHelper.insertScadenza(scadenza);
      if (result is int && result > 0) return 1;
      return 1;
    } catch (_) {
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

  Future<void> _avviaImport() async {
    final procedi = await _chiediAvvisoBackupPrimaDiImport();
    if (procedi != true) {
      if (!mounted) return;
      setState(() {
        _importedOk = false;
        _statusMessage = 'Import annullato: puoi fare prima il backup.';
      });
      return;
    }

    setState(() {
      _importing = true;
      _importedOk = false;
      _statusMessage = null;
    });

    try {
      final picked = await FilePicker.platform.pickFiles(
        type: FileType.any,
        dialogTitle: 'Seleziona il file JSON da importare',
      );

      if (picked == null ||
          picked.files.isEmpty ||
          picked.files.single.path == null ||
          picked.files.single.path!.isEmpty) {
        if (!mounted) return;
        setState(() {
          _importing = false;
          _importedOk = false;
          _statusMessage = 'Importazione annullata: nessun file selezionato.';
        });
        return;
      }

      final filePath = picked.files.single.path!;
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
      final validMaps = rawList
          .whereType<Map>()
          .map((item) => item.map((k, v) => MapEntry(k.toString(), v)))
          .toList();

      if (validMaps.isEmpty) {
        if (!mounted) return;
        setState(() {
          _importing = false;
          _importedOk = false;
          _statusMessage = 'Nessun record valido trovato nel file selezionato.';
        });
        return;
      }

      int insertedCount = 0;
      for (final mapItem in validMaps) {
        insertedCount += await _salvaRecordNelDb(mapItem);
      }

      final allAfter = await _aggiornaListaRecord();

      if (!mounted) return;
      setState(() {
        _importing = false;
        _importedOk = insertedCount > 0;
        _recordAttuali = List<Scadenza>.from(allAfter);
        _statusMessage = insertedCount > 0
            ? 'Database importato correttamente ($insertedCount record importati, totale: ${allAfter.length}).'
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
        Icons.info_outline,
        color: kAppPrimary,
        size: 28,
      );
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(6),
      child: Image.asset(
        'assets/logo.png',
        width: 32,
        height: 32,
        fit: BoxFit.contain,
        errorBuilder: (_, __, ___) => Image.asset(
          'assets/logo',
          width: 32,
          height: 32,
          fit: BoxFit.contain,
          errorBuilder: (_, __, ___) => const Icon(
            Icons.check_circle,
            color: Color(0xFF2E7D32),
            size: 28,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final busy = _importing || _backingUp;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && Navigator.of(context).canPop()) {
          Navigator.of(context).pop(true);
        }
      },
      child: Scaffold(
        backgroundColor: Colors.white,
        appBar: OneAppTopHeader(
          subtitle: 'Database',
          onOpenDatabase: () {
            if (Navigator.of(context).canPop()) {
              Navigator.of(context).pop(true);
            }
          },
        ),
        body: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Backup e Importazione Database',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              const Text(
                'Esegui il backup dei record attuali oppure avvia l\'importazione da file.',
                style: TextStyle(color: Colors.black54),
              ),
              const SizedBox(height: 20),
              ElevatedButton.icon(
                onPressed: busy ? null : _eseguiBackup,
                icon: _backingUp
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.backup_outlined),
                label: Text(_backingUp ? 'Backup in corso...' : 'Backup'),
              ),
              const SizedBox(height: 12),
              ElevatedButton.icon(
                onPressed: busy ? null : _avviaImport,
                icon: _importing
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.file_download_done),
                label: Text(_importing ? 'Importazione in corso...' : 'Import'),
              ),
              if (_statusMessage != null) ...[
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: _importedOk
                        ? const Color(0xFFE8F5E9)
                        : const Color(0xFFE3F2FD),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: _importedOk
                          ? const Color(0xFF2E7D32)
                          : kAppPrimary,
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
                            color: _importedOk ? const Color(0xFF1B5E20) : kAppPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Record nel database',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  Text(
                    '${_recordAttuali.length}',
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: kAppPrimary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Expanded(
                child: _recordAttuali.isEmpty
                    ? const Center(
                        child: Text(
                          'Nessun record presente nel database.',
                          style: TextStyle(color: Colors.black54),
                        ),
                      )
                    : ListView.separated(
                        key: ValueKey('db_list_${_recordAttuali.length}'),
                        itemCount: _recordAttuali.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 8),
                        itemBuilder: (ctx, i) {
                          final item = _recordAttuali[i];
                          return Card(
                            color: Colors.white,
                            margin: EdgeInsets.zero,
                            child: ListTile(
                              leading: const Icon(Icons.event_note, color: kAppPrimary),
                              title: Text(
                                item.titolo,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontWeight: FontWeight.bold),
                              ),
                              subtitle: Text(
                                '${item.categoria} • ${item.importoFormattato}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
