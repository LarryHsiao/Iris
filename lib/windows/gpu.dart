import 'dart:ffi';

import 'package:ffi/ffi.dart';

import 'native.dart';

typedef _PdhOpenQueryNative = Uint32 Function(
  Pointer<Utf16>,
  IntPtr,
  Pointer<IntPtr>,
);
typedef _PdhOpenQuery = int Function(Pointer<Utf16>, int, Pointer<IntPtr>);
typedef _PdhAddEnglishCounterNative = Uint32 Function(
  IntPtr,
  Pointer<Utf16>,
  IntPtr,
  Pointer<IntPtr>,
);
typedef _PdhAddEnglishCounter = int Function(
  int,
  Pointer<Utf16>,
  int,
  Pointer<IntPtr>,
);
typedef _PdhHandleNative = Uint32 Function(IntPtr);
typedef _PdhHandle = int Function(int);
typedef _PdhGetFormattedCounterArrayNative = Uint32 Function(
  IntPtr,
  Uint32,
  Pointer<Uint32>,
  Pointer<Uint32>,
  Pointer<Uint8>,
);
typedef _PdhGetFormattedCounterArray = int Function(
  int,
  int,
  Pointer<Uint32>,
  Pointer<Uint32>,
  Pointer<Uint8>,
);

final _pdhOpenQuery = pdh.lookupFunction<_PdhOpenQueryNative, _PdhOpenQuery>(
  'PdhOpenQueryW',
);
final _pdhAddEnglishCounter = pdh
    .lookupFunction<_PdhAddEnglishCounterNative, _PdhAddEnglishCounter>(
      'PdhAddEnglishCounterW',
    );
final _pdhCollectQueryData = pdh.lookupFunction<_PdhHandleNative, _PdhHandle>(
  'PdhCollectQueryData',
);
final _pdhCloseQuery = pdh.lookupFunction<_PdhHandleNative, _PdhHandle>(
  'PdhCloseQuery',
);
final _pdhGetFormattedCounterArray = pdh
    .lookupFunction<
      _PdhGetFormattedCounterArrayNative,
      _PdhGetFormattedCounterArray
    >('PdhGetFormattedCounterArrayW');

const _counterPath = r'\GPU Engine(*)\Utilization Percentage';
const _pdhFormatDouble = 0x00000200;
const _pdhMoreData = 0x800007D2;

/// `PDH_CSTATUS_VALID_DATA` and `PDH_CSTATUS_NEW_DATA`.
const _validStatuses = {0, 1};

/// `PDH_FMT_COUNTERVALUE_ITEM_W` layout (x64): name pointer, then the
/// status DWORD, padding, and the double.
const _itemSize = 24;
const _itemStatusOffset = 8;
const _itemValueOffset = 16;

const _maxPercent = 100.0;

/// Matches the engine part of an instance name such as
/// `pid_1234_luid_0x0_0xD1F3_phys_0_eng_3_engtype_VideoDecode`.
final _enginePattern = RegExp(r'luid_\w+?_phys_\d+_eng_\d+');

/// Task Manager's GPU figure: each engine's utilization summed over the
/// processes using it, then the busiest engine, clamped to 0–100. Instances
/// whose names carry no engine are ignored.
double gpuUtilization(Map<String, double> instances) {
  final engines = <String, double>{};
  instances.forEach((name, value) {
    final engine = _enginePattern.stringMatch(name);
    if (engine == null) return;
    engines[engine] = (engines[engine] ?? 0) + value;
  });
  if (engines.isEmpty) return 0;
  final busiest = engines.values.reduce((a, b) => a > b ? a : b);
  return busiest.clamp(0, _maxPercent).toDouble();
}

/// GPU load from the PDH "GPU Engine" counters.
class GpuMonitor {
  GpuMonitor() {
    _open();
  }

  int _query = 0;
  int _counter = 0;

  /// Percent busy since the previous call; 0 when the counters are missing.
  double sample() {
    if (_query == 0) return 0;
    try {
      if (_pdhCollectQueryData(_query) != errorSuccess) return 0;
      return gpuUtilization(_readInstances());
    } catch (_) {
      return 0;
    }
  }

  void dispose() {
    if (_query == 0) return;
    try {
      _pdhCloseQuery(_query);
    } catch (_) {
      // Already gone; nothing left to release.
    }
    _query = 0;
    _counter = 0;
  }

  void _open() {
    try {
      using((arena) {
        final query = arena<IntPtr>();
        if (_pdhOpenQuery(nullptr, 0, query) != errorSuccess) return;
        _query = query.value;
        final counter = arena<IntPtr>();
        final path = _counterPath.toNativeUtf16(allocator: arena);
        if (_pdhAddEnglishCounter(_query, path, 0, counter) != errorSuccess) {
          dispose();
          return;
        }
        _counter = counter.value;
        _pdhCollectQueryData(_query);
      });
    } catch (_) {
      dispose();
    }
  }

  Map<String, double> _readInstances() => using((arena) {
    final size = arena<Uint32>();
    final count = arena<Uint32>();
    final first = _pdhGetFormattedCounterArray(
      _counter,
      _pdhFormatDouble,
      size,
      count,
      nullptr,
    );
    if (first != _pdhMoreData || size.value == 0) return const {};
    final buffer = arena<Uint8>(size.value);
    final status = _pdhGetFormattedCounterArray(
      _counter,
      _pdhFormatDouble,
      size,
      count,
      buffer,
    );
    if (status != errorSuccess) return const {};
    return _instances(buffer, count.value);
  });

  static Map<String, double> _instances(Pointer<Uint8> buffer, int count) {
    final values = <String, double>{};
    for (var index = 0; index < count; index++) {
      final item = buffer + index * _itemSize;
      final status = (item + _itemStatusOffset).cast<Uint32>().value;
      if (!_validStatuses.contains(status)) continue;
      final name = item.cast<Pointer<Utf16>>().value.toDartString();
      final value = (item + _itemValueOffset).cast<Double>().value;
      values[name] = (values[name] ?? 0) + value;
    }
    return values;
  }
}
