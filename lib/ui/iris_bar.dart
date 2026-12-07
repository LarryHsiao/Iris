import 'dart:async';

import 'package:flutter/widgets.dart';

import '../logic/focus_timer.dart';
import '../model/monitor_store.dart';
import '../model/settings.dart';
import '../model/tile.dart';
import 'banner/banner_chips.dart';
import 'banner/banner_rules.dart';
import 'bar_actions.dart';
import 'bar_body.dart';
import 'bar_layout.dart';
import 'palette.dart';
import 'regions.dart';
import 'spectrum_activity.dart';
import 'top_strip.dart';
import 'widgets/spectrum_bars.dart';

/// The whole overlay: banner strip (or spectrum) above, the bar, and the
/// spectrum below when placed there. Fills a window of [BarLayout.size].
class IrisBar extends StatefulWidget {
  const IrisBar({
    super.key,
    required this.store,
    required this.settings,
    required this.focus,
    required this.actions,
    this.onRegions,
  });

  final MonitorStore store;
  final Settings settings;
  final FocusTimer focus;
  final BarActions actions;

  /// The visible rectangles, relative to the window, after each layout that
  /// changed them.
  final ValueChanged<List<Rect>>? onRegions;

  @override
  State<IrisBar> createState() => _IrisBarState();
}

class _IrisBarState extends State<IrisBar> {
  static const _spectrumTick = Duration(milliseconds: 200);

  final _root = GlobalKey(debugLabel: 'iris bar');
  final _chipKeys = ChipKeys();
  List<Rect> _reported = const [];
  Timer? _spectrumTimer;

  Settings get _settings => widget.settings;

  @override
  void dispose() {
    _spectrumTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([widget.store, widget.focus]),
    // LayoutBuilder rebuilds on a window resize too, so regions follow it.
    builder: (context, _) =>
        LayoutBuilder(builder: (context, _) => _layout(DateTime.now())),
  );

  Widget _layout(DateTime now) {
    final store = widget.store;
    final shown = _spectrumShown(now);
    _afterFrame(shown, now);
    final opacity = SpectrumActivity.opacity(store.spectrumLastActiveAt, now);
    return Column(
      key: _root,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: BarLayout.topExtra(_settings) - BarLayout.bannerSpacing,
          child: TopStrip(
            chips: _chips(store),
            spectrum: _above ? store.spectrum : null,
            spectrumOpacity: shown ? opacity : 0,
          ),
        ),
        const SizedBox(height: BarLayout.bannerSpacing),
        SizedBox(
          height: BarLayout.barHeight(_settings),
          child: BarBody(
            store: store,
            settings: _settings,
            focus: widget.focus,
            actions: widget.actions,
            now: now,
          ),
        ),
        if (BarLayout.spectrumAt(_settings, SpectrumPosition.below))
          _below(shown ? opacity : 0),
      ],
    );
  }

  bool get _above => BarLayout.spectrumAt(_settings, SpectrumPosition.above);

  Widget _chips(MonitorStore store) => BannerChips(
    content: BannerContent(store, _settings),
    now: store.now,
    actions: widget.actions,
    keys: _chipKeys,
  );

  Widget _below(double opacity) => Padding(
    padding: const EdgeInsets.fromLTRB(
      _stripInset,
      BarLayout.spectrumStripSpacing,
      _stripInset,
      0,
    ),
    child: SizedBox(
      height: BarLayout.spectrumStripHeight,
      child: opacity <= 0
          ? null
          : Opacity(
              opacity: opacity,
              child: SpectrumBars(
                bands: widget.store.spectrum,
                tint: Palette.spotifyGreen,
                flipped: true,
              ),
            ),
    ),
  );

  static const _stripInset = 8.0;

  /// Whether a spectrum strip outside the bar is drawn at [now].
  bool _spectrumShown(DateTime now) =>
      _settings.showSpectrum &&
      SpectrumActivity.isActive(widget.store.spectrumLastActiveAt, now);

  void _afterFrame(bool spectrumShown, DateTime now) {
    _syncSpectrumTimer(spectrumShown);
    if (widget.onRegions == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) => _report(now));
  }

  /// Keeps the fade moving while no new audio frames arrive.
  void _syncSpectrumTimer(bool active) {
    if (active && _spectrumTimer == null) {
      _spectrumTimer = Timer.periodic(_spectrumTick, (_) => setState(() {}));
    } else if (!active && _spectrumTimer != null) {
      _spectrumTimer?.cancel();
      _spectrumTimer = null;
    }
  }

  void _report(DateTime now) {
    final onRegions = widget.onRegions;
    if (!mounted || onRegions == null) return;
    final regions = mergeRegions(_regions(now));
    if (sameRegions(regions, _reported)) return;
    _reported = regions;
    onRegions(regions);
  }

  List<Rect> _regions(DateTime now) {
    final root = _root.currentContext?.findRenderObject() as RenderBox?;
    if (root == null || !root.hasSize) return const [];
    final bounds = Offset.zero & root.size;
    final top = BarLayout.topExtra(_settings);
    final barHeight = BarLayout.barHeight(_settings);
    final rects = [
      Rect.fromLTWH(0, top, bounds.width, barHeight),
      for (final key in _chipKeys.all) ?_rectOf(key, root),
      if (_spectrumShown(now)) ?_spectrumRect(bounds.width, top + barHeight),
    ];
    return [
      for (final rect in rects)
        if (rect.overlaps(bounds)) rect.intersect(bounds),
    ];
  }

  Rect? _spectrumRect(double width, double barBottom) {
    final position = _settings.spectrumPosition;
    final stripWidth = width - 2 * _stripInset;
    return switch (position) {
      SpectrumPosition.above => Rect.fromLTWH(
        _stripInset,
        0,
        stripWidth,
        BarLayout.spectrumStripHeight,
      ),
      SpectrumPosition.below => Rect.fromLTWH(
        _stripInset,
        barBottom + BarLayout.spectrumStripSpacing,
        stripWidth,
        BarLayout.spectrumStripHeight,
      ),
      SpectrumPosition.behind => null,
    };
  }

  static Rect? _rectOf(GlobalKey key, RenderBox root) {
    final box = key.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize || !box.attached) return null;
    final origin = box.localToGlobal(Offset.zero, ancestor: root);
    return origin & box.size;
  }
}
