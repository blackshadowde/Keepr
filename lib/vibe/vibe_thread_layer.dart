// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter/material.dart';

/// A thread over its chat. The chat's messages stay as they are underneath,
/// so nothing has to be built again when the thread closes, and the thread
/// is laid out before it starts to move. The two pass each other a little:
/// the chat steps left and fades, the thread comes in from the right.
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

  static const closeTime = Duration(milliseconds: 240);

  @override
  State<VibeThreadLayer> createState() => _VibeThreadLayerState();
}

class _VibeThreadLayerState extends State<VibeThreadLayer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 340),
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
            final t = Curves.easeInOutCubic.transform(_c.value);
            return IgnorePointer(
              ignoring: open,
              child: Transform.translate(
                offset: Offset(-56 * t, 0),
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
              final t = Curves.easeOutCubic.transform(_c.value);
              return IgnorePointer(
                ignoring: widget.closing,
                child: Transform.translate(
                  offset: Offset(72 * (1 - t), 0),
                  child: Opacity(
                    opacity: ((_c.value - .15) / .6).clamp(0.0, 1.0),
                    child: child,
                  ),
                ),
              );
            },
          ),
      ],
    );
  }
}
