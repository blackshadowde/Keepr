// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';
import 'dart:typed_data';

import 'package:async/async.dart' show Result;
import 'package:cross_file/cross_file.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:matrix/matrix.dart' hide Result;
import 'package:mime/mime.dart';
import 'package:vibe/vibe/keepr_icons.dart';
import 'package:vibe/utils/localized_exception_extension.dart';
import 'package:vibe/utils/matrix_sdk_extensions/matrix_file_extension.dart';
import 'package:vibe/utils/platform_infos.dart';
import 'package:vibe/utils/resize_video.dart';
import 'package:vibe/utils/start_push_foreground_service.dart';
import 'package:http/http.dart' show ClientException;
import 'package:vibe/vibe/vibe_chunks.dart';
import 'package:vibe/vibe/vibe_haptics.dart';
import 'package:vibe/vibe/vibe_low_data.dart';

/// Files dropped on a chat wait above the text box until you press send.
abstract class VibePendingFiles {
  /// Small pictures the photo grid already had, by the file's path: they
  /// show at once, also for videos.
  static final previews = <String, Uint8List>{};

  /// Changed in place (cropped): these don't fly in from the + button.
  static final settled = Expando<bool>();

  static final _waiting = <String, List<XFile>>{};

  /// The files waiting in a chat's text box. They stay when the chat is
  /// closed and are there again when it's opened, until they're sent or
  /// taken out (or Keepr is closed for good).
  static List<XFile> waitingIn(Room room) =>
      waitingFor('${room.client.userID}|${room.id}');

  static List<XFile> waitingFor(String chat) =>
      _waiting.putIfAbsent(chat, () => []);

  static bool _isImage(XFile f) =>
      (f.mimeType ?? lookupMimeType(f.path) ?? '').startsWith('image');

  /// Sends the files one by one; a file that fails says why.
  static Future<void> send(
    BuildContext context,
    Room room,
    List<XFile> files, {
    String? threadRootEventId,
    String? threadLastEventId,
    Event? inReplyTo,
    String? caption,
  }) async {
    final messenger = ScaffoldMessenger.of(context);
    // like the attach sheet: keep Vibe running while the files upload
    if (ForegroundServices.platformSupported) {
      await ForegroundServices.startService('send_files');
    }
    try {
      await _sendAll(context, room, files, messenger, threadRootEventId,
          threadLastEventId, inReplyTo, caption);
    } finally {
      for (final f in files) {
        previews.remove(f.path);
      }
      if (ForegroundServices.platformSupported) {
        await ForegroundServices.stopService('send_files');
      }
    }
  }

  static Future<void> _sendAll(
    BuildContext context,
    Room room,
    List<XFile> files,
    ScaffoldMessengerState messenger,
    String? threadRootEventId,
    String? threadLastEventId,
    Event? inReplyTo,
    String? caption,
  ) async {
    final config = await Result.capture(room.client.getConfig());
    final serverLimit = config.asValue?.value.mUploadSize;
    for (final x in files) {
      try {
        final mime = x.mimeType ?? lookupMimeType(x.path);
        final isVideo = mime != null && mime.startsWith('video');
        MatrixImageFile? thumbnail;
        final MatrixFile file;
        if (PlatformInfos.isMobile && isVideo) {
          thumbnail = await x.getVideoThumbnail();
          file = await x.getVideoInfo(
            compress: (await x.length()) > 20 * 1000,
          );
        } else {
          file = MatrixFile(
            bytes: await x.readAsBytes(),
            name: x.name,
            mimeType: mime,
          ).detectFileType;
        }
        if (VibeChunks.needsSplit(file.bytes.length, serverLimit)) {
          if (!context.mounted) return;
          if (!await VibeChunks.confirm(context, file, serverLimit)) continue;
          await VibeChunks.send(
            room,
            file,
            serverLimit,
            threadRootEventId: threadRootEventId,
            threadLastEventId: threadLastEventId,
          );
          continue;
        }
        // the same id for the second try, so it replaces the file that
        // failed instead of showing it twice
        final txid = room.client.generateUniqueTransactionId();
        Future<void> upload() => room.sendFileEvent(
          file,
          txid: txid,
          inReplyTo: inReplyTo,
          extraContent: caption == null ? null : {'body': caption},
          thumbnail: thumbnail,
          shrinkImageMaxDimension: VibeLowData.sendMaxDimension,
          threadRootEventId: threadRootEventId as EventId?,
          threadLastEventId: threadLastEventId as EventId?,
        );
        try {
          await upload();
        } catch (e) {
          // a dropped connection mid-upload: one more try
          if (e is! IOException && e is! ClientException) rethrow;
          Logs().w('Dropped file upload failed, trying again', e);
          await Future<void>.delayed(const Duration(seconds: 2));
          await upload();
        }
      } catch (e, s) {
        Logs().w('Unable to send dropped file', e, s);
        if (!context.mounted) return;
        // the real reason under the friendly one, so a failure can be fixed
        messenger.showSnackBar(
          SnackBar(
            duration: const Duration(seconds: 8),
            showCloseIcon: true,
            content: Text(
              '${x.name}: ${e.toLocalizedString(context)}\n'
              '${e.runtimeType}: $e',
              maxLines: 4,
            ),
          ),
        );
      }
    }
  }
}

/// The files waiting in the text box, each with an × to take it out. New
/// ones pop out of the + button one after another and grow along a curve
/// into their place.
class VibePendingFilesStrip extends StatefulWidget {
  final List<XFile> files;
  final void Function(XFile file) onRemove;

  /// Tap one: look at it full screen. Where its small picture is comes too.
  final void Function(XFile file, Rect? from)? onOpen;

  /// The + button they come from.
  final GlobalKey? from;
  const VibePendingFilesStrip({
    required this.files,
    required this.onRemove,
    this.onOpen,
    this.from,
    super.key,
  });

  @override
  State<VibePendingFilesStrip> createState() => _VibePendingFilesStripState();
}

class _VibePendingFilesStripState extends State<VibePendingFilesStrip> {
  final _scroll = ScrollController();

  // when each file joined, as its turn in the group that came together
  final _turn = <XFile, int>{};

  // there already when the chat opened: these don't fly in again
  late final Set<XFile> _old = widget.files.toSet();

  @override
  void initState() {
    super.initState();
    _old;
    _join();
  }

  @override
  void didUpdateWidget(VibePendingFilesStrip old) {
    super.didUpdateWidget(old);
    _join();
  }

  void _join() {
    _turn.removeWhere((f, _) => !widget.files.contains(f));
    var n = 0;
    for (final f in widget.files) {
      if (!_turn.containsKey(f)) _turn[f] = n++;
    }
    if (n == 0) return;
    // the newest ones in view
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      final end = _scroll.position.maxScrollExtent;
      if (end <= 0) return;
      _scroll.animateTo(
        end,
        duration: const Duration(milliseconds: 520),
        curve: Curves.easeInOutCubic,
      );
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedSize(
    duration: const Duration(milliseconds: 260),
    curve: Curves.easeOutCubic,
    alignment: Alignment.topCenter,
    // they fly in from outside the strip
    clipBehavior: Clip.none,
    child: widget.files.isEmpty
        ? const SizedBox(width: double.infinity)
        : SizedBox(
            height: 80,
            width: double.infinity,
            // cut off at the text box's edges and round corners, open only
            // downwards, where they fly in from
            child: ClipRRect(
              clipper: const _BoxEdge(),
              child: SingleChildScrollView(
              controller: _scroll,
              scrollDirection: Axis.horizontal,
              clipBehavior: Clip.none,
              padding: const EdgeInsets.fromLTRB(6, 2, 0, 6),
              child: Row(
                children: [
                  for (final f in widget.files)
                    _Pending(
                      key: ObjectKey(f),
                      file: f,
                      turn: _turn[f] ?? 0,
                      still:
                          _old.contains(f) ||
                          VibePendingFiles.settled[f] == true,
                      from: widget.from,
                      onRemove: () => widget.onRemove(f),
                      onOpen: widget.onOpen == null
                          ? null
                          : (from) => widget.onOpen!(f, from),
                    ),
                ],
              ),
            ),
            ),
          ),
  );
}

/// The text box's outline around the waiting files.
class _BoxEdge extends CustomClipper<RRect> {
  const _BoxEdge();

  @override
  RRect getClip(Size size) => RRect.fromRectAndCorners(
    Rect.fromLTRB(0, 0, size.width, size.height + 120),
    topLeft: const Radius.circular(26),
    topRight: const Radius.circular(26),
  );

  @override
  bool shouldReclip(_BoxEdge old) => false;
}

/// One waiting file.
class _Pending extends StatefulWidget {
  final XFile file;
  final int turn;

  /// In its place from the start.
  final bool still;
  final GlobalKey? from;
  final VoidCallback onRemove;
  final ValueChanged<Rect?>? onOpen;
  const _Pending({
    required this.still,
    required this.file,
    required this.turn,
    required this.from,
    required this.onRemove,
    required this.onOpen,
    super.key,
  });

  @override
  State<_Pending> createState() => _PendingState();
}

class _PendingState extends State<_Pending>
    with SingleTickerProviderStateMixin {
  static const _size = 64.0;

  /// With room for the × over its corner.
  static const _box = 72.0;
  late final AnimationController _in = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 460),
  );
  final _spot = GlobalKey();

  /// From its place to the middle of the + button.
  Offset _away = const Offset(0, 40);
  bool _leaving = false;
  late final Widget _picture = _makePicture();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _start());
  }

  Future<void> _start() async {
    if (!mounted) return;
    if (widget.still || MediaQuery.disableAnimationsOf(context)) {
      _in.value = 1;
      return;
    }
    final to = _spot.currentContext?.findRenderObject();
    final from = widget.from?.currentContext?.findRenderObject();
    if (to is RenderBox && from is RenderBox && to.hasSize && from.hasSize) {
      _away =
          from.localToGlobal(from.size.center(Offset.zero)) -
          to.localToGlobal(to.size.center(Offset.zero));
    }
    // one after another; a big batch doesn't take longer than a second
    final wait = widget.turn < 10 ? widget.turn * 60 : 600;
    if (wait > 0) await Future<void>.delayed(Duration(milliseconds: wait));
    if (mounted) _in.forward();
  }

  @override
  void dispose() {
    _in.dispose();
    super.dispose();
  }

  void _open() {
    final box = _spot.currentContext?.findRenderObject();
    widget.onOpen!(
      box is RenderBox && box.hasSize
          ? box.localToGlobal(const Offset(0, _box - _size)) &
                const Size.square(_size)
          : null,
    );
  }

  void _remove() {
    if (_leaving) return;
    VibeHaptics.light();
    setState(() => _leaving = true);
    Future.delayed(const Duration(milliseconds: 200), widget.onRemove);
  }

  // made once, so typing doesn't read the file again
  Widget _makePicture() {
    final f = widget.file;
    final small = VibePendingFiles.previews[f.path];
    final video = (f.mimeType ?? lookupMimeType(f.path) ?? '').startsWith(
      'video',
    );
    Widget? image;
    if (small != null) {
      image = Image.memory(small, fit: BoxFit.cover, gaplessPlayback: true);
    } else if (VibePendingFiles._isImage(f)) {
      image = !kIsWeb && f.path.isNotEmpty && File(f.path).existsSync()
          ? Image.file(
              File(f.path),
              fit: BoxFit.cover,
              cacheWidth: 192,
              errorBuilder: (_, _, _) => const Icon(KeeprIcons.image),
            )
          : FutureBuilder(
              future: f.readAsBytes(),
              builder: (context, snap) => snap.hasData
                  ? Image.memory(
                      snap.data!,
                      fit: BoxFit.cover,
                      cacheWidth: 192,
                      errorBuilder: (_, _, _) =>
                          const Icon(KeeprIcons.image),
                    )
                  : const SizedBox.shrink(),
            );
    }
    if (image == null) {
      return Padding(
        padding: const EdgeInsets.all(6),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              video ? KeeprIcons.movie : KeeprIcons.insert_drive_file,
              size: 22,
            ),
            Text(
              f.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 10),
            ),
          ],
        ),
      );
    }
    if (!video) return image;
    return Stack(
      fit: StackFit.expand,
      children: [
        image,
        const Center(
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: Colors.black54,
              shape: BoxShape.circle,
            ),
            child: Padding(
              padding: EdgeInsets.all(4),
              child: Icon(
                KeeprIcons.play_arrow,
                size: 18,
                color: Colors.white,
              ),
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeInOutCubic,
      width: _leaving ? 0 : _box + 2,
      height: _box,
      alignment: Alignment.centerLeft,
      child: AnimatedScale(
        scale: _leaving ? 0 : 1,
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeInCubic,
        child: OverflowBox(
          alignment: Alignment.centerLeft,
          minWidth: _box,
          maxWidth: _box,
          child: SizedBox.square(
            key: _spot,
            dimension: _box,
            child: AnimatedBuilder(
              animation: _in,
              child: _picture,
              builder: (context, picture) {
                final v = _in.value;
                // up first, then across: that bends the way there
                final up = Curves.easeOutCubic.transform(v);
                final across = Curves.easeInOutCubic.transform(v);
                final grow = Curves.easeOutCubic.transform(v);
                final away = Offset(
                  _away.dx * (1 - across),
                  _away.dy * (1 - up),
                );
                return Transform.translate(
                  offset: away,
                  child: Opacity(
                    opacity: (v * 6).clamp(0.0, 1.0),
                    child: Transform.scale(
                      scale: .34 + .66 * grow,
                      child: Stack(
                        children: [
                          Positioned(
                            left: 0,
                            bottom: 0,
                            width: _size,
                            height: _size,
                            child: GestureDetector(
                            onTap: widget.onOpen == null ? null : _open,
                            child: ClipRRect(
                              // a small circle that opens into a square
                              borderRadius: BorderRadius.circular(
                                32 - 20 * grow,
                              ),
                              child: ColoredBox(
                                color: cs.surfaceContainerHighest,
                                child: picture,
                              ),
                            ),
                          ),
                          ),
                          // take it out: a small button, a big enough spot
                          // for a finger
                          Positioned(
                            top: 0,
                            right: 0,
                            child: Opacity(
                              opacity: ((v - .7) / .3).clamp(0.0, 1.0),
                              child: Semantics(
                                button: true,
                                label: 'Remove ${widget.file.name}',
                                child: GestureDetector(
                                  behavior: HitTestBehavior.opaque,
                                  onTap: _remove,
                                  child: Padding(
                                    padding: const EdgeInsets.fromLTRB(
                                      9,
                                      0,
                                      0,
                                      9,
                                    ),
                                    child: DecoratedBox(
                                      decoration: BoxDecoration(
                                        color: cs.inverseSurface,
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: cs.surfaceContainer,
                                          width: 1.5,
                                        ),
                                      ),
                                      child: Padding(
                                        padding: const EdgeInsets.all(3),
                                        child: Icon(
                                          KeeprIcons.close,
                                          size: 14,
                                          color: cs.onInverseSurface,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
