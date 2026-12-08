import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iris/model/samples.dart';
import 'package:iris/model/settings.dart';
import 'package:iris/model/tile.dart';
import 'package:iris/ui/settings_page.dart';

class _Host {
  final applied = <Settings>[];
  var closed = 0;
  var resets = 0;
  var installs = 0;

  Widget page(Settings initial, {List<DiskVolume> disks = const []}) =>
      SettingsPage(
        initial: initial,
        otherDisks: disks,
        onApply: applied.add,
        onClose: () => closed++,
        onResetPosition: () => resets++,
        onInstallClaudeHooks: (root) async {
          installs++;
          return 'Installed';
        },
      );
}

Future<void> _pump(WidgetTester tester, Widget page) async {
  tester.view.physicalSize = SettingsPage.preferredSize;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(page);
  await tester.pump();
}

/// The current tab's vertical list, not the bar preview's own scrollers.
final _list = find
    .byWidgetPredicate(
      (widget) =>
          widget is Scrollable && widget.axisDirection == AxisDirection.down,
    )
    .hitTestable()
    .first;

Future<void> _openTab(WidgetTester tester, String name) async {
  await tester.tap(find.text(name));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
}

void main() {
  testWidgets('lays out its preview and tabs cleanly', (tester) async {
    final host = _Host();

    await _pump(tester, host.page(Settings()));

    expect(tester.takeException(), isNull);
    expect(find.text('Preview'), findsOneWidget);
    expect(find.text('Somebody told me — The Killers'), findsOneWidget);
    expect(find.text('Call'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('edits a draft and hands a copy over on Apply', (tester) async {
    final host = _Host();
    final initial = Settings();
    await _pump(tester, host.page(initial));

    await tester.tap(
      find.descendant(
        of: find.widgetWithText(Row, 'Album artwork'),
        matching: find.byType(Switch),
      ),
    );
    await tester.pump();
    await tester.tap(find.text('Apply'));
    await tester.pump();

    expect(initial.showArtwork, isTrue);
    expect(host.applied, hasLength(1));
    expect(host.applied.single.showArtwork, isFalse);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('Close leaves nothing applied', (tester) async {
    final host = _Host();
    await _pump(tester, host.page(Settings()));

    await tester.tap(find.text('Close'));
    await tester.pump();

    expect(host.closed, 1);
    expect(host.applied, isEmpty);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('moves a tile down the order', (tester) async {
    final host = _Host();
    await _pump(tester, host.page(Settings()));
    await _openTab(tester, 'Tiles');
    final expected = [Tile.cpu, Tile.network, ...Tile.values.skip(2)];

    await tester.tap(find.byTooltip('Move down').first);
    await tester.pump();
    await tester.tap(find.text('Apply'));
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(host.applied.single.tileOrder, expected);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('offers other drives, or says there are none', (tester) async {
    final host = _Host();
    const usb = DiskVolume(
      id: 'E:',
      name: 'Backup',
      freeBytes: 1,
      totalBytes: 2,
      isSystem: false,
    );
    await _pump(tester, host.page(Settings(), disks: const [usb]));
    await _openTab(tester, 'Tiles');

    await tester.scrollUntilVisible(
      find.text('Backup (E:)'),
      200,
      scrollable: _list,
    );
    expect(find.text('No other drives found.'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());

    await _pump(tester, _Host().page(Settings()));
    await _openTab(tester, 'Tiles');
    await tester.scrollUntilVisible(
      find.text('No other drives found.'),
      200,
      scrollable: _list,
    );
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('the system tab speaks of Windows', (tester) async {
    const expected = 'Launch when Windows starts';
    final host = _Host();
    await _pump(tester, host.page(Settings()));
    await _openTab(tester, 'System');

    await tester.scrollUntilVisible(
      find.text(expected),
      200,
      scrollable: _list,
    );
    expect(find.text(expected), findsOneWidget);
    await tester.tap(find.text('Reset to Default'));

    expect(host.resets, 1);
    await tester.pumpWidget(const SizedBox.shrink());
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets('on macOS the launch setting speaks of login', (tester) async {
    const expected = 'Launch at login';
    await _pump(tester, _Host().page(Settings()));
    await _openTab(tester, 'System');

    await tester.scrollUntilVisible(
      find.text(expected),
      200,
      scrollable: _list,
    );

    expect(find.text(expected), findsOneWidget);
    expect(find.text('Launch when Windows starts'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));

  testWidgets('installs the Claude hooks and shows the answer', (tester) async {
    final host = _Host();
    await _pump(tester, host.page(Settings()));

    await tester.scrollUntilVisible(
      find.text('Install hooks'),
      200,
      scrollable: _list,
    );
    await tester.ensureVisible(find.text('Install hooks'));
    await tester.pump();
    await tester.tap(find.text('Install hooks'));
    await tester.pump();

    expect(host.installs, 1);
    expect(find.text('Installed'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('the calendar section takes an ICS address', (tester) async {
    final host = _Host();
    final initial = Settings()..setVisible(Tile.calendar, true);
    await _pump(tester, host.page(initial));
    const expected = 'https://example.com/cal.ics';

    final field = find.widgetWithText(TextField, 'Calendar ICS URL');
    await tester.scrollUntilVisible(field, 200, scrollable: _list);
    await tester.enterText(field, ' $expected ');
    await tester.tap(find.text('Apply'));
    await tester.pump();

    expect(host.applied.single.calendarIcsUrl, expected);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
