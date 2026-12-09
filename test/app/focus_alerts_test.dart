import 'package:flutter_test/flutter_test.dart';
import 'package:iris/app/focus_alerts.dart';
import 'package:iris/logic/focus_timer.dart';
import 'package:iris/model/settings.dart';
import 'package:iris/platform/host.dart';

class _Host implements Host {
  final asked = <String>[];

  @override
  void allowNotifications() => asked.add('allow');

  @override
  void notify(String title, String body) => asked.add('$title / $body');

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late _Host host;
  late Settings settings;
  late DateTime now;
  late FocusTimer timer;

  setUp(() {
    host = _Host();
    settings = Settings()..focusSoundEnabled = false;
    now = DateTime(2026);
    timer = FocusTimer(clock: () => now);
    FocusAlerts(host, () => settings).watch(timer);
  });

  void finishPhase() {
    now = now.add(const Duration(hours: 1));
    timer.tick();
  }

  test('starting a phase asks for permission once', () {
    const expected = ['allow'];
    timer
      ..toggle()
      ..toggle()
      ..toggle()
      ..tick();
    expect(host.asked, expected);
  });

  test('the end of each phase is announced', () {
    const expected = [
      'allow',
      'Focus done / Time for a break.',
      'Break over / Back to work.',
    ];
    timer.toggle();
    finishPhase();
    timer.toggle();
    finishPhase();
    expect(host.asked, expected);
  });

  test('with notifications off nothing is asked or announced', () {
    const expected = <String>[];
    settings.focusNotifications = false;
    timer.toggle();
    finishPhase();
    expect(host.asked, expected);
  });

  test('switching notifications on mid-phase asks then', () {
    const expected = ['allow'];
    settings.focusNotifications = false;
    timer.toggle();
    settings.focusNotifications = true;
    timer.tick();
    expect(host.asked, expected);
  });

  test('changing durations while nothing runs asks nothing', () {
    const expected = <String>[];
    timer.applyDurations(
      const Duration(minutes: 1),
      const Duration(minutes: 1),
    );
    expect(host.asked, expected);
  });
}
