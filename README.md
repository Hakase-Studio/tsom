# Tsom

<p>
  <img src="https://raw.githubusercontent.com/Hakase-Studio/tsom/main/docs/screens/fast.gif" width="32%" alt="Fast screen, 30 hours into a three-day fast">
  <img src="https://raw.githubusercontent.com/Hakase-Studio/tsom/main/docs/screens/log.gif" width="32%" alt="Log screen with the month's fasts">
  <img src="https://raw.githubusercontent.com/Hakase-Studio/tsom/main/docs/screens/body.gif" width="32%" alt="Body screen with calorie and fat burn estimates">
</p>

Tsom (צוֹם) is Hebrew for a fast. It's a fasting timer for Android with biblical fast goals, a log and body estimates. No internet, no accounts, no tracking.

Download the APK from [Releases](https://github.com/Hakase-Studio/tsom/releases).

## Stages

| Stage | From |
| --- | --- |
| Fed | 0 h |
| Glucose mode | 4 h |
| Fat burning | 12 h |
| Ketosis | 18 h |
| Autophagy | 24 h |
| Growth hormone | 48 h |
| Immune renewal | 72 h |
| Fat adapted | 120 h |

These are typical times. Everyone is different.

## How the estimates work

All of it is in [`lib/model.dart`](lib/model.dart).

- **Resting burn:** Katch-McArdle if you enter body fat, Mifflin-St Jeor if not. Blank body fat is estimated from BMI (Deurenberg).
- **Daily burn:** resting, plus 10% for daily living, plus walking at 0.5 kcal per kg per km.
- **Glucose:** 3.5 g of glycogen per kg of lean mass. It covers 60% of energy at the start and runs down from there.
- **Fat:** whatever glycogen and protein (10%) don't cover, at 9 kcal per gram.
- **Ketones:** rise from 0.1 towards 5 mmol/L once glycogen runs low.
- **Water:** 3.5 g per gram of glycogen, plus about 0.8% of body weight early on.
- **Daniel fast:** about 800 kcal of vegetables a day. The shortfall comes out of fat and lean tissue by Forbes's rule, and the burn drops up to 8% as the body adapts.

These are estimates, not medical advice. Fast beyond 72 hours only with a doctor.

## Permissions

Notifications, run at startup (to re-set them after a reboot) and vibrate. No internet: the hakase.studio link opens in your browser. Notifications can arrive up to an hour late because Android batches them to save battery.

## Data

Everything stays on the phone. Export writes one CSV:

```
type,start,end,hours,goal_hours,preset,key,value
fast,2026-12-17T20:15:00.000Z,2026-12-18T14:30:00.000Z,18.25,16.00,own,,
setting,,,,,,weight_kg,82.5
```

Times are UTC. Import skips fasts you already have and replaces settings.

## Build

Needs Flutter 3.50+ and the Android SDK. Runs on Android 8.0 and up.

```bash
flutter test
flutter build apk --release --split-per-abi
```

The APK is unsigned unless `android/key.properties` exists, with `storeFile`, `storePassword`, `keyAlias` and `keyPassword`.

## Translating

Tsom shows the phone's language when it has a translation, and English otherwise. Translations are welcome.

1. Copy `lib/l10n/app_en.arb` to `lib/l10n/app_<code>.arb`, using the language code: `app_de.arb`, `app_ja.arb`, `app_zh.arb`. For a regional variant, add the region: `app_pt_BR.arb`.
2. Change `"@@locale"` to the same code, and translate each value. Leave the keys, the `@` entries and anything in `{curly braces}` as they are. Each `@` entry says where the text appears.
3. Optionally, translate the store listing: copy `fastlane/metadata/android/en-US` to a folder named for the language, like `de-DE`, and translate the text files.
4. Open a pull request. It gets the `translation` label by itself.

Not sure where to start? [Open a translation issue](https://github.com/Hakase-Studio/tsom/issues/new?template=translation.yml) first. Please don't submit machine translations without checking them: the stage texts include health advice.

## Licence

GPL-3.0-only. See [LICENSE](LICENSE). Copyright 2026 Hakase Studio.
