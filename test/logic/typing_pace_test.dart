import 'package:flutter_test/flutter_test.dart';
import 'package:iris/logic/typing_pace.dart';

final _start = DateTime.utc(2026);

DateTime _at(int milliseconds) =>
    _start.add(Duration(milliseconds: milliseconds));

/// One keystroke every 200 ms (five a second, 60 WPM).
void _typeSteadily(TypingPace pace, int from, int to) {
  for (var t = from; t <= to; t += 200) {
    pace.record(1, _at(t));
  }
}

void main() {
  test('no keystrokes reads as idle', () {
    const double? expected = null;
    expect(TypingPace().wordsPerMinute(_start), expected);
  });

  test('steady typing fills the window', () {
    const expected = 60.0;
    final pace = TypingPace();
    _typeSteadily(pace, 0, 4800);
    expect(pace.wordsPerMinute(_at(4800)), closeTo(expected, 0.001));
  });

  test('keystrokes older than the window are dropped', () {
    const expected = 12.0;
    final pace = TypingPace()
      ..record(10, _at(0))
      ..record(5, _at(6000));
    expect(pace.wordsPerMinute(_at(6000)), closeTo(expected, 0.001));
  });

  test('still typing just before the idle cutoff', () {
    const expected = 2.4;
    final pace = TypingPace()..record(1, _at(0));
    expect(pace.wordsPerMinute(_at(1900)), closeTo(expected, 0.001));
  });

  test('idle at the cutoff', () {
    const double? expected = null;
    final pace = TypingPace()..record(1, _at(0));
    expect(pace.wordsPerMinute(_at(2000)), expected);
  });

  test('zero and negative counts are ignored', () {
    const double? expected = null;
    final pace = TypingPace()
      ..record(0, _at(0))
      ..record(-3, _at(0));
    expect(pace.wordsPerMinute(_at(0)), expected);
  });

  test('a run just short of the window does not set the best', () {
    const expected = 0.0;
    final pace = TypingPace();
    for (final t in [0, 1500, 3000, 4500, 4900]) {
      pace.record(5, _at(t));
    }
    expect(pace.best, expected);
  });

  test('a run of exactly the window sets the best', () {
    const expected = 48.0;
    final pace = TypingPace();
    for (final t in [0, 1500, 3000, 4500, 5000]) {
      pace.record(5, _at(t));
    }
    expect(pace.best, closeTo(expected, 0.001));
  });

  test('a short burst does not set the best', () {
    const expected = 0.0;
    final pace = TypingPace()
      ..record(30, _at(0))
      ..record(30, _at(1000));
    expect(pace.best, expected);
  });

  test('sustained typing sets the best', () {
    const expected = 60.0;
    final pace = TypingPace();
    _typeSteadily(pace, 0, 6000);
    expect(pace.best, closeTo(expected, 0.001));
  });

  test('slower typing keeps the stored best', () {
    const expected = 128.0;
    final pace = TypingPace(best: expected);
    _typeSteadily(pace, 0, 6000);
    expect(pace.best, expected);
  });

  test('a pause restarts the sustained run', () {
    const expected = 60.0;
    final pace = TypingPace();
    _typeSteadily(pace, 0, 6000);
    pace.record(100, _at(9000));
    expect(pace.best, closeTo(expected, 0.001));
  });
}
