import 'package:flutter_test/flutter_test.dart';
import 'package:iris/logic/focus_timer.dart';

void main() {
  late DateTime now;
  late FocusTimer timer;
  late List<FocusPhase> finished;

  setUp(() {
    now = DateTime(2026, 1, 1, 9);
    finished = [];
    timer = FocusTimer(clock: () => now)..onPhaseEnd = finished.add;
  });

  void pass(Duration span) {
    now = now.add(span);
    timer.tick();
  }

  test('starts idle with the focus length shown', () {
    const expected = '25:00';
    expect(timer.phase, FocusPhase.idle);
    expect(timer.formattedRemaining, expected);
    expect(timer.displayMinutes, 25);
    expect(timer.progress, 0);
  });

  test('counts down while running', () {
    const expected = Duration(minutes: 20);
    timer.toggle();
    pass(const Duration(minutes: 5));
    expect(timer.remaining, expected);
    expect(timer.phase, FocusPhase.focus);
    expect(timer.isRunning, isTrue);
    expect(timer.progress, closeTo(0.2, 1e-9));
  });

  test('pause freezes the countdown and resume continues it', () {
    const expected = Duration(minutes: 23);
    timer.toggle();
    now = now.add(const Duration(minutes: 1));
    timer.toggle();
    pass(const Duration(hours: 1));
    expect(timer.isPaused, isTrue);
    timer.toggle();
    pass(const Duration(minutes: 1));
    expect(timer.remaining, expected);
  });

  test('a finished phase waits for the user when pausing between phases', () {
    const expected = [FocusPhase.focus];
    timer.toggle();
    pass(const Duration(minutes: 26));
    expect(finished, expected);
    expect(timer.phase, FocusPhase.idle);
    expect(timer.armedPhase, FocusPhase.rest);
    expect(timer.remaining, const Duration(minutes: 5));
  });

  test('a finished phase rolls on when not pausing', () {
    const expected = [FocusPhase.focus, FocusPhase.rest];
    timer.pauseBetweenPhases = false;
    timer.toggle();
    pass(const Duration(minutes: 25));
    expect(timer.phase, FocusPhase.rest);
    pass(const Duration(minutes: 5));
    expect(finished, expected);
    expect(timer.phase, FocusPhase.focus);
    expect(timer.isRunning, isTrue);
  });

  test('skip advances while running and while paused', () {
    const expected = Duration(minutes: 5);
    timer.toggle();
    timer.skipPhase();
    expect(timer.phase, FocusPhase.rest);
    expect(timer.remaining, expected);
    timer.toggle();
    timer.skipPhase();
    expect(timer.phase, FocusPhase.focus);
    expect(timer.isPaused, isTrue);
  });

  test('reset returns to an idle focus phase', () {
    const expected = Duration(minutes: 25);
    timer.toggle();
    timer.skipPhase();
    timer.reset();
    expect(timer.phase, FocusPhase.idle);
    expect(timer.armedPhase, FocusPhase.focus);
    expect(timer.remaining, expected);
  });

  test('new durations apply at once only while idle', () {
    const expected = Duration(minutes: 50);
    timer.applyDurations(expected, const Duration(minutes: 10));
    expect(timer.remaining, expected);
    timer.toggle();
    timer.applyDurations(
      const Duration(minutes: 1),
      const Duration(minutes: 1),
    );
    expect(timer.remaining, expected);
  });

  test('rounds the last partial second up', () {
    const expected = '0:01';
    timer.toggle();
    pass(const Duration(minutes: 24, seconds: 59, milliseconds: 500));
    expect(timer.formattedRemaining, expected);
    expect(timer.displayMinutes, 1);
  });

  test('tick does nothing while idle', () {
    const expected = 0;
    var heard = 0;
    timer.addListener(() => heard++);
    timer.tick();
    expect(heard, expected);
  });
}
