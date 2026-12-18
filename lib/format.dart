const _days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const months = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

String _two(int n) => n.toString().padLeft(2, '0');

/// Time within the current day and milliseconds: 04:04:12 and .384.
/// Whole days are shown apart, as in [clockFull].
(String, String) clock(Duration d) {
  if (d.isNegative) d = Duration.zero;
  final h = d.inHours % 24;
  final m = d.inMinutes % 60;
  final s = d.inSeconds % 60;
  final ms = d.inMilliseconds % 1000;
  return (
    '${_two(h)}:${_two(m)}:${_two(s)}',
    '.${ms.toString().padLeft(3, '0')}',
  );
}

/// The whole fast in hours, minutes and seconds, then milliseconds:
/// 48:29:35 and .615. The timer's big clock.
(String, String) clockHours(Duration d) {
  if (d.isNegative) d = Duration.zero;
  final (within, ms) = clock(d);
  return ('${_two(d.inHours)}${within.substring(2)}', ms);
}

/// 04:00:00.000, or 2d 04:04:12.007 past a day.
String clockFull(Duration d) {
  final (a, b) = clock(d);
  final days = d.isNegative ? 0 : d.inDays;
  return days > 0 ? '${days}d $a$b' : '$a$b';
}

/// [clockFull] to the second: 1d 06:42:09.
String clockSeconds(Duration d) {
  final (a, _) = clock(d);
  final days = d.isNegative ? 0 : d.inDays;
  return days > 0 ? '${days}d $a' : a;
}

/// To the minute: 42m, 18h 42m, 2d 15h 41m.
String exact(Duration d) {
  if (d.isNegative) d = Duration.zero;
  final m = '${d.inMinutes % 60}m';
  if (d.inHours < 1) return m;
  if (d.inDays < 1) return '${d.inHours}h $m';
  return '${d.inDays}d ${d.inHours % 24}h $m';
}

/// 42m, 18h 42m, 3d 4h.
String short(Duration d) {
  if (d.isNegative) d = Duration.zero;
  if (d.inHours < 1) return '${d.inMinutes}m';
  if (d.inHours < 48) return '${d.inHours}h ${d.inMinutes % 60}m';
  return '${d.inDays}d ${d.inHours % 24}h';
}

String time(DateTime t) => '${_two(t.hour)}:${_two(t.minute)}';

String date(DateTime t) =>
    '${_days[t.weekday - 1]} ${t.day} ${months[t.month - 1].substring(0, 3)}';

String dateTime(DateTime t) => '${date(t)}, ${time(t)}';

String thousands(num n) {
  final s = n.round().toString();
  final b = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write(',');
    b.write(s[i]);
  }
  return b.toString();
}

/// Mass in grams, shown in the chosen system.
String mass(double g, bool imperial) {
  if (imperial) {
    final oz = g / 28.3495;
    if (oz < 16) return '${oz.toStringAsFixed(1)} oz';
    return '${(oz / 16).toStringAsFixed(2)} lb';
  }
  if (g < 1000) return '${g.round()} g';
  return '${(g / 1000).toStringAsFixed(2)} kg';
}

/// Milligrams, shown as mg or g.
String mg(double v) =>
    v < 1000 ? '${v.round()} mg' : '${(v / 1000).toStringAsFixed(1)} g';

/// Weight in kg or lb, always to two places.
String kgLb(double g, bool imperial) => imperial
    ? '${(g / 1000 / kgPerLb).toStringAsFixed(2)} lb'
    : '${(g / 1000).toStringAsFixed(2)} kg';

const kgPerLb = 0.45359237;
const cmPerIn = 2.54;
