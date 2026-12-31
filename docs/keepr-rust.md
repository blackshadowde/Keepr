# Keepr on Rust, and free of FluffyChat: one roadmap

Branch: `keepr-rust` (from `vibe-next`, 2026-12-25). One app, no second one:
this branch *is* the next Keepr. Trial results and risks: `docs/rust-sdk.md`.
This replaces the "Steps" there and the open boxes in `docs/INDEPENDENCE.md`.

## The idea: write each screen once

Two jobs touch the same files: 227 of 360 files use the old Matrix library,
and about 14,100 of 40,000 lines still match FluffyChat's (rough count). So a
screen isn't converted and later rewritten. It's written new, once:

1. Describe what the screen does today, in plain words (every button, state
   and edge case). That list is the test.
2. Write it new from the list, on Keepr's own layer (`lib/core/`), which
   talks to Rust. Keepr's own design stays as it is.
3. Go through the list on a test build.
4. Delete the old file in the same step.

`lib/core/` is the only place that knows about the Rust library. No screen
imports it directly, so the engine could be changed again without touching
screens.

## The two branches

- `vibe-next` / `Vibe`: today's Keepr. Fixes, security updates and releases
  go on there until step 9. No big new features, so the two don't drift.
- `keepr-rust`: this work. `vibe-next` is merged in after every step.
- Test APKs from `keepr-rust` install over Keepr. They keep their own store
  beside the old one and never touch it. Until step 8 passes they are for a
  test account, not the main one.

## Steps

Each ends with Keepr check, the two-account test, a test APK (when the owner
asks) and the list checked on a phone. "FC" is FluffyChat lines that go.

- [ ] **1. Foundation.** *Built 2026-12-25, being tried on the owner's phone
  (see "Step 1, as built").* The Rust library built once, kept, and put in the
  APK; safe connections and the system proxy on Android; `lib/core/`
  (account, chat, message, timeline, send); sign in with a password; keys in
  the phone's secure storage.
  *Done when:* a test APK signs in to `unredacted.org` and shows the chats
  as a plain list. **Decision point:** start, scrolling, memory and battery
  against today's Keepr. Not better: we stop here and lose little.
- [ ] **2. Home.** *Built 2026-12-26 beside today's home (see "Step 2, as
  built"); the owner tried it on his phone in 3.1.187: smooth.* Chats, filters, unread, search, spaces and communities,
  invites, add chat. FC about 700.
- [ ] **3. Reading a chat.** *Built 2026-12-26 (see "Step 3, part
  one, as built"); to be tried on the owner's phone.* Timeline, all message types, replies, reactions,
  threads, pinned, seen by, typing, view once, hidden photos, stacks, the
  photo viewer, search in a chat, and opening quantum-safe messages.
  FC about 1,900.
- [ ] **4. Writing.** *Built 2026-12-26 (see "Step 4, part one" and "part two").*
  Text box, sending and waiting for a connection, edits,
  photos, files, voice, polls, stickers, location, disappearing messages,
  Bujji. FC about 2,000. *From here test builds are usable every day.*
- [x] **5. Account and keys.** *Begun 2026-12-27 (see "Step 5, so far").* Sign in, create account, QR sign-in, older
  messages, verifying, devices, password, encrypted status and group tags.
  FC about 950.
- [ ] **6. Notifications.** *Begun 2026-12-28 (see "Step 6").* Push, replies from the notification, sounds,
  rules, opening encrypted messages while Keepr is closed. FC about 600.
- [ ] **7. Calls.** *Begun 2026-12-29 (see "Step 7").* Voice, video, group calls, call keys. FC about 730.
- [ ] **8. The rest, then moving people over.** *Begun 2026-12-29 (see "Step 8, so far").* Chat details, members,
  permissions, settings, dialogs, helpers, the start file. FC about 4,000,
  plus leftovers inside Keepr's own files. Then the move: message keys,
  settings, drafts and waiting messages from the old store, on copies first.
- [ ] **9. Release.** Beta for a few people, then everyone. The old store is
  kept for two releases. After that the old library is removed, and
  `keepr-rust` becomes `vibe-next`.

## What Rust has, and what we add ourselves

Read from the generated bindings (library 0.21.0), 2026-12-25.

| Needed | In the library |
|---|---|
| Chats, timeline, replies, reactions, polls, threads, pins, files, voice, location, live location, typing, seen, drafts | yes |
| Spaces, public rooms, search people, invites, knocking, permissions, room emoji packs | yes |
| Verification, recovery key, key backup, moving message keys | yes |
| Push while closed, push rules, opening the notification's message | yes |
| Our own message fields, room state, to-device, account data | yes, tested except account data |
| Presence and status, URL previews | yes |
| Calls | the server side pieces (LiveKit token, sticky and delayed events); the call itself stays LiveKit's Flutter library plus our own code |
| Create account, device list (rename, remove), change password, email | **no**: a small `lib/core/server_api.dart` of ours asks the server directly |
| Two accounts signed in at once | one library client per account: ours to manage |
| Safe connections on Android | needs a start-up call from Kotlin with the app's context |
| Web | **no** Dart way yet |

## Decisions (the plan goes with these unless the owner says otherwise)

1. **Web** stays on today's Keepr and gets fixes only. There's no Dart way to
   run this library in a browser yet.
2. **iPhone** follows after step 9; Android first.
3. **Servers without the new sync** can't be used with the new Keepr. Check
   `unredacted.org` in step 1; if it lacks it, everything stops there.
4. **32-bit phones** stay on the last old version.

## Licence

Keepr stays AGPL with FluffyChat's credit during all of this. Writing new
files from a description, not from the old file, is what makes them ours.
Whether the licence can change at the end is a question for a lawyer, with
every contributor and package checked first.

## Rules on this branch

- One screen per commit; the old file goes in the same commit.
- Nothing is dropped quietly: what doesn't move is written here.
- The library version is pinned (`packages/keepr_matrix/tool/versions.env`);
  raised once per step and for every security fix.
- The two-account test grows with every step (threads, files, verification…).

## Step 1, as built

- `lib/core/`: `core_library` (starts it), `core_account` (sign in, reopen,
  sign out), `core_chats` (the list), `core_messages` (one chat),
  `core_words` (what a message is), `core_problem` (errors), `core_phone`
  (Android's part; the others know nothing of Flutter).
- Android: `org/matrix/rustsdk/Android.kt` starts the library,
  `org/rustls/platformverifier/` checks certificates (from
  rustls-platform-verifier, same version as the library's; raise together).
- The database is encrypted; its key and the sign-in are in the phone's
  secure storage (`keepr.core.account`). Files: `core/` in the app's folder.
- The library's logs are off: they'd hold who talks to whom.
- One callback of the library wants an answer back
  (`ClientSessionDelegate`): never set it, it would crash. Sign-ins that
  renew themselves (OAuth) need a small Rust piece of ours first: step 5.
- `lib/vibe/vibe_core_trial.dart`: the page to try it (About, five taps on
  the version). Goes when the home moves over in step 2.
- Checked by "Rust core": two accounts on a real server through `lib/core/`
  (`test/core_test.dart`): wrong password, no server, invites, messages,
  unread, pausing, opening offline, writing offline, sign-out leaving
  nothing behind.
- Test APK: 3.1.185 (release run 185, not published, 133 MB; 3.1.184 from
  `vibe-next` is 104 MB). It has everything 3.1.184 has.
- Test APK: 3.1.186 (release run 186, 2026-12-26, not published) replaces it.
- `unredacted.org` has the newer sync (checked 2026-12-26).
- 3.1.185 couldn't connect to any server: certificates that name only a
  revoked list (at a plain http address, which Keepr doesn't allow) counted as
  revoked. `CertificateVerifier.kt` now refuses only really revoked ones; the
  change is marked "Keepr". So a revoked list is never downloaded, the same as
  in today's Keepr. Keep the change when raising the library.
- "Rust core on Android" (`tools/core_android/`) runs a release build on an
  emulator: real servers must be reached, bad certificates refused. Run it
  for every change to the library or to Android's part.
- On the owner's phone (vivo X300, 2026-12-26, 3.1.186): ready in 87 ms,
  chats shown in 109 ms, 24 MB more memory. The first sign-in took 20 s; the
  page now shows how long each part of it takes.
- The same phone on 3.1.187 with the new home: today's engine ready in
  194 ms, the new one in 172 ms, chats shown in 205 ms, 93 MB more memory
  (both engines run at once; look at it again when the old one is gone).
- Still open: a night's battery.

## Step 2, as built

- **Beside, not instead.** The new home opens from the same place as the
  trial (About, five taps on the version). Today's home stays until steps 3
  and 4 are done: swapping it now would leave people with chats they can't
  read or write properly. The old files go then, not in this step.
- `lib/core/`: `core_chats` (now also pinned, muted, archived, marked unread,
  who invited you, the other person; and with `spaces: true` the spaces),
  `core_inside` (which chats live in which space, and what's in a space),
  `core_directory` (public groups and spaces of a server), and in
  `core_account` everything a tap does (accept, leave, pin, mute, archive,
  mark read, quick reply, find people, new chat / group / space / channel,
  join, ask to join, members).
- `lib/vibe/home/`: `core_home` (title, filters, pins, list),
  `core_home_rows`, `core_chat_sheet` (hold a chat, archive, locked chats),
  `core_space`, `core_start` (+ page, find someone, new group or space,
  public places), `core_parts`. Written new from today's behaviour.
- The archive is Matrix's own "low priority" mark now, so other apps know it
  too. Today's Keepr uses its own mark (`chat.keepr.archived`); step 8 moves
  it over. Until then the two don't see each other's archive.
- A space's "only admins write here" is set after making it: given at
  creation it replaces the list of admins, and the creator is locked out.
- The library's own helper for putting a chat in a space fails right after
  the chat is made; `addToSpace` sends the same thing directly.
- Checked by "Rust core" (two accounts, all of the above on a real server,
  more than 50 chats) and `test/core_home_test.dart` (the screens with
  made-up chats; its pictures are in the check's log as `SHOT` lines).

## Unlocking, taken from step 5 (2026-12-26)

- A device that isn't verified gets no message keys, not even for new
  messages: today's Keepr only gives them to verified devices
  (`shareKeysWith`, `crossVerified`). So nothing encrypted could be read on
  the new engine, and step 3 couldn't be tried.
- `lib/core/core_keys.dart`: `locked`, `unlock` (recovery key or passphrase;
  it verifies this device and opens the backup), `create` (a new account's
  key). `lib/vibe/home/core_unlock.dart`: the row on top of the chats and its
  pane; a key kept on the phone is filled in.
- Still step 5: confirming on the other device instead of the key, starting
  over, the key file.
- Before step 4 is done: the new engine gives its own messages' keys to all
  of a person's devices, today's Keepr only to verified ones. It has to be as
  strict (`roomKeyRecipientStrategy`), which only works once unlocked.

## Step 3, part one, as built (2026-12-26)

- `lib/core/`: `core_message.dart` (one message, every kind), `CoreMessages`
  with `CoreView` (chat, one thread, around an old message, pinned),
  `core_room.dart` (typing, pinned, who people are, threads),
  `CoreAccount.media` / `mediaFile`. Tested against a real server.
- `lib/vibe/chat/`: `core_chat.dart` (the page; also a thread),
  `core_message_row.dart` (cards, replies, reactions, polls, photo stacks,
  notes; `CorePlaced.place` works out the runs once per change),
  `core_rich_text.dart`, `core_media.dart` (pictures, voice, files),
  `core_viewer.dart`, `core_typing.dart`, `core_chat_top.dart` (island, pinned
  bar, jump button, unread line), `core_chat_panes.dart`.
- The list is two halves round a middle: what comes while you read older
  messages goes below, so nothing moves; back at the newest they're one again.
- Tests with pictures: `test/core_chat_test.dart`.
- A plain text box stays until step 4; it can answer a message and quote.

### Part two (2026-12-26)

- The hold menu is `VibeDropMenu` (`lib/vibe/vibe_drop_menu.dart`), shared
  with today's chat; `_hold` in `core_chat.dart` lists the actions. Notices
  are the shared `VibeNotices`. The new engine doesn't say yet when someone's
  device isn't verified.
- Search (`CoreSearchIsland`, `_look` in `core_chat.dart`): on this phone,
  loading further back until something fits.
- `core_once.dart`: view once and hidden photos. A view-once message is
  `CoreKind.once` everywhere; only the page that opens it reads `secret`. A
  hidden photo isn't loaded until it's tapped.
- Quantum-safe: `CoreMessages.opener` (`VibePq.openKept`) opens messages
  whose chat key today's Keepr has saved on this phone. Getting new chat keys
  and sending come in step 4: this device needs its own signed key first.
- `core_link_preview.dart`, `core_map_card.dart`, `core_wall.dart` (drawn,
  your photo, music), swiping to answer (`VibeSwipeReply`).
- The library has a second small patch (`tool/sdk-room-list.patch`): the
  chat list gets a mark instead of the words of a view-once or quantum-safe
  message.

## Step 4, part one, as built (2026-12-26)

- `lib/core/core_writing.dart`: `CoreWriting` (formatting, mentions, marks)
  and `CoreOutgoing` (a file ready to send). `CoreMessages`: `send` (also
  answers), `edit`, `sendFile`, `poll`, `endPoll`, `place`, `sticker`,
  `forward`, `again`, `drop`. Files wait in the library's own queue without a
  connection, like words do.
- `lib/vibe/chat/`: `core_text_box.dart` (the box; `CoreDraft` is what's
  being answered or changed), `core_write.dart` (formatting and mentions),
  `core_files.dart` (smaller photos and videos, voice; `CoreFileChoice`),
  `core_emoji_panel.dart`, `core_forward.dart`.
- Shared with today's Keepr, now without ties to an engine: the + sheet
  (`VibeAttachHost`), contacts (`VibeContactHost`), the poll and location
  pages, the recorder, the strip of waiting files and its preview.
- Keys as strict as today (`CoreAccount.strict`): once this device is
  confirmed the account is opened again with the identity-based strategy.
  Before that, nothing could be sent with it.
- Tests: writing in `test/core_chat_test.dart`, sending every kind and the
  strict keys in `test/core_test.dart`.

## Step 4, part two, as built (2026-12-26)

- The library has more of our own in it now (`tool/sdk-room-list.patch`):
  the list brings Keepr's room state (`chat.keepr.disappearing`,
  `chat.keepr.pq_key`), marks are on messages from the moment they're sent,
  answers can carry marks, new events of every chat, signing and checking
  with device keys, the devices of a person, one event as JSON.
- `lib/core/`: `core_news.dart` (`CoreNews`, `CoreState`, `CoreDevice`);
  `CoreAccount`: `news`, `post`, `look`, `remove`, `states` / `setState`,
  `devices`, `signed` / `checkSigned`, `fileOf`, `typing`; `CoreRoom.states`
  and `maySet`; `CoreMessages.sendWhole`. Someone who read up to something
  that isn't shown has read the message above it.
- `lib/vibe/chat/`: `core_pq.dart` (the quantum-safe layer: `publish`, `on`,
  `missing`, `send`, `edit`, `say`, `opener`), `core_upkeep.dart` (while an
  account is open: view-once deletion, send later, disappearing messages,
  live location's way out), `core_big_files.dart`, `core_buddy.dart`.
- Shared, without ties to an engine: Bujji's row (`BuddyChat`, with
  `BuddyChatToday` and `CoreBuddyChat`), `VibeEffects.pickOption`, send
  later's sheets, disappearing messages' sheet, part cards, live location
  (`VibeLiveChat`, `VibeLive.others`), the live map (`VibeLiveSource`).
- The quantum-safe keys never got through before, on either engine: a state
  key may not begin with "@" unless it's just your own id. It's
  `device|user` now, also on `vibe-next`. Both sides need the new version.
- The server test "Keepr's own" goes through all of it with two accounts.
- Not yet: Bujji doesn't know who comes online or about others' live
  locations, and doesn't show on the other side (step 5, with the statuses);
  forwarding into a quantum-safe chat goes out without the layer; a new chat
  key needs a connection (without one the message goes out as before); a
  place that isn't live opens in the phone's map app.

## Step 5, so far (2026-12-27)

- `lib/core/core_server.dart`: what the library can't do (sign-ins, their
  names, signing them out, the password), asked from the server directly.
  Servers with their own account page answer `CoreTrouble.elsewhere`; Keepr
  then opens that page.
- `lib/core/core_confirm.dart`: two devices make sure of each other. The
  question from another device comes up by itself (`_hear` in
  `vibe_core_trial.dart`). The pictures are drawn by the phone, not fetched.
- `lib/vibe/home/core_devices.dart`, `core_confirm_pane.dart`: in the home's
  three dots.
- Checked by "Rust core" with two sign-ins of one account on a real server,
  and `test/core_home_test.dart`. Not tried on a phone.
- `lib/core/core_status.dart` (`CoreStatuses`): the same encrypted messages as
  `VibeStatus` / `VibeQuietMail`, so both engines understand each other;
  whatever else is in a status (song, living portrait) is kept as it came.
  Who may see it follows today's setting (`mayShow`). "Rust core" checks it
  between two accounts.
- `lib/vibe/home/core_me.dart`: the profile, laid out like today's page.
- 2026-12-28, all checked by "Rust core" and the picture tests, none of it
  tried on a phone:
  - `core_tags.dart` (`CoreTags`), `core_quiet.dart`: group tags, the same
    messages as `VibeMemberTags`. A tag is asked for when its person is first
    seen. Not taken over: tags that very old versions left readable in the
    member event.
  - `CorePerson.role`; `core_tag_chips.dart` draws roles and tags by names.
  - `core_me.dart`: name colours, the pill, group tag, living portrait,
    Connections. `VibeConnections.join` / `leave`: an account on the new
    engine says what you play, beside today's.
  - `core_person.dart` (`CorePersonPane`): someone's page. Not there yet:
    "Member since" (step 8).
  - Confirming a person: `CoreConfirmPane.ask`, `CoreAccount.trust` and
    `strangers`, `core_shield.dart` in the header. Two things had to change:
    the library's answers waited for the other sync's long poll (our patch,
    `send_outgoing_verifications`), and the chat it goes through has to be
    followed (`_near`), since the list only gets each chat's newest message.
  - `core_recovery.dart`, `CoreKeys.recovery` / `create` / `change` /
    `startOver`. On servers with their own account page starting over isn't
    possible from Keepr yet (`CoreTrouble.elsewhere`).
- 2026-12-28, second round:
  - `core_sign_up.dart` (`CoreSignUp`, `CoreSignUpAsks`): a new account, step
    by step as the server asks. Tested against a server that asks for nothing;
    invite code, email, terms and web steps are only tested with made-up
    answers.
  - `core_first.dart`, `core_first_asks.dart`: the first page, in today's
    look. `CoreDoors` is what it needs from the engine. The trial page uses
    it. Left out: Restore backup (it reads today's engine's own export) and
    the list of all public servers.
  - `CoreAccount.throughBrowser`: the server's own page (OAuth, or the older
    kind). `_Renewed` keeps a renewed access for the next start;
    `CoreServer` has the library renew it when it ran out. `startOver` can
    be approved on the server's page. None of these three is tried against
    a real server with such a page (matrix.org has one): needs a phone.
  - `CoreAccount.loginCode` / `signInWithCode`, `VibeQrShowPage(make:)`: the
    same codes as today's Keepr. The server has to allow it.
  - `core_key_file.dart`, `CoreKeys.save` / `read`: key files, the usual
    format, so today's apps read them too.
- 2026-12-28, third round (checked by "Rust core" and the picture tests, not
  tried on a phone):
  - `core_security.dart` (`CoreSecurityPage`, `CoreBlockedPage`,
    `CoreEmailPage`): recovery key, key file and password moved here from the
    three dots. Adding an email is only tested with made-up answers: the test
    server sends no mail. What belongs to the phone alone (app lock,
    screenshots, sharing keys with, dehydrated device) stays in today's
    Settings until step 8.
  - `core_notify.dart`, `CoreRule`, `CoreAccount.rules` / `setRules` /
    `dropRule`: the same rules as today's page. Sounds, hidden content and how
    they arrive come with step 6, All rules with step 8.
  - `CoreAccount.end`: closing the account, then `signOut` cleans the phone.
  - `VibeDatePill` takes the time of a row now, so both engines use it.
    `BujjiToday` is on the home.
- 2026-12-28, fourth round (same checks, not tried on a phone). Step 5 is done:
  - Who's online (`core_online.dart`, `core_dot.dart`): the new kind of sync
    brings nobody's presence and tells nobody yours. So Keepr asks for the
    people on the screen once a minute (`CoreServer.online`), and says you're
    there every 25 s while it's in front (`CoreServer.here`). The server only
    tells about people you share a chat with. To watch: what this costs in
    battery.
  - `CoreAccount.strictly` (`AppSettings.vibeStrictNew`): a new chat with one
    person gets its encryption setting before its first message. It waits up
    to 5 s for the server to send it back.
  - `CoreAccount.threads`: a chat's threads without opening it, for the
    space's Threads tab. It shows the server's list, today's only the ones
    opened on this phone.
  - `CoreUpkeep._sharing` feeds the home's line about live sharing. What Bujji
    says about it (started, close by, check-ins) comes with step 6, since it
    also notifies.
  - Tablets: `CoreSettingsList` takes the chats' place, pages with an id that
    begins with `CorePanes.settings` have no Back there (`VibeNoBack`).

## Step 6: notifications

How it works today: Direct connection (the default) keeps the app's own
connection open behind a small service; Built-in goes through ntfy.sh,
UnifiedPush through another app. All three end in `push_helper.dart`.

1. [x] **While Keepr runs** (2026-12-28). `CoreAccount.notices` is what the
   account's own rules let through (`core_notice.dart`). `CoreNotices` decides
   whether it's shown, `CoreBell` shows it. With Direct connection or Built-in
   on, `CoreAccount.stay` keeps the connection when Keepr is left; otherwise it
   stops as before (`pause`).
   - A message that can't be read yet is looked up again (`notice`), then the
     quantum-safe layer is taken off, for about 6 seconds in all; after that it
     says "New message".
   - Not shown: a chat that's on the screen, messages from before Keepr was
     opened, muted chats (the rules), edits and reactions.
   - Locked chats and "hide content" only say "New message".
   - Reply and Mark as read. With Keepr closed, an answer waits with the
     messages to be sent later (`VibeSendLater`) and the notification says so.
   - Payload `keepr-core|chat|message|account`; today's handler asks
     `CoreNotices.answered` first.
2. [x] **Bujji on live locations and check-ins** (2026-12-28):
   `BujjiLive.hears`, `BujjiPlace`.
3. [x] **With its screens closed** (2026-12-29). `CoreHold.it` holds the
   account: its page enters and leaves, `wake` opens it 5 s after Keepr starts
   and after a restart of the phone (`vibe-boot`). Only for someone signed in
   there, and only with Direct connection or Built-in on; otherwise it closes
   with its page as before. After a restart, what came while Keepr was off is
   told about too, unless it was read elsewhere (`chat.keepr.core_alive` is
   when Keepr last ran). Two engines run side by side for people who try it:
   it costs battery until the move.
   - [ ] UnifiedPush, and Android having ended Keepr: `pushTo` and `notice` are
     ready, but both engines would share one endpoint, and its messages don't
     say whose they are. With the move (step 8), when there's one engine.
4. [x] The peek above the text box (2026-12-29): `CorePeekBar`, drawn by
   today's `VibePeekTile`. In a chat, a message from another one peeks in
   instead of notifying.
   - [ ] The chat's shortcut (Android's conversation style) and the unread
     number on the icon: also with the move. Shortcuts keep names of chats
     after signing out, and today's engine sets the same number.
5. [ ] Calls: only "Calling you" for now; ringing comes with step 7.

To know: the list brings each chat's newest message only, so of several that
came in during a gap, the last one notifies. Tried on a computer and against a
real server, not on a phone.

## Step 7: calls

Sound and picture stay on LiveKit, as today. Only the Matrix side is new.

1. [x] **The Matrix side** (2026-12-29, two accounts on a real server):
   `lib/core/core_calls.dart`, `CoreAccount.calls`.
   - `CoreCallSeat`: who is in a call (`org.matrix.msc3401.call.member`).
     `sit`, `leave`, `seats`; a seat runs out after 4 hours, so the screen has
     to `sit` again every hour.
   - `CoreCallKey`, `share`, `keys`: everyone's key for their sound and
     picture, encrypted to exactly the devices in the call. One is only taken
     when it came encrypted from the device it is for.
   - `CoreCallRing`: when there's a new key. At once when someone leaves; when
     someone comes, unless the last is younger than 15 s.
   - `ring`: one person's phone rings, a group gets "Started a call".
   - `places` and `pass`: the call servers and the way in. Not tried: the test
     server has none.
2. [x] The call page (2026-12-31), written new in `lib/vibe/call/`:
   `core_line.dart` (LiveKit), `core_talk.dart` (a call from start to end),
   `core_call_page.dart` (`CoreCallWindow.open`, the page, `CoreCallStrip` with
   Join). Used when a call goes on in the chat, or when "Calls through your
   server" is on and the server has a place for calls; else the link as before.
   Tested with made-up people (`test/core_talk_test.dart`), **not with a real
   call yet**: that needs two phones and a server with calls.
   - Left out on purpose: raising a hand, choosing among several cameras or
     microphones, and the page before joining.
3. [ ] Ringing over the lock screen (callkit), also with Keepr closed.
4. [x] Members of a group can't join calls until an admin allows it
   (Permissions, "Join calls": servers set it to Moderators).
   `CoreAccount.openCalls` allows it, unless it was set by hand (2026-12-29,
   on a real server). The call page has to ask for it before `sit`.

## Step 8, so far

- [x] A group's or space's own page (2026-12-29): `lib/vibe/home/core_group.dart`
  (`CoreGroupPage`, `CoreMembers`, `CoreInvite`, `CoreLawsPage`), from the ⋯ of
  a chat or space. `CoreLaws` (`lib/core/core_laws.dart`) reads and changes the
  permissions: never above your own, and from room version 12 on whoever made
  it is Owner.
  - Left out on purpose: guests, room versions and upgrades, more than one
    address, history settings (today's "Technical" part).
- [x] What was shared in a chat (2026-12-29): `lib/vibe/chat/core_shared.dart`,
  on `CoreView.media`, `files`, `links` and `voice` (the library sorts them,
  threads included) and `VibeStarred`. Covered photos and what opens once stay
  out.
- [x] A picture for a new group or space, on the page that makes it
  (2026-12-29).
- [x] Making and changing sticker packs, yours and a group's (2026-12-30):
  `lib/core/core_packs.dart`, `lib/vibe/home/core_packs_page.dart`,
  `CoreAccount.packs`. The library only asked servers for packs under the new
  name (`m.room.image_pack`); the patch adds the one everybody uses so far
  (`im.ponies.room_emotes`). Changes go back under the name a pack had.
    `:name:` in what you write becomes the picture (`CoreTray.emoji`), and a
    Sticker.ly link can be imported (not tried with a real one).
- [x] Customisation and chat settings (2026-12-30): `core_style.dart`. The
  wallpaper page is shared: `VibeWallHost` says where the photo is kept.
  Chats settings only show what the new chats follow.
- [x] Delete group (`CoreAccount.endGroup`, 2026-12-30, on a real server).

## Tried by the owner (2026-12-31, 3.1.190)

Ready in 76 ms (today's engine 686 ms), 7 MB of memory, encrypting and reading
fine. What he found, and what changed since:

- **The app's own look was missing** where it was a stopgap: the dots open your
  profile again (with your Keepr ID and Settings on it), and Settings is
  today's page (`core_settings.dart`, phone and tablet).
- **Small stutters.** Three things were drawn far too often:
  - The chat built every row again with each tick or message. `_body` in
    `core_chat.dart` keeps the rows; `CorePlaced.same` says which changed.
    Whatever isn't a message (settings, names, group tags) empties `_built`.
  - `CoreMessages._work` made opened and answering messages anew each time,
    decrypting the quantum-safe ones again. They're kept (`_kept`).
  - The home was drawn again under an open chat. Now it rests (`_drawn`).
  Not measured on a phone yet: About, five taps on the version, Frame timing
  graph.

## Small works (2026-12-31)

All checked by Keepr check, and storage by "Rust core" on a real server. Not
tried on a phone.

- [x] Docked chat: `lib/vibe/chat/core_dock.dart`. `CoreDock` knows the open
  chats and which one waits; `CoreDockEdge` is the strip, under a chat's text
  box and at the foot of the home. `openCoreChat` goes back to a chat that's
  still open below instead of opening it twice. Phones only.
  `VibeSwipe.pulled` says a page closed because it was pulled down.
- [x] Swiping left on the home: `_pull` and `_let` in `core_home.dart`. The
  chat lies in the overlay until it's in place, then the same page becomes a
  route (`_InPlace`): pushing a route takes the finger away from the page.
- [x] Storage: `core_storage.dart`, `CoreAccount.stored`, `keepMedia`,
  `emptyMedia`. The library's own limits (400 MB, 60 days, no file over 20 MB)
  held until now; `CoreHold` sets ours whenever an account opens.
- [x] Start-up animation: it played already, its switch was missing.
- [x] Shared FluffyChat helpers of up to 70 lines that the new engine uses are
  written anew, same names and places (`test/helpers_test.dart`): sizes, key
  groups, people's colours, picking files, sharing, the wallpaper's account
  data, `MaxWidthBody`, `CustomScrollBehavior`; `color_value.dart` is gone.
  `vibe_starred.dart` never had any FluffyChat code (compared with 2.12.0).
  The other small ones serve only today's screens and go with them.

## Middle-sized works (2026-12-31)

Checked by Keepr check; backups and voice channels also on a real server. Not
tried on a phone.

- [x] Backups: `lib/core/core_backup.dart` reads every chat (and its threads)
  into the shape today's Keepr writes. The page is today's
  (`VibeBackupPage(from:)`). By hand only: the automatic ones share one file
  and one clock with today's engine, so two accounts would write over each
  other. They change over with the move (`VibeBackup.maybeAuto`).
- [x] Nearby: it never touched Matrix, so its pages are the same; now also in
  Settings. Still to be tried on two real phones, as before.
- [x] Voice channels: rooms of the type `org.matrix.msc3417.call`
  (`CorePlaceRoom.voice`). The library can't make one (`CoreServer.newRoom`
  does) and reported it as an ordinary room; our patch (`room_preview.rs`)
  changes that. They open as chats, as today; talking in them comes with the
  call page.
- [x] Call cards: `VibeCallTile`, shared by both engines. Calls through a link
  (today's default) work here now: `VibeCallHost` says who you are and sends
  the message, `coreCall` opens today's call window. A call notifies as
  "Calling you", it doesn't ring yet (step 7.3). Needs two phones.
- [x] Shared pieces written anew, same names and places
  (`test/dialogs_test.dart`): the questions in `lib/widgets/adaptive_dialogs/`
  (not `user_dialog` and `public_room_dialog`, which go with today's screens),
  `future_loading_dialog.dart`, `date_time_extension.dart`. They're Material
  on iPhone too. The settings' style (`vibe_settings_style.dart`) has no
  FluffyChat code in it.
- Still FluffyChat's among what the new engine uses: `app_lock.dart`,
  `url_launcher.dart`, `platform_infos.dart`, `setting_keys.dart`,
  `themes.dart`, `theme_builder.dart`, `routes.dart`, `qr_code_viewer.dart`,
  `blur_hash.dart`, `markdown_context_builder.dart`, `ogg_opus_remuxer.dart`,
  `custom_image_resizer.dart`, parts of `vibe_message.dart`.

## Moving people over: the plan (2026-12-30, nothing of it is built)

The aim: after an update Keepr opens as before, with every message readable,
and nobody types a password if it can be helped. Today's store is never
changed or deleted by the move, only read.

**The one real choice: a new device or the same one.** The new library can't
take over the old one's device keys. Transplanting them would need our own
change deep in the library, and a mistake there breaks reading for others too.
So the new engine signs in as a *new device*, today's vouches for it, and
only then signs itself out. Others see no warning, as the new device is
confirmed by the same person.

1. **Sign in.** Today's Keepr asks the server for a one-time code
   (`generateLoginToken`, as the QR sign-in does) and the new engine signs in
   with it. Many servers have that switched off or ask for the password: then
   the person signs in once more, on a page that says why.
2. **Confirm.** Today's Keepr has the keys to confirm devices once unlocked:
   it signs the new one, then hands over the secrets the new one asks for.
   Not unlocked: the usual unlock page.
3. **Message keys.** Read from the old store and written into a key file with
   a random password, in the app's private folder, read in by the new engine
   (`importRoomKeys`), deleted at once. Writing such a file needs AES, which
   no package of Keepr's offers in Dart: a small one has to be added, or it's
   done in the Rust library. Then both counts are compared: fewer
   on the new side stops the move. This is needed even with a key backup, as
   some keys may never have got there.
4. **What's only on the phone.**
   - Settings, drafts, hidden and starred messages, themes, fonts, sounds:
     both engines read the same ones already. Nothing to do.
   - Archived chats: from Keepr's own mark to the one the new home uses.
   - Messages still waiting: sent by today's Keepr before the move; if that
     doesn't work within a minute, the move waits for the next start.
   - Quantum-safe keys: stay in the same place; the new device needs a pair of
     its own, and the others' Keepr has to see it first.
5. **Switch.** Notifications move to the new device (`pushTo`), then the old
   one's end. A mark says the new engine is the one to start.
6. **Afterwards.** Today's device is signed out only after a week without
   trouble, its store deleted two releases later. Until then "Go back" is
   possible: the mark is all that changes.

**If it stops half way** (no connection, phone off): each step is marked when
done and safe to do twice. Until step 5 today's Keepr goes on as if nothing
had happened.

**How it's tried, in this order:** a made-up old store on the test server
(both libraries run there); a copy of the owner's test account on his phone,
never his main one; a few people in a beta; then everyone.

**For the owner to decide:** whether signing in once more is fine where the
server gives no code, and who tries the beta.

## Tablets, as built (2026-12-26)

The owner's pick from the canvas ("Keepr on tablets", A). Not tried on a
tablet yet.

- `lib/vibe/home/core_panes.dart`: `CorePanes` holds the home (left) and a
  Navigator (right). Two panes from 700 x 560 logical px; the list is 360 wide,
  290 below 1000. On a phone it's only the home and pages open over it as
  before. Open every page with `openCorePage` (chats: `openCoreChat`): it finds
  the right place by itself. Pages other than chats keep to 560 px.
- Pages on the right get a `MediaQuery` the size of their pane, so
  `MediaQuery.sizeOf` means the pane there.
- `lib/vibe/chat/core_side.dart`: what opens beside a chat (`CoreSide`:
  details, threads, one thread, search). From 840 px of pane it has its own
  column of 340; below that it slides over the chat and the list is dimmed.
  Messages, island and text box keep to a middle column of 760 (`_column`).
- The hold menu places itself by the message's row, not by the screen.
- Search on an upright tablet is the island, as on a phone.
- Not there yet: Files and Links in the details (step 8), Call buttons (step 7).

## Moved and dropped (update this)

Nothing dropped. From the home and the chat, moved to a later step:

- Step 7: a card for calls that don't go through a link.
- Step 8: the archive's old mark.
- Step 8: the
  notification "… has a new typing indicator" (the offer in the chat is there).
- Glass (2026-12-31, from `vibe-next`): pages here use `VibeLight.page` and
  `VibeLight.card` too; the right side and a chat's side wrap theirs in
  `VibePageLight`.
- In since 2026-12-30: own typing indicators (`CoreTypingStyle`, room state
  `chat.keepr.typing` as today, asked for in the library's patch), text stickers
  (`VibeTextStickerRow`, shared with today's bar), saving to the gallery
  (`VibeMediaSaver.came` from `CoreUpkeep`), GIFs that stand still
  (`CoreStill`), tap to load in low data mode (`CoreWaits`), and pictures that
  are stickers (`CoreMessage._isSticker`).
