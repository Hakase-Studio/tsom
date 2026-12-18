import 'dart:math' as math;
import 'dart:ui';

/// Use the colour-blind safe palette (Okabe-Ito). Set from AppState.
bool colourBlind = false;

/// How the stage bar, bands and charts are drawn.
enum BarStyle {
  /// Colours blend smoothly; charts are lines.
  gradient,

  /// Square pixels with no gaps; colours pass from one stage to the next
  /// in an ordered dither pattern.
  dithered,

  /// Round dots, each in the exact colour of its stage.
  dots,

  /// Solid segments, one per stage, and plain line charts.
  plain,
}

/// Set from AppState.
BarStyle barStyle = BarStyle.gradient;

/// How the timer's digits are drawn.
enum TimerFont {
  /// The app's own type.
  standard,

  /// Seven-segment digits, like a digital clock.
  digital,

  /// A 5×7 grid of the same round dots as the Dots style.
  dots,
}

/// Set from AppState.
TimerFont timerFont = TimerFont.standard;

/// One stage of a water fast. Hours are typical onsets, not exact times.
class Stage {
  const Stage(
    this.name,
    this.startH,
    this.detail,
    this.standard,
    this.safe,
    this.benefit,
  );

  final String name;
  final double startH;
  final String detail;

  /// The good of being in this stage, shown while the stage is held down.
  final String benefit;
  final Color standard;
  final Color safe;

  Color get color => colourBlind ? safe : standard;
}

const stages = <Stage>[
  Stage(
    'Fed',
    0,
    'Your body is digesting your last meal. Insulin is high and sugar from '
        'food is the main fuel; the extra is stored as glycogen and fat.',
    Color(0xFFB08A52),
    Color(0xFFE69F00),
    'A good meal now carries you a long way. Protein and fibre in it mean '
        'steadier energy and less hunger in the hours ahead.',
  ),
  Stage(
    'Glucose mode',
    4,
    'Digestion is done and insulin falls. The liver releases stored '
        'glycogen to keep blood sugar steady.',
    Color(0xFFD08025),
    Color(0xFFF0E442),
    'Blood sugar and insulin settle. With insulin down, the body can start '
        'reaching for stored energy, and your gut gets a rest.',
  ),
  Stage(
    'Fat burning',
    12,
    'Liver glycogen runs low. Fat cells release fatty acids, which become '
        'the main fuel.',
    Color(0xFFD0563A),
    Color(0xFFD55E00),
    'You are running on your own fat stores now. Many people notice '
        'steadier energy and fewer cravings from here.',
  ),
  Stage(
    'Ketosis',
    18,
    'The liver turns fat into ketones, a fuel the brain can use in place of '
        'glucose. Hunger often eases.',
    Color(0xFFB8456C),
    Color(0xFFCC79A7),
    'Ketones are a clean, steady fuel for the brain. Many people report '
        'clearer focus and calmer hunger, and insulin sensitivity improves.',
  ),
  Stage(
    'Autophagy',
    24,
    'Cells step up autophagy, breaking down and recycling worn-out parts. '
        'Ketones keep rising.',
    Color(0xFF2F9A8C),
    Color(0xFF009E73),
    'Your cells are clearing out damaged parts and rebuilding. In studies, '
        'autophagy is linked with healthy ageing.',
  ),
  Stage(
    'Growth hormone',
    48,
    'Growth hormone rises several times over, helping to keep muscle while '
        'fat is burned. Insulin is at its lowest.',
    Color(0xFF3B7BD4),
    Color(0xFF56B4E9),
    'Growth hormone protects your muscle and supports repair, and markers '
        'of inflammation often fall during longer fasts.',
  ),
  Stage(
    'Immune renewal',
    72,
    'Studies suggest old immune cells are broken down and stem cells begin '
        'to replace them. Supervision is advised from here.',
    Color(0xFF5560CF),
    Color(0xFF0072B2),
    'In studies of longer fasts, the immune system is refreshed: old white '
        'blood cells are cleared and new ones made once you eat again.',
  ),
  Stage(
    'Fat adapted',
    120,
    'The brain now runs mostly on ketones and protein breakdown slows to '
        'spare muscle. Fast this long only under medical care.',
    Color(0xFF8E4FAE),
    Color(0xFF8C8C8C),
    'Your body now runs smoothly on fat and ketones while sparing protein, '
        'a stage few people ever reach.',
  ),
];

/// The colour of the stage [hours] falls in, with no blending: dots take
/// this, so each one matches the stage it sits in.
Color stageColorAt(double hours) => stages[stageAt(hours)].color;

int stageAt(double hours) {
  var i = 0;
  for (var s = 0; s < stages.length; s++) {
    if (hours >= stages[s].startH) i = s;
  }
  return i;
}

double stageEnd(int i) =>
    i + 1 < stages.length ? stages[i + 1].startH : double.infinity;

/// End of a stage on the timer's bar. The last stage has no end, so its
/// segment fills over a nominal 40% more time.
double trackEnd(int i) =>
    i + 1 < stages.length ? stages[i + 1].startH : stages[i].startH * 1.4;

/// 12–18h, or 120h+ for the last stage.
String stageRange(int i) => i + 1 < stages.length
    ? '${stages[i].startH.round()}–${stages[i + 1].startH.round()}h'
    : '${stages[i].startH.round()}h+';

/// Hours spent in each stage for a fast that has lasted [hours].
List<double> hoursPerStage(double hours) => [
  for (var i = 0; i < stages.length; i++)
    math.max(0.0, math.min(hours, stageEnd(i)) - stages[i].startH),
];

/// Hours the timer's bar covers: to the end of the last stage's share.
double get trackHours => trackEnd(stages.length - 1);

/// Share of the shorter neighbouring stage, on each side of a boundary,
/// over which two stage colours blend on the bar.
const blendZone = 0.25;

double _len(int i) => trackEnd(i) - stages[i].startH;

/// The two stage colours [hours] into a fast sits between, and how far it
/// is from the first to the second (0 to 1). [zone] is the share of the
/// shorter neighbouring stage, each side of a boundary, that the blend
/// covers.
(Color, Color, double) trackBlend(double hours, {double zone = blendZone}) {
  final n = stages.length;
  final h = hours.clamp(0.0, trackHours);
  final i = stageAt(h);
  final start = stages[i].startH, end = trackEnd(i);
  if (i > 0) {
    final half = zone * math.min(_len(i - 1), _len(i));
    if (h < start + half) {
      return (
        stages[i - 1].color,
        stages[i].color,
        (h - (start - half)) / (2 * half),
      );
    }
  }
  if (i < n - 1) {
    final half = zone * math.min(_len(i), _len(i + 1));
    if (h > end - half) {
      return (
        stages[i].color,
        stages[i + 1].color,
        (h - (end - half)) / (2 * half),
      );
    }
  }
  return (stages[i].color, stages[i].color, 0);
}

/// The bar's colour [hours] into a fast, blending across stage boundaries.
Color trackColor(double hours) {
  final (a, b, t) = trackBlend(hours);
  return t <= 0 ? a : _mix(a, b, t);
}

/// 4 x 4 ordered (Bayer) dither thresholds, 0 to 1.
const _bayer = [
  [0, 8, 2, 10],
  [12, 4, 14, 6],
  [3, 11, 1, 9],
  [15, 7, 13, 5],
];

/// The colour of the pixel in column [x], row [y], [hours] into a fast,
/// for the dithered style. Each stage is solid at its middle and dithers
/// into its neighbours across the half on either side, so the bar passes
/// from one colour to the next with no in-between shades.
Color ditherColor(double hours, int x, int y) {
  final (a, b, t) = trackBlend(hours, zone: 0.5);
  return t > (_bayer[y % 4][x % 4] + 0.5) / 16 ? b : a;
}

/// The Daniel fast's colour: leaf green, or Okabe-Ito bluish green.
Color get danielColor =>
    colourBlind ? const Color(0xFF009E73) : const Color(0xFF5E9F3A);

/// The pale end of the Daniel fast's bar.
Color get danielLight => _mix(danielColor, const Color(0xFFF2F0D8), 0.55);

/// The Daniel fast's colour [t] (0 to 1) of the way along its bar.
Color danielAt(double t) => _mix(danielLight, danielColor, t.clamp(0.0, 1.0));

/// The Daniel fast's colour dithered, [t] of the way from pale to deep.
Color danielDither(double t, int x, int y) =>
    t > (_bayer[y % 4][x % 4] + 0.5) / 16 ? danielColor : danielLight;

/// Mixes in OKLab, a perceptual colour space: blends stay bright and never
/// pass through a hue that is not in either colour.
Color _mix(Color a, Color b, double t) {
  final x = _toLab(a), y = _toLab(b);
  return _fromLab([for (var i = 0; i < 3; i++) x[i] + (y[i] - x[i]) * t]);
}

double _toLinear(double c) =>
    c <= 0.04045 ? c / 12.92 : math.pow((c + 0.055) / 1.055, 2.4).toDouble();

double _toSrgb(double c) {
  c = c.clamp(0.0, 1.0);
  return c <= 0.0031308 ? 12.92 * c : 1.055 * math.pow(c, 1 / 2.4) - 0.055;
}

double _cbrt(double v) =>
    v < 0 ? -math.pow(-v, 1 / 3).toDouble() : math.pow(v, 1 / 3).toDouble();

List<double> _toLab(Color c) {
  final r = _toLinear(c.r), g = _toLinear(c.g), b = _toLinear(c.b);
  final l = _cbrt(0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b);
  final m = _cbrt(0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b);
  final s = _cbrt(0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b);
  return [
    0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s,
    1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s,
    0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s,
  ];
}

Color _fromLab(List<double> lab) {
  final l = math.pow(lab[0] + 0.3963377774 * lab[1] + 0.2158037573 * lab[2], 3);
  final m = math.pow(lab[0] - 0.1055613458 * lab[1] - 0.0638541728 * lab[2], 3);
  final s = math.pow(lab[0] - 0.0894841775 * lab[1] - 1.2914855480 * lab[2], 3);
  return Color.from(
    alpha: 1,
    red: _toSrgb(4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s),
    green: _toSrgb(-1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s),
    blue: _toSrgb(-0.0041960863 * l - 0.7034186147 * m + 1.7076147010 * s),
  );
}

/// Hours the bar spans. With [beyond] off and a goal set, it ends with the
/// stage the goal falls in, or the one now if the goal has passed.
double barEnd(double hours, double? goal, {required bool beyond}) {
  if (beyond || goal == null) return trackHours;
  return trackEnd(stageAt(math.max(0.0, math.max(goal, hours) - 1e-6)));
}

/// Colours and stops for a bar spanning [end] hours, sampled from
/// [trackColor] so the strip and the marker always agree.
(List<Color>, List<double>) trackGradient([double? end]) {
  const samples = 240;
  final e = end ?? trackHours;
  return (
    [for (var k = 0; k <= samples; k++) trackColor(e * k / samples)],
    [for (var k = 0; k <= samples; k++) k / samples],
  );
}
