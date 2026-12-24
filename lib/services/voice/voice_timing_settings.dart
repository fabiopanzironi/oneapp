/// User-selected listening intervals, in whole seconds. A new listening
/// session takes a snapshot so settings cannot change mid-recording.
class VoiceTimingSettings {
  static const int minInitial = 2;
  static const int maxInitial = 15;
  static const int minPause = 1;
  static const int maxPause = 10;
  static const defaults = VoiceTimingSettings._(5, 2, 5);

  final int initialSeconds;
  final int guidedPauseSeconds;
  final int freePauseSeconds;

  const VoiceTimingSettings._(
    this.initialSeconds,
    this.guidedPauseSeconds,
    this.freePauseSeconds,
  );

  factory VoiceTimingSettings({
    int? initialSeconds,
    int? guidedPauseSeconds,
    int? freePauseSeconds,
  }) => VoiceTimingSettings._(
    (initialSeconds ?? defaults.initialSeconds).clamp(minInitial, maxInitial),
    (guidedPauseSeconds ?? defaults.guidedPauseSeconds).clamp(
      minPause,
      maxPause,
    ),
    (freePauseSeconds ?? defaults.freePauseSeconds).clamp(minPause, maxPause),
  );

  factory VoiceTimingSettings.fromStored(Object? value) {
    final parts = value is String ? value.split(',') : const <String>[];
    if (parts.length != 3) return defaults;
    return VoiceTimingSettings(
      initialSeconds: int.tryParse(parts[0]),
      guidedPauseSeconds: int.tryParse(parts[1]),
      freePauseSeconds: int.tryParse(parts[2]),
    );
  }

  String get stored => '$initialSeconds,$guidedPauseSeconds,$freePauseSeconds';

  VoiceTimingSettings copyWith({
    int? initialSeconds,
    int? guidedPauseSeconds,
    int? freePauseSeconds,
  }) => VoiceTimingSettings(
    initialSeconds: initialSeconds ?? this.initialSeconds,
    guidedPauseSeconds: guidedPauseSeconds ?? this.guidedPauseSeconds,
    freePauseSeconds: freePauseSeconds ?? this.freePauseSeconds,
  );

  /// Confirmation yes/no uses the guided-response pause in both modes.
  Map<String, int> channelArguments({required bool guided}) => {
    'initialSilenceMs': initialSeconds * 1000,
    'trailingSilenceMs':
        (guided ? guidedPauseSeconds : freePauseSeconds) * 1000,
  };

  static String secondsText(int seconds) =>
      seconds == 1 ? '1 secondo' : '$seconds secondi';
}
