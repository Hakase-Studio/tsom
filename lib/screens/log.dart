import 'dart:convert';
import 'dart:math' as math;

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../format.dart';
import '../l10n/l10n.dart';
import '../model.dart';
import '../stages.dart';
import '../state.dart';
import '../theme.dart';
import '../widgets.dart';

class LogScreen extends StatefulWidget {
  const LogScreen({super.key, required this.state, this.columns = 0});

  final AppState state;

  /// Landscape: 2, the calendar, totals and stage hours beside the fasts,
  /// filling the height given. 0 on phones: one scrolling page.
  final int columns;

  @override
  State<LogScreen> createState() => _LogScreenState();
}

class _LogScreenState extends State<LogScreen> {
  late DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);
  DateTime? _day;
  int? _open;

  /// Stage totals over every fast instead of the month (or day) shown.
  bool _allTime = false;

  AppState get s => widget.state;

  static DateTime _dayOf(DateTime t) => DateTime(t.year, t.month, t.day);

  /// Every fast, the running one included.
  List<Fast> get _all => [if (s.active != null) s.active!, ...s.history];

  /// Deepest stage reached by the end of [day], or null if no fast covers it.
  /// The mark under a day: the furthest stage a fast reached that day, or
  /// the Daniel fast's green.
  Color? _markOn(DateTime day) {
    final dayEnd = DateTime(day.year, day.month, day.day + 1);
    final now = DateTime.now();
    int? best;
    var daniel = false;
    for (final f in _all) {
      final end = f.end ?? now;
      if (!f.start.isBefore(dayEnd) || !end.isAfter(day)) continue;
      if (f.daniel) {
        daniel = true;
        continue;
      }
      final upTo = end.isBefore(dayEnd) ? end : dayEnd;
      final st = stageAt(upTo.difference(f.start).inMinutes / 60);
      best = best == null ? st : math.max(best, st);
    }
    return best != null ? stages[best].color : (daniel ? danielColor : null);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final l = L.of(context);
    final inMonth = _all.where((f) {
      final next = DateTime(_month.year, _month.month + 1);
      return f.start.isBefore(next) &&
          (f.end ?? DateTime.now()).isAfter(_month);
    }).toList();
    final shown = _day == null
        ? inMonth
        : inMonth.where((f) {
            final next = DateTime(_day!.year, _day!.month, _day!.day + 1);
            return f.start.isBefore(next) &&
                (f.end ?? DateTime.now()).isAfter(_day!);
          }).toList();
    final done = inMonth.where((f) => f.end != null).toList();
    final total = done.fold(Duration.zero, (a, f) => a + f.lengthAt(f.end!));
    final longest = done.fold(
      Duration.zero,
      (a, f) => f.lengthAt(f.end!) > a ? f.lengthAt(f.end!) : a,
    );
    final now = DateTime.now();
    final perStage = List.filled(stages.length, 0.0);
    // A Daniel fast eats vegetables, so it spends no time in these stages.
    for (final f in (_allTime ? _all : shown).where((f) => !f.daniel)) {
      final h = f.lengthAt(now).inMilliseconds / 3600000;
      final each = hoursPerStage(h);
      for (var i = 0; i < stages.length; i++) {
        perStage[i] += each[i];
      }
    }

    // The calendar and its totals, then the stage hours and the fasts.
    final calendar = <Widget>[
      Row(
        children: [
          Expanded(
            child: Text(
              monthYear(_month),
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w500,
                color: cs.onSurface,
              ),
            ),
          ),
          IconButton(
            tooltip: l.logPreviousMonth,
            icon: const Icon(Icons.chevron_left),
            onPressed: () => setState(() {
              _month = DateTime(_month.year, _month.month - 1);
              _day = null;
            }),
          ),
          IconButton(
            tooltip: l.logNextMonth,
            icon: const Icon(Icons.chevron_right),
            onPressed: () => setState(() {
              _month = DateTime(_month.year, _month.month + 1);
              _day = null;
            }),
          ),
          PopupMenuButton<String>(
            tooltip: l.logData,
            icon: const Icon(Icons.more_vert),
            onSelected: (v) => v == 'export' ? _export() : _import(),
            itemBuilder: (_) => [
              PopupMenuItem(value: 'export', child: Text(l.logExport)),
              PopupMenuItem(value: 'import', child: Text(l.logImport)),
            ],
          ),
        ],
      ),
      const SizedBox(height: 4),
      // Over a moving background the days sit on a panel, as the rest of
      // the log does, so they stay readable. Tight, to keep the log on
      // one screen.
      if (widget.state.busyBackground)
        Container(
          padding: const EdgeInsets.fromLTRB(4, 4, 4, 2),
          decoration: BoxDecoration(
            color: cs.surfaceContainerLow.withValues(alpha: panelAlpha),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: cs.outlineVariant),
          ),
          child: _calendar(context),
        )
      else
        _calendar(context),
      const SizedBox(height: 16),
      Row(
        children: [
          _stat(context, l.logFasts, '${done.length}'),
          _stat(context, l.logTotal, short(total)),
          _stat(context, l.logLongest, short(longest)),
        ],
      ),
    ];
    final fasts = <Widget>[
      if (_all.isNotEmpty) ...[
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(child: Label(l.logStageHours)),
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: SegmentedButton<bool>(
                showSelectedIcon: false,
                style: const ButtonStyle(
                  visualDensity: VisualDensity.compact,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                segments: [
                  ButtonSegment(
                    value: false,
                    label: Text(_day == null ? l.logMonth : l.logDay),
                  ),
                  ButtonSegment(value: true, label: Text(l.logAllTime)),
                ],
                selected: {_allTime},
                onSelectionChanged: (v) => setState(() => _allTime = v.first),
              ),
            ),
          ],
        ),
        Panel(
          child: Column(
            children: [
              if (!perStage.any((h) => h > 0))
                Text(
                  l.logNoFasts,
                  style: TextStyle(fontSize: 14, color: cs.onSurfaceVariant),
                )
              else ...[
                StageBand(hours: perStage, height: 10),
                const SizedBox(height: 8),
              ],
              for (var i = 0; i < stages.length; i++)
                if (perStage[i] > 0)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Row(
                      children: [
                        Dot(stages[i].color),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            stageName(l, i),
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 14, color: cs.onSurface),
                          ),
                        ),
                        Text(
                          _hours(l, perStage[i]),
                          style: TextStyle(
                            fontSize: 14,
                            fontFeatures: tabular,
                            color: cs.onSurface,
                          ),
                        ),
                      ],
                    ),
                  ),
            ],
          ),
        ),
      ],
    ];
    final month = <Widget>[
      Label(_day == null ? l.logThisMonth : date(_day!)),
      if (shown.isEmpty)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Text(
            l.logNoFasts,
            style: TextStyle(fontSize: 14, color: cs.outline),
          ),
        )
      else
        Panel(
          padding: 4,
          child: Column(
            children: [
              for (var i = 0; i < shown.length; i++) ...[
                if (i > 0) const Divider(indent: 12, endIndent: 12),
                _fastRow(context, shown[i]),
              ],
            ],
          ),
        ),
    ];
    Widget column(List<Widget> children) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    );
    if (widget.columns == 0) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          ...calendar,
          if (fasts.isNotEmpty) const SizedBox(height: 16),
          ...fasts,
          const SizedBox(height: 16),
          ...month,
        ],
      );
    }
    // Landscape: the calendar, totals and stage hours on the left; the
    // fasts fill the right, scrolling only if there are many.
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: SingleChildScrollView(
            child: column([
              ...calendar,
              if (fasts.isNotEmpty) const SizedBox(height: 16),
              ...fasts,
            ]),
          ),
        ),
        const SizedBox(width: 24),
        Expanded(
          child: column([
            month.first,
            Expanded(
              child: SingleChildScrollView(
                key: const Key('history'),
                child: column(month.sublist(1)),
              ),
            ),
          ]),
        ),
      ],
    );
  }

  /// Total hours, like 126h 30m.
  static String _hours(L l, double h) {
    final m = (h * 60).round();
    return l.durationHoursMinutes(
      thousands(m ~/ 60),
      (m % 60).toString().padLeft(2, '0'),
    );
  }

  Widget _stat(BuildContext context, String label, String value) {
    final cs = Theme.of(context).colorScheme;
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w500,
              fontFeatures: tabular,
              color: cs.onSurface,
            ),
          ),
        ],
      ),
    );
  }

  Widget _calendar(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final first = DateTime(_month.year, _month.month);
    final lead = first.weekday - 1;
    final days = DateTime(_month.year, _month.month + 1, 0).day;
    final today = _dayOf(DateTime.now());
    final cells = <Widget>[
      for (var i = 0; i < lead; i++) const SizedBox.shrink(),
      for (var d = 1; d <= days; d++)
        _dayCell(context, DateTime(_month.year, _month.month, d), today),
    ];
    // Short rows, so the month, its totals and its fasts fit on one
    // phone screen.
    return Column(
      children: [
        SizedBox(
          height: 20,
          child: Row(
            children: [
              for (final d in weekdayInitials())
                Expanded(
                  child: Center(
                    child: Text(
                      d,
                      style: TextStyle(fontSize: 12, color: cs.outline),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 4),
        LayoutBuilder(
          builder: (context, box) {
            final cell = (box.maxWidth - 6 * 4) / 7;
            return GridView.count(
              crossAxisCount: 7,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 2,
              crossAxisSpacing: 4,
              childAspectRatio: cell / 32,
              children: cells,
            );
          },
        ),
      ],
    );
  }

  Widget _dayCell(BuildContext context, DateTime day, DateTime today) {
    final cs = Theme.of(context).colorScheme;
    final mark = day.isAfter(today) ? null : _markOn(day);
    final selected = _day == day;
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: () => setState(() => _day = selected ? null : day),
      child: Container(
        decoration: BoxDecoration(
          color: selected ? cs.surfaceContainerHighest : null,
          borderRadius: BorderRadius.circular(8),
          border: day == today ? Border.all(color: cs.outline) : null,
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              '${day.day}',
              style: TextStyle(
                fontSize: 14,
                fontFeatures: tabular,
                color: day.isAfter(today) ? cs.outline : cs.onSurface,
              ),
            ),
            const SizedBox(height: 2),
            Container(
              width: 20,
              height: 3,
              decoration: BoxDecoration(
                color: mark ?? Colors.transparent,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _fastRow(BuildContext context, Fast f) {
    final cs = Theme.of(context).colorScheme;
    final l = L.of(context);
    final running = f.end == null;
    final len = f.lengthAt(DateTime.now());
    final h = len.inMilliseconds / 3600000;
    final open = _open == f.id;
    final preset = Preset.byId(f.preset);
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => setState(() => _open = open ? null : f.id),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  short(len),
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                    fontFeatures: tabular,
                    color: cs.onSurface,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    running ? l.logRunning : preset.name(l),
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant),
                  ),
                ),
                Text(
                  date(f.start),
                  style: TextStyle(fontSize: 13, color: cs.outline),
                ),
              ],
            ),
            const SizedBox(height: 8),
            StageBand(hours: hoursPerStage(h), daniel: f.daniel),
            if (open) ...[
              const SizedBox(height: 12),
              Text(
                l.logFrom(
                  dateTime(f.start),
                  running ? l.logNow : dateTime(f.end!),
                ),
                style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant),
              ),
              const SizedBox(height: 8),
              for (final (i, sh) in hoursPerStage(h).indexed)
                if (sh > 0 && !f.daniel)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      children: [
                        Dot(stages[i].color),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            stageName(l, i),
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 14, color: cs.onSurface),
                          ),
                        ),
                        Text(
                          short(Duration(seconds: (sh * 3600).round())),
                          style: TextStyle(
                            fontSize: 13,
                            fontFeatures: tabular,
                            color: cs.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
              if (!running)
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: () => _edit(f),
                      child: Text(l.logEdit),
                    ),
                    TextButton(
                      style: TextButton.styleFrom(foregroundColor: cs.error),
                      onPressed: () => _delete(f),
                      child: Text(l.logDelete),
                    ),
                  ],
                ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _edit(Fast f) async {
    var start = f.start;
    var end = f.end!;
    String? error;
    await showDialog<void>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, set) {
          final cs = Theme.of(c).colorScheme;
          final l = L.of(c);
          Widget row(String label, DateTime t, ValueChanged<DateTime> to) =>
              InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: () async {
                  final v = await pickDateTime(c, t);
                  if (v != null) set(() => to(v));
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Row(
                    children: [
                      Text(label, style: TextStyle(color: cs.onSurfaceVariant)),
                      const Spacer(),
                      Text(dateTime(t), style: TextStyle(color: cs.onSurface)),
                      const SizedBox(width: 8),
                      Icon(Icons.edit_outlined, size: 16, color: cs.outline),
                    ],
                  ),
                ),
              );
          return AlertDialog(
            title: Text(l.logEditTitle),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                row(l.logStart, start, (v) => start = v),
                row(l.logEnd, end, (v) => end = v),
                Text(
                  error ?? short(end.difference(start)),
                  style: TextStyle(
                    fontSize: 13,
                    color: error == null ? cs.onSurfaceVariant : cs.error,
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(c),
                child: Text(l.cancel),
              ),
              TextButton(
                onPressed: () async {
                  final e = await s.editFast(f, start, end, l);
                  if (e == null) {
                    if (c.mounted) Navigator.pop(c);
                  } else {
                    set(() => error = e);
                  }
                },
                child: Text(l.save),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _delete(Fast f) async {
    final l = L.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(l.logDeleteTitle),
        content: Text(
          l.logDeleteText(short(f.lengthAt(f.end!)), dateTime(f.start)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: Text(l.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            child: Text(l.logDelete),
          ),
        ],
      ),
    );
    if (ok == true) await s.delete(f);
  }

  void _say(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _export() async {
    final l = L.of(context);
    final now = DateTime.now();
    final name =
        'fasts-${now.year}-${now.month.toString().padLeft(2, '0')}-'
        '${now.day.toString().padLeft(2, '0')}.csv';
    try {
      final uri = await FilePicker.saveFile(
        fileName: name,
        bytes: utf8.encode(s.exportCsv()),
        mimeType: 'text/csv',
      );
      if (uri != null) _say(l.logExported);
    } catch (e) {
      _say(l.logExportFailed);
    }
  }

  Future<void> _import() async {
    final l = L.of(context);
    try {
      final file = await FilePicker.pickFile();
      if (file == null) return;
      final text = utf8.decode(await file.readAsBytes(), allowMalformed: true);
      final (added, skipped) = await s.importCsv(text);
      _say(
        skipped == 0
            ? l.logImported(added)
            : l.logImportedSkipped(added, skipped),
      );
    } on FormatException catch (e) {
      _say(e.message);
    } catch (_) {
      _say(l.logImportFailed);
    }
  }
}
