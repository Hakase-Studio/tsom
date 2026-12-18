import 'package:flutter/painting.dart';
import 'package:fasting/csv.dart';
import 'package:fasting/format.dart';
import 'package:fasting/model.dart';
import 'package:fasting/stages.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const man = Profile(
    male: true,
    age: 35,
    heightCm: 180,
    weightKg: 80,
    bodyFat: 20,
    steps: 6000,
  );

  test('stages', () {
    expect(stageAt(0), 0);
    expect(stages[stageAt(13)].name, 'Fat burning');
    expect(stages[stageAt(72)].name, 'Immune renewal');
    expect(stages[stageAt(130)].name, 'Fat adapted');
    expect(clockHours(const Duration(hours: 48, minutes: 29, seconds: 35)), (
      '48:29:35',
      '.000',
    ));
    expect(clockHours(const Duration(hours: 168)).$1, '168:00:00');
    expect(clockHours(const Duration(minutes: 5)).$1, '00:05:00');
    expect(clockFull(const Duration(hours: 3)), '03:00:00.000');
    final per = hoursPerStage(30);
    expect(per.reduce((a, b) => a + b), closeTo(30, 1e-9));
    expect(per[4], 6); // Autophagy from 24h
  });

  test('bar colours blend at boundaries', () {
    int hex(Color c) => c.toARGB32();
    // Middle of a stage: its own colour.
    expect(hex(trackColor(8)), hex(stages[1].color));
    // Glucose mode (8h) meets Fat burning (6h) at 12h: the blend runs a
    // quarter of the shorter stage, 1.5h, either side.
    expect(hex(trackColor(10.5)), hex(stages[1].color));
    expect(hex(trackColor(13.5)), hex(stages[2].color));
    // Pink into teal stays bright: the midpoint is lighter than a plain
    // RGB mix, which turns grey.
    final mid = trackColor(24);
    final rgb = Color.lerp(stages[3].color, stages[4].color, 0.5)!;
    expect(mid.computeLuminance(), greaterThan(rgb.computeLuminance()));
    // Dots take the stage's own colour right up to its boundary.
    expect(hex(stageColorAt(23.9)), hex(stages[3].color));
    expect(hex(stageColorAt(24)), hex(stages[4].color));
    // Dithering: solid at a stage's middle, half and half at a boundary,
    // and only ever the two stage colours, never a shade between.
    Set<int> cells(double h) => {
      for (var x = 0; x < 4; x++)
        for (var y = 0; y < 4; y++) hex(ditherColor(h, x, y)),
    };
    expect(cells(8), {hex(stages[1].color)});
    expect(cells(12), {hex(stages[1].color), hex(stages[2].color)});
    final half = [
      for (var x = 0; x < 4; x++)
        for (var y = 0; y < 4; y++) ditherColor(12, x, y),
    ].where((c) => hex(c) == hex(stages[2].color)).length;
    expect(half, 8);
    // Gradient stops rise from 0 to 1, one colour per stop.
    final (colors, stops) = trackGradient();
    expect(colors.length, stops.length);
    expect(stops.first, 0);
    expect(stops.last, 1);
  });

  test('bar ends with the goal stage when later stages are hidden', () {
    expect(barEnd(10, 72, beyond: false), 72);
    expect(barEnd(80, 72, beyond: false), 120);
    expect(barEnd(10, 16, beyond: false), 18);
    expect(barEnd(10, null, beyond: false), trackHours);
    expect(barEnd(10, 72, beyond: true), trackHours);
  });

  test('body fat stands in for sex', () {
    const noSex = Profile(age: 35, heightCm: 180, weightKg: 80);
    expect(noSex.complete, isFalse);
    expect(noSex.copyWith(bodyFat: () => 20).complete, isTrue);
    expect(noSex.copyWith(male: false).complete, isTrue);
  });

  test('energy is plausible', () {
    final b = Body(man);
    expect(b.resting, closeTo(370 + 21.6 * 64, 1e-6));
    expect(b.daily, inInclusiveRange(2000, 2600));
    expect(b.walkingKm, closeTo(6000 * 0.747 / 1000, 0.01));
  });

  test('fasting curves rise and stay sane', () {
    final b = Body(man);
    for (final f in [b.glucose, b.fat, b.water, b.ketones]) {
      var prev = -1.0;
      for (var h = 0.0; h <= 168; h += 0.5) {
        final v = f(h);
        expect(v, greaterThanOrEqualTo(prev));
        prev = v;
      }
    }
    expect(b.glucose(72), lessThanOrEqualTo(b.glycogenMax));
    expect(b.ketones(16), lessThan(0.6));
    expect(b.ketones(72), inInclusiveRange(2, 4));
    expect(b.fatRateSteady * 24, inInclusiveRange(180, 260));
    expect(b.water(72), inInclusiveRange(800, 2000));
  });

  test('second chart views move the right way', () {
    final b = Body(man);
    expect(b.kcal(0), 0);
    expect(b.kcal(24), closeTo(0.9 * b.daily, 1e-6));
    // Fat + glucose energy adds up to the kcal total once fat is burning.
    expect(b.fat(24) * 9 + b.glucose(24) * 4, closeTo(b.kcal(24), 1));
    expect(b.tbf(0), closeTo(b.bodyFat, 1e-9));
    expect(b.tbf(24), lessThan(b.tbf(12)));
    expect(b.tbf(72), greaterThan(b.bodyFat - 2));
    expect(b.insulin(0), greaterThan(b.insulin(24)));
    expect(b.insulin(24), greaterThan(b.insulin(72)));
    expect(b.insulin(168), inInclusiveRange(2.5, 3.5));
    expect(
      b.weightLost(24),
      closeTo(b.fat(24) + b.glucose(24) + b.water(24), 1e-9),
    );
    expect(b.sodium(0), 0);
    expect(b.sodium(24), inInclusiveRange(2000, 3500));
    expect(b.sodium(168), inInclusiveRange(7000, 11000));
    // Most of it goes in the first three days.
    expect(
      b.sodium(72) - b.sodium(48),
      greaterThan(b.sodium(168) - b.sodium(144)),
    );
  });

  test('own daily burn replaces the formulas', () {
    final own = Body(man.copyWith(dailyKcal: () => 1800));
    expect(own.daily, 1800);
    expect(own.calculated, closeTo(Body(man).daily, 1e-9));
    expect(own.perHour, 75);
    expect(own.fatRateSteady, lessThan(Body(man).fatRateSteady));
    final back = Profile.fromMap(man.copyWith(dailyKcal: () => 1800).toMap());
    expect(back.dailyKcal, 1800);
    expect(Profile.fromMap(man.toMap()).dailyKcal, isNull);
  });

  test('TBF loss per day', () {
    final b = Body(man);
    // A day of steady fat burn takes a fraction of a point off body fat.
    expect(b.tbfLossPerDay, inInclusiveRange(0.05, 0.3));
    expect(b.fatSharePerDay, closeTo(b.fatRateSteady * 24 / 160, 1e-9));
  });

  test('sex changes resting burn only without body fat', () {
    Body with_(bool male, double? fat) => Body(
      Profile(
        male: male,
        age: 35,
        heightCm: 180,
        weightKg: 80,
        bodyFat: fat,
        steps: 6000,
      ),
    );
    // Mifflin-St Jeor: 166 kcal apart before daily living and walking.
    expect(with_(true, null).resting - with_(false, null).resting, 166);
    // Katch-McArdle: lean mass already carries the difference.
    expect(with_(true, 20).resting, with_(false, 20).resting);
  });

  test('Daniel fast estimates', () {
    final d = DanielBody(Body(man));
    const end = danielDays * 24.0;
    // Some kilograms over three weeks, mostly fat, never more than the
    // shortfall could pay for.
    expect(d.fat(end), inInclusiveRange(1500, 4500));
    expect(d.lean(end), lessThan(d.fat(end)));
    expect(
      d.weightLost(end),
      closeTo(d.fat(end) + d.lean(end) + d.water(end), 1e-6),
    );
    expect(d.fat(end) * 9.44, lessThanOrEqualTo(d.shortfall(end)));
    // Everything moves one way, and the burn eases off as weight falls.
    for (var h = 24.0; h <= end; h += 24) {
      expect(d.fat(h), greaterThan(d.fat(h - 24)));
      expect(d.tbf(h), lessThan(d.tbf(h - 24)));
      expect(d.burn(h), lessThanOrEqualTo(d.burn(h - 24)));
    }
    expect(d.fat(0), 0);
    // Past the goal it keeps going.
    expect(d.fat(end * 2), greaterThan(d.fat(end)));
  });

  test('goal presets', () {
    expect(Preset.byId('daniel').goal(DateTime(2026))!.inDays, 21);
    expect(Preset.byId('nonsense').id, 'open');
    ownGoal = const Duration(hours: 40);
    expect(Preset.byId('own').goal(DateTime(2026)), const Duration(hours: 40));
    expect(Fast(start: DateTime(2026), preset: 'daniel').daniel, isTrue);
  });

  test('goals run even to even, then shortest to longest', () {
    ownGoal = const Duration(days: 5);
    final noon = DateTime(2026, 12, 18, 12);
    expect(
      [for (final p in presetsInOrder(noon)) p.id],
      ['even', 'evening', 'three', 'own', 'seven', 'daniel', 'open'],
    );
    // Late at night, until evening is longer than a day.
    ownGoal = const Duration(hours: 12);
    expect(
      [for (final p in presetsInOrder(DateTime(2026, 12, 18, 23))) p.id],
      ['even', 'own', 'evening', 'three', 'seven', 'daniel', 'open'],
    );
  });

  test('estimated body fat without entry', () {
    final b = Body(
      const Profile(male: false, age: 40, heightCm: 165, weightKg: 65),
    );
    expect(b.bodyFat, inInclusiveRange(25, 40));
  });

  test('until evening goal', () {
    expect(untilEvening(DateTime(2026, 12, 18, 8)), const Duration(hours: 10));
    expect(untilEvening(DateTime(2026, 12, 18, 15)), const Duration(hours: 27));
  });

  test('csv round trip', () {
    final fasts = [
      Fast(
        start: DateTime(2026, 12, 1, 20),
        end: DateTime(2026, 12, 2, 14, 30),
        goal: const Duration(hours: 16),
        preset: 'even',
      ),
      Fast(start: DateTime(2026, 12, 18, 7), preset: 'open'),
    ];
    final csv = toCsv(fasts, {...man.toMap(), 'note': 'a, "b"'});
    final back = parseCsv(csv);
    expect(back.skipped, 0);
    expect(back.fasts.length, 2);
    expect(back.fasts[0].start, fasts[0].start);
    expect(back.fasts[0].end, fasts[0].end);
    expect(back.fasts[0].goal, const Duration(hours: 16));
    expect(back.fasts[1].end, isNull);
    expect(back.settings['weight_kg'], '80.0');
    expect(back.settings['note'], 'a, "b"');
    expect(Profile.fromMap(back.settings).bodyFat, 20);
  });

  test('csv rejects junk', () {
    expect(() => parseCsv('a,b\n1,2'), throwsFormatException);
    final r = parseCsv(
      '$csvHeader\r\nfast,nope,,,,,,\r\nfast,2026-12-01T00:00:00Z,,,,,,\r\n',
    );
    expect(r.fasts.length, 1);
    expect(r.skipped, 1);
  });

  test('format', () {
    expect(
      clockSeconds(const Duration(hours: 30, seconds: 5, milliseconds: 900)),
      '1d 06:00:05',
    );
    expect(
      clockFull(
        const Duration(hours: 52, minutes: 4, seconds: 12, milliseconds: 7),
      ),
      '2d 04:04:12.007',
    );
    expect(short(const Duration(hours: 18, minutes: 42)), '18h 42m');
    expect(short(const Duration(hours: 76)), '3d 4h');
    expect(exact(const Duration(hours: 63, minutes: 41)), '2d 15h 41m');
    expect(exact(const Duration(hours: 18, minutes: 42)), '18h 42m');
    expect(exact(const Duration(minutes: 42)), '42m');
    expect(thousands(2412.4), '2,412');
    expect(mass(1500, false), '1.50 kg');
    expect(mass(453.59237, true), '1.00 lb');
  });

  test('codes unlock their eggs, whatever the case', () {
    expect(eggForCode('tsom'), Egg.hourglass);
    expect(eggForCode(' TSOM '), Egg.hourglass);
    expect(eggForCode('Purely'), Egg.purely);
    expect(eggForCode('SaKuRa'), Egg.sakura);
    expect(eggForCode('sakuraascii'), isNull);
    expect(eggForCode('daniel'), isNull);
    expect(eggForCode(''), isNull);
  });

  test('only a fast started as it began counts for the eggs', () {
    final now = DateTime(2026, 12, 18, 12);
    expect(startedLive(now, now), isTrue);
    expect(startedLive(now.subtract(const Duration(seconds: 90)), now), isTrue);
    expect(startedLive(now.subtract(const Duration(hours: 3)), now), isFalse);
    expect(purelyGoals, {'even', 'evening', 'three'});
  });
}
