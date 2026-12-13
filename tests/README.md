# Tests

Needs Node and Playwright with Chromium. Run from the repository root.

- `node tests/check-plan.js` compares the plan against the snapshot recorded from the original app in
  `tests/golden/plan-v1.json`: weeks 1 to 24 as released, and weeks 1 to 30 in original mode.
- `node tests/check-plan.js --write` re-records the snapshot. Only do this when a change to the
  plan is intended and approved.

- `node tests/check-migrate.js` loads version 1 saved data (phone-only, cloud, backup file, a user
  past week 24) and confirms every field survives the upgrade to version 2.
- `node tests/check-year.js` switches on weeks 25 to 52 and checks them against section 2.4 of
  `docs/52-week/program-plan.md`, and confirms weeks 1 to 24 are unaffected.

- `node tests/check-screens.js` drives the screens: stage navigation, the full-year calendar and
  milestones, cardio choice, the Minimum week, recovery guidance and load suggestions, and confirms
  the default screens are unchanged. Add `--shots` to save screenshots to `tests/shots/`.

- `node tests/check-reviews.js` covers stage reviews, goals, the sleep-quality rating, the year view
  and the history added to the clinician summary, including a check that no review text suggests
  reducing or stopping treatment.

- `node tests/check-levels.js` covers the three training levels: every combination of strength level,
  cardio level, equipment, week plan and week; Foundation and Standard against
  `docs/three-levels/training-levels-plan.md`; level changes, the two-week step-up, the health check
  and new-user set-up.

The 52-week program is on by default. To see the original 24-week behaviour in a browser, run
`localStorage.setItem('bs-year52','0')` in the console and reload; remove the key to switch back.

The tests never modify `index.html`. See the comments in `harness.js`.
- `node tests/check-safety.js` covers training-level safety: the four health-screening states and what each one holds,
  participant-reported clinician advice, the restart at Foundation, upgrade of earlier saved health checks, staged
  level changes for strength and cardio (extend, go back, logged weights untouched), and the breath-hold switch-off.
- `node tests/check-checkin.js` covers the check-in before a session and the exercise alternatives: who is asked,
  what niggle, sore, painful, tired and unwell each do, equipment-specific swaps, every combination building a clean
  session, manual alternatives, cardio advice, repeat reports, and that nothing changes without a check-in.
- `node tests/check-wear.js` covers the watch data screen: the stage timeline kept through `bsHealth.put`, the charts, tapping a
  night, text size and fit at 320 and 390 px, and nights with no stages. Add `--shots` to save screenshots.
- `node tests/check-tester.js` covers tester mode: off by default, picking equipment, level, workout and week, test
  sessions saved by type with reps and weights, "last time" kept per equipment, and the real profile, training record
  and clinician summary left untouched.
- `node tests/check-rewards.js` covers the reward system: the rank arithmetic, what counts as a day, the excused
  breathing session while it is held, missions and the bonus day, marks, bests and Score never going backwards, the
  14-day hold, the clean-night avg. snore score, the reward screens and six tabs, and the app with rewards switched off.
- `node tests/check-rankings.js` covers the world rankings: the posting screen (an account is needed, the checks on
  initials, country and city, the consent tick), exactly what is written and when, removal, account deletion, a refusal
  from the database, and the public `rankings.html` page with a stood-in list of entries, including malformed ones.
  It never contacts the real database.
  `check-tester.js` also covers the daily routines in tester mode: each opens at the chosen week, saves a test session,
  and leaves the user's day, trainer level, evening ticks and counted days untouched.
- `node tests/check-missed.js` covers doing a missed session on a later day: the offer on a rest day and on a training
  day, picking and undoing, one main session a day, the six-day window, sessions on hold, and how it is recorded.
- `node tests/check-chime.js` covers the rest chime in a workout: one chime scheduled on the audio clock, restarting,
  no second sound when the timer ends, coming back after the page was suspended, and leaving the workout. It cannot
  test what a phone does with the sound (mixing with other apps, earphones, the iPhone ring switch).
- `node tests/check-recorder.js` covers the hand-over from the phone app's sleep recorder (`window.bsRecorder`): a
- `node tests/check-rows.js` covers the rows layout: Home with the name, rank emblem and four rows, the list each row opens, Back, the status lines, and that the tab layout is unchanged with `bs-rows` set to `0`. Other suites run on the tab layout unless they pass `{ rows: true }`.
- `node tests/check-yearone.js` covers what follows week 52: the Year One shield (200 counted days), the year-complete screen and the maintenance week with its full or minimum choice.
  score is saved for its night with the recorder as source, other logged fields are kept, and bad input is refused.
- `node tests/check-appauth.js` covers Google and Apple sign-in inside the phone app (`window.bsAuth`): the button hands over to
  the app instead of opening a pop-up, the app's token signs in, bad tokens are refused, and a browser is unchanged.
- `node tests/check-delete.js` covers deleting an account: the rankings entry, the logs and then the sign-in account itself;
  the one more sign-in the account system asks for when the last one is old; and that another account is never touched.
- `node tests/check-trend.js` covers the snore-score change: the baseline (nights before the start date, or the first 10) and "now" never share a night, the wait is stated while there is no change to show, and only a drop is given as a percentage.
- `node tests/check-carry.js` covers the weight box on the farmer's and suitcase carries: one weight per exercise, saved with the workout and shown as "Last time".
- `node tests/check-region.js` covers the region setting (Australia or the United States: pounds, inches, yards, 911, doctor and
  American spelling on screen, logged numbers converted on a switch, BMI unchanged, the set-up question) and the closed
  browser version (the tester page outside the phone app, the backup offer, and the phone app opening as normal).
- `node tests/check-firstrun.js` covers the first run: set-up asks three things in the phone app (path, where you train, breathing trainer; the region and the safety question stay) and four in a browser, with no start date; in the phone app the recorder is the score source, Home opens with "Record your first night", Train goes straight to the next session, and everything returns to normal once a night exists.
- `node tests/check-reminders.js` covers reminders in the program: nothing is offered without the app's reminders channel; the card shows once after the first finished session; they are on only after the iPhone allows them; Settings changes the two times or switches them off and tells the app; and what the app is handed (`window.bsReminders.state()`). The week of reminders itself is worked out in the phone app and tested in `phone-app/test/reminders_test.dart`.
