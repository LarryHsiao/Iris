import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:iris/logic/spectrum_processor.dart';

/// Bin 64 opens band 24, which spans bins 64..75.
const _bin = 64;
const _band = 24;
const _width = 12;

/// A sine centred on [_bin]; the default amplitude clips the bar at full.
List<double> _tone([double amplitude = 4]) =>
    List.generate(512, (i) => amplitude * sin(2 * pi * _bin * i / 512));

void main() {
  final quiet = List.filled(512, 0.0);

  test('silence gives empty bars', () {
    final expected = List.filled(32, 0.0);
    expect(SpectrumProcessor().process(quiet), expected);
  });

  test('a loud tone fills its own band and not distant ones', () {
    const expected = 1.0;
    final bars = SpectrumProcessor().process(_tone());
    expect(bars[_band], expected);
    expect(bars[2], 0);
    expect(bars[31], 0);
  });

  test('level follows the macOS decibel mapping', () {
    // A Hann-windowed exact bin leaves 1 at the bin and 1/2 on each side; the
    // band holds the bin and its upper neighbour.
    const amplitude = 0.1;
    final mean = amplitude * 2 * sqrt(2 / 3) * 1.5 / _width;
    const shelf = 15 * (31 - _band) / 31;
    final expected = (20 * log(mean) / ln10 - shelf + 70) / 50;
    final bars = SpectrumProcessor().process(_tone(amplitude));
    expect(bars[_band], closeTo(expected, 1e-6));
  });

  test('bars decay by a quarter per block and reset clears them', () {
    const expected = 0.75;
    final spectrum = SpectrumProcessor()..process(_tone());
    expect(spectrum.process(quiet)[_band], expected);
    spectrum.reset();
    expect(spectrum.process(quiet)[_band], 0);
  });

  test('a short block leaves the bars as they were', () {
    const expected = 1.0;
    final spectrum = SpectrumProcessor()..process(_tone());
    expect(spectrum.process(List.filled(100, 0))[_band], expected);
  });

  test('volume scales the bars', () {
    const expected = 0.5;
    final bars = SpectrumProcessor().process(_tone(), volume: expected);
    expect(bars[_band], expected);
  });

  test('honours the band count', () {
    const expected = 8;
    final spectrum = SpectrumProcessor(bandCount: expected);
    expect(spectrum.process(_tone()), hasLength(expected));
  });
}
