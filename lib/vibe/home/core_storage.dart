// SPDX-License-Identifier: AGPL-3.0-or-later

// What the new engine keeps on the phone: how much, for how long, and
// emptying it. The same choices as today's Keepr, kept in the same place.
import 'package:flutter/material.dart';

import 'package:vibe/vibe/keepr_icons.dart';
import 'package:vibe/config/setting_keys.dart';
import 'package:vibe/core/core_account.dart';
import 'package:vibe/vibe/home/core_panes.dart';
import 'package:vibe/vibe/home/core_parts.dart';
import 'package:vibe/vibe/home/core_style.dart' show corePick;
import 'package:vibe/vibe/vibe_settings_style.dart';
import 'package:vibe/vibe/vibe_storage.dart' show VibeStorage;

abstract class CoreStorage {
  /// The limits as they're set. [now]: what's over them goes at once.
  static Future<void> apply(CoreAccount account, {bool now = false}) async {
    try {
      await account.keepMedia(
        megabytes: AppSettings.vibeCacheLimitMb.value,
        days: AppSettings.vibeKeepMediaDays.value,
        now: now,
      );
    } catch (_) {
      // the next start tries again
    }
  }
}

class CoreStoragePage extends StatefulWidget {
  final CoreAccount account;
  const CoreStoragePage({required this.account, super.key});

  static void open(BuildContext context, CoreAccount account) =>
      openCorePage(context, (_) => CoreStoragePage(account: account));

  @override
  State<CoreStoragePage> createState() => _CoreStoragePageState();
}

class _CoreStoragePageState extends State<CoreStoragePage> {
  ({int media, int rest})? _used;
  bool _clearing = false;

  @override
  void initState() {
    super.initState();
    _measure();
  }

  Future<void> _measure() async {
    try {
      final used = await widget.account.stored();
      if (mounted) setState(() => _used = used);
    } catch (_) {
      // it goes on saying "…"
    }
  }

  Future<void> _set(
    String title,
    List<(int, String)> some,
    AppSettings<int> what,
    Future<void> Function() then,
  ) async {
    final to = await corePick(
      context,
      title,
      {for (final o in some) '${o.$1}': o.$2},
      '${what.value}',
    );
    if (to == null) return;
    await what.setItem(int.parse(to));
    if (mounted) setState(() {});
    await then();
    await _measure();
  }

  Future<void> _limits() => CoreStorage.apply(widget.account, now: true);

  Future<void> _clear() async {
    setState(() => _clearing = true);
    try {
      await widget.account.emptyMedia();
      CorePicture.forget();
      PaintingBinding.instance.imageCache.clear();
      await CoreStorage.apply(widget.account);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(coreSay(e))));
      }
    }
    await _measure();
    if (mounted) setState(() => _clearing = false);
  }

  @override
  Widget build(BuildContext context) {
    final used = _used;
    final red = Theme.of(context).colorScheme.error;
    final memory = [
      for (final o in VibeStorage.memoryOptions) (o.$1, o.$3),
    ];
    return VibeTitledPage(
      title: 'Storage',
      children: [
        VibeCard(
          children: [
            VibeSettingsRow(
              icon: KeeprIcons.photo_library,
              title: 'Photos, videos and files',
              value: used == null ? '…' : VibeStorage.formatBytes(used.media),
              chevron: false,
            ),
            VibeSettingsRow(
              icon: KeeprIcons.chat_bubble_outline,
              title: 'Messages and keys',
              value: used == null ? '…' : VibeStorage.formatBytes(used.rest),
              chevron: false,
            ),
          ],
        ),
        const VibeSectionLabel('On this phone'),
        VibeCard(
          children: [
            VibeSettingsRow(
              icon: KeeprIcons.sd_storage,
              title: 'Size limit',
              value: VibeStorage.label(
                VibeStorage.cacheLimits,
                AppSettings.vibeCacheLimitMb.value,
              ),
              onTap: () => _set(
                'Size limit',
                VibeStorage.cacheLimits,
                AppSettings.vibeCacheLimitMb,
                _limits,
              ),
            ),
            VibeSettingsRow(
              icon: KeeprIcons.history,
              title: 'Keep for',
              value: VibeStorage.label(
                VibeStorage.keepOptions,
                AppSettings.vibeKeepMediaDays.value,
              ),
              onTap: () => _set(
                'Keep for',
                VibeStorage.keepOptions,
                AppSettings.vibeKeepMediaDays,
                _limits,
              ),
            ),
            VibeSettingsRow(
              icon: KeeprIcons.memory,
              title: 'Memory for smooth scrolling',
              value: VibeStorage.label(
                memory,
                AppSettings.vibeMemoryCacheMb.value,
              ),
              onTap: () => _set(
                'Memory for smooth scrolling',
                memory,
                AppSettings.vibeMemoryCacheMb,
                () async => VibeStorage.applyMemoryCache(),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        VibeCard(
          children: [
            VibeSettingsRow(
              icon: KeeprIcons.delete_sweep,
              title: 'Clear photos, videos and files',
              color: red,
              chevron: false,
              trailing: _clearing
                  ? SizedBox.square(
                      dimension: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: red,
                      ),
                    )
                  : null,
              onTap: _clearing ? null : _clear,
            ),
          ],
        ),
        const SizedBox(height: 24),
      ],
    );
  }
}
