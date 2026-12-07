import 'package:flutter/foundation.dart';

enum FocusPhase { idle, focus, rest }

enum _Mode { idle, running, paused }

/// Focus/rest countdown. The host drives it by calling [tick] about once a
/// second; sounds and notifications belong to whoever sets [onPhaseEnd].
class FocusTimer extends ChangeNotifier {
  FocusTimer({DateTime Function()? clock}) : _clock = clock ?? DateTime.now;

  static const defaultFocus = Duration(minutes: 25);
  static const defaultRest = Duration(minutes: 5);

  final DateTime Function() _clock;

  Duration _focus = defaultFocus;
  Duration _rest = defaultRest;
  Duration _remaining = defaultFocus;
  FocusPhase _armed = FocusPhase.focus;
  _Mode _mode = _Mode.idle;
  DateTime? _endsAt;

  bool pauseBetweenPhases = true;
  void Function(FocusPhase finished)? onPhaseEnd;

  /// [FocusPhase.idle] while nothing is started; see [armedPhase] for what
  /// would start.
  FocusPhase get phase => _mode == _Mode.idle ? FocusPhase.idle : _armed;

  /// The running or paused phase, or the one [toggle] will start. Never idle.
  FocusPhase get armedPhase => _armed;

  bool get isRunning => _mode == _Mode.running;
  bool get isPaused => _mode == _Mode.paused;
  Duration get remaining => _remaining;

  double get progress {
    final total = _phaseDuration;
    if (total <= Duration.zero || _mode == _Mode.idle) return 0;
    final done = 1 - _remaining.inMicroseconds / total.inMicroseconds;
    return done.clamp(0.0, 1.0);
  }

  /// `m:ss`, rounded up so the last second still reads `0:01`.
  String get formattedRemaining {
    final total = _ceilDivide(_remaining, const Duration(seconds: 1));
    final seconds = (total % 60).toString().padLeft(2, '0');
    return '${total ~/ 60}:$seconds';
  }

  int get displayMinutes {
    final span = _mode == _Mode.idle ? _phaseDuration : _remaining;
    return _ceilDivide(span, const Duration(minutes: 1));
  }

  void toggle() {
    switch (_mode) {
      case _Mode.idle:
        _remaining = _phaseDuration;
        _run();
      case _Mode.running:
        _pause();
      case _Mode.paused:
        _run();
    }
    notifyListeners();
  }

  void reset() {
    _armed = FocusPhase.focus;
    _mode = _Mode.idle;
    _remaining = _focus;
    _endsAt = null;
    notifyListeners();
  }

  void skipPhase() {
    _advance();
    _remaining = _phaseDuration;
    _endsAt = isRunning ? _clock().add(_remaining) : null;
    notifyListeners();
  }

  void applyDurations(Duration focus, Duration rest) {
    _focus = focus;
    _rest = rest;
    if (_mode == _Mode.idle) _remaining = _phaseDuration;
    notifyListeners();
  }

  void tick() {
    if (!isRunning) return;
    _remaining = _untilEnd();
    if (_remaining <= Duration.zero) _complete();
    notifyListeners();
  }

  Duration get _phaseDuration => _armed == FocusPhase.focus ? _focus : _rest;

  void _run() {
    _endsAt = _clock().add(_remaining);
    _mode = _Mode.running;
  }

  void _pause() {
    _remaining = _untilEnd();
    _mode = _Mode.paused;
    _endsAt = null;
  }

  Duration _untilEnd() {
    final left = _endsAt?.difference(_clock()) ?? Duration.zero;
    return left.isNegative ? Duration.zero : left;
  }

  void _advance() {
    _armed = _armed == FocusPhase.focus ? FocusPhase.rest : FocusPhase.focus;
  }

  void _complete() {
    final finished = _armed;
    _advance();
    _remaining = _phaseDuration;
    if (pauseBetweenPhases) {
      _mode = _Mode.idle;
      _endsAt = null;
    } else {
      _endsAt = _clock().add(_remaining);
    }
    onPhaseEnd?.call(finished);
  }

  static int _ceilDivide(Duration span, Duration unit) {
    if (span <= Duration.zero) return 0;
    return (span.inMicroseconds / unit.inMicroseconds).ceil();
  }
}
