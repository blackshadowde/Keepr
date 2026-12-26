// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:keepr_matrix/matrix_sdk_base.dart' as base;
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
  final bool pinned;
  final bool archived;
  final bool muted;
  final bool markedUnread;
  final bool public;
  final int members;
  final String topic;

  /// The other person of a direct chat.
  final String? person;

  /// Who invited you, while [invited].
  final String? from;

  /// New messages, or marked unread by hand.
  bool get fresh => unread > 0 || markedUnread;

  /// In the archive. It comes back while it has new messages, unless muted.
  bool get hidden => archived && (unread == 0 || muted);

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
    this.pinned = false,
    this.archived = false,
    this.muted = false,
    this.markedUnread = false,
    this.public = false,
    this.members = 0,
    this.topic = '',
    this.person,
    this.from,
  });
}

class _Row {
  final rust.Room room;
  CoreChat? chat;

  /// Counts reads, so a slow older one never replaces a newer one.
  int asked = 0;
  _Row(this.room);
}

/// The chat list, newest first, kept up to date. With [spaces] it lists the
/// spaces instead.
class CoreChats implements rust.RoomListEntriesListener {
  static const _page = 50;

  final rust.RoomListService _service;
  final bool spaces;
  Timer? _later;

  /// Knows which chats are muted, once it's loaded.
  rust.NotificationSettings? _settings;
  final _rows = <_Row>[];
  final _changes = StreamController<void>.broadcast();
  final _ready = Completer<void>();
  rust.RoomListDynamicEntriesController? _controller;
  // the library stops telling us things once these are gone
  final _held = <Object>[];
  bool _closed = false;

  CoreChats(this._service, {this.spaces = false});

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
      pageSize: _page,
      listener: this,
    );
    final controller = _controller = entries.controller();
    _held.addAll([list, entries, entries.entriesStream()]);
    // nothing comes before a filter is set
    controller.setFilter(
      kind: rust.AllRoomListEntriesDynamicFilterKind([
        rust.NonLeftRoomListEntriesDynamicFilterKind(),
        spaces
            ? rust.SpaceRoomListEntriesDynamicFilterKind()
            : rust.NonSpaceRoomListEntriesDynamicFilterKind(),
        rust.DeduplicateVersionsRoomListEntriesDynamicFilterKind(),
      ]),
    );
  }

  /// The first fifty show at once; the rest follow right after, so filters
  /// and search know every chat.
  void _more() {
    // a full last page: there may be more
    if (_closed || _rows.isEmpty || _rows.length % _page != 0) return;
    _controller?.addOnePage();
    // the library may hear how many there are only after the rows
    _later ??= Timer(const Duration(seconds: 1), () {
      _later = null;
      if (!_closed) _controller?.addOnePage();
    });
  }

  /// Mutes are known from now on: every row is read again.
  void know(rust.NotificationSettings settings) {
    _settings = settings;
    unawaited(_read([..._rows]));
  }

  /// One chat, or all of them, may have changed without the list saying so.
  void again([String? id]) => unawaited(
    _read([
      for (final r in _rows)
        if (id == null || r.chat?.id == id) r,
    ]),
  );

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
          final chat = await _chat(r.room, _settings);
          if (turn == r.asked) r.chat = chat;
        } catch (_) {
          // left or forgotten meanwhile: the list says so next
        }
      }),
    );
    if (_closed) return;
    if (!_ready.isCompleted) _ready.complete();
    _changes.add(null);
    _more();
  }

  static Future<CoreChat> _chat(
    rust.Room room,
    rust.NotificationSettings? settings,
  ) async {
    final (info, last) = await (room.roomInfo(), room.latestEvent()).wait;
    final mode = settings == null
        ? info.cachedUserDefinedNotificationMode
        : await settings.getUserDefinedRoomNotificationMode(roomId: info.id);
    final from = info.inviter;
    final other = info.heroes.firstOrNull;
    CoreWords? words;
    int? time;
    var mine = false;
    switch (last) {
      case rust.RemoteLatestEventValue():
        words = coreListWords(last.content);
        time = last.timestamp;
        mine = last.isOwn;
      case rust.LocalLatestEventValue():
        words = coreListWords(last.content);
        time = last.timestamp;
        mine = true;
    }
    return CoreChat(
      id: info.id,
      name: info.displayName ?? info.canonicalAlias ?? info.id,
      // a chat with one person has their picture
      picture: info.avatarUrl ?? (info.isDm ? other?.avatarUrl : null),
      last: words,
      time: time == null ? null : DateTime.fromMillisecondsSinceEpoch(time),
      lastIsMine: mine,
      unread: info.numUnreadNotifications,
      mentions: info.numUnreadMentions,
      invited: info.membership == rust.Membership.invited,
      direct: info.isDm,
      encrypted: info.encryptionState == base.EncryptionState.encrypted,
      pinned: info.isFavourite,
      archived: info.isLowPriority,
      muted: mode == rust.RoomNotificationMode.mute,
      markedUnread: info.isMarkedUnread,
      public: info.isPublic ?? false,
      members: info.joinedMembersCount,
      topic: info.topic ?? '',
      person: info.isDm ? other?.userId ?? from?.userId : null,
      from: from?.displayName ?? from?.userId,
    );
  }

  void close() {
    _closed = true;
    _later?.cancel();
    for (final h in _held.whereType<rust.TaskHandle>()) {
      h.cancel();
    }
    _held.clear();
    _changes.close();
    if (!_ready.isCompleted) _ready.complete();
  }
}
