// Loads user32.dll.
@TestOn('windows')
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:iris/windows/own_window.dart';

void main() {
  test('answers none when this process has no runner window', () {
    // The test host has none. If an Iris happens to be running, this also
    // shows that its window is not taken for ours.
    const expected = 0;
    expect(ownRunnerWindow(), expected);
  });
}
