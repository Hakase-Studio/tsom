import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../format.dart';
import '../model.dart';
import '../stages.dart';
import '../state.dart';
import '../theme.dart';
import '../widgets.dart';

class TimerScreen extends StatefulWidget {
  const TimerScreen({super.key, required this.state, this.band = false});

  final AppState state;

  /// Tablet: a full-width band across the top instead of a whole screen.
  final bool band;

  @override
  State<TimerScreen> createState() => _TimerScreenState();
}

class _TimerScreenState extends State<TimerScreen>
    with TickerProviderStateMixin {
  late final Ticker _ticker = createTicker((_) => _tick());

  /// Elapsed time, every frame.
  final _now = ValueNotifier(Duration.zero);

  /// Whole seconds, for things that need not redraw every frame.
  final _sec = ValueNotifier(0);

  /// A stage tapped on the bar, shown for ten seconds.
  int? _peek;
  late final AnimationController _peekAnim =
      AnimationController(vsync: this, duration: const Duration(seconds: 10))
        ..addStatusListener((st) {
          if (st == AnimationStatus.completed && mounted) {
            setState(() => _peek = null);
          }
        });

  String _preset = 'even';
  DateTime? _startAt;

  AppState get s => widget.state;

  @override
  void initState() {
    super.initState();
    s.addListener(_sync);
    _sync();
  }

  @override
  void dispose() {
    s.removeListener(_sync);
    _ticker.dispose();
    _peekAnim.dispose();
    super.dispose();
  }

  void _sync() {
    final on = s.active != null;
    if (on && !_ticker.isActive) _ticker.start();
    if (!on && _ticker.isActive) _ticker.stop();
    _tick();
  }

  /// Stage seen on the last tick, to buzz once when a new one starts.
  int? _seen;

  void _tick() {
    final e = s.elapsed;
    _now.value = e;
    if (e.inSeconds != _sec.value) {
      _sec.value = e.inSeconds;
      final st = s.active == null ? null : stageAt(e.inMilliseconds / 3600000);
      if (_seen != null && st != null && st > _seen!) {
        HapticFeedback.heavyImpact();
      }
      _seen = st;
    }
  }

  void _showStage(int i) {
    setState(() => _peek = i);
    _peekAnim.forward(from: 0);
  }

  /// Quick fade in, hold, fade out over the last second.
  static double _envelope(double t) =>
      t < 0.04 ? t / 0.04 : (t > 0.9 ? (1 - t) / 0.1 : 1.0);

  Widget _live(Widget Function(Duration e) b) =>
      ValueListenableBuilder(valueListenable: _now, builder: (_, e, _) => b(e));

  Widget _perSecond(Widget Function(double h) b) => ValueListenableBuilder(
    valueListenable: _sec,
    builder: (_, _, _) => b(_now.value.inMilliseconds / 3600000),
  );

  @override
  Widget build(BuildContext context) {
    final f = s.active;
    if (f != null) return _running(context, f);
    return widget.band ? _idleBand(context) : _idle(context);
  }

  /// Days, then the time within the day, on one line.
  Widget _bigClock(BuildContext context, Duration e, {bool muted = false}) {
    final cs = Theme.of(context).colorScheme;
    final (a, b) = clock(e);
    final days = dayLabel(e);
    final style = TextStyle(
      fontSize: 56,
      height: 1.1,
      fontWeight: FontWeight.w400,
      fontFeatures: tabular,
      color: muted ? cs.outline : cs.onSurface,
    );
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Text.rich(
        TextSpan(
          children: [
            if (days.isNotEmpty)
              TextSpan(
                text: '$days  ',
                style: style.copyWith(
                  fontSize: 24,
                  fontWeight: FontWeight.w500,
                ),
              ),
            TextSpan(text: a, style: style),
            TextSpan(
              text: b,
              style: style.copyWith(fontSize: 28, color: cs.outline),
            ),
          ],
        ),
      ),
    );
  }

  // Running ------------------------------------------------------------------

  Widget _running(BuildContext context, Fast f) {
    final cs = Theme.of(context).colorScheme;
    final goalH = f.goal == null ? null : f.goal!.inSeconds / 3600;
    final scale = MediaQuery.textScalerOf(context).scale(1);

    List<Widget> top() => [
      RepaintBoundary(child: _live((e) => _bigClock(context, e))),
      Center(
        child: InkWell(
          borderRadius: BorderRadius.circular(6),
          onTap: () => _editStart(context, f.start),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 8),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Started ${dateTime(f.start)}',
                  style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant),
                ),
                const SizedBox(width: 6),
                Icon(Icons.edit_outlined, size: 14, color: cs.outline),
              ],
            ),
          ),
        ),
      ),
      const SizedBox(height: 16),
      _perSecond(
        (h) => StageTrack(
          hours: h,
          goal: goalH,
          end: barEnd(h, goalH, beyond: s.beyondGoal),
          selected: _peek,
          onTap: _showStage,
        ),
      ),
      if (f.goal != null)
        Center(
          child: InkWell(
            borderRadius: BorderRadius.circular(6),
            onTap: () => _longerGoal(context, f),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 8),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _perSecond(
                    (_) => Text(
                      _goalProgress(f.goal!, _now.value),
                      style: TextStyle(
                        fontSize: 13,
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Icon(Icons.edit_outlined, size: 14, color: cs.outline),
                ],
              ),
            ),
          ),
        ),
      const SizedBox(height: 12),
      OutlinedButton(
        onPressed: () => _confirmEnd(context),
        child: const Text('End fast'),
      ),
      _perSecond(
        (h) => h >= 72
            ? const Padding(
                padding: EdgeInsets.only(top: 12),
                child: _Caution(),
              )
            : const SizedBox.shrink(),
      ),
    ];

    List<Widget> parts({required bool fill}) => [
      ...top(),
      const SizedBox(height: 20),
      const Label('Stage'),
      _perSecond((h) => _stageSection(context, stageAt(h))),
      const SizedBox(height: 16),
      if (fill)
        Expanded(
          child: Align(
            alignment: Alignment.topCenter,
            // Tall screens: charts stop growing at a comfortable size.
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 480),
              child: _perSecond((h) => _charts(context, h, goalH, true)),
            ),
          ),
        )
      else
        _perSecond((h) => _charts(context, h, goalH, false)),
    ];

    // Tablet band: timer and bar beside the stage, the four charts in a row.
    if (widget.band) {
      // End fast and the 72-hour caution sit under the stage card here, so
      // both halves of the band come out the same height.
      final t = top();
      final left = t.sublist(0, t.length - 3);
      final right = t.sublist(t.length - 3);
      return Padding(
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  flex: 3,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: left,
                  ),
                ),
                const SizedBox(width: 24),
                Expanded(
                  flex: 2,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Label('Stage'),
                      _perSecond((h) => _stageSection(context, stageAt(h))),
                      ...right,
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            _perSecond((h) => _charts(context, h, goalH, false, row: true)),
          ],
        ),
      );
    }

    // Everything on one screen; scroll when the screen is too short (small
    // phones, large text) or once the 72-hour caution takes up room.
    final caution = s.hours >= 72;
    return LayoutBuilder(
      builder: (context, box) => !caution && box.maxHeight >= 640 * scale
          ? Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: parts(fill: true),
              ),
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
              children: parts(fill: false),
            ),
    );
  }

  /// The current stage, with a tapped stage above it for a few seconds.
  Widget _stageSection(BuildContext context, int cur) {
    return AnimatedBuilder(
      animation: _peekAnim,
      builder: (context, _) {
        final a = _peekAnim.isAnimating ? _envelope(_peekAnim.value) : 0.0;
        final peek = _peek;
        final other = peek != null && peek != cur;
        return Column(
          children: [
            AnimatedSize(
              duration: const Duration(milliseconds: 300),
              curve: ease,
              alignment: Alignment.topCenter,
              child: other
                  ? Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Opacity(
                        opacity: a,
                        child: _StageCard(
                          i: peek,
                          glow: a,
                          status: _otherStatus(context, peek, cur),
                        ),
                      ),
                    )
                  : const SizedBox(width: double.infinity),
            ),
            _StageCard(
              i: cur,
              glow: peek == cur ? a : 0,
              status: RepaintBoundary(
                child: _live(
                  (e) => Text(
                    clockFull(
                      e -
                          Duration(
                            seconds: (stages[cur].startH * 3600).round(),
                          ),
                    ),
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      fontFeatures: tabular,
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _otherStatus(BuildContext context, int i, int cur) {
    final cs = Theme.of(context).colorScheme;
    final text = i < cur
        ? 'Passed · ${short(Duration(seconds: ((stageEnd(i) - stages[i].startH) * 3600).round()))}'
        : 'in ${short(Duration(seconds: (stages[i].startH * 3600).round()) - _now.value)}';
    return Text(
      text,
      style: TextStyle(
        fontSize: 14,
        fontFeatures: tabular,
        color: cs.onSurfaceVariant,
      ),
    );
  }

  Widget _charts(
    BuildContext context,
    double h,
    double? goalH,
    bool fill, {
    bool row = false,
  }) {
    final cs = Theme.of(context).colorScheme;
    if (!s.profile.complete) {
      final p = Panel(
        child: Text(
          'Add your details in Body to see estimates',
          style: TextStyle(fontSize: 14, color: cs.onSurfaceVariant),
        ),
      );
      return fill ? Align(alignment: Alignment.topCenter, child: p) : p;
    }
    final b = Body(s.profile);
    final range = axisHours(h, goalH);
    final imp = s.imperial;
    // Each pair is (main view, other view); the small button swaps them.
    Widget chart(
      String id,
      (String, String Function(double), double Function(double), bool) main,
      (String, String Function(double), double Function(double), bool) other, {
      String? mainShort,
    }) {
      final alt = s.chartAlt.contains(id);
      final (title, value, f, zero) = alt ? other : main;
      return MiniChart(
        title: title,
        value: value,
        f: f,
        zeroBase: zero,
        bands: s.graphStages,
        hours: h,
        range: range,
        fill: fill,
        swap: alt ? (mainShort ?? main.$1) : other.$1,
        onSwap: () => s.toggleChart(id),
      );
    }

    final charts = [
      chart(
        'glucose',
        ('Glucose used', (x) => mass(b.glucose(x), imp), b.glucose, true),
        ('Total kcal', (x) => '${thousands(b.kcal(x))} kcal', b.kcal, true),
        mainShort: 'Glucose',
      ),
      chart(
        'ketones',
        (
          'Ketones',
          (x) => '${b.ketones(x).toStringAsFixed(1)} mmol/L',
          b.ketones,
          true,
        ),
        (
          'Insulin',
          (x) => '${b.insulin(x).toStringAsFixed(1)} µIU/mL',
          b.insulin,
          true,
        ),
      ),
      chart(
        'fat',
        ('Fat burned', (x) => mass(b.fat(x), imp), b.fat, true),
        ('TBF %', (x) => '${b.tbf(x).toStringAsFixed(2)}%', b.tbf, false),
      ),
      chart(
        'weight',
        ('Weight lost', (x) => kgLb(b.weightLost(x), imp), b.weightLost, true),
        ('Sodium lost', (x) => mg(b.sodium(x)), b.sodium, true),
      ),
    ];
    if (row) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final (i, c) in charts.indexed) ...[
            if (i > 0) const SizedBox(width: 12),
            Expanded(child: c),
          ],
        ],
      );
    }
    Widget pair(Widget a, Widget c) {
      final r = Row(
        crossAxisAlignment: fill
            ? CrossAxisAlignment.stretch
            : CrossAxisAlignment.start,
        children: [
          Expanded(child: a),
          const SizedBox(width: 12),
          Expanded(child: c),
        ],
      );
      return fill ? Expanded(child: r) : r;
    }

    return Column(
      children: [
        pair(charts[0], charts[1]),
        const SizedBox(height: 12),
        pair(charts[2], charts[3]),
      ],
    );
  }

  String _goalText(Duration g) {
    if (g.inMinutes % 60 != 0) return short(g);
    if (g.inHours >= 48 && g.inHours % 24 == 0) return '${g.inDays} days';
    return '${g.inHours}h';
  }

  /// Seven days asks the user to confirm, after a short wait.
  Future<bool> _confirmSeven(BuildContext context) async =>
      await showDialog<bool>(
        context: context,
        builder: (_) => const WaitDialog(
          title: 'Seven days',
          text:
              'A seven-day fast is a serious undertaking. Talk to a '
              'doctor or other health professional before you start, '
              'and fast under their supervision.',
          cancel: true,
        ),
      ) ==
      true;

  /// Offers only goals longer than the current one.
  Future<void> _longerGoal(BuildContext context, Fast f) async {
    final options = [
      for (final p in presets)
        if (p.goal(f.start) == null || p.goal(f.start)! > f.goal!) p,
    ];
    final picked = await showModalBottomSheet<Preset>(
      context: context,
      showDragHandle: true,
      builder: (c) {
        final cs = Theme.of(c).colorScheme;
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(24, 0, 24, 8),
                child: Label('Longer goal'),
              ),
              for (final p in options)
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 24),
                  title: Text(p.name),
                  subtitle: p.ref == null ? null : Text(p.ref!),
                  trailing: Text(
                    p.goal(f.start) == null ? '' : _goalText(p.goal(f.start)!),
                    style: TextStyle(color: cs.onSurfaceVariant),
                  ),
                  onTap: () => Navigator.pop(c, p),
                ),
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );
    if (picked == null || !context.mounted) return;
    if (picked.id == 'seven' && !await _confirmSeven(context)) return;
    await s.setGoal(picked);
  }

  String _goalProgress(Duration goal, Duration e) => e >= goal
      ? 'Goal ${_goalText(goal)} reached ${short(e - goal)} ago'
      : 'Goal ${_goalText(goal)}, ${short(goal - e)} to go';

  Future<void> _confirmEnd(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('End fast?'),
        content: Text('${short(s.elapsed)} so far'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('End'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final long = s.elapsed >= const Duration(hours: 72);
    await s.end();
    if (!long || !context.mounted) return;
    await showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Break your fast gently'),
        content: const Text(
          'Start with small, light meals for the first few days. Eating '
          'normally straight after a long fast can be dangerous (refeeding '
          'syndrome). If you feel weak, short of breath or confused, get '
          'medical help.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  Future<void> _editStart(BuildContext context, DateTime current) async {
    final t = await pickDateTime(context, current);
    if (t != null) await s.setStart(t);
  }

  // Idle ---------------------------------------------------------------------

  /// Not-fasting screen in three parts: the clock, goal choice and start.
  (List<Widget>, List<Widget>, List<Widget>) _idleParts(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final last = s.history.firstOrNull;
    final at = _startAt ?? DateTime.now();
    return (
      [
        Text(
          'Not fasting',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 15, color: cs.onSurfaceVariant),
        ),
        const SizedBox(height: 8),
        _bigClock(context, Duration.zero, muted: true),
        if (last != null) ...[
          const SizedBox(height: 4),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Text(
              'Last fast ${short(last.lengthAt(last.end!))}, ended ${dateTime(last.end!)}',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant),
            ),
          ),
        ],
      ],
      [
        const Label('Goal'),
        Panel(
          padding: 4,
          child: Column(
            children: [for (final p in presets) _presetRow(context, p, at)],
          ),
        ),
      ],
      [
        const Label('Start'),
        // Now by default, kept current; tap to set an earlier time.
        StreamBuilder<void>(
          stream: Stream.periodic(const Duration(seconds: 15)),
          builder: (context, _) {
            final t = _startAt ?? DateTime.now();
            return Panel(
              padding: 0,
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () async {
                  final v = await pickDateTime(context, t);
                  if (v == null) return;
                  // Within a minute of now counts as now.
                  final now = DateTime.now();
                  setState(
                    () => _startAt = now.difference(v).inMinutes < 1 ? null : v,
                  );
                },
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          dateTime(t),
                          style: TextStyle(
                            fontSize: 15,
                            fontFeatures: tabular,
                            color: cs.onSurface,
                          ),
                        ),
                      ),
                      if (_startAt != null)
                        IconButton(
                          tooltip: 'Back to now',
                          visualDensity: VisualDensity.compact,
                          icon: Icon(Icons.close, size: 18, color: cs.outline),
                          onPressed: () => setState(() => _startAt = null),
                        )
                      else
                        Padding(
                          padding: const EdgeInsets.all(8),
                          child: Icon(
                            Icons.edit_outlined,
                            size: 18,
                            color: cs.outline,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 32),
        FilledButton(
          onPressed: () async {
            final at = _startAt ?? DateTime.now();
            _startAt = null;
            await s.start(Preset.byId(_preset), at);
          },
          child: const Text('Start fast'),
        ),
      ],
    );
  }

  Widget _idle(BuildContext context) {
    final (head, goal, start) = _idleParts(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
      children: [
        ...head,
        const SizedBox(height: 32),
        ...goal,
        const SizedBox(height: 24),
        ...start,
      ],
    );
  }

  /// Tablet band: clock and start on the left, goals on the right.
  Widget _idleBand(BuildContext context) {
    final (head, goal, start) = _idleParts(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [...head, const SizedBox(height: 24), ...start],
            ),
          ),
          const SizedBox(width: 24),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: goal,
            ),
          ),
        ],
      ),
    );
  }

  Widget _presetRow(BuildContext context, Preset p, DateTime at) {
    final cs = Theme.of(context).colorScheme;
    final on = p.id == _preset;
    final g = p.goal(at);
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () async {
        if (p.id == 'seven' && _preset != 'seven') {
          if (!await _confirmSeven(context) || !mounted) return;
        }
        setState(() => _preset = p.id);
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        child: Row(
          children: [
            Icon(
              on ? Icons.radio_button_checked : Icons.radio_button_unchecked,
              size: 18,
              color: on ? cs.primary : cs.outline,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          p.name,
                          style: TextStyle(fontSize: 15, color: cs.onSurface),
                        ),
                      ),
                      if (p.id == 'seven') ...[
                        const SizedBox(width: 6),
                        const Icon(
                          Icons.warning_amber_rounded,
                          size: 16,
                          color: warningRed,
                        ),
                      ],
                    ],
                  ),
                  if (p.ref != null)
                    Text(
                      p.ref!,
                      style: TextStyle(fontSize: 12, color: cs.outline),
                    ),
                ],
              ),
            ),
            if (g != null)
              Text(
                _goalText(g),
                style: TextStyle(
                  fontSize: 13,
                  fontFeatures: tabular,
                  color: cs.onSurfaceVariant,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// A stage with its hours, status and what happens in it. [glow] (0 to 1)
/// lights the border and a soft halo in the stage's colour.
class _StageCard extends StatelessWidget {
  const _StageCard({required this.i, required this.status, this.glow = 0});

  final int i;
  final Widget status;
  final double glow;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final st = stages[i];
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cs.surfaceContainerLow.withValues(alpha: panelAlpha),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: Color.lerp(cs.outlineVariant, st.color, glow)!,
        ),
        boxShadow: glow > 0
            ? [
                BoxShadow(
                  color: st.color.withValues(alpha: 0.45 * glow),
                  blurRadius: 20,
                  spreadRadius: 1,
                ),
              ]
            : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Dot(st.color, size: 10),
              const SizedBox(width: 10),
              Expanded(
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: st.name,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w500,
                          color: cs.onSurface,
                        ),
                      ),
                      TextSpan(
                        text: '  ${stageRange(i)}',
                        style: TextStyle(fontSize: 12, color: cs.outline),
                      ),
                    ],
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              status,
            ],
          ),
          const SizedBox(height: 8),
          Text(
            st.detail,
            style: TextStyle(fontSize: 14, color: cs.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

class _Caution extends StatelessWidget {
  const _Caution();

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Color.alphaBlend(
          warningRed.withValues(alpha: 0.12),
          cs.surfaceContainerLow,
        ).withValues(alpha: panelAlpha),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: warningRed.withValues(alpha: 0.6)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.warning_amber_rounded, size: 20, color: warningRed),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Past 72 hours',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                    color: cs.onSurface,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Caution is advised. Fasting longer than 72 hours should be '
                  'supervised by a doctor. Stop and eat if you feel faint, '
                  'confused or unwell.',
                  style: TextStyle(fontSize: 14, color: cs.onSurfaceVariant),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
