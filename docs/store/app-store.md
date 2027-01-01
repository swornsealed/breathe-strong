# App Store: listing and review answers (draft)

Draft for the owner to review and paste into App Store Connect. Nothing here has been submitted. Checked against
the app on 27 December 2026 (health data is display-only and chosen by the user; the doctor summary, appointments
and treatment tracking are gone). Wording follows
`docs/legal/treatment-path-plan.md`, section 5: a fitness and wellness app, with no diagnosis or treatment claims.
Screenshots are in `docs/store/screenshots/`.

## 1. App information

| Field | Limit | Text |
|---|---|---|
| Name | 30 | Breathe Strong: Snore Fitness |
| Subtitle | 30 | Fitness plan for men who snore |
| Primary category | | Health & Fitness |
| Secondary category | | Lifestyle |
| Age rating | | 4+ on the questionnaire answers in section 4 |
| Devices | | iPhone only |
| Support URL | | https://breathestrong.com.au/about.html#contact |
| Marketing URL | | https://breathestrong.com.au/ |
| Privacy Policy URL | | https://breathestrong.com.au/privacy.html (still marked Draft on the site; see section 7) |
| Copyright | | 2026 Palladium Labs Pty Ltd |

### Promotional text (limit 170; can be changed without a new review)

```
A targeted airway fitness program for men who snore. Short daily tongue, throat and breathing sessions, and a recorder that scores your snoring every night.
```

### Keywords (limit 100, commas, no spaces; words already in the name and subtitle are left out)

```
snoring,recorder,airway,tongue,throat,exercises,sleep,breathing,trainer,over 40,quiet,garmin,widget
```

### Description (limit 4,000)

Written the way the best-selling health apps write theirs: the first two lines say what it is and who it is for
(that is all most people read before "more"), then short benefit-led sections in capitals, with the disclaimer
last. Those apps also lead with a download or user figure; there isn't one to quote yet, so none is claimed.

```
Snoring? Do something about it in about 20 minutes a day.

Breathe Strong is a 52-week airway fitness program for men who snore, with a snore recorder that scores every night so you can see what is changing.

Tongue and throat exercises and breathing training are the core: about 20 minutes a day. Strength and cardio are there if you want them. Made for men over 40.

THE DAILY ROUTINE
• AIRWAY ROUTINE: tongue and throat exercises, shown step by step with a timer for every move. Focused: 5 moves, about 14 minutes. Full: 10 moves, about 26 minutes.
• BREATHING: 30 breaths in, about 8 minutes, with or without a breathing trainer.
• EVENING WIND-DOWN: a short walk and a few simple habits before bed. About 15 minutes.
• SHORT ON TIME? A 2-minute start keeps the habit going.

OPTIONAL STRENGTH AND CARDIO
• Three levels: Foundation, Standard and Advanced. Pick one for strength and one for cardio.
• Gym, dumbbells, household items or bodyweight.
• Sore knee or shoulder? Tell the check-in and it swaps the exercise for one that spares the joint.

RECORD YOUR SNORING
• Tap Record tonight and put your iPhone face down by the bed.
• Wake up to a snore score from 0 to 100, a chart of your night and clips of the loudest moments.
• Follow your trend week by week against your own starting point.
• Tag what might make it worse: a blocked nose, a late drink, sleeping on your back.

STAY WITH IT
• Cliff, the app's coach, greets you and marks what you get done.
• Remind me: set one reminder for your next session.
• Home Screen and Lock Screen widgets show your next session and today's progress.
• Six ranks from Iron to Diamond for the days you train, weekly goals and a review every 13 weeks.
• Missed a day? Pick up from today. Nothing to catch up.

YOUR DATA, YOUR CHOICE
• Works with Apple Health. Pick what you want to see: sleep, steps, heart rate and more, as clean charts.
• The app only shows what you pick. Nothing is written to Health.
• A companion app for Garmin watches leads the breathing, airway and humming sessions from your wrist.

PRIVATE BY DESIGN
• The first 10 minutes are never recorded, so you can talk and say goodnight.
• The whole night is never stored: only short clips, kept on your iPhone.
• Clips with a voice in them are deleted. All clips are removed after 90 days.
• No account needed. No ads. Delete your data at any time.

IMPORTANT
Breathe Strong is a general fitness and wellness app. It is not a medical device. It does not diagnose, screen for, monitor or treat any condition, and a phone cannot tell whether breathing stopped during sleep. Data from Apple Health is shown as recorded and is not assessed. If your doctor has prescribed a treatment, keep using it: this is a fitness program, not a replacement. See your doctor before starting exercise if you have a health condition, and about any concern with your sleep.

Made in Australia by Palladium Labs Pty Ltd.
```

Words kept out on purpose: sleep apnoea, AHI, CPAP, blood oxygen, cure, and treatment or diagnose outside the
disclaimer.

**Only if the paywall is switched on for this version** (see `docs/store/subscription.md`), add this block above
IMPORTANT. Apple requires the subscription terms in the listing. Leave it out of a free build.

```
MEMBERSHIP
• 7-day free trial, then a monthly or yearly subscription. Prices are shown in the app before you start.
• Payment is charged to your Apple ID. The subscription renews automatically unless cancelled at least 24 hours before the end of the period.
• Manage or cancel in your Apple ID settings at any time.
• Terms of use: https://www.apple.com/legal/internet-services/itunes/dev/stdeula/
• Privacy policy: https://breathestrong.com.au/privacy.html
```

### What's New (version 1.0)

```
The first release of Breathe Strong.
```

## 2. Screenshots

iPhone 6.9-inch, 1320 × 2868, portrait. Apple scales these down for smaller iPhones, so one set is enough.

| # | File | Caption on the picture |
|---|---|---|
| 1 | `01-home.png` | DO SOMETHING ABOUT YOUR SNORING |
| 2 | `02-train.png` | ABOUT 20 MINUTES A DAY |
| 3 | `03-airway.png` | AIRWAY EXERCISES, STEP BY STEP |
| 4 | `04-night.png` | WAKE UP TO YOUR SNORE SCORE |
| 5 | `05-trend.png` | SEE HOW YOUR NIGHTS CHANGE |
| 6 | `06-progress.png` | TRACK IT AGAINST YOUR BASELINE |

Short captions in capitals above each screen, as the top apps do, so the first three tell the story in the search
results without anyone opening the listing.

Made from the real app with sample data by `docs/store/screenshots/make.sh`.

Remade on 1 January 2027 from the current app: the light, blue and white look, with Cliff on Home and Train.
All six come from the app's own Home, Train, Airway routine, Sleep and Progress screens. Nothing on a screen is
edited afterwards, so every word and number is what the app shows for the sample data (week 10, Foundation cardio
level: airway routine 14 min, cardio 30 min). Remake them with the same script if the app's screens change again.

## 3. App Privacy ("nutrition label") draft answers

Check each against the published Privacy Policy before submitting. Where this and the policy differ, the policy
wins and this file should be corrected.

Data used to track you: **none**. No third-party advertising or analytics.

| Data type | Collected? | Linked to the user? | Purpose |
|---|---|---|---|
| Contact info: email address | Yes, for users who sign in | Yes | App functionality (the account) |
| Health and fitness: snore scores, sessions, check-in answers, body measures, and summaries of the Apple Health data the user chose to see | Yes, for users who sign in (cloud database). Phone-only users: not collected | Yes | App functionality |
| User content: audio (overnight clips) | **No.** Kept on the device only | | |
| Identifiers: an anonymous install id | Yes, with each acceptance of the safety terms | No for phone-only users; yes where an account id is stored with it | App functionality (record of consent) |
| User content: rankings entry (initials, country, optional city, rank and Score) | Only if a signed-in user posts one | Yes | App functionality |
| Identifiers: Garmin watch link (a random key that lets the watch tick off sessions) | Only if a signed-in user links a watch | Yes | App functionality |
| Purchases | No. With the paywall on, Apple holds the subscription; the app only asks the phone whether one is active | | |
| Usage data, diagnostics, location, contacts, browsing | No | | |

## 4. Age rating questionnaire

All "None" except:
- **Medical or treatment information:** Infrequent/Mild. The app gives general fitness information and tells users when to see a doctor. It gives no medical advice and assesses no readings.
- **Unrestricted web access:** No. The app shows only its own program; outside links open in Safari.
- **User-generated content:** the rankings entry is initials, a country and a number, with no free text.

## 5. Review information

- **Sign-in required:** No. Tap "Keep it on this phone only" on the first screen; no account is needed for the program or the recorder. World rankings and the Garmin watch link need an account. If Apple asks for a demo account, create one and give its details here.
- **Contact:** the owner's name, phone number and hello@breathestrong.com.au.

### Notes for the reviewer

```
Breathe Strong is a general fitness and wellness app for men who snore. It does not diagnose, screen for, monitor or treat any condition. It gives no medical advice and tells users to see their doctor about any concern.

No account is needed: choose "Keep it on this phone only" on the first screen.

Native features:
1. Overnight recorder (Sleep > Record tonight). It uses the microphone with the screen off, which is why the app declares the audio background mode. It starts only when the user starts a night. To try it quickly: start a night, wait about 20 seconds while it measures the room, then wait 10 minutes (nothing is recorded in that time, by design, so users can talk before sleep). After that it measures loudness and saves short 10-second clips. The whole night is never stored and no audio leaves the device. Each clip is checked on the device; a clip containing a voice is deleted. A Live Activity on the Lock Screen shows that a night is being recorded.
2. Apple Health (Me > Settings > Watch and data, or the set-up step "What would you like to see?"). Read-only and optional. The user ticks which kinds of data to see (sleep, steps, heart rate, breathing rate, blood oxygen, workouts) and the app asks Health only for those. They are drawn as charts under Sleep > Your data and Sleep > Last night, exactly as recorded: the app applies no thresholds, raises no alerts and gives no interpretation or advice from them. Nothing is written to Health, and Health data is not used for advertising or shared with third parties.
3. Widgets for the Home Screen and Lock Screen: the next session, today's progress and the user's rank.
4. Remind me: one local notification for the next session, at a time the user picks. Nothing is sent from a server.
5. Bluetooth is used only to ask a linked Garmin watch to open a session started on the phone. The Garmin watch app is optional and needs an account.
6. Sign in with Apple and Google sign-in, both optional. Account deletion is in Me > Settings > Account > Delete my account.

The training program itself is delivered as web content inside the app so that exercise content can be corrected quickly; the recorder, sound analysis, Health integration, widgets, reminders, sign-in and local storage are native.
```

## 6. Export compliance

The app uses only standard encryption provided by the operating system (HTTPS). Answer: uses encryption, **exempt**.
`ITSAppUsesNonExemptEncryption` can be set to `NO` in Info.plist to skip the question on each build.

## 7. Before submitting

- [ ] Pricing decided: free, or the subscription in `docs/store/subscription.md` (7-day trial, US$9.99 monthly, US$79 yearly) with the Paid Apps agreement, tax forms and bank account active. If the paywall is on, add the MEMBERSHIP block to the description and a paywall screenshot for review.
- [ ] Privacy Policy published: the page is still marked Draft and hidden from search, with its dates to be confirmed. Apple needs a live policy.
- [ ] Support URL opens the Contact section of the About page (live now).
- [ ] Screenshots remade in the current look (section 2).
- [ ] Reviewer notes checked on the build: the path to Apple Health and to Delete my account.
- [ ] Availability: countries chosen. The EU is left out until the trader declaration is done.
- [ ] App Privacy answers checked against the published Privacy Policy.
- [ ] A full overnight recording on the build being submitted.
- [ ] Screenshots uploaded.
- [ ] Tester wording removed from the website on launch day (`LAUNCH-CHECKLIST.md` in the site repository).
- [ ] Release set to manual, so the day it goes live is chosen.
