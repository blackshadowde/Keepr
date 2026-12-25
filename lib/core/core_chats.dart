// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:keepr_matrix/matrix_sdk_ffi.dart' as rust;

import 'core_words.dart';

/// One row of the chat list.
class CoreChat {
  final String id;
  final String name;

  /// The picture's address on the server (mxc://…).
  final String? picture;
  final CoreWords? last;
  final DateTime? time;
  final bool lastIsMine;
  final int unread;
  final int mentions;
  final bool invited;
  final bool direct;
  final bool encrypted;

  const CoreChat({
    required this.id,
    required this.name,
    this.picture,
    this.last,
    this.time,
    this.lastIsMine = false,
    this.unread = 0,
    this.mentions = 0,
    this.invited = false,
    this.direct = false,
    this.encrypted = false,
  });
}

class _Row {
  final rust.Room room;
  CoreChat? chat;

  /// Counts reads, so a slow older one never replaces a newer one.
  int asked = 0;
  _Row(this.room);
}

/// The chat list, newest first, kept up to date.
class CoreChats implements rust.RoomListEntriesListener {
  final rust.RoomListService _service;
  final _rows = <_Row>[];
  final _changes = StreamController<void>.broadcast();
  final _ready = Completer<void>();
  rust.RoomListDynamicEntriesController? _controller;
  // the library stops telling us things once these are gone
  final _held = <Object>[];
  bool _closed = false;

  CoreChats(this._service);

  Stream<void> get changes => _changes.stream;

  /// Done when the first list (from the phone, or the server) is there.
  Future<void> get ready => _ready.future;

  List<CoreChat> get all => [
    for (final r in _rows)
      if (r.chat != null) r.chat!,
  ];

  Future<void> open() async {
    final list = await _service.allRooms();
    if (_closed) return;
    final entries = list.entriesWithDynamicAdapters(
      pageSize: 50,
      listener: this,
    );
    final controller = _controller = entries.controller();
    _held.addAll([list, entries, entries.entriesStream()]);
    // nothing comes before a filter is set
    controller.setFilter(
      kind: rust.AllRoomListEntriesDynamicFilterKind([
        rust.NonLeftRoomListEntriesDynamicFilterKind(),
        rust.NonSpaceRoomListEntriesDynamicFilterKind(),
        rust.DeduplicateVersionsRoomListEntriesDynamicFilterKind(),
      ]),
    );
  }

  /// The next fifty, near the end of the list.
  void more() => _controller?.addOnePage();

  @override
  void onUpdate(List<rust.RoomListEntriesUpdate> updates) {
    if (_closed) return;
    final fresh = <_Row>[];
    _Row row(rust.Room r) {
      final made = _Row(r);
      fresh.add(made);
      return made;
    }

    for (final u in updates) {
      switch (u) {
        case rust.AppendRoomListEntriesUpdate():
          _rows.addAll(u.values.map(row));
        case rust.ClearRoomListEntriesUpdate():
          _rows.clear();
        case rust.PushFrontRoomListEntriesUpdate():
          _rows.insert(0, row(u.value));
        case rust.PushBackRoomListEntriesUpdate():
          _rows.add(row(u.value));
        case rust.PopFrontRoomListEntriesUpdate():
          _rows.removeAt(0);
        case rust.PopBackRoomListEntriesUpdate():
          _rows.removeLast();
        case rust.InsertRoomListEntriesUpdate():
          _rows.insert(u.index, row(u.value));
        case rust.SetRoomListEntriesUpdate():
          // the old words stay until the new ones are read
          _rows[u.index] = row(u.value)..chat = _rows[u.index].chat;
        case rust.RemoveRoomListEntriesUpdate():
          _rows.removeAt(u.index);
        case rust.TruncateRoomListEntriesUpdate():
          _rows.length = u.length;
        case rust.ResetRoomListEntriesUpdate():
          _rows
            ..clear()
            ..addAll(u.values.map(row));
      }
    }
    unawaited(_read(fresh));
  }

  Future<void> _read(List<_Row> rows) async {
    await Future.wait(
      rows.map((r) async {
        final turn = ++r.asked;
        try {
          final chat = await _chat(r.room);
          if (turn == r.asked) r.chat = chat;
        } catch (_) {
          // left or forgotten meanwhile: the list says so next
        }
      }),
    );
    if (_closed) return;
    if (!_ready.isCompleted) _ready.complete();
    _changes.add(null);
  }

  static Future<CoreChat> _chat(rust.Room room) async {
    final (info, last) = await (room.roomInfo(), room.latestEvent()).wait;
    CoreWords? words;
    int? time;
    var mine = false;
    switch (last) {
      case rust.RemoteLatestEventValue():
        words = coreWords(last.content);
        time = last.timestamp;
        mine = last.isOwn;
      case rust.LocalLatestEventValue():
        words = coreWords(last.content);
        time = last.timestamp;
        mine = true;
      case rust.RemoteInviteLatestEventValue():
        time = last.timestamp;
    }
    return CoreChat(
      id: info.id,
      name: info.displayName ?? info.canonicalAlias ?? info.id,
      picture: info.avatarUrl,
      last: words,
      time: time == null ? null : DateTime.fromMillisecondsSinceEpoch(time),
      lastIsMine: mine,
      unread: info.numUnreadMessages,
      mentions: info.numUnreadMentions,
      invited: info.membership == rust.Membership.invited,
      direct: info.isDm,
      encrypted: info.encryptionState == rust.EncryptionState.encrypted,
    );
  }

  void close() {
    _closed = true;
    for (final h in _held.whereType<rust.TaskHandle>()) {
      h.cancel();
    }
    _held.clear();
    _changes.close();
    if (!_ready.isCompleted) _ready.complete();
  }
}
