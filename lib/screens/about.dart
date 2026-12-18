import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../theme.dart';

/// A short page of plain text sections.
class _Page extends StatelessWidget {
  const _Page({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(title)),
    body: SafeArea(
      top: false,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
            children: children,
          ),
        ),
      ),
    ),
  );
}

class _Para extends StatelessWidget {
  const _Para(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: Text(
      text,
      style: TextStyle(
        fontSize: 15,
        height: 1.45,
        color: Theme.of(context).colorScheme.onSurface,
      ),
    ),
  );
}

class DisclaimerPage extends StatelessWidget {
  const DisclaimerPage({super.key});

  @override
  Widget build(BuildContext context) => const _Page(
    title: 'Disclaimer',
    children: [
      Label('Not medical advice'),
      _Para(
        'This app does not give medical advice. Stages, charts and figures '
        'are estimates based on published research and on what you enter. '
        'They may not be right for you.',
      ),
      _Para(
        'Talk to a doctor before fasting, and stop if you feel faint, '
        'confused or unwell. Fasting longer than 72 hours should be '
        'supervised.',
      ),
      _Para(
        'Do not fast if you are pregnant or breastfeeding, under 18, have '
        'diabetes or take insulin or other glucose-lowering medication, or '
        'have had an eating disorder, unless a doctor supervises it.',
      ),
      _Para(
        'After a fast of three days or more, start with small, light meals. '
        'Eating normally straight away can be dangerous (refeeding '
        'syndrome).',
      ),
      _Para(
        'Operating machinery or lifting heavy objects is not recommended '
        'during a prolonged fast.',
      ),
      _Para(
        'Fasting can affect how some medications work. If you take any, '
        'check with your doctor or pharmacist first.',
      ),
      SizedBox(height: 8),
      Label('No warranty'),
      _Para('This app is provided as is, without warranty of any kind.'),
      _Para(
        'Hakase Studio and the app\'s contributors are not liable for any '
        'harm, loss or damage arising from its use.',
      ),
    ],
  );
}

/// The version in pubspec.yaml, without the build number. A test keeps the
/// two the same.
const appVersion = '1.0.1';

class StudioPage extends StatelessWidget {
  const StudioPage({super.key});

  static final _site = Uri.parse('https://hakase.studio');

  static const _libraries = [
    ('Flutter', 'BSD-3-Clause'),
    ('sqflite', 'BSD-2-Clause'),
    ('file_picker', 'MIT'),
    ('flutter_local_notifications', 'BSD-3-Clause'),
    ('timezone', 'BSD-2-Clause'),
    ('url_launcher', 'BSD-3-Clause'),
  ];

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return _Page(
      title: 'Hakase Studio',
      children: [
        const _Para(
          'Made by Hakase Studio. Free and open source under the GNU '
          'General Public License, version 3. We welcome pull requests.',
        ),
        const SizedBox(height: 8),
        const Label('Your data'),
        const _Para(
          'This app collects no data at all. It has no internet access, no '
          'accounts, no analytics and no ads. All data is saved in a small local '
          'database which can be exported by the user.',
        ),
        const SizedBox(height: 8),
        const Label('Open source libraries'),
        for (final (name, licence) in _libraries)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    name,
                    style: TextStyle(fontSize: 15, color: cs.onSurface),
                  ),
                ),
                Text(
                  licence,
                  style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant),
                ),
              ],
            ),
          ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            style: TextButton.styleFrom(padding: EdgeInsets.zero),
            onPressed: () => showLicensePage(context: context),
            child: const Text('All licences'),
          ),
        ),
        const SizedBox(height: 16),
        const Label('Check out our other apps!'),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            style: TextButton.styleFrom(padding: EdgeInsets.zero),
            onPressed: () =>
                launchUrl(_site, mode: LaunchMode.externalApplication),
            icon: const HakaseMark(size: 20),
            label: const Text('hakase.studio'),
          ),
        ),
        const SizedBox(height: 24),
        Text(
          'Tsom $appVersion',
          style: TextStyle(
            fontSize: 13,
            color: cs.onSurfaceVariant,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}

/// The Hakase Studio mark, drawn from the shapes in hakase.studio's
/// favicon.svg (64 x 64): a cream H on navy with a coral seal dot.
class HakaseMark extends StatelessWidget {
  const HakaseMark({super.key, this.size = 20});

  final double size;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: const _MarkPainter());
}

class _MarkPainter extends CustomPainter {
  const _MarkPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 64);
    canvas.drawRRect(
      RRect.fromLTRBR(0, 0, 64, 64, const Radius.circular(12)),
      Paint()..color = const Color(0xFF1D2638),
    );
    final h = Paint()
      ..color = const Color(0xFFFFFAF3)
      ..strokeWidth = 6
      ..strokeCap = StrokeCap.round;
    canvas
      ..drawLine(const Offset(20, 16), const Offset(20, 48), h)
      ..drawLine(const Offset(40, 16), const Offset(40, 48), h)
      ..drawLine(const Offset(20, 32), const Offset(40, 32), h)
      ..drawCircle(
        const Offset(50, 48),
        5,
        Paint()..color = const Color(0xFFEF6447),
      );
  }

  @override
  bool shouldRepaint(_MarkPainter old) => false;
}
