import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'eggs.dart';
import 'l10n/app_localizations.dart';
import 'model.dart';
import 'screens/body.dart';
import 'screens/log.dart';
import 'screens/timer.dart';
import 'stages.dart';
import 'state.dart';
import 'theme.dart';
import 'veggies.dart';
import 'widgets.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final state = AppState();
  await state.alerts.init();
  await state.load();
  runApp(FastApp(state: state));
}

class FastApp extends StatelessWidget {
  const FastApp({super.key, required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: state,
    builder: (context, _) {
      final seed = state.theme == ThemeChoice.dynamic
          // Blends between stages as the fast goes on; AppState rebuilds
          // the app once a minute during a fast.
          ? (state.active?.daniel ?? false)
                ? danielColor
                : trackColor(state.hours)
          : null;
      return MaterialApp(
        title: 'Tsom',
        debugShowCheckedModeBanner: false,
        // The phone's language when Tsom has it, English otherwise.
        localizationsDelegates: L.localizationsDelegates,
        supportedLocales: L.supportedLocales,
        theme: buildTheme(Brightness.light, seed: seed),
        darkTheme: buildTheme(Brightness.dark, seed: seed),
        // Past 72 hours the app goes dark behind the red warning.
        themeMode: state.warning
            ? ThemeMode.dark
            : switch (state.theme) {
                ThemeChoice.light => ThemeMode.light,
                ThemeChoice.dark => ThemeMode.dark,
                ThemeChoice.dynamic => ThemeMode.system,
              },
        themeAnimationDuration: const Duration(milliseconds: 500),
        themeAnimationCurve: ease,
        builder: fitLandscape,
        home: Shell(state: state),
      );
    },
  );
}

class Shell extends StatefulWidget {
  const Shell({super.key, required this.state});

  final AppState state;

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  /// Phone: the tab shown.
  int _tab = 0;

  @override
  void initState() {
    super.initState();
    widget.state.justUnlocked.addListener(_announce);
  }

  @override
  void dispose() {
    widget.state.justUnlocked.removeListener(_announce);
    super.dispose();
  }

  /// Says what a fast just unlocked, and where to turn it off.
  void _announce() {
    final e = widget.state.justUnlocked.value;
    if (e == null || !mounted) return;
    widget.state.justUnlocked.value = null;
    final l = L.of(context);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 8),
        content: Text(
          e == Egg.hourglass ? l.unlockedHourglass : l.unlockedPurely,
        ),
      ),
    );
  }

  bool _asking = false;

  /// Shows the disclaimer the first time Body is on screen.
  void _bodyShown() {
    if (widget.state.disclaimerSeen || _asking) return;
    _asking = true;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (context) {
          final l = L.of(context);
          return WaitDialog(
            title: l.disclaimerDialogTitle,
            text: l.disclaimerDialogText,
          );
        },
      );
      await widget.state.acceptDisclaimer();
      _asking = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    // Landscape screens (16:9 and the like): the same three tabs, each laid
    // out for landscape; [fitLandscape] scales the whole app to fill the
    // screen, so nothing scrolls and nothing sits in a corner.
    final size = MediaQuery.sizeOf(context);
    final wide = size.width > size.height && size.shortestSide >= 500;
    // Each tab is laid out at the height its content needs (Log a little
    // more than Fast, Body less) and scaled to fill the same space.
    Widget pad(double? tall, Widget w) {
      final p = Padding(
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 16),
        child: w,
      );
      return tall == null ? p : _Fill(tall: tall, child: p);
    }

    final screens = wide
        ? [
            TimerScreen(state: widget.state, wide: true),
            pad(660, LogScreen(state: widget.state, columns: 2)),
            pad(430, BodyScreen(state: widget.state, wide: true)),
          ]
        : [
            TimerScreen(state: widget.state),
            LogScreen(state: widget.state),
            BodyScreen(state: widget.state),
          ];
    final warning = widget.state.warning;
    // A Daniel fast rains vegetables behind the screens now and then.
    final rain = widget.state.active?.daniel ?? false;
    final egg = widget.state.backdrop;
    final see = warning || rain || egg != null;
    final cs = Theme.of(context).colorScheme;
    final Widget tabs = IndexedStack(
      index: _tab,
      children: [
        for (var i = 0; i < screens.length; i++)
          TickerMode(enabled: i == _tab, child: screens[i]),
      ],
    );
    final barColor = see
        ? cs.surfaceContainerLowest.withValues(alpha: panelAlpha)
        : null;
    void go(int i) {
      setState(() => _tab = i);
      if (i == 2) _bodyShown();
    }

    final l = L.of(context);
    final icons = [
      (Icons.timer_outlined, Icons.timer, l.tabFast),
      (Icons.calendar_month_outlined, Icons.calendar_month, l.tabLog),
      (Icons.monitor_weight_outlined, Icons.monitor_weight, l.tabBody),
    ];
    final Widget body;
    if (wide) {
      final dashboard = Row(
        children: [
          NavigationRail(
            backgroundColor: barColor,
            selectedIndex: _tab,
            labelType: NavigationRailLabelType.all,
            groupAlignment: 0,
            onDestinationSelected: go,
            destinations: [
              for (final (off, on, label) in icons)
                NavigationRailDestination(
                  icon: Icon(off),
                  selectedIcon: Icon(on),
                  label: Text(label),
                ),
            ],
          ),
          Expanded(child: tabs),
        ],
      );
      body = dashboard;
    } else {
      body = tabs;
    }

    final scaffold = Scaffold(
      backgroundColor: see ? Colors.transparent : null,
      body: SafeArea(bottom: wide, child: body),
      bottomNavigationBar: wide
          ? null
          : NavigationBar(
              backgroundColor: barColor,
              selectedIndex: _tab,
              onDestinationSelected: go,
              labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
              destinations: [
                for (final (off, on, label) in icons)
                  NavigationDestination(
                    icon: Icon(off),
                    selectedIcon: Icon(on),
                    label: label,
                  ),
              ],
            ),
    );
    // The 72-hour warning covers everything. Otherwise an unlocked
    // background sits at the back, with vegetables or blossom falling over
    // it; each draws the surface colour unless something is behind it.
    // The Stack's shape never changes, so turning a background on or off
    // keeps the screens as they are.
    return Stack(
      children: [
        Positioned.fill(
          child: warning
              ? const WarningBackground()
              : Stack(
                  children: [
                    if (egg != null)
                      Positioned.fill(
                        child: switch (egg) {
                          Egg.hourglass => const HourglassBackdrop(),
                          Egg.purely => const PurelyBackdrop(),
                          Egg.sakura => const SakuraFall(),
                        },
                      ),
                    if (rain)
                      Positioned.fill(child: VeggieRain(clear: egg != null)),
                  ],
                ),
        ),
        scaffold,
      ],
    );
  }
}

/// The height the whole app is laid out at on a landscape screen, before it
/// is scaled to fill the display.
const landscapeHeight = 600.0;

/// MaterialApp's builder: on a landscape screen (16:9 and the like, not a
/// phone turned sideways) every page and dialog is laid out
/// [landscapeHeight] high and scaled to fill the display, so the app looks
/// the same on any size and density. Pages keep a clear border of
/// [landscapeMargin] of the screen on every side; backgrounds fill it.
Widget fitLandscape(BuildContext context, Widget? child) {
  final size = MediaQuery.sizeOf(context);
  final landscape = size.width > size.height && size.shortestSide >= 500;
  return landscape
      ? _Fill(
          tall: landscapeHeight / (1 - 2 * landscapeMargin),
          margin: landscapeMargin,
          child: child!,
        )
      : child!;
}

/// The share of the screen left clear on each side in landscape.
const landscapeMargin = 0.125;

/// Lays [child] out [tall] logical pixels high (taller on screens narrower
/// than 16:9), as wide as keeps the space's shape, then scales it to fill
/// the space.
class _Fill extends StatelessWidget {
  const _Fill({required this.tall, required this.child, this.margin = 0});

  final double tall;
  final Widget child;

  /// The share of each side kept clear, as safe-area padding, so pages
  /// inset their content while their backgrounds still fill.
  final double margin;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      // Narrower than 16:9 (16:10 tablets): laid out taller instead, so
      // every screen gets at least the width a 16:9 one does.
      final high = math.max(tall, tall * 16 / 9 * box.maxHeight / box.maxWidth);
      final canvas = Size(box.maxWidth * high / box.maxHeight, high);
      return SizedBox.fromSize(
        size: box.biggest,
        child: FittedBox(
          child: SizedBox.fromSize(
            size: canvas,
            child: MediaQuery(
              data: _scaled(
                MediaQuery.of(context),
                canvas,
                box.maxHeight / high,
                EdgeInsets.symmetric(
                  horizontal: canvas.width * margin,
                  vertical: canvas.height * margin,
                ),
              ),
              child: child,
            ),
          ),
        ),
      );
    },
  );
}

/// [data] for a canvas of [size] drawn [k] times larger: insets such as the
/// status bar and the keyboard shrink by the same factor, and the safe area
/// grows to at least [clear].
MediaQueryData _scaled(
  MediaQueryData data,
  Size size,
  double k,
  EdgeInsets clear,
) {
  EdgeInsets atLeast(EdgeInsets e) => EdgeInsets.fromLTRB(
    math.max(e.left, clear.left),
    math.max(e.top, clear.top),
    math.max(e.right, clear.right),
    math.max(e.bottom, clear.bottom),
  );
  return data.copyWith(
    size: size,
    padding: atLeast(data.padding / k),
    viewPadding: atLeast(data.viewPadding / k),
    viewInsets: data.viewInsets / k,
  );
}
