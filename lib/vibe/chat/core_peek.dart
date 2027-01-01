// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:flutter/material.dart';

import 'package:vibe/config/setting_keys.dart';
import 'package:vibe/core/core_account.dart';
import 'package:vibe/core/core_chats.dart';
import 'package:vibe/core/core_notice.dart';
import 'package:vibe/vibe/home/core_parts.dart';
import 'package:vibe/vibe/vibe_haptics.dart';
import 'package:vibe/vibe/vibe_lock.dart';
import 'package:vibe/vibe/vibe_peek.dart' show VibePeekTile;

typedef _Peek = ({String name, String? picture, bool typing});

/// While you're in a chat, someone typing or writing to you in another one
/// peeks in above the text box. Tap to go there, swipe to dismiss.
class CorePeekBar extends StatefulWidget {
  final CoreAccount account;

  /// The chat you're in.
  final String chat;
  final void Function(CoreChat chat) onOpen;
  const CorePeekBar({
    required this.account,
    required this.chat,
    required this.onOpen,
    super.key,
  });

  @override
  State<CorePeekBar> createState() => _CorePeekBarState();
}

class _CorePeekBarState extends State<CorePeekBar> {
  final _items = <String, _Peek>{};
  final _ends = <String, Timer>{};
  final _heard = <StreamSubscription<Object?>>[];

  /// Swiped away while typing: not again until they stop.
  final _away = <String>{};

  @override
  void initState() {
    super.initState();
    _heard.add(widget.account.notices.listen(_wrote));
    // the chats you had last are the ones that matter
    for (final c in widget.account.chats.all.where(_may).take(30)) {
      _heard.add(
        widget.account.typing(c.id).listen((on) => _types(c, on)),
      );
    }
  }

  @override
  void dispose() {
    for (final h in _heard) {
      h.cancel();
    }
    for (final t in _ends.values) {
      t.cancel();
    }
    super.dispose();
  }

  bool _may(CoreChat c) =>
      c.id != widget.chat && !c.invited && (!c.muted || AppSettings.vibeMutedPopups.value) && !VibeLock.isLocked(c.id);

  CoreChat? _chat(String id) =>
      widget.account.chats.all.where((c) => c.id == id).firstOrNull;

  void _types(CoreChat c, bool on) {
    if (!on) {
      _away.remove(c.id);
      // a moment longer: often their message comes next
      if (_items[c.id]?.typing ?? false) {
        _until(c.id, const Duration(seconds: 2));
      }
      return;
    }
    if (_away.contains(c.id) || _items.containsKey(c.id)) return;
    _put(c.id, (name: c.name, picture: c.picture, typing: true), 15);
  }

  void _wrote(CoreNotice n) {
    final c = _chat(n.chat);
    if (c == null || !_may(c) || n.kind != CoreNoticeKind.message) return;
    if (DateTime.now().difference(n.time).inMinutes >= 1) return;
    _away.remove(c.id);
    // not from a chat lying under another
    if (ModalRoute.of(context)?.isCurrent ?? true) VibeHaptics.light();
    _put(c.id, (
      name: c.direct ? c.name : (n.name ?? c.name),
      picture: c.direct ? c.picture : (n.picture ?? c.picture),
      typing: false,
    ), 8);
  }

  void _put(String id, _Peek p, int seconds) {
    if (!mounted) return;
    setState(() {
      _items
        ..remove(id)
        ..[id] = p;
    });
    _until(id, Duration(seconds: seconds));
  }

  void _until(String id, Duration d) {
    _ends[id]?.cancel();
    _ends[id] = Timer(d, () => _remove(id));
  }

  void _remove(String id) {
    _ends.remove(id)?.cancel();
    if (mounted && _items.containsKey(id)) setState(() => _items.remove(id));
  }

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.centerRight,
    child: AnimatedSize(
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
      alignment: Alignment.bottomRight,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (final e in _items.entries.toList().reversed.take(3))
            VibePeekTile(
              key: ValueKey(e.key),
              name: e.value.name,
              typing: e.value.typing,
              unread: !e.value.typing,
              picture: CorePicture(
                account: widget.account,
                url: e.value.picture,
                name: e.value.name,
                size: 36,
                corner: 18,
              ),
              onOpen: () {
                final c = _chat(e.key);
                _remove(e.key);
                if (c != null) widget.onOpen(c);
              },
              onDismiss: () {
                _away.add(e.key);
                _remove(e.key);
              },
            ),
        ],
      ),
    ),
  );
}
