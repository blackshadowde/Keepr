// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';

import 'package:keepr_matrix/matrix_sdk_ffi.dart' as rust;

/// What kind of thing came in.
enum CoreNewsKind { message, sticker, reaction, deletion, call, ours, other }

/// Something that just came in, in any chat, opened if it was encrypted.
class CoreNews {
  final String chat;
  final String id;
  final CoreNewsKind kind;

  /// Its full name: tells Keepr's own events (chat.keepr.…) apart.
  final String type;
  final String sender;
  final bool mine;
  final DateTime time;
  final Map<String, Object?> content;
  const CoreNews({
    required this.chat,
    required this.id,
    required this.kind,
    required this.type,
    required this.sender,
    required this.mine,
    required this.time,
    required this.content,
  });

  static CoreNews? _from(
    String chat,
    String type,
    rust.RoomMessageLikeEvent e,
    String me,
  ) {
    final Object? c;
    try {
      c = jsonDecode(e.contentJson);
    } catch (_) {
      return null;
    }
    if (c is! Map<String, Object?>) return null;
    return CoreNews(
      chat: chat,
      id: e.eventId,
      kind: switch (type) {
        'm.room.message' => CoreNewsKind.message,
        'm.sticker' => CoreNewsKind.sticker,
        'm.reaction' => CoreNewsKind.reaction,
        'm.room.redaction' => CoreNewsKind.deletion,
        'm.call.invite' ||
        'm.rtc.notification' ||
        'org.matrix.msc4075.rtc.notification' => CoreNewsKind.call,
        _ => type.startsWith('chat.keepr.')
            ? CoreNewsKind.ours
            : CoreNewsKind.other,
      },
      type: type,
      sender: e.sender,
      mine: e.sender == me,
      time: DateTime.fromMillisecondsSinceEpoch(e.timestamp),
      content: c,
    );
  }

  /// The message this one is about (an edit, a reaction, "it was opened").
  String? get about {
    final r = content['m.relates_to'];
    final id = r is Map ? r['event_id'] : null;
    return id is String ? id : null;
  }

  /// A change to a message, not a message of its own.
  bool get edit {
    final r = content['m.relates_to'];
    return r is Map && r['rel_type'] == 'm.replace';
  }
}

/// Only for the account.
class CoreNewsEar implements rust.NewEventsListener {
  final String me;
  final void Function(CoreNews) heard;
  CoreNewsEar(this.me, this.heard);

  @override
  void onEvent(
    String roomId,
    String eventType,
    rust.RoomMessageLikeEvent event,
  ) {
    final n = CoreNews._from(roomId, eventType, event, me);
    if (n != null) heard(n);
  }
}

/// A piece of a chat's state: what's set, by whom, under which key.
typedef CoreState = ({
  String key,
  String sender,
  Map<String, Object?> content,
});

List<CoreState> coreStates(List<rust.RoomStateEvent> all) {
  final out = <CoreState>[];
  for (final e in all) {
    try {
      final c = jsonDecode(e.contentJson);
      if (c is Map<String, Object?>) {
        out.add((key: e.stateKey, sender: e.sender, content: c));
      }
    } catch (_) {
      // not ours to understand
    }
  }
  return out;
}

/// A device someone is signed in on.
class CoreDevice {
  final String id;
  final String? name;

  /// The key it signs with.
  final String? key;
  final bool blocked;
  const CoreDevice({
    required this.id,
    required this.name,
    required this.key,
    required this.blocked,
  });
}
