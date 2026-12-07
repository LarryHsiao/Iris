import 'dart:math' as math;

import 'package:flutter/material.dart' show Icons;
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import '../../model/samples.dart';
import '../formats.dart';
import '../palette.dart';
import '../widgets/captioned.dart';
import '../widgets/ring_gauge.dart';

/// The next event's approach as a ring: filling over the last hour before it,
/// then across its own span; it pulses once the start is imminent.
class CalendarTile extends StatefulWidget {
  const CalendarTile({
    super.key,
    required this.event,
    required this.now,
    this.showLabel = true,
    this.imminentMinutes = 5,
  });

  final CalendarEventSample event;
  final DateTime now;
  final bool showLabel;
  final double imminentMinutes;

  @override
  State<CalendarTile> createState() => _CalendarTileState();
}

class _CalendarTileState extends State<CalendarTile>
    with SingleTickerProviderStateMixin {
  static const _horizon = Duration(hours: 1);
  static const _iconSize = 10.0;

  /// The Swift pulse ran at 30 fps; frames between are skipped.
  static const _frame = Duration(microseconds: 33333);

  late final Ticker _ticker = createTicker(_onTick);
  Duration _lastFrame = Duration.zero;

  void _onTick(Duration elapsed) {
    if (elapsed - _lastFrame < _frame) return;
    _lastFrame = elapsed;
    setState(() {});
  }

  CalendarEventSample get _event => widget.event;
  bool get _ongoing => _event.isOngoing(widget.now);
  double get _minutesUntil =>
      _event.start.difference(widget.now).inSeconds / 60;

  bool get _imminent =>
      !_ongoing && _minutesUntil > 0 && _minutesUntil <= widget.imminentMinutes;

  @override
  void initState() {
    super.initState();
    _syncTicker();
  }

  @override
  void didUpdateWidget(CalendarTile old) {
    super.didUpdateWidget(old);
    _syncTicker();
  }

  void _syncTicker() {
    if (_imminent && !_ticker.isActive) {
      _lastFrame = Duration.zero;
      _ticker.start();
    }
    if (!_imminent && _ticker.isActive) _ticker.stop();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Captioned(
    graphic: RingGauge(
      fraction: _progress,
      tint: _tint,
      arcOpacity: _pulse,
      centre: const Icon(
        Icons.calendar_today,
        size: _iconSize,
        color: Palette.white,
      ),
    ),
    caption: widget.showLabel ? _countdown : null,
  );

  double get _progress {
    if (_ongoing) {
      final total = _event.end.difference(_event.start).inSeconds;
      if (total <= 0) return 1;
      final left = _event.end.difference(widget.now).inSeconds;
      return (1 - left / total).clamp(0, 1);
    }
    final remaining = math.max(
      0,
      _event.start.difference(widget.now).inSeconds,
    );
    return (1 - remaining / _horizon.inSeconds).clamp(0, 1);
  }

  Color get _tint {
    if (_ongoing) return Palette.restGreen;
    if (_minutesUntil <= widget.imminentMinutes) return Palette.imminentRed;
    if (_minutesUntil <= widget.imminentMinutes * 2) return Palette.soonYellow;
    return Palette.laterBlue;
  }

  double get _pulse {
    if (!_imminent) return 1;
    final seconds = DateTime.now().millisecondsSinceEpoch / 1000;
    final phase = math.sin(seconds * 2 * math.pi);
    return 0.55 + 0.45 * (phase * 0.5 + 0.5);
  }

  String get _countdown {
    if (_ongoing) {
      final left = math.max(0, wholeMinutes(widget.now, _event.end));
      return left <= 0 ? 'end' : '${left}m';
    }
    final until = wholeMinutes(widget.now, _event.start);
    return until <= 0 ? 'now' : '${until}m';
  }
}
