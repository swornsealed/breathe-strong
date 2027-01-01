# Google Play: listing and declarations (draft)

Draft for the owner to review and paste into the Play Console. Developer: **Palladium Labs Pty Ltd**, trading as
Breathe Strong. Nothing here has been submitted. Checked against the app on 27 December 2026. Wording follows `docs/legal/treatment-path-plan.md`, section 5:
a fitness and wellness app, no diagnosis or treatment claims.

## 1. Store listing

| Field | Limit | Text |
|---|---|---|
| App name | 30 | Breathe Strong: Snore Fitness |
| Short description | 80 | Airway and breathing exercises for men who snore. Record and score your nights. |
| Category | | Health & Fitness |
| Contact email | | hello@breathestrong.com.au |
| Website | | https://breathestrong.com.au/ |
| Privacy policy | | https://breathestrong.com.au/privacy.html (still marked Draft on the site; see section 4) |

### Full description (limit 4,000)

```
Breathe Strong is a 52-week airway fitness program for men who snore, made for men over 40.

Tongue and throat exercises and breathing training are the core: about 20 minutes a day. Strength and cardio are there if you want them. Record your nights so you can see whether your snoring is changing.

THE DAILY ROUTINE
• Airway routine: tongue and throat exercises. A coach film shows every move, in time with the timer. Focused: 5 moves, about 14 minutes. Full: 10 moves, about 26 minutes.
• Breathing session: 30 breaths in, about 8 minutes, with or without a breathing trainer.
• Evening wind-down: a short walk and a few habits before bed. About 15 minutes.
• Short on time? A 2-minute start keeps the habit going.

OPTIONAL STRENGTH AND CARDIO
• Three levels: Foundation, Standard and Advanced. Pick one for strength and one for cardio.
• At the gym or at home with dumbbells, household items or bodyweight. A low-impact cardio option is included.
• A quick check-in before each session. Tell it a joint is sore and it swaps the exercise for one that spares it.

RECORD YOUR NIGHTS
• Answer a short before-bed check, tap Start night and put the phone face down by the bed. It records with the screen off.
• In the morning you get a snore score from 0 to 100, a chart of the night and short clips of the loudest moments to listen to.
• The first 10 minutes are never recorded. The whole night is never stored. Only short clips are kept, on your phone, and they are removed after 90 days.
• See your trend over weeks, and what your own nights point to: a late drink, a big meal, a blocked nose.

STAY WITH IT
• Cliff, the app's coach, takes you through set-up and marks what you get done.
• One score for your last 14 nights against your own starting point.
• Six ranks from Iron to Diamond and weekly goals for the days you train.
• Missed a day? Pick up from today. Nothing to catch up.
• Large text and large buttons throughout.
• Optional: pick what you want to see from Health Connect, such as sleep, steps and heart rate, as clean charts.

YOUR DATA
• Use it with an account to sync across devices, or keep everything on your phone with no account.
• Your logs are private to you. No ads. You can delete your account and data in the app at any time.

IMPORTANT
Breathe Strong is a general fitness and wellness app. It is not a medical device. It does not diagnose, screen for or treat any condition, and a phone cannot tell whether breathing stopped during sleep. Data from Health Connect is shown as recorded and is not assessed. If your doctor has prescribed a treatment, keep using it: this is a supplementary program, not a replacement. See your doctor before starting exercise if you have a health condition, and about any concern with your sleep.

Made in Australia by Palladium Labs Pty Ltd.
```

Words kept out on purpose: sleep apnoea, AHI, CPAP, blood oxygen, cure, and treatment or diagnose outside the disclaimer.

Not in the description on purpose, because they are not in the Android app yet: Home Screen widgets, the watch apps
(Wear OS and Garmin are not on Google Play or the Connect IQ Store), and a subscription (Android has no paywall).
Add each when it ships.

### Graphics still to make

| Asset | Size | Notes |
|---|---|---|
| App icon | 512 × 512 PNG | Made: `docs/store/graphics/icon-512.png`, from the app's own icon (white lungs on brand blue). |
| Feature graphic | 1024 × 500 | Made: `docs/store/graphics/feature-1024.png`. White to pale blue, with the name, the short description, Cliff and the Home screen (sample data). Remake both with `python3 docs/store/graphics/make.py`. |
| Phone screenshots | 2 to 8, 9:16 | Eight made, 1080 × 1920, in `docs/store/screenshots/play/`, numbered in upload order: Home; Train; Airway routine; Before you sleep; Sleep (last night's score); Progress (the trend); Snore score against the baseline; Rank ladder. Made on 1 January 2027 from the current app with sample data by `docs/store/screenshots/make.sh`. Nothing on a screen is edited afterwards. Captions are the App Store ones, plus A QUICK CHECK BEFORE YOU SLEEP and SIX RANKS, IRON TO DIAMOND. |

## 2. App content declarations (draft answers)

Check each against the published Privacy Policy before submitting. Where this draft and the policy differ, the
policy wins and this file should be corrected.

### Privacy policy
https://breathestrong.com.au/privacy

### Ads
No ads.

### App access
The app works without signing in ("Keep it on this phone only"). Reviewers need no test account. If Google asks
for one, create a test account and give its details in the App access section.

### Target audience
Adults: 18 and over. Not directed at children.

### Content rating questionnaire
Category: Health & Fitness (utility). No violence, sexual content, gambling, user-to-user chat or location
sharing. One user-generated element: a signed-in user may choose to post initials, country, an optional city, rank and score to the rankings.

### Data safety

| Data | Collected | Shared | Why | Optional |
|---|---|---|---|---|
| Email address (Google or Apple sign-in) | Yes, for account users | No | Account management | Yes: the app works with no account |
| Health and fitness info: snore scores, sessions done, check-in answers, before-bed check answers (for example alcohol, a late meal, feeling unwell or a sedating tablet that evening), body measures, and summaries of the Health Connect data the user chose to see | Yes, for account users (stored in the cloud database); phone-only users' data stays on the phone | No | App functionality | Yes |
| Audio: overnight recordings | **Not collected.** Processed and stored on the phone only; removed after 90 days | No | App functionality | Yes |
| App-set identifier (anonymous install id) | Yes, with each acceptance of the safety terms | No | Legal record of consent | No |
| Rankings entry (initials, country, optional city, rank, score) | Only if a signed-in user chooses to post | Shown publicly | Optional feature | Yes |
| Watch link (a random key that lets a linked Garmin or Wear OS watch tick off sessions) | Only if a signed-in user links a watch | No | App functionality | Yes |

- Data is encrypted in transit: **Yes**.
- Users can request deletion: **Yes**. In the app (Me > Settings > Account and data > Delete my account) and by email to
  hello@breathestrong.com.au. Deletion page for the form: the Privacy Policy address above.
- The consent record is kept for 7 years after account deletion; say so if the form asks about retained data.

### Foreground service: microphone

Permissions: `FOREGROUND_SERVICE_MICROPHONE`, `RECORD_AUDIO`, `WAKE_LOCK`, `POST_NOTIFICATIONS`.

- **What it does:** "When the user taps Record tonight, the app measures the loudness of snoring through the
  night with the screen off. It keeps a per-second loudness log and short 10-second clips of the loudest moments.
  The whole night is never stored and no audio leaves the phone."
- **Started by the user:** always, by tapping Record tonight. It never starts by itself.
- **Perceptible:** an ongoing notification shows for the whole recording, with a Stop action.
- **If the permission is denied:** "Recording would stop when the screen turns off, within a minute or two, so a
  night could not be recorded."
- **Video:** Google asks for a short screen recording. Show: open the app, tap Record tonight, grant the
  microphone, the notification appearing, lock the screen, unlock, stop, the morning result.

### Health Connect

The app reads (never writes), and only for the kinds the user ticks: sleep, oxygen saturation, respiratory rate,
heart rate, resting heart rate, steps, active calories, exercise, and history older than 30 days. Heart rate
variability and weight were removed from the manifest on 27 December 2026 because no screen shows them.

- **Why:** "To show the user the data they chose, as charts, on the Your data and Last night screens. The app
  displays it as recorded. It applies no thresholds, raises no alerts and makes no assessment or diagnosis
  from it."
- **Where it goes:** nightly and daily summaries only, stored with the user's logs and kept about a year.
- Google's Health Connect declaration asks for a reason per data type. Each type must be visibly used in the
  app; remove any type from the manifest that is not shown on a screen before submitting.

### Health apps declaration
Features to tick, if offered: fitness and exercise; sleep management. Not a medical device; no diagnosis or
treatment. The exact options in this form have not been checked: confirm in the console.

### Battery optimisation
`REQUEST_IGNORE_BATTERY_OPTIMIZATIONS` is restricted on Google Play. Justification: "An overnight recording of 7
to 9 hours is stopped by battery optimisation on many phones." Google may still refuse it; if so, the app must
ask the user to change the setting by hand.

## 3. Notes for the reviewer

"General fitness and wellness app. It doesn't diagnose, screen for, monitor or treat any condition. It reminds users to
see their doctor before any medical decision. The overnight recorder starts only when the user taps Record
tonight, shows a notification throughout, and keeps short clips on the device only."

## 4. Before the first upload

- [ ] D-U-N-S number for Palladium Labs Pty Ltd, then the Play Console organisation account.
- [ ] The two signing secrets in GitHub (`ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`), and the key file
      stored safely. Play's own "app signing" can hold the final key; this one is the upload key.
- [ ] The signed app bundle from the build (artifact `phone-app-aab`).
- [ ] The app tried on at least one real Android phone, start to finish, including a recorded night. It is in Google Play testing (owner, December 2026).
- [ ] Privacy Policy published: the page is still marked Draft and hidden from search. Google needs a live policy.
- [ ] Pricing decided for Android: the app has no paywall on Android, so it is free until one is built.
- [x] Screenshots, in the current look (eight, in `docs/store/screenshots/play/`).
- [x] Icon and feature graphic, in the current look (`docs/store/graphics/`).
- [ ] Each declaration above checked against the published Privacy Policy.
