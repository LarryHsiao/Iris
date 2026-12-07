import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// A filled line chart of [samples] scaled against [maxValue] (or their own
/// peak). Draws nothing until two samples exist.
class Sparkline extends StatelessWidget {
  const Sparkline({
    super.key,
    required this.samples,
    required this.tint,
    this.maxValue,
  });

  final List<double> samples;
  final Color tint;
  final double? maxValue;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.infinite,
    painter: _SparklinePainter(List.of(samples), tint, maxValue),
  );
}

class _SparklinePainter extends CustomPainter {
  _SparklinePainter(this.samples, this.tint, this.maxValue);

  static const _floor = 0.0001;
  static const _fillAlpha = 0.22;
  static const _lineWidth = 1.2;

  final List<double> samples;
  final Color tint;
  final double? maxValue;

  @override
  void paint(Canvas canvas, Size size) {
    if (samples.length < 2) return;
    final points = _points(size);
    final line = Path()..addPolygon(points, false);
    final fill = Path()
      ..moveTo(points.first.dx, size.height)
      ..addPolygon(points, false)
      ..lineTo(points.last.dx, size.height)
      ..close();
    canvas.drawPath(fill, Paint()..color = tint.withValues(alpha: _fillAlpha));
    canvas.drawPath(
      line,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = _lineWidth
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = tint,
    );
  }

  List<Offset> _points(Size size) {
    final upper = math.max(maxValue ?? samples.reduce(math.max), _floor);
    final step = size.width / (samples.length - 1);
    return [
      for (var i = 0; i < samples.length; i++)
        Offset(
          i * step,
          size.height - (samples[i] / upper).clamp(0, 1) * size.height,
        ),
    ];
  }

  @override
  bool shouldRepaint(_SparklinePainter old) =>
      old.tint != tint ||
      old.maxValue != maxValue ||
      !_sameSamples(old.samples);

  bool _sameSamples(List<double> other) {
    if (other.length != samples.length) return false;
    for (var i = 0; i < samples.length; i++) {
      if (other[i] != samples[i]) return false;
    }
    return true;
  }
}
