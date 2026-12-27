// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';

import 'package:keepr_matrix/matrix_sdk_ffi.dart' as rust;

/// "Send me yours": a device that hasn't got someone's status or tag asks.
const coreAsk = 'chat.keepr.ask';

/// Sends something small encrypted straight to people's devices, never into
/// a chat. Your own other devices get it too when you're among [people].
Future<void> coreQuietPost(
  rust.Client client,
  Iterable<String> people,
  String type,
  Map<String, Object?> content,
) async {
  final to = <String, List<String>>{};
  final me = client.userId(), here = client.deviceId();
  for (final p in people) {
    final devices = await client.encryption().knownDevices(userId: p);
    final ids = [
      for (final d in devices)
        if (!d.isBlocked && !(p == me && d.deviceId == here)) d.deviceId,
    ];
    if (ids.isNotEmpty) to[p] = ids;
  }
  if (to.isEmpty) return;
  await client.sendEncryptedToDeviceMessage(
    eventType: type,
    recipients: to,
    content: jsonEncode(content),
  );
}
