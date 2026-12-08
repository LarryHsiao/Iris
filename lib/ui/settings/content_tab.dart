import 'package:flutter/material.dart';

import '../../model/settings.dart';
import '../../model/tile.dart';
import 'claude_hook_panel.dart';
import 'settings_controls.dart';

/// Applies a change to the draft and redraws.
typedef DraftEdit = void Function(VoidCallback change);

/// What the bar shows besides the tiles.
class ContentTab extends StatelessWidget {
  const ContentTab({
    super.key,
    required this.draft,
    required this.edit,
    required this.onInstallClaudeHooks,
  });

  final Settings draft;
  final DraftEdit edit;
  final Future<String> Function(String root) onInstallClaudeHooks;

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(16),
    children: [
      _left(),
      SettingsSection(
        title: 'Call',
        children: [
          SwitchRow(
            label: 'Show on-call label',
            value: draft.showCall,
            onChanged: (v) => edit(() => draft.showCall = v),
          ),
        ],
      ),
      _claude(),
      _weather(),
      _calendar(),
      _typing(),
      _audio(),
    ],
  );

  Widget _tileSwitch(Tile tile, String label) => SwitchRow(
    label: label,
    value: draft.isVisible(tile),
    onChanged: (v) => edit(() => draft.setVisible(tile, v)),
  );

  Widget _left() => SettingsSection(
    title: 'Left',
    children: [
      SwitchRow(
        label: 'Lyrics',
        value: draft.showLyrics,
        onChanged: (v) => edit(() => draft.showLyrics = v),
      ),
      SwitchRow(
        label: 'Album artwork',
        value: draft.showArtwork,
        onChanged: (v) => edit(() => draft.showArtwork = v),
      ),
      SwitchRow(
        label: 'Progress bar',
        value: draft.showProgress,
        onChanged: (v) => edit(() => draft.showProgress = v),
      ),
    ],
  );

  Widget _claude() => SettingsSection(
    title: 'Claude',
    children: [
      _tileSwitch(Tile.claude, 'Show Claude-thinking tile'),
      if (draft.isVisible(Tile.claude))
        const Caption(
          'A sparkle tile lights while any Claude Code session is mid-turn. '
          'Requires the Iris hooks below.',
        ),
      ClaudeHookPanel(
        root: draft.claudeHooksRoot,
        onRootChanged: (v) => edit(() => draft.claudeHooksRoot = v),
        onInstall: onInstallClaudeHooks,
      ),
    ],
  );

  Widget _weather() => SettingsSection(
    title: 'Weather',
    children: [
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: SegmentedButton<WeatherUnit>(
          segments: [
            for (final unit in WeatherUnit.values)
              ButtonSegment(value: unit, label: Text(unit.label)),
          ],
          selected: {draft.weatherUnit},
          showSelectedIcon: false,
          onSelectionChanged: (s) => edit(() => draft.weatherUnit = s.first),
        ),
      ),
      const Caption(
        'When no track is playing, a brief weather line fills the lyric slot.',
      ),
    ],
  );

  Widget _calendar() => SettingsSection(
    title: 'Calendar',
    children: [
      _tileSwitch(Tile.calendar, 'Show upcoming calendar event'),
      if (draft.isVisible(Tile.calendar)) ...[
        SliderRow(
          label: 'Imminent banner at',
          value: draft.calendarImminentMinutes,
          min: 1,
          max: 30,
          step: 1,
          readout: '${draft.calendarImminentMinutes.round()} min',
          onChanged: (v) => edit(() => draft.calendarImminentMinutes = v),
        ),
        _IcsField(
          url: draft.calendarIcsUrl,
          onChanged: (v) => edit(() => draft.calendarIcsUrl = v.trim()),
        ),
        const Caption(
          'Paste a calendar’s secret iCal (.ics) address, such as Outlook’s '
          'published calendar link or Google’s “Secret address in iCal '
          'format”. Iris shows the next event within the upcoming hour.',
        ),
      ],
    ],
  );

  Widget _typing() => SettingsSection(
    title: 'Typing',
    children: [
      _tileSwitch(Tile.typing, 'Show typing-speed tile'),
      Caption(
        onMacOS
            ? 'Counts keystrokes to show words per minute. Never records which '
                  'keys you press, and nothing leaves this Mac.'
            : 'Counts keystrokes to show words per minute. To do so on '
                  'Windows, Iris installs a keyboard hook, which sees every '
                  'key press; Iris only counts them, never records which keys '
                  'you press, and nothing leaves this PC. Some antivirus tools '
                  'may flag a keyboard hook.',
      ),
    ],
  );

  Widget _audio() => SettingsSection(
    title: 'Audio',
    children: [
      SwitchRow(
        label: 'Show spectrum visualizer',
        value: draft.showSpectrum,
        onChanged: (v) => edit(() => draft.showSpectrum = v),
      ),
      Row(
        children: [
          const Expanded(child: Text('Position')),
          DropdownButton<SpectrumPosition>(
            value: draft.spectrumPosition,
            onChanged: draft.showSpectrum
                ? (p) => edit(() => draft.spectrumPosition = p!)
                : null,
            items: [
              for (final p in SpectrumPosition.values)
                DropdownMenuItem(value: p, child: Text(p.label)),
            ],
          ),
        ],
      ),
      Caption(
        onMacOS
            ? 'Draws what your speakers are playing. Requires Screen Recording '
                  'permission; it starts on the launch after you allow it.'
            : 'Draws what your speakers are playing. No permission is needed.',
      ),
    ],
  );
}

/// The calendar feed address; keeps its own controller so typing is not reset
/// by redraws.
class _IcsField extends StatefulWidget {
  const _IcsField({required this.url, required this.onChanged});

  final String url;
  final ValueChanged<String> onChanged;

  @override
  State<_IcsField> createState() => _IcsFieldState();
}

class _IcsFieldState extends State<_IcsField> {
  late final _controller = TextEditingController(text: widget.url);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: TextField(
      controller: _controller,
      onChanged: widget.onChanged,
      decoration: const InputDecoration(
        labelText: 'Calendar ICS URL',
        hintText: 'https://…/calendar.ics',
        isDense: true,
        border: OutlineInputBorder(),
      ),
    ),
  );
}
