# Keepr on Google Play: listing and forms

Everything to paste into the Play Console. Check each answer against the app
before submitting; you are the one declaring it to Google.

## Build

Actions → **Keepr for Google Play (app bundle)** → Run. Download the `.aab`
under the run's **Artifacts** and upload it in the Play Console.

`app.keepr.chat` is taken on Google Play by another developer, so the Play
version is its own app, **`app.vibe.chat`** (the workflow sets it; GitHub keeps
`app.keepr.chat`). Both can be installed side by side and each updates from its
own store. It's signed with the same key. Otherwise it's the same app, except: no built-in updater, no "install apps" permission
(Play does the updating) and no photo-library permission (Play allows that
only for gallery-type apps, so the attach sheet opens the system photo picker
instead of its own gallery grid).

## Store listing

**App name** (max 30): `Keepr – Secure Chat`

Google Play's metadata policy doesn't allow other companies' brand names in
the listing, so it never mentions Discord (or Telegram, WhatsApp...). "Matrix"
is a trademark of The Matrix.org Foundation, so it isn't in the app name
either; the description only says Keepr *works with* the Matrix protocol, which
the Foundation's trademark policy allows. No Matrix logo anywhere.

**Short description** (max 80):
`Encrypted chat with servers and channels. No ads, no tracking.`

**Full description** (max 4000):

```
Keepr is a free, open-source messenger with a server-and-channel layout. It works with the Matrix protocol, the open standard for secure chat, so you can talk to people on other Matrix apps too. Keepr is an independent app, not made by or affiliated with The Matrix.org Foundation.

PRIVATE BY DESIGN
• End-to-end encryption for direct messages and private groups
• Strict encryption mode that changes keys more often
• No ads, no analytics, no trackers (MobSF finds 0 of 432 known trackers)
• No phone number needed: sign in with any Matrix account, or create one in the app
• Keepr has no servers of its own: your account lives on the Matrix server you choose

FEELS LIKE HOME
• Server rail, direct-message panes and communities
• Reply threads, reactions, stickers, custom emoji and big-emoji messages
• Voice and video calls
• Music links turn into player cards
• Lock or hide chats, disappearing messages, send later
• Encrypted chat backups with your own password

NOTIFICATIONS WITHOUT GOOGLE
Keepr keeps its own connection to your Matrix server, or uses ntfy. No Google push service is involved.

OPEN AND CHECKED
The full source is public (AGPL-3.0). Every release is scanned on VirusTotal and with MobSF, CodeQL and OSV-Scanner, and every change is listed in the changelog.
Source: https://github.com/blackshadowde/Keepr
Privacy policy: https://github.com/blackshadowde/Keepr/blob/Vibe/PRIVACY.md

Keepr is based on FluffyChat and is built with the help of AI tools; all changes are reviewed and tested by the developer.
```

**Category:** Communication. **Tags:** Messaging, Chat.
**Contact email:** your public support email. **Website:** https://get-keepr.github.io

**Graphics:** app icon 512×512 PNG, feature graphic 1024×500, at least 2
phone screenshots (the website's `site/assets/*.webp` are a start; Play wants
PNG or JPEG).

## Policy links

- **Privacy policy:** https://github.com/blackshadowde/Keepr/blob/Vibe/PRIVACY.md
- **Account deletion** (required, Keepr can create Matrix accounts):
  https://get-keepr.github.io/delete-account.html (in the app: Settings →
  Security & sign-in → Delete account)
- **Terms of use** (user-content policy): https://get-keepr.github.io/terms.html.
  The sign-in screen says "By continuing you agree to the Terms".
- **Child safety standards** (only required for Social/Dating/anonymous chat
  apps; Keepr is Communication, but the page exists anyway):
  https://get-keepr.github.io/terms.html#child-safety

## User content (chat apps)

| Requirement | Where in Keepr |
| --- | --- |
| Report a message | Long-press it → **Report** (goes to the user's server admins) |
| Report / block a user | Their profile → **Report** / **Block** |
| Moderation | Group admins and moderators remove messages and members; server admins act on reports |
| Terms that ban abuse, illegal content and CSAM | terms.html, agreed to on the sign-in screen |

## App access

Reviewers need to sign in. Create a test Matrix account and give its username
and password under **App content → App access** (it may be called Sign-in
details).

- Make it on `unredacted.org`, the server the sign-in page starts with, so the
  reviewer has nothing to pick.
- It must work from anywhere and keep working: no email code, no second step.
  Sign in with it on a fresh install before each submission.
- Put two or three chats in it, so the app isn't empty.
- Instructions, in English: "Tap Sign in, enter the username and password, tap
  Log in. On Unlock your older messages tap Not now. The app needs internet
  access to matrix.unredacted.org."

## Rejections so far

- **Broken Functionality, unresponsive UI elements (2026-12-07).** Google's
  pictures show "Can't reach the server" for unredacted.org and matrix.org
  alike: no connection at all on their side. The likely cause: Keepr ignored
  the network's proxy setting. It uses it now (`lib/utils/system_proxy.dart`)
  and tries three times before giving up.
- **16 KB memory pages.** The production release is an old bundle. Every 64-bit
  library in 3.1.179 supports them, and "Keepr for Google Play" now stops if
  one doesn't. Send a new bundle to every track that still has an old one.

## The next bundle (2026-12-31)

- Version code 192 (`keepr-play-3.1.192`), from `vibe-next`. Leave 191 in the
  internal test: 192 also says what is wrong when a server can't be reached and
  opens a server's own sign-in page by itself. Not tried: whether Google's
  reviewers can connect now. The proxy is the likely cause, not a proven one.
- **Nearby isn't in it** (`VibeNearby.supported`, and the workflow takes out its
  service and Bluetooth permissions): its `connectedDevice` service would need a
  declaration with a video. Add it in a later update.
- The workflow prints what the finished app asks for; the declarations have to
  match that list.
- Upload to **Internal testing** first, install it from Play, sign in with the
  reviewer's account, then promote the same bundle to Production.

What's new (max 500):

```
• Connects on networks that use a proxy, and tries again by itself
• New look: soft light and see-through cards, with your theme's colours
• Tablet layout: chats beside each other
• Choose one card or separate bubbles for messages
• New message menu, notices and chat header
• Save all photos of a stack at once
• Smoother scrolling and many fixes
```

## Data safety (draft)

Keepr sends data only to the Matrix server the user picks, never to the
developer. Google still counts data sent to a server as "collected", so
declare it:

| Data type | Collected | Shared | Why | Optional |
| --- | --- | --- | --- | --- |
| Personal info: name (display name), user IDs | Yes | No | App functionality, account management | Name optional |
| Messages: other in-app messages | Yes | No | App functionality | Required |
| Photos and videos | Yes | No | App functionality (when the user sends them) | Optional |
| Audio (voice messages, calls) | Yes | No | App functionality | Optional |
| Files and docs | Yes | No | App functionality | Optional |
| Contacts | Yes | No | App functionality (only a contact the user chooses to send) | Optional |
| Location: precise | Yes | No | App functionality (only when the user shares a location) | Optional |

- **Encrypted in transit:** Yes (HTTPS; plus end-to-end encryption in encrypted chats).
- **Users can request deletion:** Yes (link above).
- **Not collected:** device or other IDs for tracking, app activity,
  analytics, crash logs sent automatically, financial info, health.

## Permission declarations

| Item | What to declare |
| --- | --- |
| Foreground service: **remoteMessaging** | "Keepr can keep its own connection to the user's Matrix server so messages arrive without Google's push service. The user turns this on in Settings → Notifications; a permanent notification shows while it runs." Play may ask for a short screen recording. |
| Foreground service: **shortService** | "Finishes sending a file the user just sent if they leave the app." |
| **Ignore battery optimisations** | Requested so the direct connection keeps delivering messages; real-time chat is the core feature. Expect questions; if Play refuses, the Play build can skip this request. |
| Camera, microphone, contacts, location | Each is asked for only when the user uses that feature (calls, voice messages, sharing a contact or location). |
| Photos and videos | **No permission** in the Play build: sending uses the system photo picker; saving to the gallery needs no permission on Android 10+. Answer "No" if Play asks about READ_MEDIA_IMAGES / READ_MEDIA_VIDEO. |

## Content rating

Communication app with user-to-user messaging: answer **Yes** to "users can
interact / exchange content". Rating is usually Teen or similar.

## Closed test (new personal accounts)

At least **12 testers** keep the app installed for **14 days** before a public
release can be requested. Add their Google account emails as testers under
**Testing → Closed testing**.
