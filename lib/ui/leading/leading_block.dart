import 'package:flutter/widgets.dart';

import '../../model/monitor_store.dart';
import '../../model/settings.dart';
import '../../model/tile.dart';
import '../bar_actions.dart';
import '../palette.dart';
import 'artwork_button.dart';
import 'expanded_row.dart';
import 'idle_view.dart';

/// The bar's left side: artwork and lyric, an expanded tile's detail, or the
/// idle view when nothing plays.
class LeadingBlock extends StatelessWidget {
  const LeadingBlock({
    super.key,
    required this.store,
    required this.settings,
    required this.actions,
  });

  static const _lyricSize = 13.0;
  static const _switch = Duration(milliseconds: 180);
  static const _artwork = 36.0;

  /// The thin bar is 30 px; the Mac lets a 36 px cover spill past it, but the
  /// Windows window is clipped to the bar, which would cut it. Fit it inside.
  static const _thinArtwork = 24.0;

  double get _square => settings.thinMode ? _thinArtwork : _artwork;

  final MonitorStore store;
  final Settings settings;
  final BarActions actions;

  /// The narrowest slot that still fits the artwork or idle badge; tiles may
  /// leave less, and then the side stands empty rather than overflow.
  static const _minSlotGap = 10.0;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) =>
        constraints.maxWidth < _square + _minSlotGap
        ? const SizedBox.shrink()
        : _content(),
  );

  Widget _content() {
    final idleWeather = settings.showLyrics && settings.isVisible(Tile.weather)
        ? store.weather
        : null;
    final showCalendar = settings.isVisible(Tile.calendar);
    if (!store.hasTrack && (showCalendar || idleWeather != null)) {
      return IdleView(
        event: showCalendar ? store.calendarEvent : null,
        weather: idleWeather,
        weatherUnit: settings.weatherUnit,
        now: store.now,
        badgeSize: _square,
      );
    }
    return Row(
      spacing: 6,
      children: [
        if (settings.showArtwork)
          ArtworkButton(
            artwork: store.artwork,
            onTap: actions.onPlayPause,
            size: _square,
          ),
        Expanded(
          child: AnimatedSwitcher(
            duration: _switch,
            switchInCurve: Curves.easeInOut,
            switchOutCurve: Curves.easeInOut,
            layoutBuilder: _alignLeft,
            child: _detail(),
          ),
        ),
      ],
    );
  }

  static Widget _alignLeft(Widget? current, List<Widget> previous) =>
      Stack(alignment: Alignment.centerLeft, children: [...previous, ?current]);

  Widget _detail() {
    final expanded = store.expandedTile;
    if (expanded != null && expanded.expandable) {
      return ExpandedRow(
        key: ValueKey(expanded),
        tile: expanded,
        store: store,
        settings: settings,
      );
    }
    if (!settings.showLyrics) return const SizedBox.shrink();
    return Text(
      store.hasTrack ? store.currentLine : 'Standing by',
      key: const ValueKey('lyric'),
      maxLines: settings.thinMode ? 1 : 2,
      overflow: TextOverflow.ellipsis,
      style: barText(
        _lyricSize,
        color: store.hasTrack ? Palette.white : Palette.white55,
      ),
    );
  }
}
