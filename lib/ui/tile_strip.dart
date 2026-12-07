import 'package:flutter/widgets.dart';

import '../logic/focus_timer.dart';
import '../model/monitor_store.dart';
import '../model/settings.dart';
import '../model/tile.dart';
import 'bar_actions.dart';
import 'palette.dart';
import 'tiles/air_tile.dart';
import 'tiles/battery_tile.dart';
import 'tiles/calendar_tile.dart';
import 'tiles/claude_tile.dart';
import 'tiles/disk_tile.dart';
import 'tiles/focus_tile.dart';
import 'tiles/network_tile.dart';
import 'tiles/percent_tile.dart';
import 'tiles/typing_tile.dart';
import 'tiles/weather_tile.dart';

/// The visible tiles in the user's order, right of the lyric.
class TileStrip extends StatelessWidget {
  const TileStrip({
    super.key,
    required this.store,
    required this.settings,
    required this.focus,
    required this.actions,
  });

  static const _expandedOpacity = 0.55;

  final MonitorStore store;
  final Settings settings;
  final FocusTimer focus;
  final BarActions actions;

  bool get _labels => !settings.thinMode;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    spacing: 8,
    children: [
      for (final tile in settings.tileOrder)
        if (settings.isVisible(tile)) ?_tile(tile),
    ],
  );

  Widget? _tile(Tile tile) {
    final base = _base(tile);
    if (base == null || !tile.expandable) return base;
    return GestureDetector(
      key: ValueKey(tile),
      behavior: HitTestBehavior.opaque,
      onTap: () => actions.onToggleExpand(tile),
      child: Opacity(
        opacity: store.expandedTile == tile ? _expandedOpacity : 1,
        child: base,
      ),
    );
  }

  Widget? _base(Tile tile) => switch (tile) {
    Tile.network => NetworkTile(
      rx: store.network.rxBytesPerSec,
      tx: store.network.txBytesPerSec,
    ),
    Tile.cpu => _percent(store.cpuPercent, 'CPU', Palette.cpu),
    Tile.gpu => _percent(store.gpuPercent, 'GPU', Palette.gpu),
    Tile.mem => _percent(store.memPercent, 'MEM', Palette.mem),
    Tile.disk =>
      store.disks.isEmpty
          ? null
          : DiskTile(disks: store.disks, showLabel: _labels),
    Tile.battery => _battery(),
    Tile.weather => WeatherTile(
      sample: store.weather,
      unit: settings.weatherUnit,
      compact: settings.thinMode,
    ),
    Tile.air => AirTile(sample: store.airQuality, showLabel: _labels),
    Tile.focus => FocusTile(timer: focus, showLabel: _labels),
    Tile.calendar => _calendar(),
    Tile.claude =>
      store.claude.isActive
          ? ClaudeTile(state: store.claude, showLabel: _labels)
          : null,
    Tile.typing => TypingTile(
      wpm: store.typingWpm,
      best: store.typingBest,
      showLabel: _labels,
    ),
  };

  Widget _percent(double value, String label, Color tint) =>
      PercentTile(percent: value, label: label, tint: tint, showLabel: _labels);

  Widget? _battery() {
    final battery = store.battery;
    if (!battery.isPresent) return null;
    return BatteryTile(
      percent: battery.percent,
      charging: battery.isCharging,
      showLabel: _labels,
    );
  }

  Widget? _calendar() {
    final event = store.calendarEvent;
    if (!store.hasTrack || event == null) return null;
    return CalendarTile(
      event: event,
      now: store.now,
      showLabel: _labels,
      imminentMinutes: settings.calendarImminentMinutes,
    );
  }
}
