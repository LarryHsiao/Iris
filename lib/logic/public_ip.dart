import 'package:http/http.dart' as http;

const _ipifyUrl = 'https://api.ipify.org';
const _ipTimeout = Duration(seconds: 6);
const _httpOk = 200;

/// The egress IP as api.ipify.org sees it; null on any failure.
Future<String?> publicIp(http.Client client) async {
  try {
    final response = await client.get(Uri.parse(_ipifyUrl)).timeout(_ipTimeout);
    if (response.statusCode != _httpOk) return null;
    final value = response.body.trim();
    return value.isEmpty ? null : value;
  } catch (_) {
    return null;
  }
}
