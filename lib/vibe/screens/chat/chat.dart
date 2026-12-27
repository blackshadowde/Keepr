// SPDX-FileCopyrightText: 2019-Present Christian Kußowski
// SPDX-FileCopyrightText: 2019-Present Contributors to FluffyChat
//
// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:vibe/vibe/vibe_thread_layer.dart';
import 'package:vibe/vibe/vibe_event_body.dart';
import 'package:vibe/vibe/vibe_drop.dart';
import 'package:vibe/vibe/vibe_pending_files.dart';
import 'package:vibe/vibe/vibe_pending_preview.dart';
import 'package:vibe/vibe/vibe_quote.dart';
import 'package:vibe/vibe/vibe_threads.dart';
import 'package:vibe/vibe/vibe_chat_dock.dart';
import 'package:vibe/vibe/vibe_strict.dart';
import 'package:vibe/vibe/buddy/bujji.dart';
import 'package:vibe/vibe/buddy/vibe_buddy.dart';
import 'package:vibe/vibe/vibe_pq.dart';
import 'package:vibe/vibe/vibe_typing_style.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart'
    hide Priority;
import 'package:vibe/vibe/vibe_mention_controller.dart';
import 'package:vibe/vibe/vibe_reply_thread.dart';
import 'package:vibe/vibe/vibe_dialog.dart';
import 'package:vibe/vibe/vibe_motion.dart';
import 'dart:async';
import 'dart:io';

import 'package:vibe/vibe/vibe_haptics.dart';
import 'package:collection/collection.dart';
import 'package:desktop_drop/desktop_drop.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:emoji_picker_flutter/emoji_picker_flutter.dart';
import 'package:file_picker/file_picker.dart';
import 'package:vibe/vibe/vibe_effects.dart';
import 'package:vibe/vibe/vibe_media_saver.dart';
import 'package:vibe/vibe/vibe_stable_id.dart';
import 'package:vibe/vibe/vibe_lock.dart';
import 'package:vibe/config/setting_keys.dart';
import 'package:vibe/config/themes.dart';
import 'package:vibe/l10n/l10n.dart';
import 'package:vibe/vibe/screens/chat/chat_view.dart';
import 'package:vibe/vibe/screens/chat/event_info_dialog.dart';
import 'package:vibe/vibe/screens/chat/start_poll_bottom_sheet.dart';
import 'package:vibe/vibe/screens/chat/trust_user_key_dialog.dart';
import 'package:vibe/vibe/screens/chat/utils/web_file_to_x_file.dart';
import 'package:vibe/vibe/vibe_dm_detail.dart';
import 'package:vibe/vibe/vibe_panes.dart';
import 'package:vibe/utils/adaptive_bottom_sheet.dart';
import 'package:vibe/utils/error_reporter.dart';
import 'package:vibe/utils/file_selector.dart';
import 'package:vibe/utils/matrix_sdk_extensions/filtered_timeline_extension.dart';
import 'package:vibe/utils/matrix_sdk_extensions/matrix_locals.dart';
import 'package:vibe/utils/ogg_opus_remuxer.dart';
import 'package:vibe/utils/other_party_can_receive.dart';
import 'package:vibe/utils/platform_infos.dart';
import 'package:vibe/utils/show_scaffold_dialog.dart';
import 'package:vibe/widgets/adaptive_dialogs/show_modal_action_popup.dart';
import 'package:vibe/widgets/adaptive_dialogs/show_ok_cancel_alert_dialog.dart';
import 'package:vibe/widgets/adaptive_dialogs/show_text_input_dialog.dart';
import 'package:vibe/widgets/future_loading_dialog.dart';
import 'package:vibe/widgets/matrix.dart';
import 'package:vibe/widgets/mxc_image.dart';
import 'package:vibe/widgets/share_scaffold_dialog.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:vibe/vibe/vibe_slash.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:vibe/utils/matrix_live_kit_calls/matrix_live_kit_call.dart';
import 'package:image_picker/image_picker.dart';
import 'package:matrix/matrix.dart';
import 'package:mime/mime.dart';
import 'package:pasteboard/pasteboard.dart';
import 'package:scroll_to_index/scroll_to_index.dart';
import 'package:universal_html/universal_html.dart' as web;

import 'package:vibe/utils/account_bundles.dart';
import 'package:vibe/utils/localized_exception_extension.dart';
import 'package:vibe/vibe/buddy/bujji_life.dart';
import 'package:vibe/vibe/vibe_sounds.dart';
import 'package:vibe/vibe/vibe_member_tags.dart';
import 'send_file_dialog.dart';
import 'send_location_dialog.dart';

class ChatPage extends StatelessWidget {
  final String roomId;
  final List<ShareItem>? shareItems;
  final String? eventId;
  final Timeline? timeline;

  const ChatPage({
    super.key,
    required this.roomId,
    this.eventId,
    this.shareItems,
    this.timeline,
  });

  @override
  Widget build(BuildContext context) {
    final room =
        timeline?.room ?? Matrix.of(context).client.getRoomById(RoomId(roomId));
    if (room == null) {
      return Scaffold(
        appBar: AppBar(title: Text(L10n.of(context).oopsSomethingWentWrong)),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Text(L10n.of(context).youAreNoLongerParticipatingInThisChat),
          ),
        ),
      );
    }

    return ChatPageWithRoom(
      key: Key('chat_page_${roomId}_$eventId'),
      room: room,
      shareItems: shareItems,
      eventId: eventId,
      timeline: timeline,
    );
  }
}

class ChatPageWithRoom extends StatefulWidget {
  final Room room;
  final List<ShareItem>? shareItems;
  final String? eventId;
  final Timeline? timeline;

  const ChatPageWithRoom({
    super.key,
    required this.room,
    this.shareItems,
    this.eventId,
    this.timeline,
  });

  @override
  ChatController createState() => ChatController();
}

class ChatController extends State<ChatPageWithRoom>
    with WidgetsBindingObserver {
  Room get room => sendingClient.getRoomById(RoomId(roomId)) ?? widget.room;

  late Client sendingClient;

  Timeline? timeline;

  String? activeThreadId;

  late final Set<String> bigEmojis;

  late final String readMarkerEventId;

  String get roomId => widget.room.id;

  /// The chat's own list and the open thread's each keep their place.
  final AutoScrollController mainScroll = AutoScrollController();
  final AutoScrollController threadScroll = AutoScrollController();
  AutoScrollController get scrollController =>
      activeThreadId == null ? mainScroll : threadScroll;

  /// The open thread has stopped sliding in.
  bool threadSettled = false;

  late final FocusNode inputFocus;

  Timer? typingCoolDown;
  Timer? typingTimeout;
  bool currentlyTyping = false;
  bool dragging = false;

  final GlobalKey inputBarKey = GlobalKey();

  /// The text box row, where the page colour behind the bar begins.
  final GlobalKey inputRowKey = GlobalKey();

  void onDragEntered(_) => setState(() => dragging = true);

  void onDragExited(_) => setState(() => dragging = false);

  Future<void> onDragDone(DropDoneDetails details) =>
      _sendDropped(details.files);

  /// Files dropped on the chat (desktop, or from another app on Android)
  /// wait above the text box; send sends them with the text. Closing the
  /// chat keeps them.
  late final List<XFile> pendingFiles = VibePendingFiles.waitingIn(room);

  Future<void> _sendDropped(List<XFile> files) async {
    if (!mounted) return;
    setState(() {
      dragging = false;
      pendingFiles.addAll(files);
    });
    if (files.isNotEmpty) inputFocus.requestFocus();
  }

  /// The + button: picked files fly out of it into the text box.
  final GlobalKey attachKey = GlobalKey();

  /// Files picked with +: they wait in the text box, each with its ×.
  void addPendingFiles(List<XFile> files) {
    if (!mounted || files.isEmpty) return;
    setState(() => pendingFiles.addAll(files));
    inputFocus.requestFocus();
  }

  /// Tap a waiting file: it opens full screen out of its small picture.
  void openPendingFile(XFile file, Rect? from) {
    inputFocus.unfocus();
    VibePendingPreview.open(
      context,
      files: pendingFiles,
      first: file,
      from: from,
      onRemove: removePendingFile,
      onReplace: (old, edited) {
        final i = pendingFiles.indexOf(old);
        if (i < 0 || !mounted) return;
        VibePendingFiles.settled[edited] = true;
        setState(() => pendingFiles[i] = edited);
      },
      onOptions: pendingFileOptions,
    );
  }

  /// Full quality, view once or hidden. Sent from there, nothing waits any
  /// more.
  Future<void> pendingFileOptions(XFile file) async {
    if (!mounted) return;
    final sent = await showVibeDialog<bool>(
      context: context,
      builder: (c) => SendFileDialog(
        files: List.of(pendingFiles),
        initial: pendingFiles.indexOf(file),
        room: room,
        outerContext: context,
        threadRootEventId: activeThreadId,
        threadLastEventId: threadLastEventId,
      ),
    );
    if (sent == true && mounted) setState(pendingFiles.clear);
  }

  void removePendingFile(XFile file) {
    pendingFiles.remove(file);
    if (mounted) setState(() {});
  }

  bool get canSaveSelectedEvent =>
      selectedEvents.length == 1 &&
      {
        MessageTypes.Video,
        MessageTypes.Image,
        MessageTypes.Sticker,
        MessageTypes.Audio,
        MessageTypes.File,
      }.contains(selectedEvents.single.messageType);

  void saveSelectedEvent(BuildContext context) =>
      VibeMediaSaver.save(context, selectedEvents.single);

  List<Event> selectedEvents = [];

  final Set<String> unfolded = {};

  Event? replyEvent;

  /// The part of [replyEvent] being answered ("Quote part").
  String? replyQuote;

  Event? editEvent;

  bool _scrolledUp = false;

  bool get showScrollDownButton =>
      _scrolledUp || timeline?.allowNewEvent == false;

  bool get selectMode => selectedEvents.isNotEmpty && !_oneOff;

  /// The hold menu works on one message for a moment: no selection bar.
  bool _oneOff = false;

  /// Runs a selection's action on just [event].
  Future<void> withOne(Event event, FutureOr<void> Function() action) async {
    _oneOff = true;
    selectedEvents = [event];
    try {
      await action();
    } finally {
      _oneOff = false;
      selectedEvents = [];
    }
  }

  final int _loadHistoryCount = 100;

  String pendingText = '';

  /// Set by "Send with effect" (long-press send) for the next message.
  VibeEffect? sendEffect;

  bool showEmojiPicker = false;

  String? get threadLastEventId {
    final threadId = activeThreadId;
    if (threadId == null) return null;
    return timeline?.events
        .filterByVisibleInGui(threadId: threadId)
        .firstOrNull
        ?.eventId;
  }

  // ---- search in this chat (results jump through the chat itself)
  bool searching = false;
  final TextEditingController searchController = TextEditingController();
  List<Event> searchHits = [];
  int searchIndex = 0;
  Timer? _searchDebounce;

  void startSearch() => setState(() {
    searching = true;
    searchHits = [];
    searchIndex = 0;
    searchController.clear();
  });

  void stopSearch() {
    _searchDebounce?.cancel();
    setState(() {
      searching = false;
      searchHits = [];
      searchController.clear();
    });
  }

  /// Live while typing: messages and file names that contain the text,
  /// from everything saved on this phone, newest first.
  void onSearchChanged(String q) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 300), () async {
      final text = q.trim().toLowerCase();
      if (text.length < 2) {
        if (mounted) setState(() => searchHits = []);
        return;
      }
      final all = await room.client.database.getEventList(room, limit: 5000);
      if (!mounted || searchController.text.trim().toLowerCase() != text) {
        return;
      }
      final hits = all
          .where(
            (e) =>
                e.type == EventTypes.Message &&
                !e.redacted &&
                VibePq.open(e)
                    .calcUnlocalizedBody(hideReply: true, plaintextBody: true)
                    .toLowerCase()
                    .contains(text),
          )
          .toList();
      setState(() {
        searchHits = hits;
        searchIndex = 0;
      });
      if (hits.isNotEmpty) scrollToEventId(hits.first.eventId);
    });
  }

  /// Older (up) or newer (down) match.
  void searchStep(int delta) {
    if (searchHits.isEmpty) return;
    final i = (searchIndex + delta).clamp(0, searchHits.length - 1);
    if (i == searchIndex) return;
    setState(() => searchIndex = i);
    scrollToEventId(searchHits[i].eventId);
  }

  /// Long-press > Create thread: pinned in the middle pane, opened here.
  Future<void> createThread(Event event) async {
    await VibeThreads.add(room.id, event.eventId);
    enterThread(event.eventId);
  }

  /// Close the open thread for good (after asking).
  Future<void> closeThreadForGood() async {
    final id = activeThreadId;
    if (id == null) return;
    if (await VibeThreads.confirmClose(context, room.id, id) && mounted) {
      closeThread();
    }
  }

  void enterThread(String eventId) {
    VibeThreads.reopen(room.id, eventId);
    setState(() {
      activeThreadId = eventId;
      threadSettled = false;
      _scrolledUp = false;
      selectedEvents.clear();
    });
  }

  void onThreadSettled() {
    if (activeThreadId != null) setState(() => threadSettled = true);
  }

  /// True while an open thread slides out before the chat comes back.
  bool threadClosing = false;

  void closeThread() {
    if (activeThreadId == null || threadClosing) return;
    setState(() => threadClosing = true);
    Future.delayed(VibeThreadLayer.closeTime, () {
      if (!mounted) return;
      setState(() {
        activeThreadId = null;
        // back where the chat was, which may be further up
        _scrolledUp =
            mainScroll.hasClients && mainScroll.position.pixels > _bottomSlack;
        threadClosing = false;
        selectedEvents.clear();
      });
    });
  }

  Future<void> recreateChat() async {
    final room = this.room;
    final userId = room.directChatMatrixID;
    if (userId == null) {
      throw Exception(
        'Try to recreate a room with is not a DM room. This should not be possible from the UI!',
      );
    }
    await showFutureLoadingDialog(
      context: context,
      future: () => room.invite(userId),
    );
  }

  Future<void> leaveChat() async {
    final success = await showFutureLoadingDialog(
      context: context,
      future: room.leave,
    );
    if (!mounted) return;
    if (success.error != null) return;
    context.go('/rooms');
  }

  /// Accept an invite: join, then show the chat.
  Future<void> joinChat() async {
    final success = await showFutureLoadingDialog(
      context: context,
      future: () => room.join(waitForSync: true),
    );
    if (!mounted || success.error != null) return;
    if (room.isSpace) {
      context.go('/rooms?spaceId=${room.id}');
      return;
    }
    setState(() {});
    await _tryLoadTimeline();
  }

  /// Decline an invite, and block whoever sent it if you like.
  Future<void> declineInvite() async {
    final l10n = L10n.of(context);
    final answer = await showOkCancelAlertDialog(
      context: context,
      title: l10n.declineInvitation,
      message: l10n.doYouAlsoWantToBlock,
      cancelLabel: l10n.decline,
      okLabel: l10n.declineAndBlock,
      isDestructive: true,
    );
    if (answer == null || !mounted) return;
    final sender = room
        .getState(EventTypes.RoomMember, room.client.userID!)
        ?.senderId;
    final success = await showFutureLoadingDialog(
      context: context,
      future: () async {
        await room.leave();
        if (answer == OkCancelResult.ok &&
            sender != null &&
            sender != room.client.userID) {
          await room.client.ignoreUser(sender);
        }
      },
    );
    if (!mounted || success.error != null) return;
    context.go('/rooms');
  }

  Future<void> requestHistory([_]) async {
    Logs().v('Requesting history...');
    await timeline?.requestHistory(historyCount: _loadHistoryCount);
  }

  Future<void> requestFuture() async {
    final timeline = this.timeline;
    if (timeline == null) return;
    Logs().v('Requesting future...');

    final mostRecentEvent = timeline.events.filterByVisibleInGui().firstOrNull;

    await timeline.requestFuture(historyCount: _loadHistoryCount);

    if (mostRecentEvent != null) {
      setReadMarker(eventId: mostRecentEvent.eventId);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final index = timeline.events.filterByVisibleInGui().indexOf(
          mostRecentEvent,
        );
        if (index >= 0) {
          scrollController.scrollToIndex(
            index,
            preferPosition: AutoScrollPosition.begin,
          );
        }
      });
    }
  }

  void _updateScrollController() {
    if (!mounted) {
      return;
    }
    if (!scrollController.hasClients) return;
    if (timeline?.allowNewEvent == false ||
        scrollController.position.pixels > _bottomSlack &&
            _scrolledUp == false) {
      setState(() => _scrolledUp = true);
    } else if (scrollController.position.pixels <= _bottomSlack &&
        _scrolledUp == true) {
      setState(() => _scrolledUp = false);
      setReadMarker();
    }
  }

  /// A few pixels away from the newest message still counts as "at the
  /// bottom", otherwise the chat is never marked as read.
  static const double _bottomSlack = 120;

  void _markReadIfAtBottom() {
    if (!mounted || !scrollController.hasClients) return;
    if (scrollController.position.pixels <= _bottomSlack) {
      if (_scrolledUp && timeline?.allowNewEvent != false) {
        setState(() => _scrolledUp = false);
      }
      setReadMarker();
    }
  }

  void _loadDraft() {
    final prefs = Matrix.of(context).store;
    final draft = prefs.getString('draft_$roomId');
    if (draft != null && draft.isNotEmpty) {
      sendController.text = draft;
    }
  }

  Future<void> _shareItems([_]) async {
    final shareItems = widget.shareItems;
    if (shareItems == null || shareItems.isEmpty) return;
    if (!room.otherPartyCanReceiveMessages) {
      final theme = Theme.of(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: theme.colorScheme.errorContainer,
          closeIconColor: theme.colorScheme.onErrorContainer,
          content: Text(
            L10n.of(context).otherPartyNotLoggedIn,
            style: TextStyle(color: theme.colorScheme.onErrorContainer),
          ),
          showCloseIcon: true,
        ),
      );
      return;
    }
    final proceed = await showTrustUserInRoomDialog(context, room);
    if (!mounted || !proceed) return;
    for (final item in shareItems) {
      if (item is FileShareItem) continue;
      if (item is TextShareItem) room.sendTextEvent(item.value);
      if (item is ContentShareItem) room.sendEvent(item.value.copy());
    }
    final files = shareItems
        .whereType<FileShareItem>()
        .map((item) => item.value)
        .toList();
    if (files.isEmpty) return;
    showVibeDialog(
      context: context,
      builder: (c) => SendFileDialog(
        files: files,
        room: room,
        outerContext: context,
        threadRootEventId: activeThreadId,
        threadLastEventId: threadLastEventId,
      ),
    );
  }

  KeyEventResult _customEnterKeyHandling(FocusNode node, KeyEvent evt) {
    if (evt is KeyDownEvent &&
        evt.logicalKey == LogicalKeyboardKey.arrowUp &&
        !PlatformInfos.isMobile &&
        editEvent == null &&
        replyEvent == null &&
        sendController.text.isEmpty) {
      _editLastSentMessage();
      return KeyEventResult.handled;
    }

    if (evt is KeyDownEvent &&
        evt.logicalKey == LogicalKeyboardKey.escape &&
        editEvent != null) {
      _cancelEditWithConfirmation();
      return KeyEventResult.handled;
    }

    if (evt is KeyDownEvent &&
        evt.logicalKey == LogicalKeyboardKey.escape &&
        activeThreadId != null) {
      closeThread();
      return KeyEventResult.handled;
    }

    // a real keyboard's own key (the one on the screen has none) sends too
    final realEnter =
        PlatformInfos.isMobile &&
        (evt.physicalKey == PhysicalKeyboardKey.enter ||
            evt.physicalKey == PhysicalKeyboardKey.numpadEnter);

    if (!HardwareKeyboard.instance.isShiftPressed &&
        evt.logicalKey.keyLabel == 'Enter' &&
        (AppSettings.sendOnEnter.value || realEnter)) {
      if (evt is KeyDownEvent) {
        send();
      }
      return KeyEventResult.handled;
    } else if (evt.logicalKey.keyLabel == 'Enter' && evt is KeyDownEvent) {
      final currentLineNum =
          sendController.text
              .substring(0, sendController.selection.baseOffset)
              .split('\n')
              .length -
          1;
      final currentLine = sendController.text.split('\n')[currentLineNum];

      for (final pattern in [
        '- [ ] ',
        '- [x] ',
        '* [ ] ',
        '* [x] ',
        '- ',
        '* ',
        '+ ',
      ]) {
        if (currentLine.startsWith(pattern)) {
          if (currentLine == pattern) {
            return KeyEventResult.ignored;
          }
          sendController.text += '\n$pattern';
          return KeyEventResult.handled;
        }
      }

      return KeyEventResult.ignored;
    } else {
      return KeyEventResult.ignored;
    }
  }

  /// False while the chat is still sliding in. Work that isn't needed for
  /// the first screenful (pre-building messages beyond the edge, the status
  /// bubble) waits until the slide is done, so opening a chat stays smooth.
  bool routeSettled = false;

  @override
  void initState() {
    // opened from a pinned thread in the middle pane
    activeThreadId = VibeThreads.takeOpen(widget.room.id);
    threadSettled = activeThreadId != null;
    VibeChatDock.opened(widget.room.id);
    // my own typing indicator, for direct chats that don't have it yet
    VibeTypingStyle.shareIn(widget.room);
    // this device's post-quantum key, for direct chats
    VibePq.publishIn(widget.room);
    // groups: ask for the group tags this phone hasn't got yet
    unawaited(VibeMemberTags.askIn(widget.room));
    // they have a typing indicator and you don't: offer yours
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) VibeTypingStyle.offer(context, widget.room);
    });
    // direct chats with strict encryption: the quicker key rhythm
    VibeStrict.upgradeDirect(widget.room);
    // measure the text box (with the docked strip's room under it) once the
    // chat is laid out, and again whenever the dock changes: the room under
    // it doesn't always change size by itself, so the list could sit under
    // the text box
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) updateInputBarHeight();
    });
    VibeChatDock.docked.addListener(_onDockChanged);
    // the chat sliding in gets a light tap (closing has none)
    VibeHaptics.light();
    // photos and videos dragged in from other apps (Android)
    VibeDrop.attach(
      this,
      hover: (on) {
        if (mounted && dragging != on) setState(() => dragging = on);
      },
      drop: _sendDropped,
    );
    // The send / mic button follows the text box whatever changes it (typing,
    // a sticker clearing it, a draft coming back), not only typing.
    sendController.addListener(_syncInputEmpty);
    inputFocus = FocusNode(onKeyEvent: _customEnterKeyHandling);
    Future<void>.delayed(const Duration(milliseconds: 380), () {
      if (mounted) setState(() => routeSettled = true);
    });

    mainScroll.addListener(_updateScrollController);
    threadScroll.addListener(_updateScrollController);
    inputFocus.addListener(_inputFocusListener);

    _loadDraft();
    WidgetsBinding.instance.addPostFrameCallback(_shareItems);
    web.window.addEventListener('paste', _handleClipboardFilePasteWeb);
    super.initState();
    _displayChatDetailsColumn = ValueNotifier(
      AppSettings.displayChatDetailsColumn.value,
    );

    bigEmojis = defaultEmojiSet.fold(
      <String>{},
      (emojis, category) => {
        ...emojis,
        ...(category.emoji.map((emoji) => emoji.emoji)),
      },
    );

    sendingClient = Matrix.of(context).client;
    final lastEventThreadId =
        room.lastEvent?.relationshipType == RelationshipTypes.thread
        ? room.lastEvent?.relationshipEventId
        : null;
    readMarkerEventId = room.hasNewMessages
        ? lastEventThreadId ?? room.fullyRead
        : '';
    WidgetsBinding.instance.addObserver(this);
    _tryLoadTimeline();
  }

  final Set<String> expandedEventIds = {};

  void expandEventsFrom(Event event, bool expand) {
    final events = timeline!.events.filterByVisibleInGui(
      threadId: activeThreadId,
    );
    final start = events.indexOf(event);
    setState(() {
      for (var i = start; i < events.length; i++) {
        final event = events[i];
        if (!event.isCollapsedState) return;
        if (expand) {
          expandedEventIds.add(event.eventId);
        } else {
          expandedEventIds.remove(event.eventId);
        }
      }
    });
  }

  Future<void> _tryLoadTimeline() async {
    final initialEventId = widget.eventId;
    loadTimelineFuture = _getTimeline();
    try {
      await loadTimelineFuture;
      if (!mounted || timeline == null) return;
      // We launched the chat with a given initial event ID:
      if (initialEventId != null) {
        scrollToEventId(initialEventId);
        return;
      }

      var readMarkerEventIndex = readMarkerEventId.isEmpty
          ? -1
          : timeline!.events
                .filterByVisibleInGui(
                  exceptionEventId: readMarkerEventId,
                  threadId: activeThreadId,
                )
                .indexWhere((e) => e.eventId == readMarkerEventId);

      // Read marker is existing but not found in first events. Try a single
      // requestHistory call before opening timeline on event context:
      if (readMarkerEventId.isNotEmpty && readMarkerEventIndex == -1) {
        try {
          await timeline?.requestHistory(historyCount: _loadHistoryCount);
        } catch (e, s) {
          // offline: the chat still opens, with the way up to unread instead
          Logs().w('Unable to request history to find read marker', e, s);
        }
        if (!mounted || timeline == null) return;
        readMarkerEventIndex = timeline!.events
            .filterByVisibleInGui(
              exceptionEventId: readMarkerEventId,
              threadId: activeThreadId,
            )
            .indexWhere((e) => e.eventId == readMarkerEventId);
      }

      if (readMarkerEventIndex > 1) {
        Logs().v('Scroll up to visible event', readMarkerEventId);
        scrollToEventId(readMarkerEventId, highlightEvent: false);
        // If the unread messages already fit on screen, mark them as read.
        Future.delayed(
          const Duration(milliseconds: 900),
          _markReadIfAtBottom,
        );
        return;
      } else if (readMarkerEventId.isNotEmpty && readMarkerEventIndex == -1) {
        _showScrollUpMaterialBanner(readMarkerEventId);
      }

      // Mark room as read on first visit if requirements are fulfilled
      setReadMarker();

      if (!mounted) return;
    } catch (e, s) {
      ErrorReporter(context, 'Unable to load timeline').onErrorCallback(e, s);
      rethrow;
    }
  }

  String? scrollUpBannerEventId;

  void discardScrollUpBannerEventId() => setState(() {
    scrollUpBannerEventId = null;
  });

  void _showScrollUpMaterialBanner(String eventId) => setState(() {
    scrollUpBannerEventId = eventId;
  });

  String? animateInEventId;

  /// One stable id per message for its whole life: the id it had while
  /// sending (transaction id) stays its id after the server confirms it.
  /// So "Sending… → ✓ → ✓✓" only updates the ticks; the message is never
  /// rebuilt from scratch (which replayed its entrance animation).
  String stableId(Event e) => VibeStableId.of(e);

  /// Messages that already played their entrance (never again).
  final Set<String> _animated = {};

  Future<void> _insert(int index) async {
    if (index > 0) return;
    final firstEvent = timeline?.events.firstOrNull;
    if (firstEvent == null) return;
    final eventId = stableId(firstEvent);
    if (!_animated.add(eventId)) return;
    // the sent or received sound for a new message here
    VibeSoundPack.onNewEvent(firstEvent);
    animateInEventId = eventId;
    await Future.delayed(VibeThemes.animationDuration);
    if (animateInEventId == eventId) animateInEventId = null;
  }

  void updateView() {
    if (!mounted) return;
    scrollController.hasClients ? _markReadIfAtBottom() : setReadMarker();
    setState(() {});
  }

  Future<void>? loadTimelineFuture;

  Future<void> _getTimeline({String? eventContextId}) async {
    final matrix = Matrix.of(context);
    await matrix.client.roomsLoading;
    await matrix.client.accountDataLoading;
    if (eventContextId != null &&
        (!eventContextId.isValidMatrixIdStrict() ||
            eventContextId.sigil != '\$')) {
      eventContextId = null;
    }
    try {
      timeline?.cancelSubscriptions();
      timeline =
          widget.timeline ??
          await room.getTimeline(
            onUpdate: updateView,
            onInsert: _insert,
            eventContextId: eventContextId as EventId?,
          );
    } catch (e, s) {
      Logs().w('Unable to load timeline on event ID $eventContextId', e, s);
      if (!mounted) return;
      timeline = await room.getTimeline(onUpdate: updateView);
      if (!mounted) return;
      if (e is TimeoutException || e is IOException) {
        _showScrollUpMaterialBanner(eventContextId!);
      }
    }
    timeline!.requestKeys(onlineKeyBackupOnly: false);
    if (room.markedUnread) room.markUnread(false);

    return;
  }

  String? scrollToEventIdMarker;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    if (!mounted) return;
    setReadMarker();
  }

  /// The event a read marker is being sent for right now.
  String? _setReadMarkerEventId;

  void setReadMarker({String? eventId}) {
    // Do not send read markers when app is not in foreground
    if (WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) {
      return;
    }

    // We only set read marker if we are at the bottom
    if (_scrolledUp) return;

    // Vibe: the "jump to last read" banner no longer blocks read markers.
    // Being at the bottom means the newest messages are on screen.

    // We do not set read marker if timeline is empty
    final timeline = this.timeline;
    if (timeline == null || timeline.events.isEmpty) return;

    // a call ringing here stays unread, so it keeps ringing elsewhere
    if (room.hasActiveMatrixRtcCall &&
        timeline.events.first.type == RtcNotificationContent.eventType) {
      return;
    }

    final setOnLatestEvent = eventId == null;
    eventId ??= timeline.events.firstWhereOrNull((event) {
      // the newest event
      if (event.eventId == room.lastEvent?.eventId) return true;
      if (room.pushRuleState != PushRuleState.notify) {
        return {
              EventTypes.Message,
              EventTypes.Encrypted,
              EventTypes.Sticker,
            }.contains(event.type) &&
            event.eventId.isValidMatrixIdStrict();
      }
      if (room.client.pushruleEvaluator.match(event).notify) return true;
      // the server's push rules saw it still encrypted
      final original = event.originalSource;
      return original != null &&
          room.client.pushruleEvaluator
              .match(Event.fromMatrixEvent(original, room))
              .notify;
    })?.eventId;

    // still unread: the newest event
    if (setOnLatestEvent && (room.hasNewMessages || room.isUnread)) {
      eventId ??=
          room.lastEvent?.eventId ?? timeline.events.firstOrNull?.eventId;
    }

    // There is no event we could place a read marker
    if (eventId == null) return;

    // This is a sending event, we do not set a readmarker yet
    if (eventId.isValidMatrixIdStrict() == false) return;

    // Already sending a read marker for this event (a newer one still goes)
    if (_setReadMarkerEventId == eventId) return;

    // Already set a read marker on this event (and the server agrees)
    if (room.fullyRead == eventId && room.notificationCount == 0) return;

    // Set a readmarker on a specific event, not latest, but room is not unread
    // at all.
    if (setOnLatestEvent &&
        !room.hasNewMessages &&
        room.notificationCount == 0) {
      return;
    }

    Logs().d('Set read marker...', eventId);
    // Vibe: if the request fails (bad connection) it tries again a few
    // times, so this chat doesn't stop sending read markers.
    final sending = _setReadMarkerEventId = eventId;
    // ignore: unawaited_futures
    timeline
        .setReadMarker(
          eventId: EventId(eventId),
          public: AppSettings.sendPublicReadReceipts.value,
        )
        .then((_) => _readMarkerRetries = 0)
        .catchError((Object e, StackTrace st) {
          Logs().w('Unable to set read marker', e, st);
          if (_readMarkerRetries < 5) {
            _readMarkerRetries++;
            Future.delayed(Duration(seconds: 3 * _readMarkerRetries), () {
              if (mounted) _markReadIfAtBottom();
            });
          }
          return 0;
        })
        .whenComplete(() {
          if (_setReadMarkerEventId == sending) _setReadMarkerEventId = null;
        });
  }

  int _readMarkerRetries = 0;

  @override
  void dispose() {
    _searchDebounce?.cancel();
    searchController.dispose();
    VibeDrop.detach(this);
    timeline?.cancelSubscriptions();
    timeline = null;
    _storeInputTimeoutTimer?.cancel();
    typingCoolDown?.cancel();
    typingTimeout?.cancel();
    sendController.dispose();
    mainScroll.dispose();
    threadScroll.dispose();
    inputFocus.removeListener(_inputFocusListener);
    inputFocus.dispose();
    VibeChatDock.docked.removeListener(_onDockChanged);
    inputBarHeightNotifier.dispose();
    inputRowTopNotifier.dispose();
    _displayChatDetailsColumn.dispose();
    web.window.removeEventListener('paste', _handleClipboardFilePasteWeb);
    if (currentlyTyping) room.setTyping(false);
    MxcImage.clearCache(widget.room.id);
    super.dispose();
  }

  TextEditingController sendController = VibeMentionController();

  void setSendingClient(Client c) {
    // first cancel typing with the old sending client
    if (currentlyTyping) {
      // no need to have the setting typing to false be blocking
      typingCoolDown?.cancel();
      typingCoolDown = null;
      room.setTyping(false);
      currentlyTyping = false;
    }
    // then cancel the old timeline
    // fixes bug with read reciepts and quick switching
    loadTimelineFuture = _getTimeline(eventContextId: room.fullyRead).onError(
      ErrorReporter(
        context,
        'Unable to load timeline after changing sending Client',
      ).onErrorCallback,
    );

    // then set the new sending client
    setState(() => sendingClient = c);
  }

  void setActiveClient(Client c) => setState(() {
    Matrix.of(context).setActiveClient(c);
  });

  /// Empties the message box after something else was sent instead of the
  /// text (a sticker): also forgets the saved draft, so the words don't come
  /// back when the chat is opened again.
  void clearInput() {
    _storeInputTimeoutTimer?.cancel();
    Matrix.of(context).store.remove('draft_$roomId');
    sendController.value = const TextEditingValue(
      selection: TextSelection.collapsed(offset: 0),
    );
  }

  Future<void> send() async {
    final proceed = await showTrustUserInRoomDialog(context, room);
    if (!mounted || !proceed) return;
    if (pendingFiles.isNotEmpty) {
      final files = List<XFile>.of(pendingFiles);
      // one file with words: they go together, as its caption
      final words = sendController.text.trim();
      final caption =
          files.length == 1 &&
              words.isNotEmpty &&
              words.length <= 1000 &&
              !words.startsWith('/') &&
              editEvent == null &&
              replyEvent == null &&
              !(VibeBuddy.on && Bujji.forBujji(words) != null)
          ? words
          : null;
      if (caption != null) {
        if (!await VibeBuddy.allowSend(context, caption)) return;
        if (!mounted) return;
        _storeInputTimeoutTimer?.cancel();
        Matrix.of(context).store.remove('draft_$roomId');
        sendController.clear();
      }
      setState(pendingFiles.clear);
      VibeHaptics.light();
      VibePendingFiles.send(
        context,
        room,
        files,
        threadRootEventId: activeThreadId,
        threadLastEventId: threadLastEventId,
        caption: caption,
      );
    }
    if (sendController.text.trim().isEmpty) return;
    // "@bujji …" is for Bujji: answered on this phone, never sent
    final toBujji = VibeBuddy.on ? Bujji.forBujji(sendController.text) : null;
    if (toBujji != null) {
      sendController.clear();
      final reply = await Bujji.handle(
        toBujji,
        roomId: room.id,
        chatName: room.isDirectChat ? room.getLocalizedDisplayname() : null,
      );
      if (!mounted) return;
      if (reply.openChat) {
        await BujjiChatPage.open(context);
      } else {
        VibeBuddy.says.value = reply.text;
      }
      // a Settings page it was asked to open, and the like
      reply.act?.call();
      return;
    }
    // the buddy asks first if it looks like a password or card number
    if (!await VibeBuddy.allowSend(context, sendController.text)) return;
    if (!mounted) return;
    VibeBuddy.sent.value++;
    VibeHaptics.light();
    _storeInputTimeoutTimer?.cancel();
    final prefs = Matrix.of(context).store;
    prefs.remove('draft_$roomId');
    var parseCommands = true;

    final commandMatch = RegExp(r'^\/(\w+)').firstMatch(sendController.text);
    if (commandMatch != null &&
        !sendingClient.commands.keys.contains(commandMatch[1]!.toLowerCase())) {
      final l10n = L10n.of(context);
      final dialogResult = await showOkCancelAlertDialog(
        context: context,
        title: l10n.commandInvalid,
        message: l10n.commandMissing(commandMatch[0]!),
        okLabel: l10n.sendAsText,
        cancelLabel: l10n.cancel,
      );
      if (dialogResult == OkCancelResult.cancel) return;
      parseCommands = false;
    }

    if (currentlyTyping) {
      typingCoolDown?.cancel();
      currentlyTyping = false;
      room.setTyping(false);
    }

    final effect = sendEffect;
    sendEffect = null;
    // effects ride on a plain message, so not in post-quantum chats yet
    if (effect != null &&
        editEvent == null &&
        !sendController.text.startsWith('/') &&
        !VibePq.on(room)) {
      // ignore: unawaited_futures
      VibeEffects.send(
        room,
        _withQuote(sendController.text),
        effect,
        inReplyTo: replyEvent,
        threadRootEventId: activeThreadId,
      );
    } else {
      // ignore: unawaited_futures
      final isCommand = sendController.text.startsWith('/');
      // direct chats where everyone uses Keepr: post-quantum layer
      VibePq.sendText(
            room,
            _withQuote(sendController.text),
            inReplyTo: replyEvent,
            editEventId: editEvent?.eventId,
            parseCommands: parseCommands,
            threadRootEventId: activeThreadId,
          )
          // the server refused or couldn't be reached in time
          .then((id) {
            if (id == null && !isCommand) _sendFailed();
          })
          // a failed send shows as not sent once, with no second error
          .catchError((Object _) {
            _sendFailed();
          });
    }
    sendController.value = TextEditingValue(
      text: pendingText,
      selection: const TextSelection.collapsed(offset: 0),
    );

    setState(() {
      sendController.text = pendingText;
      _inputTextIsEmpty = pendingText.isEmpty;
      replyEvent = null;
      replyQuote = null;
      editEvent = null;
      pendingText = '';
    });
  }

  Future<void> sendFileAction({FileType type = FileType.any}) async {
    final files = await selectFiles(context, allowMultiple: true, type: type);
    if (files.isEmpty) return;
    if (!mounted) return;
    addPendingFiles(files);
  }

  Future<void> sendImageFromClipBoard(Uint8List? image) async {
    if (image == null) return;
    // a pasted picture gets a name and type, so it arrives as a picture
    final mimeType = lookupMimeType('', headerBytes: image) ?? 'image/png';
    final fileName =
        'image_${DateTime.now().millisecondsSinceEpoch}.${extensionFromMime(mimeType) ?? 'png'}';
    await showVibeDialog(
      context: context,
      builder: (c) => SendFileDialog(
        files: [
          XFile.fromData(
            image,
            mimeType: mimeType,
            name: fileName,
            path: fileName,
          ),
        ],
        room: room,
        outerContext: context,
        threadRootEventId: activeThreadId,
        threadLastEventId: threadLastEventId,
      ),
    );
  }

  Future<void> openCameraAction() async {
    inputFocus.unfocus();
    final file = await ImagePicker().pickImage(source: ImageSource.camera);
    if (file == null) return;
    if (!mounted) return;
    addPendingFiles([file]);
  }

  Future<void> _handleClipboardFilePasteWeb(web.Event event) async {
    if (event is! web.ClipboardEvent) return;

    final clipboardFiles = event.clipboardData?.files;
    final length = clipboardFiles?.length ?? 0;
    if (clipboardFiles == null || length < 1) return;

    // Browser will clear clipboardData when we await!
    // We MUST extract the files synchronously first.
    final localFiles = clipboardFiles.toList();

    if (localFiles.isEmpty) return;

    event.preventDefault();
    event.stopPropagation();

    final xFilesResult = await showFutureLoadingDialog(
      context: context,
      future: () async {
        // Convert one after another seems to be more stable
        final xFiles = <XFile>[];
        for (final file in localFiles) {
          xFiles.add(await webToXFile(file));
        }
        return xFiles;
      },
    );
    final xFiles = xFilesResult.result;
    if (xFiles == null || xFiles.isEmpty) return;

    if (!mounted) return;
    showVibeDialog(
      context: context,
      builder: (c) => SendFileDialog(
        files: xFiles,
        room: room,
        outerContext: context,
        threadRootEventId: activeThreadId,
        threadLastEventId: threadLastEventId,
      ),
    );
  }

  Future<void> _handleClipboardImagePaste() async {
    final files = await Pasteboard.files();
    if (files.isNotEmpty) {
      if (!mounted) return;
      await showVibeDialog(
        context: context,
        builder: (c) => SendFileDialog(
          files: files.map(XFile.new).toList(),
          room: room,
          outerContext: context,
          threadRootEventId: activeThreadId,
          threadLastEventId: threadLastEventId,
        ),
      );
      return;
    }
    final image = await Pasteboard.image;
    if (image != null) {
      await sendImageFromClipBoard(image);
      return;
    }
    // No image in clipboard — fall back to pasting text
    final textData = await Clipboard.getData('text/plain');
    if (textData?.text != null) {
      final selection = sendController.selection;
      final text = sendController.text;
      final newText = text.replaceRange(
        selection.start,
        selection.end,
        textData!.text!,
      );
      sendController.value = TextEditingValue(
        text: newText,
        selection: TextSelection.collapsed(
          offset: selection.start + textData.text!.length,
        ),
      );
      onInputBarChanged(sendController.text);
    }
  }

  Future<void> openVideoCameraAction() async {
    inputFocus.unfocus();
    final file = await ImagePicker().pickVideo(
      source: ImageSource.camera,
      maxDuration: const Duration(minutes: 1),
    );
    if (file == null) return;
    if (!mounted) return;
    addPendingFiles([file]);
  }

  Future<void> onVoiceMessageSend(
    String path,
    int duration,
    List<int> waveform,
    String fileName,
  ) async {
    final proceed = await showTrustUserInRoomDialog(context, room);
    if (!mounted || !proceed) return;
    final scaffoldMessenger = ScaffoldMessenger.of(context);
    final audioFile = XFile(path);

    final bytesResult = await showFutureLoadingDialog(
      context: context,
      future: audioFile.readAsBytes,
    );
    var bytes = bytesResult.result;
    if (bytes == null) return;

    // Android writes voice messages in a slightly broken file format that
    // some phones can't play: repackage it (the sound itself is unchanged).
    if (PlatformInfos.isAndroid && fileName.endsWith('.ogg')) {
      bytes = remuxOggOpus(bytes);
    }

    final mimeType = lookupMimeType(fileName, headerBytes: bytes);
    final extension = mimeType == null ? null : extensionFromMime(mimeType);
    if (extension != null) {
      fileName =
          'voice_message_${DateTime.now().millisecondsSinceEpoch}.$extension';
    }

    final file = MatrixAudioFile(
      bytes: bytes,
      name: fileName,
      mimeType: mimeType,
    );

    try {
      await room.sendFileEvent(
        file,
        inReplyTo: replyEvent,
        threadRootEventId: activeThreadId as EventId?,
        extraContent: {
          'info': {...file.info, 'duration': duration},
          'org.matrix.msc3245.voice': {},
          'org.matrix.msc1767.audio': {
            'duration': duration,
            'waveform': waveform,
          },
        },
      );
    } catch (e) {
      if (!mounted) return;
      scaffoldMessenger.showSnackBar(
        SnackBar(content: Text(e.toLocalizedString(context))),
      );
      return;
    }
    setState(() {
      replyEvent = null;
      replyQuote = null;
    });
    return;
  }

  void hideEmojiPicker() {
    setState(() => showEmojiPicker = false);
  }

  void emojiPickerAction() {
    if (showEmojiPicker) {
      inputFocus.requestFocus();
    } else {
      inputFocus.unfocus();
    }
    setState(() => showEmojiPicker = !showEmojiPicker);
  }

  void _inputFocusListener() {
    if (showEmojiPicker && inputFocus.hasFocus) {
      setState(() => showEmojiPicker = false);
    }
  }

  Future<void> sendLocationAction() async {
    // one sheet with the map in it; the map keeps your finger
    await showVibeSheet(
      context: context,
      isScrollControlled: true,
      useRootNavigator: true,
      backgroundColor: Colors.transparent,
      builder: (c) => SendLocationDialog(room: room),
    );
  }

  String _getSelectedEventString() {
    var copyString = '';
    if (selectedEvents.length == 1) {
      return VibePq.open(selectedEvents.first.getDisplayEvent(timeline!)).body;
    }
    for (final event in selectedEvents) {
      if (copyString.isNotEmpty) copyString += '\n\n';
      copyString += VibePq.open(event.getDisplayEvent(timeline!)).body;
    }
    return copyString;
  }

  void copyEventsAction() {
    Clipboard.setData(ClipboardData(text: _getSelectedEventString()));
    BujjiLife.use('copy');
    setState(() {
      showEmojiPicker = false;
      selectedEvents.clear();
    });
  }

  Future<void> reportEventAction() async {
    final event = selectedEvents.single;
    final l10n = L10n.of(context);
    final scaffoldMessenger = ScaffoldMessenger.of(context);
    if (!mounted) return;
    final reason = await showTextInputDialog(
      context: context,
      title: l10n.whyDoYouWantToReportThis,
      okLabel: l10n.ok,
      cancelLabel: l10n.cancel,
      hintText: l10n.reason,
    );
    if (reason == null || reason.isEmpty) return;
    if (!mounted) return;
    final result = await showFutureLoadingDialog(
      context: context,
      future: () => Matrix.of(
        context,
      ).client.reportEvent(event.roomId!, event.eventId, reason: reason),
    );
    if (result.error != null) return;
    if (!mounted) return;
    setState(() {
      showEmojiPicker = false;
      selectedEvents.clear();
    });
    scaffoldMessenger.showSnackBar(
      SnackBar(content: Text(l10n.contentHasBeenReported)),
    );
  }

  Future<void> deleteErrorEventsAction() async {
    try {
      if (selectedEvents.any((event) => event.status != EventStatus.error)) {
        throw Exception(
          'Tried to delete failed to send events but one event is not failed to sent',
        );
      }
      for (final event in selectedEvents) {
        await event.cancelSend();
      }
      setState(selectedEvents.clear);
    } catch (e, s) {
      if (!mounted) return;
      ErrorReporter(
        context,
        'Error while delete error events action',
      ).onErrorCallback(e, s);
    }
  }

  Future<void> redactEventsAction({Event? only}) async {
    // these ones, whatever is picked while they're on their way out
    final going = only != null ? [only] : [...selectedEvents];
    final reasonInput = going.any((event) => event.status.isSent)
        ? await showTextInputDialog(
            context: context,
            title: L10n.of(context).redactMessage,
            message: L10n.of(context).redactMessageDescription,
            isDestructive: true,
            hintText: L10n.of(context).optionalRedactReason,
            maxLength: 255,
            maxLines: 3,
            minLines: 1,
            okLabel: L10n.of(context).remove,
            cancelLabel: L10n.of(context).cancel,
          )
        : null;
    if (reasonInput == null) return;
    final reason = reasonInput.isEmpty ? null : reasonInput;
    if (!mounted) return;
    final slashed = going.map((e) => e.eventId).toList();
    // the bar and the circles go before the message does
    if (only == null) setState(selectedEvents.clear);
    // Bujji sweeps it away, broom in hand until it's gone
    BujjiLife.use('delete');
    BujjiLife.begin('delete', max: const Duration(minutes: 1));
    await VibeSlash.play(context, slashed);
    if (!mounted) return;
    await showFutureLoadingDialog(
      context: context,
      futureWithProgress: (onProgress) async {
        final count = going.length;
        for (final (i, event) in going.indexed) {
          onProgress(i / count);
          if (event.status.isSent) {
            if (event.canRedact) {
              await event.redactEvent(reason: reason);
            } else {
              final client = currentRoomBundle.firstWhere(
                (cl) => going.first.senderId == cl!.userID,
                orElse: () => null,
              );
              if (client == null) {
                return;
              }
              final room = client.getRoomById(RoomId(roomId))!;
              await Event.fromJson(
                event.toJson(),
                room,
              ).redactEvent(reason: reason);
            }
          } else {
            await event.cancelSend();
          }
        }
      },
    );
    BujjiLife.end('delete');
    // the deleted rows now show the planted sword; let them settle first
    Future.delayed(const Duration(milliseconds: 1500), () => VibeSlash.clear(slashed));
    if (!mounted) return;
    setState(() => showEmojiPicker = false);
  }

  List<Client?> get currentRoomBundle {
    final clients = Matrix.of(context).currentBundle!;
    clients.removeWhere((c) => c!.getRoomById(RoomId(roomId)) == null);
    return clients;
  }

  bool get canRedactSelectedEvents {
    if (isArchived) return false;
    final clients = Matrix.of(context).currentBundle;
    for (final event in selectedEvents) {
      if (!event.status.isSent) return false;
      if (event.canRedact == false &&
          !(clients!.any((cl) => event.senderId == cl!.userID))) {
        return false;
      }
    }
    return true;
  }

  bool get canPinSelectedEvents {
    if (isArchived ||
        !room.canChangeStateEvent(EventTypes.RoomPinnedEvents) ||
        selectedEvents.length != 1 ||
        !selectedEvents.single.status.isSent ||
        activeThreadId != null) {
      return false;
    }
    return true;
  }

  bool get canEditSelectedEvents {
    if (isArchived ||
        selectedEvents.length != 1 ||
        !selectedEvents.first.status.isSent) {
      return false;
    }
    return currentRoomBundle.any(
      (cl) => selectedEvents.first.senderId == cl!.userID,
    );
  }

  Future<void> forwardEventsAction() async {
    if (selectedEvents.isEmpty) return;
    final timeline = this.timeline;
    if (timeline == null) return;

    final forwardEvents = List<Event>.from(
      selectedEvents,
    ).map((event) => event.getDisplayEvent(timeline)).toList();

    await showScaffoldDialog(
      context: context,
      builder: (context) => ShareScaffoldDialog(
        items: forwardEvents
            // a forwarded message no longer points at the old chat's reply
            .map(
              (event) => ContentShareItem(
                event.content.copy()..remove('m.relates_to'),
              ),
            )
            .toList(),
      ),
    );
    if (!mounted) return;
    setState(() => selectedEvents.clear());
  }

  void sendAgainAction() {
    final event = selectedEvents.first;
    if (event.status.isError) {
      event.sendAgain();
    }
    final allEditEvents = event
        .aggregatedEvents(timeline!, RelationshipTypes.edit)
        .where((e) => e.status.isError);
    for (final e in allEditEvents) {
      e.sendAgain();
    }
    setState(() => selectedEvents.clear());
  }

  /// Opens [event]'s reply thread in a pane, when it has one (a message
  /// with two or more replies). False when there's no thread.
  bool openReplyThread(Event event) {
    final tl = timeline;
    if (tl == null || editEvent != null || !VibeReplyThread.isThread(event, tl)) {
      return false;
    }
    if (selectedEvents.isNotEmpty) setState(selectedEvents.clear);
    VibeReplyThread.show(
      context,
      room: room,
      timeline: tl,
      replyTo: event,
      bigEmojis: bigEmojis,
      scrollToEventId: scrollToEventId,
      showInfo: (e) => showEventInfo(e),
      threadRootEventId: activeThreadId,
      threadLastEventId: threadLastEventId,
    );
    return true;
  }

  /// Tapping the quoted message above a reply: its thread when there is one,
  /// otherwise jump to the original message as before.
  void onReplyQuoteTap(Event reply, String quotedEventId) {
    if (openReplyThread(reply)) return;
    scrollToEventId(quotedEventId);
  }

  void replyAction({Event? replyTo}) {
    final target = replyTo ?? selectedEvents.first;
    // A message with two or more replies: the whole thread opens in a pane
    if (openReplyThread(target)) return;
    setState(() {
      replyEvent = target;
      replyQuote = null;
      selectedEvents.clear();
    });
    // Open the keyboard after the reply bar has been laid out, so the two
    // animations don't land on the same frame.
    Future.delayed(const Duration(milliseconds: 60), () {
      if (mounted) inputFocus.requestFocus();
    });
  }

  Future<void> scrollToEventId(
    String eventId, {
    bool highlightEvent = true,
    bool timelineReloaded = false,
  }) async {
    if (!mounted || timeline == null) return;
    final foundEvent = timeline!.events.firstWhereOrNull(
      (event) => event.eventId == eventId,
    );

    // a message in a thread: go to the thread's first message
    final threadRootId =
        foundEvent?.relationshipType == RelationshipTypes.thread
        ? foundEvent?.relationshipEventId
        : null;
    if (activeThreadId == null && threadRootId != null) {
      return scrollToEventId(threadRootId, highlightEvent: highlightEvent);
    }

    final eventIndex = foundEvent == null
        ? -1
        : timeline!.events
              .filterByVisibleInGui(
                exceptionEventId: eventId,
                threadId: activeThreadId,
              )
              .indexOf(foundEvent);

    if (eventIndex == -1) {
      // loaded but hidden, or still not there after reloading: stop, instead
      // of reloading forever
      if (foundEvent != null || timelineReloaded) return;
      setState(() {
        timeline = null;
        _scrolledUp = false;
        loadTimelineFuture = _getTimeline(eventContextId: eventId).onError(
          ErrorReporter(
            context,
            'Unable to load timeline after scroll to ID',
          ).onErrorCallback,
        );
      });
      await loadTimelineFuture;
      WidgetsBinding.instance.addPostFrameCallback((timeStamp) {
        scrollToEventId(
          eventId,
          highlightEvent: highlightEvent,
          timelineReloaded: true,
        );
      });
      return;
    }
    if (highlightEvent) {
      setState(() {
        scrollToEventIdMarker = eventId;
      });
    }
    await scrollController.scrollToIndex(
      eventIndex + 1,
      duration: VibeThemes.animationDuration,
      preferPosition: AutoScrollPosition.middle,
    );
    _updateScrollController();
    // the highlight only flashes, then the message looks normal again
    if (highlightEvent) {
      Future.delayed(const Duration(milliseconds: 1800), () {
        if (mounted && scrollToEventIdMarker == eventId) {
          setState(() => scrollToEventIdMarker = null);
        }
      });
    }
  }

  Future<void> scrollDown() async {
    if (!timeline!.allowNewEvent) {
      setState(() {
        timeline = null;
        _scrolledUp = false;
        loadTimelineFuture = _getTimeline().onError(
          ErrorReporter(
            context,
            'Unable to load timeline after scroll down',
          ).onErrorCallback,
        );
      });
      await loadTimelineFuture;
    }
    scrollController.jumpTo(0);
  }

  void onEmojiSelected(_, Emoji? emoji) {
    typeEmoji(emoji);
    onInputBarChanged(sendController.text);
  }

  void typeEmoji(Emoji? emoji) {
    if (emoji == null) return;
    final text = sendController.text;
    final selection = sendController.selection;
    // no cursor in the box yet: add it at the end
    final valid = selection.isValid && selection.start >= 0;
    final start = valid ? selection.start : text.length;
    final end = valid ? selection.end : text.length;
    sendController.value = TextEditingValue(
      text: text.replaceRange(start, end, emoji.emoji),
      selection: TextSelection.collapsed(
        // don't forget an UTF-8 combined emoji might have a length > 1
        offset: start + emoji.emoji.length,
      ),
    );
  }

  void emojiPickerBackspace() {
    sendController
      ..text = sendController.text.characters.skipLast(1).toString()
      ..selection = TextSelection.fromPosition(
        TextPosition(offset: sendController.text.length),
      );
  }

  void clearSelectedEvents() => setState(() {
    selectedEvents.clear();
    showEmojiPicker = false;
  });

  void clearSingleSelectedEvent() {
    if (selectedEvents.length <= 1) {
      clearSelectedEvents();
    }
  }

  void _startEditingEvent(Event event, {bool clearSelection = false}) {
    final timeline = this.timeline;
    if (timeline == null) return;
    BujjiLife.use('edit', event.eventId);

    final client = currentRoomBundle.firstWhere(
      (c) => c?.userID == event.senderId,
      orElse: () => null,
    );
    if (client == null) return;

    setSendingClient(client);
    setState(() {
      pendingText = sendController.text;
      editEvent = event;
      sendController.text = event
          .getDisplayEvent(timeline)
          .vibeBodyFallback(
            MatrixLocals(L10n.of(context)),
            withSenderNamePrefix: false,
            hideReply: true,
          );
      if (clearSelection) selectedEvents.clear();
    });
    inputFocus.requestFocus();
  }

  void editSelectedEventAction() {
    _startEditingEvent(selectedEvents.first, clearSelection: true);
  }

  void _editLastSentMessage() {
    final timeline = this.timeline;
    if (timeline == null) return;

    final events = timeline.events.filterByVisibleInGui(
      threadId: activeThreadId,
    );

    final lastOwnMessage = events.firstWhereOrNull(
      (e) =>
          e.type == EventTypes.Message &&
          e.messageType == MessageTypes.Text &&
          e.status.isSent &&
          !e.redacted &&
          currentRoomBundle.any((c) => c?.userID == e.senderId),
    );

    if (lastOwnMessage == null) return;

    _startEditingEvent(lastOwnMessage);
  }

  Future<void> goToNewRoomAction() async {
    final result = await showFutureLoadingDialog(
      context: context,
      future: () async {
        final users = await room.requestParticipants(
          [Membership.join, Membership.leave],
          true,
          false,
        );
        users.sort((a, b) => a.powerLevel.level.compareTo(b.powerLevel.level));
        final via = users
            .map((user) => user.id.domain)
            .whereType<String>()
            .toSet()
            .take(10)
            .toList();
        return room.client.joinRoom(
          room
              .getState(EventTypes.RoomTombstone)!
              .parsedTombstoneContent
              .replacementRoom,
          via: via,
        );
      },
    );
    if (result.error != null) return;
    if (!mounted) return;
    context.go('/rooms/${result.result!}');

    await showFutureLoadingDialog(context: context, future: room.leave);
  }

  void onSelectMessage(Event event) {
    if (!event.redacted) {
      if (selectedEvents.contains(event)) {
        setState(() => selectedEvents.remove(event));
      } else {
        setState(() => selectedEvents.add(event));
      }
      selectedEvents.sort(
        (a, b) => a.originServerTs.compareTo(b.originServerTs),
      );
    }
  }

  int? findChildIndexCallback(Key key, Map<String, int> thisEventsKeyMap) {
    // this method is called very often. As such, it has to be optimized for speed.
    if (key is! ValueKey) {
      return null;
    }
    final eventId = key.value;
    if (eventId is! String) {
      return null;
    }
    // first fetch the last index the event was at
    final index = thisEventsKeyMap[eventId];
    if (index == null) {
      return null;
    }
    // we need to +1 as 0 is the typing thing at the bottom
    return index + 1;
  }

  void onInputBarSubmitted(String _) {
    send();
    FocusScope.of(context).requestFocus(inputFocus);
  }

  void onAddPopupMenuButtonSelected(AddPopupMenuActions choice) {
    room.client.getConfig();

    switch (choice) {
      case AddPopupMenuActions.image:
        sendFileAction(type: FileType.image);
        return;
      case AddPopupMenuActions.video:
        sendFileAction(type: FileType.video);
        return;
      case AddPopupMenuActions.file:
        sendFileAction();
        return;
      case AddPopupMenuActions.poll:
        showAdaptiveBottomSheet(
          context: context,
          builder: (context) => StartPollBottomSheet(room: room),
        );
        return;
      case AddPopupMenuActions.photoCamera:
        openCameraAction();
        return;
      case AddPopupMenuActions.videoCamera:
        openVideoCameraAction();
        return;
      case AddPopupMenuActions.location:
        sendLocationAction();
        return;
    }
  }

  Future<void> unpinEvent(String eventId) async {
    final response = await showOkCancelAlertDialog(
      context: context,
      title: L10n.of(context).unpin,
      message: L10n.of(context).confirmEventUnpin,
      okLabel: L10n.of(context).unpin,
      cancelLabel: L10n.of(context).cancel,
    );
    if (!mounted) return;
    if (response == OkCancelResult.ok) {
      final events = room.pinnedEventIds
        ..removeWhere((oldEvent) => oldEvent == eventId);
      showFutureLoadingDialog(
        context: context,
        future: () => room.setPinnedEvents(events),
      );
    }
  }

  void pinEvent() {
    final pinnedEventIds = room.pinnedEventIds;
    final selectedEventIds = selectedEvents.map((e) => e.eventId).toSet();
    final unpin =
        selectedEventIds.length == 1 &&
        pinnedEventIds.contains(selectedEventIds.single);
    if (unpin) {
      pinnedEventIds.removeWhere(selectedEventIds.contains);
    } else {
      pinnedEventIds.addAll(selectedEventIds);
      // Bujji taps the pin in, hammer in hand until it's pinned
      BujjiLife.use('pin', selectedEventIds.firstOrNull);
      BujjiLife.begin('pin', max: const Duration(minutes: 1));
    }
    showFutureLoadingDialog(
      context: context,
      future: () => room
          .setPinnedEvents(pinnedEventIds)
          .whenComplete(() => BujjiLife.end('pin')),
    );
  }

  Timer? _storeInputTimeoutTimer;
  static const Duration _storeInputTimeout = Duration(milliseconds: 500);

  /// Height of the floating input bar. A notifier (not setState) so a
  /// resizing input bar only re-lays out the message list, instead of
  /// rebuilding the whole chat screen on every animation frame.
  final ValueNotifier<double?> inputBarHeightNotifier = ValueNotifier(null);

  /// How much of the bar sits above the text box (Bujji's row, stickers):
  /// the list keeps that as room under the newest message, so messages
  /// scroll on behind Bujji instead of stopping above it.
  final ValueNotifier<double> inputRowTopNotifier = ValueNotifier(0);
  double? get inputBarHeight => inputBarHeightNotifier.value;

  void _onDockChanged() {
    // after the room under the text box has grown or shrunk
    Future<void>.delayed(const Duration(milliseconds: 320), () {
      if (mounted) updateInputBarHeight();
    });
  }

  void updateInputBarHeight() {
    RenderBox? renderBox;
    if (inputBarKey.currentContext?.findRenderObject() != null) {
      renderBox = inputBarKey.currentContext!.findRenderObject() as RenderBox;
    }

    final height = renderBox?.size.height ?? 72.0;
    final row = inputRowKey.currentContext?.findRenderObject();
    inputRowTopNotifier.value =
        renderBox != null && renderBox.attached && row is RenderBox && row.attached
        ? row.localToGlobal(Offset.zero, ancestor: renderBox).dy.clamp(0.0, height)
        : 0.0;
    if (height != inputBarHeightNotifier.value) {
      inputBarHeightNotifier.value = height;
    }
  }

  void _syncInputEmpty() {
    if (!mounted) return;
    // never set state in the middle of a build: do it right after
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _syncInputEmpty());
      return;
    }
    final empty = sendController.text.isEmpty;
    if (empty != _inputTextIsEmpty) {
      setState(() => _inputTextIsEmpty = empty);
    }
  }

  void onInputBarChanged(String text) {
    if (_inputTextIsEmpty != text.isEmpty) {
      setState(() {
        _inputTextIsEmpty = text.isEmpty;
      });
    }

    _storeInputTimeoutTimer?.cancel();
    _storeInputTimeoutTimer = Timer(_storeInputTimeout, () async {
      final prefs = Matrix.of(context).store;
      await prefs.setString('draft_$roomId', text);
    });
    if (text.endsWith(' ') && Matrix.of(context).hasComplexBundles) {
      final clients = currentRoomBundle;
      for (final client in clients) {
        final prefix = client!.sendPrefix;
        if ((prefix.isNotEmpty) &&
            text.toLowerCase() == '${prefix.toLowerCase()} ') {
          setSendingClient(client);
          setState(() {
            sendController.clear();
          });
          return;
        }
      }
    }
    if (AppSettings.sendTypingNotifications.value) {
      typingCoolDown?.cancel();
      typingCoolDown = Timer(const Duration(seconds: 2), () {
        if (!mounted) return;
        typingCoolDown = null;
        currentlyTyping = false;
        room.setTyping(false);
      });
      typingTimeout ??= Timer(const Duration(seconds: 30), () {
        typingTimeout = null;
        currentlyTyping = false;
      });
      if (!currentlyTyping) {
        currentlyTyping = true;
        room.setTyping(
          true,
          timeout: const Duration(seconds: 30).inMilliseconds,
        );
      }
    }
  }

  bool _inputTextIsEmpty = true;

  bool get isArchived =>
      {Membership.leave, Membership.ban}.contains(room.membership);

  void showEventInfo([Event? event]) =>
      (event ?? selectedEvents.single).showInfoDialog(
        context,
        timeline: timeline,
      );

  void cancelReplyEventAction() => setState(() {
    if (editEvent != null) {
      sendController.text = pendingText;
      pendingText = '';
    }
    replyEvent = null;
    replyQuote = null;
    editEvent = null;
  });

  /// A message that couldn't be sent: a notification, so it's noticed even
  /// when Keepr is in the background.
  Future<void> _sendFailed() async {
    try {
      await FlutterLocalNotificationsPlugin().show(
        id: 'send_failed_${room.id}'.hashCode,
        title: room.getLocalizedDisplayname(),
        body: 'Message not sent. Open the chat to try again.',
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            'send_failed',
            'Messages not sent',
            importance: Importance.high,
          ),
          iOS: DarwinNotificationDetails(),
        ),
      );
    } catch (_) {}
  }

  /// Select text of [event]: pick the words, then copy them or answer them
  /// as a quote.
  Future<void> quotePartAction(Event event) async {
    final quote = await VibeQuotePicker.pick(
      context,
      event,
      canQuote: room.canSendDefaultMessages,
    );
    if (!mounted || quote == null || quote.isEmpty) return;
    setState(() {
      replyEvent = event;
      replyQuote = quote;
      editEvent = null;
      selectedEvents.clear();
    });
    Future.delayed(const Duration(milliseconds: 60), () {
      if (mounted) inputFocus.requestFocus();
    });
  }

  /// The picked words go above the text as a quote (commands and edits
  /// are sent as they are).
  String _withQuote(String text) {
    final quote = replyQuote;
    if (quote == null || editEvent != null || text.startsWith('/')) {
      return text;
    }
    return VibeQuotePicker.withQuote(quote, text);
  }

  Future<void> _cancelEditWithConfirmation() async {
    final originalText = editEvent!
        .getDisplayEvent(timeline!)
        .vibeBodyFallback(
          MatrixLocals(L10n.of(context)),
          withSenderNamePrefix: false,
          hideReply: true,
        );

    if (sendController.text != originalText) {
      final result = await showOkCancelAlertDialog(
        context: context,
        title: L10n.of(context).areYouSure,
        message: L10n.of(context).discardEdits,
        okLabel: L10n.of(context).ok,
        cancelLabel: L10n.of(context).cancel,
      );
      if (result == OkCancelResult.cancel) return;
    }

    cancelReplyEventAction();
  }

  late final ValueNotifier<bool> _displayChatDetailsColumn;

  /// Open over the chat, on a tablet held upright.
  bool _detailsOver = false;

  /// The chat's details: beside it or over it on a tablet (the same button
  /// closes them), a page of their own on a phone.
  void openDetails() {
    if (VibePanes.of(context) == null) {
      VibeDmDetail.openFromChat(context, room);
    } else {
      toggleDisplayChatDetailsColumn();
    }
  }

  Future<void> toggleDisplayChatDetailsColumn() async {
    if (!VibeThemes.isThreeColumnMode(context)) {
      setState(() => _detailsOver = !_detailsOver);
      return;
    }
    await AppSettings.displayChatDetailsColumn.setItem(
      !_displayChatDetailsColumn.value,
    );
    _displayChatDetailsColumn.value = !_displayChatDetailsColumn.value;
  }

  @override
  Widget build(BuildContext context) {
    return Actions(
      actions: kIsWeb
          ? {}
          : <Type, Action<Intent>>{
              PasteTextIntent: CallbackAction<PasteTextIntent>(
                onInvoke: (PasteTextIntent intent) =>
                    _handleClipboardImagePaste(),
              ),
            },
      child: ValueListenableBuilder<bool>(
        valueListenable: _displayChatDetailsColumn,
        child: VibeLockGate(roomId: roomId, child: ChatView(this)),
        builder: (context, column, chat) => VibeSide(
          open:
              VibePanes.of(context) != null &&
              room.membership == Membership.join &&
              (VibeThemes.isThreeColumnMode(context) ? column : _detailsOver),
          chat: chat!,
          onClose: toggleDisplayChatDetailsColumn,
          side: (_) => Scaffold(
            body: VibeDmDetail(
              room: room,
              settings: true,
              onBack: toggleDisplayChatDetailsColumn,
              onOpenChat: toggleDisplayChatDetailsColumn,
            ),
          ),
        ),
      ),
    );
  }
}

enum AddPopupMenuActions {
  image,
  video,
  file,
  poll,
  photoCamera,
  videoCamera,
  location,
}
