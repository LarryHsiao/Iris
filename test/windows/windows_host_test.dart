import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:iris/windows/windows_host.dart';

void main() {
  final separator = Platform.pathSeparator;

  test('state is kept under APPDATA', () {
    final host = WindowsHost(environment: const {'APPDATA': 'roaming'});
    final expected = 'roaming${separator}Iris';
    expect(host.stateDirectory(), expected);
  });

  test('without APPDATA state falls back to a temporary folder', () {
    final host = WindowsHost(environment: const {});
    final expected = '${Directory.systemTemp.path}${separator}Iris';
    expect(host.stateDirectory(), expected);
  });

  test('assets are read from the data folder beside the program', () {
    final host = WindowsHost(executable: ['app', 'iris.exe'].join(separator));
    final expected = [
      'app',
      'data',
      'flutter_assets',
      'assets',
      'tray.png',
    ].join(separator);
    expect(host.assetPath('tray.png'), expected);
  });
}
