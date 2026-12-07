import 'package:flutter/widgets.dart';

import '../widgets/captioned.dart';
import '../widgets/ring_gauge.dart';
import 'ring_text.dart';

/// CPU, GPU or memory load as a ring with its rounded percent inside.
class PercentTile extends StatelessWidget {
  const PercentTile({
    super.key,
    required this.percent,
    required this.label,
    required this.tint,
    required this.showLabel,
  });

  final double percent;
  final String label;
  final Color tint;
  final bool showLabel;

  @override
  Widget build(BuildContext context) => Captioned(
    graphic: RingGauge(
      fraction: percent / 100,
      tint: tint,
      centre: RingText('${percent.round()}'),
    ),
    caption: showLabel ? label : null,
  );
}
