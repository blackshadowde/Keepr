// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'core_account.dart';
import 'core_chats.dart';
import 'core_message.dart';
import 'core_messages.dart';
import 'core_words.dart';

/// Every chat's messages as a backup keeps them: who, when and the words.
/// The same shape as today's Keepr writes, so either opens the other's.
abstract class CoreBackup {
  static const most = 5000;
  static const _unread = '[could not be decrypted]';

  /// Oldest message first. A chat marked `part` couldn't be read to its start
  /// (no connection). [opener] opens quantum-safe messages; [gone] are the
  /// messages hidden on this phone.
  static Future<Map<String, Object?>> read(
    CoreAccount account, {
    void Function(String step)? progress,
    CoreOpener Function(CoreChat chat)? opener,
    Set<String> Function(String chat)? gone,
  }) async {
    final chats = [
      for (final c in account.chats.all)
        if (!c.invited) c,
    ];
    final rooms = <Map<String, Object?>>[];
    for (final (i, c) in chats.indexed) {
      progress?.call('Reading chat ${i + 1} of ${chats.length}');
      final got = await _chat(account, c, opener?.call(c));
      final hidden = gone?.call(c.id) ?? const <String>{};
      rooms.add({
        'id': c.id,
        'name': c.name,
        'dm': c.direct,
        if (!got.whole) 'part': true,
        'm': [
          for (final m in got.all)
            if (!hidden.contains(m.id))
              if (words(m) case final b?)
                {
                  's': m.sender,
                  'n': m.name ?? m.sender,
                  't': m.time.millisecondsSinceEpoch,
                  'b': b,
                },
        ],
      });
    }
    return {
      'v': 1,
      'app': 'Keepr',
      'user': account.id,
      'created': DateTime.now().millisecondsSinceEpoch,
      'rooms': rooms,
    };
  }

  static Future<({List<CoreMessage> all, bool whole})> _chat(
    CoreAccount account,
    CoreChat chat,
    CoreOpener? opener,
  ) async {
    final main = await _some(account, chat, opener);
    final all = {for (final m in main.all) m.id ?? m.key: m};
    var whole = main.whole;
    // threads have their own place in the chat
    for (final m in main.all) {
      final id = m.id;
      if (id == null || m.threadReplies == 0) continue;
      final thread = await _some(account, chat, opener, thread: id);
      whole &= thread.whole;
      for (final t in thread.all) {
        all[t.id ?? t.key] = t;
      }
    }
    return (
      all: all.values.toList()..sort((a, b) => a.time.compareTo(b.time)),
      whole: whole,
    );
  }

  static Future<({List<CoreMessage> all, bool whole})> _some(
    CoreAccount account,
    CoreChat chat,
    CoreOpener? opener, {
    String? thread,
  }) async {
    CoreMessages? m;
    var whole = false;
    try {
      m = await account.messages(
        chat.id,
        view: thread == null ? CoreView.chat : CoreView.thread,
        at: thread,
      );
      m.opener = opener;
      for (var i = 0; i < 100 && !whole && m.all.length < most; i++) {
        whole = await m.older(100);
      }
      whole |= m.all.length >= most;
    } catch (_) {
      // no connection: what the phone has is kept
    }
    if (m == null) return (all: const <CoreMessage>[], whole: false);
    // the last ones and the keys of quantum-safe ones come a moment later
    await Future<void>.delayed(const Duration(milliseconds: 150));
    for (var i = 0; i < 10 && m.all.any((x) => x.sealed == false); i++) {
      m.refresh();
      await Future<void>.delayed(const Duration(milliseconds: 200));
    }
    final all = m.all;
    m.close();
    return (all: all, whole: whole);
  }

  /// A message in words; null when there's nothing to keep. What opens only
  /// once stays out.
  static String? words(CoreMessage m) {
    if (m.note != null) return null;
    if (m.sealed == false) return _unread;
    final text = m.words.text;
    final what = switch (m.words.kind) {
      CoreKind.text => text,
      CoreKind.photo => 'Photo',
      CoreKind.video => 'Video',
      CoreKind.voice => 'Voice message',
      CoreKind.audio || CoreKind.file => m.media?.name ?? text,
      CoreKind.location => m.place == null ? 'Location' : 'Location ${m.place}',
      CoreKind.sticker => 'Sticker',
      CoreKind.poll => 'Poll: ${m.poll?.question ?? text}',
      CoreKind.once => 'View once',
      CoreKind.locked || CoreKind.sealed => _unread,
      CoreKind.deleted || CoreKind.notice || CoreKind.other => null,
    };
    if (what == null) return null;
    final whole = m.caption.isEmpty ? what : '$what: ${m.caption}';
    return whole.isEmpty ? null : whole;
  }
}
