import 'l10n/l10n.dart';
import 'model.dart';

/// One file holds both fasts and settings:
///
/// type,start,end,hours,goal_hours,preset,key,value
/// fast,2026-12-17T20:15:00.000Z,2026-12-18T14:30:00.000Z,18.25,24,even,,
/// setting,,,,,,weight_kg,82.5
///
/// Times are UTC ISO 8601. `hours` is for spreadsheets and ignored on import.
const csvHeader = 'type,start,end,hours,goal_hours,preset,key,value';

String toCsv(List<Fast> fasts, Map<String, String> settings) {
  final b = StringBuffer('$csvHeader\n');
  for (final f in fasts) {
    final end = f.end;
    final hours = end == null
        ? ''
        : (end.difference(f.start).inSeconds / 3600).toStringAsFixed(2);
    final goal = f.goal == null
        ? ''
        : (f.goal!.inSeconds / 3600).toStringAsFixed(2);
    b.writeln(
      [
        'fast',
        f.start.toUtc().toIso8601String(),
        end?.toUtc().toIso8601String() ?? '',
        hours,
        goal,
        _q(f.preset),
        '',
        '',
      ].join(','),
    );
  }
  settings.forEach((k, v) {
    b.writeln(['setting', '', '', '', '', '', _q(k), _q(v)].join(','));
  });
  return b.toString();
}

String _q(String s) =>
    s.contains(RegExp('[",\n\r]')) ? '"${s.replaceAll('"', '""')}"' : s;

class CsvData {
  CsvData(this.fasts, this.settings, this.skipped);

  final List<Fast> fasts;
  final Map<String, String> settings;

  /// Rows that could not be read.
  final int skipped;
}

CsvData parseCsv(String text) {
  final rows = _rows(text.replaceFirst('﻿', ''));
  if (rows.isEmpty) throw FormatException(deviceL.csvEmpty);
  final head = rows.first.map((c) => c.trim().toLowerCase()).toList();
  int col(String n) => head.indexOf(n);
  final iType = col('type'), iStart = col('start'), iEnd = col('end');
  final iGoal = col('goal_hours'), iPreset = col('preset');
  final iKey = col('key'), iValue = col('value');
  if (iType < 0 || iStart < 0) {
    throw FormatException(deviceL.csvNotExport);
  }
  String at(List<String> r, int i) => i >= 0 && i < r.length ? r[i].trim() : '';

  final fasts = <Fast>[];
  final settings = <String, String>{};
  var skipped = 0;
  for (final r in rows.skip(1)) {
    if (r.every((c) => c.trim().isEmpty)) continue;
    switch (at(r, iType)) {
      case 'fast':
        final start = DateTime.tryParse(at(r, iStart))?.toLocal();
        final endText = at(r, iEnd);
        final end = endText.isEmpty
            ? null
            : DateTime.tryParse(endText)?.toLocal();
        final goalH = double.tryParse(at(r, iGoal));
        if (start == null ||
            (endText.isNotEmpty && end == null) ||
            (end != null && end.isBefore(start))) {
          skipped++;
          continue;
        }
        final preset = at(r, iPreset);
        fasts.add(
          Fast(
            start: start,
            end: end,
            goal: goalH == null
                ? null
                : Duration(seconds: (goalH * 3600).round()),
            preset: preset.isEmpty ? 'open' : preset,
          ),
        );
      case 'setting':
        final k = at(r, iKey);
        if (k.isEmpty) {
          skipped++;
        } else {
          settings[k] = at(r, iValue);
        }
      default:
        skipped++;
    }
  }
  return CsvData(fasts, settings, skipped);
}

/// RFC 4180 rows, quotes allowed.
List<List<String>> _rows(String s) {
  final rows = <List<String>>[];
  var row = <String>[];
  final cell = StringBuffer();
  var quoted = false;
  for (var i = 0; i < s.length; i++) {
    final c = s[i];
    if (quoted) {
      if (c == '"') {
        if (i + 1 < s.length && s[i + 1] == '"') {
          cell.write('"');
          i++;
        } else {
          quoted = false;
        }
      } else {
        cell.write(c);
      }
    } else if (c == '"' && cell.isEmpty) {
      quoted = true;
    } else if (c == ',') {
      row.add(cell.toString());
      cell.clear();
    } else if (c == '\n' || c == '\r') {
      if (c == '\r' && i + 1 < s.length && s[i + 1] == '\n') i++;
      row.add(cell.toString());
      cell.clear();
      rows.add(row);
      row = <String>[];
    } else {
      cell.write(c);
    }
  }
  if (cell.isNotEmpty || row.isNotEmpty) {
    row.add(cell.toString());
    rows.add(row);
  }
  return rows;
}
