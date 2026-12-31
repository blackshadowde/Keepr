// SPDX-License-Identifier: AGPL-3.0-or-later

// What was shared in a chat: photos and videos, files, links, voice messages,
// and what you starred. Tap to open; hold to see it in the chat.
import 'dart:async';

import 'package:flutter/material.dart';

import 'package:vibe/vibe/keepr_icons.dart';
import 'package:vibe/core/core_account.dart';
import 'package:vibe/core/core_chats.dart';
import 'package:vibe/core/core_messages.dart';
import 'package:vibe/core/core_words.dart';
import 'package:vibe/utils/date_time_extension.dart';
import 'package:vibe/vibe/chat/core_big_files.dart';
import 'package:vibe/vibe/chat/core_link_preview.dart';
import 'package:vibe/vibe/chat/core_media.dart';
import 'package:vibe/vibe/chat/core_message_row.dart' show coreWho;
import 'package:vibe/vibe/chat/core_once.dart';
import 'package:vibe/vibe/chat/core_pq.dart';
import 'package:vibe/vibe/chat/core_rich_text.dart';
import 'package:vibe/vibe/chat/core_viewer.dart';
import 'package:vibe/vibe/home/core_devices.dart' show coreHeading, corePane;
import 'package:vibe/vibe/home/core_group.dart' show coreTall;
import 'package:vibe/vibe/home/core_parts.dart';
import 'package:vibe/vibe/vibe_handle.dart';
import 'package:vibe/vibe/vibe_settings_style.dart';
import 'package:vibe/vibe/vibe_starred.dart';

enum CoreShared {
  media(KeeprIcons.photo_library, 'Media', 'No photos or videos yet'),
  files(KeeprIcons.description, 'Files', 'No files yet'),
  links(KeeprIcons.link, 'Links', 'No links yet'),
  voice(KeeprIcons.mic, 'Voice messages', 'No voice messages yet'),
  starred(KeeprIcons.star, 'Starred', 'No starred messages yet');

  final IconData icon;
  final String title;
  final String none;
  const CoreShared(this.icon, this.title, this.none);

  CoreView? get view => switch (this) {
    media => CoreView.media,
    files => CoreView.files,
    links => CoreView.links,
    voice => CoreView.voice,
    starred => null,
  };

  /// Whether a message belongs here. What opens once never does.
  bool has(CoreMessage m) => switch (this) {
    media =>
      m.media != null &&
          (m.words.kind == CoreKind.photo || m.words.kind == CoreKind.video) &&
          !CoreHidden.covered(m),
    files =>
      m.media != null &&
          (m.words.kind == CoreKind.file || m.words.kind == CoreKind.audio),
    links =>
      m.words.kind == CoreKind.text && CoreLinks.allIn(m.words.text).isNotEmpty,
    voice => m.media != null && m.words.kind == CoreKind.voice,
    starred => false,
  };

  /// The five of them, as rows.
  static Widget rows(ValueChanged<CoreShared> onPick) => VibeCard(
    margin: EdgeInsets.zero,
    children: [
      for (final k in values)
        VibeSettingsRow(icon: k.icon, title: k.title, onTap: () => onPick(k)),
    ],
  );

  /// Which one to look at.
  static Future<CoreShared?> pick(BuildContext context) =>
      corePane<CoreShared>(
        context,
        (ctx) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            coreHeading('Shared'),
            rows((k) => Navigator.pop(ctx, k)),
          ],
        ),
      );

  /// Gives back the message to show in the chat, if one was held.
  Future<String?> show(
    BuildContext context,
    CoreAccount account,
    CoreChat chat,
  ) => coreTall<String>(
    context,
    (scroll) => CoreSharedList(
      account: account,
      chat: chat,
      kind: this,
      scroll: scroll,
    ),
  );
}

class CoreSharedList extends StatefulWidget {
  final CoreAccount account;
  final CoreChat chat;
  final CoreShared kind;
  final ScrollController scroll;
  const CoreSharedList({
    required this.account,
    required this.chat,
    required this.kind,
    required this.scroll,
    super.key,
  });

  @override
  State<CoreSharedList> createState() => _CoreSharedListState();
}

typedef _Star = ({String who, String words, DateTime time});

class _CoreSharedListState extends State<CoreSharedList> {
  CoreAccount get _account => widget.account;
  CoreShared get _kind => widget.kind;
  CoreMessages? _from;
  StreamSubscription<void>? _heard;

  /// Newest first.
  List<CoreMessage> _all = const [];
  bool _end = false, _busy = false;
  Object? _wrong;

  List<String> _ids = const [];
  final _stars = <String, _Star?>{};

  @override
  void initState() {
    super.initState();
    if (_kind.view == null) {
      _ids = VibeStarred.ids(widget.chat.id);
      unawaited(_loadStars());
    } else {
      widget.scroll.addListener(_onScroll);
      unawaited(_open());
    }
  }

  @override
  void dispose() {
    widget.scroll.removeListener(_onScroll);
    _heard?.cancel();
    _from?.close();
    // after this frame: voice messages in the chat listen to it too
    if (_kind == CoreShared.voice) scheduleMicrotask(CoreVoice.it.stop);
    super.dispose();
  }

  Future<void> _open() async {
    try {
      final m = await _account.messages(widget.chat.id, view: _kind.view!);
      if (!mounted) return m.close();
      _from = m..opener = CorePq.opener(_account, widget.chat);
      _heard = m.changes.listen((_) => _read());
      _read();
      await _more();
    } catch (e) {
      if (mounted) setState(() => _wrong = e);
    }
  }

  void _read() {
    if (!mounted) return;
    final gone = VibeHidden.ids(widget.chat.id);
    setState(() {
      _all = [
        for (final m in _from!.all.reversed)
          if (m.id != null && !gone.contains(m.id) && _kind.has(m)) m,
      ];
    });
  }

  void _onScroll() {
    final p = widget.scroll.position;
    if (p.pixels > p.maxScrollExtent - 500) unawaited(_more());
  }

  /// A stretch of the chat can hold few of these: goes on until there's
  /// enough to scroll, or the chat's start.
  Future<void> _more() async {
    final from = _from;
    if (from == null || _busy || _end) return;
    setState(() {
      _busy = true;
      _wrong = null;
    });
    final had = _all.length;
    try {
      for (var i = 0; i < 40 && mounted && !_end; i++) {
        _end = await from.older(50);
        _read();
        if (_all.length >= had + 24) break;
      }
    } catch (e) {
      _wrong = e;
    }
    _busy = false;
    if (mounted) setState(() {});
  }

  Future<void> _loadStars() async {
    final people = <String, String>{};
    try {
      for (final p in await _account.members(widget.chat.id)) {
        people[p.id] = p.name ?? formatDisplayHandle(p.id);
      }
    } catch (_) {
      // their ids then
    }
    for (final id in _ids) {
      _Star? star;
      try {
        final j = await _account.look(widget.chat.id, id);
        final who = j['sender'], at = j['origin_server_ts'];
        final content = j['content'];
        if (who is String && at is int && content is Map<String, Object?>) {
          final words = _words(who, content);
          if (words != null) {
            star = (
              who: people[who] ?? formatDisplayHandle(who),
              words: words,
              time: DateTime.fromMillisecondsSinceEpoch(at),
            );
          }
        }
      } catch (_) {
        // deleted, or it can't be read here
      }
      if (!mounted) return;
      setState(() => _stars[id] = star);
    }
  }

  String? _words(String who, Map<String, Object?> c) {
    if (c['chat.keepr.view_once'] == true) return 'Opens once';
    final seal = c[CoreMessage.sealKey];
    if (seal is Map<String, Object?>) {
      final open = CorePq.opener(_account, widget.chat);
      final body = open(widget.chat.id, who, seal)?['body'];
      return body is String ? body : "Can't be read on this device yet";
    }
    final body = c['body'];
    if (body is! String) return null;
    final name = c['filename'];
    return switch (c['msgtype']) {
      'm.image' => name is String && name != body ? body : 'Photo',
      'm.video' => name is String && name != body ? body : 'Video',
      'm.audio' => 'Voice message',
      _ => body,
    };
  }

  void _jump(String? id) {
    if (id != null) Navigator.of(context).pop(id);
  }

  String _about(CoreMessage m) =>
      '${m.mine ? 'You' : coreWho(m)} · ${m.time.localizedTimeShort(context)}';

  @override
  Widget build(BuildContext context) {
    final starred = _kind == CoreShared.starred;
    final none = starred ? _ids.isEmpty : _all.isEmpty;
    final wrong = _wrong;
    final wait = !starred && !_end && wrong == null;
    return CustomScrollView(
      controller: widget.scroll,
      slivers: [
        SliverToBoxAdapter(child: coreHeading(_kind.title)),
        if (none)
          SliverFillRemaining(
            hasScrollBody: false,
            child: Center(
              child: wait
                  ? const CircularProgressIndicator.adaptive()
                  : wrong != null
                  ? _again(wrong)
                  : Text(
                      _kind.none,
                      style: TextStyle(color: VibeSettingsStyle.text2(context)),
                    ),
            ),
          )
        else ...[
          switch (_kind) {
            CoreShared.media => _grid(),
            CoreShared.links => _links(),
            CoreShared.starred => SliverList.builder(
              itemCount: _ids.length,
              itemBuilder: (_, i) => _star(_ids[i]),
            ),
            _ => SliverList.builder(
              itemCount: _all.length,
              itemBuilder: (_, i) => _row(_all[i]),
            ),
          },
          if (_busy)
            const SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Center(child: CircularProgressIndicator.adaptive()),
              ),
            )
          else if (wrong != null)
            SliverToBoxAdapter(child: Center(child: _again(wrong))),
        ],
        const SliverToBoxAdapter(child: SizedBox(height: 24)),
      ],
    );
  }

  Widget _again(Object e) => Padding(
    padding: const EdgeInsets.all(16),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(coreSay(e, chat: true), textAlign: TextAlign.center),
        TextButton(
          onPressed: () => unawaited(_from == null ? _open() : _more()),
          child: const Text('Try again'),
        ),
      ],
    ),
  );

  Widget _grid() => SliverPadding(
    padding: const EdgeInsets.symmetric(horizontal: 12),
    sliver: SliverGrid.builder(
      // three on a phone, more on a wide pane
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 160,
        mainAxisSpacing: 4,
        crossAxisSpacing: 4,
      ),
      itemCount: _all.length,
      itemBuilder: (context, i) {
        final m = _all[i];
        final video = m.words.kind == CoreKind.video;
        return Semantics(
          key: ValueKey(m.key),
          button: true,
          label: video ? 'Video' : 'Photo',
          child: GestureDetector(
            onTap: () => CoreViewer.open(
              context,
              _account,
              _all.reversed.toList(),
              m,
              onShow: (x) => _jump(x.id),
            ),
            onLongPress: () => _jump(m.id),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  CoreMediaPicture(account: _account, media: m.media!),
                  if (video)
                    const Center(
                      child: Icon(
                        KeeprIcons.play_circle_fill,
                        color: Colors.white,
                        size: 34,
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    ),
  );

  Widget _links() {
    final some = [
      for (final m in _all)
        for (final url in CoreLinks.allIn(m.words.text)) (m, url),
    ];
    return SliverList.builder(
      itemCount: some.length,
      itemBuilder: (context, i) {
        final (m, url) = some[i];
        return GestureDetector(
          onLongPress: () => _jump(m.id),
          child: VibeSettingsRow(
            icon: KeeprIcons.link,
            // the whole address: where it really goes
            title: url,
            subtitle: _about(m),
            chevron: false,
            onTap: () => coreOpenLink(context, _account, url),
          ),
        );
      },
    );
  }

  Widget _row(CoreMessage m) {
    final ink = Theme.of(context).colorScheme.onSurface;
    return GestureDetector(
      key: ValueKey(m.key),
      behavior: HitTestBehavior.opaque,
      onLongPress: () => _jump(m.id),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 6, 20, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _about(m),
              style: TextStyle(
                fontSize: 13,
                color: VibeSettingsStyle.text2(context),
              ),
            ),
            const SizedBox(height: 2),
            if (_kind == CoreShared.voice)
              CoreVoiceCard(account: _account, message: m, ink: ink)
            else if (CoreBigFiles.info(m) != null)
              CoreBigFiles.card(_account, widget.chat.id, m)
            else
              CoreFileCard(account: _account, media: m.media!, ink: ink),
          ],
        ),
      ),
    );
  }

  Widget _star(String id) {
    final s = _stars[id];
    return VibeSettingsRow(
      key: ValueKey(id),
      icon: KeeprIcons.star,
      title: s?.words.replaceAll('\n', ' ') ??
          (_stars.containsKey(id) ? 'Message not available' : '…'),
      subtitle: s == null
          ? null
          : '${s.who} · ${s.time.localizedTimeShort(context)}',
      chevron: false,
      trailing: IconButton(
        tooltip: 'Unstar',
        icon: const Icon(KeeprIcons.close),
        onPressed: () async {
          await VibeStarred.toggle(widget.chat.id, id);
          if (mounted) setState(() => _ids = VibeStarred.ids(widget.chat.id));
        },
      ),
      onTap: s == null ? null : () => _jump(id),
    );
  }
}
