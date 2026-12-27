// SPDX-FileCopyrightText: 2019-Present Christian Kußowski
// SPDX-FileCopyrightText: 2019-Present Contributors to FluffyChat
//
// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:vibe/vibe/vibe_date_pill.dart';
import 'package:collection/collection.dart';
import 'package:vibe/config/themes.dart';
import 'package:vibe/l10n/l10n.dart';
import 'package:vibe/vibe/screens/chat/chat.dart';
import 'package:vibe/vibe/screens/chat/encrpytion_info.dart';
import 'package:vibe/vibe/screens/chat/events/message.dart';
import 'package:vibe/vibe/screens/chat/seen_by_row.dart';
import 'package:vibe/vibe/screens/chat/typing_indicators.dart';
import 'package:vibe/utils/account_config.dart';
import 'package:vibe/utils/matrix_sdk_extensions/filtered_timeline_extension.dart';
import 'package:vibe/utils/platform_infos.dart';
import 'package:vibe/vibe/vibe_entrance.dart';
import 'package:vibe/vibe/vibe_message.dart';
import 'package:vibe/vibe/vibe_message_menu.dart';
import 'package:vibe/vibe/vibe_starred.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:vibe/vibe/vibe_photo_stack.dart';
import 'package:matrix/matrix.dart' show Event, Membership;
import 'package:vibe/widgets/avatar.dart';
import 'package:matrix/matrix_api_lite/model/event_types.dart';
import 'package:scroll_to_index/scroll_to_index.dart';

import 'package:vibe/utils/date_time_extension.dart';
import 'package:vibe/vibe/vibe_wallpaper.dart';

class ChatEventList extends StatelessWidget {
  final ChatController controller;

  /// The thread to show; null for the chat itself.
  final String? threadId;

  const ChatEventList({super.key, required this.controller, this.threadId});

  AutoScrollController get _scroll =>
      threadId == null ? controller.mainScroll : controller.threadScroll;

  @override
  Widget build(BuildContext context) {
    final timeline = controller.timeline;

    // an invite: who asked you, to what (Accept and Decline are below)
    final room = controller.room;
    if (room.membership == Membership.invite) {
      final me = room.unsafeGetUserFromMemoryOrFallback(room.client.userID!);
      final sender = room
          .unsafeGetUserFromMemoryOrFallback(me.senderId)
          .calcDisplayname();
      final nameOrAlias = room.name.isNotEmpty
          ? room.name
          : room.canonicalAlias.isNotEmpty
          ? room.canonicalAlias
          : null;
      final l10n = L10n.of(context);
      return Center(
        child: Container(
          padding: const EdgeInsets.all(32),
          constraints: const BoxConstraints(maxWidth: 340),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            spacing: 16,
            children: [
              Avatar(
                mxContent: room.avatar,
                name: room.getLocalizedDisplayname(),
                size: Avatar.defaultSize * 2.2,
                client: room.client,
              ),
              Text(
                room.getLocalizedDisplayname(),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                nameOrAlias == null
                    ? l10n.youInvitedBy(sender)
                    : room.isSpace
                    ? l10n.senderHasInvitedYouToTheSpace(sender, nameOrAlias)
                    : l10n.senderHasInvitedYouToTheChat(sender, nameOrAlias),
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (timeline == null) {
      return const Center(child: CupertinoActivityIndicator());
    }
    final theme = Theme.of(context);

    final colors = [theme.secondaryBubbleColor, theme.bubbleColor];

    final horizontalPadding = VibeThemes.isColumnMode(context) ? 8.0 : 0.0;

    final hiddenIds = VibeHidden.ids(controller.room.id);
    final events = timeline.events
        .filterByVisibleInGui(threadId: threadId)
        .where((e) => !hiddenIds.contains(e.eventId))
        .toList();

    // create a map of eventId --> index to greatly improve performance of
    // ListView's findChildIndexCallback
    // Keyed by the same stable id as the list items, so a message keeps its
    // widget (and doesn't animate again) when its id changes after sending.
    // Photo stacks: 4+ photos in a row from one person, sent within a
    // couple of minutes of each other, show as one grid (newest position).
    final stackAt = <int, List<Event>>{};
    final inStack = <int>{};
    for (var j = 0; j < events.length;) {
      if (!VibePhotoStack.fits(events[j])) {
        j++;
        continue;
      }
      var k = j;
      while (k + 1 < events.length &&
          VibePhotoStack.fits(events[k + 1]) &&
          events[k + 1].senderId == events[j].senderId &&
          events[k]
                  .originServerTs
                  .difference(events[k + 1].originServerTs)
                  .inMinutes
                  .abs() <
              2) {
        k++;
      }
      if (k - j + 1 >= VibePhotoStack.minCount) {
        stackAt[j] = events.sublist(j, k + 1).reversed.toList();
        for (var m = j + 1; m <= k; m++) {
          inStack.add(m);
        }
      }
      j = k + 1;
    }

    // a stack has its own card, so its neighbours don't join it
    VibeCards.stacks(events, {
      ...inStack,
      ...stackAt.keys,
    });

    final thisEventsKeyMap = <String, int>{};
    for (var i = 0; i < events.length; i++) {
      thisEventsKeyMap[controller.stableId(events[i])] = i;
    }

    final hasWallpaper = VibeWallpaper.on(
      controller.room.client.applicationAccountConfig,
    );

    return Stack(
      children: [
        // message text uses the Text size setting; names and times keep
        // their size. (This also keeps the messages from being redrawn on
        // every step of the keyboard opening.)
        MediaQuery.withNoTextScaling(
        child: ListenableBuilder(
          listenable: Listenable.merge([
            controller.inputBarHeightNotifier,
            controller.inputRowTopNotifier,
          ]),
          // Only the space under the list changes; the messages themselves
          // are not rebuilt while the input bar resizes. The list ends at
          // the text box and glides when the bar grows or shrinks (voice
          // recorder, more lines); Bujji's row above is room inside it.
          builder: (context, list) => AnimatedPadding(
            duration: controller.routeSettled
                ? const Duration(milliseconds: 240)
                : Duration.zero,
            curve: Curves.easeOutCubic,
            padding: EdgeInsets.only(
              bottom: controller.inputBarHeight == null
                  ? 72 + (VibeThemes.isColumnMode(context) ? 16 : 0)
                  : controller.inputBarHeight! -
                        controller.inputRowTopNotifier.value,
            ),
            child: list,
          ),
          child: ListView.custom(
          padding: EdgeInsets.only(
            top: 8 + MediaQuery.paddingOf(context).top,
            bottom: 8,
            left: horizontalPadding,
            right: horizontalPadding,
          ),
          reverse: true,
          // Build (and start loading pictures for) about a screen and a half
          // beyond the edge, so messages are ready before they scroll in.
          // (not while the chat is still sliding in: only what's on screen)
          cacheExtent: !controller.routeSettled
              ? 0
              : threadId == null
              ? 1200
              : controller.threadSettled
              ? 700
              : 0,
          controller: _scroll,
          keyboardDismissBehavior: PlatformInfos.isIOS
              ? ScrollViewKeyboardDismissBehavior.onDrag
              : ScrollViewKeyboardDismissBehavior.manual,
          childrenDelegate: SliverChildBuilderDelegate(
            (BuildContext context, int i) {
              // Footer to display typing indicator and read receipts:
              if (i == 0) {
                // room for Bujji's row: the newest message rests above it
                final room = ValueListenableBuilder<double>(
                  valueListenable: controller.inputRowTopNotifier,
                  builder: (context, h, _) => TweenAnimationBuilder<double>(
                    tween: Tween(end: h),
                    duration: const Duration(milliseconds: 240),
                    curve: Curves.easeOutCubic,
                    builder: (context, v, _) => SizedBox(height: v),
                  ),
                );
                if (timeline.canRequestFuture) {
                  return Column(
                    mainAxisSize: .min,
                    children: [
                      Center(
                        child: TextButton.icon(
                          onPressed: timeline.isRequestingFuture
                              ? null
                              : controller.requestFuture,
                          icon: timeline.isRequestingFuture
                              ? CircularProgressIndicator.adaptive(strokeWidth: 2)
                              : const Icon(Icons.arrow_downward_rounded),
                          label: Text(L10n.of(context).loadMore),
                        ),
                      ),
                      room,
                    ],
                  );
                }
                return Column(
                  mainAxisSize: .min,
                  children: [
                    // right under the newest message: when its sender
                    // writes on, the dots join its card
                    TypingIndicators(controller),
                    if (events.isNotEmpty)
                      SeenByRow(event: events.first, timeline: timeline),
                    EncryptionInfo(room: controller.room),
                    room,
                  ],
                );
              }

              // Request history button or progress indicator:
              if (i == events.length + 1) {
                if (threadId != null) {
                  return const SizedBox.shrink();
                }
                if (!timeline.canRequestHistory) {
                  return VibeChatIntro(controller.room);
                }
                return Builder(
                  builder: (context) {
                    final visibleIndex = timeline.events.lastIndexWhere(
                      (event) =>
                          !event.isCollapsedState && event.isVisibleInGui,
                    );
                    if (visibleIndex > timeline.events.length - 50) {
                      WidgetsBinding.instance.addPostFrameCallback(
                        controller.requestHistory,
                      );
                    }
                    return Center(
                      child: TextButton.icon(
                        onPressed: timeline.isRequestingHistory
                            ? null
                            : controller.requestHistory,
                        icon: timeline.isRequestingHistory
                            ? CircularProgressIndicator.adaptive(strokeWidth: 2)
                            : const Icon(Icons.arrow_upward_rounded),
                        label: Text(L10n.of(context).loadMore),
                      ),
                    );
                  },
                );
              }
              i--;

              // The message at this index:
              final event = events[i];
              final stableId = controller.stableId(event);
              final animateIn = stableId == controller.animateInEventId;

              final nextEvent = i + 1 < events.length ? events[i + 1] : null;
              final previousEvent = i > 0 ? events[i - 1] : null;

              // Collapsed state event
              final canExpand =
                  event.isCollapsedState &&
                  nextEvent?.isCollapsedState == true &&
                  previousEvent?.isCollapsedState != true;
              final isCollapsed =
                  event.isCollapsedState &&
                  previousEvent?.isCollapsedState == true &&
                  !controller.expandedEventIds.contains(event.eventId);

              final displayDate =
                  event.type == EventTypes.RoomCreate ||
                  nextEvent == null ||
                  !event.originServerTs.sameDay(nextEvent.originServerTs);

              // part of a photo stack shown at a newer message
              if (inStack.contains(i)) {
                return AutoScrollTag(
                  key: ValueKey(stableId),
                  index: i,
                  controller: _scroll,
                  child: const SizedBox.shrink(),
                );
              }
              final stack = stackAt[i];
              // a stack's date divider goes by its oldest photo
              final last = stack == null ? i : i + stack.length - 1;
              final showDate = stack == null
                  ? displayDate
                  : last + 1 >= events.length ||
                      !events[last].originServerTs.sameDay(
                        events[last + 1].originServerTs,
                      );

              return AutoScrollTag(
                key: ValueKey(stableId),
                index: i,
                controller: _scroll,
                child: RepaintBoundary(
                  child: VibeEntrance(
                  animate: animateIn,
                  fromRight:
                      event.senderId == controller.room.client.userID,
                  child: Column(
                  mainAxisSize: .min,
                  children: [
                    if (!isCollapsed && showDate)
                      VibeDateDivider(event.originServerTs),
                    if (stack != null)
                      VibePhotoStack(
                        stack,
                        timeline: timeline,
                        onLongPress: (e) =>
                            VibeMessageMenu.show(context, controller, e),
                      )
                    else
                    Message(
                      event,
                      bigEmojis: controller.bigEmojis,
                      animateIn: false,
                      onSwipe: () => controller.replyAction(replyTo: event),
                      onQuote: () => controller.quotePartAction(event),
                      onInfoTab: controller.showEventInfo,
                      onMention: () => controller.sendController.text +=
                          '${event.senderFromMemoryOrFallback.mention} ',
                      highlightMarker:
                          controller.scrollToEventIdMarker == event.eventId ||
                          controller.replyEvent?.eventId == event.eventId ||
                          controller.editEvent?.eventId == event.eventId,
                      onSelect: controller.onSelectMessage,
                      onLongPress: (e) =>
                          VibeMessageMenu.show(context, controller, e),
                      scrollToEventId: (id) =>
                          controller.onReplyQuoteTap(event, id),
                      longPressSelect: controller.selectMode,
                      selected: controller.selectMode && controller.selectedEvents.any(
                        (e) => e.eventId == event.eventId,
                      ),
                      singleSelected:
                          controller.selectMode &&
                          controller.selectedEvents.singleOrNull?.eventId ==
                          event.eventId,
                      onEdit: controller.editSelectedEventAction,
                      timeline: timeline,
                      displayReadMarker:
                          i > 0 &&
                          controller.readMarkerEventId == event.eventId,
                      nextEvent: nextEvent,
                      previousEvent: previousEvent,
                      wallpaperMode: hasWallpaper,
                      scrollController: _scroll,
                      colors: colors,
                      isCollapsed: isCollapsed,
                      enterThread: threadId == null
                          ? controller.enterThread
                          : null,
                      onExpand: canExpand
                          ? () => controller.expandEventsFrom(
                              event,
                              !controller.expandedEventIds.contains(
                                event.eventId,
                              ),
                            )
                          : null,
                    ),
                  ],
                ),
                ),
                ),
              );
            },
            childCount: events.length + 2,
            findChildIndexCallback: (key) =>
                controller.findChildIndexCallback(key, thisEventsKeyMap),
          ),
        ),
        ),
      ),
        // the day of the messages at the top, while scrolling (like Vibe X)
        Positioned(
          top: 8 + MediaQuery.paddingOf(context).top,
          left: 0,
          right: 0,
          child: Center(
            child: VibeDatePill(
              scroll: _scroll,
              events: () => events,
            ),
          ),
        ),
      ],
    );
  }
}
