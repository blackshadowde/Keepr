// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:convert';

import 'package:keepr_matrix/matrix_sdk_ffi.dart' as rust;
import 'package:keepr_matrix/matrix_sdk_ui.dart' as ui;

import 'core_message.dart';
import 'core_problem.dart';
import 'core_words.dart';
import 'core_writing.dart';

export 'core_message.dart';
export 'core_writing.dart';

/// Which messages to show.
enum CoreView {
  chat,
  thread,
  around,
  pinned,

  /// Only one kind, from the whole chat and its threads.
  media,
  files,
  links,
  voice;

  static const _kinds = {
    media: [
      rust.RoomMessageEventMessageType.image,
      rust.RoomMessageEventMessageType.video,
    ],
    files: [
      rust.RoomMessageEventMessageType.file,
      rust.RoomMessageEventMessageType.audio,
    ],
    links: [
      rust.RoomMessageEventMessageType.text,
      rust.RoomMessageEventMessageType.notice,
      rust.RoomMessageEventMessageType.emote,
    ],
    voice: [rust.RoomMessageEventMessageType.audio],
  };
}

/// A sticker (or a group's own emoji) that can be sent.
class CoreSticker {
  final String name;
  final String url;
  final String? mime;
  final int? width;
  final int? height;
  const CoreSticker(this.name, this.url, {this.mime, this.width, this.height});
}

/// Opens the quantum-safe layer of a message, or null when its key isn't
/// here (yet).
typedef CoreOpener =
    Map<String, Object?>? Function(
      String chatId,
      String sender,
      Map<String, Object?> sealed,
    );

typedef _Item = ({CoreMessage? message, bool marker, List<String> readers});

/// The messages of one chat, oldest first, while it's open.
class CoreMessages implements rust.TimelineListener {
  final rust.Room _room;
  final CoreView view;

  /// The thread's first message, or the message to show the ones around.
  final String? at;
  late final String _chat = _room.id();
  late final rust.Timeline _timeline;
  final _items = <_Item>[];
  final _changes = StreamController<void>.broadcast();
  rust.TaskHandle? _handle;
  bool _closed = false;

  CoreMessages._(this._room, this.view, this.at);

  static Future<CoreMessages> open(
    rust.Room room, {
    CoreView view = CoreView.chat,
    String? at,
  }) async {
    final m = CoreMessages._(room, view, at);
    m._timeline = await room.timelineWithConfiguration(
      configuration: rust.TimelineConfiguration(
        focus: switch (view) {
          // threads have their own place
          CoreView.chat => rust.LiveTimelineFocus(true),
          CoreView.thread => rust.ThreadTimelineFocus(at!),
          CoreView.around => rust.EventTimelineFocus(
            eventId: at!,
            numContextEvents: 30,
            threadMode: ui.AutomaticTimelineEventFocusThreadMode(true),
          ),
          CoreView.pinned => rust.PinnedEventsTimelineFocus(),
          _ => rust.LiveTimelineFocus(false),
        },
        filter: switch (CoreView._kinds[view]) {
          null => rust.AllTimelineFilter(),
          final kinds => rust.OnlyMessageTimelineFilter(kinds),
        },
        dateDividerMode: rust.DateDividerMode.daily,
        trackReadReceipts:
            view == CoreView.pinned || CoreView._kinds.containsKey(view)
            ? ui.TimelineReadReceiptTracking.disabled
            : ui.TimelineReadReceiptTracking.messageLikeEvents,
        reportUtds: false,
      ),
    );
    m._handle = await m._timeline.addListener(listener: m);
    return m;
  }

  static _Item _read(rust.TimelineItem item) => (
    message: CoreMessage.from(item),
    marker: item.asVirtual() is rust.ReadMarkerVirtualTimelineItem,
    readers: item.asEvent()?.readReceipts.keys.toList() ?? const [],
  );

  Stream<void> get changes => _changes.stream;

  /// Oldest first. Kept until something changes: screens ask often.
  List<CoreMessage> get all => _all ??= _work();
  List<CoreMessage>? _all;

  CoreOpener? _opener;
  set opener(CoreOpener? o) {
    _opener = o;
    refresh();
  }

  /// A key came: what couldn't be opened may open now.
  void refresh() {
    if (_closed) return;
    _kept = Map.identity();
    _all = null;
    _changes.add(null);
  }

  /// Opened and answering messages as they were made last time. While nothing
  /// about one changed it stays the very same, so its row isn't drawn again.
  var _kept = Map<CoreMessage, (CoreMessage?, CoreMessage)>.identity();
  var _read2 = Map<CoreMessage, (String, CoreMessage)>.identity();

  List<CoreMessage> _work() {
    final by = <String, CoreMessage>{};
    final kept = Map<CoreMessage, (CoreMessage?, CoreMessage)>.identity();
    final read = Map<CoreMessage, (String, CoreMessage)>.identity();
    final out = <CoreMessage>[];
    for (final i in _items) {
      var m = i.message;
      if (m == null) {
        // read up to something that isn't shown: they've read what's above
        if (i.readers.isNotEmpty && out.isNotEmpty) {
          final was = out.last;
          final who = i.readers.join(' ');
          final old = _read2[was];
          final now = old != null && old.$1 == who
              ? old.$2
              : was.readBy(i.readers);
          read[was] = (who, now);
          out.last = now;
        }
        continue;
      }
      // an answer shows its message the way the chat does: opened, or only
      // that it opens once
      final raw = m;
      final to = by[raw.reply?.id];
      final old = _kept[raw];
      if (old != null && identical(old.$1, to)) {
        m = old.$2;
      } else {
        final seal = raw.extra[CoreMessage.sealKey];
        if (seal is Map<String, Object?> && raw.words.kind == CoreKind.text) {
          m = raw.opened(_opener?.call(_chat, raw.sender, seal));
        }
        if (to != null) m = m.answering(to);
      }
      kept[raw] = (to, m);
      if (m.id != null) by[m.id!] = m;
      out.add(m);
    }
    _kept = kept;
    _read2 = read;
    return out;
  }

  /// The first message you haven't read, when others are above it.
  String? get unreadFrom {
    var past = false;
    for (final i in _items) {
      if (i.marker) past = true;
      final m = i.message;
      if (past && m != null) return m.key;
    }
    return null;
  }

  @override
  void onUpdate(List<rust.TimelineDiff> diff) {
    if (_closed) return;
    for (final d in diff) {
      switch (d) {
        case rust.AppendTimelineDiff():
          _items.addAll(d.values.map(_read));
        case rust.ClearTimelineDiff():
          _items.clear();
        case rust.PushFrontTimelineDiff():
          _items.insert(0, _read(d.value));
        case rust.PushBackTimelineDiff():
          _items.add(_read(d.value));
        case rust.PopFrontTimelineDiff():
          _items.removeAt(0);
        case rust.PopBackTimelineDiff():
          _items.removeLast();
        case rust.InsertTimelineDiff():
          _items.insert(d.index, _read(d.value));
        case rust.SetTimelineDiff():
          _items[d.index] = _read(d.value);
        case rust.RemoveTimelineDiff():
          _items.removeAt(d.index);
        case rust.TruncateTimelineDiff():
          _items.length = d.length;
        case rust.ResetTimelineDiff():
          _items
            ..clear()
            ..addAll(d.values.map(_read));
      }
    }
    _all = null;
    _changes.add(null);
  }

  /// Loads newer messages, while looking [CoreView.around] an old one. True
  /// once the newest is reached.
  Future<bool> newer([int count = 30]) => _guard(
    () => _timeline.paginateForwards(numEvents: count),
  );

  /// Adds or takes back your reaction.
  Future<void> react(CoreMessage m, String key) => _guard(
    () => _timeline.toggleReaction(itemId: m.handle, key: key),
  );

  Future<void> vote(CoreMessage poll, List<String> answers) => _guard(
    () => _timeline.sendPollResponse(
      pollStartEventId: poll.id!,
      answers: answers,
    ),
  );

  /// Asks for the message an answer is about, when it isn't here yet.
  final _fetched = <String>{};
  void fetchReply(CoreMessage m) {
    final id = m.id;
    if (id == null || !_fetched.add(id)) return;
    unawaited(
      _timeline.fetchDetailsForEvent(eventId: id).then((_) {}, onError: (_) {}),
    );
  }

  /// Loads older messages. True once the start of the chat is reached.
  Future<bool> older([int count = 30]) => _guard(
    () => _timeline.paginateBackwards(numEvents: count),
  );

  Future<void> pin(CoreMessage m, bool on) => _guard(
    () => on
        ? _timeline.pinEvent(eventId: m.id!)
        : _timeline.unpinEvent(eventId: m.id!),
  );

  /// Deletes a message for everyone, or one that couldn't be sent.
  Future<void> delete(CoreMessage m) => _guard(
    () => _timeline.redactEvent(eventOrTransactionId: m.handle, reason: null),
  );

  /// Tells its sender that you opened a message that opens once; their app
  /// then deletes it.
  Future<void> viewed(CoreMessage m) => _guard(
    () => _room.sendRaw(
      eventType: 'chat.keepr.viewed',
      content: jsonEncode({
        'm.relates_to': {'rel_type': 'm.reference', 'event_id': m.id},
      }),
    ),
  );

  /// Sends words, or answers [to] with them. Without a connection they wait
  /// and go by themselves.
  Future<void> send(
    String text, {
    CoreWriting how = const CoreWriting(),
    CoreMessage? to,
  }) => _guard(() async {
    final msg = coreContent(text, how);
    if (to != null && how.extra.isNotEmpty) {
      await _timeline.sendReplyWithExtraContent(
        msg: msg,
        eventId: to.id!,
        extraContentJson: jsonEncode(how.extra),
      );
    } else if (to != null) {
      await _timeline.sendReply(msg: msg, eventId: to.id!);
    } else if (how.extra.isNotEmpty) {
      await _timeline.sendWithExtraContent(
        msg: msg,
        extraContentJson: jsonEncode(how.extra),
      );
    } else {
      await _timeline.send(msg: msg);
    }
  });

  /// Sends content as it is, words or a place, with every mark in it. Without
  /// a connection it waits.
  Future<void> sendWhole(Map<String, Object?> content) => _guard(() {
    final body = content['body'] as String;
    final geo = content['geo_uri'];
    return _timeline.sendWithExtraContent(
      msg: rust.messageEventContentNew(
        msgtype: geo is String
            ? rust.LocationMessageType(
                rust.LocationContent(
                  body: body,
                  geoUri: geo,
                  asset: rust.AssetType.sender,
                ),
              )
            : rust.TextMessageType(rust.TextMessageContent(body: body)),
      ),
      extraContentJson: jsonEncode({
        for (final e in content.entries)
          if (!const {'body', 'msgtype', 'geo_uri'}.contains(e.key))
            e.key: e.value,
      }),
    );
  });

  /// Changes a message's words, or what's written under a photo.
  Future<void> edit(
    CoreMessage m,
    String text, {
    CoreWriting how = const CoreWriting(),
  }) => _guard(() {
    final html = how.html;
    return _timeline.edit(
      eventOrTransactionId: m.handle,
      newContent: m.media == null
          ? rust.RoomMessageEditedContent(coreContent(text, how))
          : rust.MediaCaptionEditedContent(
              caption: text,
              formattedCaption: html == null
                  ? null
                  : rust.FormattedBody(
                      format: rust.HtmlMessageFormat(),
                      body: html,
                    ),
              mentions: null,
            ),
    );
  });

  /// Sends a photo, video, sound or file. Done once it's in the queue: from
  /// there it goes by itself, also after a lost connection.
  Future<void> sendFile(
    CoreOutgoing f, {
    String? caption,
    CoreWriting how = const CoreWriting(),
    CoreMessage? to,
  }) => _guard(() async {
    final params = f.params(caption: caption, how: how, to: to?.id);
    final small = f.small;
    final source = small == null
        ? null
        : rust.DataUploadSource(bytes: small.bytes, filename: 'small');
    final about = small == null
        ? null
        : rust.ThumbnailInfo(
            width: small.width,
            height: small.height,
            mimetype: small.mime,
            size: small.bytes.length,
          );
    final wave = f.wave;
    final kind = f.mime.split('/').first;
    final rust.SendAttachmentJoinHandle handle;
    if (wave != null) {
      handle = _timeline.sendVoiceMessage(
        params: params,
        audioInfo: rust.AudioInfo(
          duration: f.length,
          size: f.size,
          mimetype: f.mime,
        ),
        waveform: wave,
      );
    } else if (kind == 'image' && f.width != null) {
      handle = _timeline.sendImage(
        params: params,
        thumbnailSource: source,
        imageInfo: rust.ImageInfo(
          width: f.width,
          height: f.height,
          mimetype: f.mime,
          size: f.size,
          thumbnailInfo: about,
          blurhash: f.blur,
          isAnimated: f.mime == 'image/gif',
        ),
      );
    } else if (kind == 'video' && f.width != null) {
      handle = _timeline.sendVideo(
        params: params,
        thumbnailSource: source,
        videoInfo: rust.VideoInfo(
          duration: f.length,
          width: f.width,
          height: f.height,
          mimetype: f.mime,
          size: f.size,
          thumbnailInfo: about,
          blurhash: f.blur,
        ),
      );
    } else if (kind == 'audio') {
      handle = _timeline.sendAudio(
        params: params,
        audioInfo: rust.AudioInfo(
          duration: f.length,
          size: f.size,
          mimetype: f.mime,
        ),
      );
    } else {
      handle = _timeline.sendFile(
        params: params,
        fileInfo: rust.FileInfo(mimetype: f.mime, size: f.size),
      );
    }
    await handle.join();
  });

  /// Sends a message on, as it is. False when it can't be (a poll, one that
  /// opens once).
  Future<bool> forward(CoreMessage m) => _guard(() async {
    final type = m.type;
    if (m.secret != null || m.words.kind == CoreKind.once) return false;
    // one sent as a picture goes on as that picture, below
    if (m.words.kind == CoreKind.sticker && m.media != null && type == null) {
      await _timeline.sendSticker(
        body: m.media!.name,
        url: m.media!.source.url(),
        info: null,
      );
      return true;
    }
    if (m.words.kind == CoreKind.text) {
      // as it reads here, also when it came with another layer
      if (m.sealed == false) return false;
      await _timeline.send(
        msg: coreContent(
          m.words.text,
          CoreWriting(html: m.html, emote: m.emote),
        ),
      );
      return true;
    }
    if (type == null) return false;
    await _timeline.send(msg: rust.messageEventContentNew(msgtype: type));
    return true;
  });

  Future<void> poll(
    String question,
    List<String> answers, {
    required int most,
    required bool open,
  }) => _guard(
    () => _timeline.createPoll(
      question: question,
      answers: answers,
      maxSelections: most,
      pollKind: open ? rust.PollKind.disclosed : rust.PollKind.undisclosed,
    ),
  );

  Future<void> endPoll(CoreMessage m) => _guard(
    () => _timeline.endPoll(
      pollStartEventId: m.id!,
      text: 'The poll has ended.',
    ),
  );

  /// A place: geo:…, words for apps that can't show it, and Keepr's marks.
  Future<void> place(
    String geo,
    String words, [
    Map<String, Object?> extra = const {},
  ]) => _guard(
    () => _timeline.sendWithExtraContent(
      msg: rust.messageEventContentNew(
        msgtype: rust.LocationMessageType(
          rust.LocationContent(
            body: words,
            geoUri: geo,
            asset: rust.AssetType.pin,
          ),
        ),
      ),
      extraContentJson: extra.isEmpty ? null : jsonEncode(extra),
    ),
  );

  Future<void> sticker(CoreSticker s) => _guard(
    () => _timeline.sendSticker(
      body: s.name,
      url: s.url,
      info: rust.ImageInfo(width: s.width, height: s.height, mimetype: s.mime),
    ),
  );

  /// Tries again to send one that failed.
  Future<void> again(CoreMessage m) => _guard(() async {
    await m.out?.tryResend();
  });

  /// Takes back one that's still on its way or failed.
  Future<void> drop(CoreMessage m) => _guard(() async {
    final out = m.out;
    out == null ? await delete(m) : await out.abort();
  });

  /// You've read up to here. The others only hear it when [openly].
  Future<void> read({bool openly = true}) => _guard(() async {
    await _timeline.markAsRead(
      receiptType: openly
          ? rust.ReceiptType.read
          : rust.ReceiptType.readPrivate,
    );
    // where the "read up to here" line goes, on your other devices too
    if (view == CoreView.chat) {
      await _timeline.markAsRead(receiptType: rust.ReceiptType.fullyRead);
    }
  });

  Future<void> join() => _guard(_room.join);

  static Future<T> _guard<T>(Future<T> Function() work) async {
    try {
      return await work();
    } catch (e) {
      throw CoreProblem.from(e);
    }
  }

  void close() {
    _closed = true;
    _handle?.cancel();
    _handle = null;
    _changes.close();
  }
}
