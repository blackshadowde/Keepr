// SPDX-FileCopyrightText: 2019-Present Christian Kußowski
// SPDX-FileCopyrightText: 2019-Present Contributors to FluffyChat
//
// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:vibe/vibe/vibe_profile_cache.dart';
import 'package:vibe/vibe/vibe_classic_home.dart';
import 'package:vibe/vibe/vibe_classic.dart';
import 'package:vibe/vibe/keepr_icons.dart';
import 'package:vibe/vibe/vibe_light.dart';
import 'package:vibe/vibe/buddy/bujji_home.dart';
import 'package:vibe/vibe/vibe_glass.dart';
import 'package:vibe/vibe/screens/chat_list/chat_list.dart';
import 'package:vibe/utils/stream_extension.dart';
import 'package:vibe/vibe/vibe_archive.dart';
import 'package:vibe/vibe/vibe_chat_actions.dart';
import 'package:vibe/vibe/vibe_communities.dart';
import 'package:vibe/vibe/vibe_lock.dart';
import 'package:vibe/vibe/vibe_motion.dart';
import 'package:vibe/vibe/vibe_home_empty.dart';
import 'package:vibe/vibe/vibe_home_filters.dart';
import 'package:vibe/vibe/vibe_dm_detail.dart';
import 'package:vibe/vibe/vibe_dm_pane.dart';
import 'package:vibe/widgets/avatar.dart';
import 'package:vibe/vibe/vibe_groups.dart';
import 'package:vibe/vibe/vibe_start_pane.dart';
import 'package:vibe/vibe/vibe_swipe.dart';
import 'package:vibe/vibe/vibe_haptics.dart';
import 'package:vibe/vibe/vibe_own_profile.dart';
import 'package:vibe/vibe/vibe_panes.dart';
import 'package:vibe/config/themes.dart';
import 'package:vibe/widgets/matrix.dart';
import 'package:vibe/vibe/vibe_live_map.dart';
import 'package:vibe/vibe/buddy/bujji_life.dart';
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:go_router/go_router.dart';
import 'package:matrix/matrix.dart';

/// How far the chat list has scrolled from its top (0 to 1): the space above
/// the home's top line folds away as you scroll, and comes back at the top.
final _homeLift = ValueNotifier<double>(0);

/// Discord-style home: [rail of DM avatars] | [Home list or selected DM].
class VibeHomeView extends StatefulWidget {
  final ChatListController controller;
  const VibeHomeView(this.controller, {super.key});

  @override
  State<VibeHomeView> createState() => _VibeHomeViewState();
}

class _VibeHomeViewState extends State<VibeHomeView> {
  /// The rail's "+" pane (Start something).
  static const _startId = '+start';
  bool _search = false;

  /// The filter picked under the big title.
  VibeHomeFilter _filter = VibeHomeFilters.first;

  void _setFilter(VibeHomeFilter f) {
    if (f == _filter) return;
    // the new list starts at its top, with the big title back
    _homeLift.value = 0;
    setState(() => _filter = f);
  }
  String? selectedId;

  String? _lastOpenedId;

  /// Opens a chat; on a tablet it takes the place of a page beside the list.
  void _openChat(Room room) {
    _lastOpenedId = room.id;
    if (VibeThemes.isColumnMode(context) && selectedId != null) {
      setState(() => selectedId = null);
    }
    widget.controller.onChatTap(room);
  }

  bool _dragging = false;
  double _progress = 0;
  double _width = 400;
  AnimationController? _ctl;
  NavigatorState? _nav;
  GoRouter? _router;
  List<Room> _rooms = const [];

  void _onFilters() {
    if (!mounted) return;
    // the filter you're on was taken out: back to the one Keepr opens with
    setState(() {
      if (!VibeHomeFilters.shown.contains(_filter)) {
        _filter = VibeHomeFilters.first;
      }
    });
  }

  void _onLockChange() {
    if (mounted) setState(() {});
  }

  /// A community was just created or joined: open its pane.
  void _onSelectCommunity() {
    final id = VibeCommunities.select.value;
    if (id == null || !mounted) return;
    VibeCommunities.select.value = null;
    setState(() => selectedId = id);
  }

  /// New chat, asked for on the empty side of a tablet.
  void _onStart() {
    if (mounted) setState(() => selectedId = _startId);
  }

  @override
  void initState() {
    super.initState();
    VibeLock.changes.addListener(_onLockChange);
    VibeHomeFilters.changes.addListener(_onFilters);
    VibeCommunities.select.addListener(_onSelectCommunity);
    VibeNoChat.start.addListener(_onStart);
  }

  @override
  void dispose() {
    VibeLock.changes.removeListener(_onLockChange);
    VibeHomeFilters.changes.removeListener(_onFilters);
    VibeCommunities.select.removeListener(_onSelectCommunity);
    VibeNoChat.start.removeListener(_onStart);
    VibeSwipe.reset();
    VibePanes.put(null);
    super.dispose();
  }

  String? _targetId() {
    final id = selectedId ?? widget.controller.activeChat ?? _lastOpenedId;
    if (id == null) return null;
    for (final r in _rooms) {
      if (r.id == id && r.membership == Membership.join) return id;
    }
    return null;
  }

  void _onRoute(PageRoute<dynamic> route) {
    final c = route.controller;
    if (c == null) return;
    _ctl = c;
    _nav = route.navigator;
    c.stop();
    c.value = _progress;
    _nav?.didStartUserGesture();
    if (!_dragging) _settle(0);
  }

  void _dragUpdate(DragUpdateDetails d) {
    if (!_dragging && selectedId != null && d.delta.dx > 0) {
      _back += d.delta.dx;
      return;
    }
    if (!_dragging) {
      if (_busy || d.delta.dx >= 0) return;
      // the chat is already beside the list
      if (VibeThemes.isColumnMode(context)) return;
      final id = _targetId();
      if (id == null) return;
      _dragging = true;
      _busy = true;
      _progress = 0;
      _ctl = null;
      _nav = null;
      _router = GoRouter.of(context);
      _width = MediaQuery.sizeOf(context).width;
      _lastOpenedId = id;
      VibeSwipe.pending = true;
      VibeSwipe.onRoute = _onRoute;
      _router!.go('/rooms/$id');
    }
    _progress = (_progress - d.delta.dx / _width).clamp(0.0, 1.0);
    _ctl?.value = _progress;
  }

  bool _busy = false;

  /// How far a right swipe has gone on a middle pane.
  double _back = 0;

  void _dragEnd(DragEndDetails d) {
    final back = _back;
    _back = 0;
    if (!_dragging) {
      if (selectedId != null &&
          (back > 80 || (back > 20 && (d.primaryVelocity ?? 0) > 400))) {
        setState(() => selectedId = null);
      }
      return;
    }
    _dragging = false;
    _settle(d.primaryVelocity ?? 0);
  }

  /// Finish the gesture: spring the real route animation open or shut.
  Future<void> _settle(double v) async {
    final c = _ctl;
    if (c == null) {
      // the route has not started yet; _onRoute settles it when it does
      Future<void>.delayed(const Duration(seconds: 2), () {
        if (_ctl == null) {
          VibeSwipe.reset();
          _busy = false;
          _router?.go('/rooms');
        }
      });
      return;
    }
    final commit = v < -500 || (c.value > 0.35 && v < 500);
    try {
      await c.animateWith(
        SpringSimulation(
          SpringDescription.withDampingRatio(
            mass: 1,
            stiffness: 420,
            ratio: 1,
          ),
          c.value,
          commit ? 1.0 : 0.0,
          -v / _width,
        ),
      );
    } catch (_) {}
    _nav?.didStopUserGesture();
    if (!commit) _router?.go('/rooms');
    _ctl = null;
    _nav = null;
    _busy = false;
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final client = Matrix.of(context).client;
    return PopScope(
      canPop: selectedId == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(() => selectedId = null);
      },
      child: _RoomListBuilder(
        key: ValueKey(client.userID.toString()),
        client: client,
        builder: (context) {
          final rooms = VibeChatActions.pinnedFirst(
            client.rooms
                .where(
                  (r) =>
                      !r.isSpace &&
                      !VibeLock.isLocked(r.id) &&
                      !VibeArchive.hidden(r) &&
                      (r.membership == Membership.join ||
                          r.membership == Membership.invite),
                )
                .toList(),
          );
          _rooms = rooms;
          // Communities are listed under Spaces; their channels live inside
          // them, not in the list.
          final spaces = VibeCommunities.joined(client);
          final channels = VibeCommunities.channelIds(client);
          final listRooms = rooms
              .where(
                (r) =>
                    !VibeGroups.isGroup(r) ||
                    r.isFavourite ||
                    r.membership == Membership.invite ||
                    !channels.contains(r.id),
              )
              .toList();
          // the rail: pinned chats and channels (unread ones are cards in the
          // list)
          final quick = <Room>[];
          void add(Room r) {
            if (quick.length < 14 && !quick.contains(r)) quick.add(r);
          }
          final joinedRooms = rooms.where(
            (r) => r.membership == Membership.join,
          );
          bool unread(Room r) => r.notificationCount > 0 || r.markedUnread;
          final chatsUnread = joinedRooms
              .where((r) => !VibeGroups.isGroup(r) && unread(r))
              .length;
          final spacesUnread =
              joinedRooms.where((r) => VibeGroups.isGroup(r) && unread(r)).length;
          for (final r in joinedRooms.where((r) => r.isFavourite)) {
            add(r);
          }
          // someone new: no chats at all (only once the first sync is in,
          // so it never flashes while the list loads)
          final empty =
              client.prevBatch != null && rooms.isEmpty && spaces.isEmpty;
          Room? selected;
          for (final r in [...rooms, ...spaces]) {
            if (r.id == selectedId) selected = r;
          }
          // a person's or space's page, or the + page: over the home, moving
          // like every other page; on a tablet beside it
          final wide = VibeThemes.isColumnMode(context);
          final over = AnimatedSwitcher(
                    duration: _paneTime,
                    layoutBuilder: (current, previous) => Stack(
                      fit: StackFit.expand,
                      children: [...previous, ?current],
                    ),
                    transitionBuilder: (child, a) =>
                        child.key == const ValueKey('none')
                        ? child
                        : _pageOver(VibePageLight(child: child), a),
                    child: selectedId == _startId
                        ? VibeStartPane(
                            key: const ValueKey(_startId),
                            onBack: () => setState(() => selectedId = null),
                          )
                        : selected == null
                        ? const IgnorePointer(
                            key: ValueKey('none'),
                            child: SizedBox.expand(),
                          )
                        : selected.isSpace
                        ? VibeCommunityPane(
                            key: ValueKey(selected.id),
                            space: selected,
                            activeRoomId: controller.activeChat,
                            onBack: () => setState(() => selectedId = null),
                            onOpenRoom: _openChat,
                          )
                        : VibeDmDetail(
                            key: ValueKey(selected.id),
                            room: selected,
                            onBack: () => setState(() => selectedId = null),
                            onOpenChat: () => _openChat(selected!),
                          ),
                  );
          VibePanes.put(wide ? over : null);
          final theme = Theme.of(context);
          return GestureDetector(
            behavior: HitTestBehavior.translucent,
            onHorizontalDragUpdate: _dragUpdate,
            onHorizontalDragEnd: _dragEnd,
            onHorizontalDragCancel: () => _dragEnd(DragEndDetails()),
            child: ColoredBox(
            color: VibeLight.page(
              context,
              theme.colorScheme.surfaceContainerLowest,
            ),
            // always the whole screen: the home underneath takes no room
            // once it's covered, and the page over it went with it (black)
            child: Stack(
              fit: StackFit.expand,
              children: [
                // the home itself: title, filters and chats. It stays as it
                // is under a person's or space's page, and steps back and
                // dims while that page rises over it.
                _HomeUnder(
                  covered:
                      !wide && (selectedId == _startId || selected != null),
                  child: Column(
                    children: [
                      _HomeTop(
                        empty: empty,
                        quick: quick,
                        chatsUnread: chatsUnread,
                        spacesUnread: spacesUnread,
                        filter: _filter,
                        onFilter: _setFilter,
                        onOpenChat: _openChat,
                        onSearch: () => setState(() => _search = !_search),
                        onAdd: () => setState(() => selectedId = _startId),
                        onLongPress: (room) => VibeChatActions.show(
                          context,
                          room,
                          onOpen: () => setState(() => selectedId = room.id),
                        ),
                        onLockedChats: () => VibeLock.openFolder(
                          context,
                          client,
                          controller.onChatTap,
                        ),
                      ),
                      Expanded(
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            // the list's scroll moves the big title up into
                            // the bar
                            NotificationListener<ScrollNotification>(
                              onNotification: (n) {
                                if (n.metrics.axis == Axis.vertical &&
                                    selectedId == null) {
                                  _homeLift.value = (n.metrics.pixels / 96)
                                      .clamp(0.0, 1.0);
                                }
                                return false;
                              },
                              // the title already keeps clear of the status
                              // bar
                              child: MediaQuery.removePadding(
                                context: context,
                                removeTop: true,
                                // glossy glass: a frosted pane
                                child: VibeGlassPane(
                                  frame: false,
                                  child: empty
                                      ? VibeHomeEmpty(
                                          key: const ValueKey('empty'),
                                          onStart: () => setState(
                                            () => selectedId = _startId,
                                          ),
                                        )
                                      : VibeDmPane(
                                          key: const ValueKey('list'),
                                          showSearch: _search,
                                          filter: _filter,
                                          spaces: spaces,
                                          onSpace: (room) => setState(
                                            () => selectedId = room.id,
                                          ),
                                          rooms: listRooms,
                                          activeRoomId: controller.activeChat,
                                          onTap: (room) => setState(
                                            () => selectedId = room.id,
                                          ),
                                          onOpen: _openChat,
                                        ),
                                ),
                              ),
                            ),
                            // no edge under the filters: chats fade into the
                            // page as they scroll up
                            if (VibeLight.page(context, Colors.black).a > 0)
                            Positioned(
                              top: 0,
                              left: 0,
                              right: 0,
                              height: 18,
                              child: IgnorePointer(
                                child: ValueListenableBuilder<double>(
                                  valueListenable: _homeLift,
                                  builder: (context, v, _) => Opacity(
                                    opacity: v,
                                    child: DecoratedBox(
                                      decoration: BoxDecoration(
                                        gradient: LinearGradient(
                                          begin: Alignment.topCenter,
                                          end: Alignment.bottomCenter,
                                          colors: [
                                            theme
                                                .colorScheme
                                                .surfaceContainerLowest,
                                            theme
                                                .colorScheme
                                                .surfaceContainerLowest
                                                .withValues(alpha: 0),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                if (!wide) Positioned.fill(child: over),
              ],
            ),
            ),
          );
        },
      ),
    );
  }
}

/// Rebuilds the home screen only when something it shows changed (order,
/// unread counts, names, pictures, last messages, invites), not on every
/// sync. Keeps animations and scrolling free of needless rebuilds.
class _RoomListBuilder extends StatefulWidget {
  final Client client;
  final WidgetBuilder builder;
  const _RoomListBuilder({
    required this.client,
    required this.builder,
    super.key,
  });

  @override
  State<_RoomListBuilder> createState() => _RoomListBuilderState();
}

class _RoomListBuilderState extends State<_RoomListBuilder> {
  StreamSubscription? _sub;
  int _sig = 0;

  int _signature() {
    var h = widget.client.rooms.length;
    for (final r in widget.client.rooms) {
      h = Object.hash(
        h,
        r.id,
        r.membership,
        r.notificationCount,
        r.highlightCount,
        r.isFavourite,
        VibeArchive.isArchived(r),
        r.lastEvent?.eventId,
        r.lastEvent?.status,
        r.lastEvent?.body,
        r.avatar,
        r.getLocalizedDisplayname(),
        r.isUnreadOrInvited,
        r.joinRules,
        r.isSpace ? r.spaceChildren.length : 0,
      );
    }
    return h;
  }

  @override
  void initState() {
    super.initState();
    _sig = _signature();
    _sub = widget.client.onSync.stream
        .where((s) => s.hasRoomUpdate)
        .rateLimit(const Duration(milliseconds: 500))
        .listen((_) {
          final sig = _signature();
          if (sig == _sig || !mounted) return;
          _sig = sig;
          setState(() {});
        });
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  @override
  // the home keeps the Music app's sizes even with large system text
  Widget build(BuildContext context) => MediaQuery.withClampedTextScaling(
    maxScaleFactor: 1,
    child: Builder(builder: widget.builder),
  );
}


/// The top of the home screen: "Chats" with search and new chat, then the
/// communities as tiles (Direct first, + last).
class _HomeTop extends StatelessWidget {
  /// No chats yet: no filters until the first one.
  final bool empty;

  /// Pinned, unread and recent chats for the rail.
  final List<Room> quick;

  /// Unread direct chats, and unread groups / channels / communities.
  final int chatsUnread;
  final int spacesUnread;
  final VibeHomeFilter filter;
  final ValueChanged<VibeHomeFilter> onFilter;
  final void Function(Room room) onOpenChat;
  final VoidCallback onSearch;
  final VoidCallback onAdd;
  final void Function(Room room) onLongPress;
  final VoidCallback onLockedChats;
  const _HomeTop({
    required this.empty,
    required this.quick,
    required this.chatsUnread,
    required this.spacesUnread,
    required this.filter,
    required this.onFilter,
    required this.onOpenChat,
    required this.onSearch,
    required this.onAdd,
    required this.onLongPress,
    required this.onLockedChats,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    Widget tile({required Widget child, Color? color, VoidCallback? onTap, VoidCallback? onHold, bool dot = false, String? label}) =>
        Padding(
          padding: const EdgeInsets.only(right: 10),
          child: Semantics(
            label: label,
            button: true,
            child: GestureDetector(
              onTap: onTap,
              onLongPress: onHold,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    clipBehavior: Clip.antiAlias,
                    decoration: BoxDecoration(
                      color: color ?? VibeLight.card(context, cs.surfaceContainerHigh),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    alignment: Alignment.center,
                    child: child,
                  ),
                  if (dot)
                    Positioned(
                      top: -2,
                      right: -2,
                      child: Container(
                        width: 12,
                        height: 12,
                        decoration: BoxDecoration(
                          color: cs.primary,
                          shape: BoxShape.circle,
                          border: Border.all(color: cs.surfaceContainerLowest, width: 2),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
    // Material: the app's font and colours for the title (without it Flutter
    // shows its red, underlined fallback text)
    return Material(
      type: MaterialType.transparency,
      child: SafeArea(
      bottom: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // three dots (your profile), search, new chat; the big "Chats"
          // (hold it for locked chats), then the filters
          if (VibeClassic.on)
            VibePlainTitle(
              words: 'Chats',
              picture: BujjiSpot(
                id: 'tour.profile',
                child: VibeOwnProfileBuilder(
                  client: Matrix.of(context).client,
                  builder: (context, me) => Avatar(
                    mxContent: me?.avatarUrl,
                    name:
                        me?.displayName ??
                        Matrix.of(context).client.userID?.localpart,
                    size: 32,
                    client: Matrix.of(context).client,
                  ),
                ),
              ),
              onMe: () => VibeOwnProfile.show(
                context,
                Matrix.of(context).client,
              ),
              onSearch: onSearch,
              onAdd: onAdd,
              onHold: onLockedChats,
            )
          else
          _BigTop(onHold: onLockedChats, onSearch: onSearch, onAdd: onAdd),
          // the filters come in with the first chat
          AnimatedSize(
            duration: const Duration(milliseconds: 360),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: empty
                ? const SizedBox(width: double.infinity)
                : VibeClassic.on
                ? VibePlainTabs(
                    filter: filter,
                    fresh: chatsUnread + spacesUnread,
                    onPick: onFilter,
                  )
                : _Filters(
                    filter: filter,
                    unread: chatsUnread + spacesUnread,
                    onFilter: onFilter,
                  ),
          ),
          const SizedBox(height: 4),
          // sharing your live location (or a check-in): who with, Stop
          const VibeLiveBar(),
          // birthdays and reminders Bujji has for today
          const BujjiToday(),
          // pinned chats as pictures, when there are any
          // (classic: they are the first rows)
          if (quick.isNotEmpty && !VibeClassic.on)
            SizedBox(
              height: 56,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(16, 4, 10, 4),
                children: [
                  for (final r in quick)
                    tile(
                      label: r.getLocalizedDisplayname(),
                      onTap: () => onOpenChat(r),
                      onHold: () => onLongPress(r),
                      dot: r.notificationCount > 0 || r.markedUnread,
                      color: Colors.transparent,
                      child: Avatar(
                        mxContent: r.avatar,
                        name: r.getLocalizedDisplayname(),
                        size: 48,
                        client: r.client,
                        presenceUserId: r.directChatMatrixID,
                        hideOffline: true,
                      ),
                    ),
                ],
              ),
            ),
          const SizedBox(height: 4),
        ],
      ),
      ),
    );
  }
}

/// The top of home: three dots (your profile), search and new chat; a big
/// "Chats" under them that moves up into the bar as the list scrolls.
class _BigTop extends StatelessWidget {
  final VoidCallback onHold;
  final VoidCallback onSearch;
  final VoidCallback onAdd;
  const _BigTop({
    required this.onHold,
    required this.onSearch,
    required this.onAdd,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final client = Matrix.of(context).client;
    // round buttons squeeze a little under the finger
    Widget round(
      IconData icon,
      String tip,
      Color bg,
      Color fg,
      VoidCallback onTap, {
      bool glow = false,
    }) => Tooltip(
      message: tip,
      child: VibePressable(
        scale: 0.9,
        child: DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            boxShadow: glow
                ? [
                    BoxShadow(
                      color: bg.withValues(alpha: 0.35),
                      blurRadius: 10,
                      offset: const Offset(0, 3),
                    ),
                  ]
                : const [],
          ),
          child: Material(
            color: bg,
            shape: const CircleBorder(),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onTap,
              child: SizedBox.square(
                dimension: 44,
                child: Icon(icon, color: fg),
              ),
            ),
          ),
        ),
      ),
    );
    final title = TextStyle(fontWeight: FontWeight.w700, color: cs.onSurface);
    final big = title.copyWith(fontSize: 40, height: 1, letterSpacing: -0.4);
    return LayoutBuilder(
      builder: (context, box) => ValueListenableBuilder<double>(
        valueListenable: _homeLift,
        builder: (context, v, _) {
          // one title that shrinks and glides into the middle of the bar as
          // the list scrolls (and back), instead of two that crossfade
          final e = Curves.easeInOut.transform(v);
          final tp = TextPainter(
            text: TextSpan(text: 'Chats', style: big),
            maxLines: 1,
            textDirection: Directionality.of(context),
          )..layout();
          final w = tp.width, h = tp.height;
          tp.dispose();
          const small = 19 / 40;
          final s = 1 + (small - 1) * e;
          final x = 20 + ((box.maxWidth - w * small) / 2 - 20) * e;
          // under the buttons (8 + 44 + 16), then in the middle of their row
          final y = 68 + (8 + 22 - h * small / 2 - 68) * e;
          return Stack(
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                    child:
Row(
              children: [
                // three dots: your profile page
                BujjiSpot(
                  id: 'tour.profile',
                  child: round(
                    KeeprIcons.more_horiz,
                    'Your profile',
                    VibeLight.card(context, cs.surfaceContainerHigh),
                    cs.onSurface,
                    () => VibeOwnProfile.show(context, client),
                  ),
                ),
                const Spacer(),
                round(
                  KeeprIcons.search,
                  'Search',
                  VibeLight.card(context, cs.surfaceContainerHigh),
                  cs.onSurface,
                  onSearch,
                ),
                const SizedBox(width: 10),
                round(
                  KeeprIcons.add,
                  'New chat',
                  cs.primary,
                  cs.onPrimary,
                  onAdd,
                  glow: true,
                ),
              ],
            ),
                  ),
                  // the room the big title takes folds as it rises
                  SizedBox(height: 64 * (1 - e)),
                  // a little room under the bar once the title has gone
                  SizedBox(height: 10 * v),
                ],
              ),
              // hold it for locked chats
              Positioned(
                left: x,
                top: y,
                width: w * s,
                height: h * s,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onLongPress: onHold,
                  child: FittedBox(
                    alignment: Alignment.topLeft,
                    child: Text('Chats', maxLines: 1, style: big),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// All, Unread, Groups, Direct and Spaces under the title: the picked one
/// filled in the theme's soft colour; the row slides sideways.
class _Filters extends StatelessWidget {
  final VibeHomeFilter filter;
  final int unread;
  final ValueChanged<VibeHomeFilter> onFilter;
  const _Filters({
    required this.filter,
    required this.unread,
    required this.onFilter,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return SizedBox(
      height: 40,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        children: [
          for (final f in VibeHomeFilters.shown)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Builder(
                builder: (chip) {
                  final on = f == filter;
                  final n = f == VibeHomeFilter.unread ? unread : 0;
                  return VibePressable(
                    scale: 0.94,
                    child: Material(
                      color: on
                          ? cs.primaryContainer
                          : VibeLight.card(context, cs.surfaceContainerHigh),
                      shape: const StadiumBorder(),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        // hold: move, remove, add back, pick the default
                        onLongPress: () {
                          VibeHaptics.medium();
                          VibeHomeFilters.edit(context);
                        },
                        onTap: () {
                          VibeHaptics.selection();
                          onFilter(f);
                          // a filter half off the edge slides into view
                          Scrollable.ensureVisible(
                            chip,
                            alignment: 0.5,
                            duration: const Duration(milliseconds: 280),
                            curve: Curves.easeOutCubic,
                          );
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                VibeHomeFilters.label(f),
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: on
                                      ? FontWeight.w600
                                      : FontWeight.w600,
                                  color: on
                                      ? cs.onPrimaryContainer
                                      : cs.onSurfaceVariant,
                                ),
                              ),
                              if (n > 0) ...[
                                const SizedBox(width: 6),
                                Container(
                                  constraints: const BoxConstraints(
                                    minWidth: 18,
                                  ),
                                  height: 18,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 5,
                                  ),
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: on
                                        ? cs.onPrimaryContainer
                                        : cs.primary,
                                    borderRadius: BorderRadius.circular(9),
                                  ),
                                  child: Text(
                                    n > 99 ? '99+' : '$n',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: on
                                          ? cs.primaryContainer
                                          : cs.onPrimary,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          // the same choices, for who doesn't think of holding one
          Tooltip(
            message: 'Edit filters',
            child: Material(
              color: VibeLight.card(context, cs.surfaceContainerHigh),
              shape: const CircleBorder(),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => VibeHomeFilters.edit(context),
                child: SizedBox.square(
                  dimension: 40,
                  child: Icon(
                    KeeprIcons.tune,
                    size: 19,
                    color: cs.onSurfaceVariant,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Rises over the home from the bottom, as every page does.
Widget _pageOver(Widget child, Animation<double> a) => AnimatedBuilder(
  animation: a,
  child: RepaintBoundary(child: child),
  builder: (context, child) => VibeRising(t: vibeRiseT(a), child: child!),
);

const _paneTime = Duration(milliseconds: 460);

/// The home under a page rising over it: it steps back a little and dims,
/// and comes back the same way. Fully covered, it isn't drawn at all.
class _HomeUnder extends StatefulWidget {
  final bool covered;
  final Widget child;
  const _HomeUnder({required this.covered, required this.child});

  @override
  State<_HomeUnder> createState() => _HomeUnderState();
}

class _HomeUnderState extends State<_HomeUnder>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: _paneTime,
    value: widget.covered ? 1 : 0,
  );

  @override
  void didUpdateWidget(_HomeUnder old) {
    super.didUpdateWidget(old);
    if (old.covered == widget.covered) return;
    widget.covered ? _c.forward() : _c.reverse();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _c,
    child: RepaintBoundary(child: widget.child),
    builder: (context, child) {
      final gone = _c.isCompleted;
      return Offstage(
        offstage: gone,
        child: TickerMode(
          enabled: !gone,
          child: IgnorePointer(
            ignoring: widget.covered,
            child: VibeSteppedBack(t: vibeRiseT(_c), child: child!),
          ),
        ),
      );
    },
  );
}
