// SPDX-License-Identifier: AGPL-3.0-or-later

// A message on the new engine, looking as in today's chat: one card per run,
// the picture nested beside the newest one, the time inside.
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';

import 'package:vibe/vibe/keepr_icons.dart';
import 'package:vibe/config/setting_keys.dart';
import 'package:vibe/core/core_account.dart';
import 'package:vibe/core/core_chats.dart';
import 'package:vibe/core/core_messages.dart';
import 'package:vibe/core/core_words.dart';
import 'package:vibe/utils/date_time_extension.dart';
import 'package:vibe/utils/string_color.dart';
import 'package:vibe/vibe/buddy/bujji_life.dart' show BujjiSpot;
import 'package:vibe/vibe/chat/core_big_files.dart';
import 'package:vibe/vibe/chat/core_call.dart';
import 'package:vibe/vibe/chat/core_link_preview.dart';
import 'package:vibe/vibe/chat/core_map_card.dart';
import 'package:vibe/vibe/chat/core_media.dart';
import 'package:vibe/vibe/chat/core_once.dart';
import 'package:vibe/vibe/chat/core_rich_text.dart';
import 'package:vibe/vibe/chat/core_tag_chips.dart';
import 'package:vibe/vibe/home/core_parts.dart';
import 'package:vibe/vibe/home/core_person.dart';
import 'package:vibe/vibe/vibe_animated_emoji.dart';
import 'package:vibe/vibe/vibe_effects.dart';
import 'package:vibe/vibe/vibe_entrance.dart';
import 'package:vibe/vibe/vibe_handle.dart';
import 'package:vibe/vibe/vibe_haptics.dart';
import 'package:vibe/vibe/vibe_call.dart' show VibeCall, VibeCallTile;
import 'package:vibe/vibe/vibe_link_preview.dart' show VibeLinkPreview;
import 'package:vibe/vibe/vibe_links.dart';
import 'package:vibe/vibe/vibe_live_location.dart'
    show VibeCheckInCard, VibeLive;
import 'package:vibe/vibe/vibe_low_data.dart';
import 'package:vibe/vibe/vibe_message.dart'
    show
        VibeBubblePainter,
        VibeCardColours,
        VibeCards,
        VibeFootCut,
        VibeTimeFlow,
        vibeTime;
import 'package:vibe/vibe/vibe_name_style.dart';
import 'package:vibe/vibe/vibe_palette.dart';
import 'package:vibe/vibe/vibe_save_all.dart';
import 'package:vibe/vibe/vibe_drop_menu.dart';
import 'package:vibe/vibe/vibe_heart_burst.dart' show VibeReactionHost;
import 'package:vibe/vibe/vibe_slash.dart' show VibeSlashBubble, VibeSwordField;
import 'package:vibe/vibe/vibe_swipe.dart';
import 'package:vibe/vibe/vibe_swipe_reply.dart';
import 'package:vibe/vibe/vibe_text_size.dart';
import 'package:vibe/vibe/vibe_classic.dart';
import 'package:vibe/vibe/vibe_threads.dart';

/// The effect a message was sent with.
VibeEffect? coreEffect(CoreMessage m) {
  final id = m.extra[VibeEffects.contentKey];
  return id is String ? VibeEffects.byId(id) : null;
}

String coreWho(CoreMessage m) => m.name ?? formatDisplayHandle(m.sender);

/// How a message sits among its neighbours. Worked out for the whole list
/// at once, so scrolling has nothing to compute.
class CorePlaced {
  final CoreMessage m;

  /// The first and last of a run (one person, close in time).
  final bool first, last;

  /// The first and last of a card; stickers and polls sit between cards.
  final bool cardFirst, cardLast;

  /// The card's width, shared by every message in it.
  final ValueNotifier<double>? card;

  /// A new day starts above it.
  final bool day;

  /// "Seen by Leo", on your newest read message only. Older ones have
  /// been [read] too and say nothing.
  final List<String> seen;
  final bool read;

  /// Photos sent together; this is the newest of them. Oldest first.
  final List<CoreMessage>? stack;

  /// The message above it in the same card.
  final CoreMessage? under;

  /// In a bubble of its own: tighter corners between those of one run.
  final bool bubbles;
  const CorePlaced(
    this.m, {
    required this.first,
    required this.last,
    required this.cardFirst,
    required this.cardLast,
    required this.card,
    required this.day,
    required this.seen,
    required this.read,
    this.stack,
    this.under,
    this.bubbles = false,
  });

  /// Nothing about it changed: its row can stay as it is.
  bool same(CorePlaced o) =>
      identical(m, o.m) &&
      first == o.first &&
      last == o.last &&
      cardFirst == o.cardFirst &&
      cardLast == o.cardLast &&
      identical(card, o.card) &&
      day == o.day &&
      read == o.read &&
      bubbles == o.bubbles &&
      identical(under, o.under) &&
      listEquals(seen, o.seen) &&
      _sameStack(o);

  bool _sameStack(CorePlaced o) {
    final a = stack, b = o.stack;
    if (a == null || b == null) return a == b;
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (!identical(a[i], b[i])) return false;
    }
    return true;
  }

  static bool inCard(CoreMessage m) =>
      m.extra[VibeLive.checkKey] is! Map &&
      m.extra[VibeCall.key] is! Map &&
      CoreBigFiles.info(m) == null &&
      switch (m.words.kind) {
        CoreKind.text => !(m.html == null && coreOnlyEmoji(m.words.text)),
        CoreKind.voice ||
        CoreKind.audio ||
        CoreKind.file ||
        CoreKind.locked ||
        CoreKind.other => true,
        CoreKind.location => !CoreMapCard.fits(m),
        CoreKind.photo || CoreKind.video => m.media != null,
        _ => false,
      };

  /// A photo or video: a narrow even edge of the card round it.
  static bool isMedia(CoreMessage? m) =>
      m != null &&
      m.media != null &&
      (m.words.kind == CoreKind.photo || m.words.kind == CoreKind.video);

  static bool _stacks(CoreMessage m) =>
      m.words.kind == CoreKind.photo &&
      m.media != null &&
      m.reply == null &&
      m.caption.isEmpty &&
      // a covered one is opened on its own
      !m.hidden &&
      m.threadReplies == 0 &&
      m.send != CoreSend.failed;

  /// [all] is oldest first; the answer is newest first, as the list shows it.
  static List<CorePlaced> place(
    List<CoreMessage> all, {
    required String me,
    required Map<String, ValueNotifier<double>> widths,

    /// The one person writing right now: their dots go on with the card of
    /// the newest message when that's theirs.
    String? typing,

    /// Each message in a bubble of its own (Customisation).
    bool bubbles = false,

    /// On their way out: the card closes above and below them.
    Set<String> going = const {},
  }) {
    bool apart(CoreMessage? m) =>
        bubbles || (m != null && going.contains(m.id));
    // photos in a row from one person, within two minutes of each other
    final stacks = <int, List<CoreMessage>>{};
    final inside = <int>{};
    for (var i = 0; i < all.length;) {
      if (!_stacks(all[i])) {
        i++;
        continue;
      }
      var j = i;
      while (j + 1 < all.length &&
          _stacks(all[j + 1]) &&
          all[j + 1].sender == all[i].sender &&
          all[j + 1].time.sameDay(all[j].time) &&
          all[j + 1].time.difference(all[j].time).inMinutes.abs() < 2) {
        j++;
      }
      if (j > i) {
        stacks[j] = all.sublist(i, j + 1);
        inside.addAll([for (var k = i; k < j; k++) k]);
      }
      i = j + 1;
    }
    bool run(CoreMessage a, CoreMessage b) =>
        a.note == null &&
        b.note == null &&
        a.sender == b.sender &&
        b.time.sameEnvironment(a.time) &&
        // an answer starts its own card
        b.reply == null;
    final out = <CorePlaced>[];
    final readers = <String>{};
    var told = false;
    // newest to oldest, for who has read up to where
    final seen = <int, List<String>>{};
    final read = <int>{};
    for (var i = all.length - 1; i >= 0; i--) {
      final m = all[i];
      readers.addAll(m.readers.where((r) => r != me));
      // whoever wrote after it has read it too
      if (!m.mine && m.note == null) readers.add(m.sender);
      if (!m.mine || m.note != null || readers.isEmpty) continue;
      read.add(i);
      if (!told) {
        told = true;
        seen[i] = readers.toList();
      }
    }
    bool joins(int i) =>
        inCard(all[i]) && !inside.contains(i) && !stacks.containsKey(i);
    ValueNotifier<double>? card;
    for (var i = 0; i < all.length; i++) {
      if (inside.contains(i)) continue;
      final m = all[i];
      final stack = stacks[i];
      final top = i - (stack == null ? 0 : stack.length - 1);
      final older = top > 0 ? all[top - 1] : null;
      final newer = i + 1 < all.length ? all[i + 1] : null;
      final first = older == null || !run(older, m);
      final goesOn =
          newer == null &&
          !bubbles &&
          typing == m.sender &&
          m.note == null &&
          stack == null &&
          inCard(m);
      final last = !goesOn && (newer == null || !run(m, newer));
      // a stack has a card of its own, nothing joins it
      final carded = m.note == null && stack == null && inCard(m);
      final cardFirst =
          first || !carded || apart(m) || apart(older) || !joins(top - 1);
      final cardLast =
          !goesOn &&
          (last || !carded || apart(m) || apart(newer) || !joins(i + 1));
      if (carded && cardFirst) {
        card = widths.putIfAbsent(m.key, () => ValueNotifier(0));
      }
      out.add(
        CorePlaced(
          m,
          first: first,
          last: last,
          cardFirst: cardFirst,
          cardLast: cardLast,
          // on its own it's as wide as its words, but it covers the message
          // it answers
          card: carded && (!bubbles || m.reply != null) ? card : null,
          bubbles: bubbles,
          day: top == 0 || !all[top].time.sameDay(all[top - 1].time),
          seen: seen[i] ?? const [],
          read: read.contains(i),
          stack: stack,
          under: carded && !cardFirst ? older : null,
        ),
      );
    }
    return out.reversed.toList();
  }
}

/// What a message can ask of its chat.
class CoreRowHost {
  final CoreAccount account;
  final CoreChat chat;
  final bool direct;
  final bool Function() encrypted;
  final bool Function() offline;
  final CorePerson Function(String id) person;
  final void Function(CoreMessage m, String id) onReplyTap;
  final void Function(CoreMessage m) onMedia;
  final void Function(CoreMessage m)? onThread;
  final void Function(CoreMessage m) onHold;

  /// Tapped twice: what Settings says.
  final void Function(CoreMessage m)? onTwice;
  final Future<void> Function(CoreMessage m, String key) onReact;
  final Future<void> Function(CoreMessage m, List<String> answers) onVote;
  final void Function(CoreMessage m) fetchReply;

  /// Swiped left: answer it. Held there: answer some of its words.
  final void Function(CoreMessage m, {bool quote})? Function() onReply;
  final Future<void> Function(CoreMessage m) onViewed;

  /// One was hidden on this device.
  final VoidCallback onHidden;
  final CoreMessages? Function() messages;
  const CoreRowHost({
    required this.account,
    required this.chat,
    required this.direct,
    required this.encrypted,
    required this.offline,
    required this.person,
    required this.onReplyTap,
    required this.onMedia,
    required this.onThread,
    required this.onHold,
    this.onTwice,
    required this.onReact,
    required this.onVote,
    required this.fetchReply,
    required this.onReply,
    required this.onViewed,
    required this.onHidden,
    required this.messages,
  });
}

class CoreMessageRow extends StatelessWidget {
  final CorePlaced at;
  final CoreRowHost host;

  /// Jumped to: a soft wash that fades away again.
  final bool lit;
  const CoreMessageRow({
    required this.at,
    required this.host,
    this.lit = false,
    super.key,
  });

  static const _pic = 30.0;
  static const _gap = 3.0;
  static const _reach = _pic / 2 + _gap;

  CoreMessage get m => at.m;

  /// The round picture at the foot of its row, or in the middle of it.
  static Widget _seat(bool low, Widget picture) =>
      low ? VibeBubblePainter.seat(picture, _pic) : picture;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final mine = m.mine;
    final ltr = Directionality.of(context) == TextDirection.ltr;
    // your messages sit on the other side
    final left = mine != ltr;
    final side = left ? TextDirection.ltr : TextDirection.rtl;
    final card = CorePlaced.inCard(m);
    final stack = at.stack;
    final look = _Look.of(context, m, dark, cs);
    // beside something tall the picture is at its foot
    final low = stack != null || CorePlaced.isMedia(m);
    final effect = coreEffect(m);

    Widget shown;
    if (card) {
      final c = at.card;
      shown = c == null
          ? _card(context, look, left, 0)
          : ValueListenableBuilder<double>(
              valueListenable: c,
              builder: (context, w, _) => _card(context, look, left, w),
            );
    } else {
      // marked too: the hold menu lifts just this, not the row
      shown = MetaData(
        metaData: const VibeSlashBubble(),
        child: _bare(context, cs, look, mine),
      );
    }

    // a reaction that comes while you look plays over it
    shown = VibeReactionHost(
      pairs: {
        for (final r in m.reactions)
          for (final who in r.people) (who, r.key),
      },
      child: shown,
    );

    // Bujji can find it on screen and come and sit on it
    shown = BujjiSpot(id: m.id ?? m.key, child: shown);
    if (effect != null && m.words.kind != CoreKind.deleted) {
      shown = Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        textDirection: side,
        children: [
          Flexible(child: shown),
          Padding(
            padding: const EdgeInsets.only(bottom: 1),
            child: VibeEffectBadge(effect),
          ),
        ],
      );
    }

    final column = Column(
      crossAxisAlignment: mine
          ? CrossAxisAlignment.end
          : CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (m.reply != null)
          _Echo(row: this, look: look, left: left, card: card),
        // the last message of a run carries the picture; its card curves in
        // round it
        if (at.last)
          Row(
            mainAxisSize: MainAxisSize.min,
            textDirection: side,
            crossAxisAlignment: card && !low
                ? CrossAxisAlignment.center
                : CrossAxisAlignment.end,
            children: [
              _seat(
                low,
                GestureDetector(
                  onTap: () => CorePersonPane.show(
                    context,
                    host.account,
                    CorePerson(id: m.sender, name: m.name, picture: m.picture),
                    chat: host.chat.id,
                  ),
                  child: CorePicture(
                    account: host.account,
                    url: m.picture,
                    name: coreWho(m),
                    size: _pic,
                    corner: _pic / 2,
                  ),
                ),
              ),
              const SizedBox(width: _gap),
              Flexible(child: VibeGrowOut(left: left, child: shown)),
            ],
          )
        else
          Padding(
            padding: EdgeInsets.only(
              left: !left ? 0 : (card ? _pic / 2 : _pic + _gap),
              right: left ? 0 : (card ? _pic / 2 : _pic + _gap),
              top: at.first || card ? 0 : 2,
            ),
            child: VibeGrowOut(left: left, child: shown),
          ),
        // in a bubble of its own only the message: the rest stands under it
        if ((!card || at.bubbles) && m.reactions.isNotEmpty && stack == null)
          _under(left, _Reactions(m: m, host: host)),
        if (!card && at.last) _under(left, _meta(cs.onSurfaceVariant)),
        if (card && at.bubbles && at.last && m.send == CoreSend.sent)
          _under(left, _when(cs.onSurfaceVariant)),
        if (m.send == CoreSend.failed)
          _under(
            left,
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(KeeprIcons.error_outline, size: 16, color: cs.error),
                const SizedBox(width: 4),
                Text(
                  'Could not be sent',
                  style: TextStyle(fontSize: 12, color: cs.error),
                ),
              ],
            ),
          ),
        if (m.threadReplies > 0 && host.onThread != null)
          _under(left, _thread(cs)),
      ],
    );
    return TweenAnimationBuilder<double>(
      tween: Tween(end: lit ? 1.0 : 0.0),
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOut,
      builder: (context, k, child) => DecoratedBox(
        decoration: BoxDecoration(
          color: cs.primary.withValues(alpha: (dark ? .16 : .09) * k),
          borderRadius: BorderRadius.circular(20),
        ),
        child: child,
      ),
      child: _swipe(GestureDetector(
        behavior: HitTestBehavior.opaque,
        // a mouse: the same menu
        onSecondaryTapUp: (d) => _menu(context, d.globalPosition),
        onLongPressStart: (d) => _menu(context, d.globalPosition),
        // the finger can glide on, onto an action
        onLongPressMoveUpdate: (d) => VibeDropMenu.move(d.globalPosition),
        onLongPressEnd: (d) => VibeDropMenu.release(d.globalPosition),
        onDoubleTap:
            host.onTwice != null && AppSettings.doubleTapToReact.value
            ? () => host.onTwice!(m)
            : null,
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            12,
            // a card after another of the same person: a small gap
            at.first ? 10 : (card && at.cardFirst ? 3 : 0),
            12,
            !at.last ? 0 : 4,
          ),
          child: Align(
            alignment: left ? Alignment.centerLeft : Alignment.centerRight,
            child: column,
          ),
        ),
      )),
    );
  }

  void _menu(BuildContext context, Offset at) {
    // held on a link: Open, Copy link and Share for it
    final url = VibeLinks.at(context, at);
    if (url != null) {
      VibeLinks.options(context, url);
      return;
    }
    VibeHaptics.heavy();
    final box = context.findRenderObject();
    if (box is RenderBox && box.hasSize) {
      VibeDropMenu.hold(box);
      host.onHold(m);
    }
  }

  Widget _swipe(Widget child) {
    final reply = host.onReply();
    if (reply == null ||
        m.id == null ||
        m.words.kind == CoreKind.deleted ||
        m.words.kind == CoreKind.once) {
      return child;
    }
    return VibeSwipeReply(
      onReply: () => reply(m),
      onQuote: m.words.kind == CoreKind.text
          ? () => reply(m, quote: true)
          : null,
      child: child,
    );
  }

  Widget _under(bool left, Widget child) => Padding(
    padding: EdgeInsets.only(
      top: 3,
      left: left ? _pic + _gap : 0,
      right: left ? 0 : _pic + _gap,
    ),
    child: child,
  );

  /// The time; only a chat that isn't encrypted says so.
  Widget _when(Color ink) => Row(
    mainAxisSize: MainAxisSize.min,
    spacing: 5,
    children: [
      Text(
        vibeTime(m.time),
        style: TextStyle(fontSize: 11, height: 1.2, color: ink),
      ),
      if (!host.encrypted())
        const Icon(
          KeeprIcons.lock_open,
          size: 12,
          color: Colors.redAccent,
        ),
    ],
  );

  /// Edited, the time, and how far it got, in one quiet line.
  Widget _meta(Color ink) {
    final word = _word();
    final small = TextStyle(
      fontSize: 10.5,
      height: 1.2,
      fontWeight: FontWeight.w600,
      letterSpacing: .4,
      color: ink,
    );
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 5,
      children: [
        if (m.edited) Text('edited', style: small),
        if (at.last &&
            m.send == CoreSend.sent &&
            !(at.bubbles && CorePlaced.inCard(m)))
          _when(ink),
        if (m.mine && m.send != CoreSend.failed)
          AnimatedSize(
            duration: const Duration(milliseconds: 320),
            curve: Curves.easeOutCubic,
            alignment: Alignment.centerRight,
            child: word == null
                ? const SizedBox.shrink()
                : ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 170),
                    child: Text(
                      word,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: small,
                    ),
                  ),
          ),
      ],
    );
  }

  String? _word() {
    if (m.send == CoreSend.sending) {
      return host.offline()
          ? 'Waiting for connection'
          : host.encrypted()
          ? 'Encrypting'
          : 'Sending';
    }
    final s = at.seen;
    if (s.isEmpty) return at.read ? null : 'Delivered';
    String name(String id) => host.person(id).name ?? formatDisplayHandle(id);
    return switch (s.length) {
      1 => 'Seen by ${name(s[0])}',
      2 => 'Seen by ${name(s[0])} and ${name(s[1])}',
      _ => 'Seen by ${name(s[0])} and ${s.length - 1} others',
    };
  }

  Widget _card(BuildContext context, _Look look, bool left, double cardW) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final name = coreWho(m);
    final last = at.last;
    // each in a bubble of its own: only the last one makes room for the
    // picture
    final apart = at.bubbles;
    final maxW =
        MediaQuery.sizeOf(context).width * .76 + (last ? 0 : _reach);
    // the words clear the picture: the last one's box starts after it, the
    // others reach there themselves
    final near = apart
        ? 13.0
        : last
        ? 14.0
        : 14.0 + _reach;
    final minW = math.min(maxW, math.max(0.0, cardW - (last ? _reach : 0)));
    final meta = look.ink.withValues(
      alpha: look.ink == Colors.white ? .85 : .62,
    );
    final quiet =
        !m.edited &&
        (!last || apart) &&
        (!m.mine || (_word() == null && m.send == CoreSend.sent));
    final pile = at.stack;
    final media = pile == null && CorePlaced.isMedia(m);
    // a photo runs from edge to edge of the card; the last one's box starts
    // after the round picture, so there it goes back over that
    const frame = 5.0, back = _reach - frame;
    final over = last ? back : 0.0;
    final mediaNear = last ? 0.0 : frame;
    // where words start, level with the card's other messages
    final wordsNear = last
        ? 14.0
        : apart
        ? 9.0
        : 14.0 + back;
    EdgeInsets wordsPad(double top, double bottom) => EdgeInsets.fromLTRB(
      left ? wordsNear : 9,
      top,
      left ? 9 : wordsNear,
      bottom,
    );
    // as wide as the card's other messages, or its own size when that's more
    final photo = !media
        ? null
        : VibeCards.fit(
            m.media!.width?.toDouble() ?? 0,
            m.media!.height?.toDouble() ?? 0,
            least: minW - mediaNear - frame + over,
            most: maxW - mediaNear - frame + over,
          );
    final inside = pile != null
        ? _Stack(host: host, photos: pile, left: left, look: look)
        : photo != null
        ? _photo(context, look, photo)
        : _inside(context, look);
    // marked, so the samurai knows where the card is
    return MetaData(
      metaData: VibeSlashBubble(look.fill),
      child: ConstrainedBox(
      constraints: BoxConstraints(minWidth: minW, maxWidth: maxW),
      child: CoreCardWidth(
        card: at.card,
        extra: last ? _reach : 0,
        child: CustomPaint(
          painter: VibeBubblePainter(
            color: look.fill,
            left: left,
            top: !at.cardFirst ? 0 : (at.bubbles && !at.first ? 6 : 20),
            bottom: !at.cardLast ? 0 : (at.bubbles && !last ? 6 : 20),
            farTop: at.cardFirst ? 20 : 0,
            farBottom: at.cardLast ? 20 : 0,
            reach: last ? _reach : 0,
            cut: last,
            low: media || pile != null,
            line: at.cardFirst || media || CorePlaced.isMedia(at.under)
                ? null : look.ink.withValues(alpha: .12),
            lineNear: near,
          ),
          child: ClipPath(
            // the round picture cuts into the photo's corner
            clipper: media && last
                ? VibeFootCut(
                    left: left,
                    reach: _reach,
                          )
                : null,
            clipBehavior: media && last ? Clip.antiAlias : Clip.none,
            child: Padding(
            padding: media
                ? EdgeInsets.fromLTRB(
                    left ? mediaNear : frame,
                    at.cardFirst ? frame : 2,
                    left ? frame : mediaNear,
                    frame,
                  )
                : pile != null
                ? EdgeInsets.fromLTRB(left ? 8 : 10, 8, left ? 10 : 8, 8)
                : apart
                // small, close round the words
                ? const EdgeInsets.fromLTRB(13, 5, 13, 5)
                : EdgeInsets.fromLTRB(
                    left ? near : 14,
                    8,
                    left ? 14 : near,
                    8,
                  ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                // groups: who it is, inside their first card
                if (at.first && !m.mine && !host.direct)
                  Padding(
                    padding: media
                        ? wordsPad(3, 5)
                        : pile != null
                        ? const EdgeInsets.only(left: 6, bottom: 6)
                        : EdgeInsets.zero,
                    child: Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 6,
                      children: [
                        // in the colours they gave it
                        VibeNameText(
                          name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: VibeTextSize.message * .84,
                            height: 1.3,
                            color: dark
                                ? name.colorScheme.primaryContainer
                                : name.colorScheme.primary,
                          ),
                        ),
                        ...coreChips(
                          host.account,
                          host.person(m.sender),
                          encrypted: host.encrypted(),
                        ),
                      ],
                    ),
                  ),
                if (pile != null) ...[
                  inside,
                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 2, 4, 0),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      spacing: 5,
                      children: [
                        Text(
                          '${pile.length} photos',
                          style: TextStyle(
                            fontSize: 11,
                            height: 1.2,
                            color: meta,
                          ),
                        ),
                        _meta(meta),
                      ],
                    ),
                  ),
                ] else if (photo != null) ...[
                  SizedBox(
                    width: photo.width - over,
                    height: photo.height,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Positioned(
                          top: 0,
                          left: left ? -over : 0,
                          width: photo.width,
                          height: photo.height,
                          child: inside,
                        ),
                      ],
                    ),
                  ),
                  if (m.caption.isNotEmpty || !quiet)
                    SizedBox(
                      width: photo.width - over,
                      child: Padding(
                        padding: m.caption.isEmpty
                            ? wordsPad(4, 0)
                            : wordsPad(4, 1),
                        child: VibeTimeFlow(
                          minWidth: photo.width - over - wordsNear - 9,
                          content: m.caption.isEmpty
                              ? const SizedBox.shrink()
                              : _text(context, look, m.caption, m.html),
                          trailing: Padding(
                            padding: EdgeInsets.only(
                              bottom: m.caption.isEmpty ? 0 : 3,
                            ),
                            child: _meta(meta),
                          ),
                        ),
                      ),
                    ),
                ] else
                quiet
                    ? inside
                    : VibeTimeFlow(
                        minWidth: math.max(0.0, minW - near - 14),
                        content: inside,
                        trailing: Padding(
                          padding: const EdgeInsets.only(bottom: 3),
                          child: _meta(meta),
                        ),
                      ),
                if (m.reactions.isNotEmpty && pile == null && !apart)
                  Padding(
                    padding: media
                        ? wordsPad(6, 3)
                        : const EdgeInsets.only(top: 6),
                    child: _Reactions(m: m, host: host),
                  ),
              ],
            ),
          ),
          ),
        ),
      ),
    ));
  }

  Widget _text(BuildContext context, _Look look, String text, String? html) =>
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: DefaultTextStyle.merge(
          style: TextStyle(
            height: at.bubbles ? 1.32 : 1.45,
            fontWeight: FontWeight.w400,
          ),
          textWidthBasis: TextWidthBasis.longestLine,
          child: CoreRichText(
            account: host.account,
            text: text,
            formatted: html,
            doer: m.emote ? coreWho(m) : null,
            size: VibeTextSize.message,
            color: look.ink,
            link: m.mine ? look.ink : Theme.of(context).colorScheme.primary,
          ),
        ),
      );

  Widget _inside(BuildContext context, _Look look) {
    final media = m.media;
    Widget withWords(Widget w) => m.caption.isEmpty
        ? w
        : Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [w, _text(context, look, m.caption, m.html)],
          );
    switch (m.words.kind) {
      case CoreKind.voice || CoreKind.audio when media != null:
        return withWords(
          CoreVoiceCard(account: host.account, message: m, ink: look.ink),
        );
      case CoreKind.file when media != null:
        return withWords(
          CoreFileCard(account: host.account, media: media, ink: look.ink),
        );
      case CoreKind.location:
        final place = m.place;
        return InkWell(
          onTap: place == null
              ? null
              : () => coreOpenLink(context, host.account, place),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(KeeprIcons.place, color: look.ink),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  place == null ? 'Live location' : 'Open the map',
                  style: TextStyle(
                    fontSize: VibeTextSize.message,
                    fontWeight: FontWeight.w600,
                    color: look.ink,
                  ),
                ),
              ),
            ],
          ),
        );
      case CoreKind.text when m.sealed == false:
        return Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 6,
          children: [
            Icon(
              KeeprIcons.lock,
              size: VibeTextSize.message * 1.05,
              color: look.ink.withValues(alpha: .7),
            ),
            Flexible(
              child: Text(
                "Quantum-safe message. Its key isn't on this device.",
                style: TextStyle(
                  fontSize: VibeTextSize.message,
                  height: 1.4,
                  color: look.ink.withValues(alpha: .8),
                ),
              ),
            ),
          ],
        );
      case CoreKind.text:
        final url = CoreLinks.of(m, encrypted: host.encrypted());
        if (url == null) return _text(context, look, m.words.text, m.html);
        return CoreWithPreview(
          account: host.account,
          url: url,
          at: m.time,
          text: m.words.text,
          words: (t) => _text(
            context,
            look,
            t,
            // the link left the words: it leaves the formatted ones too
            m.html == null || t == m.words.text
                ? m.html
                : VibeLinkPreview.withoutEdge(m.html!, url),
          ),
        );
      default:
        final w = coreShow(m.words);
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              w.icon ?? KeeprIcons.help_outline,
              size: VibeTextSize.message * 1.05,
              color: look.ink.withValues(alpha: .7),
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                w.text.isEmpty ? "Keepr can't show this message yet" : w.text,
                style: TextStyle(
                  fontSize: VibeTextSize.message,
                  height: 1.4,
                  color: look.ink.withValues(alpha: .8),
                ),
              ),
            ),
          ],
        );
    }
  }

  /// A photo or a video's picture, this big.
  Widget _photo(BuildContext context, _Look look, Size size) {
    final media = m.media!;
    return CoreHidden(
      on: m.hidden,
      id: m.id ?? m.key,
      cover: CoreColours(media, width: size.width, height: size.height),
      child: GestureDetector(
        onTap: () => host.onMedia(m),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(15),
          child: Stack(
            alignment: Alignment.center,
            children: [
              CoreWaits(
                message: m,
                width: size.width,
                height: size.height,
                child: CoreMediaPicture(
                  account: host.account,
                  media: media,
                  width: size.width,
                  height: size.height,
                ),
              ),
              if (m.words.kind == CoreKind.video &&
                  (m.mine || !VibeLowData.waits(m.id ?? ''))) ...[
                Container(
                  width: 54,
                  height: 54,
                  decoration: const BoxDecoration(
                    color: Color(0x88000000),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    KeeprIcons.play_arrow,
                    color: Colors.white,
                    size: 32,
                  ),
                ),
                if (media.length != null)
                  Positioned(
                    right: 8,
                    bottom: 8,
                    child: _Tag(coreLength(media.length!)),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  /// Stickers, big emoji and polls: no card round them.
  Widget _bare(BuildContext context, ColorScheme cs, _Look look, bool mine) {
    final media = m.media;
    final kind = m.words.kind;
    final check = m.extra[VibeLive.checkKey];
    if (check is Map<String, Object?> && kind == CoreKind.text) {
      return VibeCheckInCard.of(
        check: check,
        own: mine,
        eventId: m.id ?? '',
        color: look.fill,
        ink: look.ink,
        onMap: (context, at, _) => coreOpenLink(
          context,
          host.account,
          VibeLive.geo(at.latitude, at.longitude),
        ),
      );
    }
    final call = m.extra[VibeCall.key];
    if (call is Map<String, Object?> && kind == CoreKind.text) {
      return VibeCallTile(
        info: call,
        id: m.id ?? '',
        time: m.time,
        onJoin: () => coreCall(
          context,
          host.account,
          host.chat.id,
          video: call['video'] == true,
          url: '${call['url']}',
          message: m.id,
        ),
      );
    }
    if (kind == CoreKind.file && CoreBigFiles.info(m) != null) {
      return CoreBigFiles.card(host.account, host.chat.id, m);
    }
    switch (kind) {
      case CoreKind.deleted:
        final gone = mine ? 'You deleted this' : 'Deleted by ${coreWho(m)}';
        if (!AppSettings.vibeEffects.value) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Text(
              gone,
              style: TextStyle(fontSize: 14, color: cs.onSurfaceVariant),
            ),
          );
        }
        return VibeSwordField(
          label: gone,
          color: cs.onSurface.withAlpha(150),
          fontSize: VibeTextSize.message,
        );
      case CoreKind.poll:
        return _Poll(m: m, host: host);
      case CoreKind.once:
        return CoreOnceTile(
          account: host.account,
          message: m,
          color: look.fill,
          ink: look.ink,
          onViewed: host.onViewed,
        );
      case CoreKind.location:
        return CoreMapCard(
          account: host.account,
          chat: host.chat,
          messages: host.messages,
          message: m,
          color: look.fill,
          ink: look.ink,
        );
      case CoreKind.sticker when media != null:
        final size = CoreMessageRow.fit(media, 128);
        return CoreMediaPicture(
          account: host.account,
          media: media,
          width: size.width,
          height: size.height,
          fit: BoxFit.contain,
        );
      case CoreKind.text:
        return VibeBigEmoji(
          VibeBigEmoji.read(m.words.text) ?? [m.words.text.trim()],
          onTap: (ctx, e) => VibeEffects.play(ctx, VibeEffects.forEmoji(e)),
        );
      default:
        return Text(coreShow(m.words).text);
    }
  }

  /// A picture's size in the chat: its own shape, no side longer than [most].
  static Size fit(CoreMedia media, double most) {
    final w = media.width?.toDouble(), h = media.height?.toDouble();
    if (w == null || h == null || w <= 0 || h <= 0) return Size(most, most);
    return w > h
        ? Size(most, math.max(32, most * h / w))
        : Size(math.max(32, most * w / h), most);
  }

  Widget _thread(ColorScheme cs) {
    final n = m.threadReplies;
    final last = coreShow(m.threadLast).text;
    return TextButton.icon(
      style: TextButton.styleFrom(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        foregroundColor: cs.primary,
        backgroundColor: cs.primaryContainer.withValues(alpha: .4),
      ),
      onPressed: () => host.onThread!(m),
      icon: const Icon(VibeThreads.icon, size: 18),
      label: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 220),
        child: Text(
          '${n == 1 ? '1 reply' : '$n replies'}${last.isEmpty ? '' : ' | $last'}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  final String text;
  const _Tag(this.text);

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(
      color: Colors.black54,
      borderRadius: BorderRadius.circular(10),
    ),
    child: Text(
      text,
      style: const TextStyle(
        color: Colors.white,
        fontSize: 11.5,
        fontWeight: FontWeight.w600,
      ),
    ),
  );
}

/// The colours of someone's card: yours in the theme's colour, theirs as
/// picked in Customisation.
class _Look {
  final Color fill;
  final Color ink;
  const _Look(this.fill, this.ink);

  static _Look of(
    BuildContext context,
    CoreMessage m,
    bool dark,
    ColorScheme cs,
  ) => m.mine
      ? yours(context, dark, cs)
      : _Look(
          VibeCardColours.theirs(context, coreWho(m)),
          VibeCardColours.theirInk(context),
        );

  static _Look yours(BuildContext context, bool dark, ColorScheme cs) {
    if (VibeClassic.bubbles(cs)) {
      return _Look(cs.primaryFixed, cs.onPrimaryFixed);
    }
    final wall = VibePalette.isVibe
        ? (dark ? VibePalette.wallDark : VibePalette.wallLight) ?? cs
        : cs;
    return _Look(
      Color.alphaBlend(
        wall.primaryContainer,
        dark ? const Color(0xFF1B1B1F) : const Color(0xFFF1F1F4),
      ),
      wall.onPrimaryContainer,
    );
  }
}

/// The answered message peeks out from behind the top of the card: a smaller
/// card in its person's colour. Tap it to go there.
class _Echo extends StatelessWidget {
  final CoreMessageRow row;
  final _Look look;
  final bool left;
  final bool card;
  const _Echo({
    required this.row,
    required this.look,
    required this.left,
    required this.card,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final m = row.m;
    final host = row.host;
    final r = m.reply!;
    final loaded = r.words != null;
    if (!loaded && !r.gone) host.fetchReply(m);
    final mine = r.sender == host.account.id;
    final who = r.sender == null
        ? null
        : r.name ?? formatDisplayHandle(r.sender!);
    final fill = who == null
        ? cs.surfaceContainerHigh
        : mine
        ? _Look.yours(context, dark, cs).fill
        : VibeCardColours.theirs(context, who);
    final onAccent = mine && VibeClassic.bubbles(cs);
    final small = VibeTextSize.message * .82;
    final words = coreShow(r.words);
    // a card lies on its lower part; over a photo it shows whole
    final shows = card ? 26.0 : 30.0;
    final tall = card ? 44.0 : 28.0;
    final picture = switch (r.words?.kind) {
      CoreKind.photo || CoreKind.video || CoreKind.sticker => r.media,
      _ => null,
    };
    final echo = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => host.onReplyTap(m, r.id),
      child: Container(
        height: tall,
        constraints: const BoxConstraints(minWidth: 150, maxWidth: 270),
        padding: const EdgeInsets.fromLTRB(7, 5, 12, 0),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: cs.onSurface.withValues(alpha: .1)),
          color: card ? null : fill,
          // the card's soft shade, just above its edge
          gradient: card
              ? LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    fill,
                    fill,
                    Color.alphaBlend(
                      Colors.black.withValues(alpha: dark ? .28 : .07),
                      fill,
                    ),
                  ],
                  stops: [0, (shows - 9) / tall, shows / tall],
                )
              : null,
        ),
        alignment: Alignment.topLeft,
        child: SizedBox(
          height: 18,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (picture != null)
                ClipRRect(
                  borderRadius: BorderRadius.circular(5),
                  child: CoreMediaPicture(
                    account: host.account,
                    media: picture,
                    width: 18,
                    height: 18,
                  ),
                )
              else if (who != null)
                CorePicture(
                  account: host.account,
                  url: r.picture,
                  name: who,
                  size: 16,
                  corner: 8,
                ),
              const SizedBox(width: 6),
              if (who != null)
                Flexible(
                  flex: 0,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 110),
                    child: Text(
                      mine ? 'You' : who,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: small,
                        fontWeight: FontWeight.w700,
                        color: onAccent ? Colors.white : cs.onSurface,
                      ),
                    ),
                  ),
                ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  loaded
                      ? words.text.replaceAll('\n', ' ')
                      : r.gone
                      ? 'Original message not available'
                      : '…',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: small,
                    fontStyle: loaded ? null : FontStyle.italic,
                    color: onAccent
                        ? Colors.white.withValues(alpha: .85)
                        : cs.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    const inset = CoreMessageRow._pic / 2 + 14;
    return SizedBox(
      height: shows,
      width: double.infinity,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            top: 0,
            left: left ? inset : null,
            right: left ? null : inset,
            // the card is at least wide enough to cover it
            child: CoreCardWidth(card: row.at.card, extra: 28, child: echo),
          ),
        ],
      ),
    );
  }
}

class _Reactions extends StatelessWidget {
  final CoreMessage m;
  final CoreRowHost host;
  const _Reactions({required this.m, required this.host});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final me = host.account.id;
    final all = [...m.reactions]
      ..sort((a, b) => b.people.length.compareTo(a.people.length));
    return Wrap(
      spacing: 4,
      runSpacing: 4,
      alignment: m.mine ? WrapAlignment.end : WrapAlignment.start,
      children: [
        for (final r in all)
          Semantics(
            button: true,
            selected: r.people.contains(me),
            child: Material(
              color: cs.secondaryContainer,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(
                  color: r.people.contains(me)
                      ? cs.secondary
                      : cs.secondaryContainer,
                ),
              ),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () {
                  VibeHaptics.light();
                  coreTry(context, () => host.onReact(m, r.key));
                },
                onLongPress: () => _who(context, r),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    spacing: 5,
                    children: [
                      if (r.key.startsWith('mxc://'))
                        CoreMxcPicture(
                          account: host.account,
                          url: r.key,
                          size: 18,
                        )
                      else
                        Text(
                          r.key.characters.take(9).toString(),
                          style: const TextStyle(fontSize: 14),
                        ),
                      if (r.people.length > 1)
                        Text(
                          '${r.people.length}',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: cs.onSecondaryContainer,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  void _who(BuildContext context, CoreReaction r) {
    VibeHaptics.medium();
    showCorePeople(
      context,
      host.account,
      title: r.key.startsWith('mxc://') ? 'Reactions' : r.key,
      people: [for (final id in r.people) host.person(id)],
    );
  }
}

class _Poll extends StatelessWidget {
  final CoreMessage m;
  final CoreRowHost host;
  const _Poll({required this.m, required this.host});

  void _tap(BuildContext context, CorePoll p, CorePollAnswer a) {
    VibeHaptics.selection();
    final me = host.account.id;
    final mine = {
      for (final x in p.answers)
        if (x.voters.contains(me)) x.id,
    };
    if (!mine.remove(a.id)) {
      if (mine.length >= p.most) mine.clear();
      mine.add(a.id);
    }
    coreTry(context, () => host.onVote(m, mine.toList()));
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final p = m.poll!;
    final me = host.account.id;
    final total = p.voters;
    final many = p.most > 1;
    return Container(
      constraints: const BoxConstraints(maxWidth: 320),
      margin: const EdgeInsets.symmetric(vertical: 4),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
      decoration: BoxDecoration(
        color: cs.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(KeeprIcons.poll, size: 16, color: cs.primary),
              const SizedBox(width: 6),
              Text(
                many ? 'POLL · PICK ANY' : 'POLL',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: .8,
                  color: cs.primary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            p.question,
            style: TextStyle(
              fontSize: VibeTextSize.message,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 10),
          for (final a in p.answers)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: _answer(context, cs, p, a, a.voters.contains(me), total),
            ),
          Text(
            [
              if (!p.open)
                'Answers show when the poll ends'
              else
                total == 1 ? '1 vote' : '$total votes',
              if (p.ended) 'Poll ended',
            ].join(' · '),
            style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
          ),
        ],
      ),
    );
  }

  Widget _answer(
    BuildContext context,
    ColorScheme cs,
    CorePoll p,
    CorePollAnswer a,
    bool picked,
    int total,
  ) {
    final share = total == 0 ? 0.0 : a.voters.length / total;
    return Material(
      color: cs.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(14),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: p.ended || m.id == null ? null : () => _tap(context, p, a),
        child: Stack(
          children: [
            // its share of the votes, filling from the start
            if (p.open)
              Positioned.fill(
                child: TweenAnimationBuilder<double>(
                  tween: Tween(end: share),
                  duration: const Duration(milliseconds: 400),
                  curve: Curves.easeOutCubic,
                  builder: (context, v, _) => FractionallySizedBox(
                    alignment: AlignmentDirectional.centerStart,
                    widthFactor: v,
                    child: ColoredBox(
                      color: cs.primary.withValues(alpha: picked ? .3 : .16),
                    ),
                  ),
                ),
              ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(
                children: [
                  Icon(
                    p.most > 1
                        ? (picked
                              ? KeeprIcons.check_box
                              : KeeprIcons.check_box_outline_blank)
                        : (picked
                              ? KeeprIcons.radio_button_checked
                              : KeeprIcons.radio_button_unchecked),
                    size: 20,
                    color: picked ? cs.primary : cs.onSurfaceVariant,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      a.text,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: VibeTextSize.message - 1,
                        fontWeight: picked ? FontWeight.w600 : FontWeight.w500,
                      ),
                    ),
                  ),
                  if (p.open)
                    Text(
                      '${(share * 100).round()}%',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: cs.onSurfaceVariant,
                      ),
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

/// Photos sent together, as a pile: swipe the top one away for the next, tap
/// it to see them all.
class _Stack extends StatefulWidget {
  final CoreRowHost host;
  final List<CoreMessage> photos;
  final bool left;
  final _Look look;
  const _Stack({
    required this.host,
    required this.photos,
    required this.left,
    required this.look,
  });

  @override
  State<_Stack> createState() => _StackState();
}

class _StackState extends State<_Stack> {
  static const _w = 230.0, _h = 170.0;
  int _i = 0;
  double _dx = 0;

  void _flip(int by) {
    VibeHaptics.selection();
    setState(() {
      _i = (_i + by) % widget.photos.length;
      _dx = 0;
    });
  }

  @override
  Widget build(BuildContext context) {
    final photos = widget.photos;
    final i = _i % photos.length;
    final behind = math.min(2, photos.length - 1);
    final tilt = widget.left ? 1.0 : -1.0;
    final top = photos[i];
    return Column(
      crossAxisAlignment: widget.left
          ? CrossAxisAlignment.start
          : CrossAxisAlignment.end,
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: _w + 14.0 * behind + 6,
          height: _h + 6.0 * behind + 10,
          child: Stack(
            children: [
              for (var k = behind; k >= 1; k--)
                Positioned(
                  left: widget.left ? 14.0 * k : null,
                  right: widget.left ? null : 14.0 * k,
                  top: 6.0 * k,
                  child: Transform.rotate(
                    angle: .0698 * k * tilt,
                    child: Container(
                      width: _w,
                      height: _h,
                      decoration: BoxDecoration(
                        // paler cards behind, in the card's own colour
                        color: Color.alphaBlend(
                          widget.look.ink.withValues(
                            alpha: k == 1 ? .26 : .15,
                          ),
                          widget.look.fill,
                        ),
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
              Positioned(
                left: widget.left ? 0 : null,
                right: widget.left ? null : 0,
                child: VibeNoBackSwipe(
                  child: GestureDetector(
                    onTap: () => widget.host.onMedia(top),
                    onHorizontalDragUpdate: (d) =>
                        setState(() => _dx += d.delta.dx),
                    onHorizontalDragEnd: (d) {
                      final v = d.primaryVelocity ?? 0;
                      if (_dx < -50 || v < -300) {
                        _flip(1);
                      } else if (_dx > 50 || v > 300) {
                        _flip(-1);
                      } else {
                        setState(() => _dx = 0);
                      }
                    },
                    child: AnimatedSlide(
                      offset: Offset(_dx / _w, 0),
                      duration: Duration(milliseconds: _dx == 0 ? 220 : 0),
                      curve: Curves.easeOutCubic,
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 260),
                        child: Container(
                          key: ValueKey(top.key),
                          padding: const EdgeInsets.all(2),
                          decoration: BoxDecoration(
                            color: widget.look.fill,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: Stack(
                              children: [
                                CoreWaits(
                                  message: top,
                                  width: _w,
                                  height: _h,
                                  child: CoreMediaPicture(
                                    account: widget.host.account,
                                    media: top.media!,
                                    width: _w,
                                    height: _h,
                                  ),
                                ),
                                Positioned(
                                  right: 8,
                                  bottom: 8,
                                  child: _Tag('${i + 1}/${photos.length}'),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        if (top.reactions.isNotEmpty) _Reactions(m: top, host: widget.host),
        // theirs: all of them into the gallery at once
        if (!top.mine)
          Padding(
            padding: const EdgeInsets.only(top: 4, bottom: 4),
            child: VibeSaveAllButton(
              jobs: CoreMediaDo.jobs(widget.host.account, photos),
              ink: widget.look.ink,
            ),
          ),
      ],
    );
  }
}

/// Something that happened, in the middle of the chat.
class CoreNoteRow extends StatelessWidget {
  final CoreMessage m;
  const CoreNoteRow(this.m, {super.key});

  static String words(CoreMessage m) {
    final by = m.mine ? 'You' : coreWho(m);
    final who = m.noteWho ?? by;
    final text = (m.noteText ?? '').trim();
    return switch (m.note!) {
      CoreNote.joined => '$who joined',
      CoreNote.left => '$who left',
      CoreNote.invited => '$by invited $who',
      CoreNote.kicked => '$by removed $who',
      CoreNote.banned => '$by banned $who',
      CoreNote.unbanned => '$by unbanned $who',
      CoreNote.turnedDown => '$who turned the invite down',
      CoreNote.renamedSelf =>
        text.isEmpty ? '$who removed their name' : '$who is now $text',
      CoreNote.newPicture => '$by changed their picture',
      CoreNote.chatName =>
        text.isEmpty ? '$by removed the name' : '$by named it "$text"',
      CoreNote.chatTopic =>
        text.isEmpty ? '$by removed the topic' : '$by changed the topic',
      CoreNote.chatPicture => '$by changed the picture',
      CoreNote.encrypted => '$by turned encryption on',
      CoreNote.created => '$by started this chat',
      CoreNote.call => '$by called',
    };
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Center(
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 24, vertical: 4),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: cs.surface.withAlpha(128),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(
          words(m),
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant),
        ),
      ),
    );
  }
}

/// Tells the card how wide this message is, after layout, so every message
/// of a card is as wide as the widest.
class CoreCardWidth extends SingleChildRenderObjectWidget {
  final ValueNotifier<double>? card;
  final double extra;
  const CoreCardWidth({
    required this.card,
    required this.extra,
    super.child,
    super.key,
  });

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderCardWidth(card, extra);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) =>
      (renderObject as _RenderCardWidth)
        ..card = card
        ..extra = extra;
}

class _RenderCardWidth extends RenderProxyBox {
  _RenderCardWidth(this.card, this.extra);
  ValueNotifier<double>? card;
  double extra;

  @override
  void performLayout() {
    super.performLayout();
    final c = card;
    final w = size.width + extra;
    if (c == null || w <= c.value + .5) return;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (w > c.value + .5) c.value = w;
    });
  }
}
