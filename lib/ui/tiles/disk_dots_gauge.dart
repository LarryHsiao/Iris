import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../model/samples.dart';
import '../formats.dart';
import '../palette.dart';

/// One volume as a sunflower of dots, lit in proportion to its free space.
class DiskDotsGauge extends StatelessWidget {
  const DiskDotsGauge({
    super.key,
    required this.volume,
    required this.showLabel,
    this.reserveLabelSpace = true,
  });

  static const gridSize = 22.0;
  static const _labelSize = 7.0;
  static const _lowFree = 5.0;
  static const _tightFree = 20.0;

  final DiskVolume volume;
  final bool showLabel;
  final bool reserveLabelSpace;

  Color get _tint {
    if (volume.freePercent < _lowFree) return Palette.alertRed;
    if (volume.freePercent < _tightFree) return Palette.warnAmber;
    return Palette.healthyGreen;
  }

  @override
  Widget build(BuildContext context) {
    final label = Text(
      freeSpace(volume.freeBytes),
      maxLines: 1,
      softWrap: false,
      style: barText(_labelSize, color: Palette.white60),
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox.square(
          dimension: gridSize,
          child: CustomPaint(painter: _DotsPainter(_litCount, _tint)),
        ),
        if (showLabel || reserveLabelSpace) ...[
          const SizedBox(height: 1),
          Visibility.maintain(visible: showLabel, child: label),
        ],
      ],
    );
  }

  int get _litCount =>
      ((volume.freePercent / 100).clamp(0, 1) * _DotsPainter.count).round();
}

class _DotsPainter extends CustomPainter {
  _DotsPainter(this.lit, this.tint);

  static const count = 196;
  static const _dot = 1.0;
  static final List<Offset> _positions = _sunflower();

  final int lit;
  final Color tint;

  static List<Offset> _sunflower() {
    const maxRadius = (DiskDotsGauge.gridSize - _dot) / 2;
    const centre = DiskDotsGauge.gridSize / 2;
    final goldenAngle = math.pi * (3 - math.sqrt(5));
    return [
      for (var i = 0; i < count; i++)
        Offset(
          centre +
              math.sqrt(i / (count - 1)) *
                  maxRadius *
                  math.cos(i * goldenAngle),
          centre +
              math.sqrt(i / (count - 1)) *
                  maxRadius *
                  math.sin(i * goldenAngle),
        ),
    ];
  }

  @override
  void paint(Canvas canvas, Size size) {
    final on = Paint()..color = tint;
    final off = Paint()..color = Palette.white18;
    for (var i = 0; i < _positions.length; i++) {
      canvas.drawCircle(_positions[i], _dot / 2, i < lit ? on : off);
    }
  }

  @override
  bool shouldRepaint(_DotsPainter old) => old.lit != lit || old.tint != tint;
}
