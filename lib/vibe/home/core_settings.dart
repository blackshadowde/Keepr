// SPDX-License-Identifier: AGPL-3.0-or-later

// Settings on a tablet: the list takes the chats' place on the left, and
// its pages open on the right.
import 'package:flutter/material.dart';

import 'package:vibe/core/core_account.dart';
import 'package:vibe/vibe/home/core_devices.dart';
import 'package:vibe/vibe/home/core_me.dart';
import 'package:vibe/vibe/home/core_notify.dart';
import 'package:vibe/vibe/home/core_packs_page.dart';
import 'package:vibe/vibe/home/core_panes.dart';
import 'package:vibe/vibe/home/core_parts.dart';
import 'package:vibe/vibe/home/core_security.dart';
import 'package:vibe/vibe/home/core_style.dart';
import 'package:vibe/vibe/vibe_handle.dart';
import 'package:vibe/vibe/vibe_motion.dart';
import 'package:vibe/vibe/vibe_settings_style.dart';

class CoreSettingsList extends StatelessWidget {
  final CoreAccount account;
  final Widget numbers;
  final VoidCallback onClose;
  final VoidCallback onSignOut;
  const CoreSettingsList({
    required this.account,
    required this.numbers,
    required this.onClose,
    required this.onSignOut,
    super.key,
  });

  static const _me = '${CorePanes.settings}me';

  /// What the right side starts with.
  static void first(BuildContext context, CoreAccount account) =>
      openCorePage(context, (_) => CoreMePage(account: account), id: _me);

  @override
  Widget build(BuildContext context) {
    final at = CorePanes.of(context)?.picked;
    Widget row(IconData icon, String title, String id, WidgetBuilder page) =>
        VibeSettingsRow(
          icon: icon,
          title: title,
          open: at == CorePanes.settings + id,
          onTap: () =>
              openCorePage(context, page, id: CorePanes.settings + id),
        );
    return VibeTitledPage(
      title: 'Settings',
      close: true,
      onLeading: onClose,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: VibePressable(
            child: Material(
              color: at == _me
                  ? Theme.of(context).colorScheme.primaryContainer
                  : VibeSettingsStyle.card(context),
              borderRadius: BorderRadius.circular(24),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => first(context, account),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      CoreMyPicture(account: account, size: 54),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Text(
                          formatDisplayHandle(account.id),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: VibeSettingsStyle.text(context),
                          ),
                        ),
                      ),
                      Icon(
                        Icons.chevron_right_rounded,
                        size: 22,
                        color: VibeSettingsStyle.chevron(context),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        VibeCard(
          children: [
            row(
              Icons.devices_rounded,
              'Devices',
              'devices',
              (_) => CoreDevicesPage(account: account),
            ),
            row(
              Icons.notifications_none_rounded,
              'Notifications',
              'notify',
              (_) => CoreNotifyPage(account: account),
            ),
            row(
              Icons.palette_rounded,
              'Customisation',
              'style',
              (_) => CoreStylePage(account: account),
            ),
            row(
              Icons.chat_bubble_rounded,
              'Chats',
              'chats',
              (_) => const CoreChatSettingsPage(),
            ),
            row(
              Icons.emoji_emotions_rounded,
              'Stickers and emoji',
              'packs',
              (_) => CorePacksPage(account: account),
            ),
            row(
              Icons.shield_rounded,
              'Security',
              'security',
              (_) => CoreSecurityPage(account: account, onEnded: onSignOut),
            ),
          ],
        ),
        VibeCard(
          children: [
            VibeSettingsRow(
              icon: Icons.logout_rounded,
              title: 'Sign out',
              color: const Color(0xFFDA373C),
              chevron: false,
              onTap: onSignOut,
            ),
          ],
        ),
        numbers,
      ],
    );
  }
}
