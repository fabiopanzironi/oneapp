import '../lib/services/voice/voice_speech_speed.dart';

void check(bool value, String label) {
  if (!value) throw StateError(label);
  print('OK $label');
}

void main() {
  check(VoiceSpeechSpeed.normalize(null) == 100, 'default existing speed');
  check(VoiceSpeechSpeed.normalize(100) == 100, 'normal');
  check(VoiceSpeechSpeed.normalize(75) == 75, 'slowest');
  check(VoiceSpeechSpeed.normalize(150) == 150, 'fastest');
  check(VoiceSpeechSpeed.normalize(10) == 75, 'clamp lower');
  check(VoiceSpeechSpeed.normalize(999) == 150, 'clamp upper');
  check(VoiceSpeechSpeed.normalize(118) == 120, 'snap to nearest five');
  check(VoiceSpeechSpeed.normalize(112) == 110, 'snap down');
  for (var speed = 75; speed <= 150; speed += 5) {
    check(VoiceSpeechSpeed.normalize(speed) == speed, 'slider setting $speed');
  }
}
