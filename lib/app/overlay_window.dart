import 'dart:ffi' show Pointer;

import 'package:nativeapi/nativeapi.dart' show WindowShape;
import 'package:window_manager/window_manager.dart';
import 'package:flutter/widgets.dart';

import '../windows/own_window.dart';
import 'display_area.dart';
import 'outline.dart';

/// The native window, in its two shapes: the click-through overlay and the
/// ordinary settings panel.
///
/// The window is always clipped to what it draws. Clicks outside the clip reach
/// the app beneath, and without a clip Windows may draw an old-style frame.
class OverlayWindow {
  OverlayWindow._(this._window);

  static const _topMargin = 8.0;

  final Window _window;
  List<Rect> _regions = const [];
  bool _panel = false;

  /// Wraps this process's runner window; null when there is none. The window is
  /// still hidden here, so it is found by handle: the library's "current" and
  /// "all windows" lookups can answer with nothing, or with another app's.
  static OverlayWindow? attach() {
    final handle = ownRunnerWindow();
    if (handle == 0) return null;
    final window = Window.createWithNativeWindow(Pointer.fromAddress(handle));
    if (window == null) return null;
    window.setFrameless(true);
    window.hasShadow = false;
    window.backgroundColor = const Color(0x00000000).toNative();
    window.isVisibleInTaskbar = false;
    return OverlayWindow._(window);
  }

  /// Calls [onMoved] with the new top-left after the user drags the window.
  void listenMoves(ValueChanged<Offset> onMoved) {
    _window.addListener((event) {
      if (event is WindowMovedEvent && !_panel) {
        onMoved(_window.position.toOffset());
      }
    });
  }

  void showOverlay(Offset position, Size size) {
    _panel = false;
    _window.isFocusable = false;
    _window.isAlwaysOnTop = true;
    _window.setSize(size.toNative(), false);
    _window.position = position.toNative();
    _clip(_regions.isEmpty ? [Offset.zero & size] : _regions);
    _window.showInactive();
  }

  void showPanel(Size size) {
    _panel = true;
    _window.isAlwaysOnTop = false;
    _window.isFocusable = true;
    _window.setSize(size.toNative(), false);
    _window.center();
    _clip([Offset.zero & size]);
    _window.show();
    _window.focus();
  }

  /// Remembers the overlay's visible parts and clips to them.
  void setRegions(List<Rect> regions) {
    _regions = regions;
    if (!_panel && regions.isNotEmpty) _clip(regions);
  }

  void drag() => _window.startDragging();

  void hide() => _window.hide();

  void show() => _window.showInactive();

  /// Top centre of the primary display's work area.
  Offset defaultPosition(Size size) {
    final area = DisplayArea.primary();
    if (area == null) return const Offset(_topMargin, _topMargin);
    return Offset(area.left + (area.width - size.width) / 2, area.top);
  }

  /// A saved position on a display that is gone must not strand the bar.
  bool isOnScreen(Offset position, Size size) {
    final rect = position & size;
    return DisplayArea.all().any((area) => area.overlaps(rect));
  }

  void _clip(List<Rect> rects) {
    final points = outlineOf(rects);
    final shape = WindowShape.create();
    if (shape == null || points.isEmpty) return;
    for (final point in points) {
      shape.addPoint(point.toNative());
    }
    _window.setShape(shape);
    shape.dispose();
  }
}
