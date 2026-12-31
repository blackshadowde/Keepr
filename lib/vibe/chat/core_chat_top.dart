// SPDX-License-Identifier: AGPL-3.0-or-later

// What floats over a chat on the new engine: the island, the pinned
// message, the way back down; and the lines between its messages.
import 'dart:async';

import 'package:flutter/material.dart';

import 'package:vibe/vibe/keepr_icons.dart';
import 'package:vibe/config/setting_keys.dart';
import 'package:vibe/core/core_account.dart';
import 'package:vibe/core/core_chats.dart';
import 'package:vibe/core/core_messages.dart';
import 'package:vibe/core/core_online.dart';
import 'package:vibe/l10n/l10n.dart';
import 'package:vibe/vibe/chat/core_message_row.dart';
import 'package:vibe/vibe/chat/core_side.dart' show CoreSide;
import 'package:vibe/vibe/chat/core_shield.dart';
import 'package:vibe/vibe/home/core_dot.dart';
import 'package:vibe/vibe/home/core_parts.dart';
import 'package:vibe/vibe/home/core_person.dart' show CoreStatusLine;
import 'package:vibe/vibe/vibe_chat_header.dart';
import 'package:vibe/vibe/vibe_drop_menu.dart';
import 'package:vibe/vibe/vibe_notice.dart';
import 'package:vibe/vibe/vibe_connection.dart';
import 'package:vibe/vibe/vibe_handle.dart';
import 'package:vibe/vibe/vibe_live_line.dart' show vibeSeen;
import 'package:vibe/vibe/vibe_motion.dart';
import 'package:vibe/vibe/vibe_settings_style.dart';
import 'package:vibe/vibe/vibe_status.dart' show VibeStatusCloud, vibeUntil;
import 'package:vibe/vibe/vibe_threads.dart';

/// Tells the notices where the bar is: they come out from under it.
class _NoticeSpot extends StatefulWidget {
  final Widget child;
  const _NoticeSpot({required this.child});

  @override
  State<_NoticeSpot> createState() => _NoticeSpotState();
}

class _NoticeSpotState extends State<_NoticeSpot> {
  @override
  void initState() {
    super.initState();
    VibeNotices.bar(context);
    VibeDropMenu.warm();
  }

  @override
  void dispose() {
    VibeNotices.unbar(context);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// What stands on the chat's header: back, the picture, the name with a live
/// line, search, threads and more.
class CoreIsland extends StatelessWidget {
  final CoreAccount account;
  final CoreChat chat;
  final bool thread;
  final bool encrypted;
  final List<CorePerson> typing;
  final VoidCallback onThreads;
  final VoidCallback onMore;
  final VoidCallback onSearch;

  /// Beside the list there's nothing to go back to (tablets).
  final bool back;

  /// Open beside the chat: a cross at the end closes it.
  final VoidCallback? onClose;

  /// Which of its buttons is open beside the chat.
  final CoreSide? on;
  const CoreIsland({
    required this.account,
    required this.chat,
    required this.thread,
    required this.encrypted,
    required this.typing,
    required this.onThreads,
    required this.onMore,
    required this.onSearch,
    this.back = true,
    this.onClose,
    this.on,
    super.key,
  });

  String _line(BuildContext context, CorePresence? there) {
    if (typing.length == 1) {
      final p = typing.first;
      return chat.direct
          ? 'typing'
          : '${p.name ?? formatDisplayHandle(p.id)} is typing';
    }
    if (typing.isNotEmpty) return '${typing.length} people are typing';
    if (thread) return chat.name;
    if (!encrypted) return 'not encrypted';
    final who = chat.direct ? chat.person : null;
    final status = who == null ? null : account.statuses.of(who);
    final clock = CoreStatusLine.clock(context, status, short: true);
    // a status they wrote says more than being there; with the bubble on it's
    // in there
    if (status != null &&
        status.shows &&
        !status.hidden &&
        !(AppSettings.vibeStatusBubble.value && status.song == null)) {
      return ['${status.emoji} ${status.text}'.trim(), ?clock].join(' · ');
    }
    final seen = there?.seen;
    final bits = [
      if (there?.online ?? false)
        'Online'
      else if (seen != null)
        vibeSeen(context, seen),
      ?clock,
    ];
    if (bits.isNotEmpty) return bits.join(' · ');
    return chat.direct ? 'encrypted' : coreMembers(chat.members);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    const style = TextStyle(fontSize: 16, fontWeight: FontWeight.w600);
    final name = thread ? 'Thread' : chat.name;
    Widget round(
      IconData icon,
      String tip,
      VoidCallback tap, {
      bool lit = false,
    }) => IconButton(
      tooltip: tip,
      isSelected: lit,
      style: lit
          ? IconButton.styleFrom(
              backgroundColor: cs.primaryContainer,
              foregroundColor: cs.onPrimaryContainer,
            )
          : null,
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints.tightFor(width: 44, height: 44),
      icon: Icon(icon, size: 21),
      onPressed: tap,
    );
    final connected =
        account.sync == CoreSync.online || account.sync == CoreSync.starting;
    return _NoticeSpot(
      child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Material(
        type: MaterialType.transparency,
        child: SizedBox(
          height: 56,
                  child: Row(
                    children: [
                      if (back) ...[
                        VibeHeaderTiles([
                          round(
                            KeeprIcons.arrow_back,
                            'Back',
                            () => Navigator.of(context).maybePop(),
                          ),
                        ]),
                        const SizedBox(width: 10),
                      ],
                      CorePicture(
                        account: account,
                        url: chat.picture,
                        name: chat.name,
                        size: 38,
                        corner: 12,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: style,
                            ),
                            VibeConnectBar(
                              syncing: !connected,
                              label: 'Connecting',
                              idle: _Ticking(
                                changes: account.statuses.changes,
                                builder: (context) => CoreOnlineBuilder(
                                  account: account,
                                  person: chat.direct && !thread
                                      ? chat.person
                                      : null,
                                  builder: (context, there) => Text(
                                  _line(context, there),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    color: typing.isNotEmpty
                                        ? cs.primary
                                        : encrypted
                                        ? cs.onSurfaceVariant
                                        : cs.error,
                                  ),
                                ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (!thread && encrypted)
                        CoreShield(account: account, chat: chat),
                      if (!thread)
                        VibeHeaderTiles([
                        round(
                          KeeprIcons.search,
                          'Search',
                          onSearch,
                          lit: on == CoreSide.search,
                        ),
                        round(
                          VibeThreads.icon,
                          'Threads',
                          onThreads,
                          lit: on == CoreSide.threads || on == CoreSide.thread,
                        ),
                        round(
                          KeeprIcons.more_horiz,
                          'More',
                          onMore,
                          lit: on == CoreSide.details,
                        ),
                      ]),
                      if (onClose != null) ...[
                        const SizedBox(width: 6),
                        VibeHeaderTiles([
                          round(KeeprIcons.close, 'Close', onClose!),
                        ]),
                      ],
                    ],
                  ),
        ),
      ),
      ),
    );
  }
}

/// Drawn again when something changes, and twice a minute: clocks go on.
class _Ticking extends StatefulWidget {
  final Stream<void> changes;
  final WidgetBuilder builder;
  const _Ticking({required this.changes, required this.builder});

  @override
  State<_Ticking> createState() => _TickingState();
}

class _TickingState extends State<_Ticking> {
  late final StreamSubscription<void> _heard = widget.changes.listen(_again);
  late final Timer _tick = Timer.periodic(const Duration(seconds: 30), _again);

  @override
  void initState() {
    super.initState();
    _heard;
    _tick;
  }

  void _again(Object? _) {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _heard.cancel();
    _tick.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context);
}

/// Their status in a bubble under the header, as they wrote it. Nothing for a
/// song: that's in the header's line.
class CoreStatusBubble extends StatelessWidget {
  final CoreAccount account;
  final CoreChat chat;
  const CoreStatusBubble({
    required this.account,
    required this.chat,
    super.key,
  });

  @override
  Widget build(BuildContext context) => _Ticking(
    changes: account.statuses.changes,
    builder: (context) {
      final s = account.statuses.of(chat.person ?? '');
      if (s == null || s.hidden || !s.shows || s.song != null) {
        return const SizedBox.shrink();
      }
      final until = s.until;
      return VibeStatusCloud(
        id: chat.id,
        emoji: s.emoji,
        words: [
          '${s.emoji} ${s.text}'.trim(),
          if (until != null) vibeUntil(context, until),
        ].join(' · '),
      );
    },
  );
}

/// The search, in the island's place: "3 of 12", older, newer and close.
class CoreSearchIsland extends StatelessWidget {
  final TextEditingController words;
  final bool looking;
  final bool short;
  final int at;
  final int count;
  final ValueChanged<String> onChanged;
  final VoidCallback onOlder;
  final VoidCallback onNewer;
  final VoidCallback onClose;
  const CoreSearchIsland({
    required this.words,
    required this.looking,
    required this.short,
    required this.at,
    required this.count,
    required this.onChanged,
    required this.onOlder,
    required this.onNewer,
    required this.onClose,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Material(
        color: VibeChatHeader.tile(context),
        shape: const StadiumBorder(),
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: const EdgeInsets.all(4),
          child: Row(
            children: [
              const SizedBox(width: 14),
              Icon(KeeprIcons.search, size: 20, color: cs.onSurfaceVariant),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  controller: words,
                  autofocus: true,
                  onChanged: onChanged,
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
              if (looking)
                const SizedBox.square(
                  dimension: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              else
                Text(
                  count > 0
                      ? '${at + 1} of $count'
                      : short
                      ? ''
                      : 'No results',
                  style: TextStyle(
                    fontSize: 13,
                    color: cs.onSurfaceVariant,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              IconButton(
                icon: const Icon(KeeprIcons.keyboard_arrow_up),
                tooltip: 'Older',
                onPressed: count == 0 ? null : onOlder,
              ),
              IconButton(
                icon: const Icon(KeeprIcons.keyboard_arrow_down),
                tooltip: 'Newer',
                onPressed: at == 0 ? null : onNewer,
              ),
              IconButton(
                icon: const Icon(KeeprIcons.close),
                tooltip: 'Close search',
                onPressed: onClose,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Above the text box: whose message the next one answers.
class CoreAnswering extends StatelessWidget {
  final CoreMessage to;
  final String? quote;

  /// It's being changed, not answered.
  final bool editing;
  final VoidCallback onClose;
  const CoreAnswering({
    required this.to,
    required this.quote,
    required this.onClose,
    this.editing = false,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final who = to.mine ? 'yourself' : coreWho(to);
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 6, 4, 2),
      child: Row(
        children: [
          Icon(
            editing
                ? KeeprIcons.edit
                : quote == null
                ? KeeprIcons.reply
                : KeeprIcons.format_quote,
            color: cs.primary,
            size: 22,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  editing
                      ? 'Editing message'
                      : quote == null
                      ? 'Replying to $who'
                      : 'Reply to quote from $who',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: cs.primary,
                  ),
                ),
                Text(
                  (quote ??
                          (to.caption.isNotEmpty
                              ? to.caption
                              : coreShow(to.words).text)).replaceAll('\n', ' '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 13.5, color: cs.onSurfaceVariant),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Close',
            icon: const Icon(KeeprIcons.close, size: 20),
            onPressed: onClose,
          ),
        ],
      ),
    );
  }
}

/// The newest pinned message. One: tap goes to it; more: they're listed.
class CorePinnedBar extends StatefulWidget {
  final CoreAccount account;
  final CoreChat chat;
  final List<String> ids;
  final void Function(String id) onTap;
  const CorePinnedBar({
    required this.account,
    required this.chat,
    required this.ids,
    required this.onTap,
    super.key,
  });

  @override
  State<CorePinnedBar> createState() => _CorePinnedBarState();
}

class _CorePinnedBarState extends State<CorePinnedBar> {
  CoreMessages? _pins;
  StreamSubscription<void>? _heard;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    unawaited(_open());
  }

  Future<void> _open() async {
    try {
      final m = await widget.account.messages(
        widget.chat.id,
        view: CoreView.pinned,
      );
      if (!mounted) return m.close();
      _pins = m;
      _heard = m.changes.listen((_) => mounted ? setState(() {}) : null);
      setState(() {});
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  void dispose() {
    _heard?.cancel();
    _pins?.close();
    super.dispose();
  }

  static String _words(CoreMessage m) =>
      '${m.mine ? 'You' : coreWho(m)}: '
      '${coreShow(m.words).text.replaceAll('\n', ' ')}';

  Future<void> _tap() async {
    final ids = widget.ids;
    if (ids.length == 1) return widget.onTap(ids.single);
    final all = _pins?.all ?? const <CoreMessage>[];
    final id = await showVibeSheet<String>(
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
            padding: const EdgeInsets.only(bottom: 16),
            children: [
              const Text(
                'Pinned messages',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 12),
              VibeCard(
                children: [
                  for (final m in all.reversed)
                    VibeSettingsRow(
                      leading: CorePicture(
                        account: widget.account,
                        url: m.picture,
                        name: coreWho(m),
                        size: 40,
                      ),
                      title: coreWho(m),
                      subtitle: coreShow(m.words).text,
                      chevron: false,
                      onTap: m.id == null
                          ? null
                          : () => Navigator.of(ctx).pop(m.id),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    if (id != null) widget.onTap(id);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final all = _pins?.all ?? const <CoreMessage>[];
    // the pin made last, not the message sent last
    final last =
        all.where((m) => m.id == widget.ids.last).firstOrNull ??
        all.lastOrNull;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
      child: Material(
        color: VibeChatHeader.tile(context),
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: _tap,
          child: SizedBox(
            height: 42,
            child: Row(
              children: [
                const SizedBox(width: 14),
                Icon(KeeprIcons.push_pin, size: 18, color: cs.primary),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    last != null
                        ? _words(last)
                        : _failed
                        ? "Pinned message can't be loaded"
                        : 'Pinned message',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 14),
                  ),
                ),
                if (widget.ids.length > 1) ...[
                  const SizedBox(width: 8),
                  Text(
                    '${widget.ids.length}',
                    style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant),
                  ),
                ],
                const SizedBox(width: 14),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Back to the newest message, with how many came meanwhile.
class CoreJumpButton extends StatelessWidget {
  final bool show;
  final int count;
  final VoidCallback onTap;
  const CoreJumpButton({
    required this.show,
    required this.count,
    required this.onTap,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return IgnorePointer(
      ignoring: !show,
      child: AnimatedScale(
        scale: show ? 1 : .6,
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOutCubic,
        child: AnimatedOpacity(
          opacity: show ? 1 : 0,
          duration: const Duration(milliseconds: 160),
          child: Badge(
            isLabelVisible: count > 0,
            label: Text('$count'),
            backgroundColor: cs.primary,
            textColor: cs.onPrimary,
            child: Material(
              color: cs.secondaryContainer,
              shape: const CircleBorder(),
              elevation: 3,
              shadowColor: Colors.black38,
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: onTap,
                child: SizedBox.square(
                  dimension: 44,
                  child: Icon(
                    KeeprIcons.keyboard_arrow_down,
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
  }
}

/// The red line above the first message you haven't read.
class CoreUnreadLine extends StatelessWidget {
  const CoreUnreadLine({super.key});

  @override
  Widget build(BuildContext context) {
    const red = Color(0xFFF23F43);
    const line = Expanded(child: Divider(height: 1.2, thickness: 1.2, color: red));
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      child: Row(
        spacing: 10,
        children: [
          line,
          Text(
            L10n.of(context).readUpToHere,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: red,
            ),
          ),
          line,
        ],
      ),
    );
  }
}

/// The top of a chat, once everything above is loaded.
class CoreChatIntro extends StatelessWidget {
  final CoreAccount account;
  final CoreChat chat;
  const CoreChatIntro({required this.account, required this.chat, super.key});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final person = chat.person;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CorePicture(
            account: account,
            url: chat.picture,
            name: chat.name,
            size: 72,
          ),
          const SizedBox(height: 12),
          Text(
            chat.name,
            style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w700),
          ),
          if (chat.direct && person != null)
            Text(
              formatDisplayHandle(person),
              style: TextStyle(fontSize: 15, color: cs.onSurfaceVariant),
            ),
          const SizedBox(height: 6),
          Text(
            chat.direct
                ? 'This is the start of your chat with ${chat.name}.'
                : 'This is the start of ${chat.name}.',
            style: TextStyle(fontSize: 14, color: cs.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}
