import 'dart:async';

import '../logic/typing_pace.dart';
import '../model/monitor_store.dart';
import '../model/settings.dart';
import '../model/tile.dart';
import '../platform/native_bridge.dart';

/// Turns the native key-press total into words per minute. The keyboard hook
/// runs only while the typing tile is shown.
class TypingFeed {
  TypingFeed(this.store, this.bridge, {required double best, this.onBest})
    : _pace = TypingPace(best: best) {
    store.typingBest = best;
  }

  static const _interval = Duration(milliseconds: 250);

  final MonitorStore store;
  final NativeBridge bridge;
  final void Function(double best)? onBest;
  final TypingPace _pace;
  Timer? _timer;
  int _previous = 0;
  bool _polling = false;
  bool _wanted = false;

  Future<void> apply(Settings settings) async {
    if (!settings.isVisible(Tile.typing)) return stop();
    _wanted = true;
    if (_timer != null || !await bridge.startKeyCounter()) return;
    final count = await bridge.keyCount();
    // The tile may have been switched off while the hook was starting.
    if (!_wanted) return bridge.stopKeyCounter();
    _previous = count;
    _timer ??= Timer.periodic(_interval, (_) => poll(DateTime.now()));
  }

  Future<void> stop() async {
    _wanted = false;
    _timer?.cancel();
    _timer = null;
    await bridge.stopKeyCounter();
    store.update(() => store.typingWpm = null);
  }

  Future<void> poll(DateTime now) async {
    if (_polling) return;
    _polling = true;
    try {
      final count = await bridge.keyCount();
      final typed = count > _previous ? count - _previous : 0;
      _previous = count;
      _record(typed, now);
    } finally {
      _polling = false;
    }
  }

  /// Writes only on change, so four polls a second do not redraw an idle bar.
  void _record(int typed, DateTime now) {
    final before = _pace.best;
    _pace.record(typed, now);
    if (_pace.best > before) onBest?.call(_pace.best);
    final wpm = _pace.wordsPerMinute(now);
    if (wpm == store.typingWpm && _pace.best == store.typingBest) return;
    store.update(() {
      store.typingWpm = wpm;
      store.typingBest = _pace.best;
    });
  }
}
