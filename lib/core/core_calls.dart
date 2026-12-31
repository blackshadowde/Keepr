// SPDX-License-Identifier: AGPL-3.0-or-later

// The Matrix side of a call: who is in it, telling the others, and handing
// round the keys for its sound and picture. The sound and picture themselves
// go over LiveKit, on the screens' side.
import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:keepr_matrix/matrix_sdk_ffi.dart' as rust;
import 'package:keepr_matrix/ruma_events.dart' as events;

import 'core_server.dart';

/// A device that's in a chat's call.
class CoreCallSeat {
  /// What everybody in a call sets in the chat about itself.
  static const type = 'org.matrix.msc3401.call.member';

  /// Longer than this without a sign of life: they're gone.
  static const _life = Duration(hours: 4);

  final String person;
  final String device;
  final bool video;
  final DateTime until;

  /// The call servers they can use.
  final List<String> places;
  const CoreCallSeat({
    required this.person,
    required this.device,
    required this.until,
    this.video = true,
    this.places = const [],
  });

  /// How LiveKit calls them.
  String get id => '$person:$device';

  /// Null for someone who left, or whose time ran out, or when it's no call
  /// of the chat as a whole.
  static CoreCallSeat? read({
    required String sender,
    required Map<String, Object?> content,
    required int? at,
    required DateTime now,
  }) {
    final device = content['device_id'];
    if (device is! String || device.isEmpty) return null;
    if (content['application'] != 'm.call' ||
        (content['call_id'] ?? '') != '' ||
        (content['scope'] ?? 'm.room') != 'm.room') {
      return null;
    }
    final focus = content['focus_active'];
    if (focus is! Map || focus['type'] != 'livekit') return null;
    final since = content['created_at'] ?? at;
    if (since is! int) return null;
    final lasts = content['expires'];
    final until = DateTime.fromMillisecondsSinceEpoch(since).add(
      lasts is int ? Duration(milliseconds: lasts) : _life,
    );
    if (!until.isAfter(now)) return null;
    final places = content['foci_preferred'];
    return CoreCallSeat(
      person: sender,
      device: device,
      until: until,
      video: content['m.call.intent'] != 'voice',
      places: [
        if (places is List)
          for (final p in places)
            if (p is Map && p['type'] == 'livekit')
              if (p['livekit_service_url'] case final String url)
                if (coreSafePlace(url)) url,
      ],
    );
  }

  static Map<String, Object?> content({
    required String person,
    required String device,
    required String chat,
    required List<String> places,
    required bool video,
    required DateTime now,
  }) => {
    'application': 'm.call',
    'call_id': '',
    'scope': 'm.room',
    'device_id': device,
    'membershipID': '$person:$device',
    'created_at': now.millisecondsSinceEpoch,
    'expires': _life.inMilliseconds,
    'm.call.intent': video ? 'video' : 'voice',
    'focus_active': {
      'type': 'livekit',
      'focus_selection': 'oldest_membership',
    },
    'foci_preferred': [
      for (final url in places)
        {
          'type': 'livekit',
          'livekit_service_url': url,
          'livekit_alias': chat,
        },
    ],
  };
}

/// Only over a safe connection: others in the chat can name these.
bool coreSafePlace(String url) {
  final u = Uri.tryParse(url);
  return u != null && u.scheme == 'https' && u.host.isNotEmpty;
}

/// Someone's key for their sound and picture.
class CoreCallKey {
  final String chat, person, device;
  final int index;
  final Uint8List key;
  const CoreCallKey({
    required this.chat,
    required this.person,
    required this.device,
    required this.index,
    required this.key,
  });

  String get seat => '$person:$device';

  static const type = 'io.element.call.encryption_keys';

  /// [device] is the one that sent it, as the encryption tells. Null when it
  /// speaks for another device, or isn't whole.
  static CoreCallKey? read(
    String sender,
    String? device,
    Map<String, Object?> c,
  ) {
    final keys = c['keys'], member = c['member'], session = c['session'];
    final chat = c['room_id'];
    if (keys is! Map || member is! Map || chat is! String) return null;
    if (session is! Map || (session['call_id'] ?? '') != '') return null;
    final claimed = member['claimed_device_id'];
    final index = keys['index'], key = keys['key'];
    if (claimed is! String || index is! int || key is! String) return null;
    if (device != null && device != claimed) return null;
    if (index < 0 || index > 255) return null;
    try {
      final bytes = base64Decode(base64.normalize(key));
      if (bytes.isEmpty || bytes.length > 64) return null;
      return CoreCallKey(
        chat: chat,
        person: sender,
        device: claimed,
        index: index,
        key: bytes,
      );
    } catch (_) {
      return null;
    }
  }

  Map<String, Object?> content(DateTime now) => {
    'keys': {'index': index, 'key': base64Encode(key)},
    'member': {'id': seat, 'claimed_device_id': device},
    'room_id': chat,
    'session': {'application': 'm.call', 'call_id': '', 'scope': 'm.room'},
    'sent_ts': now.millisecondsSinceEpoch,
  };
}

/// Your own key during a call: who gets it, and when there's a new one.
/// Whoever leaves can't listen on, whoever comes can't hear what was before.
class CoreCallRing {
  /// Takes it into use here.
  final Future<void> Function(Uint8List key, int index) use;
  final Future<void> Function(
    Uint8List key,
    int index,
    List<CoreCallSeat> to,
  )
  send;
  final DateTime Function() now;
  CoreCallRing({
    required this.use,
    required this.send,
    this.now = DateTime.now,
  });

  static final _dice = Random.secure();
  Uint8List? _key;
  int _index = 0;
  DateTime? _made;
  var _has = <String>{};
  Future<void> _line = Future.value();

  /// The others in the call, whenever that may have changed.
  Future<void> seats(List<CoreCallSeat> others) {
    final next = _line.then((_) => _seats(others));
    _line = next.then((_) {}, onError: (_) {});
    return next;
  }

  Future<void> _seats(List<CoreCallSeat> others) async {
    final here = {for (final s in others) s.id};
    final left = _has.difference(here).isNotEmpty;
    final came = here.difference(_has).isNotEmpty;
    if (_key != null && !left && !came) return;
    // several people joining at once get the same one
    final young =
        _made != null && now().difference(_made!) < const Duration(seconds: 15);
    var to = others;
    if (_key != null && !left && young) {
      to = [
        for (final s in others)
          if (!_has.contains(s.id)) s,
      ];
    } else {
      final fresh = Uint8List.fromList([
        for (var i = 0; i < 16; i++) _dice.nextInt(256),
      ]);
      if (_key != null) _index = (_index + 1) % 256;
      await use(fresh, _index);
      _key = fresh;
      _made = now();
      _has = {};
    }
    if (to.isNotEmpty) await send(_key!, _index, to);
    // who wasn't reached is tried again the next time
    _has = here;
  }
}

class _Seats implements rust.RoomStateEventsListener {
  final void Function(List<rust.RoomStateEvent>) heard;
  _Seats(this.heard);
  @override
  void onUpdate(List<rust.RoomStateEvent> events) => heard(events);
}

/// The calls of an account's chats.
class CoreCalls implements rust.ToDeviceMessageListener {
  final rust.Client _client;
  final CoreServer Function() _server;
  CoreCalls(this._client, this._server) {
    _ear = _client.subscribeToCustomToDeviceMessages(
      eventTypes: const [CoreCallKey.type],
      listener: this,
    );
  }

  rust.TaskHandle? _ear;
  final _keys = StreamController<CoreCallKey>.broadcast();

  /// Keys of the others, from calls in any chat.
  Stream<CoreCallKey> get keys => _keys.stream;

  String get _me => _client.userId();
  String get _device => _client.deviceId();

  void close() {
    _ear?.cancel();
    _keys.close();
  }

  @override
  void onMessage(rust.ToDeviceMessage message) {
    final how = message.encryptionInfo;
    // only what came encrypted from them
    if (_keys.isClosed || how?.senderId != message.senderId) return;
    try {
      final c = jsonDecode(message.content);
      if (c is! Map<String, Object?>) return;
      final k = CoreCallKey.read(message.senderId, how!.senderDeviceId, c);
      if (k != null) _keys.add(k);
    } catch (_) {
      // not a key
    }
  }

  rust.Room _room(String chat) {
    final room = _client.getRoom(roomId: chat);
    if (room == null) throw StateError('No such chat');
    return room;
  }

  /// Everybody in a chat's call, whoever is in it longest first. You too.
  Future<List<CoreCallSeat>> seats(String chat) async => _read(
    await _room(chat).stateEvents(
      eventType: events.stateEventTypeFromString(s: CoreCallSeat.type),
    ),
  );

  /// The same, whenever someone comes or goes, or their time runs out.
  Stream<List<CoreCallSeat>> watch(String chat) {
    rust.TaskHandle? ear;
    Timer? tick;
    late final StreamController<List<CoreCallSeat>> out;
    void look() => unawaited(
      seats(chat).then((s) {
        if (!out.isClosed) out.add(s);
      }, onError: (_) {}),
    );
    out = StreamController(
      onListen: () {
        try {
          ear = _room(chat).subscribeToStateEvents(
            eventType: events.stateEventTypeFromString(s: CoreCallSeat.type),
            listener: _Seats((all) {
              if (!out.isClosed) out.add(_read(all));
            }),
          );
        } catch (_) {
          // the chat isn't known (yet): the timer looks again
        }
        look();
        tick = Timer.periodic(const Duration(minutes: 1), (_) => look());
      },
      onCancel: () {
        ear?.cancel();
        tick?.cancel();
        unawaited(out.close());
      },
    );
    return out.stream;
  }

  static List<CoreCallSeat> _read(List<rust.RoomStateEvent> all) {
    final now = DateTime.now();
    final out = <CoreCallSeat>[];
    for (final e in all) {
      try {
        final c = jsonDecode(e.contentJson);
        if (c is! Map<String, Object?>) continue;
        final seat = CoreCallSeat.read(
          sender: e.sender,
          content: c,
          at: e.timestamp,
          now: now,
        );
        if (seat != null) out.add(seat);
      } catch (_) {
        // not ours to understand
      }
    }
    return out..sort((a, b) => a.until.compareTo(b.until));
  }

  bool mine(CoreCallSeat s) => s.person == _me && s.device == _device;

  /// How LiveKit calls this device.
  String get here => '$_me:$_device';

  String get _seat => '_${_me}_${_device}_m.call';

  /// Takes a seat in the call, or renews it.
  Future<void> sit(
    String chat, {
    required List<String> places,
    required bool video,
  }) => _room(chat).sendStateEventRaw(
    eventType: CoreCallSeat.type,
    stateKey: _seat,
    content: jsonEncode(
      CoreCallSeat.content(
        person: _me,
        device: _device,
        chat: chat,
        places: places,
        video: video,
        now: DateTime.now(),
      ),
    ),
  );

  Future<void> leave(String chat) => _room(chat).sendStateEventRaw(
    eventType: CoreCallSeat.type,
    stateKey: _seat,
    content: '{}',
  );

  /// Has the others' phones ring ([person]), or tells a group.
  Future<void> ring(String chat, {String? person}) => _room(chat).sendRaw(
    eventType: 'org.matrix.msc4075.rtc.notification',
    content: jsonEncode({
      'notification_type': person == null ? 'notification' : 'ring',
      'sender_ts': DateTime.now().millisecondsSinceEpoch,
      'lifetime': 30000,
      'm.mentions': person == null
          ? {'room': true}
          : {
              'user_ids': [person],
            },
    }),
  );

  /// Hands your key to the devices in the call, encrypted for each.
  Future<void> share(
    String chat,
    Uint8List key,
    int index,
    List<CoreCallSeat> to,
  ) async {
    final some = <String, List<String>>{};
    for (final person in {for (final s in to) s.person}) {
      final known = await _client.encryption().knownDevices(userId: person);
      final ids = [
        for (final d in known)
          if (!d.isBlocked &&
              to.any((s) => s.person == person && s.device == d.deviceId))
            d.deviceId,
      ];
      if (ids.isNotEmpty) some[person] = ids;
    }
    if (some.isEmpty) return;
    await _client.sendEncryptedToDeviceMessage(
      eventType: CoreCallKey.type,
      recipients: some,
      content: jsonEncode(
        CoreCallKey(
          chat: chat,
          person: _me,
          device: _device,
          index: index,
          key: key,
        ).content(DateTime.now()),
      ),
    );
  }

  /// The call servers this account can use, the best first.
  Future<List<String>> places() async =>
      (await _server().callPlaces()).where(coreSafePlace).toList();

  /// The way into the call on one of [places].
  Future<({String url, String pass})> pass(
    String chat,
    List<String> places,
  ) => _server().callPass(chat, _device, places.where(coreSafePlace));
}
