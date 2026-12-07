import 'package:http/http.dart' as http;

import 'web_json.dart';

class LyricLine {
  const LyricLine(this.seconds, this.text);

  final double seconds;
  final String text;
}

class SyncedLyrics {
  /// [lines] must already be in time order.
  const SyncedLyrics(this.lines);

  final List<LyricLine> lines;

  static final _stamped = RegExp(r'\[(\d+):(\d+)\.(\d+)\](.*)');

  static SyncedLyrics parse(String lrc) {
    final lines = <LyricLine>[];
    for (final raw in lrc.split('\n')) {
      final match = _stamped.firstMatch(raw);
      if (match == null) continue;
      final seconds =
          int.parse(match[1]!) * 60 +
          int.parse(match[2]!) +
          double.parse('0.${match[3]}');
      lines.add(LyricLine(seconds, match[4]!.trim()));
    }
    lines.sort((a, b) => a.seconds.compareTo(b.seconds));
    return SyncedLyrics(lines);
  }

  /// The last line that has started by [seconds].
  String? lineAt(double seconds) {
    var low = 0;
    var high = lines.length - 1;
    String? best;
    while (low <= high) {
      final middle = (low + high) ~/ 2;
      if (lines[middle].seconds <= seconds) {
        best = lines[middle].text;
        low = middle + 1;
      } else {
        high = middle - 1;
      }
    }
    return best;
  }
}

class LyricsClient {
  LyricsClient(this._client);

  static const _userAgent = 'Iris/0.1';

  final http.Client _client;

  Future<SyncedLyrics?> fetch(String title, String artist) async {
    final url = Uri.https('lrclib.net', '/api/get', {
      'track_name': title,
      'artist_name': artist,
    });
    final json = await fetchJsonObject(
      _client,
      url,
      headers: const {'User-Agent': _userAgent},
    );
    final synced = json?['syncedLyrics'];
    return synced is String ? SyncedLyrics.parse(synced) : null;
  }
}
