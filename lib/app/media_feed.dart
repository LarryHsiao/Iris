import 'dart:async';
import 'dart:typed_data';

import '../logic/lyrics.dart';
import '../logic/spectrum_processor.dart';
import '../model/monitor_store.dart';
import '../model/samples.dart';
import '../model/settings.dart';
import '../platform/native_bridge.dart';

/// The current track with its lyric line, and the audio spectrum.
class MediaFeed {
  MediaFeed(this.store, this.bridge, this.lyrics);

  static const _trackInterval = Duration(milliseconds: 500);
  static const _audioInterval = Duration(milliseconds: 50);

  /// Polls with no track tolerated before the bar is cleared.
  static const missingThreshold = 3;

  final MonitorStore store;
  final NativeBridge bridge;
  final LyricsClient lyrics;

  final _spectrum = SpectrumProcessor();
  Timer? _trackTimer;
  Timer? _audioTimer;
  String? _trackId;
  SyncedLyrics? _lines;
  int _missing = 0;
  bool _polling = false;
  bool _reading = false;

  Future<void> apply(Settings settings) async {
    _trackTimer ??= Timer.periodic(_trackInterval, (_) => pollTrack());
    if (settings.showSpectrum) {
      if (_audioTimer != null) return;
      // Polls even if no device opens yet: Windows keeps retrying. macOS does
      // not: it needs a relaunch after Screen Recording access is given.
      _audioTimer = Timer.periodic(_audioInterval, (_) => _readAudio());
      await bridge.startAudio();
    } else {
      await _stopAudio();
    }
  }

  Future<void> dispose() async {
    _trackTimer?.cancel();
    await _stopAudio();
  }

  Future<void> pollTrack() async {
    if (_polling) return;
    _polling = true;
    try {
      final track = await bridge.track();
      track == null ? _noteMissing() : _show(track);
    } finally {
      _polling = false;
    }
  }

  void _noteMissing() {
    if (++_missing != missingThreshold) return;
    _trackId = null;
    _lines = null;
    store.update(() {
      store.currentLine = '—';
      store.hasTrack = false;
      store.isPlaying = false;
      store.artwork = null;
      store.progress = 0;
    });
  }

  void _show(TrackSample track) {
    _missing = 0;
    if (track.id != _trackId) _change(track);
    store.update(() {
      store.hasTrack = true;
      store.isPlaying = track.isPlaying;
      store.progress = track.durationSeconds > 0
          ? (track.positionSeconds / track.durationSeconds).clamp(0, 1)
          : 0;
      final cover = track.artwork;
      if (store.artwork == null && cover != null) {
        store.artwork = Uint8List.fromList(cover);
      }
      store.currentLine =
          _lines?.lineAt(track.positionSeconds) ??
          '${track.artist} — ${track.title}';
    });
  }

  void _change(TrackSample track) {
    _trackId = track.id;
    _lines = null;
    store.artwork = null;
    unawaited(_loadLyrics(track));
  }

  /// A reply for a track no longer playing is dropped.
  Future<void> _loadLyrics(TrackSample track) async {
    final found = await lyrics.fetch(track.title, track.artist);
    if (_trackId == track.id) _lines = found;
  }

  Future<void> _readAudio() async {
    if (_reading) return;
    _reading = true;
    try {
      final audio = await bridge.readAudio();
      if (audio == null || audio.samples.length < _spectrum.fftSize) return;
      store.showSpectrum(_spectrum.process(audio.samples), DateTime.now());
    } finally {
      _reading = false;
    }
  }

  Future<void> _stopAudio() async {
    _audioTimer?.cancel();
    _audioTimer = null;
    await bridge.stopAudio();
    _spectrum.reset();
  }
}
