import 'dart:async';
import 'dart:io';

import 'package:auto_updater/auto_updater.dart';
import 'package:flutter/foundation.dart';

/// The release feed. A test build may point elsewhere with
/// `--dart-define=IRIS_FEED_URL=…`; shipped builds keep this address.
const _feedUrl = String.fromEnvironment(
  'IRIS_FEED_URL',
  defaultValue:
      'https://raw.githubusercontent.com/LarryHsiao/Iris/main/appcast.xml',
);

/// Only a released build for macOS or Windows updates itself: a development
/// build must not be replaced under the developer.
bool updatesWantedOn(String system, {required bool release}) =>
    release && (system == 'macos' || system == 'windows');

bool get updatesWanted =>
    updatesWantedOn(Platform.operatingSystem, release: kReleaseMode);

/// How often to look again while running; Iris may run for days.
const _checkEverySeconds = 86400;

/// The launch-time check. On Windows the app must also quit when WinSparkle is
/// about to run the installer, and give it the interval for later checks before
/// the feed starts it; on macOS Sparkle does both (see Info.plist). WinSparkle
/// asks the user whether to check periodically.
Future<void> startUpdates(
  AutoUpdater updater, {
  required String system,
  required bool wanted,
  required Future<void> Function() quit,
}) async {
  if (!wanted) return;
  final windows = system == 'windows';
  if (windows) {
    updater.addListener(_QuitForUpdate(quit));
    try {
      await updater.setScheduledCheckInterval(_checkEverySeconds);
    } catch (error) {
      debugPrint('Iris could not schedule update checks: $error');
    }
  }
  await checkForUpdates(updater, wanted: true);
}

class _QuitForUpdate with UpdaterListener {
  _QuitForUpdate(this._quit);

  final Future<void> Function() _quit;

  @override
  void onUpdaterBeforeQuitForUpdate(AppcastItem? appcastItem) =>
      unawaited(_quit());

  @override
  void onUpdaterError(UpdaterError? error) {}
  @override
  void onUpdaterCheckingForUpdate(Appcast? appcast) {}
  @override
  void onUpdaterUpdateAvailable(AppcastItem? appcastItem) {}
  @override
  void onUpdaterUpdateNotAvailable(UpdaterError? error) {}
  @override
  void onUpdaterUpdateDownloaded(AppcastItem? appcastItem) {}
}

/// The updaters that already have the feed. Giving it a second time makes the
/// Windows plugin drop its link back to the app, so the quit request is lost.
final _fed = Expando<bool>();

Future<void> _giveFeed(AutoUpdater updater) async {
  if (_fed[updater] ?? false) return;
  _fed[updater] = true;
  try {
    await updater.setFeedURL(_feedUrl);
  } catch (_) {
    _fed[updater] = false;
    rethrow;
  }
}

/// Asks Sparkle to look for a newer release. In the background nothing shows
/// unless there is one; otherwise Sparkle answers either way. A missing feed
/// or a network fault is not the app's failure.
Future<void> checkForUpdates(
  AutoUpdater updater, {
  required bool wanted,
  bool inBackground = true,
}) async {
  if (!wanted) return;
  try {
    await _giveFeed(updater);
    await updater.checkForUpdates(inBackground: inBackground);
  } catch (error) {
    debugPrint('Iris could not check for updates: $error');
  }
}

/// What "Check for Updates…" does; null where there is nothing to offer. Iris
/// has no Dock icon, so this also brings back an update window left behind.
void Function()? updateMenuAction(AutoUpdater updater, {required bool wanted}) {
  if (!wanted) return null;
  return () =>
      unawaited(checkForUpdates(updater, wanted: true, inBackground: false));
}
