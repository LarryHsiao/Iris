import 'package:flutter/material.dart';

import '../../logic/focus_timer.dart';
import '../../model/monitor_store.dart';
import '../../model/samples.dart';
import '../../model/settings.dart';
import '../../model/tile.dart';
import 'content_tab.dart' show DraftEdit;
import 'settings_controls.dart';
import 'tile_preview.dart';

/// Tile order and visibility, drives, and the focus timer.
class TilesTab extends StatelessWidget {
  const TilesTab({
    super.key,
    required this.draft,
    required this.edit,
    required this.demo,
    required this.focus,
    required this.otherDisks,
  });

  static const _minRepeats = 1;
  static const _maxRepeats = 5;
  static const _minSpacing = 0.20;
  static const _maxSpacing = 1.00;
  static const _spacingStep = 0.05;

  /// Float drift allowed when comparing the spacing with its bounds.
  static const _tolerance = 1e-9;

  final Settings draft;
  final DraftEdit edit;
  final MonitorStore demo;
  final FocusTimer focus;
  final List<DiskVolume> otherDisks;

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(16),
    children: [
      SettingsSection(
        title: 'Tiles',
        children: [
          for (final (index, tile) in draft.tileOrder.indexed)
            _tileRow(index, tile),
        ],
      ),
      SettingsSection(title: 'Disks', children: _diskRows()),
      _focusSection(),
    ],
  );

  Widget _tileRow(int index, Tile tile) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      children: [
        TilePreview(tile: tile, store: demo, focus: focus),
        const SizedBox(width: 10),
        Checkbox(
          value: draft.isVisible(tile),
          onChanged: (v) => edit(() => draft.setVisible(tile, v ?? false)),
        ),
        Expanded(child: Text(tile.label)),
        IconButton(
          tooltip: 'Move up',
          onPressed: index == 0 ? null : () => _move(index, index - 1),
          icon: const Icon(Icons.arrow_upward),
        ),
        IconButton(
          tooltip: 'Move down',
          onPressed: index == draft.tileOrder.length - 1
              ? null
              : () => _move(index, index + 1),
          icon: const Icon(Icons.arrow_downward),
        ),
      ],
    ),
  );

  void _move(int from, int to) => edit(() {
    final tile = draft.tileOrder.removeAt(from);
    draft.tileOrder.insert(to, tile);
  });

  List<Widget> _diskRows() => [
    const SwitchRow(label: 'System drive', value: true, onChanged: null),
    if (otherDisks.isEmpty) const Caption('No other drives found.'),
    for (final volume in otherDisks)
      SwitchRow(
        label: '${volume.name} (${volume.id})',
        value: draft.enabledExternalDiskIds.contains(volume.id),
        onChanged: (on) => edit(
          () => on
              ? draft.enabledExternalDiskIds.add(volume.id)
              : draft.enabledExternalDiskIds.remove(volume.id),
        ),
      ),
  ];

  Widget _focusSection() {
    final sound = draft.focusSoundEnabled;
    final repeats = draft.focusSoundRepeatCount;
    final spacing = draft.focusSoundRepeatInterval;
    return SettingsSection(
      title: 'Focus',
      children: [
        SliderRow(
          label: 'Focus',
          value: draft.focusMinutes,
          min: 5,
          max: 90,
          step: 1,
          readout: '${draft.focusMinutes.round()} min',
          onChanged: (v) => edit(() => draft.focusMinutes = v),
        ),
        SliderRow(
          label: 'Break',
          value: draft.restMinutes,
          min: 1,
          max: 30,
          step: 1,
          readout: '${draft.restMinutes.round()} min',
          onChanged: (v) => edit(() => draft.restMinutes = v),
        ),
        SwitchRow(
          label: 'Pause until I start the next phase',
          value: draft.focusPauseBetweenPhases,
          onChanged: (v) => edit(() => draft.focusPauseBetweenPhases = v),
        ),
        SwitchRow(
          label: 'Notify on phase change',
          value: draft.focusNotifications,
          onChanged: (v) => edit(() => draft.focusNotifications = v),
        ),
        SwitchRow(
          label: 'Play sound on phase change',
          value: sound,
          onChanged: (v) => edit(() => draft.focusSoundEnabled = v),
        ),
        StepperRow(
          readout: 'Repeat $repeats×',
          onDecrement: sound && repeats > _minRepeats
              ? () => edit(() => draft.focusSoundRepeatCount = repeats - 1)
              : null,
          onIncrement: sound && repeats < _maxRepeats
              ? () => edit(() => draft.focusSoundRepeatCount = repeats + 1)
              : null,
        ),
        StepperRow(
          readout: 'Spacing ${spacing.toStringAsFixed(2)}s',
          onDecrement: sound && spacing > _minSpacing + _tolerance
              ? () => edit(() => draft.focusSoundRepeatInterval = _snap(-1))
              : null,
          onIncrement: sound && spacing < _maxSpacing - _tolerance
              ? () => edit(() => draft.focusSoundRepeatInterval = _snap(1))
              : null,
        ),
      ],
    );
  }

  /// One step of spacing, kept on the 0.05 grid despite float drift.
  double _snap(int direction) {
    final steps =
        (draft.focusSoundRepeatInterval / _spacingStep).round() + direction;
    return (steps * _spacingStep).clamp(_minSpacing, _maxSpacing);
  }
}
