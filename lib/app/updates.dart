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

/// Only a released Mac build updates itself: a development build must not be
/// replaced under the developer, and Windows has no signing key yet.
bool get updatesWanted => kReleaseMode && Platform.isMacOS;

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
    await updater.setFeedURL(_feedUrl);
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
