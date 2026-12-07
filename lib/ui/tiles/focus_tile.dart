import 'package:flutter/widgets.dart';

import '../../logic/focus_timer.dart';
import '../palette.dart';
import '../widgets/captioned.dart';
import '../widgets/ring_gauge.dart';
import 'ring_text.dart';

/// The focus/rest countdown. Click starts or pauses; right-click resets;
/// middle-click skips to the next phase (the Mac's context menu, without a
/// menu that the clipped overlay window could not show).
class FocusTile extends StatelessWidget {
  const FocusTile({super.key, required this.timer, this.showLabel = true});

  static const _pausedOpacity = 0.55;

  final FocusTimer timer;
  final bool showLabel;

  bool get _resting => timer.armedPhase == FocusPhase.rest;

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: timer.toggle,
    onSecondaryTap: timer.reset,
    onTertiaryTapUp: (_) => timer.skipPhase(),
    child: Opacity(
      opacity: timer.isPaused ? _pausedOpacity : 1,
      child: Captioned(
        graphic: RingGauge(
          fraction: timer.progress,
          tint: _resting ? Palette.restGreen : Palette.focusRed,
          centre: RingText('${timer.displayMinutes}'),
        ),
        caption: showLabel ? (_resting ? 'BRK' : 'FOC') : null,
      ),
    ),
  );
}
