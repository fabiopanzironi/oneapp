import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ainapp/services/voice/voice_input_settings.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('default guided mode and original speed', () async {
    expect(await VoiceInputSettings.getMode(), VoiceInputMode.guided);
    expect(await VoiceInputSettings.getSpeechSpeed(), 100);
  });

  test('speed is saved independently from input mode', () async {
    await VoiceInputSettings.setMode(VoiceInputMode.free);
    await VoiceInputSettings.setSpeechSpeed(125);
    expect(await VoiceInputSettings.getSpeechSpeed(), 125);
    expect(await VoiceInputSettings.getMode(), VoiceInputMode.free);
    await VoiceInputSettings.setMode(VoiceInputMode.guided);
    expect(await VoiceInputSettings.getSpeechSpeed(), 125);
  });

  test(
    'speed is constrained and invalid old values use normal speed',
    () async {
      await VoiceInputSettings.setSpeechSpeed(1000);
      expect(await VoiceInputSettings.getSpeechSpeed(), 150);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('ainapp_voice_speech_speed_percent_v1', 'invalid');
      expect(await VoiceInputSettings.getSpeechSpeed(), 100);
    },
  );

  test(
    'listening intervals persist independently of voice speed and mode',
    () async {
      expect((await VoiceInputSettings.getTiming()).stored, '5,2,5');
      await VoiceInputSettings.setTiming(
        VoiceTimingSettings(
          initialSeconds: 8,
          guidedPauseSeconds: 3,
          freePauseSeconds: 7,
        ),
      );
      await VoiceInputSettings.setSpeechSpeed(125);
      await VoiceInputSettings.setMode(VoiceInputMode.free);
      expect((await VoiceInputSettings.getTiming()).stored, '8,3,7');
      expect(await VoiceInputSettings.getSpeechSpeed(), 125);
      expect(await VoiceInputSettings.getMode(), VoiceInputMode.free);
    },
  );
}
