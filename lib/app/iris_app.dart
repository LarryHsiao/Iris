import 'package:flutter/material.dart';

import '../ui/iris_bar.dart';
import '../ui/settings_page.dart';
import 'controller.dart';

/// Shows the bar, or the settings panel in the same window.
class IrisApp extends StatelessWidget {
  const IrisApp({super.key, required this.controller});

  final Controller controller;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) => controller.settingsOpen ? _settings() : _overlay(),
  );

  Widget _settings() => SettingsPage(
    initial: controller.settings,
    otherDisks: controller.otherDisks,
    onApply: controller.apply,
    onClose: controller.closeSettings,
    onResetPosition: controller.resetPosition,
    onInstallClaudeHooks: controller.installClaudeHooks,
  );

  Widget _overlay() => MaterialApp(
    debugShowCheckedModeBanner: false,
    color: Colors.transparent,
    home: Material(
      type: MaterialType.transparency,
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onPanStart: (_) => controller.drag(),
        child: IrisBar(
          store: controller.store,
          settings: controller.settings,
          focus: controller.focus,
          actions: controller.actions,
          onRegions: controller.setRegions,
        ),
      ),
    ),
  );
}
