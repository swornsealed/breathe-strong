# App Store: listing and review answers (draft)

Draft for the owner to review and paste into App Store Connect. Nothing here has been submitted. Wording follows
`docs/legal/treatment-path-plan.md`, section 5: a fitness and wellness app, with no diagnosis or treatment claims.
Screenshots are in `docs/store/screenshots/`.

## 1. App information

| Field | Limit | Text |
|---|---|---|
| Name | 30 | Breathe Strong: Snore Fitness |
| Subtitle | 30 | Fitness plan for men who snore |
| Primary category | | Health & Fitness |
| Secondary category | | Lifestyle |
| Age rating | | 4+ on the questionnaire answers in section 4 (Apple may raise it for the health topic) |
| Devices | | iPhone only |
| Support URL | | https://breathestrong.com.au/support (page to be published) |
| Marketing URL | | https://breathestrong.com.au/ |
| Privacy Policy URL | | https://breathestrong.com.au/privacy |
| Copyright | | 2026 Palladium Labs Pty Ltd |

### Promotional text (limit 170; can be changed without a new review)

```
New year, quieter nights. A 52-week plan of short daily sessions for men who snore, with a built-in recorder that scores your snoring every night.
```

### Keywords (limit 100, commas, no spaces; words already in the name and subtitle are left out)

```
snoring,recorder,airway,tongue,throat,exercises,sleep,breathing,trainer,strength,over 50,quiet
```

### Description (limit 4,000)

Written the way the best-selling health apps write theirs: the first two lines say what it is and who it is for
(that is all most people read before "more"), then short benefit-led sections in capitals, with the disclaimer
last. Those apps also lead with a download or user figure; there isn't one to quote yet, so none is claimed.

```
Snoring? Make this the year you do something about it.

Breathe Strong is a 52-week fitness program built for men who snore, with a snore recorder that scores every night so you can see what is changing.

Airway exercises, breathing training and strength work, in a few short sessions a day. Made for men in their 50s, 60s and beyond.

ONE PLAN, FOUR SHORT SESSIONS
• AIRWAY ROUTINE: tongue, throat and neck exercises with a picture and a timer for every move. About 12 minutes.
• BREATHING: about 5 minutes, with or without a breathing trainer.
• STRENGTH AND CARDIO: three levels, from a gentle start to heavy lifting. Gym, dumbbells, household items or bodyweight.
• EVENING WIND-DOWN: a short walk and a few simple habits before bed.

RECORD YOUR SNORING
• Tap Record tonight and put your iPhone face down by the bed.
• Wake up to a snore score out of 100, a chart of your night and clips of the loudest moments.
• Follow your trend week by week against your own baseline.
• Spot what makes it worse: a blocked nose, a late drink, sleeping on your back.

BUILT FOR MEN OVER 50
• Sore knee or shoulder? Tell the check-in and it swaps the exercise for one that spares the joint.
• Large text and large buttons on every screen.
• Missed a day? Pick up from today. Nothing to catch up.

STAY WITH IT
• Ranks from Iron to Diamond for the days you train.
• Weekly goals and a review every 13 weeks.
• Bring in your sleep, heart rate and steps from Apple Health.

PRIVATE BY DESIGN
• The first 10 minutes are never recorded, so you can talk and say goodnight.
• The whole night is never stored: only short clips, kept on your iPhone.
• Clips with a voice in them are deleted. All clips are removed after 90 days.
• No account needed. No ads. Delete your data at any time.

IMPORTANT
Breathe Strong is a general fitness and wellness app. It is not a medical device. It does not diagnose, screen for or treat any condition, and a phone cannot tell whether breathing stopped during sleep. If you use CPAP or a mouthguard, keep using it. See your doctor before starting exercise if you have a health condition, and about any concern with your sleep.

Made in Australia by Palladium Labs Pty Ltd.
```

Words kept out on purpose: sleep apnoea, AHI, treatment, cure, diagnose (except in the disclaimer).

### What's New (version 1.0)

```
The first release of Breathe Strong.
```

## 2. Screenshots

iPhone 6.9-inch, 1320 × 2868, portrait. Apple scales these down for smaller iPhones, so one set is enough.

| # | File | Caption on the picture |
|---|---|---|
| 1 | `01-home.png` | DO SOMETHING ABOUT YOUR SNORING |
| 2 | `02-train.png` | A FEW SHORT SESSIONS A DAY |
| 3 | `03-airway.png` | AIRWAY EXERCISES, STEP BY STEP |
| 4 | `04-night.png` | WAKE UP TO YOUR SNORE SCORE |
| 5 | `05-trend.png` | SEE HOW YOUR NIGHTS CHANGE |
| 6 | `06-progress.png` | TRACK IT AGAINST YOUR BASELINE |

Short captions in capitals above each screen, as the top apps do, so the first three tell the story in the search
results without anyone opening the listing.

Made from the real app with sample data by `docs/store/screenshots/make.sh`.

## 3. App Privacy ("nutrition label") draft answers

Check each against the published Privacy Policy before submitting. Where this and the policy differ, the policy
wins and this file should be corrected.

Data used to track you: **none**. No third-party advertising or analytics.

| Data type | Collected? | Linked to the user? | Purpose |
|---|---|---|---|
| Contact info: email address | Yes, for users who sign in | Yes | App functionality (the account) |
| Health and fitness: snore scores, sessions, check-in answers, body measures, Apple Health summaries | Yes, for users who sign in (cloud database). Phone-only users: not collected | Yes | App functionality |
| User content: audio (overnight clips) | **No.** Kept on the device only | | |
| Identifiers: an anonymous install id | Yes, with each acceptance of the safety terms | No for phone-only users; yes where an account id is stored with it | App functionality (record of consent) |
| User content: rankings entry (initials, country, score) | Only if the user posts one | Yes | App functionality |
| Usage data, diagnostics, location, contacts, purchases, browsing | No | | |

## 4. Age rating questionnaire

All "None" except:
- **Medical or treatment information:** Infrequent/Mild. The app gives general wellness information and tells users to see a doctor.
- **Unrestricted web access:** No. The app shows only its own program; outside links open in Safari.
- **User-generated content:** the rankings entry is initials, a country and a number, with no free text.

## 5. Review information

- **Sign-in required:** No. Tap "Keep it on this phone only" on the first screen; no account is needed to use every feature. If Apple asks for a demo account, create one and give its details here.
- **Contact:** the owner's name, phone number and hello@breathestrong.com.au.

### Notes for the reviewer

```
Breathe Strong is a general fitness and wellness app for men who snore. It does not diagnose, screen for or treat any condition, and it tells users to see their doctor before any medical decision.

No account is needed: choose "Keep it on this phone only" on the first screen.

Native features:
1. Overnight recorder (Sleep > Record tonight). It uses the microphone with the screen off, which is why the app declares the audio background mode. It starts only when the user taps Start night. To try it quickly: start a night, wait about 25 seconds for the chime, then wait 10 minutes (nothing is recorded in that time, by design, so users can talk before sleep). After that it measures loudness and saves short 10-second clips. The whole night is never stored and no audio leaves the device. Each clip is checked on the device with Apple's Sound Analysis; a clip containing a voice is deleted.
2. Apple Health (Sleep > Connect Apple Health). Read-only. It shows the user's sleep, heart rate, oxygen and steps beside their snore score. Nothing is written to Health, and Health data is not used for advertising or shared with third parties.
3. Sign in with Apple and Google sign-in, both optional. Account deletion is in Me > Settings > Delete my account.

The training program itself is delivered as web content inside the app so that exercise content can be corrected quickly; the recorder, sound analysis, Health integration, sign-in and local storage are native.
```

## 6. Export compliance

The app uses only standard encryption provided by the operating system (HTTPS). Answer: uses encryption, **exempt**.
`ITSAppUsesNonExemptEncryption` can be set to `NO` in Info.plist to skip the question on each build.

## 7. Before submitting

- [ ] Pricing decided: free, or paid with the Paid Apps agreement, tax forms and bank account active.
- [ ] Support page live at the Support URL.
- [ ] Availability: countries chosen. The EU is left out until the trader declaration is done.
- [ ] App Privacy answers checked against the published Privacy Policy.
- [ ] A full overnight recording on the build being submitted.
- [ ] Screenshots uploaded.
- [ ] Release set to manual, so the day it goes live is chosen.
