// SPDX-License-Identifier: AGPL-3.0-or-later

// The hold menu on the new engine: the same fanned cards as today's chat
// (vibe_message_orbit.dart, which goes when everyone has moved over).
import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import 'package:vibe/vibe/vibe_emoji_sheet.dart';
import 'package:vibe/vibe/vibe_glyphs.dart';
import 'package:vibe/vibe/vibe_haptics.dart';

class CoreDeckCard {
  final VibeGlyph icon;
  final String label;
  final VoidCallback run;
  final bool danger;

  /// Struck through (Unpin): the same icon with a line across it.
  final bool off;
  const CoreDeckCard(
    this.icon,
    this.label,
    this.run, {
    this.danger = false,
    this.off = false,
  });
}

const _reactions = ['👍', '❤️', '😂', '😮', '😢', '🙏'];

/// Opens the deck over the chat. The finger that opened it goes on into it.
abstract class CoreDeck {
  static final _finger = StreamController<(Offset, bool)>.broadcast();
  static void move(Offset at) => _finger.add((at, false));
  static void release(Offset at) => _finger.add((at, true));

  static void show(
    BuildContext context, {
    required Rect anchor,
    required bool own,
    required String body,
    required List<CoreDeckCard> cards,
    required ValueChanged<String>? onReact,
  }) {
    late final OverlayEntry entry;
    entry = OverlayEntry(
      builder: (_) => _CoreDeck(
        chat: context,
        anchor: anchor,
        own: own,
        body: body,
        cards: cards,
        onReact: onReact,
        onClosed: () => entry.remove(),
      ),
    );
    // on top of the chat, not a new page: opening a page cancels every
    // finger that's down
    Overlay.of(context, rootOverlay: true).insert(entry);
  }
}

class _CoreDeck extends StatefulWidget {
  /// The chat under it.
  final BuildContext chat;
  final Rect anchor;
  final bool own;
  final String body;
  final List<CoreDeckCard> cards;

  /// Null where you can't react.
  final ValueChanged<String>? onReact;
  final VoidCallback onClosed;
  const _CoreDeck({
    required this.chat,
    required this.anchor,
    required this.own,
    required this.body,
    required this.cards,
    required this.onReact,
    required this.onClosed,
  });

  @override
  State<_CoreDeck> createState() => _CoreDeckState();
}

class _CoreDeckState extends State<_CoreDeck> with SingleTickerProviderStateMixin {
  static const _cardW = 112.0, _cardH = 38.0, _gap = 6.0;

  late final AnimationController _anim = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 460),
    reverseDuration: const Duration(milliseconds: 240),
  )..forward();

  // where each card sits (its middle) and how it's turned, worked out in
  // build and used to find the card under the finger; which side of the
  // message the cards are on
  List<Offset> _slots = const [];
  List<double> _turns = const [];
  double _side = 1;
  List<Rect> _rxRects = const [];

  // the chat behind, blurred once when the menu opens; then it only fades,
  // so no frame has to work out a blur again (that was the stutter)
  ui.Image? _blurred;
  Rect? _shotRect;
  bool _shot = false;

  /// The action under the finger (0 and up), or a reaction (-1 and down).
  int? _hover;
  Offset? _finger;
  bool _following = true;
  bool _closing = false;

  /// A new finger after the menu opened: where it went down, and whether it
  /// has slid (then letting go on an action picks it).
  Offset? _down;
  bool _slid = false;

  StreamSubscription<(Offset, bool)>? _follow;

  /// Where the finger was first seen, and whether it has really glided.
  Offset? _start;
  bool _glided = false;

  @override
  void initState() {
    super.initState();
    // the finger that opened the menu is still down: follow it until it
    // lifts, so you can slide onto an action and let go
    _follow = CoreDeck._finger.stream.listen(_onFinger);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_shot) return;
    _shot = true;
    _takeShot(MediaQuery.sizeOf(context));
  }

  /// A small blurred picture of the chat as it is now.
  void _takeShot(Size screen) {
    try {
      RenderObject? r = widget.chat.findRenderObject();
      RenderRepaintBoundary? b;
      while (r != null) {
        if (r is RenderRepaintBoundary &&
            r.hasSize &&
            r.size.width >= screen.width * .9 &&
            r.size.height >= screen.height * .8) {
          b = r;
          break;
        }
        r = r.parent;
      }
      if (b == null) return;
      final img = b.toImageSync(pixelRatio: 0.25);
      final rec = ui.PictureRecorder();
      Canvas(rec).drawImage(
        img,
        Offset.zero,
        Paint()
          ..imageFilter = ui.ImageFilter.blur(
            sigmaX: 3,
            sigmaY: 3,
            tileMode: TileMode.clamp,
          ),
      );
      _blurred = rec.endRecording().toImageSync(img.width, img.height);
      img.dispose();
      _shotRect = b.localToGlobal(Offset.zero) & b.size;
    } catch (_) {
      _blurred = null;
    }
  }

  @override
  void dispose() {
    _stopFollowing();
    _anim.dispose();
    _blurred?.dispose();
    super.dispose();
  }

  void _stopFollowing() {
    if (!_following) return;
    _following = false;
    _follow?.cancel();
  }

  /// The card under [p] (0 and up), a quick reaction (-1 - i), or none.
  /// Found by the cards' places, so it stays put while the lifted card
  /// slides out from under the finger.
  int? _near(Offset p) {
    for (var i = 0; i < _rxRects.length; i++) {
      if (_rxRects[i].inflate(6).contains(p)) return -1 - i;
    }
    // the card level with the finger, if the finger is near the cards
    int? best;
    var nearest = (_cardH + _gap) / 2 + 2;
    for (var i = 0; i < _slots.length; i++) {
      final c = _slots[i];
      if ((p.dx - c.dx).abs() > _cardW / 2 + 28) continue;
      final dy = (p.dy - c.dy).abs();
      if (dy < nearest) {
        nearest = dy;
        best = i;
      }
    }
    return best;
  }

  /// The finger slid onto something new: light it up with a tick.
  void _hoverAt(Offset p) {
    final hit = _near(p);
    _finger = p;
    // only a new card (or reaction) redraws, not every move of the finger
    if (hit == _hover) return;
    if (hit != null) VibeHaptics.selection();
    setState(() => _hover = hit);
  }

  // a new finger on the open menu: slide across the actions, let go on one
  void _onDown(PointerDownEvent p) {
    if (_closing) return;
    _stopFollowing();
    _down = p.position;
    _slid = false;
  }

  void _onMove(PointerMoveEvent p) {
    final d = _down;
    if (d == null || _closing) return;
    if (!_slid && (p.position - d).distance < 12) return;
    _slid = true;
    _hoverAt(p.position);
  }

  void _onUp(PointerUpEvent p) {
    final slid = _slid;
    _down = null;
    _slid = false;
    if (!slid || _closing) return;
    // a tap is left to the buttons; a slide picks where it lets go
    final picked = _near(p.position);
    setState(() {
      _finger = null;
      _hover = null;
    });
    if (picked != null) _pick(picked);
  }

  void _onFinger((Offset, bool) f) {
    if (!mounted || _closing) return;
    final (p, up) = f;
    _start ??= p;
    if ((p - _start!).distance > 18) _glided = true;
    if (!up) {
      _hoverAt(p);
      return;
    }
    // lifted: on an action, that's the pick; anywhere else the menu stays
    // open for a tap
    _stopFollowing();
    // only a glide picks; a plain hold and lift leaves the menu open
    final picked = _glided ? (_near(p) ?? _hover) : null;
    setState(() => _finger = null);
    if (picked != null) _pick(picked);
  }

  List<CoreDeckCard> get _actions => widget.cards;

  Future<void> _close() async {
    if (_closing) return;
    _closing = true;
    _stopFollowing();
    setState(() {
      _hover = null;
      _finger = null;
    });
    await _anim.reverse();
    widget.onClosed();
  }

  void _pick(int i) {
    if (i < 0) {
      _react(_reactions[-1 - i]);
      return;
    }
    VibeHaptics.medium();
    final a = _actions[i];
    _close().then((_) => a.run());
  }

  Future<void> _react(String emoji) async {
    VibeHaptics.light();
    final react = widget.onReact;
    await _close();
    react?.call(emoji);
  }

  Future<void> _allEmoji() async {
    final chat = widget.chat;
    final react = widget.onReact;
    await _close();
    if (!chat.mounted) return;
    final emoji = await VibeEmojiSheet.pick(chat);
    if (emoji != null) react?.call(emoji);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final size = MediaQuery.sizeOf(context);
    final pad = MediaQuery.paddingOf(context);
    final own = widget.own;
    // the message's row: the whole screen on a phone, the chat on a tablet
    final from = widget.anchor.left, till = widget.anchor.right;
    final wide = widget.anchor.width;
    // the cards sit on the free side of the message
    final side = own ? -1.0 : 1.0;
    _side = side;

    // the held message, lifted (opened if it's post-quantum); narrow enough
    // that the cards fit beside it
    final body = widget.body;
    const inset = 45.0;
    final maxW = math.max(
      120.0,
      math.min(wide * .62, wide - inset - _cardW - 12 - 16),
    );
    final style = TextStyle(fontSize: 15.5, height: 1.35, color: cs.onSurface);
    final tp = TextPainter(
      text: TextSpan(text: body, style: style),
      textDirection: TextDirection.ltr,
      maxLines: 6,
      ellipsis: '…',
    )..layout(maxWidth: maxW - 30);
    final bw = tp.width + 30, bh = tp.height + 20;
    tp.dispose();

    // the deck: a column of small cards starting level with the message and
    // running down (or up, low on the screen), each one card high plus a
    // gap apart so none overlaps another; the reactions go on the other side
    final n = _actions.length;
    const step = _cardH + _gap;
    final column = n * step - _gap;
    const rxH = 50.0, gap = 12.0;
    final top = pad.top + 12, bottom = size.height - pad.bottom - 12;
    final ay = widget.anchor.center.dy;
    final down = ay - bh / 2 + column <= bottom
        ? true
        : ay + bh / 2 - column >= top
        ? false
        : ay < size.height / 2;
    final up = !down;
    final lo = down ? top + rxH + gap + bh / 2 : top + column - bh / 2;
    final hi = down ? bottom - column + bh / 2 : bottom - rxH - gap - bh / 2;
    final cy = lo <= hi ? ay.clamp(lo, hi).toDouble() : (lo + hi) / 2;
    final bubbleLeft = own ? till - inset - bw : from + inset;
    final xEnd = own ? bubbleLeft : bubbleLeft + bw;

    // level with the message the cards stand right beside it; past it they
    // curl in under (or over) it, so the deck spreads round the message
    final beside = bh / 2 + _cardH / 2 + 4;
    final slots = <Offset>[], turns = <double>[];
    for (var i = 0; i < n; i++) {
      final dy = down
          ? -bh / 2 + _cardH / 2 + i * step
          : bh / 2 - _cardH / 2 - i * step;
      final past = math.max(0.0, dy.abs() - beside);
      final k = Curves.easeOut.transform((past / 150).clamp(0.0, 1.0));
      final x = xEnd + side * (12 + _cardW / 2 - 64 * k);
      slots.add(Offset(x, cy + dy));
      // a slight turn as they curl, like cards fanned round
      turns.add(-side * (down ? 1 : -1) * 0.14 * k);
    }
    _slots = slots;
    _turns = turns;

    // the quick reactions in a pill beside the message
    final reacts = widget.onReact != null;
    const cell = 42.0;
    final rxW = _reactions.length * cell + 44 + 12;
    final rxLeft = own ? till - inset - rxW : from + inset - 6;
    final rxTop = up ? cy + bh / 2 + gap : cy - bh / 2 - gap - rxH;
    _rxRects = [
      if (reacts)
        for (var i = 0; i < _reactions.length; i++)
          Rect.fromLTWH(rxLeft + 6 + i * cell, rxTop + 5, 40, 40),
    ];

    final card = dark ? cs.surfaceContainerHigh : cs.surfaceContainerLowest;
    final hand = AnimatedBuilder(
      animation: _anim,
      builder: (context, _) {
        final v = _anim.value;
        final t = Curves.easeOutCubic.transform(v);
        // the card that's further up lies on top; the lifted one over all
        final order = [
          for (var j = 0; j < n; j++) up ? j : n - 1 - j,
        ]..removeWhere((j) => j == _hover);
        if (_hover != null && _hover! >= 0 && _hover! < n) order.add(_hover!);
        return Material(
          type: MaterialType.transparency,
          child: Stack(
            children: [
              // the chat, blurred once, fades in and dims; tap to close
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: _close,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      if (_blurred != null && _shotRect != null)
                        Positioned.fromRect(
                          rect: _shotRect!,
                          child: Opacity(
                            opacity: t,
                            child: RawImage(
                              image: _blurred,
                              fit: BoxFit.fill,
                              filterQuality: FilterQuality.medium,
                            ),
                          ),
                        ),
                      ColoredBox(
                        color: Colors.black.withValues(
                          alpha: (dark ? .5 : .28) * t,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              // the held message, lifted a little
              Positioned(
                left: bubbleLeft,
                top: cy - bh / 2,
                child: Transform.scale(
                  scale: 1 + 0.03 * t,
                  alignment: own ? Alignment.centerRight : Alignment.centerLeft,
                  child: RepaintBoundary(
                    child: Container(
                      width: bw,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 15,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: own
                            ? Color.alphaBlend(
                                cs.primaryContainer,
                                dark ? const Color(0xFF1B1B1F) : Colors.white,
                              )
                            : (dark ? cs.surfaceContainerHigh : Colors.white),
                        borderRadius: BorderRadius.circular(22),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x40000000),
                            blurRadius: 30,
                            offset: Offset(0, 12),
                          ),
                        ],
                      ),
                      child: Text(
                        body,
                        maxLines: 6,
                        overflow: TextOverflow.ellipsis,
                        style: style.copyWith(
                          color: own ? cs.onPrimaryContainer : cs.onSurface,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              // the reactions, rising (or dropping) into place
              if (reacts)
                Positioned(
                  left: rxLeft,
                  top: rxTop,
                  width: rxW,
                  height: rxH,
                  child: Opacity(
                    opacity: t,
                    child: Transform.translate(
                      offset: Offset(0, (up ? -10 : 10) * (1 - t)),
                      child: _reactionPill(card, cs),
                    ),
                  ),
                ),
              for (final i in order) _card(i, v, up, card, cs),
            ],
          ),
        );
      },
    );
    // Back closes it; once closing, touches go through to the chat
    final deck = IgnorePointer(
      ignoring: _closing,
      child: Listener(
        onPointerDown: _onDown,
        onPointerMove: _onMove,
        onPointerUp: _onUp,
        onPointerCancel: (_) => _down = null,
        child: hand,
      ),
    );
    if (Router.maybeOf(context)?.backButtonDispatcher == null) return deck;
    return BackButtonListener(
      onBackButtonPressed: () async {
        _close();
        return true;
      },
      child: deck,
    );
  }

  /// The pill of quick reactions; hold one, or tap +, for all emoji.
  Widget _reactionPill(Color card, ColorScheme cs) => RepaintBoundary(
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      decoration: BoxDecoration(
        color: card,
        borderRadius: BorderRadius.circular(25),
        boxShadow: const [
          BoxShadow(
            color: Color(0x2E000000),
            blurRadius: 22,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        children: [
          for (var i = 0; i < _reactions.length; i++)
            GestureDetector(
              onTap: () => _react(_reactions[i]),
              onLongPress: _allEmoji,
              child: SizedBox(
                width: 42,
                height: 50,
                child: Center(
                  // grows while a sliding finger is on it
                  child: AnimatedScale(
                    scale: _hover == -1 - i ? 1.35 : 1,
                    duration: const Duration(milliseconds: 160),
                    curve: Curves.easeOutCubic,
                    child: Text(
                      _reactions[i],
                      style: const TextStyle(fontSize: 24),
                    ),
                  ),
                ),
              ),
            ),
          GestureDetector(
            onTap: _allEmoji,
            child: Container(
              width: 36,
              height: 36,
              margin: const EdgeInsets.only(left: 4),
              decoration: BoxDecoration(
                color: cs.surfaceContainerHighest,
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.add_rounded, size: 20, color: cs.onSurface),
            ),
          ),
        ],
      ),
    ),
  );

  /// One card of the deck at open-progress [v]: dealt from the first
  /// card's place, it slides to its own; under the finger it slides out a
  /// little and turns dark.
  Widget _card(int i, double v, bool up, Color card, ColorScheme cs) {
    final a = _actions[i];
    final n = _actions.length;
    const lag = 0.05;
    final p = ((v - i * lag) / (1 - lag * (n - 1))).clamp(0.0, 1.0);
    final e = const Cubic(0.05, 0.7, 0.1, 1).transform(p);
    return TweenAnimationBuilder<double>(
      tween: Tween(end: _hover == i ? 1 : 0),
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeOutCubic,
      child: _cardFace(a, card, cs),
      builder: (context, lift, face) {
        // dealt from the first card's place, sliding down (or up) to its own;
        // lifted, it slides a little away from the message
        final at =
            Offset.lerp(_slots.first, _slots[i], e)! +
            Offset(_side * 10 * lift, 0);
        final turn = ui.lerpDouble(0, _turns[i], e)!;
        final s = ui.lerpDouble(.9, 1, e)! * (1 + .05 * lift);
        final m = Matrix4.rotationZ(turn)
          ..multiply(Matrix4.diagonal3Values(s, s, 1));
        final dark = a.danger ? cs.error : cs.inverseSurface;
        final onDark = a.danger ? cs.onError : cs.onInverseSurface;
        // really there, not only drawn there: a tap has to find it
        return Positioned(
          left: at.dx - _cardW / 2,
          top: at.dy - _cardH / 2,
          child: Opacity(
            opacity: (e * 1.6).clamp(0.0, 1.0),
            child: Transform(
              transform: m,
              alignment: Alignment.center,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => _pick(i),
                // dark while lifted: the colours ease over with the lift
                child: lift == 0
                    ? face
                    : _cardFace(
                        a,
                        Color.lerp(card, dark, lift)!,
                        cs,
                        ink: Color.lerp(
                          a.danger ? cs.error : cs.onSurface,
                          onDark,
                          lift,
                        ),
                        shadow: lift,
                      ),
              ),
            ),
          ),
        );
      },
    );
  }

  /// A small card: its icon, then its name.
  Widget _cardFace(
    CoreDeckCard a,
    Color fill,
    ColorScheme cs, {
    Color? ink,
    double shadow = 0,
  }) {
    final color = ink ?? (a.danger ? cs.error : cs.onSurface);
    final name = Text(
      a.label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontSize: 13.5,
        fontWeight: FontWeight.w600,
        color: color,
        decoration: TextDecoration.none,
      ),
    );
    final icon = VibeGlyphIcon(a.icon, size: 18, color: color, off: a.off);
    return RepaintBoundary(
      child: Container(
        width: _cardW,
        height: _cardH,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: fill,
          borderRadius: BorderRadius.circular(13),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: .14 + .14 * shadow),
              blurRadius: 10 + 10 * shadow,
              offset: Offset(0, 3 + 5 * shadow),
            ),
          ],
        ),
        child: Row(
          children: [icon, const SizedBox(width: 8), Flexible(child: name)],
        ),
      ),
    );
  }
}
