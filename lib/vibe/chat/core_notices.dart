// SPDX-License-Identifier: AGPL-3.0-or-later

// Notifications of an account on the new engine, while it's open. When Keepr
// isn't in front, its own connection stays and brings the messages, the way
// Direct connection does today.
import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import 'package:vibe/config/setting_keys.dart';
import 'package:vibe/core/core_account.dart';
import 'package:vibe/core/core_chats.dart';
import 'package:vibe/core/core_notice.dart';
import 'package:vibe/core/core_words.dart';
import 'package:vibe/vibe/chat/core_bell.dart';
import 'package:vibe/vibe/chat/core_pq.dart';
import 'package:vibe/vibe/chat/core_upkeep.dart';
import 'package:vibe/vibe/home/core_parts.dart' show coreShow;
import 'package:vibe/vibe/vibe_handle.dart';
import 'package:vibe/vibe/vibe_lock.dart';
import 'package:vibe/vibe/vibe_name_style.dart';
import 'package:vibe/vibe/vibe_pq.dart';
import 'package:vibe/vibe/vibe_send_later.dart';

class CoreNotices {
  static const _mark = 'keepr-core';
  static const read = 'core_read';
  static const reply = 'core_reply';

  final CoreAccount account;
  final CoreBell bell;

  /// How long to wait for a key that's still on its way.
  final List<Duration> patience;
  final _heard = <StreamSubscription<Object?>>[];
  final _done = <String>{};

  /// Chats with a notification up, and whether the list has caught up with
  /// it: only then "nothing unread" means it was read.
  final _up = <String, bool>{};

  /// Older ones aren't told about. In front that's what came before now;
  /// without a screen (after a restart) what came while Keepr was off counts.
  // a little off is fine: the server's clock isn't the phone's
  late final DateTime _since = () {
    final now = DateTime.now();
    final last = AppSettings.store.getInt(_alive);
    final at = front || last == null
        ? now
        : DateTime.fromMillisecondsSinceEpoch(last);
    return at.subtract(const Duration(minutes: 1));
  }();
  static const _alive = 'chat.keepr.core_alive';
  Timer? _pulse;
  void _living() => unawaited(
    AppSettings.store.setInt(_alive, DateTime.now().millisecondsSinceEpoch),
  );

  Future<void> _line = Future.value();
  bool _closed = false;

  CoreNotices(
    this.account, {
    this.bell = const CoreBell(),
    this.patience = const [
      Duration(seconds: 1),
      Duration(seconds: 2),
      Duration(seconds: 3),
    ],
  }) {
    _live = this;
    _since; // before this start counts as the last time
    _living();
    _pulse = Timer.periodic(const Duration(minutes: 5), (_) => _living());
    _heard.addAll([
      account.notices.listen(_on),
      account.chats.changes.listen((_) => _tidy()),
    ]);
  }

  void close() {
    _closed = true;
    _pulse?.cancel();
    _living();
    if (identical(_live, this)) _live = null;
    for (final h in _heard) {
      h.cancel();
    }
  }

  // ---- what's on the screen ----

  static final _looking = <Object, String>{};

  /// A chat's page is there ([page] is itself), until [gone].
  static void looking(Object page, String chat) => _looking[page] = chat;
  static void gone(Object page) => _looking.remove(page);

  static bool get front =>
      WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;

  /// Signed out: none of its messages stay up.
  Future<void> clear() async {
    for (final id in _up.keys.toList()) {
      await bell.clear(idOf(account.id, id), _mark);
    }
    _up.clear();
  }

  // ---- showing ----

  void _on(CoreNotice n) {
    // what waited since before Keepr was opened is in the list already
    if (_closed || n.time.isBefore(_since)) return;
    if (!_done.add(n.event ?? '${n.chat}/invite')) return;
    if (_done.length > 500) _done.remove(_done.first);
    unawaited(_open(n));
  }

  Future<void> _open(CoreNotice n) async {
    try {
      var it = n;
      for (final wait in patience) {
        if (it.words.kind != CoreKind.locked &&
            it.words.kind != CoreKind.sealed) {
          break;
        }
        final next = await _again(it);
        if (next == null) return;
        it = next;
        if (it.words.kind == CoreKind.locked ||
            it.words.kind == CoreKind.sealed) {
          await Future<void>.delayed(wait);
        }
      }
      if (_closed) return;
      // one at a time: a chat's notification grows with each message
      _line = _line.then((_) => _show(it)).then((_) {}, onError: (_) {});
      await _line;
    } catch (_) {
      // the message is in the chat
    }
  }

  /// One more look at a message that couldn't be read. Null when it turns out
  /// to be nothing to tell about.
  Future<CoreNotice?> _again(CoreNotice n) async {
    var it = n;
    if (it.words.kind == CoreKind.locked && it.event != null) {
      final got = await account.notice(it.chat, it.event!);
      if (got.quiet) return null;
      it = got.notice ?? it;
    }
    if (it.words.kind == CoreKind.sealed) {
      final chat = _chat(it.chat);
      final sealed = it.content[VibePq.wrapKey];
      if (chat != null && sealed is Map<String, Object?>) {
        final inner = CorePq.opener(account, chat)(it.chat, it.sender, sealed);
        if (inner != null) it = it.opened(inner);
      }
    }
    return it;
  }

  CoreChat? _chat(String id) =>
      account.chats.all.where((c) => c.id == id).firstOrNull;

  Future<void> _show(CoreNotice n) async {
    if (_closed) return;
    final locked = VibeLock.isLocked(n.chat);
    if (front) {
      // you're looking at it, or it peeks in above the text box
      if (_looking.containsValue(n.chat)) return;
      if (_looking.isNotEmpty &&
          !locked &&
          n.kind == CoreNoticeKind.message) {
        return;
      }
    }
    // catching up: it may have been read on another device since
    if (DateTime.now().difference(n.time) > const Duration(minutes: 1)) {
      await Future<void>.delayed(const Duration(seconds: 2));
      final now = _chat(n.chat);
      if (_closed || (now != null && !now.invited && !now.fresh)) return;
    }
    final hidden = locked || AppSettings.vibeHideNotificationContent.value;
    final chat = _chat(n.chat);
    final direct = chat?.direct ?? n.direct;
    final plain = VibeNameStyle.plain(n.name ?? '').trim();
    final name = plain.isEmpty ? formatDisplayHandle(n.sender) : plain;
    _up[n.chat] = false;
    await bell.show(
      CoreRing(
        id: idOf(account.id, n.chat),
        group: _mark,
        payload: payload(account.id, n.chat, n.event ?? ''),
        kind: n.kind,
        hidden: hidden,
        name: name,
        person: n.sender,
        text: textOf(n),
        time: n.time,
        chatName: direct ? null : (chat?.name ?? n.chatName),
        me: account.id,
        picture: hidden
            ? null
            : await _face(n.picture ?? (direct ? n.chatPicture : null)),
      ),
    );
  }

  Future<List<int>?> _face(String? url) async {
    if (url == null) return null;
    try {
      return await account
          .picture(url, 128)
          .timeout(const Duration(seconds: 3));
    } catch (_) {
      return null;
    }
  }

  static int idOf(String account, String chat) => '${account}_$chat'.hashCode;

  static String textOf(CoreNotice n) => switch (n.kind) {
    CoreNoticeKind.invite => 'Wants to chat with you',
    CoreNoticeKind.call => !n.direct
        ? 'Started a call'
        : DateTime.now().difference(n.time).inMinutes < 1
        ? 'Calling you'
        : 'Called you',
    CoreNoticeKind.message => switch (n.words.kind) {
      // no key here (yet)
      CoreKind.locked || CoreKind.sealed => 'New message',
      CoreKind.once => 'View once message',
      _ => switch (coreShow(n.words).text) {
        '' => 'New message',
        final t => t,
      },
    },
  };

  /// Read here or on another device: the notification goes.
  void _tidy() {
    for (final id in _up.keys.toList()) {
      final chat = _chat(id);
      if (chat == null || chat.invited) continue;
      if (chat.fresh) {
        _up[id] = true;
      } else if (_up[id]!) {
        _up.remove(id);
        unawaited(bell.clear(idOf(account.id, id), _mark));
      }
    }
  }

  // ---- answering ----

  static CoreNotices? _live;

  /// Shows a chat. Set by the home while it's there.
  static void Function(String chat)? get opener => _opener;
  static void Function(String chat)? _opener;
  static set opener(void Function(String chat)? o) {
    _opener = o;
    final want = _wanted;
    if (o == null || want == null) return;
    _wanted = null;
    o(want);
  }

  static String? _wanted;

  static String payload(String account, String chat, String event) =>
      [_mark, chat, event, account].join('|');

  static bool mine(NotificationResponse r) =>
      (r.payload ?? '').startsWith('$_mark|');

  /// Tapped, answered or marked as read. [start] opens the new engine's
  /// screens when they aren't there. False when it isn't ours.
  static Future<bool> answered(
    NotificationResponse r, {
    void Function()? start,
    CoreBell bell = const CoreBell(),
  }) async {
    if (!mine(r)) return false;
    final p = r.payload!.split('|');
    if (p.length != 4) return true;
    final [_, chat, _, who] = p;
    final live = _live?.account.id == who ? _live : null;
    switch (r.actionId) {
      case read:
        await bell.clear(idOf(who, chat), _mark);
        live?._up.remove(chat);
        await live?.account.markRead(chat);
      case reply:
        final text = (r.input ?? '').trim();
        if (text.isEmpty) return true;
        final at = DateTime.now();
        if (live == null) {
          // it waits with what's to be sent later, and goes out by itself
          await VibeSendLater.add(chat, text, at, core: who);
          await bell.waits(idOf(who, chat), _mark, r.payload!);
          return true;
        }
        await bell.clear(idOf(who, chat), _mark);
        live._up.remove(chat);
        await CoreUpkeep.send(
          live.account,
          VibeScheduled(
            '${at.microsecondsSinceEpoch}',
            chat,
            text,
            at.millisecondsSinceEpoch,
            who,
          ),
        );
        await live.account.markRead(chat);
      default:
        final open = _opener;
        if (open != null) {
          open(chat);
        } else {
          _wanted = chat;
          start?.call();
        }
    }
    return true;
  }
}
