import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/rendering.dart';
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
  const TimerScreen({super.key, required this.state, this.wide = false});

  final AppState state;

  /// Landscape: laid out in two halves under the timer, to fit the screen.
  final bool wide;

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

  /// Holding the current stage fades its description into its benefits.
  /// The start-time tip under the clock, shown by tapping the clock.
  final _clockLink = LayerLink();
  final _startTip = OverlayPortalController();
  Timer? _tipTimer;

  void _toggleStartTip() {
    _tipTimer?.cancel();
    if (_startTip.isShowing) {
      _startTip.hide();
      return;
    }
    _startTip.show();
    _tipTimer = Timer(const Duration(seconds: 4), () {
      if (mounted && _startTip.isShowing) _startTip.hide();
    });
  }

  /// A small bubble under the clock: when the fast started, tappable to
  /// change it.
  Widget _startTipBubble(BuildContext context, Fast f) {
    final cs = Theme.of(context).colorScheme;
    return Positioned(
      left: 0,
      top: 0,
      child: CompositedTransformFollower(
        link: _clockLink,
        targetAnchor: Alignment.bottomCenter,
        followerAnchor: Alignment.topCenter,
        offset: const Offset(0, 4),
        child: Material(
          color: cs.inverseSurface,
          borderRadius: BorderRadius.circular(8),
          elevation: 2,
          child: InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: () {
              _tipTimer?.cancel();
              _startTip.hide();
              // The screen's context, not the bubble's: the bubble is gone
              // by the time the date is picked, and the time picker and
              // the save need a context that still exists.
              _editStart(this.context, f.start);
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Started ${dateTime(f.start)}',
                    style: TextStyle(
                      fontSize: 13,
                      fontFeatures: tabular,
                      color: cs.onInverseSurface,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Icon(
                    Icons.edit_outlined,
                    size: 14,
                    color: cs.onInverseSurface,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  late final AnimationController _hold = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );

  /// Height of the tapped stage's card while it shows. The one-screen
  /// layout grows by this much and scrolls, so the charts keep their size.
  double _peekH = 0;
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
    _hold.dispose();
    _tipTimer?.cancel();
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
      final f = s.active;
      final st = f == null || f.daniel
          ? null
          : stageAt(e.inMilliseconds / 3600000);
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
    return widget.wide ? _idleDashboard(context) : _idle(context);
  }

  /// The clock's brightness: a slow, slight fade between full and 80%,
  /// once every two seconds. Steady when the system asks for reduced motion.
  static double _pulse(BuildContext context, Duration e) {
    if (MediaQuery.disableAnimationsOf(context)) return 1;
    final t = (e.inMilliseconds % 2000) / 2000;
    return 0.9 + 0.1 * math.cos(2 * math.pi * t);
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
    final standard = TextSpan(
      children: [
        if (days.isNotEmpty)
          TextSpan(
            text: '$days  ',
            style: style.copyWith(fontSize: 24, fontWeight: FontWeight.w500),
          ),
        TextSpan(text: a, style: style),
        TextSpan(
          text: b,
          style: style.copyWith(fontSize: 28, color: cs.outline),
        ),
      ],
    );
    if (timerFont != TimerFont.standard) {
      final ink = muted ? cs.outline : cs.onSurface;
      // Every timer font takes the width the standard one would, so
      // switching fonts never moves anything around it.
      final width = (TextPainter(
        text: standard,
        textDirection: TextDirection.ltr,
        textScaler: MediaQuery.textScalerOf(context),
      )..layout()).width;
      return FittedBox(
        fit: BoxFit.scaleDown,
        child: SizedBox(
          width: width,
          child: FittedBox(
            fit: BoxFit.contain,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                if (days.isNotEmpty) ...[
                  Text(
                    days,
                    style: style.copyWith(
                      fontSize: 24,
                      height: 1,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(width: 16),
                ],
                ClockText(a, height: 46, color: ink, font: timerFont),
                const SizedBox(width: 6),
                ClockText(b, height: 22, color: cs.outline, font: timerFont),
              ],
            ),
          ),
        ),
      );
    }
    return FittedBox(fit: BoxFit.scaleDown, child: Text.rich(standard));
  }

  // Running ------------------------------------------------------------------

  Widget _running(BuildContext context, Fast f) {
    final cs = Theme.of(context).colorScheme;
    final goalH = f.goal == null ? null : f.goal!.inSeconds / 3600;
    final scale = MediaQuery.textScalerOf(context).scale(1);

    List<Widget> top() => [
      // Tapping the clock shows when the fast started.
      OverlayPortal(
        controller: _startTip,
        overlayChildBuilder: (context) => _startTipBubble(context, f),
        child: CompositedTransformTarget(
          link: _clockLink,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: _toggleStartTip,
            child: RepaintBoundary(
              child: _live(
                (e) => Opacity(
                  opacity: _pulse(context, e),
                  child: _bigClock(context, e),
                ),
              ),
            ),
          ),
        ),
      ),
      // Time to go, where "Last fast" sits when not fasting. Tappable to
      // change the goal; the Daniel fast's three weeks are fixed.
      if (f.goal != null) ...[
        const SizedBox(height: 12),
        Center(
          child: _perSecond(
            (_) => _lineButton(
              context,
              _goalProgress(f.goal!, _now.value),
              f.daniel ? null : () => _longerGoal(context, f),
            ),
          ),
        ),
      ],
      const SizedBox(height: 16),
      _perSecond(
        (h) => f.daniel
            ? DayTrack(hours: h, end: math.max(goalH!, h))
            : StageTrack(
                hours: h,
                goal: goalH,
                end: barEnd(h, goalH, beyond: s.beyondGoal),
                selected: _peek,
                onTap: _showStage,
              ),
      ),
      const SizedBox(height: 12),
      // A firmer edge and a light fill than other outlined buttons, so it
      // reads on every theme and over the warning and vegetable backgrounds.
      OutlinedButton(
        style: OutlinedButton.styleFrom(
          foregroundColor: cs.onSurface,
          backgroundColor: cs.surfaceContainerHigh.withValues(
            alpha: panelAlpha,
          ),
          side: BorderSide(color: cs.outline),
        ),
        onPressed: () => _confirmEnd(context),
        child: const Text('End fast'),
      ),
      _perSecond(
        (h) => h >= 72 && !f.daniel
            ? const Padding(
                padding: EdgeInsets.only(top: 12),
                child: _Caution(),
              )
            : const SizedBox.shrink(),
      ),
    ];

    // The current stage, or the Daniel fast's day.
    List<Widget> stage() => f.daniel
        ? [_perSecond((h) => _danielCard(context, h, goalH!))]
        : [_perSecond((h) => _stageSection(context, stageAt(h)))];

    List<Widget> parts({required bool fill}) => [
      ...top(),
      const SizedBox(height: 16),
      ...stage(),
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

    // Landscape: the timer, large, and the bar across the top; below, the
    // stage, the caution once past 72 hours and End fast in one row; the
    // four charts fill the rest.
    if (widget.wide) {
      final t = top();
      final caution = s.hours >= 72 && !f.daniel;
      return Padding(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ..._large(t.sublist(0, t.length - 3)),
            const SizedBox(height: 16),
            // Top-aligned rather than matched in height: the stage card
            // animates its size when a tapped stage closes, and a measured
            // row height would lag behind it.
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 3, child: Column(children: stage())),
                if (caution) ...[
                  const SizedBox(width: 16),
                  const Expanded(flex: 3, child: _Caution()),
                ],
                const SizedBox(width: 16),
                // Buttons fill their width by default; here it sits beside
                // the stage.
                SizedBox(width: 160, height: 96, child: t[t.length - 2]),
              ],
            ),
            const SizedBox(height: 16),
            Expanded(
              child: _perSecond(
                (h) => _charts(context, h, goalH, true, row: true),
              ),
            ),
          ],
        ),
      );
    }

    // Everything on one screen; scroll when the screen is too short (small
    // phones, large text) or once the 72-hour caution takes up room.
    final caution = s.hours >= 72 && !f.daniel;
    return LayoutBuilder(
      builder: (context, box) => !caution && box.maxHeight >= 640 * scale
          ? SingleChildScrollView(
              physics: _peekH > 0 ? null : const NeverScrollableScrollPhysics(),
              child: SizedBox(
                height: box.maxHeight + _peekH,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: parts(fill: true),
                  ),
                ),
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
      animation: Listenable.merge([_peekAnim, _hold]),
      builder: (context, _) {
        final a = _peekAnim.isAnimating ? _envelope(_peekAnim.value) : 0.0;
        final peek = _peek;
        final other = peek != null && peek != cur;
        return Column(
          children: [
            _SizeReporter(
              onHeight: (h) {
                if (mounted && h != _peekH) setState(() => _peekH = h);
              },
              child: AnimatedSize(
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
            ),
            GestureDetector(
              onLongPressStart: (_) {
                HapticFeedback.selectionClick();
                _hold.forward();
              },
              onLongPressEnd: (_) => _hold.reverse(),
              onLongPressCancel: _hold.reverse,
              child: _StageCard(
                i: cur,
                reveal: _hold.value,
                glow: peek == cur ? a : 0,
                status: RepaintBoundary(
                  child: _perSecond(
                    (_) => Text(
                      clockSeconds(
                        _now.value -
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
    final daniel = s.active?.daniel ?? false;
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
        daniel: daniel,
      );
    }

    final d = DanielBody(b);
    final charts = daniel
        ? [
            chart(
              'dfat',
              ('Fat lost', (x) => mass(d.fat(x), imp), d.fat, true),
              ('TBF %', (x) => '${d.tbf(x).toStringAsFixed(2)}%', d.tbf, false),
            ),
            chart(
              'dweight',
              (
                'Weight lost',
                (x) => kgLb(d.weightLost(x), imp),
                d.weightLost,
                true,
              ),
              (
                'Veg eaten',
                (x) => kgLb(d.vegetables(x), imp),
                d.vegetables,
                true,
              ),
            ),
            chart(
              'dkcal',
              (
                'Calorie deficit',
                (x) => '${thousands(d.shortfall(x))} kcal',
                d.shortfall,
                true,
              ),
              (
                'Daily burn',
                (x) => '${thousands(d.burn(x))} kcal',
                d.burn,
                false,
              ),
              mainShort: 'Deficit',
            ),
            chart(
              'dlean',
              ('Lean lost', (x) => mass(d.lean(x), imp), d.lean, true),
              ('BMI', (x) => d.bmi(x).toStringAsFixed(1), d.bmi, false),
            ),
          ]
        : [
            chart(
              'glucose',
              ('Glucose used', (x) => mass(b.glucose(x), imp), b.glucose, true),
              (
                'Total kcal',
                (x) => '${thousands(b.kcal(x))} kcal',
                b.kcal,
                true,
              ),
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
              (
                'Weight lost',
                (x) => kgLb(b.weightLost(x), imp),
                b.weightLost,
                true,
              ),
              ('Sodium lost', (x) => mg(b.sodium(x)), b.sodium, true),
            ),
          ];
    if (row) {
      return Row(
        crossAxisAlignment: fill
            ? CrossAxisAlignment.stretch
            : CrossAxisAlignment.start,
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
      for (final p in presetsInOrder(f.start))
        if (p.id == 'own' ||
            (!p.id.startsWith('daniel') &&
                (p.goal(f.start) == null || p.goal(f.start)! > f.goal!)))
          p,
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
                    p.id == 'own' || p.goal(f.start) == null
                        ? ''
                        : _goalText(p.goal(f.start)!),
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
    if (picked.id == 'own') {
      if (!context.mounted) return;
      final g = await _askOwnGoal(context, above: f.goal);
      if (g == null || !context.mounted) return;
      if (g > const Duration(hours: 72) && !await _confirmLong(context)) {
        return;
      }
      await s.setOwnGoal(g);
    }
    await s.setGoal(picked);
  }

  /// Asks for a goal in hours or days, longer than [above] when given.
  Future<Duration?> _askOwnGoal(BuildContext context, {Duration? above}) {
    var days = ownGoal.inHours >= 48 && ownGoal.inHours % 24 == 0;
    final text = TextEditingController(
      text: days ? '${ownGoal.inDays}' : '${ownGoal.inHours}',
    );
    return showDialog<Duration>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, set) {
          final n = int.tryParse(text.text);
          final g = n == null || n <= 0
              ? null
              : (days ? Duration(days: n) : Duration(hours: n));
          final ok = g != null && (above == null || g > above);
          return AlertDialog(
            title: const Text('Own goal'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: text,
                  autofocus: true,
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(3),
                  ],
                  decoration: InputDecoration(
                    labelText: 'Length',
                    helperText: above == null
                        ? null
                        : 'Longer than ${_goalText(above)}',
                  ),
                  onChanged: (_) => set(() {}),
                ),
                const SizedBox(height: 16),
                SegmentedButton<bool>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(value: false, label: Text('Hours')),
                    ButtonSegment(value: true, label: Text('Days')),
                  ],
                  selected: {days},
                  onSelectionChanged: (v) => set(() => days = v.first),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(c),
                child: const Text('Cancel'),
              ),
              TextButton(
                onPressed: ok ? () => Navigator.pop(c, g) : null,
                child: const Text('Set'),
              ),
            ],
          );
        },
      ),
    );
  }

  /// An own goal past three days asks the user to confirm, as seven days does.
  Future<bool> _confirmLong(BuildContext context) async =>
      await showDialog<bool>(
        context: context,
        builder: (_) => const WaitDialog(
          title: 'Longer than three days',
          text:
              'Fasting longer than three days is a serious undertaking. '
              'Talk to a doctor or other health professional before you '
              'start, and fast under their supervision.',
          cancel: true,
        ),
      ) ==
      true;

  /// What the Daniel fast is, from Daniel 1 and 10, and how to keep
  /// strong on it without stepping outside what Daniel ate.
  Future<void> _danielInfo(BuildContext context) => showDialog<void>(
    context: context,
    builder: (c) {
      final cs = Theme.of(c).colorScheme;
      final body = TextStyle(fontSize: 14, color: cs.onSurfaceVariant);
      final head = TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w500,
        color: cs.onSurface,
      );
      return AlertDialog(
        title: const Text('Daniel fast'),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '"Let them give us pulse to eat, and water to drink." '
                'Daniel 1:12. Pulse is food grown from seed: vegetables, '
                'beans, lentils and peas. After ten days Daniel and his '
                'friends looked healthier than those who ate the king\'s '
                'meat (Daniel 1:15). Later Daniel ate no pleasant bread, '
                'meat or wine for three full weeks (Daniel 10:2–3).',
                style: body,
              ),
              const SizedBox(height: 16),
              Text('Keeping your strength', style: head),
              const SizedBox(height: 4),
              Text(
                'Vegetables on their own are low in protein. Eat pulses '
                'every day: beans, lentils, chickpeas and peas give the '
                'protein that leafy and root vegetables lack. Seeds add '
                'healthy fat. Drink plenty of water.',
                style: body,
              ),
              const SizedBox(height: 12),
              Text(
                'Plants give no vitamin B12. Three weeks is not usually a '
                'problem, but talk to a doctor first if you are pregnant, '
                'diabetic, underweight or on medication.',
                style: body,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c),
            child: const Text('OK'),
          ),
        ],
      );
    },
  );

  /// The Daniel fast's day, how long is left, and what it asks.
  Widget _danielCard(BuildContext context, double h, double goalH) {
    final cs = Theme.of(context).colorScheme;
    final day = (h / 24).floor() + 1;
    final left = Duration(seconds: ((goalH - h) * 3600).round());
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cs.surfaceContainerLow.withValues(alpha: panelAlpha),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: cs.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Dot(danielColor, size: 10),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Day $day of ${(goalH / 24).round()}',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                    color: cs.onSurface,
                  ),
                ),
              ),
              Text(
                left.isNegative
                    ? 'Done'
                    : 'Ends ${date(s.active!.start.add(Duration(hours: goalH.round())))}',
                style: TextStyle(
                  fontSize: 14,
                  fontFeatures: tabular,
                  color: cs.onSurfaceVariant,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Vegetables to eat and water to drink, nothing else. The '
            'estimates below assume about '
            '${thousands(DanielBody.intake)} kcal of vegetables a day, '
            'every day.',
            style: TextStyle(fontSize: 14, color: cs.onSurfaceVariant),
          ),
        ],
      ),
    );
  }

  /// The goal's own length shows on the bar, so only what's left is said.
  String _goalProgress(Duration goal, Duration e) =>
      e >= goal ? 'Goal reached' : '${short(goal - e)} to go';

  /// The colour of the stage a goal ends in: green for the Daniel fast,
  /// the accent when there is no goal.
  Color _goalColor(BuildContext context, Preset p, DateTime at) {
    if (p.id == 'daniel') return danielColor;
    final g = p.goal(at);
    if (g == null) return Theme.of(context).colorScheme.primary;
    return stageColorAt(g.inMinutes / 60 - 0.001);
  }

  /// Small text on the start line, with a pencil when it can be changed.
  Widget _lineButton(BuildContext context, String text, VoidCallback? onTap) {
    final cs = Theme.of(context).colorScheme;
    return InkWell(
      borderRadius: BorderRadius.circular(6),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 8),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                text,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13,
                  fontFeatures: tabular,
                  color: cs.onSurfaceVariant,
                ),
              ),
            ),
            if (onTap != null) ...[
              const SizedBox(width: 6),
              Icon(Icons.edit_outlined, size: 14, color: cs.outline),
            ],
          ],
        ),
      ),
    );
  }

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

  /// Moves the running fast's start, after a warning that the old start is
  /// replaced in the log.
  Future<void> _editStart(BuildContext context, DateTime current) async {
    final t = await pickDateTime(context, current);
    if (t == null || t == current || !context.mounted) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Change start time?'),
        content: Text(
          'This fast will start ${dateTime(t)} instead of '
          '${dateTime(current)}. The old start time is replaced in your log '
          'and can\'t be restored.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Change'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final error = await s.setStart(t);
    if (error != null && context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error)));
    }
  }

  // Idle ---------------------------------------------------------------------

  /// Not-fasting screen in three parts: the clock, goal choice and start.
  (List<Widget>, List<Widget>, List<Widget>) _idleParts(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final last = s.history.firstOrNull;
    final at = _startAt ?? DateTime.now();
    return (
      [
        _bigClock(context, Duration.zero, muted: true),
        if (last != null) ...[
          const SizedBox(height: 12),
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
        Panel(
          padding: 4,
          child: Column(
            children: [
              for (final p in presetsInOrder(at)) _presetRow(context, p, at),
            ],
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
        const SizedBox(height: 20),
        GlowButton(
          label: 'Start fast',
          color: _goalColor(context, Preset.byId(_preset), at),
          onPressed: () async {
            final at = _startAt ?? DateTime.now();
            _startAt = null;
            await s.start(Preset.byId(_preset), at);
          },
        ),
      ],
    );
  }

  Widget _idle(BuildContext context) {
    final (head, goal, start) = _idleParts(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
      children: [
        ...head,
        const SizedBox(height: 20),
        ...goal,
        const SizedBox(height: 16),
        ...start,
      ],
    );
  }

  /// Landscape, not fasting: the clock centred across the top; below, when
  /// to start beside the goals.
  Widget _idleDashboard(BuildContext context) {
    final (head, goal, start) = _idleParts(context);
    return _dashboard(
      head,
      Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: start,
        ),
      ),
      SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: goal,
        ),
      ),
    );
  }

  /// Landscape: the clock, the first of [across], made large.
  List<Widget> _large(List<Widget> across) => [
    SizedBox(height: 104, child: FittedBox(child: across.first)),
    ...across.skip(1),
  ];

  /// Landscape: [across] centred over the whole width, then [left] and
  /// [right] in two equal halves filling the rest.
  Widget _dashboard(List<Widget> across, Widget left, Widget right) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ..._large(across),
          const SizedBox(height: 16),
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: left),
                const SizedBox(width: 24),
                Expanded(child: right),
              ],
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
        if (p.id == 'daniel') {
          if (!context.mounted) return;
          await _danielInfo(context);
          if (!mounted) return;
        }
        if (p.id == 'own') {
          if (!context.mounted) return;
          final g = await _askOwnGoal(context);
          if (g == null || !context.mounted) return;
          if (g > const Duration(hours: 72) && !await _confirmLong(context)) {
            return;
          }
          await s.setOwnGoal(g);
          if (!mounted) return;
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
                  if (p.id == 'daniel')
                    Text(
                      'Vegetables and water. You still eat daily.',
                      style: TextStyle(
                        fontSize: 13,
                        color: cs.onSurfaceVariant,
                      ),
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
  const _StageCard({
    required this.i,
    required this.status,
    this.glow = 0,
    this.reveal = 0,
  });

  final int i;
  final Widget status;
  final double glow;

  /// 0 shows what happens in the stage; 1 its benefits. The first half
  /// fades one out, the second half fades the other in.
  final double reveal;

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
          // Both texts take their space, so the card keeps its height.
          Stack(
            children: [
              Opacity(
                opacity: (1 - reveal * 2).clamp(0.0, 1.0),
                child: Text(
                  st.detail,
                  style: TextStyle(fontSize: 14, color: cs.onSurfaceVariant),
                ),
              ),
              Opacity(
                opacity: (reveal * 2 - 1).clamp(0.0, 1.0),
                child: Text(
                  st.benefit,
                  style: TextStyle(fontSize: 14, color: cs.onSurface),
                ),
              ),
            ],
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

/// Reports its child's height after each layout that changes it.
class _SizeReporter extends SingleChildRenderObjectWidget {
  const _SizeReporter({required this.onHeight, super.child});

  final ValueChanged<double> onHeight;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderSizeReporter(onHeight);

  @override
  void updateRenderObject(BuildContext context, _RenderSizeReporter r) =>
      r.onHeight = onHeight;
}

class _RenderSizeReporter extends RenderProxyBox {
  _RenderSizeReporter(this.onHeight);

  ValueChanged<double> onHeight;
  double? _last;

  @override
  void performLayout() {
    super.performLayout();
    final h = size.height;
    if (h != _last) {
      _last = h;
      WidgetsBinding.instance.addPostFrameCallback((_) => onHeight(h));
    }
  }
}
