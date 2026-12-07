import 'package:flutter/foundation.dart';

import '../model/tile.dart';

/// What the bar asks of its host when the user clicks something.
class BarActions {
  const BarActions({
    required this.onPlayPause,
    required this.onToggleExpand,
    required this.onOpenUrl,
    required this.onActivateCall,
  });

  /// Actions that do nothing, for previews.
  static final inert = BarActions(
    onPlayPause: () {},
    onToggleExpand: (_) {},
    onOpenUrl: (_) {},
    onActivateCall: () {},
  );

  /// The artwork was clicked.
  final VoidCallback onPlayPause;

  /// An expandable tile was clicked; the host flips `store.expandedTile`.
  final ValueChanged<Tile> onToggleExpand;

  /// A calendar chip with a join link was clicked.
  final ValueChanged<Uri> onOpenUrl;

  /// The call chip was clicked; the host brings the call app forward.
  final VoidCallback onActivateCall;
}
