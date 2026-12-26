// SPDX-License-Identifier: AGPL-3.0-or-later

// A place in a chat on the new engine: a small map, its name, and whether
// it's live.
import 'package:flutter/material.dart';

import 'package:latlong2/latlong.dart';

import 'package:vibe/core/core_account.dart';
import 'package:vibe/core/core_chats.dart';
import 'package:vibe/core/core_messages.dart';
import 'package:vibe/vibe/chat/core_message_row.dart' show coreWho;
import 'package:vibe/vibe/chat/core_rich_text.dart';
import 'package:vibe/vibe/home/core_parts.dart';
import 'package:vibe/vibe/screens/chat/events/map_bubble.dart';
import 'package:vibe/vibe/vibe_haptics.dart';
import 'package:vibe/vibe/vibe_live_location.dart'
    show VibeLive, VibeStopButton;
import 'package:vibe/vibe/vibe_live_map.dart';
import 'package:vibe/vibe/vibe_map.dart' show vibeDistance, vibeMeters;

class CoreMapCard extends StatelessWidget {
  final CoreAccount account;
  final CoreChat chat;

  /// The chat's messages, for everyone who's sharing in it.
  final CoreMessages? Function() messages;
  final CoreMessage message;
  final Color color;
  final Color ink;
  const CoreMapCard({
    required this.account,
    required this.chat,
    required this.messages,
    required this.message,
    required this.color,
    required this.ink,
    super.key,
  });

  static bool fits(CoreMessage m) => VibeLive.parse(m.place) != null;

  static VibeLiveShare? _share(CoreAccount account, CoreMessage m) {
    final live = m.extra[VibeLive.liveKey];
    final geo = m.place;
    if (live is! Map<String, Object?> || geo == null || m.id == null) {
      return null;
    }
    return (
      id: m.id!,
      person: m.sender,
      name: coreWho(m),
      picture: (size) => CorePicture(
        account: account,
        url: m.picture,
        name: coreWho(m),
        size: size,
        corner: size / 2,
      ),
      start: m.time.millisecondsSinceEpoch,
      geo: geo,
      live: live,
    );
  }

  void _openLive(BuildContext context, LatLng at) {
    final all = messages();
    final id = message.id;
    if (all == null || id == null) return;
    VibeHaptics.light();
    Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute<void>(
        builder: (_) => VibeLiveMap(
          focus: id,
          at: at,
          source: VibeLiveSource(
            chatId: chat.id,
            me: account.id,
            changes: all.changes,
            now: () => [
              for (final m in all.all) ?_share(account, m),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // "updated 20 s ago" and the time left keep themselves right
    if (message.extra[VibeLive.liveKey] is! Map) return _card(context, null);
    VibeLive.whereAmI();
    return ListenableBuilder(
      listenable: Listenable.merge([VibeLive.changed, VibeLive.me]),
      builder: (context, _) => StreamBuilder<void>(
        stream: Stream<void>.periodic(const Duration(seconds: 10)),
        builder: (context, _) => _card(context, VibeLive.me.value),
      ),
    );
  }

  Widget _card(BuildContext context, LatLng? me) {
    final cs = Theme.of(context).colorScheme;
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
    final ts = live is Map && live['ts'] is int ? live['ts'] as int : null;
    final missed = live is Map && live['note'] is String;
    final far = me == null || m.mine
        ? null
        : '${vibeDistance(vibeMeters(me, at))} away';
    return MapBubble(
      latitude: at.latitude,
      longitude: at.longitude,
      meters: (VibeLive.accuracy(m.place) ?? 0) > 100
          ? VibeLive.accuracy(m.place)
          : null,
      title: until == null
          ? name
          : !on
          ? 'Live location ended'
          : m.mine
          ? 'Sharing live with ${chat.name}'
          : '${coreWho(m)} is sharing live',
      sub: until == null
          ? word(VibeLive.placeKey, 'area')
          : [
              '${on ? 'Updated' : 'Last here'} ${VibeLive.ago(ts)}',
              ?far,
            ].join(' · '),
      tag: on
          ? '${missed ? 'Missed check-in' : 'Live'} · '
                '${VibeLive.left(until)} left'
          : null,
      live: on,
      color: live is Map && m.mine ? cs.primaryContainer : color,
      ink: live is Map && m.mine ? cs.onPrimaryContainer : ink,
      action: on && m.mine && m.id != null && VibeLive.sharing(m.id!)
          ? VibeStopButton(onTap: () => VibeLive.stopLive(chat.id, m.id!))
          : null,
      picture: CorePicture(
        account: account,
        url: m.picture,
        name: coreWho(m),
        size: 34,
        corner: 17,
      ),
      onTap: () => on
          ? _openLive(context, at)
          : coreOpenLink(context, account, m.place!),
    );
  }
}
