// SPDX-License-Identifier: AGPL-3.0-or-later

// A chat (or one thread of it) on the new engine.
import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:scroll_to_index/scroll_to_index.dart';

import 'package:vibe/config/setting_keys.dart';
import 'package:vibe/core/core_account.dart';
import 'package:vibe/core/core_chats.dart';
import 'package:vibe/core/core_messages.dart';
import 'package:vibe/core/core_room.dart';
import 'package:vibe/core/core_words.dart';
import 'package:vibe/vibe/chat/core_chat_panes.dart';
import 'package:vibe/vibe/chat/core_chat_top.dart';
import 'package:vibe/vibe/chat/core_media.dart';
import 'package:vibe/vibe/chat/core_message_row.dart';
import 'package:vibe/vibe/chat/core_typing.dart';
import 'package:vibe/vibe/chat/core_viewer.dart';
import 'package:vibe/vibe/home/core_chat_sheet.dart';
import 'package:vibe/vibe/home/core_parts.dart';
import 'package:vibe/vibe/vibe_entrance.dart';
import 'package:vibe/vibe/vibe_haptics.dart';
import 'package:vibe/vibe/vibe_message.dart' show VibeDateDivider;
import 'package:vibe/vibe/vibe_wallpaper.dart';

class CoreChatPage extends StatefulWidget {
  final CoreAccount account;
  final CoreChat chat;

  /// Only this thread: the id of its first message.
  final String? thread;
  const CoreChatPage({
    required this.account,
    required this.chat,
    this.thread,
    super.key,
  });

  @override
  State<CoreChatPage> createState() => _CoreChatPageState();
}

class _CoreChatPageState extends State<CoreChatPage>
    with WidgetsBindingObserver {
  final _scroll = AutoScrollController();
  final _text = TextEditingController();
  final _widths = <String, ValueNotifier<double>>{};
  final _heard = <StreamSubscription<Object?>>[];
  final _middle = GlobalKey();

  /// Far from the newest: the round button shows.
  final _far = ValueNotifier<bool>(false);

  /// Past a screen or so: the island makes itself small.
  final _small = ValueNotifier<bool>(false);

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

  CoreAccount get _account => widget.account;
  CoreMessages? get _shown => _old ?? _live;
  bool get _inThread => widget.thread != null;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _scroll.addListener(_moved);
    _heard.add(
      _account.syncs.listen((_) {
        if (mounted) setState(() {});
      }),
    );
    unawaited(_open());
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
            _typers.now(room.typing);
            _refresh();
          }),
        );
      }
      final m = await _account.messages(
        widget.chat.id,
        view: _inThread ? CoreView.thread : CoreView.chat,
        at: widget.thread,
      );
      if (!mounted) return m.close();
      _live = m;
      _liveHeard = m.changes.listen((_) => _refresh());
      _refresh();
      await _older();
      _unread = m.unreadFrom;
      _unreadKnown = true;
      _settled = true;
      _known.addAll(m.all.map((e) => e.key));
      _refresh();
      _read();
    } catch (e) {
      if (mounted) setState(() => _problem = e);
    }
  }

  /// Works the rows out once per change, not while scrolling.
  void _refresh() {
    if (!mounted) return;
    final m = _shown;
    final newest = m?.all.lastOrNull;
    // their message is here: the dots hand over to it
    if (newest != null && _settled && !_known.contains(newest.key)) {
      _typers.came(newest.sender);
    }
    final typing = _typers.all;
    setState(() {
      _rows = m == null
          ? const []
          : CorePlaced.place(
              m.all,
              me: _account.id,
              widths: _widths,
              typing: typing.length == 1 && _from == null ? typing.single : null,
            );
      if (!_settled && m != null) _known.addAll(m.all.map((e) => e.key));
      if (_from != null && !_rows.any((r) => r.m.key == _from)) _from = null;
    });
    if (_old == null && !_far.value) _read();
  }

  void _moved() {
    final p = _scroll.position;
    if (!p.hasContentDimensions || _joining) return;
    // older messages are upwards
    if (p.extentAfter < 900) unawaited(_older());
    if (_old != null && p.extentBefore < 600) unawaited(_newer());
    _small.value = p.extentBefore > 320;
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
          _old = m;
          _oldHeard = m.changes.listen((_) => _refresh());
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
      _far.value = _small.value = false;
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

  Future<void> _send() async {
    final text = _text.text.trim();
    final m = _live;
    if (text.isEmpty || m == null) return;
    _text.clear();
    if (_far.value) _toNewest();
    final ok = await coreTry(context, () => m.send(text));
    // the words come back rather than being lost
    if (!ok && mounted && _text.text.isEmpty) _text.text = text;
  }

  void _media(CoreMessage m) {
    final all = [
      for (final x in _shown?.all ?? const <CoreMessage>[])
        if (x.media != null &&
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
    if (id != null) openCoreThread(context, _account, widget.chat, id);
  }

  late final CoreRowHost _host = CoreRowHost(
    account: _account,
    direct: widget.chat.direct,
    encrypted: () => _room?.encrypted ?? true,
    offline: () => _account.sync == CoreSync.offline,
    person: (id) => _room?.person(id) ?? CorePerson(id: id),
    onReplyTap: (_, id) => unawaited(_goTo(id)),
    onMedia: _media,
    onThread: _inThread ? null : _openThread,
    onHold: (m, _) => showCoreMessagePane(
      context,
      _host,
      m,
      seen: _rows
          .where((r) => r.m.key == m.key)
          .firstOrNull
          ?.seen,
    ),
    onReact: (m, key) async => _shown?.react(m, key),
    onVote: (m, answers) async => _shown?.vote(m, answers),
    fetchReply: (m) => _shown?.fetchReply(m),
  );

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _unlit?.cancel();
    for (final h in _heard) {
      h.cancel();
    }
    _liveHeard?.cancel();
    _leaveOld();
    _live?.close();
    _room?.close();
    _typers.close();
    CoreVoice.it.stop();
    _scroll.dispose();
    _text.dispose();
    _far.dispose();
    _small.dispose();
    for (final w in _widths.values) {
      w.dispose();
    }
    super.dispose();
  }

  Widget _row(BuildContext context, int i) {
    final p = _rows[i];
    final m = p.m;
    final fresh = _settled && _old == null && _known.add(m.key);
    final body = m.note != null
        ? CoreNoteRow(m)
        : CoreMessageRow(at: p, host: _host, lit: _lit == m.key);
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
            child: RepaintBoundary(child: body),
          ),
        ],
      ),
    );
  }

  int? _find(Key key, int from, int to) {
    if (key is! ValueKey<String>) return null;
    final i = _rows.indexWhere((r) => r.m.key == key.value);
    return i < from || i >= to ? null : i - from;
  }

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    final pinned = _inThread ? const <String>[] : _room?.pinned ?? const [];
    final under = top + 64 + (pinned.isEmpty ? 0 : 48);
    final split = _split;
    final typing = _typers.all;
    final newest = _rows.firstOrNull;
    final problem = _problem;
    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          if (VibeWallpaper.painted)
            // as tall as the screen: it stays put when the keyboard opens
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              height: MediaQuery.sizeOf(context).height,
              child: const RepaintBoundary(child: VibeWallpaperPaint()),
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
                      CustomScrollView(
                        controller: _scroll,
                        reverse: true,
                        center: _middle,
                        slivers: [
                          // newer than where you are: grows downwards
                          SliverList(
                            delegate: SliverChildBuilderDelegate(
                              (c, i) => _row(c, split - 1 - i),
                              childCount: split,
                              findChildIndexCallback: (k) {
                                final i = _find(k, 0, split);
                                return i == null ? null : split - 1 - i;
                              },
                            ),
                          ),
                          SliverToBoxAdapter(
                            key: _middle,
                            child: split > 0
                                ? null
                                : CoreTypingRow(
                                    account: _account,
                                    people: [
                                      for (final id in typing)
                                        _host.person(id),
                                    ],
                                    handing: _typers.handing,
                                    joins:
                                        newest?.card != null &&
                                            typing.length == 1 &&
                                            typing.single == newest!.m.sender
                                        ? (
                                            card: newest.card!,
                                            time: newest.m.time,
                                          )
                                        : null,
                                    names: !widget.chat.direct,
                                  ),
                          ),
                          SliverList(
                            delegate: SliverChildBuilderDelegate(
                              (c, i) => _row(c, split + i),
                              childCount: _rows.length - split,
                              findChildIndexCallback: (k) =>
                                  _find(k, split, _rows.length),
                            ),
                          ),
                          SliverToBoxAdapter(
                            child: Padding(
                              padding: EdgeInsets.only(top: under + 8),
                              child: _atStart && !_inThread
                                  ? CoreChatIntro(
                                      account: _account,
                                      chat: widget.chat,
                                    )
                                  : const SizedBox(height: 24),
                            ),
                          ),
                        ],
                      ),
                    Positioned(
                      right: 17,
                      bottom: 10,
                      child: ValueListenableBuilder<bool>(
                        valueListenable: _far,
                        builder: (context, far, _) => CoreJumpButton(
                          show: far,
                          count: _old == null ? split : 0,
                          onTap: _toNewest,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              _box(context),
            ],
          ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: top + 64 + 6,
            child: const IgnorePointer(child: CoreTopVeil()),
          ),
          Positioned(
            top: top + 4,
            left: 0,
            right: 0,
            child: Column(
              children: [
                ValueListenableBuilder<bool>(
                  valueListenable: _small,
                  builder: (context, small, _) => CoreIsland(
                    account: _account,
                    chat: widget.chat,
                    small: small,
                    thread: _inThread,
                    encrypted: _room?.encrypted ?? true,
                    typing: [for (final id in typing) _host.person(id)],
                    onThreads: () async {
                      final room = _room;
                      if (room == null) return;
                      final id = await showCoreThreads(context, room);
                      if (id != null && context.mounted) {
                        openCoreThread(context, _account, widget.chat, id);
                      }
                    },
                    onMore: () => CoreChatSheet.show(
                      context,
                      _account,
                      widget.chat,
                      onOpen: () {},
                    ),
                  ),
                ),
                if (pinned.isNotEmpty)
                  CorePinnedBar(
                    account: _account,
                    chat: widget.chat,
                    ids: pinned,
                    onTap: (id) => unawaited(_goTo(id)),
                  ),
              ],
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

  /// Plain words for now: the full text box comes with the next step.
  Widget _box(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          spacing: 8,
          children: [
            Expanded(
              child: TextField(
                controller: _text,
                minLines: 1,
                maxLines: 6,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  hintText: _inThread ? 'Reply in thread' : 'Message',
                  filled: true,
                  fillColor: cs.surfaceContainerHigh,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 13,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(24),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ),
            IconButton.filled(
              tooltip: 'Send',
              style: IconButton.styleFrom(fixedSize: const Size(48, 48)),
              icon: const Icon(Icons.send_rounded, size: 21),
              onPressed: _live == null ? null : _send,
            ),
          ],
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

/// The band under the island: messages passing under it blur and fade.
class CoreTopVeil extends StatelessWidget {
  const CoreTopVeil({super.key});

  @override
  Widget build(BuildContext context) {
    final surface = Theme.of(context).colorScheme.surface;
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
