import 'package:flutter/widgets.dart';

/// Colours and type the bar shares, carried over from the SwiftUI sources.
abstract final class Palette {
  static const white = Color(0xFFFFFFFF);
  static const white90 = Color.from(alpha: 0.9, red: 1, green: 1, blue: 1);
  static const white80 = Color.from(alpha: 0.8, red: 1, green: 1, blue: 1);
  static const white70 = Color.from(alpha: 0.7, red: 1, green: 1, blue: 1);
  static const white60 = Color.from(alpha: 0.6, red: 1, green: 1, blue: 1);
  static const white55 = Color.from(alpha: 0.55, red: 1, green: 1, blue: 1);
  static const white40 = Color.from(alpha: 0.4, red: 1, green: 1, blue: 1);
  static const white18 = Color.from(alpha: 0.18, red: 1, green: 1, blue: 1);
  static const white10 = Color.from(alpha: 0.1, red: 1, green: 1, blue: 1);
  static const white08 = Color.from(alpha: 0.08, red: 1, green: 1, blue: 1);
  static const barFill = Color.from(alpha: 0.45, red: 0, green: 0, blue: 0);

  static const spotifyGreen = Color.from(
    alpha: 1,
    red: 0.11,
    green: 0.84,
    blue: 0.38,
  );
  static const cpu = Color.from(alpha: 1, red: 0.38, green: 0.78, blue: 1.0);
  static const gpu = Color.from(alpha: 1, red: 0.75, green: 0.55, blue: 1.0);
  static const mem = Color.from(alpha: 1, red: 1.0, green: 0.72, blue: 0.30);
  static const netDown = cpu;
  static const netUp = Color.from(alpha: 1, red: 1.0, green: 0.55, blue: 0.55);
  static const alertRed = Color.from(
    alpha: 1,
    red: 1.0,
    green: 0.35,
    blue: 0.35,
  );
  static const warnAmber = Color.from(
    alpha: 1,
    red: 1.0,
    green: 0.78,
    blue: 0.30,
  );
  static const healthyGreen = Color.from(
    alpha: 1,
    red: 0.38,
    green: 0.86,
    blue: 0.46,
  );
  static const batteryGreen = Color.from(
    alpha: 1,
    red: 0.55,
    green: 0.95,
    blue: 0.65,
  );
  static const restGreen = Color.from(
    alpha: 1,
    red: 0.38,
    green: 0.85,
    blue: 0.55,
  );
  static const focusRed = Color.from(
    alpha: 1,
    red: 1.0,
    green: 0.32,
    blue: 0.38,
  );
  static const imminentRed = Color.from(
    alpha: 1,
    red: 0.96,
    green: 0.40,
    blue: 0.28,
  );
  static const soonYellow = Color.from(
    alpha: 1,
    red: 0.98,
    green: 0.85,
    blue: 0.20,
  );
  static const laterBlue = Color.from(
    alpha: 1,
    red: 0.55,
    green: 0.68,
    blue: 0.85,
  );
  static const claudeSand = Color.from(
    alpha: 1,
    red: 0.95,
    green: 0.78,
    blue: 0.55,
  );
  static const typingPace = Color.from(
    alpha: 1,
    red: 0.38,
    green: 0.82,
    blue: 0.44,
  );
  static const typingRecord = Color.from(
    alpha: 1,
    red: 0.94,
    green: 0.70,
    blue: 0.29,
  );
  static const callChip = Color.from(
    alpha: 0.9,
    red: 0.93,
    green: 0.25,
    blue: 0.32,
  );
  static const joinChip = Color.from(
    alpha: 0.95,
    red: 0.29,
    green: 0.55,
    blue: 0.95,
  );
  static const eventChip = Color.from(
    alpha: 0.9,
    red: 0.95,
    green: 0.60,
    blue: 0.20,
  );
}

/// The font that stands in for SF Rounded on Windows.
const barFontFamily = 'Segoe UI';

/// SF line spacing sits near 1.2 of the size; Segoe UI's own is wider.
const _lineHeight = 1.2;

/// A bar text style: [size] in logical px, [weight] as SwiftUI names it.
TextStyle barText(
  double size, {
  FontWeight weight = FontWeight.w500,
  Color color = Palette.white,
}) => TextStyle(
  fontFamily: barFontFamily,
  fontSize: size,
  fontWeight: weight,
  color: color,
  height: _lineHeight,
  leadingDistribution: TextLeadingDistribution.even,
  decoration: TextDecoration.none,
);

/// SwiftUI's `.medium`, `.semibold` and `.bold`.
abstract final class Weights {
  static const medium = FontWeight.w500;
  static const semibold = FontWeight.w600;
  static const bold = FontWeight.w700;
  static const regular = FontWeight.w400;
}
