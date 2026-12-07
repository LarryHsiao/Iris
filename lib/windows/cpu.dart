import 'dart:ffi';

import 'package:ffi/ffi.dart';

import 'native.dart';

typedef _GetSystemTimesNative = Int32 Function(
  Pointer<Uint64>,
  Pointer<Uint64>,
  Pointer<Uint64>,
);
typedef _GetSystemTimes = int Function(
  Pointer<Uint64>,
  Pointer<Uint64>,
  Pointer<Uint64>,
);

/// Cumulative processor time, in 100 ns ticks, summed over all cores.
/// Windows counts idle time inside kernel time.
class CpuTimes {
  const CpuTimes({
    required this.idle,
    required this.kernel,
    required this.user,
  });

  final int idle;
  final int kernel;
  final int user;

  int get total => kernel + user;
}

/// Busy share of the time that passed between [previous] and [current],
/// 0–100. No time passed, or counters that went backwards, read as idle.
double busyPercent(CpuTimes previous, CpuTimes current) {
  final total = current.total - previous.total;
  final idle = current.idle - previous.idle;
  if (total <= 0 || idle < 0) return 0;
  return ((total - idle) / total * 100).clamp(0, 100).toDouble();
}

/// Overall CPU load from `GetSystemTimes`.
class CpuMonitor {
  CpuMonitor() : _previous = _read();

  static final _getSystemTimes = kernel32
      .lookupFunction<_GetSystemTimesNative, _GetSystemTimes>('GetSystemTimes');

  CpuTimes? _previous;

  /// Percent busy since the previous call (or since construction).
  double sample() {
    final current = _read();
    final previous = _previous;
    _previous = current ?? previous;
    if (current == null || previous == null) return 0;
    return busyPercent(previous, current);
  }

  static CpuTimes? _read() {
    try {
      return using((arena) {
        final times = arena<Uint64>(3);
        if (_getSystemTimes(times, times + 1, times + 2) == 0) return null;
        return CpuTimes(idle: times[0], kernel: times[1], user: times[2]);
      });
    } catch (_) {
      return null;
    }
  }
}
