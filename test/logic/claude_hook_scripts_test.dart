@TestOn('windows')
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:iris/logic/claude_monitor.dart';
import 'package:iris/model/samples.dart';

/// Runs the shipped scripts for real, with the profile pointed at a temp folder.
void main() {
  late Directory home;

  setUp(() => home = Directory.systemTemp.createTempSync('iris-home'));
  tearDown(() => home.deleteSync(recursive: true));

  Future<void> run(String script, String payload) async {
    final process = await Process.start(
      'powershell',
      [
        '-NoProfile',
        '-ExecutionPolicy',
        'Bypass',
        '-File',
        File('assets/claude-hooks/$script').absolute.path,
      ],
      environment: {'USERPROFILE': home.path},
    );
    process.stdin.add(utf8.encode(payload));
    await process.stdin.close();
    final out = process.stdout.transform(utf8.decoder).join();
    await process.stderr.drain<void>();
    expect(await process.exitCode, 0);
    expect(await out, isEmpty);
  }

  ClaudeState read() =>
      ClaudeMonitor(Directory.fromUri(home.uri.resolve('.claude/iris-status/')))
          .sample(DateTime.now());

  List<Object?> fields(ClaudeSession s) => [s.id, s.project, s.status, s.tool];

  test('on writes a marker the monitor reads, off removes it', () async {
    const expected = ['s1', 'Ünïcode 專案', ClaudeStatus.tool, 'Bash'];
    await run(
      'iris-claude-on.ps1',
      jsonEncode({
        'session_id': 's1',
        'cwd': r'C:\work\Ünïcode 專案',
        'tool_name': 'Bash',
      }),
    );
    expect(fields(read().sessions.single), expected);
    await run('iris-claude-off.ps1', jsonEncode({'session_id': 's1'}));
    expect(read().isActive, isFalse);
  });

  test('a payload without a tool or folder reads as thinking', () async {
    const expected = ['unknown', 'unknown', ClaudeStatus.thinking, null];
    await run('iris-claude-on.ps1', '{}');
    expect(fields(read().sessions.single), expected);
  });

  test('bad input still exits zero and writes nothing', () async {
    const expected = false;
    for (final script in ['iris-claude-on.ps1', 'iris-claude-off.ps1']) {
      await run(script, 'not json');
      await run(script, '');
    }
    expect(read().isActive, expected);
  });
}
