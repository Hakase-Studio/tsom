# Tsom

Tsom (צוֹם) is Hebrew for a fast. A fasting timer for Android with biblical fast goals, a fasting log and body estimates. Written in Dart with Flutter. No internet permission, no accounts, no tracking.

The name is a placeholder.

## Screens

- **Fast.** Elapsed time to the millisecond (days, then the time within the day), a bar with every stage that fills as the fast goes on, the current stage with what happens in it, and four estimate charts, each with a second view one tap away: glucose used or total kcal, ketones or insulin, fat burned or body fat %, weight lost or sodium lost. Tap or drag along a graph to read any hour. Tap any stage on the bar to read about it. A notification and a short vibration mark each new stage and the goal. Goals: until evening (Judges 20:26), even to even (Leviticus 23:32), three days (Esther 4:16), seven days (1 Samuel 31:13, which asks you to confirm you understand the risk first), or none. Past 72 hours the app turns dark and pulses red with a warning behind every screen.
- **Log.** A month calendar marked with the deepest stage reached each day, monthly totals, total hours in each stage, every fast with its time in each stage (start and end can be edited), and CSV import and export.
- **Body.** Sex, age, height, weight, body fat and daily steps (with Sedentary, Light, Moderate and Active presets) give a daily calorie burn and the fat burned per hour while fasting. Metric or imperial. Theme: Dark (default), Light or Dynamic (coloured by stage). Stage colours: Standard or Colour-blind (Okabe-Ito palette). Option to hide stages beyond the goal on the bar. Disclaimer and about pages.

On tablets the timer runs across the top and Log and Body sit side by side below it.

## Permissions

- **Notifications** and **run at startup**: stage and goal notifications, re-set after a restart. They use inexact alarms, so Android can batch them with other wake-ups to save battery. A notification may arrive up to an hour late.
- **Vibrate**: added by the notifications library.
- No internet permission. The link to hakase.studio opens in your browser.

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

Onsets vary from person to person. These are typical values.

## How the estimates work

All in [`lib/model.dart`](lib/model.dart).

- **Resting burn:** Katch-McArdle when body fat is entered, otherwise Mifflin-St Jeor. Body fat left blank is estimated from BMI (Deurenberg).
- **Daily burn:** resting + 10% for daily living + walking. Walking uses stride = height × 0.415 (men) or 0.413 (women) and a net cost of 0.5 kcal per kg per km.
- **Glucose:** glycogen of 3.5 g per kg lean mass, supplying 60% of energy at the start of a fast and running down exponentially.
- **Fat:** what is left after glycogen and 10% from protein, at 9 kcal per gram.
- **Ketones:** blood beta-hydroxybutyrate rising from 0.1 mmol/L once glycogen is mostly used, towards about 5 mmol/L.
- **Water:** 3.5 g bound to each gram of glycogen plus about 0.8% of body weight from early diuresis.

These are estimates for interest, not medical advice. Fasting beyond 72 hours should be supervised by a doctor.

## Data

Everything is stored on the phone in one SQLite file. Export writes a single CSV:

```
type,start,end,hours,goal_hours,preset,key,value
fast,2026-12-17T20:15:00.000Z,2026-12-18T14:30:00.000Z,18.25,16.00,16h,,
setting,,,,,,weight_kg,82.5
```

Times are UTC. Import merges: fasts with a start time already in the log are skipped, settings are replaced.

## Build

Needs Flutter 3.50 or later and the Android SDK.

```bash
flutter test
flutter build apk --release --split-per-abi
```

The release APK is unsigned unless `android/key.properties` exists (`storeFile`, `storePassword`, `keyAlias`, `keyPassword`). Minimum Android version is 8.0 (API 26).

Dependencies: `sqflite` (uses Android's built-in SQLite) and `file_picker` (for CSV files). The icon is a vector drawable; the app ships no images.

## Licence

GPL-3.0-only. See [LICENSE](LICENSE).

Copyright 2026 Hakase Studio.
