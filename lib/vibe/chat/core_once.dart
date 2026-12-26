// SPDX-License-Identifier: AGPL-3.0-or-later

// Messages that open one time only, on the new engine.
import 'dart:async';
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import 'package:vibe/core/core_account.dart';
import 'package:vibe/core/core_messages.dart';
import 'package:vibe/core/core_words.dart';
import 'package:vibe/vibe/chat/core_media.dart';
import 'package:vibe/vibe/chat/core_rich_text.dart';
import 'package:vibe/vibe/chat/core_viewer.dart';
import 'package:vibe/vibe/home/core_parts.dart';
import 'package:vibe/vibe/vibe_haptics.dart';
import 'package:vibe/vibe/vibe_hidden_media.dart' show VibeHiddenLabel;
import 'package:vibe/vibe/vibe_view_once.dart' show VibeDust, VibeViewOnce;

/// A small pill. Yours says it was sent; theirs opens full screen, then
/// turns to dust.
class CoreOnceTile extends StatefulWidget {
  final CoreAccount account;
  final CoreMessage message;
  final Color color;
  final Color ink;

  /// It was opened: tells the sender's app.
  final Future<void> Function(CoreMessage m) onViewed;
  const CoreOnceTile({
    required this.account,
    required this.message,
    required this.color,
    required this.ink,
    required this.onViewed,
    super.key,
  });

  @override
  State<CoreOnceTile> createState() => _CoreOnceTileState();
}

class _CoreOnceTileState extends State<CoreOnceTile> {
  final _key = GlobalKey();
  bool _gone = false;

  Future<void> _open() async {
    VibeHaptics.medium();
    final m = widget.message;
    final viewed = widget.onViewed;
    // it counts as opened from the first look, even if Keepr is closed now
    unawaited(VibeViewOnce.remember(m.id!));
    await Navigator.of(context, rootNavigator: true).push(
      PageRouteBuilder<void>(
        opaque: false,
        barrierColor: Colors.black,
        transitionDuration: const Duration(milliseconds: 220),
        pageBuilder: (_, a, _) => FadeTransition(
          opacity: a,
          child: _Once(account: widget.account, message: m.secret!),
        ),
      ),
    );
    CoreVoice.it.stop();
    unawaited(viewed(m).then((_) {}, onError: (_) {}));
    if (!mounted) return;
    VibeHaptics.light();
    await VibeDust.vanish(context, _key);
    if (mounted) setState(() => _gone = true);
  }

  @override
  Widget build(BuildContext context) {
    if (_gone) return const SizedBox.shrink();
    final m = widget.message;
    final what = switch (m.secret!.words.kind) {
      CoreKind.text => 'Message',
      CoreKind.file => 'File',
      _ => coreShow(m.secret!.words).text,
    };
    return RepaintBoundary(
      key: _key,
      child: Material(
        color: widget.color,
        borderRadius: BorderRadius.circular(20),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: m.mine || m.id == null ? null : _open,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 16, 10),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 10,
              children: [
                Container(
                  width: 26,
                  height: 26,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: widget.ink, width: 1.6),
                  ),
                  child: Text(
                    '1',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: widget.ink,
                    ),
                  ),
                ),
                Flexible(
                  child: Text(
                    m.mine ? '$what · view once' : '$what · tap to view once',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: widget.ink,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The message full screen. No saving, sharing or copying here.
class _Once extends StatelessWidget {
  final CoreAccount account;
  final CoreMessage message;
  const _Once({required this.account, required this.message});

  @override
  Widget build(BuildContext context) {
    final media = message.media;
    final body = switch (message.words.kind) {
      CoreKind.photo || CoreKind.sticker when media != null =>
        InteractiveViewer(
          maxScale: 5,
          child: SizedBox.expand(
            child: CoreMediaPicture(
              account: account,
              media: media,
              fit: BoxFit.contain,
              full: true,
            ),
          ),
        ),
      CoreKind.video when media != null => CoreVideo(
        account: account,
        media: media,
        on: true,
      ),
      CoreKind.voice || CoreKind.audio when media != null => CoreVoiceCard(
        account: account,
        message: message,
        ink: Colors.white,
      ),
      CoreKind.file when media != null => CoreFileCard(
        account: account,
        media: media,
        ink: Colors.white,
      ),
      _ => SingleChildScrollView(
        child: DefaultTextStyle.merge(
          style: const TextStyle(height: 1.4),
          child: CoreRichText(
            account: account,
            text: message.words.text,
            formatted: message.html,
            size: 22,
            color: Colors.white,
            link: Colors.white,
          ),
        ),
      ),
    };
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Stack(
          children: [
            Center(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 64, 24, 40),
                child: body,
              ),
            ),
            Positioned(
              left: 8,
              top: 8,
              child: IconButton(
                tooltip: 'Close',
                icon: const Icon(Icons.close_rounded, color: Colors.white),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ),
            const Positioned(
              right: 20,
              top: 20,
              child: Text(
                'View once',
                style: TextStyle(color: Colors.white70, fontSize: 13),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A photo or video sent as hidden: blurred until it's tapped.
class CoreHidden extends StatefulWidget {
  final bool on;

  /// Stays open while Keepr runs, also after scrolling away.
  final String id;
  final double corner;
  final Widget child;
  const CoreHidden({
    required this.on,
    required this.id,
    required this.child,
    this.corner = 14,
    super.key,
  });

  static final _open = <String>{};
  static bool covered(CoreMessage m) => m.hidden && !_open.contains(m.id);

  @override
  State<CoreHidden> createState() => _CoreHiddenState();
}

class _CoreHiddenState extends State<CoreHidden> {
  @override
  Widget build(BuildContext context) {
    if (!widget.on || CoreHidden._open.contains(widget.id)) {
      return widget.child;
    }
    return Semantics(
      button: true,
      label: 'Hidden, tap to see',
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          VibeHaptics.light();
          setState(() => CoreHidden._open.add(widget.id));
        },
        child: Stack(
          alignment: Alignment.center,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(widget.corner),
              child: ImageFiltered(
                imageFilter: ImageFilter.blur(
                  sigmaX: 28,
                  sigmaY: 28,
                  tileMode: TileMode.clamp,
                ),
                child: AbsorbPointer(child: widget.child),
              ),
            ),
            const VibeHiddenLabel(),
          ],
        ),
      ),
    );
  }
}
