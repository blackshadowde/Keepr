// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';

import 'package:flutter/material.dart';

import 'package:vibe/vibe/keepr_icons.dart';
import 'package:vibe/config/setting_keys.dart';
import 'package:vibe/vibe/vibe_dm_pane.dart';
import 'package:vibe/vibe/vibe_haptics.dart';
import 'package:vibe/vibe/vibe_motion.dart';
import 'package:vibe/vibe/vibe_settings_style.dart';

/// The filters under the home's title: which ones show, in which order, and
/// the one Keepr opens with. Kept on this phone.
abstract class VibeHomeFilters {
  static const _shownKey = 'chat.keepr.home_filters';
  static const _firstKey = 'chat.keepr.home_filter_first';

  /// Bumped when something changes, so the home redraws them.
  static final changes = ValueNotifier<int>(0);

  static VibeHomeFilter? _byName(Object? name) {
    for (final f in VibeHomeFilter.values) {
      if (f.name == name) return f;
    }
    return null;
  }

  /// The ones that show, in order (never empty).
  static List<VibeHomeFilter> get shown {
    try {
      final raw = AppSettings.store.getString(_shownKey);
      if (raw != null) {
        final list = [
          for (final n in jsonDecode(raw) as List) ?_byName(n),
        ];
        if (list.isNotEmpty) return list;
      }
    } catch (_) {}
    return VibeHomeFilter.values;
  }

  /// The one Keepr opens with; the first in the row when that one was
  /// taken out.
  static VibeHomeFilter get first {
    final list = shown;
    final f = _byName(AppSettings.store.getString(_firstKey));
    return f != null && list.contains(f)
        ? f
        : list.contains(VibeHomeFilter.all)
        ? VibeHomeFilter.all
        : list.first;
  }

  static Future<void> _save(List<VibeHomeFilter> list) async {
    await AppSettings.store.setString(
      _shownKey,
      jsonEncode([for (final f in list) f.name]),
    );
    changes.value++;
  }

  static Future<void> _setFirst(VibeHomeFilter f) async {
    await AppSettings.store.setString(_firstKey, f.name);
    changes.value++;
  }

  static String label(VibeHomeFilter f) => switch (f) {
    VibeHomeFilter.all => 'All',
    VibeHomeFilter.unread => 'Unread',
    VibeHomeFilter.groups => 'Groups',
    VibeHomeFilter.direct => 'Direct',
    VibeHomeFilter.spaces => 'Spaces',
  };

  static IconData icon(VibeHomeFilter f) => switch (f) {
    VibeHomeFilter.all => KeeprIcons.forum,
    VibeHomeFilter.unread => KeeprIcons.mark_chat_unread,
    VibeHomeFilter.groups => KeeprIcons.group,
    VibeHomeFilter.direct => KeeprIcons.person,
    VibeHomeFilter.spaces => KeeprIcons.workspaces,
  };

  /// Hold a filter (or tap the sliders at the end of the row).
  static Future<void> edit(BuildContext context) => showVibeSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: VibeSettingsStyle.page(context),
    builder: (_) => const _EditFilters(),
  );
}

class _EditFilters extends StatefulWidget {
  const _EditFilters();

  @override
  State<_EditFilters> createState() => _EditFiltersState();
}

class _EditFiltersState extends State<_EditFilters> {
  late final List<VibeHomeFilter> _shown = [...VibeHomeFilters.shown];

  void _change(VoidCallback f) {
    VibeHaptics.selection();
    setState(f);
    VibeHomeFilters._save(_shown);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final text = VibeSettingsStyle.text(context);
    final sub = VibeSettingsStyle.text2(context);
    final first = VibeHomeFilters.first;
    final out = [
      for (final f in VibeHomeFilter.values)
        if (!_shown.contains(f)) f,
    ];
    final name = TextStyle(
      fontSize: 15.5,
      fontWeight: FontWeight.w600,
      color: text,
    );
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.only(bottom: 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 14),
              child: Text(
                'Filters',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: text,
                ),
              ),
            ),
            VibeCard(
              margin: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                ReorderableListView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  buildDefaultDragHandles: false,
                  proxyDecorator: (child, _, _) => Material(
                    color: cs.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(18),
                    elevation: 4,
                    child: child,
                  ),
                  itemCount: _shown.length,
                  onReorder: (from, to) => _change(() {
                    final f = _shown.removeAt(from);
                    _shown.insert(to > from ? to - 1 : to, f);
                  }),
                  itemBuilder: (context, i) {
                    final f = _shown[i];
                    final opens = f == first;
                    return SizedBox(
                      key: ValueKey(f),
                      height: 58,
                      child: Row(
                        children: [
                          // drag here to move it
                          ReorderableDragStartListener(
                            index: i,
                            child: Semantics(
                              label: 'Move ${VibeHomeFilters.label(f)}',
                              child: SizedBox(
                                width: 52,
                                height: 58,
                                child: Icon(
                                  KeeprIcons.drag_indicator,
                                  color: sub,
                                ),
                              ),
                            ),
                          ),
                          Expanded(
                            child: Text(VibeHomeFilters.label(f), style: name),
                          ),
                          // the one Keepr opens with
                          Material(
                            color: opens
                                ? cs.primaryContainer
                                : Colors.transparent,
                            shape: const StadiumBorder(),
                            clipBehavior: Clip.antiAlias,
                            child: InkWell(
                              onTap: opens
                                  ? null
                                  : () async {
                                      VibeHaptics.selection();
                                      await VibeHomeFilters._setFirst(f);
                                      if (mounted) setState(() {});
                                    },
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 13,
                                  vertical: 9,
                                ),
                                child: Text(
                                  opens ? 'Default' : 'Make default',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: opens ? cs.onPrimaryContainer : sub,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: 'Remove',
                            // one always stays
                            onPressed: _shown.length < 2
                                ? null
                                : () => _change(() => _shown.remove(f)),
                            icon: const Icon(KeeprIcons.remove_circle),
                          ),
                          const SizedBox(width: 4),
                        ],
                      ),
                    );
                  },
                ),
              ],
            ),
            AnimatedSize(
              duration: const Duration(milliseconds: 260),
              curve: Curves.easeOutCubic,
              alignment: Alignment.topCenter,
              child: out.isEmpty
                  ? const SizedBox(width: double.infinity)
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const VibeSectionLabel('Add back'),
                        VibeCard(
                          margin: const EdgeInsets.symmetric(horizontal: 16),
                          children: [
                            for (final f in out)
                              VibeSettingsRow(
                                icon: VibeHomeFilters.icon(f),
                                title: VibeHomeFilters.label(f),
                                trailing: Icon(
                                  KeeprIcons.add_circle,
                                  color: cs.primary,
                                ),
                                onTap: () => _change(() => _shown.add(f)),
                              ),
                          ],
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
