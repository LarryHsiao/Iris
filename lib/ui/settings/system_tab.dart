import 'package:flutter/material.dart';

import '../../model/settings.dart';
import 'content_tab.dart' show DraftEdit;
import 'settings_controls.dart';

/// Sampling, window and system integration.
class SystemTab extends StatelessWidget {
  const SystemTab({
    super.key,
    required this.draft,
    required this.edit,
    required this.onResetPosition,
  });

  final Settings draft;
  final DraftEdit edit;
  final VoidCallback onResetPosition;

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(16),
    children: [
      SettingsSection(
        title: 'Sampling',
        children: [
          SliderRow(
            label: '',
            value: draft.samplingInterval,
            min: 1,
            max: 10,
            step: 0.5,
            readout: '${draft.samplingInterval.toStringAsFixed(1)}s',
            onChanged: (v) => edit(() => draft.samplingInterval = v),
          ),
        ],
      ),
      _overlay(),
      _system(),
    ],
  );

  Widget _overlay() => SettingsSection(
    title: 'Overlay',
    children: [
      SliderRow(
        label: 'Width',
        value: draft.overlayWidth,
        min: Settings.minWidth,
        max: Settings.maxWidth,
        step: 10,
        readout: draft.overlayWidth.toStringAsFixed(0),
        onChanged: (v) => edit(() => draft.overlayWidth = v),
      ),
      Row(
        children: [
          const Expanded(child: Text('Position')),
          TextButton(
            onPressed: onResetPosition,
            child: const Text('Reset to Default'),
          ),
        ],
      ),
      SwitchRow(
        label: 'Thin mode',
        value: draft.thinMode,
        onChanged: (v) => edit(() => draft.thinMode = v),
      ),
      const Caption(
        'Halves the bar, hides gauge labels, and truncates lyrics to a single '
        'line.',
      ),
    ],
  );

  Widget _system() => SettingsSection(
    title: 'System',
    children: [
      SwitchRow(
        label: onMacOS ? 'Launch at login' : 'Launch when Windows starts',
        value: draft.launchAtLogin,
        onChanged: (v) => edit(() => draft.launchAtLogin = v),
      ),
      SwitchRow(
        label: 'Auto-hide when a fullscreen app is in front',
        value: draft.autoHideOnFullscreen,
        onChanged: (v) => edit(() => draft.autoHideOnFullscreen = v),
      ),
      SwitchRow(
        label: 'Show Wi-Fi name and public IP in expanded network',
        value: draft.showWiFiInfo,
        onChanged: (v) => edit(() => draft.showWiFiInfo = v),
      ),
      if (draft.showWiFiInfo)
        Caption(
          onMacOS
              ? 'The Wi-Fi name requires Location permission. Public IP is '
                    'fetched from api.ipify.org.'
              : 'Recent Windows versions may need Location access to read the '
                    'Wi-Fi name. Public IP is fetched from api.ipify.org.',
        ),
    ],
  );
}
