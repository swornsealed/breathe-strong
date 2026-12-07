# Consent log: Firestore rules

Every time someone accepts the safety notes (and later, the Terms of Use and Privacy Policy), the app adds one
entry to the Firestore collection `consents`. The rules below allow **create only**: nobody can read, edit or
delete an entry from the app. You see them in the Firebase console (Firestore Database > Data > `consents`).

## Install (one minute)

1. Firebase console > **Firestore Database** > **Rules**.
2. Paste the block below **inside** `match /databases/{database}/documents { ... }`, beside the existing `users`
   and `rankings` blocks (not inside them).
3. **Publish**.

Until the rules are published, the app keeps entries queued on the phone and sends them on a later start, so
nothing is lost.

```
match /consents/{id} {
  allow create: if request.resource.data.keys().hasOnly(['kind','v','hash','uid','install','at','clientAt','app','dev'])
    && request.resource.data.kind in ['safety','terms','privacy']
    && request.resource.data.v is int && request.resource.data.v > 0 && request.resource.data.v < 1000
    && request.resource.data.hash is string && request.resource.data.hash.size() <= 64
    && request.resource.data.install is string && request.resource.data.install.size() <= 64
    && request.resource.data.at == request.time
    && request.resource.data.clientAt is string && request.resource.data.clientAt.size() <= 40
    && request.resource.data.app is string && request.resource.data.app.size() <= 40
    && request.resource.data.dev is string && request.resource.data.dev.size() <= 40
    && (request.resource.data.uid == null
        || (request.auth != null && request.resource.data.uid == request.auth.uid));
  allow read, update, delete: if false;
}
```

## What one entry holds

| Field | Meaning |
|---|---|
| `kind` | `safety` (later also `terms`, `privacy`) |
| `v` | Version accepted (`ACKV` in `index.html`); the text is in `docs/legal/safety-v<v>.md` |
| `hash` | SHA-256 of the exact text shown; matches the hash in that version's file |
| `uid` | Firebase account id for Google (later Apple) sign-in users; `null` for phone-only users |
| `install` | Random id for this install (no name or email); also kept in the user's own data |
| `at` | Time set by Google's server (can't be faked by the phone's clock) |
| `clientAt` | The phone's own time, for comparison |
| `app` | App build (`APPV`) |
| `dev` | `ios-app`, `ios-web`, `android-web` or `web` |

The same entries are also kept in the user's own data (`ackLog`) on the phone and, for account users, in their
`users` document.

## Notes

- Phone-only users write without signing in, so the rule allows creates without an account but checks every
  field. To block scripted junk entries, turn on **Firebase App Check** later.
- "Reset all data" in the app clears the user's own copy but not this log, which is the point of it.
- Say in the Privacy Policy that you keep a record of each acceptance (time, version, install id and, for
  account users, the account id) as proof of consent. The period (7 years) and how a person asks for removal are in
  `docs/legal/retention.md`.
