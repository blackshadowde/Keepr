// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:vibe/vibe/keepr_icons.dart';
import 'package:vibe/vibe/vibe_palette.dart';
import 'package:vibe/utils/matrix_sdk_extensions/matrix_file_extension.dart';
import 'package:vibe/utils/size_string.dart';
import 'package:vibe/vibe/vibe_haptics.dart';
import 'package:vibe/widgets/adaptive_dialogs/show_ok_cancel_alert_dialog.dart';
import 'package:chewie/chewie.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:video_player/video_player.dart';
import 'package:matrix/matrix.dart';

/// Large file transfer between Vibe users.
///
/// A file bigger than the server allows is cut into parts. Each part is sent
/// as a normal (end-to-end encrypted, in encrypted rooms) file message with
/// a `chat.keepr.chunk` block. The LAST part also lists the event ids of all
/// earlier parts, so the receiver can fetch them and join the file back.
/// Other Matrix apps just see "part 1 of 3" files.
abstract class VibeChunks {
  static const key = 'chat.keepr.chunk';

  /// Highest single upload we trust. matrix.org free accounts allow 10 MB
  /// per file (premium 100 MB); the server does not always report this.
  static const _fallbackLimit = 10 * 1000 * 1000;

  /// Part size. Small enough to finish quickly on a slow connection.
  static const _partSize = 8 * 1000 * 1000;

  /// Never send more than this many parts (= 200 MB at 8 MB each).
  static const _maxParts = 25;

  static int _limit(int? serverLimit) =>
      min(serverLimit ?? _fallbackLimit, _fallbackLimit);

  /// True if [size] should be split (10% safety margin under the limit).
  static bool needsSplit(int size, int? serverLimit) =>
      size > _limit(serverLimit) * 0.9;

  static int partSizeFor(int? serverLimit) =>
      min(_partSize, (_limit(serverLimit) * 0.8).floor());

  static int partCount(int size, int? serverLimit) =>
      (size / partSizeFor(serverLimit)).ceil();

  /// The caution dialog. Returns true if the user wants to send in parts.
  static Future<bool> confirm(
    BuildContext context,
    MatrixFile file,
    int? serverLimit,
  ) => confirmFor(context, file.name, file.bytes.length, serverLimit);

  static Future<bool> confirmFor(
    BuildContext context,
    String name,
    int size,
    int? serverLimit,
  ) async {
    final parts = partCount(size, serverLimit);
    if (parts > _maxParts) {
      await showOkAlertDialog(
        context: context,
        title: 'File too big',
        message:
            '$name is ${size.sizeString}. '
            'Keepr can send files up to '
            '${(_maxParts * partSizeFor(serverLimit)).sizeString}.',
      );
      return false;
    }
    final result = await showOkCancelAlertDialog(
      context: context,
      title: 'Large file',
      message:
          'Your file (${size.sizeString}) is more than the '
          'allowed size limit (${_limit(serverLimit).sizeString}).\n\n'
          'To send it, Keepr will split it into $parts parts.\n\n'
          'This only works if the person on the other side also uses Keepr. '
          'Other Matrix apps will only see separate parts.\n\n'
          'Your server may also limit uploads per day '
          '(matrix.org free accounts: 100 MB a day).',
      okLabel: 'Send in $parts parts',
      cancelLabel: 'Cancel',
    );
    return result == OkCancelResult.ok;
  }

  /// Sends [file] in parts. Each part is retried up to 5 times; if one still
  /// fails, sending stops and that part shows "Could not be sent".
  static Future<void> send(
    Room room,
    MatrixFile file,
    int? serverLimit, {
    String? threadRootEventId,
    String? threadLastEventId,
  }) async {
    final bytes = file.bytes;
    final size = bytes.length;
    final partSize = partSizeFor(serverLimit);
    final total = (size / partSize).ceil();
    final id = newId();
    final mime = file.mimeType;
    final sent = <String>[];

    for (var i = 0; i < total; i++) {
      final start = i * partSize;
      final end = min(start + partSize, size);
      final part = MatrixFile(
        bytes: Uint8List.sublistView(bytes, start, end),
        name: partName(file.name, i, total),
        mimeType: 'application/octet-stream',
      );
      final last = i == total - 1;
      final extra = <String, Object?>{
        'body': '📦 ${file.name} (part ${i + 1} of $total, open in Keepr)',
        key: mark(
          id: id,
          index: i,
          total: total,
          name: file.name,
          mime: mime,
          size: size,
          parts: last ? List<String>.of(sent) : null,
        ),
      };

      // Same txid on every attempt, so a retry replaces the failed bubble
      // instead of adding a new one. Ship/satellite links drop a lot.
      final txid = room.client.generateUniqueTransactionId();
      String? eventId;
      for (var attempt = 0; attempt < 5 && eventId == null; attempt++) {
        if (attempt > 0) {
          await Future.delayed(Duration(seconds: 4 * attempt));
        }
        try {
          eventId = await room.sendFileEvent(
            part,
            txid: txid,
            extraContent: extra,
            threadRootEventId: threadRootEventId as EventId?,
            threadLastEventId: threadLastEventId as EventId?,
          );
        } on FileTooBigMatrixException {
          rethrow;
        } on MatrixException catch (e) {
          final retryAfterMs = e.retryAfterMs;
          if (e.error == MatrixError.M_LIMIT_EXCEEDED && retryAfterMs != null) {
            await Future.delayed(Duration(milliseconds: retryAfterMs));
          } else if (e.error == MatrixError.M_TOO_LARGE || attempt == 4) {
            rethrow;
          }
        } catch (_) {
          if (attempt == 4) rethrow;
        }
      }
      if (eventId == null) {
        throw Exception('Part ${i + 1} of $total could not be sent.');
      }
      sent.add(eventId);
    }
  }

  static String newId() =>
      '${DateTime.now().millisecondsSinceEpoch}-${Random.secure().nextInt(1 << 32)}';

  static String partName(String name, int i, int total) =>
      '$name.part${i + 1}of$total';

  /// What says that a file is part [index] of a larger one. The last part
  /// has the ids of the earlier [parts].
  static Map<String, Object?> mark({
    required String id,
    required int index,
    required int total,
    required String name,
    required String mime,
    required int size,
    List<String>? parts,
  }) => {
    'v': 1,
    'id': id,
    'index': index,
    'total': total,
    'name': name,
    'mimetype': mime,
    'size': size,
    'parts': ?parts,
  };

  /// The `chat.keepr.chunk` block of [event], or null if it is not a part.
  static Map<String, Object?>? info(Event event) => read(
    // also the old key (sent before the rename, or by the old version)
    event.content[key] ?? event.content['chat.vibe.chunk'],
  );

  static Map<String, Object?>? read(Object? c) {
    if (c is! Map) return null;
    final m = Map<String, Object?>.from(c);
    if (m['id'] is! String || m['index'] is! int || m['total'] is! int) {
      return null;
    }
    return m;
  }
}

/// What a part looks like in the chat. Earlier parts are a small line; the
/// last part is the card with "Download & save".
class VibeChunkCard extends StatefulWidget {
  final Map<String, Object?> info;

  /// The part this card is on.
  final String id;
  final bool sending;

  /// Gets one part: what it says about itself, and its bytes.
  final Future<({Map<String, Object?>? info, Uint8List bytes})?> Function(
    String id,
  )
  part;
  const VibeChunkCard.of({
    required this.info,
    required this.id,
    required this.sending,
    required this.part,
    super.key,
  });

  VibeChunkCard(Event event, {Key? key})
    : this.of(
        key: key,
        info: VibeChunks.info(event)!,
        id: event.eventId,
        sending: !event.status.isSent,
        part: (id) async {
          final ev = id == event.eventId
              ? event
              : await event.room.getEventById(EventId(id));
          return ev == null
              ? null
              : (
                  info: VibeChunks.info(ev),
                  bytes: (await ev.downloadAndDecryptAttachment()).bytes,
                );
        },
      );

  @override
  State<VibeChunkCard> createState() => _VibeChunkCardState();
}

class _VibeChunkCardState extends State<VibeChunkCard> {
  String? _progress;
  String? _error;
  MatrixFile? _joined;

  Map<String, Object?> get _info => widget.info;

  // split videos can be played once joined, not only saved
  bool get _isVideo {
    final info = _info;
    final mime = (info['mimetype'] as String?) ?? '';
    final name = ((info['name'] as String?) ?? '').toLowerCase();
    return mime.startsWith('video/') ||
        RegExp(r'\.(mp4|m4v|mov|webm|mkv|3gp)$').hasMatch(name);
  }

  Future<void> _play() async {
    if (_joined == null) await _join(thenSave: false);
    final file = _joined;
    if (file == null || !mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => _ChunkVideoPage(file)),
    );
  }

  Future<void> _join({bool thenSave = true}) async {
    final info = _info;
    final total = info['total'] as int;
    final size = info['size'];
    final name = (info['name'] as String?) ?? 'file';
    final mime = info['mimetype'] as String?;
    final earlier = (info['parts'] is List)
        ? (info['parts'] as List).whereType<String>().toList()
        : <String>[];
    final ids = [...earlier, widget.id];

    setState(() {
      _error = null;
      _progress = 'Starting…';
    });
    try {
      if (ids.length != total) {
        throw Exception(
          'Only ${ids.length} of $total parts are listed. Ask the sender to '
          'send the file again.',
        );
      }
      final out = BytesBuilder(copy: false);
      for (var i = 0; i < total; i++) {
        if (!mounted) return;
        setState(() => _progress = 'Downloading part ${i + 1} of $total…');
        final got = await widget.part(ids[i]);
        if (got == null) {
          throw Exception('Part ${i + 1} of $total is missing.');
        }
        final pInfo = got.info;
        if (pInfo == null ||
            pInfo['id'] != info['id'] ||
            pInfo['index'] != i) {
          throw Exception('Part ${i + 1} of $total does not match.');
        }
        out.add(got.bytes);
      }
      final bytes = out.takeBytes();
      if (size is int && bytes.length != size) {
        throw Exception(
          'Joined file is ${bytes.length.sizeString}, expected '
          '${size.sizeString}. A part may be damaged.',
        );
      }
      final file = MatrixFile(
        bytes: bytes,
        name: name,
        mimeType: mime,
      ).detectFileType;
      if (!mounted) return;
      VibeHaptics.medium();
      setState(() {
        _joined = file;
        _progress = null;
      });
      if (thenSave) await file.save(context);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _progress = null;
        _error = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final info = _info;
    final index = info['index'] as int;
    final total = info['total'] as int;
    final name = (info['name'] as String?) ?? 'file';
    final size = info['size'];
    final isLast = index == total - 1;

    if (!isLast) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(KeeprIcons.inventory_2, size: 15, color: cs.outline),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                'Part ${index + 1} of $total · $name',
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant),
              ),
            ),
          ],
        ),
      );
    }

    final sending = widget.sending;
    final joined = _joined;
    return Container(
      constraints: const BoxConstraints(maxWidth: 320),
      margin: const EdgeInsets.symmetric(vertical: 4),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: cs.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: cs.outlineVariant.withAlpha(90)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: VibePalette.accent,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  KeeprIcons.inventory_2,
                  color: Colors.white,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: cs.onSurface,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${size is int ? size.sizeString : ''} · $total parts',
                      style: TextStyle(
                        fontSize: 12,
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (_progress != null)
            Row(
              children: [
                const SizedBox.square(
                  dimension: 14,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _progress!,
                    style: TextStyle(fontSize: 12.5, color: cs.onSurface),
                  ),
                ),
              ],
            )
          else if (sending)
            Text(
              'Sending last part…',
              style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant),
            )
          else if (joined != null) ...[
            if (_isVideo)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: VibePalette.accent,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: _play,
                    icon: const Icon(KeeprIcons.play_arrow, size: 20),
                    label: const Text('Play'),
                  ),
                ),
              ),
            Row(
              children: [
                Expanded(
                  child: FilledButton.tonalIcon(
                    onPressed: () => joined.save(context),
                    icon: const Icon(KeeprIcons.download, size: 18),
                    label: const Text('Save'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton.tonalIcon(
                    onPressed: () => joined.share(context),
                    icon: const Icon(KeeprIcons.share, size: 18),
                    label: const Text('Share'),
                  ),
                ),
              ],
            ),
          ] else if (_isVideo)
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: VibePalette.accent,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: _play,
                    icon: const Icon(KeeprIcons.play_arrow, size: 20),
                    label: const Text('Play'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton.tonalIcon(
                    onPressed: _join,
                    icon: const Icon(KeeprIcons.download, size: 18),
                    label: const Text('Save'),
                  ),
                ),
              ],
            )
          else
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: VibePalette.accent,
                  foregroundColor: Colors.white,
                ),
                onPressed: _join,
                icon: const Icon(KeeprIcons.download, size: 18),
                label: const Text('Download & save'),
              ),
            ),
          if (_error != null) ...[
            const SizedBox(height: 8),
            Text(
              _error!,
              style: TextStyle(fontSize: 12, color: cs.error),
            ),
          ],
        ],
      ),
    );
  }
}

/// A joined split video, played full screen.
class _ChunkVideoPage extends StatefulWidget {
  final MatrixFile file;
  const _ChunkVideoPage(this.file);

  @override
  State<_ChunkVideoPage> createState() => _ChunkVideoPageState();
}

class _ChunkVideoPageState extends State<_ChunkVideoPage> {
  VideoPlayerController? _video;
  ChewieController? _chewie;
  String? _error;

  @override
  void initState() {
    super.initState();
    _open();
  }

  Future<void> _open() async {
    try {
      final f = widget.file;
      final VideoPlayerController video;
      if (kIsWeb) {
        video = VideoPlayerController.networkUrl(
          Uri.dataFromBytes(f.bytes, mimeType: f.mimeType),
        );
      } else {
        // the player needs a file: written once to the app's temp folder
        final dir = await getTemporaryDirectory();
        final out = File(
          '${dir.path}/keepr_joined_${f.bytes.length}_${Uri.encodeComponent(f.name)}',
        );
        if (!await out.exists()) await out.writeAsBytes(f.bytes);
        video = VideoPlayerController.file(out);
      }
      _video = video;
      await video.initialize();
      if (!mounted) return;
      setState(() {
        _chewie = ChewieController(
          videoPlayerController: video,
          autoPlay: true,
          aspectRatio: video.value.aspectRatio,
        );
      });
    } catch (e) {
      if (mounted) setState(() => _error = "Couldn't play this video");
    }
  }

  @override
  void dispose() {
    _chewie?.dispose();
    _video?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final chewie = _chewie;
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Stack(
          children: [
            Center(
              child: chewie != null
                  ? Chewie(controller: chewie)
                  : _error != null
                  ? Text(_error!, style: const TextStyle(color: Colors.white70))
                  : const CircularProgressIndicator(color: Colors.white),
            ),
            Positioned(
              left: 12,
              top: 8,
              child: IconButton(
                tooltip: 'Close',
                style: IconButton.styleFrom(
                  backgroundColor: Colors.white24,
                  foregroundColor: Colors.white,
                ),
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(KeeprIcons.close),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
