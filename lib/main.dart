import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';

import 'app/controller.dart';
import 'app/iris_app.dart';
import 'app/saved_state.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final controller = Controller(StateFile.standard());
  runApp(IrisApp(controller: controller));
  // The native window exists only after the first frame. Starting resizes it,
  // which must not happen inside a frame callback: the release build then never
  // draws at the new size.
  WidgetsBinding.instance.addPostFrameCallback(
    (_) => Timer.run(() => _start(controller)),
  );
}

/// The window stays hidden until the start succeeds, so a failed start exits
/// rather than leave an unseen process holding the single-instance lock.
void _start(Controller controller) {
  try {
    controller.start();
  } catch (error, stack) {
    stderr
      ..writeln('Iris could not start: $error')
      ..writeln(stack);
    exit(1);
  }
}
