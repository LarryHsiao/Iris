import 'dart:ffi';

import 'package:ffi/ffi.dart';

import '../model/samples.dart';
import 'native.dart';

typedef _GetLogicalDrivesNative = Uint32 Function();
typedef _GetLogicalDrives = int Function();
typedef _GetDriveTypeNative = Uint32 Function(Pointer<Utf16>);
typedef _GetDriveType = int Function(Pointer<Utf16>);
typedef _GetDiskFreeSpaceExNative = Int32 Function(
  Pointer<Utf16>,
  Pointer<Uint64>,
  Pointer<Uint64>,
  Pointer<Uint64>,
);
typedef _GetDiskFreeSpaceEx = int Function(
  Pointer<Utf16>,
  Pointer<Uint64>,
  Pointer<Uint64>,
  Pointer<Uint64>,
);
typedef _GetVolumeInformationNative = Int32 Function(
  Pointer<Utf16>,
  Pointer<Utf16>,
  Uint32,
  Pointer<Uint32>,
  Pointer<Uint32>,
  Pointer<Uint32>,
  Pointer<Utf16>,
  Uint32,
);
typedef _GetVolumeInformation = int Function(
  Pointer<Utf16>,
  Pointer<Utf16>,
  int,
  Pointer<Uint32>,
  Pointer<Uint32>,
  Pointer<Uint32>,
  Pointer<Utf16>,
  int,
);
typedef _GetSystemWindowsDirectoryNative = Uint32 Function(
  Pointer<Utf16>,
  Uint32,
);
typedef _GetSystemWindowsDirectory = int Function(Pointer<Utf16>, int);
typedef _SetThreadErrorModeNative = Int32 Function(Uint32, Pointer<Uint32>);
typedef _SetThreadErrorMode = int Function(int, Pointer<Uint32>);

final _getLogicalDrives = kernel32
    .lookupFunction<_GetLogicalDrivesNative, _GetLogicalDrives>(
      'GetLogicalDrives',
    );
final _getDriveType = kernel32
    .lookupFunction<_GetDriveTypeNative, _GetDriveType>('GetDriveTypeW');
final _getDiskFreeSpaceEx = kernel32
    .lookupFunction<_GetDiskFreeSpaceExNative, _GetDiskFreeSpaceEx>(
      'GetDiskFreeSpaceExW',
    );
final _getVolumeInformation = kernel32
    .lookupFunction<_GetVolumeInformationNative, _GetVolumeInformation>(
      'GetVolumeInformationW',
    );
final _getSystemWindowsDirectory = kernel32
    .lookupFunction<
      _GetSystemWindowsDirectoryNative,
      _GetSystemWindowsDirectory
    >('GetSystemWindowsDirectoryW');
final _setThreadErrorMode = kernel32
    .lookupFunction<_SetThreadErrorModeNative, _SetThreadErrorMode>(
      'SetThreadErrorMode',
    );

const _driveRemovable = 2;
const _driveFixed = 3;
const _driveRamDisk = 6;

/// Drive types worth showing: local media only. Network shares can stall for
/// seconds; optical drives spin up.
const _localDriveTypes = {_driveRemovable, _driveFixed, _driveRamDisk};

/// `SEM_FAILCRITICALERRORS | SEM_NOOPENFILEERRORBOX`: an empty card reader
/// answers "not ready" instead of popping "Insert a disk".
const _quietErrorMode = 0x0001 | 0x8000;

const _letterCount = 26;
const _letterA = 0x41;
const _labelCapacity = maxPath + 1;
const _fallbackSystemId = 'C:';

/// Drive ids ("C:", "D:", ...) named by a `GetLogicalDrives` bit mask.
List<String> driveIds(int mask) => [
  for (var bit = 0; bit < _letterCount; bit++)
    if (mask & (1 << bit) != 0) '${String.fromCharCode(_letterA + bit)}:',
];

/// The system volume first, then every other volume in [enabledIds], each
/// group in letter order.
List<DiskVolume> selectVolumes(
  List<DiskVolume> volumes,
  Set<String> enabledIds,
) {
  final system = volumes.where((volume) => volume.isSystem);
  final others = volumes.where(
    (volume) => !volume.isSystem && enabledIds.contains(volume.id),
  );
  return [...system, ...others.toList()..sort((a, b) => a.id.compareTo(b.id))];
}

/// The system volume plus the enabled external ones.
List<DiskVolume> sampleDisks(Set<String> enabledExternalIds) =>
    selectVolumes(_allVolumes(), enabledExternalIds);

/// Every local volume besides the system one, for the settings picker.
List<DiskVolume> otherVolumes() =>
    _allVolumes().where((volume) => !volume.isSystem).toList();

List<DiskVolume> _allVolumes() {
  try {
    return using((arena) {
      final previousMode = arena<Uint32>();
      _setThreadErrorMode(_quietErrorMode, previousMode);
      try {
        return _readVolumes(arena);
      } finally {
        _setThreadErrorMode(previousMode.value, nullptr);
      }
    });
  } catch (_) {
    return const [];
  }
}

List<DiskVolume> _readVolumes(Arena arena) {
  final systemId = _systemDriveId(arena);
  final volumes = <DiskVolume>[];
  for (final id in driveIds(_getLogicalDrives())) {
    final volume = _readVolume(arena, id, isSystem: id == systemId);
    if (volume != null) volumes.add(volume);
  }
  return volumes;
}

DiskVolume? _readVolume(Arena arena, String id, {required bool isSystem}) {
  final root = '$id\\'.toNativeUtf16(allocator: arena);
  if (!_localDriveTypes.contains(_getDriveType(root))) return null;
  final sizes = arena<Uint64>(3);
  if (_getDiskFreeSpaceEx(root, sizes, sizes + 1, sizes + 2) == 0) return null;
  final total = sizes[1];
  if (total <= 0) return null;
  return DiskVolume(
    id: id,
    name: _label(arena, root) ?? id,
    freeBytes: sizes[2],
    totalBytes: total,
    isSystem: isSystem,
  );
}

String? _label(Arena arena, Pointer<Utf16> root) {
  final label = arena<Uint16>(_labelCapacity);
  final ok = _getVolumeInformation(
    root,
    label.cast(),
    _labelCapacity,
    nullptr,
    nullptr,
    nullptr,
    nullptr,
    0,
  );
  if (ok == 0) return null;
  final text = wideString(label, _labelCapacity).trim();
  return text.isEmpty ? null : text;
}

String _systemDriveId(Arena arena) {
  final buffer = arena<Uint16>(maxPath);
  final length = _getSystemWindowsDirectory(buffer.cast(), maxPath);
  if (length < 2 || length >= maxPath) return _fallbackSystemId;
  return wideString(buffer, length).substring(0, 2).toUpperCase();
}
