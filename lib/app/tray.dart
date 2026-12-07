import 'dart:io';

import 'package:nativeapi/nativeapi.dart';

/// The notification-area icon: the only way to reach settings or quit.
class Tray {
  Tray._(this._icon, this._menu);

  final TrayIcon _icon;

  /// Held so the native menu outlives this call.
  final Menu _menu;

  static Tray? create({
    required void Function() onToggle,
    required void Function() onSettings,
    required void Function() onQuit,
  }) {
    final icon = TrayIcon.create();
    final menu = Menu.create();
    if (icon == null || menu == null) return null;
    _add(menu, 'Show / Hide Iris', onToggle);
    _add(menu, 'Settings…', onSettings);
    menu.addSeparator();
    _add(menu, 'Quit Iris', onQuit);
    icon.icon = Image.fromFile(_asset('tray.png'));
    icon.setTooltip('Iris');
    icon.setContextMenu(menu);
    icon.setContextMenuTrigger(ContextMenuTrigger.rightClicked);
    icon.addListener((event) {
      if (event is TrayIconClickedEvent) onToggle();
    });
    icon.setVisible(true);
    return Tray._(icon, menu);
  }

  void dispose() {
    _icon.setVisible(false);
    _icon.dispose();
    _menu.dispose();
  }

  static void _add(Menu menu, String label, void Function() onClick) {
    final item = MenuItem.createWithLabelAndType(label, MenuItemType.normal);
    item?.addListener((event) {
      if (event is MenuItemClickedEvent) onClick();
    });
    menu.addItem(item);
  }

  static String _asset(String name) {
    final root = File(Platform.resolvedExecutable).parent.path;
    return [
      root,
      'data',
      'flutter_assets',
      'assets',
      name,
    ].join(Platform.pathSeparator);
  }
}
