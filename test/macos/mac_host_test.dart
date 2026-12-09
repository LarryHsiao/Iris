import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iris/logic/claude_hook_installer.dart';
import 'package:iris/macos/mac_host.dart';
import 'package:iris/model/samples.dart';

const _sampled = {
  'cpu': 1.0,
  'memory': 2.0,
  'gpu': 3.0,
  'rx': 4.0,
  'tx': 5.0,
  'battery': {'present': true, 'percent': 6.0},
  'disks': [
    {'id': 'A', 'name': 'System', 'free': 1, 'total': 2, 'system': true},
    {'id': 'B', 'name': 'Other', 'free': 1, 'total': 2, 'system': false},
  ],
};

void main() {
  final host = MacHost(
    environment: const {'HOME': '/Users/someone'},
    executable: '/Apps/iris.app/Contents/MacOS/iris',
  );

  test('state is kept under Application Support', () {
    const expected = '/Users/someone/Library/Application Support/Iris';
    expect(host.stateDirectory(), expected);
  });

  test('without a home folder state falls back to a temporary one', () {
    final homeless = MacHost(environment: const {}, executable: '/x/y/z');
    final expected = '${Directory.systemTemp.path}/Iris';
    expect(homeless.stateDirectory(), expected);
  });

  test('assets are read from the app framework in the bundle', () {
    const expected =
        '/Apps/iris.app/Contents/Frameworks/App.framework/Resources/'
        'flutter_assets/assets/tray.png';
    expect(host.assetPath('tray.png'), expected);
  });

  test('with no runner to ask, the vitals read as empty', () {
    const expected = (percent: 0.0, disks: 0);
    expect((
      percent: host.cpuPercent() + host.memoryPercent() + host.gpuPercent(),
      disks: host.disks(const {}).length + host.otherDisks().length,
    ), expected);
    expect(host.battery(), BatterySample.absent);
  });

  test('the host hands on what the runner sampled', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    const expected = (
      cpu: 1.0,
      memory: 2.0,
      gpu: 3.0,
      rx: 4.0,
      tx: 5.0,
      battery: 6.0,
      shown: 1,
      offered: 1,
    );
    const channel = MethodChannel('iris/vitals');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (_) async => _sampled);
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    final live = MacHost(environment: const {}, executable: '/x/y/z')..prime();
    await pumpEventQueue();
    expect((
      cpu: live.cpuPercent(),
      memory: live.memoryPercent(),
      gpu: live.gpuPercent(),
      rx: live.network().rxBytesPerSec,
      tx: live.network().txBytesPerSec,
      battery: live.battery().percent,
      shown: live.disks(const {}).length,
      offered: live.otherDisks().length,
    ), expected);
  });

  test('the host reports the fullscreen app the runner saw', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    const expected = true;
    const channel = MethodChannel('iris/window');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (_) async => true);
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    final live = MacHost(environment: const {}, executable: '/x/y/z');
    live.isForegroundFullscreen();
    await pumpEventQueue();
    expect(live.isForegroundFullscreen(), expected);
  });

  test('the alert and the call app are asked of the runner', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    const expected = ['alert:null', 'activate:zoom.us'];
    const channel = MethodChannel('iris/window');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final asked = <String>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      asked.add('${call.method}:${call.arguments}');
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    host
      ..playAlert()
      ..bringForward('zoom.us');
    await pumpEventQueue();
    expect(asked, expected);
  });

  test('notifications are asked of the runner', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    const expected = [
      'allowNotifications:null',
      'notify:{title: Focus done, body: Time for a break.}',
    ];
    const channel = MethodChannel('iris/window');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final asked = <String>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      asked.add('${call.method}:${call.arguments}');
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    host
      ..allowNotifications()
      ..notify('Focus done', 'Time for a break.');
    await pumpEventQueue();
    expect(asked, expected);
  });

  test('an alert with no runner listening fails quietly', () async {
    // An uncaught error from the unanswered call would fail this test.
    expect(host.playAlert, returnsNormally);
    await pumpEventQueue();
  });

  test('the Claude hooks are installed as shell scripts', () {
    const expected = HookShell.bash;
    expect(host.hookShell, expected);
  });

  group('wifi name', () {
    TestWidgetsFlutterBinding.ensureInitialized();
    const channel = MethodChannel('iris/window');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

    tearDown(() => messenger.setMockMethodCallHandler(channel, null));

    test('is what the runner answers', () async {
      const expected = 'Home';
      messenger.setMockMethodCallHandler(channel, (_) async => expected);
      expect(await host.wifiSsid(), expected);
    });

    test('is none when the runner answers no name', () async {
      const String? expected = null;
      messenger.setMockMethodCallHandler(channel, (_) async => null);
      expect(await host.wifiSsid(), expected);
    });

    test('is none when the runner fails', () async {
      const String? expected = null;
      messenger.setMockMethodCallHandler(
        channel,
        (_) async => throw PlatformException(code: 'no'),
      );
      expect(await host.wifiSsid(), expected);
    });

    test('is none when no runner listens', () async {
      const String? expected = null;
      expect(await host.wifiSsid(), expected);
    });
  });

  group('window handle', () {
    TestWidgetsFlutterBinding.ensureInitialized();
    const channel = MethodChannel('iris/window');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

    tearDown(() => messenger.setMockMethodCallHandler(channel, null));

    Future<int> answered(Future<Object?> Function() reply) {
      messenger.setMockMethodCallHandler(channel, (_) => reply());
      return host.windowHandle();
    }

    test('is what the runner answers', () async {
      const expected = 4096;
      expect(await answered(() async => expected), expected);
    });

    test('is none when the runner answers nothing', () async {
      const expected = 0;
      expect(await answered(() async => null), expected);
    });

    test('is none when the runner fails', () async {
      const expected = 0;
      Future<Object?> fail() async => throw PlatformException(code: 'no');
      expect(await answered(fail), expected);
    });

    test('is none when no runner listens', () async {
      const expected = 0;
      expect(await host.windowHandle(), expected);
    });
  });
}
