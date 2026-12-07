import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

/// Answers by host; an unlisted host fails like a dropped connection.
MockClient hosts(Map<String, Object> bodies, [List<http.Request>? seen]) =>
    MockClient((request) async {
      seen?.add(request);
      final body = bodies[request.url.host];
      if (body == null) throw http.ClientException('offline');
      final text = body is String ? body : jsonEncode(body);
      return http.Response.bytes(utf8.encode(text), 200);
    });

const taipei = {
  'success': true,
  'latitude': 25,
  'longitude': 121.5,
  'city': 'Taipei',
};
