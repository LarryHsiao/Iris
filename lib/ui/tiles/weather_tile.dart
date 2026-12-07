import 'package:flutter/widgets.dart';

import '../../logic/weather.dart';
import '../../model/samples.dart';
import '../../model/tile.dart';
import '../palette.dart';
import '../weather_icon.dart';

/// Condition icon over the temperature; a dim cloud and a dash while offline.
class WeatherTile extends StatelessWidget {
  const WeatherTile({
    super.key,
    required this.sample,
    required this.unit,
    this.compact = false,
  });

  static const _iconSize = 17.0;
  static const _iconBox = 22.0;

  /// Icon and temperature fit the 30 px thin bar, which the window clips to.
  static const _compactIconBox = 18.0;
  static const _textSize = 9.0;

  final WeatherSample? sample;
  final WeatherUnit unit;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final sample = this.sample;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox.square(
          dimension: compact ? _compactIconBox : _iconBox,
          child: Icon(
            sample == null ? offlineWeatherIcon : weatherIcon(sample.code),
            size: _iconSize,
            color: sample == null ? Palette.white40 : Palette.white,
          ),
        ),
        const SizedBox(height: 1),
        Text(
          sample == null ? '—' : temperatureText(sample.temperatureC, unit),
          maxLines: 1,
          softWrap: false,
          style: barText(_textSize, weight: Weights.semibold),
        ),
      ],
    );
  }
}
