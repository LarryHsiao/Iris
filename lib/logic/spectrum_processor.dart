import 'dart:math';
import 'dart:typed_data';

/// Turns a block of mono samples into log-spaced bars in 0..1.
class SpectrumProcessor {
  SpectrumProcessor({
    this.bandCount = 32,
    this.sampleRate = 48000,
    this.fftSize = defaultFftSize,
  }) : assert(fftSize & (fftSize - 1) == 0, 'fftSize must be a power of two'),
       _window = _hann(fftSize),
       _smoothed = List.filled(bandCount, 0);

  static const defaultFftSize = 512;
  static const _floorDb = -70.0;
  static const _ceilingDb = -20.0;
  static const _bassTiltDb = 15.0;
  static const _decay = 0.75;
  static const _silence = 1e-6;

  /// The macOS window is scaled to unit mean square.
  static final _windowScale = sqrt(2 / 3);

  /// The macOS FFT returns twice the textbook DFT; the dB range assumes it.
  static const _vDspGain = 2.0;

  final int bandCount;

  /// Bands are spaced over FFT bins, so the rate only describes the input.
  final double sampleRate;
  final int fftSize;

  final Float64List _window;
  final List<double> _smoothed;

  /// Reads the first [fftSize] samples; a shorter block leaves the bars as
  /// they were. [volume] (0..1) scales the bars to the output level.
  List<double> process(List<double> mono, {double volume = 1}) {
    if (mono.length < fftSize) return List.of(_smoothed);
    final bars = _bandAverages(_magnitudes(mono));
    final lastBand = max(bandCount - 1, 1);
    for (var i = 0; i < bandCount; i++) {
      final db = 20 * log(max(bars[i], _silence)) / ln10;
      final shelf = _bassTiltDb * (lastBand - i) / lastBand;
      final level = (db - shelf - _floorDb) / (_ceilingDb - _floorDb);
      final scaled = level.clamp(0.0, 1.0) * volume;
      _smoothed[i] = max(scaled, _smoothed[i] * _decay);
    }
    return List.of(_smoothed);
  }

  void reset() => _smoothed.fillRange(0, bandCount, 0);

  Float64List _magnitudes(List<double> mono) {
    final real = Float64List(fftSize);
    final imaginary = Float64List(fftSize);
    for (var i = 0; i < fftSize; i++) {
      real[i] = mono[i] * _window[i];
    }
    _transform(real, imaginary);
    final scale = _vDspGain * 2 / fftSize;
    final magnitudes = Float64List(fftSize ~/ 2);
    for (var i = 0; i < magnitudes.length; i++) {
      magnitudes[i] =
          sqrt(real[i] * real[i] + imaginary[i] * imaginary[i]) * scale;
    }
    return magnitudes;
  }

  List<double> _bandAverages(Float64List magnitudes) {
    final octaves = log(magnitudes.length) / ln2;
    // The nudge keeps an exact power of two from flooring one bin low.
    int edge(int band) =>
        (pow(2, band * octaves / bandCount) + _silence).floor();
    return List.generate(bandCount, (band) {
      final low = max(1, edge(band));
      final high = min(max(low + 1, edge(band + 1)), magnitudes.length);
      if (high <= low) return 0;
      var sum = 0.0;
      for (var i = low; i < high; i++) {
        sum += magnitudes[i];
      }
      return sum / (high - low);
    });
  }

  static Float64List _hann(int size) {
    final window = Float64List(size);
    for (var i = 0; i < size; i++) {
      window[i] = _windowScale * (1 - cos(2 * pi * i / size));
    }
    return window;
  }

  /// In-place iterative radix-2 Cooley-Tukey.
  static void _transform(Float64List real, Float64List imaginary) {
    _reorder(real);
    for (var span = 2; span <= real.length; span *= 2) {
      for (var offset = 0; offset < span ~/ 2; offset++) {
        _butterflies(real, imaginary, span, offset);
      }
    }
  }

  static void _butterflies(
    Float64List real,
    Float64List imaginary,
    int span,
    int offset,
  ) {
    final angle = -2 * pi * offset / span;
    final wr = cos(angle);
    final wi = sin(angle);
    for (var a = offset; a < real.length; a += span) {
      final b = a + span ~/ 2;
      final tr = real[b] * wr - imaginary[b] * wi;
      final ti = real[b] * wi + imaginary[b] * wr;
      real[b] = real[a] - tr;
      imaginary[b] = imaginary[a] - ti;
      real[a] += tr;
      imaginary[a] += ti;
    }
  }

  /// Bit-reversal permutation. The imaginary part is still all zero, so only
  /// [real] needs to move.
  static void _reorder(Float64List real) {
    var j = 0;
    for (var i = 1; i < real.length; i++) {
      var bit = real.length >> 1;
      for (; j & bit != 0; bit >>= 1) {
        j ^= bit;
      }
      j |= bit;
      if (i >= j) continue;
      final swapped = real[i];
      real[i] = real[j];
      real[j] = swapped;
    }
  }
}
