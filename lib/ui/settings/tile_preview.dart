import 'package:flutter/material.dart' show Icons;
import 'package:flutter/widgets.dart';

import '../../logic/focus_timer.dart';
import '../../model/monitor_store.dart';
import '../../model/tile.dart';
import '../palette.dart';
import '../tiles/air_tile.dart';
import '../tiles/battery_tile.dart';
import '../tiles/calendar_tile.dart';
import '../tiles/claude_tile.dart';
import '../tiles/disk_dots_gauge.dart';
import '../tiles/focus_tile.dart';
import '../tiles/network_tile.dart';
import '../tiles/percent_tile.dart';
import '../tiles/typing_tile.dart';
import '../tiles/weather_tile.dart';

/// A tile drawn from sample values on a dark swatch, beside its settings row.
class TilePreview extends StatelessWidget {
  const TilePreview({
    super.key,
    required this.tile,
    required this.store,
    required this.focus,
  });

  static const _size = Size(46, 36);
  static const _iconSize = 16.0;

  final Tile tile;
  final MonitorStore store;
  final FocusTimer focus;

  @override
  Widget build(BuildContext context) => Container(
    width: _size.width,
    height: _size.height,
    decoration: BoxDecoration(
      color: Palette.barFill,
      borderRadius: BorderRadius.circular(6),
    ),
    alignment: Alignment.center,
    child: IgnorePointer(
      child: FittedBox(fit: BoxFit.scaleDown, child: _content()),
    ),
  );

  Widget _content() => switch (tile) {
    Tile.cpu => _percent(store.cpuPercent, 'CPU', Palette.cpu),
    Tile.gpu => _percent(store.gpuPercent, 'GPU', Palette.gpu),
    Tile.mem => _percent(store.memPercent, 'MEM', Palette.mem),
    Tile.network => NetworkTile(
      rx: store.network.rxBytesPerSec,
      tx: store.network.txBytesPerSec,
    ),
    Tile.disk => _disk(),
    Tile.battery => BatteryTile(
      percent: store.battery.percent,
      charging: store.battery.isCharging,
    ),
    Tile.weather => WeatherTile(
      sample: store.weather,
      unit: WeatherUnit.celsius,
    ),
    Tile.air => AirTile(sample: store.airQuality),
    Tile.focus => FocusTile(timer: focus),
    Tile.calendar => _calendar(),
    Tile.claude => ClaudeTile(state: store.claude),
    Tile.typing => TypingTile(wpm: store.typingWpm, best: store.typingBest),
  };

  static Widget _percent(double value, String label, Color tint) =>
      PercentTile(percent: value, label: label, tint: tint, showLabel: true);

  Widget _disk() {
    final volume = store.disks.firstOrNull;
    if (volume == null) return _icon(Icons.storage);
    return DiskDotsGauge(volume: volume, showLabel: false);
  }

  Widget _calendar() {
    final event = store.calendarEvent;
    if (event == null) return _icon(Icons.calendar_today);
    return CalendarTile(event: event, now: store.now);
  }

  static Widget _icon(IconData icon) =>
      Icon(icon, size: _iconSize, color: Palette.white60);
}
