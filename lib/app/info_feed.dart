import 'dart:async';

import 'package:http/http.dart' as http;

import '../logic/air_quality.dart';
import '../logic/ics_calendar.dart';
import '../logic/public_ip.dart';
import '../logic/weather.dart';
import '../model/monitor_store.dart';
import '../model/settings.dart';
import '../model/tile.dart';
import '../platform/host.dart';

/// The slow sources: weather, air quality, calendar and network identity.
class InfoFeed {
  InfoFeed(this.store, this.host, http.Client client)
    : _client = client,
      _weather = WeatherClient(client),
      _air = AirQualityClient(client),
      _calendar = IcsCalendarClient(client);

  static const _weatherInterval = Duration(minutes: 15);
  static const _airInterval = Duration(minutes: 30);
  static const _calendarInterval = Duration(minutes: 5);
  static const _wifiInterval = Duration(minutes: 1);
  static const _pickInterval = Duration(minutes: 1);

  final MonitorStore store;
  final Host host;
  final http.Client _client;
  final WeatherClient _weather;
  final AirQualityClient _air;
  final IcsCalendarClient _calendar;
  final List<Timer> _timers = [];
  String? _ics;
  String _calendarUrl = '';
  DateTime? _pickedAt;

  void apply(Settings settings) {
    dispose();
    _every(_weatherInterval, _loadWeather);
    if (settings.isVisible(Tile.air) || settings.isVisible(Tile.weather)) {
      _every(_airInterval, _loadAir);
    } else {
      store.update(() => store.airQuality = null);
    }
    _applyCalendar(settings);
    if (settings.showWiFiInfo) {
      _every(_wifiInterval, _loadWifi);
    } else {
      store.update(() {
        store.wifiSsid = null;
        store.publicIp = null;
      });
    }
  }

  void dispose() {
    for (final timer in _timers) {
      timer.cancel();
    }
    _timers.clear();
  }

  /// Re-picks the current and next event; called as the clock moves. Parsing
  /// the whole calendar is costly, so it happens at most once a minute.
  void refreshEvents(DateTime now) {
    final picked = _pickedAt;
    if (picked != null && now.difference(picked) < _pickInterval) return;
    _pickedAt = now;
    final ics = _ics;
    final events = ics == null ? null : upcomingFromIcs(ics, now);
    store.calendarEvent = events?.current;
    store.calendarFollowUp = events?.followUp;
  }

  void _applyCalendar(Settings settings) {
    final url = settings.isVisible(Tile.calendar)
        ? settings.calendarIcsUrl.trim()
        : '';
    if (url != _calendarUrl) _ics = null;
    _calendarUrl = url;
    _pickedAt = null;
    if (url.isEmpty) {
      store.update(() => refreshEvents(DateTime.now()));
      return;
    }
    _every(_calendarInterval, _loadCalendar);
  }

  void _every(Duration interval, Future<void> Function() load) {
    unawaited(load());
    _timers.add(Timer.periodic(interval, (_) => unawaited(load())));
  }

  Future<void> _loadWeather() async {
    final sample = await _weather.sample();
    store.update(() => store.weather = sample);
  }

  Future<void> _loadAir() async {
    final sample = await _air.sample();
    store.update(() => store.airQuality = sample);
  }

  /// A failed download keeps the last good copy.
  Future<void> _loadCalendar() async {
    final url = _calendarUrl;
    final text = await _calendar.download(url);
    if (text == null || url != _calendarUrl) return;
    _ics = text;
    _pickedAt = null;
    store.update(() => refreshEvents(DateTime.now()));
  }

  Future<void> _loadWifi() async {
    final ssid = await host.wifiSsid();
    final ip = await publicIp(_client);
    store.update(() {
      store.wifiSsid = ssid;
      store.publicIp = ip;
    });
  }
}
