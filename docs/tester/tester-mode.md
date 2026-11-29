# Tester mode

For the owner and reviewers: try any workout type and any daily routine from one copy of the app.

## Switching it on
- Open the app once with `?tester=1` on the end of the address. A "Tester mode" entry then appears on Today and in Settings.
- `?tester=0` hides it again. Saved test sessions are kept.
- The switch is stored on that device and browser only. It is not part of the saved profile and does not sync.

## What it does
- Pick **equipment** (gym, dumbbells, household, bodyweight), **level** (Foundation, Standard, Advanced), **workout** (A or B)
  and **program week** (1 to 52), then open that workout.
- The workout is built exactly as a user on that equipment, level and week would see it, including the check-in
  (required when testing Foundation) and the exercise alternatives.
- Finishing saves a **test session** with its type, every set's reps and weight, swaps and anything left out.
  "Last time" in a test workout shows the last test session on the same equipment.
- The tester screen lists every saved test session, can copy them all as text, and can delete one.

## Daily routines
- Under "Daily routines" on the tester screen: **Airway routine**, **Breathing session**, **Evening wind-down** and **Singing session**.
- Each opens at the **program week** chosen above. The airway routine is level 1 to week 5 and level 2 from week 6; breathing
  out is 3 sets in weeks 1 and 2 and 5 sets after.
- The breathing session can be tried **with a trainer** or **without one**, whatever the user's own setting.
- A banner on each screen says it is a test and that nothing is saved to the user's own record. Closing the screen returns
  to tester mode.
- Finishing saves a **test session** named for the routine and week. It does not tick the day, so it earns no counted day,
  no rank and no Score.
- In a test breathing session the trainer-level buttons do nothing, the "was it easy?" answer is not recorded, evening
  ticks and the bedtime neck measure are not kept.

## What it never touches
- The user's own equipment, level, start date, step-up state and training record.
- Test sessions are kept in `tests`, apart from `sessions`, so reviews, bests and the clinician summary ignore them.
- Check-ins made while testing are marked `test` and left out of repeat reports, the step-up note and the clinician summary.
- A health-check hold still applies: a held strength session stays held in tester mode.

Saved data gains one empty list, `tests`. Strength workouts and the four daily routines; cardio sessions are not covered.

Tests: `node tests/check-tester.js`.
