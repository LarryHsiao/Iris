import 'package:flutter/widgets.dart';

import '../palette.dart';

/// A small capsule: icon, a title that ellipsises at [titleMaxWidth], and an
/// optional trailing note that never truncates.
class BannerChip extends StatelessWidget {
  const BannerChip({
    super.key,
    required this.icon,
    required this.title,
    required this.fill,
    this.trailing,
    this.titleMaxWidth,
    this.onTap,
  });

  static const _iconSize = 8.0;
  static const _textSize = 9.0;

  /// Tighter than the bar's, so the capsule fits the 14 px banner strip.
  static const _lineHeight = 1.1;
  static const _padding = EdgeInsets.symmetric(horizontal: 6, vertical: 2);

  final IconData icon;
  final String title;
  final Color fill;
  final String? trailing;
  final double? titleMaxWidth;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final style = barText(
      _textSize,
      weight: Weights.semibold,
    ).copyWith(height: _lineHeight);
    final trailing = this.trailing;
    final chip = Container(
      padding: _padding,
      decoration: ShapeDecoration(color: fill, shape: const StadiumBorder()),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 3,
        children: [
          Icon(icon, size: _iconSize, color: Palette.white),
          ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: titleMaxWidth ?? double.infinity,
            ),
            child: Text(
              title,
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
              // Hug the ellipsised line, not the cap, as SwiftUI does.
              textWidthBasis: TextWidthBasis.longestLine,
              style: style,
            ),
          ),
          if (trailing != null)
            Text('· $trailing', maxLines: 1, softWrap: false, style: style),
        ],
      ),
    );
    final tap = onTap;
    return tap == null ? chip : GestureDetector(onTap: tap, child: chip);
  }
}
