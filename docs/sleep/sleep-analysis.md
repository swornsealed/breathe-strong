# Sleep analysis in the phone app

Status: **built on a working branch.** Tests: `flutter test` in `phone-app/` (65 tests).

Nothing here has been reviewed by a clinician or a sleep professional. Section 6 lists what should be.
The recorder flags snoring by sound pattern only. It is not a medical device and makes no diagnosis.

## 1. Principle: one page per night, no settings

A night is read top to bottom: what happened, how loud, when, what it sounded like, and only then the detail.
Nothing on it is a setting. Anything most people will not need is folded under "More detail".

| Order | Section | Shown |
|---|---|---|
| 1 | Score and up to three sentences | Always |
| 2 | How loud: one bar of quiet, light, loud and very loud time | Always |
| 3 | Through the night: one line, with a flag for each kept clip | Always |
| 4 | Listen: the worst clips, with "Show all" | When clips exist |
| 5 | Snoring that stopped and restarted loudly, with recordings | Only when any were found |
| 6 | In your log | Always |
| 7 | More detail: facts, hour by hour, save and share | Folded |

The Sleep screen holds what spans nights: Record tonight, Your trend, the calendar, Your usual night, the list.

## 2. The score (version 2)

Every recorded minute is one of four levels, from the loudest flagged snore in it:

| Level | Loudest snore in the minute | Weight |
|---|---|---|
| Quiet | none | 0 |
| Light | under 15 dB above the room | 1 |
| Loud | 15 to under 25 dB | 2 |
| Very loud | 25 dB or more | 3 |

**Score = 100 × (light + 2 × loud + 3 × very loud minutes) ÷ (3 × recorded minutes).**
0 is a silent night; 100 is very loud snoring all night.

| Score | Words |
|---|---|
| under 5 | Quiet night |
| 5 to 14 | Light snoring |
| 15 to 29 | Moderate snoring |
| 30 and over | Heavy snoring |

Version 1 was the percent of minutes with any snoring, so soft and loud snoring scored the same.
Nights recorded under version 1 are rescored once from their own per-second data and sent to the log again,
so the app and the log always show one scale. `score_version` in a night's summary records which it is.

## 3. The sentences

- "Snored for 2 h 49 min of 6 h 59 min." Or, with none: "No snoring flagged in 7 h."
- "Worst between 03:22 and 04:22." The hour with the most snoring, loudness counted. Left out on a night under
  90 minutes or with under five minutes of snoring.
- "Longest quiet spell: 55 min, from 04:22." Left out when the longest spell is under 20 minutes.

## 4. Clips and "Not snoring?"

- One 10 s clip per run of snoring; at most 20 kept, half for the loudest runs and half for the longest.
- The three loudest and three longest are the night's worst: red flags, shown first.
- Each clip has "Not snoring?". Marks are kept in the night's `feedback.json` and counted on the Sleep screen.
- Marks do not yet change the detection rules. They are being collected so the 8 dB threshold can be tuned later.

## 5. Across nights

- **Your trend:** the average of the last seven nights, the change against the seven before (or against the
  first three nights when there are six to nine), a dot for each night and a line for the running average.
  Nights under two hours are left out as tests.
- **Your usual night:** for each clock hour recorded on at least two of the last 14 nights, the share of the hour
  spent snoring, loudness counted. Needs three nights.
- **What makes it worse:** already in the program's Progress screen, from the tags logged each morning. It now
  has recorder nights to work with, because scores reach the log by themselves.

## 6. Snoring that stops and restarts loudly

One rule (`phone-app/lib/analysis/pause_rule.dart`), used both while recording and when a night is read back.
A moment is counted when all of these hold:
- steady snoring beforehand: at least four snores in the previous minute;
- then silence: 10 to 90 seconds with nothing reaching the snore threshold, and at least 2.5 of the sleeper's own
  breaths (the usual gap between his snores), so slow regular snoring is not mistaken for a silence;
- nothing heard in that silence: no more than one second (after the first two) reaches 3 dB above the room. Soft,
  regular sounds there mean breathing went on without the snore, and the moment is not counted;
- then a sound, a snore or not, at least 6 dB louder than the usual snore before the silence;
- no hole in the recording during the silence.

While recording, each such moment saves ten seconds of audio (`gasp_HHMMSS.wav`): about six seconds of the
silence, the sound that ended it and three seconds after. The ten with the loudest restarts are kept. They are
listed apart from the snoring clips and are not part of the "20 clips".

The card appears only when the count is above zero. It lists each moment with its time, the length of the silence
and how much louder the restart was, with a play button where a recording exists, and always reads:

> - A phone cannot tell whether breathing stopped.
> - Listen. If you hear a gasp or choke, tell your GP.

(Nights recorded before the recordings were kept end instead with: "Been heard gasping or choking in your sleep?
Tell your GP.")

What the numbers rest on. Sleep laboratories score an apnoea when airflow falls by 90% or more for at least 10
seconds (AASM Scoring Manual); measured events average about 20 to 25 seconds and run from 10 seconds to over a
minute (MESA cohort: mean 23.9 s; a 511-patient clinic cohort: mean 25 s, interquartile range about 20 to 30 s).
The 10 to 90 second window follows from that. A microphone measures none of this: it hears sound, not airflow or
oxygen, and quiet breathing is silent to it. Published acoustic studies treat silence and loud gasps as signals
and report moderate accuracy at best. On the recorded night of 1 December 2026 the rule gives 2 moments (04:04
and 04:10, with 15 and 18 silent seconds); three other gaps were dropped because soft sounds continued through
them.

**The attention sign.** A yellow warning triangle marks the card on any night with at least one such moment, and
that night in the list. When the pattern shows on three or more of the last seven recorded nights, the Sleep screen
opens with a bordered card: "Worth telling your GP · On N of your last 7 nights, snoring stopped in silence and
restarted loudly. · A phone cannot tell whether breathing stopped. A sleep study can." It is a prompt to see a
doctor. There is deliberately no apnoea score: a number would read as a measurement the phone cannot make, and a
low one would reassure people it should not.

It is never part of the score, never called an apnoea or an event count per hour, and never used to suggest
changing treatment. The app does not label a sound as choking; the listener decides.

The quiet room is the zero for every loudness figure. The microphone's raw reading of it (for example −53 dBFS)
is kept in the exported files only and is not shown in the app.

## How a night starts, and what is never kept

1. **Settle, 15 seconds**, then **the room is measured, 10 seconds.** The user stays quiet.
2. **A chime** says the room has been measured.
3. **The quiet start, 10 minutes.** Time to talk, say goodnight and settle. Each second is marked `wait` in the log
   with no loudness against it. No audio is held, even in memory, so nothing said can reach a clip. The microphone
   stays on, because a phone that stops listening in the background is put to sleep by the system; what it hears
   is thrown away as it arrives.
4. **The room is measured again, 10 seconds.** The quieter of the two readings is used, so a voice at either one
   cannot raise the floor.
5. **Recording.** The first clip cannot reach back before this point.

**Voices.** Every clip, as it is saved, is given to the phone's own sound classifier (Apple's, on the device). If
it is 30% sure or more that the clip holds a voice (talking, whispering, shouting, laughing, singing, a
television), the clip is deleted at once and only counted (`clips_withheld_voice` in the night's summary; the
night page says how many). The threshold is low on purpose: losing a snoring clip is the acceptable mistake.
Limits: a classifier can miss a voice, so this makes a kept voice unlikely, not impossible; and Android has no
classifier yet, so there clips are not checked.

## 7. For professional review

| # | Item |
|---|---|
| A1 | The loudness levels (15 and 25 dB above the room) and the 1 : 2 : 3 weighting |
| A2 | ~~The score words and their boundaries (5, 15, 30)~~ Decided by the owner on 2026-12-02: kept as they are, no professional sign-off needed |
| A3 | Whether a phone's level above its own noise floor is a fair measure across rooms and phones |
| A4 | The stop-and-restart rule: silence length (10 to 90 s and 2.5 breaths), the four-snore lead-in, the 6 dB restart |
| A5 | **The possible-pause wording, and whether it should be shown at all before validation** |
| A6 | Whether a high count should prompt more strongly, and at what number |
| A7 | Treating recordings under two hours as tests |
| A8 | The "usual night" rule: 14 nights, two nights an hour |
| A9 | How "Not snoring?" marks should feed back into detection |
