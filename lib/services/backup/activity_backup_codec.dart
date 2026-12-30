import 'dart:convert';

import '../../models/scadenza.dart';

/// Validates the complete activity backup before a destructive restore is allowed.
/// Supports Ainapp backups and the historical JSON list/record aliases.
class ActivityBackupCodec {
  const ActivityBackupCodec._();
  static const _listKeys = ['scadenze', 'items', 'records', 'data', 'rows'];

  static List<Scadenza> decode(String source, {bool allowEmpty = false}) {
    final decoded = jsonDecode(source);
    List<dynamic>? rows;
    if (decoded is List) {
      rows = decoded;
    } else if (decoded is Map) {
      for (final key in _listKeys) {
        final value = decoded[key];
        if (value is List) {
          rows = value;
          break;
        }
      }
      if (decoded['backupAt'] != null &&
          decoded['count'] is int &&
          rows != null &&
          decoded['count'] != rows.length) {
        throw const FormatException(
          'Il numero di attività del backup non corrisponde al contenuto.',
        );
      }
    }
    if (rows == null || (rows.isEmpty && !allowEmpty)) {
      throw const FormatException(
        'Nessuna attività valida nel file di backup.',
      );
    }
    final result = <Scadenza>[];
    for (var i = 0; i < rows.length; i++) {
      final row = rows[i];
      if (row is! Map) throw FormatException('Attività ${i + 1} non valida.');
      try {
        result.add(_decodeRow(Map<String, dynamic>.from(row)));
      } catch (_) {
        throw FormatException(
          'Attività ${i + 1} non valida: controlla il file di backup.',
        );
      }
    }
    return result;
  }

  static Scadenza _decodeRow(Map<String, dynamic> raw) {
    Object? get(List<String> aliases) {
      for (final key in aliases) {
        if (raw[key] != null) return raw[key];
      }
      return null;
    }

    String? string(List<String> aliases) {
      final value = get(aliases);
      if (value == null) return null;
      if (value is! String)
        throw const FormatException('Campo testuale non valido.');
      return value;
    }

    final title = string(['titolo', 'title', 'nome', 'descrizione'])?.trim();
    if (title == null || title.isEmpty)
      throw const FormatException('Titolo mancante.');
    final date = _date(
      get([
        'data_scadenza',
        'dataScadenza',
        'scadenza',
        'data',
        'dueDate',
        'date',
      ]),
    );
    if (date == null) throw const FormatException('Data non valida.');
    final deleted = get(['deleted_at', 'deletedAt']);
    final deletedAt = deleted == null ? null : _date(deleted);
    if (deleted != null && deletedAt == null)
      throw const FormatException('Data eliminazione non valida.');
    final category = string(['categoria', 'category'])?.trim();
    final rawAmount = get(['importo', 'amount', 'valore']);
    final amount = rawAmount == null
        ? null
        : rawAmount is num
        ? rawAmount.toDouble()
        : double.tryParse(
            rawAmount
                .toString()
                .replaceAll('€', '')
                .replaceAll(' ', '')
                .replaceAll(',', '.'),
          );
    if (rawAmount != null && (amount == null || !amount.isFinite))
      throw const FormatException('Importo non valido.');
    final time =
        string(['ora_sveglia', 'oraSveglia', 'ora'])?.trim() ?? '09:00';
    final match = RegExp(r'^(\d{1,2}):(\d{2})$').firstMatch(time);
    if (match == null || int.parse(match[1]!) > 23 || int.parse(match[2]!) > 59)
      throw const FormatException('Orario non valido.');
    final normalizedTime = '${match[1]!.padLeft(2, '0')}:${match[2]}';
    final advanceMinutes = _integer(
      get(['minuti_anticipo_sveglia', 'minutiAnticipoSveglia']),
      1440,
    );
    final rawOrder = get(['dashboard_order', 'dashboardOrder']);
    final order = rawOrder == null ? null : _integer(rawOrder, 0);
    if (advanceMinutes < 0 || (order != null && order < 0))
      throw const FormatException('Valore numerico non valido.');
    return Scadenza(
      titolo: title,
      categoria: category == null || category.isEmpty ? 'Generale' : category,
      categoriaIconaPath: string([
        'categoria_icona_path',
        'categoriaIconaPath',
      ]),
      importo: amount,
      riferimento: string(['riferimento']),
      importoPagato: amount == null
          ? null
          : _paymentAmount(get(['importo_pagato'])),
      dataPagamento: amount == null ? null : _date(get(['data_pagamento'])),
      isEntrata: _bool(get(['is_entrata', 'isEntrata', 'entrata']), false),
      periodicita:
          string(['periodicita', 'ricorrenza', 'frequenza']) ?? 'Una tantum',
      dataScadenza: date,
      svegliaAnticipoAttiva: _bool(
        get(['sveglia_anticipo_attiva', 'svegliaAnticipoAttiva']),
        false,
      ),
      minutiAnticipoSveglia: advanceMinutes,
      svegliaAttiva: _bool(get(['sveglia_attiva', 'svegliaAttiva']), false),
      oraSveglia: normalizedTime,
      eseguita: _bool(get(['eseguita', 'completata', 'done']), false),
      attiva: _bool(get(['attiva', 'attivo', 'active']), true),
      serieId: string(['serie_id', 'serieId']),
      synced: false,
      imagePath: string([
        'image_path',
        'imagePath',
        'icona',
        'icon',
        'immagine',
      ]),
      allegatoPath: string(['allegato_path', 'allegatoPath']),
      note: string(['note']),
      mapsLocation: string(['maps_location', 'mapsLocation']),
      deletedAt: deletedAt,
      dashboardOrder: order,
    );
  }

  static double? _paymentAmount(Object? value) {
    if (value == null) return null;
    final n = double.tryParse(value.toString());
    if (n == null || !n.isFinite || n < 0)
      throw const FormatException('Pagamento non valido.');
    return n;
  }

  static int _integer(Object? value, int fallback) {
    if (value == null) return fallback;
    if (value is int) return value;
    final parsed = int.tryParse(value.toString());
    if (parsed == null)
      throw const FormatException('Numero intero non valido.');
    return parsed;
  }

  static bool _bool(Object? value, bool fallback) {
    if (value == null) return fallback;
    if (value is bool) return value;
    if (value is num) return value != 0;
    final text = value.toString().trim().toLowerCase();
    if (['true', '1', 'si', 'sì'].contains(text)) return true;
    if (['false', '0', 'no'].contains(text)) return false;
    throw const FormatException('Valore booleano non valido.');
  }

  static DateTime? _date(Object? value) {
    if (value is DateTime) return value;
    if (value == null) return null;
    final text = value.toString().trim();
    final slash = RegExp(r'^(\d{1,2})/(\d{1,2})/(\d{4})$').firstMatch(text);
    if (slash != null) {
      final day = int.parse(slash[1]!);
      final month = int.parse(slash[2]!);
      final year = int.parse(slash[3]!);
      final date = DateTime(year, month, day);
      return date.day == day && date.month == month && date.year == year
          ? date
          : null;
    }
    // Legacy timestamps: seconds or milliseconds since UNIX epoch.
    if (RegExp(r'^-?\d{10,13}$').hasMatch(text)) {
      final epoch = int.tryParse(text);
      if (epoch == null) return null;
      return DateTime.fromMillisecondsSinceEpoch(
        text.replaceFirst('-', '').length <= 10 ? epoch * 1000 : epoch,
      );
    }
    final parsed = DateTime.tryParse(text);
    if (parsed == null) return null;
    final iso = RegExp(r'^(\d{4})-?(\d{2})-?(\d{2})').firstMatch(text);
    if (iso != null) {
      final year = int.parse(iso[1]!);
      final month = int.parse(iso[2]!);
      final day = int.parse(iso[3]!);
      final date = DateTime(year, month, day);
      if (date.year != year || date.month != month || date.day != day)
        return null;
    }
    return parsed;
  }
}
