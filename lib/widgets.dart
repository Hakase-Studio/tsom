import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'l10n/l10n.dart';
import 'stages.dart';
import 'theme.dart';

/// Hours shown on a chart's axis: at least a day, past the goal and now.
double axisHours(double now, double? goal) {
  final want = math.max(24.0, math.max(goal ?? 0, now * 1.15));
  final step = want <= 48 ? 6 : (want <= 168 ? 24 : 72);
  return (want / step).ceil() * step.toDouble();
}

/// Centres of dots [pitch] apart along [length], as many as fit, centred.
/// The bar and the charts are drawn in these dots, like Braille.
List<double> dotCentres(double length, double pitch) {
  final n = (length / pitch).floor();
  final shift = (length - n * pitch) / 2;
  return [for (var k = 0; k < n; k++) shift + k * pitch + pitch / 2];
}

/// The timer's bar: each stage as wide as it lasts, colours blending across
/// boundaries, filled up to now. A pointer marks now and a line the goal.
class StageTrack extends StatelessWidget {
  const StageTrack({
    super.key,
    required this.hours,
    required this.onTap,
    this.goal,
    this.end,
    this.selected,
    this.height = 28,
  });

  final double hours;
  final double? goal;

  /// Hours the bar spans; all stages when null.
  final double? end;
  final int? selected;
  final ValueChanged<int> onTap;
  final double height;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return LayoutBuilder(
      builder: (context, box) {
        final w = box.maxWidth;
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: (d) =>
              onTap(stageAt(d.localPosition.dx / w * (end ?? trackHours))),
          child: CustomPaint(
            size: Size(w, height + 22 + _TrackPainter.top),
            painter: _TrackPainter(
              hours,
              goal,
              end ?? trackHours,
              selected,
              height,
              cs,
              colourBlind,
              barStyle,
            ),
          ),
        );
      },
    );
  }
}

/// The timer's bar on its own, every stage filled, with no pointer or hour
/// marks: shows the colours and style in Settings.
class StagePreview extends StatelessWidget {
  const StagePreview({super.key, this.height = 28});

  final double height;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return LayoutBuilder(
      builder: (context, box) => CustomPaint(
        size: Size(box.maxWidth, height),
        painter: _TrackPainter(
          trackHours,
          null,
          trackHours,
          null,
          height,
          cs,
          colourBlind,
          barStyle,
          bare: true,
        ),
      ),
    );
  }
}

class _TrackPainter extends CustomPainter {
  _TrackPainter(
    this.hours,
    this.goal,
    this.end,
    this.selected,
    this.h,
    this.cs,
    this.cb,
    this.style, {
    this.bare = false,
  });

  /// Room above the bar for the pointer.
  static const top = 10.0;

  final double hours;
  final double? goal;
  final double end;
  final int? selected;
  final double h;
  final ColorScheme cs;
  final bool cb;
  final BarStyle style;

  /// Just the strip: no pointer, cut or hour marks.
  final bool bare;

  @override
  void paint(Canvas canvas, Size size) {
    if (!bare) canvas.translate(0, top);
    final n = stages.length;
    final w = size.width;
    // Each stage's width matches how long it lasts.
    double xAt(double hr) => hr.clamp(0.0, end) / end * w;
    double left(int i) => xAt(stages[i].startH);
    double right(int i) => xAt(trackEnd(i));

    if (style == BarStyle.dots) {
      // Dots four rows high, each column in the colour of the stage it
      // sits in. Faint ahead of now, solid behind it.
      final pitch = h / 4;
      final r = pitch * 0.42;
      final ys = dotCentres(h, pitch);
      final dot = Paint();
      for (final x in dotCentres(w, pitch)) {
        final hr = x / w * end;
        final c = stageColorAt(hr);
        dot.color = hours > 0 && hr <= hours ? c : c.withValues(alpha: 0.28);
        for (final y in ys) {
          canvas.drawCircle(Offset(x, y), r, dot);
        }
      }
    } else if (style == BarStyle.dithered) {
      // Square pixels with no gaps, eight rows high, each stage dithering
      // into the next. Faint ahead of now, solid behind it.
      final bar = RRect.fromLTRBR(0, 0, w, h, Radius.circular(h / 3));
      final px = h / 8;
      final paint = Paint();
      canvas.save();
      canvas.clipRRect(bar);
      for (var c = 0; c * px < w; c++) {
        final hr = (c + 0.5) * px / w * end;
        final done = hours > 0 && hr <= hours;
        for (var r = 0; r < 8; r++) {
          final col = ditherColor(hr, c, r);
          // Solid colours, faint ones mixed with the background, so the
          // overlapping pixel edges never show as a grid.
          paint.color = done
              ? col
              : Color.alphaBlend(col.withValues(alpha: 0.28), cs.surface);
          canvas.drawRect(
            Rect.fromLTWH(c * px, r * px, px + 0.5, px + 0.5),
            paint,
          );
        }
      }
      _cut(canvas, xAt, w);
      canvas.restore();
    } else if (style == BarStyle.plain) {
      // The first bar: each stage a solid segment with a thin gap between.
      // Faint ahead of now, solid behind it.
      final bar = RRect.fromLTRBR(0, 0, w, h, Radius.circular(h / 3));
      final now = hours > 0 ? xAt(hours) : 0.0;
      canvas.save();
      canvas.clipRRect(bar);
      for (var i = 0; i < n; i++) {
        final l = left(i), r = right(i);
        if (l >= w) break;
        final c = stages[i].color;
        canvas.drawRect(
          Rect.fromLTRB(l, 0, r, h),
          Paint()
            ..color = Color.alphaBlend(c.withValues(alpha: 0.28), cs.surface),
        );
        if (now > l) {
          canvas.drawRect(
            Rect.fromLTRB(l, 0, math.min(r, now), h),
            Paint()..color = c,
          );
        }
        if (i > 0) {
          canvas.drawRect(
            Rect.fromLTWH(l - 1, 0, 2, h),
            Paint()..color = cs.surface,
          );
        }
      }
      _cut(canvas, xAt, w);
      canvas.restore();
    } else {
      // One strip whose colours blend across each stage boundary. Faint
      // ahead of now, solid behind it.
      final (colors, stops) = trackGradient(end);
      final bar = RRect.fromLTRBR(0, 0, w, h, Radius.circular(h / 3));
      final rect = Offset.zero & Size(w, h);
      canvas.drawRRect(
        bar,
        Paint()
          ..shader = LinearGradient(
            colors: [for (final c in colors) c.withValues(alpha: 0.24)],
            stops: stops,
          ).createShader(rect),
      );
      if (hours > 0) {
        canvas.save();
        canvas.clipRRect(bar);
        canvas.drawRect(
          Rect.fromLTRB(0, 0, xAt(hours), h),
          Paint()
            ..shader = LinearGradient(
              colors: colors,
              stops: stops,
            ).createShader(rect),
        );
        _cut(canvas, xAt, w);
        canvas.restore();
      }
    }

    if (selected != null && stages[selected!].startH < end) {
      final i = selected!;
      canvas.drawRRect(
        RRect.fromLTRBR(
          left(i),
          0,
          right(i),
          h,
          Radius.circular(math.min(h / 3, (right(i) - left(i)) / 2)),
        ).inflate(2.5),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = cs.onSurface,
      );
    }

    if (goal != null && goal! <= end) {
      final gx = xAt(goal!).clamp(1.0, w - 1);
      canvas.drawRRect(
        RRect.fromLTRBR(
          gx - 1.5,
          -5,
          gx + 1.5,
          h + 5,
          const Radius.circular(1.5),
        ),
        Paint()..color = cs.onSurface,
      );
    }
    // Now: a pointer above the bar, like a playhead. The goal line has no
    // pointer, so the two never read alike.
    if (bare) return;
    if (hours > 0) {
      final px = xAt(hours).clamp(6.0, w - 6.0);
      canvas.drawPath(
        Path()
          ..moveTo(px - 6, -top)
          ..lineTo(px + 6, -top)
          ..lineTo(px, -2)
          ..close(),
        Paint()..color = cs.onSurface,
      );
    }

    final label = TextStyle(
      fontSize: 11,
      color: cs.onSurfaceVariant,
      fontFeatures: tabular,
    );
    // Hour marks at stage starts, skipping any that would overlap the one
    // before. The 24h mark wins over the crowded early ones.
    final marks = <(double, TextPainter)>[];
    for (final i in [0, 4, 1, 2, 3, 5, 6, 7]) {
      if (i >= n || stages[i].startH >= end) continue;
      final tp = TextPainter(
        text: TextSpan(
          text: deviceL.durationHours('${stages[i].startH.round()}'),
          style: label,
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final x = math.min(left(i), w - tp.width);
      final clash = marks.any(
        (m) => x < m.$1 + m.$2.width + 6 && m.$1 < x + tp.width + 6,
      );
      if (!clash) marks.add((x, tp));
    }
    for (final (x, tp) in marks) {
      tp.paint(canvas, Offset(x, h + 6));
    }
  }

  /// A cut through the strip at now, under the pointer.
  void _cut(Canvas canvas, double Function(double) xAt, double w) {
    if (bare || hours <= 0) return;
    // Inside a rounded end the notch would break the corner; the pointer
    // above shows now there.
    final x = xAt(hours);
    if (x < h / 3 + 1.5 || x > w - h / 3 - 1.5) return;
    canvas.drawRRect(
      RRect.fromLTRBR(x - 1.5, 0, x + 1.5, h, const Radius.circular(1.5)),
      Paint()..color = cs.surface,
    );
  }

  @override
  bool shouldRepaint(_TrackPainter o) =>
      o.hours != hours ||
      o.goal != goal ||
      o.end != end ||
      o.selected != selected ||
      o.cs != cs ||
      o.cb != cb ||
      o.style != style;
}

/// A thin band with each stage as wide as the hours spent in it.
class StageBand extends StatelessWidget {
  const StageBand({
    super.key,
    required this.hours,
    this.height = 6,
    this.daniel = false,
  });

  /// Hours per stage, as from [hoursPerStage].
  final List<double> hours;
  final double height;

  /// A Daniel fast, which has no stages: its own colour, end to end.
  final bool daniel;

  @override
  Widget build(BuildContext context) => daniel
      ? CustomPaint(
          size: Size(double.infinity, height),
          painter: _DayPainter(
            1,
            1,
            height,
            Theme.of(context).colorScheme,
            colourBlind,
            barStyle,
            bare: true,
          ),
        )
      : CustomPaint(
          size: Size(double.infinity, height),
          painter: _BandPainter(
            hours,
            height,
            Theme.of(context).colorScheme,
            colourBlind,
          ),
        );
}

class _BandPainter extends CustomPainter {
  _BandPainter(this.hours, this.h, this.cs, this.cb);

  final List<double> hours;
  final double h;
  final ColorScheme cs;
  final bool cb;

  @override
  void paint(Canvas canvas, Size size) {
    final total = hours.fold(0.0, (a, b) => a + b);
    if (barStyle == BarStyle.dithered) {
      // Pixels dithering from stage to stage. A point along the band is
      // [at] hours into stage i, so it dithers as the timer's bar does.
      final bar = RRect.fromLTRBR(0, 0, size.width, h, Radius.circular(h / 2));
      final rows = math.max(1, (h / 2).round());
      final px = h / rows;
      final paint = Paint();
      canvas.save();
      canvas.clipRRect(bar);
      for (var c = 0; c * px < size.width; c++) {
        var at = (c + 0.5) * px / size.width * total;
        var hr = 0.0;
        for (var i = 0; i < hours.length; i++) {
          if (at < hours[i] || i == hours.length - 1) {
            hr = stages[i].startH + at;
            break;
          }
          at -= hours[i];
        }
        for (var r = 0; r < rows; r++) {
          paint.color = total > 0
              ? ditherColor(hr, c, r)
              : cs.surfaceContainerHighest;
          canvas.drawRect(
            Rect.fromLTWH(c * px, r * px, px + 0.5, px + 0.5),
            paint,
          );
        }
      }
      canvas.restore();
      return;
    }
    if (barStyle == BarStyle.gradient && total > 0) {
      // Each stage's colour at the middle of its stretch, blending into
      // the next, as on the timer's bar.
      final colors = <Color>[], stops = <double>[];
      var at = 0.0;
      for (var i = 0; i < hours.length; i++) {
        if (hours[i] <= 0) continue;
        colors.add(stages[i].color);
        stops.add((at + hours[i] / 2) / total);
        at += hours[i];
      }
      if (colors.length == 1) {
        colors.add(colors.first);
        stops
          ..clear()
          ..addAll([0, 1]);
      }
      final rect = Offset.zero & Size(size.width, h);
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, Radius.circular(h / 2)),
        Paint()
          ..shader = LinearGradient(
            colors: colors,
            stops: stops,
          ).createShader(rect),
      );
      return;
    }
    if (barStyle == BarStyle.plain || barStyle == BarStyle.gradient) {
      // Solid segments, one per stage. Gradient comes here only when the
      // band is empty, to draw it grey.
      final bar = RRect.fromLTRBR(0, 0, size.width, h, Radius.circular(h / 2));
      canvas.save();
      canvas.clipRRect(bar);
      canvas.drawRect(
        Offset.zero & Size(size.width, h),
        Paint()..color = cs.surfaceContainerHighest,
      );
      var x = 0.0;
      for (var i = 0; total > 0 && i < hours.length; i++) {
        if (hours[i] <= 0) continue;
        final w = hours[i] / total * size.width;
        canvas.drawRect(
          Rect.fromLTWH(x, 0, w, h),
          Paint()..color = stages[i].color,
        );
        if (x > 0) {
          canvas.drawRect(
            Rect.fromLTWH(x - 0.5, 0, 1, h),
            Paint()..color = cs.surface.withValues(alpha: 0.7),
          );
        }
        x += w;
      }
      canvas.restore();
      return;
    }
    // The same dots as the timer's bar: each column takes the colour of the
    // stage it falls in, grey when the band is empty.
    final pitch = h / math.max(1, (h / 3).round());
    final dot = Paint();
    final ys = dotCentres(h, pitch);
    for (final x in dotCentres(size.width, pitch)) {
      var color = cs.surfaceContainerHighest;
      if (total > 0) {
        var at = x / size.width * total;
        for (var i = 0; i < hours.length; i++) {
          if (at < hours[i] || i == hours.length - 1) {
            color = stages[i].color;
            break;
          }
          at -= hours[i];
        }
      }
      dot.color = color;
      for (final y in ys) {
        canvas.drawCircle(Offset(x, y), pitch * 0.42, dot);
      }
    }
  }

  @override
  bool shouldRepaint(_BandPainter o) => true;
}

/// A small line chart of an estimate over the fast, solid up to now.
class MiniChart extends StatefulWidget {
  const MiniChart({
    super.key,
    required this.title,
    required this.value,
    required this.f,
    required this.hours,
    required this.range,
    this.fill = false,
    this.zeroBase = true,
    this.bands = true,
    this.swap,
    this.onSwap,
    this.daniel = false,
  });

  /// A Daniel fast: one colour deepening along the chart, no stage bands,
  /// and the axis in days.
  final bool daniel;

  /// Scale from zero; false scales to the curve's own range, for values
  /// that change by fractions (body fat %).
  final bool zeroBase;

  /// Faint stage bands behind the curve.
  final bool bands;

  /// Label of the other view, shown as a small button by the title.
  final String? swap;
  final VoidCallback? onSwap;

  final String title;

  /// The figure at a given hour.
  final String Function(double h) value;
  final double Function(double h) f;
  final double hours;
  final double range;

  /// Stretch the chart to the height given. When space is short the axis
  /// labels go; the graph always stays.
  final bool fill;

  @override
  State<MiniChart> createState() => _MiniChartState();
}

/// Tap or drag along a graph to read the figure at that hour. It goes back
/// to now a few seconds after the finger lifts.
class _MiniChartState extends State<MiniChart> {
  double? _at;
  Timer? _clear;

  @override
  void dispose() {
    _clear?.cancel();
    super.dispose();
  }

  void _pick(double dx, double width) {
    _clear?.cancel();
    final hr = (dx / width * widget.range).clamp(0.0, widget.range);
    setState(() => _at = hr);
  }

  void _release() {
    _clear?.cancel();
    _clear = Timer(const Duration(seconds: 4), () {
      if (mounted) setState(() => _at = null);
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.fill) return _body(context, true, false);
    return LayoutBuilder(
      builder: (context, box) =>
          ClipRect(child: _body(context, box.maxHeight >= 120, true)),
    );
  }

  Widget _body(BuildContext context, bool axis, bool stretch) {
    final w = widget;
    final l = L.of(context);
    final cs = Theme.of(context).colorScheme;
    final at = _at;
    final graph = LayoutBuilder(
      builder: (context, box) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (d) => _pick(d.localPosition.dx, box.maxWidth),
        onTapUp: (_) => _release(),
        onHorizontalDragStart: (d) => _pick(d.localPosition.dx, box.maxWidth),
        onHorizontalDragUpdate: (d) => _pick(d.localPosition.dx, box.maxWidth),
        onHorizontalDragEnd: (_) => _release(),
        child: CustomPaint(
          size: Size.infinite,
          painter: _ChartPainter(
            w.f,
            w.hours,
            w.range,
            cs,
            w.zeroBase,
            w.bands,
            at,
            colourBlind,
            barStyle,
            w.daniel,
          ),
        ),
      ),
    );
    final figure = TextStyle(
      fontSize: 20,
      fontWeight: FontWeight.w500,
      fontFeatures: tabular,
      color: cs.onSurface,
    );
    return Panel(
      padding: 12,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    w.title,
                    maxLines: 1,
                    style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant),
                  ),
                ),
              ),
              if (w.swap != null) ...[
                const SizedBox(width: 4),
                _SwapPill(w.swap!, w.onSwap),
              ],
            ],
          ),
          const SizedBox(height: 4),
          // Sized from the widest figure on the chart and the longest hour
          // label, so the scale stays put while a finger drags along it.
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                _Fixed(
                  _widest(),
                  Text(w.value(at ?? w.hours), maxLines: 1, style: figure),
                  figure,
                ),
                const SizedBox(width: 6),
                _Fixed(
                  l.chartAt(l.durationHoursMinutes('000', '00')),
                  Text(
                    at == null
                        ? ''
                        : l.chartAt(
                            w.daniel ? _dayLabel(l, at) : _hourLabel(l, at),
                          ),
                    style: TextStyle(
                      fontSize: 12,
                      fontFeatures: tabular,
                      color: cs.primary,
                    ),
                  ),
                  const TextStyle(fontSize: 12, fontFeatures: tabular),
                ),
              ],
            ),
          ),
          SizedBox(height: axis ? 12 : 8),
          if (stretch)
            Expanded(child: graph)
          else
            SizedBox(height: 88, child: graph),
          if (axis) ...[
            const SizedBox(height: 4),
            Row(
              children: [
                Text(
                  w.daniel ? l.dayNumber(0) : l.durationHours('0'),
                  style: TextStyle(fontSize: 11, color: cs.outline),
                ),
                const Spacer(),
                Text(
                  w.daniel
                      ? l.dayNumber((w.range / 24).round())
                      : l.durationHours('${w.range.round()}'),
                  style: TextStyle(fontSize: 11, color: cs.outline),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  /// The longest figure the chart shows anywhere along its range.
  String _widest() {
    var best = widget.value(widget.hours);
    for (var i = 0; i <= 48; i++) {
      final v = widget.value(widget.range * i / 48);
      if (v.length > best.length) best = v;
    }
    return best;
  }

  /// Day 3, 14h.
  static String _dayLabel(L l, double h) {
    final d = (h / 24).floor(), r = (h - d * 24).round();
    return r == 0 || r == 24
        ? l.chartDay((h / 24).round())
        : l.chartDayHours(d, '$r');
  }

  static String _hourLabel(L l, double h) {
    final m = (h * 60).round();
    if (m < 60) return l.durationMinutes('$m');
    if (m % 60 == 0 || h >= 24) return l.durationHours('${(m / 60).round()}');
    return l.durationHoursMinutes('${m ~/ 60}', '${m % 60}');
  }
}

/// [child] in the space [template] would take in [style], so text that
/// changes keeps one width.
class _Fixed extends StatelessWidget {
  const _Fixed(this.template, this.child, this.style);

  final String template;
  final Widget child;
  final TextStyle style;

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      Opacity(opacity: 0, child: Text(template, maxLines: 1, style: style)),
      Positioned.fill(child: child),
    ],
  );
}

class _ChartPainter extends CustomPainter {
  _ChartPainter(
    this.f,
    this.hours,
    this.range,
    this.cs,
    this.zeroBase,
    this.bands,
    this.at,
    this.cb,
    this.style,
    this.daniel,
  );

  final double Function(double) f;
  final double hours, range;
  final ColorScheme cs;
  final bool zeroBase, bands;

  /// The hour picked by touch, marked with a line and a dot.
  final double? at;

  /// The colour-blind palette is on, so stage colours repaint when it
  /// changes.
  final bool cb;

  final BarStyle style;
  final bool daniel;

  @override
  void paint(Canvas canvas, Size size) {
    const n = 96;
    final ys = [for (var i = 0; i <= n; i++) f(range * i / n)];
    var hi = ys.reduce(math.max), lo = 0.0;
    if (zeroBase) {
      hi *= 1.1;
    } else {
      lo = ys.reduce(math.min);
      final pad = math.max((hi - lo) * 0.1, 1e-6);
      hi += pad;
      lo -= pad;
    }
    if (hi <= lo) return;
    Offset p(double hr, double v) => Offset(
      hr / range * size.width,
      size.height - (v - lo) / (hi - lo) * size.height,
    );

    if (!bands) {
      _plain(canvas, size, p, n, ys);
    } else if (style == BarStyle.gradient || style == BarStyle.plain) {
      _line(canvas, size, p, n, ys);
    } else {
      canvas.save();
      canvas.clipRRect(_corners(size));
      _cells(canvas, size, p);
      canvas.restore();
    }

    // Now: a ring on the curve in the current stage's colour.
    if (hours > 0 && hours <= range) {
      final o = p(hours, f(hours));
      canvas
        ..drawCircle(o, 4.5, Paint()..color = cs.surfaceContainerLow)
        ..drawCircle(
          o,
          3.5,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2
            ..color = !bands
                ? cs.onSurface
                : daniel
                ? danielAt(hours / range)
                : style == BarStyle.gradient
                ? trackColor(hours)
                : stageColorAt(hours),
        );
    }
    _mark(canvas, size, p);
  }

  /// Dots or dithered pixels.
  void _cells(Canvas canvas, Size size, Offset Function(double, double) p) {
    // In each column, the cells under the curve are lit; the rest are left
    // empty. Up to now they take the stage colour of that hour, the top one
    // solid so the curve reads as a line. Ahead of now only the top one
    // is lit, in grey.
    final dither = style == BarStyle.dithered;
    const pitch = 3.0, r = 1.2;
    final rows = dotCentres(size.height, pitch);
    var col = -1;
    final dot = Paint();
    final grey = cs.onSurfaceVariant.withValues(alpha: 0.35);
    for (final x in dotCentres(size.width, pitch)) {
      col++;
      final hr = x / size.width * range;
      final curve = p(hr, f(hr)).dy;
      final done = hours > 0 && hr <= hours;
      final lit = [for (final y in rows) y + pitch / 2 > curve];
      final top = lit.indexOf(true);
      for (var k = 0; k < rows.length; k++) {
        // Ahead of now only the curve shows, as the line chart's does.
        if (!lit[k] || (!done && k != top)) continue;
        final stage = daniel
            ? (dither ? danielDither(hr / range, col, k) : danielAt(hr / range))
            : dither
            ? ditherColor(hr, col, k)
            : stageColorAt(hr);
        dot.color = !done
            ? grey
            : k == top
            ? stage
            : stage.withValues(alpha: 0.7);
        if (dither) {
          // Solid, so overlapping pixel edges never show as a grid.
          dot.color = Color.alphaBlend(dot.color, cs.surfaceContainerLow);
          canvas.drawRect(
            Rect.fromCenter(
              center: Offset(x, rows[k]),
              width: pitch + 0.5,
              height: pitch + 0.5,
            ),
            dot,
          );
        } else {
          canvas.drawCircle(Offset(x, rows[k]), r, dot);
        }
      }
    }
  }

  /// The plot area, its corners slightly rounded. Fills are clipped to it;
  /// the curves are not, so a line starting in a corner keeps its end.
  static RRect _corners(Size size) =>
      RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(6));

  /// With stages off on graphs: the curve alone, faint ahead of now.
  void _plain(
    Canvas canvas,
    Size size,
    Offset Function(double, double) p,
    int n,
    List<double> ys,
  ) {
    final now = hours <= 0 ? 0.0 : math.min(hours, range);
    final ahead = Path(), done = Path();
    for (var i = 0; i <= n; i++) {
      final hr = range * i / n;
      final o = p(hr, ys[i]);
      i == 0 ? ahead.moveTo(o.dx, o.dy) : ahead.lineTo(o.dx, o.dy);
    }
    canvas.drawPath(
      ahead,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = cs.outline.withValues(alpha: 0.5),
    );
    if (now <= 0) return;
    final steps = math.max(2, (n * now / range).ceil());
    for (var i = 0; i <= steps; i++) {
      final hr = now * i / steps;
      final o = p(hr, f(hr));
      i == 0 ? done.moveTo(o.dx, o.dy) : done.lineTo(o.dx, o.dy);
    }
    canvas.drawPath(
      done,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeJoin = StrokeJoin.round
        ..color = cs.onSurface,
    );
  }

  /// The line chart: the whole curve faint, and the part already fasted in
  /// the bar's colours, filled below, blending across stages.
  void _line(
    Canvas canvas,
    Size size,
    Offset Function(double, double) p,
    int n,
    List<double> ys,
  ) {
    canvas.save();
    canvas.clipRRect(_corners(size));
    final grid = Paint()
      ..color = cs.outlineVariant
      ..strokeWidth = 1;
    for (final g in [0.0, 0.5, 1.0]) {
      final y = size.height * g;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }
    canvas.restore();

    final all = Path()..moveTo(p(0, ys[0]).dx, p(0, ys[0]).dy);
    for (var i = 1; i <= n; i++) {
      final o = p(range * i / n, ys[i]);
      all.lineTo(o.dx, o.dy);
    }
    canvas.drawPath(
      all,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = cs.outline.withValues(alpha: 0.5),
    );

    if (hours <= 0) return;
    final now = math.min(hours, range);
    final steps = math.max(2, (n * now / range).ceil());
    final done = Path()..moveTo(0, size.height);
    final line = Path();
    for (var i = 0; i <= steps; i++) {
      final hr = now * i / steps;
      final o = p(hr, f(hr));
      done.lineTo(o.dx, o.dy);
      i == 0 ? line.moveTo(o.dx, o.dy) : line.lineTo(o.dx, o.dy);
    }
    final end = p(now, f(now));
    done
      ..lineTo(end.dx, size.height)
      ..close();
    final (colors, stops) = daniel
        ? (
            style == BarStyle.plain
                ? [danielColor, danielColor]
                : [danielLight, danielColor],
            [0.0, 1.0],
          )
        : style == BarStyle.plain
        ? _segments(range)
        : trackGradient(range);
    final rect = Offset.zero & size;
    canvas.save();
    canvas.clipRRect(_corners(size));
    canvas.drawPath(
      done,
      Paint()
        ..shader = LinearGradient(
          colors: [for (final c in colors) c.withValues(alpha: 0.16)],
          stops: stops,
        ).createShader(rect),
    );
    canvas.restore();
    canvas.drawPath(
      line,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeJoin = StrokeJoin.round
        ..shader = LinearGradient(
          colors: colors,
          stops: stops,
        ).createShader(rect),
    );
  }

  void _mark(Canvas canvas, Size size, Offset Function(double, double) p) {
    final t = at;
    if (t == null) return;
    final o = p(t, f(t));
    canvas
      ..drawLine(
        Offset(o.dx, 0),
        Offset(o.dx, size.height),
        Paint()
          ..color = cs.onSurface.withValues(alpha: 0.5)
          ..strokeWidth = 1,
      )
      ..drawCircle(o, 5, Paint()..color = cs.surface)
      ..drawCircle(
        o,
        4,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = cs.onSurface,
      );
  }

  /// Hard-edged stage colours over [range] hours: the line changes colour
  /// at each boundary instead of blending.
  static (List<Color>, List<double>) _segments(double range) {
    final colors = <Color>[], stops = <double>[];
    for (var i = 0; i < stages.length && stages[i].startH < range; i++) {
      final a = stages[i].startH / range;
      final b = math.min(stageEnd(i), range) / range;
      colors.addAll([stages[i].color, stages[i].color]);
      stops.addAll([a, b]);
    }
    return (colors, stops);
  }

  @override
  bool shouldRepaint(_ChartPainter o) =>
      o.hours != hours ||
      o.range != range ||
      o.cs != cs ||
      o.f != f ||
      o.zeroBase != zeroBase ||
      o.bands != bands ||
      o.at != at ||
      o.cb != cb ||
      o.style != style ||
      o.daniel != daniel;
}

/// A small outlined button naming the chart's other view.
class _SwapPill extends StatelessWidget {
  const _SwapPill(this.text, this.onTap);

  final String text;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      label: L.of(context).chartShow(text),
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(6),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: cs.outlineVariant),
          ),
          child: Text(
            text,
            maxLines: 1,
            style: TextStyle(fontSize: 10, color: cs.onSurfaceVariant),
          ),
        ),
      ),
    );
  }
}

/// Past 72 hours: a dark red background that pulses, with WARNING written
/// across it in slanted rows that scroll, each the other way from the one
/// above, behind all content. One pulse every two seconds; still when the
/// system asks for reduced motion.
class WarningBackground extends StatefulWidget {
  const WarningBackground({super.key});

  @override
  State<WarningBackground> createState() => _WarningBackgroundState();
}

class _WarningBackgroundState extends State<WarningBackground>
    with TickerProviderStateMixin {
  late final _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1000),
  );

  /// One word's width of scrolling, then round again.
  late final _scroll = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 4),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _c
        ..stop()
        ..value = 0.5;
      _scroll.stop();
    } else if (!_c.isAnimating) {
      _c.repeat(reverse: true);
      _scroll.repeat();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: AnimatedBuilder(
      animation: Listenable.merge([_c, _scroll]),
      builder: (_, _) => CustomPaint(
        size: Size.infinite,
        painter: _WarningPainter(
          Curves.easeInOut.transform(_c.value),
          _scroll.value,
        ),
      ),
    ),
  );
}

class _WarningPainter extends CustomPainter {
  _WarningPainter(this.t, this.scroll);

  final double t;

  /// How far the rows have scrolled, 0 to 1 of a word's width.
  final double scroll;

  static const _low = Color(0xFF110708);
  static const _high = Color(0xFF3A0D12);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = Color.lerp(_low, _high, t)!,
    );
    final tp = TextPainter(
      text: TextSpan(
        text: deviceL.warningWord,
        style: TextStyle(
          fontSize: 28,
          fontWeight: FontWeight.w600,
          letterSpacing: 2,
          color: warningRed.withValues(alpha: 0.16 + 0.24 * t),
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.rotate(-math.pi / 9);
    final reach = size.longestSide;
    final dx = tp.width + 40, dy = tp.height + 48;
    var row = 0;
    for (var y = -reach; y < reach; y += dy, row++) {
      // Even rows run one way along the slant, odd rows the other.
      final shift = row.isEven ? scroll * dx : dx / 2 - scroll * dx;
      for (var x = -reach - dx + shift; x < reach; x += dx) {
        tp.paint(canvas, Offset(x, y));
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_WarningPainter o) => o.t != t || o.scroll != scroll;
}

/// Date then time, never later than now.
Future<DateTime?> pickDateTime(BuildContext context, DateTime initial) async {
  final now = DateTime.now();
  final d = await showDatePicker(
    context: context,
    initialDate: initial.isAfter(now) ? now : initial,
    firstDate: initial.isBefore(now.subtract(const Duration(days: 60)))
        ? initial
        : now.subtract(const Duration(days: 60)),
    lastDate: now,
  );
  if (d == null || !context.mounted) return null;
  final t = await showTimePicker(
    context: context,
    initialTime: TimeOfDay.fromDateTime(initial),
  );
  if (t == null) return null;
  final r = DateTime(d.year, d.month, d.day, t.hour, t.minute);
  return r.isAfter(now) ? now : r;
}

/// A notice whose "I understand" button unlocks after five seconds. Pops
/// true when understood, false when cancelled (only if [cancel] is set).
class WaitDialog extends StatefulWidget {
  const WaitDialog({
    super.key,
    required this.title,
    required this.text,
    this.cancel = false,
  });

  final String title;
  final String text;
  final bool cancel;

  @override
  State<WaitDialog> createState() => _WaitDialogState();
}

class _WaitDialogState extends State<WaitDialog> {
  int _wait = 5;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      setState(() => _wait--);
      if (_wait == 0) t.cancel();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    return PopScope(
      canPop: widget.cancel,
      child: AlertDialog(
        title: Text(widget.title),
        content: Text(widget.text),
        actions: [
          SizedBox(
            width: double.infinity,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                FilledButton(
                  onPressed: _wait > 0
                      ? null
                      : () => Navigator.pop(context, true),
                  child: Text(
                    _wait > 0 ? l.waitUnderstandCount(_wait) : l.waitUnderstand,
                  ),
                ),
                if (widget.cancel) ...[
                  const SizedBox(height: 8),
                  OutlinedButton(
                    onPressed: () => Navigator.pop(context, false),
                    child: Text(l.cancel),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The Daniel fast's bar: days along it, filled up to now, the green
/// deepening towards the goal. A pointer marks now.
class DayTrack extends StatelessWidget {
  const DayTrack({
    super.key,
    required this.hours,
    required this.end,
    this.height = 28,
  });

  final double hours;

  /// Hours the bar spans.
  final double end;
  final double height;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => CustomPaint(
      size: Size(box.maxWidth, height + 22 + _DayPainter.top),
      painter: _DayPainter(
        hours,
        end,
        height,
        Theme.of(context).colorScheme,
        colourBlind,
        barStyle,
      ),
    ),
  );
}

class _DayPainter extends CustomPainter {
  _DayPainter(
    this.hours,
    this.end,
    this.h,
    this.cs,
    this.cb,
    this.style, {
    this.bare = false,
  });

  static const top = 10.0;

  final double hours, end, h;
  final ColorScheme cs;
  final bool cb;
  final BarStyle style;

  /// Just the strip, as in the log.
  final bool bare;

  @override
  void paint(Canvas canvas, Size size) {
    if (!bare) canvas.translate(0, top);
    final w = size.width;
    double xAt(double hr) => hr.clamp(0.0, end) / end * w;
    final r = bare ? h / 2 : h / 3;
    final bar = RRect.fromLTRBR(0, 0, w, h, Radius.circular(r));
    final now = xAt(hours);

    // Ahead of now: the colour mixed with the background, so overlapping
    // cells never show as a grid.
    Color faint(Color c) =>
        Color.alphaBlend(c.withValues(alpha: 0.28), cs.surface);

    canvas.save();
    canvas.clipRRect(bar);
    switch (style) {
      case BarStyle.dots:
        final pitch = h / math.max(1, (h / 7).round());
        final paint = Paint();
        for (final x in dotCentres(w, pitch)) {
          final c = danielAt(x / w);
          paint.color = x <= now ? c : faint(c);
          for (final y in dotCentres(h, pitch)) {
            canvas.drawCircle(Offset(x, y), pitch * 0.42, paint);
          }
        }
      case BarStyle.dithered:
        final rows = math.max(1, (h / 3.5).round());
        final px = h / rows;
        final paint = Paint();
        for (var c = 0; c * px < w; c++) {
          final t = (c + 0.5) * px / w;
          for (var k = 0; k < rows; k++) {
            final col = danielDither(t, c, k);
            paint.color = t * w <= now ? col : faint(col);
            canvas.drawRect(
              Rect.fromLTWH(c * px, k * px, px + 0.5, px + 0.5),
              paint,
            );
          }
        }
      case BarStyle.plain:
        canvas.drawRect(
          Offset.zero & Size(w, h),
          Paint()..color = faint(danielColor),
        );
        canvas.drawRect(
          Rect.fromLTRB(0, 0, now, h),
          Paint()..color = danielColor,
        );
      case BarStyle.gradient:
        final rect = Offset.zero & Size(w, h);
        canvas.drawRect(
          rect,
          Paint()
            ..shader = LinearGradient(
              colors: [faint(danielLight), faint(danielColor)],
            ).createShader(rect),
        );
        canvas.drawRect(
          Rect.fromLTRB(0, 0, now, h),
          Paint()
            ..shader = LinearGradient(colors: [danielLight, danielColor])
                .createShader(rect),
        );
    }
    canvas.restore();
    if (bare) return;

    // A cut at now, and a pointer above it.
    if (hours > 0 && hours < end) {
      final x = now.clamp(1.5, w - 1.5);
      canvas.drawRRect(
        RRect.fromLTRBR(x - 1.5, 0, x + 1.5, h, const Radius.circular(1.5)),
        Paint()..color = cs.surface,
      );
    }
    if (hours > 0) {
      final px = now.clamp(6.0, w - 6.0);
      canvas.drawPath(
        Path()
          ..moveTo(px - 6, -top)
          ..lineTo(px + 6, -top)
          ..lineTo(px, -2)
          ..close(),
        Paint()..color = cs.onSurface,
      );
    }

    // Day marks each week.
    final label = TextStyle(
      fontSize: 11,
      color: cs.onSurfaceVariant,
      fontFeatures: tabular,
    );
    final days = (end / 24).round();
    for (var d = 0; d <= days; d += 7) {
      final tp = TextPainter(
        text: TextSpan(
          text: d == 0 ? deviceL.dayNumber(0) : '$d',
          style: label,
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final x = d == 0
          ? 0.0
          : math.min(xAt(d * 24.0) - tp.width / 2, w - tp.width);
      tp.paint(canvas, Offset(x, h + 6));
    }
  }

  @override
  bool shouldRepaint(_DayPainter o) =>
      o.hours != hours ||
      o.end != end ||
      o.h != h ||
      o.cs != cs ||
      o.cb != cb ||
      o.style != style;
}

/// [text] (digits, colons and a point) drawn in [font], [height] tall. Every
/// digit takes the same width, so the clock never shifts as it runs.
class ClockText extends StatelessWidget {
  const ClockText(
    this.text, {
    super.key,
    required this.height,
    required this.color,
    required this.font,
  });

  final String text;
  final double height;
  final Color color;
  final TimerFont font;

  @override
  Widget build(BuildContext context) {
    final p = _ClockPainter(text, height, color, font);
    return Semantics(
      label: text,
      child: CustomPaint(size: Size(p.width, height), painter: p),
    );
  }
}

/// 5×7 dot glyphs, top row first.
const _dotGlyphs = <String, List<String>>{
  '0': [' ### ', '#   #', '#   #', '#   #', '#   #', '#   #', ' ### '],
  '1': ['  #  ', ' ##  ', '  #  ', '  #  ', '  #  ', '  #  ', ' ### '],
  '2': [' ### ', '#   #', '    #', '   # ', '  #  ', ' #   ', '#####'],
  '3': ['#####', '   # ', '  #  ', '   # ', '    #', '#   #', ' ### '],
  '4': ['   # ', '  ## ', ' # # ', '#  # ', '#####', '   # ', '   # '],
  '5': ['#####', '#    ', '#### ', '    #', '    #', '#   #', ' ### '],
  '6': ['  ## ', ' #   ', '#    ', '#### ', '#   #', '#   #', ' ### '],
  '7': ['#####', '    #', '   # ', '  #  ', ' #   ', ' #   ', ' #   '],
  '8': [' ### ', '#   #', '#   #', ' ### ', '#   #', '#   #', ' ### '],
  '9': [' ### ', '#   #', '#   #', ' ####', '    #', '   # ', ' ##  '],
  ':': [' ', ' ', '#', ' ', '#', ' ', ' '],
  '.': [' ', ' ', ' ', ' ', ' ', ' ', '#'],
};

/// Segments lit for each digit: top, top right, bottom right, bottom,
/// bottom left, top left, middle.
const _segments = <String, String>{
  '0': 'abcdef',
  '1': 'bc',
  '2': 'abged',
  '3': 'abgcd',
  '4': 'fgbc',
  '5': 'afgcd',
  '6': 'afgedc',
  '7': 'abc',
  '8': 'abcdefg',
  '9': 'abcdfg',
};

class _ClockPainter extends CustomPainter {
  _ClockPainter(this.text, this.h, this.color, this.font);

  final String text;
  final double h;
  final Color color;
  final TimerFont font;

  double get _pitch => h / 7;

  double _advance(String c) => switch (font) {
    TimerFont.dots => (c == ':' || c == '.' ? 2 : 6) * _pitch,
    _ => c == ':' || c == '.' ? h * 0.28 : h * 0.74,
  };

  double get width =>
      text.split('').fold(0.0, (a, c) => a + _advance(c)) -
      (font == TimerFont.dots ? _pitch : h * 0.08);

  @override
  void paint(Canvas canvas, Size size) {
    final on = Paint()..color = color;
    final off = Paint()..color = color.withValues(alpha: 0.06);
    var x = 0.0;
    for (final c in text.split('')) {
      if (font == TimerFont.dots) {
        final g = _dotGlyphs[c];
        if (g != null) {
          for (var r = 0; r < 7; r++) {
            for (var k = 0; k < g[r].length; k++) {
              canvas.drawCircle(
                Offset(x + (k + 0.5) * _pitch, (r + 0.5) * _pitch),
                _pitch * 0.42,
                g[r][k] == '#' ? on : off,
              );
            }
          }
        }
      } else {
        _segment(canvas, c, x, on, off);
      }
      x += _advance(c);
    }
  }

  /// One seven-segment digit, or a colon or point, at [x].
  void _segment(Canvas canvas, String c, double x, Paint on, Paint off) {
    final t = h * 0.13, w = h * 0.64;
    if (c == ':' || c == '.') {
      final ys = c == ':' ? [h * 0.3, h * 0.7] : [h - t / 2];
      for (final y in ys) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset(x + t, y), width: t, height: t),
            Radius.circular(t / 4),
          ),
          on,
        );
      }
      return;
    }
    final lit = _segments[c] ?? '';
    // A bevelled bar from (x1, y1) to (x2, y2), horizontal or vertical.
    void bar(String id, double x1, double y1, double x2, double y2) {
      final across = y1 == y2;
      final g = t * 0.12;
      final path = across
          ? (Path()
              ..moveTo(x1 + g, y1)
              ..lineTo(x1 + g + t / 2, y1 - t / 2)
              ..lineTo(x2 - g - t / 2, y1 - t / 2)
              ..lineTo(x2 - g, y1)
              ..lineTo(x2 - g - t / 2, y1 + t / 2)
              ..lineTo(x1 + g + t / 2, y1 + t / 2)
              ..close())
          : (Path()
              ..moveTo(x1, y1 + g)
              ..lineTo(x1 + t / 2, y1 + g + t / 2)
              ..lineTo(x1 + t / 2, y2 - g - t / 2)
              ..lineTo(x1, y2 - g)
              ..lineTo(x1 - t / 2, y2 - g - t / 2)
              ..lineTo(x1 - t / 2, y1 + g + t / 2)
              ..close());
      canvas.drawPath(path, lit.contains(id) ? on : off);
    }

    final l = x + t / 2, r = x + w - t / 2;
    final top = t / 2, mid = h / 2, bot = h - t / 2;
    bar('a', l, top, r, top);
    bar('g', l, mid, r, mid);
    bar('d', l, bot, r, bot);
    bar('f', l, top, l, mid);
    bar('b', r, top, r, mid);
    bar('e', l, mid, l, bot);
    bar('c', r, mid, r, bot);
  }

  @override
  bool shouldRepaint(_ClockPainter o) =>
      o.text != text || o.h != h || o.color != color || o.font != font;
}

/// A button drawn like a stage tapped on the bar: a panel whose border
/// glows in [color]. The glow breathes slowly; it holds still when the
/// system asks for reduced motion.
class GlowButton extends StatefulWidget {
  const GlowButton({
    super.key,
    required this.label,
    required this.color,
    required this.onPressed,
  });

  final String label;
  final Color color;
  final VoidCallback onPressed;

  @override
  State<GlowButton> createState() => _GlowButtonState();
}

class _GlowButtonState extends State<GlowButton>
    with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _c
        ..stop()
        ..value = 1;
    } else if (!_c.isAnimating) {
      _c.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return AnimatedBuilder(
      animation: _c,
      builder: (context, child) {
        final glow = 0.35 + 0.65 * Curves.easeInOut.transform(_c.value);
        return Container(
          decoration: BoxDecoration(
            color: cs.surfaceContainerLow.withValues(alpha: panelAlpha),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: Color.lerp(cs.outlineVariant, widget.color, glow)!,
            ),
            boxShadow: [
              BoxShadow(
                color: widget.color.withValues(alpha: 0.45 * glow),
                blurRadius: 20,
                spreadRadius: 1,
              ),
            ],
          ),
          child: child,
        );
      },
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: widget.onPressed,
          child: SizedBox(
            height: 56,
            child: Center(
              child: Text(
                widget.label,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                  color: cs.onSurface,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
