import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:iris/model/monitor_store.dart';
import 'package:iris/model/samples.dart';
import 'package:iris/model/settings.dart';
import 'package:iris/model/tile.dart';
import 'package:iris/ui/bar_layout.dart';
import 'package:iris/ui/regions.dart';

import 'bar_harness.dart';

void main() {
  group('mergeRegions', () {
    test('keeps apart rectangles that do not overlap', () {
      const a = Rect.fromLTWH(0, 0, 10, 10);
      const b = Rect.fromLTWH(20, 0, 10, 10);
      final expected = [a, b];

      expect(mergeRegions([a, b]), expected);
    });

    test('joins overlapping rectangles into their bounds', () {
      const a = Rect.fromLTWH(0, 0, 10, 10);
      const b = Rect.fromLTWH(5, 5, 10, 10);
      final expected = [const Rect.fromLTWH(0, 0, 15, 15)];

      expect(mergeRegions([a, b]), expected);
    });

    test('keeps joining when a merge reaches a third rectangle', () {
      const a = Rect.fromLTWH(0, 0, 10, 10);
      const b = Rect.fromLTWH(8, 8, 10, 10);
      const c = Rect.fromLTWH(16, 0, 4, 4);
      final expected = [const Rect.fromLTWH(0, 0, 20, 18)];

      expect(mergeRegions([a, c, b]), expected);
    });

    test('drops empty rectangles and answers empty for none', () {
      final expected = <Rect>[];

      expect(mergeRegions([Rect.zero]), expected);
      expect(mergeRegions(const []), expected);
    });
  });

  group('IrisBar.onRegions', () {
    testWidgets('reports the bar and the call chip apart', (tester) async {
      final reports = <List<Rect>>[];
      final settings = Settings();
      const barTop = BarLayout.bannerHeight + BarLayout.bannerSpacing;
      final expectedBar = Rect.fromLTWH(
        0,
        barTop,
        settings.overlayWidth,
        BarLayout.fullBarHeight,
      );

      await pumpBar(
        tester,
        store: MonitorStore.demo(demoNow),
        settings: settings,
        onRegions: reports.add,
      );
      await tester.pump();

      expect(reports, hasLength(1));
      final regions = reports.single;
      expect(regions, hasLength(2));
      expect(regions.first, expectedBar);
      final chip = regions[1];
      expect(chip.left, 8);
      expect(chip.top, greaterThanOrEqualTo(0));
      expect(chip.bottom, lessThanOrEqualTo(BarLayout.bannerHeight + 0.5));
      _expectDisjoint(regions);
      await unmount(tester);
    });

    testWidgets('reports only the bar when no chip stands', (tester) async {
      final reports = <List<Rect>>[];
      final store = MonitorStore.demo(demoNow)..call = CallState.idle;
      final expected = [
        const Rect.fromLTWH(0, 18, 384, BarLayout.fullBarHeight),
      ];

      await pumpBar(tester, store: store, onRegions: reports.add);

      expect(reports.single, expected);
      await unmount(tester);
    });

    testWidgets('reports again only when the regions change', (tester) async {
      final reports = <List<Rect>>[];
      final store = MonitorStore.demo(demoNow);
      await pumpBar(tester, store: store, onRegions: reports.add);

      store.update(() => store.cpuPercent = 90);
      await tester.pump();
      expect(reports, hasLength(1));

      store.update(() => store.call = CallState.idle);
      await tester.pump();
      expect(reports, hasLength(2));
      expect(reports.last, hasLength(1));
      await unmount(tester);
    });

    testWidgets('the spectrum above absorbs the chips laid over it', (
      tester,
    ) async {
      final reports = <List<Rect>>[];
      final settings = Settings()
        ..showSpectrum = true
        ..spectrumPosition = SpectrumPosition.above;
      final store = MonitorStore.demo(demoNow)
        ..spectrumLastActiveAt = DateTime.now();
      final top = BarLayout.topExtra(settings);
      final expected = [
        Rect.fromLTWH(0, top, 384, BarLayout.fullBarHeight),
        const Rect.fromLTWH(8, 0, 368, BarLayout.spectrumStripHeight),
      ];

      await pumpBar(
        tester,
        store: store,
        settings: settings,
        onRegions: reports.add,
      );

      expect(reports.last, expected);
      await unmount(tester);
    });

    testWidgets('the spectrum below is reported beneath the bar', (
      tester,
    ) async {
      final reports = <List<Rect>>[];
      final settings = Settings()
        ..showSpectrum = true
        ..spectrumPosition = SpectrumPosition.below
        ..visibleTiles = {Tile.cpu};
      final store = MonitorStore.demo(demoNow)
        ..call = CallState.idle
        ..spectrumLastActiveAt = DateTime.now();
      const barBottom = 18 + BarLayout.fullBarHeight;
      final expected = [
        const Rect.fromLTWH(0, 18, 384, BarLayout.fullBarHeight),
        const Rect.fromLTWH(
          8,
          barBottom + BarLayout.spectrumStripSpacing,
          368,
          BarLayout.spectrumStripHeight,
        ),
      ];

      await pumpBar(
        tester,
        store: store,
        settings: settings,
        onRegions: reports.add,
      );

      expect(reports.last, expected);
      await unmount(tester);
    });
  });
}

void _expectDisjoint(List<Rect> regions) {
  for (var i = 0; i < regions.length; i++) {
    for (var j = i + 1; j < regions.length; j++) {
      expect(regions[i].overlaps(regions[j]), isFalse);
    }
  }
}
