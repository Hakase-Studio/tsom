import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:sqflite/sqflite.dart';

import 'alerts.dart';
import 'csv.dart';
import 'l10n/l10n.dart';
import 'model.dart';
import 'stages.dart';

enum ThemeChoice { light, dark, dynamic }

/// App data, kept in one small SQLite file.
class AppState extends ChangeNotifier {
  late Database _db;

  Profile profile = const Profile();
  bool imperial = false;
  ThemeChoice theme = ThemeChoice.dark;

  /// Finished fasts, newest first.
  List<Fast> history = [];
  Fast? active;

  /// Runs once a second, only while a fast is on and the app is on screen.
  Timer? _watch;
  AppLifecycleListener? _life;
  final alerts = Alerts();
  int _stage = 0;
  bool _warning = false;
  int _minute = 0;

  /// Hidden backgrounds unlocked so far, and the one shown (null for none).
  Set<Egg> unlocked = {};
  Egg? backdrop;

  /// Set to an egg the moment it unlocks, so the app can say so.
  final justUnlocked = ValueNotifier<Egg?>(null);

  /// The start (ms) of the running fast while it counts towards the eggs:
  /// started live and its start never changed. Kept out of CSV exports.
  int? _clean;

  /// Goals from [purelyGoals] completed by such fasts.
  Set<String> _done = {};

  /// The id of the fast whose warning background the user turned off. Tied
  /// to one fast, so the next fast past 72 hours warns again. Kept out of
  /// CSV exports.
  int? _calm;

  Duration get elapsed =>
      active == null ? Duration.zero : DateTime.now().difference(active!.start);
  double get hours => elapsed.inMilliseconds / 3600000;

  /// Current stage, 0 when not fasting.
  int get stage => active == null ? 0 : stageAt(hours);

  /// Something moves behind the screens: the 72-hour warning, a Daniel
  /// fast's vegetables or an unlocked background.
  bool get busyBackground =>
      warning || (active?.daniel ?? false) || backdrop != null;

  /// Fasting from food past 72 hours. A Daniel fast eats vegetables, so it
  /// never sets this off. The caution on the Fast screen follows this.
  bool get pastWarning => active != null && !active!.daniel && hours >= 72;

  /// Past 72 hours with the warning look on: dark, with the red background
  /// behind every screen. The user can turn it off for the fast.
  bool get warning => pastWarning && warningBackground;

  bool get warningBackground => active == null || _calm != active!.id;

  Future<void> setWarningBackground(bool on) async {
    _calm = on ? null : active?.id;
    notifyListeners();
    await _put({'calm': '${_calm ?? ''}'});
  }

  Future<void> load({String? path}) async {
    _db = await openDatabase(
      path ?? '${await getDatabasesPath()}/fasting.db',
      version: 1,
      onCreate: (db, _) async {
        await db.execute(
          'CREATE TABLE fasts ('
          'id INTEGER PRIMARY KEY AUTOINCREMENT, '
          'start INTEGER NOT NULL, '
          '"end" INTEGER, '
          'goal INTEGER, '
          'preset TEXT NOT NULL)',
        );
        await db.execute(
          'CREATE TABLE kv (k TEXT PRIMARY KEY, v TEXT NOT NULL)',
        );
      },
    );
    await _reload();
    _life = AppLifecycleListener(onStateChange: (_) => _arm());
    _arm();
  }

  Future<void> _reload() async {
    final kv = {
      for (final r in await _db.query('kv')) r['k'] as String: r['v'] as String,
    };
    profile = Profile.fromMap(kv);
    imperial = kv['units'] == 'imperial';
    theme = ThemeChoice.values.firstWhere(
      (t) => t.name == kv['theme'],
      orElse: () => ThemeChoice.dark,
    );
    colourBlind = kv['palette'] == 'colourblind';
    barStyle = BarStyle.values.firstWhere(
      (s) => s.name == kv['style'],
      orElse: () => BarStyle.gradient,
    );
    disclaimerSeen = kv['disclaimer'] == '1';
    beyondGoal = kv['beyond'] != '0';
    timerFont = TimerFont.values.firstWhere(
      (f) => f.name == kv['clock'],
      orElse: () => TimerFont.standard,
    );
    final own = int.tryParse(kv['own_goal'] ?? '');
    if (own != null && own > 0) ownGoal = Duration(minutes: own);
    graphStages = kv['graphstages'] != '0';
    chartAlt = {...?kv['charts']?.split(',').where((c) => c.isNotEmpty)};
    unlocked = {
      for (final e in Egg.values)
        if ((kv['eggs'] ?? '').split(',').contains(e.name)) e,
    };
    // Only an unlocked background can be shown, whatever a file says.
    backdrop = unlocked.where((e) => e.name == kv['backdrop']).firstOrNull;
    _clean = int.tryParse(kv['clean'] ?? '');
    _calm = int.tryParse(kv['calm'] ?? '');
    _done = {...?kv['done']?.split(',').where((c) => c.isNotEmpty)};

    final rows = await _db.query('fasts', orderBy: 'start DESC');
    final all = rows.map(_fromRow).toList();
    active = all.where((f) => f.end == null).firstOrNull;
    history = all.where((f) => f.end != null).toList();
    _stage = stage;
    _warning = warning;
    notifyListeners();
    if (_life != null) _arm();
    await alerts.plan(active);
  }

  void _arm() {
    final st = WidgetsBinding.instance.lifecycleState;
    final on =
        active != null && (st == null || st == AppLifecycleState.resumed);
    if (on && _watch == null) {
      _watch = Timer.periodic(const Duration(seconds: 1), (_) => _check());
      _check();
    } else if (!on) {
      _watch?.cancel();
      _watch = null;
    }
  }

  /// Rebuilds the app when the stage changes (Dynamic theme, 72-hour
  /// warning) and once a minute during a fast (log and body figures).
  void _check() {
    final f = active;
    if (f != null &&
        _clean == f.start.millisecondsSinceEpoch &&
        elapsed >= const Duration(hours: 72)) {
      unlock(Egg.hourglass);
    }
    final minute = active == null ? 0 : elapsed.inMinutes;
    if (stage != _stage || warning != _warning || minute != _minute) {
      _minute = minute;
      _stage = stage;
      _warning = warning;
      notifyListeners();
    }
  }

  static Fast _fromRow(Map<String, Object?> r) => Fast(
    id: r['id'] as int,
    start: DateTime.fromMillisecondsSinceEpoch(r['start'] as int),
    end: r['end'] == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch(r['end'] as int),
    goal: r['goal'] == null ? null : Duration(milliseconds: r['goal'] as int),
    preset: r['preset'] as String,
  );

  static Map<String, Object?> _toRow(Fast f) => {
    'start': f.start.millisecondsSinceEpoch,
    'end': f.end?.millisecondsSinceEpoch,
    'goal': f.goal?.inMilliseconds,
    'preset': f.preset,
  };

  Future<void> start(Preset p, DateTime at) async {
    if (active != null) return;
    await alerts.ask();
    await _db.insert(
      'fasts',
      _toRow(Fast(start: at, goal: p.goal(at), preset: p.id)),
    );
    _clean = startedLive(at, DateTime.now()) ? at.millisecondsSinceEpoch : null;
    await _put({'clean': '${_clean ?? ''}'});
    await _reload();
  }

  Future<void> end() async {
    final f = active;
    if (f == null) return;
    final now = DateTime.now();
    if (_clean == f.start.millisecondsSinceEpoch) {
      final length = now.difference(f.start);
      if (length >= const Duration(hours: 72)) await unlock(Egg.hourglass);
      if (purelyGoals.contains(f.preset) &&
          f.goal != null &&
          length >= f.goal!) {
        _done.add(f.preset);
        await _put({'done': _done.join(',')});
        if (_done.containsAll(purelyGoals)) await unlock(Egg.purely);
      }
    }
    _clean = null;
    await _put({'clean': ''});
    await _db.update(
      'fasts',
      {'end': DateTime.now().millisecondsSinceEpoch},
      where: 'id = ?',
      whereArgs: [f.id],
    );
    await _reload();
  }

  /// The goal the Own goal preset sets, kept for next time.
  Future<void> setOwnGoal(Duration g) async {
    ownGoal = g;
    notifyListeners();
    await _put({'own_goal': '${g.inMinutes}'});
  }

  /// Moves the running fast to a longer goal; a shorter one is refused.
  Future<void> setGoal(Preset p) async {
    final f = active;
    if (f == null) return;
    final g = p.goal(f.start);
    if (f.goal == null || (g != null && g <= f.goal!)) return;
    await _db.update(
      'fasts',
      {'goal': g?.inMilliseconds, 'preset': p.id},
      where: 'id = ?',
      whereArgs: [f.id],
    );
    await _reload();
  }

  /// Moves the running fast's start, replacing the old one. Returns why it
  /// was refused, in [l]'s language, or null.
  Future<String?> setStart(DateTime at, L l) async {
    final f = active;
    if (f == null) return null;
    if (at.isAfter(DateTime.now())) return l.errorStartFuture;
    for (final o in history) {
      if (at.isBefore(o.end!)) return l.errorOverlapsEarlier;
    }
    // A moved start no longer counts towards the eggs.
    _clean = null;
    await _put({'clean': ''});
    await _db.update(
      'fasts',
      {
        'start': at.millisecondsSinceEpoch,
        'goal': _goalFor(f, at)?.inMilliseconds,
      },
      where: 'id = ?',
      whereArgs: [f.id],
    );
    await _reload();
    return null;
  }

  /// Changes a finished fast's times. Returns why it was refused, in [l]'s
  /// language, or null.
  Future<String?> editFast(Fast f, DateTime start, DateTime end, L l) async {
    if (!end.isAfter(start)) return l.errorEndBeforeStart;
    if (end.isAfter(DateTime.now())) return l.errorEndFuture;
    final now = DateTime.now();
    for (final o in [?active, ...history]) {
      if (o.id == f.id) continue;
      if (start.isBefore(o.end ?? now) && o.start.isBefore(end)) {
        return l.errorOverlapsAnother;
      }
    }
    await _db.update(
      'fasts',
      {
        'start': start.millisecondsSinceEpoch,
        'end': end.millisecondsSinceEpoch,
        'goal': _goalFor(f, start)?.inMilliseconds,
      },
      where: 'id = ?',
      whereArgs: [f.id],
    );
    await _reload();
    return null;
  }

  /// [f]'s goal when it starts at [at]. An own goal stays as it was set.
  static Duration? _goalFor(Fast f, DateTime at) =>
      f.preset == 'own' ? f.goal : Preset.byId(f.preset).goal(at);

  Future<void> delete(Fast f) async {
    await _db.delete('fasts', where: 'id = ?', whereArgs: [f.id]);
    await _reload();
  }

  Future<void> _put(Map<String, String> kv) async {
    final b = _db.batch();
    kv.forEach(
      (k, v) => b.insert('kv', {
        'k': k,
        'v': v,
      }, conflictAlgorithm: ConflictAlgorithm.replace),
    );
    await b.commit(noResult: true);
  }

  Future<void> setProfile(Profile p) async {
    profile = p;
    notifyListeners();
    // One transaction per save, so quick keystrokes land in order.
    await _db.transaction((txn) async {
      await txn.delete(
        'kv',
        where: 'k IN (${List.filled(Profile.keys.length, '?').join(',')})',
        whereArgs: Profile.keys,
      );
      for (final e in p.toMap().entries) {
        await txn.insert('kv', {
          'k': e.key,
          'v': e.value,
        }, conflictAlgorithm: ConflictAlgorithm.replace);
      }
    });
  }

  Future<void> setImperial(bool v) async {
    imperial = v;
    notifyListeners();
    await _put({'units': v ? 'imperial' : 'metric'});
  }

  /// The Body disclaimer has been accepted on this device.
  bool disclaimerSeen = false;

  Future<void> acceptDisclaimer() async {
    disclaimerSeen = true;
    await _put({'disclaimer': '1'});
  }

  /// Timer charts showing their second view ('glucose', 'ketones', 'fat', 'weight').
  Set<String> chartAlt = {};

  Future<void> toggleChart(String id) async {
    chartAlt = {...chartAlt}..toggle(id);
    notifyListeners();
    await _put({'charts': chartAlt.join(',')});
  }

  /// The timer's bar shows stages past the goal.
  bool beyondGoal = true;

  Future<void> setBeyondGoal(bool v) async {
    beyondGoal = v;
    notifyListeners();
    await _put({'beyond': v ? '1' : '0'});
  }

  /// Timer graphs show the stages as faint bands.
  bool graphStages = true;

  Future<void> setGraphStages(bool v) async {
    graphStages = v;
    notifyListeners();
    await _put({'graphstages': v ? '1' : '0'});
  }

  Future<void> setColourBlind(bool v) async {
    colourBlind = v;
    notifyListeners();
    await _put({'palette': v ? 'colourblind' : 'standard'});
  }

  /// Gradients and lines (the default), dithered pixels or dots.
  Future<void> setBarStyle(BarStyle v) async {
    barStyle = v;
    notifyListeners();
    await _put({'style': v.name});
  }

  /// The timer's digits: the app's type, seven-segment or dots.
  Future<void> setTimerFont(TimerFont f) async {
    timerFont = f;
    notifyListeners();
    await _put({'clock': f.name});
  }

  Future<void> setTheme(ThemeChoice t) async {
    theme = t;
    notifyListeners();
    await _put({'theme': t.name});
  }

  /// Unlocks [e] and shows it. Returns false if it was already unlocked.
  /// [announce] tells the app to say so.
  Future<bool> unlock(Egg e, {bool announce = true}) async {
    if (unlocked.contains(e)) return false;
    unlocked = {...unlocked, e};
    backdrop = e;
    if (announce) justUnlocked.value = e;
    notifyListeners();
    await _put({
      'eggs': unlocked.map((u) => u.name).join(','),
      'backdrop': e.name,
    });
    return true;
  }

  /// The hidden background shown, or null for none.
  Future<void> setBackdrop(Egg? e) async {
    backdrop = e;
    notifyListeners();
    await _put({'backdrop': e?.name ?? ''});
  }

  /// Unlocks what [code] opens. Returns the egg, or null if it opens nothing.
  Future<Egg?> enterCode(String code) async {
    final e = eggForCode(code);
    if (e == null) return null;
    if (!await unlock(e, announce: false)) await setBackdrop(e);
    return e;
  }

  Map<String, String> get settings => {
    ...profile.toMap(),
    'units': imperial ? 'imperial' : 'metric',
    'theme': theme.name,
    'palette': colourBlind ? 'colourblind' : 'standard',
    'style': barStyle.name,
    'beyond': beyondGoal ? '1' : '0',
    'graphstages': graphStages ? '1' : '0',
    'own_goal': '${ownGoal.inMinutes}',
    'clock': timerFont.name,
  };

  String exportCsv() => toCsv([?active, ...history], settings);

  /// Merges a CSV export. Returns fasts added and rows skipped.
  Future<(int, int)> importCsv(String text) async {
    final data = parseCsv(text);
    final known = {
      for (final f in [?active, ...history])
        f.start.millisecondsSinceEpoch ~/ 1000,
    };
    var added = 0;
    var skipped = data.skipped;
    var hasActive = active != null;
    final b = _db.batch();
    for (final f in data.fasts) {
      final key = f.start.millisecondsSinceEpoch ~/ 1000;
      if (known.contains(key) || (f.end == null && hasActive)) {
        skipped++;
        continue;
      }
      if (f.end == null) hasActive = true;
      known.add(key);
      b.insert('fasts', _toRow(f));
      added++;
    }
    await b.commit(noResult: true);
    final allowed = {
      ...Profile.keys,
      'units',
      'theme',
      'palette',
      'style',
      'beyond',
      'graphstages',
      'own_goal',
      'clock',
    };
    await _put({
      for (final e in data.settings.entries)
        if (allowed.contains(e.key)) e.key: e.value,
    });
    await _reload();
    return (added, skipped);
  }

  @override
  void dispose() {
    _watch?.cancel();
    _life?.dispose();
    super.dispose();
  }
}

extension on Set<String> {
  void toggle(String v) => contains(v) ? remove(v) : add(v);
}
