// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:typed_data';

import 'package:keepr_matrix/matrix_sdk_ffi.dart' as rust;

/// How words are sent, beside the words themselves.
class CoreWriting {
  /// Their formatting, when they have any.
  final String? html;

  /// The people mentioned in them (they get a notification), or everyone.
  final List<String> people;
  final bool room;

  /// "* Anna waves"
  final bool emote;

  /// Keepr's own marks (opens once, an effect, …).
  final Map<String, Object?> extra;
  const CoreWriting({
    this.html,
    this.people = const [],
    this.room = false,
    this.emote = false,
    this.extra = const {},
  });
}

/// Words as the library sends them.
rust.RoomMessageEventContentWithoutRelation coreContent(
  String text,
  CoreWriting how,
) {
  final html = how.html;
  final c = html != null
      ? how.emote
            ? rust.messageEventContentFromHtmlAsEmote(
                body: text,
                htmlBody: html,
              )
            : rust.messageEventContentFromHtml(body: text, htmlBody: html)
      : rust.messageEventContentNew(
          msgtype: how.emote
              ? rust.EmoteMessageType(rust.EmoteMessageContent(body: text))
              : rust.TextMessageType(rust.TextMessageContent(body: text)),
        );
  return how.people.isEmpty && !how.room
      ? c
      : c.withMentions(
          mentions: rust.Mentions(userIds: how.people, room: how.room),
        );
}

/// A photo, video, sound or file to send.
class CoreOutgoing {
  final String name;
  final String mime;

  /// The file on this phone, or its bytes when there is none.
  final String? path;
  final Uint8List? bytes;
  final int size;
  final int? width;
  final int? height;
  final Duration? length;

  /// A small picture of it.
  final ({Uint8List bytes, int width, int height, String mime})? small;
  final String? blur;

  /// How loud it is along the way, 0 to 1: makes it a voice message.
  final List<double>? wave;

  /// Opens one time only.
  final bool once;

  /// Covered until it's tapped.
  final bool hidden;

  /// A sticker from the keyboard: no frame, not among the photos.
  final bool sticker;
  const CoreOutgoing({
    required this.name,
    required this.mime,
    required this.size,
    this.path,
    this.bytes,
    this.width,
    this.height,
    this.length,
    this.small,
    this.blur,
    this.wave,
    this.once = false,
    this.hidden = false,
    this.sticker = false,
  });

  rust.UploadParameters params({
    String? caption,
    CoreWriting how = const CoreWriting(),
    String? to,
  }) {
    final p = path;
    final extra = {
      ...how.extra,
      if (once) 'chat.keepr.view_once': true,
      if (hidden)
        'page.codeberg.everypizza.msc4193.spoiler': <String, Object?>{},
      if (sticker) 'chat.keepr.sticker': true,
    };
    return rust.UploadParameters(
      // only a file that already has the right name goes by its path
      source: p != null && p.split('/').last == name
          ? rust.FileUploadSource(p)
          : rust.DataUploadSource(bytes: bytes!, filename: name),
      caption: caption,
      formattedCaption: how.html == null || caption == null
          ? null
          : rust.FormattedBody(
              format: rust.HtmlMessageFormat(),
              body: how.html!,
            ),
      mentions: how.people.isEmpty && !how.room
          ? null
          : rust.Mentions(userIds: how.people, room: how.room),
      inReplyTo: to,
      extraContentJson: extra.isEmpty ? null : jsonEncode(extra),
    );
  }
}
