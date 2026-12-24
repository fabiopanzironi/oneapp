import 'package:shared_preferences/shared_preferences.dart';

enum VoiceInputMode { guided, free }

/// Shared by Settings and the new-activity microphone. Existing installations
/// keep the guided wizard until the user expressly selects free dictation.
class VoiceInputSettings {
  static const _key = 'ainapp_voice_input_mode_v1';

  static Future<VoiceInputMode> getMode() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_key) == 'free'
        ? VoiceInputMode.free
        : VoiceInputMode.guided;
  }

  static Future<void> setMode(VoiceInputMode mode) async {
    final prefs = await SharedPreferences.getInstance();
    if (!await prefs.setString(_key, mode.name)) {
      throw StateError('Impossibile salvare la modalità vocale.');
    }
  }
}
