import 'package:flutter/widgets.dart';

import '../logic/focus_timer.dart';
import '../model/monitor_store.dart';
import '../model/settings.dart';
import '../model/tile.dart';
import 'bar_actions.dart';
import 'bar_layout.dart';
import 'leading/leading_block.dart';
import 'palette.dart';
import 'spectrum_activity.dart';
import 'tile_strip.dart';
import 'widgets/spectrum_bars.dart';

/// The rounded bar: lyric side, tiles, progress line, and the spectrum when
/// it sits behind.
class BarBody extends StatelessWidget {
  const BarBody({
    super.key,
    required this.store,
    required this.settings,
    required this.focus,
    required this.actions,
    required this.now,
  });

  static const _radius = BorderRadius.all(Radius.circular(10));
  static const _behindOpacity = 0.35;
  static const _behindInset = EdgeInsets.all(4);

  final MonitorStore store;
  final Settings settings;
  final FocusTimer focus;
  final BarActions actions;
  final DateTime now;

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      const DecoratedBox(
        decoration: BoxDecoration(
          color: Palette.barFill,
          borderRadius: _radius,
        ),
      ),
      if (BarLayout.spectrumAt(settings, SpectrumPosition.behind))
        _behindSpectrum(),
      CustomMultiChildLayout(
        delegate: _BarRowLayout(),
        children: [
          LayoutId(
            id: _BarSlot.leading,
            child: LeadingBlock(
              store: store,
              settings: settings,
              actions: actions,
            ),
          ),
          LayoutId(id: _BarSlot.tiles, child: _tiles()),
        ],
      ),
      if (settings.showProgress && store.isPlaying) _progress(),
    ],
  );

  Widget _behindSpectrum() => IgnorePointer(
    child: Padding(
      padding: _behindInset,
      child: ClipRRect(
        borderRadius: _radius,
        child: Opacity(
          opacity:
              _behindOpacity *
              SpectrumActivity.opacity(store.spectrumLastActiveAt, now),
          child: SpectrumBars(
            bands: store.spectrum,
            tint: Palette.spotifyGreen,
          ),
        ),
      ),
    ),
  );

  /// Tiles wider than the bar lose their leftmost part rather than overflow.
  Widget _tiles() => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    reverse: true,
    physics: const NeverScrollableScrollPhysics(),
    child: TileStrip(
      store: store,
      settings: settings,
      focus: focus,
      actions: actions,
    ),
  );

  Widget _progress() => Positioned(
    left: 6,
    right: 6,
    bottom: 2,
    height: 2,
    child: Align(
      alignment: Alignment.centerLeft,
      child: AnimatedFractionallySizedBox(
        duration: const Duration(milliseconds: 400),
        widthFactor: store.progress.clamp(0, 1),
        heightFactor: 1,
        child: const DecoratedBox(
          decoration: ShapeDecoration(
            color: Palette.spotifyGreen,
            shape: StadiumBorder(),
          ),
        ),
      ),
    ),
  );
}

enum _BarSlot { leading, tiles }

/// Tiles take their natural width (up to what is left), the lyric side the
/// rest; both are centred vertically and may stand taller than the bar, as in
/// SwiftUI.
class _BarRowLayout extends MultiChildLayoutDelegate {
  static const _leadingInset = 8.0;
  static const _minGap = 8.0;
  static const _trailingInset = 10.0;

  @override
  void performLayout(Size size) {
    final room = size.width - _leadingInset - _minGap - _trailingInset;
    final tiles = layoutChild(
      _BarSlot.tiles,
      BoxConstraints(maxWidth: room.clamp(0, double.infinity)),
    );
    final leadingWidth = (room - tiles.width).clamp(0.0, double.infinity);
    final leading = layoutChild(
      _BarSlot.leading,
      BoxConstraints(minWidth: leadingWidth, maxWidth: leadingWidth),
    );
    positionChild(
      _BarSlot.leading,
      Offset(_leadingInset, (size.height - leading.height) / 2),
    );
    positionChild(
      _BarSlot.tiles,
      Offset(
        size.width - _trailingInset - tiles.width,
        (size.height - tiles.height) / 2,
      ),
    );
  }

  @override
  bool shouldRelayout(_BarRowLayout oldDelegate) => false;
}
