// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:keepr_matrix/matrix_sdk_ffi.dart' as rust;
import 'package:keepr_matrix/matrix_sdk_ui.dart' as ui;

/// How someone gets into a chat of a space.
enum CoreDoor { open, ask, closed }

/// A chat in a space, whether you're in it or not.
class CorePlaceRoom {
  final String id;
  final String name;
  final String? picture;
  final String topic;
  final int members;
  final bool joined;
  final bool space;

  /// A voice channel: a room made for calls, the kind other apps know too.
  final bool voice;
  static const voiceType = 'org.matrix.msc3417.call';
  final CoreDoor door;

  /// Servers that know it, for joining.
  final List<String> servers;

  const CorePlaceRoom({
    required this.id,
    required this.name,
    this.picture,
    this.topic = '',
    this.members = 0,
    this.joined = false,
    this.space = false,
    this.voice = false,
    this.door = CoreDoor.open,
    this.servers = const [],
  });
}

/// Which chats live in which of your spaces, kept up to date.
class CoreInside implements rust.SpaceServiceSpaceFiltersListener {
  rust.SpaceService? _service;
  rust.TaskHandle? _handle;
  final _changes = StreamController<void>.broadcast();
  Map<String, Set<String>> _map = const {};
  int _asked = 0;
  bool _closed = false;

  Stream<void> get changes => _changes.stream;

  /// The chats in one space.
  Set<String> of(String spaceId) => _map[spaceId] ?? const {};

  /// Every chat that lives in a space.
  Set<String> get all => {for (final ids in _map.values) ...ids};

  Future<void> open(rust.Client client) async {
    final service = await client.spaceService();
    if (_closed) return service.dispose();
    _service = service;
    final handle = await service.subscribeToSpaceFilters(listener: this);
    if (_closed) return handle.cancel();
    _handle = handle;
    await _read();
  }

  @override
  void onUpdate(List<rust.SpaceFilterUpdate> filterUpdates) =>
      unawaited(_read());

  // there are few spaces: reading them all again is simpler than following
  // each change
  Future<void> _read() async {
    final service = _service;
    if (service == null || _closed) return;
    final turn = ++_asked;
    try {
      final filters = await service.spaceFilters();
      if (_closed || turn != _asked) return;
      _map = {
        for (final f in filters) f.spaceRoom.roomId: f.descendants.toSet(),
      };
      _changes.add(null);
    } catch (_) {
      // the last answer stays
    }
  }

  /// Everything in a space, asked from the server.
  static Future<List<CorePlaceRoom>> look(
    rust.Client client,
    String spaceId,
  ) async {
    final service = await client.spaceService();
    rust.SpaceRoomList? list;
    try {
      list = await service.spaceRoomList(spaceId: spaceId);
      // page by page, with an end in case a server never says it's done
      for (var i = 0; i < 40; i++) {
        final state = list.paginationState();
        if (state is ui.IdleSpaceRoomListPaginationState && state.endReached) {
          break;
        }
        await list.paginate();
      }
      return [
        for (final r in await list.rooms())
          CorePlaceRoom(
            id: r.roomId,
            name: r.displayName,
            picture: r.avatarUrl,
            topic: r.topic ?? '',
            members: r.numJoinedMembers,
            joined: r.state == rust.Membership.joined,
            space: r.roomType is rust.SpaceRoomType,
            voice: switch (r.roomType) {
              rust.CustomRoomType(:final value) =>
                value == CorePlaceRoom.voiceType,
              _ => false,
            },
            door: switch (r.joinRule) {
              rust.KnockJoinRule() ||
              rust.KnockRestrictedJoinRule() => CoreDoor.ask,
              rust.InviteJoinRule() || rust.PrivateJoinRule() =>
                CoreDoor.closed,
              _ => CoreDoor.open,
            },
            servers: r.via,
          ),
      ];
    } finally {
      list?.dispose();
      service.dispose();
    }
  }

  void close() {
    _closed = true;
    _handle?.cancel();
    _changes.close();
  }
}
