import 'package:flutter/material.dart' show Icons;
import 'package:flutter/widgets.dart';

import '../../model/samples.dart';
import '../bar_actions.dart';
import '../formats.dart';
import '../palette.dart';
import 'banner_chip.dart';
import 'banner_rules.dart';

/// Keys the bar measures its chips by, to report their rectangles.
class ChipKeys {
  final call = GlobalKey(debugLabel: 'call chip');
  final event = GlobalKey(debugLabel: 'event chip');
  final followUp = GlobalKey(debugLabel: 'follow-up chip');

  List<GlobalKey> get all => [call, event, followUp];
}

/// The call chip and up to two calendar chips, left to right.
class BannerChips extends StatelessWidget {
  const BannerChips({
    super.key,
    required this.content,
    required this.now,
    required this.actions,
    required this.keys,
  });

  final BannerContent content;
  final DateTime now;
  final BarActions actions;
  final ChipKeys keys;

  @override
  Widget build(BuildContext context) {
    final call = content.call;
    final event = content.event;
    final followUp = content.followUp;
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 4,
      children: [
        if (call != null) _callChip(call),
        if (event != null) _eventChip(event, keys.event),
        if (followUp != null) _eventChip(followUp, keys.followUp),
      ],
    );
  }

  Widget _callChip(CallState call) => BannerChip(
    key: keys.call,
    icon: Icons.call,
    title: call.appName ?? 'On call',
    fill: Palette.callChip,
    onTap: call.processName == null ? null : actions.onActivateCall,
  );

  Widget _eventChip(CalendarEventSample event, GlobalKey key) {
    final url = event.joinUrl;
    return BannerChip(
      key: key,
      icon: url == null ? Icons.calendar_today : Icons.videocam,
      title: event.title,
      trailing: _when(event),
      titleMaxWidth: content.titleMaxWidth,
      fill: url == null ? Palette.eventChip : Palette.joinChip,
      onTap: url == null ? null : () => actions.onOpenUrl(url),
    );
  }

  String _when(CalendarEventSample event) {
    if (event.isOngoing(now)) {
      final left = wholeMinutes(now, event.end);
      return left <= 0 ? 'ending' : '${left}m left';
    }
    final until = wholeMinutes(now, event.start);
    return until <= 0 ? 'now' : '${until}m';
  }
}
