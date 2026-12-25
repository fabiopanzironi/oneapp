import 'package:shared_preferences/shared_preferences.dart';
import '../../models/attivita_form_options.dart';

/// One preference holds both values so subsequent forms see a consistent pair.
class AdvanceNotificationSettings {
  static const _key = 'ainapp_default_advance_v1';
  final bool enabled;
  final int minutes;
  const AdvanceNotificationSettings(this.enabled, this.minutes);
  static const defaults = AdvanceNotificationSettings(true, 1440);

  static int normalizeMinutes(int minutes) =>
      anticipoOptions.any((o) => o.minuti == minutes) ? minutes : 1440;

  static Future<AdvanceNotificationSettings> load() async {
    final prefs = await SharedPreferences.getInstance();
    final parts = prefs.getString(_key)?.split(':');
    if (parts == null || parts.length != 2) return defaults;
    return AdvanceNotificationSettings(
      parts[0] != '0',
      normalizeMinutes(int.tryParse(parts[1]) ?? 1440),
    );
  }

  Future<void> save() async {
    final prefs = await SharedPreferences.getInstance();
    final ok = await prefs.setString(
      _key, '${enabled ? 1 : 0}:${normalizeMinutes(minutes)}',
    );
    if (!ok) throw StateError('Impossibile salvare la preferenza di notifica.');
  }
}
