// SPDX-License-Identifier: AGPL-3.0-or-later

// A place in a chat on the new engine: a small map, its name, and whether
// it's live.
import 'package:flutter/material.dart';

import 'package:vibe/core/core_account.dart';
import 'package:vibe/core/core_messages.dart';
import 'package:vibe/vibe/chat/core_message_row.dart' show coreWho;
import 'package:vibe/vibe/chat/core_rich_text.dart';
import 'package:vibe/vibe/home/core_parts.dart';
import 'package:vibe/vibe/screens/chat/events/map_bubble.dart';
import 'package:vibe/vibe/vibe_live_location.dart' show VibeLive;

class CoreMapCard extends StatelessWidget {
  final CoreAccount account;
  final CoreMessage message;
  final Color color;
  final Color ink;
  const CoreMapCard({
    required this.account,
    required this.message,
    required this.color,
    required this.ink,
    super.key,
  });

  static bool fits(CoreMessage m) => VibeLive.parse(m.place) != null;

  @override
  Widget build(BuildContext context) {
    final m = message;
    final at = VibeLive.parse(m.place)!;
    String? word(String key, String part) {
      final v = m.extra[key];
      final w = v is Map ? v[part] : null;
      return w is String && w.isNotEmpty ? w : null;
    }

    final live = m.extra[VibeLive.liveKey];
    final until = live is Map && live['until'] is int
        ? live['until'] as int
        : null;
    final on =
        until != null &&
        (live as Map)['ended'] != true &&
        DateTime.now().millisecondsSinceEpoch < until;
    final name = word(VibeLive.placeKey, 'name');
    final who = m.mine ? 'Your' : "${coreWho(m)}'s";
    return MapBubble(
      latitude: at.latitude,
      longitude: at.longitude,
      meters: (VibeLive.accuracy(m.place) ?? 0) > 100
          ? VibeLive.accuracy(m.place)
          : null,
      title: name ?? (until == null ? null : '$who live location'),
      sub:
          word(VibeLive.placeKey, 'area') ??
          (until != null && !on ? 'Ended' : null),
      tag: on ? 'Live · ${VibeLive.left(until)} left' : null,
      live: on,
      color: color,
      ink: ink,
      picture: CorePicture(
        account: account,
        url: m.picture,
        name: coreWho(m),
        size: 34,
        corner: 17,
      ),
      onTap: () => coreOpenLink(context, account, m.place!),
    );
  }
}
