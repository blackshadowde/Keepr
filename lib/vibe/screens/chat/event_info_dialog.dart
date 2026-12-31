// SPDX-FileCopyrightText: 2019-Present Christian Kußowski
// SPDX-FileCopyrightText: 2019-Present Contributors to FluffyChat
//
// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';

import 'package:vibe/vibe/keepr_icons.dart';
import 'package:vibe/config/app_config.dart';
import 'package:vibe/l10n/l10n.dart';
import 'package:vibe/utils/adaptive_bottom_sheet.dart';
import 'package:vibe/utils/date_time_extension.dart';
import 'package:vibe/widgets/avatar.dart';
import 'package:vibe/utils/matrix_sdk_extensions/matrix_locals.dart';
import 'package:vibe/vibe/vibe_settings_style.dart';
import 'package:vibe/vibe/vibe_pq.dart';
import 'package:flutter/material.dart';
import 'package:matrix/matrix.dart';

extension EventInfoDialogExtension on Event {
  void showInfoDialog(BuildContext context, {Timeline? timeline}) =>
      showAdaptiveBottomSheet(
        context: context,
        builder: (context) => EventInfoDialog(
          l10n: L10n.of(context),
          event: this,
          timeline: timeline,
        ),
      );
}

class EventInfoDialog extends StatelessWidget {
  final Event event;
  final L10n l10n;

  /// Lets Seen by count people who read a newer message too.
  final Timeline? timeline;

  const EventInfoDialog({
    required this.event,
    required this.l10n,
    this.timeline,
    super.key,
  });

  /// Who read this message (or a newer one), with when.
  Map<String, ({String name, DateTime time})> _seen() {
    final me = event.room.client.userID;
    final out = <String, ({String name, DateTime time})>{};
    void add(Event e) {
      for (final r in e.receipts) {
        if (r.user.id == me || out.containsKey(r.user.id)) continue;
        out[r.user.id] = (name: r.user.calcDisplayname(), time: r.time);
      }
    }

    final list = timeline?.events;
    if (list == null) {
      add(event);
      return out;
    }
    for (final e in list) {
      add(e);
      if (e.eventId == event.eventId) break;
    }
    return out;
  }

  String prettyJson(MatrixEvent event) {
    const decoder = JsonDecoder();
    const encoder = JsonEncoder.withIndent('    ');
    final object = decoder.convert(jsonEncode(event.toJson()));
    return encoder.convert(object);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final originalSource = event.originalSource;
    final mine = event.senderId == event.room.client.userID;
    final sender = event.senderFromMemoryOrFallback;
    final seen = _seen();
    final names = seen.values.toList();
    final device = originalSource?.content.tryGet<String>('device_id');
    final status = event.status;
    String at(DateTime t) => t.localizedTime(context);
    return Material(
      color: cs.surface,
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(0, 8, 0, 28),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 14),
            child: Text(
              L10n.of(context).messageInfo,
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
            ),
          ),
          // the message itself, as a card on its side
          Align(
            alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
            child: Container(
              margin: const EdgeInsets.fromLTRB(20, 0, 20, 16),
              constraints: const BoxConstraints(maxWidth: 300),
              padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 11),
              decoration: BoxDecoration(
                color: mine ? cs.primaryContainer : cs.surfaceContainerHigh,
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(22),
                  topRight: const Radius.circular(22),
                  bottomLeft: Radius.circular(mine ? 22 : 6),
                  bottomRight: Radius.circular(mine ? 6 : 22),
                ),
              ),
              child: Text(
                event.calcLocalizedBodyFallback(
                  MatrixLocals(L10n.of(context)),
                  hideReply: true,
                ),
                maxLines: 6,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 15.5,
                  height: 1.35,
                  color: mine ? cs.onPrimaryContainer : cs.onSurface,
                ),
              ),
            ),
          ),
          VibeCard(
            children: [
              if (!mine)
                VibeSettingsRow(
                  leading: Avatar(
                    mxContent: sender.avatarUrl,
                    name: sender.calcDisplayname(),
                    client: event.room.client,
                    size: 40,
                  ),
                  title: sender.calcDisplayname(),
                  subtitle: event.senderId,
                ),
              VibeSettingsRow(
                icon: KeeprIcons.done,
                title: 'Sent',
                subtitle: at(event.originServerTs),
              ),
              VibeSettingsRow(
                icon: status.isError
                    ? KeeprIcons.error_outline
                    : status.isSending
                    ? KeeprIcons.schedule
                    : KeeprIcons.done_all,
                color: status.isError ? cs.error : null,
                title: status.isError
                    ? "Couldn't be sent"
                    : status.isSending
                    ? 'Waiting to send'
                    : 'Delivered',
              ),
              if (names.isNotEmpty)
                VibeSettingsRow(
                  icon: KeeprIcons.visibility,
                  title: 'Seen by',
                  wrap: true,
                  subtitle: [
                    for (final n in names.take(3)) '${n.name}, ${at(n.time)}',
                    if (names.length > 3) 'and ${names.length - 3} more',
                  ].join('\n'),
                  last: true,
                ),
            ],
          ),
          const SizedBox(height: 4),
          VibeCard(
            children: [
              VibeSettingsRow(
                icon: originalSource != null
                    ? KeeprIcons.lock
                    : KeeprIcons.lock_open,
                title: originalSource != null ? 'Encrypted' : 'Not encrypted',
                subtitle: originalSource == null
                    ? 'People who run the server can read it'
                    : device != null
                    ? 'Sent from the device $device'
                    : 'Only the people in this chat can read it',
              ),
              // the extra post-quantum lock (direct chats between Keepr
              // devices): whether this message had it
              if (originalSource != null &&
                  event.room.isDirectChat &&
                  event.type == EventTypes.Message)
                Builder(
                  builder: (context) {
                    final sealed = VibePq.sealed(event);
                    return VibeSettingsRow(
                      icon: sealed == true
                          ? KeeprIcons.enhanced_encryption
                          : KeeprIcons.lock_outline,
                      title: sealed == null
                          ? 'Quantum-safe (beta): no'
                          : 'Quantum-safe (beta): yes',
                      wrap: true,
                      subtitle: sealed == null
                          ? 'Sent with the usual encryption only'
                          : sealed
                          ? 'Sealed with ML-KEM-768 and opened on this phone'
                          : 'Sealed, but this phone can\'t open it yet',
                    );
                  },
                ),
              VibeSettingsRow(
                icon: KeeprIcons.code,
                title: 'Technical details',
                subtitle: 'For reporting a problem',
                last: true,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => _source(context)),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// The raw message, and how it arrived encrypted.
  Widget _source(BuildContext context) {
    final theme = Theme.of(context);
    final originalSource = event.originalSource;
    Widget block(String text) => Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Material(
        borderRadius: BorderRadius.circular(AppConfig.borderRadius),
        color: theme.colorScheme.surfaceContainer,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          scrollDirection: Axis.horizontal,
          child: SelectableText(
            text,
            style: TextStyle(color: theme.colorScheme.onSurface),
          ),
        ),
      ),
    );
    return VibeTitledPage(
      title: 'Technical details',
      children: [
        VibeSectionLabel(L10n.of(context).sourceCode),
        block(prettyJson(MatrixEvent.fromJson(event.toJson()))),
        if (event.messageType != MessageTypes.BadEncrypted &&
            originalSource != null) ...[
          VibeSectionLabel(L10n.of(context).encrypted),
          block(prettyJson(originalSource)),
        ],
      ],
    );
  }
}
