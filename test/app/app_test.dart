import 'dart:async';
import 'dart:io';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:iris/app/media_feed.dart';
import 'package:iris/app/outline.dart';
import 'package:iris/app/saved_state.dart';
import 'package:iris/app/typing_feed.dart';
import 'package:iris/logic/lyrics.dart';
import 'package:iris/model/monitor_store.dart';
import 'package:iris/model/samples.dart';
import 'package:iris/model/settings.dart';
import 'package:iris/model/tile.dart';
import 'package:iris/platform/native_bridge.dart';

class FakeBridge implements NativeBridge {
  TrackSample? current;
  int keys = 0;
  bool counting = false;
  int audioStops = 0;
  Completer<void>? startGate;

  @override
  Future<TrackSample?> track() async => current;

  @override
  Future<int> keyCount() async => keys;

  @override
  Future<bool> startKeyCounter() async {
    counting = true;
    await startGate?.future;
    return true;
  }

  @override
  Future<void> stopKeyCounter() async => counting = false;

  @override
  Future<void> playPause() async {}

  @override
  Future<bool> startAudio() async => false;

  @override
  Future<void> stopAudio() async => audioStops++;

  @override
  Future<({int sampleRate, List<double> samples})?> readAudio() async => null;
}

const song = TrackSample(
  id: 'a|b',
  title: 'Song',
  artist: 'Band',
  positionSeconds: 30,
  durationSeconds: 120,
  isPlaying: true,
);

void main() {
  group('outlineOf', () {
    test('no rectangles give no polygon', () {
      const expected = <Offset>[];
      expect(outlineOf(const [Rect.zero]), expected);
    });

    test('a second rectangle is bridged back to the first corner', () {
      const expected = 11;
      final points = outlineOf(const [
        Rect.fromLTWH(0, 20, 100, 50),
        Rect.fromLTWH(8, 0, 30, 14),
      ]);
      expect(points.length, expected);
      expect(points.last, const Offset(0, 20));
    });
  });

  group('StateFile', () {
    late Directory folder;
    setUp(() => folder = Directory.systemTemp.createTempSync('iris'));
    tearDown(() => folder.deleteSync(recursive: true));

    StateFile file() =>
        StateFile(File('${folder.path}${Platform.pathSeparator}state.json'));

    test('the standard file is state.json inside the given folder', () {
      final expected = '${folder.path}${Platform.pathSeparator}state.json';
      expect(StateFile.inDirectory(folder.path).file.path, expected);
    });

    test('an absent file yields defaults', () {
      const expected = 384.0;
      expect(file().load().settings.overlayWidth, expected);
    });

    test('a damaged file yields defaults', () {
      const expected = 384.0;
      file().file.writeAsStringSync('{not json');
      expect(file().load().settings.overlayWidth, expected);
    });

    test('what is saved is loaded again', () {
      const expected = Offset(12, 34);
      final settings = Settings()
        ..thinMode = true
        ..setVisible(Tile.typing, true);
      file().save(
        SavedState(settings: settings, position: expected, typingBest: 90),
      );
      final loaded = file().load();
      expect(loaded.position, expected);
      expect(loaded.typingBest, 90);
      expect(loaded.settings.thinMode, isTrue);
      expect(loaded.settings.isVisible(Tile.typing), isTrue);
    });

    test('a tile and a key that no longer exist are passed over', () {
      const expected = {Tile.cpu};
      file().file.writeAsStringSync(
        '{"settings": {"thinMode": true, "claudeHooksRoot": "~/.claude", '
        '"visibleTiles": ["claude", "cpu"], '
        '"tileOrder": ["claude", "cpu"]}}',
      );
      final loaded = file().load().settings;
      expect(loaded.visibleTiles, expected);
      expect(loaded.tileOrder.first, Tile.cpu);
      expect(loaded.thinMode, isTrue);
    });
  });

  group('MediaFeed', () {
    final lyrics = LyricsClient(
      MockClient((_) async => http.Response('', 404)),
    );

    test('without lyrics the line names artist and title', () async {
      const expected = 'Band — Song';
      final store = MonitorStore();
      final bridge = FakeBridge()..current = song;
      await MediaFeed(store, bridge, lyrics).pollTrack();
      expect(store.currentLine, expected);
      expect(store.progress, 0.25);
    });

    test('the bar clears only after repeated misses', () async {
      final store = MonitorStore();
      final bridge = FakeBridge()..current = song;
      final feed = MediaFeed(store, bridge, lyrics);
      await feed.pollTrack();
      bridge.current = null;
      for (var i = 1; i < MediaFeed.missingThreshold; i++) {
        await feed.pollTrack();
      }
      expect(store.hasTrack, isTrue);
      await feed.pollTrack();
      expect(store.hasTrack, isFalse);
    });
  });

  group('switching a source off', () {
    test('the key counter stops even while its start is pending', () async {
      const expected = false;
      final bridge = FakeBridge()..startGate = Completer<void>();
      final feed = TypingFeed(MonitorStore(), bridge, best: 0);
      final on = feed.apply(Settings()..setVisible(Tile.typing, true));
      await feed.apply(Settings());
      bridge.startGate!.complete();
      await on;
      expect(bridge.counting, expected);
    });

    test('audio is stopped even when it never started', () async {
      const expected = 1;
      final bridge = FakeBridge();
      final feed = MediaFeed(
        MonitorStore(),
        bridge,
        LyricsClient(MockClient((_) async => http.Response('', 404))),
      );
      await feed.apply(Settings()..showSpectrum = false);
      expect(bridge.audioStops, expected);
      await feed.dispose();
    });
  });

  test('focus settings from a hand-edited file are held in range', () {
    const expected = (focus: 5.0, rest: 30.0, repeats: 1);
    final loaded = Settings.fromJson({
      'focusMinutes': 0,
      'restMinutes': 100000,
      'focusSoundRepeatCount': -4,
    });
    expect((
      focus: loaded.focusMinutes,
      rest: loaded.restMinutes,
      repeats: loaded.focusSoundRepeatCount,
    ), expected);
  });

  group('TypingFeed', () {
    test('key presses become a pace and a new best is reported', () async {
      final store = MonitorStore();
      final bridge = FakeBridge();
      final bests = <double>[];
      final feed = TypingFeed(store, bridge, best: 0, onBest: bests.add);
      final start = DateTime(2026, 1, 1);
      for (var second = 0; second <= 6; second++) {
        bridge.keys += 5;
        await feed.poll(start.add(Duration(seconds: second)));
      }
      expect(store.typingWpm, isNotNull);
      expect(bests, isNotEmpty);
    });
  });
}
