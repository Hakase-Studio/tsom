import 'package:material_ui/material_ui.dart';

const ease = Cubic(0.22, 1, 0.36, 1);
const tabular = [FontFeature.tabularFigures()];
const warningRed = Color(0xFFE5484D);

/// Panels are slightly see-through so the 72-hour warning shows behind them
/// while their text stays easy to read.
const panelAlpha = 0.88;

/// Graphite neutrals with an ember accent, or, with [seed], the whole
/// interface tinted by the current fasting stage: surfaces, borders and the
/// accent.
ThemeData buildTheme(Brightness b, {Color? seed}) {
  var cs = _graphite(b);
  if (seed != null) cs = _tint(cs, seed);
  return _theme(cs);
}

/// Pulls each surface and border of [cs] towards [seed], deeper on raised
/// surfaces, and takes the accent from the seed. Text stays neutral, so
/// contrast holds whatever the stage.
ColorScheme _tint(ColorScheme cs, Color seed) {
  final dark = cs.brightness == Brightness.dark;
  final from = ColorScheme.fromSeed(
    seedColor: seed,
    brightness: cs.brightness,
    dynamicSchemeVariant: DynamicSchemeVariant.fidelity,
  );
  Color mix(Color c, double t) => Color.lerp(c, seed, dark ? t : t * 0.7)!;
  return cs.copyWith(
    primary: from.primary,
    onPrimary: from.onPrimary,
    primaryContainer: from.primaryContainer,
    onPrimaryContainer: from.onPrimaryContainer,
    secondary: from.primary,
    onSecondary: from.onPrimary,
    surface: mix(cs.surface, 0.12),
    surfaceContainerLowest: mix(cs.surfaceContainerLowest, 0.10),
    surfaceContainerLow: mix(cs.surfaceContainerLow, 0.15),
    surfaceContainer: mix(cs.surfaceContainer, 0.18),
    surfaceContainerHigh: mix(cs.surfaceContainerHigh, 0.22),
    surfaceContainerHighest: mix(cs.surfaceContainerHighest, 0.28),
    secondaryContainer: mix(cs.secondaryContainer, 0.28),
    outlineVariant: mix(cs.outlineVariant, 0.32),
    onInverseSurface: mix(cs.onInverseSurface, 0.12),
  );
}

ColorScheme _graphite(Brightness b) {
  final dark = b == Brightness.dark;
  final ink = dark ? const Color(0xFFEDEDED) : const Color(0xFF171717);
  final accent = dark ? const Color(0xFFE8875E) : const Color(0xFFB04A24);
  final onAccent = dark ? const Color(0xFF1A0F0A) : Colors.white;
  return ColorScheme(
    brightness: b,
    primary: accent,
    onPrimary: onAccent,
    primaryContainer: dark ? const Color(0xFF3A2219) : const Color(0xFFF7E3DA),
    onPrimaryContainer: dark
        ? const Color(0xFFF5D2C2)
        : const Color(0xFF4A1A08),
    secondary: accent,
    onSecondary: onAccent,
    secondaryContainer: dark
        ? const Color(0xFF2A2A2D)
        : const Color(0xFFEDEDEF),
    onSecondaryContainer: ink,
    error: dark ? const Color(0xFFE5484D) : const Color(0xFFDC2626),
    onError: Colors.white,
    surface: dark ? const Color(0xFF141415) : const Color(0xFFFAFAFA),
    onSurface: ink,
    onSurfaceVariant: dark ? const Color(0xFFA1A1A6) : const Color(0xFF525252),
    outline: dark ? const Color(0xFF85858B) : const Color(0xFF737373),
    outlineVariant: dark ? const Color(0xFF2A2A2C) : const Color(0xFFE6E6E7),
    surfaceContainerLowest: dark
        ? const Color(0xFF0F0F10)
        : const Color(0xFFFFFFFF),
    surfaceContainerLow: dark ? const Color(0xFF19191B) : Colors.white,
    surfaceContainer: dark ? const Color(0xFF1E1E20) : const Color(0xFFF6F6F7),
    surfaceContainerHigh: dark
        ? const Color(0xFF232325)
        : const Color(0xFFF1F1F2),
    surfaceContainerHighest: dark
        ? const Color(0xFF2A2A2D)
        : const Color(0xFFEAEAEC),
    inverseSurface: ink,
    onInverseSurface: dark ? const Color(0xFF141415) : const Color(0xFFFAFAFA),
  );
}

ThemeData _theme(ColorScheme cs) {
  final radius = BorderRadius.circular(10);
  return ThemeData(
    colorScheme: cs,
    scaffoldBackgroundColor: cs.surface,
    splashFactory: InkRipple.splashFactory,
    appBarTheme: AppBarTheme(
      backgroundColor: cs.surface,
      surfaceTintColor: Colors.transparent,
      scrolledUnderElevation: 0,
      titleTextStyle: TextStyle(
        fontSize: 20,
        fontWeight: FontWeight.w500,
        color: cs.onSurface,
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      height: 64,
      backgroundColor: cs.surfaceContainerLowest,
      surfaceTintColor: Colors.transparent,
      indicatorColor: cs.surfaceContainerHighest,
      labelTextStyle: WidgetStatePropertyAll(
        TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
      ),
      iconTheme: WidgetStateProperty.resolveWith(
        (s) => IconThemeData(
          size: 22,
          color: s.contains(WidgetState.selected)
              ? cs.onSurface
              : cs.onSurfaceVariant,
        ),
      ),
    ),
    dividerTheme: DividerThemeData(color: cs.outlineVariant, space: 1),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: cs.surfaceContainerHigh,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: radius,
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: radius,
        borderSide: BorderSide(color: cs.primary),
      ),
      labelStyle: TextStyle(color: cs.onSurfaceVariant),
      suffixStyle: TextStyle(color: cs.outline),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(48),
        shape: RoundedRectangleBorder(borderRadius: radius),
        textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(48),
        foregroundColor: cs.onSurface,
        side: BorderSide(color: cs.outlineVariant),
        shape: RoundedRectangleBorder(borderRadius: radius),
        textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500),
      ),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: SegmentedButton.styleFrom(
        selectedBackgroundColor: cs.surfaceContainerHighest,
        selectedForegroundColor: cs.onSurface,
        foregroundColor: cs.onSurfaceVariant,
        side: BorderSide(color: cs.outlineVariant),
        shape: RoundedRectangleBorder(borderRadius: radius),
      ),
    ),
    chipTheme: ChipThemeData(
      side: BorderSide(color: cs.outlineVariant),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      backgroundColor: cs.surface,
      selectedColor: cs.surfaceContainerHighest,
      showCheckmark: false,
      labelStyle: TextStyle(fontSize: 13, color: cs.onSurface),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: cs.surfaceContainerLow,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
  );
}

/// A quiet card: one surface step and a hairline.
class Panel extends StatelessWidget {
  const Panel({super.key, required this.child, this.padding = 16});

  final Widget child;
  final double padding;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: EdgeInsets.all(padding),
      decoration: BoxDecoration(
        color: cs.surfaceContainerLow.withValues(alpha: panelAlpha),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: cs.outlineVariant),
      ),
      child: child,
    );
  }
}

/// Small section label above a group.
class Label extends StatelessWidget {
  const Label(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(
      text,
      style: TextStyle(
        fontSize: 13,
        color: Theme.of(context).colorScheme.onSurfaceVariant,
      ),
    ),
  );
}

class Dot extends StatelessWidget {
  const Dot(this.color, {super.key, this.size = 8});

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(color: color, shape: BoxShape.circle),
  );
}
