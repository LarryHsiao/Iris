import 'dart:math' as math;

import 'package:flutter/material.dart' show Icons;
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import '../../model/samples.dart';
import '../palette.dart';
import '../widgets/captioned.dart';

/// A turning, breathing sparkle while any Claude Code session is mid-turn,
/// captioned with how long the oldest has run.
class ClaudeTile extends StatefulWidget {
  const ClaudeTile({super.key, required this.state, this.showLabel = true});

  final ClaudeState state;
  final bool showLabel;

  @override
  State<ClaudeTile> createState() => _ClaudeTileState();
}

class _ClaudeTileState extends State<ClaudeTile>
    with SingleTickerProviderStateMixin {
  static const _revolution = 4.0;
  static const _breath = 1.4;
  static const _iconSize = 17.0;

  /// The Swift TimelineView ticked every 0.05 s; frames between are skipped.
  static const _frame = Duration(milliseconds: 50);

  late final Ticker _ticker;
  Duration _elapsed = Duration.zero;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_onTick)..start();
  }

  void _onTick(Duration elapsed) {
    if (elapsed - _elapsed < _frame) return;
    setState(() => _elapsed = elapsed);
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final oldest = widget.state.oldest;
    if (oldest == null) return const SizedBox.shrink();
    final seconds = _elapsed.inMicroseconds / Duration.microsecondsPerSecond;
    return Captioned(
      graphic: SizedBox.square(
        dimension: 22,
        child: Center(
          child: Opacity(
            opacity: _pulse(seconds),
            child: Transform.rotate(
              angle: (seconds % _revolution) / _revolution * 2 * math.pi,
              child: const Icon(
                Icons.auto_awesome,
                size: _iconSize,
                color: Palette.claudeSand,
              ),
            ),
          ),
        ),
      ),
      caption: widget.showLabel ? _caption(oldest, DateTime.now()) : null,
    );
  }

  double _pulse(double seconds) {
    final phase = (seconds % _breath) / _breath;
    return 0.55 + 0.45 * (0.5 - 0.5 * math.cos(2 * math.pi * phase));
  }

  String _caption(ClaudeSession session, DateTime now) {
    final elapsed = claudeElapsed(session.since, now);
    final count = widget.state.sessions.length;
    return count > 1 ? '$count·$elapsed' : elapsed;
  }
}

/// "7s", "12m", "2h".
String claudeElapsed(DateTime since, DateTime now) {
  final seconds = (now.difference(since).inMilliseconds / 1000).round();
  if (seconds < 60) return '${math.max(seconds, 0)}s';
  final minutes = seconds ~/ 60;
  if (minutes < 60) return '${minutes}m';
  return '${minutes ~/ 60}h';
}
