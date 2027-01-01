// SPDX-License-Identifier: AGPL-3.0-or-later

// The quantum-safe layer (vibe_pq.dart) for direct chats on the new engine.
import 'dart:convert';
import 'dart:typed_data';

import 'package:vibe/core/core_account.dart';
import 'package:vibe/core/core_chats.dart';
import 'package:vibe/core/core_messages.dart';
import 'package:vibe/core/core_news.dart';
import 'package:vibe/vibe/vibe_pq.dart';

abstract class CorePq {
  /// Shares this device's public key in a direct chat, once.
  static Future<void> publish(CoreAccount account, CoreChat chat) async {
    if (!chat.direct || chat.person == null || chat.invited) return;
    try {
      if (!await account.encrypted(chat.id)) return;
      final pair = await VibePq.mineFor(account.id, account.device);
      if (pair == null) return;
      final key = VibePq.stateKey(account.id, account.device);
      final mine = base64Encode(pair.publicKey);
      final there = await account.states(chat.id, VibePq.keyType);
      if (there.any((s) => s.key == key && s.content['key'] == mine)) return;
      await account.setState(
        chat.id,
        VibePq.keyType,
        await account.signed(
          VibePq.keyContent(account.id, account.device, mine),
        ),
        key: key,
      );
    } catch (_) {
      // no connection or not allowed: the next time the chat opens
    }
  }

  /// A new key for this phone, shared in every direct chat. What it could
  /// open before still opens.
  static Future<void> reset(CoreAccount account) async {
    await VibePq.dropPair(account.id, account.device);
    for (final c in account.chats.all) {
      await publish(account, c);
    }
    VibePq.changed.value++;
  }

  /// Every device of both people, with its checked key or null.
  static Future<List<({String user, CoreDevice device, Uint8List? key})>>
  _devices(CoreAccount account, CoreChat chat) async {
    final states = await account.states(chat.id, VibePq.keyType);
    final out = <({String user, CoreDevice device, Uint8List? key})>[];
    for (final user in [account.id, chat.person!]) {
      final devices = {
        for (final d in await account.devices(user))
          if (!d.blocked) d.id: d,
      };
      final keys = <String, Uint8List>{};
      for (final s in states) {
        final k = VibePq.checked(
          s.content,
          userId: user,
          sender: s.sender,
          stateKey: s.key,
          ed25519Of: (id) => devices[id]?.key,
          signedWith: (content, key, device) =>
              account.checkSigned(content, user, device, key),
        );
        if (k != null) keys[k.device] = k.key;
      }
      for (final d in devices.values) {
        out.add((user: user, device: d, key: keys[d.id]));
      }
    }
    return out;
  }

  /// Everyone who must be able to read it, with their keys; null when any of
  /// them has none (then messages go out as before).
  static Future<Map<String, Uint8List>?> _recipients(
    CoreAccount account,
    CoreChat chat,
  ) async {
    final other = chat.person;
    if (!chat.direct || other == null || other == account.id) return null;
    if (!VibePq.wantedIn(chat.id) || !await account.encrypted(chat.id)) {
      return null;
    }
    final all = await _devices(account, chat);
    // someone whose devices aren't known yet
    if (!{account.id, other}.every((u) => all.any((d) => d.user == u))) {
      return null;
    }
    final out = <String, Uint8List>{};
    for (final d in all) {
      final key = d.key;
      if (key == null) return null;
      out[VibePq.stateKey(d.user, d.device.id)] = key;
    }
    return out;
  }

  /// Whether new messages in this chat get the layer.
  static Future<bool> on(CoreAccount account, CoreChat chat) async {
    try {
      return await _recipients(account, chat) != null;
    } catch (_) {
      return false;
    }
  }

  /// The devices that keep the layer off: they need Keepr, and to open this
  /// chat once.
  static Future<List<String>> missing(
    CoreAccount account,
    CoreChat chat,
  ) async {
    if (!chat.direct || chat.person == null) return const [];
    try {
      return [
        for (final d in await _devices(account, chat))
          if (d.key == null) d.device.name ?? d.device.id,
      ];
    } catch (_) {
      return const [];
    }
  }

  /// The words sealed for everyone in the chat, or null when the chat isn't
  /// ready for it.
  static Future<Map<String, Object?>?> _seal(
    CoreAccount account,
    CoreChat chat,
    String text,
    CoreWriting how,
  ) async {
    // effects and "opens once" stay as they are, like today
    if (how.extra.isNotEmpty) return null;
    try {
      final to = await _recipients(account, chat);
      if (to == null) return null;
      final html = how.html;
      return await VibePq.seal(
        chat.id,
        account.id,
        to,
        {
          'msgtype': how.emote ? 'm.emote' : 'm.text',
          'body': text,
          if (html != null) ...{
            'format': 'org.matrix.custom.html',
            'formatted_body': html,
          },
        },
        // a new chat key needs a connection; without one it's sent as before
        (share) => account.sync == CoreSync.offline
            ? throw StateError('offline')
            : account
                  .post(chat.id, share, type: VibePq.shareType)
                  .timeout(const Duration(seconds: 8)),
      );
    } catch (_) {
      return null;
    }
  }

  /// Sends words, with the layer when the chat is ready for it.
  static Future<void> send(
    CoreAccount account,
    CoreChat chat,
    CoreMessages into,
    String text, {
    CoreWriting how = const CoreWriting(),
    CoreMessage? to,
  }) async {
    final sealed = await _seal(account, chat, text, how);
    if (sealed == null) return into.send(text, how: how, to: to);
    await into.send(
      VibePq.fallback,
      how: CoreWriting(extra: {VibePq.wrapKey: sealed}),
      to: to,
    );
  }

  /// A quick answer from the list, with the layer when it's on.
  static Future<void> say(
    CoreAccount account,
    CoreChat chat,
    String text,
  ) async {
    if (!await on(account, chat)) return account.say(chat.id, text);
    final m = await account.messages(chat.id);
    try {
      await send(account, chat, m, text);
      await m.read(openly: account.openly);
    } finally {
      m.close();
    }
  }

  /// Changes a message's words the same way.
  static Future<void> edit(
    CoreAccount account,
    CoreChat chat,
    CoreMessages into,
    CoreMessage m,
    String text, {
    CoreWriting how = const CoreWriting(),
  }) async {
    final id = m.id;
    final sealed = m.media != null || id == null
        ? null
        : await _seal(account, chat, text, how);
    if (sealed == null) return into.edit(m, text, how: how);
    final content = {
      'msgtype': 'm.text',
      'body': VibePq.fallback,
      VibePq.wrapKey: sealed,
    };
    await account.post(chat.id, {
      ...content,
      'body': '* ${VibePq.fallback}',
      'm.new_content': content,
      'm.relates_to': {'rel_type': 'm.replace', 'event_id': id},
    });
  }

  /// Opens the messages of a chat, getting their keys when they're missing.
  static CoreOpener opener(CoreAccount account, CoreChat chat) =>
      (chatId, sender, sealed) => VibePq.openFor(
        chatId,
        sender,
        sealed,
        user: account.id,
        device: account.device,
        other: chat.person,
        look: (id) async {
          final j = await account.look(chatId, id);
          final type = j['type'], from = j['sender'], c = j['content'];
          return type is String && from is String && c is Map<String, Object?>
              ? (type: type, sender: from, content: c)
              : null;
        },
      );
}
