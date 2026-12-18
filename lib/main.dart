import 'package:material_ui/material_ui.dart';

import 'screens/body.dart';
import 'screens/log.dart';
import 'screens/timer.dart';
import 'stages.dart';
import 'state.dart';
import 'theme.dart';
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
          ? trackColor(state.hours)
          : null;
      return MaterialApp(
        title: 'Tsom',
        debugShowCheckedModeBanner: false,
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
        builder: (_) => const WaitDialog(
          title: 'Estimates only',
          text:
              'Figures in this app are estimates, not medical advice. '
              'Talk to a doctor before fasting, especially if you are '
              'pregnant, diabetic, underweight or take medication.',
        ),
      );
      await widget.state.acceptDisclaimer();
      _asking = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final screens = [
      TimerScreen(state: widget.state),
      LogScreen(state: widget.state),
      BodyScreen(state: widget.state),
    ];
    final warning = widget.state.warning;
    final cs = Theme.of(context).colorScheme;
    // A tablet in either orientation; a phone turned sideways is not one.
    final tablet = MediaQuery.sizeOf(context).shortestSide >= 600;
    final divider = VerticalDivider(
      width: 1,
      thickness: 1,
      color: cs.outlineVariant.withValues(alpha: 0.6),
    );

    final Widget body;
    if (tablet) {
      // Dashboard: the timer across the top, Log and Body side by side
      // below it, each filling the rest of the height and scrolling alone.
      _bodyShown();
      body = Column(
        children: [
          TimerScreen(state: widget.state, band: true),
          Divider(
            height: 1,
            thickness: 1,
            color: cs.outlineVariant.withValues(alpha: 0.6),
          ),
          Expanded(
            child: Row(
              children: [
                Expanded(child: screens[1]),
                divider,
                Expanded(child: screens[2]),
              ],
            ),
          ),
        ],
      );
    } else {
      body = IndexedStack(
        index: _tab,
        children: [
          for (var i = 0; i < screens.length; i++)
            TickerMode(enabled: i == _tab, child: screens[i]),
        ],
      );
    }

    final scaffold = Scaffold(
      backgroundColor: warning ? Colors.transparent : null,
      body: SafeArea(bottom: tablet, child: body),
      bottomNavigationBar: tablet
          ? null
          : NavigationBar(
              backgroundColor: warning
                  ? cs.surfaceContainerLowest.withValues(alpha: panelAlpha)
                  : null,
              selectedIndex: _tab,
              onDestinationSelected: (i) {
                setState(() => _tab = i);
                if (i == 2) _bodyShown();
              },
              labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
              destinations: const [
                NavigationDestination(
                  icon: Icon(Icons.timer_outlined),
                  selectedIcon: Icon(Icons.timer),
                  label: 'Fast',
                ),
                NavigationDestination(
                  icon: Icon(Icons.calendar_month_outlined),
                  selectedIcon: Icon(Icons.calendar_month),
                  label: 'Log',
                ),
                NavigationDestination(
                  icon: Icon(Icons.monitor_weight_outlined),
                  selectedIcon: Icon(Icons.monitor_weight),
                  label: 'Body',
                ),
              ],
            ),
    );
    if (!warning) return scaffold;
    return Stack(
      children: [
        const Positioned.fill(child: WarningBackground()),
        scaffold,
      ],
    );
  }
}
