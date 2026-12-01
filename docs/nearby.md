# Nearby: offline chat over Bluetooth (plan)

Chat with Keepr phones around you with no internet, no server and no
account. Messages hop from phone to phone (mesh) and wait for people who are
out of range (store and forward). Separate from Matrix: nothing here touches
the Matrix account, rooms or keys.

Status (2026-12-01): steps 1 to 3 are built (Android). Not yet tried on real
phones; the mesh was checked in a simulation (phones in a line, lost frames,
crossing handshakes, store and forward, sync) and Keepr's Noise handshake was
checked against bitchat's own Noise library. Steps are checked off as they land.

## How it's built

- `android/app/src/main/kotlin/app/vibe/chat/nearby/`
  - `NearbyCrypto.kt`: X25519, Ed25519, ChaCha20-Poly1305, SHA-256 (Bouncy
    Castle `bcprov-jdk18on`), Noise XX (`HandshakeXX`) and a one-way Noise X
    (`SealX`) for notes other phones carry.
  - `NearbyWire.kt`: bitchat's packet layout (v1/v2, flags, compression with
    raw deflate, padding to 256/512/1024/2048, signature over the packet with
    TTL 0), fragments (469 bytes max per piece, 512 per write), announce TLV
    (plus a Keepr mark, TLV 0x4B), private message TLV, the sync request with
    its Golomb-coded set.
  - `NearbyMesh.kt`: the engine on one thread, no Android in it (tested on a
    plain JVM): seen list, signature checks, relay (TTL, 10-220 ms, fanout
    when more than 4 links, TTL 5 cap with 6+ links), sessions and handshake
    collisions (the higher id yields), outbox (retry every 10 s, then slower,
    for a day), couriers (`T.COURIER` = 0x4B, Keepr only: deposited with TTL 0
    to up to 3 Keepr neighbours, held 24 h, 16 KiB, favourites 5 / others 2,
    forwarded with TTL 7 when the person shows up), sync every 15 s.
  - `NearbyBle.kt`: GATT server + advertiser (service data = our 8-byte id),
    scanner (8 s on / 2 s off; 3 / 27 when nothing is linked and the screen is
    off), clients (MTU 517, notifications), one frame in flight per link.
  - `NearbyService.kt`: `KeeprNearby` (thread, load/save, notifications),
    `NearbyStore` (keys and state encrypted with an Android Keystore AES key),
    `NearbyService` (foreground, type connectedDevice, Stop, Bluetooth on/off,
    Stop when I leave Keepr via `onTaskRemoved`), `NearbyChannel`
    (`keepr/nearby`, `keepr/nearby/events`).
- `lib/vibe/nearby/vibe_nearby.dart` (state, channel, permissions) and
  `vibe_nearby_pages.dart` (the screens). Entry points: Settings > Nearby, the
  empty home's Nearby tile, Nearby's notifications.
- Decisions taken (the owner's picks on the canvas): bitchat's format and
  service (Talk to bitchat phones too only hides or shows them; their packets
  are always relayed so the mesh holds together), encryption in Kotlin, a
  random name, off until turned on. Couriers are Keepr only (bitchat has no
  matching packet).

## What the research found

Source: bitchat's protocol whitepaper v2.0 (permissionlesstech/bitchat,
WHITEPAPER.md, July 2026).

**Licences**
- bitchat (iOS): released into the public domain. Its design and code can be
  reused freely.
- bitchat-android (permissionlesstech/bitchat-android): the repo shows
  GPL-3.0 in its sidebar but its readme says public domain. GPL-3.0 can be
  combined with Keepr's AGPL-3.0, so either way we may reuse it. Check the
  LICENSE file before copying any code, and credit it in the changelog.

**How bitchat's mesh works (numbers to copy)**
- Every phone is both a BLE central and a peripheral (GATT server + client).
- Packet: version, type, TTL, timestamp, flags, 8-byte sender ID, optional
  8-byte recipient ID, payload, optional Ed25519 signature. The signature
  leaves out the TTL so relays can lower it. v2 can carry a source route.
- TTL 7 at the start. In crowded spots (6+ links) broadcasts are capped at 5.
- Duplicates are dropped with a "seen" list: 1000 entries, 5 minutes, keyed
  by sender + timestamp + type + payload hash.
- Relays wait a random 10–220 ms before passing a packet on, and send
  broadcasts to about log2(links) neighbours, never back the way it came.
- Big packets are split into ~469-byte pieces (8-byte piece ID, index/total).
  Reassembly: 128 at once, 30 s timeout, 1 MiB max.
- Encrypted packets are padded to 256/512/1024/2048 bytes so their size
  says less.
- Live private chats: Noise XX, Curve25519 + ChaCha20-Poly1305 + SHA-256.
- Identity: a Curve25519 key (Noise) and an Ed25519 key (signatures). The
  8-byte peer ID is the start of the SHA-256 of the Noise key.
- Store and forward:
  - the sender's outbox keeps 100 messages per person for 24 h, with up to
    8 retries
  - up to 3 phones ("couriers") carry a sealed message (Noise X, one way),
    24 h, 16 KiB max
  - favourites may leave 5 messages each with a courier, others 2
  - history sync: 1000 recent packets compared about every 15 s, kept 6 h
- Weak points they admit: the peer ID never changes (can be tracked) and
  metadata is the weakest part. Courier messages have no forward secrecy.

**Flutter side**
- `bluetooth_low_energy` (pub.dev, 6.2.x) does both roles on Android. On
  iOS the GATT server is partial (no connection events). Fine for testing,
  but not for an always-on mesh.
- An always-on mesh on Android needs a foreground service, which a Flutter
  plugin can't run reliably. So the radio and relaying go in native Kotlin
  (like bitchat-android's `MeshForegroundService`). Dart gets the messages
  through a method channel, the same way `VibeCheckWorker` and the other
  native helpers do.
- Crypto in Dart: the `cryptography` package has X25519, Ed25519,
  ChaCha20-Poly1305 and SHA-256. Noise XX is a small state machine on top
  (or the Kotlin side does it, see the decision below).

## Decisions to make before building

1. **Talk to bitchat phones too, or Keepr only?** If we follow bitchat's
   wire format exactly, Keepr users can also chat with bitchat users nearby,
   and the mesh gets much bigger. That means using their service UUID and
   packet types as they are. Recommended: yes, compatible.
2. **Where the crypto runs.** In Kotlin, next to the radio (works when the
   app is closed). Or in Dart (shares code with iOS later). Recommended:
   Kotlin on Android first. iOS gets its own Swift copy later, as bitchat
   does.
3. **Nickname.** Random by default, or the Matrix display name. Recommended:
   random, changeable, never the Matrix ID (so people can't be traced).
4. **Off by default.** Yes. Bluetooth scanning uses battery.

## Android requirements

- Permissions (Android 12+): BLUETOOTH_SCAN (`neverForLocation`),
  BLUETOOTH_ADVERTISE, BLUETOOTH_CONNECT. Android 10–11 need
  ACCESS_FINE_LOCATION for scanning.
- Foreground service type `connectedDevice`, with a "Nearby is on"
  notification that has a Stop button.
- Google Play: declare the `connectedDevice` foreground service in
  App content → Foreground services (short video: turning Nearby on), and
  add "Nearby devices" to the data safety answers (no data leaves the phone
  through us).
- Battery: scan in short bursts (for example 4 s on, 6 s off), and slow down
  when the screen is off and nothing has arrived for a while.

## Roadmap

### Step 1: phone-to-phone (no relaying)
- [x] Kotlin `KeeprNearbyService`: advertise + GATT server + scan +
      client, one service UUID and one characteristic for packets
- [x] Packet encode/decode (format above), fragmenting and reassembly
- [x] Identity keys made on first use, kept in Android Keystore-backed storage
- [x] Noise XX handshake and encrypted private messages
- [x] Public nearby room (signed, not encrypted, as in bitchat)
- [x] Dart side: `lib/vibe/nearby/` channel, models, local message store
- [x] UI: "Nearby" row in the server rail, people around you, the public
      room, private chats; plain wording, no emojis in menus
- [x] Settings → Nearby: on/off, nickname, "Stop when I leave the app"
- [ ] Test between two Android phones

### Step 2: mesh relaying
- [x] TTL, seen list (1000 / 5 min), random 10–220 ms relay delay
- [x] Send broadcasts to ~log2(links) neighbours, never back to the sender
- [x] Private messages relayed as sealed packets (relays can't read them)
- [x] Padding to 256/512/1024/2048
- [x] Show how many hops a message took (optional)
- [ ] Test with 3 phones in a line (A can't reach C directly)

### Step 3: store and forward
- [x] Outbox: 100 per person, 24 h, up to 8 retries, delivered when they
      come in range
- [x] Couriers: up to 3 phones carry a sealed message (24 h, 16 KiB),
      with deposit limits (favourites 5, others 2)
- [x] History sync every ~15 s with new neighbours (last 6 h, 1000 packets)
- [x] Delivered / read ticks across the mesh
- [x] Favourites (people you trust as couriers)
- [x] "Wipe Nearby" in settings (keys, history, outbox)

### Later
- [ ] iPhone (Swift, CoreBluetooth; works mainly while Keepr is open)
- [ ] Changing peer IDs so phones can't be tracked over time
- [ ] Bridging over the internet when one phone has signal (optional)
