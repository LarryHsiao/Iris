import 'package:flutter/widgets.dart';

import '../palette.dart';

/// A 13 px title over a 10 px subtitle, each held to one line.
class TwoLineText extends StatelessWidget {
  const TwoLineText({
    super.key,
    required this.primary,
    this.secondary,
    this.secondaryColor = Palette.white60,
  });

  static const _titleSize = 13.0;
  static const _subtitleSize = 10.0;

  final String primary;
  final String? secondary;
  final Color secondaryColor;

  @override
  Widget build(BuildContext context) {
    final secondary = this.secondary;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 1,
      children: [
        _line(primary, barText(_titleSize)),
        if (secondary != null)
          _line(secondary, barText(_subtitleSize, color: secondaryColor)),
      ],
    );
  }

  static Widget _line(String text, TextStyle style) => Text(
    text,
    maxLines: 1,
    softWrap: false,
    overflow: TextOverflow.ellipsis,
    style: style,
  );
}
