import 'package:fasting/l10n/app_localizations.dart';
import 'package:fasting/model.dart';
import 'package:fasting/screens/settings.dart';
import 'package:fasting/state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// The warning background switch shows only while a fast is past 72 hours.
void main() {
  Future<void> open(WidgetTester t, AppState s) async {
    t.view.physicalSize = const Size(412, 3000);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        localizationsDelegates: L.localizationsDelegates,
        home: SettingsPage(state: s),
      ),
    );
  }

  Fast fast(int hours, {String preset = 'three'}) => Fast(
    id: 1,
    start: DateTime.now().subtract(Duration(hours: hours)),
    preset: preset,
  );

  testWidgets('past 72 hours', (t) async {
    await open(t, AppState()..active = fast(80));
    expect(find.text('Warning background'), findsOneWidget);
  });

  testWidgets('under 72 hours, on the Daniel fast and with no fast', (t) async {
    for (final s in [
      AppState()..active = fast(50),
      AppState()..active = fast(80, preset: 'daniel'),
      AppState(),
    ]) {
      await open(t, s);
      expect(find.text('Warning background'), findsNothing);
    }
  });
}
