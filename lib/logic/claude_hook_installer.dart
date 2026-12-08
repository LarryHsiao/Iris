import 'dart:convert';
import 'dart:io';

/// A reason the hooks were not installed, fit to show the user.
class ClaudeHookException implements Exception {
  const ClaudeHookException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// The shell the hook scripts are written for.
enum HookShell {
  powershell('ps1'),
  bash('sh');

  const HookShell(this._extension);

  final String _extension;

  String get onScriptName => 'iris-claude-on.$_extension';
  String get offScriptName => 'iris-claude-off.$_extension';

  /// The command Claude Code runs for the script at [path]. Naming the shell
  /// spares the script an executable bit.
  String command(String path) => switch (this) {
    powershell => 'powershell -NoProfile -ExecutionPolicy Bypass -File "$path"',
    // Single quotes: bash expands nothing inside them.
    bash => "bash '${path.replaceAll("'", r"'\''")}'",
  };
}

/// Wires the Iris marker scripts into a Claude Code configuration root.
class ClaudeHookInstaller {
  /// [onScript] and [offScript] are the script *contents*, e.g. from
  /// `rootBundle.loadString('assets/claude-hooks/${shell.onScriptName}')`.
  ClaudeHookInstaller({
    required this.claudeRoot,
    required this.onScript,
    required this.offScript,
    this.shell = HookShell.powershell,
  });

  final HookShell shell;
  final Directory claudeRoot;
  final String onScript;
  final String offScript;

  /// Expands a leading `~`, as stored in `Settings.claudeHooksRoot`.
  static Directory resolveRoot(String raw, {String? home}) {
    final base =
        home ??
        Platform.environment['USERPROFILE'] ??
        Platform.environment['HOME'] ??
        '.';
    final tilde = raw == '~' || raw.startsWith('~/') || raw.startsWith(r'~\');
    return Directory(tilde ? '$base${raw.substring(1)}' : raw);
  }

  String get onScriptName => shell.onScriptName;
  String get offScriptName => shell.offScriptName;

  Map<String, String> get _events => {
    'UserPromptSubmit': onScriptName,
    'PreToolUse': onScriptName,
    'PostToolUse': onScriptName,
    'Stop': offScriptName,
  };

  File get _settings => _file('settings.json');

  Directory get _hooksDirectory =>
      Directory.fromUri(claudeRoot.absolute.uri.resolve('hooks/'));

  File _file(String relative) =>
      File.fromUri(claudeRoot.absolute.uri.resolve(relative));

  bool get isInstalled {
    final scripts = [onScriptName, offScriptName];
    if (!scripts.every((name) => _file('hooks/$name').existsSync())) {
      return false;
    }
    try {
      final hooks = _read().json['hooks'];
      return hooks is Map &&
          _events.entries.every((e) => _isWired(hooks[e.key], e.value));
    } on ClaudeHookException {
      return false;
    } on FileSystemException {
      return false;
    }
  }

  /// Safe to repeat. Throws [ClaudeHookException] and leaves settings.json
  /// untouched when it cannot be understood.
  Future<void> install() async {
    try {
      final current = _read();
      final changed = _wire(current.json);
      await _copyScripts();
      if (changed) await _write(current.json, previous: current.text);
    } on FileSystemException catch (error) {
      throw ClaudeHookException(
        'Could not write ${error.path}: ${error.osError?.message}',
      );
    }
  }

  ({Map<String, Object?> json, String text}) _read() {
    if (!_settings.existsSync()) return (json: {}, text: '');
    try {
      final text = _settings.readAsStringSync();
      final body = text.replaceFirst('﻿', '').trim();
      if (body.isEmpty) return (json: {}, text: text);
      final json = jsonDecode(body);
      if (json is Map<String, Object?>) return (json: json, text: text);
    } on FormatException {
      // Reported below.
    }
    throw ClaudeHookException(
      '${_settings.path} is not a JSON object; fix it before installing.',
    );
  }

  /// Adds the missing entries to [settings]; true when anything was added.
  bool _wire(Map<String, Object?> settings) {
    final hooks = settings['hooks'] ?? <String, Object?>{};
    if (hooks is! Map) throw _unexpected('hooks');
    var changed = false;
    for (final MapEntry(key: event, value: script) in _events.entries) {
      final entries = hooks[event] ?? const <Object?>[];
      if (entries is! List) throw _unexpected('hooks.$event');
      if (_isWired(entries, script)) continue;
      hooks[event] = <Object?>[...entries, _entry(script)];
      changed = true;
    }
    settings['hooks'] = hooks;
    return changed;
  }

  ClaudeHookException _unexpected(String key) => ClaudeHookException(
    '"$key" in ${_settings.path} has an unexpected shape; not overwriting it.',
  );

  Map<String, Object> _entry(String script) {
    final path = _file('hooks/$script').path.replaceAll(r'\', '/');
    return {
      'hooks': [
        {'type': 'command', 'command': shell.command(path)},
      ],
    };
  }

  static bool _isWired(Object? entries, String script) {
    if (entries is! List) return false;
    return entries
        .whereType<Map>()
        .expand((entry) {
          final hooks = entry['hooks'];
          return hooks is List ? hooks.whereType<Map>() : const <Map>[];
        })
        .any((hook) => '${hook['command']}'.contains(script));
  }

  Future<void> _copyScripts() async {
    await _hooksDirectory.create(recursive: true);
    await _file('hooks/$onScriptName').writeAsString(onScript);
    await _file('hooks/$offScriptName').writeAsString(offScript);
  }

  /// Backs up the previous text, then replaces the file in one rename.
  Future<void> _write(
    Map<String, Object?> settings, {
    required String previous,
  }) async {
    if (previous.isNotEmpty) {
      final stamp = DateTime.now().millisecondsSinceEpoch ~/ 1000;
      await _settings.copy('${_settings.path}.iris-bak.$stamp');
    }
    final staged = File('${_settings.path}.iris-tmp');
    const encoder = JsonEncoder.withIndent('  ');
    await staged.writeAsString('${encoder.convert(settings)}\n', flush: true);
    await staged.rename(_settings.path);
  }
}
