import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

/// Light to heavy: each character cell takes the one that matches its
/// brightness.
const _ramp = ' .:-=+*#%@';

/// One character cell, in logical pixels.
const _cw = 7.0;
const _ch = 11.5;

/// Laid-out characters, one per glyph and colour, reused every frame.
class Glyphs {
  Glyphs([this.height = _ch]);

  /// Cell height the characters are sized for.
  final double height;
  final _cache = <int, TextPainter>{};

  TextPainter get(String char, Color color) {
    final key = Object.hash(char, color.toARGB32());
    return _cache.putIfAbsent(
      key,
      () => TextPainter(
        text: TextSpan(
          text: char,
          style: TextStyle(
            fontFamily: 'monospace',
            fontSize: height * 0.85,
            height: 1,
            fontWeight: FontWeight.w600,
            color: color,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout(),
    );
  }

  void dispose() {
    for (final p in _cache.values) {
      p.dispose();
    }
  }
}

/// Seconds since it started, ticking about 24 times a second, or still at
/// [rest] when the system asks for reduced motion.
mixin _Clock<T extends StatefulWidget>
    on State<T>, SingleTickerProviderStateMixin<T> {
  final time = ValueNotifier<double>(0);
  late final Ticker _ticker = createTicker((d) {
    final t = d.inMicroseconds / 1e6;
    if (t - time.value >= 1 / 24) time.value = t;
  });

  double get rest;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _ticker.stop();
      time.value = rest;
    } else if (!_ticker.isActive) {
      _ticker.start();
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    time.dispose();
    super.dispose();
  }
}

// Hourglass --------------------------------------------------------------------

/// Tsom's hourglass in 3D, drawn in characters, turning slowly behind the
/// screens. Its sand runs down; when it has run out the glass turns over.
class HourglassBackdrop extends StatefulWidget {
  const HourglassBackdrop({super.key});

  @override
  State<HourglassBackdrop> createState() => _HourglassState();
}

class _HourglassState extends State<HourglassBackdrop>
    with SingleTickerProviderStateMixin, _Clock {
  final _glyphs = Glyphs();

  @override
  double get rest => 8;

  @override
  void dispose() {
    _glyphs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _HourglassPainter(time, Theme.of(context).colorScheme, _glyphs),
    size: Size.infinite,
  );
}

/// Surface points: position, normal and what they belong to.
class _Cloud {
  final xs = <double>[], ys = <double>[], zs = <double>[];
  final nx = <double>[], ny = <double>[], nz = <double>[];
  final kinds = <int>[];

  void add(double x, double y, double z, double a, double b, double c, int k) {
    final l = math.sqrt(a * a + b * b + c * c);
    xs.add(x);
    ys.add(y);
    zs.add(z);
    nx.add(a / l);
    ny.add(b / l);
    nz.add(c / l);
    kinds.add(k);
  }
}

const _frame = 0, _glass = 1, _sand = 2;

/// The glass's radius at height [y], from the neck out to each bulb.
double _glassR(double y) {
  final u = (y.abs() / 0.86).clamp(0.0, 1.0);
  return 0.07 + 0.49 * math.sin(u * 0.75 * math.pi);
}

double _glassSlope(double y) {
  final u = (y.abs() / 0.86).clamp(0.0, 1.0);
  return 0.49 * 0.75 * math.pi * math.cos(u * 0.75 * math.pi) / 0.86 * y.sign;
}

/// The glass, the two caps and three posts: the parts that never change.
final _Cloud _still = () {
  final c = _Cloud();
  // Glass bulbs.
  for (var i = 0; i <= 140; i++) {
    final y = -0.86 + 1.72 * i / 140;
    final r = _glassR(y), s = _glassSlope(y);
    for (var j = 0; j < 120; j++) {
      final a = 2 * math.pi * j / 120;
      final cx = math.cos(a), sz = math.sin(a);
      c.add(r * cx, y, r * sz, cx, -s, sz, _glass);
    }
  }
  // Caps: a thick disc at each end.
  for (final mid in [0.93, -0.93]) {
    for (final face in [mid + 0.06, mid - 0.06]) {
      final up = face > mid ? 1.0 : -1.0;
      for (var i = 0; i <= 24; i++) {
        final r = 0.66 * i / 24;
        final n = math.max(8, (r / 0.66 * 130).round());
        for (var j = 0; j < n; j++) {
          final a = 2 * math.pi * j / n;
          c.add(r * math.cos(a), face, r * math.sin(a), 0, up, 0, _frame);
        }
      }
    }
    for (var i = 0; i <= 8; i++) {
      final y = mid - 0.06 + 0.12 * i / 8;
      for (var j = 0; j < 130; j++) {
        final a = 2 * math.pi * j / 130;
        final cx = math.cos(a), sz = math.sin(a);
        c.add(0.66 * cx, y, 0.66 * sz, cx, 0, sz, _frame);
      }
    }
  }
  // Three posts between the caps.
  for (var k = 0; k < 3; k++) {
    final a = math.pi / 2 + k * 2 * math.pi / 3;
    final px = 0.6 * math.cos(a), pz = 0.6 * math.sin(a);
    for (var i = 0; i <= 90; i++) {
      final y = -0.87 + 1.74 * i / 90;
      for (var j = 0; j < 14; j++) {
        final b = 2 * math.pi * j / 14;
        final cx = math.cos(b), sz = math.sin(b);
        c.add(px + 0.035 * cx, y, pz + 0.035 * sz, cx, 0, sz, _frame);
      }
    }
  }
  return c;
}();

/// The sand with [top] of it (0 to 1) still in the upper bulb: a level bed
/// above, a pile below and a thin stream between them.
_Cloud _sandAt(double top) {
  final c = _Cloud();
  void side(double from, double to) {
    for (var y = from; y <= to; y += 0.02) {
      final r = _glassR(y) - 0.02, s = _glassSlope(y);
      for (var j = 0; j < 70; j++) {
        final a = 2 * math.pi * j / 70;
        final cx = math.cos(a), sz = math.sin(a);
        c.add(r * cx, y, r * sz, cx, -s, sz, _sand);
      }
    }
  }

  // Upper bed, from the neck up to a flat top.
  if (top > 0.01) {
    final level = 0.03 + 0.62 * top;
    side(0.03, level);
    final rr = _glassR(level) - 0.02;
    for (var i = 0; i <= 14; i++) {
      final r = rr * i / 14;
      final n = math.max(6, (r * 110).round());
      for (var j = 0; j < n; j++) {
        final a = 2 * math.pi * j / n;
        c.add(r * math.cos(a), level, r * math.sin(a), 0, 1, 0, _sand);
      }
    }
  }
  // Lower pile: straight sides, then a cone.
  final h = 0.62 * (1 - top);
  final base = -0.85, rim = base + 0.6 * h, apex = base + h;
  if (h > 0.01) {
    side(base, rim);
    final rr = _glassR(rim) - 0.02;
    final k = (apex - rim) / rr;
    for (var i = 0; i <= 14; i++) {
      final r = rr * i / 14;
      final y = apex - k * r;
      final n = math.max(6, (r * 110).round());
      for (var j = 0; j < n; j++) {
        final a = 2 * math.pi * j / n;
        final cx = math.cos(a), sz = math.sin(a);
        c.add(r * cx, y, r * sz, cx * k, 1, sz * k, _sand);
      }
    }
  }
  // The stream through the neck while any sand is above.
  if (top > 0.01) {
    for (var y = apex; y <= 0.04; y += 0.02) {
      for (var j = 0; j < 6; j++) {
        final a = 2 * math.pi * j / 6;
        final cx = math.cos(a), sz = math.sin(a);
        c.add(0.012 * cx, y, 0.012 * sz, cx, 0, sz, _sand);
      }
    }
  }
  return c;
}

class _HourglassPainter extends CustomPainter {
  _HourglassPainter(this.time, this.cs, this.glyphs) : super(repaint: time);

  final ValueNotifier<double> time;
  final ColorScheme cs;
  final Glyphs glyphs;

  /// 32 seconds of running sand, then 4 to turn the glass over.
  static const _run = 32.0, _flip = 4.0;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = cs.surface);
    final t = time.value;
    final p = t % (_run + _flip);
    final top = p < _run ? 1 - p / _run : 0.0;
    final flip = p < _run
        ? 0.0
        : math.pi * Curves.easeInOut.transform((p - _run) / _flip);
    final spin = t * 2 * math.pi / 14;
    const tilt = 0.32;

    final cols = (size.width / _cw).floor(), rows = (size.height / _ch).floor();
    if (cols <= 0 || rows <= 0) return;
    final n = cols * rows;
    final depth = Float32List(n)..fillRange(0, n, -1e9);
    final light = Float32List(n);
    final kind = Int8List(n)..fillRange(0, n, -1);
    final glass = Float32List(n);

    final unit = math.min(size.width * 0.36, size.height * 0.27);
    final cx = size.width / 2, cy = size.height / 2;
    final cf = math.cos(flip), sf = math.sin(flip);
    final cs1 = math.cos(spin), ss1 = math.sin(spin);
    const ct = 0.9492354, st = 0.3145666; // cos and sin of the tilt
    assert((math.cos(tilt) - ct).abs() < 1e-6);
    // The light: above, left and in front.
    const lx = -0.48, ly = 0.66, lz = 0.58;

    void draw(_Cloud c) {
      for (var i = 0; i < c.xs.length; i++) {
        // Turn over (z axis), spin (y axis), then lean towards the viewer.
        var x = c.xs[i] * cf - c.ys[i] * sf;
        var y = c.xs[i] * sf + c.ys[i] * cf;
        var z = c.zs[i];
        var a = c.nx[i] * cf - c.ny[i] * sf;
        var b = c.nx[i] * sf + c.ny[i] * cf;
        var d = c.nz[i];
        final x2 = x * cs1 + z * ss1, z2 = -x * ss1 + z * cs1;
        x = x2;
        z = z2;
        final a2 = a * cs1 + d * ss1, d2 = -a * ss1 + d * cs1;
        a = a2;
        d = d2;
        final y3 = y * ct - z * st, z3 = y * st + z * ct;
        y = y3;
        z = z3;
        final b3 = b * ct - d * st, d3 = b * st + d * ct;
        b = b3;
        d = d3;

        final f = 4.5 / (4.5 - z);
        final col = ((cx + x * f * unit) / _cw).floor();
        final row = ((cy - y * f * unit) / _ch).floor();
        if (col < 0 || col >= cols || row < 0 || row >= rows) continue;
        final k = row * cols + col;
        if (c.kinds[i] == _glass) {
          // Glass shows at its edges, where it is seen side on.
          final edge = 1 - d.abs();
          final g = 0.12 + 0.7 * edge * edge;
          if (g > glass[k]) glass[k] = g;
          continue;
        }
        if (z <= depth[k]) continue;
        depth[k] = z;
        kind[k] = c.kinds[i];
        light[k] = 0.14 + 0.86 * math.max(0, a * lx + b * ly + d * lz);
      }
    }

    draw(_still);
    draw(_sandAt(top));

    // Well below the text's strength, so the screens stay easy to read
    // over it.
    final dark = cs.brightness == Brightness.dark;
    final frameInk = cs.onSurface.withValues(alpha: dark ? 0.26 : 0.3);
    final sandInk = (dark ? const Color(0xFFE0654C) : const Color(0xFFC0432C))
        .withValues(alpha: 0.5);
    final glassInk = cs.onSurfaceVariant.withValues(alpha: 0.28);
    for (var row = 0; row < rows; row++) {
      for (var col = 0; col < cols; col++) {
        final k = row * cols + col;
        final String ch;
        final Color ink;
        if (kind[k] >= 0) {
          ch = _ramp[(light[k] * 9).round().clamp(1, 9)];
          ink = kind[k] == _sand ? sandInk : frameInk;
        } else if (glass[k] > 0.2) {
          ch = _ramp[(glass[k] * 6).round().clamp(1, 5)];
          ink = glassInk;
        } else {
          continue;
        }
        glyphs.get(ch, ink).paint(canvas, Offset(col * _cw, row * _ch));
      }
    }
  }

  @override
  bool shouldRepaint(_HourglassPainter o) => o.cs != cs;
}

// Purely ----------------------------------------------------------------------

/// The burning flame from Hakase Studio's Purely, in gold characters: a
/// flame with a cross cut out of it inside a halo of rays, embers rising
/// and rings on the water. Once a loop it flares up and throws sparks.
/// Ported from Purely's brand/logo/fire/mark.js.
class PurelyBackdrop extends StatefulWidget {
  const PurelyBackdrop({super.key});

  @override
  State<PurelyBackdrop> createState() => _PurelyState();
}

class _PurelyState extends State<PurelyBackdrop>
    with SingleTickerProviderStateMixin, _Clock {
  final _glyphs = Glyphs(_FirePainter._ch);

  /// The resting fire, which is Purely's logo.
  @override
  double get rest => 0.65;

  @override
  void dispose() {
    _glyphs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _FirePainter(time, Theme.of(context).colorScheme, _glyphs),
    size: Size.infinite,
  );
}

const _deep = Color(0xFF5C4A22),
    _muted = Color(0xFF8C7338),
    _gold = Color(0xFFD4AF37),
    _pale = Color(0xFFF2DFA0),
    _white = Color(0xFFFFFFFF);
const _palette = [Color(0xFF000000), _deep, _muted, _gold, _pale, _white];

double _hash(double n) {
  final s = math.sin(n * 127.1 + 311.7) * 43758.5453;
  return s - s.floorToDouble();
}

class _FirePainter extends CustomPainter {
  _FirePainter(this.time, this.cs, this.glyphs) : super(repaint: time);

  final ValueNotifier<double> time;
  final ColorScheme cs;
  final Glyphs glyphs;

  /// Smaller cells than the hourglass, as Purely uses on narrow screens.
  static const _cw = 5.0, _ch = 8.25;
  static const _x = 50.0, _bottom = 60.0, _surface = 72.0, _glory = 38.0;
  static const _loop = 7.2, _flareStart = 3.4, _flareLength = 1.4;
  static const _flarePeak = _flareStart + _flareLength / 2;

  static double _flareAt(double t) {
    final p = (t - _flareStart) / _flareLength;
    if (p <= 0 || p >= 1) return 0;
    final s = math.sin(math.pi * p);
    return s * s;
  }

  static Path _flame(double w, double h, double time, double seed) {
    const x = _x, y = _bottom;
    double wave(double speed, double phase) =>
        math.sin(time * speed + seed + phase);
    final sway = w * (0.12 * wave(6.1, 0) + 0.07 * wave(11.3, 1.3));
    final rx = w * (0.86 + 0.07 * wave(8.3, 2));
    final ry = h * (0.62 + 0.05 * wave(10.2, 0.7));
    final lx = w * (0.9 + 0.07 * wave(7.7, 4));
    final ly = h * (0.56 + 0.05 * wave(9.4, 3.1));
    return Path()
      ..moveTo(x, y)
      ..cubicTo(x + w * 1.1, y, x + w * 1.15, y - h * 0.35, x + rx, y - ry)
      ..quadraticBezierTo(x + w * 0.7, y - h * 0.42, x + w * 0.45, y - h * 0.45)
      ..cubicTo(
        x + w * 0.6,
        y - h * 0.7,
        x + w * 0.15 + sway,
        y - h * 0.85,
        x + sway * 1.5,
        y - h,
      )
      ..cubicTo(
        x - w * 0.25 + sway,
        y - h * 0.8,
        x - w * 0.55,
        y - h * 0.62,
        x - w * 0.4,
        y - h * 0.42,
      )
      ..quadraticBezierTo(x - w * 0.65, y - h * 0.45, x - lx, y - ly)
      ..cubicTo(x - w * 1.15, y - h * 0.32, x - w * 1.1, y, x, y)
      ..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = cs.surface);
    final time = this.time.value;
    final t = time % _loop;
    final flare = _flareAt(t);
    final s = math.min(size.width / 100, size.height / 84);
    final ox = (size.width - 100 * s) / 2, oy = (size.height - 84 * s) / 2;
    // Half a cell, in scene units: how far a stroke's edge can reach a cell.
    final half = (_cw + _ch) / 4 / s;

    // Strokes and discs, each as a colour and a coverage function.
    final layers = [
      for (final l in const [
        (15.0, 46.0, _gold, 0.0),
        (10.5, 34.0, _pale, 3.0),
        (6.0, 21.0, _white, 7.0),
      ])
        (
          _flame(
            l.$1 * (1 + 0.05 * flare),
            l.$2 * (1 + 0.04 * math.sin(time * 9.1 + l.$4) + 0.25 * flare),
            time,
            l.$4,
          ),
          l.$3,
        ),
    ];
    final embers = [
      for (var i = 0; i < 6; i++)
        () {
          final period = 2.2 + _hash(i.toDouble());
          final p = ((time + _hash(i + 11.0) * 5) / period) % 1;
          return (
            _x + (_hash(i + 1.0) - 0.5) * 18 + math.sin(time * 2.1 + i) * 2 * p,
            _bottom - 30 - p * 24,
            0.3 + 0.9 * (1 - p),
            p < 0.5 ? _pale : _gold,
          );
        }(),
    ];
    final sparks = [
      for (var i = 0; i < 14; i++)
        () {
          final born = _flareStart + 0.2 + _hash(i + 21.0) * _flareLength * 0.6;
          final age = t - born;
          if (age < 0 || age > 1) return null;
          final vx = (_hash(i + 31.0) - 0.5) * 22;
          final vy = 30 + _hash(i + 41.0) * 15;
          return (
            _x + vx * age,
            _bottom - 40 - vy * age + 12 * age * age,
            0.4 + 0.9 * (1 - age),
            age < 0.4 ? _white : (age < 0.7 ? _pale : _gold),
          );
        }(),
    ].nonNulls.toList();

    double stroke(double d, double width) =>
        math.min(1, width / half) *
        ((half + width / 2 - d) / half).clamp(0.0, 1.0);
    double dot(double d, double r) =>
        math.min(1, r / half) * ((r + half - d) / (2 * half)).clamp(0.0, 1.0);
    double segment(
      double px,
      double py,
      double ax,
      double ay,
      double bx,
      double by,
    ) {
      final vx = bx - ax, vy = by - ay;
      final u = (((px - ax) * vx + (py - ay) * vy) / (vx * vx + vy * vy)).clamp(
        0.0,
        1.0,
      );
      final dx = px - ax - vx * u, dy = py - ay - vy * u;
      return math.sqrt(dx * dx + dy * dy);
    }

    double ring(double px, double py, double r) {
      final dx = px - _x, dy = (py - _surface) / 0.22;
      final e = math.sqrt(dx * dx + dy * dy);
      if (e == 0) return r;
      final g = math.sqrt(dx * dx + dy * dy / (0.22 * 0.22)) / e;
      return (e - r).abs() / math.max(g, 1e-3);
    }

    final dark = cs.brightness == Brightness.dark;
    final shimmer = (time * 6).floor();
    final cols = (size.width / _cw).floor(), rows = (size.height / _ch).floor();
    for (var row = 0; row < rows; row++) {
      for (var col = 0; col < cols; col++) {
        final px = ((col + 0.5) * _cw - ox) / s;
        final py = ((row + 0.5) * _ch - oy) / s;
        if (px < -2 || px > 102 || py < -2 || py > 86) continue;
        var r = 0.0, g = 0.0, b = 0.0;
        void over(Color c, double a) {
          if (a <= 0) return;
          r += (c.r * 255 - r) * a;
          g += (c.g * 255 - g) * a;
          b += (c.b * 255 - b) * a;
        }

        // Rings spreading on the water.
        if (py > _surface - 14) {
          for (var k = 0; k < 3; k++) {
            final p = (time / 3.6 + k / 3) % 1;
            final c = p < 0.34 ? _gold : (p < 0.67 ? _muted : _deep);
            over(c, stroke(ring(px, py, 6 + p * 40), 0.3 + 1.1 * (1 - p)));
          }
          // The flare's light flashing out across the water.
          final dt = t - _flarePeak;
          if (dt >= 0) {
            for (var k = 0; k < 2; k++) {
              final rr = 4 + (dt - k * 0.2) * 24;
              if (rr > 4 && rr < 46) {
                over(
                  k == 0 ? _pale : _gold,
                  stroke(ring(px, py, rr), 0.3 + 1.8 * (1 - rr / 46)),
                );
              }
            }
          }
          // The fire's light on the water.
          for (var j = 0; j < 5; j++) {
            final y = _surface - 2 + j * 2.2;
            final w =
                (6 - j) *
                1.1 *
                (0.8 + 0.2 * math.sin(time * 6 + j * 1.7)) *
                (1 + 0.5 * flare);
            over(
              j < 2 ? _gold : _muted,
              stroke(segment(px, py, _x - w, y, _x + w, y), 0.7),
            );
          }
        }
        // The glory: forty rays, long and short in turn, turning slowly.
        final gx = px - _x, gy = py - _glory;
        final gd = math.sqrt(gx * gx + gy * gy);
        final reach = 1 + 0.35 * flare;
        if (gd > 23 && gd < 25 + 6 * reach + 2) {
          final a0 = time * 0.08;
          final step = 2 * math.pi / 40;
          final near = ((math.atan2(gy, gx) - a0) / step).round();
          for (var i = near - 1; i <= near + 1; i++) {
            final a = a0 + i * step;
            final long = i % 2 == 0;
            final to = 25 + (long ? 6 : 3) * reach;
            final d = segment(
              px,
              py,
              _x + math.cos(a) * 25,
              _glory + math.sin(a) * 25,
              _x + math.cos(a) * to,
              _glory + math.sin(a) * to,
            );
            over(long ? _gold : _muted, stroke(d, long ? 1 : 0.8));
          }
        }
        for (final e in embers) {
          final dx = px - e.$1, dy = py - e.$2;
          over(e.$4, dot(math.sqrt(dx * dx + dy * dy), e.$3));
        }
        // The flame, layer on layer, with the cross cut out.
        if (px > 25 && px < 75 && py > -2 && py < 62) {
          final o = Offset(px, py);
          for (final l in layers) {
            if (l.$1.contains(o)) over(l.$2, 1);
          }
          final inCross =
              (px > _x - 2.1 && px < _x + 2.1 && py > 35.5 && py < 56) ||
              (px > _x - 7.8 && px < _x + 7.8 && py > 40.3 && py < 44.29);
          if (inCross) r = g = b = 0;
        }
        for (final e in sparks) {
          final dx = px - e.$1, dy = py - e.$2;
          over(e.$4, dot(math.sqrt(dx * dx + dy * dy), e.$3));
        }

        final v = math.min(1, math.sqrt(r * r + g * g + b * b) / 441.673);
        if (v < 0.1) continue;
        var best = _palette.first;
        var bestD = double.infinity;
        for (final c in _palette) {
          final dr = c.r * 255 - r, dg = c.g * 255 - g, db = c.b * 255 - b;
          final d = dr * dr + dg * dg + db * db;
          if (d < bestD) {
            bestD = d;
            best = c;
          }
        }
        if (best == _palette.first) continue;
        final k = (v * 9).round().clamp(1, 9);
        final cross =
            v > 0.5 && _hash(col * 13.1 + row * 7.7 + shimmer) > 0.985;
        // On a light page the white and pale gold are drawn dark enough
        // to see, as Purely's own clear mode does.
        final ink = dark
            ? best
            : best == _white
            ? const Color(0xFF171717)
            : best == _pale
            ? const Color(0xFFA8862E)
            : best;
        glyphs
            .get(cross ? '†' : _ramp[k], ink.withValues(alpha: 0.75))
            .paint(canvas, Offset(col * _cw, row * _ch));
      }
    }
  }

  @override
  bool shouldRepaint(_FirePainter o) => o.cs != cs;
}

// Sakura ----------------------------------------------------------------------

/// Cherry blossom falling from the top of the screen, drawn in characters:
/// whole flowers and loose petals, drifting, swaying and tumbling.
class SakuraFall extends StatefulWidget {
  const SakuraFall({super.key, this.clear = false});

  /// No background of its own, so what is behind shows through.
  final bool clear;

  @override
  State<SakuraFall> createState() => _SakuraState();
}

class _Blossom {
  _Blossom(math.Random r, this.flower, {required bool start})
    : x = r.nextDouble(),
      y = start ? r.nextDouble() : -0.1 - r.nextDouble() * 0.2,
      size = flower ? 46 + r.nextDouble() * 24 : 12 + r.nextDouble() * 8,
      fall = flower
          ? 0.035 + r.nextDouble() * 0.02
          : 0.05 + r.nextDouble() * 0.04,
      sway = r.nextDouble() * 2 * math.pi,
      spin = (r.nextDouble() - 0.5) * (flower ? 0.8 : 2.4),
      turn = r.nextDouble() * 2 * math.pi,
      tumble = 0.6 + r.nextDouble() * 1.4;

  final bool flower;
  double x, y;
  final double size, fall, sway, spin, tumble;
  double turn;
}

class _SakuraState extends State<SakuraFall>
    with SingleTickerProviderStateMixin {
  final _random = math.Random();
  late final List<_Blossom> _all = [
    for (var i = 0; i < 6; i++) _Blossom(_random, true, start: true),
    for (var i = 0; i < 22; i++) _Blossom(_random, false, start: true),
  ];
  final _time = ValueNotifier<double>(0);
  late final Ticker _ticker = createTicker(_tick);
  double _last = 0;

  void _tick(Duration d) {
    final t = d.inMicroseconds / 1e6;
    final dt = math.min(0.1, t - _last);
    _last = t;
    for (var i = 0; i < _all.length; i++) {
      final b = _all[i];
      b.y += b.fall * dt;
      b.turn += b.spin * dt;
      if (b.y > 1.1) _all[i] = _Blossom(_random, b.flower, start: false);
    }
    _time.value = t;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _ticker.stop();
    } else if (!_ticker.isActive) {
      _ticker.start();
    }
  }

  final _glyphs = Glyphs(_AsciiSakuraPainter._ch);

  @override
  void dispose() {
    _ticker.dispose();
    _time.dispose();
    _glyphs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _AsciiSakuraPainter(
      _all,
      _time,
      Theme.of(context).colorScheme,
      _glyphs,
      clear: widget.clear,
    ),
    size: Size.infinite,
  );
}

/// One petal, base at the origin, tip up, with the notch cherry blossom
/// petals have at their end. One unit long.
final Path _petal = Path()
  ..moveTo(0, 0)
  ..cubicTo(-0.55, -0.18, -0.52, -0.82, -0.2, -1.0)
  ..lineTo(0, -0.86)
  ..lineTo(0.2, -1.0)
  ..cubicTo(0.52, -0.82, 0.55, -0.18, 0, 0)
  ..close();

/// Cherry blossom in characters, on a fine grid: petals shaded from blush
/// at the heart to deep pink at the tips, outlined and veined, a heart of
/// heavy characters and stamens drawn as lines with yellow tips.
class _AsciiSakuraPainter extends CustomPainter {
  _AsciiSakuraPainter(
    this.all,
    this.time,
    this.cs,
    this.glyphs, {
    required this.clear,
  }) : super(repaint: time);

  final List<_Blossom> all;
  final ValueNotifier<double> time;
  final ColorScheme cs;
  final Glyphs glyphs;
  final bool clear;

  static const _cw = 3.8, _ch = 6.3;

  /// Light to heavy, for the petals' shading.
  static const _fill = '.,:;=+*xX#';

  /// Blush, pink, deep pink, the heart's crimson and the anthers' yellow,
  /// deep enough for thin characters to show on the pale pink page.
  static const _inks = [
    Color(0xFFEB9BB2),
    Color(0xFFE07A98),
    Color(0xFFC94F75),
    Color(0xFFAE3A5E),
    Color(0xFFDDA22A),
  ];

  static const _blush = 0, _pink = 1, _deep = 2, _heartInk = 3, _yellow = 4;

  /// The character for a line at [angle] (radians, screen space).
  static String _line(double angle) {
    final a = ((angle % math.pi) + math.pi) % math.pi;
    final k = (a / (math.pi / 4)).round() % 4;
    return const ['-', '\\', '|', '/'][k];
  }

  static bool _inPetal(double u, double v) => _petal.contains(Offset(u, v));

  @override
  void paint(Canvas canvas, Size size) {
    if (!clear) {
      canvas.drawRect(Offset.zero & size, Paint()..color = cs.surface);
    }
    final cols = (size.width / _cw).ceil(), rows = (size.height / _ch).ceil();
    if (cols <= 0 || rows <= 0) return;
    final chars = List<String?>.filled(cols * rows, null);
    final inks = Int8List(cols * rows);
    final t = time.value;

    for (final b in all) {
      final x = b.x * size.width + math.sin(t * 0.9 + b.sway) * 26;
      final y = b.y * size.height;
      final squash = 0.35 + 0.65 * math.cos(t * b.tumble + b.sway).abs();
      final c = math.cos(b.turn), s = math.sin(b.turn);
      // Flowers: unit = petal length. Loose petals: unit = their length.
      // Twice the size of the drawn blossom, so the characters can show
      // its detail.
      final unit = b.flower ? b.size : b.size * 1.8;
      final reach = unit * 1.05;
      final c0 = math.max(0, ((x - reach) / _cw).floor());
      final c1 = math.min(cols - 1, ((x + reach) / _cw).ceil());
      final r0 = math.max(0, ((y - reach) / _ch).floor());
      final r1 = math.min(rows - 1, ((y + reach) / _ch).ceil());
      // How far one cell reaches in the blossom's own units, for edges.
      final cell = (_cw + _ch) / 2 / unit;

      for (var row = r0; row <= r1; row++) {
        for (var col = c0; col <= c1; col++) {
          final dx = (col + 0.5) * _cw - x, dy = (row + 0.5) * _ch - y;
          // Into the blossom's frame: unturn, then undo the tumble.
          final u = (dx * c + dy * s) / squash / unit;
          final v = (-dx * s + dy * c) / unit;
          String? ch;
          var ink = _pink;
          if (b.flower) {
            final r = math.sqrt(u * u + v * v);
            if (r > 1.02) continue;
            final a = math.atan2(v, u);
            if (r < 0.17) {
              ch = r < 0.09 ? '@' : '%';
              ink = _heartInk;
            } else if (r < 0.48) {
              // Ten stamens, each a line ending in a yellow anther.
              for (var k = 0; k < 10; k++) {
                final sa = k * 2 * math.pi / 10 + 0.3;
                var d = (a - sa).abs() % (2 * math.pi);
                if (d > math.pi) d = 2 * math.pi - d;
                final off = d * r;
                if ((r - 0.42).abs() < 0.07 && off < 0.07) {
                  ch = r > 0.42 ? 'o' : '*';
                  ink = _yellow;
                  break;
                }
                if (r < 0.4 && off < 0.045) {
                  ch = _line(sa + b.turn);
                  ink = _heartInk;
                  break;
                }
              }
            }
            if (ch == null) {
              // The petal this point falls in, turned to point up.
              final pa = math.atan2(u, -v);
              final k = (pa / (2 * math.pi / 5)).round();
              final ra = -k * 2 * math.pi / 5;
              final pu = u * math.cos(ra) - v * math.sin(ra);
              final pv = u * math.sin(ra) + v * math.cos(ra);
              if (!_inPetal(pu, pv)) continue;
              ch = _shade(pu, pv, r, cell, k * 2 * math.pi / 5 + b.turn);
              ink = r < 0.38 ? _blush : (r < 0.82 ? _pink : _deep);
              if (ch == null) continue;
            }
          } else {
            if (!_inPetal(u, v)) continue;
            final r = -v;
            ch = _shade(u, v, r, cell, b.turn);
            ink = r < 0.45 ? _blush : _pink;
            if (ch == null) continue;
          }
          final i = row * cols + col;
          chars[i] = ch;
          inks[i] = ink;
        }
      }
    }

    for (var row = 0; row < rows; row++) {
      for (var col = 0; col < cols; col++) {
        final ch = chars[row * cols + col];
        if (ch == null) continue;
        glyphs
            .get(ch, _inks[inks[row * cols + col]])
            .paint(canvas, Offset(col * _cw, row * _ch));
      }
    }
  }

  /// One cell of a petal at (u, v) in the petal's own frame (base at the
  /// origin, tip at -1): an outline at its edge, a vein down its middle,
  /// and otherwise shading that deepens towards the tip.
  String? _shade(double u, double v, double r, double cell, double axis) {
    final edge =
        !_inPetal(u + cell * 0.6, v) ||
        !_inPetal(u - cell * 0.6, v) ||
        !_inPetal(u, v - cell * 0.6);
    if (edge) return r > 0.85 ? '#' : (u.abs() > 0.3 ? '(' : 'X');
    if (u.abs() < cell * 0.35 && -v > 0.15 && -v < 0.7) {
      return _line(axis - math.pi / 2);
    }
    final k = (1 + r * 6.5).round().clamp(0, _fill.length - 1);
    return _fill[k];
  }

  @override
  bool shouldRepaint(_AsciiSakuraPainter o) => o.cs != cs;
}
