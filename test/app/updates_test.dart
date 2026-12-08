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
