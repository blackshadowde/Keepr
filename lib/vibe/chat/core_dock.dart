// SPDX-License-Identifier: AGPL-3.0-or-later

// The docked chat: the chat you leave for another one waits in a slim strip
// at the bottom, one tap away. One at a time, and only on phones: on a tablet
// the chats are beside each other anyway.
import 'dart:async';

import 'package:flutter/material.dart';

import 'package:vibe/vibe/keepr_icons.dart';
import 'package:vibe/config/setting_keys.dart';
import 'package:vibe/core/core_account.dart';
import 'package:vibe/core/core_chats.dart';
import 'package:vibe/vibe/home/core_home.dart' show openCoreChat;
import 'package:vibe/vibe/home/core_home_rows.dart' show CoreTypingIn;
import 'package:vibe/vibe/home/core_parts.dart';
import 'package:vibe/vibe/screens/chat/typing_indicators.dart'
    show VibeTypingDots;
import 'package:vibe/vibe/vibe_haptics.dart';
import 'package:vibe/vibe/vibe_lock.dart';
import 'package:vibe/vibe/vibe_swipe.dart' show VibeSwipe;

/// A chat's page while it's open.
class _Open {
  final Object page;
  final String chat;
  Route<Object?>? route;
  _Open(this.page, this.chat);
}

abstract class CoreDock {
  /// The docked chat's id.
  static final docked = ValueNotifier<String?>(null);

  /// The open chats, the one on top last.
  static final _open = <_Open>[];

  static bool get _on => AppSettings.vibeChatDock.value;

  static bool _may(String chat) => _on && !VibeLock.isLocked(chat);

  /// A chat's page is there ([route] is known a moment after it's made).
  static void here(Object page, String chat, Route<Object?>? route) {
    var at = _open.where((o) => identical(o.page, page)).firstOrNull;
    if (at == null) _open.add(at = _Open(page, chat));
    at.route = route;
  }

  static void gone(Object page) =>
      _open.removeWhere((o) => identical(o.page, page));

  /// The page was closed. Pulled down by its top, its chat docks.
  static void closed(Object page, String chat) {
    gone(page);
    if (VibeSwipe.pulled && _may(chat)) {
      docked.value = chat;
      VibeHaptics.medium();
    } else if (_open.lastOrNull?.chat == docked.value) {
      // back in the chat that was waiting
      docked.value = null;
    }
  }

  /// On the way to [chat]: the one you're in docks. True when [chat] was
  /// still open under this one and is on top again.
  static bool go(BuildContext context, String chat) {
    final from = _open.lastOrNull?.chat;
    final nav = Navigator.of(context);
    final under = from == chat
        ? null
        : _open
              .where((o) => o.chat == chat && identical(o.route?.navigator, nav))
              .lastOrNull;
    if (under != null) nav.popUntil((r) => identical(r, under.route));
    if (from != null && from != chat && _may(from)) {
      docked.value = from;
    } else if (docked.value == chat) {
      docked.value = null;
    }
    return under != null;
  }

  static void close() => docked.value = null;
}

/// The strip under [child] (a chat's text box, or nothing on the home). While
/// it shows, it's the strip that keeps clear of the phone's bottom edge.
class CoreDockEdge extends StatefulWidget {
  final CoreAccount account;

  /// Off on a tablet and in a thread.
  final bool on;
  final Widget? child;
  const CoreDockEdge({
    required this.account,
    this.on = true,
    this.child,
    super.key,
  });

  @override
  State<CoreDockEdge> createState() => _CoreDockEdgeState();
}

class _CoreDockEdgeState extends State<CoreDockEdge>
    with WidgetsBindingObserver {
  StreamSubscription<void>? _heard;
  CoreChat? _chat;
  bool _keys = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    CoreDock.docked.addListener(_look);
    VibeLock.changes.addListener(_look);
    _heard = widget.account.chats.changes.listen((_) {
      if (CoreDock.docked.value != null || _chat != null) _look();
    });
    _chat = _find();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _keys = View.of(context).viewInsets.bottom > 0;
  }

  @override
  void didUpdateWidget(CoreDockEdge old) {
    super.didUpdateWidget(old);
    _chat = _find();
  }

  // no strip while the keyboard is up
  @override
  void didChangeMetrics() {
    final keys = View.of(context).viewInsets.bottom > 0;
    if (keys != _keys) setState(() => _keys = keys);
  }

  @override
  void dispose() {
    _heard?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    CoreDock.docked.removeListener(_look);
    VibeLock.changes.removeListener(_look);
    super.dispose();
  }

  CoreChat? _find() {
    final id = CoreDock.docked.value;
    if (id == null || !widget.on || !CoreDock._may(id)) return null;
    return widget.account.chats.all
        .where((c) => c.id == id && !c.invited)
        .firstOrNull;
  }

  void _look() {
    if (mounted) setState(() => _chat = _find());
  }

  @override
  Widget build(BuildContext context) {
    final chat = _keys ? null : _chat;
    final child = widget.child;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (child != null)
          MediaQuery.removePadding(
            context: context,
            removeBottom: chat != null,
            child: child,
          ),
        AnimatedSize(
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: chat == null
              ? const SizedBox(width: double.infinity)
              : CoreDockStrip(account: widget.account, chat: chat),
        ),
      ],
    );
  }
}

class CoreDockStrip extends StatelessWidget {
  final CoreAccount account;
  final CoreChat chat;
  const CoreDockStrip({required this.account, required this.chat, super.key});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    void open() {
      VibeHaptics.light();
      openCoreChat(context, account, chat);
    }

    return Semantics(
      button: true,
      label: 'Back to ${chat.name}',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: open,
        // up opens it, down puts it away
        onVerticalDragEnd: (d) {
          final v = d.primaryVelocity ?? 0;
          if (v < -150) open();
          if (v > 150) CoreDock.close();
        },
        child: Material(
          color: cs.surfaceContainerHigh,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              14,
              6,
              6,
              6 + MediaQuery.paddingOf(context).bottom,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 34,
                  height: 4,
                  decoration: BoxDecoration(
                    color: cs.outlineVariant,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                SizedBox(
                  height: 44,
                  child: Row(
                    children: [
                      CorePicture(
                        account: account,
                        url: chat.picture,
                        name: chat.name,
                        size: 32,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: CoreTypingIn(
                          account: account,
                          chatId: chat.id,
                          builder: (context, typing) => AnimatedSwitcher(
                            duration: const Duration(milliseconds: 220),
                            layoutBuilder: (now, old) => Stack(
                              alignment: Alignment.centerLeft,
                              children: [...old, ?now],
                            ),
                            child: _words(cs, typing),
                          ),
                        ),
                      ),
                      if (chat.fresh)
                        Padding(
                          padding: const EdgeInsets.only(left: 8),
                          child: CoreCount(
                            chat.unread,
                            dot: chat.markedUnread,
                          ),
                        ),
                      IconButton(
                        tooltip: 'Put away',
                        visualDensity: VisualDensity.compact,
                        icon: Icon(
                          KeeprIcons.close,
                          size: 18,
                          color: cs.onSurfaceVariant,
                        ),
                        onPressed: CoreDock.close,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Dots while they type, the newest message while it's unread, else who
  /// it is.
  Widget _words(ColorScheme cs, bool typing) {
    if (typing) {
      return VibeTypingDots(key: const ValueKey('typing'), color: cs.primary);
    }
    if (chat.unread > 0) {
      return CorePreview(
        chat,
        key: const ValueKey('new'),
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: cs.onSurface,
        ),
      );
    }
    return Text(
      chat.name,
      key: const ValueKey('name'),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w700,
        color: cs.onSurface,
      ),
    );
  }
}
