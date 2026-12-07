import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:iris/logic/claude_monitor.dart';
import 'package:iris/model/samples.dart';

void main() {
  late Directory directory;
  final now = DateTime.fromMillisecondsSinceEpoch(2000000000);

  setUp(() => directory = Directory.systemTemp.createTempSync('iris-status'));
  tearDown(() => directory.deleteSync(recursive: true));

  File write(String name, Object content) {
    final file = File.fromUri(directory.uri.resolve(name));
    file.writeAsStringSync(content is String ? content : jsonEncode(content));
    return file;
  }

  Map<String, Object?> marker(String id, int age) => {
    'sessionId': id,
    'project': 'Iris',
    'status': 'tool',
    'tool': 'Bash',
    'since': 2000000 - age,
  };

  test('reads live markers', () {
    const expected = ['a', 'Iris', ClaudeStatus.tool, 'Bash'];
    write('a.json', marker('a', 180));
    final session = ClaudeMonitor(directory).sample(now).sessions.single;
    expect([
      session.id,
      session.project,
      session.status,
      session.tool,
    ], expected);
    expect(session.since, now.subtract(const Duration(seconds: 180)));
  });

  test('deletes stale markers', () {
    const expected = false;
    final file = write('old.json', marker('old', 181));
    expect(ClaudeMonitor(directory).sample(now).isActive, expected);
    expect(file.existsSync(), expected);
  });

  test('skips files that are not markers', () {
    const expected = false;
    write('notes.txt', marker('t', 1));
    write('.hidden.json', marker('h', 1));
    write('broken.json', '{');
    write('list.json', <Object>[]);
    write('status.json', {...marker('s', 1), 'status': 'asleep'});
    write('since.json', {...marker('n', 1), 'since': 'now'});
    expect(ClaudeMonitor(directory).sample(now).isActive, expected);
  });

  test('a missing directory is idle', () {
    const expected = false;
    final missing = Directory.fromUri(directory.uri.resolve('none/'));
    expect(ClaudeMonitor(missing).sample(now).isActive, expected);
  });

  test('the default directory sits under the home folder', () {
    const expected = ['.claude', 'iris-status'];
    final parts = ClaudeMonitor.defaultDirectory().uri.pathSegments
        .where((part) => part.isNotEmpty)
        .toList();
    expect(parts.sublist(parts.length - 2), expected);
  });
}
