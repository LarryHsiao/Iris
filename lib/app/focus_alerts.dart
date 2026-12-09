import 'dart:async';

import '../logic/focus_timer.dart';
import '../model/settings.dart';
import '../platform/host.dart';

/// The notification and sound at the end of a focus or break phase.
class FocusAlerts {
  FocusAlerts(this.host, this.settings);

  final Host host;
  Settings Function() settings;
  bool _asked = false;

  /// Asks for notification permission when a phase first runs, and announces
  /// each phase's end.
  void watch(FocusTimer timer) {
    timer.onPhaseEnd = _announce;
    timer.addListener(() {
      if (timer.isRunning) _askPermission();
    });
  }

  void _askPermission() {
    if (_asked || !settings().focusNotifications) return;
    _asked = true;
    host.allowNotifications();
  }

  void _announce(FocusPhase finished) {
    final current = settings();
    if (current.focusNotifications) _notify(finished);
    if (current.focusSoundEnabled) unawaited(_ring(current));
  }

  void _notify(FocusPhase finished) {
    final focus = finished == FocusPhase.focus;
    host.notify(
      focus ? 'Focus done' : 'Break over',
      focus ? 'Time for a break.' : 'Back to work.',
    );
  }

  Future<void> _ring(Settings current) async {
    final gap = Duration(
      milliseconds: (current.focusSoundRepeatInterval * 1000).round(),
    );
    for (var i = 0; i < current.focusSoundRepeatCount; i++) {
      if (i > 0) await Future<void>.delayed(gap);
      host.playAlert();
    }
  }
}
