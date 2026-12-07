import 'package:http/http.dart' as http;

import '../model/samples.dart';
import '../model/tile.dart';
import 'ip_location.dart';
import 'web_json.dart';

class WeatherClient {
  WeatherClient(this._client);

  final http.Client _client;

  /// Looked up once: the bar does not follow a moving machine.
  IpLocation? _location;

  Future<WeatherSample?> sample() async {
    final location = _location ??= await fetchIpLocation(_client);
    if (location == null) return null;
    final url = Uri.https('api.open-meteo.com', '/v1/forecast', {
      'latitude': '${location.latitude}',
      'longitude': '${location.longitude}',
      'current': 'temperature_2m,weather_code',
    });
    final current = (await fetchJsonObject(_client, url))?['current'];
    if (current is! Map) return null;
    final temperature = current['temperature_2m'];
    final code = current['weather_code'];
    if (temperature is! num || code is! num) return null;
    return WeatherSample(
      temperatureC: temperature.toDouble(),
      code: code.toInt(),
      city: location.city,
    );
  }
}

String temperatureText(double celsius, WeatherUnit unit) {
  final value = switch (unit) {
    WeatherUnit.celsius => celsius,
    WeatherUnit.fahrenheit => celsius * 9 / 5 + 32,
  };
  return '${value.round()}°';
}

String conditionText(int code) => switch (code) {
  0 => 'Skies clear',
  1 || 2 => 'A few clouds',
  3 => 'Under a grey sky',
  45 || 48 => 'A soft fog',
  51 || 53 || 55 => 'A light drizzle',
  56 || 57 => 'Freezing drizzle',
  61 || 63 || 80 || 81 => 'Steady rain',
  65 || 82 => 'Heavy rain',
  66 || 67 => 'Freezing rain',
  71 || 73 || 85 => 'Snow falls',
  75 || 86 => 'Heavy snow',
  77 => 'Snow grains drift',
  95 => 'Thunder rolls',
  96 || 99 => 'Hail and thunder',
  _ => 'The sky holds',
};

String weatherPrimaryText(WeatherSample sample, WeatherUnit unit) =>
    '${conditionText(sample.code)}, '
    '${temperatureText(sample.temperatureC, unit)}';

String weatherSecondaryText(WeatherSample sample, DateTime now) {
  String two(int value) => value.toString().padLeft(2, '0');
  final time = '${two(now.hour)}:${two(now.minute)}';
  final city = sample.city;
  return city == null || city.isEmpty ? time : '$city · $time';
}
