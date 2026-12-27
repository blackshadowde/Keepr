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
  const CorePortrait({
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
  Uint8List? _bytes;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  void didUpdateWidget(CorePortrait old) {
    super.didUpdateWidget(old);
    if (old.url != widget.url) _bytes = null;
    if (old.url != widget.url || old.info.on != widget.info.on) {
      unawaited(_load());
    }
  }

  Future<void> _load() async {
    final url = widget.url;
    if (!widget.info.on || url == null || url.isEmpty || _bytes != null) return;
    try {
      final b = await widget.account.picture(url, 512);
      if (mounted && url == widget.url) setState(() => _bytes = b);
    } catch (_) {
      // the photo, or their letter, stays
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
