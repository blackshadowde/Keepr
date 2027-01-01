// SPDX-License-Identifier: AGPL-3.0-or-later

// A chat (or one thread of it) on the new engine.
import 'dart:async';
import 'dart:math' as math;

import 'package:cross_file/cross_file.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:scroll_to_index/scroll_to_index.dart';

import 'package:vibe/vibe/keepr_icons.dart';
import 'package:vibe/config/setting_keys.dart';
import 'package:vibe/core/core_account.dart';
import 'package:vibe/core/core_chats.dart';
import 'package:vibe/core/core_messages.dart';
import 'package:vibe/core/core_room.dart';
import 'package:vibe/core/core_words.dart';
import 'package:vibe/vibe/buddy/bujji_gift_float.dart';
import 'package:vibe/vibe/buddy/bujji_gifts.dart';
import 'package:vibe/vibe/buddy/bujji_life.dart';
import 'package:vibe/vibe/buddy/vibe_buddy.dart';
import 'package:vibe/vibe/buddy/vibe_buddy_bar.dart';
import 'package:vibe/vibe/chat/core_buddy.dart';
import 'package:vibe/vibe/chat/core_chat_panes.dart';
import 'package:vibe/vibe/chat/core_chat_top.dart';
import 'package:vibe/vibe/chat/core_forward.dart';
import 'package:vibe/vibe/chat/core_media.dart';
import 'package:vibe/vibe/chat/core_message_row.dart';
import 'package:vibe/vibe/chat/core_notices.dart';
import 'package:vibe/vibe/chat/core_warm.dart';
import 'package:vibe/vibe/chat/core_once.dart' show CoreHidden;
import 'package:vibe/vibe/chat/core_peek.dart';
import 'package:vibe/vibe/chat/core_pq.dart';
import 'package:vibe/vibe/chat/core_shared.dart';
import 'package:vibe/vibe/chat/core_side.dart';
import 'package:vibe/vibe/chat/core_text_box.dart';
import 'package:vibe/vibe/chat/core_typing.dart';
import 'package:vibe/vibe/chat/core_upkeep.dart';
import 'package:vibe/vibe/chat/core_viewer.dart';
import 'package:vibe/vibe/chat/core_wall.dart';
import 'package:vibe/utils/platform_infos.dart';
import 'package:vibe/vibe/call/core_call_page.dart' show CoreCallStrip;
import 'package:vibe/vibe/chat/core_call.dart';
import 'package:vibe/vibe/chat/core_dock.dart';
import 'package:vibe/vibe/home/core_home.dart' show openCoreChat;
import 'package:vibe/vibe/home/core_chat_sheet.dart';
import 'package:vibe/vibe/home/core_group.dart';
import 'package:vibe/vibe/home/core_panes.dart';
import 'package:vibe/vibe/home/core_parts.dart';
import 'package:vibe/vibe/home/core_style.dart' show CoreChatSettingsPage;
import 'package:vibe/vibe/vibe_chat_header.dart';
import 'package:vibe/vibe/vibe_dialog.dart';
import 'package:vibe/vibe/vibe_disappearing.dart';
import 'package:vibe/vibe/vibe_effects.dart';
import 'package:vibe/vibe/vibe_entrance.dart';
import 'package:vibe/vibe/vibe_glyphs.dart';
import 'package:vibe/vibe/vibe_haptics.dart';
import 'package:vibe/vibe/vibe_hot_words.dart';
import 'package:vibe/vibe/vibe_date_pill.dart';
import 'package:vibe/vibe/vibe_message.dart' show VibeDateDivider;
import 'package:vibe/vibe/vibe_pq.dart';
import 'package:vibe/vibe/vibe_quote.dart';
import 'package:vibe/vibe/vibe_send_later.dart';
import 'package:vibe/vibe/vibe_panes.dart' show VibePanes;
import 'package:vibe/vibe/vibe_drop.dart';
import 'package:vibe/vibe/vibe_drop_menu.dart';
import 'package:vibe/vibe/vibe_drop_tray.dart';
import 'package:vibe/vibe/vibe_emoji_sheet.dart';
import 'package:vibe/vibe/vibe_slash.dart';
import 'package:vibe/vibe/vibe_sounds.dart';
import 'package:vibe/vibe/vibe_starred.dart';
import 'package:vibe/vibe/vibe_typing_style.dart' show VibeTypingStyle;
import 'package:vibe/vibe/vibe_view_once.dart' show VibeViewOnce;

class CoreChatPage extends StatefulWidget {
  final CoreAccount account;
  final CoreChat chat;

  /// Only this thread: the id of its first message.
  final String? thread;

  /// Set when it's a thread beside its chat (tablets).
  final VoidCallback? onClose;
  const CoreChatPage({
    required this.account,
    required this.chat,
    this.thread,
    this.onClose,
    super.key,
  });

  @override
  State<CoreChatPage> createState() => _CoreChatPageState();
}

class _CoreChatPageState extends State<CoreChatPage>
    with WidgetsBindingObserver, SingleTickerProviderStateMixin {
  final _scroll = AutoScrollController();
  final _widths = <String, ValueNotifier<double>>{};
  final _heard = <StreamSubscription<Object?>>[];
  final _middle = GlobalKey();

  /// Far from the newest: the round button shows.
  final _far = ValueNotifier<bool>(false);

  /// Past a screen or so: the island makes itself small.

  CoreMessages? _live;
  StreamSubscription<void>? _liveHeard;

  /// While looking around an old message that isn't loaded in the chat.
  CoreMessages? _old;
  StreamSubscription<void>? _oldHeard;
  CoreRoom? _room;
  late final _typers = CoreTypers(_refresh);

  List<CorePlaced> _rows = const [];

  /// The newest message when you scrolled up. Newer ones go below it,
  /// without moving what you're reading.
  String? _from;
  String? _unread;
  bool _unreadKnown = false;
  String? _lit;
  Timer? _unlit;

  /// Messages already on screen don't grow in again.
  final _known = <String>{};
  bool _settled = false;
  bool _loading = false;
  bool _loadingNewer = false;
  bool _atStart = false;
  bool _atEnd = true;
  bool _busy = false;
  bool _joining = false;
  String? _readTo;
  Object? _problem;

  final _draft = CoreDraft();
  late final _bujji = CoreBuddyChat(
    account: _account,
    chat: widget.chat,
    draft: _draft,
    scroll: _scroll,
    room: () => _room,
    all: () => _shown,
    looking: () => _searching,
    show: _goTo,
  );

  /// How tall Bujji's row is: messages pass behind it, the newest rests above.
  double get _above => _bujjiHere ? VibeBuddyBar.tall : 0;

  /// Not a second time in the thread beside the chat.
  bool get _bujjiHere => VibeBuddy.inChat && widget.onClose == null;
  Timer? _clock;

  final _seek = TextEditingController();
  Timer? _soon;
  bool _searching = false;
  bool _looking = false;
  String _query = '';
  List<String> _hits = const [];
  int _hitAt = 0;

  // ---- beside the chat, on a tablet ----

  CorePanesState? _panes;
  CoreSide? _side;
  String? _sideThread;
  List<String>? _missing;
  late final _sideMove = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 340),
    reverseDuration: const Duration(milliseconds: 240),
  );
  late final _sideAt = CurvedAnimation(
    parent: _sideMove,
    curve: const Cubic(.2, 0, 0, 1),
    reverseCurve: Curves.easeInCubic,
  );

  /// Opens what's beside the chat; the same one again closes it.
  void _openSide(CoreSide side, [String? thread]) {
    if (_side == side && _sideThread == thread && _sideOpen) return _shutSide();
    if (_side == CoreSide.search && side != CoreSide.search) _forget();
    setState(() {
      _side = side;
      _sideThread = thread;
    });
    _sideMove.forward();
    if (side == CoreSide.details) unawaited(_findMissing());
  }

  bool get _sideOpen =>
      _side != null &&
      (_sideMove.isCompleted || _sideMove.status == AnimationStatus.forward);

  void _shutSide() {
    if (!_sideOpen) return;
    FocusScope.of(context).unfocus();
    if (_side == CoreSide.search) _forget();
    setState(() {});
    _sideMove.reverse().whenComplete(() {
      if (mounted && _sideMove.isDismissed) setState(() => _side = null);
    });
    setState(() {});
  }

  Future<void> _findMissing() async {
    if (!widget.chat.direct || !widget.chat.encrypted) return;
    final missing = await CorePq.missing(_account, widget.chat);
    if (mounted) setState(() => _missing = missing);
  }

  Widget? _sidePage() => switch (_side) {
    null => null,
    CoreSide.details => CoreDetails(
      account: _account,
      chat: widget.chat,
      photos: [
        for (final m in _live?.all.reversed ?? const <CoreMessage>[])
          if (m.media != null &&
              (m.words.kind == CoreKind.photo ||
                  m.words.kind == CoreKind.video) &&
              !CoreHidden.covered(m))
            m,
      ].take(3).toList(),
      onPhoto: _media,
      onShared: _shared,
      here: _here(_missing),
      onClose: _shutSide,
    ),
    CoreSide.threads => CoreSidePage(
      title: coreSideTitle('Threads'),
      onClose: _shutSide,
      child: _room == null
          ? const SizedBox()
          : CoreThreadList(
              room: _room!,
              onPick: (id) => _openSide(CoreSide.thread, id),
            ),
    ),
    CoreSide.thread => CoreChatPage(
      key: ValueKey(_sideThread),
      account: _account,
      chat: widget.chat,
      thread: _sideThread,
      onClose: _shutSide,
    ),
    CoreSide.search => CoreFound(
      account: _account,
      words: _seek,
      looking: _looking,
      short: _query.length < 2,
      hits: [
        for (final id in _hits) ?_live?.all.where((m) => m.id == id).firstOrNull,
      ],
      at: _hitAt,
      onChanged: _onSearch,
      onPick: (i) {
        setState(() => _hitAt = i);
        unawaited(_goTo(_hits[i]));
      },
      onClose: _shutSide,
    ),
  };

  /// Escape goes back one thing at a time.
  void _escape() {
    if (_draft.edit != null || _draft.answer != null) return _draft.clear();
    if (_searching) return _stopSearch();
    if (widget.onClose != null) return widget.onClose!();
    if (_sideOpen) return _shutSide();
    Navigator.of(context).maybePop();
  }

  CoreAccount get _account => widget.account;
  CoreMessages? get _shown => _old ?? _live;
  bool get _inThread => widget.thread != null;

  /// A chat of its own, not a thread: it can dock.
  bool get _docks => !_inThread && widget.onClose == null;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_docks) CoreDock.here(this, widget.chat.id, ModalRoute.of(context));
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    CoreChatSettingsPage.changed.addListener(_refresh);
    CoreNotices.looking(this, widget.chat.id);
    VibeDrop.attach(this, hover: _hover, drop: _dropped, words: _said);
    _scroll.addListener(_moved);
    VibePq.changed.addListener(_newKey);
    // what you wrote last time is there before Bujji looks at it
    _draft.words.text =
        AppSettings.store.getString(
          CoreTextBox.keyOf(widget.chat.id, widget.thread),
        ) ??
        '';
    // Bujji picks up a pen or a letter
    _draft.addListener(_drafted);
    VibeSlash.active.addListener(_refresh);
    VibeBuddy.changed.addListener(_drafted);
    _heard.add(
      _account.syncs.listen((_) {
        _built.clear();
        if (mounted) setState(() {});
      }),
    );
    // someone's group tag came
    if (!widget.chat.direct) {
      _heard.add(_account.tags.changes.listen((_) => _refresh()));
    }
    unawaited(_open());
  }

  /// Something from another app is held over the chat.
  final _over = ValueNotifier(false);
  void _hover(bool on) => _over.value = on && _mayWrite && _room != null;

  void _dropped(List<XFile> files) {
    if (mounted && _mayWrite) _draft.addFiles?.call(files);
  }

  /// Dropped words go where the cursor is.
  void _said(String words) {
    if (!mounted || !_mayWrite) return;
    final box = _draft.words, now = box.value;
    final at = now.selection.isValid
        ? now.selection
        : TextSelection.collapsed(offset: now.text.length);
    box.value = TextEditingValue(
      text: now.text.replaceRange(at.start, at.end, words),
      selection: TextSelection.collapsed(offset: at.start + words.length),
    );
  }

  /// To the chat that peeked in; Back leads to this one.
  void _toOther(CoreChat chat) => openCoreChat(context, _account, chat);

  void _drafted() {
    if (mounted) setState(() {});
  }

  void _newKey() {
    _live?.refresh();
    _old?.refresh();
  }

  Future<void> _open() async {
    if (_problem != null) setState(() => _problem = null);
    try {
      if (widget.chat.invited) await _account.accept(widget.chat.id);
      if (!mounted) return;
      if (_room == null) {
        final room = _room = _account.open(widget.chat.id);
        _heard.add(
          room.changes.listen((_) {
            // someone starting or stopping to type changes no message
            final typing = room.typing.join(' ');
            final only = typing != _typed;
            _typed = typing;
            _typers.now(room.typing);
            _refresh(keep: only);
            _offer(room);
          }),
        );
        unawaited(CoreTypingStyle.share(_account, widget.chat));
      }
      final warm = _inThread ? null : CoreWarm.take(_account, widget.chat.id);
      final m =
          await (warm ??
              _account.messages(
                widget.chat.id,
                view: _inThread ? CoreView.thread : CoreView.chat,
                at: widget.thread,
              ));
      if (!mounted) return m.close();
      _live = m..opener = CorePq.opener(_account, widget.chat);
      unawaited(CorePq.publish(_account, widget.chat));
      _liveHeard = m.changes.listen((_) => _refresh(keep: true));
      _refresh();
      await _older();
      _unread = m.unreadFrom;
      _unreadKnown = true;
      _settled = true;
      _known.addAll(m.all.map((e) => e.key));
      _chimed.addAll(_known);
      // those past their time leave while you look
      _clock = Timer.periodic(const Duration(seconds: 20), (_) {
        if (_stays != null) _refresh();
      });
      _refresh();
      _read();
    } catch (e) {
      if (mounted) setState(() => _problem = e);
    }
  }

  bool _offered = false;

  /// They have a typing indicator and you don't: offers you one, once.
  void _offer(CoreRoom room) {
    final who = widget.chat.person;
    if (_offered || !mounted || !widget.chat.direct || who == null) return;
    final theirs = CoreTypingStyle.of(room, who);
    if (theirs == null) return;
    _offered = true;
    VibeTypingStyle.offerFrom(
      context,
      who,
      widget.chat.name,
      theirs,
      () => CoreTypingStyle.open(context, _account),
    );
  }

  /// Rows as they were built. One that didn't change is shown as it is: a new
  /// message or a tick then draws that row, not the whole screen.
  final _built = <String, (CorePlaced, bool, CorePerson, Widget)>{};
  String _typed = '';

  Widget _body(CorePlaced p) {
    final key = p.m.key, lit = _lit == key;
    final who = _host.person(p.m.sender);
    final was = _built[key];
    if (was != null &&
        was.$2 == lit &&
        was.$1.same(p) &&
        was.$3.name == who.name &&
        was.$3.picture == who.picture) {
      return was.$4;
    }
    final row = p.m.note != null
        ? CoreNoteRow(p.m)
        : CoreMessageRow(at: p, host: _host, lit: lit);
    _built[key] = (p, lit, who, row);
    return row;
  }

  Animation<double>? _slide;

  bool _sliding() {
    if (_slide != null) return true;
    final a = ModalRoute.of(context)?.animation;
    if (a == null || a.status != AnimationStatus.forward) return false;
    _slide = a..addStatusListener(_up);
    return true;
  }

  void _up(AnimationStatus s) {
    if (s == AnimationStatus.forward) return;
    _slide?.removeStatusListener(_up);
    _slide = null;
    _refresh();
  }

  /// Works the rows out once per change, not while scrolling. [keep]: only
  /// messages came or changed, so the rows of the others stay.
  void _refresh({bool keep = false}) {
    if (!mounted) return;
    // still sliding in: what came first is drawn, the rest waits until the
    // page is up, so nothing stutters on the way
    if (_rows.isNotEmpty && _sliding()) return;
    if (!keep) _built.clear();
    final m = _shown;
    final gone = VibeHidden.ids(widget.chat.id);
    final stays = _stays;
    final all = [
      for (final x in m?.all ?? const <CoreMessage>[])
        if (!gone.contains(x.id) &&
            // past its time
            (x.note != null || !VibeDisappearing.over(stays, x.time)) &&
            // opened once already
            !(x.words.kind == CoreKind.once &&
                !x.mine &&
                VibeViewOnce.wasViewed(x.id ?? '')))
          x,
    ];
    final newest = all.lastOrNull;
    // their message is here: the dots hand over to it
    if (newest != null && _settled && !_known.contains(newest.key)) {
      _typers.came(newest.sender);
    }
    if (_settled) all.reversed.take(20).forEach(_heardOf);
    for (var i = 0; i < all.length; i++) {
      all[i] = _uncut(all[i]);
    }
    if (AppSettings.hideRedactedEvents.value) {
      all.removeWhere((x) => x.words.kind == CoreKind.deleted);
    }
    final typing = _typers.all;
    setState(() {
      _rows = m == null
          ? const []
          : CorePlaced.place(
              all,
              me: _account.id,
              widths: _widths,
              typing: typing.length == 1 && _from == null ? typing.single : null,
              bubbles: AppSettings.vibeBubbles.value,
              going: VibeSlash.active.value,
            );
      if (!_settled && m != null) _known.addAll(m.all.map((e) => e.key));
      if (_from != null && !_rows.any((r) => r.m.key == _from)) _from = null;
    });
    if (_old == null && !_far.value) _read();
  }

  /// How long messages stay in this chat, when they don't stay for good.
  ({Duration duration, int since})? get _stays {
    final room = _room;
    if (room == null) return null;
    for (final type in const [
      VibeDisappearing.type,
      VibeDisappearing.legacyType,
    ]) {
      final set = room.states(type).firstOrNull;
      if (set != null) return VibeDisappearing.read(set.content);
    }
    return null;
  }

  /// Messages as they were, for the samurai to cut when they're deleted.
  final _whole = <String, CoreMessage>{};
  final _cut = <String>{};
  final _cutting = <String>{};

  /// A deleted message is still whole while the samurai is at it. One that
  /// someone else just deleted calls him.
  CoreMessage _uncut(CoreMessage m) {
    final id = m.id;
    if (m.note != null || id == null) return m;
    if (m.words.kind != CoreKind.deleted) return _whole[id] = m;
    final was = _whole[id];
    if (was == null) return m;
    if (!m.mine && _settled && _cut.add(id)) {
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (!mounted) return;
        await VibeSlash.play(context, [id]);
        await Future<void>.delayed(const Duration(milliseconds: 250));
        _cutting.remove(id);
        VibeSlash.clear([id]);
        _refresh();
      });
      _cutting.add(id);
      return was;
    }
    if (_cutting.contains(id) || VibeSlash.active.value.contains(id)) {
      return was;
    }
    _whole.remove(id);
    return m;
  }

  final _chimed = <String>{};

  /// A message that just came or goes out makes its sound.
  void _heardOf(CoreMessage m) {
    if (m.note != null || !_chimed.add(m.key) || !_isNew(m, 90)) return;
    if (m.mine ? m.send == CoreSend.sending : !widget.chat.muted) {
      VibeSoundPack.chime(mine: m.mine);
    }
  }

  static bool _isNew(CoreMessage m, int seconds) =>
      DateTime.now().difference(m.time).inSeconds.abs() < seconds;

  /// A message's effect and its hot words, once it has slid in.
  void _play(CoreMessage m) => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (!mounted || !AppSettings.vibeEffects.value) return;
    final effect = coreEffect(m);
    if (effect != null && _isNew(m, 90)) VibeEffects.playSoon(context, effect);
    if (m.words.kind == CoreKind.text && m.sealed != false && _isNew(m, 30)) {
      VibeHotWords.playSoon(context, m.words.text);
    }
  });

  void _moved() {
    final p = _scroll.position;
    if (!p.hasContentDimensions || _joining) return;
    // older messages are upwards
    if (p.extentAfter < 900) unawaited(_older());
    if (_old != null && p.extentBefore < 600) unawaited(_newer());
    _far.value = p.extentBefore > 240 || _old != null;
    if (_old != null) return;
    if (p.extentBefore > 60) {
      _from ??= _rows.firstOrNull?.m.key;
    } else if (p.extentBefore <= 0 && _from != null) {
      // back at the newest: everything is one list again, nothing moves
      final below = _split;
      _from = null;
      if (below > 0) {
        // until the list is laid out again its measures are the old ones
        _joining = true;
        SchedulerBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          setState(() {});
          _scroll.jumpTo(0);
          SchedulerBinding.instance.addPostFrameCallback(
            (_) => _joining = false,
          );
        });
      }
      _read();
    }
  }

  /// How many rows are below the one you scrolled away from.
  int get _split {
    if (_from == null) return 0;
    final i = _rows.indexWhere((r) => r.m.key == _from);
    return i < 0 ? 0 : i;
  }

  Future<void> _older() async {
    final m = _shown;
    if (m == null || _loading || _atStart) return;
    _loading = true;
    try {
      final done = await m.older();
      if (mounted && identical(m, _shown)) {
        setState(() => _atStart = done);
        // a page of joins and leaves may not fill the screen: go on
        SchedulerBinding.instance.addPostFrameCallback((_) {
          if (mounted && _scroll.hasClients) _moved();
        });
      }
    } catch (_) {
      // no connection: what's on the phone stays
    } finally {
      _loading = false;
    }
  }

  Future<void> _newer() async {
    final m = _old;
    if (m == null || _loadingNewer || _atEnd) return;
    _loadingNewer = true;
    try {
      final done = await m.newer();
      if (identical(m, _old)) _atEnd = done;
    } catch (_) {
      // no connection
    } finally {
      _loadingNewer = false;
    }
  }

  /// Read up to the newest, once per message and only while you look.
  void _read() {
    final m = _live;
    final newest = m?.all.lastOrNull;
    final state = WidgetsBinding.instance.lifecycleState;
    if (m == null || !_settled || newest == null || newest.id == null) return;
    if (state != null && state != AppLifecycleState.resumed) return;
    if (newest.key == _readTo) return;
    final before = _readTo;
    _readTo = newest.key;
    unawaited(
      m.read(openly: AppSettings.sendPublicReadReceipts.value).then((_) {},
          onError: (_) => _readTo = before),
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && !_far.value) _read();
  }

  /// Shows a message, loading the messages around it when it's further back.
  Future<void> _goTo(String id) async {
    if (_busy) return;
    _busy = true;
    try {
      if (_indexOf(id) < 0) {
        // a short way up first: most answers are to something close by
        for (var i = 0; i < 2 && _indexOf(id) < 0 && !_atStart; i++) {
          await _older();
          _refresh();
        }
      }
      if (!mounted) return;
      if (_indexOf(id) < 0 && !_inThread) {
        final ok = await coreTry(context, () async {
          final m = await _account.messages(
            widget.chat.id,
            view: CoreView.around,
            at: id,
          );
          if (!mounted) return m.close();
          _leaveOld();
          _old = m..opener = CorePq.opener(_account, widget.chat);
          _oldHeard = m.changes.listen((_) => _refresh(keep: true));
          _atStart = false;
          _atEnd = false;
          _from = id;
          _known.addAll(m.all.map((e) => e.key));
          _far.value = true;
        });
        if (!ok || !mounted) return;
        _refresh();
        // the split is by key, and only now is it known
        _from = _rows.where((r) => r.m.id == id).firstOrNull?.m.key;
        setState(() {});
        await SchedulerBinding.instance.endOfFrame;
      }
      final i = _indexOf(id);
      if (!mounted) return;
      if (i < 0) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("That message isn't available.")),
        );
        return;
      }
      _flash(_rows[i].m.key);
      await _scroll.scrollToIndex(
        i,
        duration: const Duration(milliseconds: 320),
        preferPosition: AutoScrollPosition.middle,
      );
    } finally {
      _busy = false;
    }
  }

  int _indexOf(String id) => _rows.indexWhere(
    (r) => r.m.id == id || (r.stack?.any((m) => m.id == id) ?? false),
  );

  void _flash(String key) {
    _unlit?.cancel();
    setState(() => _lit = key);
    _unlit = Timer(const Duration(milliseconds: 1800), () {
      if (mounted) setState(() => _lit = null);
    });
  }

  void _leaveOld() {
    _oldHeard?.cancel();
    _old?.close();
    _old = null;
  }

  void _toNewest() {
    VibeHaptics.light();
    if (_old != null) {
      _leaveOld();
      _from = null;
      _atStart = false;
      _atEnd = true;
      _refresh();
      _scroll.jumpTo(0);
      _far.value = false;
      return _read();
    }
    final p = _scroll.position;
    // from far up it starts near the end, so it never races past everything
    if (p.extentBefore > 4000) {
      _scroll.jumpTo(math.min(p.maxScrollExtent, p.minScrollExtent + 1600));
    }
    unawaited(
      _scroll.animateTo(
        _scroll.position.minScrollExtent,
        duration: const Duration(milliseconds: 380),
        curve: Curves.easeOutCubic,
      ),
    );
  }

  bool get _mayWrite => _room?.mayWrite ?? true;

  Future<void> _reply(CoreMessage m, {bool quote = false}) async {
    String? words;
    if (quote) {
      words = await VibeQuotePicker.pickFrom(context, m.words.text.trim());
      if (!mounted || words == null || words.isEmpty) return;
    }
    _draft.reply(m, words);
  }

  Future<void> _delete(CoreMessage m) async {
    final yes = await showVibeDialog<bool>(
      context: context,
      useRootNavigator: true,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete message?'),
        content: const Text('It goes for everyone in this chat.'),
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
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (yes != true || !mounted) return;
    BujjiLife.use('delete');
    BujjiLife.begin('delete', max: const Duration(minutes: 1));
    final id = m.id;
    if (id != null) await VibeSlash.play(context, [id]);
    if (!mounted) return;
    await coreTry(context, () async => _shown?.delete(m));
    BujjiLife.end('delete');
    // the sword stands there now; let it settle
    if (id != null) {
      unawaited(
        Future<void>.delayed(
          const Duration(milliseconds: 1500),
          () => VibeSlash.clear([id]),
        ),
      );
    }
  }

  void _more(CoreMessage m) => showCoreMessagePane(
    context,
    _host,
    m,
    chatId: widget.chat.id,
    seen: _rows.where((r) => r.m.key == m.key).firstOrNull?.seen,
  );

  /// Tapped twice: as picked in Settings > Chats.
  void _twice(CoreMessage m) {
    final id = m.id;
    final kind = m.words.kind;
    if (id == null || kind == CoreKind.deleted || kind == CoreKind.once) return;
    VibeHaptics.light();
    final words = m.media != null ? m.caption : m.words.text;
    switch (AppSettings.doubleTapAction.value) {
      case 'reply':
        if (_mayWrite) _reply(m);
      case 'quote':
        if (_mayWrite) _reply(m, quote: kind == CoreKind.text);
      case 'star':
        VibeStarred.toggle(widget.chat.id, id);
      case 'copy':
        if (words.isNotEmpty) Clipboard.setData(ClipboardData(text: words));
      default:
        if (!_mayWrite) return;
        unawaited(
          coreTry(
            context,
            () async =>
                _shown?.react(m, AppSettings.doubleTapReaction.value),
          ),
        );
    }
  }

  /// A held message: a drop leaves it and becomes the menu.
  void _hold(CoreMessage m) {
    final id = m.id;
    final kind = m.words.kind;
    if (id == null || kind == CoreKind.deleted) return _more(m);
    final once = kind == CoreKind.once;
    final text = kind == CoreKind.text && m.sealed != false;
    final words = m.media != null ? m.caption : m.words.text;
    final pinned = _room?.pinned.contains(id) ?? false;
    final starred = VibeStarred.isStarred(widget.chat.id, id);
    final held = VibeDropMenu.take();
    if (held == null) return _more(m);
    VibeDropMenu.show(
      context,
      held: held,
      own: m.mine,
      onReact: _mayWrite
          ? (e) => coreTry(context, () async => _shown?.react(m, e))
          : null,
      onAllEmoji: () async {
        if (!mounted) return;
        final e = await VibeEmojiSheet.pick(context);
        if (e == null || !mounted) return;
        await coreTry(context, () async => _shown?.react(m, e));
      },
      actions: [
        if (_mayWrite && !once)
          VibeDropAction(VibeGlyph.reply, 'Reply', () => _reply(m)),
        // pick some words to copy or quote
        if (_mayWrite &&
            m.mine &&
            _old == null &&
            (text && m.sealed == null || m.caption.isNotEmpty))
          VibeDropAction(VibeGlyph.edit, 'Edit', () {
            BujjiLife.use('edit', id);
            _draft.change(m);
          }),
        if (text)
          VibeDropAction(
            VibeGlyph.select,
            'Select',
            () => _reply(m, quote: true),
          ),
        if ((text || m.caption.isNotEmpty) && !once)
          VibeDropAction(VibeGlyph.copy, 'Copy', () {
            Clipboard.setData(ClipboardData(text: words));
            BujjiLife.use('copy');
            VibeHaptics.light();
          }),
        if (!once && m.sealed != false && kind != CoreKind.poll)
          VibeDropAction(
            VibeGlyph.forward,
            'Forward',
            () => showCoreForward(context, _account, m),
          ),
        if (!m.mine && !_inThread && !once)
          VibeDropAction(
            VibeGlyph.thread,
            m.threadReplies > 0 ? 'Open thread' : 'Thread',
            () => _openThread(m),
          ),
        if (_room?.mayPin ?? false)
          VibeDropAction(
            VibeGlyph.pin,
            pinned ? 'Unpin' : 'Pin',
            () {
              if (!pinned) BujjiLife.use('pin', id);
              coreTry(context, () async => _shown?.pin(m, !pinned));
            },
            off: pinned,
          ),
        if (!m.mine && !once)
          VibeDropAction(
            starred ? VibeGlyph.starred : VibeGlyph.star,
            starred ? 'Unstar' : 'Star',
            () => VibeStarred.toggle(widget.chat.id, id),
          ),
        if (_room?.mayDelete(mine: m.mine) ?? m.mine)
          VibeDropAction(
            VibeGlyph.delete,
            'Delete',
            () => _delete(m),
            danger: true,
          ),
        VibeDropAction(VibeGlyph.more, 'More', () => _more(m)),
      ],
    );
  }

  // ---- search ----

  void _startSearch() {
    if (_beside) return _openSide(CoreSide.search);
    setState(() {
      _searching = true;
      _hits = const [];
    });
  }

  /// There's room beside the chat for more than one thing.
  bool get _beside =>
      _panes?.wide == true &&
      widget.onClose == null &&
      coreSideFit(MediaQuery.sizeOf(context).width).beside;

  void _forget() {
    _soon?.cancel();
    _query = '';
    _seek.clear();
    _hits = const [];
    _looking = false;
  }

  void _stopSearch() {
    _soon?.cancel();
    _query = '';
    _seek.clear();
    setState(() {
      _searching = false;
      _hits = const [];
    });
  }

  /// Live while typing, newest first.
  void _onSearch(String q) {
    _soon?.cancel();
    _soon = Timer(const Duration(milliseconds: 300), () async {
      _query = q.trim().toLowerCase();
      _hitAt = 0;
      if (_query.length < 2) return setState(() => _hits = const []);
      if (_side == CoreSide.search) {
        // the list beside the chat: you pick one yourself
        _hitAt = -1;
        return _look(60);
      }
      await _look(1);
      if (_hits.isNotEmpty && mounted) await _goTo(_hits.first);
    });
  }

  /// Looks through the messages on this phone, loading further back until
  /// there are [want] that fit, or up to a few thousand messages.
  Future<void> _look(int want) async {
    final q = _query;
    final m = _live;
    if (m == null || q.length < 2) return;
    List<String> fits() => [
      for (final x in m.all.reversed)
        if (x.id != null &&
            const {
              CoreKind.text,
              CoreKind.photo,
              CoreKind.video,
              CoreKind.file,
              CoreKind.audio,
              CoreKind.poll,
            }.contains(x.words.kind) &&
            x.sealed != false &&
            (x.words.text.toLowerCase().contains(q) ||
                x.caption.toLowerCase().contains(q)))
          x.id!,
    ];
    setState(() => _looking = true);
    var hits = fits();
    try {
      for (var i = 0; i < 40 && hits.length < want; i++) {
        final start = await m.older(100);
        if (!mounted || q != _query) return;
        hits = fits();
        if (_side == CoreSide.search) setState(() => _hits = hits);
        if (start) break;
      }
    } catch (_) {
      // no connection: what's on the phone counts
    } finally {
      if (mounted && q == _query) {
        setState(() {
          _hits = hits;
          _looking = false;
        });
      }
    }
  }

  Future<void> _step(int by) async {
    final to = _hitAt + by;
    if (to < 0 || _looking) return;
    if (to >= _hits.length) await _look(to + 1);
    if (!mounted || to >= _hits.length) return;
    setState(() => _hitAt = to);
    await _goTo(_hits[to]);
  }

  void _media(CoreMessage m) {
    final all = [
      for (final x in _shown?.all ?? const <CoreMessage>[])
        if (x.media != null &&
            // a covered one doesn't show by swiping to it
            (x.key == m.key || !CoreHidden.covered(x)) &&
            (x.words.kind == CoreKind.photo || x.words.kind == CoreKind.video))
          x,
    ];
    CoreViewer.open(
      context,
      _account,
      all,
      m,
      onShow: (x) {
        final id = x.id;
        if (id != null) unawaited(_goTo(id));
      },
    );
  }

  void _openThread(CoreMessage m) {
    final id = m.id;
    if (id == null) return;
    if (_wide) return _openSide(CoreSide.thread, id);
    openCoreThread(context, _account, widget.chat, id);
  }

  /// On a tablet, and not itself beside a chat.
  bool get _wide => _panes?.wide == true && widget.onClose == null;

  Future<void> _menu() async {
    if (_wide) return _openSide(CoreSide.details);
    // what's in the pane, worked out while the finger is still up
    final missing = widget.chat.direct && widget.chat.encrypted
        ? await CorePq.missing(_account, widget.chat)
        : null;
    if (!mounted) return;
    await CoreChatSheet.show(
      context,
      _account,
      widget.chat,
      onOpen: () {},
      here: [
        (
          icon: KeeprIcons.photo_library,
          title: 'Shared',
          value: null,
          onTap: () async {
            final k = await CoreShared.pick(context);
            if (k != null && mounted) await _shared(k);
          },
        ),
        ..._here(missing),
      ],
    );
  }

  /// Photos, files and the rest from this chat. Holding one shows it here.
  Future<void> _shared(CoreShared kind) async {
    final id = await kind.show(context, _account, widget.chat);
    if (id != null && mounted) await _goTo(id);
  }

  /// What only the chat you're in has.
  List<CoreSheetRow> _here(List<String>? missing) {
    final id = widget.chat.id;
    final stays = _stays?.duration;
    final waiting = VibeSendLater.forRoom(id).length;
    final may = _room?.maySet(VibeDisappearing.type) ?? false;
    return [
        if (_mayWrite && PlatformInfos.isMobile)
          for (final video in const [false, true])
            (
              icon: video ? KeeprIcons.videocam : KeeprIcons.call,
              title: video ? 'Video call' : 'Voice call',
              value: null,
              onTap: () => unawaited(
                coreCall(
                  context,
                  _account,
                  id,
                  video: video,
                  here: widget.chat,
                ),
              ),
            ),
        if (!widget.chat.direct)
          (
            icon: KeeprIcons.group,
            title: 'Group',
            value: '${widget.chat.members}',
            onTap: () => CoreGroupPage.open(context, _account, widget.chat),
          ),
        if (may || stays != null)
          (
            icon: KeeprIcons.timer,
            title: 'Disappearing messages',
            value: VibeDisappearing.label(stays),
            onTap: !may
                ? null
                : () => VibeDisappearing.pickFrom(context, stays, (d) async {
                    await _account.setState(
                      id,
                      VibeDisappearing.type,
                      VibeDisappearing.content(d),
                    );
                    await _account.post(id, VibeDisappearing.notice(d));
                  }),
          ),
        (
          icon: KeeprIcons.schedule_send,
          title: 'Scheduled messages',
          value: waiting == 0 ? null : '$waiting',
          onTap: () => showCoreScheduled(context, _account, id),
        ),
        if (missing != null)
          (
            icon: KeeprIcons.shield,
            title: 'Quantum-safe (beta)',
            value: !VibePq.wantedIn(id)
                ? 'Off'
                : missing.isEmpty
                ? 'On'
                : 'Not ready',
            onTap: () => unawaited(
              _quantum(missing).then((_) => mounted ? setState(() {}) : null),
            ),
          ),
    ];
  }

  /// The layer's switch, and which devices keep it off.
  Future<void> _quantum(List<String> missing) => showVibeDialog<void>(
    context: context,
    useRootNavigator: true,
    builder: (ctx) {
      final on = VibePq.wantedIn(widget.chat.id);
      return AlertDialog(
        title: const Text('Quantum-safe (beta)'),
        content: Text(
          !on
              ? "It's off for this chat."
              : missing.isEmpty
              ? 'New messages here get the extra layer.'
              : 'It starts once these devices have opened this chat in Keepr: '
                    '${missing.join(', ')}.',
        ),
        actions: [
          TextButton(
            onPressed: () {
              unawaited(VibePq.setIn(widget.chat.id, !on));
              Navigator.pop(ctx);
            },
            child: Text(on ? 'Turn off' : 'Turn on'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Done'),
          ),
        ],
      );
    },
  );

  late final CoreRowHost _host = CoreRowHost(
    account: _account,
    chat: widget.chat,
    direct: widget.chat.direct,
    encrypted: () => _room?.encrypted ?? true,
    offline: () => _account.sync == CoreSync.offline,
    person: (id) => _room?.person(id) ?? CorePerson(id: id),
    onReplyTap: (_, id) => unawaited(_goTo(id)),
    onMedia: _media,
    onThread: _inThread ? null : _openThread,
    onHold: _hold,
    onTwice: _twice,
    onReply: () => _mayWrite && _old == null ? _reply : null,
    onViewed: (m) async {
      await _shown?.viewed(m);
      _refresh();
    },
    onHidden: _refresh,
    messages: () => _shown,
    onReact: (m, key) async => _shown?.react(m, key),
    onVote: (m, answers) async => _shown?.vote(m, answers),
    fetchReply: (m) => _shown?.fetchReply(m),
  );

  @override
  void dispose() {
    CoreChatSettingsPage.changed.removeListener(_refresh);
    WidgetsBinding.instance.removeObserver(this);
    CoreNotices.gone(this);
    CoreDock.gone(this);
    _unlit?.cancel();
    _clock?.cancel();
    for (final h in _heard) {
      h.cancel();
    }
    _liveHeard?.cancel();
    _leaveOld();
    _live?.close();
    _room?.close();
    _typers.close();
    // a thread beside the chat leaves what's playing there alone
    if (widget.onClose == null) {
      // others on screen show it, and nothing may change while closing
      WidgetsBinding.instance.addPostFrameCallback((_) => CoreVoice.it.stop());
    }
    _scroll.dispose();
    _bujji.close();
    _draft
      ..removeListener(_drafted)
      ..dispose();
    VibeBuddy.changed.removeListener(_drafted);
    VibeSlash.active.removeListener(_refresh);
    VibeDrop.detach(this);
    _over.dispose();
    _slide?.removeStatusListener(_up);
    _seek.dispose();
    _soon?.cancel();
    VibePq.changed.removeListener(_newKey);
    // the list isn't dimmed any more
    if (_covering) {
      final panes = _panes;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (panes?.mounted ?? false) panes!.cover(null);
      });
    }
    _sideAt.dispose();
    _sideMove.dispose();
    _far.dispose();
    for (final w in _widths.values) {
      w.dispose();
    }
    super.dispose();
  }

  Widget _row(BuildContext context, int i) {
    final p = _rows[i];
    final m = p.m;
    final fresh = _settled && _old == null && _known.add(m.key);
    if (fresh) _play(m);
    final body = _body(p);
    // the line is above the first unread one
    final line =
        _unreadKnown && !_inThread && _old == null && _unread == m.key;
    return AutoScrollTag(
      key: ValueKey(m.key),
      controller: _scroll,
      index: i,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (p.day) VibeDateDivider((p.stack?.first ?? m).time),
          if (line) const CoreUnreadLine(),
          VibeEntrance(
            animate: fresh,
            fromRight: m.mine,
            child: RepaintBoundary(
              child: VibeSlashRow(eventId: m.id ?? m.key, child: body),
            ),
          ),
          // the newest rests above Bujji (without newer ones below you, the
          // space is with the typing dots)
          if (i == 0 && _split > 0) SizedBox(height: _above),
        ],
      ),
    );
  }

  int? _find(Key key, int from, int to) {
    if (key is! ValueKey<String>) return null;
    final i = _rows.indexWhere((r) => r.m.key == key.value);
    return i < from || i >= to ? null : i - from;
  }

  /// A long line is hard to read: on a wide screen the messages, the island
  /// and the text box keep to a column in the middle.
  Widget _column(double pane, Widget child, {bool sliver = false, Key? key}) =>
      AnimatedBuilder(
        key: key,
        animation: _sideMove,
        child: child,
        builder: (context, child) {
          final fit = coreSideFit(pane);
          final wide = _wide && fit.beside
              ? pane - (fit.width + CorePanes.gap) * _sideAt.value
              : pane;
          final edge = EdgeInsets.symmetric(
            horizontal: math.max(0, (wide - 760) / 2),
          );
          return sliver
              ? SliverPadding(padding: edge, sliver: child)
              : Padding(padding: edge, child: child);
        },
      );

  bool _covering = false;

  /// While something lies over the chat, the list beside it is dimmed too.
  void _dim(bool on) {
    if (on == _covering) return;
    _covering = on;
    final panes = _panes;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (panes != null && panes.mounted && mounted) {
        panes.cover(on ? _shutSide : null);
      }
    });
  }

  @override
  Widget build(BuildContext context) => PopScope(
    onPopInvokedWithResult: (gone, _) {
      if (gone && _docks) CoreDock.closed(this, widget.chat.id);
    },
    child: _framed(context),
  );

  Widget _framed(BuildContext context) {
    final panes = _panes = CorePanes.of(context);
    if (panes == null || widget.onClose != null) {
      return CallbackShortcuts(
        bindings: {const SingleActivator(LogicalKeyboardKey.escape): _escape},
        child: _page(context),
      );
    }
    final wide = panes.wide;
    final pane = MediaQuery.sizeOf(context).width;
    final over = wide && _sideOpen;
    _dim(over && !coreSideFit(pane).beside);
    return CallbackShortcuts(
      bindings: {const SingleActivator(LogicalKeyboardKey.escape): _escape},
      child: Focus(
        autofocus: true,
        skipTraversal: true,
        child: PopScope(
          canPop: !over,
          onPopInvokedWithResult: (gone, _) {
            if (!gone) _shutSide();
          },
          child: CoreSideLayout(
            move: wide ? _sideAt : kAlwaysDismissedAnimation,
            pane: pane,
            onClose: _shutSide,
            side: wide ? _sidePage() : null,
            chat: _page(context),
          ),
        ),
      ),
    );
  }

  Widget _page(BuildContext context) {
    final pane = MediaQuery.sizeOf(context).width;
    // how wide the messages may get, by the room they end up with
    final fit = coreSideFit(pane);
    final room = math.min(
      640.0,
      pane - (_wide && fit.beside && _sideOpen ? fit.width + CorePanes.gap : 0),
    );
    final top = MediaQuery.paddingOf(context).top;
    final pinned = _inThread ? const <String>[] : _room?.pinned ?? const [];
    final under = top + 70 + (pinned.isEmpty ? 0 : 50);
    final split = _split;
    final typing = _typers.all;
    final newest = _rows.firstOrNull;
    final problem = _problem;
    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          // as tall as the screen: it stays put when the keyboard opens
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            height: MediaQuery.sizeOf(context).height,
            child: CoreWall(_account),
          ),
          Column(
            children: [
              Expanded(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (problem != null && _live == null)
                      _trouble(problem)
                    else
                      MediaQuery(
                        data: MediaQuery.of(context).copyWith(
                          size: Size(room, MediaQuery.sizeOf(context).height),
                        ),
                        child: CustomScrollView(
                        controller: _scroll,
                        reverse: true,
                        center: _middle,
                        slivers: [
                          // newer than where you are: grows downwards
                          _column(pane, sliver: true, SliverList(
                            delegate: SliverChildBuilderDelegate(
                              (c, i) => _row(c, split - 1 - i),
                              childCount: split,
                              findChildIndexCallback: (k) {
                                final i = _find(k, 0, split);
                                return i == null ? null : split - 1 - i;
                              },
                            ),
                          )),
                          _column(pane, sliver: true, key: _middle, SliverToBoxAdapter(
                            child: split > 0
                                ? null
                                : Column(children: [CoreTypingRow(
                                    account: _account,
                                    people: [
                                      for (final id in typing)
                                        _host.person(id),
                                    ],
                                    handing: _typers.handing,
                                    joins:
                                        !AppSettings.vibeBubbles.value &&
                                            newest?.card != null &&
                                            typing.length == 1 &&
                                            typing.single == newest!.m.sender
                                        ? (
                                            card: newest.card!,
                                            time: newest.m.time,
                                          )
                                        : null,
                                    names: !widget.chat.direct,
                                    style:
                                        widget.chat.direct && typing.length == 1
                                        ? CoreTypingStyle.of(_room, typing.single)
                                        : null,
                                  ),
                                  SizedBox(height: _above),
                                ]),
                          )),
                          _column(pane, sliver: true, SliverList(
                            delegate: SliverChildBuilderDelegate(
                              (c, i) => _row(c, split + i),
                              childCount: _rows.length - split,
                              findChildIndexCallback: (k) =>
                                  _find(k, split, _rows.length),
                            ),
                          )),
                          _column(pane, sliver: true, SliverToBoxAdapter(
                            child: Padding(
                              padding: EdgeInsets.only(top: under + 8),
                              child: _atStart && !_inThread
                                  ? CoreChatIntro(
                                      account: _account,
                                      chat: widget.chat,
                                    )
                                  : const SizedBox(height: 24),
                            ),
                          )),
                        ],
                      )),
                    Positioned(
                      top: under + 6,
                      left: 0,
                      right: 0,
                      child: _column(
                        pane,
                        Center(
                          child: VibeDatePill(
                            scroll: _scroll,
                            at: (i) =>
                                i < 0 || i >= _rows.length ? null : _rows[i].m.time,
                          ),
                        ),
                      ),
                    ),
                    if (_mayWrite && _room != null && widget.onClose == null)
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: 0,
                        child: _column(
                          pane,
                          RepaintBoundary(child: VibeBuddyBar(_bujji)),
                        ),
                      ),
                    // someone writing to you in another chat peeks in
                    if (widget.onClose == null)
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: 4,
                        child: _column(
                          pane,
                          CorePeekBar(
                            account: _account,
                            chat: widget.chat.id,
                            onOpen: _toOther,
                          ),
                        ),
                      ),
                    // a reaction you'd miss, with Bujji off
                    if (widget.onClose == null)
                    Positioned(
                      right: 19,
                      bottom: 64 + _above,
                      child: _column(pane, ValueListenableBuilder<List<BujjiGift>>(
                        valueListenable: BujjiGifts.list,
                        builder: (context, gifts, _) =>
                            gifts.isEmpty || BujjiGifts.byBujji
                            ? const SizedBox.shrink()
                            : BujjiGiftBubble(
                                gift: gifts.first,
                                count: gifts.length,
                                onTap: () {
                                  final g = gifts.first;
                                  VibeHaptics.light();
                                  BujjiGifts.drop(target: g.target);
                                  unawaited(_goTo(g.target));
                                },
                              ),
                      )),
                    ),
                    Positioned(
                      right: 17,
                      bottom: 10 + _above,
                      child: _column(pane, ValueListenableBuilder<bool>(
                        valueListenable: _far,
                        builder: (context, far, _) => CoreJumpButton(
                          show: far,
                          count: _old == null ? split : 0,
                          onTap: _toNewest,
                        ),
                      )),
                    ),
                  ],
                ),
              ),
              _column(
                pane,
                CoreDockEdge(
                  account: _account,
                  on: _docks && !_wide,
                  child: _box(context),
                ),
              ),
            ],
          ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: VibeChatHeader(
              height: top + 64 + (pinned.isEmpty ? 0 : 50),
            ),
          ),
          if (_live != null && !_inThread && !_searching && PlatformInfos.isMobile)
            Positioned(
              top: top + 72 + (pinned.isEmpty ? 0 : 50),
              left: 0,
              right: 0,
              child: _column(
                pane,
                Center(
                  child: CoreCallStrip(account: _account, chat: widget.chat),
                ),
              ),
            ),
          if (widget.chat.direct &&
              widget.chat.person != null &&
              _docks &&
              !_searching &&
              AppSettings.vibeStatusBubble.value)
            Positioned(
              top: top + 56 + (pinned.isEmpty ? 0 : 50),
              left: 0,
              right: 0,
              child: _column(
                pane,
                Align(
                  alignment: Alignment.topLeft,
                  child: Padding(
                    padding: const EdgeInsets.only(left: 62),
                    child: CoreStatusBubble(
                      account: _account,
                      chat: widget.chat,
                    ),
                  ),
                ),
              ),
            ),
          Positioned(
            top: top + 4,
            left: 0,
            right: 0,
            child: _column(pane, Column(
              children: [
                if (_searching)
                  CoreSearchIsland(
                    words: _seek,
                    looking: _looking,
                    short: _query.length < 2,
                    at: _hitAt,
                    count: _hits.length,
                    onChanged: _onSearch,
                    onOlder: () => _step(1),
                    onNewer: () => _step(-1),
                    onClose: _stopSearch,
                  )
                else
                CoreIsland(
                    account: _account,
                    chat: widget.chat,
                    thread: _inThread,
                    encrypted: _room?.encrypted ?? true,
                    typing: [for (final id in typing) _host.person(id)],
                    onThreads: () async {
                      final room = _room;
                      if (room == null) return;
                      if (_wide) {
                        // from a thread back to all of them
                        return _openSide(CoreSide.threads);
                      }
                      final id = await showCoreThreads(context, room);
                      if (id != null && context.mounted) {
                        openCoreThread(context, _account, widget.chat, id);
                      }
                    },
                    onSearch: _startSearch,
                    onMore: _menu,
                    back:
                        widget.onClose == null &&
                        !(_panes?.first(context) ?? false),
                    onClose: widget.onClose,
                    on: _wide && _sideOpen ? _side : null,
                ),
                if (pinned.isNotEmpty)
                  CorePinnedBar(
                    account: _account,
                    chat: widget.chat,
                    ids: pinned,
                    onTap: (id) => unawaited(_goTo(id)),
                  ),
              ],
            )),
          ),
          Positioned.fill(
            child: ValueListenableBuilder(
              valueListenable: _over,
              builder: (_, on, _) =>
                  VibeDropTray(show: on, name: widget.chat.name),
            ),
          ),
        ],
      ),
    );
  }

  Widget _trouble(Object e) => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(coreSay(e, chat: true)),
        const SizedBox(height: 12),
        FilledButton.tonal(onPressed: _open, child: const Text('Try again')),
      ],
    ),
  );

  Widget _box(BuildContext context) {
    if (_mayWrite) {
      return CoreTextBox(
        account: _account,
        chat: widget.chat,
        thread: widget.thread,
        draft: _draft,
        messages: _live,
        room: _room,
        onSent: () {
          if (_far.value) _toNewest();
        },
      );
    }
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Text(
          "You can't write in this chat.",
          style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
      ),
    );
  }
}

/// A thread opens over its chat, which stays where it was.
void openCoreThread(
  BuildContext context,
  CoreAccount account,
  CoreChat chat,
  String id,
) => Navigator.of(context).push(
  MaterialPageRoute<void>(
    builder: (_) => CoreChatPage(account: account, chat: chat, thread: id),
  ),
);
