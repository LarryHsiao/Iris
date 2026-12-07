import 'package:flutter_test/flutter_test.dart';
import 'package:iris/logic/air_quality.dart';
import 'package:iris/model/samples.dart';

import 'web_fixtures.dart';

const _host = 'air-quality-api.open-meteo.com';

void main() {
  test('decodes a sample, taking the worst tree and weed pollen', () async {
    const expected = [42, 12.0, null, 5.0, 28.0, null];
    final client = AirQualityClient(
      hosts({
        'ipwho.is': taipei,
        _host: {
          'current': {
            'european_aqi': 41.6,
            'pm2_5': 12,
            'pm10': null,
            'grass_pollen': 5,
            'birch_pollen': 3,
            'alder_pollen': 28,
            'olive_pollen': null,
          },
        },
      }),
    );
    final s = (await client.sample())!;
    expect([
      s.aqi,
      s.pm25,
      s.pm10,
      s.grassPollen,
      s.treePollen,
      s.weedPollen,
    ], expected);
  });

  test('is null without a location or a current block', () async {
    const AirQualitySample? expected = null;
    expect(await AirQualityClient(hosts({})).sample(), expected);
    final empty = hosts({'ipwho.is': taipei, _host: <String, Object>{}});
    expect(await AirQualityClient(empty).sample(), expected);
  });

  test('bands change at every twentieth point', () {
    const expected = [
      AqiBand.good,
      AqiBand.good,
      AqiBand.fair,
      AqiBand.moderate,
      AqiBand.poor,
      AqiBand.veryPoor,
      AqiBand.extreme,
      AqiBand.extreme,
    ];
    const readings = [-1, 19, 20, 40, 60, 99, 100, 500];
    expect(readings.map(AqiBand.of).toList(), expected);
    expect(AqiBand.of(0).label, 'Good');
    expect(AqiBand.of(0).color, 0xFF59CC73);
  });

  test('pollen levels use per-family thresholds', () {
    const expected = ['—', 'Low', 'Mod', 'High', 'V.High', 'High', 'High'];
    expect([
      PollenLevel.grass(0).short,
      PollenLevel.grass(9).short,
      PollenLevel.grass(10).short,
      PollenLevel.grass(199).short,
      PollenLevel.grass(200).short,
      PollenLevel.tree(50).short,
      PollenLevel.weed(30).short,
    ], expected);
  });
}
