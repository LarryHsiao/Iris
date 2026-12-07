import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:iris/logic/lyrics.dart';

import 'web_fixtures.dart';

const _lrc =
    '[ar:Someone]\r\n[00:12.50] second \r\n[00:01.00]first\r\n'
    '[01:00.250]third';

void main() {
  test('picks the last line that has started', () {
    const expected = [null, 'first', 'first', 'second', 'second', 'third'];
    final lyrics = SyncedLyrics.parse(_lrc);
    const times = [0.5, 1.0, 12.4, 12.5, 60.2, 60.25];
    expect(times.map(lyrics.lineAt).toList(), expected);
  });

  test('has no line when nothing is stamped', () {
    const String? expected = null;
    expect(SyncedLyrics.parse('plain words').lineAt(10), expected);
  });

  test('fetches by title and artist with the app user agent', () async {
    const expected = 'héllo';
    final seen = <http.Request>[];
    final client = LyricsClient(
      hosts({
        'lrclib.net': {'syncedLyrics': '[00:00.00]héllo'},
      }, seen),
    );
    final lyrics = await client.fetch('A & B', 'C');
    expect(lyrics?.lineAt(1), expected);
    expect(seen.single.url.queryParameters['track_name'], 'A & B');
    expect(seen.single.url.queryParameters['artist_name'], 'C');
    expect(seen.single.headers['User-Agent'], 'Iris/0.1');
  });

  test('is null without synced lyrics or a connection', () async {
    const SyncedLyrics? expected = null;
    final plain = hosts({
      'lrclib.net': {'syncedLyrics': null},
    });
    expect(await LyricsClient(plain).fetch('a', 'b'), expected);
    expect(await LyricsClient(hosts({})).fetch('a', 'b'), expected);
  });
}
