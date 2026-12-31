// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';

import 'package:keepr_matrix/matrix_sdk_ffi.dart' as rust;

/// "Send me yours": a device that hasn't got someone's status or tag asks.
const coreAsk = 'chat.keepr.ask';

/// Sends something small encrypted straight to people's devices, never into
/// a chat. Your own other devices get it too when you're among [people].
/// Gives back whom it went to: someone whose devices can't be found (yet)
/// isn't among them.
Future<Set<String>> coreQuietPost(
  rust.Client client,
  Iterable<String> people,
  String type,
  Map<String, Object?> content,
) async {
  final to = <String, List<String>>{};
  final me = client.userId(), here = client.deviceId();
  final reached = <String>{};
  for (final p in people) {
    var devices = await client.encryption().knownDevices(userId: p);
    if (devices.isEmpty) {
      // never heard of them here: the server knows
      await client.encryption().userIdentity(
        userId: p,
        fallbackToServer: true,
      );
      devices = await client.encryption().knownDevices(userId: p);
    }
    final ids = [
      for (final d in devices)
        if (!d.isBlocked && !(p == me && d.deviceId == here)) d.deviceId,
    ];
    if (ids.isNotEmpty) to[p] = ids;
    // this may be your only device: there's nobody to wait for
    if (ids.isNotEmpty || (p == me && devices.isNotEmpty)) reached.add(p);
  }
  if (to.isEmpty) return reached;
  final missed = (await client.sendEncryptedToDeviceMessage(
    eventType: type,
    recipients: to,
    content: jsonEncode(content),
  )).failures;
  return {
    for (final p in reached)
      // some of their devices is enough
      if ((missed[p]?.length ?? 0) < (to[p]?.length ?? 1)) p,
  };
}
