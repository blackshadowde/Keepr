// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:keepr_matrix/matrix_sdk_ffi.dart' as rust;

import 'core_inside.dart';
import 'core_problem.dart';

/// Public groups and spaces of a server, page by page.
class CoreDirectory implements rust.RoomDirectorySearchEntriesListener {
  final rust.RoomDirectorySearch _search;
  final List<String> _servers;
  final _rooms = <CorePlaceRoom>[];
  final _changes = StreamController<void>.broadcast();
  rust.TaskHandle? _handle;
  bool _closed = false;

  CoreDirectory._(this._search, this._servers);

  static Future<CoreDirectory> open(
    rust.Client client, {
    String? server,
    String words = '',
  }) async {
    final d = CoreDirectory._(client.roomDirectorySearch(), [?server]);
    try {
      d._handle = await d._search.results(listener: d);
      await d._search.search(
        filter: words.isEmpty ? null : words,
        batchSize: 30,
        viaServerName: server,
      );
      return d;
    } catch (_) {
      d.close();
      rethrow;
    }
  }

  Stream<void> get changes => _changes.stream;
  List<CorePlaceRoom> get all => List.of(_rooms);

  /// The next page. False when there is none.
  Future<bool> more() async {
    try {
      if (_closed || await _search.isAtLastPage()) return false;
      await _search.nextPage();
      return true;
    } catch (e) {
      throw CoreProblem.from(e);
    }
  }

  CorePlaceRoom _from(rust.RoomDescription r) => CorePlaceRoom(
    id: r.roomId,
    name: r.name ?? r.alias ?? r.roomId,
    picture: r.avatarUrl,
    topic: r.topic ?? '',
    members: r.joinedMembers,
    door: switch (r.joinRule) {
      rust.PublicRoomJoinRule.knock ||
      rust.PublicRoomJoinRule.knockRestricted => CoreDoor.ask,
      rust.PublicRoomJoinRule.invite => CoreDoor.closed,
      _ => CoreDoor.open,
    },
    servers: _servers,
  );

  @override
  void onUpdate(List<rust.RoomDirectorySearchEntryUpdate> roomEntriesUpdate) {
    if (_closed) return;
    for (final u in roomEntriesUpdate) {
      switch (u) {
        case rust.AppendRoomDirectorySearchEntryUpdate():
          _rooms.addAll(u.values.map(_from));
        case rust.ClearRoomDirectorySearchEntryUpdate():
          _rooms.clear();
        case rust.PushFrontRoomDirectorySearchEntryUpdate():
          _rooms.insert(0, _from(u.value));
        case rust.PushBackRoomDirectorySearchEntryUpdate():
          _rooms.add(_from(u.value));
        case rust.PopFrontRoomDirectorySearchEntryUpdate():
          _rooms.removeAt(0);
        case rust.PopBackRoomDirectorySearchEntryUpdate():
          _rooms.removeLast();
        case rust.InsertRoomDirectorySearchEntryUpdate():
          _rooms.insert(u.index, _from(u.value));
        case rust.SetRoomDirectorySearchEntryUpdate():
          _rooms[u.index] = _from(u.value);
        case rust.RemoveRoomDirectorySearchEntryUpdate():
          _rooms.removeAt(u.index);
        case rust.TruncateRoomDirectorySearchEntryUpdate():
          _rooms.length = u.length;
        case rust.ResetRoomDirectorySearchEntryUpdate():
          _rooms
            ..clear()
            ..addAll(u.values.map(_from));
      }
    }
    _changes.add(null);
  }

  void close() {
    _closed = true;
    _handle?.cancel();
    _changes.close();
  }
}
