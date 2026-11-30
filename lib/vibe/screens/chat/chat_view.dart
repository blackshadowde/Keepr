// SPDX-FileCopyrightText: 2019-Present Christian Kußowski
// SPDX-FileCopyrightText: 2019-Present Contributors to FluffyChat
//
// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:vibe/vibe/buddy/vibe_buddy.dart';
import 'package:vibe/vibe/buddy/vibe_buddy_bar.dart';
import 'package:vibe/vibe/buddy/bujji_gift_float.dart';
import 'package:vibe/vibe/vibe_drop_tray.dart';
import 'package:vibe/vibe/vibe_wallpaper.dart';
import 'package:vibe/vibe/vibe_glass.dart';
import 'package:vibe/vibe/vibe_stale_keyboard.dart';
import 'package:vibe/vibe/vibe_palette.dart';
import 'package:vibe/vibe/vibe_text_sticker.dart';
import 'package:vibe/vibe/vibe_dialog.dart';
import 'dart:ui' as ui;

import 'package:desktop_drop/desktop_drop.dart';
import 'package:vibe/config/setting_keys.dart';
import 'package:vibe/config/themes.dart';
import 'package:vibe/l10n/l10n.dart';
import 'package:vibe/vibe/screens/chat/chat.dart';
import 'package:vibe/vibe/screens/chat/chat_app_bar_list_tile.dart';
import 'package:vibe/vibe/screens/chat/chat_app_bar_title.dart';
import 'package:vibe/vibe/screens/chat/chat_event_list.dart';
import 'package:vibe/vibe/screens/chat/pinned_events.dart';
import 'package:vibe/utils/account_config.dart';
import 'package:vibe/vibe/vibe_peek.dart';
import 'package:vibe/vibe/vibe_lock_button.dart';
import 'package:vibe/vibe/vibe_starred.dart';
import 'package:vibe/vibe/vibe_status.dart';
import 'package:vibe/vibe/vibe_dm_detail.dart';
import 'package:vibe/widgets/matrix.dart';
import 'package:vibe/widgets/mxc_image.dart';
import 'package:flutter/material.dart';
import 'package:matrix/matrix.dart';
import 'package:vibe/vibe/vibe_threads.dart';
import 'package:vibe/vibe/vibe_chat_dock.dart';

import 'package:vibe/utils/stream_extension.dart';
import 'chat_emoji_picker.dart';
import 'chat_input_row.dart';

enum _EventContextAction { info, report }

class ChatView extends StatelessWidget {
  final ChatController controller;

  const ChatView(this.controller, {super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bottomSheetPadding = VibeThemes.isColumnMode(context) ? 16.0 : 8.0;
    // the text box shows (not an invite, an ended chat or read-only)
    final composer =
        !controller.room.isExtinct &&
        controller.room.canSendDefaultMessages &&
        controller.room.membership == Membership.join &&
        controller.room.isAbandonedDMRoom != true;
    final scrollUpBannerEventId = controller.scrollUpBannerEventId;

    final accountConfig = Matrix.of(context).client.applicationAccountConfig;
    // the wallpaper is as tall as the screen: it goes on behind the
    // navigation bar and stays still when the keyboard opens
    final screenHeight = MediaQuery.sizeOf(context).height;

    return PopScope(
      canPop:
          controller.selectedEvents.isEmpty &&
          !controller.showEmojiPicker &&
          controller.activeThreadId == null &&
          !VibeChatDock.showing,
      onPopInvokedWithResult: (pop, _) async {
        if (pop) return;
        if (controller.selectedEvents.isNotEmpty) {
          controller.clearSelectedEvents();
        } else if (controller.showEmojiPicker) {
          controller.emojiPickerAction();
        } else if (controller.activeThreadId != null) {
          controller.closeThread();
        } else if (VibeChatDock.showing) {
          // back brings the docked chat up again
          VibeChatDock.restore(swap: false);
        }
      },
      child: StreamBuilder(
        stream: controller.room.client.onRoomState.stream
            .where((update) => update.roomId == controller.room.id)
            .rateLimit(const Duration(seconds: 1)),
        builder: (context, snapshot) => FutureBuilder(
          future: controller.loadTimelineFuture,
          builder: (BuildContext context, snapshot) {
            var appbarBottomHeight = 0.0;
            final activeThreadId = controller.activeThreadId;
            if (controller.room.pinnedEventIds.isNotEmpty &&
                activeThreadId == null) {
              appbarBottomHeight += ChatAppBarListTile.fixedHeight;
            }
            if (scrollUpBannerEventId != null && activeThreadId == null) {
              appbarBottomHeight += ChatAppBarListTile.fixedHeight;
            }
            return VibeGlassBackdrop(
              // Glass look: this chat's own wallpaper, if it has one
              roomId: controller.room.id,
              frost: true,
              child: VibeStaleKeyboardGuard(child: Scaffold(
              key: Key('chat_page'),
              extendBodyBehindAppBar: true,
              appBar: AppBar(
                // normal chat view: a floating pill instead of a full bar
                elevation: 0,
                scrolledUnderElevation: 0,
                surfaceTintColor: Colors.transparent,
                shape: const Border(),
                // Glass look: frosted bar over the messages
                flexibleSpace: VibePalette.isGlass && !_pill(controller)
                    ? const VibeGlassBlur(child: SizedBox.expand())
                    : null,
                actionsIconTheme: IconThemeData(
                  color: controller.selectedEvents.isEmpty
                      ? null
                      : theme.colorScheme.onTertiaryContainer,
                ),
                backgroundColor: _pill(controller)
                    ? Colors.transparent
                    : controller.selectedEvents.isEmpty
                    ? VibeWallpaper.on(accountConfig)
                          ? Colors.transparent
                          : theme.colorScheme.surface
                    : theme.colorScheme.tertiaryContainer,
                automaticallyImplyLeading: false,
                leading: controller.selectMode
                    ? IconButton(
                        icon: const Icon(Icons.close_rounded),
                        onPressed: controller.clearSelectedEvents,
                        tooltip: L10n.of(context).close,
                        color: theme.colorScheme.onTertiaryContainer,
                      )
                    : activeThreadId != null
                    ? IconButton(
                        icon: const Icon(Icons.arrow_back_rounded),
                        onPressed: controller.closeThread,
                        tooltip: L10n.of(context).backToMainChat,
                      )
                    // the back button sits inside the chat's island
                    : VibeThemes.isColumnMode(context) ||
                          _pill(controller) ||
                          controller.searching
                    ? null
                    : Center(child: _BackUnread(controller.room)),
                titleSpacing: VibeThemes.isColumnMode(context) ? 24 : 0,
                title: controller.searching
                    ? _SearchIsland(controller)
                    : controller.activeThreadId != null
                    ? _ThreadTitle(controller)
                    // pull the name down to dock this chat
                    // selecting: the count, as before
                    : !_pill(controller)
                    ? ChatAppBarTitle(controller)
                    : VibeDockPull(
                        child: ChatTitlePill(
                          controller,
                          leading: VibeThemes.isColumnMode(context)
                              ? null
                              : _BackUnread(controller.room),
                          actions: [
                            IconButton(
                              icon: const Icon(Icons.search_rounded),
                              tooltip: 'Search this chat',
                              onPressed: controller.startSearch,
                            ),
                            if (!controller.room.isArchived) ...[
                              VibeLockButton(room: controller.room),
                              // ⋯: the person / group page with the chat's
                              // settings, all in one
                              IconButton(
                                tooltip: 'More',
                                icon: const Icon(Icons.more_vert_rounded),
                                onPressed: () => VibeDmDetail.openFromChat(
                                  context,
                                  controller.room,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                actions: controller.searching
                    ? const []
                    : _pill(controller)
                    ? const []
                    : [
                  // in a thread: rename it, or close it (any thread, one
                  // tap, so it's always there to see)
                  if (!controller.selectMode &&
                      controller.activeThreadId != null) ...[
                    IconButton(
                      tooltip: 'Rename thread',
                      icon: const Icon(Icons.edit_rounded),
                      onPressed: () async {
                        final id = controller.activeThreadId!;
                        final root = await controller.room.getEventById(id);
                        if (!context.mounted) return;
                        await VibeThreads.rename(
                          context,
                          controller.room.id,
                          id,
                          root,
                        );
                      },
                    ),
                    IconButton(
                      tooltip: 'Close thread',
                      icon: const Icon(Icons.close_rounded),
                      onPressed: controller.closeThreadForGood,
                    ),
                  ],
                  if (controller.selectMode) ...[
                    if (controller.canEditSelectedEvents)
                      IconButton(
                        icon: const Icon(Icons.edit_rounded),
                        tooltip: L10n.of(context).edit,
                        onPressed: controller.editSelectedEventAction,
                      ),
                    if (controller.selectedEvents.length == 1 &&
                        controller.activeThreadId == null &&
                        controller.room.canSendDefaultMessages)
                      IconButton(
                        icon: const Icon(Icons.message_rounded),
                        tooltip: L10n.of(context).replyInThread,
                        onPressed: () => controller.enterThread(
                          controller.selectedEvents.single.eventId,
                        ),
                      ),
                    IconButton(
                      icon: const Icon(Icons.copy_rounded),
                      tooltip: L10n.of(context).copyToClipboard,
                      onPressed: controller.copyEventsAction,
                    ),
                    if (controller.selectedEvents.length == 1)
                      IconButton(
                        icon: Icon(
                          VibeStarred.isStarred(
                                controller.room.id,
                                controller.selectedEvents.single.eventId,
                              )
                              ? Icons.star_rounded
                              : Icons.star_border_rounded,
                        ),
                        tooltip: 'Star message',
                        onPressed: () {
                          VibeStarred.toggle(
                            controller.room.id,
                            controller.selectedEvents.single.eventId,
                          );
                          controller.clearSelectedEvents();
                        },
                      ),
                    if (controller.canRedactSelectedEvents)
                      IconButton(
                        icon: const Icon(Icons.delete_rounded),
                        tooltip: L10n.of(context).redactMessage,
                        onPressed: controller.redactEventsAction,
                      ),
                    if (controller.selectedEvents.length == 1)
                      VibeMenuButton<_EventContextAction>(
                        useRootNavigator: true,
                        onSelected: (action) {
                          switch (action) {
                            case _EventContextAction.info:
                              controller.showEventInfo();
                              controller.clearSelectedEvents();
                              break;
                            case _EventContextAction.report:
                              controller.reportEventAction();
                              break;
                          }
                        },
                        itemBuilder: (context) => [
                          if (controller.canPinSelectedEvents)
                            PopupMenuItem(
                              onTap: controller.pinEvent,
                              value: null,
                              child: Row(
                                mainAxisSize: .min,
                                children: [
                                  const Icon(Icons.push_pin_rounded),
                                  const SizedBox(width: 12),
                                  Text(L10n.of(context).pinMessage),
                                ],
                              ),
                            ),
                          if (controller.canSaveSelectedEvent)
                            PopupMenuItem(
                              onTap: () =>
                                  controller.saveSelectedEvent(context),
                              value: null,
                              child: Row(
                                mainAxisSize: .min,
                                children: [
                                  const Icon(Icons.download_rounded),
                                  const SizedBox(width: 12),
                                  Text(L10n.of(context).downloadFile),
                                ],
                              ),
                            ),
                          PopupMenuItem(
                            value: _EventContextAction.info,
                            child: Row(
                              mainAxisSize: .min,
                              children: [
                                const Icon(Icons.info_rounded),
                                const SizedBox(width: 12),
                                Text(L10n.of(context).messageInfo),
                              ],
                            ),
                          ),
                          if (controller.selectedEvents.single.status.isSent)
                            PopupMenuItem(
                              value: _EventContextAction.report,
                              child: Row(
                                mainAxisSize: .min,
                                children: [
                                  const Icon(
                                    Icons.shield_rounded,
                                    color: Colors.red,
                                  ),
                                  const SizedBox(width: 12),
                                  Text(L10n.of(context).reportMessage),
                                ],
                              ),
                            ),
                        ],
                      ),
                  ],
                ],
                bottom: PreferredSize(
                  preferredSize: Size.fromHeight(appbarBottomHeight),
                  child: Column(
                    mainAxisSize: .min,
                    children: [
                      PinnedEvents(controller),
                      if (scrollUpBannerEventId != null &&
                          activeThreadId == null)
                        ChatAppBarListTile(
                          leading: IconButton(
                            color: theme.colorScheme.onSurfaceVariant,
                            icon: const Icon(Icons.close_rounded),
                            tooltip: L10n.of(context).close,
                            onPressed: () {
                              controller.discardScrollUpBannerEventId();
                              controller.setReadMarker();
                            },
                          ),
                          title: L10n.of(context).jumpToLastReadMessage,
                          trailing: TextButton(
                            onPressed: () {
                              controller.scrollToEventId(scrollUpBannerEventId);
                              controller.discardScrollUpBannerEventId();
                            },
                            child: Text(L10n.of(context).jump),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              body: NotificationListener<SizeChangedLayoutNotification>(
                onNotification: (SizeChangedLayoutNotification notification) {
                  WidgetsBinding.instance.addPostFrameCallback(
                    (_) => controller.updateInputBarHeight(),
                  );
                  return true;
                },
                child: DropTarget(
                  onDragDone: controller.onDragDone,
                  onDragEntered: controller.onDragEntered,
                  onDragExited: controller.onDragExited,
                  child: SafeArea(
                    top: false,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: <Widget>[
                        // the wallpaper: Keepr's own, from the theme's
                        // colours, or your photo softened to fit (a little
                        // blur, dimmed, tinted with the theme)
                        ValueListenableBuilder<int>(
                          valueListenable: VibeWallpaper.version,
                          builder: (context, _, _) {
                            // your photo
                            Widget photo() => Opacity(
                                    opacity: accountConfig.wallpaperOpacity ?? 0.5,
                                    child: Stack(
                                      fit: StackFit.expand,
                                      children: [
                                        ImageFiltered(
                                          imageFilter: ui.ImageFilter.blur(
                                            sigmaX: accountConfig.wallpaperBlur ?? 3.0,
                                            sigmaY: accountConfig.wallpaperBlur ?? 3.0,
                                          ),
                                          child: MxcImage(
                                            cacheKey: accountConfig.wallpaperUrl.toString(),
                                            uri: accountConfig.wallpaperUrl,
                                            fit: BoxFit.cover,
                                            height: MediaQuery.sizeOf(context).height,
                                            width: MediaQuery.sizeOf(context).width,
                                            isThumbnail: false,
                                            placeholder: (_) => Container(),
                                          ),
                                        ),
                                        DecoratedBox(
                                          decoration: BoxDecoration(
                                            color: theme.colorScheme.primary
                                                .withValues(alpha: 0.14),
                                            backgroundBlendMode: BlendMode.color,
                                          ),
                                        ),
                                      ],
                                    ),
                                  );
                            return Positioned(
                              left: 0,
                              top: 0,
                              right: 0,
                              height: screenHeight,
                              child: VibeWallpaper.painted
                                  // kept as one picture: scrolling (and Bujji
                                  // moving) doesn't redraw its blur and
                                  // drawings on every frame
                                  ? SnapshotWidget(
                                      controller: _wallSnapshot,
                                      autoresize: true,
                                      child: const VibeWallpaperPaint(),
                                    )
                                  // its own layer; no snapshot, since covers
                                  // and photos arrive and fade in later
                                  : RepaintBoundary(
                                      child: VibeWallpaper.music
                                          // with nothing playing: your photo,
                                          // or the plain background
                                          ? VibeMusicWallpaper(
                                              fallback:
                                                  accountConfig.wallpaperUrl !=
                                                      null
                                                  ? photo()
                                                  : const SizedBox.shrink(),
                                            )
                                          : VibeWallpaper.photo(accountConfig)
                                          ? photo()
                                          : const SizedBox.shrink(),
                                    ),
                            );
                          },
                        ),
                        // a thread slides in from the right and back out
                        AnimatedSlide(
                          offset: controller.threadClosing
                              ? const Offset(1, 0)
                              : Offset.zero,
                          duration: controller.threadClosing
                              ? const Duration(milliseconds: 220)
                              : Duration.zero,
                          curve: Curves.easeInCubic,
                          child: TweenAnimationBuilder<Offset>(
                            key: ValueKey(controller.activeThreadId),
                            tween: Tween(
                              begin: controller.activeThreadId == null
                                  ? Offset.zero
                                  : const Offset(1, 0),
                              end: Offset.zero,
                            ),
                            duration: const Duration(milliseconds: 280),
                            curve: Curves.easeOutCubic,
                            builder: (context, o, child) =>
                                FractionalTranslation(
                                  translation: o,
                                  child: child,
                                ),
                            child: GestureDetector(
                              onTap: controller.clearSingleSelectedEvent,
                              // dull while the buddy sleeps, bright when
                              // it's awake
                              child: VibeBuddyDim(
                                child: ChatEventList(controller: controller),
                              ),
                            ),
                          ),
                        ),
                        // messages nearing the island grow dull and soft,
                        // so they never fight with it
                        if ((_pill(controller) || controller.searching) &&
                            !VibeThemes.isColumnMode(context))
                          Positioned(
                            top: 0,
                            left: 0,
                            right: 0,
                            height:
                                MediaQuery.paddingOf(context).top +
                                (theme.appBarTheme.toolbarHeight ?? 56) +
                                appbarBottomHeight +
                                40,
                            child: const IgnorePointer(child: _TopVeil()),
                          ),
                        if (controller.room.isDirectChat &&
                            controller.routeSettled &&
                            AppSettings.vibeStatusBubble.value &&
                            controller.selectedEvents.isEmpty)
                          Positioned(
                            top:
                                MediaQuery.paddingOf(context).top +
                                (theme.appBarTheme.toolbarHeight ?? 56) +
                                appbarBottomHeight -
                                8,
                            left: 62,
                            child: VibeStatusBubble(
                              room: controller.room,
                              userId: controller.room.directChatMatrixID,
                            ),
                          ),
                        Positioned(
                          bottom: 0,
                          left: 0,
                          right: 0,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              // others typing / writing to you peek in here
                              VibePeekBar(room: controller.room),
                              SizeChangedLayoutNotifier(
                            // the text box: the page colour starts right at
                            // it, so Bujji's row above stays clear however
                            // tall the bar gets
                            child: CustomPaint(
                              painter: composer &&
                                      !VibeWallpaper.on(accountConfig)
                                  ? _InputBack(
                                      bar: controller.inputBarKey,
                                      row: controller.inputRowKey,
                                      color: theme.colorScheme.surface,
                                    )
                                  : null,
                              child: Container(
                              key: controller.inputBarKey,
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  colors: VibeWallpaper.on(accountConfig) ||
                                          composer
                                      ? const [
                                          Colors.transparent,
                                          Colors.transparent,
                                        ]
                                      : [
                                          theme.colorScheme.surface.withAlpha(0),
                                          theme.colorScheme.surface.withAlpha(0),
                                          theme.colorScheme.surface,
                                          theme.colorScheme.surface,
                                        ],
                                  stops: VibeWallpaper.on(accountConfig) ||
                                          composer
                                      ? null
                                      : const [0, 0.55, 0.8, 1],
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                ),
                              ),
                              alignment: Alignment.center,
                              child: Container(
                                // on phones the bar runs edge to edge
                                margin: EdgeInsets.symmetric(
                                  horizontal: VibeThemes.isColumnMode(context)
                                      ? bottomSheetPadding
                                      : 0,
                                  vertical: bottomSheetPadding,
                                ),
                                constraints: const BoxConstraints(
                                  maxWidth: VibeThemes.maxTimelineWidth,
                                ),
                                child: controller.room.isExtinct
                                    ? ElevatedButton.icon(
                                        icon: const Icon(Icons.chevron_right_rounded),
                                        label: Text(
                                          L10n.of(context).enterNewChat,
                                        ),
                                        onPressed: controller.goToNewRoomAction,
                                      )
                                    // an invite: accept or decline it here
                                    : controller.room.membership ==
                                          Membership.invite
                                    ? Row(
                                        spacing: 10,
                                        children: [
                                          Expanded(
                                            child: OutlinedButton.icon(
                                              style: OutlinedButton.styleFrom(
                                                padding: const EdgeInsets.all(
                                                  16,
                                                ),
                                                foregroundColor:
                                                    theme.colorScheme.error,
                                              ),
                                              icon: const Icon(
                                                Icons.close_rounded,
                                              ),
                                              onPressed:
                                                  controller.declineInvite,
                                              label: Text(
                                                L10n.of(context).decline,
                                              ),
                                            ),
                                          ),
                                          Expanded(
                                            child: FilledButton.icon(
                                              style: FilledButton.styleFrom(
                                                padding: const EdgeInsets.all(
                                                  16,
                                                ),
                                              ),
                                              icon: const Icon(
                                                Icons.check_rounded,
                                              ),
                                              onPressed: controller.joinChat,
                                              label: Text(
                                                L10n.of(context).accept,
                                              ),
                                            ),
                                          ),
                                        ],
                                      )
                                    : controller.room.canSendDefaultMessages &&
                                          controller.room.membership ==
                                              Membership.join
                                    ? Material(
                                        clipBehavior: Clip.hardEdge,
                                        color:
                                            controller.selectedEvents.isNotEmpty
                                            ? theme
                                                  .colorScheme
                                                  .tertiaryContainer
                                            : Colors.transparent,
                                        borderRadius: BorderRadius.circular(32),
                                        child:
                                            controller.room.isAbandonedDMRoom ==
                                                true
                                            ? Row(
                                                mainAxisAlignment: .spaceEvenly,
                                                children: [
                                                  TextButton.icon(
                                                    style: TextButton.styleFrom(
                                                      padding:
                                                          const EdgeInsets.all(
                                                            16,
                                                          ),
                                                      foregroundColor: theme
                                                          .colorScheme
                                                          .error,
                                                    ),
                                                    icon: const Icon(
                                                      Icons.archive_rounded,
                                                    ),
                                                    onPressed:
                                                        controller.leaveChat,
                                                    label: Text(
                                                      L10n.of(context).leave,
                                                    ),
                                                  ),
                                                  TextButton.icon(
                                                    style: TextButton.styleFrom(
                                                      padding:
                                                          const EdgeInsets.all(
                                                            16,
                                                          ),
                                                    ),
                                                    icon: const Icon(
                                                      Icons.forum_rounded,
                                                    ),
                                                    onPressed:
                                                        controller.recreateChat,
                                                    label: Text(
                                                      L10n.of(
                                                        context,
                                                      ).reopenChat,
                                                    ),
                                                  ),
                                                ],
                                              )
                                            : Column(
                                                mainAxisSize: .min,
                                                children: [
                                                  // Hike-style text stickers
                                                  VibeTextStickerBar(controller),
                                                  // the typing buddy
                                                  // its own layer: Bujji
                                                  // moving doesn't repaint
                                                  // the rest of the chat
                                                  RepaintBoundary(
                                                    child: VibeBuddyBar(
                                                      controller,
                                                    ),
                                                  ),
                                                  KeyedSubtree(
                                                    key: controller.inputRowKey,
                                                    child: ChatInputRow(
                                                      controller,
                                                    ),
                                                  ),
                                                  ChatEmojiPicker(controller),
                                                  // room for the docked chat
                                                  const VibeDockSpace(),
                                                ],
                                              ),
                                      )
                                    : SizedBox.shrink(),
                              ),
                            ),
                            ),
                          ),
                            ],
                          ),
                        ),
                        // back to the newest message: a small round button
                        // right above the send button, in the theme's colours
                        ValueListenableBuilder<double?>(
                          valueListenable: controller.inputBarHeightNotifier,
                          builder: (context, barHeight, _) {
                            final show =
                                controller.showScrollDownButton &&
                                controller.selectedEvents.isEmpty;
                            final cs = theme.colorScheme;
                            return Positioned(
                              right: 17,
                              bottom: (barHeight ?? 72) + 10,
                              child: IgnorePointer(
                                ignoring: !show,
                                child: AnimatedScale(
                                  scale: show ? 1 : 0.6,
                                  duration: const Duration(milliseconds: 180),
                                  curve: Curves.easeOutCubic,
                                  child: AnimatedOpacity(
                                    opacity: show ? 1 : 0,
                                    duration: const Duration(milliseconds: 160),
                                    child: Material(
                                      color: cs.secondaryContainer,
                                      shape: const CircleBorder(),
                                      elevation: 3,
                                      shadowColor: Colors.black38,
                                      clipBehavior: Clip.antiAlias,
                                      child: InkWell(
                                        onTap: controller.scrollDown,
                                        child: SizedBox.square(
                                          dimension: 44,
                                          child: Icon(
                                            Icons.keyboard_arrow_down_rounded,
                                            size: 26,
                                            color: cs.onSecondaryContainer,
                                            semanticLabel: 'Jump to present',
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                        // a reaction you'd miss, with Bujji off
                        BujjiGiftFloat(controller),
                        // photos or files dragged over the chat
                        Positioned.fill(
                          child: VibeDropTray(
                            show: controller.dragging,
                            name: controller.room.getLocalizedDisplayname(),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            )),
            );
          },
        ),
      ),
    );
  }
}

/// The back button shows how many other chats have unread messages.
/// The plain chat view (not selecting, searching or in a thread) shows its
/// bar as a floating pill.
/// The band under the chat's island: messages passing under it blur more
/// and more and fade toward the page colour, strongest at the top.
class _TopVeil extends StatelessWidget {
  const _TopVeil();

  @override
  Widget build(BuildContext context) {
    final surface = Theme.of(context).colorScheme.surface;
    // three soft blurs, each on a shorter band, so the blur grows upwards
    Widget band(double share, double sigma) => Align(
      alignment: Alignment.topCenter,
      child: FractionallySizedBox(
        heightFactor: share,
        widthFactor: 1,
        child: ClipRect(
          child: BackdropFilter(
            filter: ui.ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
            child: const SizedBox.expand(),
          ),
        ),
      ),
    );
    return Stack(
      fit: StackFit.expand,
      children: [
        band(1, 1.5),
        band(.72, 2.5),
        band(.45, 4),
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                surface.withValues(alpha: .82),
                surface.withValues(alpha: .5),
                surface.withValues(alpha: 0),
              ],
              stops: const [0, .55, 1],
            ),
          ),
        ),
      ],
    );
  }
}

bool _pill(ChatController c) =>
    !c.selectMode && !c.searching && c.activeThreadId == null;

class _BackUnread extends StatelessWidget {
  final Room room;
  const _BackUnread(this.room);

  @override
  Widget build(BuildContext context) => StreamBuilder<Object?>(
    stream: room.client.onSync.stream,
    builder: (context, _) {
      final n = room.client.rooms
          .where(
            (r) =>
                r.id != room.id &&
                (r.notificationCount > 0 || r.membership == Membership.invite),
          )
          .length;
      return Badge(
        isLabelVisible: n > 0,
        label: Text(n > 99 ? '99+' : '$n'),
        backgroundColor: const Color(0xFFF23F43),
        textColor: Colors.white,
        offset: const Offset(-6, 6),
        // a round backdrop so it reads over the messages, like the pill
        child: Material(
          color: Theme.of(context).colorScheme.surfaceContainerHigh
              .withValues(alpha: 0.9),
          shape: const CircleBorder(),
          clipBehavior: Clip.antiAlias,
          elevation: 2,
          shadowColor: Colors.black26,
          child: const BackButton(),
        ),
      );
    },
  );
}

/// A thread's name in the bar, with the chat's name below; tap to rename.
class _ThreadTitle extends StatelessWidget {
  final ChatController controller;
  const _ThreadTitle(this.controller);

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final id = controller.activeThreadId!;
    final roomId = controller.room.id;
    return FutureBuilder<Event?>(
      future: controller.room.getEventById(id),
      builder: (context, snap) => ValueListenableBuilder<int>(
        valueListenable: VibeThreads.revision,
        builder: (context, _, _) => InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => VibeThreads.rename(context, roomId, id, snap.data),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                VibeThreads.badge(context),
                const SizedBox(width: 10),
                Flexible(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        VibeThreads.nameOf(roomId, id, snap.data),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        'Thread in ${controller.room.getLocalizedDisplayname()}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          color: cs.onSurfaceVariant,
                        ),
                      ),
                    ],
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

/// The wallpaper is drawn once and reused while messages move over it.
final _wallSnapshot = SnapshotController(allowSnapshotting: true);

/// The page colour behind the text box and below it, fading in over its
/// first few pixels. It's measured from the text box itself, so Bujji's row
/// (and its answers, and sticker suggestions) above it stay see-through.
class _InputBack extends CustomPainter {
  final GlobalKey bar, row;
  final Color color;
  _InputBack({required this.bar, required this.row, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final b = bar.currentContext?.findRenderObject();
    final r = row.currentContext?.findRenderObject();
    var top = size.height * 0.5;
    if (b is RenderBox && r is RenderBox && b.attached && r.attached) {
      top = r.localToGlobal(Offset.zero).dy - b.localToGlobal(Offset.zero).dy;
    }
    top = top.clamp(0.0, size.height);
    const fade = 18.0;
    canvas.drawRect(
      Rect.fromLTRB(0, top, size.width, size.height),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [color.withAlpha(0), color, color],
          stops: [0, (fade / (size.height - top).clamp(fade, double.infinity)), 1],
        ).createShader(Rect.fromLTRB(0, top, size.width, size.height)),
    );
  }

  // it follows the bar's layout, which changes without a rebuild
  @override
  bool shouldRepaint(_InputBack old) => true;
}

/// Searching this chat: one island like the chat's bar, holding the field,
/// "3 of 12", older / newer and close, so it reads over any wallpaper.
class _SearchIsland extends StatelessWidget {
  final ChatController controller;
  const _SearchIsland(this.controller);

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final hits = controller.searchHits;
    final short = controller.searchController.text.trim().length < 2;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Material(
        color: cs.surfaceContainerHigh.withValues(alpha: 0.94),
        shape: const StadiumBorder(),
        clipBehavior: Clip.antiAlias,
        elevation: 3,
        shadowColor: Colors.black38,
        child: Padding(
          padding: const EdgeInsets.all(4),
          child: Row(
            children: [
              const SizedBox(width: 14),
              Icon(Icons.search_rounded, size: 20, color: cs.onSurfaceVariant),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  controller: controller.searchController,
                  autofocus: true,
                  onChanged: controller.onSearchChanged,
                  textInputAction: TextInputAction.search,
                  style: const TextStyle(fontSize: 16),
                  decoration: const InputDecoration(
                    hintText: 'Search this chat',
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    filled: false,
                    isDense: true,
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
              ),
              Text(
                hits.isEmpty
                    ? (short ? '' : 'No results')
                    : '${controller.searchIndex + 1} of ${hits.length}',
                style: TextStyle(
                  fontSize: 13,
                  color: cs.onSurfaceVariant,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              IconButton(
                icon: const Icon(Icons.keyboard_arrow_up_rounded),
                tooltip: 'Older',
                onPressed: hits.isEmpty ? null : () => controller.searchStep(1),
              ),
              IconButton(
                icon: const Icon(Icons.keyboard_arrow_down_rounded),
                tooltip: 'Newer',
                onPressed: hits.isEmpty
                    ? null
                    : () => controller.searchStep(-1),
              ),
              IconButton(
                icon: const Icon(Icons.close_rounded),
                tooltip: 'Close search',
                onPressed: controller.stopSearch,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
