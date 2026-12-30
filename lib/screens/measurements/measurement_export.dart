import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:intl/intl.dart';
import '../../models/measurement.dart';

class MeasurementExport {
  static String _cell(Object? value) {
    var text = value is double ? Measurement.formatNumber(value) : value?.toString() ?? '';
    // Neutralize spreadsheet formulas in user-entered notes/names.
    if (value is String && RegExp(r'^\s*[=+\-@]').hasMatch(text)) text = "'$text";
    return '"${text.replaceAll('"', '""')}"';
  }

  static String csv(List<Measurement> items) {
    final date = DateFormat('dd/MM/yyyy HH:mm');
    final rows = <List<Object?>>[
      ['Tipologia', 'Nome', 'Data e orario', 'Valore', 'Secondo valore', 'Unità', 'Note', 'Allegati'],
      for (final m in items) [
        m.kind.label, m.name, date.format(m.recordedAt),
        m.value, m.secondValue,
        m.unit, m.notes, m.attachments.length,
      ],
    ];
    return '\uFEFF${rows.map((r) => r.map(_cell).join(';')).join('\r\n')}';
  }

  static Future<void> shareCsv(List<Measurement> items) async {
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/ainapp_misurazioni_${DateTime.now().millisecondsSinceEpoch}.csv');
    await file.writeAsString(csv(items), flush: true);
    await Share.shareXFiles([XFile(file.path, mimeType: 'text/csv')], subject: 'Misurazioni Ainapp');
  }
}
