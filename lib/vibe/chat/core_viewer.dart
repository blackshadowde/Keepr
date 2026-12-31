// SPDX-License-Identifier: AGPL-3.0-or-later

// The chat's photos and videos, full screen, on the new engine.
import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import 'package:vibe/vibe/keepr_icons.dart';
import 'package:vibe/core/core_account.dart';
import 'package:vibe/core/core_messages.dart';
import 'package:vibe/core/core_room.dart';
import 'package:vibe/core/core_words.dart';
import 'package:vibe/utils/date_time_extension.dart';
import 'package:vibe/vibe/chat/core_media.dart';
import 'package:vibe/vibe/vibe_handle.dart';
import 'package:vibe/vibe/vibe_haptics.dart';

class CoreViewer extends StatefulWidget {
  final CoreAccount account;

  /// Oldest first.
  final List<CoreMessage> all;
  final int first;

  /// Holding one shows it in the chat.
  final ValueChanged<CoreMessage>? onShow;
  const CoreViewer({
    required this.account,
    required this.all,
    required this.first,
    this.onShow,
    super.key,
  });

  static Future<void> open(
    BuildContext context,
    CoreAccount account,
    List<CoreMessage> all,
    CoreMessage first, {
    ValueChanged<CoreMessage>? onShow,
  }) {
    // a voice message stops: the video may have its own sound
    CoreVoice.it.stop();
    final i = all.indexWhere((m) => m.key == first.key);
    return Navigator.of(context, rootNavigator: true).push(
      PageRouteBuilder<void>(
        opaque: false,
        transitionDuration: const Duration(milliseconds: 300),
        reverseTransitionDuration: const Duration(milliseconds: 220),
        pageBuilder: (_, _, _) => CoreViewer(
          account: account,
          all: i < 0 ? [first] : all,
          first: i < 0 ? 0 : i,
          onShow: onShow,
        ),
        transitionsBuilder: (_, a, _, child) =>
            FadeTransition(opacity: a, child: child),
      ),
    );
  }

  @override
  State<CoreViewer> createState() => _CoreViewerState();
}

class _CoreViewerState extends State<CoreViewer> {
  static const _thumb = 56.0;
  late int _i = widget.first;
  late final _pages = PageController(
    initialPage: widget.first,
    viewportFraction: .88,
  );
  final _strip = ScrollController();
  double _pull = 0;
  bool _zoomed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _middle(jump: true));
  }

  @override
  void dispose() {
    _pages.dispose();
    _strip.dispose();
    super.dispose();
  }

  /// The small picture of the one on screen moves to the middle.
  void _middle({bool jump = false}) {
    if (!mounted || !_strip.hasClients) return;
    final to =
        (_i * (_thumb + 8) -
                MediaQuery.sizeOf(context).width / 2 +
                _thumb / 2 +
                12)
            .clamp(0.0, _strip.position.maxScrollExtent);
    jump
        ? _strip.jumpTo(to)
        : _strip.animateTo(
            to,
            duration: const Duration(milliseconds: 250),
            curve: Curves.easeOutCubic,
          );
  }

  @override
  Widget build(BuildContext context) {
    final m = widget.all[_i];
    final media = m.media!;
    final fade = (1 - _pull / 300).clamp(0.0, 1.0);
    return Stack(
      fit: StackFit.expand,
      children: [
        // the photo itself, blurred and dimmed, behind everything
        Opacity(
          opacity: fade,
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 350),
            child: RepaintBoundary(
              key: ValueKey(m.key),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  ImageFiltered(
                    imageFilter: ui.ImageFilter.blur(
                      sigmaX: 40,
                      sigmaY: 40,
                      tileMode: ui.TileMode.clamp,
                    ),
                    child: CoreMediaPicture(
                      account: widget.account,
                      media: media,
                    ),
                  ),
                  ColoredBox(color: Colors.black.withValues(alpha: .55)),
                ],
              ),
            ),
          ),
        ),
        Material(
          type: MaterialType.transparency,
          child: SafeArea(
            child: Column(
              children: [
                Opacity(opacity: fade, child: _bar(m, media)),
                Expanded(child: _slides()),
                if (m.caption.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 0, 24, 6),
                    child: Text(
                      m.caption,
                      maxLines: 4,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.white, fontSize: 15),
                    ),
                  ),
                if (widget.all.length > 1)
                  Opacity(opacity: fade, child: _small()),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _bar(CoreMessage m, CoreMedia media) => Row(
    children: [
      IconButton(
        tooltip: 'Close',
        icon: const Icon(KeeprIcons.close, color: Colors.white),
        onPressed: () => Navigator.of(context).pop(),
      ),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              m.name ?? formatDisplayHandle(m.sender),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w700,
                fontSize: 16,
              ),
            ),
            Text(
              m.time.localizedTime(context),
              style: const TextStyle(color: Colors.white70, fontSize: 12.5),
            ),
          ],
        ),
      ),
      IconButton(
        tooltip: 'Save to gallery',
        icon: const Icon(KeeprIcons.download, color: Colors.white),
        onPressed: () =>
            CoreMediaDo.save(context, widget.account, media, gallery: true),
      ),
      IconButton(
        tooltip: 'Share',
        icon: const Icon(KeeprIcons.share, color: Colors.white),
        onPressed: () => CoreMediaDo.share(context, widget.account, media),
      ),
    ],
  );

  Widget _slides() => GestureDetector(
    onVerticalDragUpdate: _zoomed
        ? null
        : (d) => setState(() => _pull = (_pull + d.delta.dy).clamp(0, 400)),
    onVerticalDragEnd: _zoomed
        ? null
        : (d) {
            if (_pull > 120 || (d.primaryVelocity ?? 0) > 900) {
              Navigator.of(context).pop();
            } else {
              setState(() => _pull = 0);
            }
          },
    child: Transform.translate(
      offset: Offset(0, _pull),
      child: PageView.builder(
        controller: _pages,
        physics: _zoomed ? const NeverScrollableScrollPhysics() : null,
        itemCount: widget.all.length,
        onPageChanged: (i) {
          VibeHaptics.selection();
          setState(() {
            _i = i;
            _zoomed = false;
          });
          _middle();
        },
        itemBuilder: (context, i) {
          final m = widget.all[i];
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 12),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: GestureDetector(
                onLongPress: widget.onShow == null
                    ? null
                    : () {
                        VibeHaptics.medium();
                        Navigator.of(context).pop();
                        widget.onShow!(m);
                      },
                child: m.words.kind == CoreKind.video
                    ? CoreVideo(
                        key: ValueKey(m.key),
                        account: widget.account,
                        media: m.media!,
                        on: i == _i,
                      )
                    : _Zoom(
                        key: ValueKey(m.key),
                        onZoom: (z) {
                          if (z != _zoomed) setState(() => _zoomed = z);
                        },
                        child: CoreMediaPicture(
                          account: widget.account,
                          media: m.media!,
                          fit: BoxFit.contain,
                          full: true,
                        ),
                      ),
              ),
            ),
          );
        },
      ),
    ),
  );

  Widget _small() => SizedBox(
    height: _thumb + 20,
    child: ListView.separated(
      controller: _strip,
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      itemCount: widget.all.length,
      separatorBuilder: (_, _) => const SizedBox(width: 8),
      itemBuilder: (context, i) {
        final m = widget.all[i];
        final on = i == _i;
        return GestureDetector(
          onTap: () => _pages.animateToPage(
            i,
            duration: const Duration(milliseconds: 320),
            curve: Curves.easeOutCubic,
          ),
          child: AnimatedOpacity(
            duration: const Duration(milliseconds: 200),
            opacity: on ? 1 : .6,
            child: Container(
              width: _thumb,
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
              ),
              foregroundDecoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: on ? Colors.white : Colors.transparent,
                  width: 2,
                ),
              ),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  CoreMediaPicture(
                    account: widget.account,
                    media: m.media!,
                    width: _thumb,
                    height: _thumb,
                  ),
                  if (m.words.kind == CoreKind.video)
                    const Center(
                      child: Icon(
                        KeeprIcons.play_circle_fill,
                        color: Colors.white,
                        size: 22,
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    ),
  );
}

/// Pinch, or tap twice, to look closer.
class _Zoom extends StatefulWidget {
  final Widget child;
  final ValueChanged<bool> onZoom;
  const _Zoom({required this.child, required this.onZoom, super.key});

  @override
  State<_Zoom> createState() => _ZoomState();
}

class _ZoomState extends State<_Zoom> with SingleTickerProviderStateMixin {
  final _view = TransformationController();
  late final _c =
      AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 260),
      )..addListener(() {
        final w = _way;
        if (w != null) _view.value = w.value;
      });
  Animation<Matrix4>? _way;
  Offset _at = Offset.zero;

  bool get _in => _view.value.getMaxScaleOnAxis() > 1.02;

  @override
  void initState() {
    super.initState();
    _view.addListener(() => widget.onZoom(_in));
  }

  @override
  void dispose() {
    _c.dispose();
    _view.dispose();
    super.dispose();
  }

  void _twice() {
    final to = Matrix4.identity();
    if (!_in) {
      // the spot under the finger stays where it is
      to
        ..translateByDouble(-_at.dx * 1.5, -_at.dy * 1.5, 0, 1)
        ..scaleByDouble(2.5, 2.5, 1, 1);
    }
    _way = Matrix4Tween(
      begin: _view.value.clone(),
      end: to,
    ).animate(CurvedAnimation(parent: _c, curve: Curves.easeInOutCubic));
    _c.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
    onDoubleTapDown: (d) => _at = d.localPosition,
    onDoubleTap: _twice,
    child: InteractiveViewer(
      transformationController: _view,
      maxScale: 6,
      child: SizedBox.expand(child: widget.child),
    ),
  );
}

class CoreVideo extends StatefulWidget {
  final CoreAccount account;
  final CoreMedia media;

  /// It's the one on screen.
  final bool on;
  const CoreVideo({
    required this.account,
    required this.media,
    required this.on,
    super.key,
  });

  @override
  State<CoreVideo> createState() => _VideoState();
}

class _VideoState extends State<CoreVideo> {
  CoreFile? _file;
  VideoPlayerController? _v;
  bool _failed = false;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    if (widget.on) unawaited(_load());
  }

  @override
  void didUpdateWidget(CoreVideo old) {
    super.didUpdateWidget(old);
    // only the one you're looking at is loaded and plays
    if (widget.on && !_started) unawaited(_load());
    if (old.on && !widget.on) unawaited(_v?.pause());
  }

  Future<void> _load() async {
    _started = true;
    try {
      final file = await widget.account.mediaFile(widget.media);
      if (!mounted) return file.close();
      _file = file;
      final v = _v = VideoPlayerController.file(File(file.path));
      await v.initialize();
      if (!mounted) return;
      setState(() {});
      if (widget.on) await v.play();
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  void dispose() {
    final file = _file;
    final v = _v;
    // the player lets go of the file first
    v == null
        ? file?.close()
        : unawaited(v.dispose().whenComplete(() => file?.close()));
    super.dispose();
  }

  Future<void> _tap(VideoPlayerController v) async {
    VibeHaptics.selection();
    if (v.value.isPlaying) return v.pause();
    if (v.value.position >= v.value.duration) await v.seekTo(Duration.zero);
    await v.play();
  }

  @override
  Widget build(BuildContext context) {
    final v = _v;
    if (v == null || !v.value.isInitialized) {
      return Stack(
        fit: StackFit.expand,
        children: [
          CoreMediaPicture(
            account: widget.account,
            media: widget.media,
            fit: BoxFit.contain,
          ),
          Center(
            child: _failed
                ? const Text(
                    "This video can't be played here.",
                    style: TextStyle(color: Colors.white),
                  )
                : const CircularProgressIndicator(color: Colors.white),
          ),
        ],
      );
    }
    return Stack(
      alignment: Alignment.center,
      children: [
        AspectRatio(aspectRatio: v.value.aspectRatio, child: VideoPlayer(v)),
        ValueListenableBuilder(
          valueListenable: v,
          builder: (_, value, _) => IconButton(
            tooltip: value.isPlaying ? 'Pause' : 'Play',
            onPressed: () => _tap(v),
            style: IconButton.styleFrom(
              backgroundColor: Color(value.isPlaying ? 0x22000000 : 0x88000000),
              foregroundColor: Colors.white.withValues(
                alpha: value.isPlaying ? .5 : 1,
              ),
              fixedSize: const Size(68, 68),
            ),
            icon: Icon(
              value.isPlaying ? KeeprIcons.pause : KeeprIcons.play_arrow,
              size: 38,
            ),
          ),
        ),
        Positioned(
          left: 16,
          right: 16,
          bottom: 12,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: VideoProgressIndicator(
              v,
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
