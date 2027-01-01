# Keepr: notes for whoever picks up the work

Read this first, whether you're an AI assistant (Claude in any plan, Claude
Code, another chatbot) or a person. It holds what the owner wants, how the
code is laid out, how to build and release, and where things stand.
Keep it current: after finishing something, update "Where things stand".

## What Keepr is

- A Matrix chat app in Flutter, forked from FluffyChat and long since its own
  app. Earlier name: Vibe. Code still uses the `Vibe…` prefix (`VibeMessage`,
  `lib/vibe/…`, `vibe-*.yml`); keep it, don't rename.
- Android 10 and newer is the main target. Also an unsigned iPhone build
  (installed through AltStore) and a web build on GitHub Pages.
- Repo: `blackshadowde/Keepr` (public). Website: `get-keepr/get-keepr.github.io`.
- Branches: `Vibe` = releases, `vibe-next` = work in progress. Work on
  `vibe-next`; move `Vibe` forward only when the owner says to release.
- Bujji is the typing buddy: a small character above the text box that
  reacts, carries tools and answers `@bujji …`. Everything Bujji does is on
  the phone: no AI and nothing sent anywhere. The name is fixed.

## The owner's rules (always follow)

1. Commits are authored by the owner (`blackshadowde`) only. No
   "Co-Authored-By", no AI or tool credit lines in commits or notes.
2. Never commit or upload signing secrets or keystores
   (VIBE_SIGNING_SECRETS.txt, HYPR_SIGNING_SECRETS.txt, hypr.jks, key.jks).
   Keep TG_API_HASH secret. Don't put the owner's email in files.
3. Change only what's needed. Never rewrite a whole file; new files are fine.
   Check before and after every change that nothing else breaks.
4. No sea or sailor words in the app (for example "Offline mode", not
   "Sea mode").
5. Changelogs and release notes describe features on their own; never compare
   to other apps ("like Telegram", "Discord-style").
6. No emojis in the app's own UI: use `KeeprIcons`. (Emojis people
   send are fine.)
7. A UI revamp gets mockups first, and they must look good; build after the
   owner approves.
8. Don't start builds unless asked. Test APKs come from `vibe-next` through
   the "Keepr build" workflow and are never published. Release only when the
   owner asks.
9. Every change gets a line in `CHANGELOG.md` under today's date heading
   (`## YYYY-MM-DD`), ending with the commit link:
   `([abc123def](https://github.com/blackshadowde/keepr/commit/abc123def))`.
10. Code comments are short, in plain words, about what the person using the
    app sees and why.
11. Android 10+ only: no workarounds for older Android.

## Where the code is

```
lib/vibe/                      Keepr's own code (most work happens here)
  vibe_message.dart            a message: one card per run, picture nested
                               beside the newest, time inside; VibeCards,
                               VibeBubblePainter, VibeTimeFlow
  screens/chat/                the chat screen
    chat.dart                  ChatController: sending, editing, pinning,
                               threads (enterThread / closeThread)
    chat_view.dart             the chat's layout and top bar
    chat_event_list.dart       the message list
    chat_app_bar_title.dart    the name pill and the threads button
    typing_indicators.dart     typing: picture + small card + dots
    chat_input_row.dart        the text box row
    send_file_dialog.dart      sending photos and files
    events/                    message content, link text, reactions, maps
  vibe_attach_sheet.dart       the + sheet: photo grid, All photos, files…
  vibe_photo_picker.dart       uses Android's own photo picker
  vibe_link_preview.dart       link previews (inside the card)
  vibe_links.dart              hold a link: Open, Copy link, Share
  vibe_message_orbit.dart      the hold-a-message menu (slide to pick)
  vibe_threads.dart            threads list, rename, close
  vibe_whats_new.dart          What's new card and the tour
  vibe_home_view.dart          home screen
  vibe_live_location.dart,
  vibe_live_map.dart, vibe_map.dart   location, live sharing, check-ins
  vibe_pq.dart                 post-quantum layer for direct chats
  buddy/                       Bujji
    vibe_buddy.dart            Bujji's look, moods, props (the painter)
    vibe_buddy_bar.dart        Bujji in the chat: reactions, wandering,
                               holding tools until a job is done
    bujji.dart                 @bujji answers (reminders, notes, settings)
    bujji_life.dart            what Bujji is doing (tools, jobs, spots)
    bujji_settings.dart        settings Bujji can open or change
    bujji_tour.dart            Bujji's What's new tour, demos, "Show me where"
lib/config/setting_keys.dart   every setting (AppSettings.…)
packages/keepr_pq/             Rust ML-KEM-768 (libcrux) with a web stand-in
docs/                          plans: post-quantum.md, nearby.md
CHANGELOG.md                   every change, by date
RELEASE_NOTES.md               the notes for the next release (rewrite per release)
altstore.json                  iPhone AltStore source (updated by the iOS release)
```

## Building, checking, releasing (GitHub Actions)

You can't run Flutter in a plain chat. The workflows do it; run them from the
repo's Actions tab (Run workflow) or with `gh workflow run`.

| Workflow | File | What it does |
|---|---|---|
| Keepr check | vibe-check.yml | analyzer (fails only on errors), tests, Rust tests. Run on `vibe-next` after every push. |
| Keepr build | vibe-build.yml | test APK from `vibe-next`; never publish it |
| Keepr release | vibe-release.yml | from `Vibe`: inputs `publish` (make the GitHub release + VirusTotal scan) and `all_platforms` (also iPhone and web) |
| Keepr iOS | vibe-ios.yml | unsigned IPA; with publish it updates `altstore.json` on `Vibe` |
| Keepr web | vibe-web.yml | web build; `deploy` puts it on GitHub Pages. Only deploy from `Vibe`. |
| Keepr for Google Play | vibe-play.yml | app bundle for Play |
| Pull back a release | vibe-unrelease.yml | removes a release by tag |

Release steps (only when the owner asks):
1. Rewrite `RELEASE_NOTES.md` for what's new since the last release (grouped,
   plain words, no comparisons, no emojis).
2. Make sure "Keepr check" passes on `vibe-next`.
3. Move `Vibe` to `vibe-next` (fast-forward), then run "Keepr release" on
   `Vibe` with publish (and all_platforms if iPhone and web should follow).
4. The version is the pubspec major.minor plus the run number (3.1.N).
5. Afterwards bring `vibe-next` up to `Vibe` (the iOS run adds an AltStore
   commit there).

## Working without tools (a plain chat)

If you can read the repo but can't edit, build or push:
- Ask for the exact file(s) you need if they aren't attached.
- Give each change as a small find-and-replace: the file path, the exact
  text to find (a few unique lines), and what to put instead. One change per
  step, so it can be pasted into the GitHub web editor (press `.` on the repo
  page) or into a short prompt for another AI tool.
- Say which CHANGELOG line to add.
- After it's committed to `vibe-next`, run "Keepr check" and read the errors
  in the analyze job; fix and repeat.
- Don't guess APIs: say when you're unsure and how to check.

## Where things stand (update this)

Last updated: 2027-01-01.

- Built, not published (2027-01-01): Keepr 3.1.196 (release run 196 from
  `keepr-rust` at 364e646c4, publish off; artifact `keepr-3.1.196`): classic in
  the normal app too, chats that open warm, black portrait pages. Run 195 was
  cancelled. The next Play bundle needs 196 or more.
- Built, not published (2027-01-01): Keepr 3.1.194 (release run 194 from
  `keepr-rust` at 7d4053460, publish off; artifact `keepr-3.1.194`, kept until
  2027-04-01): the classic look, pages that rise in one go, drag and drop and
  the rest found missing.
- Built, not published (2027-01-01): Keepr 3.1.193 (release run 193 from
  `keepr-rust` at 4e9ace47a, publish off; artifact `keepr-3.1.193`): the new
  icons, Lexend, the emojis that come with Keepr, and the call page.
- Built, not published (2027-01-01): Keepr 3.1.192 (release run 192 from
  `keepr-rust` at d3aca0ee7, publish off; artifact `keepr-3.1.192`): the small
  and medium works, moving emojis, their status and time in a chat. Not the
  Play bundle 192 (that's `vibe-next`, still with the emoji fault).
- Classic look (2027-01-01, the owner's pick, mockups on the canvas page
  "Classic"), on `keepr-rust`, first in 3.1.194: `lib/vibe/vibe_classic.dart`.
  `VibeClassic.on` (plain lists, tabs, settings), `VibeClassicTheme` (theme id
  `classic:<colour>`; `primaryFixed` is your bubble's colour), `choose` for the
  whole look, `firstStart`: new people start with it, who has used Keepr keeps
  theirs. Customisation is called Look now: Classic / Expressive, Your colour,
  Personality switches (`AppSettings.vibeEffects` = effects, hot words, samurai).
  3.1.194 offers it only on the new engine (Settings > Look of the normal app
  lacked the choice: the owner found it missing); since then both have it:
  `vibe_look_pick.dart` (the choices) and `vibe_classic_home.dart` (title and
  tabs) are shared.
  The owner wants the pictures on the bubbles and the see-through chat bar kept
  in both looks. New screens must read well in both.
- Pages rise to the full screen in one go (2027-01-01, the owner's ask):
  nothing opens half way any more; tall panes open at .96 with `snap`. A chat
  holds its later redraws until it's up (`_sliding` in `core_chat.dart`).
- Chats on the new engine open warm (2027-01-01): `CoreWarm` asks for the
  messages at the tap and `openCoreChat` waits for them, 260 ms at most.
  `VibePortraitTheme.black` takes nothing from the theme (the owner's ask);
  `CorePortrait` keeps the last photos and shows `VibePortraitWait` meanwhile.
- Found missing on the new engine and added (2027-01-01): drag and drop
  (`VibeDrop`, now for any file and for words; `VibeDropTray` in
  `core_chat.dart`), sharing from other apps (`core_share_in.dart`, handed over
  by `chat_list.dart` while the new home is there), This phone in Security (app
  lock, screenshots), the phone's part of Notifications, `CorePq.reset`, and
  `VibeReactionHost`. Nothing of it tried on a phone yet. Still only in today's
  engine: ringing (7.3), links and shortcuts opened from outside, the What's
  new tour, and more than one account at a time.
- On `keepr-rust` after 3.1.192 (2026-12-31): the call page (step 7.2, see the
  doc); not tried with a real call. Next: ringing (7.3).
- Icons (2027-01-01, the owner's pick, in Showtune's style), on `keepr-rust`
  only: `tools/icons/shapes.py` draws them, `font.py` makes `KeeprIcons.ttf`
  and `lib/vibe/keepr_icons.dart`. Always `KeeprIcons.x`, never `Icons.x`
  (also after merging `vibe-next`, which still has Material's).
- Font: Lexend Deca is the default (`VibeFont.first`, 2027-01-01, the owner's
  ask), made by `tools/fonts/lexend.py`. `VibeFont.own` (Google Sans Flex)
  stands in for characters it lacks.
- The 67 most used emojis are in `assets/emoji/` (Noto, made smaller,
  `VibeEmojiFiles.own`); one from the server is up to 1.3 MB. First in 3.1.193.
- Emojis stood still since 2026-12-27: `VibeEmojiFiles` waited on itself after
  fetching one (`whenComplete(() => map.remove(…))` hands back a future). Fixed
  on both branches; the Play bundle after 192 will have it.
- Built, not published (2026-12-31): Keepr 3.1.191 (release run 191 from
  `keepr-rust`, publish off; artifact `keepr-3.1.191`, kept until 2027-03-31).
  The new engine with today's profile and Settings and less drawing, the
  credits page, the sign-in reasons. Not the Play bundle 191.
- Google Play (2026-12-31, 17:16 in Oman): 192 (3.1.192) was sent for review
  for Production, all countries. Don't upload another bundle while it's in
  review, and leave the reviewer's test account as it is.
- On `keepr-rust` (2026-12-31), not in 3.1.191: the small works (docked chat,
  Storage, the home swipe, shared helpers), see "Small works" in
  `docs/keepr-rust.md`, and the middle-sized ones after them (backups, Nearby in
  Settings, voice channels, call cards and calls through a link, dialogs).
  Next: the call page (step 7.2).
- Built, not published (2026-12-31): Keepr 3.1.190 (release run 190 from
  `keepr-rust` at ffb1226e4, Android arm64 only, publish off; artifact
  `keepr-3.1.190`, kept until 2027-03-31). All of `vibe-next` (glass, the
  view-once fix) and the new engine up to 2026-12-30. RELEASE_NOTES.md needs a
  rewrite before publishing.
- Servers (2026-12-31): the owner couldn't reach matrix.org. Keepr's own
  connection code reached it and nine other addresses on Android 10, 13 and 15 (a
  run on GitHub), so it's the network he was on, not Keepr.
  `VibeServerTrouble` now says which (not in 3.1.190 / 3.1.191).
- Play bundle `keepr-play-3.1.192` (code 192, run 52956154755 from `vibe-next`,
  2026-12-31): 191 plus the sign-in reasons, the credits page
  (`vibe_credits.dart`; Showtune, Closeby and Vibe X have the same design) and
  the living portrait's black page under light themes. This is the one for
  Production, not 191.
- Play bundle `keepr-play-3.1.191` (code 191, run 52931796732 from `vibe-next`
  at 40d5e9cc8, 2026-12-31, kept until 2027-03-31) for the owner to upload: the
  answer to the rejection of 2026-12-07. Without Nearby. Steps and texts:
  `docs/play/README.md`. The next GitHub build gets number 191 too.
- On `vibe-next` (2026-12-31): glass, the owner's ask ("like in Showtune"):
  `vibe_light.dart`. `VibeLight` is a theme extension (see-through, light,
  colour; sliders in Customisation > Glass). `VibePageLight` paints the page
  and its light; every route wraps its page in it (`vibe_swipe.dart`), and so
  must anything else that lies over a page inside one. Pages use
  `VibeLight.page(context, solid)` (clear only where the light is behind),
  cards `VibeLight.card(context, solid)`; things that float over messages stay
  solid. Panes blur what's behind them, not on tablets (`VibePanes.big`).
- On `vibe-next` (2026-12-27), not built yet:
  - Tablets in the normal app: `vibe_panes.dart` (`VibePanes` the frame, used
    by `TwoColumnLayout`; `VibePanes.of` the right pane's width; `over` the
    home's person / space / + page shown in the right pane; `VibeSide` a chat
    and its details; `VibeColumns` two columns; `VibeNoChat`). Pages switch to
    two columns by their own width (`VibePanes.wide`), not the screen's.
    Settings' right side starts with `VibeSetStatusPage(beside: true)`.
    The owner picked profile A ("Every page on a big screen" on the canvas).
    Not built from those boards yet: search results beside the chat, a call
    with its chat, the photo page's strip.
  - `VibeBakedPhoto` (`vibe_baked_photo.dart`): the chat's photo wallpaper,
    worked out once. `VibePanes.big` turns heavy effects off.
  - `AppSettings.vibeBubbles`: a bubble per message instead of `VibeCards`,
    drawn as the board "2 · Picture as the tail" (the owner's pick):
    `VibeBubblePainter.feet` / `seat`, no picture beside your own.
  - `VibeSaveAll` (`vibe_save_all.dart`): a stack's photos saved in turn
    (`VibeMediaSaver.inTurn`, album Pictures/Keepr); the button is on others'
    stacks, the viewer asks (`together`).
  - `ChatController.withOne`: the hold menu's actions on one message, without
    `selectMode`.
  - Separate bubbles follow the version just before 00e135dee (the owner's
    word, 2026-12-27; "2 · Picture as the tail" is out): picture in the last
    one's curve on both sides, time, reactions and preview under the bubble
    (`apart` in `vibe_message.dart`), padding 13 x 5, line height 1.32.
  - `VibeTrust` (`vibe_trust.dart`): who isn't verified, for the notice, the
    lock and the encryption page. Your own devices don't count for a chat.
  - Fonts: `VibeFont.round` (Open Runde: subset, scaled by .965, Keepr's line
    height, `tnum` added). `VibeFont.even` patches an added font's head, hhea
    and OS/2. A variable font only draws its first thickness (seen in
    `test/font_test.dart`), so the page asks for one file per thickness.
  - Emojis: `VibeEmojiFiles` keeps the animations in the app's `emoji` folder;
    `VibeBigEmoji` for messages of only emojis.
  - Chat header (the owner's ask, 2026-12-27): `VibeChatHeader`
    (`vibe_chat_header.dart`) replaces the floating island and its veil in
    both engines: full width, one blur (also on tablets), theme tint, foot
    curved round the messages; buttons are `VibeHeaderTiles`. It no longer
    shrinks while reading older messages. Not in 3.1.189.
  - Hold menu: `VibeDropMenu` (`vibe_drop_menu.dart`, shared by both engines;
    `shaders/drop.frag`, springs in `vibe_springs.dart`, plain shapes when the
    shader can't load). `VibeMessageOrbit` only lists the actions now.
    `VibeSlashBubble(color)` marks the bubble the drop leaves from.
  - Notices: `VibeNotices.show(VibeNotice(…))` (`vibe_notice.dart`), one
    capsule under the chat's bar (`VibeNotices.bar`) or at the top.
    `VibeMessenger` turns every `showSnackBar` into it, so screens can go on
    calling ScaffoldMessenger. `VibeNotices.line` is the connection,
    `VibeDeviceShield` (`vibe_device_notice.dart`) the unverified device and
    the red shield in the bar. `test/drop_menu_test.dart` draws both.
- On `vibe-next` (2026-12-26), after 3.1.184:
  - Photos and videos sit in the message's card (`VibeCards.inCard`,
    `mediaSize`; the round picture cuts into the photo's corner:
    `VibeFootCut`, `VibeBubblePainter.low`). A photo stack has a card of its
    own (`VibeCards.stacks` keeps its neighbours out).
    `test/photo_card_test.dart` draws them.
  - Quantum-safe never turned on for anyone before: servers refused the keys
    (`chat.keepr.pq_key` had a state key beginning with "@"). It's
    `device|user` now (`VibePq.stateKey`). Both sides need this version.
  - One page motion (`vibe_swipe.dart`): `vibeRiseT`, `VibeRising` (the page),
    `VibeSteppedBack` (the one under it), `vibeSinkTime`. Used by every route,
    the home's person / space / + pages and `VibeThreadLayer`. Closing:
    swipe right anywhere or pull the top 72 px down. `test/page_motion_test.dart`.
  - Lists that scroll sideways claim the finger in `CustomScrollBehavior`, so
    they never close the page.
  - Picked files: tapping one opens `VibePendingPreview`
    (`vibe_pending_preview.dart`), full screen; its options button opens
    `SendFileDialog`. The strip is cut at the text box (`_BoxEdge`), open only
    downwards for the flight from +. `test/picked_files_test.dart`.
  - `VibePendingFiles.waitingIn(room)`: picked files live per chat for as long
    as Keepr runs.
  - Last.fm: since 2026-12-01 reading needs a key whose owner has Last.fm Pro
    (error 33). `VibeConnections.lastfmClosed`. Works again by itself if the
    owner's account gets Pro.
- Built, not published (2026-12-26): Keepr 3.1.188 (release run 188 from
  `keepr-rust` at 395ce685c, Android arm64 only, publish off; artifact
  `keepr-3.1.188`, kept until 2027-03-26). Holds all of `vibe-next` (photos in
  their cards, the quantum-safe key fix) and the new engine up to step 4 with
  the tablet layout. Being tried by the owner on his phone and a Huawei pad.
- Built, not published (2026-12-25): Keepr 3.1.184 (release run 184 from
  `vibe-next` at 35f74841a, Android arm64 only, publish off; artifact
  `keepr-3.1.184`, kept until 2027-03-25). The first build with everything in
  the next point. RELEASE_NOTES.md still covers 3.1.182: rewrite it before
  publishing. No Play bundle.
- On `vibe-next` (2026-12-25), after 3.1.183 (built from `vibe-next` at
  0eceb4912, 2026-12-20). In 3.1.184, not tried on a phone:
  - Caught up with FluffyChat 2.12.0 fixes (list in CHANGELOG), Matrix SDK 21
    (typed ids: `RoomId(x)`, `UserId(x)`, `EventId(x)`…, `x as EventId?` for
    nullable ones), Flutter 3.50.4. Left from FluffyChat: call state with
    delay, http3 and system proxy, back gesture closing dialogs and the image
    viewer, inviting people while making a room, the sliver timeline,
    material_ui, flutter_local_notifications 23, go_router 18, callkit
    `setAudioRoute` (needs their fork), stickers as reactions.
  - `VibeConnWatch.of(client)` (`vibe_connection.dart`): one connection state
    per account, used by the profile's Online, the live line and avatars.
  - Connections: several services at once (`keepr.conn.users`, JSON),
    `VibeService.librefm` (answers not tried for real), `VibeLookUp.problem`,
    `VibeTrack.recent` / `over` for players that never say what's playing
    now, `_share` runs apart from `poke`. The page is `VibeScrobblersPage`.
  - Themes: `VibeThemeSet._calm` / `_soften` (Oklab) tone down named themes.
  - The owner wants headings only (no small text under rows) in Settings and
    on the profile, and icons, never "#" (`vibeChannelIcon`).
  - Settings rises from the bottom (`VibePage.rise`, `_VibeRiseRoute`).
  - Space page A and About A from the canvas are built (`vibe_tree.dart`,
    `vibe_communities.dart`, `vibe_about_page.dart`).
  - Hidden photos and videos: `vibe_hidden_media.dart` (MSC4193).
  - Moving to matrix-rust-sdk with UniFFI for Dart is decided:
    `docs/rust-sdk.md`. The trial (passed on a computer) is on the branch
    `rust-core`, `packages/keepr_matrix`; next is step 1b, on a phone.
  - Branch `keepr-rust` (2026-12-25): the next Keepr, on Rust and free of
    FluffyChat's code, screen by screen. Roadmap and rules:
    `docs/keepr-rust.md`. Step 1 is built (`lib/core/`); the owner tries it
    on his phone before step 2.
    Since then (2026-12-26): step 2 (the home), unlocking, step 3
    (reading a chat, `lib/vibe/chat/`) and step 4 (writing; Bujji, effects,
    quantum-safe, live location and the rest); next is step 5. Not tried on
    a phone since step 2. Tablets have their own layout there
    (`core_panes.dart`, `core_side.dart`; "Tablets, as built" in the doc).
    Step 5 goes on (2026-12-28): profile, statuses, group tags, someone's page,
    confirming people, the recovery key, key files, creating an account and the
    first page (password, code, browser), Security and Notifications are in,
    and with online dots, a space's threads and Settings on tablets step 5 is
    done. Step 6 (notifications) works with Direct connection and Built-in,
    also with its screens closed (`CoreHold`); what's left is under "Step 6"
    in the doc. The Matrix side of calls (`core_calls.dart`) and a group's own
    page (`core_group.dart`, `core_laws.dart`) are in (2026-12-29), and what was
    shared in a chat (`core_shared.dart`), sticker packs (`core_packs.dart`),
    Customisation and chat settings (`core_style.dart`, 2026-12-30), typing
    indicators, text stickers and saving to the gallery, and a plan for moving people over; see "Step 7"
    and "Step 8, so far" there. Not in any build yet.
  - Quantum-safe never turned on for anyone before 2026-12-26: servers
    refused the keys (their state key began with "@"). Fixed on `vibe-next`
    and `keepr-rust`; first in 3.1.188.
  - Threads: `VibeThreadLayer` keeps the chat's list alive (the same widget,
    not redrawn) under the thread's; `mainScroll` / `threadScroll` in
    `chat.dart`, `scrollController` is the one in front.
  - Attaching: everything picked with + goes to `pendingFiles`
    (`addPendingFiles`), `VibePendingFilesStrip` flies it out of `attachKey`;
    `openPendingFile` opens `SendFileDialog(initial:)`.
  - Home: `_HomeUnder` holds title, filters and list and never unmounts;
    person / space / + pages slide over it (`_pageOver`). `VibeHomeFilters`
    (`chat.keepr.home_filters`, `chat.keepr.home_filter_first`).
  - `VibeFont` (`chat.keepr.fonts`, `chat.keepr.font`, files in the app's
    `fonts` folder). Name the font with `VibeFont.family`, never by hand.
  - `CallCooler`: camera options, and Android's thermal status every 12 s.
  - `SystemProxy` (`HttpOverrides`): the network's proxy for all requests.
  - Play rejections and what to send: `docs/play/README.md`. A new bundle
    has to go to Production.
- Built, not published (2026-12-01): Keepr 3.1.182 (release run 182 from
  `Vibe` at 2e7bd1bbe, Android only, publish off; artifact `keepr-3.1.182`,
  kept until 2027-03-01). Holds Nearby (steps 1 to 3, see `docs/nearby.md`;
  not yet tried on real phones), the link safety changes, the smaller hold
  menu cards and the bend removed. RELEASE_NOTES.md covers what's new since
  3.1.179. Run 181 (3.1.181) is the same minus the Location hint. No Play
  bundle (a Play release needs the connectedDevice declaration first).
- Built, not published (2026-11-30, evening): Keepr 3.1.180 (release run
  180 from `Vibe` at 74289a1aa, Android only, publish off; artifact
  `keepr-3.1.180`): 3.1.179 plus the smooth fold and the hand of cards
  menu. RELEASE_NOTES.md covers what's new since 3.1.179. No Play bundle.
- Released: Keepr 3.1.179 (2026-11-30, Android only; release run 179 from
  `Vibe` at 15a3eb836, GitHub release v3.1.179 with `Keepr-3.1.179.apk`).
  It holds everything listed below up to the signing-in fixes of
  2026-11-30 (centred signing in, Getting your chats ready, the You're
  all set pill). RELEASE_NOTES.md was its notes; rewrite it for the next
  release. No Play bundle for it yet. Quantum-safe is labelled beta in the
  app, notes and website (the owner isn't sure it works yet). The
  website's privacy.html now says status, local time, music and group tag
  are end-to-end encrypted, and index.html marks post-quantum as beta.
- Released before: Keepr 3.1.165 (2026-11-20, Android only; the Play app bundle
  `keepr-play-3.1.165` was built from `Vibe` for the owner to upload).
  iPhone and web are still on 3.1.158. Before that, 3.1.161 had:
  - One card per run for messages, with the picture nested beside the newest
    and the time inside.
  - Typing indicator in the same style (joins their card when they wrote
    last; several people; their own style; their buddy no longer).
  - Link previews inside the card; the link is left out of the text once the
    preview shows; hold a link for Open, Copy link, Share.
  - Photo grid without flicker, numbered picks, and an All photos tile that
    opens Android's photo picker (Google Photos too).
  - Photo stacks open the new hold menu and show their reactions.
  - Jump to present: a small round button above the send button.
  - Swipe down on panes follows the finger and springs with its speed
    (`vibe_sheet_drag.dart`).
  - The samurai (deleting a message) has a jointed body and eased timing,
    about 3.4 s, and never looks back (`vibe_samurai.dart`, played by
    `VibeSlashRow` in `vibe_slash.dart`; the message card is marked with
    `VibeSlashBubble`). The owner's motion study is a private artifact.
  - Quiet home (replaced in 3.1.165 by the big title and filters).
  - One profile page: picture and name both open `VibeSetStatusPage` (photo,
    name, style, pill, ID copy, status, Keepr ID code with Share and Copy,
    group tag, settings). `VibeOwnProfile.show` points there.
  - Connections (`vibe_connections.dart`): on the profile page, connect
    Last.fm or ListenBrainz with a username; the phone asks every 30 s while
    Keepr runs and shares the song through the status `activity` (`'by':
    'connection'`, `card` / `pill` switches). The card is
    `VibeListeningCard`; the line by the name shows headphones. Spotify
    can't be connected directly (since February 2026 its developer access
    allows 5 users with Premium), but it can feed either service. Last.fm
    uses the `LASTFM_API_KEY` repository secret (set; the workflows pass it
    with `--dart-define`); without it Last.fm shows as not in this version
    and ListenBrainz still works. Bujji listens along (`_onMusic` in
    `vibe_buddy_bar.dart`): headphones, dancing, hops to messages; a sad
    song (Last.fm tags or sad words in the title) makes it sad with a tear.
    The old notification listener stays off.
  - Bujji: smooth `groove` to music (no shaking), hides behind a message
    after too many pokes until petted a few times (`_hideAway`,
    `_petHidden`); no fade behind its row (stops in `chat_view.dart`).
  - Replies: the line runs down the card's edge to the picture
    (`_ReplyRail` in `vibe_message.dart`).
  - Voice notes: the recorder pane (`recording_input_row.dart`) and voice
    cards (`events/audio_player.dart`) as in the mockups.
- New in 3.1.165:
  - Home: three dots (your profile, `tour.profile`), search, a filled +; a
    big "Chats" that folds into the bar as the list scrolls (`_BigTop`,
    `_homeLift`); filters All / Unread / Groups / Direct / Spaces
    (`_Filters`, `VibeHomeFilter` in `vibe_dm_pane.dart`); chats fade under
    the filters. Bujji no longer sits on the title.
  - Replies: the message being replied to gets
    a soft inset wash in the theme colour (`_SoftWash`); the swipe bubble
    uses the theme's soft colour (`vibe_swipe_reply.dart`).
  - Voice notes: Stop leads to
    listening back (play, drag to jump), then Delete, Retake or Send
    (`stopToReview`, `playReview`, `seekReview`, `recordAgain` in
    `recording_view_model.dart`).
  - Notifications settings: rules made for one chat (`!…`) or one person
    (`@…`) show by name in their own section, "Chats and people with their
    own setting", with what they do in plain words.
  - Settings in the owner's pick, "Soft tiles" (design canvas): big title
    that moves into the bar (`VibeTitledPage`), your card, Search settings
    (`vibe_settings_search.dart`, over `BujjiSettings.all`), rows with icons
    in grey tiles (`VibeSettingsRow`, `VibeIconTile`), cards radius 24 with
    no lines, small capital labels, switches whose dot grows. All in
    `vibe_settings_style.dart`, so every settings page follows; `VibeGroups`
    puts plain row icons in tiles. Notifications uses `VibeTitledPage` with
    plain-named rules (Direct chats, Groups, mentions, Calls) and All rules.
  - Bujji reminders: "after 2 mins", a bare "2 mins" and similar; when it
    can't read the time it keeps the task and asks again (`_when` and the
    pending answer in `bujji.dart`).
  - Themes (the owner's pick from the canvas): Customisation has Light /
    Dark / Auto (`VibeModeSwitch`), a row of theme cards (`VibeThemePicker`,
    mini chats) with Material You, Keepr and all of mpvRx's palettes
    (`vibe_theme_set.dart`; Ocean, Tidal and Cloudflare renamed Cyan, Teal
    and Tangerine; "Default" is Mauve), Pure black (`VibeThemeSet.black`),
    Your own theme from one colour (`VibeThemeEditor`, kept in
    `chat.keepr.custom_themes`). A change grows from the tap
    (`VibeThemeReveal` round the app in `vibe_app.dart`). The pick lives in
    `ThemeController.theme` ('keepr', 'material', a palette id or
    'custom:…'); `VibeLook.palette` + `VibePalette.set`. Glass is no longer
    offered (old Glass users get Keepr); its code is still there, unused.
    Chat wallpaper is the account wallpaper (plain). Their messages: each
    person's own colour by default (`VibeCardColours`,
    `AppSettings.vibeTheirColour`: own / theme / plain).
- Built, not published (2026-11-30): Keepr 3.1.178 (release run 178 from
  `Vibe` at 2d9a00c47, Android only, publish off; artifact `keepr-3.1.178`).
  Holds everything below, plus: Android build tools for Flutter 3.50
  (Gradle 9.3.1, Android Gradle plugin 9.1.1, no `kotlin-android` in the app
  (Flutter applies it), `kotlin { compilerOptions }`, R8
  `proguard-android-optimize.txt`, app `compileSdk = 37` for
  flutter_secure_storage, plugins raised to compileSdk 36 by `finalizeDsl` in
  `android/build.gradle.kts`); runs 175 to 177 failed on these. Typing dots
  hand over to the message (`_TypingIndicatorsState`: dots held 3 s after
  typing stops, then shrink in 387 ms ease out cubic, the same as
  `VibeEntrance`'s grow). No Play bundle.
- Built, not published (2026-11-29, evening): Keepr 3.1.174 (release run
  174 from `Vibe` at 7b329a415, Android only, publish off; artifact
  `keepr-3.1.174`). Holds everything on `vibe-next` up to then: signing in,
  unlock, QR sign-in, SDK 18, living portrait, the restyled screens, split
  video Play, wider text box. RELEASE_NOTES.md covers it. No Play bundle.
- Built, not published (2026-11-29, later): Keepr 3.1.173 (release run 173
  from `Vibe` at 827e9a62a, publish off; artifact `keepr-3.1.173`) and the
  Play bundle `keepr-play-3.1.173` (code 173). They hold everything below,
  including the items listed under 3.1.171 / 3.1.172.
- Built, not published (2026-11-29): Keepr 3.1.171 (release run 171 from
  `Vibe` at 8e22bbe25, Android only, publish off; artifact `keepr-3.1.171`)
  and the Play bundle `keepr-play-3.1.172` (version code 172) for the
  Production track (Google granted production access; the owner added 177
  countries plus rest of world, not yet submitted). A stray release run 172
  from `vibe-next` was cancelled. RELEASE_NOTES.md covers everything below.
- Built earlier, not published: Keepr 3.1.168 (release run 168 from `Vibe` at
  9afc2f16a, Android only, publish off; artifact `keepr-3.1.168`, kept until
  2027-02-18). 3.1.166 was built earlier the same way and is replaced by it.
  RELEASE_NOTES.md is written for 3.1.168. It holds everything below:
- On `vibe-next`, in 3.1.166 (built, not published; "Keepr check" passes):
  - Status clear-time chips side by side again (`vibe_set_status.dart`:
    the chip's `Container` had `alignment`, which made it full width).
  - Square crop for your picture, a chat's and a group's
    (`vibe_photo_crop.dart` on `crop_image`, aspect 1, round guide; GIF and
    animated WebP skip it). Called from `VibeOwnProfile.changePhoto`,
    `VibeGroups` and `chat_details.dart`.
  - Waiting messages: `AppSettings.sendTimelineEventTimeout` is 2 days
    (was 15 s), so the SDK keeps retrying network failures and still fails
    server refusals at once. `VibePatientHttp` (`vibe_send_retry.dart`,
    wraps the client's HTTP in `client_manager.dart`) backs off send-type
    requests while offline (2 s up to 60 s) and lets them go on the first
    success; `VibeSendRetry.watch` resends what was still "sending" in the
    database after the first sync. The UI already says "Waiting for
    connection".
  - Bujji brings reactions you'd miss (`bujji_gifts.dart`,
    `bujji_gift_float.dart`, `_giftFrom` / `_onGifts` / `_deliver` /
    `_pile` in `vibe_buddy_bar.dart`; props `gift`, `basket`, `phew` and
    `VibeBuddyFace.held` in `vibe_buddy.dart`): others' reactions on your
    messages that aren't on screen. 1 to 3: held up, slow hop, tap goes to
    the message (Bujji hops onto it). 4+: basket, tipped out as a pile above
    the box, tired phew. Bujji off (or pace off): a bubble above send, over
    the jump button when it shows. Scrolling to the message or the reaction
    being removed clears it.
  - Select text (`vibe_quote.dart`, the old Quote part sheet: Copy and
    Quote, numbers as chips; the orbit's Quote is now Select) and tappable
    numbers in messages (`vibe_numbers.dart`, used by `VibeLinks.span`:
    5+ digit codes copy, phone numbers get Call / Copy).
  - Own profile page plays an animated picture (`animated: true`).
  - The bar's background is painted by `_InputBack` in `chat_view.dart`
    from the text box down (`controller.inputRowKey`), not as a fraction of
    the whole bar.
  - Old name Vibe replaced by Keepr in the iPhone share extension's display
    name and desktop window titles.
  - Replies as Echo (the owner's pick from the canvas): `replyStrip` in
    `vibe_message.dart` draws the answered message as a smaller card in its
    person's colour peeking out above the card (26 px show, the card covers
    the rest; it reports its width to the card via `_ReportWidth` so the card
    covers it). `_ReplyCurve` and `_ReplyRail` are gone.
  - Wallpapers (the owner's pick): `vibe_wallpaper.dart` paints Doodles,
    Flow, Shapes, Waves and Dots from the `ColorScheme`
    (`VibeWallpaperPaint`, doodles from SVG path data); `VibeWallpaperPage`
    (Customisation > Chat wallpaper) with tiles, Pattern
    (`AppSettings.vibeWallpaperPattern`) and, for your photo, Dim (the
    account's `wallpaperOpacity`) and Remove. The pick is
    `AppSettings.vibeWallpaper` ('photo' by default, 'none', or a style).
    Your photo gets blur 3 when none is set and a 14% theme tint.
    `VibeWallpaper.on` replaces the old `wallpaperUrl != null` checks.
  - Unpin in the hold menu: the pin with a slash (`_OffIcon`).
  - Hot word "sorry" writes itself like hi and bye (`_sorryPath`, from the
    Hershey script lettering, with its credit). The owner wants only sorry
    changed; the other scenes stay.
- On `vibe-next` after 3.1.166 (in 3.1.168):
  - Music wallpaper (`'music'` in `AppSettings.vibeWallpaper`,
    `VibeWallpaper.music`, `VibeMusicWallpaper` in `vibe_wallpaper.dart`):
    the cover from `VibeConnections.playing`, baked once by `_SoftCover`
    (96 px decode, blurred into a 72x160 picture, drawn with `RawImage`)
    under the surface colour (40% light, 55% dark), cross-fading per song;
    with nothing playing, `fallback` (your photo, or nothing). Needs a
    connection with sharing on (the poller only runs then). Covers missing
    from the service (often for streamed songs) come from Last.fm's
    track.getinfo album image, then the ListenBrainz metadata lookup plus the
    Cover Art Archive (`_archiveCover`, checked with `_ifThere`); Last.fm's
    grey star counts as none (`_image`). `poke` needs two quiet checks in a
    row (`_quiet`) before the song is gone. The Wallpaper page's Music tile
    and `_musicNote` (connect buttons, sharing hint, what's playing).
  - Chat list room for Bujji: `inputRowTopNotifier` (chat.dart, set in
    `updateInputBarHeight`) is the part of the bar above the text box; the
    list's outer `AnimatedPadding` ends at the text box and the newest item
    (i == 0 in `chat_event_list.dart`) carries a spacer of that height, so
    messages pass behind Bujji's row. Bujji's row is in a `RepaintBoundary`.
  - Chat wallpaper: screen-tall `Positioned` (behind the navigation bar,
    still when the keyboard opens). Only the painted styles sit in a
    `SnapshotWidget` (`_wallSnapshot`), one picture per frame; they must not
    hold their own `RepaintBoundary`. Music and photo are in a plain
    `RepaintBoundary`: a snapshot doesn't see changes under a fade (a
    `FadeTransition` is its own layer), which is why the music cover only
    showed after a restart.
  - Voice recorder: `_LiveWave` / `_WavePainter` in `recording_input_row.dart`
    (ticker, bars glide); the view model rebuilds only when the second
    changes. `vibePageSpring` stiffness 380 (was 460). MainActivity also sets
    `preferredRefreshRate`.
  - Not done (on purpose): edge-to-edge for Android 10 to 14 (main() also
    runs headless for pushes, where SystemChrome calls can fail).
  - Short handles (`lib/vibe/vibe_handle.dart`): `normalizeHandle` (plain
    name -> @name:`AppConfig.defaultServerName`, which is `unredacted.org`;
    the sign-in address stays `AppSettings.defaultHomeserver`),
    `keeprShortLinkId`, `formatDisplayHandle` (strips :unredacted.org).
    Used in Add contact, New chat search, the invite box, `UrlLauncher`, and
    where IDs show. `AppConfig.shareLink` gives
    `get-keepr.github.io/u/name` for people on that server. The website's
    `404.html` turns /u/name into `chat.html#@name:unredacted.org`;
    `chat.html` opens Keepr with `scheme=keepr` (it said vibe before, so
    Open in Keepr always went to the download).
  - Sliders are wrapped in `VibeNoBackSwipe` so dragging them doesn't swipe
    the page back.
  - The owner decided against contacts discovery (3PID) and the simpler
    sign-in for now (2026-11-20).
  - Calm motion: `Curves.easeOutBack` replaced by `easeOutCubic` in app
    controls (VibeStagger, panes, jump button, switches, orbit, swipe reply,
    photo grid, typing pen, cards); Bujji, hot words, welcome, map pins and
    the launch keep theirs. Scrolling was already `BouncingScrollPhysics`
    everywhere (`custom_scroll_behaviour.dart`). `vibe_smooth.dart`:
    `VibeFrameGraph` (PerformanceOverlay over the app, in `vibe_app.dart`)
    and Smooth touch (`GestureBinding.resamplingEnabled`, offset -20 ms),
    settings `vibeFrameGraph` / `vibeSmoothTouch`, shown in About after
    five taps on the version.
- On `vibe-next` after 3.1.173 (not built yet):
  - Signing in (the owner's pick, motion study is a private artifact):
    `lib/vibe/vibe_signing_in.dart` (`VibeSigningIn.show` pushes the screen;
    `say`, `welcome` (profile picture via `getProfileFromUserId`), `fail`;
    `_RingPainter`, `_LockPainter`, curves emphasized / standard / exit),
    driven from `login()` in `screens/login/login.dart`. Then `/backup`:
    `restore_bootstrap_view.dart` is the "Unlock your older messages" sheet
    (`VibeRingPicture`, `VibePulse` in `vibe_signing_in.dart`; option cards
    for the other phone and the recovery key, Not now, Start over); all
    logic is still `BootstrapViewModel`. The chats rising in is the home's
    own entrance (not checked on a phone).
  - QR sign-in (`lib/vibe/vibe_qr_sign_in.dart`): `VibeQrShowPage` (profile
    page > Sign in on another device) asks the server for a one-time login
    token (`generateLoginToken`, needs the `m.get_login_token` capability,
    off by default on Synapse; says so when off) and shows
    `keepr://login?hs=…&token=…`; the sign-in page's Scan QR code
    (`scanQr` in `login.dart`) reads it and signs in with `m.login.token`.
    Keepr to Keepr only (Element's QR needs OAuth, which the SDK lacks).
  - Matrix SDK 18.0.0 with flutter_vodozemac 0.10.0 (vibe-next; Keepr check
    passes). `scripts/prepare-web.sh` falls back to the `v` tag
    (dart-vodozemac tags 0.10.0 as `v0.10.0`). `independent` is still on 17.
  - Living portrait (the owner's pick from the prototype artifact):
    `lib/vibe/vibe_living_portrait.dart`: `VibePortraitInfo` {on, eyes,
    r}, `VibePortrait` (`mine` in `chat.keepr.portrait`, `of(room, user)`
    from `VibeStatus.portrait`, `setMine` publishes the status, `findEyes`
    via `vibe/system` `findEyes`: Android `FaceDetector`, iPhone none yet),
    `VibePortraitTheme` (black surfaces on the dark theme),
    `VibeLivingPortrait` (84 x 50 letters, 4x sampling, detail mask, glyph
    atlas drawn with `drawRawAtlas`, ticker: build-in, flicker, scan light,
    finger scatter, eyes shift their letters), `VibePortraitPick` (after
    the crop in `VibeOwnProfile.changePhoto`). `VibeStatus` carries
    `portrait`, added in `_withMyZone`. `vibe_user_sheet.dart` `_page` and
    the top of `vibe_set_status.dart` `_page` follow the prototype.
- On `vibe-next` after 3.1.171 / 3.1.172 (in 3.1.173):
  - Home: pictures get a faint `outlineVariant` edge via `shapeBorder` (white
    sided pictures hid the rounded square), `_softShadow` under names and a
    shadow on the title; `_RoomListBuilderState` clamps text scaling to 1 so
    the home keeps the Music app's sizes with large system text.
  - Message sounds (`assets/sounds/<pack>/sent|received.mp3`, made by
    `scratchpad/sounds/msg.py`): soft swoosh out, soft low whomp in, quiet.
  - Your own notification sound: `VibeSound.pickCustom` (file picker, then
    `vibe/system` `addNotificationSound`, which copies it with MediaStore to
    Notifications/Keepr and returns its content URI), kept in
    `chat.keepr.custom_sound` as {uri, name, id}; channel
    `<push channel>_custom_<id>`, `UriAndroidNotificationSound`. Android
    only. Compiled fine in 3.1.173.
- Also on `vibe-next` after 3.1.168 (not built yet):
  - Font: Google Sans Flex, rounded (static instances made from the
    variable font with ROND 100, opsz 16, in `assets/fonts/GoogleSansFlex-*`,
    family `GoogleSansFlex`); Figtree is gone. Home rows in the Music app's
    Library type (owner's pick from the canvas): `_DmTile` in
    `vibe_dm_pane.dart` (52 px picture, corner 12, name 16 w600, preview and
    time 13 w400), unread cards (corner 10), title 40 w700 and filters in
    `vibe_home_view.dart`.
  - Typing: dots or the person's `VibeTypingStyle`, never their Bujji
    (their Bujji only comes over with reactions); your Bujji no longer
    wanders to their dots.
  - Seen by: in the card's status word (`_seenWord` in `vibe_message.dart`,
    newest read message only, 170 px max), in an `AnimatedSize`; the line
    under the card is gone.
  - Drop to send (the owner's pick B, with A's words): `VibeDropTray`
    (`vibe_drop_tray.dart`, `Positioned.fill` in `chat_view.dart`, driven by
    `controller.dragging`): tray in `primaryContainer` with a dashed edge,
    Bujji with `BuddyProp.basket` (an icon when Bujji is off), chat name,
    chips, caption hint; 640 ms in on `Cubic(0.22, 1, 0.36, 1)`, 320 ms out.
  - Photo slideshow (`vibe_media_viewer.dart`): `_Backdrop` (the chat
    thumbnail, blur 40, 50% black) behind the pages; `_Slide.thumbOf` and the
    full picture get width and height `double.infinity`, because MxcImage's
    `AnimatedCrossFade` put short pictures at the top. Bujji's music hops
    (`_onMusic`): first at 12 s when music starts, then every 90 s.
  - The music wallpaper fixes described above (3.1.168 has the first
    version: no covers for streamed songs, shown only after a restart, Flow
    when nothing played).
  - The sound packs below also tick "Keepr's own sounds" off the
    `independent` plan; merge `vibe-next` into `independent` before more
    work there.
  - Sound packs (`lib/vibe/vibe_sounds.dart`, `VibeSoundPack`): Glass, Wood,
    Air, Classic in `assets/sounds/<pack>/` (join, leave, wait, attention,
    notification, sent, received; made with `scratchpad` synth scripts, the
    Classic call and notification files are the earlier ones). Setting
    `vibeSoundPack` ('glass'), `vibeSentSound`, `vibeReceivedSound`. Calls
    use `VibeSoundPack.asset` (`call_view_model.dart`), web notifications
    too (`local_notifications_extension.dart`). Message sounds come from
    `ChatController._insert` via `VibeSoundPack.onNewEvent` (own: status
    sending; others: not muted; app in front; 0.8 s apart); one just_audio
    player without audio focus, notification-event attributes (direct
    `audio_session` dependency). Not on iPhone (it would stop other apps'
    music). Android notification sounds `keepr_glass/wood/air` in res/raw;
    picking a pack moves a Keepr notification sound to it. The Sounds group
    is in `vibe_notifications_page.dart`.
  - Photos twice: `send_file_dialog.dart` (rate-limit retry) and
    `vibe_pending_files.dart` (dropped-connection retry) called
    `sendFileEvent` again with a new transaction id, so the failed copy
    stayed beside the new one (and stacks showed both). Both reuse one
    `txid` now; `VibePhotoStack.fits` leaves out failed photos.
  - Text size preview (`vibe_text_size_preview.dart`) redrawn with the chat's
    own pieces (`VibeBubblePainter`, `VibeTimeFlow`, `VibeCardColours`, an
    Echo-style reply). The Start-up animation switch stays: it still drives
    the home rows sliding in (`VibeStagger`, `VibeLaunch`, `VibeBootIntro`).
  - Encrypted status and group tags (`lib/vibe/vibe_quiet_mail.dart`):
    `VibeQuietMail.send` = Olm to-device (`sendToDeviceEncryptedChunked`,
    unknown users' devices looked up first), `on` = decrypted to-device of a
    type (only ones with `encryptedContent`), a vault per kind kept in
    `AppSettings.store` (`chat.keepr.quiet.status` / `.tag` / `.sent`),
    `askMissing` (`chat.keepr.ask`, once per person per run) and
    `mayAnswer` (once a minute). `VibeStatus`: `_send` (only to whom the
    signature changed; hidden placeholder per privacy; own devices too),
    `_got` (DM partners and self; older `updatedMs` ignored), `_answer`,
    `_clearOld` (empties the old state copies); `of` reads the vault, then
    the old state. `VibeMemberTags`: `sync` sends `{'tag': …}` to members
    of encrypted groups (200 a group) and strips the tag from member events;
    `watch`, `askIn` (on opening a group, 50 people). Readers on older
    versions still see the old copies of people who haven't updated.
    Reactions stay readable (the SDK keeps `m.relates_to`, which holds the
    emoji, in the clear); room names, pictures and members are state.
  - Block screenshots (`vibeBlockScreenshots`, Security & sign-in, Android):
    `MainActivity.blockScreenshots` (FLAG_SECURE), read from
    FlutterSharedPreferences in `onPostCreate` and set live through
    `vibe/system` `blockScreenshots`.
- Branch `independent` (from `vibe-next`, 2026-11-20): for cutting the cord
  from FluffyChat, small and safe first, then bigger, then risky (the ordered
  list is in `docs/INDEPENDENCE.md` on that branch). Done there so far: dead
  FluffyChat files removed (old chat list item, side rail, user bar, shared
  page, two old call sounds), and on the way: Keepr check prints and keeps `pubspec.lock` (the artifact
  can't be downloaded from here; the log can), `pubspec.lock` pinned to what
  builds resolve, the unused Vibe logo removed, Matrix SDK 17. Next:
  flutter_local_notifications 23, then the Android build tools (Gradle
  plugin 9.1, Gradle 9.3.1), then Level 2 screens. Merge `vibe-next` into it
  now and then; it goes back into `vibe-next` when the owner says. The
  weekly "Keepr upstream watch" scheduled task (Mondays) writes
  `docs/upstream-watch.md` on `vibe-next`.
- On `vibe-next` after 3.1.174 (2026-11-30, not built yet):
  - Living portrait keeps the finger (`EagerGestureRecognizer` round its
    `Listener`): no scroll or pane close from it.
  - Pane extras (not tried on a phone): `showVibeSheet` gives the route a
    clear barrier; `VibeSheetDragClose(dim: true)` puts its own dim entry
    between the barrier and the pane (`route.overlayEntries[1]`), faded by
    open x (1 - pull), and sets `VibeSheetDepth`; `VibeStepBack` (in
    `_VibePageRoute.buildContent` and `_VibeSheetPageRoute.buildPage`)
    scales pages to 0.94 with corner 28 by it. Questions already open as
    panes, so the "popup grows from the button" idea fits menus.
  - Flutter 3.50.1 (`.tool_versions.yaml`), with `cli_util: ^0.5.0` in
    `dependency_overrides` (license_checker's pana vs
    flutter_launcher_icons). Flutter 3.50 marks `package:flutter/material.dart`
    deprecated in favour of `package:material_ui/material_ui.dart` (info only
    for now; a later all-files change).
  - Terms (`lib/vibe/vibe_terms.dart`): `VibeTerms` (version 1, kept in
    `AppSettings.vibeTermsAccepted`; raise `version` when the terms change),
    `VibeTermsPage` (terms / privacy in plain words, same as the website's
    terms.html and privacy.html), `ensure` (a question before any other
    sign-in: `connectToHomeserverFlow`, `login.dart`). The first page
    (`intro_page.dart`, the real sign-in and create-account page) has the
    tick box and now also drives `VibeSigningIn` and Scan QR code
    (`VibeQrSignIn.scanAndSignIn`); before this, the signing-in screen and
    QR only ran on `login.dart`. The website's privacy.html was updated for
    the encrypted status at 3.1.179.
  - Home filters glide (`_slide` in `vibe_dm_pane.dart`, direction from
    the filter order, 420 ms in on emphasized decelerate, 220 ms out) instead
    of the block cascade; rows still cascade out when a chat opens.
  - Chat bar (the owner's pick: island with the live line): `ChatTitlePill`
    in `chat_app_bar_title.dart` is the island (back `_BackUnread` passed as
    `leading`, rounded-square picture in `VibeSongRing`, `_names` with
    `VibeLiveLine` inside `VibeConnectBar`, threads, call / video via
    `VibeCall.startFrom`, more toggles the old actions);
    `lib/vibe/vibe_live_line.dart` has `VibeLiveLine` and `VibeSongRing`.
    `_TopVeil` in `chat_view.dart`: three stacked backdrop blurs plus a
    surface gradient under the island. The island shrinks (`_small`, from
    `controller.scrollController` past 320 px) to back, picture and name
    (width from a `TextPainter`, `AnimatedContainer`).
  - Message menu (owner's direction): the orbit stays, with rounded boxes
    (`_btn` 46, `_r` 134, 31 degrees apart); the hovered one grows outwards
    to 124 x 52 with its label inside and is drawn last. Icons are
    `VibeGlyph` / `VibeGlyphIcon` (`lib/vibe/vibe_glyphs.dart`): SVG-like
    paths on a 24 grid, 1.7 line plus a 22% fill; `off` strikes through.
  - Show Bujji in chats (`VibeBuddy.inChat`, store key
    `keepr.buddy.in_chat`, switch on Bujji's page under Show the buddy):
    off hides the character row in `VibeBuddyBar` (answers still show),
    `_wanderer`, dozing, `BujjiGifts.byBujji` and the drop tray's Bujji.
  - Home rows match the Music app's song rows: `RoundedSuperellipseBorder`
    (corner 12, hairline `outlineVariant` .35), placeholders in
    `primaryContainer`; `Avatar` no longer clips the picture with its own
    radius when a `shapeBorder` is given; text shadows removed (`_softShadow`
    and the title's); no gap between rows; tabular times.
  - Nearby mockups on the canvas ("Nearby: chat with phones around you"),
    with the four decisions and my picks in its note; the turned-down Bujji
    sign-in boards are gone from the canvas.
- On `vibe-next` after 3.1.178 (2026-11-30, not built yet; Keepr check
  passes):
  - Chat search is an island (`_SearchIsland` in `chat_view.dart`) with the
    veil under it; the bar's own search actions are gone.
  - Pane dim: `showVibeSheet` pushes `VibeSheetRoute` (in
    `vibe_sheet_drag.dart`), whose `buildModalBarrier` draws the dim from
    `shown` (set by `VibeSheetDragClose._depth`). The old extra overlay
    entry was moved above the pane by the navigator's `rearrange`.
  - Veil under the island is 6 px below it (was 40).
  - Wallpaper: `VibeWallpaperPhoto` (the chat's photo look, shared by the
    chat and the previews), `VibeWallpaperPaint(pattern:)` for live
    previews, Motion (`AppSettings.vibeWallpaperMotion` /
    `vibeWallpaperMotionAmount`, `VibeParallax`: accelerometer at game
    rate against a slow resting angle, glides on a ticker only while
    moving, up to 36 px, scaled so no edge shows).
  - Quiet island (the owner's pick, "Top bar 1" on the canvas): `round` in
    `ChatTitlePill` is a plain `IconButton`, `_BackUnread(plain: true)` in
    the island, picture 38 without the presence dot, name 16 w600, no
    verified / quantum-safe marks, Call and More; More shows Video call
    plus `widget.actions`.
  - Chat details page (owner's pick "Chat details: B top, A tiles",
    `DetailsMix` on the canvas, with the living portrait when they picked
    one): `VibeDmDetail.build` in `vibe_dm_detail.dart` uses `VibeCard`,
    `VibeSettingsRow`, `VibeSectionLabel`, `VibeRoundButton` (imported with
    `show`, since `vibe_settings_style.dart` has its own `VibeGroups`);
    `_MediaStrip` reads the newest photos from the phone's own timeline
    (`getTimeline(limit: 80)`, then `cancelSubscriptions`); `_ChatSettings`
    is the This chat card plus Block (`ignoreUser`) and Leave. The tree
    widgets (`vibe_tree.dart`) are no longer used here.
  - Home (2026-11-30): `_BigTop` draws one "Chats" (FittedBox in a
    `Positioned`) that scales 40 -> 19 and moves from under the buttons to
    the bar's middle by `_homeLift` (scroll / 96, ease in out); the space
    under the buttons folds with it. No chats yet (`client.prevBatch` set,
    no rooms or spaces): `VibeHomeEmpty` (`vibe_home_empty.dart`) replaces
    the list and `_HomeTop(empty:)` hides the filters. The + screen slides
    like a page (`_pageOver` / `_drift` in the home's switcher).
- On `vibe-next` after 3.1.179 (2026-11-30, not built yet):
  - Hold menu as a deck of cards: motion study (private artifact "Message
    menu deck") with A, fanned hand (rising from the message's end, the
    reactions under the message) and B, spread deck (a tumbled stack from
    the message's top, the lifted card slides out and the ones below make
    room). Waiting for the owner's pick. For the build: blur the chat once
    (a snapshot) and only fade it, cards move by transform and opacity
    only; today's orbit animates a full-screen `BackdropFilter` sigma every
    frame (`vibe_message_orbit.dart`), which is the stutter.
  - Hold menu built as the owner's pick A (fanned hand) in
    `vibe_message_orbit.dart`: `_takeShot` blurs a 0.25x picture of the chat
    once (`toImageSync`, shown with `RawImage`, only faded); cards dealt from
    the message's end sweep round a pivot at the screen edge (`_pivot`,
    `_angles`, radius from the width), hit-tested by angle in `_near`;
    reactions in a pill (`_reactionPill`). In 3.1.180.
  - 2026-12-01: the bend under the island (`VibeFoldIn`) is removed for
    good (the owner found it made things worse); items are a plain
    `RepaintBoundary` again. The hold menu's cards are now small (112 x 38,
    `_cardW`, `_cardH`, `_gap` 6) in a column beside the message (`_slots`,
    `_turns`): level with it they stand 12 px off its free edge, past it they
    curl up to 64 px in under (or over) it with a turn up to 0.14 rad; one
    card height plus 6 px apart, so none overlaps. `_near` picks the slot by
    row. Reactions pill on the other side.
  - Quantum-safe checks: `VibePq.missing(room)` lists devices without a
    checked key (shown under the switch in the chat's encryption settings),
    `VibePq.sealed(event)` (null / true / false) for message info's
    "Quantum-safe (beta)" row. The owner's test message "Hmmmm" had no
    layer, so a device in that chat has no key yet.
- On `vibe-next` (2026-12-01): link safety after the CERT-In WhatsApp
  advisory: `UrlLauncher.launchUrl` asks before any non-web link (except
  geo with coordinates) and shows look-alike (punycode) hosts both ways
  before opening; `vibe_link_preview.dart` opens through `UrlLauncher` and
  shows the real host, not `og:site_name`. Audit: no raw SQL (SDK uses bound
  parameters, sqlcipher), system CAs only, no certificate bypass.
- Open threads of work:
  - Google Play: the owner applied for production access (2026-11-20). The
    Play listing still shows the old mockups from before the redesign (the
    README images were given to him as a stopgap); new store screenshots are
    to be made. 3.1.165 (code 165) is uploaded to "Closed testing - Alpha"
    and sent for review with new screenshots, feature graphic and two
    declarations. Foreground services: camera, microphone, phone call (calls),
    location (live location), remote messaging entered as "Other" (Direct
    connection / built-in notifications keep a connection open), with videos.
    Full-screen intent: "Making and receiving calls", pre-granted Yes. Most of
    these come from flutter_callkit_incoming's own manifest. If Google rejects
    remote messaging, the Play build needs another way to keep that
    connection. Keepr doesn't ask for full-screen intent itself
    (`canUseFullScreenIntent`), so without approval calls show as a floating
    notification on Android 14+. Play bundles come from "Keepr for Google
    Play" (`vibe-play.yml`).
  - "Could not be sent": the owner's report was messages failing quickly
    offline; the two-day waiting change above is the fix (not released).
  - Nearby (offline chat over Bluetooth): steps 1 to 3 built 2026-12-01 (the
    owner asked for all of it while away); how it's built and what's left
    (tests on real phones, iPhone, changing ids) is in `docs/nearby.md`.
    Kotlin in `android/app/src/main/kotlin/app/vibe/chat/nearby/` (engine
    `NearbyMesh.kt` has no Android in it: `tools/nearby_sim/run.sh` runs it in
    a JVM simulation), Dart in `lib/vibe/nearby/`. Google Play: the
    new foreground service type connectedDevice (Nearby) needs a declaration
    with a short video before a Play release.
  - FluffyChat leftovers (audit 2026-11-20 against FluffyChat 2.11.6):
    app, launcher, notification, splash and web icons are Keepr's. Left:
    screens still mostly FluffyChat's layout: chat search, call page,
    stickers and emotes settings, encryption and access settings, backup
    setup (bootstrap), lock screen, event info, the adaptive dialogs and
    the photo editor in `send_file_dialog.dart`: all restyled 2026-11-29
    from the owner's approved mockups ("Screens still in the old layout" on
    the canvas): questions (`_DialogPane` answers in `vibe_dialog.dart`,
    `vibeDangerAnswer`), `lock_screen.dart` (own overlay entry, redrawn via
    `setState`; `AppLock.pinLength`), `event_info_dialog.dart` (Seen by from
    the timeline), `store_recovery_key_view.dart`, chat search, chat access
    page (`VibeTitledPage`), call bar (`_ControlBar`), stickers grid
    (`_editEmote`), photos (`_photos` in `send_file_dialog.dart`,
    `Dialog.fullscreen`). Not tried on a phone yet. Also done 2026-11-29:
    icons are all `_rounded` (27 `_outlined` kept where they pair with a
    filled one for on/off), Classic call and notification sounds are
    Keepr's own (`scratchpad` `classic_calls.py`), `call.ogg` / `phone.ogg`
    removed, the iPhone share target is "Keepr Share" and FluffyChat's
    unused Firebase file is gone (an iOS build hasn't run since; the
    target rename needs one to confirm). Left:
    `assets/logo/mini/logo_font_mini.png` says Vibe (unused); macOS
    PRODUCT_NAME is Vibe. Keep: the AGPL credit (About page, SPDX lines)
    and the `im.fluffychat.*` / `chat.fluffy.*` storage and account data
    keys and the `fluffychat_push` channel id (renaming them would lose
    people's settings and data).
  - Post-quantum: steps 1 to 3 are in the code (`packages/keepr_pq`,
    `lib/vibe/vibe_pq.dart`) even though the boxes in `docs/post-quantum.md`
    aren't ticked; step 4 is in too: `VibePq.wanted` (the chat's own switch
    in `chat.keepr.pq_chats`, else `AppSettings.vibePqDirect`, on by
    default as it worked before), "Quantum-safe (Keepr only)" in the chat's
    encryption settings, the default and "Reset quantum-safe keys"
    (`VibePq.reset`: new key pair, chat keys kept, republished in direct
    chats) in Security. Next is step 5 (testing).
- While the owner is away (until about 2026-12-16), a daily scheduled task
  watches for critical or high security fixes (Matrix SDK, vodozemac,
  FluffyChat, packages Keepr uses). It fixes them on a `hotfix/…` branch made
  from `Vibe`, releases the Android APK only, merges `Vibe` back into
  `vibe-next`, and logs everything, including lower ones left for the owner,
  in `docs/security-watch.md`.
- Mockups live on the owner's design canvas (a private claude.ai artifact);
  ask the owner for screenshots if a design is needed.
