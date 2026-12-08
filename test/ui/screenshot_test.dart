/// Renders the populated bar, with real fonts, to test/ui/out/ for a person
/// to look at. Not a golden: nothing is compared.
// Loads the Segoe fonts that ship with Windows.
@TestOn('windows')
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iris/logic/focus_timer.dart';
import 'package:iris/model/monitor_store.dart';
import 'package:iris/model/samples.dart';
import 'package:iris/model/settings.dart';
import 'package:iris/model/tile.dart';
import 'package:iris/ui/bar_actions.dart';
import 'package:iris/ui/bar_layout.dart';
import 'package:iris/ui/iris_bar.dart';
import 'package:iris/ui/palette.dart';

import 'bar_harness.dart';

const _segoeFiles = ['segoeui.ttf', 'seguisb.ttf', 'segoeuib.ttf'];
const _materialIcons = 'MaterialIcons-Regular.otf';
const _backdrop = Color(0xFF1C1C1E);
const _margin = 12.0;
const _pixelRatio = 2.0;

void main() {
  setUpAll(_loadFonts);

  testWidgets('populated bar', (tester) async {
    await _shoot(tester, 'bar.png', MonitorStore.demo(demoNow), Settings());
  });

  testWidgets('wide bar with every tile, spectrum above', (tester) async {
    final store = MonitorStore.demo(demoNow)
      ..spectrum = [for (var i = 0; i < 32; i++) (i % 7 + 2) / 9]
      ..spectrumLastActiveAt = DateTime.now()
      ..calendarEvent = CalendarEventSample(
        title: 'Design review with the whole team',
        start: demoNow.add(const Duration(minutes: 3)),
        end: demoNow.add(const Duration(minutes: 33)),
        joinUrl: Uri.parse('https://teams.example/join'),
      );
    final settings = Settings()
      ..visibleTiles = Tile.values.toSet()
      ..overlayWidth = 760
      ..showSpectrum = true
      ..spectrumPosition = SpectrumPosition.above;
    await _shoot(tester, 'bar-wide.png', store, settings);
  });

  testWidgets('thin bar, expanded cpu', (tester) async {
    final store = MonitorStore.demo(demoNow)..expandedTile = Tile.cpu;
    for (var i = 0; i < 30; i++) {
      store.cpuPercent = 20 + (i * 37 % 60);
      store.recordSystemSample();
    }
    final settings = Settings()..thinMode = true;
    await _shoot(tester, 'bar-thin.png', store, settings);
  });
}

Future<void> _shoot(
  WidgetTester tester,
  String name,
  MonitorStore store,
  Settings settings,
) async {
  final size = BarLayout.size(settings);
  tester.view.physicalSize = surface;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final boundary = GlobalKey();
  await tester.pumpWidget(
    Directionality(
      textDirection: TextDirection.ltr,
      child: Align(
        alignment: Alignment.topLeft,
        child: RepaintBoundary(
          key: boundary,
          child: ColoredBox(
            color: _backdrop,
            child: Padding(
              padding: const EdgeInsets.all(_margin),
              child: SizedBox.fromSize(
                size: size,
                child: IrisBar(
                  store: store,
                  settings: settings,
                  focus: FocusTimer(),
                  actions: BarActions.inert,
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 500));
  await tester.runAsync(() => _save(boundary, name));
  await unmount(tester);
}

Future<void> _save(GlobalKey boundary, String name) async {
  final render =
      boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final image = await render.toImage(pixelRatio: _pixelRatio);
  final png = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  final out = Directory('test/ui/out')..createSync(recursive: true);
  File('${out.path}/$name').writeAsBytesSync(png!.buffer.asUint8List());
}

Future<void> _loadFonts() async {
  final segoe = FontLoader(barFontFamily);
  for (final file in _segoeFiles) {
    segoe.addFont(_bytes(File('C:/Windows/Fonts/$file')));
  }
  await segoe.load();
  final icons = FontLoader('MaterialIcons')..addFont(_materialIconBytes());
  await icons.load();
}

Future<ByteData> _bytes(File file) async =>
    ByteData.sublistView(Uint8List.fromList(await file.readAsBytes()));

/// The icon font from the Flutter SDK running this test.
Future<ByteData> _materialIconBytes() async {
  // flutter_tester sits in <flutter>/bin/cache/artifacts/engine/<platform>/.
  final cache = File(Platform.resolvedExecutable).parent.parent.parent.parent;
  final candidates = [
    '${cache.path}/artifacts/material_fonts/$_materialIcons',
    '${cache.path}/dart-sdk/bin/resources/devtools/assets/fonts/$_materialIcons',
  ];
  for (final path in candidates) {
    final file = File(path);
    if (file.existsSync()) return _bytes(file);
  }
  throw StateError('$_materialIcons not found under ${cache.path}');
}
