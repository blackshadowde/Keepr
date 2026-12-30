// SPDX-License-Identifier: AGPL-3.0-or-later

// What Keepr sees to by itself while an account is open on the new engine:
// messages that wait for their time, disappear, or were opened once.
import 'dart:async';

import 'package:flutter/widgets.dart';

import 'package:vibe/core/core_account.dart';
import 'package:vibe/core/core_chats.dart';
import 'package:vibe/core/core_messages.dart';
import 'package:vibe/core/core_packs.dart';
import 'package:vibe/vibe/home/core_packs_page.dart' show CoreTray;
import 'package:vibe/core/core_news.dart';
import 'package:vibe/core/core_words.dart';
import 'package:vibe/vibe/buddy/bujji_live.dart';
import 'package:vibe/vibe/chat/core_notices.dart';
import 'package:vibe/vibe/chat/core_pq.dart';
import 'package:vibe/vibe/chat/core_write.dart';
import 'package:vibe/vibe/home/core_parts.dart';
import 'package:vibe/vibe/vibe_disappearing.dart';
import 'package:vibe/vibe/vibe_live_location.dart';
import 'package:vibe/vibe/vibe_media_saver.dart';
import 'package:vibe/vibe/vibe_pq.dart';
import 'package:vibe/vibe/vibe_send_later.dart';
import 'package:vibe/vibe/vibe_view_once.dart' show VibeViewOnce;

/// The messages waiting for their time in a chat.
Future<void> showCoreScheduled(
  BuildContext context,
  CoreAccount account,
  String chatId,
) => VibeSendLater.showListOf(
  context,
  chatId,
  (s) => coreTry(context, () => CoreUpkeep.send(account, s)),
);

class CoreUpkeep {
  final CoreAccount account;
  late final StreamSubscription<CoreNews> _news;
  final _timers = <Timer>[];
  final _deleting = <String>{};
  bool _sending = false;
  bool _sweeping = false;
  bool _closed = false;

  CoreUpkeep(this.account) {
    _news = account.news.listen(_heard);
    _timers.addAll([
      Timer(const Duration(seconds: 8), sendDue),
      Timer.periodic(const Duration(seconds: 20), (_) => sendDue()),
      Timer(const Duration(seconds: 30), sweep),
      Timer.periodic(const Duration(minutes: 5), (_) => sweep()),
    ]);
    VibeLive.others = _live;
    BujjiLive.others = _told;
  }

  void close() {
    _closed = true;
    _news.cancel();
    for (final t in _timers) {
      t.cancel();
    }
    if (VibeLive.others == _live) VibeLive.others = null;
    if (BujjiLive.others == _told) BujjiLive.others = null;
  }

  CoreChat? _chat(String id) => _find(account, id);

  static CoreChat? _find(CoreAccount account, String id) =>
      account.chats.all.where((c) => c.id == id).firstOrNull;

  // ---- opened once ----

  /// Someone opened your view-once message: it's deleted for everyone.
  Future<void> _heard(CoreNews n) async {
    if (n.kind == CoreNewsKind.message && !n.mine) {
      unawaited(_sharing(n));
      // photos and videos you get go to the gallery, when you want that
      if (!n.edit) {
        VibeMediaSaver.came(
          n.id,
          n.content,
          n.time,
          () => account.fileOf(n.content),
        );
      }
    }
    if (n.type != VibeViewOnce.viewedType || n.mine) return;
    final id = n.about;
    if (id == null || !_deleting.add(id)) return;
    try {
      final m = await account.look(n.chat, id);
      final c = m['content'];
      if (m['sender'] == account.id &&
          c is Map &&
          c[CoreMessage.onceKey] == true) {
        await account.remove(n.chat, id, why: 'Viewed once');
      }
    } catch (_) {
      _deleting.remove(id);
    }
  }

  // ---- send later ----

  Future<void> sendDue() async {
    if (_sending || _closed) return;
    _sending = true;
    try {
      final now = DateTime.now().millisecondsSinceEpoch;
      for (final s in VibeSendLater.all()) {
        if (s.core == account.id && s.at <= now) await send(account, s);
      }
    } catch (_) {
      // it stays in the list: tried again shortly
    } finally {
      _sending = false;
    }
  }

  static Future<void> send(CoreAccount account, VibeScheduled s) async {
    final chat = _find(account, s.roomId);
    if (chat == null) return;
    final into = await account.messages(s.roomId);
    try {
      final people = chat.direct
          ? const <CorePerson>[]
          : await account.members(s.roomId);
      final emoji = s.text.contains(':')
          ? await CoreTray.emoji(account, s.roomId)
          : const <CorePackPicture>[];
      await VibeSendLater.remove(s.id);
      await CorePq.send(
        account,
        chat,
        into,
        s.text,
        how: CoreWrite.read(
          s.text,
          people,
          emoji: {for (final e in emoji) e.code: e.url},
        ),
      );
    } finally {
      into.close();
    }
  }

  // ---- disappearing messages ----

  /// Deletes your own messages that are past their time, a few at a go.
  Future<void> sweep() async {
    if (_sweeping || _closed || account.sync != CoreSync.online) return;
    _sweeping = true;
    try {
      for (final c in account.chats.all.toList()) {
        if (_closed) return;
        if (c.invited) continue;
        final t = await disappearing(account, c.id);
        if (t != null) await _sweep(c.id, t);
      }
    } catch (_) {
      // the next round
    } finally {
      _sweeping = false;
    }
  }

  Future<void> _sweep(
    String chatId,
    ({Duration duration, int since}) t,
  ) async {
    final m = await account.messages(chatId);
    try {
      for (var page = 0; page < 3; page++) {
        final start = await m.older(100);
        final first = m.all.firstOrNull;
        if (start ||
            first == null ||
            first.time.millisecondsSinceEpoch < t.since) {
          break;
        }
      }
      final over = [
        for (final x in m.all)
          if (x.mine &&
              x.id != null &&
              x.note == null &&
              x.words.kind != CoreKind.deleted &&
              VibeDisappearing.over(t, x.time))
            x.id!,
      ];
      for (final id in over.take(20)) {
        await account.remove(chatId, id, why: 'Disappearing');
      }
    } finally {
      m.close();
    }
  }

  static Future<({Duration duration, int since})?> disappearing(
    CoreAccount account,
    String chatId,
  ) async {
    for (final type in [
      VibeDisappearing.type,
      VibeDisappearing.legacyType,
    ]) {
      final set = await account.states(chatId, type);
      if (set.isNotEmpty) return VibeDisappearing.read(set.first.content);
    }
    return null;
  }

  // ---- live location ----

  BujjiPlace _place(CoreChat chat) => (
    id: chat.id,
    name: chat.name,
    direct: chat.direct,
    payload: (event) => CoreNotices.payload(account.id, chat.id, event),
  );

  BujjiPlace? _told(String id) {
    final chat = _chat(id);
    return chat == null ? null : _place(chat);
  }

  /// Someone shares their live location with you, or checks in: the home and
  /// Bujji say so.
  Future<void> _sharing(CoreNews n) async {
    // only what just happened, not old messages caught up on later
    if (DateTime.now().difference(n.time).inMinutes.abs() > 10) return;
    try {
      final chat = _chat(n.chat);
      if (chat == null) return;
      var c = n.content;
      if (n.edit) {
        final now = c['m.new_content'];
        if (now is Map<String, Object?>) c = now;
      }
      if (c[VibePq.wrapKey] case final Map<String, Object?> sealed) {
        final open = CorePq.opener(account, chat);
        var inner = open(n.chat, n.sender, sealed);
        if (inner == null) {
          // its key is being fetched
          await Future<void>.delayed(const Duration(seconds: 3));
          inner = open(n.chat, n.sender, sealed);
        }
        c = inner ?? c;
      }
      final id = n.edit ? n.about : n.id;
      if (id == null ||
          (c[VibeLive.liveKey] is! Map && c[VibeLive.checkKey] is! Map)) {
        return;
      }
      final name = chat.direct
          ? chat.name
          : (await account.person(n.sender)).name ?? n.sender;
      if (_closed) return;
      BujjiLive.hears(_place(chat), id, name, c, edit: n.edit);
    } catch (_) {
      // the message itself is in the chat
    }
  }

  VibeLiveChat? _live(String id) {
    final chat = _chat(id);
    return chat == null ? null : live(account, chat);
  }

  static VibeLiveChat live(CoreAccount account, CoreChat chat) => VibeLiveChat(
    id: chat.id,
    name: chat.name,
    direct: chat.direct,
    picture: (size) => CorePicture(
      account: account,
      url: chat.picture,
      name: chat.name,
      size: size,
      corner: size / 2,
    ),
    me: (size) => CoreMyPicture(account: account, size: size),
    send: (content) => account.post(chat.id, content),
    keep: (content) async {
      final m = await account.messages(chat.id);
      try {
        await m.sendWhole(content);
      } finally {
        m.close();
      }
    },
  );
}
