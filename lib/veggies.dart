import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import 'eggs.dart' show Glyphs;

/// Behind every screen during a Daniel fast: now and then a short shower
/// of vegetables falls, drawn in characters on a fine grid like the
/// blossom. The ticker runs only while one is falling, and there are no
/// showers when the system asks for reduced motion.
class VeggieRain extends StatefulWidget {
  const VeggieRain({super.key, this.clear = false});

  /// No background of its own, so what is behind shows through.
  final bool clear;

  @override
  State<VeggieRain> createState() => _VeggieRainState();
}

class _Drop {
  _Drop(this.art, this.unit, this.x, this.speed, this.born, this.spin);

  final int art;

  /// Half the vegetable's height, in logical pixels.
  final double unit;
  final double x, speed, born, spin;
}

class _VeggieRainState extends State<VeggieRain>
    with SingleTickerProviderStateMixin {
  final _random = math.Random();
  final _drops = <_Drop>[];
  final _glyphs = Glyphs(_cellH);
  late final Ticker _ticker = createTicker(_tick);
  Timer? _next;
  double _now = 0;
  double _height = 800;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _next?.cancel();
      _ticker.stop();
      _drops.clear();
    } else if (_next == null && !_ticker.isActive) {
      _plan(const Duration(seconds: 3));
    }
  }

  void _plan(Duration wait) {
    _next?.cancel();
    _next = Timer(wait, _shower);
  }

  /// Twelve to twenty vegetables, starting over the next three seconds.
  void _shower() {
    if (!mounted) return;
    final n = 12 + _random.nextInt(9);
    for (var i = 0; i < n; i++) {
      _drops.add(
        _Drop(
          _random.nextInt(_veggies.length),
          _units[_random.nextInt(_units.length)],
          _random.nextDouble(),
          70 + _random.nextDouble() * 90,
          _now + _random.nextDouble() * 3,
          (_random.nextDouble() - 0.5) * 0.4,
        ),
      );
    }
    if (!_ticker.isActive) _ticker.start();
  }

  void _tick(Duration elapsed) {
    setState(() {
      _now = elapsed.inMicroseconds / 1e6;
      _drops.removeWhere(
        (d) => (_now - d.born) * d.speed > _height + 2.4 * d.unit,
      );
    });
    if (_drops.isEmpty) {
      _ticker.stop();
      _now = 0;
      _plan(Duration(seconds: 20 + _random.nextInt(26)));
    }
  }

  @override
  void dispose() {
    _next?.cancel();
    _ticker.dispose();
    _glyphs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      _height = box.maxHeight;
      return RepaintBoundary(
        child: CustomPaint(
          size: Size.infinite,
          painter: _RainPainter(
            List.of(_drops),
            _now,
            Theme.of(context).colorScheme,
            _glyphs,
            widget.clear,
          ),
        ),
      );
    },
  );
}

/// One character cell, in logical pixels: the blossom's fine grid.
const _cellW = 3.8, _cellH = 6.3;

/// The sizes a vegetable comes in, as half its height. Few, so each is
/// drawn into characters once and reused.
const _units = [56.0, 64.0, 72.0, 80.0];

/// How far a vegetable reaches from its centre, in its own units.
const _reach = 1.2;

/// How strongly the vegetables show over the screens.
const _alpha = 0.5;

class _RainPainter extends CustomPainter {
  _RainPainter(this.drops, this.now, this.cs, this.glyphs, this.clear);

  final List<_Drop> drops;
  final double now;
  final ColorScheme cs;
  final Glyphs glyphs;
  final bool clear;

  @override
  void paint(Canvas canvas, Size size) {
    if (!clear) {
      canvas.drawRect(Offset.zero & size, Paint()..color = cs.surface);
    }
    final cols = (size.width / _cellW).ceil();
    final rows = (size.height / _cellH).ceil();
    if (cols <= 0 || rows <= 0) return;
    // One character per cell: where vegetables overlap, the later one wins.
    final chars = List<String?>.filled(cols * rows, null);
    final inks = List<Color?>.filled(cols * rows, null);

    for (final d in drops) {
      final t = now - d.born;
      if (t < 0) continue;
      final sprite = _Sprite.of(d.art, d.unit);
      final r = _reach * d.unit;
      final x = r + d.x * math.max(0, size.width - 2 * r);
      final y = t * d.speed - r;
      final a = d.spin * math.sin(t * 1.5);
      final c = math.cos(a), s = math.sin(a);
      final c0 = math.max(0, ((x - r * 1.2) / _cellW).floor());
      final c1 = math.min(cols - 1, ((x + r * 1.2) / _cellW).ceil());
      final r0 = math.max(0, ((y - r * 1.2) / _cellH).floor());
      final r1 = math.min(rows - 1, ((y + r * 1.2) / _cellH).ceil());
      for (var row = r0; row <= r1; row++) {
        for (var col = c0; col <= c1; col++) {
          final dx = (col + 0.5) * _cellW - x, dy = (row + 0.5) * _cellH - y;
          // Back into the vegetable's own grid, unturned.
          final lx = dx * c + dy * s, ly = -dx * s + dy * c;
          final i = (lx / _cellW + sprite.cols / 2).floor();
          final j = (ly / _cellH + sprite.rows / 2).floor();
          if (i < 0 || j < 0 || i >= sprite.cols || j >= sprite.rows) {
            continue;
          }
          final ch = sprite.chars[j * sprite.cols + i];
          if (ch == null) continue;
          chars[row * cols + col] = ch;
          inks[row * cols + col] = sprite.inks[j * sprite.cols + i];
        }
      }
    }

    for (var row = 0; row < rows; row++) {
      for (var col = 0; col < cols; col++) {
        final ch = chars[row * cols + col];
        if (ch == null) continue;
        glyphs
            .get(ch, inks[row * cols + col]!.withValues(alpha: _alpha))
            .paint(canvas, Offset(col * _cellW, row * _cellH));
      }
    }
  }

  @override
  bool shouldRepaint(_RainPainter o) => true;
}

/// A vegetable at one size, drawn into characters once.
class _Sprite {
  _Sprite._(this.cols, this.rows, this.chars, this.inks);

  final int cols, rows;
  final List<String?> chars;
  final List<Color?> inks;

  static final _made = <(int, double), _Sprite>{};

  static _Sprite of(int art, double unit) =>
      _made.putIfAbsent((art, unit), () => _draw(_veggies[art], unit));

  static _Sprite _draw(List<_Layer> layers, double unit) {
    final cols = (2 * _reach * unit / _cellW).ceil();
    final rows = (2 * _reach * unit / _cellH).ceil();
    final chars = List<String?>.filled(cols * rows, null);
    final inks = List<Color?>.filled(cols * rows, null);
    final eu = _cellW / unit, ev = _cellH / unit;
    for (var j = 0; j < rows; j++) {
      for (var i = 0; i < cols; i++) {
        final u = ((i + 0.5) * _cellW - cols * _cellW / 2) / unit;
        final v = ((j + 0.5) * _cellH - rows * _cellH / 2) / unit;
        for (final l in layers.reversed) {
          final hit = l.at(u, v, eu, ev);
          if (hit == null) continue;
          chars[j * cols + i] = hit.$1;
          inks[j * cols + i] = hit.$2;
          break;
        }
      }
    }
    return _Sprite._(cols, rows, chars, inks);
  }
}

// Drawing ---------------------------------------------------------------------

/// A character and its colour.
typedef _Cell = (String, Color);

/// The character for a line at [angle] (radians, screen space, y down).
String _line(double angle) {
  final a = ((angle % math.pi) + math.pi) % math.pi;
  final k = (a / (math.pi / 4)).round() % 4;
  return const ['-', '\\', '|', '/'][k];
}

/// Light to heavy, for shading.
const _ramp = '.:-=+*#%@';

/// Light from the upper left, a little towards the viewer.
const _light = (-0.45, -0.6, 0.66);

/// A shape's surface, in the vegetable's own units: u to the right, v
/// down, the vegetable about 2 high around the origin.
typedef _Field = double Function(double u, double v);

sealed class _Layer {
  const _Layer();

  /// The character at (u, v), or null where the layer has nothing. [eu]
  /// and [ev] are one cell's width and height in the same units.
  _Cell? at(double u, double v, double eu, double ev);
}

/// A solid shape where [f] < 1, shaded as a rounded surface and outlined
/// with characters that follow its edge. [look] may draw a cell its own
/// way, given how lit it is (0 to 1).
class _Blob extends _Layer {
  const _Blob(
    this.f,
    this.light,
    this.dark, {
    this.depth = 0.5,
    this.look,
    this.outline = true,
  });

  /// Whether its edge is drawn as a line.
  final bool outline;

  final _Field f;
  final Color light, dark;

  /// About the shape's radius, for how round it looks.
  final double depth;
  final _Cell? Function(double u, double v, double lit, double eu, double ev)?
  look;

  @override
  _Cell? at(double u, double v, double eu, double ev) {
    final here = f(u, v);
    if (here >= 1) return null;
    const h = 0.01;
    final fu = (f(u + h, v) - f(u - h, v)) / (2 * h);
    final fv = (f(u, v + h) - f(u, v - h)) / (2 * h);
    final edge =
        outline &&
        (f(u + eu * 0.6, v) >= 1 ||
            f(u - eu * 0.6, v) >= 1 ||
            f(u, v + ev * 0.6) >= 1 ||
            f(u, v - ev * 0.6) >= 1);
    if (edge) return (_line(math.atan2(fv, fu) + math.pi / 2), dark);
    final z = math.sqrt(math.max(0.0025, 1 - here));
    final nx = fu * depth / (2 * z), ny = fv * depth / (2 * z);
    final n = math.sqrt(nx * nx + ny * ny + 1);
    final lit = ((nx * _light.$1 + ny * _light.$2 + _light.$3) / n).clamp(
      0.0,
      1.0,
    );
    final own = look?.call(u, v, lit, eu, ev);
    if (own != null) return own;
    final k = ((0.12 + 0.88 * lit) * _ramp.length).floor();
    return (_ramp[k.clamp(0, _ramp.length - 1)], lit > 0.5 ? light : dark);
  }
}

/// A line through [points], [width] wide, drawn with characters along it.
class _Stroke extends _Layer {
  const _Stroke(this.points, this.ink, {this.width = 0});

  final List<Offset> points;
  final Color ink;
  final double width;

  @override
  _Cell? at(double u, double v, double eu, double ev) {
    for (var k = 0; k + 1 < points.length; k++) {
      final a = points[k], b = points[k + 1];
      // Measured in cells, so a thin line is still one character wide.
      final ab = Offset((b.dx - a.dx) / eu, (b.dy - a.dy) / ev);
      final ap = Offset((u - a.dx) / eu, (v - a.dy) / ev);
      final len = ab.distanceSquared;
      final t = len == 0
          ? 0.0
          : ((ap.dx * ab.dx + ap.dy * ab.dy) / len).clamp(0.0, 1.0);
      final miss = (ap - ab * t).distance;
      if (miss < 0.55 + width / 2 / eu) {
        return (_line(math.atan2(b.dy - a.dy, b.dx - a.dx)), ink);
      }
    }
    return null;
  }
}

/// An ellipse at ([cx], [cy]), turned by [a]: below 1 inside.
double _ell(
  double u,
  double v,
  double cx,
  double cy,
  double rx,
  double ry, [
  double a = 0,
]) {
  var x = u - cx, y = v - cy;
  if (a != 0) {
    final c = math.cos(a), s = math.sin(a);
    (x, y) = (x * c + y * s, -x * s + y * c);
  }
  return (x / rx) * (x / rx) + (y / ry) * (y / ry);
}

/// Several shapes as one.
_Field _union(List<_Field> fs) => (u, v) {
  var m = double.infinity;
  for (final f in fs) {
    m = math.min(m, f(u, v));
  }
  return m;
};

/// A leaf or sepal: an ellipse [long] long from [from] at [angle].
_Field _leaf(Offset from, double angle, double long, double wide) {
  final c = from + Offset(math.cos(angle), math.sin(angle)) * (long / 2);
  return (u, v) => _ell(u, v, c.dx, c.dy, long / 2, wide / 2, angle);
}

/// Budded texture for broccoli: heavy round characters in the light,
/// small ones in the shade, varied cell to cell.
_Cell? _buds(double u, double v, double lit, Color light, Color dark) {
  final h = ((u * 53).floor() * 7 + (v * 41).floor() * 13) & 3;
  if (lit > 0.62) return (const ['@', '8', '&', 'O'][h], light);
  if (lit > 0.35) return (const ['o', '%', '8', 'o'][h], dark);
  return (const ['.', ':', 'o', ','][h], dark);
}

// The vegetables ---------------------------------------------------------------

const _leafLight = Color(0xFF8CC152), _leafDark = Color(0xFF4E8A2E);

final List<List<_Layer>> _veggies = [
  _carrot(),
  _tomato(),
  _broccoli(),
  _aubergine(),
  _peas(),
  _radish(),
];

List<_Layer> _carrot() {
  const light = Color(0xFFF2A043), dark = Color(0xFFCF6420);
  double width(double v) => 0.3 * math.pow((1 - v) / 1.45, 0.8).toDouble();
  double body(double u, double v) {
    if (v > 1) return 2;
    if (v < -0.45) return _ell(u, v, 0, -0.45, 0.3, 0.09);
    final w = width(v);
    return w < 0.004 ? 2 : (u / w) * (u / w);
  }

  // Four fronds, each with leaflets along its outer half.
  const base = Offset(0, -0.5);
  const tips = [
    [Offset(-0.12, -0.78), Offset(-0.32, -1.05)],
    [Offset(-0.02, -0.82), Offset(-0.06, -1.13)],
    [Offset(0.09, -0.8), Offset(0.24, -1.08)],
    [Offset(0.17, -0.7), Offset(0.42, -0.9)],
  ];
  final leaflets = <_Field>[];
  for (final f in tips) {
    final d = f[1] - f[0];
    final along = math.atan2(d.dy, d.dx);
    for (final t in [0.15, 0.55, 1.0]) {
      final p = f[0] + d * t;
      leaflets
        ..add(_leaf(p, along - 0.8, 0.24, 0.1))
        ..add(_leaf(p, along + 0.8, 0.24, 0.1));
    }
  }
  const rings = [-0.28, -0.05, 0.18, 0.4, 0.6, 0.78];
  return [
    _Blob(_union(leaflets), _leafLight, _leafDark, depth: 0.08),
    for (final f in tips) _Stroke([base, ...f], _leafDark),
    _Blob(
      body,
      light,
      dark,
      depth: 0.25,
      look: (u, v, lit, eu, ev) {
        // Rings across the root, each only part of the way round.
        for (var k = 0; k < rings.length; k++) {
          if ((v - rings[k]).abs() > ev / 2) continue;
          final x = u / width(v);
          final on = k.isEven ? x > -0.75 && x < 0.1 : x > -0.1 && x < 0.7;
          if (on) return ('-', dark);
        }
        return null;
      },
    ),
  ];
}

List<_Layer> _tomato() {
  const light = Color(0xFFEA5A43), dark = Color(0xFFB02A20);
  const green = Color(0xFF7DB548), deep = Color(0xFF41782A);
  // Round and a little lobed, wider than tall.
  double body(double u, double v) {
    final x = u / 0.88, y = (v - 0.14) / 0.76;
    final a = math.atan2(y, x);
    return (x * x + y * y) * (1 + 0.05 * math.cos(5 * a + math.pi / 2));
  }

  const top = Offset(0, -0.58);
  return [
    _Blob(body, light, dark, depth: 0.8),
    _Blob(
      _union([
        _leaf(top, math.pi - 0.15, 0.42, 0.1),
        _leaf(top, math.pi + 0.45, 0.32, 0.09),
        _leaf(top, 0.2, 0.42, 0.1),
        _leaf(top, -0.5, 0.32, 0.09),
        _leaf(top, 2.2, 0.3, 0.09),
        _leaf(top, 0.95, 0.3, 0.09),
      ]),
      green,
      deep,
      depth: 0.05,
    ),
    const _Stroke(
      [Offset(0, -0.6), Offset(0.02, -0.78), Offset(0.1, -0.92)],
      deep,
      width: 0.05,
    ),
  ];
}

List<_Layer> _broccoli() {
  const light = Color(0xFF74B04A), dark = Color(0xFF3B7429);
  const stalk = Color(0xFFB8D27E), stalkDark = Color(0xFF7FA34A);
  double stem(double u, double v) {
    final w = 0.15 + 0.07 * v;
    final y = (v - 0.5) / 0.5;
    return (u / w) * (u / w) + math.pow(y, 8).toDouble();
  }

  // Florets from the back to the front.
  const florets = [
    (0.0, -0.58, 0.36),
    (-0.34, -0.5, 0.33),
    (0.34, -0.48, 0.33),
    (-0.58, -0.2, 0.32),
    (0.58, -0.2, 0.32),
    (-0.24, -0.18, 0.34),
    (0.22, -0.14, 0.35),
  ];
  return [
    _Blob(
      stem,
      stalk,
      stalkDark,
      depth: 0.2,
      look: (u, v, lit, eu, ev) {
        final x = u / (0.15 + 0.07 * v);
        if (v > 0.25 && ((x + 0.45).abs() < 0.12 || (x - 0.3).abs() < 0.12)) {
          return ('|', stalkDark);
        }
        return null;
      },
    ),
    const _Stroke([Offset(0, 0.25), Offset(-0.4, -0.12)], stalk, width: 0.06),
    const _Stroke([Offset(0, 0.25), Offset(0.4, -0.1)], stalk, width: 0.06),
    for (final (cx, cy, r) in florets)
      _Blob(
        (u, v) => _ell(u, v, cx, cy, r, r * 0.9),
        light,
        dark,
        depth: r,
        outline: false,
        look: (u, v, lit, eu, ev) => _buds(u, v, lit, light, dark),
      ),
  ];
}

List<_Layer> _aubergine() {
  const light = Color(0xFF8E5CB5), dark = Color(0xFF4E2B6E);
  const gloss = Color(0xFFD1B3EA);
  const green = Color(0xFF7DB548), deep = Color(0xFF41782A);
  // Narrow at the stem, full at the bottom, curving as it goes.
  double centre(double y) => -0.25 * math.pow((0.9 - y) / 1.8, 2).toDouble();
  double half(double y) =>
      0.19 + 0.33 * math.pow(((y + 0.9) / 1.8).clamp(0.0, 1.0), 0.7);
  double body(double u, double v) {
    final y = v - 0.1;
    final x = (u - centre(y)) / half(y);
    return x * x + (y / 0.9) * (y / 0.9);
  }

  final cap = Offset(centre(-0.88), -0.76);
  return [
    _Blob(
      body,
      light,
      dark,
      depth: 0.35,
      look: (u, v, lit, eu, ev) {
        // A long highlight down the shiny skin.
        final y = v - 0.1;
        final x = (u - centre(y)) / half(y);
        if (y > -0.35 && y < 0.6 && (x + 0.5).abs() < 0.09) {
          return ('(', gloss);
        }
        return null;
      },
    ),
    _Blob(
      _union([
        (u, v) => _ell(u, v, cap.dx, cap.dy, 0.2, 0.1),
        _leaf(cap, 1.95, 0.38, 0.1),
        _leaf(cap, 1.5, 0.34, 0.1),
        _leaf(cap, 1.1, 0.36, 0.1),
        _leaf(cap, 2.6, 0.26, 0.08),
        _leaf(cap, 0.45, 0.26, 0.08),
      ]),
      green,
      deep,
      depth: 0.06,
    ),
    _Stroke(
      [
        cap + const Offset(0, -0.06),
        cap + const Offset(-0.03, -0.2),
        cap + const Offset(-0.1, -0.3),
      ],
      deep,
      width: 0.06,
    ),
  ];
}

List<_Layer> _peas() {
  const light = Color(0xFF8CC152), dark = Color(0xFF528F32);
  const pea = Color(0xFFCDEB84), peaDark = Color(0xFF8CC152);
  const hollow = Color(0xFF2F5E1E);
  const angle = -0.22;
  final c = math.cos(angle), s = math.sin(angle);
  // Into the pod's frame: turned, and bent like a banana.
  (double, double) frame(double u, double v) {
    final x = u * c + (v - 0.05) * s;
    final y = -u * s + (v - 0.05) * c;
    return (x, y + 0.14 * x * x);
  }

  Offset out(double x, double y) {
    final yy = y - 0.14 * x * x;
    return Offset(x * c - yy * s, x * s + yy * c + 0.05);
  }

  _Field lens(double rx, double ry, double dy) => (u, v) {
    final (x, y) = frame(u, v);
    final k = 1 - (x / rx) * (x / rx);
    if (k <= 0.01) return 2;
    final e = (y - dy) / (ry * k);
    return e * e;
  };

  return [
    _Stroke([out(-1.04, 0.0), out(-1.14, -0.12), out(-1.1, -0.26)], dark),
    _Blob(lens(1.05, 0.52, 0), light, dark, depth: 0.35),
    _Blob(
      lens(0.88, 0.3, -0.06),
      hollow,
      hollow,
      depth: 0.1,
      look: (u, v, lit, eu, ev) => (lit > 0.5 ? ':' : '.', hollow),
    ),
    for (var k = 0; k < 4; k++)
      () {
        final p = out(-0.54 + k * 0.36, -0.05);
        return _Blob(
          (u, v) => _ell(u, v, p.dx, p.dy, 0.18, 0.18),
          pea,
          peaDark,
          depth: 0.18,
          outline: false,
        );
      }(),
  ];
}

List<_Layer> _radish() {
  const light = Color(0xFFE2486F), dark = Color(0xFFA2234A);
  const white = Color(0xFFF1E6D6), whiteDark = Color(0xFFC9B9A4);
  // Round, drawn to a point where the root starts.
  double bulb(double u, double v) {
    final y = (v - 0.2) / 0.42;
    final x = u / (0.44 * (1 - 0.38 * math.max(0, y)));
    return x * x + y * y;
  }

  final leaves = [
    _leaf(const Offset(-0.16, -0.36), -2.2, 0.62, 0.3),
    _leaf(const Offset(0.0, -0.4), -1.5, 0.66, 0.3),
    _leaf(const Offset(0.16, -0.36), -0.95, 0.62, 0.3),
  ];
  return [
    _Blob(_union(leaves), _leafLight, _leafDark, depth: 0.08),
    const _Stroke([Offset(0, -0.18), Offset(-0.38, -0.72)], _leafDark),
    const _Stroke([Offset(0, -0.18), Offset(0.0, -0.98)], _leafDark),
    const _Stroke([Offset(0, -0.18), Offset(0.36, -0.74)], _leafDark),
    const _Stroke([
      Offset(0, 0.56),
      Offset(0.03, 0.8),
      Offset(0.09, 1.04),
    ], whiteDark),
    _Blob(
      bulb,
      light,
      dark,
      depth: 0.42,
      look: (u, v, lit, eu, ev) {
        // White where it narrows to the root.
        if (v > 0.44) {
          final k = ((0.12 + 0.88 * lit) * _ramp.length).floor();
          return (
            _ramp[k.clamp(0, _ramp.length - 1)],
            lit > 0.45 ? white : whiteDark,
          );
        }
        return null;
      },
    ),
  ];
}

/// Each vegetable at the largest size, as lines of text, for checking the
/// drawing.
@visibleForTesting
List<String> veggieArt() => [
  for (var art = 0; art < _veggies.length; art++)
    () {
      final s = _Sprite.of(art, _units.last);
      return [
        for (var j = 0; j < s.rows; j++)
          [for (var i = 0; i < s.cols; i++) s.chars[j * s.cols + i] ?? ' ']
              .join()
              .trimRight(),
      ].join('\n');
    }(),
];
