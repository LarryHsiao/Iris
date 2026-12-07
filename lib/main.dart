import 'package:flutter/material.dart';

import 'app/controller.dart';
import 'app/iris_app.dart';
import 'app/saved_state.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final controller = Controller(StateFile.standard());
  runApp(IrisApp(controller: controller));
  // The native window exists only after the first frame.
  WidgetsBinding.instance.addPostFrameCallback((_) => controller.start());
}
