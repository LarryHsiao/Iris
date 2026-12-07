import 'dart:convert';
import 'dart:ffi';

import 'package:ffi/ffi.dart';
import 'package:http/http.dart' as http;

import 'native.dart';

typedef _WlanOpenHandleNative = Uint32 Function(
  Uint32,
  Pointer<Void>,
  Pointer<Uint32>,
  Pointer<IntPtr>,
);
typedef _WlanOpenHandle = int Function(
  int,
  Pointer<Void>,
  Pointer<Uint32>,
  Pointer<IntPtr>,
);
typedef _WlanCloseHandleNative = Uint32 Function(IntPtr, Pointer<Void>);
typedef _WlanCloseHandle = int Function(int, Pointer<Void>);
typedef _WlanEnumInterfacesNative = Uint32 Function(
  IntPtr,
  Pointer<Void>,
  Pointer<Pointer<Uint8>>,
);
typedef _WlanEnumInterfaces = int Function(
  int,
  Pointer<Void>,
  Pointer<Pointer<Uint8>>,
);
typedef _WlanQueryInterfaceNative = Uint32 Function(
  IntPtr,
  Pointer<Uint8>,
  Uint32,
  Pointer<Void>,
  Pointer<Uint32>,
  Pointer<Pointer<Uint8>>,
  Pointer<Uint32>,
);
typedef _WlanQueryInterface = int Function(
  int,
  Pointer<Uint8>,
  int,
  Pointer<Void>,
  Pointer<Uint32>,
  Pointer<Pointer<Uint8>>,
  Pointer<Uint32>,
);
typedef _WlanFreeMemoryNative = Void Function(Pointer<Uint8>);
typedef _WlanFreeMemory = void Function(Pointer<Uint8>);

final _wlanOpenHandle = wlanapi
    .lookupFunction<_WlanOpenHandleNative, _WlanOpenHandle>('WlanOpenHandle');
final _wlanCloseHandle = wlanapi
    .lookupFunction<_WlanCloseHandleNative, _WlanCloseHandle>(
      'WlanCloseHandle',
    );
final _wlanEnumInterfaces = wlanapi
    .lookupFunction<_WlanEnumInterfacesNative, _WlanEnumInterfaces>(
      'WlanEnumInterfaces',
    );
final _wlanQueryInterface = wlanapi
    .lookupFunction<_WlanQueryInterfaceNative, _WlanQueryInterface>(
      'WlanQueryInterface',
    );
final _wlanFreeMemory = wlanapi
    .lookupFunction<_WlanFreeMemoryNative, _WlanFreeMemory>('WlanFreeMemory');

const _clientVersion = 2;
const _opcodeCurrentConnection = 7;
const _stateConnected = 1;

/// `WLAN_INTERFACE_INFO_LIST` / `WLAN_INTERFACE_INFO` layout, in bytes.
const _listItemsOffset = 8;
const _interfaceSize = 532;
const _interfaceStateOffset = 528;

/// `WLAN_CONNECTION_ATTRIBUTES`: `DOT11_SSID` sits after the state, mode and
/// the 256-WCHAR profile name.
const _ssidLengthOffset = 520;
const _ssidBytesOffset = 524;
const _ssidCapacity = 32;

const _ipifyUrl = 'https://api.ipify.org';
const _ipTimeout = Duration(seconds: 6);
const _httpOk = 200;

/// The SSID bytes as text; null when empty or out of range.
String? ssidFromBytes(List<int> bytes) {
  if (bytes.isEmpty || bytes.length > _ssidCapacity) return null;
  return utf8.decode(bytes, allowMalformed: true);
}

/// The SSID of the first connected Wi-Fi interface. Null when there is no
/// Wi-Fi, no connection, or Windows withholds it (location access denied).
String? currentSsid() {
  try {
    return using((arena) {
      final negotiated = arena<Uint32>();
      final handle = arena<IntPtr>();
      final opened = _wlanOpenHandle(
        _clientVersion,
        nullptr,
        negotiated,
        handle,
      );
      if (opened != errorSuccess) return null;
      try {
        return _firstConnectedSsid(arena, handle.value);
      } finally {
        _wlanCloseHandle(handle.value, nullptr);
      }
    });
  } catch (_) {
    return null;
  }
}

String? _firstConnectedSsid(Arena arena, int handle) {
  final list = arena<Pointer<Uint8>>();
  if (_wlanEnumInterfaces(handle, nullptr, list) != errorSuccess) return null;
  try {
    final count = list.value.cast<Uint32>().value;
    for (var index = 0; index < count; index++) {
      final info = list.value + _listItemsOffset + index * _interfaceSize;
      final state = (info + _interfaceStateOffset).cast<Uint32>().value;
      if (state != _stateConnected) continue;
      final ssid = _ssid(arena, handle, info);
      if (ssid != null) return ssid;
    }
    return null;
  } finally {
    _wlanFreeMemory(list.value);
  }
}

/// [guid] points at the interface's GUID, the first field of its info.
String? _ssid(Arena arena, int handle, Pointer<Uint8> guid) {
  final size = arena<Uint32>();
  final data = arena<Pointer<Uint8>>();
  final status = _wlanQueryInterface(
    handle,
    guid,
    _opcodeCurrentConnection,
    nullptr,
    size,
    data,
    nullptr,
  );
  if (status != errorSuccess) return null;
  try {
    final length = (data.value + _ssidLengthOffset).cast<Uint32>().value;
    if (length > _ssidCapacity) return null;
    return ssidFromBytes((data.value + _ssidBytesOffset).asTypedList(length));
  } finally {
    _wlanFreeMemory(data.value);
  }
}

/// The egress IP as api.ipify.org sees it; null on any failure.
Future<String?> publicIp(http.Client client) async {
  try {
    final response = await client.get(Uri.parse(_ipifyUrl)).timeout(_ipTimeout);
    if (response.statusCode != _httpOk) return null;
    final value = response.body.trim();
    return value.isEmpty ? null : value;
  } catch (_) {
    return null;
  }
}
