# How long things are kept

Decided by the owner on 7 December 2026. These are the periods the app applies or the owner commits to; the
Privacy Policy should state the same. Not legal advice: items marked **for a lawyer** have not been reviewed.

| What | Where it is | How long | How it ends |
|---|---|---|---|
| Overnight recordings (the 10-second clips, including the stop-and-restart ones) | On the phone only | **90 days** from the night | Removed by the app (`NightStore.pruneClips`, run whenever the nights are listed). The user can delete a whole night sooner from its page. |
| A night's scores, per-second loudness log and summary | On the phone only | Until the user deletes the night or the app | Kept so the trend, calendar and night page still work after the audio has gone. |
| The user's logs (nights, sessions, checks) | Cloud database for signed-in users; the phone for phone-only users | Until the user deletes their account or resets their data | "Delete my account" removes them from the cloud and the phone. |
| Apple Health summaries (one per night of sleep, one per day of activity) | With the user's logs: the cloud database for signed-in users, the phone for phone-only users | **About one year** (366 days) | Removed by the app each time new summaries arrive from Apple Health. If syncing stops, nothing arrives to trigger it, so older summaries stay until the account is deleted or the data is reset. Three figures (resting heart rate, breathing rate, blood oxygen) are also copied into that night's log entry and stay with the log. |
| Consent record (each acceptance of the safety terms) | Cloud collection `consents` | **7 years** from the acceptance | The app cannot edit or delete an entry. The owner deletes entries past 7 years, or on a valid request, in the Firebase console. |

## The consent record

Each entry holds: the kind of consent, its version, a fingerprint (SHA-256) of the exact text, the server time,
the phone's time, the app version, the kind of device, an anonymous install id and, for signed-in users, the
account id. It holds no name and no email address.

It is kept after the account is deleted, as proof that the person agreed. The delete-account screen says so:
"The record that you accepted the safety terms is kept for 7 years." After deletion the entry points only at a
deleted account id and an install id.

A person can ask for their entry to be removed by writing to the privacy contact, `hello@breathestrong.com.au`,
the one address used for everything including privacy requests (it is the address in the published Privacy Policy).
The owner removes it by hand in the Firebase console (Firestore Database > Data > `consents`).

## Still to do

- Deleting entries older than 7 years is manual. Nothing in the app or the database does it on a schedule yet.
- Apple Health summaries are trimmed only when new ones arrive. A user who stops syncing keeps the older ones.

## For a lawyer

- Whether Palladium Labs Pty Ltd is covered by the Privacy Act 1988: the small-business exemption does not apply
  to an organisation that provides a health service and holds health information.
- Whether 7 years is the right period for the consent record.
- What changes if people in the EU or the UK use the app, where there is a right to erasure.
