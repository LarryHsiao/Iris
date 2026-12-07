/// Text the bar derives from numbers and times, after the Swift formatters.
library;

const _kibi = 1024.0;
const _decimalUnits = [
  (divisor: 1e12, suffix: 'TB'),
  (divisor: 1e9, suffix: 'GB'),
  (divisor: 1e6, suffix: 'MB'),
];
const _carryOver = 1000;
const _mbWithDecimal = 10;
const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _months = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

/// "0K", "176K", "1.2M", "34M", as NetworkMonitor.format.
String networkRate(double bytesPerSec) {
  final kb = bytesPerSec / _kibi;
  if (kb < 1) return '0K';
  if (kb < _kibi) return '${kb.toStringAsFixed(0)}K';
  final mb = kb / _kibi;
  if (mb < _mbWithDecimal) return '${mb.toStringAsFixed(1)}M';
  return '${mb.toStringAsFixed(0)}M';
}

/// "620 GB", "1 TB", as DiskDotsGauge.freeSpaceLabel.
String freeSpace(int bytes) {
  for (var i = 0; i < _decimalUnits.length; i++) {
    final unit = _decimalUnits[i];
    if (bytes < unit.divisor) continue;
    final rounded = (bytes / unit.divisor).round();
    if (rounded >= _carryOver && i > 0) {
      final larger = _decimalUnits[i - 1];
      return '${(bytes / larger.divisor).round()} ${larger.suffix}';
    }
    return '$rounded ${unit.suffix}';
  }
  return '$bytes B';
}

/// "09:05".
String clockTime(DateTime time) => '${_two(time.hour)}:${_two(time.minute)}';

/// "Mon Dec 7".
String shortDate(DateTime time) =>
    '${_weekdays[time.weekday - 1]} ${_months[time.month - 1]} ${time.day}';

/// Whole minutes from [from] to [to], truncated toward zero like Swift's Int().
int wholeMinutes(DateTime from, DateTime to) => to.difference(from).inMinutes;

String _two(int value) => value.toString().padLeft(2, '0');
