import 'dart:async';

import 'package:flutter/services.dart';

/// Whether the frontmost app fills a screen, as
/// macos/Runner/Fullscreen.swift sees it.
///
/// A channel call cannot answer within the caller's turn, so each read hands
/// back the last reply and asks for the next: the answer is one read old.
class MacFullscreen {
  static const _channel = MethodChannel('iris/window');

  bool _last = false;
  bool _asking = false;

  /// The last reply; also asks for the next unless a request is in flight.
  bool get latest {
    if (!_asking) unawaited(_refresh());
    return _last;
  }

  /// A failed request keeps the last reply.
  Future<void> _refresh() async {
    _asking = true;
    try {
      _last = await _channel.invokeMethod<Object?>('fullscreen') == true;
    } on PlatformException {
      // Keep the last reply.
    } on MissingPluginException {
      // No runner (a test host): nothing is fullscreen.
    } finally {
      _asking = false;
    }
  }
}
