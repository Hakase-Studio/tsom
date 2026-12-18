import 'package:intl/intl.dart';

import 'l10n/l10n.dart';

/// [pattern] in the app's language, or in English (en_US, which intl
/// always has) when intl has no dates loaded for it.
DateFormat _dates(String pattern) {
  try {
    return DateFormat(pattern, deviceL.localeName);
  } catch (_) {
    return DateFormat(pattern, 'en_US');
  }
}

/// December 2026.
String monthYear(DateTime t) => _dates(deviceL.formatMonthYear).format(t);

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
  return days > 0 ? deviceL.durationDaysClock('$days', '$a$b') : '$a$b';
}

/// [clockFull] to the second: 1d 06:42:09.
String clockSeconds(Duration d) {
  final (a, _) = clock(d);
  final days = d.isNegative ? 0 : d.inDays;
  return days > 0 ? deviceL.durationDaysClock('$days', a) : a;
}

/// To the minute: 42m, 18h 42m, 2d 15h 41m.
String exact(Duration d) {
  if (d.isNegative) d = Duration.zero;
  final l = deviceL;
  final m = '${d.inMinutes % 60}';
  if (d.inHours < 1) return l.durationMinutes(m);
  if (d.inDays < 1) return l.durationHoursMinutes('${d.inHours}', m);
  return l.durationDaysHoursMinutes('${d.inDays}', '${d.inHours % 24}', m);
}

/// 42m, 18h 42m, 3d 4h.
String short(Duration d) {
  if (d.isNegative) d = Duration.zero;
  final l = deviceL;
  if (d.inHours < 1) return l.durationMinutes('${d.inMinutes}');
  if (d.inHours < 48) {
    return l.durationHoursMinutes('${d.inHours}', '${d.inMinutes % 60}');
  }
  return l.durationDaysHours('${d.inDays}', '${d.inHours % 24}');
}

String time(DateTime t) => '${_two(t.hour)}:${_two(t.minute)}';

/// Fri 18 Dec.
String date(DateTime t) => _dates(deviceL.formatDate).format(t);

/// Fri 18 Dec, 21:59.
String dateTime(DateTime t) => deviceL.formatDateTime(date(t), time(t));

/// One letter for each day of the week, Monday first: M T W T F S S.
List<String> weekdayInitials() {
  final f = _dates('EEEEE');
  // 1 January 2024 was a Monday.
  return [for (var d = 1; d <= 7; d++) f.format(DateTime(2024, 1, d))];
}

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
  final l = deviceL;
  if (imperial) {
    final oz = g / 28.3495;
    if (oz < 16) return l.unitOz(oz.toStringAsFixed(1));
    return l.unitLb((oz / 16).toStringAsFixed(2));
  }
  if (g < 1000) return l.unitG('${g.round()}');
  return l.unitKg((g / 1000).toStringAsFixed(2));
}

/// Milligrams, shown as mg or g.
String mg(double v) => v < 1000
    ? deviceL.unitMg('${v.round()}')
    : deviceL.unitG((v / 1000).toStringAsFixed(1));

/// Weight in kg or lb, always to two places.
String kgLb(double g, bool imperial) => imperial
    ? deviceL.unitLb((g / 1000 / kgPerLb).toStringAsFixed(2))
    : deviceL.unitKg((g / 1000).toStringAsFixed(2));

const kgPerLb = 0.45359237;
const cmPerIn = 2.54;
