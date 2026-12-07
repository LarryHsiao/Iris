import 'tile.dart';

/// User preferences. Defaults match the macOS app.
class Settings {
  bool showLyrics = true;
  bool showArtwork = true;
  bool showProgress = true;
  bool showCall = true;
  bool showSpectrum = false;
  SpectrumPosition spectrumPosition = SpectrumPosition.behind;
  WeatherUnit weatherUnit = WeatherUnit.celsius;
  double samplingInterval = 2;
  bool launchAtLogin = false;
  List<Tile> tileOrder = [...Tile.values];
  Set<Tile> visibleTiles = {
    Tile.network,
    Tile.cpu,
    Tile.gpu,
    Tile.mem,
    Tile.disk,
    Tile.battery,
    Tile.weather,
  };
  double overlayWidth = 384;
  Set<String> enabledExternalDiskIds = {};
  bool autoHideOnFullscreen = true;
  bool showWiFiInfo = false;
  double focusMinutes = 25;
  double restMinutes = 5;
  bool focusNotifications = true;
  bool focusSoundEnabled = true;
  bool focusPauseBetweenPhases = true;
  int focusSoundRepeatCount = 3;
  double focusSoundRepeatInterval = 0.45;
  String calendarIcsUrl = '';
  double calendarImminentMinutes = 5;
  bool thinMode = false;
  String claudeHooksRoot = '~/.claude';

  static const minWidth = 320.0;
  static const maxWidth = 1200.0;

  Settings();

  bool isVisible(Tile tile) => visibleTiles.contains(tile);

  void setVisible(Tile tile, bool value) {
    value ? visibleTiles.add(tile) : visibleTiles.remove(tile);
  }

  Settings copy() => Settings.fromJson(toJson());

  Map<String, Object> toJson() => {
    'showLyrics': showLyrics,
    'showArtwork': showArtwork,
    'showProgress': showProgress,
    'showCall': showCall,
    'showSpectrum': showSpectrum,
    'spectrumPosition': spectrumPosition.name,
    'weatherUnit': weatherUnit.name,
    'samplingInterval': samplingInterval,
    'launchAtLogin': launchAtLogin,
    'tileOrder': [for (final tile in tileOrder) tile.name],
    'visibleTiles': [for (final tile in visibleTiles) tile.name],
    'overlayWidth': overlayWidth,
    'enabledExternalDiskIds': enabledExternalDiskIds.toList(),
    'autoHideOnFullscreen': autoHideOnFullscreen,
    'showWiFiInfo': showWiFiInfo,
    'focusMinutes': focusMinutes,
    'restMinutes': restMinutes,
    'focusNotifications': focusNotifications,
    'focusSoundEnabled': focusSoundEnabled,
    'focusPauseBetweenPhases': focusPauseBetweenPhases,
    'focusSoundRepeatCount': focusSoundRepeatCount,
    'focusSoundRepeatInterval': focusSoundRepeatInterval,
    'calendarIcsUrl': calendarIcsUrl,
    'calendarImminentMinutes': calendarImminentMinutes,
    'thinMode': thinMode,
    'claudeHooksRoot': claudeHooksRoot,
  };

  /// A missing or wrongly typed entry keeps its default, so a hand-edited or
  /// older file never stops the app from starting.
  factory Settings.fromJson(Map<String, Object?> json) {
    final s = Settings();
    T read<T>(String key, T fallback) {
      final value = json[key];
      return value is T ? value : fallback;
    }

    double number(String key, double fallback) =>
        read<num>(key, fallback).toDouble();

    s.showLyrics = read('showLyrics', s.showLyrics);
    s.showArtwork = read('showArtwork', s.showArtwork);
    s.showProgress = read('showProgress', s.showProgress);
    s.showCall = read('showCall', s.showCall);
    s.showSpectrum = read('showSpectrum', s.showSpectrum);
    s.spectrumPosition =
        SpectrumPosition.values.asNameMap()[json['spectrumPosition']] ??
        s.spectrumPosition;
    s.weatherUnit =
        WeatherUnit.values.asNameMap()[json['weatherUnit']] ?? s.weatherUnit;
    s.samplingInterval = number(
      'samplingInterval',
      s.samplingInterval,
    ).clamp(0.5, 10);
    s.launchAtLogin = read('launchAtLogin', s.launchAtLogin);
    final order = _tiles(json['tileOrder']);
    if (order != null) {
      s.tileOrder = [
        ...order,
        ...Tile.values.where((tile) => !order.contains(tile)),
      ];
    }
    final visible = _tiles(json['visibleTiles']);
    if (visible != null) s.visibleTiles = visible.toSet();
    s.overlayWidth = number(
      'overlayWidth',
      s.overlayWidth,
    ).clamp(minWidth, maxWidth);
    final disks = json['enabledExternalDiskIds'];
    if (disks is List) {
      s.enabledExternalDiskIds = disks.whereType<String>().toSet();
    }
    s.autoHideOnFullscreen = read(
      'autoHideOnFullscreen',
      s.autoHideOnFullscreen,
    );
    s.showWiFiInfo = read('showWiFiInfo', s.showWiFiInfo);
    s.focusMinutes = number('focusMinutes', s.focusMinutes).clamp(5, 90);
    s.restMinutes = number('restMinutes', s.restMinutes).clamp(1, 30);
    s.focusNotifications = read('focusNotifications', s.focusNotifications);
    s.focusSoundEnabled = read('focusSoundEnabled', s.focusSoundEnabled);
    s.focusPauseBetweenPhases = read(
      'focusPauseBetweenPhases',
      s.focusPauseBetweenPhases,
    );
    s.focusSoundRepeatCount = read(
      'focusSoundRepeatCount',
      s.focusSoundRepeatCount,
    ).clamp(1, 5);
    s.focusSoundRepeatInterval = number(
      'focusSoundRepeatInterval',
      s.focusSoundRepeatInterval,
    ).clamp(0.2, 1);
    s.calendarIcsUrl = read('calendarIcsUrl', s.calendarIcsUrl);
    s.calendarImminentMinutes = number(
      'calendarImminentMinutes',
      s.calendarImminentMinutes,
    ).clamp(1, 30);
    s.thinMode = read('thinMode', s.thinMode);
    s.claudeHooksRoot = read('claudeHooksRoot', s.claudeHooksRoot);
    return s;
  }

  static List<Tile>? _tiles(Object? value) {
    if (value is! List) return null;
    final names = Tile.values.asNameMap();
    return [for (final name in value) ?names[name]];
  }
}
