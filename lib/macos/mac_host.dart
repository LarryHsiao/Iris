import 'dart:io';

import 'package:flutter/services.dart';

import '../model/samples.dart';
import '../platform/host.dart';

/// [Host] on macOS. Only the window and the file locations are ported; every
/// other reading is neutral until its sampler exists.
class MacHost implements Host {
  MacHost({Map<String, String>? environment, String? executable})
    : _environment = environment ?? Platform.environment,
      _executable = executable ?? Platform.resolvedExecutable;

  /// Answered by macos/Runner/MainFlutterWindow.swift.
  static const _window = MethodChannel('iris/window');

  final Map<String, String> _environment;
  final String _executable;

  @override
  Future<int> windowHandle() async {
    try {
      return await _window.invokeMethod<int>('handle') ?? 0;
    } on PlatformException {
      return 0;
    } on MissingPluginException {
      return 0;
    }
  }

  @override
  String stateDirectory() {
    final home = _environment['HOME'];
    final base = home == null
        ? Directory.systemTemp.path
        : '$home/Library/Application Support';
    return '$base/Iris';
  }

  /// The executable sits in `Contents/MacOS`; assets in `Contents/Frameworks`.
  @override
  String assetPath(String name) {
    final contents = File(_executable).parent.parent.path;
    return '$contents/Frameworks/App.framework/Resources/'
        'flutter_assets/assets/$name';
  }

  @override
  void prime() {}

  @override
  double cpuPercent() => 0;

  @override
  double memoryPercent() => 0;

  @override
  double gpuPercent() => 0;

  @override
  NetworkSample network() => const NetworkSample();

  @override
  BatterySample battery() => BatterySample.absent;

  @override
  List<DiskVolume> disks(Set<String> enabledExternalIds) => const [];

  @override
  List<DiskVolume> otherDisks() => const [];

  @override
  CallState call() => CallState.idle;

  @override
  void bringForward(String processName) {}

  @override
  String? wifiSsid() => null;

  @override
  bool isForegroundFullscreen() => false;

  @override
  void playAlert() {}

  @override
  bool get supportsClaudeHooks => false;

  /// Off until ported: this id would register this build as the Swift app's.
  @override
  bool get supportsLaunchAtLogin => false;

  @override
  void dispose() {}
}
