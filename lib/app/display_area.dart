import 'package:flutter/widgets.dart';
import 'package:nativeapi/nativeapi.dart' show DisplayManager;
import 'package:window_manager/window_manager.dart';

/// The usable rectangle of each display, in logical pixels.
abstract final class DisplayArea {
  static Rect? primary() =>
      DisplayManager.instance.getPrimary()?.workArea.toRect();

  static List<Rect> all() => [
    for (final display in DisplayManager.instance.getAll())
      display.workArea.toRect(),
  ];
}
