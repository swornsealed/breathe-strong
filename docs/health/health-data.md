# Health data from Apple Health and Health Connect

The installed app can read the phone's health store, read only: Apple Health on iPhone, Health Connect on
Android. This covers any watch, ring or app that shares there (Apple Watch, Oura, Withings, Fitbit, Samsung,
Garmin). Nothing is written back.

## What is read, and where it shows

| Read | Where it shows |
|---|---|
| Sleep: asleep, deep, REM, core/light, awake, in bed | Sleep screen and Log ("From Apple Health" card), Progress "Time asleep", GP summary, CSV |
| Everything above, drawn | "Your watch data" screen (Sleep › Your watch data, Progress, or "See it as charts" on the night card): the night's stages as a timeline, blood oxygen against the 90% line, breathing and heart numbers, then two weeks of time asleep, lowest oxygen, resting heart rate and steps |
| Blood oxygen overnight | Log's blood oxygen box (average), Sleep and Log card (average, lowest, readings under 90%), Progress "Lowest oxygen", insights, GP summary, CSV |
| Breathing rate overnight | Log's breaths/min box, Sleep and Log card |
| Resting heart rate | Log's resting HR box |
| Heart rate and heart rate variability asleep | Sleep and Log card |
| Breathing disturbances (Apple Watch, iOS 18+) | Sleep and Log card, GP summary |
| Steps, active energy, exercise minutes (iPhone), workouts | Progress "Steps a day", GP summary, CSV (steps) |
| Weight | Kept with the day's activity (`S.act[date].kg`) |

## How it works

- **Phone app:** `phone-app/lib/health/health_sync.dart` reads the last 30 days with the `health` package. It does
  this when the program page loads, when the app comes back to the front (at most every 15 minutes), and when the
  user taps Connect or Update now.
- **Summaries:** `health_summary.dart` turns the readings into one summary per night (named by the evening it
  began, like the log) and one per day. Only these summaries leave the phone app; the raw readings don't.
  - When a watch and the phone both recorded a night, the source with more sleep is used, so time isn't counted
    twice.
  - Readings between 12:00 and 18:00 are naps and are left out.
  - A night under 2 hours isn't summarised.
  - Each night also carries its stage timeline (`hyp`): one letter per 5 minutes from the first sleep reading
    (D deep, R REM, L core, S asleep, A awake, - nothing), starting at `hypAt`, cut off after 16 hours. Builds before
    this send no timeline; the screen then shows the stage totals only.
- **Hand-over:** the summaries go to the program through `window.bsHealth.put()`. They're stored as `S.wear`
  (nights) and `S.act` (days), and kept for a year.
- **Typed numbers win:** a night's resting HR, breathing rate and blood oxygen are filled only where the box is
  empty or still holds the last synced value.
- **Nights are never created:** a synced night never counts as a logged one. A night's numbers are filled in
  when the night is logged or recorded.
- **Turning it on and off:** Sleep › Connect Apple Health (shown in the app until connected), or Me › Settings › Watch and data. "Stop using Apple Health"
  removes every synced number and leaves typed ones.

## Before release

### iPhone (App Store)

1. **App ID:** turn on the HealthKit capability for `com.breathestrong.app` (developer.apple.com ›
   Identifiers). The GitHub build signs automatically and may add it by itself. If the upload step fails with a
   profile or entitlement error, this is why.
2. **The build:** `ios/Runner/Runner.entitlements` carries the HealthKit entitlement. The iOS workflow embeds it
   before upload and stops if it's missing.
3. **App Privacy, in App Store Connect:**
   - Declare Health & Fitness data, linked to the user, used for App Functionality, not for tracking.
   - The reason to declare it: when the user signs in, `S` (including `S.wear`/`S.act`) is saved to their
     account.
4. **Privacy Policy:** a published policy is required for HealthKit apps, and it must cover:
   - what is read;
   - that it's stored with the user's Breathe Strong data, including their account when they sign in;
   - that it's never used for advertising or sold;
   - how to delete it.
5. **Review notes:** tell the reviewer where the feature is (Me › Settings › Watch and data › Connect Apple
   Health). Also say that the app shows the numbers and never diagnoses.

### Android (Google Play)

- Complete the Health Connect permissions declaration in Play Console. Justify each `READ_*` permission and
  `READ_HEALTH_DATA_HISTORY`, using the "Where it shows" column above.
- The manifest already has the permissions-rationale intent filter and activity-alias that Health Connect needs.
- Android 8 (API 26) is now the minimum.

## Not medical advice

Every card says watch readings are estimates, not a medical test. The low-oxygen insight only suggests
showing the GP, the same as the existing one for typed readings.
