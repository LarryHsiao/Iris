/// The subset of RRULE that calendar apps commonly write.
library;

import 'ics_time.dart';

enum IcsFrequency { daily, weekly, monthly, yearly }

/// A BYDAY entry such as `MO`, `2TU` or `-1FR`.
typedef IcsWeekday = ({int? ordinal, int weekday});

const _weekdayCodes = ['MO', 'TU', 'WE', 'TH', 'FR', 'SA', 'SU'];
const _supportedParts = {
  'FREQ',
  'INTERVAL',
  'COUNT',
  'UNTIL',
  'BYDAY',
  'BYMONTHDAY',
  'BYMONTH',
  'BYSETPOS',
  'WKST',
};

class IcsRule {
  IcsRule._(this.frequency, Map<String, String> parts)
    : interval = _positive(parts['INTERVAL']) ?? 1,
      count = _positive(parts['COUNT']),
      until = parts['UNTIL'],
      byDay = _weekdays(parts['BYDAY']),
      byMonthDay = _numbers(parts['BYMONTHDAY']),
      byMonth = _numbers(parts['BYMONTH']),
      bySetPosition = _numbers(parts['BYSETPOS']),
      weekStart = _weekdayCodes.indexOf(parts['WKST'] ?? 'MO') + 1;

  /// Guards against a rule that never reaches the horizon.
  static const _maxPeriods = 100000;

  final IcsFrequency frequency;
  final int interval;
  final int? count;
  final String? until;
  final List<IcsWeekday> byDay;
  final List<int> byMonthDay;
  final List<int> byMonth;
  final List<int> bySetPosition;
  final int weekStart;

  /// Null for a rule this cannot expand faithfully; the caller then keeps only
  /// the first instance rather than inventing wrong ones.
  static IcsRule? parse(String value) {
    final parts = {
      for (final part in value.trim().toUpperCase().split(';'))
        if (part.contains('=')) part.split('=').first: part.split('=').last,
    };
    final frequency = IcsFrequency.values
        .asNameMap()[parts['FREQ']?.toLowerCase()];
    if (frequency == null) return null;
    if (!_supportedParts.containsAll(parts.keys)) return null;
    final yearWide =
        frequency == IcsFrequency.yearly &&
        parts.containsKey('BYDAY') &&
        !parts.containsKey('BYMONTH');
    return yearWide ? null : IcsRule._(frequency, parts);
  }

  /// Instances from [start] on, in order, that begin before [horizon].
  Iterable<IcsTime> occurrences(IcsTime start, DateTime horizon) sync* {
    final last = _lastInstant(start);
    var produced = 0;
    for (final wall in _walls(start.wall, horizon)) {
      final time = IcsTime(wall, start.zone);
      final instant = time.instant;
      if (!instant.isBefore(horizon)) return;
      if (last != null && instant.isAfter(last)) return;
      yield time;
      produced++;
      if (produced == count) return;
    }
  }

  DateTime? _lastInstant(IcsTime start) {
    final text = until;
    if (text == null) return null;
    final parsed = IcsTime.parse(text);
    if (parsed == null) return null;
    if (parsed.zone.isUtc) return parsed.instant;
    final wall = parsed.isDateOnly
        ? parsed.wall.add(const Duration(days: 1, seconds: -1))
        : parsed.wall;
    return start.zone.instant(wall);
  }

  /// DTSTART is always the first instance, whether or not the rule names it.
  Iterable<DateTime> _walls(DateTime start, DateTime horizon) sync* {
    yield start;
    // Two days of slack cover any zone offset between wall time and instant.
    final limit = horizon.toUtc().add(const Duration(days: 2));
    for (var period = 0; period < _maxPeriods; period++) {
      final first = _periodStart(start, period * interval);
      if (first.isAfter(limit)) return;
      for (final day in _picked(_days(start, first))) {
        final wall = day.add(_timeOfDay(start));
        if (wall.isAfter(start)) yield wall;
      }
    }
  }

  DateTime _periodStart(DateTime start, int step) => switch (frequency) {
    IcsFrequency.daily => DateTime.utc(
      start.year,
      start.month,
      start.day + step,
    ),
    IcsFrequency.weekly => DateTime.utc(
      start.year,
      start.month,
      start.day -
          (start.weekday - weekStart) % DateTime.daysPerWeek +
          step * DateTime.daysPerWeek,
    ),
    IcsFrequency.monthly => DateTime.utc(start.year, start.month + step),
    IcsFrequency.yearly => DateTime.utc(start.year + step),
  };

  /// The days the rule selects within the period beginning at [first].
  List<DateTime> _days(DateTime start, DateTime first) => switch (frequency) {
    IcsFrequency.daily => [if (_allows(first)) first],
    IcsFrequency.weekly => _weekDays(start, first),
    IcsFrequency.monthly => _monthDays(start, first.year, first.month),
    IcsFrequency.yearly => [
      for (final month in byMonth.isEmpty ? [start.month] : byMonth)
        ..._monthDays(start, first.year, month),
    ],
  };

  bool _allows(DateTime day) =>
      (byMonth.isEmpty || byMonth.contains(day.month)) &&
      (byMonthDay.isEmpty || _isMonthDay(day)) &&
      (byDay.isEmpty || byDay.any((entry) => entry.weekday == day.weekday));

  List<DateTime> _weekDays(DateTime start, DateTime first) {
    final wanted = byDay.isEmpty
        ? [start.weekday]
        : [for (final entry in byDay) entry.weekday];
    return [
          for (var i = 0; i < DateTime.daysPerWeek; i++)
            DateTime.utc(first.year, first.month, first.day + i),
        ]
        .where((day) => byMonth.isEmpty || byMonth.contains(day.month))
        .where((day) => wanted.contains(day.weekday))
        .toList();
  }

  List<DateTime> _monthDays(DateTime start, int year, int month) {
    if (byMonth.isNotEmpty && !byMonth.contains(month)) return [];
    final length = DateTime.utc(year, month + 1, 0).day;
    final days = [
      for (var day = 1; day <= length; day++) DateTime.utc(year, month, day),
    ];
    if (byDay.isEmpty && byMonthDay.isEmpty) {
      return days.where((day) => day.day == start.day).toList();
    }
    return days
        .where((day) => byMonthDay.isEmpty || _isMonthDay(day))
        .where((day) => byDay.isEmpty || _isNamedWeekday(day, length))
        .toList();
  }

  /// A negative BYMONTHDAY counts back from the month's end.
  bool _isMonthDay(DateTime day) {
    final length = DateTime.utc(day.year, day.month + 1, 0).day;
    return byMonthDay.contains(day.day) ||
        byMonthDay.contains(day.day - length - 1);
  }

  bool _isNamedWeekday(DateTime day, int monthLength) {
    final fromStart = (day.day - 1) ~/ DateTime.daysPerWeek + 1;
    final fromEnd = -((monthLength - day.day) ~/ DateTime.daysPerWeek + 1);
    return byDay.any(
      (entry) =>
          entry.weekday == day.weekday &&
          (entry.ordinal == null ||
              entry.ordinal == fromStart ||
              entry.ordinal == fromEnd),
    );
  }

  List<DateTime> _picked(List<DateTime> days) {
    days.sort();
    if (bySetPosition.isEmpty) return days;
    return [
      for (var i = 0; i < days.length; i++)
        if (bySetPosition.contains(i + 1) ||
            bySetPosition.contains(i - days.length))
          days[i],
    ];
  }

  static Duration _timeOfDay(DateTime time) =>
      Duration(hours: time.hour, minutes: time.minute, seconds: time.second);

  static int? _positive(String? text) {
    final value = int.tryParse(text ?? '');
    return value != null && value > 0 ? value : null;
  }

  static List<int> _numbers(String? text) => [
    for (final item in (text ?? '').split(',')) ?int.tryParse(item),
  ];

  static List<IcsWeekday> _weekdays(String? text) => [
    for (final item in (text ?? '').split(',')) ?_weekday(item),
  ];

  static IcsWeekday? _weekday(String item) {
    if (item.length < 2) return null;
    final cut = item.length - 2;
    final index = _weekdayCodes.indexOf(item.substring(cut));
    if (index < 0) return null;
    return (ordinal: int.tryParse(item.substring(0, cut)), weekday: index + 1);
  }
}
