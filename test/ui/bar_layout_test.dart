import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:iris/model/settings.dart';
import 'package:iris/model/tile.dart';
import 'package:iris/ui/bar_layout.dart';
import 'package:iris/ui/formats.dart';

void main() {
  group('BarLayout.size', () {
    test('a full bar carries the banner strip above', () {
      const expected = Size(384, 56 + 14 + 4);

      expect(BarLayout.size(Settings()), expected);
    });

    test('a thin bar is 30 px tall', () {
      const expected = Size(384, 30 + 14 + 4);

      expect(BarLayout.size(Settings()..thinMode = true), expected);
    });

    test('a spectrum above replaces the banner strip', () {
      final settings = Settings()
        ..showSpectrum = true
        ..spectrumPosition = SpectrumPosition.above;
      const expected = Size(384, 56 + 56 * 2 / 3 + 4);

      expect(BarLayout.size(settings), expected);
    });

    test('a spectrum below adds a strip beneath', () {
      final settings = Settings()
        ..showSpectrum = true
        ..spectrumPosition = SpectrumPosition.below;
      const expected = Size(384, 14 + 4 + 56 + 56 * 2 / 3 + 2);

      expect(BarLayout.size(settings), expected);
    });

    test('a spectrum behind adds nothing', () {
      final settings = Settings()..showSpectrum = true;
      const expected = Size(384, 74);

      expect(BarLayout.size(settings), expected);
    });

    test('width is clamped to the supported range', () {
      const expectedWidth = Settings.maxWidth;

      expect(
        BarLayout.size(Settings()..overlayWidth = 5000).width,
        expectedWidth,
      );
    });
  });

  group('formats', () {
    test('network rates follow NetworkMonitor.format', () {
      const expected = ['0K', '176K', '1.2M', '34M'];

      expect([
        networkRate(500),
        networkRate(180000),
        networkRate(1250000),
        networkRate(36000000),
      ], expected);
    });

    test('free space rounds to decimal units and carries at 1000', () {
      const expected = ['620 GB', '1 TB', '512 B', '5 MB'];

      expect([
        freeSpace(620000000000),
        freeSpace(999600000000),
        freeSpace(512),
        freeSpace(5000000),
      ], expected);
    });

    test('clock and date read as the Mac templates', () {
      final at = DateTime(2026, 12, 7, 9, 5);
      const expected = ('09:05', 'Mon Dec 7');

      expect((clockTime(at), shortDate(at)), expected);
    });
  });
}
