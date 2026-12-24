import 'package:shared_preferences/shared_preferences.dart';

import 'voice_speech_speed.dart';
import 'voice_timing_settings.dart';
export 'voice_speech_speed.dart';
export 'voice_timing_settings.dart';

enum VoiceInputMode { guided, free }

/// Shared by Settings and the new-activity microphone. Existing installations
/// keep the guided wizard until the user expressly selects free dictation.
class VoiceInputSettings {
  static const _key = 'ainapp_voice_input_mode_v1';
  static const _speedKey = 'ainapp_voice_speech_speed_percent_v1';
  static const _timingKey = 'ainapp_voice_timing_v1';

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

  static Future<int> getSpeechSpeed() async {
    final prefs = await SharedPreferences.getInstance();
    final value = prefs.get(_speedKey);
    return VoiceSpeechSpeed.normalize(value is int ? value : null);
  }

  static Future<void> setSpeechSpeed(int percent) async {
    final prefs = await SharedPreferences.getInstance();
    if (!await prefs.setInt(_speedKey, VoiceSpeechSpeed.normalize(percent))) {
      throw StateError('Impossibile salvare la velocità della voce.');
    }
  }

  static Future<VoiceTimingSettings> getTiming() async {
    final prefs = await SharedPreferences.getInstance();
    return VoiceTimingSettings.fromStored(prefs.get(_timingKey));
  }

  static Future<void> setTiming(VoiceTimingSettings timing) async {
    final prefs = await SharedPreferences.getInstance();
    if (!await prefs.setString(_timingKey, timing.stored)) {
      throw StateError('Impossibile salvare i tempi di ascolto.');
    }
  }
}
