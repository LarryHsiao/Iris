import 'package:flutter/foundation.dart';

import 'samples.dart';
import 'tile.dart';

/// Everything the bar shows. Writers mutate inside [update] so listeners hear
/// of a batch once.
class MonitorStore extends ChangeNotifier {
  static const historyCapacity = 60;
  static const spectrumBands = 32;
  static const _audible = 0.01;

  String currentLine = '—';
  bool hasTrack = false;
  bool isPlaying = false;
  double progress = 0;
  Uint8List? artwork;

  double cpuPercent = 0;
  double gpuPercent = 0;
  double memPercent = 0;
  List<DiskVolume> disks = const [];
  NetworkSample network = const NetworkSample();
  BatterySample battery = BatterySample.absent;

  WeatherSample? weather;
  AirQualitySample? airQuality;
  CallState call = CallState.idle;
  ClaudeState claude = ClaudeState.idle;
  double? typingWpm;
  double typingBest = 0;

  List<double> spectrum = List.filled(spectrumBands, 0);
  DateTime? spectrumLastActiveAt;

  String? wifiSsid;
  String? publicIp;

  CalendarEventSample? calendarEvent;
  CalendarEventSample? calendarFollowUp;
  DateTime now = DateTime.now();

  final List<double> cpuHistory = [];
  final List<double> gpuHistory = [];
  final List<double> memHistory = [];
  final List<double> netRxHistory = [];
  final List<double> netTxHistory = [];

  Tile? expandedTile;

  void update(void Function() change) {
    change();
    notifyListeners();
  }

  void showSpectrum(List<double> bands, DateTime at) {
    update(() {
      spectrum = bands;
      if (bands.any((band) => band > _audible)) spectrumLastActiveAt = at;
    });
  }

  void recordSystemSample() {
    update(() {
      _push(cpuHistory, cpuPercent);
      _push(gpuHistory, gpuPercent);
      _push(memHistory, memPercent);
      _push(netRxHistory, network.rxBytesPerSec);
      _push(netTxHistory, network.txBytesPerSec);
    });
  }

  static void _push(List<double> buffer, double value) {
    buffer.add(value);
    if (buffer.length > historyCapacity) {
      buffer.removeRange(0, buffer.length - historyCapacity);
    }
  }

  /// Fixed values for previews and tests.
  static MonitorStore demo(DateTime now) => MonitorStore()
    ..currentLine = 'Somebody told me — The Killers'
    ..hasTrack = true
    ..isPlaying = true
    ..progress = 0.42
    ..cpuPercent = 37
    ..gpuPercent = 22
    ..memPercent = 61
    ..disks = const [
      DiskVolume(
        id: 'C:',
        name: 'Windows',
        freeBytes: 620000000000,
        totalBytes: 1000000000000,
        isSystem: true,
      ),
      DiskVolume(
        id: 'D:',
        name: 'Data',
        freeBytes: 180000000000,
        totalBytes: 1000000000000,
        isSystem: false,
      ),
    ]
    ..network = const NetworkSample(
      rxBytesPerSec: 1250000,
      txBytesPerSec: 180000,
    )
    ..battery = const BatterySample(
      percent: 78,
      isCharging: true,
      isPresent: true,
    )
    ..weather = const WeatherSample(temperatureC: 18, code: 2, city: 'Taipei')
    ..airQuality = const AirQualitySample(
      aqi: 42,
      pm25: 12,
      pm10: 25,
      grassPollen: 5,
      treePollen: 28,
      weedPollen: 0,
    )
    ..call = const CallState(
      inCall: true,
      appName: 'Teams',
      processName: 'ms-teams.exe',
    )
    ..claude = ClaudeState([
      ClaudeSession(
        id: 'demo',
        project: 'Iris',
        status: ClaudeStatus.tool,
        tool: 'Bash',
        since: now.subtract(const Duration(seconds: 7)),
      ),
    ])
    ..typingWpm = 72
    ..typingBest = 128
    ..now = now;
}
