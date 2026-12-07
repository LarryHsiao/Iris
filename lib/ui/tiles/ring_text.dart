import 'package:flutter/widgets.dart';

import '../palette.dart';

/// The small number inside a ring gauge.
class RingText extends StatelessWidget {
  const RingText(this.text, {super.key, this.weight = Weights.semibold});

  static const _size = 8.0;

  /// Room inside the ring, so a wide value shrinks instead of spilling.
  static const _innerWidth = 16.0;

  final String text;
  final FontWeight weight;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: _innerWidth,
    child: FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(
        text,
        maxLines: 1,
        softWrap: false,
        style: barText(_size, weight: weight),
      ),
    ),
  );
}
