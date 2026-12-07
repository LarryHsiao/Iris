import 'dart:convert';

import 'package:http/http.dart' as http;

const webTimeout = Duration(seconds: 15);

/// The JSON object at [url], or null for any network or format failure: every
/// caller shows "no data" rather than an error.
///
/// The status code is not consulted; an error body lacks the expected fields.
Future<Map<String, Object?>?> fetchJsonObject(
  http.Client client,
  Uri url, {
  Map<String, String>? headers,
}) async {
  try {
    final response = await client
        .get(url, headers: headers)
        .timeout(webTimeout);
    final decoded = jsonDecode(utf8.decode(response.bodyBytes));
    return decoded is Map<String, Object?> ? decoded : null;
  } on Exception {
    return null;
  }
}
