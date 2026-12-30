import 'dart:convert';

enum MeasurementKind {
  weight('Peso corporeo', 'kg'),
  pressure('Pressione arteriosa', 'mmHg'),
  heartRate('Frequenza cardiaca', 'bpm'),
  body('Misure corporee', 'cm'),
  temperature('Temperatura', '°C'),
  custom('Personalizzate', '');

  const MeasurementKind(this.label, this.unit);
  final String label, unit;
  bool get named => this == body || this == custom;
  bool get dual => this == pressure;
}

class Measurement {
  final int? id;
  final MeasurementKind kind;
  final String name, unit, notes;
  final double value;
  final double? secondValue;
  final DateTime recordedAt;
  final List<String> attachments;

  const Measurement({
    this.id, required this.kind, required this.name, required this.unit,
    required this.value, this.secondValue, required this.recordedAt,
    this.notes = '', this.attachments = const [],
  });

  String get seriesKey => jsonEncode([kind.name, name.trim().toLowerCase(), unit.trim().toLowerCase()]);
  String get displayValue => '${formatNumber(value)}${secondValue == null ? '' : '/${formatNumber(secondValue!)}'} $unit'.trim();

  static String formatNumber(double n) =>
      n.toString().replaceFirst(RegExp(r'\.0$'), '').replaceAll('.', ',');

  static double? parseValue(String raw, {bool positive = true}) {
    final n = double.tryParse(raw.trim().replaceAll(',', '.'));
    return n == null || !n.isFinite || n.abs() > 1e12 || (positive && n <= 0) ? null : n;
  }

  Map<String, Object?> toMap() => {
    if (id != null) 'id': id,
    'kind': kind.name, 'name': name, 'unit': unit,
    'value': value, 'second_value': secondValue,
    'recorded_at': recordedAt.toIso8601String(), 'notes': notes,
    'attachments': jsonEncode(attachments.take(3).toList()),
  };

  factory Measurement.fromMap(Map<String, Object?> row) {
    final kind = MeasurementKind.values.byName(row['kind'] as String);
    final rawAttachments = jsonDecode((row['attachments'] as String?) ?? '[]');
    return Measurement(
      id: row['id'] as int?,
      kind: kind, name: row['name'] as String, unit: row['unit'] as String,
      value: (row['value'] as num).toDouble(),
      secondValue: (row['second_value'] as num?)?.toDouble(),
      recordedAt: DateTime.parse(row['recorded_at'] as String),
      notes: row['notes'] as String? ?? '',
      attachments: (rawAttachments as List).whereType<String>().take(3).toList(),
    );
  }
}
