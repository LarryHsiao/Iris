import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iris/logic/focus_timer.dart';
import 'package:iris/model/monitor_store.dart';
import 'package:iris/model/settings.dart';
import 'package:iris/ui/bar_actions.dart';
import 'package:iris/ui/leading/leading_block.dart';
import 'package:iris/ui/tiles/claude_tile.dart';
import 'package:iris/ui/tiles/focus_tile.dart';

import 'bar_harness.dart';

Future<void> _pumpSlot(
  WidgetTester tester,
  double width,
  MonitorStore store,
  Settings settings,
) => tester.pumpWidget(
  Directionality(
    textDirection: TextDirection.ltr,
    child: Center(
      child: SizedBox(
        width: width,
        height: 56,
        child: LeadingBlock(
          store: store,
          settings: settings,
          actions: BarActions.inert,
        ),
      ),
    ),
  ),
);

void main() {
  // Tiles may leave the lyric side any width, including less than the cover.
  for (final width in [1.0, 10.0, 30.0, 40.0, 45.0, 50.0, 60.0]) {
    testWidgets('a $width px slot with artwork lays out cleanly', (
      tester,
    ) async {
      await _pumpSlot(tester, width, MonitorStore.demo(demoNow), Settings());

      expect(tester.takeException(), isNull);
    });

    testWidgets('a $width px slot with the idle view lays out cleanly', (
      tester,
    ) async {
      await _pumpSlot(tester, width, emptyStore(), allTiles());

      expect(tester.takeException(), isNull);
    });
  }

  group('claudeElapsed', () {
    test('reads seconds, minutes, then hours', () {
      final since = DateTime(2026, 1, 1);
      const expected = ['0s', '59s', '1m', '59m', '2h'];

      expect([
        for (final seconds in [-3, 59, 60, 3599, 7300])
          claudeElapsed(since, since.add(Duration(seconds: seconds))),
      ], expected);
    });
  });

  group('FocusTile', () {
    Future<FocusTimer> pumpFocus(WidgetTester tester) async {
      final timer = FocusTimer();
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Center(child: FocusTile(timer: timer)),
        ),
      );
      return timer;
    }

    testWidgets('a click starts the timer', (tester) async {
      final timer = await pumpFocus(tester);

      await tester.tap(find.byType(FocusTile));

      expect(timer.isRunning, isTrue);
    });

    testWidgets('a right-click resets it', (tester) async {
      final timer = await pumpFocus(tester);
      await tester.tap(find.byType(FocusTile));

      await tester.tap(find.byType(FocusTile), buttons: kSecondaryButton);

      expect(timer.phase, FocusPhase.idle);
    });

    testWidgets('a middle-click skips to the rest phase', (tester) async {
      final timer = await pumpFocus(tester);

      await tester.tap(find.byType(FocusTile), buttons: kTertiaryButton);

      expect(timer.armedPhase, FocusPhase.rest);
    });
  });
}
