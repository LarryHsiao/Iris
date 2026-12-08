import 'dart:io';

import '../macos/mac_host.dart';
import '../model/samples.dart';
import '../windows/windows_host.dart';

/// What the app layer asks of the operating system. A reading the platform
/// cannot give comes back as a neutral value, never as an exception.
abstract interface class Host {
  /// The host for the system this process runs on.
  factory Host.current() => Platform.isMacOS ? MacHost() : WindowsHost();

  /// The runner window's native handle; 0 when there is none.
  Future<int> windowHandle();

  /// The folder that holds the saved state.
  String stateDirectory();

  /// The file path of a bundled asset, for APIs that cannot read the bundle.
  String assetPath(String name);

  /// Opens the counters, so the first rates have an interval to measure over.
  void prime();

  double cpuPercent();
  double memoryPercent();
  double gpuPercent();
  NetworkSample network();
  BatterySample battery();

  /// The system volume plus the enabled external ones.
  List<DiskVolume> disks(Set<String> enabledExternalIds);

  /// Every local volume besides the system one.
  List<DiskVolume> otherDisks();

  /// Slow on some systems: callers run it off the UI isolate.
  CallState call();
  void bringForward(String processName);

  String? wifiSsid();
  bool isForegroundFullscreen();
  void playAlert();

  bool get supportsClaudeHooks;
  bool get supportsLaunchAtLogin;

  void dispose();
}
