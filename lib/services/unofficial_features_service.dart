import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class UnofficialFeaturesService {
  UnofficialFeaturesService._();
  static final UnofficialFeaturesService instance = UnofficialFeaturesService._();

  static const String _prefKey = 'oneapp_unofficial_features_enabled_v1';
  static const int requiredTapCount = 10;

  final ValueNotifier<bool> enabledNotifier = ValueNotifier<bool>(false);
  bool _loaded = false;

  bool get isEnabled => enabledNotifier.value;

  Future<bool> load() async {
    if (_loaded) return enabledNotifier.value;
    try {
      final prefs = await SharedPreferences.getInstance();
      final val = prefs.getBool(_prefKey) ?? false;
      enabledNotifier.value = val;
      _loaded = true;
      return val;
    } catch (_) {
      enabledNotifier.value = false;
      _loaded = true;
      return false;
    }
  }

  Future<void> setEnabled(bool value) async {
    enabledNotifier.value = value;
    _loaded = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_prefKey, value);
    } catch (_) {}
  }
}
