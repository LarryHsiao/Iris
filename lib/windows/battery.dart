import 'dart:ffi';

import 'package:ffi/ffi.dart';

import '../model/samples.dart';
import 'native.dart';

/// `SYSTEM_POWER_STATUS`.
final class _SystemPowerStatus extends Struct {
  @Uint8()
  external int acLineStatus;
  @Uint8()
  external int batteryFlag;
  @Uint8()
  external int batteryLifePercent;
  @Uint8()
  external int systemStatusFlag;
  @Uint32()
  external int batteryLifeTime;
  @Uint32()
  external int batteryFullLifeTime;
}

typedef _GetSystemPowerStatusNative = Int32 Function(
  Pointer<_SystemPowerStatus>,
);
typedef _GetSystemPowerStatus = int Function(Pointer<_SystemPowerStatus>);

final _getSystemPowerStatus = kernel32
    .lookupFunction<_GetSystemPowerStatusNative, _GetSystemPowerStatus>(
      'GetSystemPowerStatus',
    );

const _flagCharging = 8;
const _flagNoBattery = 128;
const _flagUnknown = 255;
const _percentUnknown = 255;

/// Reads the raw `SYSTEM_POWER_STATUS` bytes into a sample. A desktop with
/// no battery, or a status Windows cannot determine, reads as absent.
BatterySample batteryFromStatus({required int flag, required int percent}) {
  final unknown = flag == _flagUnknown || percent == _percentUnknown;
  if (unknown || flag & _flagNoBattery != 0) return BatterySample.absent;
  return BatterySample(
    percent: percent.clamp(0, 100).toDouble(),
    isCharging: flag & _flagCharging != 0,
    isPresent: true,
  );
}

/// The system battery, or [BatterySample.absent].
BatterySample batterySample() {
  try {
    return using((arena) {
      final status = arena<_SystemPowerStatus>();
      if (_getSystemPowerStatus(status) == 0) return BatterySample.absent;
      return batteryFromStatus(
        flag: status.ref.batteryFlag,
        percent: status.ref.batteryLifePercent,
      );
    });
  } catch (_) {
    return BatterySample.absent;
  }
}
