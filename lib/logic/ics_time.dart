/// iCalendar dates, zones and durations.
library;

import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import 'ics_text.dart';
import 'windows_zones.dart';

/// How a written wall-clock time maps to an instant.
class IcsZone {
  const IcsZone._(this._location, {required this.isUtc});

  static const utc = IcsZone._(null, isUtc: true);

  /// Floating time: whatever zone this machine is in.
  static const floating = IcsZone._(null, isUtc: false);

  final tz.Location? _location;
  final bool isUtc;

  static bool _loaded = false;

  /// An unknown TZID (a custom VTIMEZONE) is read as floating.
  static IcsZone named(String? id) {
    if (id == null) return floating;
    if (!_loaded) tz_data.initializeTimeZones();
    _loaded = true;
    try {
      final location = tz.getLocation(windowsZones[id] ?? id);
      return IcsZone._(location, isUtc: false);
    } on tz.LocationNotFoundException {
      return floating;
    }
  }

  /// [wall] carries calendar fields in a UTC [DateTime]; the result is the
  /// instant those fields name in this zone, as device-local time.
  DateTime instant(DateTime wall) {
    if (isUtc) return wall.toLocal();
    final location = _location;
    if (location == null) {
      return DateTime(
        wall.year,
        wall.month,
        wall.day,
        wall.hour,
        wall.minute,
        wall.second,
      );
    }
    final zoned = tz.TZDateTime(
      location,
      wall.year,
      wall.month,
      wall.day,
      wall.hour,
      wall.minute,
      wall.second,
    );
    return DateTime.fromMillisecondsSinceEpoch(zoned.millisecondsSinceEpoch);
  }
}

class IcsTime {
  const IcsTime(this.wall, this.zone, {this.isDateOnly = false});

  /// Calendar fields held in a UTC [DateTime] so arithmetic ignores DST.
  final DateTime wall;
  final IcsZone zone;
  final bool isDateOnly;

  DateTime get instant => zone.instant(wall);

  static final _pattern = RegExp(
    r'^(\d{4})(\d{2})(\d{2})(?:T(\d{2})(\d{2})(\d{2})(Z)?)?$',
  );

  static IcsTime? parse(String value, {String? zoneId}) {
    final match = _pattern.firstMatch(value.trim());
    if (match == null) return null;
    int field(int group) => int.parse(match[group] ?? '0');
    final wall = DateTime.utc(
      field(1),
      field(2),
      field(3),
      field(4),
      field(5),
      field(6),
    );
    final zone = match[7] != null ? IcsZone.utc : IcsZone.named(zoneId);
    return IcsTime(wall, zone, isDateOnly: match[4] == null);
  }

  /// Every time in a property, which may hold a comma-separated list.
  static Iterable<IcsTime> listOf(IcsProperty property) => property.value
      .split(',')
      .map((value) => parse(value, zoneId: property.parameters['TZID']))
      .nonNulls;
}

final _duration = RegExp(
  r'^([+-])?P(?:(\d+)W)?(?:(\d+)D)?(?:T(?:(\d+)H)?(?:(\d+)M)?(?:(\d+)S)?)?$',
);

Duration? parseIcsDuration(String value) {
  final match = _duration.firstMatch(value.trim());
  if (match == null) return null;
  int field(int group) => int.parse(match[group] ?? '0');
  final span = Duration(
    days: field(2) * DateTime.daysPerWeek + field(3),
    hours: field(4),
    minutes: field(5),
    seconds: field(6),
  );
  return match[1] == '-' ? -span : span;
}
