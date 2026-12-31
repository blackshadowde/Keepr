// SPDX-License-Identifier: AGPL-3.0-or-later

// Beside a chat on a tablet: its details, its threads, one thread, or the
// search. Without room for it, it slides over the chat from the right.
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:vibe/vibe/keepr_icons.dart';
import 'package:vibe/vibe/vibe_light.dart';
import 'package:vibe/core/core_account.dart';
import 'package:vibe/core/core_chats.dart';
import 'package:vibe/core/core_messages.dart';
import 'package:vibe/core/core_words.dart';
import 'package:vibe/utils/date_time_extension.dart';
import 'package:vibe/vibe/chat/core_media.dart';
import 'package:vibe/vibe/chat/core_message_row.dart';
import 'package:vibe/vibe/chat/core_shared.dart';
import 'package:vibe/vibe/home/core_chat_sheet.dart';
import 'package:vibe/vibe/home/core_group.dart';
import 'package:vibe/vibe/home/core_panes.dart';
import 'package:vibe/vibe/home/core_parts.dart';
import 'package:vibe/vibe/home/core_person.dart';
import 'package:vibe/vibe/vibe_handle.dart';
import 'package:vibe/vibe/vibe_settings_style.dart';

/// Which one is open.
enum CoreSide { details, threads, thread, search }

/// How wide it is in a right pane of this width, and whether the chat still
/// has room beside it.
({double width, bool beside}) coreSideFit(double pane) => pane >= 840
    ? (width: 340, beside: true)
    : (width: math.min(360, pane - 48), beside: false);

/// The chat with its side. [move] goes from 0 (shut) to 1 (open).
class CoreSideLayout extends StatelessWidget {
  final Animation<double> move;
  final double pane;
  final Widget chat;
  final Widget? side;
  final VoidCallback onClose;
  const CoreSideLayout({
    required this.move,
    required this.pane,
    required this.chat,
    required this.side,
    required this.onClose,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final fit = coreSideFit(pane);
    final full = fit.width + CorePanes.gap;
    final media = MediaQuery.of(context);
    final side = this.side;
    const round = BorderRadius.all(Radius.circular(CorePanes.corner));
    return ColoredBox(
      color: VibeLight.page(
        context,
        Theme.of(context).colorScheme.surfaceContainerLowest,
      ),
      child: AnimatedBuilder(
        animation: move,
        // drawn once: only their places move
        child: RepaintBoundary(child: VibePageLight(child: chat)),
        builder: (context, chat) {
          final t = move.value;
          return Stack(
            children: [
              Positioned(
                left: 0,
                top: 0,
                bottom: 0,
                right: fit.beside ? full * t : 0,
                child: ClipRRect(borderRadius: round, child: chat),
              ),
              Positioned.fill(
                child: IgnorePointer(
                  ignoring: fit.beside || t == 0,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: onClose,
                    child: ColoredBox(
                      color: Colors.black.withValues(
                        alpha: fit.beside ? 0 : .54 * t,
                      ),
                    ),
                  ),
                ),
              ),
              if (side != null)
                Positioned(
                  top: 0,
                  bottom: 0,
                  width: fit.width,
                  right: -full * (1 - t),
                  child: RepaintBoundary(
                    child: ClipRRect(
                      borderRadius: round,
                      child: MediaQuery(
                        data: media.copyWith(
                          size: Size(fit.width, media.size.height),
                        ),
                        child: VibePageLight(child: side),
                      ),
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

/// A page of the side: its name, the cross, and what's under them.
class CoreSidePage extends StatelessWidget {
  final Widget title;
  final VoidCallback onClose;
  final Widget child;
  const CoreSidePage({
    required this.title,
    required this.onClose,
    required this.child,
    super.key,
  });

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: VibeLight.page(context, VibeSettingsStyle.page(context)),
    body: Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 12, 6),
          child: Row(
            children: [
              Expanded(child: title),
              const SizedBox(width: 8),
              VibeRoundButton(
                icon: KeeprIcons.close,
                tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
                onTap: onClose,
              ),
            ],
          ),
        ),
        Expanded(child: child),
      ],
    ),
  );
}

Widget coreSideTitle(String words) => Text(
  words,
  maxLines: 1,
  overflow: TextOverflow.ellipsis,
  style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
);

/// The chat's own page beside it.
class CoreDetails extends StatefulWidget {
  final CoreAccount account;
  final CoreChat chat;

  /// The newest photos and videos that are on this phone.
  final List<CoreMessage> photos;
  final ValueChanged<CoreMessage> onPhoto;
  final ValueChanged<CoreShared> onShared;
  final List<CoreSheetRow> here;
  final VoidCallback onClose;
  const CoreDetails({
    required this.account,
    required this.chat,
    required this.photos,
    required this.onPhoto,
    required this.onShared,
    required this.here,
    required this.onClose,
    super.key,
  });

  @override
  State<CoreDetails> createState() => _CoreDetailsState();
}

class _CoreDetailsState extends State<CoreDetails> {
  List<CorePerson> _people = const [];

  @override
  void initState() {
    super.initState();
    if (!widget.chat.direct) unawaited(_who());
  }

  Future<void> _who() async {
    try {
      final all = await widget.account.members(widget.chat.id);
      if (mounted) setState(() => _people = all);
    } catch (_) {
      // no connection: no pictures of them
    }
  }

  @override
  Widget build(BuildContext context) {
    final chat = widget.chat;
    final sub = TextStyle(fontSize: 14, color: VibeSettingsStyle.text2(context));
    final person = chat.person;
    return CoreSidePage(
      title: coreSideTitle('Details'),
      onClose: widget.onClose,
      child: ListView(
        padding: const EdgeInsets.only(bottom: 16),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 18),
            child: Row(
              children: [
                GestureDetector(
                  // a direct chat's picture opens their page
                  onTap: !chat.direct || person == null
                      ? null
                      : () => CorePersonPane.show(
                          context,
                          widget.account,
                          CorePerson(
                            id: person,
                            name: chat.name,
                            picture: chat.picture,
                          ),
                          chat: chat.id,
                        ),
                  child: CorePicture(
                    account: widget.account,
                    url: chat.picture,
                    name: chat.name,
                    size: 72,
                    corner: 20,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        chat.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 22,
                          height: 1.15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        chat.direct && person != null
                            ? formatDisplayHandle(person)
                            : coreMembers(chat.members),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: sub,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const VibeSectionLabel('Shared'),
          if (widget.photos.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
              child: Row(
                spacing: 6,
                children: [
                  for (var i = 0; i < 3; i++)
                    Expanded(
                      child: AspectRatio(
                        aspectRatio: 1,
                        child: i >= widget.photos.length
                            ? null
                            : _photo(widget.photos[i]),
                      ),
                    ),
                ],
              ),
            ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: CoreShared.rows(widget.onShared),
          ),
          if (_people.isNotEmpty) ...[
            const VibeSectionLabel('Members'),
            VibeCard(
              children: [
                VibeSettingsRow(
                  leading: _faces(context),
                  title: '',
                  onTap: () =>
                      CoreMembers.show(context, widget.account, chat),
                ),
              ],
            ),
          ],
          const VibeSectionLabel('This chat'),
          CoreChatSheet.beside(
            context,
            widget.account,
            chat,
            here: widget.here,
          ),
        ],
      ),
    );
  }

  Widget _photo(CoreMessage m) => Semantics(
    button: true,
    label: 'Photo',
    child: ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: GestureDetector(
        onTap: () => widget.onPhoto(m),
        child: CoreMediaPicture(account: widget.account, media: m.media!),
      ),
    ),
  );

  /// The first few, each a little over the one before.
  Widget _faces(BuildContext context) {
    final some = _people.take(5).toList();
    return SizedBox(
      width: 40.0 + (some.length - 1) * 28,
      height: 40,
      child: Stack(
        children: [
          for (final (i, p) in some.indexed)
            Positioned(
              left: i * 28,
              child: Container(
                padding: const EdgeInsets.all(2),
                decoration: BoxDecoration(
                  color: VibeSettingsStyle.card(context),
                  shape: BoxShape.circle,
                ),
                child: CorePicture(
                  account: widget.account,
                  url: p.picture,
                  name: p.name ?? p.id,
                  size: 36,
                  corner: 18,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// The search beside the chat: every message that fits, newest first.
class CoreFound extends StatelessWidget {
  final CoreAccount account;
  final TextEditingController words;
  final bool looking;

  /// Too few letters to look for.
  final bool short;
  final List<CoreMessage> hits;
  final int at;
  final ValueChanged<String> onChanged;
  final ValueChanged<int> onPick;
  final VoidCallback onClose;
  const CoreFound({
    required this.account,
    required this.words,
    required this.looking,
    required this.short,
    required this.hits,
    required this.at,
    required this.onChanged,
    required this.onPick,
    required this.onClose,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return CoreSidePage(
      title: TextField(
        controller: words,
        autofocus: true,
        onChanged: onChanged,
        textInputAction: TextInputAction.search,
        decoration: InputDecoration(
          hintText: 'Search this chat',
          prefixIcon: const Icon(KeeprIcons.search),
          filled: true,
          fillColor: cs.surfaceContainerHigh,
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(vertical: 12),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(22),
            borderSide: BorderSide.none,
          ),
        ),
      ),
      onClose: onClose,
      child: Column(
        children: [
          SizedBox(
            height: 2,
            child: looking ? const LinearProgressIndicator() : null,
          ),
          Expanded(
            child: hits.isEmpty
                ? Align(
                    alignment: const Alignment(0, -.7),
                    child: Text(
                      short || looking ? '' : 'No results',
                      style: TextStyle(color: cs.onSurfaceVariant),
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    itemCount: hits.length,
                    itemBuilder: (context, i) => _hit(context, cs, i),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _hit(BuildContext context, ColorScheme cs, int i) {
    final m = hits[i];
    final on = i == at;
    final quiet = TextStyle(
      fontSize: 13,
      color: cs.onSurfaceVariant,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10),
      child: Material(
        color: cs.primary.withValues(alpha: on ? .18 : 0),
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => onPick(i),
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CorePicture(
                  account: account,
                  url: m.picture,
                  name: coreWho(m),
                  size: 40,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              m.mine ? 'You' : coreWho(m),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(m.time.localizedTimeShort(context), style: quiet),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        (m.caption.isNotEmpty
                                ? m.caption
                                : coreShow(m.words).text)
                            .replaceAll('\n', ' '),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: quiet,
                      ),
                    ],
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
