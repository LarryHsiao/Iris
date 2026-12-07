import 'package:flutter/material.dart' show Icons;
import 'package:flutter/widgets.dart';

import '../palette.dart';
import '../widgets/captioned.dart';
import '../widgets/ring_gauge.dart';
import 'ring_text.dart';

/// Battery charge; a bolt replaces the number while charging.
class BatteryTile extends StatelessWidget {
  const BatteryTile({
    super.key,
    required this.percent,
    required this.charging,
    this.showLabel = true,
  });

  static const _lowPercent = 20.0;
  static const _boltSize = 10.0;

  final double percent;
  final bool charging;
  final bool showLabel;

  Color get _tint {
    if (charging) return Palette.spotifyGreen;
    if (percent <= _lowPercent) return Palette.alertRed;
    return Palette.batteryGreen;
  }

  @override
  Widget build(BuildContext context) => Captioned(
    graphic: RingGauge(
      fraction: percent / 100,
      tint: _tint,
      centre: charging
          ? const Icon(Icons.bolt, size: _boltSize, color: Palette.white)
          : RingText('${percent.round()}'),
    ),
    caption: showLabel ? 'BAT' : null,
  );
}
