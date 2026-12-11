import 'package:flutter/material.dart' show Icons;
import 'package:flutter/widgets.dart';

/// The Material icon standing in for WeatherSymbol's SF Symbol, by WMO code.
IconData weatherIcon(int code) => switch (code) {
  0 => Icons.sunny,
  1 || 2 => Icons.filter_drama,
  3 => Icons.cloud,
  45 || 48 => Icons.foggy,
  51 || 53 || 55 || 56 || 57 => Icons.umbrella,
  61 || 63 || 65 || 66 || 67 || 80 || 81 || 82 => Icons.water_drop,
  71 || 73 || 75 || 77 || 85 || 86 => Icons.cloudy_snowing,
  95 || 96 || 99 => Icons.thunderstorm,
  _ => Icons.help_outline,
};

/// What the tile shows when no sample has arrived.
const offlineWeatherIcon = Icons.cloud;
