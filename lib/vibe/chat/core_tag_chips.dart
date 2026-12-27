// SPDX-License-Identifier: AGPL-3.0-or-later

// What stands by someone's name in a group (Owner, Admin, Mod and their
// group tag), and the pane where you pick yours.
import 'dart:async';

import 'package:flutter/material.dart';

import 'package:vibe/core/core_account.dart';
import 'package:vibe/core/core_chats.dart';
import 'package:vibe/core/core_tags.dart';
import 'package:vibe/vibe/home/core_parts.dart';
import 'package:vibe/vibe/vibe_haptics.dart';
import 'package:vibe/vibe/vibe_member_tags.dart' show VibeRoleChip;
import 'package:vibe/vibe/vibe_motion.dart';
import 'package:vibe/vibe/vibe_settings_style.dart';

/// The chips by [who]'s name. In an [encrypted] group a tag that isn't known
/// yet is asked for.
List<Widget> coreChips(
  CoreAccount account,
  CorePerson who, {
  required bool encrypted,
}) {
  final role = switch (who.role) {
    CoreRole.owner => 'Owner',
    CoreRole.admin => 'Admin',
    CoreRole.mod => 'Mod',
    CoreRole.member => null,
  };
  final tag = encrypted ? account.tags.of(who.id) : null;
  return [
    if (role != null) VibeRoleChip(role),
    if (tag != null) CoreTagChip(account: account, tag: tag),
  ];
}

class CoreTagChip extends StatelessWidget {
  final CoreAccount account;
  final CoreTag tag;
  const CoreTagChip({required this.account, required this.tag, super.key});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(3, 2, 6, 2),
      decoration: BoxDecoration(
        color: cs.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(5),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 4,
        children: [
          CorePicture(
            account: account,
            url: tag.picture,
            name: tag.tag,
            size: 14,
            corner: 4,
          ),
          Text(
            tag.tag,
            style: TextStyle(
              fontSize: 11,
              height: 1.3,
              fontWeight: FontWeight.w800,
              letterSpacing: .3,
              color: cs.onSurface,
            ),
          ),
        ],
      ),
    );
  }
}

/// Which group's tag shows by your name.
abstract class CoreTagPane {
  static Future<void> show(BuildContext context, CoreAccount account) async {
    final groups = [...account.tags.groups]
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    const none = '';
    final now = account.tags.mine?.group ?? none;
    final to = await showVibeSheet<String>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: VibeSettingsStyle.page(context),
      builder: (ctx) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(ctx).height * .75,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Group tag',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 10),
              Flexible(
                child: RadioGroup<String>(
                  groupValue: now,
                  onChanged: (v) => Navigator.pop(ctx, v),
                  child: ListView(
                    shrinkWrap: true,
                    padding: const EdgeInsets.only(bottom: 12),
                    children: [
                      const RadioListTile<String>(
                        value: none,
                        title: Text('No tag'),
                      ),
                      for (final g in groups)
                        RadioListTile<String>(
                          value: g.id,
                          title: Text(
                            g.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          secondary: CoreTagChip(
                            account: account,
                            tag: CoreTag(
                              CoreTag.of(g.name),
                              picture: g.picture,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (to == null || to == now || !context.mounted) return;
    VibeHaptics.selection();
    final CoreChat? group = groups.where((g) => g.id == to).firstOrNull;
    await coreTry(context, () => account.tags.pick(group));
  }
}
