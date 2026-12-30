class Scadenza {
  final int? id;
  final String titolo;
  final String categoria;
  final String? categoriaIconaPath;
  final double? importo;
  final String? riferimento;
  final double? importoPagato;
  final DateTime? dataPagamento;
  bool get pagamentoRegistrato => importo != null && importoPagato != null && importoPagato!.isFinite && importoPagato! >= 0 && dataPagamento != null;
  final bool isEntrata;
  final String periodicita;
  final DateTime dataScadenza;
  final bool svegliaAnticipoAttiva;
  final int minutiAnticipoSveglia;
  final bool svegliaAttiva;
  final String oraSveglia;
  final bool eseguita;
  final bool attiva;
  final String? serieId;
  final bool synced;
  final String? imagePath;
  final String? allegatoPath;
  final String? note;
  final String? mapsLocation;
  final DateTime? deletedAt;
  final int? dashboardOrder;

  bool get nelCestino => deletedAt != null;

  Scadenza({
    this.id,
    required this.titolo,
    required this.categoria,
    this.categoriaIconaPath,
    this.importo,
    this.riferimento,
    this.importoPagato,
    this.dataPagamento,
    required this.isEntrata,
    required this.periodicita,
    required this.dataScadenza,
    this.svegliaAnticipoAttiva = true,
    this.minutiAnticipoSveglia = 1440,
    required this.svegliaAttiva,
    required this.oraSveglia,
    required this.eseguita,
    required this.attiva,
    this.serieId,
    this.synced = false,
    this.imagePath,
    this.allegatoPath,
    this.note,
    this.mapsLocation,
    this.deletedAt,
    this.dashboardOrder,
  });

  double get importoCalcolo => importo ?? 0.0;

  String get importoFormattato =>
      importo != null ? '€${importo!.toStringAsFixed(2)}' : '';

  bool get isScaduta {
    if (eseguita) return false;
    final now = DateTime.now();
    final oggi = DateTime(now.year, now.month, now.day);
    final dataScad = DateTime(
      dataScadenza.year,
      dataScadenza.month,
      dataScadenza.day,
    );
    return dataScad.isBefore(oggi);
  }

  int get giorniRitardo {
    if (!isScaduta) return 0;
    final now = DateTime.now();
    final oggi = DateTime(now.year, now.month, now.day);
    final dataScad = DateTime(
      dataScadenza.year,
      dataScadenza.month,
      dataScadenza.day,
    );
    return oggi.difference(dataScad).inDays;
  }

  /// Include anche una sveglia di oggi il cui orario è già passato.
  bool hasExpiredAlarm(DateTime now) {
    if(nelCestino || eseguita || !attiva || !svegliaAttiva) return false;
    final parts=oraSveglia.split(':');
    final hour=int.tryParse(parts.isEmpty?'':parts.first)??9;
    final minute=parts.length>1?int.tryParse(parts[1])??0:0;
    final due=DateTime(dataScadenza.year,dataScadenza.month,dataScadenza.day,hour,minute);
    return !due.isAfter(now);
  }

  bool get richiedeRipetizioneSvegliaScaduta =>
      !nelCestino && !eseguita && attiva && isScaduta && svegliaAttiva;

  String get direzione => isEntrata ? 'entrata' : 'uscita';
  String get ricorrenza => periodicita;
  int get giorniPreavviso => minutiAnticipoSveglia ~/ 1440;
  bool get reminderGiornaliero => svegliaAttiva;
  String get stato => eseguita ? 'completata' : 'aperta';
  DateTime? get completataIl => eseguita ? dataScadenza : null;
  DateTime get updatedAt => dataScadenza;
  bool get isDeleted => !attiva;
  bool get richiedeReminderOggi =>
      !nelCestino && !eseguita && attiva && svegliaAttiva;

  Scadenza copyWith({
    int? id,
    bool clearId = false,
    String? titolo,
    String? categoria,
    String? categoriaIconaPath,
    bool clearCategoriaIcona = false,
    double? importo,
    bool clearImporto = false,
    String? riferimento,
    bool clearRiferimento = false,
    double? importoPagato,
    DateTime? dataPagamento,
    bool clearPagamento = false,
    bool? isEntrata,
    String? periodicita,
    DateTime? dataScadenza,
    bool? svegliaAnticipoAttiva,
    int? minutiAnticipoSveglia,
    bool? svegliaAttiva,
    String? oraSveglia,
    bool? eseguita,
    bool? attiva,
    String? stato,
    DateTime? completataIl,
    DateTime? updatedAt,
    bool? isDeleted,
    String? serieId,
    bool? synced,
    String? imagePath,
    bool clearImage = false,
    String? allegatoPath,
    bool clearAllegato = false,
    String? note,
    bool clearNote = false,
    String? mapsLocation,
    bool clearMapsLocation = false,
    DateTime? deletedAt,
    bool clearDeletedAt = false,
    int? dashboardOrder,
  }) {
    final nextEseguita =
        eseguita ?? (stato != null ? stato == 'completata' : null);
    final nextAttiva = attiva ?? (isDeleted != null ? !isDeleted : null);
    return Scadenza(
      id: clearId ? null : (id ?? this.id),
      titolo: titolo ?? this.titolo,
      categoria: categoria ?? this.categoria,
      categoriaIconaPath: clearCategoriaIcona
          ? null
          : (categoriaIconaPath ?? this.categoriaIconaPath),
      importo: clearImporto ? null : (importo ?? this.importo),
      riferimento: clearRiferimento ? null : (riferimento ?? this.riferimento),
      importoPagato: clearImporto || clearPagamento || clearId ? null : (importoPagato ?? this.importoPagato),
      dataPagamento: clearImporto || clearPagamento || clearId ? null : (dataPagamento ?? this.dataPagamento),
      isEntrata: isEntrata ?? this.isEntrata,
      periodicita: periodicita ?? this.periodicita,
      dataScadenza: dataScadenza ?? this.dataScadenza,
      svegliaAnticipoAttiva:
          svegliaAnticipoAttiva ?? this.svegliaAnticipoAttiva,
      minutiAnticipoSveglia:
          minutiAnticipoSveglia ?? this.minutiAnticipoSveglia,
      svegliaAttiva: svegliaAttiva ?? this.svegliaAttiva,
      oraSveglia: oraSveglia ?? this.oraSveglia,
      eseguita: nextEseguita ?? this.eseguita,
      attiva: nextAttiva ?? this.attiva,
      serieId: serieId ?? this.serieId,
      synced: synced ?? this.synced,
      imagePath: clearImage ? null : (imagePath ?? this.imagePath),
      allegatoPath: clearAllegato ? null : (allegatoPath ?? this.allegatoPath),
      note: clearNote ? null : (note ?? this.note),
      mapsLocation: clearMapsLocation ? null : (mapsLocation ?? this.mapsLocation),
      deletedAt: clearDeletedAt ? null : (deletedAt ?? this.deletedAt),
      dashboardOrder: clearId ? null : (dashboardOrder ?? this.dashboardOrder),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'titolo': titolo,
      'categoria': categoria,
      'categoria_icona_path': categoriaIconaPath,
      'importo': importo,
      'riferimento': riferimento,
      'importo_pagato': importo == null ? null : importoPagato,
      'data_pagamento': importo == null ? null : dataPagamento?.toIso8601String(),
      'is_entrata': isEntrata ? 1 : 0,
      'periodicita': periodicita,
      'data_scadenza': dataScadenza.toIso8601String(),
      'sveglia_anticipo_attiva': svegliaAnticipoAttiva ? 1 : 0,
      'minuti_anticipo_sveglia': minutiAnticipoSveglia,
      'sveglia_attiva': svegliaAttiva ? 1 : 0,
      'ora_sveglia': oraSveglia,
      'eseguita': eseguita ? 1 : 0,
      'attiva': attiva ? 1 : 0,
      'serie_id': serieId,
      'synced': synced ? 1 : 0,
      'image_path': imagePath,
      'allegato_path': allegatoPath,
      'note': note,
      'maps_location': mapsLocation,
      'deleted_at': deletedAt?.toIso8601String(),
      'dashboard_order': dashboardOrder,
    };
  }

  factory Scadenza.fromMap(Map<String, dynamic> map) {
    final rawData = map['data_scadenza'] ?? map['dataScadenza'] ?? '';
    final rawCategoriaIcona =
        map['categoria_icona_path'] ?? map['categoriaIconaPath'];
    final rawEntrata = map['is_entrata'] ?? map['isEntrata'] ?? 0;
    final rawAnticipoAttiva =
        map['sveglia_anticipo_attiva'] ?? map['svegliaAnticipoAttiva'] ?? 0;
    final rawMinutiAnticipo =
        map['minuti_anticipo_sveglia'] ?? map['minutiAnticipoSveglia'] ?? 1440;
    final rawSvegliaAttiva = map['sveglia_attiva'] ?? map['svegliaAttiva'] ?? 0;
    final rawOraSveglia = map['ora_sveglia'] ?? map['oraSveglia'] ?? '09:00';
    final rawSerieId = map['serie_id'] ?? map['serieId'];
    final rawImagePath = map['image_path'] ?? map['imagePath'];
    final rawAllegatoPath = map['allegato_path'] ?? map['allegatoPath'];
    final rawNote = map['note'];

    return Scadenza(
      dashboardOrder: (map['dashboard_order'] as num?)?.toInt(),
      id: map['id'] as int?,
      riferimento: map['riferimento']?.toString(),
      importoPagato: map['importo'] == null ? null : (map['importo_pagato'] as num?)?.toDouble(),
      dataPagamento: map['importo'] == null ? null : DateTime.tryParse(map['data_pagamento']?.toString() ?? ''),
      titolo: (map['titolo'] ?? '') as String,
      categoria: (map['categoria'] ?? 'Altro') as String,
      categoriaIconaPath: rawCategoriaIcona as String?,
      importo: map['importo'] != null
          ? (map['importo'] as num).toDouble()
          : null,
      isEntrata:
          (rawEntrata is int ? rawEntrata : int.tryParse('$rawEntrata') ?? 0) ==
          1,
      periodicita: (map['periodicita'] ?? 'Una tantum') as String,
      dataScadenza: DateTime.tryParse('$rawData') ?? DateTime.now(),
      svegliaAnticipoAttiva:
          (rawAnticipoAttiva is int
              ? rawAnticipoAttiva
              : int.tryParse('$rawAnticipoAttiva') ?? 0) ==
          1,
      minutiAnticipoSveglia: rawMinutiAnticipo is int
          ? rawMinutiAnticipo
          : (int.tryParse('$rawMinutiAnticipo') ?? 1440),
      svegliaAttiva:
          (rawSvegliaAttiva is int
              ? rawSvegliaAttiva
              : int.tryParse('$rawSvegliaAttiva') ?? 0) ==
          1,
      oraSveglia: '$rawOraSveglia',
      eseguita:
          ((map['eseguita'] ?? 0) is int
              ? (map['eseguita'] ?? 0) as int
              : int.tryParse('${map['eseguita']}') ?? 0) ==
          1,
      attiva:
          ((map['attiva'] ?? 1) is int
              ? (map['attiva'] ?? 1) as int
              : int.tryParse('${map['attiva']}') ?? 1) ==
          1,
      serieId: rawSerieId as String?,
      synced:
          ((map['synced'] ?? 0) is int
              ? (map['synced'] ?? 0) as int
              : int.tryParse('${map['synced']}') ?? 0) ==
          1,
      imagePath: rawImagePath as String?,
      allegatoPath: rawAllegatoPath as String?,
      note: rawNote as String?,
      mapsLocation: (map['maps_location'] ?? map['mapsLocation'])?.toString(),
      deletedAt: map['deleted_at'] == null
          ? null
          : DateTime.tryParse("${map['deleted_at']}") ??
                DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
    );
  }

  Map<String, dynamic> toJson() => toMap();
  factory Scadenza.fromJson(Map<String, dynamic> json) =>
      Scadenza.fromMap(json);
  Map<String, dynamic> toDbMap() => toMap();
  factory Scadenza.fromDbMap(Map<String, dynamic> map) => Scadenza.fromMap(map);
}
