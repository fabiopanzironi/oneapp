import '../lib/services/voice/voice_timing_settings.dart';

void check(bool valid, String label) {
  if (!valid) throw StateError(label);
  print('OK $label');
}

void main() {
  const d = VoiceTimingSettings.defaults;
  check(
    d.initialSeconds == 5 &&
        d.guidedPauseSeconds == 2 &&
        d.freePauseSeconds == 5,
    'original defaults',
  );
  check(
    VoiceTimingSettings.fromStored(null).stored == '5,2,5',
    'existing installation defaults',
  );
  check(
    VoiceTimingSettings.fromStored('invalid').stored == d.stored,
    'invalid stored value',
  );
  final custom = VoiceTimingSettings(
    initialSeconds: 8,
    guidedPauseSeconds: 3,
    freePauseSeconds: 7,
  );
  check(custom.stored == '8,3,7', 'storage format');
  check(
    VoiceTimingSettings.fromStored(custom.stored).stored == custom.stored,
    'storage roundtrip',
  );
  check(
    custom.channelArguments(guided: true)['initialSilenceMs'] == 8000,
    'guided initial interval',
  );
  check(
    custom.channelArguments(guided: true)['trailingSilenceMs'] == 3000,
    'guided trailing interval',
  );
  check(
    custom.channelArguments(guided: false)['initialSilenceMs'] == 8000,
    'free initial interval',
  );
  check(
    custom.channelArguments(guided: false)['trailingSilenceMs'] == 7000,
    'free trailing interval',
  );
  check(
    custom.copyWith(guidedPauseSeconds: 1).stored == '8,1,7',
    'independent guided interval',
  );
  check(
    custom.copyWith(freePauseSeconds: 4).stored == '8,3,4',
    'independent free interval',
  );
  check(
    custom.copyWith(initialSeconds: 15).stored == '15,3,7',
    'independent initial interval',
  );
  check(
    VoiceTimingSettings(
          initialSeconds: -1,
          guidedPauseSeconds: 0,
          freePauseSeconds: 999,
        ).stored ==
        '2,1,10',
    'clamp lower and upper',
  );
  check(
    VoiceTimingSettings.fromStored('999,bad,0').stored == '15,2,1',
    'invalid persisted components',
  );
  check(VoiceTimingSettings.secondsText(1) == '1 secondo', 'singular');
  check(VoiceTimingSettings.secondsText(3) == '3 secondi', 'plural');
  for (
    var n = VoiceTimingSettings.minPause;
    n <= VoiceTimingSettings.maxPause;
    n++
  ) {
    final t = d.copyWith(guidedPauseSeconds: n, freePauseSeconds: n);
    check(
      t.channelArguments(guided: true)['trailingSilenceMs'] == n * 1000 &&
          t.channelArguments(guided: false)['trailingSilenceMs'] == n * 1000,
      'pause slider $n',
    );
  }
}
