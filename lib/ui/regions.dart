import 'dart:ui';

/// Replaces overlapping rectangles with their bounds until none overlap, so
/// the host can clip the window to them without double-counting. Empty
/// rectangles are dropped.
List<Rect> mergeRegions(Iterable<Rect> rects) {
  final pending = [
    for (final rect in rects)
      if (!rect.isEmpty) rect,
  ];
  var merged = true;
  while (merged) {
    merged = false;
    for (var i = 0; i < pending.length && !merged; i++) {
      for (var j = i + 1; j < pending.length && !merged; j++) {
        if (!pending[i].overlaps(pending[j])) continue;
        pending[i] = pending[i].expandToInclude(pending.removeAt(j));
        merged = true;
      }
    }
  }
  return pending;
}

/// Whether two region lists name the same rectangles in the same order.
bool sameRegions(List<Rect> a, List<Rect> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
