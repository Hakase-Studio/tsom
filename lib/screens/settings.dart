import 'package:material_ui/material_ui.dart';

import '../stages.dart';
import '../state.dart';
import '../theme.dart';
import '../widgets.dart';
import 'about.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key, required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Settings')),
    body: SafeArea(
      top: false,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: ListenableBuilder(
            listenable: state,
            builder: (context, _) => ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
              children: [
                const Label('Theme'),
                _segment<ThemeChoice>(
                  {
                    ThemeChoice.light: 'Light',
                    ThemeChoice.dark: 'Dark',
                    ThemeChoice.dynamic: 'Dynamic',
                  },
                  state.theme,
                  state.setTheme,
                ),
                const SizedBox(height: 24),
                const Label('Stage colours'),
                _segment<bool>(
                  {false: 'Standard', true: 'Colour-blind'},
                  colourBlind,
                  state.setColourBlind,
                ),
                const SizedBox(height: 12),
                StageBand(
                  hours: [
                    for (var i = 0; i < stages.length; i++)
                      trackEnd(i) - stages[i].startH,
                  ],
                  height: 10,
                ),
                const SizedBox(height: 16),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Show stages beyond my goal'),
                  value: state.beyondGoal,
                  onChanged: state.setBeyondGoal,
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Show stages on graphs'),
                  value: state.graphStages,
                  onChanged: state.setGraphStages,
                ),
                const SizedBox(height: 24),
                const Label('About'),
                _page(context, 'Disclaimer', const DisclaimerPage()),
                _page(context, 'Hakase Studio', const StudioPage()),
              ],
            ),
          ),
        ),
      ),
    ),
  );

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
