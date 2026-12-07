/// The line-level grammar of iCalendar (RFC 5545 section 3).
library;

class IcsProperty {
  const IcsProperty(this.name, this.parameters, this.value);

  final String name;
  final Map<String, String> parameters;

  /// Raw value, escapes intact.
  final String value;

  String get text => value.replaceAllMapped(
    RegExp(r'\\(.)'),
    (match) => match[1]!.toLowerCase() == 'n' ? '\n' : match[1]!,
  );
}

/// The properties of one VEVENT, without those of components nested in it.
class IcsEvent {
  final List<IcsProperty> properties = [];

  IcsProperty? first(String name) => all(name).firstOrNull;

  Iterable<IcsProperty> all(String name) =>
      properties.where((property) => property.name == name);
}

List<IcsEvent> parseIcsEvents(String ics) {
  final unfolded = ics.replaceAll(RegExp(r'\r?\n[ \t]'), '');
  final events = <IcsEvent>[];
  final open = <String>[];
  for (final line in unfolded.split(RegExp(r'\r?\n'))) {
    final property = _property(line);
    if (property == null) continue;
    final value = property.value.trim().toUpperCase();
    if (property.name == 'BEGIN') {
      open.add(value);
      if (value == 'VEVENT') events.add(IcsEvent());
    } else if (property.name == 'END') {
      if (open.isNotEmpty) open.removeLast();
    } else if (open.isNotEmpty && open.last == 'VEVENT') {
      events.last.properties.add(property);
    }
  }
  return events;
}

IcsProperty? _property(String line) {
  final colon = _unquotedIndexes(line, ':').firstOrNull;
  if (colon == null) return null;
  final head = line.substring(0, colon);
  final cuts = [-1, ..._unquotedIndexes(head, ';'), head.length];
  final parts = [
    for (var i = 0; i + 1 < cuts.length; i++)
      head.substring(cuts[i] + 1, cuts[i + 1]),
  ];
  return IcsProperty(
    parts.first.toUpperCase(),
    _parameters(parts.skip(1)),
    line.substring(colon + 1),
  );
}

Map<String, String> _parameters(Iterable<String> parts) => {
  for (final part in parts)
    if (part.contains('='))
      part.substring(0, part.indexOf('=')).toUpperCase(): part
          .substring(part.indexOf('=') + 1)
          .replaceAll('"', ''),
};

/// Positions of [mark] that are not inside a quoted parameter value.
Iterable<int> _unquotedIndexes(String text, String mark) sync* {
  var quoted = false;
  for (var i = 0; i < text.length; i++) {
    if (text[i] == '"') quoted = !quoted;
    if (!quoted && text[i] == mark) yield i;
  }
}
