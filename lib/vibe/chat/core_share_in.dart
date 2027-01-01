// SPDX-License-Identifier: AGPL-3.0-or-later

// What other apps share with Keepr while the new engine is open.
import 'package:cross_file/cross_file.dart';

import 'package:vibe/config/setting_keys.dart';
import 'package:vibe/core/core_account.dart';
import 'package:vibe/core/core_chats.dart';
import 'package:vibe/vibe/chat/core_text_box.dart';
import 'package:vibe/vibe/vibe_pending_files.dart';

abstract class CoreShareIn {
  /// Set by the home while it's there.
  static Future<void> Function(List<XFile> files, String words)? take;

  /// Files and words wait in the chat's text box until they're sent.
  static Future<void> leave(
    CoreAccount account,
    CoreChat chat,
    List<XFile> files,
    String words,
  ) async {
    VibePendingFiles.waitingFor(
      CoreTextBox.filesOf(account.id, chat.id, null),
    ).addAll(files);
    if (words.trim().isEmpty) return;
    final key = CoreTextBox.keyOf(chat.id, null);
    final before = AppSettings.store.getString(key) ?? '';
    await AppSettings.store.setString(
      key,
      before.trim().isEmpty ? words : '$before\n$words',
    );
  }
}
