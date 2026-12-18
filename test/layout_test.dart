import 'package:fasting/l10n/app_localizations.dart';
import 'package:fasting/main.dart';
import 'package:fasting/model.dart';
import 'package:fasting/stages.dart';
import 'package:fasting/state.dart';
import 'package:fasting/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Every layout fits its screen without overflowing: phones, and the
/// landscape dashboard on 16:9 and 16:10 screens, idle, early in a fast,
/// past 72 hours, and on the Daniel fast.
void main() {
  const screens = [
    Size(2885, 1623), // a 4K screen at 213 dpi
    Size(1920, 1080),
    Size(1280, 800),
    Size(1280, 720),
    Size(412, 915), // a phone
  ];
  const fasts = <(String, int?)>[
    ('idle', null),
    ('even', 1),
    ('seven', 80),
    ('daniel', 300),
  ];
  for (final size in screens) {
    for (final (preset, hours) in fasts) {
      testWidgets('$size, $preset ${hours ?? ''}', (t) async {
        final errors = <String>[];
        final old = FlutterError.onError;
        FlutterError.onError = (d) {
          errors.add(d.exceptionAsString());
          old?.call(d);
        };
        addTearDown(() => FlutterError.onError = old);
        t.view.physicalSize = size;
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.reset);
        timerFont = TimerFont.dots;
        final s = AppState()
          ..disclaimerSeen = true
          ..profile = const Profile(
            male: true,
            age: 35,
            heightCm: 180,
            weightKg: 80,
          );
        if (hours != null) {
          final p = Preset.byId(preset);
          final at = DateTime.now().subtract(Duration(hours: hours));
          s.active = Fast(start: at, goal: p.goal(at), preset: preset);
        }
        await t.pumpWidget(
          MaterialApp(
            localizationsDelegates: L.localizationsDelegates,
            builder: fitLandscape,
            home: Shell(state: s),
          ),
        );
        await t.pump(const Duration(seconds: 1));
        FlutterError.onError = old;
        expect(errors, isEmpty);
        // Landscape fits the screen: nothing scrolls but the fast history.
        if (size.width > size.height) {
          final history = find.byKey(const Key('history'));
          for (final e in find.byType(Scrollable).evaluate()) {
            if (find
                .descendant(of: history, matching: find.byWidget(e.widget))
                .evaluate()
                .isNotEmpty) {
              continue;
            }
            final pos = (e as StatefulElement).state as ScrollableState;
            expect(
              pos.position.maxScrollExtent,
              lessThanOrEqualTo(0),
              reason: 'scrolls: ${e.widget.key ?? e.debugGetCreatorChain(4)}',
            );
          }
        }
      });
    }
  }

  // A tapped stage opens a card that animates closed again; nothing may
  // overflow while it does.
  testWidgets('landscape, tapping the stage bar', (t) async {
    final errors = <String>[];
    final old = FlutterError.onError;
    FlutterError.onError = (d) => errors.add(d.exceptionAsString());
    addTearDown(() => FlutterError.onError = old);
    t.view.physicalSize = const Size(1920, 1080);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final s = AppState()..disclaimerSeen = true;
    final at = DateTime.now().subtract(const Duration(hours: 30));
    s.active = Fast(
      start: at,
      goal: const Duration(hours: 72),
      preset: 'three',
    );
    await t.pumpWidget(
      MaterialApp(
        localizationsDelegates: L.localizationsDelegates,
        builder: fitLandscape,
        home: Shell(state: s),
      ),
    );
    await t.pump();
    await t.tapAt(t.getCenter(find.byType(StageTrack)));
    for (var i = 0; i < 120; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    FlutterError.onError = old;
    expect(errors, isEmpty);
  });
}
