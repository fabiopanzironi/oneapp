/// Percentage relative to the original Ainapp speaking rate.
class VoiceSpeechSpeed {
  static const int minPercent = 75;
  static const int maxPercent = 150;
  static const int defaultPercent = 100;
  static const int stepPercent = 5;

  static int normalize(int? value) {
    final bounded = (value ?? defaultPercent).clamp(minPercent, maxPercent);
    return minPercent +
        ((bounded - minPercent) / stepPercent).round() * stepPercent;
  }
}
