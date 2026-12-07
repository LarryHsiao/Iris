import 'dart:typed_data';

import 'package:flutter/material.dart' show Icons;
import 'package:flutter/widgets.dart';

import '../palette.dart';

/// The cover, or a note on a faint square; clicking plays or pauses.
class ArtworkButton extends StatelessWidget {
  const ArtworkButton({
    super.key,
    required this.artwork,
    required this.onTap,
    required this.size,
  });

  static const _iconSize = 12.0;
  static const _radius = BorderRadius.all(Radius.circular(4));

  final Uint8List? artwork;
  final VoidCallback onTap;
  final double size;

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    child: ClipRRect(
      borderRadius: _radius,
      child: SizedBox.square(dimension: size, child: _content()),
    ),
  );

  Widget _content() {
    final bytes = artwork;
    if (bytes == null) return _placeholder;
    return Image.memory(
      bytes,
      fit: BoxFit.cover,
      gaplessPlayback: true,
      errorBuilder: (_, _, _) => _placeholder,
    );
  }

  static const _placeholder = ColoredBox(
    color: Palette.white10,
    child: Center(
      child: Icon(Icons.music_note, size: _iconSize, color: Palette.white70),
    ),
  );
}
