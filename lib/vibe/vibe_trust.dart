// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:matrix/matrix.dart';

/// Who and what in a chat isn't verified, the same answer for the notice, the
/// lock and the encryption page.
abstract class VibeTrust {
  /// A person's devices you haven't verified. Blocked ones are dealt with:
  /// they get nothing.
  static List<DeviceKeys> unsure(DeviceKeysList? keys) => [
    ...?keys?.deviceKeys.values.where((d) => !d.blocked && !d.verified),
  ];

  /// You compared pictures with them, and every device of theirs is their own.
  static bool sure(DeviceKeysList? keys) =>
      keys?.masterKey?.verified == true && unsure(keys).isEmpty;

  /// The other people in [room] who aren't. Your own devices don't make a
  /// chat unsafe: those are in Settings, under Devices.
  static Future<List<User>> strangers(Room room) async {
    if (!room.encrypted) return const [];
    final client = room.client;
    return [
      for (final u in await room.requestParticipants())
        if (u.id != client.userID &&
            const {Membership.invite, Membership.join}.contains(u.membership) &&
            unsure(client.userDeviceKeys[u.id]).isNotEmpty)
          u,
    ];
  }
}
