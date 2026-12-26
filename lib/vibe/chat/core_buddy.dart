// SPDX-License-Identifier: AGPL-3.0-or-later

// Bujji in a chat on the new engine.
import 'dart:async';

import 'package:flutter/material.dart';

import 'package:vibe/core/core_account.dart';
import 'package:vibe/core/core_chats.dart';
import 'package:vibe/core/core_messages.dart';
import 'package:vibe/core/core_news.dart';
import 'package:vibe/core/core_room.dart';
import 'package:vibe/core/core_words.dart';
import 'package:vibe/vibe/buddy/buddy_chat.dart';
import 'package:vibe/vibe/buddy/vibe_buddy.dart';
import 'package:vibe/vibe/chat/core_media.dart' show CoreVoice;
import 'package:vibe/vibe/chat/core_pq.dart';
import 'package:vibe/vibe/chat/core_text_box.dart' show CoreDraft;
import 'package:vibe/vibe/vibe_effects.dart';
import 'package:vibe/vibe/vibe_live_location.dart' show VibeLive;
import 'package:vibe/vibe/vibe_pq.dart';

class CoreBuddyChat extends BuddyChat {
  final CoreAccount account;
  final CoreChat chat;
  final CoreDraft draft;
  @override
  final Listenable scroll;
  final CoreRoom? Function() room;
  final CoreMessages? Function() all;
  final bool Function() looking;
  final Future<void> Function(String id) show;
  CoreBuddyChat({
    required this.account,
    required this.chat,
    required this.draft,
    required this.scroll,
    required this.room,
    required this.all,
    required this.looking,
    required this.show,
  });

  late final _open = CorePq.opener(account, chat);

  @override
  String get id => chat.id;
  @override
  String name(BuildContext context) => chat.name;
  @override
  bool get direct => chat.direct;
  @override
  TextEditingController get words => draft.words;
  @override
  bool get editing => draft.edit != null;
  @override
  bool get answering => draft.answer != null;
  @override
  bool get searching => looking();

  @override
  Iterable<BuddyEvent> get messages =>
      (all()?.all ?? const <CoreMessage>[]).reversed
          .where((m) => m.note == null && m.words.kind != CoreKind.deleted)
          .map(
            (m) => BuddyEvent(
              // the same name its row has on screen
              id: m.id ?? m.key,
              what: m.extra[VibeLive.checkKey] is Map
                  ? BuddyNews.checkIn
                  : m.words.kind == CoreKind.photo
                  ? BuddyNews.photo
                  : BuddyNews.message,
              mine: m.mine,
              time: m.time,
              text: m.words.kind == CoreKind.text && m.sealed != false
                  ? m.words.text
                  : '',
            ),
          );

  BuddyEvent _read(CoreNews n) {
    var c = n.content;
    final seal = c[VibePq.wrapKey];
    if (seal is Map<String, Object?>) {
      c = _open(n.chat, n.sender, seal) ?? const {};
    }
    final type = c['msgtype'];
    final body = c['body'];
    final rel = n.content['m.relates_to'];
    final key = rel is Map ? rel['key'] : null;
    final gone = n.content['redacts'];
    final what = switch (n.kind) {
      CoreNewsKind.reaction => BuddyNews.reaction,
      CoreNewsKind.deletion => BuddyNews.deletion,
      CoreNewsKind.call => BuddyNews.call,
      CoreNewsKind.message when n.edit => BuddyNews.other,
      CoreNewsKind.message when c[VibeLive.checkKey] is Map =>
        BuddyNews.checkIn,
      CoreNewsKind.message when type == 'm.image' => BuddyNews.photo,
      CoreNewsKind.message => BuddyNews.message,
      _ => BuddyNews.other,
    };
    return BuddyEvent(
      id: n.id,
      what: what,
      mine: n.mine,
      time: n.time,
      text: what == BuddyNews.reaction
          ? (key is String ? key : '')
          : what == BuddyNews.message &&
                body is String &&
                c[CoreMessage.onceKey] != true &&
                const {'m.text', 'm.notice', 'm.emote'}.contains(type)
          ? body
          : '',
      about: what == BuddyNews.deletion
          ? (gone is String ? gone : null)
          : n.about,
    );
  }

  @override
  Stream<BuddyEvent> get events =>
      account.news.where((n) => n.chat == chat.id).map(_read);

  @override
  Stream<bool> get writing =>
      room()?.changes.map((_) => room()?.typing.isNotEmpty ?? false) ??
      const Stream.empty();

  /// Who's online comes with the statuses.
  @override
  Stream<void> get came => const Stream.empty();

  @override
  Future<bool> sealed() => CorePq.on(account, chat);

  @override
  Future<bool> isMine(String id) async {
    try {
      return (await account.look(chat.id, id))['sender'] == account.id;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> goTo(String id) => show(id);
  @override
  void sendWith(VibeEffect effect) => draft.sendWith?.call(effect);
  @override
  Future<void> later(BuildContext context) async => draft.later?.call();
  @override
  Future<void> remind(DateTime at, String who) =>
      VibeBuddy.remindIn(chat.id, at, who);

  final _voice = ValueNotifier<String?>(null);
  void _voiced() => _voice.value = CoreVoice.it.key;

  @override
  ValueNotifier<String?>? voice(BuildContext context) {
    CoreVoice.it.addListener(_voiced);
    return _voice;
  }

  @override
  Stream<bool>? playing(BuildContext context) => CoreVoice.it.on;

  void close() {
    CoreVoice.it.removeListener(_voiced);
    _voice.dispose();
  }
}
