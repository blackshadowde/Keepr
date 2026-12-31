// SPDX-License-Identifier: AGPL-3.0-or-later

// Calls from a chat on the new engine, in today's call window. Everyone gets
// in through the link in the chat's (encrypted) message.
import 'package:flutter/material.dart';

import 'package:vibe/core/core_account.dart';
import 'package:vibe/vibe/vibe_call.dart';
import 'package:vibe/vibe/vibe_handle.dart';

/// Starts a call in a chat, or joins the one behind [url].
Future<void> coreCall(
  BuildContext context,
  CoreAccount account,
  String chat, {
  required bool video,
  String? url,
  String? message,
}) async {
  var name = formatDisplayHandle(account.id);
  try {
    name = (await account.me()).name ?? name;
  } catch (_) {
    // no answer: your ID will do
  }
  if (!context.mounted) return;
  await VibeCall.openAs(
    context,
    VibeCallHost(
      name: name,
      send: (content) => account.post(chat, content),
    ),
    video: video,
    url: url,
    callEventId: message,
  );
}
