// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter/material.dart';
import 'package:vibe/vibe/vibe_motion.dart';
import 'package:vibe/vibe/vibe_swipe.dart';

/// A thread over its chat. The chat's messages stay as they are underneath,
/// so nothing has to be built again when the thread closes, and the thread
/// is laid out before it starts to move. The thread rises from the bottom
/// and goes back down, while the chat steps back and fades.
class VibeThreadLayer extends StatefulWidget {
  final String? threadId;
  final bool closing;
  final Widget chat;
  final Widget Function(String threadId) thread;

  /// The thread has stopped moving: it may get more messages ready.
  final VoidCallback onSettled;
  const VibeThreadLayer({
    required this.threadId,
    required this.closing,
    required this.chat,
    required this.thread,
    required this.onSettled,
    super.key,
  });

  static const closeTime = vibeSinkTime;

  @override
  State<VibeThreadLayer> createState() => _VibeThreadLayerState();
}

class _VibeThreadLayerState extends State<VibeThreadLayer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: vibePageSpring.duration,
    reverseDuration: VibeThreadLayer.closeTime,
    value: widget.threadId == null ? 0 : 1,
  );

  // the chat's messages as they were when the thread opened: the same
  // widget, so writing in the thread doesn't redraw them too
  Widget? _chat;

  @override
  void didUpdateWidget(VibeThreadLayer old) {
    super.didUpdateWidget(old);
    if (widget.threadId == null) {
      _c.value = 0;
    } else if (old.threadId == null) {
      _c.value = 0;
      // one frame to lay the thread out, then it moves
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || widget.threadId == null) return;
        _c.forward().whenComplete(() {
          if (mounted && !widget.closing) widget.onSettled();
        });
      });
    } else if (widget.closing && !old.closing) {
      _c.reverse();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final id = widget.threadId;
    if (id == null || _chat == null) _chat = widget.chat;
    final open = id != null;
    return Stack(
      fit: StackFit.expand,
      children: [
        AnimatedBuilder(
          animation: _c,
          child: HeroMode(
            enabled: !open,
            child: TickerMode(
              enabled: !open,
              child: RepaintBoundary(child: _chat),
            ),
          ),
          builder: (context, child) {
            final t = vibeRiseT(_c);
            return IgnorePointer(
              ignoring: open,
              child: Transform.scale(
                scale: 1 - .05 * t,
                child: Opacity(
                  opacity: (1 - 2 * t).clamp(0.0, 1.0),
                  child: child,
                ),
              ),
            );
          },
        ),
        if (id != null)
          AnimatedBuilder(
            key: ValueKey(id),
            animation: _c,
            child: RepaintBoundary(child: widget.thread(id)),
            builder: (context, child) {
              return IgnorePointer(
                ignoring: widget.closing,
                child: FractionalTranslation(
                  translation: Offset(0, 1 - vibeRiseT(_c)),
                  child: child,
                ),
              );
            },
          ),
      ],
    );
  }
}
