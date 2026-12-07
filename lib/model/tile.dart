/// The closed sets the bar and its settings are built from.
enum Tile {
  network('Network'),
  cpu('CPU'),
  gpu('GPU'),
  mem('Memory'),
  disk('Disk'),
  battery('Battery'),
  weather('Weather'),
  air('Air Quality'),
  focus('Focus'),
  calendar('Calendar'),
  claude('Claude'),
  typing('Typing');

  const Tile(this.label);

  final String label;

  /// Whether clicking the tile opens a detail row in place of the lyric line.
  bool get expandable => switch (this) {
    cpu || gpu || mem || network || calendar || disk || weather => true,
    battery || air || focus || claude || typing => false,
  };
}

enum SpectrumPosition {
  behind('Behind'),
  above('Above'),
  below('Below');

  const SpectrumPosition(this.label);

  final String label;
}

enum WeatherUnit {
  celsius('°C'),
  fahrenheit('°F');

  const WeatherUnit(this.label);

  final String label;
}
