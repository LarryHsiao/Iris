import 'dart:io';

import '../model/samples.dart';

/// Words in a power assertion's name that mean a call is under way.
const _callWords = [
  'call',
  'meeting',
  'conference',
  'huddle',
  'facetime',
  'video-conference',
];

/// Part of a process name, and the label shown for it. The first match wins.
const _callApps = [
  ('microsoft teams', 'Teams'),
  ('msteams', 'Teams'),
  ('teams', 'Teams'),
  ('zoom', 'Zoom'),
  ('slack', 'Slack'),
  ('discord', 'Discord'),
  ('webex', 'Webex'),
  ('facetime', 'FaceTime'),
  ('skype', 'Skype'),
  ('line', 'LINE'),
  ('meet', 'Google Meet'),
];

const _audioDaemon = 'coreaudiod';
const _microphoneMark = 'input.context';

final _assertion = RegExp(
  r'pid \d+\(([^)]+)\):\s+\[[^\]]+\]\s+[\d:]+\s+\w+ named: "([^"]*)"',
);
final _createdFor = RegExp(r'Created for PID: (\d+)');

/// The call that `pmset -g assertions` output shows, if any: an assertion
/// named for a call, or the microphone held on behalf of another process.
/// [nameOf] gives a process's name, or null when it is gone.
CallState callFromAssertions(String output, String? Function(int pid) nameOf) {
  final lines = output.split('\n');
  for (var index = 0; index < lines.length; index++) {
    final match = _assertion.firstMatch(lines[index]);
    if (match == null) continue;
    final process = match.group(1)!;
    final name = match.group(2)!;
    if (_callWords.any(name.toLowerCase().contains)) return _call(process);
    if (process != _audioDaemon || !name.contains(_microphoneMark)) continue;
    final owner = _owner(lines, index + 1, nameOf);
    if (owner != null) return _call(owner);
  }
  return CallState.idle;
}

/// The process on the first "Created for PID" line from [start], looking no
/// further than the next assertion.
String? _owner(List<String> lines, int start, String? Function(int) nameOf) {
  for (final line in lines.skip(start)) {
    if (_assertion.hasMatch(line)) return null;
    final pid = _createdFor.firstMatch(line)?.group(1);
    if (pid != null) return nameOf(int.parse(pid));
  }
  return null;
}

CallState _call(String process) {
  final lower = process.toLowerCase();
  final label = _callApps
      .where((app) => lower.contains(app.$1))
      .map((app) => app.$2)
      .firstOrNull;
  return CallState(
    inCall: true,
    appName: label ?? process,
    processName: process,
  );
}

/// The call under way on this Mac. Runs two short system tools, so callers
/// keep it off the UI isolate.
CallState sampleCall() {
  final output = _run('/usr/bin/pmset', const ['-g', 'assertions']);
  if (output == null) return CallState.idle;
  return callFromAssertions(output, _processName);
}

String? _processName(int pid) {
  final path = _run('/bin/ps', ['-p', '$pid', '-o', 'comm='])?.trim();
  if (path == null || path.isEmpty) return null;
  return path.split('/').last;
}

String? _run(String tool, List<String> arguments) {
  try {
    final result = Process.runSync(tool, arguments);
    return result.exitCode == 0 ? '${result.stdout}' : null;
  } on ProcessException {
    return null;
  }
}
