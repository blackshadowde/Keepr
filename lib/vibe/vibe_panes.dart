// SPDX-License-Identifier: AGPL-3.0-or-later

// Tablets: the chats (or the settings) on the left, what's open on the right
// in a pane of its own, and a chat's details beside the chat.
import 'dart:math' as math;

import 'package:vibe/vibe/keepr_icons.dart';
import 'package:vibe/vibe/vibe_light.dart';
import 'package:flutter/material.dart';

import 'package:vibe/vibe/buddy/vibe_buddy.dart';

class VibePanes extends StatelessWidget {
  static const gap = 10.0;
  static const corner = 28.0;

  /// How wide a chat's details are beside it.
  static const side = 340.0;

  final Widget list;
  final Widget page;
  const VibePanes({required this.list, required this.page, super.key});

  /// A page has room for two columns.
  static const wide = 640.0;

  /// A page of the list's (a person, a space, +), shown in the right pane.
  static final over = ValueNotifier<Widget?>(null);

  /// Puts [page] in the right pane once this frame is done.
  static void put(Widget? page) {
    if (page == null && over.value == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) => over.value = page);
  }

  /// Even space at the sides of a wide page, so it's never stretched.
  static double margin(double width) => math.max(0, (width - 900) / 2);

  /// The width of the right pane, for what's in it.
  static double? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_Pane>()?.width;

  /// More pixels than a phone: heavy effects cost too much there.
  static bool big(BuildContext context) {
    final s = View.of(context).physicalSize;
    return s.width * s.height > 4000000;
  }

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final safe = mq.viewPadding;
    final left = (mq.size.width >= 1000 ? 360.0 : 320.0) + safe.left;
    final edge = EdgeInsets.fromLTRB(
      gap / 2,
      math.max(gap, safe.top),
      gap + safe.right,
      math.max(gap, safe.bottom),
    );
    final width = mq.size.width - left - edge.horizontal;
    return ColoredBox(
      color: VibeLight.page(
        context,
        Theme.of(context).colorScheme.surfaceContainerLowest,
      ),
      child: Row(
        children: [
          SizedBox(
            width: left,
            child: MediaQuery.removePadding(
              context: context,
              removeRight: true,
              child: ClipRect(child: list),
            ),
          ),
          Expanded(
            child: Padding(
              padding: edge,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(corner),
                child: _Pane(
                  width: width,
                  // pages in it measure themselves by the pane
                  child: MediaQuery(
                    data: mq.copyWith(
                      size: Size(width, mq.size.height - edge.vertical),
                      padding: EdgeInsets.zero,
                      viewPadding: EdgeInsets.zero,
                      viewInsets: EdgeInsets.only(
                        bottom: math.max(0, mq.viewInsets.bottom - edge.bottom),
                      ),
                    ),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        page,
                        ValueListenableBuilder<Widget?>(
                          valueListenable: over,
                          builder: (context, w, _) =>
                              w ?? const SizedBox.shrink(),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Two columns side by side on a wide page.
class VibeColumns extends StatelessWidget {
  final List<Widget> left, right;
  const VibeColumns({required this.left, required this.right, super.key});

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      for (final side in [left, right])
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: side,
          ),
        ),
    ],
  );
}

class _Pane extends InheritedWidget {
  final double width;
  const _Pane({required this.width, required super.child});

  @override
  bool updateShouldNotify(_Pane old) => width != old.width;
}

/// A chat with its details: beside it with room for both, else sliding over
/// it from the right.
class VibeSide extends StatefulWidget {
  final bool open;
  final Widget chat;
  final WidgetBuilder side;
  final VoidCallback onClose;
  const VibeSide({
    required this.open,
    required this.chat,
    required this.side,
    required this.onClose,
    super.key,
  });

  @override
  State<VibeSide> createState() => _VibeSideState();
}

class _VibeSideState extends State<VibeSide>
    with SingleTickerProviderStateMixin {
  late final _move = AnimationController(
    vsync: this,
    value: widget.open ? 1 : 0,
    duration: const Duration(milliseconds: 340),
    reverseDuration: const Duration(milliseconds: 240),
  );
  late final _at = CurvedAnimation(
    parent: _move,
    curve: const Cubic(.2, 0, 0, 1),
    reverseCurve: Curves.easeInCubic,
  );

  @override
  void didUpdateWidget(VibeSide old) {
    super.didUpdateWidget(old);
    if (widget.open == old.open) return;
    widget.open ? _move.forward() : _move.reverse();
  }

  @override
  void dispose() {
    _at.dispose();
    _move.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pane = VibePanes.of(context);
    final media = MediaQuery.of(context);
    final width = pane ?? media.size.width;
    final beside = width >= 840;
    final wide = beside ? VibePanes.side : math.min(360.0, width - 48);
    final full = wide + VibePanes.gap;
    const round = BorderRadius.all(Radius.circular(VibePanes.corner));
    return PopScope(
      canPop: pane == null || !widget.open,
      onPopInvokedWithResult: (gone, _) {
        if (!gone && pane != null && widget.open) widget.onClose();
      },
      child: ColoredBox(
        color: VibeLight.page(
        context,
        Theme.of(context).colorScheme.surfaceContainerLowest,
      ),
        child: AnimatedBuilder(
          animation: _at,
          child: RepaintBoundary(child: VibePageLight(child: widget.chat)),
          builder: (context, chat) {
            final t = pane == null ? 0.0 : _at.value;
            return Stack(
              children: [
                Positioned(
                  left: 0,
                  top: 0,
                  bottom: 0,
                  right: beside ? full * t : 0,
                  child: ClipRRect(
                    borderRadius: pane == null ? BorderRadius.zero : round,
                    // nothing to round off while it's shut
                    clipBehavior: t == 0 || !beside
                        ? Clip.none
                        : Clip.antiAlias,
                    child: chat,
                  ),
                ),
                if (t > 0 && !beside)
                  Positioned.fill(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: widget.onClose,
                      child: ColoredBox(
                        color: Colors.black.withValues(alpha: .54 * t),
                      ),
                    ),
                  ),
                if (t > 0)
                  Positioned(
                    key: const ValueKey('side'),
                    top: 0,
                    bottom: 0,
                    width: wide,
                    right: -full * (1 - t),
                    child: RepaintBoundary(
                      child: ClipRRect(
                        borderRadius: round,
                        child: MediaQuery(
                          data: media.copyWith(
                            size: Size(wide, media.size.height),
                          ),
                          child: VibePageLight(
                            child: Builder(builder: widget.side),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// The right pane with no chat open.
class VibeNoChat extends StatelessWidget {
  /// The home opens its + page.
  static final start = ValueNotifier<int>(0);

  const VibeNoChat({super.key});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: VibeLight.page(context, cs.surface),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (VibeBuddy.on) ...[
                VibeBuddyFace(
                  size: 120,
                  color: cs.primary,
                  mood: BuddyMood.happy,
                  outfit: VibeBuddy.outfit,
                ),
                const SizedBox(height: 24),
              ],
              const Text(
                'Pick up where you left off',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 26, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 24),
              FilledButton.icon(
                icon: const Icon(KeeprIcons.add),
                label: const Text('New chat'),
                style: FilledButton.styleFrom(minimumSize: const Size(148, 52)),
                onPressed: () => start.value++,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
