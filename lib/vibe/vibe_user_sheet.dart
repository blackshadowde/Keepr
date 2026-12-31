// SPDX-FileCopyrightText: 2019-Present Christian Kußowski
// SPDX-FileCopyrightText: 2019-Present Contributors to FluffyChat
//
// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:vibe/vibe/keepr_icons.dart';
import 'package:vibe/vibe/vibe_activity_card.dart';
import 'package:vibe/vibe/vibe_living_portrait.dart';
import 'package:vibe/vibe/vibe_dm_finder.dart';
import 'package:vibe/vibe/vibe_motion.dart';
import 'package:vibe/vibe/vibe_status.dart';
import 'package:vibe/vibe/vibe_sheet_drag.dart';
import 'package:vibe/widgets/adaptive_dialogs/show_ok_cancel_alert_dialog.dart';
import 'package:vibe/widgets/future_loading_dialog.dart';
import 'package:vibe/widgets/mxc_image.dart';
import 'package:vibe/vibe/vibe_handle.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:matrix/matrix.dart';

/// "About this user" sheet (Discord style): photo banner, name, username,
/// Message / call buttons, status and member since.
abstract class VibeUserSheet {
  static Future<void> show(
    BuildContext context, {
    required Client client,
    required String userId,
    required String displayName,
    Uri? avatarUrl,
    String? currentRoomId,
  }) {
    final router = GoRouter.of(context);
    final room = currentRoomId != null
        ? client.getRoomById(RoomId(currentRoomId))
        : VibeDmFinder.find(client, userId);
    final living =
        avatarUrl != null && room != null && VibePortrait.of(room, userId).on;
    return showVibeSheet<void>(
      sheetAnimationStyle: vibeSheetStyle,
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: living
          ? const Color(0xFF09090B)
          : Theme.of(context).colorScheme.surface,
      clipBehavior: Clip.antiAlias,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => VibeSheetDragClose(
        child: _Sheet(
          client: client,
          userId: userId,
          displayName: displayName,
          avatarUrl: avatarUrl,
          currentRoomId: currentRoomId,
          router: router,
        ),
      ),
    );
  }
}

class _Sheet extends StatefulWidget {
  final Client client;
  final String userId;
  final String displayName;
  final Uri? avatarUrl;
  final String? currentRoomId;
  final GoRouter router;

  const _Sheet({
    required this.client,
    required this.userId,
    required this.displayName,
    required this.avatarUrl,
    required this.currentRoomId,
    required this.router,
  });

  @override
  State<_Sheet> createState() => _SheetState();
}

class _SheetState extends State<_Sheet> {
  DateTime? _since;

  Client get client => widget.client;
  String get userId => widget.userId;

  /// The chat this profile was opened from, or your DM with them.
  Room? get _room {
    final id = widget.currentRoomId;
    if (id != null) return client.getRoomById(RoomId(id));
    return VibeDmFinder.find(client, userId);
  }

  @override
  void initState() {
    super.initState();
    _loadSince();
  }

  /// "Member since": when they joined this chat (Matrix has no public
  /// account creation date). Read from their membership event.
  Future<void> _loadSince() async {
    final room = _room;
    if (room == null) return;
    final known = room.getState(EventTypes.RoomMember, userId);
    if (known is Event) {
      if (mounted) setState(() => _since = known.originServerTs);
      return;
    }
    try {
      final json = await client.request(
        RequestType.GET,
        '/client/v3/rooms/${Uri.encodeComponent(room.id)}/state/'
        'm.room.member/${Uri.encodeComponent(userId)}',
        query: {'format': 'event'},
      );
      final ts = json['origin_server_ts'];
      if (ts is int && mounted) {
        setState(() => _since = DateTime.fromMillisecondsSinceEpoch(ts));
      }
    } catch (_) {}
  }

  /// Groups you're both in.
  int get _mutual => client.rooms
      .where(
        (r) =>
            !r.isDirectChat &&
            !r.isSpace &&
            r.membership == Membership.join &&
            r.getState(EventTypes.RoomMember, userId)?.content['membership'] ==
                'join',
      )
      .length;

  Future<String?> _dm(BuildContext context) async {
    final existing = VibeDmFinder.find(
      client,
      userId,
      currentRoomId: widget.currentRoomId,
    );
    if (existing != null) return existing.id;
    final result = await showFutureLoadingDialog(
      context: context,
      future: () => VibeDmFinder.open(client, userId),
    );
    return result.result;
  }

  Future<void> _message(BuildContext context) async {
    final roomId = await _dm(context);
    if (roomId == null || !context.mounted) return;
    Navigator.of(context).pop();
    if (roomId != widget.currentRoomId) widget.router.go('/rooms/$roomId');
  }

  /// Block (or unblock): their messages and invites stop reaching you.
  Future<void> _toggleBlock(BuildContext context) async {
    final blocked = client.ignoredUsers.contains(userId);
    final ok = await showOkCancelAlertDialog(
      context: context,
      title: blocked ? 'Unblock ${widget.displayName}?' : 'Block ${widget.displayName}?',
      message: blocked
          ? 'You will see their messages and invites again.'
          : 'Their messages and invites will no longer reach you, and '
                'your direct chat with them is closed. You can unblock '
                'them any time in Settings, Blocked people.',
      okLabel: blocked ? 'Unblock' : 'Block',
      cancelLabel: 'Cancel',
      isDestructive: !blocked,
    );
    if (ok != OkCancelResult.ok || !context.mounted) return;
    await showFutureLoadingDialog(
      context: context,
      future: () =>
          blocked ? client.unignoreUser(UserId(userId)) : client.ignoreUser(UserId(userId)),
    );
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final room = _room;
    final portrait = room == null
        ? const VibePortraitInfo()
        : VibePortrait.of(room, userId);
    // a living portrait keeps the page black; a photo follows the theme
    final living = portrait.on && widget.avatarUrl != null;
    return VibePortraitTheme(
      on: living,
      child: Builder(
        builder: (context) => _page(context, room, portrait, living),
      ),
    );
  }

  Widget _page(
    BuildContext context,
    Room? room,
    VibePortraitInfo portrait,
    bool living,
  ) => LayoutBuilder(
    builder: (context, box) {
      final page = _column(context, room, portrait, living);
      // on a big screen a column in the middle: the picture stays a picture
      if (box.maxWidth < 520) return page;
      return ColoredBox(
        color: Theme.of(context).colorScheme.surface,
        child: Center(
          heightFactor: 1,
          child: SizedBox(width: 380, child: page),
        ),
      );
    },
  );

  Widget _column(
    BuildContext context,
    Room? room,
    VibePortraitInfo portrait,
    bool living,
  ) {
    final cs = Theme.of(context).colorScheme;
    final isMe = userId == client.userID;
    final displayName = widget.displayName;
    final avatarUrl = widget.avatarUrl;
    final muted = cs.onSurfaceVariant;
    final mutual = isMe ? 0 : _mutual;
    final blocked = client.ignoredUsers.contains(userId);
    final status = room == null ? null : VibeStatus.of(room, userId);
    final since = _since;
    final foot = [
      if (since != null) 'Member since ${_date(since)}',
      if (mutual > 0) mutual == 1 ? '1 mutual group' : '$mutual mutual groups',
    ].join('  ·  ');
    return ColoredBox(
      color: cs.surface,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // back, then their name as the title and the username under it
            Row(
              children: [
                IconButton.filledTonal(
                  tooltip: 'Back',
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(KeeprIcons.arrow_back),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        displayName,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 32,
                          fontWeight: FontWeight.w700,
                          height: 1.05,
                          letterSpacing: -0.6,
                          color: cs.onSurface,
                        ),
                      ),
                      const SizedBox(height: 2),
                      // the username: tap to copy it
                      GestureDetector(
                        onTap: () async {
                          final messenger = ScaffoldMessenger.of(context);
                          await Clipboard.setData(ClipboardData(text: userId));
                          messenger.showSnackBar(
                            const SnackBar(content: Text('Copied')),
                          );
                        },
                        child: Text(
                          formatDisplayHandle(userId),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 15, color: muted),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            // the picture: a living portrait or the photo, rounded square
            AspectRatio(
              aspectRatio: 1,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(36),
                child: avatarUrl == null
                    ? ColoredBox(
                        color: cs.primaryContainer,
                        child: Center(
                          child: Text(
                            displayName.isEmpty
                                ? '@'
                                : displayName.characters.first.toUpperCase(),
                            style: TextStyle(
                              fontSize: 96,
                              fontWeight: FontWeight.bold,
                              color: cs.onPrimaryContainer,
                            ),
                          ),
                        ),
                      )
                    : living
                    ? VibeLivingPortrait(
                        uri: avatarUrl,
                        client: client,
                        info: portrait,
                      )
                    : MxcImage(
                        client: client,
                        uri: avatarUrl,
                        cacheKey: 'vibe_banner_$avatarUrl',
                        fit: BoxFit.cover,
                        width: double.infinity,
                        height: double.infinity,
                        isThumbnail: false,
                      ),
              ),
            ),
            if (room != null && status != null && status.active) ...[
              const SizedBox(height: 18),
              // their status, as a pill
              Center(
                child: Container(
                  constraints: const BoxConstraints(minHeight: 36),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: cs.surfaceContainerHigh,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: const BoxDecoration(
                          color: Color(0xFF3FBF73),
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: VibeStatusLine(
                          room: room,
                          userId: userId,
                          maxLines: 2,
                          style: TextStyle(fontSize: 14, color: cs.onSurface),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
            if (room != null)
              VibeActivityCard(status: status, client: room.client),
            if (!isMe) ...[
              const SizedBox(height: 18),
              // Message and Block, side by side
              Container(
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(
                  color: cs.surfaceContainerHigh,
                  borderRadius: BorderRadius.circular(24),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: _Seg(
                        icon: KeeprIcons.chat_bubble,
                        label: 'Message',
                        background: cs.primary,
                        color: cs.onPrimary,
                        onTap: () => _message(context),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: _Seg(
                        icon: blocked
                            ? KeeprIcons.do_not_disturb_off
                            : KeeprIcons.block,
                        label: blocked ? 'Unblock' : 'Block',
                        background: blocked
                            ? cs.surfaceContainerHighest
                            : cs.errorContainer,
                        color: blocked ? cs.onSurface : cs.onErrorContainer,
                        onTap: () => _toggleBlock(context),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            if (foot.isNotEmpty) ...[
              const SizedBox(height: 14),
              Text(
                foot,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13.5, color: muted),
              ),
            ],
            const SafeArea(top: false, child: SizedBox(height: 24)),
          ],
        ),
      ),
    );
  }

  static const _months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];

  static String _date(DateTime d) => '${_months[d.month - 1]} ${d.day}, ${d.year}';
}

/// One half of the Message / Block pair.
class _Seg extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color background;
  final Color color;
  final VoidCallback onTap;
  const _Seg({
    required this.icon,
    required this.label,
    required this.background,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => Material(
    color: background,
    borderRadius: BorderRadius.circular(19),
    child: InkWell(
      borderRadius: BorderRadius.circular(19),
      onTap: onTap,
      child: SizedBox(
        height: 44,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 18, color: color),
            const SizedBox(width: 8),
            Text(
              label,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
