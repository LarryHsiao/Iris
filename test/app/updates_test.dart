import 'package:auto_updater/auto_updater.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iris/app/updates.dart';

class _Updater implements AutoUpdater {
  _Updater({this.failure});

  final Object? failure;
  final calls = <String>[];

  @override
  Future<void> setFeedURL(String feedUrl) async {
    if (failure case final error?) throw error;
    calls.add('feed $feedUrl');
  }

  @override
  Future<void> checkForUpdates({bool? inBackground}) async =>
      calls.add('check inBackground=$inBackground');

  final listeners = <UpdaterListener>[];

  @override
  void addListener(UpdaterListener listener) => listeners.add(listener);

  @override
  Future<void> setScheduledCheckInterval(int interval) async =>
      calls.add('every $interval');

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test('asks the feed quietly in a release build', () async {
    const expected = [
      'feed https://raw.githubusercontent.com/LarryHsiao/Iris/main/appcast.xml',
      'check inBackground=true',
    ];
    final updater = _Updater();
    await checkForUpdates(updater, wanted: true);
    expect(updater.calls, expected);
  });

  test('a development build asks nothing', () async {
    const expected = <String>[];
    final updater = _Updater();
    await checkForUpdates(updater, wanted: false);
    expect(updater.calls, expected);
  });

  test('a failing check is not the app\'s failure', () async {
    const expected = <String>[];
    final updater = _Updater(failure: StateError('no network'));
    await checkForUpdates(updater, wanted: true);
    expect(updater.calls, expected);
  });

  group('which builds update themselves', () {
    for (final (system, release, expected) in [
      ('macos', true, true),
      ('windows', true, true),
      ('windows', false, false),
      ('linux', true, false),
    ]) {
      test('$system, release: $release', () {
        expect(updatesWantedOn(system, release: release), expected);
      });
    }
  });

  group('at launch', () {
    Future<_Updater> start(
      String system, {
      bool wanted = true,
      void Function()? onQuit,
    }) async {
      final updater = _Updater();
      await startUpdates(
        updater,
        system: system,
        wanted: wanted,
        quit: () async => onQuit?.call(),
      );
      return updater;
    }

    test('Windows sets the daily interval before the feed starts it', () async {
      const expected = 'every 86400';
      final updater = await start('windows');
      expect(updater.calls.first, expected);
    });

    test('a later check does not give the feed again', () async {
      const expected = 1;
      final updater = await start('windows');
      updateMenuAction(updater, wanted: true)!();
      await pumpEventQueue();
      final feeds = updater.calls.where((c) => c.startsWith('feed ')).length;
      expect(feeds, expected);
      expect(updater.calls.last, 'check inBackground=false');
    });

    test('Windows quits when the updater asks it to', () async {
      const expected = 1;
      var quits = 0;
      final updater = await start('windows', onQuit: () => quits++);
      updater.listeners.single.onUpdaterBeforeQuitForUpdate(null);
      await pumpEventQueue();
      expect(quits, expected);
    });

    test('on macOS Sparkle quits and schedules by itself', () async {
      const expected = 2;
      final updater = await start('macos');
      expect(updater.listeners, isEmpty);
      expect(updater.calls.length, expected);
    });

    test('an unwanted start does nothing at all', () async {
      const expected = <String>[];
      final updater = await start('windows', wanted: false);
      expect(updater.calls, expected);
      expect(updater.listeners, isEmpty);
    });
  });

  group('the menu item', () {
    test('is absent where the app does not update itself', () {
      const void Function()? expected = null;
      expect(updateMenuAction(_Updater(), wanted: false), expected);
    });

    test('asks aloud, so being up to date is said too', () async {
      const expected = 'check inBackground=false';
      final updater = _Updater();
      updateMenuAction(updater, wanted: true)!();
      await pumpEventQueue();
      expect(updater.calls.last, expected);
    });
  });
}
