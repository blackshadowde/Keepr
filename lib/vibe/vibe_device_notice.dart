// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:matrix/matrix.dart';

import 'package:vibe/vibe/vibe_notice.dart';
import 'package:vibe/vibe/vibe_trust.dart';

/// A device in the chat that isn't verified: said once when the chat opens,
/// then a small red shield in the bar for as long as it's so.
class VibeDeviceShield extends StatefulWidget {
  final Room room;
  const VibeDeviceShield({required this.room, super.key});

  @override
  State<VibeDeviceShield> createState() => _VibeDeviceShieldState();
}

class _VibeDeviceShieldState extends State<VibeDeviceShield> {
  static final _told = <String>{};
  bool _bad = false, _up = false;
  String _words = '';
  int? _id;
  StreamSubscription? _keys;

  @override
  void initState() {
    super.initState();
    _check();
    _keys = widget.room.client.onSync.stream
        .where((s) => s.deviceLists != null)
        .listen((_) => _check());
  }

  @override
  void didUpdateWidget(VibeDeviceShield old) {
    super.didUpdateWidget(old);
    if (old.room.id == widget.room.id) return;
    _leave();
    _bad = _up = false;
    _check();
  }

  @override
  void dispose() {
    _keys?.cancel();
    _leave();
    super.dispose();
  }

  void _leave() {
    final id = _id;
    _id = null;
    if (id == null) return;
    // the page is being taken down: the capsule goes right after
    WidgetsBinding.instance.addPostFrameCallback((_) => VibeNotices.gone(id));
  }

  Future<void> _check() async {
    final room = widget.room;
    if (!room.encrypted) return;
    final List<User> who;
    try {
      who = await VibeTrust.strangers(room);
    } catch (_) {
      return;
    }
    final bad = who.isNotEmpty;
    // say whose device it is
    _words = who.length > 1
        ? "${who.length} people aren't verified"
        : bad
        ? "${who.single.calcDisplayname()}'s device isn't verified"
        : '';
    if (!mounted || room.id != widget.room.id || bad == _bad) return;
    setState(() => _bad = bad);
    if (bad) {
      if (_told.add(room.id)) _say();
    } else {
      _id = VibeNotices.show(
        const VibeNotice(
          'Device verified',
          face: VibeNoticeMark(VibeNoticeKind.safe),
        ),
      );
    }
  }

  void _say() {
    final room = widget.room;
    setState(() => _up = true);
    _id = VibeNotices.show(
      VibeNotice(
        _words,
        face: const VibeNoticeMark(VibeNoticeKind.shield),
        critical: true,
        action: 'Verify',
        onAction: () {
          if (mounted) context.go('/rooms/${room.id}/encryption');
        },
        stay: const Duration(seconds: 7),
        // it goes into the bar as a small shield
        onGone: () {
          if (mounted) setState(() => _up = false);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final on = _bad && !_up;
    return AnimatedSize(
      duration: const Duration(milliseconds: 260),
      curve: const Cubic(.2, 0, 0, 1),
      child: !on
          ? const SizedBox(height: 48)
          : TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: 1),
              duration: const Duration(milliseconds: 260),
              curve: const Cubic(.2, 0, 0, 1),
              builder: (_, t, child) => Opacity(
                opacity: t,
                child: Transform.scale(scale: .6 + .4 * t, child: child),
              ),
              child: IconButton(
                tooltip: _words,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints.tightFor(
                  width: 40,
                  height: 48,
                ),
                onPressed: _say,
                icon: const SizedBox.square(
                  dimension: 21,
                  child: FittedBox(
                    child: VibeNoticeMark(VibeNoticeKind.shield),
                  ),
                ),
              ),
            ),
    );
  }
}
