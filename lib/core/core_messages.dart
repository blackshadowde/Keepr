// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:keepr_matrix/matrix_sdk_ffi.dart' as rust;

import 'core_problem.dart';
import 'core_words.dart';

enum CoreSend { sent, sending, failed }

/// One message in a chat.
class CoreMessage {
  /// Stays the same from "sending" to "sent".
  final String key;
  final String? id;
  final String sender;
  final String? name;
  final String? picture;
  final CoreWords words;
  final DateTime time;
  final bool mine;
  final CoreSend send;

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
  });

  static CoreMessage? _from(rust.TimelineItem item) {
    final e = item.asEvent();
    // days and "new messages" lines are the screen's own job
    if (e == null) return null;
    final id = e.eventOrTransactionId;
    final who = e.senderProfile;
    return CoreMessage(
      key: item.uniqueId().id,
      id: id is rust.EventIdEventOrTransactionId ? id.eventId : null,
      sender: e.sender,
      name: coreName(who),
      picture: who is rust.ReadyProfileDetails ? who.avatarUrl : null,
      words: coreWords(e.content),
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
    );
  }
}

/// The messages of one chat, oldest first, while it's open.
class CoreMessages implements rust.TimelineListener {
  final rust.Room _room;
  late final rust.Timeline _timeline;
  final _items = <CoreMessage?>[];
  final _changes = StreamController<void>.broadcast();
  rust.TaskHandle? _handle;
  bool _closed = false;

  CoreMessages._(this._room);

  static Future<CoreMessages> open(rust.Room room) async {
    final m = CoreMessages._(room);
    m._timeline = await room.timeline();
    m._handle = await m._timeline.addListener(listener: m);
    return m;
  }

  Stream<void> get changes => _changes.stream;
  List<CoreMessage> get all => [
    for (final m in _items)
      if (m != null) m,
  ];

  @override
  void onUpdate(List<rust.TimelineDiff> diff) {
    if (_closed) return;
    for (final d in diff) {
      switch (d) {
        case rust.AppendTimelineDiff():
          _items.addAll(d.values.map(CoreMessage._from));
        case rust.ClearTimelineDiff():
          _items.clear();
        case rust.PushFrontTimelineDiff():
          _items.insert(0, CoreMessage._from(d.value));
        case rust.PushBackTimelineDiff():
          _items.add(CoreMessage._from(d.value));
        case rust.PopFrontTimelineDiff():
          _items.removeAt(0);
        case rust.PopBackTimelineDiff():
          _items.removeLast();
        case rust.InsertTimelineDiff():
          _items.insert(d.index, CoreMessage._from(d.value));
        case rust.SetTimelineDiff():
          _items[d.index] = CoreMessage._from(d.value);
        case rust.RemoveTimelineDiff():
          _items.removeAt(d.index);
        case rust.TruncateTimelineDiff():
          _items.length = d.length;
        case rust.ResetTimelineDiff():
          _items
            ..clear()
            ..addAll(d.values.map(CoreMessage._from));
      }
    }
    _changes.add(null);
  }

  /// Loads older messages. True once the start of the chat is reached.
  Future<bool> older([int count = 30]) => _guard(
    () => _timeline.paginateBackwards(numEvents: count),
  );

  /// Sends plain words. Without a connection they wait and go by themselves.
  Future<void> send(String text) => _guard(
    () => _timeline.send(
      msg: rust.messageEventContentNew(
        msgtype: rust.TextMessageType(rust.TextMessageContent(body: text)),
      ),
    ),
  );

  /// Tells the others you've read up to here.
  Future<void> read() =>
      _guard(() => _timeline.markAsRead(receiptType: rust.ReceiptType.read));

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
