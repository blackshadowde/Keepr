# Moving Keepr to the Rust Matrix library

Status: a plan (2026-12-25). Nothing here is built yet.

Today Keepr talks to Matrix through the **Matrix Dart SDK** (version 21), with
its encryption done by vodozemac (Rust). The idea is to use
**matrix-rust-sdk** instead, the library Element X is built on.

## The short answer

Worth it, but as a slow swap behind a switch, not a rewrite. First a two week
trial (step 1) that decides go or no-go. Until then the Dart SDK stays and is
kept up to date.

## What we'd gain

- Faster start and scrolling in big accounts: syncing, storage and decryption
  leave the thread that draws the app. Sliding sync loads only the chats on
  screen.
- The send queue, timeline and key backup are the same code Element X uses
  every day.
- Less work for us per protocol change.

## What it costs

- **No official Dart version.** The project ships bindings for Kotlin and
  Swift (`matrix-sdk-ffi`, made with UniFFI). For Dart there are two ways:

  | Way | Good | Bad |
  |---|---|---|
  | A. flutter_rust_bridge, our own thin Rust layer | mature, streams and async work well, we expose only what Keepr needs | we write and keep the layer |
  | B. UniFFI for Dart on top of `matrix-sdk-ffi` | whole API at once, follows Element's releases | the Dart generator is young; other projects run their own fork of it |

  Pick: **A**. Keepr already builds a Rust package (`packages/keepr_pq`), so
  the build side is known.
- **Keepr's own code uses the Dart SDK everywhere** (Room, Event, Timeline,
  Client). These need a layer in between first.
- **App size**: expect several MB more per phone type. Measure in step 1.
- **The web build** can't use the same setup without extra work. Plan: web
  stays on the Dart SDK until the end.

## What must not break

| Part | Risk | What to check |
|---|---|---|
| Staying signed in, keys on the phone | high | Can the Rust side read our vodozemac account and sessions? If not: sign in as a new device and restore from the key backup |
| Quantum-safe layer (`vibe_pq.dart`) | high | It wraps message content before sending and after decrypting; the Rust timeline must let us do both |
| Encrypted status and group tags (`vibe_quiet_mail.dart`) | high | Needs our own encrypted to-device messages, sending and receiving |
| Calls (`matrix_live_kit_calls`) | medium | Call member state and key exchange |
| Notifications while closed | medium | A second process opens the same store; Rust has a cross-process lock for this |
| Nearby | none | Doesn't use Matrix |
| Two days of waiting for a connection, view once, polls, threads, pinned messages, spaces | medium | One test each |
| Servers without sliding sync | medium | Those accounts must stay on the Dart SDK |

## Steps

Each step ends with something that works; stop after any of them.

- [ ] **0. A layer in between** (useful even if we never switch). Small Dart
  classes in `lib/vibe/core/` for a chat, a message and a timeline. New
  screens use those, and old ones move over one at a time. Started from the
  home list, then the chat.
- [ ] **1. Trial, about two weeks.** `packages/keepr_matrix` with
  flutter_rust_bridge: sign in, chat list, open a chat, send a text. In a
  test APK beside the real app (another app id). Measure start time, memory,
  scrolling, battery overnight and APK size on the owner's phone.
  **Go** if starting or scrolling is clearly better, size grows by less than
  about 15 MB, and to-device messages plus raw event content are reachable.
  **No-go** otherwise: keep steps 0 and the Dart SDK.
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
- flutter_rust_bridge: https://github.com/fzyzcjy/flutter_rust_bridge
