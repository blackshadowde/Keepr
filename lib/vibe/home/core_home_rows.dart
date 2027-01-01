// SPDX-License-Identifier: AGPL-3.0-or-later

// The rows of the home list on the new engine.
import 'package:flutter/material.dart';

import 'package:vibe/vibe/keepr_icons.dart';
import 'package:vibe/core/core_account.dart';
import 'package:vibe/core/core_chats.dart';
import 'package:vibe/utils/date_time_extension.dart';
import 'package:vibe/vibe/chat/core_pq.dart';
import 'package:vibe/vibe/home/core_dot.dart';
import 'package:vibe/vibe/home/core_parts.dart';
import 'package:vibe/vibe/vibe_typing_pen.dart';
import 'package:vibe/vibe/vibe_palette.dart';
import 'package:vibe/vibe/vibe_classic.dart';

/// A chat: picture, name, newest message, time.
class CoreChatRow extends StatelessWidget {
  final CoreAccount account;
  final CoreChat chat;

  /// In place of the newest message (a space's members).
  final String? line;
  final VoidCallback onTap;
  final VoidCallback? onHold;

  /// Open beside the list (tablets).
  final bool picked;
  const CoreChatRow({
    required this.account,
    required this.chat,
    required this.onTap,
    this.onHold,
    this.line,
    this.picked = false,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final time = chat.time;
    final plain = VibeClassic.on;
    final small = TextStyle(
      fontSize: plain ? 14 : 13,
      color: cs.onSurfaceVariant,
    );
    return CoreTypingIn(
      account: account,
      chatId: chat.id,
      builder: (context, typing) => Padding(
      padding: EdgeInsets.symmetric(horizontal: plain ? 0 : 10),
      child: Material(
        color: cs.primary.withValues(alpha: picked ? .18 : 0),
        borderRadius: BorderRadius.circular(plain ? 0 : 18),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          onLongPress: onHold,
          onSecondaryTap: onHold,
          child: Padding(
            padding: plain
                ? const EdgeInsets.fromLTRB(20, 12, 20, 12)
                : const EdgeInsets.fromLTRB(6, 6, 10, 6),
            child: Row(
              children: [
                VibeTypingOverlay(
                  on: typing,
                  child: CoreMuteMark(
                    muted: chat.muted,
                    child: CoreOnlineDot(
                      account: account,
                      person: chat.direct ? chat.person : null,
                      ring: cs.surfaceContainerLowest,
                      child: CorePicture(
                        account: account,
                        url: chat.picture,
                        name: chat.name,
                        // classic: people round, groups square
                        corner: !plain ? null : (chat.direct ? 26 : 14),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              chat.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: chat.fresh
                                    ? FontWeight.w700
                                    : plain
                                    ? FontWeight.w500
                                    : FontWeight.w600,
                                color: cs.onSurface,
                              ),
                            ),
                          ),
                          if (chat.pinned)
                            Padding(
                              padding: const EdgeInsets.only(left: 4),
                              child: Icon(
                                KeeprIcons.push_pin,
                                size: 13,
                                color: cs.onSurfaceVariant,
                              ),
                            ),
                          if (time != null && line == null)
                            Padding(
                              padding: const EdgeInsets.only(left: 8),
                              child: Text(
                                time.localizedTimeShort(context),
                                style: small.copyWith(
                                  fontSize: plain ? 12 : null,
                                  color: chat.fresh ? cs.primary : null,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Row(
                        children: [
                          Expanded(
                            child: line != null
                                ? Text(line!, maxLines: 1, style: small)
                                : CorePreview(chat, style: small),
                          ),
                          CoreCount(chat.unread, dot: chat.markedUnread),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ));
  }
}

/// Knows whether someone is writing in a chat while its row shows.
class CoreTypingIn extends StatefulWidget {
  final CoreAccount account;
  final String chatId;
  final Widget Function(BuildContext context, bool on) builder;
  const CoreTypingIn({
    required this.account,
    required this.chatId,
    required this.builder,
    super.key,
  });

  @override
  State<CoreTypingIn> createState() => _CoreTypingInState();
}

class _CoreTypingInState extends State<CoreTypingIn> {
  late Stream<bool> _on = widget.account.typing(widget.chatId);

  @override
  void didUpdateWidget(CoreTypingIn old) {
    super.didUpdateWidget(old);
    if (old.chatId != widget.chatId || old.account != widget.account) {
      _on = widget.account.typing(widget.chatId);
    }
  }

  @override
  Widget build(BuildContext context) => StreamBuilder<bool>(
    stream: _on,
    builder: (context, s) => widget.builder(context, s.data ?? false),
  );
}

/// A small bell on a muted chat's picture.
class CoreMuteMark extends StatelessWidget {
  final bool muted;
  final Widget child;
  const CoreMuteMark({required this.muted, required this.child, super.key});

  @override
  Widget build(BuildContext context) {
    if (!muted) return child;
    final cs = Theme.of(context).colorScheme;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        child,
        Positioned(
          top: -2,
          right: -2,
          child: Container(
            width: 16,
            height: 16,
            decoration: BoxDecoration(
              color: cs.surfaceContainerHighest,
              shape: BoxShape.circle,
              border: Border.all(color: cs.surface, width: 1.5),
            ),
            child: Icon(
              KeeprIcons.notifications_off,
              size: 10,
              color: cs.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
  }
}

/// Someone wants to chat: accept or turn down right here.
class CoreInviteRow extends StatefulWidget {
  final CoreAccount account;
  final CoreChat chat;

  /// Accepted: open it.
  final VoidCallback onIn;
  const CoreInviteRow({
    required this.account,
    required this.chat,
    required this.onIn,
    super.key,
  });

  @override
  State<CoreInviteRow> createState() => _CoreInviteRowState();
}

class _CoreInviteRowState extends State<CoreInviteRow> {
  bool _busy = false;

  Future<void> _answer(bool yes) async {
    setState(() => _busy = true);
    final id = widget.chat.id;
    final ok = await coreTry(
      context,
      () => yes ? widget.account.accept(id) : widget.account.leave(id),
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok && yes) widget.onIn();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final chat = widget.chat;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
      child: Material(
        color: cs.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 8, 4, 8),
          child: Row(
            children: [
              CorePicture(
                account: widget.account,
                url: chat.picture,
                name: chat.name,
                size: 42,
                corner: VibeClassic.on && chat.direct ? 21 : null,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      chat.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      chat.direct || chat.from == null
                          ? 'Wants to chat with you'
                          : 'Invited by ${chat.from}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              if (_busy)
                const Padding(
                  padding: EdgeInsets.all(14),
                  child: SizedBox.square(
                    dimension: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                )
              else ...[
                IconButton(
                  tooltip: 'Turn down',
                  icon: Icon(KeeprIcons.close, color: cs.error),
                  onPressed: () => _answer(false),
                ),
                IconButton(
                  tooltip: 'Accept',
                  icon: Icon(KeeprIcons.check, color: cs.onSurface),
                  onPressed: () => _answer(true),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// A chat with new messages, as a card with a box to answer right there.
/// Folded it's one line with a round arrow.
class CoreFreshCard extends StatefulWidget {
  final CoreAccount account;
  final CoreChat chat;
  final bool foldable;
  final bool open;
  final VoidCallback onToggle;
  final VoidCallback onTap;
  final VoidCallback onHold;
  const CoreFreshCard({
    required this.account,
    required this.chat,
    required this.foldable,
    required this.open,
    required this.onToggle,
    required this.onTap,
    required this.onHold,
    super.key,
  });

  @override
  State<CoreFreshCard> createState() => _CoreFreshCardState();
}

class _CoreFreshCardState extends State<CoreFreshCard> {
  final _text = TextEditingController();
  bool _sending = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final words = _text.text.trim();
    if (words.isEmpty || _sending) return;
    setState(() => _sending = true);
    _text.clear();
    final ok = await coreTry(
      context,
      () => CorePq.say(widget.account, widget.chat, words),
    );
    if (!mounted) return;
    // not sent: the words come back
    if (!ok && _text.text.isEmpty) _text.text = words;
    setState(() => _sending = false);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final wall = (dark ? VibePalette.wallDark : VibePalette.wallLight) ?? cs;
    final card = Color.alphaBlend(
      wall.primaryContainer,
      dark ? const Color(0xFF1B1B1F) : const Color(0xFFF1F1F4),
    );
    final well = Color.alphaBlend(
      cs.surface,
      dark ? const Color(0xFF111318) : Colors.white,
    );
    final ink = wall.onPrimaryContainer;
    final chat = widget.chat;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: Material(
        color: card,
        borderRadius: BorderRadius.circular(26),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: widget.onTap,
          onLongPress: widget.onHold,
          onSecondaryTap: widget.onHold,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    CoreOnlineDot(
                      account: widget.account,
                      person: chat.direct ? chat.person : null,
                      ring: card,
                      child: CorePicture(
                        account: widget.account,
                        url: chat.picture,
                        name: chat.name,
                        size: 40,
                        corner: 10,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        chat.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: ink,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      chat.time?.localizedTimeShort(context) ?? '',
                      style: TextStyle(
                        fontSize: 13,
                        color: ink.withValues(alpha: .8),
                      ),
                    ),
                    const SizedBox(width: 8),
                    CoreCount(
                      chat.unread,
                      dot: true,
                      color: wall.primary,
                      ink: wall.onPrimary,
                    ),
                    if (widget.foldable) ...[
                      const SizedBox(width: 8),
                      Material(
                        color: well,
                        shape: const CircleBorder(),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: widget.onToggle,
                          child: SizedBox.square(
                            dimension: 32,
                            child: AnimatedRotation(
                              turns: widget.open ? .5 : 0,
                              duration: const Duration(milliseconds: 240),
                              child: Icon(
                                KeeprIcons.expand_more,
                                size: 22,
                                color: cs.onSurface,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                AnimatedSize(
                  duration: const Duration(milliseconds: 260),
                  curve: Curves.easeOutCubic,
                  alignment: Alignment.topCenter,
                  child: widget.open
                      ? _inside(cs, wall, well)
                      : const SizedBox(width: double.infinity),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _inside(ColorScheme cs, ColorScheme wall, Color well) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      const SizedBox(height: 10),
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
        decoration: BoxDecoration(
          color: well,
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(6),
            topRight: Radius.circular(18),
            bottomLeft: Radius.circular(18),
            bottomRight: Radius.circular(18),
          ),
        ),
        child: CoreTypingIn(
          account: widget.account,
          chatId: widget.chat.id,
          builder: (context, typing) => typing
              ? Text(
                  '••• typing',
                  style: TextStyle(
                    fontSize: 14.5,
                    height: 1.35,
                    color: cs.primary,
                  ),
                )
              : CorePreview(
                  widget.chat,
                  maxLines: 3,
                  style: TextStyle(
                    fontSize: 14.5,
                    height: 1.35,
                    color: cs.onSurface,
                  ),
                ),
        ),
      ),
      const SizedBox(height: 10),
      Row(
        children: [
          Expanded(
            child: SizedBox(
              height: 38,
              child: TextField(
                controller: _text,
                onSubmitted: (_) => _send(),
                textInputAction: TextInputAction.send,
                textCapitalization: TextCapitalization.sentences,
                style: TextStyle(fontSize: 14, color: cs.onSurface),
                decoration: InputDecoration(
                  hintText: 'Reply…',
                  isDense: true,
                  filled: true,
                  fillColor: well,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 9,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(19),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          // Open, or Send once something is typed
          ValueListenableBuilder(
            valueListenable: _text,
            builder: (context, value, _) {
              final empty = value.text.trim().isEmpty;
              return FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: wall.primary,
                  foregroundColor: wall.onPrimary,
                  shape: const StadiumBorder(),
                  minimumSize: const Size(0, 38),
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                ),
                onPressed: empty ? widget.onTap : _send,
                child: Text(empty ? 'Open' : 'Send'),
              );
            },
          ),
        ],
      ),
    ],
  );
}
