import 'package:flutter/widgets.dart';

import 'bar_layout.dart';
import 'palette.dart';
import 'widgets/spectrum_bars.dart';

/// What stands above the bar: the banner chips alone in a 14 px strip, or
/// chips laid over the spectrum when it sits above.
class TopStrip extends StatelessWidget {
  const TopStrip({
    super.key,
    required this.chips,
    this.spectrum,
    this.spectrumOpacity = 0,
  });

  /// Null for the plain banner strip.
  final List<double>? spectrum;
  final double spectrumOpacity;
  final Widget chips;

  static const _inset = 8.0;
  static const _chipInsetOverSpectrum = 12.0;
  static const _chipLiftOverSpectrum = 4.0;

  @override
  Widget build(BuildContext context) {
    final bands = spectrum;
    if (bands == null) {
      return Padding(
        padding: const EdgeInsets.only(left: _inset),
        child: Align(alignment: Alignment.centerLeft, child: _clipped(chips)),
      );
    }
    final active = spectrumOpacity > 0;
    return Stack(
      fit: StackFit.expand,
      children: [
        if (active)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: _inset),
            child: Opacity(
              opacity: spectrumOpacity,
              child: SpectrumBars(bands: bands, tint: Palette.spotifyGreen),
            ),
          ),
        Padding(
          padding: EdgeInsets.only(
            left: active ? _chipInsetOverSpectrum : _inset,
            bottom: active ? _chipLiftOverSpectrum : 0,
          ),
          child: Align(
            alignment: Alignment.bottomLeft,
            child: SizedBox(
              height: BarLayout.bannerHeight,
              child: _clipped(chips),
            ),
          ),
        ),
      ],
    );
  }

  /// Chips wider than the window lose their right end rather than overflow.
  static Widget _clipped(Widget chips) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    physics: const NeverScrollableScrollPhysics(),
    child: chips,
  );
}
