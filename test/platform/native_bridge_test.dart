import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iris/platform/native_bridge.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel(NativeBridge.channelName);
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final bridge = NativeBridge();
  final calls = <String>[];

  void answer(Object? Function(MethodCall call) reply) {
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call.method);
      return reply(call);
    });
  }

  void fail() {
    messenger.setMockMethodCallHandler(channel, (call) async {
      throw PlatformException(code: 'boom');
    });
  }

  setUp(calls.clear);
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  group('track', () {
    test('decodes every field the runner sends', () async {
      const expected = (
        id: 'The KillersSomebody Told Me',
        title: 'Somebody Told Me',
        artist: 'The Killers',
        position: 42.5,
        duration: 197.0,
        isPlaying: true,
        artwork: [1, 2, 3],
      );
      answer(
        (_) => {
          'id': expected.id,
          'title': expected.title,
          'artist': expected.artist,
          'position': expected.position,
          'duration': expected.duration,
          'isPlaying': expected.isPlaying,
          'artwork': Uint8List.fromList(expected.artwork),
        },
      );

      final track = await bridge.track();

      expect(track!.id, expected.id);
      expect(track.title, expected.title);
      expect(track.artist, expected.artist);
      expect(track.positionSeconds, expected.position);
      expect(track.durationSeconds, expected.duration);
      expect(track.isPlaying, expected.isPlaying);
      expect(track.artwork, expected.artwork);
    });

    test('leaves artwork null when the runner sends none', () async {
      const expected = null;
      answer(
        (_) => {
          'id': 'ab',
          'title': 'b',
          'artist': 'a',
          'position': 0,
          'duration': 0,
          'isPlaying': false,
          'artwork': null,
        },
      );

      final track = await bridge.track();

      expect(track!.artwork, expected);
    });

    test('is null when Spotify has no session', () async {
      const expected = null;
      answer((_) => null);

      expect(await bridge.track(), expected);
    });

    test('is null when a field is missing or mistyped', () async {
      const expected = null;
      answer((_) => {'id': 'x', 'title': 'x', 'artist': 'x', 'position': 'x'});

      expect(await bridge.track(), expected);
    });

    test('is null on a platform failure', () async {
      const expected = null;
      fail();

      expect(await bridge.track(), expected);
    });

    test('is null when no runner answers the channel', () async {
      const expected = null;

      expect(await bridge.track(), expected);
    });
  });

  group('playPause', () {
    test('reaches the runner', () async {
      const expected = ['playPause'];
      answer((_) => null);

      await bridge.playPause();

      expect(calls, expected);
    });

    test('swallows a platform failure', () async {
      fail();

      await expectLater(bridge.playPause(), completes);
    });
  });

  group('audio', () {
    test('decodes rate and samples', () async {
      const expected = (sampleRate: 48000, samples: [0.25, -0.5, 0.0]);
      answer(
        (_) => {
          'sampleRate': expected.sampleRate,
          'samples': Float32List.fromList(expected.samples),
        },
      );

      final audio = await bridge.readAudio();

      expect(audio!.sampleRate, expected.sampleRate);
      expect(audio.samples, expected.samples);
    });

    test('keeps an empty sample list as silence', () async {
      const expected = <double>[];
      answer((_) => {'sampleRate': 48000, 'samples': Float32List(0)});

      final audio = await bridge.readAudio();

      expect(audio!.samples, expected);
    });

    test('is null when capture is not running', () async {
      const expected = null;
      answer((_) => null);

      expect(await bridge.readAudio(), expected);
    });

    test('is null when samples are not numbers', () async {
      const expected = null;
      answer(
        (_) => {
          'sampleRate': 48000,
          'samples': ['a'],
        },
      );

      expect(await bridge.readAudio(), expected);
    });

    test('is null on a platform failure', () async {
      const expected = null;
      fail();

      expect(await bridge.readAudio(), expected);
    });

    test('startAudio reports whether the device opened', () async {
      const expected = true;
      answer((_) => true);

      expect(await bridge.startAudio(), expected);
    });

    test('startAudio is false on a platform failure', () async {
      const expected = false;
      fail();

      expect(await bridge.startAudio(), expected);
    });

    test('stopAudio swallows a missing runner', () async {
      await expectLater(bridge.stopAudio(), completes);
    });
  });

  group('key counter', () {
    test('passes the count through', () async {
      const expected = 1234;
      answer((call) => call.method == 'keyCount' ? expected : true);

      expect(await bridge.keyCount(), expected);
    });

    test('count is zero on a platform failure', () async {
      const expected = 0;
      fail();

      expect(await bridge.keyCount(), expected);
    });

    test('count is zero when the reply is not an int', () async {
      const expected = 0;
      answer((_) => 'many');

      expect(await bridge.keyCount(), expected);
    });

    test('start reports the hook state and stop reaches the runner', () async {
      const expected = ['startKeyCounter', 'stopKeyCounter'];
      answer((_) => true);

      final started = await bridge.startKeyCounter();
      await bridge.stopKeyCounter();

      expect(started, isTrue);
      expect(calls, expected);
    });

    test('start is false when no runner answers', () async {
      const expected = false;

      expect(await bridge.startKeyCounter(), expected);
    });
  });
}
