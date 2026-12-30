// SPDX-License-Identifier: AGPL-3.0-or-later

// Who's writing in a chat on the new engine, looking like their next message.
import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:vibe/core/core_account.dart';
import 'package:vibe/core/core_chats.dart';
import 'package:vibe/core/core_room.dart';
import 'package:vibe/utils/string_color.dart';
import 'package:vibe/vibe/home/core_panes.dart' show openCorePage;
import 'package:vibe/vibe/home/core_parts.dart';
import 'package:vibe/vibe/screens/chat/typing_indicators.dart'
    show VibeTypingDots;
import 'package:vibe/vibe/vibe_handle.dart';
import 'package:vibe/vibe/vibe_message.dart'
    show VibeBubblePainter, VibeCardColours, VibeTimeFlow, vibeTime;
import 'package:vibe/vibe/vibe_text_size.dart';
import 'package:vibe/vibe/vibe_typing_style.dart';

/// Keeps the dots a moment after someone stops: "stopped" usually comes just
/// before the message itself.
class CoreTypers {
  final VoidCallback changed;
  CoreTypers(this.changed);

  static const hold = Duration(seconds: 3);
  final _going = <String, Timer>{};
  List<String> all = const [];

  /// Their message just took over from the dots.
  bool handing = false;

  void now(List<String> live) {
    handing = false;
    for (final id in live) {
      _going.remove(id)?.cancel();
    }
    for (final id in all) {
      if (live.contains(id) || _going.containsKey(id)) continue;
      _going[id] = Timer(hold, () {
        _drop(id);
        changed();
      });
    }
    all = [...live, ..._going.keys];
  }

  /// A message from them is here.
  void came(String id) {
    if (!all.contains(id)) return;
    _drop(id);
    handing = all.isEmpty;
  }

  void _drop(String id) {
    _going.remove(id)?.cancel();
    all = [
      for (final a in all)
        if (a != id) a,
    ];
  }

  void close() {
    for (final t in _going.values) {
      t.cancel();
    }
  }
}

/// People's own typing indicators, kept in your direct chats the way today's
/// Keepr does it, so both show them.
abstract class CoreTypingStyle {
  static VibeTypingStyle? of(CoreRoom? room, String person) =>
      VibeTypingStyle.read(
        room
            ?.states(VibeTypingStyle.type)
            .where((s) => s.key == person && s.sender == person)
            .firstOrNull
            ?.content,
      );

  static Future<void> _put(CoreAccount account, CoreChat chat) async {
    final who = chat.person;
    if (!chat.direct || chat.invited || who == null) return;
    // only for those who may see your status
    if (!account.statuses.mayShow(who)) return;
    String sign(VibeTypingStyle? s) =>
        s == null || !s.isCustom ? '' : jsonEncode(s.toContent());
    final mine = VibeTypingStyle.mine();
    try {
      final there = (await account.states(chat.id, VibeTypingStyle.type))
          .where((s) => s.key == account.id)
          .firstOrNull;
      if (sign(VibeTypingStyle.read(there?.content)) == sign(mine)) return;
      await account.setState(
        chat.id,
        VibeTypingStyle.type,
        mine.isCustom ? mine.toContent() : const {},
        key: account.id,
      );
    } catch (_) {
      // the next time this chat opens
    }
  }

  /// A direct chat opened: yours goes there if it isn't yet.
  static Future<void> share(CoreAccount account, CoreChat chat) =>
      _put(account, chat);

  static Future<void> save(CoreAccount account, VibeTypingStyle s) async {
    await VibeTypingStyle.keep(s);
    for (final c in account.chats.all.toList()) {
      // changed again meanwhile: that one goes round itself
      if (VibeTypingStyle.mine().toContent().toString() !=
          s.toContent().toString()) {
        return;
      }
      await _put(account, c);
    }
  }

  static void open(BuildContext context, CoreAccount account) => openCorePage(
    context,
    (_) => VibeTypingStylePage(
      name: account.id.split(':').first.substring(1),
      onSave: (s) => save(account, s),
    ),
  );
}

class CoreTypingRow extends StatelessWidget {
  final CoreAccount account;
  final List<CorePerson> people;

  /// They wrote the newest message too: the dots join its card.
  final ({ValueNotifier<double> card, DateTime time})? joins;
  final bool handing;

  /// Groups say who it is.
  final bool names;

  /// Their own way of showing it, when it's one person who has one.
  final VibeTypingStyle? style;
  const CoreTypingRow({
    required this.account,
    required this.people,
    required this.names,
    this.joins,
    this.handing = false,
    this.style,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final typing = people.isNotEmpty;
    // the room shrinks as fast as their message grows, so the chat above
    // moves once
    final time = handing
        ? const Duration(milliseconds: 387)
        : const Duration(milliseconds: 200);
    final fade = handing ? Duration.zero : time;
    return AnimatedSize(
      duration: time,
      curve: handing ? Curves.easeOutCubic : Curves.easeOut,
      alignment: Alignment.topCenter,
      child: AnimatedOpacity(
        duration: fade,
        opacity: typing ? 1 : 0,
        child: AnimatedSlide(
          duration: fade,
          curve: Curves.easeOut,
          offset: typing ? Offset.zero : const Offset(0, .25),
          child: !typing
              ? const SizedBox(width: double.infinity)
              : Padding(
                  padding: EdgeInsets.fromLTRB(
                    12,
                    joins == null ? 6 : 0,
                    12,
                    4,
                  ),
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: _Card(this),
                  ),
                ),
        ),
      ),
    );
  }
}

class _Card extends StatelessWidget {
  final CoreTypingRow row;
  const _Card(this.row);

  static const _pic = 30.0, _gap = 3.0, _reach = _pic / 2 + _gap;

  static String _name(CorePerson p) => p.name ?? formatDisplayHandle(p.id);

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final people = row.people;
    final who = people.first;
    final name = _name(who);
    final tint = dark
        ? name.colorScheme.primaryContainer
        : name.colorScheme.primary;
    final color = VibeCardColours.theirs(context, name);
    final meta = cs.onSurface.withValues(alpha: .62);
    final names = switch (people.length) {
      1 => name,
      2 => '$name and ${_name(people[1])}',
      _ => '$name, ${_name(people[1])} and ${people.length - 2} more',
    };
    final style = people.length == 1 ? row.style : null;
    final dots = style != null
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (style.emojis.isNotEmpty)
                VibeTypingEmojis(style)
              else
                VibeTypingDots(color: tint, scale: 1.4),
              if (style.text.isNotEmpty)
                Text(
                  style.text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12.5, color: meta),
                ),
            ],
          )
        : Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        // the others, small, before the dots
        for (final p in people.skip(1).take(2))
          Padding(
            padding: const EdgeInsets.only(right: 4),
            child: CorePicture(
              account: row.account,
              url: p.picture,
              name: _name(p),
              size: 20,
              corner: 10,
            ),
          ),
        if (people.length > 1) const SizedBox(width: 4),
        VibeTypingDots(color: tint, scale: 1.4),
      ],
    );
    final j = row.joins;
    Widget card(double wide) {
      final min = math.max(0.0, wide - _reach);
      return ConstrainedBox(
        constraints: BoxConstraints(minWidth: min),
        child: CustomPaint(
          painter: VibeBubblePainter(
            color: color,
            left: true,
            top: j == null ? 20 : 0,
            bottom: 20,
            farTop: j == null ? 20 : 0,
            farBottom: 20,
            reach: _reach,
            cut: true,
            line: j == null ? null : cs.onSurface.withValues(alpha: .12),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (j == null && row.names)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 2),
                    child: Text(
                      names,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: VibeTextSize.message * .84,
                        height: 1.3,
                        color: tint,
                      ),
                    ),
                  ),
                if (j == null)
                  dots
                else
                  VibeTimeFlow(
                    minWidth: math.max(0.0, min - 28),
                    content: dots,
                    trailing: Text(
                      vibeTime(j.time),
                      style: TextStyle(fontSize: 11, height: 1.2, color: meta),
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
    }

    return Semantics(
      label: people.length == 1 ? '$names is typing' : '$names are typing',
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          CorePicture(
            account: row.account,
            url: who.picture,
            name: name,
            size: _pic,
            corner: _pic / 2,
          ),
          const SizedBox(width: _gap),
          Flexible(
            child: j == null
                ? card(0)
                : ValueListenableBuilder<double>(
                    valueListenable: j.card,
                    builder: (_, w, _) => card(w),
                  ),
          ),
        ],
      ),
    );
  }
}
