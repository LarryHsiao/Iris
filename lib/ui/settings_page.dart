import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../logic/focus_timer.dart';
import '../model/monitor_store.dart';
import '../model/samples.dart';
import '../model/settings.dart';
import 'bar_actions.dart';
import 'bar_layout.dart';
import 'iris_bar.dart';
import 'settings/content_tab.dart';
import 'settings/system_tab.dart';
import 'settings/tiles_tab.dart';

/// The settings panel: a live preview of the bar over three tabs of options.
/// Edits go to a draft copy; Apply hands it over, Close drops it.
class SettingsPage extends StatefulWidget {
  const SettingsPage({
    super.key,
    required this.initial,
    required this.otherDisks,
    required this.onApply,
    required this.onClose,
    required this.onResetPosition,
    required this.onInstallClaudeHooks,
  });

  /// The window size the page is laid out for.
  static const preferredSize = Size(560, 640);

  final Settings initial;

  /// Volumes other than the system drive, offered as opt-in.
  final List<DiskVolume> otherDisks;
  final ValueChanged<Settings> onApply;
  final VoidCallback onClose;
  final VoidCallback onResetPosition;
  final Future<String> Function(String root) onInstallClaudeHooks;

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  static const _background = Color(0xFF1E1E1E);
  static const _accent = Color(0xFF4A8CF2);

  late final Settings _draft = widget.initial.copy();
  final _demo = MonitorStore.demo(DateTime.now());
  final _focus = FocusTimer();

  @override
  void dispose() {
    _demo.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _edit(VoidCallback change) => setState(change);

  void _apply() => widget.onApply(_draft.copy());

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      brightness: Brightness.dark,
      colorSchemeSeed: _accent,
      scaffoldBackgroundColor: _background,
    ),
    home: CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): widget.onClose,
        const SingleActivator(LogicalKeyboardKey.enter, control: true): _apply,
      },
      child: Focus(autofocus: true, child: _scaffold()),
    ),
  );

  Widget _scaffold() => Scaffold(
    body: DefaultTabController(
      length: 3,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _SettingsPreview(store: _demo, focus: _focus, settings: _draft),
          const Divider(height: 1),
          const TabBar(
            tabs: [
              Tab(icon: Icon(Icons.notes), text: 'Content'),
              Tab(icon: Icon(Icons.grid_view), text: 'Tiles'),
              Tab(icon: Icon(Icons.settings), text: 'System'),
            ],
          ),
          Expanded(child: TabBarView(children: _tabs())),
          const Divider(height: 1),
          _buttons(),
        ],
      ),
    ),
  );

  List<Widget> _tabs() => [
    ContentTab(
      draft: _draft,
      edit: _edit,
      onInstallClaudeHooks: widget.onInstallClaudeHooks,
    ),
    TilesTab(
      draft: _draft,
      edit: _edit,
      demo: _demo,
      focus: _focus,
      otherDisks: widget.otherDisks,
    ),
    SystemTab(
      draft: _draft,
      edit: _edit,
      onResetPosition: widget.onResetPosition,
    ),
  ];

  Widget _buttons() => Padding(
    padding: const EdgeInsets.all(12),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.end,
      spacing: 8,
      children: [
        OutlinedButton(onPressed: widget.onClose, child: const Text('Close')),
        FilledButton(onPressed: _apply, child: const Text('Apply')),
      ],
    ),
  );
}

/// The bar as the draft would draw it, with demo values.
class _SettingsPreview extends StatelessWidget {
  const _SettingsPreview({
    required this.store,
    required this.focus,
    required this.settings,
  });

  static const _maxWidth = 488.0;
  static const _backdrop = Color(0xFF4A4F57);

  final MonitorStore store;
  final FocusTimer focus;
  final Settings settings;

  @override
  Widget build(BuildContext context) {
    final size = BarLayout.size(settings);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 6,
        children: [
          Text('Preview', style: Theme.of(context).textTheme.labelMedium),
          Container(
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: BoxDecoration(
              color: _backdrop,
              borderRadius: BorderRadius.circular(8),
            ),
            child: SizedBox(
              width: size.width < _maxWidth ? size.width : _maxWidth,
              height: size.height,
              child: IrisBar(
                store: store,
                settings: settings,
                focus: focus,
                actions: BarActions.inert,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
