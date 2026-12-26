// SPDX-License-Identifier: AGPL-3.0-or-later

// Files larger than the server takes, sent in parts (vibe_chunks.dart) on the
// new engine.
import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:vibe/core/core_account.dart';
import 'package:vibe/core/core_messages.dart';
import 'package:vibe/vibe/vibe_chunks.dart';

abstract class CoreBigFiles {
  static Map<String, Object?>? info(CoreMessage m) =>
      VibeChunks.read(m.extra[VibeChunks.key]);

  /// Sends [file] part by part. It goes on when the chat is closed.
  static Future<void> send(
    CoreAccount account,
    String chatId,
    CoreOutgoing file,
    int most, {
    String? thread,
  }) async {
    final size = file.size;
    final step = VibeChunks.partSizeFor(most);
    final total = (size / step).ceil();
    final id = VibeChunks.newId();
    final sent = <String>[];
    final path = file.path;
    final all = file.bytes;
    // read a part at a time: a long video doesn't fit in memory
    final open = all == null && path != null ? await File(path).open() : null;
    final into = await account.messages(
      chatId,
      view: thread == null ? CoreView.chat : CoreView.thread,
      at: thread,
    );
    try {
      for (var i = 0; i < total; i++) {
        final from = i * step;
        final to = from + step > size ? size : from + step;
        final Uint8List bytes;
        if (open != null) {
          await open.setPosition(from);
          bytes = await open.read(to - from);
        } else {
          bytes = Uint8List.sublistView(all!, from, to);
        }
        await into.sendFile(
          CoreOutgoing(
            name: VibeChunks.partName(file.name, i, total),
            mime: 'application/octet-stream',
            size: bytes.length,
            bytes: bytes,
          ),
          how: CoreWriting(
            extra: {
              VibeChunks.key: VibeChunks.mark(
                id: id,
                index: i,
                total: total,
                name: file.name,
                mime: file.mime,
                size: size,
                parts: i == total - 1 ? List.of(sent) : null,
              ),
            },
          ),
        );
        sent.add(await _arrived(into, id, i));
      }
    } finally {
      into.close();
      await open?.close();
    }
  }

  /// Waits until a part is with the server; gives back its id.
  static Future<String> _arrived(CoreMessages into, String id, int i) {
    final done = Completer<String>();
    void look() {
      if (done.isCompleted) return;
      for (final m in into.all.reversed) {
        final c = info(m);
        if (c == null || c['id'] != id || c['index'] != i) continue;
        if (m.send == CoreSend.failed) {
          done.completeError(StateError('Part ${i + 1} could not be sent.'));
        } else if (m.id != null && m.send == CoreSend.sent) {
          done.complete(m.id);
        }
        return;
      }
    }

    final heard = into.changes.listen((_) => look());
    look();
    return done.future.whenComplete(heard.cancel);
  }

  static VibeChunkCard card(CoreAccount account, String chatId, CoreMessage m) =>
      VibeChunkCard.of(
        info: info(m)!,
        id: m.id ?? '',
        sending: m.send != CoreSend.sent,
        part: (id) async {
          final j = await account.look(chatId, id);
          final c = j['content'];
          if (c is! Map<String, Object?>) return null;
          return (
            info: VibeChunks.read(c[VibeChunks.key]),
            bytes: await account.fileOf(c),
          );
        },
      );
}
