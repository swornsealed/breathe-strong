# Breathe Strong (phone app)

The installed Breathe Strong app for iPhone and Android (Flutter). It has two parts:

- **The program:** the Breathe Strong web app (`swornsealed/breathe-strong`), shown inside the app from
  `https://swornsealed.github.io/breathe-strong/`. It needs an internet connection to open.
- **The sleep recorder:** a native overnight snore recorder, opened from the program's Sleep tab.
  A web page cannot record with the screen off, which is why this part is native.

A finished night's score goes into the program's nightly log by itself, through
`window.bsRecorder.score(date, score, {auto: true})`: when the night ends, and again whenever the program page
loads or the app comes back to the front, until it has been taken. A recording under two hours is treated as a
test and is only added with the button on its results. An automatic score never replaces one the user entered
from another source.

The app has no bar of its own. Inside the app the program's bottom bar gains a **Sleep** tab, which opens the
native Sleep screen: Record tonight, then a calendar of nights leading to each night's timeline and clips. With
seven tabs the bar shortens two names (Progress to Stats, Missions to Goals). If the program cannot load, the
error screen offers the Sleep screen directly, so recording works offline.

Health data: with the user's permission the app reads Apple Health (iPhone) or Health Connect (Android). This
is read only. It covers sleep, overnight oxygen, breathing and heart rate, steps, workouts and weight. The app
hands one summary per night and per day to the program through `window.bsHealth.put()`. See
`lib/health/` and `docs/health/health-data.md` (what is read, where it shows, and the App Store and Play steps).

Bundle ID / application ID: `com.breathestrong.app`. Data logged in the installed app is kept apart from data
logged in a browser; move it across with the program's backup and restore.

Sign-in: Google and Apple refuse to show their sign-in pages inside a web view, so on iPhone the app signs in
natively and hands the ID token to the program (`window.bsAuth.google` / `window.bsAuth.apple`), which signs in
to the same Firebase project the website uses. Sign in with Apple is there because the App Store requires it of
any app that offers Google sign-in. It needs three things set up once:

1. **Apple:** developer.apple.com > Identifiers > `com.breathestrong.app` > tick **Sign in with Apple**. The
   GitHub build signs automatically and may add it by itself; a profile or entitlement error at the upload step
   means it hasn't.
2. **Firebase:** Authentication > Sign-in method > add **Apple** and enable it. The Services ID, team, key and
   private key fields are for sign-in on a website and can stay empty.
3. **Firebase:** Project settings > Your apps > add an **Apple app** with bundle ID `com.breathestrong.app` (no
   config file or SDK is needed). Firebase accepts Apple's ID token only when the token's audience, the bundle
   ID, is an app registered in the project. Without this, sign-in ends with `auth/invalid-credential`.

A person who signs in with Apple gets a different account from the one they'd get with Google, even with the
same email address, unless "one account per email address" linking is set up in Firebase. Android has neither
native sign-in yet; "keep on this phone" works everywhere.

The native screens use the program's own look, defined in `lib/bs_theme.dart` from the program's stylesheet:
iron background, steel cards, plate-orange for the one main action on a screen, air green for sleep data, in
Barlow and Barlow Condensed (bundled in `assets/fonts`, SIL Open Font License).

The rest of this document describes the sleep recorder.

Tap **Start night**, lay the phone face down and plugged in. It listens all
night with the screen off, writes one CSV line per second, flags possible
snores with the v1 rules, keeps short 10-second clips, and shows a score
in the morning. The full night of audio is never stored: sound passes through
a rolling 10-second buffer in memory and is discarded.

## What happens after Start night

| Time | What the app does |
| --- | --- |
| 0-15 s | Settle time so putting the phone down is not measured |
| 15-25 s | Noise-floor check: 10 s of room sound, median level becomes the floor |
| Rest of night | One CSV line per second, snore detection, clips |

## v1 detection rules

A sound is a candidate when it is **at least 8 dB above the noise floor** for
**0.3 to 3 s**. Candidates become flagged snores when there are **3 or more in
a row, each starting 2 to 10 s after the previous one**. All of these numbers
live in `AnalyzerConfig` at the top of `lib/analysis/night_analyzer.dart`.

Clips: each run of snoring (three or more snores in rhythm, until the rhythm
breaks) gets one 10 s clip (16 kHz mono WAV), replaced within the run only by
a snore at least 3 dB louder. When the run ends its clip either earns a place
or is deleted: at most 20 are kept per night, half for the loudest runs and
half for the longest. `clips.json` lists what each kept clip is (time, loudest
level, run length, snores) and marks the worst: the three loudest and the
three longest.

Calendar: the Sleep screen shows a month of nights, each day with its score
and shaded by how heavy the snoring was. Tapping a day opens it.

A night: one screen, read top to bottom. The score with up to three plain
sentences; one bar of quiet, light, loud and very loud time; one line through
the night with a flag for each kept clip (red for the worst); the worst clips
to listen to, each with "Not snoring?"; possible pauses in snoring, only when
found; and "More detail" for the facts, the hour-by-hour table and export.

Sleep screen: Record tonight, your trend across nights, the calendar, and
your usual night by hour.

Score (version 2): every recorded minute is quiet, light (a snore under 15 dB
above the room), loud (15 to 25) or very loud (25 or more). The score is
100 x (light + 2 x loud + 3 x very loud minutes) / (3 x recorded minutes): 0
for a silent night, 100 for very loud snoring all night. Under 5 quiet, under
15 light, under 30 moderate, otherwise heavy. A night's summary is rescored
from its per-second data when it finishes, and older nights once on first
sight. See `docs/sleep/sleep-analysis.md` for the night screen, the trend,
the usual night and the possible-pause rule.

## Files per night

`night_YYYY-MM-DD_HHMMSS/`

- `night.csv`
- `summary.json` (score, time at each loudness, hours, noise floor, the rules used)
- `clip_rNNN_HHMMSS.wav` and `clips.json` (what each kept clip is)
- `feedback.json` (clips marked as not snoring), once any are marked

CSV columns:

| Column | Meaning |
| --- | --- |
| `timestamp` | Local time of the second |
| `elapsed_s` | Seconds since Start night |
| `status` | `settle`, `calibrating`, `ok`, `silenced` (mic muted by a call), `gap` (no audio delivered) |
| `db_fs` | Level of the second, dB relative to full scale |
| `db_rel_floor` | Level in dB above the noise floor |
| `peak_db_rel_floor` | Loudest 50 ms in the second, dB above the floor |
| `lf_db_rel_floor` | Energy below 500 Hz, dB above its own floor |
| `lf_ratio` | Share of the second's energy below 500 Hz (0-1) |
| `candidate_events` | Sounds meeting the loudness and length rule that began this second |
| `snores` | Of those, how many were part of a run of 3 or more |

Lines are written 30 s behind real time, because a snore is only confirmed
when the third sound of its run arrives.

## Calls and other interruptions

- **Android:** the system mutes the microphone during a call. Those seconds
  are logged as `silenced` and recording continues by itself afterwards.
- **iPhone:** a call stops the audio session. The app resumes when the call
  ends; the missing time is logged as `gap`.
- A watchdog checks every 5 s and reopens the microphone if it stalls.
- Do Not Disturb or airplane mode avoids all of this.

## Install on Android

1. Get `app-release.apk` onto the phone (download it on the phone, or copy it
   over USB).
2. Tap the file. Android asks to allow installs from that app (Files or
   Chrome): allow it, then tap Install. Play Protect may ask to scan the app
   first because it is not from the Play Store.
3. Open the app, tap **Start night** once and allow the microphone and
   notification prompts.
4. On the home screen tap **Allow unrestricted battery use** if that card is
   shown. On Samsung, Xiaomi, OnePlus, Oppo and Huawei phones also set the
   app's battery setting to Unrestricted / No restrictions in system
   settings; those phones stop background apps aggressively.

To build the APK yourself: install Flutter, then
`flutter build apk --release` in this folder. The file appears in
`build/app/outputs/flutter-apk/`. The `Build Breathe Strong for Android`
GitHub Actions workflow does the same and attaches the APK to the run.

Each build machine signs with its own debug key. If Android refuses to
install an update ("App not installed"), export your nights, uninstall the
old copy and install the new one.

## Install on iPhone

This needs a Mac with Xcode; Apple does not allow installing an app file
directly.

1. Install Xcode, Flutter and CocoaPods (`sudo gem install cocoapods`).
2. In this folder run `flutter pub get`, then `open ios/Runner.xcworkspace`.
3. In Xcode: Runner target, Signing & Capabilities, tick *Automatically
   manage signing*, pick your Apple ID as the team, and change the bundle
   identifier to something unique.
4. Connect the iPhone by cable, turn on Developer Mode
   (Settings, Privacy & Security, Developer Mode), then run
   `flutter run --release`.
5. First launch: Settings, General, VPN & Device Management, trust your
   developer certificate.

With a free Apple ID the app stops opening after 7 days and has to be
installed again; a paid developer account lasts a year.

## Getting the data onto a PC

On the results screen:

- **Save ZIP to phone storage** lets you pick a folder such as Downloads.
  Connect the phone by USB (choose File transfer on Android) and copy the
  ZIP across.
- **Share ZIP** sends it through Drive, email, Quick Share, AirDrop and so on.
- iPhone only: the night folders are also visible in the Files app under
  *On My iPhone, Breathe Strong*, and in Finder / iTunes file
  sharing when the phone is plugged in.

## Development

```
flutter test       # detection rules against synthetic audio
flutter analyze
```

- `lib/analysis/night_analyzer.dart` - levels, noise floor, detection, clips (no platform code)
- `lib/recorder/night_recorder.dart` - microphone stream, background service, watchdog, files
- `lib/storage/night_store.dart` - night folders, WAV, ZIP
- `lib/main.dart` - the three screens

## Reminders (iPhone)

Two daily reminders, set on the phone itself. Nothing goes through a server, and no account or push service is involved.

- **Core**: at the time he picks (07:30 to start with). Today's is dropped once the breathing session and the airway routine are both done.
- **Record tonight**: at his bedtime (21:30 to start with). Tonight's is dropped while a recording is running.
- After three days without the app being opened the core reminder asks him back, and after seven days the reminders stop until he opens the app again.
- The words never mention snoring, because they show on a locked screen.

How it fits together:

- The program keeps the choice and the two times (`profile.rem`) and offers reminders once, after the first finished session. Settings > Reminders changes them.
- The app adds a `BSNativeReminders` channel, which is how the program knows this build can set reminders. `ask` asks the iPhone for permission; `sync` sets them again.
- Each time the app is opened or left it reads `window.bsReminders.state()` and hands the iPhone the week ahead (`lib/reminders.dart`, and `Reminders` in `ios/Runner/AppDelegate.swift`). Only notifications whose id starts `bs-` are touched.
- Android has no reminders yet: the channel is not added there, so the program offers nothing.
