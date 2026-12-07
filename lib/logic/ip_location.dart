import 'package:http/http.dart' as http;

import 'web_json.dart';

class IpLocation {
  const IpLocation({
    required this.latitude,
    required this.longitude,
    this.city,
  });

  final double latitude;
  final double longitude;
  final String? city;
}

Future<IpLocation?> fetchIpLocation(http.Client client) async {
  final json = await fetchJsonObject(client, Uri.https('ipwho.is', '/'));
  if (json == null || json['success'] == false) return null;
  final latitude = json['latitude'];
  final longitude = json['longitude'];
  if (latitude is! num || longitude is! num) return null;
  final city = json['city'];
  return IpLocation(
    latitude: latitude.toDouble(),
    longitude: longitude.toDouble(),
    city: city is String ? city : null,
  );
}
