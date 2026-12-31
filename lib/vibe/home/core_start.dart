// SPDX-License-Identifier: AGPL-3.0-or-later

// Starting something on the new engine: a chat, a group, a space, an invite
// link, public places. And the home of someone with no chats yet.
import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:vibe/vibe/vibe_light.dart';
import 'package:vibe/config/app_config.dart';
import 'package:vibe/core/core_account.dart';
import 'package:vibe/core/core_directory.dart';
import 'package:vibe/core/core_inside.dart';
import 'package:vibe/utils/vibe_share.dart';
import 'package:vibe/vibe/home/core_group.dart' show corePickSquare;
import 'package:vibe/vibe/home/core_home.dart';
import 'package:vibe/vibe/home/core_panes.dart';
import 'package:vibe/vibe/home/core_parts.dart';
import 'package:vibe/vibe/screens/new_private_chat/qr_scanner_modal.dart';
import 'package:vibe/vibe/vibe_handle.dart';
import 'package:vibe/vibe/vibe_haptics.dart';
import 'package:vibe/vibe/vibe_motion.dart';
import 'package:vibe/vibe/nearby/vibe_nearby.dart';
import 'package:vibe/vibe/nearby/vibe_nearby_pages.dart';
import 'package:vibe/vibe/vibe_settings_style.dart';

InputDecoration _box(BuildContext context, String hint, IconData icon) =>
    InputDecoration(
      hintText: hint,
      prefixIcon: Icon(icon),
      filled: true,
      fillColor: VibeSettingsStyle.card(context),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: BorderSide.none,
      ),
    );

/// The + page.
class CoreStartPage extends StatefulWidget {
  final CoreAccount account;
  const CoreStartPage({required this.account, super.key});

  static void open(BuildContext context, CoreAccount account) =>
      openCorePage(context, (_) => CoreStartPage(account: account));

  @override
  State<CoreStartPage> createState() => _CoreStartPageState();
}

class _CoreStartPageState extends State<CoreStartPage> {
  static const _kinds = [
    ('Just the two of you', 'chat', 'Start a chat'),
    ('A group', 'group', 'Create a group'),
    ('A space', 'community', 'Create a space'),
  ];
  final _cards = PageController(viewportFraction: .78);
  int _kind = 0;
  CoreDirectory? _places;
  bool _looked = false;

  @override
  void initState() {
    super.initState();
    unawaited(_look());
  }

  @override
  void dispose() {
    _cards.dispose();
    _places?.close();
    super.dispose();
  }

  Future<void> _look() async {
    try {
      final places = await widget.account.directory();
      if (!mounted) return places.close();
      _places = places;
    } catch (_) {
      // no connection, or the server keeps its list to itself
    }
    if (mounted) setState(() => _looked = true);
  }

  void _start() {
    VibeHaptics.selection();
    if (_kind == 0) {
      CoreFindPerson.show(context, widget.account);
    } else {
      CoreCreatePage.open(context, widget.account, space: _kind == 2);
    }
  }

  Future<void> _invite() async {
    final text = TextEditingController();
    final raw = await showVibeSheet<String>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: VibeSettingsStyle.page(context),
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          0,
          20,
          20 + MediaQuery.viewInsetsOf(ctx).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Join with an invite',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: text,
              autofocus: true,
              autocorrect: false,
              keyboardType: TextInputType.url,
              onSubmitted: (v) => Navigator.pop(ctx, v),
              decoration: _box(
                ctx,
                'A link, an address or an ID',
                Icons.link_rounded,
              ),
            ),
            const SizedBox(height: 16),
            FilledButton(
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
              ),
              onPressed: () => Navigator.pop(ctx, text.text),
              child: const Text('Join'),
            ),
          ],
        ),
      ),
    );
    text.dispose();
    if (raw == null || raw.trim().isEmpty || !mounted) return;
    final to = coreAddress(raw);
    if (to == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("That isn't an invite Keepr knows.")),
      );
      return;
    }
    await coreTry(context, () async {
      if (to.id.startsWith('@')) {
        final id = await widget.account.chatWith(to.id);
        if (mounted) await openCoreChatId(context, widget.account, id);
        return;
      }
      final got = await widget.account.join(to.id, to.servers);
      if (mounted) {
        await openCoreChatId(context, widget.account, got.id, space: got.space);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final places = _places?.all.take(12).toList() ?? const <CorePlaceRoom>[];
    return VibeTitledPage(
      title: 'Start something',
      children: [
        SizedBox(
          height: 210,
          child: PageView.builder(
            controller: _cards,
            padEnds: false,
            itemCount: _kinds.length,
            onPageChanged: (i) {
              VibeHaptics.selection();
              setState(() => _kind = i);
            },
            itemBuilder: (context, i) => Padding(
              padding: EdgeInsets.only(left: i == 0 ? 16 : 6, right: 6),
              child: _kindCard(cs, i),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
          child: FilledButton(
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(50),
            ),
            onPressed: _start,
            child: Text(
              _kinds[_kind].$3,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: FilledButton(
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(50),
              backgroundColor: cs.surfaceContainerHigh,
              foregroundColor: cs.onSurface,
            ),
            onPressed: _invite,
            child: const Text(
              'I have an invite link',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ),
        const SizedBox(height: 8),
        const VibeSectionLabel('Public groups and spaces'),
        VibeCard(
          children: [
            if (!_looked)
              const Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: CircularProgressIndicator.adaptive()),
              ),
            for (final r in places)
              CorePlaceRow(account: widget.account, room: r),
            VibeSettingsRow(
              icon: Icons.travel_explore_rounded,
              title: places.isEmpty ? 'Look on other servers' : 'See all',
              onTap: () => CorePublicPage.open(context, widget.account),
            ),
          ],
        ),
      ],
    );
  }

  Widget _kindCard(ColorScheme cs, int i) {
    final on = i == _kind;
    return Semantics(
      button: true,
      selected: on,
      child: VibePressable(
        child: GestureDetector(
          onTap: () => on
              ? _start()
              : _cards.animateToPage(
                  i,
                  duration: const Duration(milliseconds: 280),
                  curve: Curves.easeOutCubic,
                ),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: cs.surfaceContainerHigh,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: on ? cs.primary : Colors.transparent,
                width: 2,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Center(
                    child: Image.asset('assets/start/${_kinds[i].$2}.png'),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  _kinds[i].$1,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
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

/// The person, group or space an invite is for: a matrix.to or Keepr link,
/// #group:server, !room or @someone. Null when it's none of these.
({String id, List<String> servers})? coreAddress(String raw) {
  var v = raw.trim();
  final short = keeprShortLinkId(v);
  if (short != null) return (id: short, servers: const []);
  // the servers a link names are the ones that know the way
  final servers = [
    for (final m in RegExp(r'[?&]via=([^&\s]+)').allMatches(v)) m.group(1)!,
  ];
  for (final mark in ['chat.html#', '#/']) {
    final i = v.indexOf(mark);
    if (i >= 0) v = v.substring(i + mark.length);
  }
  v = v.split('?').first.split('/').first;
  try {
    v = Uri.decodeComponent(v);
  } catch (_) {
    // not encoded
  }
  return RegExp(r'^([#@][^\s:]+:\S+|![^\s]+)$').hasMatch(v)
      ? (id: v, servers: servers)
      : null;
}

/// A public group or space: Join, or ask to be let in.
class CorePlaceRow extends StatefulWidget {
  final CoreAccount account;
  final CorePlaceRoom room;
  const CorePlaceRow({required this.account, required this.room, super.key});

  @override
  State<CorePlaceRow> createState() => _CorePlaceRowState();
}

class _CorePlaceRowState extends State<CorePlaceRow> {
  bool _busy = false;

  Future<void> _join() async {
    final r = widget.room;
    final ask = r.door == CoreDoor.ask;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    ({String id, bool space})? got;
    final ok = await coreTry(context, () async {
      ask
          ? await widget.account.knock(r.id, r.servers)
          : got = await widget.account.join(r.id, r.servers);
    });
    if (!mounted) return;
    setState(() => _busy = false);
    if (!ok) return;
    VibeHaptics.medium();
    if (ask) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text("Asked to join. You'll get in once an admin accepts."),
        ),
      );
    } else {
      await openCoreChatId(
        context,
        widget.account,
        got!.id,
        space: got!.space,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.room;
    return VibeSettingsRow(
      leading: CorePicture(
        account: widget.account,
        url: r.picture,
        name: r.name,
        size: 44,
      ),
      title: r.name,
      subtitle: [
        coreMembers(r.members),
        if (r.topic.isNotEmpty) r.topic.replaceAll(RegExp(r'\s+'), ' '),
      ].join(' · '),
      chevron: false,
      trailing: _busy
          ? const SizedBox.square(
              dimension: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : null,
      value: _busy ? null : (r.door == CoreDoor.ask ? 'Ask' : 'Join'),
      valueColor: Theme.of(context).colorScheme.primary,
      onTap: _busy ? null : _join,
    );
  }
}

/// Every public group and space of a server, with search.
class CorePublicPage extends StatefulWidget {
  final CoreAccount account;
  const CorePublicPage({required this.account, super.key});

  static void open(BuildContext context, CoreAccount account) =>
      openCorePage(context, (_) => CorePublicPage(account: account));

  @override
  State<CorePublicPage> createState() => _CorePublicPageState();
}

class _CorePublicPageState extends State<CorePublicPage> {
  final _words = TextEditingController();
  late final String _own = widget.account.id.split(':').skip(1).join(':');
  late String _server = _own;
  CoreDirectory? _places;
  Timer? _typing;
  Object? _problem;
  bool _busy = true;
  bool _more = false;
  bool _end = false;
  int _turn = 0;

  @override
  void initState() {
    super.initState();
    unawaited(_look());
  }

  @override
  void dispose() {
    _typing?.cancel();
    _words.dispose();
    _places?.close();
    super.dispose();
  }

  Future<void> _look() async {
    final turn = ++_turn;
    setState(() {
      _busy = true;
      _problem = null;
    });
    CoreDirectory? places;
    Object? problem;
    try {
      places = await widget.account.directory(
        server: _server == _own ? null : _server,
        words: _words.text.trim(),
      );
    } catch (e) {
      problem = e;
    }
    // typed on meanwhile: a newer search is on its way
    if (!mounted || turn != _turn) return places?.close();
    _places?.close();
    setState(() {
      _places = places;
      _problem = problem;
      _busy = false;
      _end = false;
    });
  }

  Future<void> _next() async {
    final places = _places;
    if (places == null || _more || _end) return;
    _more = true;
    try {
      _end = !await places.more();
    } catch (_) {
      _end = true;
    } finally {
      _more = false;
    }
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final sub = VibeSettingsStyle.text2(context);
    final all = _places?.all ?? const <CorePlaceRoom>[];
    return Scaffold(
      backgroundColor: VibeLight.page(
        context,
        VibeSettingsStyle.page(context),
      ),
      appBar: AppBar(
        backgroundColor: VibeLight.page(
        context,
        VibeSettingsStyle.page(context),
      ),
        title: const Text('Public groups and spaces'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
            child: TextField(
              controller: _words,
              textInputAction: TextInputAction.search,
              onChanged: (_) {
                _typing?.cancel();
                _typing = Timer(const Duration(milliseconds: 400), _look);
              },
              decoration: _box(context, 'Search', Icons.search_rounded),
            ),
          ),
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                for (final s in {_own, 'matrix.org', 'unredacted.org'})
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(s),
                      selected: s == _server,
                      showCheckmark: false,
                      shape: const StadiumBorder(),
                      onSelected: (_) {
                        if (s == _server) return;
                        _server = s;
                        unawaited(_look());
                      },
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: _busy
                ? const Center(child: CircularProgressIndicator.adaptive())
                : all.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(32),
                      child: Text(
                        _problem != null
                            ? coreSay(_problem!, chat: true)
                            : _words.text.trim().isEmpty
                            ? 'This server has no public groups yet.'
                            : 'Nothing found.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: sub),
                      ),
                    ),
                  )
                : ListView.builder(
                    padding: EdgeInsets.only(
                      bottom: 24 + MediaQuery.paddingOf(context).bottom,
                    ),
                    itemCount: all.length + 1,
                    itemBuilder: (context, i) {
                      if (i < all.length) {
                        return CorePlaceRow(
                          key: ValueKey(all[i].id),
                          account: widget.account,
                          room: all[i],
                        );
                      }
                      if (_end) return const SizedBox.shrink();
                      WidgetsBinding.instance.addPostFrameCallback(
                        (_) => _next(),
                      );
                      return const Padding(
                        padding: EdgeInsets.all(16),
                        child: Center(
                          child: CircularProgressIndicator.adaptive(),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

/// Finding someone by name, ID, link or code, to chat with them.
class CoreFindPerson extends StatefulWidget {
  final CoreAccount account;

  /// What tapping someone does; the default opens the chat with them.
  final ValueChanged<CorePerson>? onPick;

  /// The page under this pane.
  final BuildContext? under;
  const CoreFindPerson({
    required this.account,
    this.onPick,
    this.under,
    super.key,
  });

  static Future<void> show(
    BuildContext context,
    CoreAccount account, {
    ValueChanged<CorePerson>? onPick,
  }) => showVibeSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: VibeSettingsStyle.page(context),
    builder: (_) =>
        CoreFindPerson(account: account, onPick: onPick, under: context),
  );

  @override
  State<CoreFindPerson> createState() => _CoreFindPersonState();
}

class _CoreFindPersonState extends State<CoreFindPerson> {
  final _text = TextEditingController();
  Timer? _typing;
  List<CorePerson> _found = const [];
  bool _looking = false;
  bool _busy = false;
  int _turn = 0;

  @override
  void dispose() {
    _typing?.cancel();
    _text.dispose();
    super.dispose();
  }

  void _put(String raw) {
    final id = normalizeHandle(raw);
    _text.text = id == null ? raw.trim() : formatDisplayHandle(id);
    _changed();
  }

  void _changed() {
    _typing?.cancel();
    final words = _text.text.trim();
    final turn = ++_turn;
    if (words.length < 3) {
      setState(() {
        _found = const [];
        _looking = false;
      });
      return;
    }
    setState(() => _looking = true);
    _typing = Timer(const Duration(milliseconds: 350), () async {
      final found = <CorePerson>[];
      try {
        found.addAll(
          await widget.account.people(
            words.startsWith('@') ? words.substring(1) : words,
          ),
        );
      } catch (_) {
        // no list of people on this server
      }
      final id = normalizeHandle(words);
      if (id != null && !found.any((p) => p.id == id)) {
        try {
          found.insert(0, await widget.account.person(id));
        } catch (_) {
          // a full ID may hide its name; a plain one must exist
          if (words.contains(':')) found.insert(0, CorePerson(id: id));
        }
      }
      if (!mounted || turn != _turn) return;
      setState(() {
        _found = [
          for (final p in found)
            if (p.id != widget.account.id) p,
        ];
        _looking = false;
      });
    });
  }

  Future<void> _pick(CorePerson p) async {
    final onPick = widget.onPick;
    final nav = Navigator.of(context);
    if (onPick != null) {
      nav.pop();
      return onPick(p);
    }
    if (_busy) return;
    setState(() => _busy = true);
    String? id;
    await coreTry(context, () async => id = await widget.account.chatWith(p.id));
    if (!mounted) return;
    setState(() => _busy = false);
    if (id == null) return;
    // the chat opens over the page under this pane
    final page = widget.under;
    final under = page != null && page.mounted ? page : nav.context;
    nav.pop();
    await openCoreChatId(under, widget.account, id!);
  }

  @override
  Widget build(BuildContext context) {
    final sub = VibeSettingsStyle.text2(context);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Find someone',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
              child: TextField(
                controller: _text,
                autofocus: true,
                autocorrect: false,
                onChanged: (_) => _changed(),
                decoration:
                    _box(
                      context,
                      'Name, or @name:server',
                      Icons.alternate_email_rounded,
                    ).copyWith(
                      suffixIcon: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            tooltip: 'Paste',
                            icon: const Icon(Icons.content_paste_rounded),
                            onPressed: () async {
                              final d = await Clipboard.getData(
                                Clipboard.kTextPlain,
                              );
                              final t = d?.text;
                              if (t != null && mounted) _put(t);
                            },
                          ),
                          IconButton(
                            tooltip: 'Scan a code',
                            icon: const Icon(Icons.qr_code_scanner_rounded),
                            onPressed: () =>
                                Navigator.of(context, rootNavigator: true).push(
                                  MaterialPageRoute<void>(
                                    fullscreenDialog: true,
                                    builder: (_) => QrScannerModal(
                                      onScan: (d) {
                                        if (mounted) _put(d);
                                      },
                                    ),
                                  ),
                                ),
                          ),
                        ],
                      ),
                    ),
              ),
            ),
            SizedBox(
              height: 3,
              child: _looking || _busy
                  ? const LinearProgressIndicator()
                  : null,
            ),
            ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: 120,
                maxHeight: MediaQuery.sizeOf(context).height * .36,
              ),
              child: ListView(
                shrinkWrap: true,
                children: [
                  if (_found.isEmpty &&
                      !_looking &&
                      _text.text.trim().length >= 3)
                    Padding(
                      padding: const EdgeInsets.all(28),
                      child: Text(
                        'Nobody by that name.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: sub),
                      ),
                    ),
                  for (final p in _found)
                    VibeSettingsRow(
                      key: ValueKey(p.id),
                      leading: CorePicture(
                        account: widget.account,
                        url: p.picture,
                        name: p.name ?? p.id,
                        size: 44,
                      ),
                      title: p.name ?? formatDisplayHandle(p.id),
                      subtitle: formatDisplayHandle(p.id),
                      chevron: false,
                      onTap: () => _pick(p),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A new group or space: name, private or public, people.
class CoreCreatePage extends StatefulWidget {
  final CoreAccount account;
  final bool space;
  const CoreCreatePage({required this.account, required this.space, super.key});

  static void open(
    BuildContext context,
    CoreAccount account, {
    bool space = false,
  }) => openCorePage(
    context,
    (_) => CoreCreatePage(account: account, space: space),
  );

  @override
  State<CoreCreatePage> createState() => _CoreCreatePageState();
}

class _CoreCreatePageState extends State<CoreCreatePage> {
  final _name = TextEditingController();
  final _address = TextEditingController();
  final _picked = <String>{};
  // people added by hand, beside the ones you chat with
  final _extra = <CorePerson>[];
  bool _public = false;
  bool _ownAddress = false;
  Uint8List? _picture;
  bool _busy = false;

  String get _word => widget.space ? 'space' : 'group';

  @override
  void initState() {
    super.initState();
    _name.addListener(() {
      // the address follows the name until it's changed by hand
      if (!_ownAddress) _address.text = _slug(_name.text);
      setState(() {});
    });
  }

  @override
  void dispose() {
    _name.dispose();
    _address.dispose();
    super.dispose();
  }

  static String _slug(String v) => v
      .trim()
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9._-]+'), '-')
      .replaceAll(RegExp(r'-{2,}'), '-')
      .replaceAll(RegExp(r'^-|-$'), '');

  Future<void> _create() async {
    final name = _name.text.trim();
    final address = _slug(_address.text);
    if (name.isEmpty || _busy || (_public && address.isEmpty)) return;
    setState(() => _busy = true);
    String? id;
    await coreTry(context, () async {
      final people = _picked.toList();
      final a = _public ? address : null;
      id = widget.space
          ? await widget.account.newSpace(
              name: name,
              people: people,
              address: a,
            )
          : await widget.account.newGroup(
              name: name,
              people: people,
              address: a,
            );
    });
    final picture = _picture;
    if (id != null && picture != null) {
      try {
        await widget.account.setChatPicture(
          id!,
          picture,
          type: corePictureKind(picture),
        );
      } catch (_) {
        // it's made; the picture can be set again on its page
      }
    }
    if (!mounted) return;
    setState(() => _busy = false);
    if (id == null) return;
    VibeHaptics.medium();
    final nav = Navigator.of(context);
    nav.pop();
    await openCoreChatId(
      nav.context,
      widget.account,
      id!,
      space: widget.space,
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final seen = {for (final p in _extra) p.id};
    final people = [
      ..._extra,
      for (final c in widget.account.chats.all)
        if (c.person != null && !c.invited && seen.add(c.person!))
          CorePerson(id: c.person!, name: c.name, picture: c.picture),
    ];
    final server = widget.account.id.split(':').skip(1).join(':');
    Widget pick(bool value, IconData icon, String words) => VibeSettingsRow(
      icon: icon,
      title: words,
      chevron: false,
      trailing: Icon(
        _public == value
            ? Icons.radio_button_checked_rounded
            : Icons.radio_button_off_rounded,
        color: _public == value ? cs.primary : cs.onSurfaceVariant,
      ),
      onTap: () => setState(() => _public = value),
    );
    return VibeTitledPage(
      title: 'New $_word',
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
          child: Row(
            spacing: 10,
            children: [
              Tooltip(
                message: 'Picture',
                child: Material(
                  color: VibeSettingsStyle.card(context),
                  borderRadius: BorderRadius.circular(18),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: _busy
                        ? null
                        : () async {
                            final p = await corePickSquare(context);
                            if (p != null && mounted) {
                              setState(() => _picture = p);
                            }
                          },
                    child: SizedBox.square(
                      dimension: 56,
                      child: _picture == null
                          ? const Icon(Icons.add_a_photo_rounded)
                          : Image.memory(
                              _picture!,
                              fit: BoxFit.cover,
                              cacheWidth: 168,
                            ),
                    ),
                  ),
                ),
              ),
              Expanded(
                child: TextField(
                  controller: _name,
                  autofocus: true,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: _box(
                    context,
                    'Name',
                    widget.space
                        ? Icons.workspaces_rounded
                        : Icons.groups_rounded,
                  ),
                ),
              ),
            ],
          ),
        ),
        VibeCard(
          children: [
            pick(
              false,
              Icons.lock_rounded,
              widget.space ? 'Private' : 'Private and encrypted',
            ),
            pick(true, Icons.public_rounded, 'Public'),
          ],
        ),
        if (_public)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: TextField(
              controller: _address,
              autocorrect: false,
              onChanged: (_) => _ownAddress = true,
              decoration: _box(
                context,
                'address',
                Icons.link_rounded,
              ).copyWith(suffixText: ':$server'),
            ),
          ),
        const VibeSectionLabel('People'),
        VibeCard(
          children: [
            VibeSettingsRow(
              icon: Icons.person_add_alt_1_rounded,
              title: 'Add someone else',
              onTap: () => CoreFindPerson.show(
                context,
                widget.account,
                onPick: (p) => setState(() {
                  if (!people.any((x) => x.id == p.id)) _extra.insert(0, p);
                  _picked.add(p.id);
                }),
              ),
            ),
            for (final p in people)
              VibeSettingsRow(
                key: ValueKey(p.id),
                leading: CorePicture(
                  account: widget.account,
                  url: p.picture,
                  name: p.name ?? p.id,
                  size: 40,
                ),
                title: p.name ?? formatDisplayHandle(p.id),
                chevron: false,
                trailing: Icon(
                  _picked.contains(p.id)
                      ? Icons.check_circle_rounded
                      : Icons.circle_outlined,
                  color: _picked.contains(p.id)
                      ? cs.primary
                      : cs.onSurfaceVariant,
                ),
                onTap: () => setState(() {
                  if (!_picked.remove(p.id)) _picked.add(p.id);
                }),
              ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
          child: FilledButton(
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(52),
            ),
            onPressed: _name.text.trim().isEmpty || _busy ? null : _create,
            child: _busy
                ? const SizedBox.square(
                    dimension: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(
                    _picked.isEmpty
                        ? 'Create $_word'
                        : 'Create $_word with ${_picked.length}',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
          ),
        ),
      ],
    );
  }
}

/// No chats yet: a few ways to begin.
class CoreHomeEmpty extends StatelessWidget {
  final CoreAccount account;
  const CoreHomeEmpty({required this.account, super.key});

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.fromLTRB(0, 40, 0, 40),
    children: [
      const Text(
        'No chats yet',
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
      ),
      const SizedBox(height: 24),
      VibeCard(
        children: [
          VibeSettingsRow(
            icon: Icons.chat_bubble_rounded,
            title: 'Start a chat',
            onTap: () => CoreFindPerson.show(context, account),
          ),
          VibeSettingsRow(
            icon: Icons.group_rounded,
            title: 'New group',
            onTap: () => CoreCreatePage.open(context, account),
          ),
          VibeSettingsRow(
            icon: Icons.travel_explore_rounded,
            title: 'Public groups and spaces',
            onTap: () => CorePublicPage.open(context, account),
          ),
          Builder(
            // its own context, so the share sheet rises from this row
            builder: (row) => VibeSettingsRow(
              icon: Icons.share_rounded,
              title: 'Send your Keepr link',
              onTap: () => VibeShare.share(AppConfig.shareLink(account.id), row),
            ),
          ),
          if (VibeNearby.supported)
            VibeSettingsRow(
              icon: Icons.bluetooth_rounded,
              title: 'Nearby',
              onTap: () => VibeNearbyPage.open(context),
            ),
        ],
      ),
    ],
  );
}
