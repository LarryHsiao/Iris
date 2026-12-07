/// When the spectrum is worth drawing, after SpectrumView.swift: full while
/// sound arrived in the last ten seconds, then a one-second fade.
abstract final class SpectrumActivity {
  static const idleThreshold = Duration(seconds: 10);
  static const fade = Duration(seconds: 1);

  /// Whether anything is still drawn at [now].
  static bool isActive(DateTime? lastActive, DateTime now) =>
      lastActive != null && now.difference(lastActive) <= idleThreshold + fade;

  /// 1 while active, falling to 0 across the fade.
  static double opacity(DateTime? lastActive, DateTime now) {
    if (lastActive == null) return 0;
    final idle = now.difference(lastActive);
    if (idle <= idleThreshold) return 1;
    final extra = idle - idleThreshold;
    return (1 - extra.inMilliseconds / fade.inMilliseconds).clamp(0, 1);
  }
}
