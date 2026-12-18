import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'stages.dart';
import 'theme.dart';

/// Hours shown on a chart's axis: at least a day, past the goal and now.
double axisHours(double now, double? goal) {
  final want = math.max(24.0, math.max(goal ?? 0, now * 1.15));
  final step = want <= 48 ? 6 : (want <= 168 ? 24 : 72);
  return (want / step).ceil() * step.toDouble();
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
            ),
          ),
        );
      },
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
  );

  /// Room above the bar for the pointer.
  static const top = 10.0;

  final double hours;
  final double? goal;
  final double end;
  final int? selected;
  final double h;
  final ColorScheme cs;
  final bool cb;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.translate(0, top);
    final n = stages.length;
    final w = size.width;
    // Each stage's width matches how long it lasts.
    double xAt(double hr) => hr.clamp(0.0, end) / end * w;
    double left(int i) => xAt(stages[i].startH);
    double right(int i) => xAt(trackEnd(i));

    // One strip whose colours blend across each stage boundary. Faint ahead
    // of now, solid behind it.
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
      canvas.restore();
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
    // Now: a pointer above the bar and a cut through it, like a playhead.
    // The goal line has no pointer, so the two never read alike.
    if (hours > 0) {
      final x = xAt(hours).clamp(1.5, w - 1.5);
      canvas.drawRRect(
        RRect.fromLTRBR(x - 1.5, 0, x + 1.5, h, const Radius.circular(1.5)),
        Paint()..color = cs.surface,
      );
      final px = x.clamp(6.0, w - 6.0);
      canvas.drawPath(
        Path()
          ..moveTo(px - 6, -top)
          ..lineTo(px + 6, -top)
          ..lineTo(px, -2)
          ..close(),
        Paint()..color = cs.onSurface,
      );
    }

    final style = TextStyle(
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
        text: TextSpan(text: '${stages[i].startH.round()}h', style: style),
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

  @override
  bool shouldRepaint(_TrackPainter o) =>
      o.hours != hours ||
      o.goal != goal ||
      o.end != end ||
      o.selected != selected ||
      o.cs != cs ||
      o.cb != cb;
}

/// A thin band with each stage as wide as the hours spent in it.
class StageBand extends StatelessWidget {
  const StageBand({super.key, required this.hours, this.height = 6});

  /// Hours per stage, as from [hoursPerStage].
  final List<double> hours;
  final double height;

  @override
  Widget build(BuildContext context) => CustomPaint(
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
    final bar = RRect.fromLTRBR(0, 0, size.width, h, Radius.circular(h / 2));
    canvas.save();
    canvas.clipRRect(bar);
    canvas.drawRect(
      Offset.zero & Size(size.width, h),
      Paint()..color = cs.surfaceContainerHighest,
    );
    if (total > 0) {
      var x = 0.0;
      for (var i = 0; i < hours.length; i++) {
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
    }
    canvas.restore();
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
  });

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
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(w.value(at ?? w.hours), maxLines: 1, style: figure),
                if (at != null) ...[
                  const SizedBox(width: 6),
                  Text(
                    'at ${_hourLabel(at)}',
                    style: TextStyle(
                      fontSize: 12,
                      fontFeatures: tabular,
                      color: cs.primary,
                    ),
                  ),
                ],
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
                Text('0h', style: TextStyle(fontSize: 11, color: cs.outline)),
                const Spacer(),
                Text(
                  '${w.range.round()}h',
                  style: TextStyle(fontSize: 11, color: cs.outline),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  static String _hourLabel(double h) {
    final m = (h * 60).round();
    if (m < 60) return '${m}m';
    if (m % 60 == 0 || h >= 24) return '${(m / 60).round()}h';
    return '${m ~/ 60}h ${m % 60}m';
  }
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
  );

  final double Function(double) f;
  final double hours, range;
  final ColorScheme cs;
  final bool zeroBase, bands;

  /// The hour picked by touch, marked with a line and a dot.
  final double? at;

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

    // Faint stage bands behind the curve, in the bar's colours.
    for (var i = 0; bands && i < stages.length; i++) {
      final a = stages[i].startH, b = math.min(trackEnd(i), range);
      if (a >= range) break;
      canvas.drawRect(
        Rect.fromLTRB(
          a / range * size.width,
          0,
          b / range * size.width,
          size.height,
        ),
        Paint()..color = stages[i].color.withValues(alpha: 0.10),
      );
    }

    final grid = Paint()
      ..color = cs.outlineVariant
      ..strokeWidth = 1;
    for (final g in [0.0, 0.5, 1.0]) {
      final y = size.height * g;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }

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

    if (hours <= 0) return _mark(canvas, size, p);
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
    canvas.drawPath(done, Paint()..color = cs.primary.withValues(alpha: 0.12));
    canvas.drawPath(
      line,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeJoin = StrokeJoin.round
        ..color = cs.primary,
    );
    canvas.drawCircle(end, 3.5, Paint()..color = cs.primary);
    _mark(canvas, size, p);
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

  @override
  bool shouldRepaint(_ChartPainter o) =>
      o.hours != hours ||
      o.range != range ||
      o.cs != cs ||
      o.f != f ||
      o.zeroBase != zeroBase ||
      o.bands != bands ||
      o.at != at;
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
      label: 'Show $text',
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
/// across it, behind all content. One slow cycle every two seconds; steady
/// when the system asks for reduced motion.
class WarningBackground extends StatefulWidget {
  const WarningBackground({super.key});

  @override
  State<WarningBackground> createState() => _WarningBackgroundState();
}

class _WarningBackgroundState extends State<WarningBackground>
    with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1000),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _c
        ..stop()
        ..value = 0.5;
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
  Widget build(BuildContext context) => RepaintBoundary(
    child: AnimatedBuilder(
      animation: _c,
      builder: (_, _) => CustomPaint(
        size: Size.infinite,
        painter: _WarningPainter(Curves.easeInOut.transform(_c.value)),
      ),
    ),
  );
}

class _WarningPainter extends CustomPainter {
  _WarningPainter(this.t);

  final double t;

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
        text: 'WARNING',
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
      final shift = row.isEven ? 0.0 : dx / 2;
      for (var x = -reach - shift; x < reach; x += dx) {
        tp.paint(canvas, Offset(x, y));
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_WarningPainter o) => o.t != t;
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
                    _wait > 0 ? 'I understand ($_wait)' : 'I understand',
                  ),
                ),
                if (widget.cancel) ...[
                  const SizedBox(height: 8),
                  OutlinedButton(
                    onPressed: () => Navigator.pop(context, false),
                    child: const Text('Cancel'),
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
