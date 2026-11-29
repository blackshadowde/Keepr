// SPDX-FileCopyrightText: 2019-Present Christian Kußowski
// SPDX-FileCopyrightText: 2019-Present Contributors to FluffyChat
//
// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:vibe/vibe/vibe_tap_icon.dart';
import 'package:vibe/vibe/vibe_motion.dart';
import 'package:vibe/vibe/vibe_connection.dart';
import 'package:vibe/vibe/vibe_own_profile.dart';
import 'package:vibe/vibe/vibe_profile_cache.dart';
import 'package:vibe/vibe/vibe_status.dart';
import 'package:vibe/vibe/vibe_updater.dart';
import 'package:vibe/widgets/avatar.dart';
import 'package:vibe/widgets/matrix.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:matrix/matrix.dart';

/// Full-width floating user card (Discord style): big round avatar
/// overlapping a pill with name, status, bell and gear.
class VibeUserBar extends StatelessWidget {
  /// At the top of the screen (home) instead of floating at the bottom.
  final bool top;

  /// Shown in place of your name for a moment ("Chats", "Spaces").
  final String? flash;
  final VoidCallback? onSearch;
  const VibeUserBar({this.top = false, this.flash, this.onSearch, super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final client = Matrix.of(context).client;
    return SafeArea(
      top: false,
      bottom: !top,
      child: Padding(
        padding: EdgeInsets.fromLTRB(10, top ? 4 : 6, 10, top ? 4 : 10),
        child: SizedBox(
          height: 76,
          child: VibeOwnProfileBuilder(
            client: client,
            builder: (context, profile) {
              final name =
                  profile?.displayName ?? client.userID?.localpart ?? '';
              // any floating bar squeezes when pressed
              return VibePressable(scale: 0.97, child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned(
                    left: 34,
                    right: 0,
                    top: 8,
                    bottom: 8,
                    child: Material(
                      color: theme.colorScheme.surfaceContainer,
                      elevation: 6,
                      shadowColor: Colors.black,
                      shape: const StadiumBorder(),
                      child: Padding(
                        padding: const EdgeInsets.only(left: 50, right: 8),
                        child: Row(
                          children: [
                            Expanded(
                              child: InkWell(
                                borderRadius: BorderRadius.circular(12),
                                onTap: () =>
                                    VibeStatusSheet.show(context, client),
                                child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  AnimatedSwitcher(
                                    duration: const Duration(milliseconds: 260),
                                    layoutBuilder: (current, previous) =>
                                        Stack(
                                          alignment:
                                              AlignmentDirectional.centerStart,
                                          children: [...previous, ?current],
                                        ),
                                    child: Text(
                                      flash ?? name,
                                      key: ValueKey(flash ?? name),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontWeight: flash != null
                                            ? FontWeight.w700
                                            : FontWeight.w600,
                                        fontSize: flash != null ? 18 : 16,
                                      ),
                                    ),
                                  ),
                                  VibeConnectionBuilder(
                                    client: client,
                                    builder: (context, conn) => StreamBuilder(
                                      stream: client.onSync.stream,
                                      builder: (context, _) {
                                      final s = VibeStatus.mine(client);
                                      final label = s != null && s.active
                                          ? '${s.emoji} ${s.text}'.trim()
                                          : conn.label;
                                      return Text(
                                        label,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 13,
                                          color: theme
                                              .colorScheme
                                              .onSurfaceVariant,
                                        ),
                                      );
                                    },
                                    ),
                                  ),
                                ],
                              ),
                              ),
                            ),
                            if (onSearch != null)
                              IconButton(
                                tooltip: 'Search',
                                icon: const Icon(Icons.search_rounded),
                                color: theme.colorScheme.onSurfaceVariant,
                                onPressed: onSearch,
                              ),
                            VibeTapArea(
                              child: IconButton(
                                // Red dot while an update is waiting.
                                icon: const VibeUpdateDot(
                                  child: VibeTapIcon(
                                    kind: VibeTap.spin,
                                    child: Icon(Icons.settings_rounded),
                                  ),
                                ),
                                color: theme.colorScheme.onSurfaceVariant,
                                onPressed: () => context.go('/rooms/settings'),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: 0,
                    top: 0,
                    child: Container(
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: theme.colorScheme.surface,
                      ),
                      child: Avatar(
                        mxContent: profile?.avatarUrl,
                        name: name,
                        size: 64,
                        client: client,
                        onTap: () => VibeOwnProfile.show(context, client),
                        presenceUserId: client.userID,
                        presenceBackgroundColor: theme.colorScheme.surface,
                      ),
                    ),
                  ),
                ],
              ));
            },
          ),
        ),
      ),
    );
  }
}

/// Home's top row: your picture, name and status (or connection), then
/// round search and settings buttons. Flat, no pill around it.
class VibeUserRow extends StatelessWidget {
  /// Shown in place of your name for a moment ("Chats", "Spaces").
  final String? flash;
  final VoidCallback? onSearch;
  const VibeUserRow({this.flash, this.onSearch, super.key});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final client = Matrix.of(context).client;
    Widget round(Widget icon, String tip, VoidCallback onTap) => Padding(
      padding: const EdgeInsets.only(left: 8),
      child: Material(
        color: cs.surfaceContainerHigh,
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Tooltip(
            message: tip,
            child: SizedBox.square(
              dimension: 44,
              child: Center(
                child: IconTheme(
                  data: IconThemeData(color: cs.onSurface, size: 22),
                  child: icon,
                ),
              ),
            ),
          ),
        ),
      ),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
      child: VibeOwnProfileBuilder(
        client: client,
        builder: (context, profile) {
          final name = profile?.displayName ?? client.userID?.localpart ?? '';
          return Row(
            children: [
              Avatar(
                mxContent: profile?.avatarUrl,
                name: name,
                size: 46,
                client: client,
                onTap: () => VibeOwnProfile.show(context, client),
                presenceUserId: client.userID,
                presenceBackgroundColor: cs.surface,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => VibeStatusSheet.show(context, client),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      AnimatedSwitcher(
                        duration: const Duration(milliseconds: 260),
                        layoutBuilder: (current, previous) => Stack(
                          alignment: AlignmentDirectional.centerStart,
                          children: [...previous, ?current],
                        ),
                        child: Text(
                          flash ?? name,
                          key: ValueKey(flash ?? name),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w700,
                            color: cs.onSurface,
                          ),
                        ),
                      ),
                      VibeConnectionBuilder(
                        client: client,
                        builder: (context, conn) => StreamBuilder(
                          stream: client.onSync.stream,
                          builder: (context, _) {
                            final st = VibeStatus.mine(client);
                            final custom = st != null && st.active;
                            return Text(
                              custom
                                  ? '${st.emoji} ${st.text}'.trim()
                                  : conn.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                                color: custom ? cs.onSurfaceVariant : conn.color,
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (onSearch != null)
                round(const Icon(Icons.search_rounded), 'Search', onSearch!),
              round(
                const VibeUpdateDot(
                  child: VibeTapIcon(
                    kind: VibeTap.spin,
                    child: Icon(Icons.settings_rounded),
                  ),
                ),
                'Settings',
                () => context.go('/rooms/settings'),
              ),
            ],
          );
        },
      ),
    );
  }
}
