// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:keepr_matrix/matrix_sdk.dart' as sdk;
import 'package:keepr_matrix/matrix_sdk_ffi.dart' as rust;
import 'package:keepr_matrix/ruma_events.dart' as events;

import 'core_account.dart';
import 'core_messages.dart' show CoreSticker;
import 'core_news.dart';
import 'core_problem.dart';
import 'core_words.dart';

/// A thread: its first message, how many replies, and the newest one.
class CoreThread {
  final String id;
  final String sender;
  final String? name;
  final CoreWords words;
  final int replies;
  final DateTime time;
  const CoreThread({
    required this.id,
    required this.sender,
    required this.name,
    required this.words,
    required this.replies,
    required this.time,
  });
}

/// Only for the library: hears who's writing in a chat.
class CoreTypingEar implements rust.TypingNotificationsListener {
  final void Function(List<String>) heard;
  CoreTypingEar(this.heard);
  @override
  void call(List<String> typingUserIds) => heard(typingUserIds);
}

class _States implements rust.RoomStateEventsListener {
  final void Function(List<CoreState>) heard;
  _States(this.heard);
  @override
  void onUpdate(List<rust.RoomStateEvent> events) => heard(coreStates(events));
}

class _Info implements rust.RoomInfoListener {
  final void Function(rust.RoomInfo) heard;
  _Info(this.heard);
  @override
  void call(rust.RoomInfo roomInfo) => heard(roomInfo);
}

/// What an open chat needs beside its messages: who's typing, who people
/// are, what's pinned.
class CoreRoom {
  final rust.Room _room;
  final _changes = StreamController<void>.broadcast();
  final _people = <String, CorePerson>{};
  final _asked = <String>{};
  final _handles = <rust.TaskHandle>[];
  List<String> _typing = const [];
  List<String> _pinned = const [];
  bool _encrypted = true;
  rust.RoomPowerLevels? _may;
  bool _closed = false;

  String get id => _room.id();

  CoreRoom(this._room) {
    _handles
      ..add(
        _room.subscribeToTypingNotifications(
          listener: CoreTypingEar((ids) {
            _typing = ids;
            _tell();
          }),
        ),
      )
      ..add(_room.subscribeToRoomInfoUpdates(listener: _Info(_info)));
    unawaited(_room.roomInfo().then(_info, onError: (_) {}));
  }

  Stream<void> get changes => _changes.stream;

  /// People writing right now, never yourself.
  List<String> get typing => _typing;

  /// Pinned messages, the newest pin last.
  List<String> get pinned => _pinned;

  /// Assumed until it's known, so no warning flashes by.
  bool get encrypted => _encrypted;

  /// Allowed until it's known otherwise: the server has the last word.
  bool get mayWrite =>
      _may?.canOwnUserSendMessage(message: events.RoomMessageMessageLikeEventType()) ?? true;
  /// Allowed to change what's set for everyone (how long messages stay).
  bool maySet(String type) =>
      _may?.canOwnUserSendState(
        stateEvent: events.stateEventTypeFromString(s: type),
      ) ??
      false;
  bool get mayPin => _may?.canOwnUserPinUnpin() ?? false;
  bool mayDelete({required bool mine}) =>
      (mine ? _may?.canOwnUserRedactOwn() : _may?.canOwnUserRedactOther()) ??
      mine;

  final _states = <String, List<CoreState>>{};

  /// What's set in this chat by type, kept up to date; [changes] says when.
  /// Empty until it's known.
  List<CoreState> states(String type) {
    final known = _states[type];
    if (known != null) return known;
    _states[type] = const [];
    if (!_closed) {
      _handles.add(
        _room.subscribeToStateEvents(
          eventType: events.stateEventTypeFromString(s: type),
          listener: _States((all) {
            _states[type] = all;
            _tell();
          }),
        ),
      );
    }
    return const [];
  }

  void _tell() {
    if (!_closed) _changes.add(null);
  }

  void _info(rust.RoomInfo i) {
    _pinned = i.pinnedEventIds;
    _may = i.powerLevels;
    _encrypted = i.encryptionState.name != 'notEncrypted';
    _tell();
  }

  /// Tells the others you're writing, or that you stopped.
  Future<void> writing(bool on) async {
    try {
      await _room.typingNotice(isTyping: on);
    } catch (_) {
      // no connection: they just don't see it
    }
  }

  /// The chat's own stickers and emoji, by pack.
  Future<List<({String name, List<CoreSticker> all})>> packs() async {
    final got = await _room.roomImagePacks();
    return [
      for (final p in got)
        if (p.images.isNotEmpty && (p.isStickerPack || !p.isEmoticonPack))
          (
            name: p.displayName ?? 'Stickers',
            all: [
              for (final i in p.images)
                CoreSticker(
                  i.body.isEmpty ? i.shortcode : i.body,
                  i.url,
                  mime: i.info?.mimetype,
                  width: i.info?.width,
                  height: i.info?.height,
                ),
            ],
          ),
    ];
  }

  /// Someone in this chat. Only the id until the rest is known; then
  /// [changes] says so.
  CorePerson person(String id) {
    final known = _people[id];
    if (known != null) return known;
    if (_asked.add(id)) {
      unawaited(
        _room.member(userId: id).then((m) {
          _people[id] = CorePerson(
            id: id,
            name: m.displayName,
            picture: m.avatarUrl,
            role: switch (m.suggestedRoleForPowerLevel) {
              sdk.RoomMemberRole.creator => CoreRole.owner,
              sdk.RoomMemberRole.administrator => CoreRole.admin,
              sdk.RoomMemberRole.moderator => CoreRole.mod,
              sdk.RoomMemberRole.user => CoreRole.member,
            },
          );
          _tell();
        }, onError: (_) {}),
      );
    }
    return CorePerson(id: id);
  }

  /// Every thread of this chat, the newest first.
  Future<List<CoreThread>> threads() => threadsOf(_room);

  static Future<List<CoreThread>> threadsOf(rust.Room room) async {
    final list = room.threadListService();
    try {
      await list.paginate();
      return [
        for (final t in list.items())
          CoreThread(
            id: t.rootEvent.eventId,
            sender: t.rootEvent.sender,
            name: coreName(t.rootEvent.senderProfile),
            words: t.rootEvent.content == null
                ? (kind: CoreKind.other, text: '')
                : coreWords(t.rootEvent.content!),
            replies: t.numReplies,
            time: DateTime.fromMillisecondsSinceEpoch(
              (t.latestEvent ?? t.rootEvent).timestamp,
            ),
          ),
      ];
    } catch (e) {
      throw CoreProblem.from(e);
    } finally {
      list.dispose();
    }
  }

  void close() {
    _closed = true;
    for (final h in _handles) {
      h.cancel();
    }
    _changes.close();
  }
}

/// A file from a message, on this phone while it's open.
class CoreFile {
  final rust.MediaFileHandle _handle;
  CoreFile(this._handle);

  String get path => _handle.path();

  /// The library deletes its copy.
  void close() => _handle.dispose();
}
