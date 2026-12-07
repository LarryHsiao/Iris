import 'dart:ffi';

import 'package:ffi/ffi.dart';

import '../model/samples.dart';
import 'native.dart';

typedef _GetIfTable2Native = Uint32 Function(Pointer<Pointer<Uint8>>);
typedef _GetIfTable2 = int Function(Pointer<Pointer<Uint8>>);
typedef _FreeMibTableNative = Void Function(Pointer<Uint8>);
typedef _FreeMibTable = void Function(Pointer<Uint8>);

final _getIfTable2 = iphlpapi.lookupFunction<_GetIfTable2Native, _GetIfTable2>(
  'GetIfTable2',
);
final _freeMibTable = iphlpapi
    .lookupFunction<_FreeMibTableNative, _FreeMibTable>('FreeMibTable');

/// `MIB_IF_TABLE2` / `MIB_IF_ROW2` layout (x64), in bytes.
const _tableRowsOffset = 8;
const _rowSize = 1352;
const _luidOffset = 0;
const _typeOffset = 1128;
const _flagsOffset = 1152;
const _operStatusOffset = 1156;
const _inOctetsOffset = 1208;
const _outOctetsOffset = 1280;

const _ifTypeLoopback = 24;
const _operStatusUp = 1;

/// `InterfaceAndOperStatusFlags` bits.
const _hardwareInterface = 0x01;
const _filterInterface = 0x02;

const _microsecondsPerSecond = 1000000;

/// One interface's cumulative byte counters.
class InterfaceCounters {
  const InterfaceCounters({
    required this.luid,
    required this.rxBytes,
    required this.txBytes,
  });

  final int luid;
  final int rxBytes;
  final int txBytes;
}

/// Whether a row is a physical adapter that is up. Filter interfaces (the
/// WFP / QoS layers stacked on a NIC) and software adapters (Hyper-V,
/// VPN, Wi-Fi Direct) repeat the NIC's traffic, so only the hardware row of
/// each stack is counted.
bool isCountedInterface({
  required int type,
  required int flags,
  required int operStatus,
}) =>
    type != _ifTypeLoopback &&
    operStatus == _operStatusUp &&
    flags & _hardwareInterface != 0 &&
    flags & _filterInterface == 0;

/// Bytes per second between two counter snapshots, summed over interfaces
/// present in both. An interface whose counter went backwards (reset) adds
/// nothing rather than a negative.
NetworkSample networkRate(
  List<InterfaceCounters> previous,
  List<InterfaceCounters> current,
  Duration elapsed,
) {
  final seconds = elapsed.inMicroseconds / _microsecondsPerSecond;
  if (seconds <= 0) return const NetworkSample();
  final before = {for (final row in previous) row.luid: row};
  var rx = 0;
  var tx = 0;
  for (final row in current) {
    final old = before[row.luid];
    if (old == null) continue;
    rx += _growth(old.rxBytes, row.rxBytes);
    tx += _growth(old.txBytes, row.txBytes);
  }
  return NetworkSample(
    rxBytesPerSec: rx / seconds,
    txBytesPerSec: tx / seconds,
  );
}

int _growth(int before, int after) => after >= before ? after - before : 0;

/// Throughput across the physical adapters that are up.
class NetworkMonitor {
  NetworkMonitor() : _previous = _readCounters() {
    _clock.start();
  }

  final Stopwatch _clock = Stopwatch();
  List<InterfaceCounters> _previous;

  /// Bytes per second since the previous call (or since construction).
  NetworkSample sample() {
    final current = _readCounters();
    final elapsed = _clock.elapsed;
    _clock.reset();
    final rate = networkRate(_previous, current, elapsed);
    _previous = current;
    return rate;
  }

  static List<InterfaceCounters> _readCounters() {
    try {
      return _withTable(_countedRows);
    } catch (_) {
      return const [];
    }
  }

  static List<InterfaceCounters> _withTable(
    List<InterfaceCounters> Function(Pointer<Uint8> table) read,
  ) {
    final holder = calloc<Pointer<Uint8>>();
    try {
      if (_getIfTable2(holder) != errorSuccess) return const [];
      try {
        return read(holder.value);
      } finally {
        _freeMibTable(holder.value);
      }
    } finally {
      calloc.free(holder);
    }
  }

  static List<InterfaceCounters> _countedRows(Pointer<Uint8> table) {
    final count = table.cast<Uint32>().value;
    final rows = <InterfaceCounters>[];
    for (var index = 0; index < count; index++) {
      final row = table + _tableRowsOffset + index * _rowSize;
      final counted = isCountedInterface(
        type: (row + _typeOffset).cast<Uint32>().value,
        flags: (row + _flagsOffset).value,
        operStatus: (row + _operStatusOffset).cast<Uint32>().value,
      );
      if (counted) rows.add(_counters(row));
    }
    return rows;
  }

  static InterfaceCounters _counters(Pointer<Uint8> row) => InterfaceCounters(
    luid: (row + _luidOffset).cast<Uint64>().value,
    rxBytes: (row + _inOctetsOffset).cast<Uint64>().value,
    txBytes: (row + _outOctetsOffset).cast<Uint64>().value,
  );
}
