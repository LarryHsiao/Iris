@TestOn('mac-os')
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:iris/logic/claude_monitor.dart';
import 'package:iris/model/samples.dart';

/// Runs the shipped shell scripts for real, with HOME pointed at a temp folder.
void main() {
  late Directory home;

  setUp(() => home = Directory.systemTemp.createTempSync('iris-home'));
  tearDown(() => home.deleteSync(recursive: true));

  Future<void> run(String script, String payload) async {
    final process = await Process.start(
      'bash',
      [File('assets/claude-hooks/$script').absolute.path],
      environment: {'HOME': home.path},
    );
    process.stdin.add(utf8.encode(payload));
    await process.stdin.close();
    await process.exitCode;
  }

  ClaudeState sample() =>
      ClaudeMonitor(Directory('${home.path}/.claude/iris-status'))
          .sample(DateTime.now());

  const payload = '{"session_id":"abc","cwd":"/work/iris"}';

  test('the on script leaves a marker the monitor reads', () async {
    const expected = (count: 1, project: 'iris');
    await run('iris-claude-on.sh', payload);
    final sessions = sample().sessions;
    expect((
      count: sessions.length,
      project: sessions.isEmpty ? null : sessions.first.project,
    ), expected);
  });

  test('the off script takes the marker away', () async {
    const expected = false;
    await run('iris-claude-on.sh', payload);
    await run('iris-claude-off.sh', payload);
    expect(sample().isActive, expected);
  });
}
