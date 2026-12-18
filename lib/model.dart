import 'dart:math' as math;

/// The user's body details. Stored in metric; shown in either system.
class Profile {
  const Profile({
    this.male,
    this.age,
    this.heightCm,
    this.weightKg,
    this.bodyFat,
    this.steps = 3500,
  });

  final bool? male;
  final int? age;
  final double? heightCm;
  final double? weightKg;

  /// Percent. Null means estimate it from BMI.
  final double? bodyFat;
  final int steps;

  bool get complete =>
      male != null && age != null && heightCm != null && weightKg != null;

  Profile copyWith({
    bool? male,
    int? Function()? age,
    double? Function()? heightCm,
    double? Function()? weightKg,
    double? Function()? bodyFat,
    int? steps,
  }) => Profile(
    male: male ?? this.male,
    age: age != null ? age() : this.age,
    heightCm: heightCm != null ? heightCm() : this.heightCm,
    weightKg: weightKg != null ? weightKg() : this.weightKg,
    bodyFat: bodyFat != null ? bodyFat() : this.bodyFat,
    steps: steps ?? this.steps,
  );

  Map<String, String> toMap() => {
    if (male != null) 'sex': male! ? 'male' : 'female',
    if (age != null) 'age': '$age',
    if (heightCm != null) 'height_cm': '$heightCm',
    if (weightKg != null) 'weight_kg': '$weightKg',
    if (bodyFat != null) 'body_fat': '$bodyFat',
    'steps': '$steps',
  };

  static const keys = [
    'sex',
    'age',
    'height_cm',
    'weight_kg',
    'body_fat',
    'steps',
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
  const Preset(this.id, this.name, this.ref, this.goal);

  final String id;
  final String name;
  final String? ref;
  final Duration? Function(DateTime start) goal;

  static Preset byId(String id) =>
      presets.firstWhere((p) => p.id == id, orElse: () => presets.last);
}

/// The next 6 pm at least 4 hours after [start].
Duration untilEvening(DateTime start) {
  var e = DateTime(start.year, start.month, start.day, 18);
  if (e.difference(start) < const Duration(hours: 4)) {
    e = DateTime(start.year, start.month, start.day + 1, 18);
  }
  return e.difference(start);
}

final presets = <Preset>[
  Preset('evening', 'Until evening', 'Judges 20:26', untilEvening),
  Preset(
    'even',
    'Even to even',
    'Leviticus 23:32',
    (_) => const Duration(hours: 24),
  ),
  Preset(
    'three',
    'Three days',
    'Esther 4:16',
    (_) => const Duration(hours: 72),
  ),
  Preset(
    'seven',
    'Seven days',
    '1 Samuel 31:13',
    (_) => const Duration(days: 7),
  ),
  Preset('open', 'No goal', null, (_) => null),
];

/// Daily step presets.
const activityLevels = <(String, int)>[
  ('Sedentary', 500),
  ('Light', 3500),
  ('Moderate', 6000),
  ('Active', 10000),
];

/// Estimates for a body. All of it is approximate.
///
/// Energy: Katch-McArdle when body fat is entered, otherwise Mifflin-St Jeor,
/// plus 10% for daily living and net walking cost (0.5 kcal/kg/km).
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
  double get daily => resting + living + walking;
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
