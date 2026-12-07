import 'dart:ffi';

import 'package:ffi/ffi.dart';

import 'native.dart';

/// The window class the Flutter runner registers (windows/runner/win32_window.cpp).
const _runnerClass = 'FLUTTER_RUNNER_WIN32_WINDOW';

typedef _FindWindowExNative = IntPtr Function(
  IntPtr,
  IntPtr,
  Pointer<Utf16>,
  Pointer<Utf16>,
);
typedef _FindWindowEx = int Function(int, int, Pointer<Utf16>, Pointer<Utf16>);
typedef _WindowProcessNative = Uint32 Function(IntPtr, Pointer<Uint32>);
typedef _WindowProcess = int Function(int, Pointer<Uint32>);
typedef _ProcessIdNative = Uint32 Function();
typedef _ProcessId = int Function();

final _findWindowEx = user32.lookupFunction<_FindWindowExNative, _FindWindowEx>(
  'FindWindowExW',
);
final _windowProcess = user32
    .lookupFunction<_WindowProcessNative, _WindowProcess>(
      'GetWindowThreadProcessId',
    );
final _processId = kernel32.lookupFunction<_ProcessIdNative, _ProcessId>(
  'GetCurrentProcessId',
);

/// The handle of this process's runner window, visible or not; 0 when it has
/// none. Other Flutter apps share the class name, so the process must match.
int ownRunnerWindow() => using((arena) {
  final name = _runnerClass.toNativeUtf16(allocator: arena);
  final owner = arena<Uint32>();
  final mine = _processId();
  var window = _findWindowEx(0, 0, name, nullptr);
  while (window != 0) {
    _windowProcess(window, owner);
    if (owner.value == mine) return window;
    window = _findWindowEx(0, window, name, nullptr);
  }
  return 0;
});
