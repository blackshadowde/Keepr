// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:convert';

import 'package:keepr_matrix/matrix_sdk_ffi.dart' as rust;
import 'package:keepr_matrix/matrix_sdk_ui.dart' as ui;

import 'core_message.dart';
import 'core_problem.dart';
import 'core_words.dart';

export 'core_message.dart';

/// Which messages to show.
enum CoreView { chat, thread, around, pinned }

/// Opens the quantum-safe layer of a message, or null when its key isn't
/// here (yet).
typedef CoreOpener =
    Map<String, Object?>? Function(
      String chatId,
      String sender,
      Map<String, Object?> sealed,
    );

typedef _Item = ({CoreMessage? message, bool marker});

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
        },
        filter: rust.AllTimelineFilter(),
        dateDividerMode: rust.DateDividerMode.daily,
        trackReadReceipts: view == CoreView.pinned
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
  );

  Stream<void> get changes => _changes.stream;

  /// Oldest first. Kept until something changes: screens ask often.
  List<CoreMessage> get all => _all ??= _work();
  List<CoreMessage>? _all;

  CoreOpener? _opener;
  set opener(CoreOpener? o) {
    _opener = o;
    again();
  }

  /// A key came: what couldn't be opened may open now.
  void again() {
    if (_closed) return;
    _all = null;
    _changes.add(null);
  }

  List<CoreMessage> _work() {
    final by = <String, CoreMessage>{};
    final out = <CoreMessage>[];
    for (final i in _items) {
      var m = i.message;
      if (m == null) continue;
      final seal = m.extra[CoreMessage.sealKey];
      if (seal is Map<String, Object?> && m.words.kind == CoreKind.text) {
        m = m.opened(_opener?.call(_chat, m.sender, seal));
      }
      // an answer shows its message the way the chat does: opened, or only
      // that it opens once
      final to = by[m.reply?.id];
      if (to != null) m = m.answering(to);
      if (m.id != null) by[m.id!] = m;
      out.add(m);
    }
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

  /// Answers a message. [quote] has formatting in it (the quoted words).
  Future<void> reply(CoreMessage to, String text, {bool quote = false}) =>
      _guard(
        () => _timeline.sendReply(
          msg: quote
              ? rust.messageEventContentFromMarkdown(md: text)
              : _plain(text),
          eventId: to.id!,
        ),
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

  static rust.RoomMessageEventContentWithoutRelation _plain(String text) =>
      rust.messageEventContentNew(
        msgtype: rust.TextMessageType(rust.TextMessageContent(body: text)),
      );

  /// Sends plain words. Without a connection they wait and go by themselves.
  Future<void> send(String text) => _guard(
    () => _timeline.send(
      msg: _plain(text),
    ),
  );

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
