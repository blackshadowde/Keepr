// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:flutter/material.dart';

import 'package:vibe/core/core_account.dart';
import 'package:vibe/core/core_chats.dart';
import 'package:vibe/vibe/home/core_parts.dart';
import 'package:vibe/vibe/home/core_person.dart';
import 'package:vibe/vibe/vibe_handle.dart';
import 'package:vibe/vibe/vibe_name_style.dart';
import 'package:vibe/vibe/vibe_notice.dart';

/// Someone in the chat has a device they haven't confirmed as theirs: said
/// once when the chat opens, then a small red shield for as long as it's so.
/// Your own devices don't count here: those are in Devices.
class CoreShield extends StatefulWidget {
  final CoreAccount account;
  final CoreChat chat;
  const CoreShield({required this.account, required this.chat, super.key});

  @override
  State<CoreShield> createState() => _CoreShieldState();
}

class _CoreShieldState extends State<CoreShield> {
  static final _told = <String>{};
  List<CorePerson> _who = const [];
  bool _up = false, _looking = false, _once = false;
  int? _id;
  Timer? _again;
  StreamSubscription<void>? _heard;

  @override
  void initState() {
    super.initState();
    unawaited(_look());
    _again = Timer.periodic(
      const Duration(minutes: 2),
      (_) => unawaited(_look()),
    );
    _heard = widget.account.confirm.changes.listen((_) => unawaited(_look()));
  }

  @override
  void dispose() {
    _again?.cancel();
    _heard?.cancel();
    final id = _id;
    if (id != null) {
      // the page is being taken down: the capsule goes right after
      WidgetsBinding.instance.addPostFrameCallback((_) => VibeNotices.gone(id));
    }
    super.dispose();
  }

  Future<void> _look() async {
    if (_looking) {
      _once = true;
      return;
    }
    _looking = true;
    try {
      final who = await widget.account.strangers(widget.chat.id);
      if (!mounted) return;
      final had = _who.isNotEmpty;
      setState(() => _who = who);
      if (!had && who.isNotEmpty && _told.add(widget.chat.id)) _say();
    } catch (_) {
      // no connection: asked again in a while
    } finally {
      _looking = false;
      // something changed meanwhile
      if (_once && mounted) {
        _once = false;
        unawaited(_look());
      }
    }
  }

  String get _words {
    if (_who.length != 1) return "${_who.length} people aren't confirmed";
    final p = _who.single, name = VibeNameStyle.plain(p.name ?? '').trim();
    return "${name.isEmpty ? formatDisplayHandle(p.id) : name}'s device isn't "
        'confirmed';
  }

  void _show() {
    if (!mounted || _who.isEmpty) return;
    unawaited(
      _who.length == 1
          ? CorePersonPane.show(
              context,
              widget.account,
              _who.single,
              chat: widget.chat.id,
            )
          : showCorePeople(
              context,
              widget.account,
              title: 'Not confirmed',
              people: _who,
            ),
    );
  }

  void _say() {
    setState(() => _up = true);
    _id = VibeNotices.show(
      VibeNotice(
        _words,
        face: const VibeNoticeMark(VibeNoticeKind.shield),
        critical: true,
        action: 'Show',
        onAction: _show,
        stay: const Duration(seconds: 7),
        // it goes into the bar as a small shield
        onGone: () {
          if (mounted) setState(() => _up = false);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) => AnimatedSize(
    duration: const Duration(milliseconds: 260),
    curve: const Cubic(.2, 0, 0, 1),
    child: _who.isEmpty || _up
        ? const SizedBox(height: 48)
        : IconButton(
            tooltip: _words,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints.tightFor(width: 40, height: 48),
            onPressed: _show,
            icon: const SizedBox.square(
              dimension: 21,
              child: FittedBox(child: VibeNoticeMark(VibeNoticeKind.shield)),
            ),
          ),
  );
}
