import 'dart:ffi';

import 'package:ffi/ffi.dart';

import '../model/samples.dart';
import 'native.dart';

/// An app that can hold a call, and how Windows names it in the microphone
/// consent store: by executable (desktop apps) or package family (Store apps).
class CallApp {
  const CallApp(
    this.label, {
    required this.executables,
    this.packagePrefixes = const [],
  });

  final String label;

  /// Lower-case executable names without ".exe".
  final Set<String> executables;

  /// Lower-case package family name prefixes.
  final List<String> packagePrefixes;
}

const browserCallLabel = 'Browser call';

const callApps = [
  CallApp(
    'Teams',
    executables: {'ms-teams', 'msteams', 'teams'},
    packagePrefixes: ['msteams_', 'microsoftteams_'],
  ),
  CallApp('Zoom', executables: {'zoom'}),
  CallApp(
    'Slack',
    executables: {'slack'},
    packagePrefixes: ['91750d7e.slack_'],
  ),
  CallApp('Discord', executables: {'discord', 'discordptb', 'discordcanary'}),
  CallApp(
    'Webex',
    executables: {'webex', 'ciscocollabhost', 'atmgr', 'webexmta'},
  ),
  CallApp(
    'Skype',
    executables: {'skype'},
    packagePrefixes: ['microsoft.skypeapp_'],
  ),
  CallApp('LINE', executables: {'line'}, packagePrefixes: ['naver.line']),
  CallApp('Google Meet', executables: {'googlemeet'}),
];

const browserApp = CallApp(
  browserCallLabel,
  executables: {'chrome', 'msedge', 'firefox', 'brave', 'opera', 'vivaldi'},
  packagePrefixes: ['thebrowsercompany.arc_'],
);

/// One consent-store entry whose microphone use has started and not stopped.
/// [name] is a package family name, or for a desktop app its path with `#`
/// in place of `\`.
class MicrophoneUse {
  const MicrophoneUse(this.name, {required this.packaged});

  final String name;
  final bool packaged;
}

const _exeSuffix = '.exe';
const _pathSeparator = '#';

/// Microphone in use: started at some point, not yet stopped.
bool isMicrophoneInUse({required int start, required int stop}) =>
    start != 0 && stop == 0;

/// The executable file name a desktop entry points at, e.g. "Zoom.exe".
String executableOf(String nonPackagedName) =>
    nonPackagedName.split(_pathSeparator).last;

/// The call app (or browser) an entry belongs to; null for anything else.
CallApp? matchCallApp(MicrophoneUse use) {
  final key = use.name.toLowerCase();
  for (final app in [...callApps, browserApp]) {
    if (use.packaged) {
      if (app.packagePrefixes.any(key.startsWith)) return app;
    } else if (app.executables.contains(_stem(executableOf(key)))) {
      return app;
    }
  }
  return null;
}

String _stem(String executable) => executable.endsWith(_exeSuffix)
    ? executable.substring(0, executable.length - _exeSuffix.length)
    : executable;

/// The call to report from the entries in use. A call app wins over a
/// browser. [running] holds lower-case executable names of live processes;
/// an entry whose app is not running is stale and skipped. A null [running]
/// means the process list could not be read, so nothing is skipped.
CallState callStateFor(List<MicrophoneUse> uses, Set<String>? running) {
  CallState? browser;
  for (final use in uses) {
    final app = matchCallApp(use);
    if (app == null) continue;
    final process = _processFor(use, app, running);
    if (process == null) continue;
    final state = CallState(
      inCall: true,
      appName: app.label,
      processName: process,
    );
    if (!identical(app, browserApp)) return state;
    browser ??= state;
  }
  return browser ?? CallState.idle;
}

String? _processFor(MicrophoneUse use, CallApp app, Set<String>? running) {
  if (!use.packaged) {
    final executable = executableOf(use.name);
    final live = running?.contains(executable.toLowerCase()) ?? true;
    return live ? executable : null;
  }
  final candidates = [for (final stem in app.executables) '$stem$_exeSuffix'];
  if (running == null) return candidates.first;
  for (final candidate in candidates) {
    if (running.contains(candidate)) return candidate;
  }
  return null;
}

/// Watches which app holds the microphone, through the per-user
/// CapabilityAccessManager consent store.
class CallMonitor {
  CallState sample() {
    try {
      return callStateFor(_readMicrophoneUses(), _runningExecutables());
    } catch (_) {
      return CallState.idle;
    }
  }

  /// Restores and focuses the main window of [processName]. False when no
  /// such window is found or Windows refuses the focus change.
  bool bringForward(String processName) {
    try {
      final pids = _processIds(processName.toLowerCase());
      if (pids.isEmpty) return false;
      final window = _mainWindow(pids);
      if (window == 0) return false;
      if (_isIconic(window) != 0) _showWindow(window, _swRestore);
      return _setForegroundWindow(window) != 0;
    } catch (_) {
      return false;
    }
  }
}

// --- Registry -------------------------------------------------------------

typedef _RegOpenKeyExNative = Int32 Function(
  IntPtr,
  Pointer<Utf16>,
  Uint32,
  Uint32,
  Pointer<IntPtr>,
);
typedef _RegOpenKeyEx = int Function(
  int,
  Pointer<Utf16>,
  int,
  int,
  Pointer<IntPtr>,
);
typedef _RegCloseKeyNative = Int32 Function(IntPtr);
typedef _RegCloseKey = int Function(int);
typedef _RegEnumKeyExNative = Int32 Function(
  IntPtr,
  Uint32,
  Pointer<Utf16>,
  Pointer<Uint32>,
  Pointer<Uint32>,
  Pointer<Utf16>,
  Pointer<Uint32>,
  Pointer<Uint64>,
);
typedef _RegEnumKeyEx = int Function(
  int,
  int,
  Pointer<Utf16>,
  Pointer<Uint32>,
  Pointer<Uint32>,
  Pointer<Utf16>,
  Pointer<Uint32>,
  Pointer<Uint64>,
);
typedef _RegGetValueNative = Int32 Function(
  IntPtr,
  Pointer<Utf16>,
  Pointer<Utf16>,
  Uint32,
  Pointer<Uint32>,
  Pointer<Uint64>,
  Pointer<Uint32>,
);
typedef _RegGetValue = int Function(
  int,
  Pointer<Utf16>,
  Pointer<Utf16>,
  int,
  Pointer<Uint32>,
  Pointer<Uint64>,
  Pointer<Uint32>,
);

final _regOpenKeyEx = advapi32
    .lookupFunction<_RegOpenKeyExNative, _RegOpenKeyEx>('RegOpenKeyExW');
final _regCloseKey = advapi32.lookupFunction<_RegCloseKeyNative, _RegCloseKey>(
  'RegCloseKey',
);
final _regEnumKeyEx = advapi32
    .lookupFunction<_RegEnumKeyExNative, _RegEnumKeyEx>('RegEnumKeyExW');
final _regGetValue = advapi32.lookupFunction<_RegGetValueNative, _RegGetValue>(
  'RegGetValueW',
);

/// `HKEY_CURRENT_USER`, sign-extended as the SDK's `(HKEY)(LONG)` cast does.
const _hkeyCurrentUser = -0x7FFFFFFF;
const _keyRead = 0x20019;
const _rrfTypeQword = 0x48;
const _registryNameCapacity = 512;
const _microphoneKey =
    r'Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager'
    r'\ConsentStore\microphone';
const _nonPackagedKey = 'NonPackaged';
const _lastUsedStart = 'LastUsedTimeStart';
const _lastUsedStop = 'LastUsedTimeStop';

List<MicrophoneUse> _readMicrophoneUses() => using((arena) {
  final microphone = _openKey(arena, _hkeyCurrentUser, _microphoneKey);
  if (microphone == 0) return const <MicrophoneUse>[];
  try {
    final uses = [
      for (final name in _activeSubkeys(arena, microphone))
        if (name != _nonPackagedKey) MicrophoneUse(name, packaged: true),
    ];
    final desktop = _openKey(arena, microphone, _nonPackagedKey);
    if (desktop == 0) return uses;
    try {
      return [
        ...uses,
        for (final name in _activeSubkeys(arena, desktop))
          MicrophoneUse(name, packaged: false),
      ];
    } finally {
      _regCloseKey(desktop);
    }
  } finally {
    _regCloseKey(microphone);
  }
});

int _openKey(Arena arena, int parent, String path) {
  final key = arena<IntPtr>();
  final subkey = path.toNativeUtf16(allocator: arena);
  final status = _regOpenKeyEx(parent, subkey, 0, _keyRead, key);
  return status == errorSuccess ? key.value : 0;
}

/// Names of [key]'s subkeys whose microphone use is ongoing. The
/// `NonPackaged` container has no timestamps of its own, so it never counts.
List<String> _activeSubkeys(Arena arena, int key) {
  final name = arena<Uint16>(_registryNameCapacity);
  final length = arena<Uint32>();
  final active = <String>[];
  for (var index = 0; ; index++) {
    length.value = _registryNameCapacity;
    final status = _regEnumKeyEx(
      key,
      index,
      name.cast(),
      length,
      nullptr,
      nullptr,
      nullptr,
      nullptr,
    );
    if (status != errorSuccess) return active;
    final subkey = wideString(name, length.value);
    if (_inUse(arena, key, subkey)) active.add(subkey);
  }
}

bool _inUse(Arena arena, int key, String subkey) {
  final path = subkey.toNativeUtf16(allocator: arena);
  return isMicrophoneInUse(
    start: _qword(arena, key, path, _lastUsedStart),
    stop: _qword(arena, key, path, _lastUsedStop),
  );
}

/// The QWORD value, or 0 when it is missing.
int _qword(Arena arena, int key, Pointer<Utf16> subkey, String value) {
  final data = arena<Uint64>();
  final size = arena<Uint32>()..value = sizeOf<Uint64>();
  final name = value.toNativeUtf16(allocator: arena);
  final status = _regGetValue(
    key,
    subkey,
    name,
    _rrfTypeQword,
    nullptr,
    data,
    size,
  );
  return status == errorSuccess ? data.value : 0;
}

// --- Processes ------------------------------------------------------------

typedef _CreateSnapshotNative = IntPtr Function(Uint32, Uint32);
typedef _CreateSnapshot = int Function(int, int);
typedef _ProcessWalkNative = Int32 Function(IntPtr, Pointer<Uint8>);
typedef _ProcessWalk = int Function(int, Pointer<Uint8>);
typedef _CloseHandleNative = Int32 Function(IntPtr);
typedef _CloseHandle = int Function(int);

final _createSnapshot = kernel32
    .lookupFunction<_CreateSnapshotNative, _CreateSnapshot>(
      'CreateToolhelp32Snapshot',
    );
final _process32First = kernel32
    .lookupFunction<_ProcessWalkNative, _ProcessWalk>('Process32FirstW');
final _process32Next = kernel32
    .lookupFunction<_ProcessWalkNative, _ProcessWalk>('Process32NextW');
final _closeHandle = kernel32.lookupFunction<_CloseHandleNative, _CloseHandle>(
  'CloseHandle',
);

const _snapProcess = 0x2;
const _invalidHandle = -1;

/// `PROCESSENTRY32W` layout (x64), in bytes.
const _processEntrySize = 568;
const _processIdOffset = 8;
const _exeFileOffset = 44;

/// Every running process as (pid, lower-case executable name); null when
/// the snapshot fails.
List<(int, String)>? _processes() => using((arena) {
  final snapshot = _createSnapshot(_snapProcess, 0);
  if (snapshot == _invalidHandle) return null;
  try {
    final entry = arena<Uint8>(_processEntrySize);
    entry.cast<Uint32>().value = _processEntrySize;
    final processes = <(int, String)>[];
    var more = _process32First(snapshot, entry);
    while (more != 0) {
      final pid = (entry + _processIdOffset).cast<Uint32>().value;
      final exe = wideString((entry + _exeFileOffset).cast(), maxPath);
      processes.add((pid, exe.toLowerCase()));
      more = _process32Next(snapshot, entry);
    }
    return processes;
  } finally {
    _closeHandle(snapshot);
  }
});

Set<String>? _runningExecutables() =>
    _processes()?.map((process) => process.$2).toSet();

Set<int> _processIds(String executable) => {
  for (final (pid, exe) in _processes() ?? const <(int, String)>[])
    if (exe == executable) pid,
};

// --- Windows --------------------------------------------------------------

typedef _EnumWindowsProc = Int32 Function(IntPtr, IntPtr);
typedef _EnumWindowsNative = Int32 Function(
  Pointer<NativeFunction<_EnumWindowsProc>>,
  IntPtr,
);
typedef _EnumWindows = int Function(
  Pointer<NativeFunction<_EnumWindowsProc>>,
  int,
);
typedef _WindowPredicateNative = Int32 Function(IntPtr);
typedef _WindowPredicate = int Function(int);
typedef _WindowIntNative = Int32 Function(IntPtr, Int32);
typedef _WindowInt = int Function(int, int);
typedef _GetWindowNative = IntPtr Function(IntPtr, Uint32);
typedef _GetWindow = int Function(int, int);
typedef _GetWindowThreadProcessIdNative = Uint32 Function(
  IntPtr,
  Pointer<Uint32>,
);
typedef _GetWindowThreadProcessId = int Function(int, Pointer<Uint32>);

final _enumWindows = user32.lookupFunction<_EnumWindowsNative, _EnumWindows>(
  'EnumWindows',
);
final _isWindowVisible = user32
    .lookupFunction<_WindowPredicateNative, _WindowPredicate>(
      'IsWindowVisible',
    );
final _isIconic = user32
    .lookupFunction<_WindowPredicateNative, _WindowPredicate>('IsIconic');
final _getWindowTextLength = user32
    .lookupFunction<_WindowPredicateNative, _WindowPredicate>(
      'GetWindowTextLengthW',
    );
final _setForegroundWindow = user32
    .lookupFunction<_WindowPredicateNative, _WindowPredicate>(
      'SetForegroundWindow',
    );
final _showWindow = user32.lookupFunction<_WindowIntNative, _WindowInt>(
  'ShowWindow',
);
final _getWindow = user32.lookupFunction<_GetWindowNative, _GetWindow>(
  'GetWindow',
);
final _getWindowThreadProcessId = user32
    .lookupFunction<_GetWindowThreadProcessIdNative, _GetWindowThreadProcessId>(
      'GetWindowThreadProcessId',
    );

const _swRestore = 9;
const _gwOwner = 4;
const _continueEnumeration = 1;
const _stopEnumeration = 0;

/// The first visible, unowned, titled top-level window of [pids]; 0 if none.
int _mainWindow(Set<int> pids) {
  var found = 0;
  final pid = calloc<Uint32>();
  final callback = NativeCallable<_EnumWindowsProc>.isolateLocal((
    int window,
    int _,
  ) {
    _getWindowThreadProcessId(window, pid);
    if (!pids.contains(pid.value) || !_isMainWindow(window)) {
      return _continueEnumeration;
    }
    found = window;
    return _stopEnumeration;
  }, exceptionalReturn: _stopEnumeration);
  try {
    _enumWindows(callback.nativeFunction, 0);
    return found;
  } finally {
    callback.close();
    calloc.free(pid);
  }
}

bool _isMainWindow(int window) =>
    _isWindowVisible(window) != 0 &&
    _getWindow(window, _gwOwner) == 0 &&
    _getWindowTextLength(window) > 0;
