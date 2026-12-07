import 'dart:ffi';

import 'package:ffi/ffi.dart';

import 'native.dart';

/// `MEMORYSTATUSEX`; only the fields read here are spelled out.
final class _MemoryStatusEx extends Struct {
  @Uint32()
  external int length;
  @Uint32()
  external int memoryLoad;
  @Uint64()
  external int totalPhys;
  @Uint64()
  external int availPhys;
  @Uint64()
  external int totalPageFile;
  @Uint64()
  external int availPageFile;
  @Uint64()
  external int totalVirtual;
  @Uint64()
  external int availVirtual;
  @Uint64()
  external int availExtendedVirtual;
}

typedef _GlobalMemoryStatusExNative = Int32 Function(Pointer<_MemoryStatusEx>);
typedef _GlobalMemoryStatusEx = int Function(Pointer<_MemoryStatusEx>);

final _globalMemoryStatusEx = kernel32
    .lookupFunction<_GlobalMemoryStatusExNative, _GlobalMemoryStatusEx>(
      'GlobalMemoryStatusEx',
    );

/// Share of physical memory in use, 0–100 — the same "in use" Task Manager
/// shows (total minus available).
double usedPercent({required int totalBytes, required int availableBytes}) {
  if (totalBytes <= 0) return 0;
  final used = totalBytes - availableBytes;
  return (used / totalBytes * 100).clamp(0, 100).toDouble();
}

/// Physical memory in use, 0–100; 0 when Windows cannot be asked.
double memoryPercent() {
  try {
    return using((arena) {
      final status = arena<_MemoryStatusEx>();
      status.ref.length = sizeOf<_MemoryStatusEx>();
      if (_globalMemoryStatusEx(status) == 0) return 0.0;
      return usedPercent(
        totalBytes: status.ref.totalPhys,
        availableBytes: status.ref.availPhys,
      );
    });
  } catch (_) {
    return 0;
  }
}
