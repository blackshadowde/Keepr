// SPDX-License-Identifier: AGPL-3.0-or-later

// A space on the new engine: its channels and its people.
import 'dart:async';

import 'package:flutter/material.dart';

import 'package:vibe/vibe/vibe_light.dart';
import 'package:vibe/core/core_account.dart';
import 'package:vibe/core/core_chats.dart';
import 'package:vibe/core/core_inside.dart';
import 'package:vibe/core/core_room.dart' show CoreThread;
import 'package:vibe/vibe/chat/core_chat.dart' show openCoreThread;
import 'package:vibe/vibe/home/core_chat_sheet.dart';
import 'package:vibe/vibe/home/core_group.dart';
import 'package:vibe/vibe/home/core_home.dart';
import 'package:vibe/vibe/home/core_panes.dart';
import 'package:vibe/vibe/home/core_parts.dart';
import 'package:vibe/vibe/vibe_channel_icon.dart';
import 'package:vibe/vibe/vibe_dialog.dart';
import 'package:vibe/vibe/vibe_handle.dart';
import 'package:vibe/vibe/vibe_haptics.dart';
import 'package:vibe/vibe/vibe_lock.dart';
import 'package:vibe/vibe/vibe_motion.dart';
import 'package:vibe/vibe/vibe_settings_style.dart';
import 'package:vibe/vibe/vibe_threads.dart';
import 'package:vibe/vibe/vibe_tree.dart';

class CoreSpacePage extends StatefulWidget {
  final CoreAccount account;
  final CoreChat space;
  const CoreSpacePage({required this.account, required this.space, super.key});

  static void open(BuildContext context, CoreAccount account, CoreChat space) =>
      openCorePage(
        context,
        (_) => CoreSpacePage(account: account, space: space),
        id: space.id,
      );

  @override
  State<CoreSpacePage> createState() => _CoreSpacePageState();
}

class _CoreSpacePageState extends State<CoreSpacePage> {
  // as last seen, so the page is there at once next time
  static final _seen = <String, List<CorePlaceRoom>>{};
  late List<CorePlaceRoom>? _rooms = _seen[widget.space.id];
  List<CorePerson>? _people;

  /// The threads of each channel you're in.
  Map<String, List<CoreThread>>? _threads;
  final _heard = <StreamSubscription<void>>[];
  String? _joining;
  int _tab = 0;
  bool _busy = false;

  CoreAccount get _account => widget.account;

  /// As it is now; it may have changed since the page opened.
  CoreChat get _space =>
      _account.spaces.all.where((s) => s.id == widget.space.id).firstOrNull ??
      widget.space;

  @override
  void initState() {
    super.initState();
    _heard.addAll([
      _account.spaces.changes.listen((_) => setState(() {})),
      _account.chats.changes.listen((_) => setState(() {})),
      _account.inside.changes.listen((_) => _look()),
    ]);
    if (!widget.space.invited) unawaited(_look());
  }

  @override
  void dispose() {
    for (final h in _heard) {
      h.cancel();
    }
    super.dispose();
  }

  Future<void> _look() async {
    try {
      final rooms = await _account.lookInside(widget.space.id);
      _seen[widget.space.id] = rooms;
      if (mounted) setState(() => _rooms = rooms);
    } catch (_) {
      // no connection: what was there last time, or nothing
      if (mounted) setState(() => _rooms ??= const []);
    }
  }

  Future<void> _who() async {
    try {
      final people = await _account.members(widget.space.id);
      if (mounted) setState(() => _people = people);
    } catch (_) {
      if (mounted) setState(() => _people ??= const []);
    }
  }

  Future<void> _talks() async {
    final out = <String, List<CoreThread>>{};
    for (final c in _mine()) {
      try {
        out[c.id] = await _account.threads(c.id);
      } catch (_) {
        // no connection, or not allowed: without this channel's
      }
      if (!mounted) return;
    }
    setState(() => _threads = out);
  }

  /// The channels you're in, in the space's order.
  List<CoreChat> _mine() {
    final mine = {
      for (final c in _account.chats.all)
        if (!c.invited && !VibeLock.isLocked(c.id)) c.id: c,
    };
    return [for (final r in _rooms ?? const <CorePlaceRoom>[]) ?mine[r.id]];
  }

  Future<void> _answer(bool yes) async {
    setState(() => _busy = true);
    final ok = await coreTry(
      context,
      () => yes
          ? _account.accept(widget.space.id)
          : _account.leave(widget.space.id),
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (!ok) return;
    if (!yes) return Navigator.of(context).pop();
    await _look();
  }

  Future<void> _join(CorePlaceRoom r) async {
    if (_joining != null) return;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _joining = r.id);
    final ok = await coreTry(context, () async {
      r.door == CoreDoor.ask
          ? await _account.knock(r.id, r.servers)
          : await _account.join(r.id, r.servers);
    });
    if (!mounted) return;
    setState(() => _joining = null);
    if (!ok) return;
    VibeHaptics.medium();
    if (r.door == CoreDoor.ask) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text("Asked to join. You'll get in once an admin accepts."),
        ),
      );
      return;
    }
    await openCoreChatId(context, _account, r.id, space: r.space);
  }

  Future<void> _newChannel() async {
    final text = TextEditingController();
    var voice = false;
    final name = await showVibeDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, again) {
          Widget kind(String words, IconData icon, bool talk) => Expanded(
            child: ChoiceChip(
              avatar: Icon(icon, size: 18),
              label: Text(words),
              selected: voice == talk,
              showCheckmark: false,
              onSelected: (_) => again(() => voice = talk),
            ),
          );
          return AlertDialog(
            title: const Text('New channel'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    kind('Text', vibeChannelIcon(), false),
                    const SizedBox(width: 8),
                    kind('Voice', vibeChannelIcon('', true), true),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: text,
                  autofocus: true,
                  decoration: InputDecoration(
                    hintText: voice ? 'voice-chat' : 'channel-name',
                  ),
                  onSubmitted: (v) => Navigator.pop(ctx, v),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, text.text),
                child: const Text('Create'),
              ),
            ],
          );
        },
      ),
    );
    text.dispose();
    if (name == null || name.trim().isEmpty || !mounted) return;
    if (await coreTry(
      context,
      () => _account.newChannel(widget.space.id, name.trim(), voice: voice),
    )) {
      await _look();
    }
  }

  Future<void> _addExisting() async {
    final inside = _account.inside.of(widget.space.id);
    final groups = [
      for (final c in _account.chats.all)
        if (!c.direct &&
            !c.invited &&
            !inside.contains(c.id) &&
            !VibeLock.isLocked(c.id))
          c,
    ];
    final pick = await showVibeSheet<CoreChat>(
      context: context,
      useRootNavigator: true,
      showDragHandle: true,
      isScrollControlled: true,
      backgroundColor: VibeSettingsStyle.page(context),
      builder: (ctx) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(ctx).height * .7,
          ),
          child: ListView(
            shrinkWrap: true,
            children: [
              if (groups.isEmpty)
                const Padding(
                  padding: EdgeInsets.fromLTRB(20, 8, 20, 32),
                  child: Text('You have no other groups to add.'),
                ),
              for (final g in groups)
                VibeSettingsRow(
                  leading: CorePicture(
                    account: _account,
                    url: g.picture,
                    name: g.name,
                    size: 40,
                  ),
                  title: g.name,
                  chevron: false,
                  onTap: () => Navigator.pop(ctx, g),
                ),
            ],
          ),
        ),
      ),
    );
    if (pick == null || !mounted) return;
    if (await coreTry(
      context,
      () => _account.addToSpace(widget.space.id, pick.id),
    )) {
      await _look();
    }
  }

  void _more() => CoreChatSheet.show(
    context,
    _account,
    _space,
    space: true,
    onOpen: () {},
    here: [
      (
        icon: Icons.settings_rounded,
        title: 'Space settings',
        value: null,
        onTap: () =>
            CoreGroupPage.open(context, _account, _space, space: true),
      ),
    ],
  ).then((_) {
    // left it from here: the page has nothing to show any more
    if (mounted &&
        !_account.spaces.all.any((s) => s.id == widget.space.id)) {
      Navigator.of(context).pop();
    }
  });

  @override
  Widget build(BuildContext context) {
    final space = _space;
    final sub = VibeSettingsStyle.text2(context);
    return Scaffold(
      backgroundColor: VibeLight.page(
        context,
        VibeSettingsStyle.page(context),
      ),
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: EdgeInsets.only(
            bottom: 24 + MediaQuery.paddingOf(context).bottom,
          ),
          children: [
            VibeTreeTop(
              onBack: () => Navigator.of(context).pop(),
              onMore: space.invited ? null : _more,
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 14, 24, 6),
              child: Row(
                children: [
                  CorePicture(
                    account: _account,
                    url: space.picture,
                    name: space.name,
                    size: 68,
                    corner: 20,
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          space.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 26,
                            height: 1.15,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -.24,
                          ),
                        ),
                        Text(
                          '${coreMembers(space.members)}, '
                          '${space.public ? 'public' : 'private'}',
                          style: TextStyle(fontSize: 14, color: sub),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (space.topic.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 6, 24, 4),
                child: Text(
                  space.topic,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 13.5, color: sub),
                ),
              ),
            if (space.invited)
              _invite(space)
            else ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                child: Row(
                  children: [
                    for (final (i, words) in const [
                      'Rooms',
                      'Threads',
                      'People',
                    ].indexed)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(words),
                          selected: _tab == i,
                          showCheckmark: false,
                          shape: const StadiumBorder(),
                          onSelected: (_) {
                            VibeHaptics.selection();
                            setState(() => _tab = i);
                            // looked up again each time: they change
                            if (i == 1) unawaited(_talks());
                            if (i == 2 && _people == null) unawaited(_who());
                          },
                        ),
                      ),
                  ],
                ),
              ),
              if (_tab == 0) ...[
                _channels(sub),
                ?_voices(),
              ] else if (_tab == 1)
                ..._talk(sub)
              else
                _members(),
            ],
          ],
        ),
      ),
    );
  }

  Widget _invite(CoreChat space) => Padding(
    padding: const EdgeInsets.fromLTRB(0, 12, 0, 0),
    child: VibeCard(
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                space.from == null
                    ? "You're invited to ${space.name}"
                    : '${space.from} invited you to ${space.name}',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _busy ? null : () => _answer(false),
                      child: const Text('Decline'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton(
                      onPressed: _busy ? null : () => _answer(true),
                      child: const Text('Join'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _channels(Color sub) {
    final rooms = _rooms;
    final mine = {for (final c in _account.chats.all) c.id: c};
    return VibeTreeSection(
      title: 'Channels',
      onAdd: _newChannel,
      children: [
        if (rooms == null)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: CircularProgressIndicator.adaptive()),
          )
        else if (rooms.isEmpty)
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              'No channels yet. Tap + to add one.',
              style: TextStyle(color: sub),
            ),
          ),
        for (final r in rooms ?? const <CorePlaceRoom>[])
          if (!r.voice && !VibeLock.isLocked(r.id)) _channel(r, mine[r.id]),
        VibeTreeRow(
          icon: Icons.add_rounded,
          label: 'Add existing group',
          onTap: _addExisting,
        ),
      ],
    );
  }

  /// Channels for talking, below the others. None: no section.
  Widget? _voices() {
    final some = [
      for (final r in _rooms ?? const <CorePlaceRoom>[])
        if (r.voice && !VibeLock.isLocked(r.id)) r,
    ];
    if (some.isEmpty) return null;
    final mine = {for (final c in _account.chats.all) c.id: c};
    return VibeTreeSection(
      title: 'Voice',
      children: [for (final r in some) _channel(r, mine[r.id])],
    );
  }

  Widget _channel(CorePlaceRoom r, CoreChat? chat) {
    final cs = Theme.of(context).colorScheme;
    final inIt = chat != null && !chat.invited;
    final last = coreShow(chat?.last).text;
    return VibeTreeRow(
      key: ValueKey(r.id),
      icon: r.space
          ? Icons.workspaces_rounded
          : vibeChannelIcon(r.name, r.voice),
      label: chat?.name ?? r.name,
      hint: inIt && last.isNotEmpty ? last : coreMembers(r.members),
      unread: chat?.unread ?? 0,
      bold: chat?.fresh ?? false,
      trailing: _joining == r.id
          ? const SizedBox.square(
              dimension: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : inIt || r.joined || r.door == CoreDoor.closed
          ? null
          : FilledButton.tonal(
              style: FilledButton.styleFrom(
                backgroundColor: cs.primaryContainer,
                foregroundColor: cs.onPrimaryContainer,
                minimumSize: const Size(0, 34),
                padding: const EdgeInsets.symmetric(horizontal: 16),
              ),
              onPressed: () => _join(r),
              child: Text(r.door == CoreDoor.ask ? 'Ask' : 'Join'),
            ),
      onTap: inIt
          ? () => openCoreChat(context, _account, chat)
          : r.joined
          ? () => openCoreChatId(context, _account, r.id, space: r.space)
          : r.door == CoreDoor.closed
          ? null
          : () => _join(r),
      onLongPress: inIt
          ? () => CoreChatSheet.show(
              context,
              _account,
              chat,
              onOpen: () => openCoreChat(context, _account, chat),
            )
          : null,
    );
  }

  /// Every thread, under its channel.
  List<Widget> _talk(Color sub) {
    final all = _threads;
    if (all == null) {
      return const [
        Padding(
          padding: EdgeInsets.all(24),
          child: Center(child: CircularProgressIndicator.adaptive()),
        ),
      ];
    }
    final some = [
      for (final c in _mine())
        if (all[c.id]?.isNotEmpty ?? false) c,
    ];
    return [
      if (some.isEmpty)
        Padding(
          padding: const EdgeInsets.fromLTRB(32, 20, 32, 8),
          child: Text('No open threads yet.', style: TextStyle(color: sub)),
        ),
      for (final c in some)
        VibeTreeSection(
          key: ValueKey('threads/${c.id}'),
          title: c.name,
          children: [
            for (final t in all[c.id]!)
              VibeTreeRow(
                key: ValueKey(t.id),
                icon: VibeThreads.icon,
                label: _title(c.id, t),
                onTap: () => openCoreThread(context, _account, c, t.id),
              ),
          ],
        ),
    ];
  }

  static String _title(String chat, CoreThread t) {
    final own = VibeThreads.customTitle(chat, t.id);
    if (own != null) return own;
    final words = coreShow(t.words).text.replaceAll('\n', ' ').trim();
    return words.isEmpty ? 'Thread' : words;
  }

  Widget _members() {
    final people = _people;
    return VibeTreeSection(
      title: 'Members',
      note: people == null ? null : '${people.length}',
      children: [
        if (people == null)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: CircularProgressIndicator.adaptive()),
          ),
        for (final p in (people ?? const <CorePerson>[]).take(200))
          VibeTreeRow(
            key: ValueKey(p.id),
            leading: CorePicture(
              account: _account,
              url: p.picture,
              name: p.name ?? p.id,
              size: 38,
            ),
            label: p.name ?? formatDisplayHandle(p.id),
            onTap: p.id == _account.id
                ? null
                : () => coreTry(context, () async {
                    final id = await _account.chatWith(p.id);
                    if (mounted) await openCoreChatId(context, _account, id);
                  }),
          ),
      ],
    );
  }
}
