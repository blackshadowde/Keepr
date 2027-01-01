// SPDX-License-Identifier: AGPL-3.0-or-later

// A chat's messages are fetched as it's tapped, so the page comes up with
// them on it instead of empty.
import 'dart:async';

import 'package:vibe/core/core_account.dart';
import 'package:vibe/core/core_chats.dart';
import 'package:vibe/core/core_messages.dart';

abstract class CoreWarm {
  static String? _key;
  static Future<CoreMessages>? _next;

  static String _of(CoreAccount account, String chat) => '${account.id}|$chat';

  /// Begins to open [chat]; its page picks it up with [take].
  static void start(CoreAccount account, CoreChat chat) {
    final key = _of(account, chat.id);
    if (chat.invited || _key == key) return;
    clear();
    _key = key;
    _next = Future.sync(() => account.messages(chat.id))..ignore();
  }

  /// Done once its first messages are here. Never waits long: a slow one
  /// opens as it is.
  static Future<void> ready() async {
    final next = _next;
    if (next == null) return;
    try {
      await (() async {
        final m = await next;
        if (m.all.isEmpty) await m.changes.first;
      })().timeout(const Duration(milliseconds: 260));
    } catch (_) {
      // the page says what's wrong
    }
  }

  static Future<CoreMessages>? take(CoreAccount account, String chat) {
    if (_key != _of(account, chat)) return null;
    final next = _next;
    _key = _next = null;
    return next;
  }

  /// One that was never opened.
  static void clear() {
    final next = _next;
    _key = _next = null;
    next?.then((m) => m.close(), onError: (_) {});
  }
}
