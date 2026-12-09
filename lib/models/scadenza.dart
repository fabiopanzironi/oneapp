class Scadenza {
  final int? id;
  final String titolo;
  final String categoria;
  final double? importo;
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

  Scadenza({
    this.id,
    required this.titolo,
    required this.categoria,
    this.importo,
    required this.isEntrata,
    required this.periodicita,
    required this.dataScadenza,
    this.svegliaAnticipoAttiva = false,
    this.minutiAnticipoSveglia = 1440,
    required this.svegliaAttiva,
    required this.oraSveglia,
    required this.eseguita,
    required this.attiva,
    this.serieId,
    this.synced = false,
    this.imagePath,
    this.allegatoPath,
  });

  double get importoCalcolo => importo ?? 0.0;

  String get importoFormattato =>
      importo != null ? '€${importo!.toStringAsFixed(2)}' : 'Importo non indicato';

  Scadenza copyWith({
    int? id,
    String? titolo,
    String? categoria,
    double? importo,
    bool clearImporto = false,
    bool? isEntrata,
    String? periodicita,
    DateTime? dataScadenza,
    bool? svegliaAnticipoAttiva,
    int? minutiAnticipoSveglia,
    bool? svegliaAttiva,
    String? oraSveglia,
    bool? eseguita,
    bool? attiva,
    String? serieId,
    bool? synced,
    String? imagePath,
    bool clearImage = false,
    String? allegatoPath,
    bool clearAllegato = false,
  }) {
    return Scadenza(
      id: id ?? this.id,
      titolo: titolo ?? this.titolo,
      categoria: categoria ?? this.categoria,
      importo: clearImporto ? null : (importo ?? this.importo),
      isEntrata: isEntrata ?? this.isEntrata,
      periodicita: periodicita ?? this.periodicita,
      dataScadenza: dataScadenza ?? this.dataScadenza,
      svegliaAnticipoAttiva: svegliaAnticipoAttiva ?? this.svegliaAnticipoAttiva,
      minutiAnticipoSveglia: minutiAnticipoSveglia ?? this.minutiAnticipoSveglia,
      svegliaAttiva: svegliaAttiva ?? this.svegliaAttiva,
      oraSveglia: oraSveglia ?? this.oraSveglia,
      eseguita: eseguita ?? this.eseguita,
      attiva: attiva ?? this.attiva,
      serieId: serieId ?? this.serieId,
      synced: synced ?? this.synced,
      imagePath: clearImage ? null : (imagePath ?? this.imagePath),
      allegatoPath: clearAllegato ? null : (allegatoPath ?? this.allegatoPath),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'titolo': titolo,
      'categoria': categoria,
      'importo': importo,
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
    };
  }

  factory Scadenza.fromMap(Map<String, dynamic> map) {
    return Scadenza(
      id: map['id'] as int?,
      titolo: (map['titolo'] ?? '') as String,
      categoria: (map['categoria'] ?? 'Utenze') as String,
      importo: map['importo'] != null ? (map['importo'] as num).toDouble() : null,
      isEntrata: (map['is_entrata'] ?? 0) == 1,
      periodicita: (map['periodicita'] ?? 'Una tantum') as String,
      dataScadenza: DateTime.tryParse((map['data_scadenza'] ?? '') as String) ?? DateTime.now(),
      svegliaAnticipoAttiva: (map['sveglia_anticipo_attiva'] ?? 0) == 1,
      minutiAnticipoSveglia: (map['minuti_anticipo_sveglia'] as int?) ?? 1440,
      svegliaAttiva: (map['sveglia_attiva'] ?? 0) == 1,
      oraSveglia: (map['ora_sveglia'] ?? '09:00') as String,
      eseguita: (map['eseguita'] ?? 0) == 1,
      attiva: (map['attiva'] ?? 1) == 1,
      serieId: map['serie_id'] as String?,
      synced: (map['synced'] ?? 0) == 1,
      imagePath: map['image_path'] as String?,
      allegatoPath: map['allegato_path'] as String?,
    );
  }
}
