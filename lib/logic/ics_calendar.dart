/// Upcoming meetings from an iCalendar subscription.
library;

import 'dart:convert';

import 'package:http/http.dart' as http;

import '../model/samples.dart';
import 'ics_recurrence.dart';
import 'ics_text.dart';
import 'ics_time.dart';
import 'web_json.dart';

const _defaultTitle = 'Event';

final _joinUrl = RegExp(
  r'''(?:msteams:[^\s<>"')]+|https?://(?:teams\.microsoft\.com|teams\.live\.com|[\w-]+\.zoom\.us|zoom\.us|meet\.google\.com|[\w-]+\.webex\.com|webex\.com)/[^\s<>"')]+)''',
  caseSensitive: false,
);

/// The first two timed events that are still running or start within [window].
({CalendarEventSample? current, CalendarEventSample? followUp}) upcomingFromIcs(
  String ics,
  DateTime now, {
  Duration window = const Duration(hours: 4),
}) {
  final horizon = now.add(window);
  final events = parseIcsEvents(ics);
  final overridden = _overriddenInstances(events);
  final candidates = [
    for (final event in events) ..._samples(event, overridden, horizon),
  ].where((s) => s.end.isAfter(now) && s.start.isBefore(horizon)).toList();
  candidates.sort((a, b) {
    final byStart = a.start.compareTo(b.start);
    return byStart != 0 ? byStart : a.end.compareTo(b.end);
  });
  return (
    current: candidates.firstOrNull,
    followUp: candidates.skip(1).firstOrNull,
  );
}

String _instanceKey(IcsEvent event, IcsTime time) =>
    '${event.first('UID')?.value}@${time.instant.millisecondsSinceEpoch}';

/// Instances a RECURRENCE-ID event replaces, including cancelled ones.
Set<String> _overriddenInstances(List<IcsEvent> events) => {
  for (final event in events)
    if (event.first('RECURRENCE-ID') case final id?)
      for (final time in IcsTime.listOf(id)) _instanceKey(event, time),
};

IcsTime? _timeOf(IcsEvent event, String name) {
  final property = event.first(name);
  return property == null ? null : IcsTime.listOf(property).firstOrNull;
}

bool _isHidden(IcsEvent event, IcsTime start) =>
    start.isDateOnly ||
    event.first('X-MICROSOFT-CDO-ALLDAYEVENT')?.value.toUpperCase() == 'TRUE' ||
    event.first('STATUS')?.value.toUpperCase() == 'CANCELLED';

Duration _lengthOf(IcsEvent event, IcsTime start) {
  final end = _timeOf(event, 'DTEND');
  if (end != null) return end.instant.difference(start.instant);
  final written = event.first('DURATION')?.value;
  return parseIcsDuration(written ?? '') ?? Duration.zero;
}

Iterable<CalendarEventSample> _samples(
  IcsEvent event,
  Set<String> overridden,
  DateTime horizon,
) {
  final start = _timeOf(event, 'DTSTART');
  if (start == null || _isHidden(event, start)) return const [];
  final length = _lengthOf(event, start);
  final title = event.first('SUMMARY')?.text.trim() ?? '';
  final join = _joinLink(event);
  return _starts(event, start, overridden, horizon).map(
    (time) => CalendarEventSample(
      title: title.isEmpty ? _defaultTitle : title,
      start: time.instant,
      end: time.instant.add(length),
      joinUrl: join,
    ),
  );
}

Iterable<IcsTime> _starts(
  IcsEvent event,
  IcsTime start,
  Set<String> overridden,
  DateTime horizon,
) {
  final written = event.first('RRULE');
  final isOverride = event.first('RECURRENCE-ID') != null;
  if (written == null || isOverride) return [start];
  final excluded = event.all('EXDATE').expand(IcsTime.listOf).toList();
  final rule = IcsRule.parse(written.value);
  return (rule?.occurrences(start, horizon) ?? [start])
      .where((time) => !excluded.any((out) => _excludes(out, time)))
      .where((time) => !overridden.contains(_instanceKey(event, time)));
}

bool _excludes(IcsTime excluded, IcsTime time) {
  if (!excluded.isDateOnly) {
    return excluded.instant.isAtSameMomentAs(time.instant);
  }
  final a = excluded.wall;
  final b = time.wall;
  return a.year == b.year && a.month == b.month && a.day == b.day;
}

Uri? _joinLink(IcsEvent event) {
  final url = event.first('URL')?.value.trim();
  if (url != null && _joinUrl.hasMatch(url)) return Uri.tryParse(url);
  for (final name in const ['DESCRIPTION', 'LOCATION']) {
    final match = _joinUrl.firstMatch(event.first(name)?.text ?? '');
    if (match != null) {
      return Uri.tryParse(match[0]!.replaceAll('&amp;', '&'));
    }
  }
  return null;
}

class IcsCalendarClient {
  IcsCalendarClient(this._client);

  static const _marker = 'BEGIN:VCALENDAR';

  final http.Client _client;

  /// The feed text, or null when it cannot be fetched or is not a calendar
  /// (a sign-in page, say).
  Future<String?> download(String url) async {
    final address = Uri.tryParse(
      url.trim().replaceFirst(
        RegExp('^webcal://', caseSensitive: false),
        'https://',
      ),
    );
    if (address == null) return null;
    if (!address.isScheme('https') && !address.isScheme('http')) return null;
    try {
      final response = await _client.get(address).timeout(webTimeout);
      if (response.statusCode != 200) return null;
      final body = utf8.decode(response.bodyBytes, allowMalformed: true);
      return body.contains(_marker) ? body : null;
    } on Exception {
      return null;
    }
  }
}
