import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iris/macos/mac_fullscreen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('iris/window');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  var calls = 0;

  void answer(Future<Object?> Function() reply) {
    calls = 0;
    messenger.setMockMethodCallHandler(channel, (call) {
      if (call.method == 'fullscreen') calls++;
      return reply();
    });
  }

  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  /// Reads once to start a request, lets the reply land, then reads again.
  Future<bool> second(MacFullscreen fullscreen) async {
    fullscreen.latest;
    await pumpEventQueue();
    return fullscreen.latest;
  }

  test('before any reply nothing is taken to be fullscreen', () {
    const expected = false;
    answer(() async => true);
    expect(MacFullscreen().latest, expected);
  });

  test('a reply becomes the next reading', () async {
    const expected = true;
    answer(() async => true);
    expect(await second(MacFullscreen()), expected);
  });

  test('a reply that is no flag reads as not fullscreen', () async {
    const expected = false;
    answer(() async => 'yes');
    expect(await second(MacFullscreen()), expected);
  });

  test('a failing runner keeps the last reading', () async {
    const expected = true;
    answer(() async => true);
    final fullscreen = MacFullscreen();
    await second(fullscreen);
    answer(() async => throw PlatformException(code: 'no'));
    expect(await second(fullscreen), expected);
  });

  test('with no runner listening nothing is fullscreen', () async {
    const expected = false;
    expect(await second(MacFullscreen()), expected);
  });

  test('readings in one tick share one request', () async {
    const expected = 1;
    answer(() async => false);
    final fullscreen = MacFullscreen();
    fullscreen.latest;
    fullscreen.latest;
    await pumpEventQueue();
    expect(calls, expected);
  });
}
