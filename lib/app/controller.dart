import 'dart:async';
import 'dart:io';

import 'package:auto_updater/auto_updater.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:http/http.dart' as http;
import 'package:nativeapi/nativeapi.dart' show LaunchAtLogin, UrlOpener;

import '../logic/claude_hook_installer.dart';
import '../logic/focus_timer.dart';
import '../logic/lyrics.dart';
import '../model/monitor_store.dart';
import '../model/samples.dart';
import '../model/settings.dart';
import '../model/tile.dart';
import '../platform/host.dart';
import '../platform/native_bridge.dart';
import '../ui/bar_actions.dart';
import '../ui/bar_layout.dart';
import '../ui/settings_page.dart';
import 'focus_alerts.dart';
import 'info_feed.dart';
import 'media_feed.dart';
import 'overlay_window.dart';
import 'saved_state.dart';
import 'system_feed.dart';
import 'tray.dart';
import 'typing_feed.dart';
import 'updates.dart';

/// Wires the feeds, the window and the tray to the saved preferences.
class Controller extends ChangeNotifier {
  Controller(this._host, this._file) : state = _file.load();

  static const _expansion = Duration(seconds: 5);
  static const _saveSettle = Duration(milliseconds: 500);

  final Host _host;
  final StateFile _file;
  final SavedState state;
  final store = MonitorStore();
  final focus = FocusTimer();
  final _bridge = NativeBridge();
  final _client = http.Client();

  late final _system = SystemFeed(store, _host);
  late final _media = MediaFeed(store, _bridge, LyricsClient(_client));
  late final _info = InfoFeed(store, _host, _client);
  late final _typing = TypingFeed(
    store,
    _bridge,
    best: state.typingBest,
    onBest: (best) {
      state.typingBest = best;
      _saveSoon();
    },
  );
  late final _alerts = FocusAlerts(_host, () => settings);

  OverlayWindow? _window;
  Tray? _tray;
  Timer? _clock;
  Timer? _collapse;
  Timer? _pendingSave;
  bool _hiddenByUser = false;
  bool _hiddenByFullscreen = false;

  bool settingsOpen = false;
  List<DiskVolume> otherDisks = const [];

  Settings get settings => state.settings;

  late final actions = BarActions(
    onPlayPause: () => unawaited(_bridge.playPause()),
    onToggleExpand: toggleExpand,
    onOpenUrl: (url) => UrlOpener.instance.open(url.toString()),
    onActivateCall: () {
      final process = store.call.processName;
      if (process != null) _host.bringForward(process);
    },
  );

  /// Throws when there is no window to configure: nothing else would show it.
  Future<void> start() async {
    final window = OverlayWindow.attach(await _host.windowHandle());
    if (window == null) throw StateError('No window to show the overlay in');
    _window = window..listenMoves(_remember);
    _tray = Tray.create(
      host: _host,
      onToggle: toggleVisible,
      onSettings: openSettings,
      onQuit: quit,
      onCheckForUpdates: updateMenuAction(autoUpdater, wanted: updatesWanted),
    );
    focus.onPhaseEnd = _alerts.announce;
    _clock = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
    _applySettings();
    _showOverlay();
  }

  void setRegions(List<Rect> regions) => _window?.setRegions(regions);

  void drag() => _window?.drag();

  void toggleExpand(Tile tile) {
    _collapse?.cancel();
    final next = store.expandedTile == tile ? null : tile;
    store.update(() => store.expandedTile = next);
    if (next == null) return;
    _collapse = Timer(
      _expansion,
      () => store.update(() => store.expandedTile = null),
    );
  }

  void toggleVisible() {
    if (settingsOpen) return;
    _hiddenByUser = !_hiddenByUser;
    _syncVisibility();
  }

  void openSettings() {
    otherDisks = _host.otherDisks();
    settingsOpen = true;
    notifyListeners();
    _window?.showPanel(SettingsPage.preferredSize);
  }

  void closeSettings() {
    settingsOpen = false;
    notifyListeners();
    _hiddenByUser = false;
    _showOverlay();
  }

  void apply(Settings next) {
    final loginChanged = next.launchAtLogin != settings.launchAtLogin;
    state.settings = next;
    _file.save(state);
    if (loginChanged) _setLaunchAtLogin(next.launchAtLogin);
    _applySettings();
    notifyListeners();
  }

  void resetPosition() {
    state.position = null;
    _file.save(state);
  }

  Future<String> installClaudeHooks(String root) async {
    final shell = _host.hookShell;
    const folder = 'assets/claude-hooks';
    final installer = ClaudeHookInstaller(
      shell: shell,
      claudeRoot: ClaudeHookInstaller.resolveRoot(root),
      onScript: await rootBundle.loadString('$folder/${shell.onScriptName}'),
      offScript: await rootBundle.loadString('$folder/${shell.offScriptName}'),
    );
    try {
      await installer.install();
      return 'Hooks installed.';
    } on ClaudeHookException catch (error) {
      return error.message;
    }
  }

  Future<void> quit() async {
    _clock?.cancel();
    _pendingSave?.cancel();
    _file.save(state);
    _system.dispose();
    _host.dispose();
    _info.dispose();
    await _media.dispose();
    await _typing.stop();
    _tray?.dispose();
    _client.close();
    exit(0);
  }

  void _applySettings() {
    focus.applyDurations(
      Duration(seconds: (settings.focusMinutes * 60).round()),
      Duration(seconds: (settings.restMinutes * 60).round()),
    );
    focus.pauseBetweenPhases = settings.focusPauseBetweenPhases;
    _system.apply(settings);
    _info.apply(settings);
    unawaited(_media.apply(settings));
    unawaited(_typing.apply(settings));
  }

  void _tick() {
    focus.tick();
    store.update(() {
      store.now = DateTime.now();
      _info.refreshEvents(store.now);
    });
    _followFullscreen();
  }

  void _followFullscreen() {
    if (settingsOpen) return;
    final hide =
        settings.autoHideOnFullscreen && _host.isForegroundFullscreen();
    if (hide == _hiddenByFullscreen) return;
    _hiddenByFullscreen = hide;
    _syncVisibility();
  }

  /// The bar shows only when neither the user nor a fullscreen app hides it.
  void _syncVisibility() =>
      _hiddenByUser || _hiddenByFullscreen ? _window?.hide() : _window?.show();

  /// [SavedState.position] is the bar's own corner, so it stays put when a
  /// strip appears above it.
  void _showOverlay() {
    final window = _window;
    if (window == null) return;
    final size = BarLayout.size(settings);
    final inset = Offset(0, BarLayout.topExtra(settings));
    final saved = state.position;
    final usable = saved != null && window.isOnScreen(saved - inset, size);
    window.showOverlay(
      usable ? saved - inset : window.defaultPosition(size),
      size,
    );
    _hiddenByFullscreen = false;
  }

  void _remember(Offset windowPosition) {
    state.position = windowPosition + Offset(0, BarLayout.topExtra(settings));
    _saveSoon();
  }

  /// Folds a burst of changes (a drag, a rising best) into one write.
  void _saveSoon() {
    _pendingSave?.cancel();
    _pendingSave = Timer(_saveSettle, () => _file.save(state));
  }

  void _setLaunchAtLogin(bool enabled) {
    // Windows keys the entry on this id; macOS registers the running app.
    final login = LaunchAtLogin.createWithId('com.larryhsiao.Iris');
    if (login == null) return;
    login.setDisplayName('Iris');
    login.setProgram(Platform.resolvedExecutable, const []);
    enabled ? login.enable() : login.disable();
    login.dispose();
  }
}
