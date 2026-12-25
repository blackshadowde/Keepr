# Moving Keepr to the Rust Matrix library

Status (2026-12-25): decided. We go with **UniFFI for Dart on top of
`matrix-sdk-ffi`**, the same library and interface Element X uses. The first
trial passed on a computer; it hasn't run on a phone. The app itself still
uses the **Matrix Dart SDK** (version 21).

## What the trial showed

It's on the branch `rust-core` (`packages/keepr_matrix`, workflow "Rust core
trial"). Matrix library 0.21.0, UniFFI 0.32.

| Question | Answer |
|---|---|
| Does the Dart generator handle the whole library? | Yes, about 105,000 lines with no errors, after three fixes of ours |
| Updates coming from Rust's own threads | Crashed by design in the generator; fixed, and tested with 1,500 messages |
| Sign in, make a chat, encrypted messages both ways | Works |
| Our own fields in a message (quantum-safe layer) | Come through |
| Encrypted status and group tags (to-device) | Works, both ways are in the library |
| Order and memory over 1,500 messages | In order; memory levels off |
| Opening the chat again from disk | About 0.1 s (computer, test build) |
| Size on an arm64 phone | 28.6 MB, 14.5 MB to download (46 MB and 21 MB before leaving out the search index and other parts) |

Later we can drop the Dart SDK's database and encryption libraries (about
7 MB on the phone), which wins part of that back.

Not answered yet: speed, battery and memory on a real phone; `.aab` and
32-bit phones; iPhone.

## What "ours" means

- The Dart SDK is AGPL; the Rust library is Apache 2.0. Moving takes one
  AGPL part out.
- It does **not** make Keepr free of FluffyChat. About 35% of Keepr's Dart
  lines are still the same as FluffyChat's, and 168 of 360 files are more
  than half the same (rough count, 2026-12-25). Until those are rewritten,
  Keepr stays AGPL and keeps the credit. That's the `independent` plan, and
  it fits together with step 0 here: each screen that moves to the new layer
  gets rewritten once, for both reasons.

## What we'd gain

- Faster start and scrolling in big accounts: syncing, storage and decryption
  leave the thread that draws the app. Sliding sync loads only the chats on
  screen.
- The send queue, timeline and key backup are the same code Element X uses
  every day.
- Less work for us per protocol change.

## What it costs

- **No official Dart version.** We keep a small patch on the generator
  (`tool/uniffi-dart.patch`) and offer it to the project, so we can drop it
  one day. Each new library version means running the trial again.
- **Keepr's own code uses the Dart SDK everywhere** (Room, Event, Timeline,
  Client): 227 of 360 files. These need a layer in between first.
- **App size**: about 14.5 MB more to download, see above.
- **The web build** can't use the same setup without extra work. Plan: web
  stays on the Dart SDK until the end.

## What must not break

| Part | Risk | What to check |
|---|---|---|
| Staying signed in, keys on the phone | high | No way found to take over the phone's device itself, so it signs in as a new one. Message keys can come along: `import_room_keys` reads a key file, `import_secrets_bundle` takes the signing keys, or the key backup. Not tried yet |
| Quantum-safe layer (`vibe_pq.dart`) | high | Fields come through (tested). Still to do: open sealed messages before the timeline shows them, also in notifications |
| Encrypted status and group tags (`vibe_quiet_mail.dart`) | low | Tested, works |
| Calls (`matrix_live_kit_calls`) | medium | Call member state and key exchange |
| Notifications while closed | medium | A second process opens the same store; Rust has a cross-process lock for this |
| Nearby | none | Doesn't use Matrix |
| Two days of waiting for a connection, view once, polls, threads, pinned messages, spaces | medium | One test each |
| Servers without sliding sync | medium | Those accounts must stay on the Dart SDK. Check unredacted.org first (step 1b) |

## Steps

Each step ends with something that works; stop after any of them.

- [ ] **0. A layer in between** (useful even if we never switch). Small Dart
  classes in `lib/vibe/core/` for a chat, a message and a timeline. New
  screens use those, and old ones move over one at a time. Started from the
  home list, then the chat.
- [x] **1a. Trial on a computer** (2026-12-25, passed).
- [ ] **1b. Trial on the owner's phone**: a small test app beside Keepr
  (another app id) with sign in, chat list, open a chat, send a text.
  Measure start, scrolling, memory and a night's battery. Stop here if it
  isn't clearly better.
- [ ] **2. Read only.** Chat list and timeline from Rust behind a hidden
  switch, with its own device and store. Sending stays in Dart.
- [ ] **3. Sending**: text, replies, edits, reactions, files, the waiting
  queue, view once, hidden photos.
- [ ] **4. Encryption**: verification, key backup, the quantum-safe layer,
  encrypted status and tags.
- [ ] **5. Calls and notifications.**
- [ ] **6. Moving people over**: a new store beside the old one, history
  from the key backup, the old store kept for two releases so going back is
  possible.
- [ ] **7. Default for new sign-ins**, then for everyone. Remove the Dart SDK
  from the phone apps last.

## Rules while doing it

- Pin one released version of matrix-rust-sdk; raise it once a month and for
  every security fix.
- Two accounts of the owner's for testing, never the main one before step 6.
- Every step has a switch back.

## Sources

- matrix-rust-sdk: https://github.com/matrix-org/matrix-rust-sdk
- uniffi-dart: https://github.com/Uniffi-Dart/uniffi-dart
- its UniFFI 0.32 change: https://github.com/Uniffi-Dart/uniffi-dart/pull/149
