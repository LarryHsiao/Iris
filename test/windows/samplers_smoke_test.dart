// Calls each sampler against the real system. Values are printed once so
// they can be compared by hand with PowerShell (Get-CimInstance and friends).
// ignore_for_file: avoid_print

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:iris/windows/battery.dart';
import 'package:iris/windows/call_monitor.dart';
import 'package:iris/windows/cpu.dart';
import 'package:iris/windows/disks.dart';
import 'package:iris/windows/fullscreen.dart';
import 'package:iris/windows/gpu.dart';
import 'package:iris/windows/memory.dart';
import 'package:iris/windows/network.dart';
import 'package:iris/windows/sound.dart';
import 'package:iris/windows/wifi.dart';

final Object _skip = Platform.isWindows ? false : 'needs Windows';
const _window = Duration(seconds: 1);

Matcher get _percent => inInclusiveRange(0, 100);

void main() {
  test('cpu', () async {
    final monitor = CpuMonitor();
    await Future<void>.delayed(_window);
    final value = monitor.sample();
    print('cpu: ${value.toStringAsFixed(1)} %');
    expect(value, _percent);
  }, skip: _skip);

  test('memory', () {
    final value = memoryPercent();
    print('memory: ${value.toStringAsFixed(1)} %');
    expect(value, inExclusiveRange(0, 100));
  }, skip: _skip);

  test('disks', () {
    final volumes = sampleDisks(const {});
    final others = otherVolumes();
    for (final volume in [...volumes, ...others]) {
      print(
        'disk ${volume.id} "${volume.name}" free=${volume.freeBytes} '
        'total=${volume.totalBytes} system=${volume.isSystem}',
      );
    }
    expect(volumes, isNotEmpty);
    expect(volumes.first.isSystem, isTrue);
    expect(volumes.first.totalBytes, greaterThan(volumes.first.freeBytes));
    expect(others.every((volume) => !volume.isSystem), isTrue);
    final enabled = sampleDisks({for (final volume in others) volume.id});
    expect(enabled.length, others.length + 1);
  }, skip: _skip);

  test('network', () async {
    final monitor = NetworkMonitor();
    await Future<void>.delayed(_window);
    final sample = monitor.sample();
    print(
      'network: rx=${sample.rxBytesPerSec.toStringAsFixed(0)} B/s '
      'tx=${sample.txBytesPerSec.toStringAsFixed(0)} B/s',
    );
    expect(sample.rxBytesPerSec, greaterThanOrEqualTo(0));
    expect(sample.txBytesPerSec, greaterThanOrEqualTo(0));
  }, skip: _skip);

  test('battery', () {
    final sample = batterySample();
    print(
      'battery: present=${sample.isPresent} percent=${sample.percent} '
      'charging=${sample.isCharging}',
    );
    expect(sample.percent, _percent);
  }, skip: _skip);

  test('gpu', () async {
    final monitor = GpuMonitor();
    try {
      await Future<void>.delayed(_window);
      final value = monitor.sample();
      print('gpu: ${value.toStringAsFixed(1)} %');
      expect(value, _percent);
    } finally {
      monitor.dispose();
    }
    monitor.dispose();
    expect(monitor.sample(), 0);
  }, skip: _skip);

  test('fullscreen', () {
    final value = isForegroundFullscreen();
    print('fullscreen: $value');
    expect(value, isA<bool>());
  }, skip: _skip);

  test('call', () {
    final monitor = CallMonitor();
    final state = monitor.sample();
    print('call: ${state.inCall} ${state.appName} ${state.processName}');
    expect(state.inCall, state.appName != null);
    expect(monitor.bringForward('no-such-process-iris.exe'), isFalse);
  }, skip: _skip);

  test('wifi ssid', () {
    final ssid = currentSsid();
    print('ssid: $ssid');
    expect(ssid == null || ssid.isNotEmpty, isTrue);
  }, skip: _skip);

  test('sound', () {
    playAlert();
  }, skip: _skip);
}
