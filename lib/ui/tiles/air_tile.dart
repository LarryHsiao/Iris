import 'package:flutter/widgets.dart';

import '../../logic/air_quality.dart';
import '../../model/samples.dart';
import '../palette.dart';
import '../widgets/captioned.dart';
import '../widgets/ring_gauge.dart';
import 'ring_text.dart';

/// European AQI as a ring coloured by its band, full at 100.
class AirTile extends StatelessWidget {
  const AirTile({super.key, required this.sample, this.showLabel = true});

  static const _fullScale = 100.0;

  final AirQualitySample? sample;
  final bool showLabel;

  @override
  Widget build(BuildContext context) {
    final sample = this.sample;
    return Captioned(
      graphic: RingGauge(
        fraction: sample == null ? 0 : sample.aqi / _fullScale,
        tint: sample == null
            ? Palette.white40
            : Color(AqiBand.of(sample.aqi).color),
        centre: RingText(
          sample == null ? '—' : '${sample.aqi}',
          weight: Weights.bold,
        ),
      ),
      caption: showLabel ? 'AIR' : null,
    );
  }
}
