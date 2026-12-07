import 'package:flutter/material.dart' show Icons;
import 'package:flutter/widgets.dart';

import '../formats.dart';
import '../palette.dart';

/// Download over upload rate, right-aligned.
class NetworkTile extends StatelessWidget {
  const NetworkTile({super.key, required this.rx, required this.tx});

  /// Bytes per second.
  final double rx;
  final double tx;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.end,
    children: [
      _RateLine(icon: Icons.arrow_downward, text: networkRate(rx)),
      const SizedBox(height: 1),
      _RateLine(icon: Icons.arrow_upward, text: networkRate(tx)),
    ],
  );
}

class _RateLine extends StatelessWidget {
  const _RateLine({required this.icon, required this.text});

  static const _iconSize = 8.0;
  static const _textSize = 9.0;

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, size: _iconSize, color: Palette.white60),
      const SizedBox(width: 2),
      Text(
        text,
        maxLines: 1,
        softWrap: false,
        style: barText(_textSize, weight: Weights.semibold),
      ),
    ],
  );
}
