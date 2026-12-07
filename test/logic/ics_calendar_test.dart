import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:iris/logic/ics_calendar.dart';

String _calendar(List<List<String>> events) => [
  'BEGIN:VCALENDAR',
  for (final event in events) ...['BEGIN:VEVENT', ...event, 'END:VEVENT'],
  'END:VCALENDAR',
].join('\r\n');

DateTime _utc(int month, int day, [int hour = 0, int minute = 0]) =>
    DateTime.utc(2026, month, day, hour, minute).toLocal();

DateTime? _next(List<String> event, DateTime now) => upcomingFromIcs(
  _calendar([event]),
  now,
  window: const Duration(days: 400),
).current?.start;

/// The first [take] instance starts, found by walking past each one.
List<DateTime> _series(List<String> event, DateTime from, int take) {
  final starts = <DateTime>[];
  var now = from;
  while (starts.length < take) {
    final start = _next(event, now);
    if (start == null) break;
    starts.add(start);
    now = start.add(const Duration(hours: 2));
  }
  return starts;
}

List<String> _repeating(String start, String rule) => [
  'UID:r',
  'DTSTART:$start',
  'DURATION:PT1H',
  'RRULE:$rule',
];

void main() {
  final noon = _utc(3, 2, 12);

  test('picks the running event and the one after it', () {
    const expected = ['Running', 'Next'];
    final result = upcomingFromIcs(
      _calendar([
        ['SUMMARY:Later', 'DTSTART:20260302T150000Z', 'DURATION:PT1H'],
        ['SUMMARY:Next', 'DTSTART:20260302T130000Z', 'DTEND:20260302T133000Z'],
        ['SUMMARY:Running', 'DTSTART:20260302T113000Z', 'DURATION:PT1H'],
        ['SUMMARY:Over', 'DTSTART:20260302T100000Z', 'DTEND:20260302T120000Z'],
      ]),
      noon,
    );
    expect([result.current?.title, result.followUp?.title], expected);
    expect(result.current?.end, _utc(3, 2, 12, 30));
  });

  test('ignores events beyond the window, all-day and cancelled ones', () {
    const Object? expected = null;
    final result = upcomingFromIcs(
      _calendar([
        ['DTSTART:20260302T160000Z', 'DURATION:PT1H'],
        ['DTSTART;VALUE=DATE:20260302', 'DTEND;VALUE=DATE:20260303'],
        [
          'DTSTART:20260302T130000Z',
          'DURATION:PT1H',
          'X-MICROSOFT-CDO-ALLDAYEVENT:TRUE',
        ],
        ['DTSTART:20260302T130000Z', 'DURATION:PT1H', 'STATUS:CANCELLED'],
        ['SUMMARY:No start'],
        ['DTSTART:garbage'],
      ]),
      noon,
    );
    expect(result.current, expected);
  });

  test('unfolds lines, unescapes text and defaults the title', () {
    const expected = 'Plan, review; and\nship';
    final result = upcomingFromIcs(
      _calendar([
        [
          r'SUMMARY:Plan\, rev',
          r' iew\; and\nship',
          'DTSTART:20260302T130000Z',
          'DURATION:PT1H',
        ],
        ['DTSTART:20260302T140000Z', 'DURATION:PT1H'],
      ]),
      noon,
    );
    expect(result.current?.title, expected);
    expect(result.followUp?.title, 'Event');
  });

  test('keeps alarm properties out of the event', () {
    const expected = 'Real';
    final result = upcomingFromIcs(
      _calendar([
        [
          'DTSTART:20260302T130000Z',
          'DURATION:P0DT1H0M0S',
          'BEGIN:VALARM',
          'SUMMARY:Alarm',
          'END:VALARM',
          'SUMMARY:Real',
        ],
      ]),
      noon,
    );
    expect(result.current?.title, expected);
  });

  test('reads floating times as local', () {
    final expected = DateTime(2026, 3, 2, 13);
    final event = ['DTSTART:20260302T130000', 'DURATION:PT1H'];
    expect(_next(event, DateTime(2026, 3, 2, 12)), expected);
  });

  test('converts IANA and Windows zone names', () {
    final expected = _utc(3, 2, 13);
    for (final zone in [
      'Asia/Taipei',
      'Taipei Standard Time',
      '"Taipei Standard Time"',
    ]) {
      final event = ['DTSTART;TZID=$zone:20260302T210000', 'DURATION:PT1H'];
      expect(_next(event, noon), expected, reason: zone);
    }
  });

  test('reads an unknown zone as floating', () {
    final expected = DateTime(2026, 3, 2, 13);
    final event = [
      'DTSTART;TZID=Customized Time Zone:20260302T130000',
      'DURATION:PT1H',
    ];
    expect(_next(event, DateTime(2026, 3, 2, 12)), expected);
  });

  test('keeps the wall time across a daylight saving change', () {
    final expected = [_utc(3, 6, 14), _utc(3, 13, 13)];
    final event = [
      'DTSTART;TZID=Eastern Standard Time:20260306T090000',
      'DURATION:PT1H',
      'RRULE:FREQ=WEEKLY',
    ];
    expect(_series(event, _utc(3, 6), 2), expected);
  });

  test('daily with interval and count', () {
    final expected = [_utc(3, 2, 9), _utc(3, 4, 9), _utc(3, 6, 9)];
    final event = _repeating(
      '20260302T090000Z',
      'FREQ=DAILY;INTERVAL=2;COUNT=3',
    );
    expect(_series(event, _utc(3, 1), 5), expected);
  });

  test('until is inclusive, as a time or a date', () {
    final expected = [_utc(3, 2, 9), _utc(3, 3, 9)];
    final exact = _repeating(
      '20260302T090000Z',
      'FREQ=DAILY;UNTIL=20260303T090000Z',
    );
    expect(_series(exact, _utc(3, 1), 5), expected);
    final dated = [
      'DTSTART:20260302T090000',
      'DURATION:PT1H',
      'RRULE:FREQ=DAILY;UNTIL=20260303',
    ];
    expect(_series(dated, DateTime(2026, 3), 5), [
      DateTime(2026, 3, 2, 9),
      DateTime(2026, 3, 3, 9),
    ]);
  });

  test('weekly on several days every other week', () {
    final expected = [
      _utc(3, 2, 9),
      _utc(3, 4, 9),
      _utc(3, 16, 9),
      _utc(3, 18, 9),
    ];
    final event = _repeating(
      '20260302T090000Z',
      'FREQ=WEEKLY;INTERVAL=2;BYDAY=MO,WE;WKST=SU',
    );
    expect(_series(event, _utc(3, 1), 4), expected);
  });

  test('finds today in a series that began years ago', () {
    final expected = _utc(3, 2, 13);
    final event = _repeating('20180101T130000Z', 'FREQ=DAILY');
    expect(_next(event, noon), expected);
  });

  test('monthly by ordinal weekday', () {
    final expected = [_utc(3, 10, 9), _utc(4, 14, 9), _utc(5, 12, 9)];
    for (final rule in [
      'FREQ=MONTHLY;BYDAY=2TU',
      'FREQ=MONTHLY;BYDAY=TU;BYSETPOS=2',
    ]) {
      final event = _repeating('20260310T090000Z', rule);
      expect(_series(event, _utc(3, 1), 3), expected, reason: rule);
    }
  });

  test('monthly by last weekday and last day', () {
    final expected = [_utc(3, 27, 9), _utc(4, 24, 9)];
    final byDay = _repeating('20260327T090000Z', 'FREQ=MONTHLY;BYDAY=-1FR');
    final byDate = _repeating('20260331T090000Z', 'FREQ=MONTHLY;BYMONTHDAY=-1');
    expect(_series(byDay, _utc(3, 1), 2), expected);
    expect(_series(byDate, _utc(3, 1), 2), [_utc(3, 31, 9), _utc(4, 30, 9)]);
  });

  test('monthly skips months without the day', () {
    final expected = [_utc(1, 31, 9), _utc(3, 31, 9), _utc(5, 31, 9)];
    final event = _repeating('20260131T090000Z', 'FREQ=MONTHLY');
    expect(_series(event, _utc(1, 1), 3), expected);
  });

  test('yearly, plain and by month', () {
    final expected = _utc(3, 5, 9);
    for (final rule in ['FREQ=YEARLY', 'FREQ=YEARLY;BYMONTH=3;BYMONTHDAY=5']) {
      final event = _repeating('20200305T090000Z', rule);
      expect(_next(event, noon), expected, reason: rule);
    }
  });

  test('keeps only the first instance of an unsupported rule', () {
    final expected = [_utc(3, 2, 9)];
    for (final rule in [
      'FREQ=HOURLY',
      'FREQ=YEARLY;BYDAY=2MO',
      'FREQ=DAILY;BYHOUR=9',
    ]) {
      final event = _repeating('20260302T090000Z', rule);
      expect(_series(event, _utc(3, 1), 3), expected, reason: rule);
    }
  });

  test('drops excluded instances, by time or by date', () {
    final expected = [_utc(3, 2, 9), _utc(3, 5, 9)];
    final event = [
      ..._repeating('20260302T090000Z', 'FREQ=DAILY;COUNT=4'),
      'EXDATE:20260303T090000Z',
      'EXDATE;VALUE=DATE:20260304',
    ];
    expect(_series(event, _utc(3, 1), 4), expected);
  });

  test('an override replaces or cancels its instance', () {
    const expected = ['Moved', 'Daily'];
    final result = upcomingFromIcs(
      _calendar([
        [
          'UID:s',
          'SUMMARY:Daily',
          'DTSTART:20260302T130000Z',
          'DURATION:PT30M',
          'RRULE:FREQ=DAILY',
        ],
        [
          'UID:s',
          'SUMMARY:Moved',
          'RECURRENCE-ID:20260302T130000Z',
          'DTSTART:20260302T150000Z',
          'DURATION:PT30M',
        ],
        [
          'UID:s',
          'RECURRENCE-ID:20260303T130000Z',
          'DTSTART:20260303T130000Z',
          'STATUS:CANCELLED',
        ],
      ]),
      noon,
      window: const Duration(hours: 50),
    );
    expect([result.current?.title, result.followUp?.title], expected);
    expect(result.followUp?.start, _utc(3, 4, 13));
  });

  test('finds the join link in URL, description or location', () {
    const expected = 'https://acme.zoom.us/j/1?a=1&b=2';
    Uri? join(List<String> extra) => upcomingFromIcs(
      _calendar([
        ['DTSTART:20260302T130000Z', 'DURATION:PT1H', ...extra],
      ]),
      noon,
    ).current?.joinUrl;

    const escaped = 'https://acme.zoom.us/j/1?a=1&amp;b=2';
    expect(join(['URL:$expected']), Uri.parse(expected));
    expect(
      join(['URL:https://example.com', 'DESCRIPTION:Join <$escaped>']),
      Uri.parse(expected),
    );
    expect(
      join([r'LOCATION:Room\nmsteams:/l/meetup-join/x']),
      Uri.parse('msteams:/l/meetup-join/x'),
    );
    expect(join(['DESCRIPTION:https://example.com/x']), null);
  });

  test('downloads webcal addresses over https', () async {
    const expected = 'https://example.com/a.ics';
    Uri? asked;
    final client = IcsCalendarClient(
      MockClient((request) async {
        asked = request.url;
        return http.Response('BEGIN:VCALENDAR', 200);
      }),
    );
    expect(await client.download(' webcal://example.com/a.ics '), isNotNull);
    expect(asked.toString(), expected);
  });

  test('download is null on every failure', () async {
    const String? expected = null;
    Future<String?> get(
      Future<http.Response> Function() answer, [
      String url = 'https://example.com',
    ]) => IcsCalendarClient(MockClient((_) => answer())).download(url);

    Future<http.Response> ok() async => http.Response('BEGIN:VCALENDAR', 200);
    expect(await get(() async => http.Response('', 404)), expected);
    expect(await get(() async => http.Response('<html>', 200)), expected);
    expect(await get(() => throw http.ClientException('offline')), expected);
    expect(await get(ok, ''), expected);
    expect(await get(ok, 'file:///c:/a.ics'), expected);
  });
}
