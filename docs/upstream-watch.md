# Upstream watch

A weekly check of what Keepr stands on (see the "Level 3: On our own" table in
`docs/INDEPENDENCE.md`): the Matrix Dart SDK, vodozemac, the Matrix spec,
This Week in Matrix, Matrix security, Element X and Element Web, Synapse,
FluffyChat and Flutter. Each item gets a decision: "Act soon", "Worth
adopting" (with the INDEPENDENCE.md level it fits) or "Just so you know".
The daily security watch (`docs/security-watch.md`) covers the urgent side.

Last checked: 2026-12-28 09:30 UTC (window 2026-12-14 to 2026-12-28; no
run on 2026-12-21)

## For the owner

- Act soon: nothing that breaks sign-in, sync, media, notifications or
  encryption, and no new security fix that applies to Keepr. Matrix 1.20
  removes access tokens in the address of a request (MSC4127); Keepr
  already sends them in the Authorization header everywhere, so nothing to
  do.
- Done since last time, on `vibe-next` only: Matrix SDK 21.0.0 with typed
  ids, Flutter 3.50.4 (has a security fix for the debugging tools), and the
  FluffyChat fixes left open on 2026-12-14 (forwarding keeps replies and
  edits, the fingerprint falls back to the PIN, pasted pictures get a name).
  `Vibe` (the release branch) is still on SDK 18 and Flutter 3.50.1, so
  none of this reaches people until the next release.
- Worth adopting (Level 0): FluffyChat 2.12.0 is out (release candidates
  up to rc2.12.1-3 seen); its notes could not be read this run. Compare its
  fixes with the 2026-12-25 "Fixes from upstream" commit (e14890ebe) before
  the next release. https://github.com/krille-chan/fluffychat/releases
- Worth adopting (Level 0): merge `vibe-next` into `independent`. It is
  still at 2026-11-20 (Flutter 3.47.9, SDK 17), now four SDK versions
  behind `vibe-next`.
- Level 0 in INDEPENDENCE.md is outdated on both branches: on `vibe-next`
  it still has Matrix SDK 17 and the `pubspec.lock` refresh unticked (SDK
  21 is in use; the lock still says matrix 10.0.1, so it is still stale),
  and neither copy lists Flutter 3.50.4.
- This run again could not read FluffyChat, the Matrix SDK, vodozemac,
  Synapse or Element repos through GitHub (only Keepr's own repo is
  allowed), and github.com pages were rate limited. To fix it, ask Claude
  in a new chat to add every repo this task needs (blackshadowde/Keepr,
  krille-chan/fluffychat, famedly/matrix-dart-sdk, matrix-org/vodozemac,
  famedly/dart-vodozemac, element-hq/synapse, element-hq/element-x-android,
  element-hq/element-x-ios, element-hq/element-web) and remake the task
  there.

## 2026-12-28

Versions Keepr uses:

- `Vibe` (2e7bd1bbe, unchanged since 2026-12-01): Flutter 3.50.1, matrix
  ^18.0.0, flutter_vodozemac ^0.10.0, flutter_local_notifications ^22.3.0.
- `vibe-next` (2f1a31578): Flutter 3.50.4, matrix ^21.0.0 (51ca96782),
  flutter_vodozemac ^0.10.0, flutter_local_notifications ^22.3.0.
  `pubspec.lock` still says matrix 10.0.1 and flutter_vodozemac 0.7.1
  (stale; builds resolve fresh).
- `independent` (76c669000, unchanged since 2026-11-20): Flutter 3.47.9,
  matrix ^17.0.0, flutter_vodozemac ^0.9.0, flutter_local_notifications
  ^22.3.3.
- `packages/keepr_pq/rust`: still no `Cargo.lock` in the repo.

Items:

- Matrix Dart SDK 21.0.0 (2026-12-19). Breaking: a poll's text may be
  empty. Fixes: Megolm sessions missing their own inbound key are renewed,
  error handling in crypto identity setup, a cached "mute all" rule no
  longer hides pushed events, own messages can be removed in read-only
  rooms, stricter key verification checks. Faster: rooms sorted only when a
  sync can change the order, old cached files cleaned once a day, Olm
  messages sent in chunks of 250. Pins Flutter 3.50.3. No 21.x point
  release yet, no security rating.
  Decision: Already adopted on `vibe-next` (51ca96782, with 20.0.0's typed
  ids). Reaches people with the next release from `Vibe`.
  https://pub.dev/packages/matrix/changelog
- vodozemac and flutter_vodozemac: no new advisory found in the window.
  The November ones (RUSTSEC-2026-0510 crash on a malformed key,
  RUSTSEC-2026-0451 and 0445 secrets left in memory) are fixed in vodozemac
  0.11.2, in flutter_vodozemac from 0.9.1 on, so Keepr's 0.10.0 has them.
  pub.dev pages for both packages could not be read this run.
  Decision: Just so you know.
  https://rustsec.org/advisories/RUSTSEC-2026-0510.html
- Matrix 1.20 (2026-12-17): eight MSCs, among them delayed events
  (MSC4140), sticky events (MSC4354) and MatrixRTC core (MSC4143). Breaking:
  access tokens may no longer be sent in the query string (MSC4127). Also,
  clients should follow redirects when reading /.well-known/matrix/client
  (MSC4402). Matrix 2.0 is expected in the first months of 2027, with
  Simplified Sliding Sync (MSC4186) accepted but not yet written into the
  spec.
  Decision: Just so you know. Keepr sends the token as a Bearer header
  (`client_download_content_extension.dart`, `call_kit_params.dart`,
  `settings_emotes.dart`; no `access_token=` anywhere in the code), and the
  SDK's `getWellknown` in `login.dart` uses the http client, which follows
  redirects. Sliding Sync and MatrixRTC are Level 3 items to watch for 2.0.
  https://matrix.org/blog/2026/12/17/matrix-v1.20-release/
- This Week in Matrix 2026-12-18 (the last of 2026; next one 2027-01-08):
  no MSC accepted, none in final comment. New: MSC4604 (buttons in
  messages), MSC4603 (server signing key versions as hashes), MSC4602
  (automatic trust on first use for cross-signing). Closed: MSC4247
  (pronouns, replaced by MSC4592) and MSC1485. MatrixRTC: Element's move is
  about 65% done, server and lk-jwt-service operators will have to change
  their setup. Nothing on sign-in deadlines, authenticated media or
  MSC4153.
  Decision: Just so you know. MSC4602 would change how Keepr shows
  unverified people if it lands; follow it.
  https://matrix.org/blog/2026/12/18/this-week-in-matrix-2026-12-18/
- Matrix blog 2026-12-24, "Matrix can be 100% metadata private" (an alpha
  experiment with mixnets) and Matrix at FOSDEM 2027: not read in full.
  Decision: Just so you know.
  https://matrix.org/blog/2026/12/24/metadata-private-matrix/
- Matrix security: no new post on matrix.org/category/security. In the Rust
  Matrix SDK (not used by Keepr today), seven advisories on 2026-12-17
  (RUSTSEC-2026-0699 to 0704): extra unverified keys in a user's identity,
  an emoji verification replaced while in progress, a server injecting its
  own master key in QR verification, a recovery key marking a server as
  verified, history shown through a verification invite, and messages sent
  unencrypted in a new room. All rated info. matrix-hookshot CVE-2026-81173
  (2026-12-08, a bot, not used).
  Decision: Just so you know for today; they matter for the Rust plan
  (`docs/rust-sdk.md`, branch `rust-core`): any Rust SDK version used must
  include these fixes. The same kinds of checks are worth a look in the
  Dart SDK's verification (21.0.0 lists "harden key verification
  validation").
  https://junglewise.com/threats/vendors/matrix-org
- Element X Android, Element X iOS, Element Web: no release found for the
  window (search only; github.com rate limited). Element started an
  engineering blog.
  Decision: Just so you know.
  https://engineering.element.io/
- Synapse: no release notes could be read; Synapse runs 75% of servers.
  Decision: Just so you know. Read the notes when GitHub access allows.
  https://github.com/element-hq/synapse/releases
- FluffyChat 2.12.0 (date not confirmed; release candidates rc2.12.0-0 to
  rc2.12.0-6 and rc2.12.1-3 also seen). Notes and commits could not be read
  (no GitHub access, pages rate limited). `vibe-next` brought over a batch
  of FluffyChat fixes on 2026-12-25 (e14890ebe: calls, pinned messages,
  verification, pasted pictures, forwarding, fingerprint fallback,
  notifications, stickers), which likely covers part of 2.12.0.
  Decision: Worth adopting, Level 0: compare 2.12.0's fix list with
  e14890ebe and bring over what's missing. Screens are under
  `lib/vibe/screens/`; search for the logic, not the path.
  https://github.com/krille-chan/fluffychat/releases/tag/rc2.12.1-3
- Flutter 3.50.4 is the newest stable (Dart 3.14.4). Security: the web and
  VM service debugging tools (dwds, dds, devtools_shared, sse) now check
  Host, Origin and Sec-Fetch-Site headers (flutter/198472). Also Android
  Vulkan GPU memory growth with a platform view. 3.50.3 brought Dart
  3.14.3, a false Gradle incompatibility report and VoiceOver freezes.
  Decision: Already adopted on `vibe-next` (`.tool_versions.yaml`). The
  security fix only affects developer machines while debugging, not the
  app. `independent` is still on 3.47.9.
  https://flutter.googlesource.com/mirrors/flutter/+show/HEAD/CHANGELOG.md
- Other direct dependencies (pub and Rust): GitHub advisories could not be
  queried; no new pub advisory found by search.
  Decision: Just so you know.

## 2026-12-14

Versions Keepr uses (unchanged since 2026-12-07):

- `Vibe` (2e7bd1bbe) and `vibe-next` (d38b8cb4e, only security watch notes
  since last week): Flutter 3.50.1, matrix ^18.0.0, flutter_vodozemac
  ^0.10.0, flutter_local_notifications ^22.3.0. `pubspec.lock` is stale.
- `independent` (76c669000): Flutter 3.47.9, matrix ^17.0.0,
  flutter_vodozemac ^0.9.0, flutter_local_notifications ^22.3.3.

Items:

- Matrix Dart SDK 20.0.0 (2026-12-08). Breaking: typed Matrix IDs in the
  generated API (on top of 19.0.0's typed IDs). Fixes: a preview never
  downloads more than the size it claims; "can request history" no longer
  says yes when the only event is the room's creation. New: video
  thumbnails made for already-sent videos that have none. Pins Dart 3.14.2
  and Flutter 3.50.2. No vodozemac change, no security rating.
  Decision: Worth adopting, Level 0, together with 19.0.0 as one move from
  18 to 20, as its own step with a test APK. Touches `pubspec.yaml`,
  `pubspec.lock` and wherever IDs are strings across `lib/vibe/` and
  `lib/utils/`. Keepr's own link previews ask the server
  (`getUrlPreviewAuthed` in `vibe_link_preview.dart`), so the preview size
  fix is in the SDK's downloads, not Keepr's code.
  https://pub.dev/packages/matrix/changelog
- Matrix Dart SDK 19.0.0 (2026-12-04): as written on 2026-12-07; no 19.x
  point release followed.
  Decision: Folded into the move to 20 above.
- vodozemac and flutter_vodozemac: no new release or advisory found.
  Decision: Just so you know.
- Matrix spec, This Week in Matrix 2026-12-11: no MSC accepted, none in
  final comment, no new spec version. New proposals: MSC4600 (invites must
  carry the remote server's signature), MSC4599 (safety for free-form
  profile fields), MSC4598 (how the Foundation will rate client and server
  coverage of the spec). Closed: MSC3879 (trusted key forwards). Nothing on
  sign-in, authenticated media, sync or MSC4153.
  Decision: Just so you know. MSC4598 may later decide how Keepr is listed
  as a client; MSC4599 matters if Keepr shows more profile fields (pronouns,
  MSC4592 from last week).
  https://matrix.org/blog/2026/12/11/this-week-in-matrix-2026-12-11/
- Calls in the same post: Element Call 0.30.0 and 0.30.1 get LiveKit tokens
  through the client-server API (stable MSC4195); lk-jwt-service 0.11.0
  must run as an application service and refuses remote publishing by
  default; 0.10.1 carries a security fix (no details).
  Decision: Just so you know. Keepr's calls don't use Element Call or
  LiveKit.
- Matrix security: no new post since 2026-02-18 (vodozemac analysis).
  Decision: Just so you know.
  https://matrix.org/category/security/
- Element X Android 26.12.0 (2026-12-03): stable release; notes could not
  be read. CVE-2026-55080 (published 2026-12-09, medium): an older Element X
  Android crashed on a malformed sign-in (OIDC) redirect sent by another
  app or a website; fixed in 26.06.2.
  Decision: Just so you know. Keepr has no sign-in redirect link of that
  kind: `keepr://login?hs=…&token=…` is only read from a scanned QR code
  (`vibe_qr_sign_in.dart`, `login.dart`), and checks scheme and host first.
  Worth keeping in mind if OAuth sign-in comes (Level 3).
  https://osv.dev/vulnerability/CVE-2026-55080
- Element X iOS and Element Web: no release found for the window (search
  only).
  Decision: Just so you know.
- Synapse: no release notes could be read (1.167.0 not confirmed final), no
  client-facing deprecation found.
  Decision: Just so you know. Read the notes when GitHub access allows.
  https://github.com/element-hq/synapse/releases
- FluffyChat: no release after 2.11.6 found; a mirror shows only a
  translations merge as the newest commit. Commits for the week not
  checked (no access). Last week's three fixes are still not in Keepr
  (see "For the owner").
  Decision: Just so you know (not checked: commits).
  https://github.com/krille-chan/fluffychat/commits/main
- Flutter 3.50.2 (tagged 2026-12-04, Dart 3.14.2) is still the newest
  stable. Its fixes: flutter_tools strips credentials, query and fragment
  from git remote URLs (also `FLUTTER_GIT_URL`); a Windows image decode
  crash; an iOS crash from message handlers after the engine is destroyed;
  Linux rendering lockups; a macOS build error; web tests not re-downloading
  assets; gen-l10n imports for apps on the separate `material_ui` package.
  Decision: Worth adopting, Level 0. `.tool_versions.yaml` and
  `snap/snapcraft.yaml` on `vibe-next`, then a Keepr check; the Matrix SDK
  20 move needs it anyway.
  https://startdebugging.net/2026/12/flutter-3-50-2-strips-git-credentials-and-fixes-windows-image-crash/
- Other direct dependencies (pub and Rust): GitHub advisories could not be
  queried; the daily security watch found nothing critical or high through
  2026-12-12. `packages/keepr_pq/rust/Cargo.lock` is still not in the repo.
  Decision: Just so you know.

## 2026-12-07

Versions Keepr uses:

- `Vibe` (2e7bd1bbe) and `vibe-next` (d71505dc8): Flutter 3.50.1, matrix
  ^18.0.0, flutter_vodozemac ^0.10.0, flutter_local_notifications ^22.3.0.
  `pubspec.lock` is stale (matrix 10.0.1, flutter_vodozemac 0.7.1).
- `independent` (76c669000, unchanged since 2026-11-20): Flutter 3.47.9,
  matrix 17.0.0, flutter_vodozemac 0.9.1, flutter_local_notifications
  22.3.3 (pinned).
- `packages/keepr_pq/rust`: libcrux-ml-kem =0.0.11, aes-gcm 0.10, hkdf
  0.12, sha2 0.10, tract-onnx 0.23, tokenizers 0.21. Still no `Cargo.lock`
  in the repo.

Items:

- Matrix Dart SDK 19.0.0 (2026-12-04). Breaking: IDs and aliases become
  typed (`RoomId`, `EventId`, `UserId`, `DeviceId`, `RoomAlias`). Fixes:
  one sync loop after `abortSync`, the access token expiry cleared with the
  session, event power levels merged with the server defaults instead of
  replacing them. No security rating.
  Decision: Worth adopting, Level 0, but as its own step with a test APK:
  it touches most of `lib/vibe/` and `lib/utils/` where IDs are strings
  (`pubspec.yaml`, `pubspec.lock`). Better done on `independent` after the
  merge from `vibe-next`.
  https://pub.dev/packages/matrix/changelog
- Matrix Dart SDK 18.0.1 (2026-12-01): a push no longer overwrites the
  room name; dehydrated devices are kept while the master key isn't
  verified yet.
  Decision: Just so you know. `^18.0.0` and the unpinned lock file mean the
  next build gets it.
  https://pub.dev/packages/matrix/changelog
- vodozemac and flutter_vodozemac: no new release or advisory found in the
  window. The last ones remain RUSTSEC-2026-0445 (weaker wiping of secrets
  from memory in 0.11.0 and 0.11.1) and RUSTSEC-2026-0510, both fixed in
  vodozemac 0.11.2; flutter_vodozemac 0.10.0, which Keepr uses, came after.
  Decision: Just so you know.
  https://osv.dev/vulnerability/RUSTSEC-2026-0445
- Matrix spec, This Week in Matrix 2026-12-04: no MSC accepted and none in
  final comment. New proposals: MSC4591 (formatted room names), MSC4592
  (pronouns in profiles), MSC4593 (allowed OAuth response modes), MSC4594
  (transaction ID order in QR sign-in sessions), MSC4595 (SFU publishing),
  MSC4596 (selective ignores), MSC4597 (post-quantum hybrid server signing
  keys). Closed: MSC3971 (sharing image packs), MSC4086, MSC4447, MSC3751.
  No new spec version, no client deadlines, nothing on MSC4153.
  Decision: Just so you know. MSC4597 is server-to-server, not the same as
  Keepr's own post-quantum layer (`vibe_pq.dart`), but worth following.
  https://matrix.org/blog/2026/12/04/this-week-in-matrix-2026-12-04/
- Homeservers in the same post: continuwuity v26.11.0 removed the old
  unauthenticated media endpoints completely and turns off unstable
  features by default.
  Decision: Just so you know. The Matrix SDK already fetches media the
  authenticated way when the server supports it; a Keepr user on
  continuwuity is where a missing picture would show first.
- Matrix security: no new post or advisory found (search only). Fractal
  mentions a run of its own advisories, without details.
  Decision: Just so you know.
  https://matrix.org/category/security/
- Element X Android/iOS and Element Web: no new release found for the
  window (search only). Element is bringing shared emoji and sticker packs
  (MSC2545) to its apps.
  Decision: Just so you know. MSC2545 is already on the Level 3 list.
- Synapse 1.166.0 (2026-11-24) and 1.167.0rc1 (2026-12-01): their notes
  could not be read this run. No client-facing deprecation found by search.
  Decision: Just so you know. Read the notes next week.
  https://github.com/element-hq/synapse/releases
- FluffyChat: no release after 2.11.6 found. 29 commits on 2026-12-01 and
  2026-12-02 (list from a public upstream-sync issue, diffs not read).
  Checked in Keepr by logic:
  - "do not forward message relations" and "do not forward relations from
    image viewer": not in Keepr. `forwardEventsAction` passes
    `event.content.copy()` and the image viewer passes `content` to
    `ContentShareItem` with `m.relates_to` intact.
    Decision: Worth adopting, Level 0 (later Level 2 when the chat screen
    is Keepr's own). Touches `lib/vibe/screens/chat/chat.dart`,
    `lib/vibe/screens/image_viewer/image_viewer.dart`, or once in
    `lib/widgets/share_scaffold_dialog.dart`.
  - "fall back to PIN on biometric errors": not in Keepr.
    `AppLock.unlockWithBiometrics` calls `authenticate` without try/catch.
    Decision: Worth adopting, Level 0. Touches `lib/widgets/app_lock.dart`
    and `lib/widgets/lock_screen.dart`.
  - "pasted images are sent as nameless files": not in Keepr
    (`XFile.fromData(image)` in `sendImageFromClipBoard`).
    Decision: Worth adopting, Level 0. Touches `chat.dart`.
  - Not checked against Keepr (diffs not read): do not connect call after
    hangup; join calls without camera; SAS emoji used before loaded; range
    error inserting a suggestion without a cursor (Keepr's
    `insertSuggestion` in `input_bar.dart` reads `selection.baseOffset`
    without a check, so likely the same); ignore push for an unavailable
    event; do not block app start on a MediaKit error; check mounted before
    scrolling to an event or animating a message in; duplicated search
    results when switching tabs; stretched spinner on the lock screen;
    UnifiedPush distributor button; animated voice message icons; several
    "don't report" changes to their error reporter (Keepr has none).
    Decision: Worth adopting, Level 0, one by one once the diffs can be
    read (calls: `lib/vibe/vibe_call.dart` and the call screen; push:
    the push helper; verification: the key verification screen).
  https://github.com/krille-chan/fluffychat/commits/main
- Flutter 3.50.2 (2026-12-05, Dart 3.14.2): hotfix release; its list of
  fixes could not be read.
  Decision: Worth adopting, Level 0. `.tool_versions.yaml` and
  `snap/snapcraft.yaml` on `vibe-next`, then a Keepr check.
  https://flutterreleases.com/release/3.50.2/
- Other direct dependencies (pub and Rust): GitHub advisories could not be
  queried; the daily security watch found nothing critical or high through
  2026-12-05.
  Decision: Just so you know.

## 2026-11-30

Versions Keepr uses:

- `Vibe`: Flutter 3.47.9, matrix ^18.0.0, flutter_vodozemac ^0.10.0,
  flutter_local_notifications ^22.3.0. `pubspec.lock` is stale (matrix
  10.0.1).
- `vibe-next`: as `Vibe`, but Flutter 3.50.1.
- `independent`: Flutter 3.47.9, matrix 17.0.0, flutter_vodozemac 0.9.1,
  flutter_local_notifications 22.3.3 (pinned in its `pubspec.lock`).

Items:

- Matrix Dart SDK 18.0.0 (2026-11-25, release PR #2582): moves to vodozemac
  0.10.0 (apps need the 0.10 native library), retries a backup key request
  once the backup changes, and carries 17.1.0's fixes (call encryption keys
  kept out of logs, undecryptable messages keep their content so they
  decrypt when the key arrives). Nothing newer found.
  Decision: Just so you know. Already on `vibe-next` and `Vibe`
  (685498735); `independent` needs the merge (Level 0).
  https://github.com/famedly/matrix-dart-sdk/pull/2582
- vodozemac and flutter_vodozemac: no new release or advisory found after
  RUSTSEC-2026-0510 (fixed in vodozemac 0.11.2 / flutter_vodozemac 0.9.1).
  flutter_vodozemac 0.10.0, which Keepr now uses, came after that fix.
  Decision: Just so you know.
  https://rustsec.org/advisories/RUSTSEC-2026-0510.html
- Matrix spec, This Week in Matrix 2026-11-27: MSC4576 (LiveKit data only
  with audio or video) and MSC4437 (replace the whole profile at once) were
  accepted. New proposals: MSC4588 (recovery key storage uses exactly 256
  bit keys), MSC4587 (less re-entering of the password when uploading
  cross-signing keys), MSC4586 (keep link preview pictures). No new spec
  version, no client deadlines, nothing on sign-in, authenticated media,
  sync or MSC4153.
  Decision: Just so you know. MSC4587 and MSC4588 would matter for the
  "Unlock your older messages" and recovery key screens
  (`restore_bootstrap_view.dart`, `store_recovery_key_view.dart`) once
  accepted and in the Dart SDK; MSC4586 for `vibe_link_preview.dart`.
  https://matrix.org/blog/2026/11/27/this-week-in-matrix-2026-11-27/
- Element Call 0.29.0 (in the same post): background effects and a new
  `m.livekit` transport prefix. Element X iOS: custom emoji, multi-account
  still in progress.
  Decision: Just so you know. Keepr's calls don't use Element Call.
- Matrix security: no new posts or advisories found by search.
  Decision: Just so you know.
  https://matrix.org/category/security/
- Element X Android and Element Web: no new release found for the window
  (search only).
  Decision: Just so you know.
- Synapse 1.166.0 is out as a final release (deployment tools updated to it
  during the week); its notes could not be read. No client-facing
  deprecation found.
  Decision: Just so you know. Read the notes next week.
  https://github.com/element-hq/synapse/releases
- FluffyChat: no release after 2.11.6. Commits not checked (no access).
  Decision: Just so you know (not checked: commits).
  https://github.com/krille-chan/fluffychat/releases
- Flutter 3.50.1 (Dart 3.14.0) is still the newest stable; it fixed a
  3.50.0 problem where Android builds dropped assets whose names start with
  a dot or underscore.
  Decision: Worth adopting, Level 0. Done on `vibe-next`; `Vibe` gets it
  with the next release, `independent` with the merge.
  https://www.flutterreleases.com/release/3.50.1/
- Other direct dependencies (pub and Rust): GitHub advisories and OSV could
  not be queried; the daily security watch found nothing critical or high
  through 2026-11-28. `packages/keepr_pq/rust/Cargo.lock` is still not in
  the repo.
  Decision: Just so you know.

## 2026-11-23

Versions Keepr uses:

- `Vibe` and `vibe-next`: Flutter 3.47.9, matrix ^16.0.4,
  flutter_vodozemac ^0.9.0 (builds get 0.9.1), flutter_local_notifications
  ^22.3.0. `pubspec.lock` there is stale (builds pick versions fresh).
- `independent`: matrix ^17.0.0 and flutter_local_notifications ^22.3.3,
  both pinned in its `pubspec.lock`; Flutter 3.47.9.

Items:

- Matrix Dart SDK 17.0.0 (2026-11-18). A recovery key description missing
  its check values (MAC or IV) was taken as matching any key; now fixed.
  Breaking: `Room.states` is read-only. No newer release yet.
  Decision: Worth adopting, Level 0. Already on `independent` (f1e8c6e3a,
  ab759769d); `Vibe` and `vibe-next` are still on 16.0.4. Touches
  `pubspec.yaml`, `pubspec.lock`.
  https://github.com/famedly/matrix-dart-sdk/releases/tag/v17.0.0
- vodozemac and flutter_vodozemac: no new release or advisory found since
  RUSTSEC-2026-0510 (2026-11-12, fixed in 0.11.2 / flutter_vodozemac 0.9.1,
  which Keepr's builds already use).
  Decision: Just so you know.
  https://rustsec.org/advisories/RUSTSEC-2026-0510.html
- Matrix spec: no new version after v1.19 found. This Week in Matrix
  2026-11-20: MSC4388 (secure channel for signing in with a QR code, the last
  piece of MSC4108) and MSC4492 (pagination tokens work in both directions)
  were accepted; MSC4437 (replace the whole profile at once) and MSC4576
  (LiveKit data only with audio or video) entered final comment; new
  proposals MSC4582, MSC4583, MSC4584 (soft-ignoring people). The week
  before, MSC4581 (alt text for media) was proposed.
  Decision: Worth adopting later, Level 3: QR sign-in (MSC4108 with
  MSC4388) once the Dart SDK supports it, alongside OAuth sign-in; it would
  touch the login screens (`lib/vibe/screens/` login). Nothing else needs
  Keepr to change now.
  https://matrix.org/category/this-week-in-matrix/atom.xml
- Matrix security: no new posts found by search. The matrix.org security
  page couldn't be read this run.
  Decision: Just so you know (check again next week).
  https://matrix.org/category/security/
- Element X Android 26.11.1 (pre-release, 2026-11-17): app migrations run
  before restoring a session, also when started by a push; a workaround for
  duplicate one-time keys after login; custom timeline font size;
  multi-account work; reworked recovery setup. No security fixes or MSC4153
  changes.
  Decision: Just so you know. The duplicate one-time key issue is in their
  Rust SDK, not the Dart SDK Keepr uses.
  https://github.com/element-hq/element-x-android/releases/tag/v26.11.1
- Element X iOS and Element Web: nothing new found for the window (search
  only; iOS has multi-account behind a flag per This Week in Matrix).
  Decision: Just so you know.
- Synapse 1.166.0rc1 (2026-11-17): a release candidate; notes not read.
  1.165.0 (2026-11-10) answers media HEAD requests without reading the file
  and allows post-quantum TLS key exchange (X25519MLKEM768). No deprecation
  that clients must follow was found.
  Decision: Just so you know. Read 1.166.0's notes when it's final.
  https://releasealert.dev/github/element-hq/synapse
- FluffyChat 2.11.6 (merged 2026-11-19, PR #3995): release version bump
  only; its one code fix (removing a reaction) is already in Keepr per
  INDEPENDENCE.md. No newer release found. FluffyChat commits since
  2026-11-16 could not be read (no GitHub access to that repo), so fixes
  after 2.11.6 are not checked.
  Decision: Just so you know (not checked: commits).
  https://github.com/krille-chan/fluffychat/pull/3995
- Flutter 3.50.1 (2026-11-20, Dart 3.14.0) is the newest stable; Keepr is
  on 3.47.9 (the Matrix Dart SDK also pins 3.47.9). Seen on Shorebird's
  version page; confirm on flutter.dev before moving.
  Decision: Worth adopting, Level 0 (not listed there yet). Touches
  `.tool_versions.yaml`, `snap/snapcraft.yaml`, the workflows' Flutter
  version, and possibly code for breaking changes.
  https://docs.shorebird.dev/getting-started/flutter-version/
- Other direct dependencies (pub and Rust): GitHub advisories and OSV could
  not be queried this run; the daily security watch found nothing for
  Keepr's packages through 2026-11-22. `packages/keepr_pq/rust/Cargo.lock`
  is not in the repo, so Rust versions can't be checked.
  Decision: Just so you know.
