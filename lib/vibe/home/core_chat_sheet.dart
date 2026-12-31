// SPDX-License-Identifier: AGPL-3.0-or-later

// Holding a chat in the home list, the archive and the locked chats.
import 'package:flutter/material.dart';

import 'package:vibe/vibe/keepr_icons.dart';
import 'package:vibe/core/core_account.dart';
import 'package:vibe/core/core_chats.dart';
import 'package:vibe/vibe/home/core_home_rows.dart';
import 'package:vibe/vibe/home/core_parts.dart';
import 'package:vibe/vibe/vibe_dialog.dart';
import 'package:vibe/vibe/vibe_haptics.dart';
import 'package:vibe/vibe/vibe_lock.dart';
import 'package:vibe/vibe/vibe_motion.dart';
import 'package:vibe/vibe/vibe_settings_style.dart';

const _round = RoundedRectangleBorder(
  borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
);

/// Something more for the chat you're in.
typedef CoreSheetRow = ({
  IconData icon,
  String title,
  String? value,
  VoidCallback? onTap,
});

abstract class CoreChatSheet {
  /// Pin, mute, archive, lock, read, leave.
  static Future<void> show(
    BuildContext context,
    CoreAccount account,
    CoreChat chat, {
    required VoidCallback onOpen,
    bool space = false,
    List<CoreSheetRow> here = const [],
  }) async {
    VibeHaptics.medium();
    final pick = await showVibeSheet<Object>(
      context: context,
      useRootNavigator: true,
      showDragHandle: true,
      isScrollControlled: true,
      backgroundColor: VibeSettingsStyle.page(context),
      shape: _round,
      builder: (_) => _Sheet(account: account, chat: chat, space: space, here: here),
    );
    if (pick == null || !context.mounted) return;
    await run(context, account, chat, pick, onOpen: onOpen);
  }

  /// The same rows without a pane: beside the chat on a tablet.
  static Widget beside(
    BuildContext context,
    CoreAccount account,
    CoreChat chat, {
    required List<CoreSheetRow> here,
  }) => _Sheet(
    account: account,
    chat: chat,
    space: false,
    here: here,
    onPick: (pick) => run(context, account, chat, pick, onOpen: () {}),
  );

  /// Does what was picked.
  static Future<void> run(
    BuildContext context,
    CoreAccount account,
    CoreChat chat,
    Object pick, {
    required VoidCallback onOpen,
  }) async {
    switch (pick) {
      case final VoidCallback more:
        more();
      case 'open':
        onOpen();
      case 'lock':
        await VibeLock.toggleId(context, chat.id);
      case 'read':
        await coreTry(context, () => account.markRead(chat.id));
      case 'leave':
        await leave(context, account, chat);
    }
  }

  /// Asks first. True when you're out.
  static Future<bool> leave(
    BuildContext context,
    CoreAccount account,
    CoreChat chat,
  ) async {
    final word = chat.direct ? 'Delete' : 'Leave';
    final yes = await showVibeDialog<bool>(
      context: context,
      useRootNavigator: true,
      builder: (ctx) => AlertDialog(
        title: Text(chat.direct ? 'Delete chat?' : 'Leave ${chat.name}?'),
        content: Text(
          chat.direct
              ? "You'll leave ${chat.name} and it disappears from Keepr. The "
                    'other person keeps their copy.'
              : 'You may need an invite to come back.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFDA373C),
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(word),
          ),
        ],
      ),
    );
    if (yes != true || !context.mounted) return false;
    return coreTry(context, () => account.leave(chat.id));
  }

  /// Archived chats.
  static Future<void> archive(
    BuildContext context,
    CoreAccount account,
    void Function(CoreChat chat) onOpen,
  ) => _list(
    context,
    account,
    title: 'Archived chats',
    none: 'Nothing here. Hold a chat to archive it.',
    test: (c) => c.archived && !VibeLock.isLocked(c.id),
    onOpen: onOpen,
  );

  /// Locked chats, after the phone's own unlock.
  static Future<void> locked(
    BuildContext context,
    CoreAccount account,
    void Function(CoreChat chat) onOpen,
  ) async {
    final ok = await VibeLock.authenticate('Unlock your locked chats');
    if (!ok || !context.mounted) return;
    await _list(
      context,
      account,
      title: 'Locked chats',
      none: 'No locked chats.',
      test: (c) => VibeLock.isLocked(c.id),
      onOpen: onOpen,
    );
  }

  static Future<void> _list(
    BuildContext context,
    CoreAccount account, {
    required String title,
    required String none,
    required bool Function(CoreChat chat) test,
    required void Function(CoreChat chat) onOpen,
  }) => showVibeSheet<void>(
    context: context,
    useRootNavigator: true,
    showDragHandle: true,
    isScrollControlled: true,
    backgroundColor: VibeSettingsStyle.page(context),
    shape: _round,
    builder: (ctx) => SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(ctx).height * .8,
        ),
        child: ListenableBuilder(
          listenable: VibeLock.changes,
          builder: (ctx, _) => StreamBuilder<void>(
            stream: account.chats.changes,
            builder: (ctx, _) {
              final some = account.chats.all.where(test).toList();
              return ListView(
                shrinkWrap: true,
                padding: const EdgeInsets.only(bottom: 16),
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
                    child: Text(
                      title,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  if (some.isEmpty)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                      child: Text(none),
                    ),
                  for (final c in some)
                    CoreChatRow(
                      key: ValueKey(c.id),
                      account: account,
                      chat: c,
                      onTap: () {
                        Navigator.pop(ctx);
                        onOpen(c);
                      },
                      onHold: () => show(
                        ctx,
                        account,
                        c,
                        onOpen: () {
                          Navigator.pop(ctx);
                          onOpen(c);
                        },
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ),
    ),
  );
}

class _Sheet extends StatefulWidget {
  final CoreAccount account;
  final CoreChat chat;
  final bool space;
  final List<CoreSheetRow> here;

  /// Set when it isn't a pane: nothing to close.
  final ValueChanged<Object>? onPick;
  const _Sheet({
    required this.account,
    required this.chat,
    required this.space,
    required this.here,
    this.onPick,
  });

  @override
  State<_Sheet> createState() => _SheetState();
}

class _SheetState extends State<_Sheet> {
  late bool _pinned = widget.chat.pinned;
  late bool _muted = widget.chat.muted;
  late bool _archived = widget.chat.archived;
  bool _busy = false;

  /// The button turns at once; it turns back when the server says no.
  Future<void> _flip(
    void Function() turn,
    Future<void> Function() save,
  ) async {
    if (_busy) return;
    _busy = true;
    VibeHaptics.light();
    setState(turn);
    final ok = await coreTry(context, save);
    if (!mounted) return;
    if (!ok) setState(turn);
    await Future<void>.delayed(const Duration(milliseconds: 260));
    _busy = false;
    if (ok && mounted && widget.onPick == null) Navigator.of(context).pop();
  }

  void _pick(Object pick) {
    final onPick = widget.onPick;
    onPick == null ? Navigator.pop(context, pick) : onPick(pick);
  }

  @override
  Widget build(BuildContext context) {
    final account = widget.account;
    final chat = widget.chat;
    final ink = VibeSettingsStyle.text(context);
    const red = Color(0xFFDA373C);
    Widget row(IconData icon, String words, String pick, {Color? color}) =>
        VibeSettingsRow(
          icon: icon,
          title: words,
          color: color,
          chevron: false,
          onTap: () => _pick(pick),
        );
    final locked = VibeLock.isLocked(chat.id);
    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (widget.onPick == null)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
            child: Row(
              children: [
                CorePicture(
                  account: account,
                  url: chat.picture,
                  name: chat.name,
                  size: 44,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    chat.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: ink,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              if (!widget.space)
                _Round(
                  on: _pinned,
                  icon: KeeprIcons.push_pin,
                  label: _pinned ? 'Unpin' : 'Pin',
                  onTap: () => _flip(
                    () => _pinned = !_pinned,
                    () => account.pin(chat.id, _pinned),
                  ),
                ),
              _Round(
                on: _muted,
                icon: _muted
                    ? KeeprIcons.notifications_off
                    : KeeprIcons.notifications,
                label: _muted ? 'Unmute' : 'Mute',
                onTap: () => _flip(
                  () => _muted = !_muted,
                  () => widget.space
                      ? account.muteSpace(chat.id, _muted)
                      : account.mute(chat.id, _muted),
                ),
              ),
              if (!widget.space)
                _Round(
                  on: _archived,
                  icon: _archived
                      ? KeeprIcons.unarchive
                      : KeeprIcons.archive,
                  label: _archived ? 'Unarchive' : 'Archive',
                  onTap: () => _flip(
                    () => _archived = !_archived,
                    () => account.archive(chat.id, _archived),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 14),
          VibeCard(
            children: [
              if (widget.here.isEmpty)
                row(
                  KeeprIcons.chat_bubble,
                  widget.space ? 'Open space' : 'Open chat',
                  'open',
                ),
              for (final r in widget.here)
                VibeSettingsRow(
                  icon: r.icon,
                  title: r.title,
                  value: r.value,
                  chevron: false,
                  onTap: r.onTap == null
                      ? null
                      : () => _pick(r.onTap!),
                ),
              if (chat.fresh)
                row(KeeprIcons.mark_chat_read, 'Mark as read', 'read'),
              if (!widget.space)
                row(
                  locked ? KeeprIcons.lock_open : KeeprIcons.lock,
                  locked ? 'Unlock chat' : 'Lock chat',
                  'lock',
                ),
              row(
                chat.direct ? KeeprIcons.delete : KeeprIcons.logout,
                chat.direct ? 'Delete chat' : 'Leave',
                'leave',
                color: red,
              ),
            ],
          ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }
}

/// A round button that fills in while it's on.
class _Round extends StatelessWidget {
  final bool on;
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  const _Round({
    required this.on,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final ink = VibeSettingsStyle.text(context);
    final grey = dark ? const Color(0xFF3A393F) : const Color(0xFFE3E5E8);
    return Semantics(
      button: true,
      toggled: on,
      child: VibePressable(
        scale: .92,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: SizedBox(
            width: 88,
            child: Column(
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutCubic,
                  width: 60,
                  height: 60,
                  decoration: BoxDecoration(
                    color: on ? ink : grey,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    icon,
                    size: 26,
                    color: on
                        ? (dark ? const Color(0xFF1A191E) : Colors.white)
                        : ink,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: VibeSettingsStyle.text2(context),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
