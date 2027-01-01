// SPDX-License-Identifier: AGPL-3.0-or-later

// Photos, videos, voice messages and files of a chat on the new engine.
import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:share_plus/share_plus.dart';

import 'package:vibe/vibe/keepr_icons.dart';
import 'package:vibe/config/setting_keys.dart';
import 'package:vibe/core/core_account.dart';
import 'package:vibe/core/core_messages.dart';
import 'package:vibe/core/core_room.dart';
import 'package:vibe/vibe/home/core_parts.dart';
import 'package:vibe/vibe/vibe_haptics.dart';
import 'package:vibe/vibe/vibe_low_data.dart';
import 'package:vibe/vibe/vibe_media_saver.dart';
import 'package:vibe/vibe/vibe_save_all.dart';
import 'package:vibe/vibe/vibe_classic.dart';
import 'package:vibe/vibe/vibe_swipe.dart';
import 'package:vibe/widgets/blur_hash.dart';

String coreLength(Duration d) {
  final s = (d.inSeconds % 60).toString().padLeft(2, '0');
  final m = (d.inMinutes % 60).toString().padLeft(2, '0');
  return d.inHours > 0 ? '${d.inHours}:$m:$s' : '$m:$s';
}

String coreSize(int? b) => b == null
    ? ''
    : b < 1024 * 1024
    ? '${math.max(1, (b / 1024).round())} KB'
    : '${(b / (1024 * 1024)).toStringAsFixed(1)} MB';

/// The picture's few colours, or plain grey when its sender gave none.
class CoreColours extends StatelessWidget {
  final CoreMedia media;
  final double? width;
  final double? height;
  const CoreColours(this.media, {this.width, this.height, super.key});

  @override
  Widget build(BuildContext context) {
    final hash = media.blur;
    final w = width, h = height;
    // a broken one would throw while painting
    return hash == null ||
            hash.length < 6 ||
            hash.length > 100 ||
            w == null ||
            h == null ||
            !w.isFinite ||
            !h.isFinite
        ? Container(
            width: w,
            height: h,
            color: Theme.of(context).colorScheme.surfaceContainerHighest,
          )
        : BlurHash(blurhash: hash, width: w, height: h, fit: BoxFit.cover);
  }
}

/// A photo, or a video's picture.
class CoreMediaPicture extends StatefulWidget {
  final CoreAccount account;
  final CoreMedia media;
  final double? width;
  final double? height;
  final BoxFit fit;

  /// The photo itself, as sharp as the screen, over the small one.
  final bool full;
  const CoreMediaPicture({
    required this.account,
    required this.media,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.full = false,
    super.key,
  });

  @override
  State<CoreMediaPicture> createState() => _CoreMediaPictureState();
}

class _CoreMediaPictureState extends State<CoreMediaPicture> {
  // small ones stay for scrolling back
  static final _kept = <String, Uint8List>{};
  static const _px = 800;
  Uint8List? _small;
  Uint8List? _whole;
  bool _failed = false;

  String get _key => widget.media.source.url();

  /// Moving pictures play by themselves in a chat only when you want that;
  /// opened, they always do.
  bool get _plays =>
      widget.full || (AppSettings.autoplayImages.value && !VibeLowData.on);
  late bool _played = _plays;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  void didUpdateWidget(CoreMediaPicture old) {
    super.didUpdateWidget(old);
    if (old.media.source.url() != _key) {
      _small = _whole = null;
      _failed = false;
      _played = _plays;
      unawaited(_load());
    } else if (_played != _plays) {
      // changed in Settings
      _played = _plays;
      if (_played && _whole == null && widget.media.animated) {
        unawaited(_load());
      }
    }
  }

  Future<void> _load() async {
    final key = _key;
    final m = widget.media;
    _small = _kept[key];
    try {
      if (_small == null) {
        final b = await widget.account.media(m, px: _px);
        if (_kept.length > 120) _kept.remove(_kept.keys.first);
        _kept[key] = b;
        if (!mounted || key != _key) return;
        setState(() => _small = b);
      }
      // moving pictures only move in the whole file
      final moves =
          _plays && m.animated && (m.size ?? 0) < 8 * 1024 * 1024;
      if ((widget.full && _photo) || moves) {
        final b = await widget.account.media(m);
        if (mounted && key == _key) setState(() => _whole = b);
      }
    } catch (_) {
      if (mounted && key == _key && _small == null) {
        setState(() => _failed = true);
      }
    }
  }

  bool get _photo => !(widget.media.mime ?? '').startsWith('video');

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final bytes = _whole ?? _small;
    if (bytes == null) {
      if (!_failed && !widget.full && widget.media.blur != null) {
        return CoreColours(
          widget.media,
          width: widget.width,
          height: widget.height,
        );
      }
      return Container(
        width: widget.width,
        height: widget.height,
        color: widget.full ? null : cs.surfaceContainerHighest,
        alignment: Alignment.center,
        child: _failed
            ? IconButton(
                tooltip: 'Try again',
                icon: Icon(KeeprIcons.refresh, color: cs.onSurfaceVariant),
                onPressed: () {
                  setState(() => _failed = false);
                  unawaited(_load());
                },
              )
            : null,
      );
    }
    final wide = widget.width;
    final screen = MediaQuery.sizeOf(context);
    final ratio = MediaQuery.devicePixelRatioOf(context);
    // no larger in memory than it's shown
    final most = widget.full
        ? (screen.longestSide * ratio * 1.5).round()
        : wide != null && wide.isFinite
        ? (wide * ratio * (widget.fit == BoxFit.cover ? 1.5 : 1)).round()
        : null;
    final mime = widget.media.mime;
    final still =
        !_plays &&
        (widget.media.animated || mime == 'image/webp' || mime == 'image/gif');
    return Image(
      image: still
          ? CoreStill(bytes, most)
          : ResizeImage.resizeIfNeeded(most, null, MemoryImage(bytes)),
      width: wide,
      height: widget.height,
      fit: widget.fit,
      gaplessPlayback: true,
      errorBuilder: (_, _, _) => Container(
        width: wide,
        height: widget.height,
        color: cs.surfaceContainerHighest,
        alignment: Alignment.center,
        child: Icon(KeeprIcons.broken_image, color: cs.onSurfaceVariant),
      ),
    );
  }
}

/// Only the first picture of a moving one.
class CoreStill extends ImageProvider<CoreStill> {
  final Uint8List bytes;
  final int? most;
  const CoreStill(this.bytes, this.most);

  @override
  Future<CoreStill> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(CoreStill key, ImageDecoderCallback decode) =>
      OneFrameImageStreamCompleter(_first());

  Future<ImageInfo> _first() async {
    final codec = await ui.instantiateImageCodec(
      bytes,
      targetWidth: most,
      allowUpscaling: false,
    );
    try {
      return ImageInfo(image: (await codec.getNextFrame()).image);
    } finally {
      codec.dispose();
    }
  }

  @override
  bool operator ==(Object other) =>
      other is CoreStill && other.bytes == bytes && other.most == most;

  @override
  int get hashCode => Object.hash(bytes, most);
}

/// Low data mode: their photo loads once you tap it.
class CoreWaits extends StatefulWidget {
  final CoreMessage message;
  final double width;
  final double height;
  final Widget child;
  const CoreWaits({
    required this.message,
    required this.width,
    required this.height,
    required this.child,
    super.key,
  });

  @override
  State<CoreWaits> createState() => _CoreWaitsState();
}

class _CoreWaitsState extends State<CoreWaits> {
  @override
  Widget build(BuildContext context) {
    final m = widget.message;
    final id = m.id;
    if (m.mine || id == null || !VibeLowData.waits(id)) return widget.child;
    return VibeLoadButton(
      placeholder: CoreColours(
        m.media!,
        width: widget.width,
        height: widget.height,
      ),
      size: m.media!.size,
      onTap: () => setState(() => VibeLowData.load(id)),
    );
  }
}

/// Saving and sharing.
abstract class CoreMediaDo {
  static Future<void> _keep(String path, CoreMedia m) async {
    if ((m.mime ?? '').startsWith('video')) {
      VibeMediaSaver.saved(await PhotoManager.editor.saveVideo(
        File(path),
        title: m.name,
        relativePath: VibeMediaSaver.album,
      ));
    } else {
      VibeMediaSaver.saved(await PhotoManager.editor.saveImageWithPath(
        path,
        title: m.name,
        relativePath: VibeMediaSaver.album,
      ));
    }
  }

  static Widget _look(CoreAccount account, CoreMedia m) =>
      CoreMediaPicture(account: account, media: m, width: 44, height: 44);

  /// The photos of a stack, for Save all.
  static List<VibeSaveJob> jobs(CoreAccount account, List<CoreMessage> all) => [
    for (final e in all)
      if (e.media case final m?)
        (
          id: e.id ?? e.key,
          save: () async {
            final file = await account.mediaFile(m);
            try {
              await _keep(file.path, m);
            } finally {
              file.close();
            }
          },
          look: () => _look(account, m),
        ),
  ];

  /// A photo or video goes to the gallery, any other file where you choose.
  static Future<void> save(
    BuildContext context,
    CoreAccount account,
    CoreMedia m, {
    required bool gallery,
  }) async {
    if (gallery) {
      await VibeMediaSaver.one(
        (m.mime ?? '').startsWith('video') ? 'video' : 'photo',
        _look(account, m),
        () => VibeMediaSaver.inTurn(() async {
          final file = await account.mediaFile(m);
          try {
            await _keep(file.path, m);
          } finally {
            file.close();
          }
        }),
      );
      return;
    }
    final messenger = ScaffoldMessenger.of(context);
    void say(String t) => messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(t)));
    say('Saving…');
    String? where;
    final ok = await coreTry(context, () async {
      final file = await account.mediaFile(m);
      try {
        where = await FilePicker.saveFile(
          fileName: m.name,
          bytes: await File(file.path).readAsBytes(),
        );
      } finally {
        file.close();
      }
    });
    if (!ok) return;
    where == null ? messenger.hideCurrentSnackBar() : say('Saved');
  }

  static Future<void> share(
    BuildContext context,
    CoreAccount account,
    CoreMedia m,
  ) => coreTry(context, () async {
    final file = await account.mediaFile(m);
    try {
      await SharePlus.instance.share(
        ShareParams(files: [XFile(file.path, mimeType: m.mime)]),
      );
    } finally {
      // the other app may still be reading it
      Timer(const Duration(minutes: 2), file.close);
    }
  });
}

/// A file: its name and size; tap to save it.
class CoreFileCard extends StatelessWidget {
  final CoreAccount account;
  final CoreMedia media;
  final Color ink;
  const CoreFileCard({
    required this.account,
    required this.media,
    required this.ink,
    super.key,
  });

  @override
  Widget build(BuildContext context) => InkWell(
    borderRadius: BorderRadius.circular(12),
    onTap: () => CoreMediaDo.save(context, account, media, gallery: false),
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircleAvatar(
            radius: 21,
            backgroundColor: ink.withAlpha(32),
            child: Icon(KeeprIcons.file_download, color: ink),
          ),
          const SizedBox(width: 12),
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  media.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: ink, fontWeight: FontWeight.w600),
                ),
                Text(
                  [
                    coreSize(media.size),
                    if (media.name.contains('.'))
                      media.name.split('.').last.toUpperCase(),
                  ].where((s) => s.isNotEmpty).join(' · '),
                  style: TextStyle(
                    color: ink.withValues(alpha: .7),
                    fontSize: 11.5,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

/// The one voice message that plays. Starting another stops it.
class CoreVoice extends ChangeNotifier {
  CoreVoice._();
  static final it = CoreVoice._();

  AudioPlayer? _player;
  CoreFile? _file;
  String? _key;
  bool _loading = false;
  final _heard = <StreamSubscription<Object?>>[];

  Stream<bool>? get on => _player?.playingStream;

  /// The one that's loaded, playing or not.
  String? get key => _player == null ? null : _key;

  bool loading(String key) => _key == key && _loading;
  bool playing(String key) {
    final p = _player;
    return _key == key &&
        p != null &&
        p.playing &&
        p.processingState != ProcessingState.completed;
  }

  Duration at(String key) =>
      _key == key ? _player?.position ?? Duration.zero : Duration.zero;
  Duration? length(String key) => _key == key ? _player?.duration : null;
  double get speed => _player?.speed ?? 1;
  bool has(String key) => _key == key && _player != null;

  Future<void> tap(CoreAccount account, String key, CoreMedia m) async {
    VibeHaptics.selection();
    final p = _player;
    if (_key == key && p != null) {
      if (p.processingState == ProcessingState.completed) {
        await p.seek(Duration.zero);
        unawaited(p.play());
      } else {
        p.playing ? await p.pause() : unawaited(p.play());
      }
      return notifyListeners();
    }
    if (loading(key)) return;
    stop();
    _key = key;
    _loading = true;
    notifyListeners();
    CoreFile? file;
    final player = AudioPlayer();
    try {
      file = await account.mediaFile(m);
      await player.setFilePath(file.path);
    } catch (_) {
      file?.close();
      unawaited(player.dispose());
      if (_key == key) stop();
      rethrow;
    }
    // another one was started, or the chat closed, while this one loaded
    if (_key != key) {
      file.close();
      return unawaited(player.dispose());
    }
    _file = file;
    _player = player;
    _loading = false;
    _heard.addAll([
      player.positionStream.listen((_) => notifyListeners()),
      player.playerStateStream.listen((_) => notifyListeners()),
    ]);
    unawaited(player.play());
  }

  void seek(Duration to) => unawaited(_player?.seek(to));

  /// 1x, 1.25x, 1.5x, 2x, 0.5x and round again.
  void faster() {
    const steps = [1.0, 1.25, 1.5, 2.0, .5];
    final i = steps.indexOf(speed);
    unawaited(_player?.setSpeed(steps[(i + 1) % steps.length]));
    notifyListeners();
  }

  void stop() {
    for (final h in _heard) {
      h.cancel();
    }
    _heard.clear();
    unawaited(_player?.dispose());
    _file?.close();
    _player = null;
    _file = null;
    _key = null;
    _loading = false;
    notifyListeners();
  }
}

/// A voice message or song: play, its bars, the time, the speed.
class CoreVoiceCard extends StatelessWidget {
  final CoreAccount account;
  final CoreMessage message;
  final Color ink;
  const CoreVoiceCard({
    required this.account,
    required this.message,
    required this.ink,
    super.key,
  });

  static const _bars = 34;

  /// The bars, whatever length the sender's app gave.
  static List<double> bars(List<int> wave) => wave.isEmpty
      ? List.filled(_bars, .12)
      : [
          for (var i = 0; i < _bars; i++)
            (wave[(i * wave.length / _bars).floor()] / 1024).clamp(0.0, 1.0),
        ];

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final media = message.media!;
    // on your own bubble in the accent: white
    final white = message.mine && VibeClassic.bubbles(cs);
    final lit = white ? ink : cs.primary;
    final key = message.key;
    final voice = CoreVoice.it;
    final wave = bars(media.wave);
    Future<void> tap() =>
        coreTry(context, () => voice.tap(account, key, media));
    return ListenableBuilder(
      listenable: voice,
      builder: (context, _) {
        final playing = voice.playing(key);
        final length = voice.length(key) ?? media.length ?? Duration.zero;
        final at = voice.at(key);
        final share = length == Duration.zero
            ? 0.0
            : (at.inMilliseconds / length.inMilliseconds).clamp(0.0, 1.0);
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox.square(
                dimension: 42,
                child: voice.loading(key)
                    ? Padding(
                        padding: const EdgeInsets.all(8),
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: ink,
                        ),
                      )
                    : AnimatedContainer(
                        duration: const Duration(milliseconds: 260),
                        decoration: BoxDecoration(
                          color: lit,
                          shape: BoxShape.circle,
                          boxShadow: [
                            if (playing)
                              BoxShadow(
                                color: lit.withValues(alpha: .25),
                                spreadRadius: 5,
                              ),
                          ],
                        ),
                        child: IconButton(
                          tooltip: playing ? 'Pause' : 'Play',
                          padding: EdgeInsets.zero,
                          onPressed: tap,
                          icon: Icon(
                            playing
                                ? KeeprIcons.pause
                                : KeeprIcons.play_arrow,
                            color: white ? cs.primaryFixed : cs.onPrimary,
                          ),
                        ),
                      ),
              ),
              const SizedBox(width: 10),
              Flexible(
                child: LayoutBuilder(
                  builder: (context, box) {
                    final wide = math.min(box.maxWidth, 150.0);
                    void jump(double x) {
                      if (!voice.has(key)) return;
                      voice.seek(length * (x / wide).clamp(0.0, 1.0));
                    }

                    // dragging along the bars never closes the chat
                    return VibeNoBackSwipe(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTapUp: (d) => voice.has(key)
                            ? jump(d.localPosition.dx)
                            : unawaited(tap()),
                        onHorizontalDragUpdate: (d) =>
                            jump(d.localPosition.dx),
                        child: CustomPaint(
                          size: Size(wide, 34),
                          painter: _BarsPainter(
                            wave,
                            share,
                            lit,
                            ink.withAlpha(white ? 110 : 70),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(width: 10),
              Text(
                coreLength(voice.has(key) ? at : length),
                style: TextStyle(
                  color: ink,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              if (voice.has(key)) ...[
                const SizedBox(width: 8),
                Material(
                  color: ink.withAlpha(30),
                  shape: const StadiumBorder(),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: voice.faster,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 4,
                      ),
                      child: Text(
                        '${voice.speed == voice.speed.roundToDouble() ? voice.speed.toInt() : voice.speed}×',
                        style: TextStyle(
                          color: ink,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _BarsPainter extends CustomPainter {
  final List<double> wave;
  final double share;
  final Color done;
  final Color rest;
  const _BarsPainter(this.wave, this.share, this.done, this.rest);

  @override
  void paint(Canvas canvas, Size size) {
    final step = size.width / wave.length;
    final thick = math.min(3.0, step * .62);
    for (final (i, v) in wave.indexed) {
      final h = 4 + (size.height - 6) * v;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(step * (i + .5), size.height / 2),
            width: thick,
            height: h,
          ),
          Radius.circular(thick),
        ),
        Paint()..color = (i + .5) / wave.length <= share ? done : rest,
      );
    }
  }

  @override
  bool shouldRepaint(_BarsPainter old) =>
      old.share != share || old.done != done || old.rest != rest;
}
