// SPDX-License-Identifier: AGPL-3.0-or-later

// Emoji and stickers in place of the keyboard, on the new engine.
import 'dart:async';

import 'package:emoji_picker_flutter/emoji_picker_flutter.dart';
import 'package:flutter/material.dart';

import 'package:vibe/core/core_account.dart';
import 'package:vibe/core/core_messages.dart';
import 'package:vibe/core/core_room.dart';
import 'package:vibe/l10n/l10n.dart';
import 'package:vibe/vibe/home/core_parts.dart';
import 'package:vibe/vibe/screens/chat/chat_emoji_picker.dart' show NoRecent;
import 'package:vibe/vibe/vibe_palette.dart';
import 'package:vibe/vibe/vibe_settings_style.dart';

class CoreEmojiPanel extends StatelessWidget {
  final CoreAccount account;
  final CoreRoom room;
  final ValueChanged<String> onEmoji;
  final VoidCallback onBackspace;
  final ValueChanged<CoreSticker> onSticker;
  const CoreEmojiPanel({
    required this.account,
    required this.room,
    required this.onEmoji,
    required this.onBackspace,
    required this.onSticker,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final page = VibeSettingsStyle.page(context);
    final grey = VibeSettingsStyle.text2(context);
    return SizedBox(
      height: MediaQuery.sizeOf(context).height * .42,
      child: DefaultTabController(
        length: 2,
        child: Column(
          children: [
            TabBar(
              tabs: [
                Tab(text: L10n.of(context).emojis),
                Tab(text: L10n.of(context).stickers),
              ],
            ),
            Expanded(
              child: TabBarView(
                children: [
                  EmojiPicker(
                    onEmojiSelected: (_, e) => onEmoji(e.emoji),
                    onBackspacePressed: onBackspace,
                    config: Config(
                      locale: Localizations.localeOf(context),
                      emojiViewConfig: EmojiViewConfig(
                        noRecents: const NoRecent(),
                        backgroundColor: page,
                      ),
                      bottomActionBarConfig: const BottomActionBarConfig(
                        enabled: false,
                      ),
                      categoryViewConfig: CategoryViewConfig(
                        backspaceColor: grey,
                        iconColor: grey.withAlpha(150),
                        iconColorSelected: VibePalette.accent,
                        indicatorColor: VibePalette.accent,
                        backgroundColor: page,
                        dividerColor: VibeSettingsStyle.line(context),
                      ),
                      skinToneConfig: SkinToneConfig(
                        dialogBackgroundColor: VibeSettingsStyle.card(context),
                        indicatorColor: grey,
                      ),
                    ),
                  ),
                  _Stickers(account: account, room: room, onPick: onSticker),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Your own stickers and the chat's, pack by pack.
class _Stickers extends StatefulWidget {
  final CoreAccount account;
  final CoreRoom room;
  final ValueChanged<CoreSticker> onPick;
  const _Stickers({
    required this.account,
    required this.room,
    required this.onPick,
  });

  @override
  State<_Stickers> createState() => _StickersState();
}

typedef _Pack = ({String name, List<CoreSticker> all});

class _StickersState extends State<_Stickers> {
  // the same for every chat until Keepr is closed
  static final _mine = <String, _Pack>{};
  List<_Pack>? _packs;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    final me = widget.account.id;
    try {
      final own = _mine[me] ??= _read(
        await widget.account.kept('im.ponies.user_emotes'),
      );
      final here = await widget.room.packs();
      if (!mounted) return;
      setState(() => _packs = [if (own.all.isNotEmpty) own, ...here]);
    } catch (_) {
      if (mounted) setState(() => _packs = const []);
    }
  }

  static _Pack _read(Map<String, Object?>? j) {
    final images = j?['images'];
    return (
      name: 'Yours',
      all: [
        if (images is Map)
          for (final e in images.entries)
            if (e.value case {'url': final String url})
              CoreSticker(switch (e.value) {
                {'body': final String b} when b.isNotEmpty => b,
                _ => '${e.key}',
              }, url),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final packs = _packs;
    if (packs == null) return const Center(child: CircularProgressIndicator());
    if (packs.isEmpty) {
      return Center(
        child: Text(
          'No stickers here yet.',
          style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
      );
    }
    return CustomScrollView(
      slivers: [
        for (final p in packs) ...[
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
              child: Text(
                p.name,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            sliver: SliverGrid.builder(
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 92,
              ),
              itemCount: p.all.length,
              itemBuilder: (context, i) => InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () => widget.onPick(p.all[i]),
                child: Padding(
                  padding: const EdgeInsets.all(6),
                  child: CoreMxcPicture(
                    key: ValueKey(p.all[i].url),
                    account: widget.account,
                    url: p.all[i].url,
                    size: 80,
                  ),
                ),
              ),
            ),
          ),
        ],
        const SliverToBoxAdapter(child: SizedBox(height: 20)),
      ],
    );
  }
}
