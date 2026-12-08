import 'dart:async';
import 'dart:io';

import 'package:auto_updater/auto_updater.dart';
import 'package:flutter/material.dart';

import 'app/controller.dart';
import 'app/iris_app.dart';
import 'app/saved_state.dart';
import 'app/updates.dart';
import 'platform/host.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final host = Host.current();
  final controller = Controller(
    host,
    StateFile.inDirectory(host.stateDirectory()),
  );
  runApp(IrisApp(controller: controller));
  // The native window exists only after the first frame. Starting resizes it,
  // which must not happen inside a frame callback: the release build then never
  // draws at the new size.
  WidgetsBinding.instance.addPostFrameCallback(
    (_) => Timer.run(() => _start(controller)),
  );
}

/// The window stays hidden until the start succeeds, so a failed start exits
/// rather than leave an unseen process behind (on Windows, one that would hold
/// the single-instance lock).
Future<void> _start(Controller controller) async {
  try {
    await controller.start();
    unawaited(
      startUpdates(
        autoUpdater,
        system: Platform.operatingSystem,
        wanted: updatesWanted,
        quit: controller.quit,
      ),
    );
  } catch (error, stack) {
    stderr
      ..writeln('Iris could not start: $error')
      ..writeln(stack);
    exit(1);
  }
}
