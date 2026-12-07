import 'package:flutter/widgets.dart';

import '../palette.dart';

/// A tile's graphic over an optional small caption, as the Swift tiles stack
/// them.
class Captioned extends StatelessWidget {
  const Captioned({super.key, required this.graphic, this.caption});

  final Widget graphic;

  /// Null hides the caption row entirely.
  final String? caption;

  static const _spacing = 1.0;
  static const _size = 7.0;

  @override
  Widget build(BuildContext context) {
    final text = caption;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        graphic,
        if (text != null) ...[
          const SizedBox(height: _spacing),
          Text(
            text,
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.ellipsis,
            style: barText(_size, color: Palette.white60),
          ),
        ],
      ],
    );
  }
}
