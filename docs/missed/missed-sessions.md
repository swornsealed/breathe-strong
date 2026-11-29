# Doing a missed session on a later day

Status: **built.** Tests: `node tests/check-missed.js` plus the eleven earlier suites.
Nothing here has been reviewed by an exercise professional.

## Why

The app only offered the session planned for today's date. A man who could not train on Friday and went to the gym on
Sunday found a rest day, with no way to open Friday's workout.

## What it does

- **Home and Today show "Missed a session?"** when a main session from the last six days was not done, and today's
  main session has not been done either.
- **The picker** lists those sessions, newest first, each with the day it was planned for. Tapping one sets it as
  today's main session.
- **On a rest day** it simply takes the rest day's place.
- **On a training day** it replaces today's own session, which then joins the missed list for another day.
- **It can be undone** ("Go back to today's own plan") until the session is finished.
- A banner on Today says which day is being made up.

## Rules

- **One main session a day.** Once today's is done, nothing more can be picked. The app's existing advice stands:
  never double up to catch up.
- **Six days back, no further.** Older sessions are not offered, so a long break cannot turn into a backlog.
- **Rest days are never "missed"**, and a session on hold from the health check is never offered.
- **Sets, reps and minutes are this week's**, not the week the session was planned in.
- The daily airway, breathing and evening routines are not affected. A made-up session earns no extra counted day.

## How it is recorded

- One new saved field, `mu`: the day a session was done, mapped to the day it was planned for. Added the first time
  it is used. No data version change.
- The finished session is saved under the day it was actually done, like any other.
- The weekly "Finish your week's main sessions" mission counts a session made up later.
- `dayPlan(day)` returns the made-up session for a day that hosted one; `dayPlan0(day)` is the plan with nothing moved.
  The plan snapshot test is unchanged.

## For professional review

| # | Item |
|---|---|
| M1 | Whether a strength session may be made up on the day before or after another strength session |
| M2 | The six-day window |
| M3 | Using the current week's sets and loads for a session planned in an earlier week |
