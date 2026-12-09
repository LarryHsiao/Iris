import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';

import '../logic/claude_hook_installer.dart';
import '../model/samples.dart';
import '../platform/host.dart';
import 'mac_calls.dart';
import 'mac_fullscreen.dart';
import 'mac_vitals.dart';

/// [Host] on macOS, over the channels the runner under macos/Runner answers.
class MacHost implements Host {
  MacHost({Map<String, String>? environment, String? executable})
    : _environment = environment ?? Platform.environment,
      _executable = executable ?? Platform.resolvedExecutable;

  /// Answered by macos/Runner/MainFlutterWindow.swift.
  static const _window = MethodChannel('iris/window');

  final Map<String, String> _environment;
  final String _executable;

  // Lazy: the call sampler builds a host on another isolate, where no channel
  // answers.
  late final _vitals = MacVitals();
  late final _fullscreen = MacFullscreen();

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

  /// Asks for the first reading, so the first sample is not all zeroes.
  @override
  void prime() => _vitals.ask();

  /// The first vital each sample reads: it also asks for the next reading.
  @override
  double cpuPercent() => _vitals.latest.cpuPercent;

  @override
  double memoryPercent() => _vitals.peek.memoryPercent;

  @override
  double gpuPercent() => _vitals.peek.gpuPercent;

  @override
  NetworkSample network() => _vitals.peek.network;

  @override
  BatterySample battery() => _vitals.peek.battery;

  @override
  List<DiskVolume> disks(Set<String> enabledExternalIds) =>
      _vitals.peek.selected(enabledExternalIds);

  @override
  List<DiskVolume> otherDisks() => _vitals.peek.others;

  @override
  CallState call() => sampleCall();

  @override
  void bringForward(String processName) => _tell('activate', processName);

  @override
  Future<String?> wifiSsid() async {
    try {
      return await _window.invokeMethod<String>('wifi');
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  @override
  bool isForegroundFullscreen() => _fullscreen.latest;

  @override
  void playAlert() => _tell('alert');

  @override
  void allowNotifications() => _tell('allowNotifications');

  @override
  void notify(String title, String body) =>
      _tell('notify', {'title': title, 'body': body});

  /// Asks the runner to act; nothing comes back, and a failure is silent.
  void _tell(String method, [Object? argument]) {
    unawaited(
      _window.invokeMethod<void>(method, argument).catchError((Object _) {}),
    );
  }

  @override
  HookShell get hookShell => HookShell.bash;

  @override
  void dispose() {}
}
