part of 'sync_lan_screen.dart';

mixin _BackupImport on _DatabaseScreenStateBase {
  @override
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

  @override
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

  @override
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

  @override
  int _parseBoolInt(dynamic rawVal, {int fallback = 0}) {
    if (rawVal == null) return fallback;
    if (rawVal is bool) return rawVal ? 1 : 0;
    if (rawVal is num) return rawVal != 0 ? 1 : 0;
    final s = rawVal.toString().toLowerCase().trim();
    if (s == 'true' || s == '1' || s == 'si' || s == 'sì') return 1;
    if (s == 'false' || s == '0' || s == 'no') return 0;
    return fallback;
  }

  @override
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

  @override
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

  @override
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

      await AlarmService.instance.syncAllAlarmsFromDb();
      final dopo = await _aggiornaConteggi();

      if (!mounted) return;
      setState(() {
        _importing = false;
        _importedOk = insertedCount > 0;
        _statusMessage = insertedCount > 0
            ? 'Import completato ($insertedCount nuovi record) • Attività: ${dopo.attivitaCount} • Categorie: ${dopo.categorieCount}'
            : 'Nessun record valido importato.';
      });
    } catch (e) {
      await AlarmService.instance.syncAllAlarmsFromDb();
      if (!mounted) return;
      setState(() {
        _importing = false;
        _importedOk = false;
        _statusMessage = 'Errore durante l\'importazione: $e';
      });
    }
  }
}
