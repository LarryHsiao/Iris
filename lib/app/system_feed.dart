import 'dart:async';
import 'dart:isolate';

import '../logic/claude_monitor.dart';
import '../model/monitor_store.dart';
import '../model/samples.dart';
import '../model/settings.dart';
import '../model/tile.dart';
import '../windows/battery.dart';
import '../windows/call_monitor.dart';
import '../windows/cpu.dart';
import '../windows/disks.dart';
import '../windows/gpu.dart';
import '../windows/memory.dart';
import '../windows/network.dart';

/// The vitals sampled together on the user's interval.
class SystemFeed {
  SystemFeed(this.store);

  final MonitorStore store;
  final CallMonitor calls = CallMonitor();
  final _cpu = CpuMonitor();
  final _network = NetworkMonitor();
  final _gpu = GpuMonitor();
  final _claude = ClaudeMonitor(ClaudeMonitor.defaultDirectory());
  Timer? _timer;
  bool _watchCalls = false;
  bool _checkingCall = false;

  void apply(Settings settings) {
    _timer?.cancel();
    final interval = Duration(
      milliseconds: (settings.samplingInterval * 1000).round(),
    );
    _timer = Timer.periodic(interval, (_) => _sample(settings));
    _sample(settings);
  }

  void dispose() {
    _timer?.cancel();
    _gpu.dispose();
  }

  void _sample(Settings settings) {
    store.update(() {
      store.cpuPercent = _cpu.sample();
      store.network = _network.sample();
      store.memPercent = memoryPercent();
      store.disks = sampleDisks(settings.enabledExternalDiskIds);
      store.gpuPercent = _gpu.sample();
      store.battery = batterySample();
      store.claude = settings.isVisible(Tile.claude)
          ? _claude.sample(DateTime.now())
          : ClaudeState.idle;
    });
    store.recordSystemSample();
    _watchCalls = settings.showCall;
    unawaited(_sampleCall());
  }

  /// The slowest sampler (about 20 ms: it walks the registry and the process
  /// list), so it runs off the UI isolate.
  Future<void> _sampleCall() async {
    if (!_watchCalls) {
      if (store.call.inCall) store.update(() => store.call = CallState.idle);
      return;
    }
    if (_checkingCall) return;
    _checkingCall = true;
    try {
      final call = await Isolate.run(_readCall);
      if (_watchCalls) store.update(() => store.call = call);
    } finally {
      _checkingCall = false;
    }
  }

  static CallState _readCall() => CallMonitor().sample();
}
