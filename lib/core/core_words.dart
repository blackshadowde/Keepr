// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:keepr_matrix/matrix_sdk_ffi.dart' as rust;

/// What a message is. Screens choose the words and icons.
enum CoreKind {
  text,
  photo,
  video,
  voice,
  audio,
  file,
  location,
  sticker,
  poll,
  deleted,
  locked,
  notice,

  /// Opens one time only. What's in it stays out of lists and previews.
  once,

  /// It has the quantum-safe layer (only in the list; a chat opens it).
  sealed,
  other,
}

typedef CoreWords = ({CoreKind kind, String text});

/// The newest message as the list may show it: the library leaves a mark in
/// place of words that aren't for lists.
CoreWords coreListWords(rust.TimelineItemContent content) {
  final w = coreWords(content);
  return switch (w.text) {
    '\u2063keepr:once' => (kind: CoreKind.once, text: ''),
    '\u2063keepr:sealed' => (kind: CoreKind.sealed, text: ''),
    _ => w,
  };
}

/// "Compare pictures with me": it opens a pane, it isn't a message.
bool coreComparing(rust.MessageType type) =>
    type is rust.OtherMessageType && type.msgtype.startsWith('m.key.');

/// Reads a message's kind and text.
CoreWords coreWords(rust.TimelineItemContent content) {
  if (content is! rust.MsgLikeTimelineItemContent) {
    return (kind: CoreKind.notice, text: '');
  }
  final kind = content.content.kind;
  if (kind is rust.MessageMsgLikeKind) {
    final m = kind.content;
    final type = m.msgType;
    if (coreComparing(type)) return (kind: CoreKind.other, text: '');
    return (
      kind: switch (type) {
        rust.ImageMessageType() || rust.GalleryMessageType() => CoreKind.photo,
        rust.VideoMessageType() => CoreKind.video,
        rust.AudioMessageType() =>
          type.content.voice != null ? CoreKind.voice : CoreKind.audio,
        rust.FileMessageType() => CoreKind.file,
        rust.LocationMessageType() => CoreKind.location,
        _ => CoreKind.text,
      },
      text: m.body,
    );
  }
  return switch (kind) {
    rust.StickerMsgLikeKind() => (kind: CoreKind.sticker, text: kind.body),
    rust.PollMsgLikeKind() => (kind: CoreKind.poll, text: kind.question),
    rust.RedactedMsgLikeKind() => (kind: CoreKind.deleted, text: ''),
    rust.UnableToDecryptMsgLikeKind() => (kind: CoreKind.locked, text: ''),
    rust.LiveLocationMsgLikeKind() => (kind: CoreKind.location, text: ''),
    _ => (kind: CoreKind.other, text: ''),
  };
}

/// The name shown for someone, or null while it isn't known.
String? coreName(rust.ProfileDetails p) =>
    p is rust.ReadyProfileDetails ? p.displayName : null;
