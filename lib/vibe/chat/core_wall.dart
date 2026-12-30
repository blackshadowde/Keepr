// SPDX-License-Identifier: AGPL-3.0-or-later

// What's behind a chat on the new engine: one of the drawn wallpapers, your
// photo (kept with your account), or the cover of what's playing.
import 'dart:async';

import 'package:flutter/material.dart';

import 'package:vibe/core/core_account.dart';
import 'package:vibe/utils/account_config.dart';
import 'package:vibe/vibe/vibe_baked_photo.dart';
import 'package:vibe/vibe/vibe_wallpaper.dart';

class CoreWall extends StatefulWidget {
  final CoreAccount account;
  const CoreWall(this.account, {super.key});

  @override
  State<CoreWall> createState() => _CoreWallState();
}

class _CoreWallState extends State<CoreWall> {
  // known from the last chat, so it's there at once
  static final _last = <String, ApplicationAccountConfig>{};
  late ApplicationAccountConfig? _mine = _last[widget.account.id];
  final _drawn = SnapshotController(allowSnapshotting: true);

  @override
  void initState() {
    super.initState();
    unawaited(_ask());
    // another photo was picked
    VibeWallpaper.version.addListener(_ask);
  }

  Future<void> _ask() async {
    try {
      final j = await widget.account.kept(
        ApplicationAccountConfigExtension.accountDataKey,
      );
      final c = _last[widget.account.id] = ApplicationAccountConfig.fromJson({
        ...?j,
      });
      if (mounted) setState(() => _mine = c);
    } catch (_) {
      // no connection: the plain background
    }
  }

  @override
  void dispose() {
    VibeWallpaper.version.removeListener(_ask);
    _drawn.dispose();
    super.dispose();
  }

  Widget _photo(BuildContext context, ApplicationAccountConfig c) =>
      VibeBakedPhoto(
        id: 'core ${c.wallpaperUrl}',
        load: () => widget.account.picture('${c.wallpaperUrl}', 1280),
        opacity: c.wallpaperOpacity ?? .5,
        blur: c.wallpaperBlur ?? 3,
        tint: Theme.of(context).colorScheme.primary.withValues(alpha: .14),
      );

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<int>(
    valueListenable: VibeWallpaper.version,
    builder: (context, _, _) {
      // drawn once and kept as a picture while messages move over it
      if (VibeWallpaper.painted) {
        return VibeParallax(
          child: SnapshotWidget(
            controller: _drawn,
            autoresize: true,
            child: const VibeWallpaperPaint(),
          ),
        );
      }
      final c = _mine;
      final photo = c?.wallpaperUrl == null ? null : _photo(context, c!);
      if (VibeWallpaper.music) {
        return VibeParallax(
          child: RepaintBoundary(
            child: VibeMusicWallpaper(fallback: photo ?? const SizedBox()),
          ),
        );
      }
      return VibeWallpaper.style == 'photo' && photo != null
          ? VibeParallax(child: RepaintBoundary(child: photo))
          : const SizedBox.shrink();
    },
  );
}
