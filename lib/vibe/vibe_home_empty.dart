// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'package:vibe/vibe/keepr_icons.dart';
import 'package:vibe/utils/vibe_share.dart';
import 'package:vibe/vibe/nearby/vibe_nearby.dart';
import 'package:vibe/vibe/nearby/vibe_nearby_pages.dart';
import 'package:vibe/vibe/vibe_add_contact.dart';
import 'package:vibe/vibe/vibe_motion.dart';

/// The home for someone with no chats yet (the owner's pick, "No chats yet
/// A"): a small picture of a chat starting, then four tiles to begin. It
/// goes away with the first chat.
class VibeHomeEmpty extends StatelessWidget {
  /// Opens the + screen (Start something).
  final VoidCallback onStart;
  const VibeHomeEmpty({required this.onStart, super.key});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 28, 16, 120),
      children: [
        const _Picture(),
        const SizedBox(height: 20),
        const Text(
          'No chats yet',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 6),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Text(
            'Say hi to someone, or bring your people over to Keepr.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 14.5,
              height: 1.4,
              color: cs.onSurfaceVariant,
            ),
          ),
        ),
        const SizedBox(height: 24),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: _Tile(
                icon: KeeprIcons.chat_bubble_outline,
                title: 'Start a chat',
                sub: 'Find someone by their name',
                main: true,
                onTap: onStart,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _Tile(
                icon: KeeprIcons.person_add_alt,
                title: 'Add a friend',
                sub: 'By their Keepr name or code',
                onTap: () => VibeAddContact.show(context),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: _Tile(
                icon: KeeprIcons.group,
                title: 'New group',
                sub: 'A chat for a few people',
                onTap: () => context.go('/rooms/newgroup'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Builder(
                // its own context, so the share sheet rises from this tile
                builder: (tile) => _Tile(
                  icon: KeeprIcons.share,
                  title: 'Invite friends',
                  sub: 'Send your Keepr link',
                  onTap: () => VibeShare.shareInviteLink(tile),
                ),
              ),
            ),
          ],
        ),
        // no internet, or friends right here: chat over Bluetooth
        if (VibeNearby.supported) ...[
          const SizedBox(height: 10),
          _Tile(
            icon: KeeprIcons.bluetooth,
            title: 'Nearby',
            sub: 'Chat with phones around you, no internet needed',
            onTap: () => VibeNearbyPage.open(context),
          ),
        ],
      ],
    );
  }
}

/// Two small cards and a picture: a chat about to start.
class _Picture extends StatelessWidget {
  const _Picture();

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    Widget dot() => Container(
      width: 8,
      height: 8,
      margin: const EdgeInsets.only(right: 6),
      decoration: BoxDecoration(
        color: cs.outline.withValues(alpha: .6),
        shape: BoxShape.circle,
      ),
    );
    return Center(
      child: SizedBox(
        width: 190,
        height: 118,
        child: Stack(
          children: [
            Positioned(
              left: 0,
              top: 10,
              child: Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(15),
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [cs.primaryContainer, cs.primary],
                  ),
                ),
              ),
            ),
            Positioned(
              left: 54,
              top: 8,
              child: Container(
                width: 120,
                height: 44,
                padding: const EdgeInsets.only(left: 16),
                decoration: BoxDecoration(
                  color: cs.surfaceContainerHigh,
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(22),
                    topRight: Radius.circular(22),
                    bottomRight: Radius.circular(22),
                    bottomLeft: Radius.circular(8),
                  ),
                ),
                child: Row(children: [dot(), dot(), dot()]),
              ),
            ),
            Positioned(
              right: 0,
              top: 66,
              child: Container(
                width: 130,
                height: 44,
                padding: const EdgeInsets.only(left: 16),
                alignment: Alignment.centerLeft,
                decoration: BoxDecoration(
                  color: cs.primaryContainer,
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(22),
                    topRight: Radius.circular(22),
                    bottomLeft: Radius.circular(22),
                    bottomRight: Radius.circular(8),
                  ),
                ),
                child: Text(
                  'Hi!',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: cs.onPrimaryContainer,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// One way to begin; [main] is the filled one.
class _Tile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String sub;
  final bool main;
  final VoidCallback onTap;
  const _Tile({
    required this.icon,
    required this.title,
    required this.sub,
    required this.onTap,
    this.main = false,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final fg = main ? cs.onPrimary : cs.onSurface;
    return VibePressable(
      scale: 0.96,
      child: Material(
        color: main ? cs.primary : cs.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(24),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 128),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: main
                          ? cs.onPrimary.withValues(alpha: .16)
                          : cs.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(icon, size: 21, color: fg),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: fg,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    sub,
                    style: TextStyle(
                      fontSize: 12.5,
                      height: 1.35,
                      color: main
                          ? cs.onPrimary.withValues(alpha: .8)
                          : cs.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
