import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// Rounded bars, one per band, rising from the bottom (or hanging from the
/// top when [flipped]). Band values run 0 to 1.
class SpectrumBars extends StatelessWidget {
  const SpectrumBars({
    super.key,
    required this.bands,
    required this.tint,
    this.flipped = false,
  });

  final List<double> bands;
  final Color tint;
  final bool flipped;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.infinite,
    painter: _BarsPainter(List.of(bands), tint, flipped),
  );
}

class _BarsPainter extends CustomPainter {
  _BarsPainter(this.bands, this.tint, this.flipped);

  static const _gap = 1.0;
  static const _radius = Radius.circular(1.5);
  static const _minBar = 1.0;

  final List<double> bands;
  final Color tint;
  final bool flipped;

  @override
  void paint(Canvas canvas, Size size) {
    if (bands.isEmpty) return;
    final totalGap = _gap * (bands.length - 1);
    final width = math.max(_minBar, (size.width - totalGap) / bands.length);
    final paint = Paint()..color = tint;
    for (var i = 0; i < bands.length; i++) {
      final height = math.max(_minBar, bands[i].clamp(0, 1) * size.height);
      final left = i * (width + _gap);
      final top = flipped ? 0.0 : size.height - height;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(left, top, width, height),
          _radius,
        ),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_BarsPainter old) => true;
}
