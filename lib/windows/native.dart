/// The Windows system libraries the samplers bind against. Each opens lazily,
/// on first use, so importing a sampler on another platform costs nothing
/// until it is called — and every sampler catches the failure there.
library;

import 'dart:ffi';

import 'package:ffi/ffi.dart';

final kernel32 = DynamicLibrary.open('kernel32.dll');
final user32 = DynamicLibrary.open('user32.dll');
final advapi32 = DynamicLibrary.open('advapi32.dll');
final iphlpapi = DynamicLibrary.open('iphlpapi.dll');
final pdh = DynamicLibrary.open('pdh.dll');
final wlanapi = DynamicLibrary.open('wlanapi.dll');

/// Win32 BOOL / NTSTATUS-style success value for functions returning an
/// error code.
const errorSuccess = 0;

/// `MAX_PATH`, the longest path most Win32 buffers are sized for.
const maxPath = 260;

/// Reads a NUL-terminated UTF-16 string out of a fixed WCHAR array embedded
/// in a struct, at most [capacity] code units long.
String wideString(Pointer<Uint16> start, int capacity) {
  var length = 0;
  while (length < capacity && start[length] != 0) {
    length++;
  }
  return start.cast<Utf16>().toDartString(length: length);
}
