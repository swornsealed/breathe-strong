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

Bundle ID / application ID: `com.breathestrong.app`. Data logged in the installed app is kept apart from data
logged in a browser; move it across with the program's backup and restore. Google sign-in may be blocked inside
the app's web view; "keep on this phone" works.

The native screens use the program's own look, defined in `lib/bs_theme.dart` from the program's stylesheet:
iron background, steel cards, plate-orange for the one main action on a screen, amber for snore scores, in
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

Night in detail: a timeline of the night. The lines show snores a minute and
loudness, averaged over about ten minutes so they follow the shape of the
night, and can be stretched to scroll sideways. A flag marks each kept clip
(red for the worst); tapping one plays it. An hour-by-hour table sits below.

Score: the percent of recorded minutes that contained a flagged snore
(0-100). Under 5 quiet, under 20 light, under 50 moderate, otherwise heavy.

## Files per night

`night_YYYY-MM-DD_HHMMSS/`

- `night.csv`
- `summary.json` (score, counts, noise floor, the rules used)
- `clip_NN_HHMMSS.wav`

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
