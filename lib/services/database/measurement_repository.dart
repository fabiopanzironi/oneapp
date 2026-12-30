import '../../models/measurement.dart';
import 'database_helper.dart';

class MeasurementRepository {
  MeasurementRepository._();
  static final instance = MeasurementRepository._();

  Future<List<Measurement>> all({MeasurementKind? kind}) async {
    final db = await DatabaseHelper.instance.database;
    final rows = await db.query('measurements',
      where: kind == null ? null : 'kind = ?',
      whereArgs: kind == null ? null : [kind.name],
      orderBy: 'recorded_at DESC, id DESC',
    );
    return rows.map(Measurement.fromMap).toList();
  }

  Future<void> save(Measurement item) async {
    if (!item.value.isFinite || item.value.abs() > 1e12 ||
        (item.kind != MeasurementKind.custom && item.value <= 0) ||
        (item.kind.dual && (item.secondValue == null || !item.secondValue!.isFinite || item.secondValue!.abs() > 1e12 || item.secondValue! <= 0)) ||
        item.name.trim().isEmpty || item.unit.trim().isEmpty || item.attachments.length > 3) {
      throw ArgumentError('Misurazione non valida');
    }
    final db = await DatabaseHelper.instance.database;
    final values = item.toMap()..remove('id');
    if (item.id == null) {
      await db.insert('measurements', values);
    } else {
      final count = await db.update('measurements', values, where: 'id = ?', whereArgs: [item.id]);
      if (count != 1) throw StateError('Misurazione non trovata');
    }
    DatabaseHelper.instance.dbChangeNotifier.value++;
  }

  Future<void> delete(int id) async {
    final db = await DatabaseHelper.instance.database;
    await db.delete('measurements', where: 'id = ?', whereArgs: [id]);
    DatabaseHelper.instance.dbChangeNotifier.value++;
  }
}
