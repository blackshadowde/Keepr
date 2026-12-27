// SPDX-FileCopyrightText: 2019-Present Christian Kußowski
// SPDX-FileCopyrightText: 2019-Present Contributors to FluffyChat
//
// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:math' as math;

import 'package:vibe/vibe/vibe_motion.dart';
import 'package:vibe/vibe/vibe_mute.dart';
import 'package:vibe/config/setting_keys.dart';
import 'package:vibe/config/themes.dart';
import 'package:vibe/l10n/l10n.dart';
import 'package:vibe/vibe/screens/chat/chat.dart';
import 'package:vibe/utils/matrix_sdk_extensions/matrix_locals.dart';
import 'package:vibe/utils/sync_status_localization.dart';
import 'package:vibe/utils/verified_room_extension.dart';
import 'package:vibe/vibe/vibe_connection.dart';
import 'package:vibe/vibe/vibe_device_notice.dart';
import 'package:vibe/vibe/vibe_drop_menu.dart';
import 'package:vibe/vibe/vibe_notice.dart';
import 'package:vibe/vibe/vibe_status.dart';
import 'package:vibe/vibe/vibe_strict.dart';
import 'package:vibe/vibe/vibe_typing_pen.dart';
import 'package:vibe/vibe/vibe_user_sheet.dart';
import 'package:vibe/vibe/vibe_threads.dart';
import 'package:vibe/vibe/vibe_call.dart';
import 'package:vibe/vibe/vibe_live_line.dart';
import 'package:vibe/widgets/avatar.dart';
import 'package:vibe/vibe/buddy/bujji_life.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:matrix/matrix.dart';

class ChatAppBarTitle extends StatelessWidget {
  final ChatController controller;
  const ChatAppBarTitle(this.controller, {super.key});

  @override
  Widget build(BuildContext context) {
    final room = controller.room;
    if (controller.selectedEvents.isNotEmpty) {
      return Text(
        controller.selectedEvents.length.toString(),
        style: TextStyle(
          color: Theme.of(context).colorScheme.onTertiaryContainer,
        ),
      );
    }
    final name = room.getLocalizedDisplayname(MatrixLocals(L10n.of(context)));
    final dmUser = room.directChatMatrixID;
    return Row(
      children: [
        VibeTypingOverlay(
          room: room,
          child: VibeMuteBadge(
          room: room,
          child: Avatar(
          mxContent: room.avatar,
          name: name,
          size: 40,
          client: room.client,
          presenceUserId: dmUser,
          onTap: controller.isArchived
              ? null
              : () {
                  if (dmUser != null) {
                    VibeUserSheet.show(
                      context,
                      client: room.client,
                      userId: dmUser,
                      displayName: name,
                      avatarUrl: room.avatar,
                      currentRoomId: room.id,
                    );
                  } else {
                    context.go('/rooms/${room.id}/details');
                  }
                },
        ),
        ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: InkWell(
            hoverColor: Colors.transparent,
            splashColor: Colors.transparent,
            highlightColor: Colors.transparent,
            onTap: controller.isArchived
                ? null
                : () => VibeThemes.isColumnMode(context)
                      ? controller.openDetails()
                      : context.go('/rooms/${room.id}/details'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    if (room.allUsersVerified)
                      Padding(
                        padding: const EdgeInsets.only(left: 4),
                        child: Icon(
                          Icons.verified_rounded,
                          size: 17,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                      ),
                  ],
                ),
                if (dmUser != null && !AppSettings.vibeStatusBubble.value)
                  VibeStatusLine(room: room, userId: dmUser),
                // groups and channels: where it lives and how it's locked
                if (dmUser == null)
                  Builder(
                    builder: (context) {
                      final cs = Theme.of(context).colorScheme;
                      Room? parent;
                      for (final p in room.spaceParents) {
                        final r = room.client.getRoomById(RoomId(p.roomId ?? ''));
                        if (r != null) {
                          parent = r;
                          break;
                        }
                      }
                      final bits = [
                        if (parent != null) parent.getLocalizedDisplayname(),
                        !room.encrypted
                            ? 'not encrypted'
                            : VibeStrict.isOn(room)
                            ? 'strict encryption'
                            : 'encrypted',
                      ];
                      return Row(
                        children: [
                          Icon(
                            room.encrypted
                                ? Icons.lock_outline_rounded
                                : Icons.lock_open_rounded,
                            size: 12,
                            color: room.encrypted ? cs.primary : cs.error,
                          ),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              bits.join(' · '),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12.5,
                                color: cs.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                StreamBuilder(
                  stream: room.client.onSyncStatus.stream,
                  builder: (context, snapshot) {
                    final status =
                        room.client.onSyncStatus.value ??
                        const SyncStatusUpdate(SyncStatus.waitingForResponse);
                    final syncing =
                        !(room.client.onSync.value != null &&
                            status.status != SyncStatus.error &&
                            room.client.prevBatch != null);
                    // connecting: •-•-• with a running light; connected:
                    // the dots turn green, then their local time comes back
                    return VibeConnectBar(
                      syncing: syncing,
                      label: status.calcLocalizedString(context),
                      idle: dmUser != null &&
                              AppSettings.vibeStatusBubble.value
                          ? VibeTheirTime(room: room, userId: dmUser)
                          : const SizedBox.shrink(),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// The chat's bar as one floating island: back, their picture (a ring fills
/// as their song plays), the name with a live second line, and call, video
/// and more. Tap the picture or name for their profile or the chat's
/// details; more swaps the calls for search, the lock shield and the menu,
/// and folds back by itself after a few seconds.
class ChatTitlePill extends StatefulWidget {
  final ChatController controller;
  final List<Widget> actions;
  final Widget? leading;
  const ChatTitlePill(
    this.controller, {
    required this.actions,
    this.leading,
    super.key,
  });

  @override
  State<ChatTitlePill> createState() => _ChatTitlePillState();
}

class _ChatTitlePillState extends State<ChatTitlePill> {
  bool _open = false;
  Timer? _fold;

  // reading older messages: the island steps aside to picture and name
  bool _small = false;

  @override
  void initState() {
    super.initState();
    widget.controller.mainScroll.addListener(_onScroll);
    // notices come out from under the bar
    VibeNotices.bar(context);
    VibeDropMenu.warm();
  }

  void _onScroll() {
    final c = widget.controller.mainScroll;
    if (!c.hasClients) return;
    final small = c.position.pixels > 320;
    if (small == _small) return;
    setState(() {
      _small = small;
      if (small) _open = false;
    });
  }

  @override
  void dispose() {
    widget.controller.mainScroll.removeListener(_onScroll);
    VibeNotices.unbar(context);
    _fold?.cancel();
    super.dispose();
  }

  void _toggle() {
    _fold?.cancel();
    setState(() => _open = !_open);
    if (_open) {
      _fold = Timer(const Duration(seconds: 6), () {
        if (mounted) setState(() => _open = false);
      });
    }
  }

  void _details() {
    final room = widget.controller.room;
    if (widget.controller.isArchived) return;
    final dmUser = room.directChatMatrixID;
    if (dmUser != null) {
      VibeUserSheet.show(
        context,
        client: room.client,
        userId: dmUser,
        displayName: room.getLocalizedDisplayname(
          MatrixLocals(L10n.of(context)),
        ),
        avatarUrl: room.avatar,
        currentRoomId: room.id,
      );
    } else if (VibeThemes.isColumnMode(context)) {
      widget.controller.openDetails();
    } else {
      context.go('/rooms/${room.id}/details');
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final room = widget.controller.room;
    final name = room.getLocalizedDisplayname(MatrixLocals(L10n.of(context)));
    final dm = room.directChatMatrixID;
    final calls = !widget.controller.isArchived && !room.isArchived;
    // plain buttons, nothing round behind them: the island stays quiet
    Widget round(IconData icon, String tip, VoidCallback onTap) => IconButton(
      tooltip: tip,
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints.tightFor(width: 44, height: 48),
      icon: Icon(icon, size: 21),
      onPressed: onTap,
    );
    const nameStyle = TextStyle(fontSize: 16, fontWeight: FontWeight.w600);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: LayoutBuilder(
        builder: (context, box) {
          // small: back, picture and the name, just as wide as they need
          final tp = TextPainter(
            text: TextSpan(text: name, style: nameStyle),
            maxLines: 1,
            textDirection: Directionality.of(context),
          )..layout(maxWidth: 170);
          final narrow =
              (widget.leading != null ? 54 : 0) + 4 + 44 + 10 + tp.width + 22;
          tp.dispose();
          return Align(
            alignment: AlignmentDirectional.centerStart,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 420),
              curve: const Cubic(0.2, 0, 0, 1),
              width: _small ? math.min(narrow, box.maxWidth) : box.maxWidth,
              child: _island(context, cs, room, name, dm, calls, round),
            ),
          );
        },
      ),
    );
  }

  Widget _island(
    BuildContext context,
    ColorScheme cs,
    Room room,
    String name,
    String? dm,
    bool calls,
    Widget Function(IconData, String, VoidCallback) round,
  ) {
    return BujjiSpot(
        id: 'tour.pill',
        child: Material(
          color: cs.surfaceContainerHigh.withValues(alpha: 0.94),
          shape: StadiumBorder(
            side: BorderSide(
              color: cs.outlineVariant.withValues(alpha: .35),
              width: .6,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          elevation: 1.5,
          shadowColor: Colors.black26,
          // 4 + 48 + 4: as tall as the bar
          child: Padding(
            padding: const EdgeInsets.all(4),
            child: Row(
              children: [
                ?widget.leading,
                const SizedBox(width: 6),
                // the person: picture and name, tap for their profile
                Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: _details,
                    child: Row(
                      children: [
                        VibeTypingOverlay(
                          room: room,
                          child: VibeMuteBadge(
                            room: room,
                            child: VibeSongRing(
                              room: room,
                              userId: dm,
                              radius: 12,
                              // online shows in the live line, not as a dot
                              child: Avatar(
                                mxContent: room.avatar,
                                name: name,
                                size: 38,
                                borderRadius: BorderRadius.circular(12),
                                client: room.client,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _names(context, cs, room, name),
                        ),
                      ],
                    ),
                  ),
                ),
                if (!_small) VibeDeviceShield(room: room),
                // the chat's threads, one tap away
                if (!_small)
                ValueListenableBuilder<int>(
                  valueListenable: VibeThreads.revision,
                  builder: (context, _, _) => FutureBuilder<bool>(
                    future: VibeThreads.hasAny(room),
                    builder: (context, snap) => snap.data != true
                        ? const SizedBox.shrink()
                        : BujjiSpot(
                            id: 'tour.threads',
                            child: round(
                              VibeThreads.icon,
                              'Threads',
                              () => VibeThreads.showList(
                                context,
                                room,
                                onOpen: widget.controller.enterThread,
                              ),
                            ),
                          ),
                  ),
                ),
                // calls, or (after more) search, the shield and the menu
                AnimatedSize(
                  duration: vibePillSpring.duration,
                  curve: vibePillSpring,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: _small
                        ? const []
                        // more: video, search, the shield and the menu
                        : _open
                        ? [
                            if (calls)
                              round(
                                Icons.videocam_rounded,
                                'Video call',
                                () => VibeCall.startFrom(
                                  context,
                                  room,
                                  video: true,
                                ),
                              ),
                            ...widget.actions,
                          ]
                        : [
                            if (calls)
                              round(
                                Icons.call_rounded,
                                'Call',
                                () => VibeCall.startFrom(
                                  context,
                                  room,
                                  video: false,
                                ),
                              ),
                            round(Icons.more_horiz_rounded, 'More', _toggle),
                          ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
  }

  /// The name and the live line (verified and quantum-safe show on the
  /// chat's details page, keeping the island quiet).
  Widget _names(BuildContext context, ColorScheme cs, Room room, String name) =>
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          // connecting: •-•-• with a running light; then the live line
          if (!_small)
          StreamBuilder(
            stream: room.client.onSyncStatus.stream,
            builder: (context, _) {
              final status =
                  room.client.onSyncStatus.value ??
                  const SyncStatusUpdate(SyncStatus.waitingForResponse);
              final syncing =
                  !(room.client.onSync.value != null &&
                      status.status != SyncStatus.error &&
                      room.client.prevBatch != null);
              return VibeConnectBar(
                syncing: syncing,
                label: status.calcLocalizedString(context),
                idle: VibeLiveLine(room: room),
              );
            },
          ),
        ],
      );
}
