import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../palette.dart';

/// A circular track with an arc filled clockwise from twelve o'clock, and any
/// widget in its centre. Knows nothing of what the fraction measures.
class RingGauge extends StatelessWidget {
  const RingGauge({
    super.key,
    required this.fraction,
    required this.tint,
    this.centre,
    this.arcOpacity = 1,
  });

  static const diameter = 22.0;

  /// 0 to 1; values outside are clamped.
  final double fraction;
  final Color tint;
  final Widget? centre;

  /// Fades the arc alone, for a pulse.
  final double arcOpacity;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: diameter,
    child: CustomPaint(
      painter: _RingPainter(
        fraction: fraction.clamp(0, 1),
        tint: tint.withValues(alpha: tint.a * arcOpacity),
      ),
      child: Center(child: centre),
    ),
  );
}

class _RingPainter extends CustomPainter {
  _RingPainter({required this.fraction, required this.tint});

  static const _stroke = 3.0;
  static const _startAngle = -math.pi / 2;

  final double fraction;
  final Color tint;

  @override
  void paint(Canvas canvas, Size size) {
    // SwiftUI strokes centred on the circle's edge, so half the line spills
    // outside the frame; the radius is the frame's, as there.
    final rect = Offset.zero & size;
    final track = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = _stroke
      ..color = Palette.white18;
    canvas.drawOval(rect, track);
    if (fraction <= 0) return;
    final arc = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = _stroke
      ..strokeCap = StrokeCap.round
      ..color = tint;
    canvas.drawArc(rect, _startAngle, fraction * 2 * math.pi, false, arc);
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.fraction != fraction || old.tint != tint;
}
