# World rankings: the database rule

Status: **the app and the rankings page are built. The rule below has not been published, so posting is refused and the
page shows no entries.** Only someone with access to the Firebase console can publish it.

Checked on the day this was written: a signed-out read of the `rankings` collection was refused by the live database
(permission denied).

## What it opens

One collection, `rankings`, with one document per account (the document name is the account's Firebase user id).

| Field | Meaning | Limit enforced by the rule |
|---|---|---|
| `i` | Initials | 2 or 3 capital letters |
| `c` | Country | Two-letter country code |
| `t` | City, or empty | Letters, spaces, full stops, apostrophes and hyphens; 40 characters at most |
| `r` | Rank | 0 (Iron) to 5 (Diamond) |
| `p` | Prestige stars | 0 to 400 |
| `s` | Score | 0 to 2,000,000 |
| `at` | When it was posted | Must be the server's own time |
| `v` | Format version | 1 |

- Anyone can read the collection. That is what makes it a public ranking.
- Only the signed-in owner can create, replace or delete his own document.
- No other field is accepted, so nothing else can be published by mistake.
- The rule leaves every other collection exactly as it is. It must be **added to** the existing rules, not pasted over them.

## The rule

Add this inside the existing `match /databases/{database}/documents { ... }` block:

```
match /rankings/{uid} {
  allow read: if true;
  allow delete: if request.auth != null && request.auth.uid == uid;
  allow create, update: if request.auth != null && request.auth.uid == uid
    && request.resource.data.keys().hasOnly(['v', 'i', 'c', 't', 'r', 'p', 's', 'at'])
    && request.resource.data.keys().hasAll(['v', 'i', 'c', 't', 'r', 'p', 's', 'at'])
    && request.resource.data.v == 1
    && request.resource.data.i is string && request.resource.data.i.matches('^[A-Z]{2,3}$')
    && request.resource.data.c is string && request.resource.data.c.matches('^[A-Z]{2}$')
    && request.resource.data.t is string && request.resource.data.t.matches("^[\\p{L} .'-]{0,40}$")
    && request.resource.data.r is int && request.resource.data.r >= 0 && request.resource.data.r <= 5
    && request.resource.data.p is int && request.resource.data.p >= 0 && request.resource.data.p <= 400
    && request.resource.data.s is int && request.resource.data.s >= 0 && request.resource.data.s <= 2000000
    && request.resource.data.at == request.time;
}
```

## Publishing it

1. Open the Firebase console for project `breathe-strong-a0c3a`, then Firestore Database, then Rules.
2. Add the block above inside the existing rules. Do not remove what is there.
3. Use the Rules Playground on that page to confirm a signed-out read of `rankings/anything` is allowed, and that a
   signed-out read of `users/anything` is still refused.
4. Publish.

This rule has not been run against the live database. Test it in the Rules Playground before relying on it.

## What the rule cannot do

- **It cannot check that a Score is true.** The number comes from the member's own app. Someone determined could post
  any Score within the limits. The page says entries are self-reported.
- **It cannot stop someone posting often.** There is no rate limit.
- **The document name is the account's user id**, and anyone listing the collection can see it. It is not a name or an
  email, and it does not open that account's private record, but it is the same id for as long as the entry exists.

## Before this goes public

- The Privacy Policy draft on the website does not mention public rankings. It needs a section on them.
- The consent wording on the posting screen has not had legal review. A posted Score is worked out from snoring data,
  so it still counts as health information.
- The website has no link to `rankings.html` yet. The page is served with the app, at the app's address.
