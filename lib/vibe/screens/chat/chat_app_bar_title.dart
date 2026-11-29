// SPDX-FileCopyrightText: 2019-Present Christian Kußowski
// SPDX-FileCopyrightText: 2019-Present Contributors to FluffyChat
//
// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:vibe/vibe/vibe_pq.dart';
import 'dart:async';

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

/// The chat's bar as a floating pill: round picture and name. Tap it and it
/// grows to show search, the lock shield and the menu; tap the picture or
/// name again for their profile or the chat's details. It folds back by
/// itself after a few seconds.
class ChatTitlePill extends StatefulWidget {
  final ChatController controller;
  final List<Widget> actions;
  const ChatTitlePill(this.controller, {required this.actions, super.key});

  @override
  State<ChatTitlePill> createState() => _ChatTitlePillState();
}

class _ChatTitlePillState extends State<ChatTitlePill> {
  bool _open = false;
  Timer? _fold;

  @override
  void dispose() {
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
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(child: _pill(context, cs, room, name)),
          // the chat's threads, one tap away
          ValueListenableBuilder<int>(
            valueListenable: VibeThreads.revision,
            builder: (context, _, _) => FutureBuilder<bool>(
              future: VibeThreads.hasAny(room),
              builder: (context, snap) => snap.data != true
                  ? const SizedBox.shrink()
                  : Padding(
                      padding: const EdgeInsetsDirectional.only(start: 8),
                      child: BujjiSpot(
                        id: 'tour.threads',
                        child: Material(
                        color: cs.surfaceContainerHigh.withValues(alpha: 0.9),
                        shape: const CircleBorder(),
                        elevation: 2,
                        shadowColor: Colors.black26,
                        clipBehavior: Clip.antiAlias,
                        // as tall as the pill (36 picture + 4 + 4)
                        child: IconButton(
                          tooltip: 'Threads',
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints.tightFor(
                            width: 44,
                            height: 44,
                          ),
                          icon: const Icon(VibeThreads.icon, size: 20),
                          onPressed: () => VibeThreads.showList(
                            context,
                            room,
                            onOpen: widget.controller.enterThread,
                          ),
                        ),
                      ),
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _pill(BuildContext context, ColorScheme cs, Room room, String name) {
    // squeezes when pressed, then grows open; only as wide as it needs, so
    // the threads button sits right beside it
    return BujjiSpot(
      id: 'tour.pill',
      child: VibePressable(
        scale: 0.95,
        child: AnimatedSize(
        duration: vibePillSpring.duration,
        curve: vibePillSpring,
        alignment: AlignmentDirectional.centerStart,
        child: Material(
          color: cs.surfaceContainerHigh.withValues(alpha: 0.9),
          shape: const StadiumBorder(),
          clipBehavior: Clip.antiAlias,
          elevation: 2,
          shadowColor: Colors.black26,
          child: Padding(
            padding: EdgeInsetsDirectional.fromSTEB(4, 4, _open ? 2 : 16, 4),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: _open ? _details : _toggle,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      VibeTypingOverlay(
                        room: room,
                        child: VibeMuteBadge(
                          room: room,
                          child: Avatar(
                            mxContent: room.avatar,
                            name: name,
                            size: 36,
                            client: room.client,
                            presenceUserId: room.directChatMatrixID,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      ConstrainedBox(
                        constraints: BoxConstraints(maxWidth: _open ? 110 : 190),
                        child: Column(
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
                                        color: Theme.of(context)
                                            .colorScheme
                                            .primary,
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
                                        color: Theme.of(context)
                                            .colorScheme
                                            .primary,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            // connecting: •-•-• with a running light; then
                            // their local time (direct chats)
                            StreamBuilder(
                              stream: room.client.onSyncStatus.stream,
                              builder: (context, _) {
                                final status =
                                    room.client.onSyncStatus.value ??
                                    const SyncStatusUpdate(
                                      SyncStatus.waitingForResponse,
                                    );
                                final syncing =
                                    !(room.client.onSync.value != null &&
                                        status.status != SyncStatus.error &&
                                        room.client.prevBatch != null);
                                final dmUser = room.directChatMatrixID;
                                return VibeConnectBar(
                                  syncing: syncing,
                                  label: status.calcLocalizedString(context),
                                  idle: dmUser != null
                                      ? VibeTheirTime(room: room, userId: dmUser)
                                      : const SizedBox.shrink(),
                                );
                              },
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                if (_open) ...[
                  const SizedBox(width: 2),
                  ...widget.actions,
                ],
              ],
            ),
          ),
        ),
      ),
      ),
    );
  }
}
