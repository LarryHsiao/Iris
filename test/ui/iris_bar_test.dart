import 'package:flutter/material.dart' show Icons;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iris/model/monitor_store.dart';
import 'package:iris/model/samples.dart';
import 'package:iris/model/settings.dart';
import 'package:iris/model/tile.dart';

import 'bar_harness.dart';

void main() {
  group('populated', () {
    testWidgets('shows the lyric, the gauges and the call chip', (
      tester,
    ) async {
      await pumpBar(tester, store: MonitorStore.demo(demoNow));

      expect(find.text('Somebody told me — The Killers'), findsOneWidget);
      expect(find.text('CPU'), findsOneWidget);
      expect(find.text('37'), findsOneWidget);
      expect(find.text('18°'), findsOneWidget);
      expect(find.text('1.2M'), findsOneWidget);
      expect(find.text('620 GB'), findsOneWidget);
      expect(find.text('Teams'), findsOneWidget);
      expect(find.byIcon(Icons.bolt), findsOneWidget);
      await unmount(tester);
    });

    testWidgets('hides tiles the settings leave out', (tester) async {
      final settings = Settings()..visibleTiles = {Tile.cpu};

      await pumpBar(
        tester,
        store: MonitorStore.demo(demoNow),
        settings: settings,
      );

      expect(find.text('CPU'), findsOneWidget);
      expect(find.text('MEM'), findsNothing);
      expect(find.text('18°'), findsNothing);
      await unmount(tester);
    });
  });

  group('empty', () {
    testWidgets('stands by with no track and nothing sampled', (tester) async {
      await pumpBar(tester, store: emptyStore(), settings: allTiles());

      expect(find.text('Standing by'), findsNothing);
      expect(find.text('09:30'), findsOneWidget);
      expect(find.text('Mon Dec 7'), findsOneWidget);
      expect(find.text('—'), findsWidgets);
      expect(find.text('BAT'), findsNothing);
      await unmount(tester);
    });

    testWidgets('reads "Standing by" when calendar and weather are off', (
      tester,
    ) async {
      final settings = Settings()..visibleTiles = {Tile.cpu};

      await pumpBar(tester, store: emptyStore(), settings: settings);

      expect(find.text('Standing by'), findsOneWidget);
      await unmount(tester);
    });

    testWidgets('fills the idle slot with the weather when it arrives', (
      tester,
    ) async {
      final store = emptyStore()
        ..weather = const WeatherSample(
          temperatureC: 18,
          code: 2,
          city: 'Taipei',
        );

      await pumpBar(tester, store: store);

      expect(find.text('A few clouds, 18°'), findsOneWidget);
      expect(find.text('Taipei · 09:30'), findsOneWidget);
      await unmount(tester);
    });
  });

  group('overflow', () {
    const longTitle =
        'An extraordinarily long lyric line that keeps going well past any '
        'sensible width, because some songs simply never stop — The Band';

    for (final width in [Settings.minWidth, Settings.maxWidth]) {
      for (final thin in [false, true]) {
        testWidgets('all tiles at $width px, thin: $thin, lays out cleanly', (
          tester,
        ) async {
          final store = MonitorStore.demo(demoNow)
            ..currentLine = longTitle
            ..calendarEvent = _meeting('Meeting $longTitle')
            ..calendarFollowUp = _meeting(
              'Follow-up $longTitle',
              inMinutes: 20,
            );
          final settings = allTiles()
            ..overlayWidth = width
            ..thinMode = thin;

          await pumpBar(tester, store: store, settings: settings);

          expect(tester.takeException(), isNull);
          // At 320 px every tile leaves the lyric side too narrow to draw.
          final expected = width == Settings.maxWidth
              ? findsOneWidget
              : findsNothing;
          expect(find.text(longTitle), expected);
          await unmount(tester);
        });
      }
    }

    for (final tile in Tile.values.where((tile) => tile.expandable)) {
      testWidgets('expanded ${tile.name} at 320 px lays out cleanly', (
        tester,
      ) async {
        final store = MonitorStore.demo(demoNow)
          ..calendarEvent = _meeting('Meeting $longTitle')
          ..wifiSsid = 'A very long wireless network name indeed'
          ..publicIp = '203.0.113.200'
          ..expandedTile = tile;
        for (var i = 0; i < 10; i++) {
          store.recordSystemSample();
        }
        final settings = allTiles()
          ..overlayWidth = Settings.minWidth
          ..showWiFiInfo = true;

        await pumpBar(tester, store: store, settings: settings);

        expect(tester.takeException(), isNull);
        await unmount(tester);
      });
    }

    testWidgets('a long lyric is ellipsised, never clipped bare', (
      tester,
    ) async {
      final store = MonitorStore.demo(demoNow)..currentLine = longTitle;

      await pumpBar(tester, store: store);

      final text = tester.widget<Text>(find.text(longTitle));
      expect(text.overflow, TextOverflow.ellipsis);
      expect(text.maxLines, 2);
      await unmount(tester);
    });

    testWidgets('thin mode holds the lyric to one line', (tester) async {
      final store = MonitorStore.demo(demoNow)..currentLine = longTitle;

      await pumpBar(
        tester,
        store: store,
        settings: Settings()..thinMode = true,
      );

      expect(tester.widget<Text>(find.text(longTitle)).maxLines, 1);
      expect(find.text('CPU'), findsNothing);
      await unmount(tester);
    });
  });

  group('expansion', () {
    testWidgets('clicking an expandable tile asks the host to expand it', (
      tester,
    ) async {
      final log = ActionLog();
      await pumpBar(
        tester,
        store: MonitorStore.demo(demoNow),
        actions: log.actions,
      );

      await tester.tap(find.text('37'));

      expect(log.expanded, [Tile.cpu]);
      await unmount(tester);
    });

    testWidgets('clicking a fixed tile asks nothing', (tester) async {
      final log = ActionLog();
      await pumpBar(
        tester,
        store: MonitorStore.demo(demoNow),
        actions: log.actions,
      );

      await tester.tap(find.byIcon(Icons.bolt));

      expect(log.expanded, isEmpty);
      await unmount(tester);
    });

    testWidgets('an expanded load tile swaps the lyric for its history', (
      tester,
    ) async {
      final store = MonitorStore.demo(demoNow);
      await pumpBar(tester, store: store);

      store.update(() => store.expandedTile = Tile.cpu);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('CPU 37%'), findsOneWidget);
      expect(find.text('Somebody told me — The Killers'), findsNothing);
      await unmount(tester);
    });

    testWidgets('an expanded disk tile lists free space per volume', (
      tester,
    ) async {
      final store = MonitorStore.demo(demoNow)..expandedTile = Tile.disk;

      await pumpBar(tester, store: store);

      expect(find.text('620 GB · Windows'), findsOneWidget);
      expect(find.text('180 GB · Data'), findsOneWidget);
      await unmount(tester);
    });

    testWidgets('an expanded weather tile adds air and pollen', (tester) async {
      final store = MonitorStore.demo(demoNow)..expandedTile = Tile.weather;

      await pumpBar(tester, store: store);

      expect(find.text('18° · Taipei'), findsOneWidget);
      expect(find.text('Air 42 (Mod) · Grass Low · Tree Mod'), findsOneWidget);
      await unmount(tester);
    });

    testWidgets('the artwork plays or pauses', (tester) async {
      final log = ActionLog();
      await pumpBar(
        tester,
        store: MonitorStore.demo(demoNow),
        actions: log.actions,
      );

      await tester.tap(find.byIcon(Icons.music_note));

      expect(log.playPauses, 1);
      await unmount(tester);
    });
  });

  group('banner', () {
    testWidgets('a joinable event chip opens its link', (tester) async {
      final log = ActionLog();
      final url = Uri.parse('https://teams.example/join');
      final store = MonitorStore.demo(demoNow)
        ..calendarEvent = _meeting('Standup', url: url);
      await pumpBar(
        tester,
        store: store,
        settings: allTiles(),
        actions: log.actions,
      );

      await tester.tap(find.text('Standup').first);

      expect(log.urls, [url]);
      await unmount(tester);
    });

    testWidgets('the call chip brings the call app forward', (tester) async {
      final log = ActionLog();
      await pumpBar(
        tester,
        store: MonitorStore.demo(demoNow),
        actions: log.actions,
      );

      await tester.tap(find.text('Teams'));

      expect(log.callActivations, 1);
      await unmount(tester);
    });
  });
}

/// An event under way since five minutes ago, or starting [inMinutes] ahead.
CalendarEventSample _meeting(String title, {int? inMinutes, Uri? url}) {
  final start = inMinutes == null
      ? demoNow.subtract(const Duration(minutes: 5))
      : demoNow.add(Duration(minutes: inMinutes));
  return CalendarEventSample(
    title: title,
    start: start,
    end: start.add(const Duration(minutes: 30)),
    joinUrl: url,
  );
}
