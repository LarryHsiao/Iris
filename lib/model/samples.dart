/// Values the monitors hand to the bar. No behaviour beyond what they derive.
library;

class DiskVolume {
  const DiskVolume({
    required this.id,
    required this.name,
    required this.freeBytes,
    required this.totalBytes,
    required this.isSystem,
  });

  final String id;
  final String name;
  final int freeBytes;
  final int totalBytes;
  final bool isSystem;

  double get freePercent => totalBytes <= 0 ? 0 : freeBytes / totalBytes * 100;
}

class BatterySample {
  const BatterySample({
    required this.percent,
    required this.isCharging,
    required this.isPresent,
  });

  static const absent = BatterySample(
    percent: 0,
    isCharging: false,
    isPresent: false,
  );

  final double percent;
  final bool isCharging;
  final bool isPresent;
}

class NetworkSample {
  const NetworkSample({this.rxBytesPerSec = 0, this.txBytesPerSec = 0});

  final double rxBytesPerSec;
  final double txBytesPerSec;
}

class WeatherSample {
  const WeatherSample({
    required this.temperatureC,
    required this.code,
    this.city,
  });

  final double temperatureC;

  /// WMO weather interpretation code.
  final int code;
  final String? city;
}

class AirQualitySample {
  const AirQualitySample({
    required this.aqi,
    this.pm25,
    this.pm10,
    this.grassPollen,
    this.treePollen,
    this.weedPollen,
  });

  /// European AQI.
  final int aqi;
  final double? pm25;
  final double? pm10;
  final double? grassPollen;
  final double? treePollen;
  final double? weedPollen;
}

class CalendarEventSample {
  const CalendarEventSample({
    required this.title,
    required this.start,
    required this.end,
    this.joinUrl,
  });

  final String title;

  /// Local time.
  final DateTime start;

  /// Local time.
  final DateTime end;
  final Uri? joinUrl;

  bool isOngoing(DateTime now) => !now.isBefore(start) && now.isBefore(end);
}

enum ClaudeStatus { thinking, tool }

class ClaudeSession {
  const ClaudeSession({
    required this.id,
    required this.project,
    required this.status,
    required this.since,
    this.tool,
  });

  final String id;
  final String project;
  final ClaudeStatus status;
  final String? tool;
  final DateTime since;
}

class ClaudeState {
  const ClaudeState(this.sessions);

  static const idle = ClaudeState([]);

  final List<ClaudeSession> sessions;

  bool get isActive => sessions.isNotEmpty;

  ClaudeSession? get oldest => sessions.isEmpty
      ? null
      : sessions.reduce((a, b) => a.since.isBefore(b.since) ? a : b);
}

class CallState {
  const CallState({required this.inCall, this.appName, this.processName});

  static const idle = CallState(inCall: false);

  final bool inCall;

  /// Display label, e.g. "Teams".
  final String? appName;

  /// Executable or package name, used to bring the app forward.
  final String? processName;
}

class TrackSample {
  const TrackSample({
    required this.id,
    required this.title,
    required this.artist,
    required this.positionSeconds,
    required this.durationSeconds,
    required this.isPlaying,
    this.artwork,
  });

  final String id;
  final String title;
  final String artist;
  final double positionSeconds;
  final double durationSeconds;
  final bool isPlaying;

  /// Encoded image bytes (PNG or JPEG), when the player publishes a cover.
  final List<int>? artwork;
}
