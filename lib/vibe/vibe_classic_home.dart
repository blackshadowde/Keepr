// SPDX-License-Identifier: AGPL-3.0-or-later

// The top of the home in the classic look, for both engines.
import 'package:flutter/material.dart';

import 'package:vibe/vibe/keepr_icons.dart';
import 'package:vibe/vibe/vibe_dm_pane.dart';
import 'package:vibe/vibe/vibe_haptics.dart';
import 'package:vibe/vibe/vibe_home_filters.dart';

/// Classic: the title with search, + and your own picture beside it.
class VibePlainTitle extends StatelessWidget {
  /// Yours, 32 across.
  final Widget picture;
  final String words;
  final VoidCallback onMe;
  final VoidCallback onSearch;
  final VoidCallback onAdd;
  final VoidCallback onHold;
  const VibePlainTitle({
    required this.picture,
    required this.words,
    required this.onMe,
    required this.onSearch,
    required this.onAdd,
    required this.onHold,
    super.key,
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
            icon: picture,
          ),
        ],
      ),
    ),
  );
}

/// All, Unread, Groups…: words with a line under the picked one; hold one to
/// change them.
class VibePlainTabs extends StatelessWidget {
  final VibeHomeFilter filter;
  final int fresh;
  final ValueChanged<VibeHomeFilter> onPick;
  const VibePlainTabs({
    required this.filter,
    required this.fresh,
    required this.onPick,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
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
  }
}
