// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';

import 'package:keepr_matrix/matrix_sdk_ffi.dart' as rust;

import 'core_words.dart';

enum CoreSend { sent, sending, failed }

/// A photo, video, sound or file of a message. The files themselves come
/// from [CoreAccount.media] and [CoreAccount.mediaFile].
class CoreMedia {
  final String name;
  final String? mime;
  final int? size;
  final int? width;
  final int? height;
  final Duration? length;

  /// How loud a voice message is along the way, 0 to 1024.
  final List<int> wave;
  final bool animated;

  /// A few colours of the picture, to show before (or instead of) it.
  final String? blur;

  /// Only for the library.
  final rust.MediaSource source;
  final rust.MediaSource? small;

  const CoreMedia({
    required this.name,
    required this.source,
    this.small,
    this.mime,
    this.size,
    this.width,
    this.height,
    this.length,
    this.wave = const [],
    this.animated = false,
    this.blur,
  });
}

class CorePollAnswer {
  final String id;
  final String text;
  final Set<String> voters;
  const CorePollAnswer(this.id, this.text, this.voters);
}

class CorePoll {
  final String question;
  final List<CorePollAnswer> answers;
  final int most;
  final bool ended;

  /// The votes show before it ends.
  final bool open;
  const CorePoll({
    required this.question,
    required this.answers,
    required this.most,
    required this.ended,
    required this.open,
  });

  /// How many people voted.
  int get voters => {for (final a in answers) ...a.voters}.length;
}

/// The message another one answers.
class CoreReply {
  final String id;
  final String? sender;
  final String? name;
  final String? picture;

  /// Null while it loads, or when it can't be loaded ([gone]).
  final CoreWords? words;
  final CoreMedia? media;
  final bool gone;
  const CoreReply({
    required this.id,
    this.sender,
    this.name,
    this.picture,
    this.words,
    this.media,
    this.gone = false,
  });
}

class CoreReaction {
  final String key;
  final List<String> people;
  const CoreReaction(this.key, this.people);
}

/// Something that happened in the chat, not a message.
enum CoreNote {
  joined,
  left,
  invited,
  kicked,
  banned,
  unbanned,
  turnedDown,
  renamedSelf,
  newPicture,
  chatName,
  chatTopic,
  chatPicture,
  encrypted,
  created,
  call,
}

/// One message in a chat.
class CoreMessage {
  /// Stays the same from "sending" to "sent".
  final String key;
  final String? id;
  final String sender;
  final String? name;
  final String? picture;
  final CoreWords words;

  /// The words with their formatting, as the sender's app wrote them.
  final String? html;

  /// "* Anna waves"
  final bool emote;
  final CoreMedia? media;

  /// The words under a photo, video or file.
  final String caption;
  final CorePoll? poll;

  /// geo:… of a location.
  final String? place;
  final bool edited;
  final CoreReply? reply;

  /// Replies in this message's thread.
  final int threadReplies;
  final CoreWords? threadLast;
  final List<CoreReaction> reactions;

  /// Who has read up to here (not further).
  final List<String> readers;

  /// What happened, for [CoreKind.notice], to whom, and the new value.
  final CoreNote? note;
  final String? noteWho;
  final String? noteText;
  final DateTime time;
  final bool mine;
  final CoreSend send;

  /// Keepr's own marks on it (a place's name, a live location, …).
  final Map<String, Object?> extra;

  /// A photo or video that stays covered until it's tapped.
  final bool hidden;

  /// The message itself, for one that opens only once ([CoreKind.once]).
  final CoreMessage? secret;

  /// It came with the quantum-safe layer: true once opened, false while it
  /// can't be. Null without the layer.
  final bool? sealed;

  /// Only for the library: what it is, whole, for sending it on; and the way
  /// back to it while it's being sent.
  final rust.MessageType? type;
  final rust.SendHandle? out;
  final rust.EventOrTransactionId handle;

  const CoreMessage({
    required this.key,
    required this.id,
    required this.sender,
    required this.name,
    required this.picture,
    required this.words,
    required this.time,
    required this.mine,
    required this.send,
    required this.handle,
    this.html,
    this.emote = false,
    this.media,
    this.caption = '',
    this.poll,
    this.place,
    this.edited = false,
    this.reply,
    this.threadReplies = 0,
    this.threadLast,
    this.reactions = const [],
    this.readers = const [],
    this.note,
    this.noteWho,
    this.noteText,
    this.extra = const {},
    this.hidden = false,
    this.secret,
    this.sealed,
    this.type,
    this.out,
  });

  static const onceKey = 'chat.keepr.view_once';
  static const sealKey = 'chat.keepr.pq';
  static const _hiddenKey = 'page.codeberg.everypizza.msc4193.spoiler';

  /// The same message with some of it changed.
  CoreMessage _but({
    CoreWords? words,
    String? html,
    bool plain = false,
    CoreReply? reply,
    CoreMessage? secret,
    bool? sealed,
    bool? emote,
    List<String>? readers,
  }) => CoreMessage(
    key: key,
    id: id,
    sender: sender,
    name: name,
    picture: picture,
    words: words ?? this.words,
    html: plain ? html : this.html,
    emote: (emote ?? this.emote) && secret == null,
    media: secret == null ? media : null,
    caption: secret == null ? caption : '',
    poll: poll,
    place: place,
    edited: edited,
    reply: reply ?? this.reply,
    threadReplies: threadReplies,
    threadLast: threadLast,
    reactions: reactions,
    readers: readers ?? this.readers,
    note: note,
    noteWho: noteWho,
    noteText: noteText,
    time: time,
    mine: mine,
    send: send,
    handle: handle,
    extra: extra,
    hidden: hidden && secret == null,
    secret: secret ?? this.secret,
    sealed: sealed ?? this.sealed,
    type: secret == null ? type : null,
    out: out,
  );

  /// Opened with what was inside the quantum-safe layer (null: not yet).
  CoreMessage opened(Map<String, Object?>? inside) {
    final body = inside?['body'];
    if (body is! String) return _but(sealed: false);
    final html = inside!['formatted_body'];
    return _but(
      words: (kind: CoreKind.text, text: body),
      html:
          inside['format'] == 'org.matrix.custom.html' && html is String
          ? html
          : null,
      plain: true,
      sealed: true,
      emote: inside['msgtype'] == 'm.emote',
    );
  }

  /// Read by [more] people too.
  CoreMessage readBy(Iterable<String> more) =>
      _but(readers: {...readers, ...more}.toList());

  /// With the answered message as it's shown in the chat.
  CoreMessage answering(CoreMessage m) => _but(
    reply: CoreReply(
      id: reply!.id,
      sender: m.sender,
      name: m.name,
      picture: m.picture,
      words: m.words,
      media: m.hidden ? null : m.media,
    ),
  );

  /// Keepr's own marks, from the message as it was sent.
  static Map<String, Object?> _marks(rust.EventTimelineItem e) {
    try {
      final p = e.lazyProvider;
      final raw = p.latestJson();
      // reading it whole is only worth it when there's a mark in it
      if (raw == null ||
          !(raw.contains('"chat.keepr.') || raw.contains(_hiddenKey))) {
        return const {};
      }
      final j = jsonDecode(raw);
      final c = j is Map ? j['content'] : null;
      if (c is! Map) return const {};
      final edit = c['m.new_content'];
      bool ours(Object? k) =>
          k is String && (k.startsWith('chat.keepr.') || k == _hiddenKey);
      return {
        for (final from in [c, if (edit is Map) edit])
          for (final x in from.entries)
            if (ours(x.key)) x.key as String: x.value,
      };
    } catch (_) {
      return const {};
    }
  }

  static CoreMessage? from(rust.TimelineItem item) {
    final e = item.asEvent();
    // days and "new messages" lines aren't messages
    if (e == null) return null;
    final id = e.eventOrTransactionId;
    final who = e.senderProfile;
    final content = e.content;
    final note = _note(content);
    if (content is! rust.MsgLikeTimelineItemContent && note == null) {
      return null;
    }
    final like = content is rust.MsgLikeTimelineItemContent
        ? content.content
        : null;
    final kind = like?.kind;
    final type = kind is rust.MessageMsgLikeKind ? kind.content.msgType : null;
    // someone wants to compare pictures: that opens a pane of its own
    if (type != null && coreComparing(type)) return null;
    final thread = like?.threadSummary;
    final last = thread?.latestEvent();
    final extra = note == null ? _marks(e) : const <String, Object?>{};
    final mark = extra[_hiddenKey];
    final words = coreWords(content);
    final m = CoreMessage(
      key: item.uniqueId().id,
      id: id is rust.EventIdEventOrTransactionId ? id.eventId : null,
      handle: id,
      sender: e.sender,
      name: coreName(who),
      picture: corePicture(who),
      words: type is rust.ImageMessageType && _isSticker(type, extra)
          ? (kind: CoreKind.sticker, text: words.text)
          : words,
      html: _html(type),
      emote: type is rust.EmoteMessageType,
      media: coreMedia(kind),
      caption: _caption(type),
      poll: kind is rust.PollMsgLikeKind ? _poll(kind) : null,
      place: type is rust.LocationMessageType ? type.content.geoUri : null,
      edited: switch (kind) {
        rust.MessageMsgLikeKind() => kind.content.isEdited,
        rust.PollMsgLikeKind() => kind.hasBeenEdited,
        _ => false,
      },
      reply: _reply(like?.inReplyTo),
      threadReplies: thread?.numReplies() ?? 0,
      threadLast: last is rust.ReadyEmbeddedEventDetails
          ? coreWords(last.content)
          : null,
      reactions: [
        for (final r in e.reactions)
          CoreReaction(r.key, [for (final s in r.senders) s.senderId]),
      ],
      readers: e.readReceipts.keys.toList(),
      note: note?.kind,
      noteWho: note?.who,
      noteText: note?.text,
      time: DateTime.fromMillisecondsSinceEpoch(e.timestamp),
      mine: e.isOwn,
      send: switch (e.localSendState) {
        rust.NotSentYetEventSendState() => CoreSend.sending,
        // no connection: it waits and goes by itself later
        rust.SendingFailedEventSendState(isRecoverable: true) =>
          CoreSend.sending,
        rust.SendingFailedEventSendState() => CoreSend.failed,
        _ => CoreSend.sent,
      },
      extra: extra,
      hidden: mark != null && mark != false,
      type: type,
      out: e.localSendState == null ? null : _way(e),
    );
    return extra[onceKey] == true && m.words.kind != CoreKind.deleted
        ? m._but(words: (kind: CoreKind.once, text: ''), plain: true, secret: m)
        : m;
  }

  /// A sticker sent as a picture: from the keyboard, made of words, or the
  /// kind of picture stickers usually are. It has no frame, and isn't one of
  /// the photos.
  static bool _isSticker(
    rust.ImageMessageType type,
    Map<String, Object?> extra,
  ) =>
      extra['chat.keepr.sticker'] == true ||
      (type.content.info?.mimetype == 'image/webp' &&
          extra[_hiddenKey] == null &&
          extra[onceKey] == null &&
          _caption(type).isEmpty);

  static rust.SendHandle? _way(rust.EventTimelineItem e) {
    try {
      return e.lazyProvider.getSendHandle();
    } catch (_) {
      return null;
    }
  }

  static CoreReply? _reply(rust.InReplyToDetails? r) {
    if (r == null) return null;
    final id = r.eventId();
    final e = r.event();
    if (e is! rust.ReadyEmbeddedEventDetails) {
      return CoreReply(
        id: id,
        gone: e is rust.ErrorExceptionEmbeddedEventDetails,
      );
    }
    final c = e.content;
    return CoreReply(
      id: id,
      sender: e.sender,
      name: coreName(e.senderProfile),
      picture: corePicture(e.senderProfile),
      words: coreWords(c),
      media: c is rust.MsgLikeTimelineItemContent
          ? coreMedia(c.content.kind)
          : null,
    );
  }

  static String? _html(rust.MessageType? type) {
    final f = switch (type) {
      rust.TextMessageType() => type.content.formatted,
      rust.NoticeMessageType() => type.content.formatted,
      rust.EmoteMessageType() => type.content.formatted,
      rust.ImageMessageType() => type.content.formattedCaption,
      rust.VideoMessageType() => type.content.formattedCaption,
      rust.AudioMessageType() => type.content.formattedCaption,
      rust.FileMessageType() => type.content.formattedCaption,
      _ => null,
    };
    return f != null && f.format is rust.HtmlMessageFormat ? f.body : null;
  }

  static String _caption(rust.MessageType? type) =>
      switch (type) {
        rust.ImageMessageType() => type.content.caption,
        rust.VideoMessageType() => type.content.caption,
        rust.AudioMessageType() => type.content.caption,
        rust.FileMessageType() => type.content.caption,
        _ => null,
      } ??
      '';

  static CorePoll _poll(rust.PollMsgLikeKind p) => CorePoll(
    question: p.question,
    answers: [
      for (final a in p.answers)
        CorePollAnswer(a.id, a.text, {...?p.votes[a.id]}),
    ],
    most: p.maxSelections,
    ended: p.endTime != null,
    open: p.endTime != null || p.kind == rust.PollKind.disclosed,
  );

  static ({CoreNote kind, String? who, String? text})? _note(
    rust.TimelineItemContent c,
  ) {
    ({CoreNote kind, String? who, String? text}) n(
      CoreNote kind, {
      String? who,
      String? text,
    }) => (kind: kind, who: who, text: text);
    switch (c) {
      case rust.RoomMembershipTimelineItemContent():
        final who = c.userDisplayName ?? c.userId;
        return switch (c.change) {
          rust.MembershipChange.joined ||
          rust.MembershipChange.invitationAccepted ||
          rust.MembershipChange.knockAccepted => n(CoreNote.joined, who: who),
          rust.MembershipChange.left => n(CoreNote.left, who: who),
          rust.MembershipChange.invited => n(CoreNote.invited, who: who),
          rust.MembershipChange.kicked => n(CoreNote.kicked, who: who),
          rust.MembershipChange.banned ||
          rust.MembershipChange.kickedAndBanned => n(
            CoreNote.banned,
            who: who,
          ),
          rust.MembershipChange.unbanned => n(CoreNote.unbanned, who: who),
          rust.MembershipChange.invitationRejected => n(
            CoreNote.turnedDown,
            who: who,
          ),
          _ => null,
        };
      case rust.ProfileChangeTimelineItemContent():
        if (c.displayName != c.prevDisplayName) {
          return n(
            CoreNote.renamedSelf,
            who: c.prevDisplayName,
            text: c.displayName,
          );
        }
        return c.avatarUrl != c.prevAvatarUrl ? n(CoreNote.newPicture) : null;
      case rust.StateTimelineItemContent():
        final s = c.content;
        return switch (s) {
          rust.RoomNameOtherState() => n(CoreNote.chatName, text: s.name),
          rust.RoomTopicOtherState() => n(CoreNote.chatTopic, text: s.topic),
          rust.RoomAvatarOtherState() => n(CoreNote.chatPicture),
          rust.RoomEncryptionOtherState() => n(CoreNote.encrypted),
          rust.RoomCreateOtherState() => n(CoreNote.created),
          _ => null,
        };
      case rust.CallInviteTimelineItemContent() ||
          rust.RtcNotificationTimelineItemContent():
        return n(CoreNote.call);
      default:
        return null;
    }
  }
}

String? corePicture(rust.ProfileDetails p) =>
    p is rust.ReadyProfileDetails ? p.avatarUrl : null;

/// The photo, video, sound or file in a message.
CoreMedia? coreMedia(rust.MsgLikeKind? kind) {
  CoreMedia image(String name, rust.MediaSource s, rust.ImageInfo? i) =>
      CoreMedia(
        name: name,
        source: s,
        small: i?.thumbnailSource,
        mime: i?.mimetype,
        size: i?.size,
        width: i?.width,
        height: i?.height,
        blur: i?.blurhash,
        animated: i?.isAnimated ?? i?.mimetype == 'image/gif',
      );
  if (kind is rust.StickerMsgLikeKind) {
    return image(kind.body, kind.source, kind.info);
  }
  if (kind is! rust.MessageMsgLikeKind) return null;
  final type = kind.content.msgType;
  switch (type) {
    case rust.ImageMessageType():
      final c = type.content;
      return image(c.filename, c.source, c.info);
    case rust.VideoMessageType():
      final c = type.content;
      return CoreMedia(
        name: c.filename,
        source: c.source,
        small: c.info?.thumbnailSource,
        mime: c.info?.mimetype,
        size: c.info?.size,
        width: c.info?.width,
        height: c.info?.height,
        blur: c.info?.blurhash,
        length: c.info?.duration,
      );
    case rust.AudioMessageType():
      final c = type.content;
      return CoreMedia(
        name: c.filename,
        source: c.source,
        mime: c.info?.mimetype,
        size: c.info?.size,
        length: c.audio?.duration ?? c.info?.duration,
        wave: c.audio?.waveform ?? const [],
      );
    case rust.FileMessageType():
      final c = type.content;
      return CoreMedia(
        name: c.filename,
        source: c.source,
        small: c.info?.thumbnailSource,
        mime: c.info?.mimetype,
        size: c.info?.size,
      );
    default:
      return null;
  }
}
