// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import 'package:vibe/core/core_account.dart';
import 'package:vibe/vibe/home/core_parts.dart';
import 'package:vibe/vibe/vibe_living_portrait.dart';

/// Someone's picture, large: their living portrait when they chose one, else
/// the photo.
class CorePortrait extends StatefulWidget {
  final CoreAccount account;
  final String? url;
  final String name;
  final VibePortraitInfo info;

  /// The picture's address isn't known yet.
  final bool waiting;

  // the last few, so a page opens with them
  static final _kept = <String, Uint8List>{};

  static Future<Uint8List> _get(CoreAccount account, String url) async {
    final kept = _kept[url];
    if (kept != null) return kept;
    final b = await account.picture(url, 512);
    if (_kept.length > 5) _kept.remove(_kept.keys.first);
    return _kept[url] = b;
  }

  /// Yours, before your page is opened.
  static Future<void> warm(CoreAccount account) async {
    try {
      final look = VibePortraitInfo.fromJson(account.statuses.mine?.portrait);
      if (!look.on) return;
      final url = (await account.person(account.id)).picture;
      if (url != null && url.isNotEmpty) await _get(account, url);
    } catch (_) {
      // it loads with the page
    }
  }

  const CorePortrait({
    this.waiting = false,
    required this.account,
    required this.url,
    required this.name,
    required this.info,
    super.key,
  });

  @override
  State<CorePortrait> createState() => _CorePortraitState();
}

class _CorePortraitState extends State<CorePortrait> {
  late Uint8List? _bytes = CorePortrait._kept[widget.url];
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  void didUpdateWidget(CorePortrait old) {
    super.didUpdateWidget(old);
    if (old.url != widget.url) {
      _bytes = CorePortrait._kept[widget.url];
      _failed = false;
    }
    if (old.url != widget.url || old.info.on != widget.info.on) {
      unawaited(_load());
    }
  }

  Future<void> _load() async {
    final url = widget.url;
    if (!widget.info.on || url == null || url.isEmpty || _bytes != null) return;
    try {
      final b = await CorePortrait._get(widget.account, url);
      if (mounted && url == widget.url) setState(() => _bytes = b);
    } catch (_) {
      // then the photo, or their letter
      if (mounted && url == widget.url) setState(() => _failed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bytes = _bytes;
    if (widget.info.on && bytes != null) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(36),
        child: VibeLivingPortrait(bytes: bytes, info: widget.info),
      );
    }
    // on its way: a quiet black square, not the letter
    if (widget.info.on &&
        !_failed &&
        (widget.waiting || (widget.url?.isNotEmpty ?? false))) {
      return const VibePortraitWait();
    }
    return LayoutBuilder(
      builder: (context, box) => CorePicture(
        account: widget.account,
        url: widget.url,
        name: widget.name,
        size: box.maxWidth,
        corner: 36,
      ),
    );
  }
}
