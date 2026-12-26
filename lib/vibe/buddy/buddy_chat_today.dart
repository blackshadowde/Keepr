// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:matrix/matrix.dart';

import 'package:vibe/l10n/l10n.dart';
import 'package:vibe/utils/matrix_sdk_extensions/matrix_locals.dart';
import 'package:vibe/vibe/buddy/buddy_chat.dart';
import 'package:vibe/vibe/buddy/vibe_buddy.dart';
import 'package:vibe/vibe/screens/chat/chat.dart';
import 'package:vibe/vibe/vibe_effects.dart';
import 'package:vibe/vibe/vibe_live_location.dart';
import 'package:vibe/vibe/vibe_pq.dart';
import 'package:vibe/vibe/vibe_send_later.dart';
import 'package:vibe/widgets/matrix.dart';

/// Bujji's chat on today's engine.
class BuddyChatToday extends BuddyChat {
  final ChatController c;
  BuddyChatToday(this.c);

  Room get room => c.room;

  @override
  String get id => room.id;
  @override
  String name(BuildContext context) =>
      room.getLocalizedDisplayname(MatrixLocals(L10n.of(context)));
  @override
  bool get direct => room.isDirectChat;
  @override
  TextEditingController get words => c.sendController;
  @override
  Listenable get scroll => c.mainScroll;
  @override
  bool get editing => c.editEvent != null;
  @override
  bool get answering => c.replyEvent != null;
  @override
  bool get searching => c.searching;

  BuddyEvent _read(Event raw) {
    final e = VibePq.open(raw);
    final rel = e.content.tryGetMap<String, Object?>('m.relates_to');
    final what = switch (e.type) {
      EventTypes.Reaction => BuddyNews.reaction,
      EventTypes.Redaction => BuddyNews.deletion,
      EventTypes.CallInvite => BuddyNews.call,
      'org.matrix.msc3401.call.member' when e.content.isNotEmpty =>
        BuddyNews.call,
      EventTypes.Message when e.relationshipType == RelationshipTypes.edit =>
        BuddyNews.other,
      EventTypes.Message when e.content[VibeLive.checkKey] is Map =>
        BuddyNews.checkIn,
      EventTypes.Message when e.messageType == MessageTypes.Image =>
        BuddyNews.photo,
      EventTypes.Message => BuddyNews.message,
      _ => BuddyNews.other,
    };
    return BuddyEvent(
      id: e.eventId,
      what: what,
      mine: e.senderId == room.client.userID,
      time: e.originServerTs,
      text: switch (what) {
        BuddyNews.reaction => rel?.tryGet<String>('key') ?? '',
        BuddyNews.message
            when const {
              MessageTypes.Text,
              MessageTypes.Notice,
              MessageTypes.Emote,
            }.contains(e.messageType) =>
          e.body,
        _ => '',
      },
      about: what == BuddyNews.deletion
          ? raw.redacts ?? raw.content.tryGet<String>('redacts')
          : rel?.tryGet<String>('event_id'),
    );
  }

  @override
  Iterable<BuddyEvent> get messages =>
      (c.timeline?.events ?? const <Event>[]).map(_read);

  @override
  Stream<BuddyEvent> get events => room.client.onTimelineEvent.stream
      .where((e) => e.room.id == room.id)
      .map(_read);

  @override
  Stream<bool> get writing {
    final other = room.directChatMatrixID;
    return room.client.onSync.stream.map(
      (_) => room.typingUsers.any((u) => u.id == other),
    );
  }

  @override
  Stream<void> get came {
    final other = room.directChatMatrixID;
    PresenceType? last;
    return room.client.onPresenceChanged.stream
        .where((p) => p.userid == other)
        .where((p) {
          final was = last;
          last = p.presence;
          return was != null &&
              was != PresenceType.online &&
              p.presence == PresenceType.online;
        });
  }

  @override
  Future<bool> sealed() async => VibePq.on(room);

  @override
  Future<bool> isMine(String id) async =>
      (await room.getEventById(EventId(id)))?.senderId == room.client.userID;

  @override
  Future<void> goTo(String id) => c.scrollToEventId(id);

  @override
  void sendWith(VibeEffect effect) {
    c.sendEffect = effect;
    c.send();
  }

  @override
  Future<void> later(BuildContext context) => VibeSendLater.pick(context, c);

  @override
  Future<void> remind(DateTime at, String who) =>
      VibeBuddy.remind(room, at, who);

  @override
  void share(Color color) => VibeBuddy.shareIn(room, color);

  @override
  Future<VoidCallback?> unverified(BuildContext context) async {
    if (!room.encrypted) return null;
    final h = await room.calcEncryptionHealthState();
    return h != EncryptionHealthState.unverifiedDevices || !context.mounted
        ? null
        : () => context.go('/rooms/${room.id}/encryption');
  }

  @override
  ValueNotifier<String?>? voice(BuildContext context) =>
      Matrix.of(context).voiceMessageEventId;

  @override
  Stream<bool>? playing(BuildContext context) =>
      Matrix.of(context).audioPlayer?.playingStream;
}
