import 'dart:ffi';

import 'package:ffi/ffi.dart';

import 'native.dart';

/// `RECT`.
final class _Rect extends Struct {
  @Int32()
  external int left;
  @Int32()
  external int top;
  @Int32()
  external int right;
  @Int32()
  external int bottom;
}

/// `MONITORINFO`.
final class _MonitorInfo extends Struct {
  @Uint32()
  external int size;
  external _Rect monitor;
  external _Rect work;
  @Uint32()
  external int flags;
}

typedef _HandleNative = IntPtr Function();
typedef _Handle = int Function();
typedef _WindowPredicateNative = Int32 Function(IntPtr);
typedef _WindowPredicate = int Function(int);
typedef _GetWindowThreadProcessIdNative = Uint32 Function(
  IntPtr,
  Pointer<Uint32>,
);
typedef _GetWindowThreadProcessId = int Function(int, Pointer<Uint32>);
typedef _GetClassNameNative = Int32 Function(IntPtr, Pointer<Utf16>, Int32);
typedef _GetClassName = int Function(int, Pointer<Utf16>, int);
typedef _GetWindowRectNative = Int32 Function(IntPtr, Pointer<_Rect>);
typedef _GetWindowRect = int Function(int, Pointer<_Rect>);
typedef _MonitorFromWindowNative = IntPtr Function(IntPtr, Uint32);
typedef _MonitorFromWindow = int Function(int, int);
typedef _GetMonitorInfoNative = Int32 Function(IntPtr, Pointer<_MonitorInfo>);
typedef _GetMonitorInfo = int Function(int, Pointer<_MonitorInfo>);
typedef _GetWindowLongNative = IntPtr Function(IntPtr, Int32);
typedef _GetWindowLong = int Function(int, int);
typedef _GetCurrentProcessIdNative = Uint32 Function();
typedef _GetCurrentProcessId = int Function();

final _getForegroundWindow = user32.lookupFunction<_HandleNative, _Handle>(
  'GetForegroundWindow',
);
final _getShellWindow = user32.lookupFunction<_HandleNative, _Handle>(
  'GetShellWindow',
);
final _getDesktopWindow = user32.lookupFunction<_HandleNative, _Handle>(
  'GetDesktopWindow',
);
final _isZoomed = user32
    .lookupFunction<_WindowPredicateNative, _WindowPredicate>('IsZoomed');
final _isIconic = user32
    .lookupFunction<_WindowPredicateNative, _WindowPredicate>('IsIconic');
final _getWindowThreadProcessId = user32
    .lookupFunction<_GetWindowThreadProcessIdNative, _GetWindowThreadProcessId>(
      'GetWindowThreadProcessId',
    );
final _getClassName = user32.lookupFunction<_GetClassNameNative, _GetClassName>(
  'GetClassNameW',
);
final _getWindowRect = user32
    .lookupFunction<_GetWindowRectNative, _GetWindowRect>('GetWindowRect');
final _monitorFromWindow = user32
    .lookupFunction<_MonitorFromWindowNative, _MonitorFromWindow>(
      'MonitorFromWindow',
    );
final _getMonitorInfo = user32
    .lookupFunction<_GetMonitorInfoNative, _GetMonitorInfo>('GetMonitorInfoW');
final _getWindowLongPtr = user32
    .lookupFunction<_GetWindowLongNative, _GetWindowLong>('GetWindowLongPtrW');
final _getCurrentProcessId = kernel32
    .lookupFunction<_GetCurrentProcessIdNative, _GetCurrentProcessId>(
      'GetCurrentProcessId',
    );

const _monitorDefaultToNearest = 2;
const _gwlStyle = -16;
const _wsCaption = 0x00C00000;
const _classCapacity = 256;

/// Desktop and taskbar window classes: focusing the desktop is not a
/// fullscreen app.
const _shellClasses = {
  'Progman',
  'WorkerW',
  'Shell_TrayWnd',
  'Shell_SecondaryTrayWnd',
};

/// A window rectangle, in screen pixels.
typedef Bounds = ({int left, int top, int right, int bottom});

bool isShellClass(String className) => _shellClasses.contains(className);

/// Whether [window] covers all of [monitor]. A maximized window with a title
/// bar can also cover it (auto-hide taskbar) and is not fullscreen.
bool coversMonitor(
  Bounds window,
  Bounds monitor, {
  required bool maximizedWithCaption,
}) =>
    !maximizedWithCaption &&
    window.left <= monitor.left &&
    window.top <= monitor.top &&
    window.right >= monitor.right &&
    window.bottom >= monitor.bottom;

/// Whether the foreground window is another app filling its monitor.
bool isForegroundFullscreen() {
  try {
    final window = _getForegroundWindow();
    if (window == 0 || _isIgnored(window)) return false;
    return using((arena) => _fillsMonitor(arena, window));
  } catch (_) {
    return false;
  }
}

bool _isIgnored(int window) {
  if (window == _getShellWindow() || window == _getDesktopWindow()) return true;
  if (_isIconic(window) != 0) return true;
  return using((arena) {
    final pid = arena<Uint32>();
    _getWindowThreadProcessId(window, pid);
    if (pid.value == _getCurrentProcessId()) return true;
    final name = arena<Uint16>(_classCapacity);
    final length = _getClassName(window, name.cast(), _classCapacity);
    return isShellClass(wideString(name, length));
  });
}

bool _fillsMonitor(Arena arena, int window) {
  final rect = arena<_Rect>();
  if (_getWindowRect(window, rect) == 0) return false;
  final monitor = _monitorFromWindow(window, _monitorDefaultToNearest);
  final info = arena<_MonitorInfo>();
  info.ref.size = sizeOf<_MonitorInfo>();
  if (monitor == 0 || _getMonitorInfo(monitor, info) == 0) return false;
  final hasCaption =
      _getWindowLongPtr(window, _gwlStyle) & _wsCaption == _wsCaption;
  return coversMonitor(
    _bounds(rect.ref),
    _bounds(info.ref.monitor),
    maximizedWithCaption: hasCaption && _isZoomed(window) != 0,
  );
}

Bounds _bounds(_Rect rect) =>
    (left: rect.left, top: rect.top, right: rect.right, bottom: rect.bottom);
