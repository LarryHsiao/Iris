import 'package:flutter/widgets.dart';

import '../palette.dart';
import '../widgets/captioned.dart';
import '../widgets/ring_gauge.dart';
import 'ring_text.dart';

/// Live words per minute against the personal best; the best while idle.
class TypingTile extends StatelessWidget {
  const TypingTile({
    super.key,
    required this.wpm,
    required this.best,
    this.showLabel = true,
  });

  static const _idleOpacity = 0.45;
  static const _fade = Duration(milliseconds: 300);

  /// Live speed, or null while idle.
  final double? wpm;
  final double best;
  final bool showLabel;

  double get _fraction {
    final live = wpm;
    if (live == null || best <= 0) return 0;
    return (live / best).clamp(0, 1);
  }

  Color get _tint {
    final live = wpm;
    if (live == null || best <= 0 || live < best) return Palette.typingPace;
    return Palette.typingRecord;
  }

  String get _centre {
    final live = wpm;
    if (live != null) return '${live.round()}';
    return best > 0 ? '${best.round()}' : '–';
  }

  @override
  Widget build(BuildContext context) => AnimatedOpacity(
    opacity: wpm == null ? _idleOpacity : 1,
    duration: _fade,
    curve: Curves.easeOut,
    child: Captioned(
      graphic: RingGauge(
        fraction: _fraction,
        tint: _tint,
        centre: RingText(_centre),
      ),
      caption: showLabel ? 'WPM' : null,
    ),
  );
}
