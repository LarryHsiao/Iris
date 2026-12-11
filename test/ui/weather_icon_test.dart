import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iris/ui/weather_icon.dart';

void main() {
  test('drizzle shows an umbrella', () {
    const expected = Icons.umbrella;
    for (final code in [51, 53, 55, 56, 57]) {
      expect(weatherIcon(code), expected, reason: 'code $code');
    }
  });

  test('every other condition keeps its icon', () {
    const expected = {
      0: Icons.sunny,
      1: Icons.filter_drama,
      2: Icons.filter_drama,
      3: Icons.cloud,
      45: Icons.foggy,
      48: Icons.foggy,
      61: Icons.water_drop,
      63: Icons.water_drop,
      65: Icons.water_drop,
      66: Icons.water_drop,
      67: Icons.water_drop,
      80: Icons.water_drop,
      81: Icons.water_drop,
      82: Icons.water_drop,
      71: Icons.cloudy_snowing,
      73: Icons.cloudy_snowing,
      75: Icons.cloudy_snowing,
      77: Icons.cloudy_snowing,
      85: Icons.cloudy_snowing,
      86: Icons.cloudy_snowing,
      95: Icons.thunderstorm,
      96: Icons.thunderstorm,
      99: Icons.thunderstorm,
    };
    final actual = {for (final code in expected.keys) code: weatherIcon(code)};
    expect(actual, expected);
  });

  test('an unknown code shows a question mark', () {
    const expected = Icons.help_outline;
    expect(weatherIcon(42), expected);
  });
}
