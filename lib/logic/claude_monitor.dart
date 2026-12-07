import 'dart:convert';
import 'dart:io';

import '../model/samples.dart';

/// Reads the marker files the Claude Code hooks leave behind.
class ClaudeMonitor {
  ClaudeMonitor(this.directory);

  /// A marker this old means its session died without a Stop hook.
  static const staleAfter = Duration(seconds: 180);

  final Directory directory;

  static Directory defaultDirectory() {
    final environment = Platform.environment;
    final home = environment['USERPROFILE'] ?? environment['HOME'] ?? '.';
    return Directory.fromUri(
      Directory(home).uri.resolve('.claude/iris-status/'),
    );
  }

  /// Also deletes stale markers.
  ClaudeState sample(DateTime now) {
    final sessions = <ClaudeSession>[];
    for (final file in _markers()) {
      final session = _decode(file);
      if (session == null) continue;
      if (now.difference(session.since) > staleAfter) {
        _delete(file);
        continue;
      }
      sessions.add(session);
    }
    return ClaudeState(sessions);
  }

  List<File> _markers() {
    try {
      return directory.listSync().whereType<File>().where((file) {
        final name = file.uri.pathSegments.last;
        return name.endsWith('.json') && !name.startsWith('.');
      }).toList();
    } on FileSystemException {
      return const [];
    }
  }

  static ClaudeSession? _decode(File file) {
    final Object? json;
    try {
      json = jsonDecode(file.readAsStringSync());
    } on FileSystemException {
      return null;
    } on FormatException {
      return null;
    }
    if (json is! Map) return null;
    final id = json['sessionId'];
    final project = json['project'];
    final status = ClaudeStatus.values.asNameMap()[json['status']];
    final since = json['since'];
    if (id is! String || project is! String) return null;
    if (status == null || since is! num) return null;
    final tool = json['tool'];
    return ClaudeSession(
      id: id,
      project: project,
      status: status,
      tool: tool is String ? tool : null,
      since: DateTime.fromMillisecondsSinceEpoch((since * 1000).round()),
    );
  }

  static void _delete(File file) {
    try {
      file.deleteSync();
    } on FileSystemException {
      // Already gone or locked; the next sample tries again.
    }
  }
}
