import 'package:flutter/widgets.dart';

import '../../logic/air_quality.dart';
import '../../logic/weather.dart';
import '../../model/monitor_store.dart';
import '../../model/samples.dart';
import '../../model/settings.dart';
import '../../model/tile.dart';
import '../formats.dart';
import '../palette.dart';
import 'sparkline_row.dart';
import 'two_line_text.dart';

/// The detail an expanded tile shows in place of the lyric line.
class ExpandedRow extends StatelessWidget {
  const ExpandedRow({
    super.key,
    required this.tile,
    required this.store,
    required this.settings,
  });

  final Tile tile;
  final MonitorStore store;
  final Settings settings;

  @override
  Widget build(BuildContext context) => switch (tile) {
    Tile.calendar => _calendar(),
    Tile.disk => _DiskLines(disks: store.disks),
    Tile.weather => TwoLineText(
      primary: _weatherTitle(store.weather),
      secondary: _airSubtitle(store.airQuality),
      secondaryColor: Palette.white70,
    ),
    _ => SparklineRow(tile: tile, store: store, settings: settings),
  };

  Widget _calendar() {
    final event = store.calendarEvent;
    if (event == null) return const SizedBox.shrink();
    return TwoLineText(primary: event.title, secondary: _calendarWhen(event));
  }

  String _calendarWhen(CalendarEventSample event) {
    final now = store.now;
    final end = clockTime(event.end);
    if (event.isOngoing(now)) {
      final left = wholeMinutes(now, event.end);
      return 'ends in ${left < 0 ? 0 : left}m · $end';
    }
    final until = wholeMinutes(now, event.start);
    final relative = until <= 0 ? 'now' : 'in ${until}m';
    return '$relative · ${clockTime(event.start)} – $end';
  }

  String _weatherTitle(WeatherSample? sample) {
    if (sample == null) return 'Weather offline';
    final temp = temperatureText(sample.temperatureC, settings.weatherUnit);
    final city = sample.city;
    return city == null || city.isEmpty ? temp : '$temp · $city';
  }

  String? _airSubtitle(AirQualitySample? sample) {
    if (sample == null) return null;
    final band = AqiBand.of(sample.aqi);
    return [
      'Air ${sample.aqi} (${band.label})',
      ..._pollen('Grass', sample.grassPollen, PollenLevel.grass),
      ..._pollen('Tree', sample.treePollen, PollenLevel.tree),
      ..._pollen('Weed', sample.weedPollen, PollenLevel.weed),
    ].join(' · ');
  }

  static List<String> _pollen(
    String name,
    double? count,
    PollenLevel Function(double) level,
  ) => count == null || count <= 0 ? const [] : ['$name ${level(count).short}'];
}

class _DiskLines extends StatelessWidget {
  const _DiskLines({required this.disks});

  static const _size = 11.0;

  final List<DiskVolume> disks;

  /// Each line leads with a free-space figure, so a cramped bar shrinks the
  /// lines rather than cutting them.
  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    alignment: Alignment.centerLeft,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 1,
      children: [
        for (final volume in disks)
          Text(
            '${freeSpace(volume.freeBytes)} · ${volume.name}',
            maxLines: 1,
            softWrap: false,
            style: barText(
              _size,
              weight: Weights.semibold,
              color: Palette.white90,
            ),
          ),
      ],
    ),
  );
}
