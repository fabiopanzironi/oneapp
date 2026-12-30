import 'package:shared_preferences/shared_preferences.dart';

enum ActivityFormField {
  notifications,
  amount,
  notes,
  attachments,
  maps,
}

/// Una sola preferenza locale per entrambi i moduli attività.
class ActivityFieldOrderSettings {
  static const preferenceKey = 'ainapp_activity_field_order_v1';
  static const defaultOrder = ActivityFormField.values;
  static Future<void>? _pendingWrite;

  /// Ignora valori sconosciuti, duplicati e campi ora fissi (image/category).
  /// I nuovi campi vengono aggiunti
  /// alla fine senza cambiare l'ordine scelto dall'utente.
  static List<ActivityFormField> normalize(Iterable<String>? names) {
    final byName = {for (final field in defaultOrder) field.name: field};
    final result = <ActivityFormField>[];
    for (final name in names ?? const <String>[]) {
      final field = byName[name];
      if (field != null && !result.contains(field)) result.add(field);
    }
    for (final field in defaultOrder) {
      if (!result.contains(field)) result.add(field);
    }
    return result;
  }

  /// Applica gli indici restituiti da ReorderableListView.onReorder.
  static List<ActivityFormField> move(
    List<ActivityFormField> order,
    int oldIndex,
    int newIndex,
  ) {
    final result = List<ActivityFormField>.of(order);
    if (newIndex > oldIndex) newIndex--;
    final field = result.removeAt(oldIndex);
    result.insert(newIndex, field);
    return result;
  }

  static Future<List<ActivityFormField>> load() async {
    final pending = _pendingWrite;
    if (pending != null) await pending;
    final prefs = await SharedPreferences.getInstance();
    return normalize(prefs.getStringList(preferenceKey));
  }

  static Future<void> save(List<ActivityFormField> order) {
    final names = normalize(order.map((field) => field.name))
        .map((field) => field.name)
        .toList();
    // Serializza i salvataggi: l'ultimo trascinamento ha sempre precedenza.
    final previous = _pendingWrite ?? Future<void>.value();
    final write = previous.then((_) async {
      final prefs = await SharedPreferences.getInstance();
      if (!await prefs.setStringList(preferenceKey, names)) {
        throw StateError('Impossibile salvare l’ordine dei campi.');
      }
    });
    late final Future<void> tail;
    void clear() {
      if (identical(_pendingWrite, tail)) _pendingWrite = null;
    }

    tail = write.then<void>((_) => clear(),
        onError: (Object _, StackTrace __) => clear());
    _pendingWrite = tail;
    return write;
  }
}
