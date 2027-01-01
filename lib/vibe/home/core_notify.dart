// SPDX-License-Identifier: AGPL-3.0-or-later

// What notifies you: the account's own rules, the same on all your devices.
import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import 'package:vibe/vibe/keepr_icons.dart';
import 'package:vibe/config/setting_keys.dart';
import 'package:vibe/core/core_account.dart';
import 'package:vibe/core/core_server.dart';
import 'package:vibe/utils/platform_infos.dart';
import 'package:vibe/vibe/home/core_devices.dart';
import 'package:vibe/vibe/home/core_panes.dart';
import 'package:vibe/vibe/home/core_parts.dart';
import 'package:vibe/vibe/vibe_haptics.dart';
import 'package:vibe/vibe/vibe_push_mode_tiles.dart';
import 'package:vibe/vibe/vibe_settings_style.dart';
import 'package:vibe/vibe/vibe_sound.dart';
import 'package:vibe/vibe/vibe_sounds.dart';

class CoreNotifyPage extends StatefulWidget {
  final CoreAccount account;
  const CoreNotifyPage({required this.account, super.key});

  static void open(BuildContext context, CoreAccount account) =>
      openCorePage(context, (_) => CoreNotifyPage(account: account));

  @override
  State<CoreNotifyPage> createState() => _CoreNotifyPageState();
}

class _CoreNotifyPageState extends State<CoreNotifyPage> {
  List<CoreRule>? _all;
  Object? _problem;
  bool _busy = false;
  CoreAccount get _account => widget.account;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    try {
      final all = await _account.rules();
      if (mounted) setState(() {
        _all = all;
        _problem = null;
      });
    } catch (e) {
      if (mounted) setState(() => _problem = e);
    }
  }

  Future<void> _set(List<CoreRule> some, bool on) async {
    if (_busy) return;
    VibeHaptics.selection();
    setState(() {
      _busy = true;
      // shown at once; the server's word follows
      _all = [
        for (final r in _all!)
          some.contains(r)
              ? CoreRule(kind: r.kind, id: r.id, on: on, quiet: r.quiet)
              : r,
      ];
    });
    await coreTry(context, () => _account.setRules(some, on));
    await _load();
    if (mounted) setState(() => _busy = false);
  }

  /// A choice kept on this phone.
  Widget _here(
    IconData icon,
    String title,
    AppSettings<bool> what, [
    String? sound,
  ]) => VibeSwitchRow(
    icon: icon,
    title: title,
    value: what.value,
    onChanged: (on) async {
      await what.setItem(on);
      if (mounted) setState(() {});
      if (on && sound != null) await VibeSoundPack.play(sound);
    },
  );

  Future<void> _pack() async {
    // a Keepr notification sound follows the pack
    final pack = VibeSoundPack.current;
    if (PlatformInfos.isAndroid &&
        pack != 'classic' &&
        VibeSound.current.startsWith('keepr_')) {
      await AppSettings.vibeNotificationSound.setItem('keepr_$pack');
    }
    if (mounted) setState(() {});
  }

  List<CoreRule> _of(List<String> ids) => [
    for (final r in _all!)
      if (ids.contains(r.id)) r,
  ];

  /// "Direct chats" and the like are a few rules together.
  Widget? _row(IconData icon, String title, List<CoreRule> some, bool off) =>
      some.isEmpty
      ? null
      : VibeSwitchRow(
          icon: icon,
          title: title,
          value: some.any((r) => r.on),
          onChanged: _busy || off ? null : (v) => _set(some, v),
        );

  String _name(CoreRule r) {
    if (r.id.startsWith('@')) return r.id.substring(1).split(':').first;
    for (final c in [..._account.chats.all, ..._account.spaces.all]) {
      if (c.id == r.id) return c.name;
    }
    return 'A chat you left';
  }

  static String _does(CoreRule r) => !r.quiet
      ? 'Always'
      : r.kind == 'room'
      ? 'Mentions only'
      : 'Muted';

  Future<void> _one(CoreRule r) async {
    final drop = await corePane<bool>(
      context,
      (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          coreHeading(_name(r)),
          VibeCard(
            margin: EdgeInsets.zero,
            children: [
              VibeSettingsRow(
                icon: KeeprIcons.restart_alt,
                title: 'Back to the usual setting',
                chevron: false,
                onTap: () => Navigator.pop(ctx, true),
              ),
            ],
          ),
        ],
      ),
    );
    if (drop != true || !mounted) return;
    await coreTry(context, () => _account.dropRule(r));
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final all = _all;
    if (all == null) {
      return VibeTitledPage(
        title: 'Notifications',
        children: [CoreWaiting(problem: _problem, again: _load)],
      );
    }
    final master = _of(['.m.rule.master']);
    final off = master.any((r) => r.on);
    final what = [
      _row(
        KeeprIcons.person_outline,
        'Direct chats',
        _of(['.m.rule.room_one_to_one', '.m.rule.encrypted_room_one_to_one']),
        off,
      ),
      _row(
        KeeprIcons.group,
        'Groups',
        _of(['.m.rule.message', '.m.rule.encrypted']),
        off,
      ),
      _row(
        KeeprIcons.alternate_email,
        'When you are mentioned',
        _of([
          '.m.rule.is_user_mention',
          '.m.rule.contains_display_name',
          '.m.rule.contains_user_name',
        ]),
        off,
      ),
      _row(KeeprIcons.call, 'Calls', _of(['.m.rule.call']), off),
      _row(
        KeeprIcons.mail_outline,
        'Invites',
        _of(['.m.rule.invite_for_me']),
        off,
      ),
    ].nonNulls.toList();
    final own = [
      for (final r in all)
        if (r.own) r,
    ];
    return VibeTitledPage(
      title: 'Notifications',
      children: [
        if (master.isNotEmpty)
          VibeCard(
            children: [
              VibeSwitchRow(
                icon: KeeprIcons.notifications_none,
                title: 'Notifications',
                value: !off,
                onChanged: _busy ? null : (v) => _set(master, !v),
              ),
            ],
          ),
        if (!kIsWeb)
          VibeCard(
            children: [
              if (PlatformInfos.isAndroid) const VibeSoundTile(),
              _here(
                KeeprIcons.visibility_off,
                'Hide what they say',
                AppSettings.vibeHideNotificationContent,
              ),
              _here(
                KeeprIcons.picture_in_picture_alt,
                'Pop-ups for muted chats',
                AppSettings.vibeMutedPopups,
              ),
            ],
          ),
        if (what.isNotEmpty)
          VibeSettingsGroup(title: 'What notifies you', rows: what),
        if (own.isNotEmpty)
          VibeSettingsGroup(
            title: 'Chats and people with their own setting',
            rows: [
              for (final r in own)
                VibeSettingsRow(
                  leading: CorePicture(
                    account: _account,
                    url: _account.chats.all
                        .where((c) => c.id == r.id)
                        .firstOrNull
                        ?.picture,
                    name: _name(r),
                    size: 38,
                    corner: 10,
                  ),
                  title: _name(r),
                  value: r.on ? _does(r) : 'Off',
                  chevron: false,
                  onTap: _busy ? null : () => _one(r),
                ),
            ],
          ),
        VibeSettingsGroup(
          title: 'Sounds',
          rows: [
            VibeSoundPackTile(onPicked: _pack),
            if (VibeSoundPack.messageSounds) ...[
              _here(
                KeeprIcons.send,
                'Sent message sound',
                AppSettings.vibeSentSound,
                'sent',
              ),
              _here(
                KeeprIcons.mark_chat_unread,
                'Received message sound',
                AppSettings.vibeReceivedSound,
                'received',
              ),
            ],
          ],
        ),
        if (PlatformInfos.isAndroid)
          const VibeSettingsGroup(
            title: 'How notifications arrive',
            rows: [VibePushModeTiles(header: false)],
          ),
      ],
    );
  }
}

/// Something from the server is on its way, or didn't come.
class CoreWaiting extends StatelessWidget {
  final Object? problem;
  final Future<void> Function() again;
  const CoreWaiting({required this.problem, required this.again, super.key});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(48),
    child: Center(
      child: problem == null
          ? const CircularProgressIndicator()
          : Column(
              children: [
                Text(coreSay(problem!, chat: true)),
                const SizedBox(height: 12),
                FilledButton.tonal(
                  onPressed: again,
                  child: const Text('Try again'),
                ),
              ],
            ),
    ),
  );
}
