import 'package:flutter/widgets.dart';

import '../../model/samples.dart';
import 'disk_dots_gauge.dart';

/// One dot gauge per shown volume.
class DiskTile extends StatelessWidget {
  const DiskTile({super.key, required this.disks, required this.showLabel});

  final List<DiskVolume> disks;
  final bool showLabel;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    spacing: 6,
    children: [
      for (final volume in disks)
        DiskDotsGauge(
          volume: volume,
          showLabel: showLabel,
          reserveLabelSpace: showLabel,
        ),
    ],
  );
}
