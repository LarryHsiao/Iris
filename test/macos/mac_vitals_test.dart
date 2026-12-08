import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iris/macos/mac_vitals.dart';
import 'package:iris/model/samples.dart';

const _system = {
  'id': 'A',
  'name': 'Macintosh HD',
  'free': 40,
  'total': 100,
  'system': true,
};
const _zeta = {
  'id': 'Z',
  'name': 'zeta',
  'free': 1,
  'total': 2,
  'system': false,
};
const _backup = {
  'id': 'B',
  'name': 'Backup',
  'free': 5,
  'total': 10,
  'system': false,
};
const _reply = {
  'cpu': 12.5,
  'memory': 60,
  'gpu': 7.0,
  'rx': 1024.0,
  'tx': 512.0,
  'battery': {'percent': 80.0, 'charging': true, 'present': true},
  'disks': [_zeta, _system, _backup],
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('iris/vitals');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  var calls = 0;

  void answer(Object? reply) {
    calls = 0;
    messenger.setMockMethodCallHandler(channel, (_) async {
      calls++;
      return reply;
    });
  }

  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  /// Reads once to start a refresh, then lets the reply land.
  Future<VitalsSnapshot> refreshed(MacVitals vitals) async {
    vitals.latest;
    await pumpEventQueue();
    return vitals.peek;
  }

  test('before any reply every reading is neutral', () {
    const expected = (cpu: 0.0, disks: 0, present: false);
    answer(_reply);
    final first = MacVitals().latest;
    expect((
      cpu: first.cpuPercent,
      disks: first.volumes.length,
      present: first.battery.isPresent,
    ), expected);
  });

  test('a reply becomes the next reading', () async {
    const expected = (cpu: 12.5, memory: 60.0, gpu: 7.0, rx: 1024.0, tx: 512.0);
    answer(_reply);
    final snapshot = await refreshed(MacVitals());
    expect((
      cpu: snapshot.cpuPercent,
      memory: snapshot.memoryPercent,
      gpu: snapshot.gpuPercent,
      rx: snapshot.network.rxBytesPerSec,
      tx: snapshot.network.txBytesPerSec,
    ), expected);
  });

  test('the battery is read with its charge', () async {
    const expected = (percent: 80.0, charging: true, present: true);
    answer(_reply);
    final battery = (await refreshed(MacVitals())).battery;
    expect((
      percent: battery.percent,
      charging: battery.isCharging,
      present: battery.isPresent,
    ), expected);
  });

  test('readings in one tick share one request', () async {
    const expected = 1;
    answer(_reply);
    final vitals = MacVitals();
    vitals.latest;
    vitals.latest;
    vitals.latest;
    await pumpEventQueue();
    expect(calls, expected);
  });

  test('the system disk leads, then the enabled ones by name', () async {
    const expected = ['Macintosh HD', 'Backup', 'zeta'];
    answer(_reply);
    final snapshot = await refreshed(MacVitals());
    final names = [
      for (final disk in snapshot.selected(const {'Z', 'B'})) disk.name,
    ];
    expect(names, expected);
  });

  test('a disk not enabled is left out, yet offered to the picker', () async {
    const expectedShown = ['Macintosh HD'];
    const expectedOffered = ['Backup', 'zeta'];
    answer(_reply);
    final snapshot = await refreshed(MacVitals());
    expect([
      for (final disk in snapshot.selected(const {})) disk.name,
    ], expectedShown);
    expect([for (final disk in snapshot.others) disk.name], expectedOffered);
  });

  test('a reply of the wrong shape leaves the readings neutral', () async {
    const expected = (cpu: 0.0, disks: 0);
    answer({'cpu': 'busy', 'disks': 'many', 'battery': 3});
    final snapshot = await refreshed(MacVitals());
    expect((
      cpu: snapshot.cpuPercent,
      disks: snapshot.volumes.length,
    ), expected);
    expect(snapshot.battery, BatterySample.absent);
  });

  test('a disk row missing a field is dropped', () async {
    const expected = 1;
    answer({
      'disks': [
        _system,
        {'id': 'X', 'name': 'broken'},
      ],
    });
    expect((await refreshed(MacVitals())).volumes.length, expected);
  });

  test('a reply that is no map leaves the readings neutral', () async {
    const expected = 0.0;
    answer(null);
    expect((await refreshed(MacVitals())).memoryPercent, expected);
  });

  test('a battery reported as not present reads as absent', () async {
    const expected = BatterySample.absent;
    answer({
      'battery': {'present': false, 'percent': 50.0},
    });
    expect((await refreshed(MacVitals())).battery, expected);
  });

  test('a battery with no charging flag reads as not charging', () async {
    const expected = false;
    answer({
      'battery': {'present': true, 'percent': 50.0},
    });
    expect((await refreshed(MacVitals())).battery.isCharging, expected);
  });

  test('disk rows that are no map, or lack a name, are dropped', () async {
    const expected = ['Macintosh HD'];
    answer({
      'disks': [
        'disk',
        {'id': 'X', 'name': 7, 'free': 1, 'total': 2},
        {'id': 9, 'name': 'nine', 'free': 1, 'total': 2},
        _system,
      ],
    });
    final snapshot = await refreshed(MacVitals());
    expect([for (final disk in snapshot.volumes) disk.name], expected);
  });

  test('a failing runner keeps the last good reading', () async {
    const expected = 12.5;
    answer(_reply);
    final vitals = MacVitals();
    await refreshed(vitals);
    messenger.setMockMethodCallHandler(
      channel,
      (_) async => throw PlatformException(code: 'no'),
    );
    expect((await refreshed(vitals)).cpuPercent, expected);
  });

  test('with no runner listening the readings stay neutral', () async {
    const expected = 0.0;
    expect((await refreshed(MacVitals())).cpuPercent, expected);
  });
}
