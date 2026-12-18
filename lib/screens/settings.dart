import 'package:material_ui/material_ui.dart';

import '../l10n/l10n.dart';
import '../model.dart';
import '../stages.dart';
import '../state.dart';
import '../theme.dart';
import '../widgets.dart';
import 'about.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key, required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l.settingsTitle)),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: _wide(context) ? 1000 : 640),
            child: ListenableBuilder(
              listenable: state,
              builder: (context, _) => _columns(
                context,
                [
                  Label(l.settingsTheme),
                  _segment<ThemeChoice>(
                    {
                      ThemeChoice.light: l.settingsThemeLight,
                      ThemeChoice.dark: l.settingsThemeDark,
                      ThemeChoice.dynamic: l.settingsThemeDynamic,
                    },
                    state.theme,
                    state.setTheme,
                  ),
                  const SizedBox(height: 24),
                  Label(l.settingsColours),
                  _segment<bool>(
                    {
                      false: l.settingsColoursStandard,
                      true: l.settingsColoursColourBlind,
                    },
                    colourBlind,
                    state.setColourBlind,
                  ),
                  const SizedBox(height: 24),
                  Label(l.settingsStyle),
                  _segment<BarStyle>(
                    {
                      BarStyle.gradient: l.settingsStyleGradient,
                      BarStyle.dithered: l.settingsStyleDithered,
                      BarStyle.dots: l.settingsStyleDots,
                      BarStyle.plain: l.settingsStylePlain,
                    },
                    barStyle,
                    state.setBarStyle,
                  ),
                  const SizedBox(height: 12),
                  const StagePreview(),
                  const SizedBox(height: 24),
                  Label(l.settingsTimer),
                  _segment<TimerFont>(
                    {
                      TimerFont.standard: l.settingsTimerStandard,
                      TimerFont.digital: l.settingsTimerDigital,
                      TimerFont.dots: l.settingsTimerDots,
                    },
                    timerFont,
                    state.setTimerFont,
                  ),
                  const SizedBox(height: 12),
                  // The chosen face, as the timer shows it.
                  SizedBox(
                    height: 40,
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: timerFont == TimerFont.standard
                          ? Text(
                              '12:34:56',
                              style: TextStyle(
                                fontSize: 36,
                                height: 1.1,
                                fontFeatures: tabular,
                                color: Theme.of(context).colorScheme.onSurface,
                              ),
                            )
                          : ClockText(
                              '12:34:56',
                              height: 30,
                              color: Theme.of(context).colorScheme.onSurface,
                              font: timerFont,
                            ),
                    ),
                  ),
                ],
                [
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(l.settingsBeyondGoal),
                    value: state.beyondGoal,
                    onChanged: state.setBeyondGoal,
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(l.settingsGraphStages),
                    value: state.graphStages,
                    onChanged: state.setGraphStages,
                  ),
                  const SizedBox(height: 24),
                  // Past 72 hours the warning background can be turned off
                  // for this fast; the caution on the Fast screen stays.
                  if (state.pastWarning) ...[
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(l.settingsWarningBackground),
                      subtitle: Text(l.settingsWarningBackgroundDetail),
                      value: state.warningBackground,
                      onChanged: state.setWarningBackground,
                    ),
                    const SizedBox(height: 24),
                  ],
                  // Hidden backgrounds, once one is unlocked.
                  if (state.unlocked.isNotEmpty) ...[
                    Label(l.settingsBackground),
                    _segment<Egg?>(
                      {
                        null: l.settingsBackgroundOff,
                        if (state.unlocked.contains(Egg.hourglass))
                          Egg.hourglass: l.backgroundHourglass,
                        if (state.unlocked.contains(Egg.purely))
                          Egg.purely: l.backgroundPurely,
                        if (state.unlocked.contains(Egg.sakura))
                          Egg.sakura: l.backgroundSakura,
                      },
                      state.backdrop,
                      state.setBackdrop,
                    ),
                    const SizedBox(height: 24),
                  ],
                  Label(l.settingsAbout),
                  _page(context, l.settingsDisclaimer, const DisclaimerPage()),
                  _page(context, 'Hakase Studio', const StudioPage()),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(l.settingsEnterCode),
                    trailing: Icon(
                      Icons.chevron_right,
                      color: Theme.of(context).colorScheme.outline,
                    ),
                    onTap: () => _enterCode(context),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  static bool _wide(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    return size.width > size.height;
  }

  /// Landscape: how things look on the left, the rest on the right. One
  /// column otherwise.
  static Widget _columns(
    BuildContext context,
    List<Widget> look,
    List<Widget> rest,
  ) {
    if (!_wide(context)) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [...look, const SizedBox(height: 16), ...rest],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(24, 8, 12, 24),
            children: look,
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(12, 8, 24, 24),
            children: rest,
          ),
        ),
      ],
    );
  }

  /// Asks for a code and switches on what it opens.
  Future<void> _enterCode(BuildContext context) async {
    final l = L.of(context);
    final field = TextEditingController();
    final code = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l.settingsEnterCode),
        content: TextField(
          controller: field,
          autofocus: true,
          autocorrect: false,
          enableSuggestions: false,
          textInputAction: TextInputAction.done,
          onSubmitted: (v) => Navigator.pop(context, v),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(l.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, field.text),
            child: Text(l.ok),
          ),
        ],
      ),
    );
    // The dialog is still closing: let go of the field once it has gone.
    Future.delayed(const Duration(seconds: 1), field.dispose);
    if (code == null || code.trim().isEmpty) return;
    final e = await state.enterCode(code);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(switch (e) {
            Egg.hourglass => l.settingsBackgroundOn(l.backgroundHourglass),
            Egg.purely => l.settingsBackgroundOn(l.backgroundPurely),
            Egg.sakura => l.settingsBackgroundOn(l.backgroundSakura),
            null => l.settingsCodeWrong,
          }),
        ),
      );
  }

  static Widget _page(BuildContext context, String title, Widget page) =>
      ListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(title),
        trailing: Icon(
          Icons.chevron_right,
          color: Theme.of(context).colorScheme.outline,
        ),
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute<void>(builder: (_) => page),
        ),
      );

  static Widget _segment<T>(
    Map<T, String> options,
    T value,
    ValueChanged<T> onChanged,
  ) => SegmentedButton<T>(
    showSelectedIcon: false,
    segments: [
      for (final e in options.entries)
        ButtonSegment(value: e.key, label: Text(e.value)),
    ],
    selected: {value},
    onSelectionChanged: (v) => onChanged(v.first),
  );
}
