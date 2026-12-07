import 'dart:convert';
import 'dart:io';
import 'dart:ui';

import '../model/settings.dart';

/// What survives a restart: preferences, where the bar sits, and the typing best.
class SavedState {
  SavedState({Settings? settings, this.position, this.typingBest = 0})
    : settings = settings ?? Settings();

  Settings settings;
  Offset? position;
  double typingBest;
}

class StateFile {
  StateFile(this.file);

  /// `%APPDATA%\Iris\state.json`.
  factory StateFile.standard() {
    final base = Platform.environment['APPDATA'] ?? Directory.systemTemp.path;
    final separator = Platform.pathSeparator;
    return StateFile(File('$base${separator}Iris${separator}state.json'));
  }

  final File file;

  /// An absent or unreadable file yields defaults.
  SavedState load() {
    try {
      final json = jsonDecode(file.readAsStringSync());
      if (json is! Map<String, Object?>) return SavedState();
      return _decode(json);
    } on FileSystemException {
      return SavedState();
    } on FormatException {
      return SavedState();
    }
  }

  /// Written to a sibling first, so a crash mid-write keeps the old file.
  void save(SavedState state) {
    final position = state.position;
    final json = {
      'settings': state.settings.toJson(),
      if (position != null) 'x': position.dx,
      if (position != null) 'y': position.dy,
      'typingBest': state.typingBest,
    };
    try {
      file.parent.createSync(recursive: true);
      final draft = File('${file.path}.tmp')
        ..writeAsStringSync(jsonEncode(json), flush: true);
      draft.renameSync(file.path);
    } on FileSystemException catch (error) {
      stderr.writeln('Iris could not save its state: ${error.message}');
    }
  }

  SavedState _decode(Map<String, Object?> json) {
    final settings = json['settings'];
    final x = json['x'];
    final y = json['y'];
    final best = json['typingBest'];
    return SavedState(
      settings: settings is Map<String, Object?>
          ? Settings.fromJson(settings)
          : null,
      position: x is num && y is num
          ? Offset(x.toDouble(), y.toDouble())
          : null,
      typingBest: best is num ? best.toDouble() : 0,
    );
  }
}
