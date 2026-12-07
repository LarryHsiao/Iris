import 'dart:ui';

/// One polygon covering several disjoint rectangles, for a window region that
/// accepts only a single contour. Each further rectangle is joined to the first
/// corner by a bridge walked out and back, which encloses no area under the
/// even-odd rule.
List<Offset> outlineOf(List<Rect> rects) {
  final visible = rects.where((rect) => !rect.isEmpty).toList();
  if (visible.isEmpty) return const [];
  final anchor = visible.first.topLeft;
  return [
    ..._loop(visible.first),
    for (final rect in visible.skip(1)) ...[..._loop(rect), anchor],
  ];
}

List<Offset> _loop(Rect rect) => [
  rect.topLeft,
  rect.topRight,
  rect.bottomRight,
  rect.bottomLeft,
  rect.topLeft,
];
