import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:iris/model/samples.dart';
import 'package:iris/logic/public_ip.dart';
import 'package:iris/windows/battery.dart';
import 'package:iris/windows/call_monitor.dart';
import 'package:iris/windows/cpu.dart';
import 'package:iris/windows/disks.dart';
import 'package:iris/windows/fullscreen.dart';
import 'package:iris/windows/gpu.dart';
import 'package:iris/windows/memory.dart';
import 'package:iris/windows/network.dart';
import 'package:iris/windows/wifi.dart';

DiskVolume _volume(String id, {bool isSystem = false}) => DiskVolume(
  id: id,
  name: id,
  freeBytes: 1,
  totalBytes: 2,
  isSystem: isSystem,
);

void main() {
  group('cpu busyPercent', () {
    test('busy share of elapsed time', () {
      const previous = CpuTimes(idle: 100, kernel: 200, user: 100);
      const current = CpuTimes(idle: 160, kernel: 300, user: 200);
      const expected = 70.0; // 200 elapsed, 60 idle
      expect(busyPercent(previous, current), closeTo(expected, 1e-9));
    });

    test('no elapsed time reads as idle', () {
      const times = CpuTimes(idle: 1, kernel: 2, user: 3);
      const expected = 0.0;
      expect(busyPercent(times, times), expected);
    });

    test('counters going backwards read as idle', () {
      const previous = CpuTimes(idle: 500, kernel: 900, user: 100);
      const current = CpuTimes(idle: 400, kernel: 1000, user: 200);
      const expected = 0.0;
      expect(busyPercent(previous, current), expected);
    });
  });

  group('memory usedPercent', () {
    test('total minus available', () {
      const expected = 75.0;
      expect(usedPercent(totalBytes: 400, availableBytes: 100), expected);
    });

    test('zero total reads as 0', () {
      const expected = 0.0;
      expect(usedPercent(totalBytes: 0, availableBytes: 0), expected);
    });
  });

  group('battery batteryFromStatus', () {
    test('charging battery', () {
      const expected = (percent: 80.0, charging: true, present: true);
      final sample = batteryFromStatus(flag: 8 | 1, percent: 80);
      expect((
        percent: sample.percent,
        charging: sample.isCharging,
        present: sample.isPresent,
      ), expected);
    });

    test('discharging battery', () {
      const expected = false;
      expect(batteryFromStatus(flag: 0, percent: 40).isCharging, expected);
    });

    test('desktop without battery is absent', () {
      const expected = BatterySample.absent;
      expect(batteryFromStatus(flag: 128, percent: 255), same(expected));
    });

    test('unknown status is absent', () {
      const expected = BatterySample.absent;
      expect(batteryFromStatus(flag: 255, percent: 50), same(expected));
    });
  });

  group('disks', () {
    test('driveIds decodes the logical drive mask', () {
      const expected = ['A:', 'C:', 'D:', 'Z:'];
      expect(driveIds(1 | 4 | 8 | (1 << 25)), expected);
    });

    test('driveIds of an empty mask is empty', () {
      const expected = <String>[];
      expect(driveIds(0), expected);
    });

    test('system first, then enabled others by letter', () {
      final volumes = [
        _volume('E:'),
        _volume('D:'),
        _volume('F:'),
        _volume('C:', isSystem: true),
      ];
      const expected = ['C:', 'D:', 'E:'];
      final selected = selectVolumes(volumes, {'E:', 'D:', 'X:'});
      expect([for (final volume in selected) volume.id], expected);
    });

    test('nothing enabled leaves the system volume alone', () {
      final volumes = [_volume('D:'), _volume('C:', isSystem: true)];
      const expected = ['C:'];
      final selected = selectVolumes(volumes, const {});
      expect([for (final volume in selected) volume.id], expected);
    });
  });

  group('network', () {
    test('only up, hardware, non-filter, non-loopback rows count', () {
      const ethernet = 6;
      const loopback = 24;
      const up = 1;
      const down = 2;
      const expected = [true, false, false, false, false];
      final actual = [
        isCountedInterface(type: ethernet, flags: 0x01 | 0x04, operStatus: up),
        isCountedInterface(type: ethernet, flags: 0x01 | 0x02, operStatus: up),
        isCountedInterface(type: ethernet, flags: 0x00, operStatus: up),
        isCountedInterface(type: ethernet, flags: 0x01, operStatus: down),
        isCountedInterface(type: loopback, flags: 0x01, operStatus: up),
      ];
      expect(actual, expected);
    });

    test('rate sums interfaces present in both snapshots', () {
      const previous = [
        InterfaceCounters(luid: 1, rxBytes: 1000, txBytes: 100),
        InterfaceCounters(luid: 2, rxBytes: 500, txBytes: 50),
      ];
      const current = [
        InterfaceCounters(luid: 1, rxBytes: 3000, txBytes: 300),
        InterfaceCounters(luid: 2, rxBytes: 1500, txBytes: 150),
        InterfaceCounters(luid: 3, rxBytes: 99999, txBytes: 99999),
      ];
      const expected = (rx: 1500.0, tx: 150.0);
      final rate = networkRate(previous, current, const Duration(seconds: 2));
      expect((rx: rate.rxBytesPerSec, tx: rate.txBytesPerSec), expected);
    });

    test('a counter reset adds nothing', () {
      const previous = [InterfaceCounters(luid: 1, rxBytes: 900, txBytes: 9)];
      const current = [InterfaceCounters(luid: 1, rxBytes: 100, txBytes: 1)];
      const expected = (rx: 0.0, tx: 0.0);
      final rate = networkRate(previous, current, const Duration(seconds: 1));
      expect((rx: rate.rxBytesPerSec, tx: rate.txBytesPerSec), expected);
    });

    test('no elapsed time is a zero rate', () {
      const rows = [InterfaceCounters(luid: 1, rxBytes: 1, txBytes: 1)];
      const expected = 0.0;
      expect(networkRate(rows, rows, Duration.zero).rxBytesPerSec, expected);
    });
  });

  group('gpu gpuUtilization', () {
    const engine3d = 'luid_0x00000000_0x0000D1F3_phys_0_eng_0_engtype_3D';
    const engineVideo =
        'luid_0x00000000_0x0000D1F3_phys_0_eng_4_engtype_VideoDecode';

    test('sums processes per engine, then takes the busiest', () {
      final instances = {
        'pid_10_$engine3d': 20.0,
        'pid_11_$engine3d': 15.0,
        'pid_12_$engineVideo': 30.0,
      };
      const expected = 35.0;
      expect(gpuUtilization(instances), expected);
    });

    test('clamps an over-full engine to 100', () {
      final instances = {'pid_1_$engine3d': 70.0, 'pid_2_$engine3d': 60.0};
      const expected = 100.0;
      expect(gpuUtilization(instances), expected);
    });

    test('no instances, or unparseable names, read as 0', () {
      const expected = 0.0;
      expect(gpuUtilization(const {}), expected);
      expect(gpuUtilization(const {'_Total': 50.0}), expected);
    });
  });

  group('fullscreen', () {
    const monitor = (left: 0, top: 0, right: 1920, bottom: 1080);

    test('a window covering the monitor is fullscreen', () {
      const expected = true;
      expect(
        coversMonitor(monitor, monitor, maximizedWithCaption: false),
        expected,
      );
    });

    test('a smaller window is not', () {
      const window = (left: 0, top: 0, right: 1920, bottom: 1040);
      const expected = false;
      expect(
        coversMonitor(window, monitor, maximizedWithCaption: false),
        expected,
      );
    });

    test('a maximized titled window over an auto-hide taskbar is not', () {
      const window = (left: -8, top: -8, right: 1928, bottom: 1088);
      const expected = false;
      expect(
        coversMonitor(window, monitor, maximizedWithCaption: true),
        expected,
      );
    });

    test('desktop and taskbar classes are shell', () {
      const expected = [true, true, true, false];
      final actual = [
        for (final name in ['Progman', 'WorkerW', 'Shell_TrayWnd', 'Chrome'])
          isShellClass(name),
      ];
      expect(actual, expected);
    });
  });

  group('call monitor', () {
    test('in use means started and not stopped', () {
      const expected = [true, false, false];
      final actual = [
        isMicrophoneInUse(start: 5, stop: 0),
        isMicrophoneInUse(start: 5, stop: 6),
        isMicrophoneInUse(start: 0, stop: 0),
      ];
      expect(actual, expected);
    });

    test('desktop paths match by executable name', () {
      const expected = ['Zoom', 'Teams', 'Discord', browserCallLabel, null];
      final actual = [
        for (final path in [
          r'C:#Users#me#AppData#Roaming#Zoom#bin#Zoom.exe',
          r'C:#Program Files (x86)#Microsoft#Teams#current#Teams.exe',
          r'C:#Users#me#AppData#Local#Discord#app-1.0#Discord.exe',
          r'C:#Program Files#Google#Chrome#Application#chrome.exe',
          r'C:#Tools#pipeline.exe',
        ])
          matchCallApp(MicrophoneUse(path, packaged: false))?.label,
      ];
      expect(actual, expected);
    });

    test('packaged apps match by family name prefix', () {
      const expected = ['Teams', 'Skype', null];
      final actual = [
        for (final family in [
          'MSTeams_8wekyb3d8bbwe',
          'Microsoft.SkypeApp_kzf8qxf38zg5c',
          'Microsoft.WindowsSoundRecorder_8wekyb3d8bbwe',
        ])
          matchCallApp(MicrophoneUse(family, packaged: true))?.label,
      ];
      expect(actual, expected);
    });

    test('a call app wins over a browser', () {
      const uses = [
        MicrophoneUse(r'C:#Chrome#chrome.exe', packaged: false),
        MicrophoneUse(r'C:#Zoom#bin#Zoom.exe', packaged: false),
      ];
      const expected = (label: 'Zoom', process: 'Zoom.exe');
      final state = callStateFor(uses, {'chrome.exe', 'zoom.exe'});
      expect((label: state.appName, process: state.processName), expected);
    });

    test('a browser alone is a browser call', () {
      const uses = [MicrophoneUse(r'C:#Edge#msedge.exe', packaged: false)];
      const expected = browserCallLabel;
      expect(callStateFor(uses, {'msedge.exe'}).appName, expected);
    });

    test('a stale entry whose process is gone is ignored', () {
      const uses = [MicrophoneUse(r'C:#Zoom#Zoom.exe', packaged: false)];
      const expected = false;
      expect(callStateFor(uses, {'explorer.exe'}).inCall, expected);
    });

    test('packaged Teams resolves to its running executable', () {
      const uses = [MicrophoneUse('MSTeams_8wekyb3d8bbwe', packaged: true)];
      const expected = 'ms-teams.exe';
      expect(callStateFor(uses, {'ms-teams.exe'}).processName, expected);
    });

    test('an unreadable process list skips no entry', () {
      const uses = [MicrophoneUse(r'C:#Slack#slack.exe', packaged: false)];
      const expected = 'Slack';
      expect(callStateFor(uses, null).appName, expected);
    });

    test('a non-call app is idle', () {
      const uses = [
        MicrophoneUse(r'C:#Audacity#audacity.exe', packaged: false),
      ];
      const expected = CallState.idle;
      expect(callStateFor(uses, {'audacity.exe'}), same(expected));
    });
  });

  group('wifi', () {
    test('ssid bytes decode as UTF-8', () {
      const expected = 'Café';
      expect(ssidFromBytes([0x43, 0x61, 0x66, 0xC3, 0xA9]), expected);
    });

    test('empty or oversized ssid is null', () {
      const String? expected = null;
      expect(ssidFromBytes(const []), expected);
      expect(ssidFromBytes(List.filled(33, 0x41)), expected);
    });

    test('publicIp trims the body', () async {
      final client = MockClient((_) async => http.Response('1.2.3.4\n', 200));
      const expected = '1.2.3.4';
      expect(await publicIp(client), expected);
    });

    test('publicIp is null on an error status', () async {
      final client = MockClient((_) async => http.Response('nope', 503));
      const String? expected = null;
      expect(await publicIp(client), expected);
    });

    test('publicIp is null when the request throws', () async {
      final client = MockClient((_) async => throw http.ClientException('x'));
      const String? expected = null;
      expect(await publicIp(client), expected);
    });
  });
}
