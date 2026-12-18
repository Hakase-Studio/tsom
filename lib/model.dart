import 'dart:math' as math;

import 'l10n/l10n.dart';

/// The user's body details. Stored in metric; shown in either system.
class Profile {
  const Profile({
    this.male,
    this.age,
    this.heightCm,
    this.weightKg,
    this.bodyFat,
    this.steps = 3500,
    this.dailyKcal,
  });

  final bool? male;
  final int? age;
  final double? heightCm;
  final double? weightKg;

  /// Percent. Null means estimate it from BMI.
  final double? bodyFat;
  final int steps;

  /// Daily burn from another source (a watch, an app). Null means work it
  /// out from the details above.
  final double? dailyKcal;

  /// Enough to work out a daily burn. With body fat entered the burn comes
  /// from lean mass, so sex isn't needed (the Body screen greys it out).
  bool get complete =>
      (male != null || bodyFat != null) &&
      age != null &&
      heightCm != null &&
      weightKg != null;

  Profile copyWith({
    bool? male,
    int? Function()? age,
    double? Function()? heightCm,
    double? Function()? weightKg,
    double? Function()? bodyFat,
    int? steps,
    double? Function()? dailyKcal,
  }) => Profile(
    male: male ?? this.male,
    age: age != null ? age() : this.age,
    heightCm: heightCm != null ? heightCm() : this.heightCm,
    weightKg: weightKg != null ? weightKg() : this.weightKg,
    bodyFat: bodyFat != null ? bodyFat() : this.bodyFat,
    steps: steps ?? this.steps,
    dailyKcal: dailyKcal != null ? dailyKcal() : this.dailyKcal,
  );

  Map<String, String> toMap() => {
    if (male != null) 'sex': male! ? 'male' : 'female',
    if (age != null) 'age': '$age',
    if (heightCm != null) 'height_cm': '$heightCm',
    if (weightKg != null) 'weight_kg': '$weightKg',
    if (bodyFat != null) 'body_fat': '$bodyFat',
    'steps': '$steps',
    if (dailyKcal != null) 'daily_kcal': '$dailyKcal',
  };

  static const keys = [
    'sex',
    'age',
    'height_cm',
    'weight_kg',
    'body_fat',
    'steps',
    'daily_kcal',
  ];

  factory Profile.fromMap(Map<String, String> m) => Profile(
    male: switch (m['sex']) {
      'male' => true,
      'female' => false,
      _ => null,
    },
    age: int.tryParse(m['age'] ?? ''),
    heightCm: double.tryParse(m['height_cm'] ?? ''),
    weightKg: double.tryParse(m['weight_kg'] ?? ''),
    bodyFat: double.tryParse(m['body_fat'] ?? ''),
    steps: int.tryParse(m['steps'] ?? '') ?? 3500,
    dailyKcal: double.tryParse(m['daily_kcal'] ?? ''),
  );
}

/// A fast. [end] is null while it is running.
class Fast {
  const Fast({
    this.id,
    required this.start,
    this.end,
    this.goal,
    this.preset = 'open',
  });

  final int? id;
  final DateTime start;
  final DateTime? end;
  final Duration? goal;
  final String preset;

  Duration lengthAt(DateTime now) => (end ?? now).difference(start);

  /// Vegetables and water rather than a fast from food.
  bool get daniel => preset == 'daniel';

  Fast copyWith({DateTime? start, DateTime? end}) => Fast(
    id: id,
    start: start ?? this.start,
    end: end ?? this.end,
    goal: goal,
    preset: preset,
  );
}

/// A fast goal, some taken from fasts recorded in the KJV.
class Preset {
  const Preset(this.id, this.goal);

  final String id;
  final Duration? Function(DateTime start) goal;

  String name(L l) => switch (id) {
    'evening' => l.presetEveningName,
    'even' => l.presetEvenName,
    'three' => l.presetThreeName,
    'seven' => l.presetSevenName,
    'own' => l.presetOwnName,
    'daniel' => l.presetDanielName,
    _ => l.presetOpenName,
  };

  /// The Bible passage the goal is taken from, if any.
  String? ref(L l) => switch (id) {
    'evening' => l.presetEveningRef,
    'even' => l.presetEvenRef,
    'three' => l.presetThreeRef,
    'seven' => l.presetSevenRef,
    'daniel' => l.presetDanielRef,
    _ => null,
  };

  static Preset byId(String id) => presets.firstWhere(
    (p) => p.id == id,
    orElse: () => presets.firstWhere((p) => p.id == 'open'),
  );
}

/// Goals in the order they are offered: even to even first, then the rest
/// from shortest to longest when started at [at], and no goal last.
List<Preset> presetsInOrder(DateTime at) {
  final timed = [
    for (final p in presets)
      if (p.id != 'even' && p.goal(at) != null) p,
  ]..sort((a, b) => a.goal(at)!.compareTo(b.goal(at)!));
  return [
    Preset.byId('even'),
    ...timed,
    for (final p in presets)
      if (p.goal(at) == null) p,
  ];
}

/// The user's own goal, kept between fasts. Set from AppState.
Duration ownGoal = const Duration(hours: 36);

/// How long the Daniel fast lasts: "three full weeks", Daniel 10:2-3.
const danielDays = 21;

/// The next 6 pm at least 4 hours after [start].
Duration untilEvening(DateTime start) {
  var e = DateTime(start.year, start.month, start.day, 18);
  if (e.difference(start) < const Duration(hours: 4)) {
    e = DateTime(start.year, start.month, start.day + 1, 18);
  }
  return e.difference(start);
}

final presets = <Preset>[
  Preset('evening', untilEvening),
  Preset('even', (_) => const Duration(hours: 24)),
  Preset('three', (_) => const Duration(hours: 72)),
  Preset('seven', (_) => const Duration(days: 7)),
  Preset('own', (_) => ownGoal),
  Preset('open', (_) => null),
  Preset('daniel', (_) => const Duration(days: danielDays)),
];

/// Daily step presets: an id for [activityName], and steps.
const activityLevels = <(String, int)>[
  ('sedentary', 500),
  ('light', 3500),
  ('moderate', 6000),
  ('active', 10000),
];

String activityName(L l, String id) => switch (id) {
  'sedentary' => l.activitySedentary,
  'light' => l.activityLight,
  'moderate' => l.activityModerate,
  _ => l.activityActive,
};

/// Estimates for a body. All of it is approximate.
///
/// Energy: Katch-McArdle when body fat is entered, otherwise Mifflin-St Jeor,
/// plus 10% for daily living and net walking cost (0.5 kcal/kg/km). Katch-
/// McArdle works from lean mass alone, so with body fat entered, sex only
/// changes the stride length. A daily burn the user enters replaces all of it.
///
/// Fasting: glycogen (3.5 g per kg lean mass) supplies 60% of energy at the
/// start and runs down exponentially; protein supplies 10%; fat the rest.
/// Ketones rise once glycogen is mostly gone. Water: 3.5 g per g of glycogen
/// plus about 0.8% of body weight from early diuresis.
class Body {
  Body(this.p);

  final Profile p;

  double get weight => p.weightKg ?? 0;
  double get height => p.heightCm ?? 0;
  bool get male => p.male ?? true;

  double get bmi => weight / math.pow(height / 100, 2);

  /// Deurenberg estimate from BMI, age and sex.
  double get estimatedBodyFat =>
      (1.2 * bmi + 0.23 * (p.age ?? 40) - 10.8 * (male ? 1 : 0) - 5.4).clamp(
        5.0,
        60.0,
      );

  double get bodyFat => p.bodyFat ?? estimatedBodyFat;
  double get fatKg => weight * bodyFat / 100;
  double get leanKg => weight - fatKg;

  double get resting => p.bodyFat != null
      ? 370 + 21.6 * leanKg
      : 10 * weight + 6.25 * height - 5 * (p.age ?? 40) + (male ? 5 : -161);

  double get living => resting * 0.10;
  double get strideM => height * (male ? 0.415 : 0.413) / 100;
  double get walkingKm => p.steps * strideM / 1000;
  double get walking => walkingKm * weight * 0.5;

  /// Daily burn from the formulas, whatever the user entered.
  double get calculated => resting + living + walking;

  double get daily => p.dailyKcal ?? calculated;
  double get perHour => daily / 24;

  double get glycogenMax => 3.5 * leanKg;
  double get tau => (glycogenMax * 4 / (0.6 * perHour)).clamp(6.0, 36.0);

  /// Grams of stored glucose (glycogen) used after [h] hours.
  double glucose(double h) => glycogenMax * (1 - math.exp(-h / tau));

  /// Grams of fat burned after [h] hours.
  double fat(double h) => math.max(0, (0.9 * perHour * h - 4 * glucose(h)) / 9);

  /// Grams of fat per hour at [h] hours.
  double fatRate(double h) => math.max(
    0,
    (0.9 * perHour - 4 * glycogenMax / tau * math.exp(-h / tau)) / 9,
  );

  /// Fat per hour once glycogen is gone.
  double get fatRateSteady => 0.9 * perHour / 9;

  /// Fat burned in a day once glycogen is gone, as a share of body fat.
  double get fatSharePerDay => fatRateSteady * 24 / (fatKg * 1000) * 100;

  /// Percentage points of total body fat lost in a day once glycogen is
  /// gone, counting only the fat burned.
  double get tbfLossPerDay {
    final f = fatRateSteady * 24;
    return bodyFat - (fatKg * 1000 - f) / (weight * 1000 - f) * 100;
  }

  /// Blood ketones (beta-hydroxybutyrate), mmol/L.
  double ketones(double h) =>
      0.1 + 5 * (1 - math.exp(-math.max(0, h - 0.8 * tau) / 60));

  /// Total kcal burned after [h] hours. The same energy budget the fat and
  /// glucose figures split between them.
  double kcal(double h) => 0.9 * perHour * h;

  /// Body fat as a share of body weight after [h] hours, counting only the
  /// fat burned (water shifts come back when eating resumes).
  double tbf(double h) {
    final f = fat(h);
    return (fatKg * 1000 - f) / (weight * 1000 - f) * 100;
  }

  /// Fasting insulin, µIU/mL: high after the last meal, settling near 3
  /// within a few days.
  double insulin(double h) =>
      2.5 + 4.5 * math.exp(-h / 30) + 8 * math.exp(-h / 3);

  /// Grams of water lost.
  double water(double h) =>
      3.5 * glucose(h) + 8 * weight * (1 - math.exp(-h / 36));

  /// Grams of body weight lost: fat, glycogen and water.
  double weightLost(double h) => fat(h) + glucose(h) + water(h);

  /// Milligrams of sodium lost in urine. Fasting flushes sodium fast for
  /// the first two or three days (about 120 mmol a day on top of a 15 mmol
  /// floor), then the kidneys hold on to it.
  double sodium(double h) {
    final d = h / 24;
    return (15 * d + 120 * 2.5 * (1 - math.exp(-d / 2.5))) * 23;
  }
}

/// Estimates for a Daniel fast: vegetables and water only, about [intake]
/// kcal a day, followed properly. Worked out a day at a time. The daily burn
/// falls in step with weight, and by up to 8% more as the body adapts to
/// eating less. The shortfall comes out of fat and lean tissue by Forbes's
/// rule (the lean share of what is lost is 10.4 / (10.4 + fat kg)), at 9,440
/// kcal per kg of fat and 1,816 per kg of lean tissue. Water: about 0.6% of
/// body weight over the first few days, as glycogen settles lower.
class DanielBody {
  DanielBody(this.b);

  final Body b;

  /// What a day of vegetables gives, kcal.
  static const intake = 800.0;

  /// kcal in a gram of vegetables, a mix of leafy, root and pulse.
  static const kcalPerGram = 0.3;

  // Running totals at the start of each day.
  final _fat = <double>[0], _lean = <double>[0], _kcal = <double>[0];
  final _burn = <double>[];

  void _grow(int days) {
    while (_fat.length <= days + 1) {
      final d = _fat.length - 1;
      final fatKg = b.fatKg - _fat[d] / 1000;
      final w = b.weight - (_fat[d] + _lean[d]) / 1000;
      final burn =
          b.daily * (w / b.weight) * (1 - 0.08 * (1 - math.exp(-d / 14)));
      final short = math.max(0.0, burn - intake);
      final lean = 10.4 / (10.4 + fatKg);
      final kg = short / ((1 - lean) * 9440 + lean * 1816);
      _burn.add(burn);
      _fat.add(_fat[d] + (1 - lean) * kg * 1000);
      _lean.add(_lean[d] + lean * kg * 1000);
      _kcal.add(_kcal[d] + short);
    }
  }

  double _at(List<double> l, double h) {
    final d = math.max(0.0, h / 24);
    _grow(d.ceil());
    final i = d.floor();
    return l[i] + (l[i + 1] - l[i]) * (d - i);
  }

  /// Grams of fat lost after [h] hours.
  double fat(double h) => _at(_fat, h);

  /// Grams of lean tissue (muscle and organ) lost.
  double lean(double h) => _at(_lean, h);

  /// Grams of water lost.
  double water(double h) => 6 * b.weight * (1 - math.exp(-h / 72));

  /// Grams of body weight lost: fat, lean tissue and water.
  double weightLost(double h) => fat(h) + lean(h) + water(h);

  /// Grams of vegetables eaten, at [intake] a day.
  double vegetables(double h) => h / 24 * intake / kcalPerGram;

  /// Body weight in grams.
  double weight(double h) => b.weight * 1000 - weightLost(h);

  /// Body fat as a share of weight, leaving out the water.
  double tbf(double h) =>
      (b.fatKg * 1000 - fat(h)) / (b.weight * 1000 - fat(h) - lean(h)) * 100;

  /// kcal burned beyond what was eaten, in all.
  double shortfall(double h) => _at(_kcal, h);

  /// kcal burned a day, on the day [h] falls in.
  double burn(double h) {
    final d = math.max(0, (h / 24).floor());
    _grow(d);
    return _burn[d];
  }

  double bmi(double h) => weight(h) / 1000 / math.pow(b.height / 100, 2);
}

/// Hidden backgrounds, unlocked by fasting or by a code in Settings.
enum Egg {
  /// Tsom's hourglass in 3D, turning slowly: a fast held for 72 hours.
  hourglass,

  /// The burning flame from Hakase Studio's Purely: completing even to
  /// even, until evening and three days.
  purely,

  /// Cherry blossom, drawn in characters, falling over any theme: code
  /// only.
  sakura,
}

/// The goals that together unlock [Egg.purely].
const purelyGoals = {'even', 'evening', 'three'};

/// The egg [code] unlocks, if any. Case and spaces around it don't matter.
Egg? eggForCode(String code) => switch (code.trim().toLowerCase()) {
  'tsom' => Egg.hourglass,
  'purely' => Egg.purely,
  'sakura' => Egg.sakura,
  _ => null,
};

/// A fast counts towards the eggs only if it was started as it began, not
/// backdated: within two minutes of [now].
bool startedLive(DateTime at, DateTime now) =>
    now.difference(at).abs() <= const Duration(minutes: 2);
