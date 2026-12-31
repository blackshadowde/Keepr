// SPDX-License-Identifier: AGPL-3.0-or-later
// Nearby: chat with phones around you over Bluetooth, with no internet and
// no account. The radio, the encryption and the relaying run in Android
// (a foreground service, so it keeps going with Keepr closed); this side
// shows it and passes on what you type.

import 'dart:async';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';

import 'package:vibe/utils/platform_infos.dart';
import 'package:vibe/vibe/vibe_updater.dart';
import 'package:vibe/widgets/vibe_app.dart';

class NearbyPeer {
  final String id;
  final String nick;
  final bool keepr;
  final bool close;
  final int hops;
  final bool here;
  final int lastSeen;
  final bool favourite;
  final bool secure;

  const NearbyPeer({
    required this.id,
    required this.nick,
    required this.keepr,
    required this.close,
    required this.hops,
    required this.here,
    required this.lastSeen,
    required this.favourite,
    required this.secure,
  });

  factory NearbyPeer.from(Map m) => NearbyPeer(
    id: m['id'] as String,
    nick: m['nick'] as String? ?? 'anon',
    keepr: m['keepr'] == true,
    close: m['close'] == true,
    hops: (m['hops'] as num?)?.toInt() ?? 0,
    here: m['here'] == true,
    lastSeen: (m['lastSeen'] as num?)?.toInt() ?? 0,
    favourite: m['favourite'] == true,
    secure: m['secure'] == true,
  );

  /// A short code after the name, so two people with the same name can be told apart.
  String get code => id.substring(0, 4);

  /// Where they are, in plain words.
  String get where {
    if (close) return 'Close by';
    if (here) return hops <= 1 ? '1 phone away' : '$hops phones away';
    return 'Out of range';
  }
}

class NearbyMessage {
  final String id;
  final String chat;
  final String from;
  final String nick;
  final String text;
  final int ts;
  final bool mine;
  final String status;
  final int hops;
  final int carriers;
  final bool unread;
  final bool keepr;

  const NearbyMessage({
    required this.id,
    required this.chat,
    required this.from,
    required this.nick,
    required this.text,
    required this.ts,
    required this.mine,
    required this.status,
    required this.hops,
    required this.carriers,
    required this.unread,
    required this.keepr,
  });

  factory NearbyMessage.from(Map m) => NearbyMessage(
    id: m['id'] as String,
    chat: m['chat'] as String,
    from: m['from'] as String,
    nick: m['nick'] as String? ?? 'anon',
    text: m['text'] as String? ?? '',
    ts: (m['ts'] as num).toInt(),
    mine: m['mine'] == true,
    status: m['status'] as String? ?? '',
    hops: (m['hops'] as num?)?.toInt() ?? 0,
    carriers: (m['carriers'] as num?)?.toInt() ?? 0,
    unread: m['unread'] == true,
    keepr: m['keepr'] != false,
  );

  DateTime get time => DateTime.fromMillisecondsSinceEpoch(ts);
}

class NearbyWaiting {
  final String peer;
  final String nick;
  final int count;
  final int carriers;
  const NearbyWaiting(this.peer, this.nick, this.count, this.carriers);
}

class NearbyState {
  final bool loaded;
  final bool on;
  final bool wanted;
  final String? error;
  final String myId;
  final String nick;
  final List<NearbyPeer> peers;
  final List<NearbyMessage> messages;
  final List<NearbyWaiting> waiting;
  final int carrying;
  final bool stopOnLeave;
  final bool others;
  final bool locationOff;

  const NearbyState({
    this.loaded = false,
    this.on = false,
    this.wanted = false,
    this.error,
    this.myId = '',
    this.nick = '',
    this.peers = const [],
    this.messages = const [],
    this.waiting = const [],
    this.carrying = 0,
    this.stopOnLeave = false,
    this.others = true,
    this.locationOff = false,
  });

  factory NearbyState.from(Map m) {
    final me = (m['me'] as Map?) ?? const {};
    final msgs = ((m['messages'] as List?) ?? const [])
        .map((e) => NearbyMessage.from(e as Map))
        .toList()
      ..sort((a, b) => a.ts.compareTo(b.ts));
    return NearbyState(
      loaded: true,
      on: m['on'] == true,
      wanted: m['wanted'] == true,
      error: m['error'] as String?,
      myId: me['id'] as String? ?? '',
      nick: me['nick'] as String? ?? '',
      peers: ((m['peers'] as List?) ?? const [])
          .map((e) => NearbyPeer.from(e as Map))
          .toList(),
      messages: msgs,
      waiting: ((m['waiting'] as List?) ?? const []).map((e) {
        final w = e as Map;
        return NearbyWaiting(
          w['peer'] as String,
          w['nick'] as String? ?? 'someone',
          (w['count'] as num?)?.toInt() ?? 0,
          (w['carriers'] as num?)?.toInt() ?? 0,
        );
      }).toList(),
      carrying: (m['carrying'] as num?)?.toInt() ?? 0,
      stopOnLeave: m['stopOnLeave'] == true,
      others: m['others'] != false,
      locationOff: m['locationOff'] == true,
    );
  }

  NearbyState withMessage(NearbyMessage m) {
    final list = [...messages];
    final i = list.indexWhere((x) => x.id == m.id);
    if (i >= 0) {
      list[i] = m;
    } else {
      list.add(m);
      list.sort((a, b) => a.ts.compareTo(b.ts));
    }
    return NearbyState(
      loaded: loaded,
      on: on,
      wanted: wanted,
      error: error,
      myId: myId,
      nick: nick,
      peers: peers,
      messages: list,
      waiting: waiting,
      carrying: carrying,
      stopOnLeave: stopOnLeave,
      others: others,
      locationOff: locationOff,
    );
  }

  /// People shown: bitchat phones only when you talk to them too.
  List<NearbyPeer> get shownPeers =>
      peers.where((p) => others || p.keepr).toList();

  List<NearbyMessage> inChat(String chat) => messages
      .where((m) => m.chat == chat && (others || m.keepr || m.mine))
      .toList();

  int unreadIn(String chat) =>
      messages.where((m) => m.chat == chat && m.unread && (others || m.keepr)).length;

  int get unreadPrivate => messages
      .where((m) => m.chat != everyone && m.unread && (others || m.keepr))
      .length;

  NearbyPeer? peer(String id) {
    for (final p in peers) {
      if (p.id == id) return p;
    }
    return null;
  }

  static const everyone = 'everyone';
}

abstract class VibeNearby {
  static const _ch = MethodChannel('keepr/nearby');
  static const _ev = EventChannel('keepr/nearby/events');

  static final state = ValueNotifier<NearbyState>(const NearbyState());
  static StreamSubscription? _sub;
  static Timer? _later;

  /// Nearby needs Android's Bluetooth radio in both roles. Not in the Google
  /// Play version yet: Play wants its Bluetooth service explained first.
  static bool get supported => PlatformInfos.isAndroid && !VibeUpdater.fromPlay;

  static void init() {
    if (!supported || _sub != null) return;
    _sub = _ev.receiveBroadcastStream().listen(_onEvent, onError: (_) {});
    refresh();
    _ch.invokeMethod<bool>('takeOpen').then((open) {
      if (open == true) _open();
    }, onError: (_) {});
  }

  static Future<void> refresh() async {
    if (!supported) return;
    try {
      final m = await _ch.invokeMethod<Map>('state');
      if (m != null) state.value = NearbyState.from(m);
    } catch (e) {
      debugPrint('Nearby: $e');
    }
  }

  static void _onEvent(dynamic e) {
    if (e is! Map) return;
    switch (e['kind']) {
      case 'message':
      case 'private':
        final m = e['message'];
        if (m is Map) state.value = state.value.withMessage(NearbyMessage.from(m));
        // the waiting list and unread counts follow
        _soon();
      case 'open':
        _open();
      default:
        _soon();
    }
  }

  static void _soon() {
    _later?.cancel();
    _later = Timer(const Duration(milliseconds: 250), refresh);
  }

  /// Opened from a Nearby notification.
  static void _open() {
    final context = VibeApp.router.routerDelegate.navigatorKey.currentContext;
    if (context == null) return;
    onOpen?.call(context);
  }

  /// Set by the pages, so a notification can open Nearby.
  static void Function(BuildContext context)? onOpen;

  /// Asks for Bluetooth (and, as Android wants for scanning, location)
  /// before turning on. False when something was refused.
  static Future<bool> askPermissions() async {
    final asks = <Permission>[
      Permission.bluetoothScan,
      Permission.bluetoothAdvertise,
      Permission.bluetoothConnect,
      Permission.locationWhenInUse,
    ];
    final got = await asks.request();
    await Permission.notification.request();
    // the Bluetooth permissions only exist from Android 12
    final sdk = (await DeviceInfoPlugin().androidInfo).version.sdkInt;
    return got.entries.every(
      (e) =>
          e.value.isGranted ||
          e.value.isLimited ||
          (sdk < 31 && e.key != Permission.locationWhenInUse),
    );
  }

  static Future<String?> turnOn() async {
    if (!await askPermissions()) return 'permissions';
    await _ch.invokeMethod('start');
    await Future.delayed(const Duration(milliseconds: 600));
    await refresh();
    return state.value.error;
  }

  static Future<void> turnOff() async {
    await _ch.invokeMethod('stop');
    await Future.delayed(const Duration(milliseconds: 300));
    await refresh();
  }

  static Future<void> sendPublic(String text) =>
      _ch.invokeMethod('sendPublic', {'text': text});

  static Future<void> sendPrivate(String peer, String text) =>
      _ch.invokeMethod('sendPrivate', {'peer': peer, 'text': text});

  static Future<void> markRead(String chat) =>
      _ch.invokeMethod('markRead', {'chat': chat});

  static Future<void> viewing(String? chat) =>
      _ch.invokeMethod('viewing', {'chat': chat});

  static Future<void> setNick(String nick) async {
    await _ch.invokeMethod('setNick', {'nick': nick});
    await refresh();
  }

  static Future<String> randomName() async =>
      await _ch.invokeMethod<String>('randomName') ?? 'quiet-fox';

  static Future<void> setFavourite(String peer, bool on) async {
    await _ch.invokeMethod('setFavourite', {'peer': peer, 'on': on});
    await refresh();
  }

  static Future<void> setStopOnLeave(bool on) async {
    await _ch.invokeMethod('setStopOnLeave', {'on': on});
    await refresh();
  }

  static Future<void> setOthers(bool on) async {
    await _ch.invokeMethod('setOthers', {'on': on});
    await refresh();
  }

  static Future<void> deleteChat(String chat) async {
    await _ch.invokeMethod('deleteChat', {'chat': chat});
    await refresh();
  }

  static Future<void> wipe() async {
    await _ch.invokeMethod('wipe');
    await Future.delayed(const Duration(milliseconds: 500));
    await refresh();
  }

  /// A person's colour pair, picked from their id so it stays the same.
  static List<Color> colours(String id) {
    const pairs = [
      [Color(0xFFF2C6A0), Color(0xFFD7905B)],
      [Color(0xFFBFE3B4), Color(0xFF6CAF5A)],
      [Color(0xFFB9C8F5), Color(0xFF6F86D6)],
      [Color(0xFFF7B6CB), Color(0xFFE07FA3)],
      [Color(0xFFD9C3F2), Color(0xFF9A72D0)],
      [Color(0xFFF5DC9B), Color(0xFFCFA23A)],
      [Color(0xFFA9DDD6), Color(0xFF4FA89B)],
    ];
    var h = 0;
    for (final c in id.codeUnits) {
      h = (h * 31 + c) & 0x7fffffff;
    }
    return pairs[h % pairs.length];
  }
}
