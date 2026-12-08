import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// Whether the settings are worded for macOS rather than Windows.
bool get onMacOS => defaultTargetPlatform == TargetPlatform.macOS;

/// A titled group of rows, like a grouped-form section.
class SettingsSection extends StatelessWidget {
  const SettingsSection({
    super.key,
    required this.title,
    required this.children,
  });

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 6),
            child: Text(title, style: theme.textTheme.labelLarge),
          ),
          DecoratedBox(
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHigh,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: children,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A label with a switch at the trailing edge.
class SwitchRow extends StatelessWidget {
  const SwitchRow({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final bool value;

  /// Null disables the switch.
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(child: Text(label)),
      Switch(value: value, onChanged: onChanged),
    ],
  );
}

/// A label, a slider and the value it reads, the value never truncated.
class SliderRow extends StatelessWidget {
  const SliderRow({
    super.key,
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.step,
    required this.readout,
    required this.onChanged,
  });

  final String label;
  final double value;
  final double min;
  final double max;
  final double step;
  final String readout;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      if (label.isNotEmpty) Text(label),
      Expanded(
        child: Slider(
          value: value.clamp(min, max),
          min: min,
          max: max,
          divisions: ((max - min) / step).round(),
          onChanged: onChanged,
        ),
      ),
      ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 64),
        child: Text(
          readout,
          textAlign: TextAlign.end,
          style: const TextStyle(fontFeatures: [FontFeature.tabularFigures()]),
        ),
      ),
    ],
  );
}

/// A readout with minus and plus buttons, as an AppKit stepper.
class StepperRow extends StatelessWidget {
  const StepperRow({
    super.key,
    required this.readout,
    required this.onDecrement,
    required this.onIncrement,
  });

  final String readout;

  /// Null disables the button.
  final VoidCallback? onDecrement;
  final VoidCallback? onIncrement;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(child: Text(readout)),
      IconButton(
        tooltip: 'Less',
        onPressed: onDecrement,
        icon: const Icon(Icons.remove),
      ),
      IconButton(
        tooltip: 'More',
        onPressed: onIncrement,
        icon: const Icon(Icons.add),
      ),
    ],
  );
}

/// Small secondary text beneath a row.
class Caption extends StatelessWidget {
  const Caption(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        text,
        style: theme.textTheme.bodySmall?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}
