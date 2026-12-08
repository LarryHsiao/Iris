import 'dart:async';

import 'package:flutter/services.dart';

import '../model/samples.dart';

/// One reading of every vital the runner samples together.
class VitalsSnapshot {
  const VitalsSnapshot({
    this.cpuPercent = 0,
    this.memoryPercent = 0,
    this.gpuPercent = 0,
    this.network = const NetworkSample(),
    this.battery = BatterySample.absent,
    this.volumes = const [],
  });

  /// Fields of the wrong shape read as neutral; a disk row missing a field is
  /// dropped.
  factory VitalsSnapshot.fromReply(Object? reply) {
    if (reply is! Map) return const VitalsSnapshot();
    final disks = reply['disks'];
    return VitalsSnapshot(
      cpuPercent: _number(reply['cpu']),
      memoryPercent: _number(reply['memory']),
      gpuPercent: _number(reply['gpu']),
      network: NetworkSample(
        rxBytesPerSec: _number(reply['rx']),
        txBytesPerSec: _number(reply['tx']),
      ),
      battery: _battery(reply['battery']),
      volumes: [
        if (disks is List)
          for (final row in disks) ?_volume(row),
      ],
    );
  }

  final double cpuPercent;
  final double memoryPercent;
  final double gpuPercent;
  final NetworkSample network;
  final BatterySample battery;

  /// Every local volume, in the runner's order.
  final List<DiskVolume> volumes;

  /// Every volume besides the system one, by name.
  List<DiskVolume> get others =>
      volumes.where((volume) => !volume.isSystem).toList()..sort(_byName);

  /// The system volume first, then the others in [enabledIds], by name.
  List<DiskVolume> selected(Set<String> enabledIds) => [
    ...volumes.where((volume) => volume.isSystem),
    ...others.where((volume) => enabledIds.contains(volume.id)),
  ];

  static int _byName(DiskVolume a, DiskVolume b) =>
      a.name.toLowerCase().compareTo(b.name.toLowerCase());

  static double _number(Object? value) => value is num ? value.toDouble() : 0;

  static BatterySample _battery(Object? raw) {
    if (raw is! Map || raw['present'] != true) return BatterySample.absent;
    return BatterySample(
      percent: _number(raw['percent']),
      isCharging: raw['charging'] == true,
      isPresent: true,
    );
  }

  static DiskVolume? _volume(Object? raw) {
    if (raw is! Map) return null;
    final id = raw['id'];
    final name = raw['name'];
    final free = raw['free'];
    final total = raw['total'];
    if (id is! String || name is! String) return null;
    if (free is! int || total is! int) return null;
    return DiskVolume(
      id: id,
      name: name,
      freeBytes: free,
      totalBytes: total,
      isSystem: raw['system'] == true,
    );
  }
}

/// The vitals as macos/Runner/Vitals.swift samples them.
///
/// A channel call cannot answer within the caller's turn, so each read hands
/// back the last reply and asks for the next: a value is one read old.
class MacVitals {
  static const _channel = MethodChannel('iris/vitals');

  VitalsSnapshot _last = const VitalsSnapshot();
  bool _asking = false;

  /// The last reply, without asking for another.
  VitalsSnapshot get peek => _last;

  /// Asks for the next reply, unless a request is already in flight.
  void ask() {
    if (!_asking) unawaited(_refresh());
  }

  /// The last reply; also asks for the next.
  VitalsSnapshot get latest {
    ask();
    return _last;
  }

  /// A failed request keeps the last good reply.
  Future<void> _refresh() async {
    _asking = true;
    try {
      final reply = await _channel.invokeMethod<Object?>('sample');
      _last = VitalsSnapshot.fromReply(reply);
    } on PlatformException {
      // Keep the last reply.
    } on MissingPluginException {
      // No runner (a test host): the readings stay neutral.
    } finally {
      _asking = false;
    }
  }
}
