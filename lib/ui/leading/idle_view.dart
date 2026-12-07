import 'package:flutter/material.dart' show Icons;
import 'package:flutter/widgets.dart';

import '../../logic/weather.dart';
import '../../model/samples.dart';
import '../../model/tile.dart';
import '../formats.dart';
import '../palette.dart';
import '../weather_icon.dart';
import 'two_line_text.dart';

/// What fills the lyric slot with no track: the next event, else the weather,
/// else the clock.
class IdleView extends StatelessWidget {
  const IdleView({
    super.key,
    required this.event,
    required this.weather,
    required this.weatherUnit,
    required this.now,
    required this.badgeSize,
  });

  static const _iconSize = 17.0;
  static const _hourMinutes = 60;

  final CalendarEventSample? event;
  final WeatherSample? weather;
  final WeatherUnit weatherUnit;
  final DateTime now;

  /// The icon square's side, matching the artwork's.
  final double badgeSize;

  @override
  Widget build(BuildContext context) {
    final (icon, primary, secondary) = _lines();
    return Row(
      children: [
        Container(
          width: badgeSize,
          height: badgeSize,
          decoration: BoxDecoration(
            color: Palette.white08,
            borderRadius: BorderRadius.circular(4),
          ),
          child: Icon(icon, size: _iconSize, color: Palette.white80),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: TwoLineText(primary: primary, secondary: secondary),
        ),
      ],
    );
  }

  (IconData, String, String) _lines() {
    final event = this.event;
    if (event != null) {
      return (Icons.calendar_today, event.title, _eventWhen(event));
    }
    final weather = this.weather;
    if (weather != null) {
      return (
        weatherIcon(weather.code),
        weatherPrimaryText(weather, weatherUnit),
        weatherSecondaryText(weather, now),
      );
    }
    return (Icons.access_time_filled, clockTime(now), shortDate(now));
  }

  String _eventWhen(CalendarEventSample event) {
    if (event.isOngoing(now)) {
      final left = wholeMinutes(now, event.end);
      return 'ends in ${left < 0 ? 0 : left}m';
    }
    final until = wholeMinutes(now, event.start);
    if (until <= 1) return 'now';
    if (until < _hourMinutes) return 'in ${until}m';
    return clockTime(event.start);
  }
}
