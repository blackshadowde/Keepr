// SPDX-License-Identifier: AGPL-3.0-or-later

// The home screen on the new engine: the same look and the same choices as
// today's home (docs/keepr-rust.md, step 2).
import 'dart:async';

import 'package:cross_file/cross_file.dart';
import 'package:flutter/material.dart';

import 'package:vibe/vibe/keepr_icons.dart';
import 'package:vibe/vibe/vibe_light.dart';
import 'package:vibe/core/core_account.dart';
import 'package:vibe/core/core_chats.dart';
import 'package:vibe/vibe/chat/core_chat.dart';
import 'package:vibe/vibe/chat/core_dock.dart';
import 'package:vibe/vibe/home/core_chat_sheet.dart';
import 'package:vibe/vibe/buddy/bujji.dart' show Bujji;
import 'package:vibe/vibe/buddy/bujji_home.dart' show BujjiToday;
import 'package:vibe/vibe/chat/core_forward.dart';
import 'package:vibe/vibe/chat/core_notices.dart';
import 'package:vibe/vibe/chat/core_share_in.dart';
import 'package:vibe/vibe/home/core_dot.dart';
import 'package:vibe/vibe/home/core_home_rows.dart';
import 'package:vibe/vibe/home/core_me.dart';
import 'package:vibe/vibe/home/core_panes.dart';
import 'package:vibe/vibe/home/core_parts.dart';
import 'package:vibe/vibe/home/core_recovery.dart';
import 'package:vibe/vibe/home/core_settings.dart';
import 'package:vibe/vibe/home/core_space.dart';
import 'package:vibe/vibe/home/core_start.dart';
import 'package:vibe/vibe/home/core_unlock.dart';
import 'package:vibe/vibe/vibe_dm_pane.dart' show VibeHomeFilter;
import 'package:vibe/vibe/vibe_haptics.dart';
import 'package:vibe/vibe/vibe_home_filters.dart';
import 'package:vibe/vibe/vibe_live_map.dart' show VibeLiveBar;
import 'package:vibe/vibe/vibe_lock.dart';
import 'package:vibe/vibe/vibe_motion.dart';
import 'package:vibe/vibe/vibe_settings_style.dart';
import 'package:vibe/vibe/vibe_swipe.dart';
import 'package:vibe/vibe/vibe_classic.dart';

/// Opens a chat; a locked one asks for the phone's unlock first.
void openCoreChat(BuildContext context, CoreAccount account, CoreChat chat) {
  _last[account.id] = chat.id;
  if (!(CorePanes.of(context)?.wide ?? false) && CoreDock.go(context, chat.id)) {
    return;
  }
  openCorePage(
    context,
    (_) => _chatPage(account, chat),
    id: chat.id,
    full: true,
  );
}

Widget _chatPage(CoreAccount account, CoreChat chat) => VibeLockGate(
  roomId: chat.id,
  child: CoreChatPage(account: account, chat: chat),
);

/// A chat that came up under a finger: it's in place already, and closes like
/// any other.
class _InPlace extends MaterialPageRoute<void> {
  _InPlace({required super.builder});

  @override
  Duration get transitionDuration => Duration.zero;
}

/// The chat each account had open last: swiping left on the home opens it
/// again.
final _last = <String, String>{};

/// Opens a chat that was just made or joined, as soon as it's in the list.
Future<void> openCoreChatId(
  BuildContext context,
  CoreAccount account,
  String id, {
  bool space = false,
}) async {
  final list = space ? account.spaces : account.chats;
  CoreChat? find() => list.all.where((c) => c.id == id).firstOrNull;
  var chat = find();
  if (chat == null) {
    await list.changes
        .firstWhere((_) => find() != null)
        .timeout(const Duration(seconds: 20))
        .then((_) {}, onError: (_) {});
    chat = find();
  }
  if (!context.mounted) return;
  // slow connection: it shows up by itself in the list later
  if (chat == null) return;
  space
      ? CoreSpacePage.open(context, account, chat)
      : openCoreChat(context, account, chat);
}

class VibeCoreHome extends StatefulWidget {
  final CoreAccount account;

  /// How the new engine does, for comparing. In the sheet behind the dots.
  final Widget numbers;
  final VoidCallback onSignOut;
  const VibeCoreHome({
    required this.account,
    required this.numbers,
    required this.onSignOut,
    super.key,
  });

  @override
  State<VibeCoreHome> createState() => _VibeCoreHomeState();
}

class _VibeCoreHomeState extends State<VibeCoreHome>
    with SingleTickerProviderStateMixin {
  /// How far the list has scrolled: the big title moves into the bar.
  final _lift = ValueNotifier<double>(0);
  final _words = TextEditingController();
  final _opened = <String>{};
  final _heard = <StreamSubscription<Object?>>[];
  Timer? _soon;
  bool _search = false;
  VibeHomeFilter _filter = VibeHomeFilters.first;

  /// Open beside the list (tablets).
  String? _picked;

  // which side the next filter's list comes from
  double _side = 1;

  CoreAccount get _account => widget.account;

  @override
  void initState() {
    super.initState();
    _heard.addAll([
      _account.chats.changes.listen((_) => _redraw()),
      _account.spaces.changes.listen((_) => _redraw()),
      _account.inside.changes.listen((_) => _redraw()),
      _account.keys.changes.listen((_) => _redraw()),
      _account.syncs.listen((_) => _redraw()),
    ]);
    unawaited(Bujji.load());
    // a tapped notification may be waiting for the home
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      CoreNotices.opener = _fromNotice;
      CoreShareIn.take = _shared;
    });
    VibeLock.changes.addListener(_redraw);
    VibeHomeFilters.changes.addListener(_onFilters);
  }

  @override
  void dispose() {
    for (final h in _heard) {
      h.cancel();
    }
    _soon?.cancel();
    if (CoreNotices.opener == _fromNotice) CoreNotices.opener = null;
    if (CoreShareIn.take == _shared) CoreShareIn.take = null;
    VibeLock.changes.removeListener(_redraw);
    VibeHomeFilters.changes.removeListener(_onFilters);
    _coming?.remove();
    _coming?.dispose();
    _rise.dispose();
    _lift.dispose();
    _words.dispose();
    super.dispose();
  }

  /// Many changes at once (catching up after a while) draw once.
  void _redraw() => _soon ??= Timer(const Duration(milliseconds: 80), () {
    _soon = null;
    if (mounted) setState(() {});
  });

  void _onFilters() {
    if (!mounted) return;
    setState(() {
      if (!VibeHomeFilters.shown.contains(_filter)) {
        _filter = VibeHomeFilters.first;
      }
    });
  }

  void _pick(VibeHomeFilter f) {
    if (f == _filter) return;
    final all = VibeHomeFilters.shown;
    _lift.value = 0;
    setState(() {
      _side = all.indexOf(f) > all.indexOf(_filter) ? 1 : -1;
      _filter = f;
    });
  }

  void _open(CoreChat chat) => openCoreChat(context, _account, chat);

  /// Another app shared something: pick a chat, and it waits in its text box.
  Future<void> _shared(List<XFile> files, String words) async {
    final home = ModalRoute.of(context);
    if (home != null) Navigator.of(context).popUntil((r) => r == home);
    final chat = await showCoreShareTo(context, _account);
    if (chat == null || !mounted) return;
    // a chat that was open has kept its own words by now
    await Future<void>.delayed(const Duration(milliseconds: 500));
    if (!mounted) return;
    await CoreShareIn.leave(_account, chat, files, words);
    if (mounted) _open(chat);
  }

  void _fromNotice(String id) {
    // whatever lies over the home goes first
    final home = ModalRoute.of(context);
    if (home != null) Navigator.of(context).popUntil((r) => r == home);
    unawaited(openCoreChatId(context, _account, id));
  }

  // ---- swiping left: the chat you had open last comes up with the finger ----

  /// How far up it is.
  late final _rise = AnimationController(vsync: this);

  /// It lies over the home until it's in place; then it's a page like any
  /// other. (A page opened while a finger is down would lose the finger.)
  OverlayEntry? _coming;
  bool _pulling = false;
  CoreChat? _next;
  Widget? _nextPage;

  CoreChat? _lastChat() {
    final id = _last[_account.id];
    // a chat that was locked since stays behind the title
    if (id == null || VibeLock.isLocked(id)) return null;
    return _account.chats.all
        .where((c) => c.id == id && !c.invited)
        .firstOrNull;
  }

  void _pull(DragUpdateDetails d) {
    final by = -d.delta.dx / MediaQuery.sizeOf(context).width;
    if (_pulling) {
      _rise.value += by;
      return;
    }
    // beside the list it's open already
    if (by <= 0 || _coming != null || (CorePanes.of(context)?.wide ?? false)) {
      return;
    }
    final chat = _next = _lastChat();
    if (chat == null) return;
    _pulling = true;
    final page = _nextPage = KeyedSubtree(
      key: GlobalKey(),
      child: _chatPage(_account, chat),
    );
    final coming = _coming = OverlayEntry(
      builder: (_) => AnimatedBuilder(
        animation: _rise,
        builder: (_, child) => VibeRising(t: _rise.value, child: child!),
        child: VibePageLight(child: page),
      ),
    );
    Overlay.of(context).insert(coming);
    _rise.value = by;
  }

  /// Let go: on up when it's far or fast enough, else back down.
  Future<void> _let(double speed) async {
    final coming = _coming, page = _nextPage;
    if (!_pulling || coming == null || page == null) return;
    _pulling = false;
    final up = speed < -500 || (_rise.value > .35 && speed < 500);
    final width = MediaQuery.sizeOf(context).width;
    await _rise.animateWith(
      vibeSpringFrom(_rise.value, up ? 1 : 0, -speed / width),
    );
    if (!mounted) return;
    if (up) {
      if (CoreDock.docked.value == _next?.id) CoreDock.close();
      unawaited(Navigator.of(context).push(_InPlace(builder: (_) => page)));
    }
    coming
      ..remove()
      ..dispose();
    _coming = _nextPage = null;
    _rise.value = 0;
  }

  void _openSpace(CoreChat space) =>
      CoreSpacePage.open(context, _account, space);

  void _hold(CoreChat chat) =>
      CoreChatSheet.show(context, _account, chat, onOpen: () => _open(chat));

  void _add() => CoreStartPage.open(context, _account);

  /// Settings are in the list's place (tablets).
  bool _settings = false;

  void _me() {
    if (!(CorePanes.of(context)?.wide ?? false)) {
      // your profile, with the settings on it
      return CoreMePage.open(context, _account, onSettings: _toSettings);
    }
    setState(() => _settings = true);
    CoreSettingsList.first(context, _account);
  }

  void _shutSettings() {
    setState(() => _settings = false);
    CorePanes.of(context)?.shutSettings();
  }

  void _toSettings(BuildContext from) {
    final home = ModalRoute.of(context);
    Navigator.of(from).push(
    MaterialPageRoute<void>(
      builder: (page) => CoreSettingsList(
        account: _account,
        numbers: widget.numbers,
        onClose: () => Navigator.pop(page),
        onSignOut: () {
          Navigator.of(page).popUntil((r) => r == home || r.isFirst);
          widget.onSignOut();
        },
      ),
    ),
    );
  }

  /// The home as it was drawn last. Under an open chat it stays that way, and
  /// catches up when you come back.
  Widget? _drawn;
  ThemeData? _drawnIn;

  // it steps back a little while the last chat comes up over it
  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _rise,
    builder: (_, child) => VibeSteppedBack(t: _rise.value, child: child!),
    child: _still(context),
  );

  Widget _still(BuildContext context) {
    final theme = Theme.of(context);
    final drawn = _drawn;
    final front = ModalRoute.isCurrentOf(context) ?? true;
    if (!front &&
        drawn != null &&
        identical(theme, _drawnIn) &&
        !(CorePanes.of(context)?.wide ?? false)) {
      return drawn;
    }
    _drawnIn = theme;
    return _drawn = _draw(context);
  }

  Widget _draw(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final panes = CorePanes.of(context);
    _picked = panes?.picked;
    if (_settings && (panes?.wide ?? false)) {
      return CoreSettingsList(
        account: _account,
        numbers: widget.numbers,
        onClose: _shutSettings,
        onSignOut: widget.onSignOut,
      );
    }
    final chats = [
      for (final c in _account.chats.all)
        if (!c.hidden && !VibeLock.isLocked(c.id)) c,
    ];
    final spaces = _account.spaces.all;
    // chats of a space are on its page, not in the list
    final inside = _account.inside.all;
    final list = [
      for (final c in chats)
        if (c.direct || c.pinned || c.invited || !inside.contains(c.id)) c,
    ];
    final pinned = [
      for (final c in chats)
        if (c.pinned && !c.invited) c,
    ];
    final fresh = chats.where((c) => !c.invited && c.fresh).length;
    // only once the server answered, so it never flashes while loading
    final empty =
        _account.sync == CoreSync.online &&
        _account.chats.all.isEmpty &&
        spaces.isEmpty;
    return Scaffold(
      backgroundColor: VibeLight.page(context, cs.surfaceContainerLowest),
      // the home keeps its sizes with large system text
      body: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1,
        child: GestureDetector(
          behavior: HitTestBehavior.translucent,
          onHorizontalDragUpdate: _pull,
          onHorizontalDragEnd: (d) => unawaited(_let(d.primaryVelocity ?? 0)),
          onHorizontalDragCancel: () => unawaited(_let(0)),
          child: SafeArea(
          bottom: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              (VibeClassic.on ? _PlainTitle.new : _Title.new)(
                account: _account,
                lift: _lift,
                words: switch (_account.sync) {
                  CoreSync.offline => 'Waiting for connection',
                  CoreSync.stopped => 'Not connected',
                  _ => 'Chats',
                },
                onMe: _me,
                onSearch: () => setState(() {
                  _search = !_search;
                  if (!_search) _words.clear();
                }),
                onAdd: _add,
                onHold: () => CoreChatSheet.locked(context, _account, _open),
              ),
              AnimatedSize(
                duration: const Duration(milliseconds: 360),
                curve: Curves.easeOutCubic,
                alignment: Alignment.topCenter,
                child: empty
                    ? const SizedBox(width: double.infinity)
                    : _Filters(filter: _filter, fresh: fresh, onPick: _pick),
              ),
              // sharing your live location: who with, and Stop
              VibeLiveBar(
                onOpen: (id) =>
                    unawaited(openCoreChatId(context, _account, id)),
              ),
              // classic: pinned ones are the first rows
              if (pinned.isNotEmpty && !VibeClassic.on) _pins(pinned),
              BujjiToday(
                onChat: (id) =>
                    unawaited(openCoreChatId(context, _account, id)),
              ),
              if (_search) _field(cs),
              SizedBox(height: VibeClassic.on ? 4 : 8),
              Expanded(
                child: empty
                    ? CoreHomeEmpty(account: _account)
                    : NotificationListener<ScrollNotification>(
                        onNotification: (n) {
                          if (n.metrics.axis == Axis.vertical) {
                            _lift.value = (n.metrics.pixels / 96).clamp(0, 1);
                          }
                          return false;
                        },
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 420),
                          reverseDuration: const Duration(milliseconds: 220),
                          layoutBuilder: (current, previous) => Stack(
                            fit: StackFit.expand,
                            children: [...previous, ?current],
                          ),
                          transitionBuilder: _slide,
                          child: KeyedSubtree(
                            key: ValueKey(_filter),
                            child: _list(list, spaces),
                          ),
                        ),
                      ),
              ),
              // the chat you left, one tap away
              CoreDockEdge(account: _account, on: !(panes?.wide ?? false)),
            ],
          ),
        ),
        ),
      ),
    );
  }

  /// One filter to the next: the old list drifts off, the new one glides in
  /// from the side of the filter you picked.
  Widget _slide(Widget child, Animation<double> a) {
    final coming = child.key == ValueKey(_filter);
    return FadeTransition(
      opacity: CurvedAnimation(
        parent: a,
        curve: coming
            ? const Interval(.2, 1, curve: Curves.easeOut)
            : const Interval(.55, 1, curve: Curves.easeIn),
      ),
      child: SlideTransition(
        position:
            Tween(
              begin: Offset((coming ? .12 : -.08) * _side, 0),
              end: Offset.zero,
            ).animate(
              CurvedAnimation(
                parent: a,
                curve: coming
                    ? const Cubic(.05, .7, .1, 1)
                    : Curves.easeInCubic,
              ),
            ),
        child: child,
      ),
    );
  }

  Widget _field(ColorScheme cs) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
    child: TextField(
      controller: _words,
      autofocus: true,
      onChanged: (_) => setState(() {}),
      decoration: InputDecoration(
        hintText: 'Find a chat',
        prefixIcon: const Icon(KeeprIcons.search),
        filled: true,
        fillColor: VibeLight.card(context, cs.surfaceContainerHigh),
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(vertical: 12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(22),
          borderSide: BorderSide.none,
        ),
      ),
    ),
  );

  /// Pinned chats as pictures in a row.
  Widget _pins(List<CoreChat> pinned) => SizedBox(
    height: 64,
    child: ListView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(16, 12, 10, 4),
      children: [
        for (final c in pinned)
          Padding(
            key: ValueKey(c.id),
            padding: const EdgeInsets.only(right: 10),
            child: Semantics(
              button: true,
              label: c.name,
              child: GestureDetector(
                onTap: () => _open(c),
                onLongPress: () => _hold(c),
                onSecondaryTap: () => _hold(c),
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    CoreOnlineDot(
                      account: _account,
                      person: c.direct ? c.person : null,
                      ring: Theme.of(context).colorScheme.surfaceContainerLowest,
                      child: CorePicture(
                        account: _account,
                        url: c.picture,
                        name: c.name,
                        size: 48,
                      ),
                    ),
                    if (c.fresh)
                      const Positioned(
                        top: -2,
                        right: -2,
                        child: CoreCount(0, dot: true),
                      ),
                  ],
                ),
              ),
            ),
          ),
      ],
    ),
  );

  Widget _list(List<CoreChat> all, List<CoreChat> allSpaces) {
    final q = _words.text.trim().toLowerCase();
    bool named(CoreChat c) => q.isEmpty || c.name.toLowerCase().contains(q);
    final some = [
      for (final c in all)
        if (named(c) &&
            switch (_filter) {
              VibeHomeFilter.all => true,
              VibeHomeFilter.unread => c.fresh || c.invited,
              VibeHomeFilter.groups => !c.direct,
              VibeHomeFilter.direct => c.direct,
              VibeHomeFilter.spaces => false,
            })
          c,
    ];
    final onSpaces = _filter == VibeHomeFilter.spaces;
    final spaces = onSpaces ? allSpaces.where(named).toList() : <CoreChat>[];
    final invites = some.where((c) => c.invited).toList();
    final mine = some.where((c) => !c.invited);
    // new messages are cards on top; the pinned ones have their own row,
    // unless you're searching. Classic: one plain list, pinned first
    final plain = VibeClassic.on;
    final cards = q.isEmpty && !plain
        ? mine.where((c) => c.fresh).toList()
        : <CoreChat>[];
    final rest = plain
        ? [...mine.where((c) => c.pinned), ...mine.where((c) => !c.pinned)]
        : q.isEmpty
        ? mine.where((c) => !c.fresh && !c.pinned).toList()
        : mine.toList();
    final folded = cards.length > 5;
    final rows = <(String, Widget Function())>[
      if (_account.keys.locked && q.isEmpty)
        ('unlock', () => CoreUnlockRow(_account)),
      if (invites.isNotEmpty)
        ('invites', () => const VibeSectionLabel('Invites')),
      for (final c in invites)
        ('i${c.id}', () => CoreInviteRow(
          account: _account,
          chat: c,
          onIn: () => _open(c),
        )),
      if (onSpaces && spaces.isEmpty)
        ('none', () => _note(
          q.isEmpty
              ? 'No spaces yet. Start one with the + button.'
              : 'No space by that name.',
        )),
      if (!onSpaces && some.isEmpty)
        ('none', () => _note(
          q.isNotEmpty
              ? 'No chat by that name.'
              : _filter == VibeHomeFilter.unread
              ? 'All read.'
              : 'Nothing here yet.',
        )),
      for (final s in spaces)
        ('s${s.id}', () => VibePressable(
          scale: .97,
          child: CoreChatRow(
            account: _account,
            chat: s,
            picked: s.id == _picked,
            line: s.invited
                ? 'Invited by ${s.from ?? 'someone'}'
                : coreMembers(s.members),
            onTap: () => _openSpace(s),
            onHold: s.invited
                ? null
                : () => CoreChatSheet.show(
                    context,
                    _account,
                    s,
                    space: true,
                    onOpen: () => _openSpace(s),
                  ),
          ),
        )),
      for (final c in cards)
        ('f${c.id}', () => CoreFreshCard(
          account: _account,
          chat: c,
          foldable: folded,
          open: !folded || _opened.contains(c.id),
          onToggle: () => setState(() {
            if (!_opened.remove(c.id)) _opened.add(c.id);
          }),
          onTap: () => _open(c),
          onHold: () => _hold(c),
        )),
      for (final c in rest)
        ('c${c.id}', () => VibePressable(
          scale: .97,
          child: CoreChatRow(
            account: _account,
            chat: c,
            picked: c.id == _picked,
            onTap: () => _open(c),
            onHold: () => _hold(c),
          ),
        )),
      if (!onSpaces) ('archive', _archiveRow),
    ];
    return ListView.builder(
      padding: EdgeInsets.only(
        bottom: 20 + MediaQuery.paddingOf(context).bottom,
      ),
      itemCount: rows.length,
      // a row that moves keeps what's typed in it
      findChildIndexCallback: (key) {
        final i = key is ValueKey<String>
            ? rows.indexWhere((r) => r.$1 == key.value)
            : -1;
        return i < 0 ? null : i;
      },
      itemBuilder: (context, i) => VibeStagger(
        key: ValueKey(rows[i].$1),
        index: i,
        child: rows[i].$2(),
      ),
    );
  }

  Widget _note(String words) => Padding(
    padding: const EdgeInsets.fromLTRB(32, 28, 32, 16),
    child: Text(
      words,
      textAlign: TextAlign.center,
      style: TextStyle(
        fontSize: 14.5,
        color: Theme.of(context).colorScheme.onSurfaceVariant,
      ),
    ),
  );

  Widget _archiveRow() {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: EdgeInsets.all(VibeClassic.on ? 0 : 10),
      child: VibePressable(
        child: Material(
          color: VibeClassic.on
              ? Colors.transparent
              : VibeLight.card(context, cs.surfaceContainerLow),
          shape: VibeClassic.on ? null : const StadiumBorder(),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => CoreChatSheet.archive(context, _account, _open),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              child: Row(
                children: [
                  Icon(
                    KeeprIcons.archive,
                    size: 20,
                    color: cs.onSurfaceVariant,
                  ),
                  const SizedBox(width: 14),
                  const Expanded(
                    child: Text(
                      'Archived chats',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Icon(
                    KeeprIcons.chevron_right,
                    color: cs.onSurfaceVariant,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Three dots, search and +, with the big title under them that shrinks into
/// the middle of the bar as the list scrolls.
class _Title extends StatelessWidget {
  final CoreAccount account;
  final ValueNotifier<double> lift;
  final String words;
  final VoidCallback onMe;
  final VoidCallback onSearch;
  final VoidCallback onAdd;

  /// Holding the title: locked chats.
  final VoidCallback onHold;
  const _Title({
    required this.account,
    required this.lift,
    required this.words,
    required this.onMe,
    required this.onSearch,
    required this.onAdd,
    required this.onHold,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    Widget button(IconData icon, String tip, VoidCallback onTap, bool main) =>
        Tooltip(
          message: tip,
          child: VibePressable(
            scale: .9,
            child: Material(
              color: main
                  ? cs.primary
                  : VibeLight.card(context, cs.surfaceContainerHigh),
              shape: const CircleBorder(),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: onTap,
                child: SizedBox.square(
                  dimension: 44,
                  child: Icon(icon, color: main ? cs.onPrimary : cs.onSurface),
                ),
              ),
            ),
          ),
        );
    final buttons = Row(
      children: [
        button(KeeprIcons.more_horiz, 'More', onMe, false),
        const Spacer(),
        button(KeeprIcons.search, 'Search', onSearch, false),
        const SizedBox(width: 10),
        button(KeeprIcons.add, 'New chat', onAdd, true),
      ],
    );
    // a longer line (waiting for connection) is smaller, so it fits
    final size = words.length > 12 ? 26.0 : 40.0;
    final style = TextStyle(
      fontSize: size,
      height: 1,
      letterSpacing: -.4,
      fontWeight: FontWeight.w700,
      color: cs.onSurface,
    );
    return LayoutBuilder(
      builder: (context, box) {
        final font = DefaultTextStyle.of(context).style.merge(style);
        final tp = TextPainter(
          text: TextSpan(text: words, style: font),
          maxLines: 1,
          textDirection: Directionality.of(context),
        )..layout();
        final w = tp.width, h = tp.height;
        tp.dispose();
        // in the bar it stays between the buttons
        final room = box.maxWidth - 2 * (16 + 44 + 10 + 44 + 8);
        final fit = 19 / size;
        final small = w * fit > room ? room / w : fit;
        return ValueListenableBuilder(
          valueListenable: lift,
          builder: (context, v, _) {
            final e = Curves.easeInOut.transform(v);
            final s = 1 + (small - 1) * e;
            final x = 20 + ((box.maxWidth - w * small) / 2 - 20) * e;
            final y = 68 + (30 - h * small / 2 - 68) * e;
            return Stack(
              children: [
                Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                      child: buttons,
                    ),
                    SizedBox(height: 64 * (1 - e) + 10 * e),
                  ],
                ),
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
                      child: Text(words, maxLines: 1, style: style),
                    ),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }
}

/// Classic: the title with search, + and your own picture beside it.
class _PlainTitle extends StatelessWidget {
  final CoreAccount account;
  final ValueNotifier<double> lift;
  final String words;
  final VoidCallback onMe;
  final VoidCallback onSearch;
  final VoidCallback onAdd;
  final VoidCallback onHold;
  const _PlainTitle({
    required this.account,
    required this.lift,
    required this.words,
    required this.onMe,
    required this.onSearch,
    required this.onAdd,
    required this.onHold,
  });

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 6, 14, 2),
    child: SizedBox(
      height: 52,
      child: Row(
        children: [
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onLongPress: onHold,
              child: Text(
                words,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: words.length > 12 ? 20 : 30,
                  height: 1.1,
                  letterSpacing: -.3,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
          IconButton(
            tooltip: 'Search',
            onPressed: onSearch,
            icon: const Icon(KeeprIcons.search),
          ),
          IconButton(
            tooltip: 'New chat',
            onPressed: onAdd,
            icon: const Icon(KeeprIcons.add),
          ),
          IconButton(
            tooltip: 'More',
            onPressed: onMe,
            icon: CoreMyPicture(account: account, size: 32),
          ),
        ],
      ),
    ),
  );
}

/// The filters under the title; hold one to change them.
class _Filters extends StatelessWidget {
  final VibeHomeFilter filter;
  final int fresh;
  final ValueChanged<VibeHomeFilter> onPick;
  const _Filters({
    required this.filter,
    required this.fresh,
    required this.onPick,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    if (VibeClassic.on) return _tabs(context, cs);
    return SizedBox(
      height: 40,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        children: [
          for (final f in VibeHomeFilters.shown)
            Padding(
              key: ValueKey(f),
              padding: const EdgeInsets.only(right: 8),
              child: Builder(builder: (chip) => _chip(chip, cs, f)),
            ),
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

  /// Classic: words with a line under the picked one.
  Widget _tabs(BuildContext context, ColorScheme cs) => Container(
    height: 42,
    width: double.infinity,
    decoration: BoxDecoration(
      border: Border(bottom: BorderSide(color: cs.outlineVariant, width: .8)),
    ),
    child: ListView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      children: [
        for (final f in VibeHomeFilters.shown)
          Semantics(
            key: ValueKey(f),
            selected: f == filter,
            child: InkWell(
              onLongPress: () {
                VibeHaptics.medium();
                VibeHomeFilters.edit(context);
              },
              onTap: () {
                VibeHaptics.selection();
                onPick(f);
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutCubic,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    border: Border(
                      bottom: BorderSide(
                        width: 2.5,
                        color: f == filter
                            ? cs.primary
                            : cs.primary.withValues(alpha: 0),
                      ),
                    ),
                  ),
                  child: Text(
                    f == VibeHomeFilter.unread && fresh > 0
                        ? '${VibeHomeFilters.label(f)} $fresh'
                        : VibeHomeFilters.label(f),
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: f == filter
                          ? FontWeight.w600
                          : FontWeight.w500,
                      color: f == filter ? cs.primary : cs.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );

  Widget _chip(BuildContext context, ColorScheme cs, VibeHomeFilter f) {
    final on = f == filter;
    final n = f == VibeHomeFilter.unread ? fresh : 0;
    final ink = on ? cs.onPrimaryContainer : cs.onSurfaceVariant;
    return Semantics(
      selected: on,
      child: VibePressable(
        scale: .94,
        child: Material(
          color: on
              ? cs.primaryContainer
              : VibeLight.card(context, cs.surfaceContainerHigh),
          shape: const StadiumBorder(),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onLongPress: () {
              VibeHaptics.medium();
              VibeHomeFilters.edit(context);
            },
            onTap: () {
              VibeHaptics.selection();
              onPick(f);
              // half off the edge: it slides into view
              Scrollable.ensureVisible(
                context,
                alignment: .5,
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
                      fontWeight: FontWeight.w600,
                      color: ink,
                    ),
                  ),
                  if (n > 0) ...[const SizedBox(width: 6), CoreCount(n)],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
