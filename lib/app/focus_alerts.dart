import 'dart:async';

import 'package:nativeapi/nativeapi.dart' show NotificationManager;

import '../logic/focus_timer.dart';
import '../model/settings.dart';
import '../platform/host.dart';

/// The notification and sound at the end of a focus or break phase.
class FocusAlerts {
  FocusAlerts(this.host, this.settings);

  final Host host;
  Settings Function() settings;
  bool _ready = false;

  void announce(FocusPhase finished) {
    final current = settings();
    if (current.focusNotifications) _notify(finished);
    if (current.focusSoundEnabled) unawaited(_ring(current));
  }

  void _notify(FocusPhase finished) {
    final notifications = NotificationManager.instance;
    _ready = _ready || notifications.initialize();
    if (!_ready) return;
    final focus = finished == FocusPhase.focus;
    notifications.show(
      focus ? 'Focus done' : 'Break over',
      focus ? 'Time for a break.' : 'Back to work.',
      'focus-phase',
      '',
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
