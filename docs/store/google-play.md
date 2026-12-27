# Google Play: listing and declarations (draft)

Draft for the owner to review and paste into the Play Console. Developer: **Palladium Labs Pty Ltd**, trading as
Breathe Strong. Nothing here has been submitted. Wording follows `docs/legal/treatment-path-plan.md`, section 5:
a fitness and wellness app, no diagnosis or treatment claims.

## 1. Store listing

| Field | Limit | Text |
|---|---|---|
| App name | 30 | Breathe Strong: Snore Fitness |
| Short description | 80 | A 52-week fitness and breathing program for men who snore. Record your nights. |
| Category | | Health & Fitness |
| Contact email | | hello@breathestrong.com.au |
| Website | | https://breathestrong.com.au/ |
| Privacy policy | | https://breathestrong.com.au/privacy |

### Full description (limit 4,000)

```
Breathe Strong is a 52-week fitness program for men who snore, built for men in their 50s, 60s and beyond.

It puts strength training, breathing work and airway exercises into one plan, a few short sessions a day, and lets you record your nights so you can see whether your snoring is changing.

WHAT YOU DO
• Airway routine: tongue, throat and neck exercises, about 12 minutes, with a picture and a timer for each move.
• Breathing session: about 5 minutes, with or without a breathing trainer.
• Strength and cardio: three training levels, from a gentle start to heavier work, at the gym or at home with dumbbells, household items or bodyweight.
• Evening wind-down: a short walk and a few habits before bed.

BUILT FOR OLDER BODIES
• A quick check-in before each session. Tell it a joint is sore and it swaps the exercise for one that spares it.
• Large text and large buttons throughout.
• Missed a day? Pick up from today. Nothing to catch up.

RECORD YOUR NIGHTS
• Tap Record tonight and put the phone face down by the bed. It records with the screen off.
• In the morning you get a snore score from 0 to 100, a chart of the night and short clips of the loudest moments to listen to.
• The whole night is never stored. Only short clips are kept, on your phone, and they are removed after 90 days.
• See your trend over weeks, and which nights tend to be worse: a blocked nose, a late drink, sleeping on your back.

SEE YOUR PROGRESS
• One score for your last 14 nights against your own baseline.
• Ranks and weekly goals for the days you train.
• Optional: pick what you want to see from Health Connect, such as sleep, steps and heart rate, as clean charts.

YOUR DATA
• Use it with an account to sync across devices, or keep everything on your phone with no account.
• Your logs are private to you. You can delete your account and data in the app at any time.

IMPORTANT
Breathe Strong is a general fitness and wellness app. It is not a medical device. It does not diagnose, screen for or treat any condition, and a phone cannot tell whether breathing stopped during sleep. Data from Health Connect is shown as recorded and is not assessed. If your doctor has prescribed a treatment, keep using it. See your doctor before starting exercise if you have a health condition, and about any concern with your sleep.

Made in Australia by Palladium Labs Pty Ltd.
```

Words kept out on purpose: sleep apnoea, AHI, CPAP, blood oxygen, treatment, cure, diagnose (except in the disclaimer).

### Graphics still to make

| Asset | Size | Notes |
|---|---|---|
| App icon | 512 × 512 PNG | From the existing app icon. |
| Feature graphic | 1024 × 500 | Name in orange on navy, the rank shield, one phone screen. |
| Phone screenshots | 2 to 8, 9:16 | Suggested: Home; Train (today's sessions); an airway exercise; Record tonight; a night's chart and score; the trend; Progress; Rank. Taken from the real app, with sample data. |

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
sharing. One user-generated element: a user may choose to post initials, country and a score to the rankings.

### Data safety

| Data | Collected | Shared | Why | Optional |
|---|---|---|---|---|
| Email address (Google or Apple sign-in) | Yes, for account users | No | Account management | Yes: the app works with no account |
| Health and fitness info: snore scores, sessions done, check-in answers, body measures, and summaries of the Health Connect data the user chose to see | Yes, for account users (stored in the cloud database); phone-only users' data stays on the phone | No | App functionality | Yes |
| Audio: overnight recordings | **Not collected.** Processed and stored on the phone only; removed after 90 days | No | App functionality | Yes |
| App-set identifier (anonymous install id) | Yes, with each acceptance of the safety terms | No | Legal record of consent | No |
| Rankings entry (initials, country, score) | Only if the user chooses to post | Shown publicly | Optional feature | Yes |

- Data is encrypted in transit: **Yes**.
- Users can request deletion: **Yes**. In the app (Settings > Delete my account) and by email to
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
- [ ] The app tried on at least one real Android phone. So far it has only run on an emulator.
- [ ] Icon, feature graphic and screenshots.
- [ ] Each declaration above checked against the published Privacy Policy.
