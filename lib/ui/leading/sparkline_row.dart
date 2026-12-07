import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../model/monitor_store.dart';
import '../../model/settings.dart';
import '../../model/tile.dart';
import '../formats.dart';
import '../palette.dart';
import '../widgets/sparkline.dart';

/// A load tile's reading beside its recent history.
class SparklineRow extends StatelessWidget {
  const SparklineRow({
    super.key,
    required this.tile,
    required this.store,
    required this.settings,
  });

  static const _chartHeight = 24.0;
  static const _labelSize = 11.0;
  static const _subSize = 9.0;
  static const _percentScale = 100.0;

  final Tile tile;
  final MonitorStore store;
  final Settings settings;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => Row(
      spacing: _gap,
      children: [
        // The reading is a number, so a cramped bar shrinks it, never cuts it.
        ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: (constraints.maxWidth - _gap).clamp(0, double.infinity),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: _labels(),
          ),
        ),
        Expanded(
          child: SizedBox(height: _chartHeight, child: _chart()),
        ),
      ],
    ),
  );

  static const _gap = 8.0;

  Widget _labels() {
    final sub = tile == Tile.network && settings.showWiFiInfo
        ? _wifiLine
        : null;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 1,
      children: [
        _text(
          _label,
          barText(_labelSize, weight: Weights.semibold, color: Palette.white90),
        ),
        if (sub != null)
          _text(
            sub,
            barText(_subSize, weight: Weights.regular, color: Palette.white60),
          ),
      ],
    );
  }

  static Widget _text(String text, TextStyle style) =>
      Text(text, maxLines: 1, softWrap: false, style: style);

  String get _label => switch (tile) {
    Tile.cpu => 'CPU ${store.cpuPercent.round()}%',
    Tile.gpu => 'GPU ${store.gpuPercent.round()}%',
    Tile.mem => 'MEM ${store.memPercent.round()}%',
    Tile.network =>
      'NET ↓${networkRate(store.network.rxBytesPerSec)} '
          '↑${networkRate(store.network.txBytesPerSec)}',
    _ => '',
  };

  String? get _wifiLine {
    final ssid = store.wifiSsid;
    final ip = store.publicIp;
    if (ssid == null && ip == null) return null;
    return '${ssid ?? '—'} · ${ip ?? '…'}';
  }

  Widget _chart() => switch (tile) {
    Tile.cpu => _percentLine(store.cpuHistory, Palette.cpu),
    Tile.gpu => _percentLine(store.gpuHistory, Palette.gpu),
    Tile.mem => _percentLine(store.memHistory, Palette.mem),
    Tile.network => _networkLines(),
    _ => const SizedBox.shrink(),
  };

  static Widget _percentLine(List<double> samples, Color tint) =>
      Sparkline(samples: samples, tint: tint, maxValue: _percentScale);

  Widget _networkLines() {
    final upper = [
      ...store.netRxHistory,
      ...store.netTxHistory,
      1.0,
    ].reduce(math.max);
    return Stack(
      fit: StackFit.expand,
      children: [
        Sparkline(
          samples: store.netRxHistory,
          tint: Palette.netDown,
          maxValue: upper,
        ),
        Sparkline(
          samples: store.netTxHistory,
          tint: Palette.netUp,
          maxValue: upper,
        ),
      ],
    );
  }
}
