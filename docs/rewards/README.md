# Reward system

Status: **design only. Nothing here is built, and none of it has had clinical or legal review.**

The designs were first drawn without sight of the app. They have now been redrawn to fit it: its 52-week stages,
its training levels, its tabs, its snore score and tags, and its look. This file records how the two fit together.

## What is in this folder

- `designs/screens/`: an image of each of the nine screens. Start here.
- `designs/canvas-source/`: the design source files. They need the design canvas to open.
- `research-report.md` and `research-notes/`: the market research on what rewards work for men over 50.
  The report was written before the designs and before the app was read. Where it differs from this file, this file wins.

## The screens

| # | Screen | Kind | What it shows |
|---|---|---|---|
| 1 | Home | Existing screen, changed | Rank card, avg. snore score, days-counted tile, a missions link |
| 2 | Log last night | Existing screen, changed | Tags first, and a notice when a night is set aside |
| 3 | Progress | Existing screen, changed | Weekly chart on clean nights, marks at 10%, 20% and the 33% target |
| 4 | Missions | New tab | Rank, Score, three weekly missions, personal bests, the Post button |
| 5 | Rank ladder | New screen | Six ranks, Prestige stars, the rules |
| 6 | Week summary | New screen | One week's numbers, with a link to the existing GP visit summary |
| 7 | Opt in to post | New screen | Preview of the public entry and a separate consent tick |
| 8 | How rank fits the program | Explainer | Ranks and stars against the four stages |
| 9 | Website rankings | New page, for the website | Initials, place, rank and Score |

## How it fits the existing app

| Design idea | What the app already has | How they are reconciled |
|---|---|---|
| "Levels" Iron to Diamond | Training levels (Foundation, Standard, Advanced), airway routine levels 1 and 2, trainer levels 1 to 12 | The reward ladder is called **rank**, never level |
| A 12-week programme | 52 weeks in four 13-week stages | Six ranks span Awaken. Each later stage is about one Prestige star |
| "Training day" | Four daily items in `done`: `imt`, `routine`, `main`, `evening` | A **counted day** is `routine` and `imt` both done. Main sessions and the evening routine do not affect rank |
| Day streak that never resets | Home's "day streak" tile resets to zero | The tile becomes "days counted" out of the last 30 |
| Snore score from a built-in recorder | Score is copied from SnoreLab into the Log; a built-in recorder is marked "soon" | No recording screen. Tags are logged with the score, as now |
| Bedtime tags | Seven tags on the Log, used for the triggers insight | Same tags. Drinks, Blocked nose and Slept on back also set the night aside |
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
- Headline: the last 14 nights, clean nights only, with at least 5 clean nights before it shows.
- A night is set aside when tagged Drinks, Blocked nose or Slept on back. It still counts as logged and costs nothing.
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
- Filters for place and age group. An all-time view and a current-stage view.

**Naming**
- Rank (not level). Bars. Prestige stars. Counted days. Score. Avg. snore score. Bests.

## What building it would touch

- Home: the rank card, the third tile, the missions link.
- Log: tag order and the set-aside notice.
- `stats()` and the Progress chart: the 14-night clean window and the marks.
- Navigation: a sixth tab.
- New screens: Missions, Rank ladder, Week summary, Opt in to post.
- Saved data: counted days, rank, bests and Score can be worked out from what is already stored (`done`, `nights`, `checks`, `imtLevel`). Only the rankings opt-in and the last posted entry are new.
- The website: the rankings page, and somewhere to hold posted entries. Neither exists yet.

## Decisions made during reconciliation that the owner has not confirmed

1. Dropping "the app's colour follows the rank".
2. Stretching the ladder from 12 weeks to the 13-week Awaken stage, and tying Prestige stars to 65 counted days.
3. Counting a day on the airway routine and breathing session only.
4. Which three tags set a night aside.
5. Replacing the "day streak" tile.
6. A sixth tab.
7. Removing the money-back guarantee until billing exists.
8. Capping the snore part of Score at the 33% target (it was 400 points).

## Open items

- Clinical review: the reward rules are not on any of the app's review lists yet.
- Legal review: a posted Score is derived from snoring data, so it still counts as health data. The consent wording needs checking.
- CPAP and mouthguard users: whether the snore part of Score should apply to them at all.
- A UK trade mark application for BREATHE STRONG (UK00004210389) exists; ownership was not confirmed.
- All names, numbers and thresholds in the designs are sample data.
