import 'package:flutter/material.dart';

import 'settings_controls.dart';

/// Where the Claude hooks live and a button that installs them.
class ClaudeHookPanel extends StatefulWidget {
  const ClaudeHookPanel({
    super.key,
    required this.root,
    required this.onRootChanged,
    required this.onInstall,
  });

  final String root;
  final ValueChanged<String> onRootChanged;

  /// Installs the hooks under the given root and answers with a status line.
  final Future<String> Function(String root) onInstall;

  @override
  State<ClaudeHookPanel> createState() => _ClaudeHookPanelState();
}

class _ClaudeHookPanelState extends State<ClaudeHookPanel> {
  late final _controller = TextEditingController(text: widget.root);
  bool _busy = false;
  String? _status;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _install() async {
    setState(() => _busy = true);
    String status;
    try {
      status = await widget.onInstall(_controller.text);
    } catch (error) {
      status = 'Install failed: $error';
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _status = status;
    });
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: TextField(
          controller: _controller,
          onChanged: widget.onRootChanged,
          decoration: const InputDecoration(
            labelText: 'Claude config root',
            hintText: '~/.claude',
            isDense: true,
            border: OutlineInputBorder(),
          ),
        ),
      ),
      const Caption(
        'Iris watches ~/.claude/iris-status/. Installing puts two hook scripts '
        'in <root>/hooks/ and registers them in <root>/settings.json. Existing '
        'hooks are kept, a backup of settings.json is written first, and it is '
        'safe to run again.',
      ),
      Row(
        children: [
          FilledButton.tonal(
            onPressed: _busy ? null : _install,
            child: _busy
                ? const SizedBox.square(
                    dimension: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Install hooks'),
          ),
          const SizedBox(width: 12),
          if (_status case final status?)
            Expanded(
              child: Tooltip(
                message: status,
                child: Text(
                  status,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
        ],
      ),
      const SizedBox(height: 8),
    ],
  );
}
