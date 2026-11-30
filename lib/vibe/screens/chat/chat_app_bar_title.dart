// SPDX-FileCopyrightText: 2019-Present Christian Kußowski
// SPDX-FileCopyrightText: 2019-Present Contributors to FluffyChat
//
// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:vibe/vibe/vibe_pq.dart';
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
                : () => VibeThemes.isThreeColumnMode(context)
                      ? controller.toggleDisplayChatDetailsColumn()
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
                        final r = room.client.getRoomById(p.roomId ?? '');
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
    widget.controller.scrollController.addListener(_onScroll);
  }

  void _onScroll() {
    final c = widget.controller.scrollController;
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
    widget.controller.scrollController.removeListener(_onScroll);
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
    } else if (VibeThemes.isThreeColumnMode(context)) {
      widget.controller.toggleDisplayChatDetailsColumn();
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
    Widget round(IconData icon, String tip, VoidCallback onTap) => Padding(
      padding: const EdgeInsetsDirectional.only(start: 6),
      child: Material(
        color: cs.surfaceContainerHighest,
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: IconButton(
          tooltip: tip,
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints.tightFor(width: 42, height: 42),
          icon: Icon(icon, size: 20),
          onPressed: onTap,
        ),
      ),
    );
    const nameStyle = TextStyle(fontSize: 16.5, fontWeight: FontWeight.w700);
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
              (widget.leading != null ? 54 : 0) + 4 + 48 + 10 + tp.width + 22;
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
          shape: const StadiumBorder(),
          clipBehavior: Clip.antiAlias,
          elevation: 3,
          shadowColor: Colors.black38,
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
                              radius: 13,
                              child: Avatar(
                                mxContent: room.avatar,
                                name: name,
                                size: 42,
                                borderRadius: BorderRadius.circular(13),
                                client: room.client,
                                presenceUserId: dm,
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
                        : _open
                        ? widget.actions
                        : [
                            if (calls) ...[
                              round(
                                Icons.call_rounded,
                                'Call',
                                () => VibeCall.startFrom(
                                  context,
                                  room,
                                  video: false,
                                ),
                              ),
                              round(
                                Icons.videocam_rounded,
                                'Video call',
                                () => VibeCall.startFrom(
                                  context,
                                  room,
                                  video: true,
                                ),
                              ),
                            ],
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

  /// The name (with verified and quantum-safe marks) and the live line.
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
                    fontSize: 16.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              // everyone here is verified
              if (room.allUsersVerified)
                Padding(
                  padding: const EdgeInsets.only(left: 4),
                  child: Tooltip(
                    message: 'Verified',
                    child: Icon(
                      Icons.verified_rounded,
                      size: 15,
                      color: cs.primary,
                    ),
                  ),
                ),
              // new messages get the post-quantum layer
              if (VibePq.on(room))
                Padding(
                  padding: const EdgeInsets.only(left: 5),
                  child: Tooltip(
                    message: 'Post-quantum encryption',
                    child: Icon(
                      Icons.enhanced_encryption_rounded,
                      size: 15,
                      color: cs.primary,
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
