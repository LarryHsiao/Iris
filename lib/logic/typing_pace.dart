/// Rolling typing speed built from keystroke counts.
/// Holds timestamps and counts only; it never sees which key was pressed.
class TypingPace {
  TypingPace({this._best = 0});

  static const window = Duration(seconds: 5);
  static const idleAfter = Duration(seconds: 2);
  static const _keystrokesPerWord = 5;
  static const _secondsPerMinute = 60;

  final List<({DateTime at, int count})> _strokes = [];
  double _best;
  DateTime? _runStartedAt;
  DateTime? _lastKeyAt;

  /// Highest speed reached after a whole window of unbroken typing.
  double get best => _best;

  void record(int keystrokes, DateTime at) {
    if (keystrokes <= 0) return;
    if (_isIdle(at)) _runStartedAt = at;
    _lastKeyAt = at;
    _strokes.removeWhere((stroke) => at.difference(stroke.at) >= window);
    _strokes.add((at: at, count: keystrokes));
    final speed = wordsPerMinute(at);
    if (_isSustained(at) && speed != null && speed > _best) _best = speed;
  }

  /// Words per minute over the last window, or null while idle.
  double? wordsPerMinute(DateTime at) {
    if (_isIdle(at)) return null;
    final keys = _strokes
        .where((stroke) => at.difference(stroke.at) < window)
        .fold(0, (sum, stroke) => sum + stroke.count);
    return keys / _keystrokesPerWord * (_secondsPerMinute / window.inSeconds);
  }

  bool _isIdle(DateTime at) {
    final last = _lastKeyAt;
    return last == null || at.difference(last) >= idleAfter;
  }

  /// True once the current unbroken run has filled a whole window.
  bool _isSustained(DateTime at) {
    final started = _runStartedAt;
    return started != null && at.difference(started) >= window;
  }
}
