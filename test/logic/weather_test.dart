import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:iris/logic/weather.dart';
import 'package:iris/model/samples.dart';
import 'package:iris/model/tile.dart';

import 'web_fixtures.dart';

const _forecast = {
  'current': {'temperature_2m': 18.4, 'weather_code': 2},
};

void main() {
  test('samples the forecast and looks the location up once', () async {
    const expected = 3;
    final seen = <http.Request>[];
    final client = WeatherClient(
      hosts({'ipwho.is': taipei, 'api.open-meteo.com': _forecast}, seen),
    );
    final first = await client.sample();
    await client.sample();
    expect(first?.temperatureC, 18.4);
    expect(first?.code, 2);
    expect(first?.city, 'Taipei');
    expect(seen, hasLength(expected));
    expect(seen[1].url.queryParameters['latitude'], '25.0');
  });

  test('is null when the location is refused', () async {
    const WeatherSample? expected = null;
    final client = WeatherClient(
      hosts({
        'ipwho.is': {'success': false},
      }),
    );
    expect(await client.sample(), expected);
  });

  test('is null when offline or the body is not the forecast', () async {
    const WeatherSample? expected = null;
    expect(await WeatherClient(hosts({})).sample(), expected);
    for (final body in <Object>['<html>', <String, Object>{}]) {
      final client = WeatherClient(
        hosts({'ipwho.is': taipei, 'api.open-meteo.com': body}),
      );
      expect(await client.sample(), expected);
    }
  });

  test('rounds temperatures in both units', () {
    const expected = ['18°', '65°'];
    expect([
      temperatureText(18.4, WeatherUnit.celsius),
      temperatureText(18.4, WeatherUnit.fahrenheit),
    ], expected);
  });

  test('words each condition group', () {
    const expected = {
      0: 'Skies clear',
      2: 'A few clouds',
      3: 'Under a grey sky',
      48: 'A soft fog',
      53: 'A light drizzle',
      57: 'Freezing drizzle',
      81: 'Steady rain',
      82: 'Heavy rain',
      66: 'Freezing rain',
      85: 'Snow falls',
      86: 'Heavy snow',
      77: 'Snow grains drift',
      95: 'Thunder rolls',
      99: 'Hail and thunder',
      42: 'The sky holds',
    };
    final actual = {
      for (final code in expected.keys) code: conditionText(code),
    };
    expect(actual, expected);
  });

  test('narrates the sample', () {
    const expected = ['Skies clear, 18°', 'Taipei · 09:05', '09:05'];
    const sample = WeatherSample(temperatureC: 18, code: 0, city: 'Taipei');
    final now = DateTime(2026, 1, 1, 9, 5);
    expect([
      weatherPrimaryText(sample, WeatherUnit.celsius),
      weatherSecondaryText(sample, now),
      weatherSecondaryText(
        const WeatherSample(temperatureC: 18, code: 0, city: ''),
        now,
      ),
    ], expected);
  });
}
