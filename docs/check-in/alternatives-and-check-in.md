# Check-in before a session, and exercise alternatives

Status: **built on a working branch, not yet published.** Tests: `node tests/check-checkin.js` plus the seven earlier suites.

Nothing here has been reviewed by a physiotherapist, an exercise professional or a clinician. Section 6 lists what should be.

## 1. Why

The app told a man "Sore joints, not muscles: swap the exercise or lower the load" and left the swap to him.
Men over 50 cannot push through joint pain; they have to work around it. This adds the swaps, and a short
check-in that applies them.

## 2. The check-in

Two questions before a strength or cardio session. Never before the daily airway, breathing or evening routines.

| Question | Answers |
|---|---|
| How do you feel today? | Good · Tired or slept badly · Unwell |
| Is a joint sore? | Any of: lower back, knee, hip, shoulder, elbow, wrist or hand, neck, ankle or foot. Each one: niggle, sore or painful |

- **Foundation:** asked when the session is opened, once a day for each of strength and cardio. An answer is required.
- **Standard and Advanced:** offered as a card at the top of the session. Optional.
- It can be changed during the session. Sets already typed in are cleared when it is.

| Answer | Strength session | Cardio session |
|---|---|---|
| Tired | One set fewer on each lift (the existing "Make today easier") | About two-thirds of the minutes; on an interval day, half the rounds or 20 easy minutes |
| Unwell | A screen suggesting he skips the main session, with a shorter session as the other choice | Same |
| Niggle | Same exercise, with a note: lighter, slower, shorter range, stop if it worsens | Keep it easy and on flat ground |
| Sore | The affected exercise is swapped (section 3). Same number of sets | Change activity for a sore leg or back. No hard interval rounds |
| Painful | The affected exercise is left out | Seated or arm option only, or rest. No hard interval rounds |

Rules:
- The plan, the program week and the level are never changed. Swaps last for that session only.
- A swapped lift is logged under its own name, so "last time" and load suggestions never mix the two.
- **Repeat reports:** the same joint sore or painful at three check-ins running shows a prompt to see a physio or GP
  and to redo the health check.
- **Stepping up a level:** the readiness questions show how many recent check-ins reported a sore joint.
- **Sore neck:** the airway routine says to pass the head lift and the chin tuck press that day.
- **Record:** each check-in is kept in `checkins` (`date`, `kind`, `feel`, `sore`). The clinician summary lists the last 12 weeks.
- Saved data: one new list, `checkins`, added empty to existing records. No data version change.

## 3. Automatic swaps when a joint is sore

"Eased" means the exercise stays, with the lighter-and-slower note. Slots not listed are untouched.

| Sore area | Swapped | Left out | Eased |
|---|---|---|---|
| Lower back | Deadlift → glute bridge · Row → chest-supported row (household: one-arm row with a hand on a chair) · Overhead press → seated, back supported · Farmer's carry → bird dog · Suitcase carry → side plank from the knees · Plank → dead bug | | Squat; bodyweight row and press |
| Knee | Squat → sit-to-stand from a high seat | | |
| Hip | Squat → box squat to a high seat · Deadlift → glute bridge · Suitcase carry → standing one-arm hold (bodyweight: side plank from the knees) | | |
| Shoulder | Overhead press → raise to shoulder height · Bench or push-up → wall push-up · Chin-up → seated row, palms in (gym) · Plank → dead bug | Shrugs | Row, face pulls |
| Elbow | Chin-up → seated row, palms in (gym) | | Row, push, press |
| Wrist or hand | Push-ups → on fists or handles (household, bodyweight) · Farmer's carry → loaded backpack walk · Suitcase carry → side plank from the knees | Shrugs | Deadlift, row, squat, plank |
| Neck | Neck holds → gentle range, no holds · Plank → dead bug with the head resting · Chin-up → seated row (gym) | Overhead press, shrugs, resisted neck work | Farmer's carry |
| Ankle or foot | Farmer's carry → standing loaded hold · Suitcase carry → standing one-arm hold · Squat → sit-to-stand · Single-leg deadlift → glute bridge (bodyweight) | | |

## 4. Alternatives on every exercise

Each exercise card has "Sore or awkward? See alternatives": options that train the same area, easiest first.
He can use one, go back to the planned exercise, or leave the exercise out for the day.

| Slot | Alternatives |
|---|---|
| Deadlift (hinge) | Glute bridge · Hip thrust · Band pull-through · Deadlift from a raised start |
| Overhead press | Raise to shoulder height · Seated press, back supported · Half-kneeling one-arm press |
| Row | Seated band row · Chest-supported row · One-arm row, hand on a chair · Band pull-apart |
| Farmer's carry | Standing loaded hold · March on the spot with weights · Loaded backpack walk · Bird dog |
| Shrug | Slow shrug with a pause · Prone Y-raises |
| Resisted neck work | Hand-resisted neck holds · Lying chin tuck |
| Neck holds and posture | Gentle neck range · Chair and doorway stretches |
| Bench press or push-up | Wall push-up · Bench or counter push-up · Push-ups on fists or handles · Standing band press · Floor press |
| Chin-up or pulldown | Kneeling band pulldown · Neutral-grip pulldown · Seated row, palms facing in · Straight-arm band pulldown |
| Squat | Sit-to-stand from a high seat · Supported squat · Box squat to a high seat · Wall sit · Low step-up · Glute bridge · Split squat (harder) |
| Suitcase carry or side plank | Standing one-arm hold · Side plank from the knees · Band anti-rotation press · Side-lying leg raise |
| Face pull or prone raise | Band pull-apart · Band outward rotation · Prone T-raises |
| Plank | Plank with hands on a bench · Plank from the knees · Dead bug · Bird dog |

Some alternatives cover only part of the target (a glute bridge does not train the thighs; a row is not a downward pull).
The alternatives have no drawings yet.

## 5. Changes to the planned program

With no check-in, every session is what the plan prescribes. Three defaults in that plan were changed on the
owner's instruction, because the earlier versions were hard on the joints of the men this program is for:

| Was | Now | Why |
|---|---|---|
| Bodyweight squat: split squat | Slow squat to a chair, 3 s down. The split squat stays as the hardest squat alternative | Easier on knees and balance |
| Bodyweight overhead press: pike push-up | Pike push-up with hands on a chair or step | Less load on shoulders and wrists |
| Intervals: "stair climbs, a skipping rope, burpees or a steep hill walk" | "A fast uphill walk, stair climbs or a bike" | No jumping |
| Home versions of the chin-up slot: rows only | Same rows, with a tip pointing to the kneeling band pulldown for anyone who has a band | Rows do not train a downward pull |

The plan snapshot (`tests/golden/plan-v1.json`) was updated for these exercise names and tips only. Its record of
the original breath-hold interval days is unchanged. The two new bodyweight exercises have no drawings yet.

## 6. For professional review

| # | Item |
|---|---|
| C1 | The three severity words and their descriptions; whether "painful" should also stop the whole session |
| C2 | Every automatic swap in section 3, by area and equipment |
| C3 | The alternatives in section 4, their order, and the reps or hold times given |
| C4 | Which slots each sore area should affect, and those left untouched |
| C5 | The cardio advice by area and activity, and removing hard rounds for a sore leg or back |
| C6 | The repeat-report threshold (three check-ins running) and its wording |
| C7 | Tired and unwell: one set fewer, two-thirds of the minutes, and the skip suggestion |
| C8 | Passing the head lift and chin tuck press when the neck is sore |
| C9 | Whether the check-in should be required at Standard and Advanced too |
| C10 | The new bodyweight squat and overhead press, and whether a slow chair squat is enough load at Standard and Advanced |
