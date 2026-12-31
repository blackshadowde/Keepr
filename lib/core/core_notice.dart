// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';

import 'package:keepr_matrix/matrix_sdk_ffi.dart' as rust;

import 'core_message.dart';
import 'core_words.dart';

enum CoreNoticeKind { message, invite, call }

/// Something the account's own rules say you should be told about.
class CoreNotice {
  final CoreNoticeKind kind;
  final String chat;
  final String chatName;
  final String? chatPicture;
  final bool direct;

  /// The message. An invite has none.
  final String? event;
  final String sender;
  final String? name;
  final String? picture;
  final DateTime time;

  /// [CoreKind.locked]: its key isn't here yet. [CoreKind.sealed]: the
  /// quantum-safe layer is still round it.
  final CoreWords words;
  final Map<String, Object?> content;

  const CoreNotice({
    required this.kind,
    required this.chat,
    required this.chatName,
    required this.direct,
    required this.sender,
    required this.time,
    required this.words,
    this.chatPicture,
    this.event,
    this.name,
    this.picture,
    this.content = const {},
  });

  /// The same with its quantum-safe layer taken off.
  CoreNotice opened(Map<String, Object?> inner) => CoreNotice(
    kind: kind,
    chat: chat,
    chatName: chatName,
    chatPicture: chatPicture,
    direct: direct,
    event: event,
    sender: sender,
    name: name,
    picture: picture,
    time: time,
    words: _words('m.room.message', inner) ?? words,
    content: inner,
  );

  /// Null for what isn't shown (an edit, a reaction, comparing pictures).
  static CoreNotice? from(rust.NotificationItem item, String chat) {
    final Object? raw;
    try {
      raw = jsonDecode(item.rawEvent);
    } catch (_) {
      return null;
    }
    if (raw is! Map<String, Object?>) return null;
    final c = raw['content'];
    final content = c is Map<String, Object?> ? c : const <String, Object?>{};
    final type = '${raw['type']}';
    final invite = item.event is rust.InviteNotificationEvent;
    final call = switch (type) {
      'm.call.invite' => true,
      'm.rtc.notification' || 'org.matrix.msc4075.rtc.notification' =>
        // a group is told, one person's phone rings
        const {'ring', 'notification'}.contains(content['notification_type']),
      // a call through a link, as Keepr sends it
      'm.room.message' => switch (content['chat.keepr.call']) {
        final Map<String, Object?> c => c['ended'] != true,
        _ => false,
      },
      _ => false,
    };
    final words = invite || call
        ? (kind: CoreKind.other, text: '')
        : _words(type, content);
    if (words == null) return null;
    final at = raw['origin_server_ts'];
    final id = raw['event_id'];
    return CoreNotice(
      kind: invite
          ? CoreNoticeKind.invite
          : call
          ? CoreNoticeKind.call
          : CoreNoticeKind.message,
      chat: chat,
      chatName: item.roomInfo.displayName,
      chatPicture: item.roomInfo.avatarUrl,
      direct: item.roomInfo.isDirect || item.roomInfo.isDm,
      event: id is String ? id : null,
      sender: '${raw['sender']}',
      name: item.senderInfo.displayName,
      picture: item.senderInfo.avatarUrl,
      time: at is int
          ? DateTime.fromMillisecondsSinceEpoch(at)
          : DateTime.now(),
      words: words,
      content: content,
    );
  }

  static CoreWords? _words(String type, Map<String, Object?> c) {
    final about = c['m.relates_to'];
    if (about is Map && about['rel_type'] == 'm.replace') return null;
    final body = c['body'] is String ? c['body'] as String : '';
    switch (type) {
      case 'm.room.encrypted':
        return (kind: CoreKind.locked, text: '');
      case 'm.sticker':
        return (kind: CoreKind.sticker, text: body);
      case 'm.poll.start' || 'org.matrix.msc3381.poll.start':
        return (kind: CoreKind.poll, text: _question(c));
      case 'm.room.message':
        break;
      default:
        return null;
    }
    if (c[CoreMessage.onceKey] == true) {
      return (kind: CoreKind.once, text: '');
    }
    if (c[CoreMessage.sealKey] is Map) return (kind: CoreKind.sealed, text: '');
    final kind = '${c['msgtype']}';
    if (kind.startsWith('m.key.')) return null;
    return switch (kind) {
      'm.image' => (kind: CoreKind.photo, text: body),
      'm.video' => (kind: CoreKind.video, text: body),
      'm.audio' => (
        kind:
            c.containsKey('org.matrix.msc3245.voice') ||
                c.containsKey('m.voice')
            ? CoreKind.voice
            : CoreKind.audio,
        text: body,
      ),
      'm.file' => (kind: CoreKind.file, text: body),
      'm.location' => (kind: CoreKind.location, text: ''),
      _ => (
        kind: CoreKind.text,
        text: about is Map && about['m.in_reply_to'] is Map
            ? _bare(body)
            : body,
      ),
    };
  }

  static String _question(Map<String, Object?> c) {
    final p = c['m.poll'] ?? c['org.matrix.msc3381.poll.start'];
    final q = p is Map ? p['question'] : null;
    if (q is! Map) return '';
    final t = q['org.matrix.msc1767.text'] ?? q['body'];
    return t is String ? t : '';
  }

  /// Some apps still put the message being answered in front of the answer.
  static String _bare(String body) {
    if (!body.startsWith('> <')) return body;
    final lines = body.split('\n');
    final first = lines.indexWhere((l) => !l.startsWith('>'));
    return first < 0 ? body : lines.skip(first).join('\n').trim();
  }
}

/// Only for the account.
class CoreNoticeEar implements rust.SyncNotificationListener {
  final void Function(CoreNotice) heard;
  CoreNoticeEar(this.heard);

  @override
  void onNotification(rust.NotificationItem notification, String roomId) {
    final n = CoreNotice.from(notification, roomId);
    if (n != null) heard(n);
  }
}
