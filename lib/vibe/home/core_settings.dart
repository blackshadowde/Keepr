// SPDX-License-Identifier: AGPL-3.0-or-later

// Settings, laid out like today's: you, a search, then the groups. On a phone
// a page of its own; on a tablet the list takes the chats' place on the left
// and its pages open on the right.
import 'package:flutter/material.dart';

import 'package:vibe/vibe/keepr_icons.dart';
import 'package:vibe/core/core_account.dart';
import 'package:vibe/core/core_backup.dart';
import 'package:vibe/core/core_keys.dart';
import 'package:vibe/vibe/buddy/bujji_settings.dart';
import 'package:vibe/vibe/chat/core_pq.dart';
import 'package:vibe/vibe/home/core_devices.dart';
import 'package:vibe/vibe/home/core_me.dart';
import 'package:vibe/vibe/home/core_notify.dart';
import 'package:vibe/vibe/home/core_packs_page.dart';
import 'package:vibe/vibe/home/core_panes.dart';
import 'package:vibe/vibe/home/core_parts.dart';
import 'package:vibe/vibe/home/core_security.dart';
import 'package:vibe/vibe/home/core_storage.dart';
import 'package:vibe/vibe/home/core_style.dart';
import 'package:vibe/vibe/nearby/vibe_nearby.dart';
import 'package:vibe/vibe/nearby/vibe_nearby_pages.dart';
import 'package:vibe/vibe/vibe_about_page.dart';
import 'package:vibe/vibe/vibe_backup.dart';
import 'package:vibe/vibe/vibe_handle.dart';
import 'package:vibe/vibe/vibe_motion.dart';
import 'package:vibe/vibe/vibe_name_style.dart';
import 'package:vibe/vibe/vibe_settings_search.dart';
import 'package:vibe/vibe/vibe_settings_style.dart';
import 'package:vibe/vibe/vibe_starred.dart' show VibeHidden;
import 'package:vibe/vibe/vibe_support.dart';
import 'package:vibe/vibe/vibe_updater.dart';
import 'package:vibe/vibe/vibe_updates_page.dart';
import 'package:vibe/vibe/vibe_classic.dart';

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

  /// Today's page, with these chats.
  Widget _backups(BuildContext _) => VibeSettingsTheme(
    child: VibeBackupPage(
      from: (progress) => CoreBackup.read(
        account,
        progress: progress,
        opener: (chat) => CorePq.opener(account, chat),
        gone: VibeHidden.ids,
      ),
    ),
  );

  Widget _security(BuildContext _) =>
      CoreSecurityPage(account: account, onEnded: onSignOut);

  /// Finds a setting by its name or another word for it, and opens its page.
  Future<void> _search(BuildContext context) async {
    final BujjiSetting? s = await VibeSettingsSearch.open(context);
    if (s == null || !context.mounted) return;
    if (s.name == 'Storage & cache') {
      return CoreStoragePage.open(context, account);
    }
    if (s.name == 'Backups') {
      return openCorePage(
        context,
        _backups,
        id: '${CorePanes.settings}backups',
      );
    }
    if (s.open case final open?) return open(context);
    final (id, page) = switch (s.route?.replaceFirst('/rooms/settings/', '')) {
      'devices' => ('devices', (BuildContext _) => CoreDevicesPage(account: account)),
      'notifications' => ('notify', (BuildContext _) => CoreNotifyPage(account: account)),
      'style' => ('style', (BuildContext _) => CoreStylePage(account: account)),
      'chat/emotes' => ('packs', (BuildContext _) => CorePacksPage(account: account)),
      'chat' => ('chats', (BuildContext _) => const CoreChatSettingsPage()),
      'vibe-about' => ('about', (BuildContext _) => const VibeAboutPage()),
      _ => ('security', _security),
    };
    openCorePage(context, page, id: CorePanes.settings + id);
  }

  @override
  Widget build(BuildContext context) {
    final at = CorePanes.of(context)?.picked;
    final sub = VibeSettingsStyle.text2(context);
    Widget row(
      IconData icon,
      String title,
      String id,
      WidgetBuilder page, {
      String? value,
      Color? dot,
    }) => VibeSettingsRow(
      icon: icon,
      title: title,
      value: value,
      dot: dot,
      open: at == CorePanes.settings + id,
      onTap: () => openCorePage(context, page, id: CorePanes.settings + id),
    );
    return VibeTitledPage(
      title: 'Settings',
      close: true,
      onLeading: onClose,
      children: [
        // you: opens your profile
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: VibePressable(
            child: Material(
              color: at == _me
                  ? Theme.of(context).colorScheme.primaryContainer
                  : VibeClassic.on
                  ? Colors.transparent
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
                      Expanded(child: _Names(account)),
                      Icon(
                        KeeprIcons.chevron_right,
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
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: VibePressable(
            child: Material(
              color: VibeSettingsStyle.card(context),
              borderRadius: BorderRadius.circular(25),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => _search(context),
                child: SizedBox(
                  height: 50,
                  child: Row(
                    children: [
                      const SizedBox(width: 18),
                      Icon(KeeprIcons.search, size: 22, color: sub),
                      const SizedBox(width: 12),
                      Text(
                        'Search settings',
                        style: TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w500,
                          color: sub,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        StreamBuilder<void>(
          stream: account.keys.changes,
          builder: (context, _) {
            final ready = account.keys.recovery == CoreRecovery.ready;
            return VibeSettingsGroup(
              title: 'Account',
              rows: [
                row(
                  KeeprIcons.shield,
                  'Security & encryption',
                  'security',
                  _security,
                  value: ready ? 'Active' : 'Not set up',
                  dot: ready
                      ? VibeSettingsStyle.ok(context)
                      : Theme.of(context).colorScheme.error,
                ),
                row(
                  KeeprIcons.devices,
                  'Devices',
                  'devices',
                  (_) => CoreDevicesPage(account: account),
                ),
              ],
            );
          },
        ),
        VibeSettingsGroup(
          title: 'App',
          rows: [
            row(
              KeeprIcons.notifications_none,
              'Notifications',
              'notify',
              (_) => CoreNotifyPage(account: account),
            ),
            row(
              KeeprIcons.palette,
              'Look',
              'style',
              (_) => CoreStylePage(account: account),
            ),
            row(
              KeeprIcons.chat_bubble_outline,
              'Chats',
              'chats',
              (_) => const CoreChatSettingsPage(),
            ),
            row(
              KeeprIcons.sd_storage,
              'Storage',
              'storage',
              (_) => CoreStoragePage(account: account),
            ),
            row(
              KeeprIcons.emoji_emotions,
              'Stickers and emoji',
              'packs',
              (_) => CorePacksPage(account: account),
            ),
            row(KeeprIcons.backup, 'Backups', 'backups', _backups),
            if (VibeNearby.supported)
              ValueListenableBuilder<NearbyState>(
                valueListenable: VibeNearby.state,
                builder: (context, nearby, _) => row(
                  KeeprIcons.bluetooth,
                  'Nearby',
                  'nearby',
                  (_) => const VibeNearbyPage(),
                  value: nearby.on ? 'On' : null,
                  dot: nearby.on ? VibeSettingsStyle.ok(context) : null,
                ),
              ),
          ],
        ),
        VibeSettingsGroup(
          title: 'Keepr',
          rows: [
            // Google Play does the updating of its own version
            if (!VibeUpdater.fromPlay)
              ValueListenableBuilder<VibeRelease?>(
                valueListenable: VibeUpdater.pending,
                builder: (context, update, _) => VibeSettingsRow(
                  icon: KeeprIcons.system_update,
                  title: 'Updates',
                  value: update == null ? null : 'Update ready',
                  dot: Theme.of(context).colorScheme.primary,
                  onTap: () => VibeUpdatesPage.open(context),
                ),
              ),
            VibeSettingsRow(
              icon: KeeprIcons.favorite_border,
              title: 'Support Keepr',
              onTap: () => VibeSupport.open(context),
            ),
            row(
              KeeprIcons.info_outline,
              'About Keepr',
              'about',
              (_) => const VibeAboutPage(),
            ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.only(top: 16),
          child: VibeCard(
            margin: const EdgeInsets.symmetric(horizontal: 16),
            children: [
              VibeSettingsRow(
                icon: KeeprIcons.logout,
                title: 'Sign out',
                chevron: false,
                onTap: onSignOut,
              ),
            ],
          ),
        ),
        // how the new engine does, while it's on trial
        const VibeSectionLabel('New engine'),
        numbers,
      ],
    );
  }
}

/// Your name over your Keepr ID.
class _Names extends StatefulWidget {
  final CoreAccount account;
  const _Names(this.account);

  @override
  State<_Names> createState() => _NamesState();
}

class _NamesState extends State<_Names> {
  late final _me = widget.account.person(widget.account.id);

  @override
  Widget build(BuildContext context) => FutureBuilder<CorePerson>(
    future: _me,
    builder: (context, s) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        VibeNameText(
          s.data?.name ?? formatDisplayHandle(widget.account.id),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            height: 1.2,
            color: VibeSettingsStyle.text(context),
          ),
        ),
        const SizedBox(height: 2),
        Text(
          widget.account.id,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w500,
            height: 1.3,
            color: VibeSettingsStyle.text2(context),
          ),
        ),
      ],
    ),
  );
}
