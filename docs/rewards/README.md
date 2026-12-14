# Reward system

Status: **built into the app and on by default. The world rankings are open: the database rule in
`rankings-rules.md` was published on 29 November 2026.**
Tests: `node tests/check-rewards.js` and `node tests/check-rankings.js`, plus the nine earlier suites.
Nothing here has had clinical or legal review.

### What was built
- Counted days, six ranks of five bars, Prestige stars, and the 14-day hold.
- Three weekly missions, with a bonus counted day for clearing all three.
- Bests on tongue hold, plank and trainer level. Score.
- The avg. snore score on clean nights, with marks at 10%, 20% and the 33% target.
- Home: the rank card, the days-counted tile, the week line and the missions link.
- Log: tags first, and the flagged-night notice.
- Progress: the weekly chart (every night), the last-14-nights and flagged-nights tiles, and the marks.
- A sixth tab, Missions, with the Rank ladder and the Week summary behind it.
- Real screenshots are in `built/`, including the posting screen and the rankings page with sample entries.

### Moments, the run, the proof and personal bests (December 2026)
- **Promotion overlay.** A new rank (or a Prestige star) plays over whatever screen he is on: the old shield goes, the
  new one spins in and lands, with a flash, sparks and a buzz. It stays until he taps Carry on, and it is stored until
  then, so closing the app does not lose it. It never interrupts a session in progress. With Reduce Motion on, nothing
  moves.
- **Banner.** A step inside a rank, or a new personal best, gets a short banner at the top and a lighter buzz.
- **The buzz** goes to the phone through the app (`haptic:heavy`, `medium`, `light`). A browser on an iPhone cannot buzz.
- **Your run.** Weeks, Monday to Sunday, with five counted days, in a row. Two rest days a week are built in. The best
  run is kept and never goes down.
- **Your proof.** His typical snore score on nights after a counted day beside nights after any other day. It needs
  five nights on each side. A gap under 10%, or the wrong way round, is reported as "no clear gap" with both figures
  still shown. It says plainly that it is a pattern and not a promise, and keeps the treatment wording.
- **Personal bests.** Quietest night and week, longest run, most days counted in a week, the three bests from the
  health checks and the heaviest weight carried. A new one is marked NEW for a week.
- **What rank opens.** Bronze opens Personal bests; Silver opens Your proof. Extras only: the program is never locked,
  and rank still never changes a training level.
- **Tests.** `tests/check-moments.js`. The overlay and banners are off in the older tests (`bs-moments` = `0`), because
  they jump whole stages in one step.
- **Saved data.** `S.rw.seen` (the rank last shown), `S.rw.promo` (a promotion waiting for Carry on), `S.rw.run` (best
  run), `S.rw.pb` (each best and the day it was set).

### World rankings and posting
- **Posting screen** (Missions, then "Post my score"): a preview of exactly what will be shown, initials, country, an
  optional city, a consent tick that is separate from sign-up, and "Remove my entry".
- **Rank and Score come from the app** and cannot be typed in. Initials are offered from the account name. The
  country is never guessed (a browser's language setting is wrong too often), so he chooses it.
- **Nothing is sent** without the tick and a tap on Post. The entry changes only when he posts again.
- **An account is needed.** A man who keeps his logs on his phone only is told so, and nothing is posted.
- **One document** per account in the cloud collection `rankings`: initials, country code, city, rank, stars, Score,
  server time. Nothing else.
- **"Delete my account"** (earlier "Delete my account data") removes the public entry as well as the private record.
- **The sign-in wording** now says nothing is shown publicly unless he later chooses to post a score.
- **`rankings.html`**: the public page. It is served with the app, lists entries by Score, filters by country and
  city, and writes every value as text.
- **Open.** The database rule is published and was checked signed out: the list can be read, private records and
  signed-out writes are refused. The owner then posted and removed a real entry from the live app. See `rankings-rules.md`.

### Left out of the rankings
- **No age-group filter.** It would mean publishing an age band, and the owner's rule is initials, place, rank and
  Score only.
- **No "this stage" view.** It needs a history of Scores, which is not stored. The page is all-time only.
- **No "your place" row.** The page does not know who is looking at it.
- **Entries are not verified.** A Score comes from the member's own app. The page says so.

### Differences from the designs as built
- The Week summary opens from Missions, not from Progress.
- The Today's sessions screen shows the same avg. snore score as Home.
- Best tiers: tongue hold 10, 20, 30, 45 s; plank 20, 30, 45, 60 s; trainer level 5, 7, 9, 11. Placeholders.
- A bonus counted day counts towards rank as well as Score.
- Home keeps its existing "Next up" card unchanged.

### Switching it off
The rewards are on by default. Running `localStorage.setItem('bs-rewards','0')` in the browser console and reloading
brings back the app without them; removing the key switches them back on. With the switch off no reward data is saved.

### Saved data
One new field, `rw`, added the first time rewards run. No data version change. It holds only what must never go
backwards: finished weeks' bonus days, marks reached, the best snore change, and the best tier on each measure.
Everything else is worked out from `done`, `nights`, `checks` and `imtLevel`.

## What is in this folder

- `built/`: screenshots of the reward system running in the app.
- `designs/screens/`: the nine design mockups it was built from.
- `designs/canvas-source/`: the design source files. They need the design canvas to open.
- `research-report.md` and `research-notes/`: the market research on what rewards work for men over 50.
  The report was written before the designs and before the app was read. Where it differs from this file, this file wins.

## The screens

| # | Screen | Kind | What it shows |
|---|---|---|---|
| 1 | Home | Existing screen, changed | Rank card, avg. snore score, days-counted tile, a missions link |
| 2 | Log last night | Existing screen, changed | Tags first, and a notice when a night is flagged |
| 3 | Progress | Existing screen, changed | Weekly chart on clean nights, marks at 10%, 20% and the 33% target |
| 4 | Missions | New tab | Rank, Score, three weekly missions, personal bests, the Post button |
| 5 | Rank ladder | New screen | Six ranks, Prestige stars, the rules |
| 6 | Week summary | New screen | One week's numbers, with a link to the existing GP visit summary |
| 7 | Opt in to post | New screen, built | Preview of the public entry and a separate consent tick |
| 8 | How rank fits the program | Explainer | Ranks and stars against the four stages |
| 9 | Website rankings | New page, built as `rankings.html` in this repository | Initials, place, rank and Score |

## How it fits the existing app

| Design idea | What the app already has | How they are reconciled |
|---|---|---|
| "Levels" Iron to Diamond | Training levels (Foundation, Standard, Advanced), airway routine levels 1 and 2, trainer levels 1 to 12 | The reward ladder is called **rank**, never level |
| A 12-week programme | 52 weeks in four 13-week stages | Six ranks span Awaken. Each later stage is about one Prestige star |
| "Training day" | Four daily items in `done`: `imt`, `routine`, `main`, `evening` | A **counted day** is `routine` and `imt` both done. Main sessions and the evening routine do not affect rank |
| Day streak that never resets | Home's "day streak" tile resets to zero | The tile becomes "days counted" out of the last 30 |
| Snore score from a built-in recorder | Score is copied from SnoreLab into the Log; a built-in recorder is marked "soon" | No recording screen. Tags are logged with the score, as now |
| Bedtime tags | Seven tags on the Log, used for the triggers insight | Same tags. Drinks, Blocked nose and Slept on back also flag the night |
| A new snore metric | `stats()`: median of the last 7 days against a baseline, target 33% below | Same baseline and target. The headline becomes a 14-night figure over clean nights, labelled "Avg. snore score" |
| Partner taps a rating | Partner rating 0 to 10 in the nightly log | The existing rating is used as it is |
| "Mastery" per exercise | 28-day checks (tongue hold, plank, push-ups) and the trainer level | **Bests** are tiers on those existing measures |
| Missions in a 5-tab bar | Home, Plan, Log, Progress, Health | A sixth tab, Missions. Labels drop from 13 to 12 px to fit |
| The app's colour follows the rank | Orange is the action colour, green means done, and sage, amber and orange name the training levels | Dropped. Rank colour appears only on the rank itself |
| Money-back guarantee | Billing is not started | Removed from the screens. Revisit with billing |
| Doctor summary | GP visit summary and clinician summary | The existing summaries are linked, not duplicated |

## The rules

**Rank**
- Six ranks: Iron, Bronze, Silver, Gold, Platinum, Diamond. Five bars each.
- A bar every 1, 2, 3, 3, 3 and 1 counted days. That is 30 bars over 65 counted days, about one stage at five days a week.
- After Diamond, every further 65 counted days earns a Prestige star, with no ceiling.
- A week is full at 5 counted days, leaving 2 reserve days.
- Nothing earned is taken away. After 14 days with no counted day the rank goes on hold. Five counted days in one week restore it.
- Rank is tied to effort, not the calendar. A man who misses days ranks up later.

**Safety, which rank must never cut across**
- Rank never changes a training level, a step-up, a held session or the plan.
- A breathing session held by the health check is excused, so a hold never costs a counted day.
- Snore score, CPAP readings and rank are never used to promote a training level, and no reward wording suggests reducing treatment.
- Screens that show snore results carry the app's existing limits wording.

**Avg. snore score**
- Baseline as now: the median of up to 14 early nights.
- Headline: the last 14 nights, every night counted, with at least 5 nights before it shows.
- Changed 2026-12-03 by the owner: nights tagged Drinks, Blocked nose or Slept on back are no longer set aside. They count in the average and are flagged and tallied (Progress, week summary, Log, Sleep card and the GP summary), because they are part of the picture a doctor needs.
- Improvement is recognised at 10%, 20% and the existing 33% target. A flat or worse figure earns nothing and loses nothing.

**Missions and bests**
- Three a week: count 5 days, log 6 nights, finish the week's main sessions (Full or Minimum week, whichever he is on). A held session never counts against him.
- Clearing all three earns one bonus counted day.
- Bests are tiers (Bronze to Platinum) on tongue hold, plank and trainer level. The thresholds are placeholders.

**Score**
- One number: 10 points per counted day, 20 per best tier, and 10 per 1% the avg. snore score sits below baseline, capped at the 33% target and never negative. The point values are placeholders.
- It only goes up.

**World rankings (website)**
- Opt-in only, posted by the member from the app, with a consent tick separate from sign-up. Removable at any time. An entry changes only when he posts again.
- Shows initials, country, optional city, rank and Score. Nothing else.
- Filters for country and city. All-time only. (The designs also showed an age-group filter and a current-stage view; neither was built.)

**Naming**
- Rank (not level). Bars. Prestige stars. Counted days. Score. Avg. snore score. Bests.

## Decisions made during reconciliation that the owner has not confirmed

1. Dropping "the app's colour follows the rank".
2. Stretching the ladder from 12 weeks to the 13-week Awaken stage, and tying Prestige stars to 65 counted days.
3. Counting a day on the airway routine and breathing session only.
4. Which three tags flag a night.
5. Replacing the "day streak" tile.
6. A sixth tab.
7. Removing the money-back guarantee until billing exists.
8. Capping the snore part of Score at the 33% target (it was 400 points).

## Open items

- Clinical review: the reward rules are not on any of the app's review lists yet.
- Legal review: a posted Score is derived from snoring data, so it still counts as health data. The consent wording needs checking.
- The website's draft Privacy Policy does not mention public rankings, and the website has no link to `rankings.html`.
- CPAP and mouthguard users: whether the snore part of Score should apply to them at all.
- A UK trade mark application for BREATHE STRONG (UK00004210389) exists; ownership was not confirmed.
- All names, numbers and thresholds in the designs are sample data.
