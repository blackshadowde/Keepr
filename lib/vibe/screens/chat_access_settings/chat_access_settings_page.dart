// SPDX-FileCopyrightText: 2019-Present Christian Kußowski
// SPDX-FileCopyrightText: 2019-Present Contributors to FluffyChat
//
// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:vibe/l10n/l10n.dart';
import 'package:vibe/vibe/screens/chat_access_settings/chat_access_settings_controller.dart';
import 'package:vibe/utils/vibe_share.dart';
import 'package:vibe/utils/matrix_sdk_extensions/matrix_locals.dart';
import 'package:vibe/widgets/layouts/max_width_body.dart';
import 'package:vibe/vibe/vibe_settings_style.dart';
import 'package:flutter/material.dart' hide Visibility;
import 'package:matrix/matrix.dart';

class ChatAccessSettingsPageView extends StatelessWidget {
  final ChatAccessSettingsController controller;
  const ChatAccessSettingsPageView(this.controller, {super.key});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final room = controller.room;
    // each way in as a card; the chosen one is filled
    IconData joinIcon(JoinRules r) => switch (r) {
      JoinRules.public => Icons.public_rounded,
      JoinRules.knock => Icons.front_hand_rounded,
      JoinRules.restricted => Icons.workspaces_rounded,
      JoinRules.knockRestricted => Icons.workspaces_rounded,
      _ => Icons.group_rounded,
    };
    Widget choice(JoinRules r) {
      final on = room.joinRules == r;
      final can = !controller.joinRulesLoading && room.canChangeJoinRules;
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
        child: Material(
          color: on ? cs.primaryContainer : VibeSettingsStyle.card(context),
          borderRadius: BorderRadius.circular(24),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: can && !on ? () => controller.setJoinRule(r) : null,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: on ? cs.surface : cs.surfaceContainerHigh,
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: Icon(joinIcon(r), size: 20, color: cs.onSurface),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Text(
                      r.localizedString(
                        L10n.of(context),
                        controller.knownSpaceParents,
                      ),
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: on ? cs.onPrimaryContainer : cs.onSurface,
                      ),
                    ),
                  ),
                  Icon(
                    on
                        ? Icons.radio_button_checked_rounded
                        : Icons.radio_button_unchecked_rounded,
                    color: on ? cs.primary : cs.outline,
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return VibeTitledPage(
      title: 'Who can join',
      children: [
        StreamBuilder<Object>(
          stream: room.client.onRoomState.stream.where(
            (update) => update.roomId == controller.room.id,
          ),
          builder: (context, snapshot) {
            final canonicalAlias = room.canonicalAlias;
            final altAliases =
                room
                    .getState(EventTypes.RoomCanonicalAlias)
                    ?.content
                    .tryGetList<String>('alt_aliases') ??
                [];
            return MaxWidthBody(
              withScrolling: false,
              child: Column(
                mainAxisSize: .min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final joinRule in controller.availableJoinRules)
                    if (joinRule != JoinRules.private) choice(joinRule),
                  if ({
                    JoinRules.public,
                    JoinRules.knock,
                  }.contains(room.joinRules)) ...[
                    VibeSectionLabel(L10n.of(context).publicChatAddresses),
                    VibeCard(
                      children: [
                        if (canonicalAlias.isNotEmpty)
                          _AliasListTile(
                            alias: canonicalAlias,
                            onDelete:
                                room.canChangeStateEvent(
                                  EventTypes.RoomCanonicalAlias,
                                )
                                ? () => controller.deleteAlias(canonicalAlias)
                                : null,
                            isCanonicalAlias: true,
                          ),
                        for (final alias in altAliases)
                          _AliasListTile(
                            alias: alias,
                            onDelete:
                                room.canChangeStateEvent(
                                  EventTypes.RoomCanonicalAlias,
                                )
                                ? () => controller.deleteAlias(alias)
                                : null,
                          ),
                        FutureBuilder(
                          future: room.client.getLocalAliases(room.id),
                          builder: (context, snapshot) {
                            final localAddresses = snapshot.data;
                            if (localAddresses == null) {
                              return const SizedBox.shrink();
                            }
                            localAddresses.remove(room.canonicalAlias);
                            localAddresses.removeWhere(altAliases.contains);
                            return Column(
                              mainAxisSize: .min,
                              children: localAddresses
                                  .map(
                                    (alias) => _AliasListTile(
                                      alias: alias,
                                      published: false,
                                      onDelete: () =>
                                          controller.deleteAlias(alias),
                                    ),
                                  )
                                  .toList(),
                            );
                          },
                        ),
                        VibeSettingsRow(
                          icon: Icons.add_rounded,
                          title: L10n.of(context).createNewAddress,
                          onTap: controller.addAlias,
                          last: true,
                        ),
                      ],
                    ),
                    VibeCard(
                      children: [
                        FutureBuilder(
                          future: room.client.getRoomVisibilityOnDirectory(
                            room.id,
                          ),
                          builder: (context, snapshot) => VibeSwitchRow(
                            icon: Icons.search_rounded,
                            value: snapshot.data == Visibility.public,
                            title: L10n.of(context)
                                .chatCanBeDiscoveredViaSearchOnServer(
                                  room.client.userID!.domain!,
                                ),
                            onChanged: controller.setChatVisibilityOnDirectory,
                          ),
                        ),
                      ],
                    ),
                    VibeSectionLabel(L10n.of(context).areGuestsAllowedToJoin),
                    VibeCard(
                      children: [
                        RadioGroup(
                          groupValue: room.guestAccess,
                          onChanged: controller.setGuestAccess,
                          child: Column(
                            mainAxisSize: .min,
                            children: [
                              for (final guestAccess in GuestAccess.values)
                                RadioListTile<GuestAccess>.adaptive(
                                  enabled:
                                      !controller.guestAccessLoading &&
                                      room.canChangeGuestAccess,
                                  title: Text(
                                    guestAccess.getLocalizedString(
                                      MatrixLocals(L10n.of(context)),
                                    ),
                                  ),
                                  value: guestAccess,
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                  VibeSectionLabel(L10n.of(context).visibilityOfTheChatHistory),
                  VibeCard(
                    children: [
                      RadioGroup<HistoryVisibility>(
                        groupValue: room.historyVisibility,
                        onChanged:
                            controller.historyVisibilityLoading ||
                                !room.canChangeHistoryVisibility
                            ? (_) {}
                            : controller.setHistoryVisibility,
                        child: Column(
                          mainAxisSize: .min,
                          children: [
                            for (final historyVisibility
                                in HistoryVisibility.values)
                              RadioListTile<HistoryVisibility>.adaptive(
                                title: Text(
                                  historyVisibility.getLocalizedString(
                                    MatrixLocals(L10n.of(context)),
                                  ),
                                ),
                                value: historyVisibility,
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const VibeSectionLabel('Technical'),
                  VibeCard(
                    children: [
                      VibeSettingsRow(
                        icon: Icons.link_rounded,
                        title: L10n.of(context).globalChatId,
                        subtitle: room.id,
                        trailing: Icon(
                          Icons.copy_rounded,
                          size: 20,
                          color: cs.onSurfaceVariant,
                        ),
                        onTap: () => VibeShare.share(room.id, context),
                      ),
                      VibeSettingsRow(
                        icon: Icons.layers_rounded,
                        title: L10n.of(context).roomVersion,
                        subtitle:
                            room
                                .getState(EventTypes.RoomCreate)!
                                .content
                                .tryGet<String>('room_version') ??
                            'Unknown',
                        trailing: room.canSendEvent(EventTypes.RoomTombstone)
                            ? IconButton(
                                icon: const Icon(Icons.upgrade_rounded),
                                onPressed: controller.updateRoomAction,
                              )
                            : null,
                        last: true,
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                ],
              ),
            );
          },
        ),
      ],
    );
  }
}

class _AliasListTile extends StatelessWidget {
  const _AliasListTile({
    required this.alias,
    required this.onDelete,
    this.isCanonicalAlias = false,
    this.published = true,
  });

  final String alias;
  final void Function()? onDelete;
  final bool isCanonicalAlias;
  final bool published;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return ListTile(
      leading: isCanonicalAlias
          ? const Icon(Icons.star_rounded)
          : const Icon(Icons.link_rounded),
      title: InkWell(
        onTap: () => VibeShare.share('https://matrix.to/#/$alias', context),
        child: SelectableText(
          alias,
          style: TextStyle(
            color: theme.colorScheme.onSurface,
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      trailing: onDelete != null
          ? IconButton(
              color: theme.colorScheme.error,
              icon: const Icon(Icons.delete_rounded),
              onPressed: onDelete,
            )
          : null,
    );
  }
}

extension JoinRulesDisplayString on JoinRules {
  String localizedString(L10n l10n, Set<Room> spaceParents) {
    switch (this) {
      case JoinRules.public:
        return l10n.anyoneCanJoin;
      case JoinRules.invite:
        return l10n.invitedUsersOnly;
      case JoinRules.knock:
        return l10n.usersMustKnock;
      case JoinRules.private:
        return l10n.noOneCanJoin;
      case JoinRules.restricted:
        return l10n.spaceMemberOf(
          spaceParents
              .map((space) => space.getLocalizedDisplayname(MatrixLocals(l10n)))
              .join(', '),
        );
      case JoinRules.knockRestricted:
        return l10n.spaceMemberOfCanKnock(
          spaceParents
              .map((space) => space.getLocalizedDisplayname(MatrixLocals(l10n)))
              .join(', '),
        );
    }
  }
}
