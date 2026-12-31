// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:cross_file/cross_file.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:mime/mime.dart';
import 'package:video_player/video_player.dart';

import 'package:vibe/vibe/keepr_icons.dart';
import 'package:vibe/vibe/screens/chat/send_file_dialog.dart';
import 'package:vibe/vibe/vibe_haptics.dart';
import 'package:vibe/vibe/vibe_motion.dart';
import 'package:vibe/vibe/vibe_pending_files.dart';

/// A picked file, full screen, before it's sent: swipe through them, zoom a
/// photo, play a video, crop, take one out. It grows out of its small
/// picture in the text box and goes back into it.
class VibePendingPreview extends StatefulWidget {
  /// The chat's own list: what's taken out here is gone there too.
  final List<XFile> files;
  final XFile first;
  final ValueChanged<XFile> onRemove;
  final void Function(XFile old, XFile edited) onReplace;

  /// Quality, view once, hidden. Null where the chat has none of that.
  final ValueChanged<XFile>? onOptions;

  const VibePendingPreview({
    required this.files,
    required this.first,
    required this.onRemove,
    required this.onReplace,
    this.onOptions,
    super.key,
  });

  /// [from] is where the small picture is on the screen.
  static Future<void> open(
    BuildContext context, {
    required List<XFile> files,
    required XFile first,
    required Rect? from,
    required ValueChanged<XFile> onRemove,
    required void Function(XFile old, XFile edited) onReplace,
    ValueChanged<XFile>? onOptions,
  }) => Navigator.of(context, rootNavigator: true).push(
    PageRouteBuilder<void>(
      opaque: false,
      transitionDuration: vibePageSpring.duration,
      reverseTransitionDuration: const Duration(milliseconds: 260),
      pageBuilder: (_, _, _) => VibePendingPreview(
        files: files,
        first: first,
        onRemove: onRemove,
        onReplace: onReplace,
        onOptions: onOptions,
      ),
      transitionsBuilder: (context, a, _, child) => AnimatedBuilder(
        animation: a,
        child: child,
        builder: (context, child) {
          final t = a.status == AnimationStatus.reverse
              ? Curves.easeInOutCubic.transform(a.value)
              : vibePageSpring.transform(a.value).clamp(0.0, 1.0);
          final size = MediaQuery.sizeOf(context);
          final start = from == null || size.isEmpty
              ? .9
              : (from.width / size.width).clamp(.05, 1.0);
          final away = from == null
              ? Offset.zero
              : from.center - size.center(Offset.zero);
          return Transform.translate(
            offset: away * (1 - t),
            child: Transform.scale(
              scale: start + (1 - start) * t,
              child: Opacity(opacity: (t * 2.5).clamp(0.0, 1.0), child: child),
            ),
          );
        },
      ),
    ),
  );

  @override
  State<VibePendingPreview> createState() => _VibePendingPreviewState();
}

String? _mime(XFile f) => f.mimeType ?? lookupMimeType(f.path);
bool _isPhoto(XFile f) => (_mime(f) ?? '').startsWith('image');
bool _isVideo(XFile f) => (_mime(f) ?? '').startsWith('video');

class _VibePendingPreviewState extends State<VibePendingPreview> {
  late final List<XFile> _files = List.of(widget.files);
  late int _page = _files.indexOf(widget.first).clamp(0, _files.length - 1);
  late final _pager = PageController(initialPage: _page);
  bool _bars = true;
  bool _zoomed = false;
  double _pull = 0; // pulled down this far to close

  XFile get _now => _files[_page];

  @override
  void dispose() {
    _pager.dispose();
    super.dispose();
  }

  void _close() => Navigator.of(context).pop();

  void _remove() {
    VibeHaptics.light();
    final f = _now;
    widget.onRemove(f);
    if (_files.length == 1) return _close();
    setState(() {
      _files.removeAt(_page);
      if (_page >= _files.length) _page = _files.length - 1;
      _zoomed = false;
    });
    if (_pager.hasClients) _pager.jumpToPage(_page);
  }

  Future<void> _crop() async {
    final f = _now;
    final edited = await SendFileDialog.edit(context, f);
    if (edited == null || !mounted) return;
    final i = _files.indexOf(f);
    if (i < 0) return;
    widget.onReplace(f, edited);
    setState(() => _files[i] = edited);
  }

  void _options() {
    final f = _now;
    _close();
    widget.onOptions?.call(f);
  }

  Widget _tool(IconData icon, String tip, VoidCallback onTap) => IconButton(
    tooltip: tip,
    onPressed: onTap,
    style: IconButton.styleFrom(
      backgroundColor: const Color(0x66000000),
      foregroundColor: Colors.white,
      fixedSize: const Size(46, 46),
    ),
    icon: Icon(icon, size: 22),
  );

  @override
  Widget build(BuildContext context) {
    final pad = MediaQuery.paddingOf(context);
    final fade = (1 - _pull / 500).clamp(0.0, 1.0);
    return Material(
      color: Colors.black.withValues(alpha: fade),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Transform.translate(
            offset: Offset(0, _pull),
            child: GestureDetector(
              onTap: () => setState(() => _bars = !_bars),
              // a zoomed photo is moved around instead
              onVerticalDragUpdate: _zoomed
                  ? null
                  : (d) => setState(
                      () => _pull = (_pull + d.delta.dy).clamp(0, 2000),
                    ),
              onVerticalDragEnd: _zoomed
                  ? null
                  : (d) {
                      if (_pull > 120 || (d.primaryVelocity ?? 0) > 700) {
                        _close();
                      } else {
                        setState(() => _pull = 0);
                      }
                    },
              child: PageView.builder(
                controller: _pager,
                physics: _zoomed ? const NeverScrollableScrollPhysics() : null,
                itemCount: _files.length,
                onPageChanged: (i) => setState(() {
                  _page = i;
                  _zoomed = false;
                }),
                itemBuilder: (_, i) {
                  final f = _files[i];
                  return _isPhoto(f)
                      ? _Photo(
                          key: ObjectKey(f),
                          file: f,
                          onZoom: (z) {
                            if (z != _zoomed) setState(() => _zoomed = z);
                          },
                        )
                      : _isVideo(f) && !kIsWeb && f.path.isNotEmpty
                      ? _Video(key: ObjectKey(f), file: f, on: i == _page)
                      : _File(key: ObjectKey(f), file: f);
                },
              ),
            ),
          ),
          Positioned(
            top: pad.top + 8,
            left: 14,
            right: 14,
            child: _Bar(
              shown: _bars && _pull == 0,
              child: Row(
                children: [
                  _tool(KeeprIcons.close, 'Close', _close),
                  if (_files.length > 1)
                    Padding(
                      padding: const EdgeInsets.only(left: 12),
                      child: Text(
                        '${_page + 1} of ${_files.length}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 15.5,
                          fontWeight: FontWeight.w600,
                          shadows: [Shadow(blurRadius: 6)],
                        ),
                      ),
                    ),
                  const Spacer(),
                  if (_isPhoto(_now)) ...[
                    _tool(KeeprIcons.crop_rotate, 'Crop or draw', _crop),
                    const SizedBox(width: 8),
                  ],
                  if (widget.onOptions != null) ...[
                    _tool(
                      KeeprIcons.tune,
                      'Quality, view once, hidden',
                      _options,
                    ),
                    const SizedBox(width: 8),
                  ],
                  _tool(KeeprIcons.delete, 'Remove', _remove),
                ],
              ),
            ),
          ),
          if (_files.length > 1)
            Positioned(
              left: 0,
              right: 0,
              bottom: pad.bottom + 16,
              height: 60,
              child: _Bar(
                shown: _bars && _pull == 0,
                child: _Thumbs(
                  files: _files,
                  page: _page,
                  onTap: (i) => _pager.animateToPage(
                    i,
                    duration: const Duration(milliseconds: 320),
                    curve: Curves.easeOutCubic,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Buttons over the picture; a tap on the picture hides them.
class _Bar extends StatelessWidget {
  final bool shown;
  final Widget child;
  const _Bar({required this.shown, required this.child});

  @override
  Widget build(BuildContext context) => IgnorePointer(
    ignoring: !shown,
    child: AnimatedOpacity(
      opacity: shown ? 1 : 0,
      duration: const Duration(milliseconds: 180),
      child: child,
    ),
  );
}

class _Thumbs extends StatelessWidget {
  final List<XFile> files;
  final int page;
  final ValueChanged<int> onTap;
  const _Thumbs({required this.files, required this.page, required this.onTap});

  @override
  Widget build(BuildContext context) => Center(
    child: ListView.separated(
      shrinkWrap: true,
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      itemCount: files.length,
      separatorBuilder: (_, _) => const SizedBox(width: 6),
      itemBuilder: (_, i) => Center(
        child: GestureDetector(
          onTap: () => onTap(i),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOutCubic,
            width: i == page ? 58 : 46,
            height: i == page ? 58 : 46,
            clipBehavior: Clip.antiAlias,
            foregroundDecoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: i == page ? Colors.white : Colors.transparent,
                width: 2,
              ),
            ),
            decoration: BoxDecoration(
              color: const Color(0xFF2A2C34),
              borderRadius: BorderRadius.circular(12),
            ),
            child: _small(files[i]),
          ),
        ),
      ),
    ),
  );

  static Widget _small(XFile f) {
    final kept = VibePendingFiles.previews[f.path];
    if (kept != null) {
      return Image.memory(kept, fit: BoxFit.cover, gaplessPlayback: true);
    }
    return _isPhoto(f)
        ? _picture(f, fit: BoxFit.cover, width: 180)
        : Icon(
            _isVideo(f)
                ? KeeprIcons.movie
                : KeeprIcons.insert_drive_file,
            color: Colors.white70,
            size: 22,
          );
  }
}

const _broken = Center(
  child: Icon(KeeprIcons.broken_image, color: Colors.white54, size: 48),
);

/// The picture itself, no larger in memory than it's shown.
Widget _picture(XFile f, {required BoxFit fit, required int width}) {
  if (!kIsWeb && f.path.isNotEmpty && File(f.path).existsSync()) {
    return Image(
      image: ResizeImage(
        FileImage(File(f.path)),
        width: width,
        policy: ResizeImagePolicy.fit,
      ),
      fit: fit,
      gaplessPlayback: true,
      errorBuilder: (_, _, _) => _broken,
    );
  }
  return _Bytes(file: f, fit: fit, width: width);
}

/// One that's only in memory (cropped, pasted).
class _Bytes extends StatefulWidget {
  final XFile file;
  final BoxFit fit;
  final int width;
  const _Bytes({required this.file, required this.fit, required this.width});

  @override
  State<_Bytes> createState() => _BytesState();
}

class _BytesState extends State<_Bytes> {
  late final Future<Uint8List> _read = widget.file.readAsBytes();

  @override
  Widget build(BuildContext context) => FutureBuilder<Uint8List>(
    future: _read,
    builder: (_, snap) => snap.hasError
        ? _broken
        : snap.data == null
        ? const SizedBox.shrink()
        : Image(
            image: ResizeImage(
              MemoryImage(snap.data!),
              width: widget.width,
              policy: ResizeImagePolicy.fit,
            ),
            fit: widget.fit,
            gaplessPlayback: true,
            errorBuilder: (_, _, _) => _broken,
          ),
  );
}

/// Pinch, or tap twice, to look closer.
class _Photo extends StatefulWidget {
  final XFile file;
  final ValueChanged<bool> onZoom;
  const _Photo({required this.file, required this.onZoom, super.key});

  @override
  State<_Photo> createState() => _PhotoState();
}

class _PhotoState extends State<_Photo> with SingleTickerProviderStateMixin {
  final _view = TransformationController();
  late final _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 260),
  )..addListener(_step);
  Animation<Matrix4>? _way;
  Offset _at = Offset.zero;

  void _step() {
    final w = _way;
    if (w != null) _view.value = w.value;
  }

  @override
  void initState() {
    super.initState();
    _view.addListener(_zoomed);
  }

  void _zoomed() => widget.onZoom(_view.value.getMaxScaleOnAxis() > 1.02);

  void _twice() {
    final from = _view.value.clone();
    final Matrix4 to;
    if (from.getMaxScaleOnAxis() > 1.02) {
      to = Matrix4.identity();
    } else {
      // closer, with the spot under the finger staying where it is
      to = Matrix4.identity()
        ..translateByDouble(-_at.dx * 1.5, -_at.dy * 1.5, 0, 1)
        ..scaleByDouble(2.5, 2.5, 1, 1);
    }
    _way = Matrix4Tween(
      begin: from,
      end: to,
    ).animate(CurvedAnimation(parent: _c, curve: Curves.easeInOutCubic));
    _c.forward(from: 0);
  }

  @override
  void dispose() {
    _view.removeListener(_zoomed);
    _c.dispose();
    _view.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final width =
        MediaQuery.sizeOf(context).longestSide *
        MediaQuery.devicePixelRatioOf(context);
    return GestureDetector(
      onDoubleTapDown: (d) => _at = d.localPosition,
      onDoubleTap: _twice,
      child: InteractiveViewer(
        transformationController: _view,
        maxScale: 6,
        child: SizedBox.expand(
          child: _picture(
            widget.file,
            fit: BoxFit.contain,
            width: (width * 1.5).round(),
          ),
        ),
      ),
    );
  }
}

class _Video extends StatefulWidget {
  final XFile file;

  /// It's the one on screen; others wait silently.
  final bool on;
  const _Video({required this.file, required this.on, super.key});

  @override
  State<_Video> createState() => _VideoState();
}

class _VideoState extends State<_Video> {
  late final _v = VideoPlayerController.file(File(widget.file.path));
  bool _ready = false, _failed = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    try {
      await _v.initialize();
      if (!mounted) return;
      setState(() => _ready = true);
      if (widget.on) await _v.play();
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  void didUpdateWidget(_Video old) {
    super.didUpdateWidget(old);
    if (old.on && !widget.on) unawaited(_v.pause());
  }

  @override
  void dispose() {
    unawaited(_v.dispose());
    super.dispose();
  }

  Future<void> _toggle() async {
    VibeHaptics.selection();
    if (_v.value.isPlaying) return _v.pause();
    if (_v.value.position >= _v.value.duration) await _v.seekTo(Duration.zero);
    await _v.play();
  }

  @override
  Widget build(BuildContext context) {
    if (_failed) return _File(file: widget.file);
    final kept = VibePendingFiles.previews[widget.file.path];
    if (!_ready) {
      return Stack(
        fit: StackFit.expand,
        children: [
          if (kept != null) Image.memory(kept, fit: BoxFit.contain),
          const Center(child: CircularProgressIndicator(color: Colors.white)),
        ],
      );
    }
    return Stack(
      alignment: Alignment.center,
      children: [
        AspectRatio(aspectRatio: _v.value.aspectRatio, child: VideoPlayer(_v)),
        ValueListenableBuilder(
          valueListenable: _v,
          builder: (_, v, _) => IconButton(
            tooltip: v.isPlaying ? 'Pause' : 'Play',
            onPressed: _toggle,
            style: IconButton.styleFrom(
              backgroundColor: Color(v.isPlaying ? 0x33000000 : 0x88000000),
              foregroundColor: Colors.white.withValues(
                alpha: v.isPlaying ? .6 : 1,
              ),
              fixedSize: const Size(68, 68),
            ),
            icon: Icon(
              v.isPlaying ? KeeprIcons.pause : KeeprIcons.play_arrow,
              size: 38,
            ),
          ),
        ),
        Positioned(
          left: 20,
          right: 20,
          bottom: MediaQuery.paddingOf(context).bottom + 92,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: VideoProgressIndicator(
              _v,
              allowScrubbing: true,
              padding: EdgeInsets.zero,
              colors: const VideoProgressColors(
                playedColor: Colors.white,
                bufferedColor: Colors.white30,
                backgroundColor: Colors.white24,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Anything that can't be shown: its name and size.
class _File extends StatelessWidget {
  final XFile file;
  const _File({required this.file, super.key});

  static String _size(int b) => b < 1024 * 1024
      ? '${(b / 1024).ceil()} KB'
      : '${(b / (1024 * 1024)).toStringAsFixed(1)} MB';

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            _isVideo(file)
                ? KeeprIcons.movie
                : KeeprIcons.insert_drive_file,
            color: Colors.white70,
            size: 72,
          ),
          const SizedBox(height: 18),
          Text(
            file.name,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white, fontSize: 17),
          ),
          const SizedBox(height: 6),
          FutureBuilder<int>(
            future: file.length(),
            builder: (_, snap) => Text(
              snap.hasData ? _size(snap.data!) : '',
              style: const TextStyle(color: Colors.white60, fontSize: 14),
            ),
          ),
        ],
      ),
    ),
  );
}
