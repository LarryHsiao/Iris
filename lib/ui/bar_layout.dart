import 'dart:ui';

import '../model/settings.dart';
import '../model/tile.dart';

/// The bar's geometry, after OverlayWindow.swift and LyricBarView.swift.
abstract final class BarLayout {
  static const fullBarHeight = 56.0;
  static const thinBarHeight = 30.0;
  static const bannerHeight = 14.0;
  static const bannerSpacing = 4.0;
  static const spectrumStripHeight = 56.0 * 2 / 3;
  static const spectrumStripSpacing = 2.0;

  /// The window size the bar fills.
  static Size size(Settings settings) => Size(
    settings.overlayWidth.clamp(Settings.minWidth, Settings.maxWidth),
    topExtra(settings) + barHeight(settings) + bottomExtra(settings),
  );

  static double barHeight(Settings settings) =>
      settings.thinMode ? thinBarHeight : fullBarHeight;

  /// The banner strip, or the spectrum strip when it sits above the bar.
  static double topExtra(Settings settings) =>
      spectrumAt(settings, SpectrumPosition.above)
      ? spectrumStripHeight + bannerSpacing
      : bannerHeight + bannerSpacing;

  static double bottomExtra(Settings settings) =>
      spectrumAt(settings, SpectrumPosition.below)
      ? spectrumStripHeight + spectrumStripSpacing
      : 0;

  static bool spectrumAt(Settings settings, SpectrumPosition position) =>
      settings.showSpectrum && settings.spectrumPosition == position;
}
