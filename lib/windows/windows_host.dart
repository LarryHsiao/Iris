import 'dart:io';

import 'package:nativeapi/nativeapi.dart' show NotificationManager;

import '../logic/claude_hook_installer.dart';
import '../model/samples.dart';
import '../platform/host.dart';
import 'battery.dart';
import 'call_monitor.dart';
import 'cpu.dart';
import 'disks.dart';
import 'fullscreen.dart' as fullscreen;
import 'gpu.dart';
import 'memory.dart' as memory;
import 'network.dart';
import 'own_window.dart';
import 'sound.dart' as sound;
import 'wifi.dart';

/// [Host] over the Win32 samplers beside this file.
class WindowsHost implements Host {
  WindowsHost({Map<String, String>? environment, String? executable})
    : _environment = environment ?? Platform.environment,
      _executable = executable ?? Platform.resolvedExecutable;

  final Map<String, String> _environment;
  final String _executable;

  // Lazy: the call sampler builds a host on another isolate for itself alone.
  late final _cpu = CpuMonitor();
  late final _network = NetworkMonitor();
  late final _gpu = GpuMonitor();
  late final _calls = CallMonitor();
  bool _gpuUsed = false;
  bool _notificationsReady = false;

  @override
  Future<int> windowHandle() async => ownRunnerWindow();

  /// `%APPDATA%\Iris`.
  @override
  String stateDirectory() {
    final base = _environment['APPDATA'] ?? Directory.systemTemp.path;
    return '$base${Platform.pathSeparator}Iris';
  }

  @override
  String assetPath(String name) => [
    File(_executable).parent.path,
    'data',
    'flutter_assets',
    'assets',
    name,
  ].join(Platform.pathSeparator);

  @override
  void prime() {
    _gpuUsed = true;
    // Reading a late field builds it.
    _cpu;
    _network;
    _gpu;
  }

  @override
  double cpuPercent() => _cpu.sample();

  @override
  double memoryPercent() => memory.memoryPercent();

  @override
  double gpuPercent() {
    _gpuUsed = true;
    return _gpu.sample();
  }

  @override
  NetworkSample network() => _network.sample();

  @override
  BatterySample battery() => batterySample();

  @override
  List<DiskVolume> disks(Set<String> enabledExternalIds) =>
      sampleDisks(enabledExternalIds);

  @override
  List<DiskVolume> otherDisks() => otherVolumes();

  @override
  CallState call() => _calls.sample();

  @override
  void bringForward(String processName) => _calls.bringForward(processName);

  @override
  Future<String?> wifiSsid() async => currentSsid();

  @override
  bool isForegroundFullscreen() => fullscreen.isForegroundFullscreen();

  @override
  void playAlert() => sound.playAlert();

  /// Windows shows notifications without asking first.
  @override
  void allowNotifications() {}

  @override
  void notify(String title, String body) {
    final notifications = NotificationManager.instance;
    _notificationsReady = _notificationsReady || notifications.initialize();
    if (!_notificationsReady) return;
    notifications.show(title, body, 'focus-phase', '');
  }

  @override
  HookShell get hookShell => HookShell.powershell;

  @override
  void dispose() {
    if (_gpuUsed) _gpu.dispose();
  }
}
