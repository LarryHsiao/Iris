import '../../model/monitor_store.dart';
import '../../model/samples.dart';
import '../../model/settings.dart';
import '../../model/tile.dart';

/// Which banner chips stand above the bar, after LyricBarView.swift.
class BannerContent {
  BannerContent(MonitorStore store, Settings settings)
    : call = settings.showCall && store.call.inCall ? store.call : null,
      event = _event(store, settings),
      followUp = _followUp(store, settings);

  static const _soloTitleWidth = 120.0;
  static const _pairedTitleWidth = 78.0;

  final CallState? call;
  final CalendarEventSample? event;
  final CalendarEventSample? followUp;

  double get titleMaxWidth =>
      followUp == null ? _soloTitleWidth : _pairedTitleWidth;

  static CalendarEventSample? _event(MonitorStore store, Settings settings) {
    final event = store.calendarEvent;
    if (!settings.isVisible(Tile.calendar) || event == null) return null;
    if (event.isOngoing(store.now)) return event;
    final minutes = event.start.difference(store.now).inSeconds / 60;
    final imminent = minutes > 0 && minutes <= settings.calendarImminentMinutes;
    return imminent ? event : null;
  }

  static CalendarEventSample? _followUp(MonitorStore store, Settings settings) {
    final current = store.calendarEvent;
    final next = store.calendarFollowUp;
    if (!settings.isVisible(Tile.calendar) || current == null || next == null) {
      return null;
    }
    if (!current.isOngoing(store.now)) return null;
    final imminentLimit = store.now.add(
      Duration(seconds: (settings.calendarImminentMinutes * 60).round()),
    );
    final limit = current.end.isAfter(imminentLimit)
        ? current.end
        : imminentLimit;
    return next.start.isBefore(limit) ? next : null;
  }
}
