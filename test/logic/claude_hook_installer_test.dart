import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:iris/logic/claude_hook_installer.dart';

void main() {
  late Directory root;
  late ClaudeHookInstaller installer;

  setUp(() {
    root = Directory.systemTemp.createTempSync('iris claude ');
    installer = ClaudeHookInstaller(
      claudeRoot: root,
      onScript: 'on',
      offScript: 'off',
    );
  });
  tearDown(() => root.deleteSync(recursive: true));

  File file(String relative) => File.fromUri(root.uri.resolve(relative));
  Map<String, Object?> settings() =>
      jsonDecode(file('settings.json').readAsStringSync())
          as Map<String, Object?>;
  List<File> backups() => root
      .listSync()
      .whereType<File>()
      .where((f) => f.path.contains('.iris-bak.'))
      .toList();

  test('installs into an empty root', () async {
    const expected = ['UserPromptSubmit', 'PreToolUse', 'PostToolUse', 'Stop'];
    expect(installer.isInstalled, isFalse);
    await installer.install();
    final hooks = settings()['hooks'] as Map;
    expect(hooks.keys, expected);
    expect(file('hooks/iris-claude-on.ps1').readAsStringSync(), 'on');
    expect(file('hooks/iris-claude-off.ps1').readAsStringSync(), 'off');
    expect(installer.isInstalled, isTrue);
    expect(backups(), isEmpty);
  });

  test('writes the PowerShell command with forward slashes', () async {
    final path = file('hooks/iris-claude-off.ps1').absolute.path
        .replaceAll(r'\', '/');
    final expected =
        'powershell -NoProfile -ExecutionPolicy Bypass -File "$path"';
    await installer.install();
    final stop = (settings()['hooks'] as Map)['Stop'] as List;
    final hook = ((stop.single as Map)['hooks'] as List).single as Map;
    expect(hook['command'], expected);
  });

  test('keeps existing entries and backs the file up first', () async {
    const expected =
        '{"model":"x","hooks":{"Stop":[{"hooks":[{"command":"mine"}]}]}}';
    file('settings.json').writeAsStringSync(expected);
    await installer.install();
    final stop = (settings()['hooks'] as Map)['Stop'] as List;
    expect(settings()['model'], 'x');
    expect(stop, hasLength(2));
    expect(jsonEncode(stop.first), contains('mine'));
    expect(backups().single.readAsStringSync(), expected);
  });

  test('a second install changes nothing', () async {
    await installer.install();
    final expected = file('settings.json').readAsStringSync();
    await installer.install();
    expect(file('settings.json').readAsStringSync(), expected);
    expect(backups(), isEmpty);
  });

  test('refuses settings it cannot understand', () async {
    final refusal = isA<ClaudeHookException>().having(
      (e) => e.message,
      'message',
      contains('settings.json'),
    );
    for (final expected in [
      '{ // comment',
      '[]',
      '{"hooks":[]}',
      '{"hooks":{"Stop":{}}}',
    ]) {
      file('settings.json').writeAsStringSync(expected);
      await expectLater(installer.install(), throwsA(refusal));
      expect(file('settings.json').readAsStringSync(), expected);
      expect(installer.isInstalled, isFalse);
    }
  });

  test('accepts an empty file and a byte order mark', () async {
    for (final content in ['', '\uFEFF{"model":"x"}']) {
      file('settings.json').writeAsStringSync(content);
      await installer.install();
      expect(installer.isInstalled, isTrue);
    }
  });

  test('is not installed once a script is gone', () async {
    const expected = false;
    await installer.install();
    file('hooks/iris-claude-on.ps1').deleteSync();
    expect(installer.isInstalled, expected);
  });

  test('reports a root it cannot write', () async {
    file('hooks').writeAsStringSync('a file where the folder goes');
    await expectLater(installer.install(), throwsA(isA<ClaudeHookException>()));
  });

  test('expands a leading tilde only', () {
    const expected = ['home/.claude', 'home', 'other~/x'];
    expect([
      for (final raw in ['~/.claude', '~', 'other~/x'])
        ClaudeHookInstaller.resolveRoot(raw, home: 'home').path,
    ], expected);
  });

  group('with shell scripts', () {
    setUp(() {
      installer = ClaudeHookInstaller(
        claudeRoot: root,
        onScript: 'on',
        offScript: 'off',
        shell: HookShell.bash,
      );
    });

    test('the scripts are saved under their shell names', () async {
      const expected = 'on';
      await installer.install();
      expect(file('hooks/iris-claude-on.sh').readAsStringSync(), expected);
      expect(file('hooks/iris-claude-off.sh').existsSync(), isTrue);
    });

    test('each hook runs its script through bash', () async {
      final path = file('hooks/iris-claude-off.sh').absolute.path
          .replaceAll(r'\', '/');
      final expected = "bash '$path'";
      await installer.install();
      final stop = (settings()['hooks'] as Map)['Stop'] as List;
      final command = ((stop.single as Map)['hooks'] as List).single as Map;
      expect(command['command'], expected);
    });

    test('a quote in the path cannot end the quoting', () {
      const expected = r"bash '/it'\''s/on.sh'";
      expect(HookShell.bash.command("/it's/on.sh"), expected);
    });

    test('hooks the Swift app wired by hand are not wired twice', () async {
      const expected = 1;
      file('settings.json').writeAsStringSync(
        jsonEncode({
          'hooks': {
            for (final event in [
              'UserPromptSubmit',
              'PreToolUse',
              'PostToolUse',
            ])
              event: [
                {
                  'hooks': [
                    {
                      'type': 'command',
                      'command': '~/.claude/hooks/iris-claude-on.sh',
                    },
                  ],
                },
              ],
            'Stop': [
              {
                'hooks': [
                  {
                    'type': 'command',
                    'command': '~/.claude/hooks/iris-claude-off.sh',
                  },
                ],
              },
            ],
          },
        }),
      );
      await installer.install();
      final stop = (settings()['hooks'] as Map)['Stop'] as List;
      expect(stop.length, expected);
    });
  });
}
