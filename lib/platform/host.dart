import 'dart:io';

import '../logic/claude_hook_installer.dart';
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

  /// The Wi-Fi network in use; null when there is none or it may not be read.
  Future<String?> wifiSsid();
  bool isForegroundFullscreen();
  void playAlert();

  /// Lets the system ask the user, where it needs their word before [notify].
  void allowNotifications();

  /// Shows a system notification; silent where it cannot.
  void notify(String title, String body);

  /// The shell the Claude hook scripts run in on this system.
  HookShell get hookShell;

  void dispose();
}
