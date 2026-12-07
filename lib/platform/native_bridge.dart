import 'package:flutter/services.dart';

import '../model/samples.dart';

/// Dart face of the runner's "iris/native" channel: Spotify now-playing,
/// loopback audio and the key-press counter.
///
/// Every call swallows platform failures into a neutral value, so a missing
/// service never reaches the bar as an exception.
class NativeBridge {
  NativeBridge({MethodChannel? channel})
    : _channel = channel ?? const MethodChannel(channelName);

  static const channelName = 'iris/native';

  final MethodChannel _channel;

  /// The Spotify track now playing, or null when Spotify has no session.
  Future<TrackSample?> track() async => decodeTrack(await _invoke('track'));

  Future<void> playPause() => _invoke('playPause');

  /// True when the default output device opened for loopback capture.
  Future<bool> startAudio() async => await _invoke('startAudio') == true;

  Future<void> stopAudio() => _invoke('stopAudio');

  /// Up to 2048 newest mono samples; an empty list means silence. Null when
  /// capture is not running.
  Future<({int sampleRate, List<double> samples})?> readAudio() async =>
      decodeAudio(await _invoke('readAudio'));

  /// True when the system-wide keyboard hook is installed.
  Future<bool> startKeyCounter() async =>
      await _invoke('startKeyCounter') == true;

  Future<void> stopKeyCounter() => _invoke('stopKeyCounter');

  /// Key presses since [startKeyCounter]; 0 when unavailable.
  Future<int> keyCount() async {
    final count = await _invoke('keyCount');
    return count is int ? count : 0;
  }

  Future<Object?> _invoke(String method) async {
    try {
      return await _channel.invokeMethod<Object?>(method);
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  /// Null unless [raw] is a track map with the fields the runner sends.
  static TrackSample? decodeTrack(Object? raw) {
    if (raw is! Map) return null;
    final id = raw['id'];
    final title = raw['title'];
    final artist = raw['artist'];
    final position = raw['position'];
    final duration = raw['duration'];
    final isPlaying = raw['isPlaying'];
    if (id is! String ||
        title is! String ||
        artist is! String ||
        position is! num ||
        duration is! num ||
        isPlaying is! bool) {
      return null;
    }
    final artwork = raw['artwork'];
    return TrackSample(
      id: id,
      title: title,
      artist: artist,
      positionSeconds: position.toDouble(),
      durationSeconds: duration.toDouble(),
      isPlaying: isPlaying,
      artwork: artwork is List<int> && artwork.isNotEmpty ? artwork : null,
    );
  }

  /// Null unless [raw] carries an integer rate and a list of numbers.
  static ({int sampleRate, List<double> samples})? decodeAudio(Object? raw) {
    if (raw is! Map) return null;
    final sampleRate = raw['sampleRate'];
    final samples = raw['samples'];
    if (sampleRate is! int || samples is! List) return null;
    if (samples is List<double>) {
      return (sampleRate: sampleRate, samples: samples);
    }
    if (samples.any((sample) => sample is! num)) return null;
    return (
      sampleRate: sampleRate,
      samples: [for (final num sample in samples) sample.toDouble()],
    );
  }
}
