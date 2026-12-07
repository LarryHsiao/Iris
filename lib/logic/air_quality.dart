import 'dart:math';

import 'package:http/http.dart' as http;

import '../model/samples.dart';
import 'ip_location.dart';
import 'web_json.dart';

enum AqiBand {
  good('Good', 0xFF59CC73),
  fair('Fair', 0xFFA6CC4D),
  moderate('Mod', 0xFFF2CC40),
  poor('Poor', 0xFFF28C33),
  veryPoor('V.Poor', 0xFFEB4D4D),
  extreme('Hazard', 0xFFA640A6);

  const AqiBand(this.label, this.color);

  final String label;

  /// 0xAARRGGBB.
  final int color;

  static const _width = 20;

  static AqiBand of(int aqi) {
    final index = aqi < 0 ? 0 : aqi ~/ _width;
    return values[min(index, values.length - 1)];
  }
}

enum PollenLevel {
  none('—'),
  low('Low'),
  moderate('Mod'),
  high('High'),
  veryHigh('V.High');

  const PollenLevel(this.short);

  final String short;

  static PollenLevel grass(double count) => _bucket(count, const [10, 50, 200]);
  static PollenLevel tree(double count) => _bucket(count, const [10, 50, 100]);
  static PollenLevel weed(double count) => _bucket(count, const [10, 30, 100]);

  static PollenLevel _bucket(double count, List<double> ceilings) {
    if (count <= 0) return none;
    final index = ceilings.indexWhere((ceiling) => count < ceiling);
    return index < 0 ? veryHigh : values[low.index + index];
  }
}

class AirQualityClient {
  AirQualityClient(this._client);

  static const _fields =
      'european_aqi,pm2_5,pm10,grass_pollen,birch_pollen,alder_pollen,'
      'olive_pollen,mugwort_pollen,ragweed_pollen';

  final http.Client _client;
  IpLocation? _location;

  Future<AirQualitySample?> sample() async {
    final location = _location ??= await fetchIpLocation(_client);
    if (location == null) return null;
    final url = Uri.https('air-quality-api.open-meteo.com', '/v1/air-quality', {
      'latitude': '${location.latitude}',
      'longitude': '${location.longitude}',
      'current': _fields,
    });
    final current = (await fetchJsonObject(_client, url))?['current'];
    return current is Map ? _decode(current) : null;
  }

  static AirQualitySample _decode(Map<Object?, Object?> current) {
    double? read(String key) {
      final value = current[key];
      return value is num ? value.toDouble() : null;
    }

    double? highest(List<String> keys) {
      final present = keys.map(read).nonNulls;
      return present.isEmpty ? null : present.reduce(max);
    }

    return AirQualitySample(
      aqi: (read('european_aqi') ?? 0).round(),
      pm25: read('pm2_5'),
      pm10: read('pm10'),
      grassPollen: read('grass_pollen'),
      treePollen: highest(['birch_pollen', 'alder_pollen', 'olive_pollen']),
      weedPollen: highest(['mugwort_pollen', 'ragweed_pollen']),
    );
  }
}
