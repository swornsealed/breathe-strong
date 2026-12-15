# Garmin watch link: the database rule

Status: **the link rule was published by the owner on 15 December 2026 and linking worked on a real watch. The `plan` part below ("Do it on my watch") is not yet published.**

Checked on a local copy of the database (Firebase emulator), 38 checks, all passed.

## What it opens

Two collections.

**`watch/{key}`** — one per linked watch. The key is 24 random letters and digits, made by the program and known only to the program and the watch.

- Only the signed-in owner can create, read or delete his link.
- Under it, `done` holds notes from the watch. Anyone holding the key can **add** a note; nobody but the owner can read or delete them.
- A note is `s` (one of `hello`, `imt`, `routine`, `sing`) and, for a session, `d` (a date like `2026-12-15`). No other field is accepted.
- Once the owner deletes the link (Unlink), notes for that key are refused.
- Also under it, `plan/next` is what the program leaves when he taps **Do it on my watch**: `s` (the session), `t` (when, in seconds) and `m` (his reps, hold and rest for the ten airway moves). Only the owner can write it; anyone holding the key can read that one document.

**`watchpair/{code}`** — the four-digit code shown while linking.

- Only a signed-in owner can create one, only for his own key, and only lasting under 15 minutes.
- Anyone can read one code by its number while it is live. That is how the watch, which has no sign-in, learns the key. Codes cannot be listed.
- A live code cannot be overwritten; an expired one can be reused.

## What the rule cannot do

- A four-digit code can be guessed. Someone who guessed a live code in its ten minutes would get that key and could add false "session done" notes to that one account. He could not read anything. Unlinking stops it.
- It does not limit how many notes a key holder can add.

## The rule

This sits inside `match /databases/{database}/documents { ... }`, **beside** the `users` block, not inside it. Add it; do not paste it over the existing rules.

```
match /watch/{key} {
  allow create: if request.auth != null && key.matches('^[a-z0-9]{24}$')
    && request.resource.data.keys().hasOnly(['uid']) && request.resource.data.uid == request.auth.uid;
  allow get, delete: if request.auth != null && resource.data.uid == request.auth.uid;

  match /done/{id} {
    allow create: if exists(/databases/$(database)/documents/watch/$(key))
      && request.resource.data.keys().hasOnly(['s', 'd'])
      && request.resource.data.s is string
      && (request.resource.data.s == 'hello'
          || (request.resource.data.s in ['imt', 'routine', 'sing']
              && request.resource.data.d is string
              && request.resource.data.d.matches('^[0-9]{4}-[0-9]{2}-[0-9]{2}$')));
    allow read, delete: if request.auth != null
      && get(/databases/$(database)/documents/watch/$(key)).data.uid == request.auth.uid;
  }

  match /plan/{id} {
    allow get: if id == 'next';
    allow delete: if request.auth != null
      && get(/databases/$(database)/documents/watch/$(key)).data.uid == request.auth.uid;
    allow create, update: if id == 'next' && request.auth != null
      && get(/databases/$(database)/documents/watch/$(key)).data.uid == request.auth.uid
      && request.resource.data.keys().hasOnly(['s', 't', 'm']) && request.resource.data.keys().hasAll(['s', 't', 'm'])
      && request.resource.data.s in ['imt', 'routine', 'sing']
      && request.resource.data.t is int
      && request.resource.data.m is string && request.resource.data.m.size() <= 300;
  }
}

match /watchpair/{code} {
  function pairOk() {
    return request.auth != null && code.matches('^[0-9]{4}$')
      && request.resource.data.keys().hasOnly(['k', 'exp']) && request.resource.data.keys().hasAll(['k', 'exp'])
      && request.resource.data.k is string && request.resource.data.k.matches('^[a-z0-9]{24}$')
      && get(/databases/$(database)/documents/watch/$(request.resource.data.k)).data.uid == request.auth.uid
      && request.resource.data.exp is timestamp
      && request.resource.data.exp > request.time
      && request.resource.data.exp < request.time + duration.value(15, 'm');
  }
  allow get: if resource.data.exp > request.time;
  allow create: if pairOk();
  allow update: if pairOk() && resource.data.exp < request.time;
}
```
