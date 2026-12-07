import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iris/logic/focus_timer.dart';
import 'package:iris/model/monitor_store.dart';
import 'package:iris/model/settings.dart';
import 'package:iris/model/tile.dart';
import 'package:iris/ui/bar_actions.dart';
import 'package:iris/ui/bar_layout.dart';
import 'package:iris/ui/iris_bar.dart';

/// A fixed moment, so clocks and countdowns read the same on every run.
final demoNow = DateTime(2026, 12, 7, 9, 30);

/// A test surface wide enough for the widest bar.
const surface = Size(1300, 400);

/// Records what the bar asks of its host.
class ActionLog {
  final expanded = <Tile>[];
  final urls = <Uri>[];
  var playPauses = 0;
  var callActivations = 0;

  BarActions get actions => BarActions(
    onPlayPause: () => playPauses++,
    onToggleExpand: expanded.add,
    onOpenUrl: urls.add,
    onActivateCall: () => callActivations++,
  );
}

/// The store as it stands before any monitor has reported.
MonitorStore emptyStore() => MonitorStore()..now = demoNow;

/// Settings with every tile shown.
Settings allTiles() => Settings()..visibleTiles = Tile.values.toSet();

/// Pumps the bar alone in a window of [BarLayout.size].
Future<void> pumpBar(
  WidgetTester tester, {
  required MonitorStore store,
  Settings? settings,
  FocusTimer? focus,
  BarActions? actions,
  ValueChanged<List<Rect>>? onRegions,
}) async {
  tester.view.physicalSize = surface;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final config = settings ?? Settings();
  await tester.pumpWidget(
    Directionality(
      textDirection: TextDirection.ltr,
      child: Align(
        alignment: Alignment.topLeft,
        child: SizedBox.fromSize(
          size: BarLayout.size(config),
          child: IrisBar(
            store: store,
            settings: config,
            focus: focus ?? FocusTimer(),
            actions: actions ?? BarActions.inert,
            onRegions: onRegions,
          ),
        ),
      ),
    ),
  );
}

/// Takes the bar down so its tickers and timers stop before the test ends.
Future<void> unmount(WidgetTester tester) =>
    tester.pumpWidget(const SizedBox.shrink());
