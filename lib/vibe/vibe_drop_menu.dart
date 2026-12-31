// SPDX-License-Identifier: AGPL-3.0-or-later

// The hold menu: a drop leaves the held message and opens into the menu, a
// second one into the reactions. Closing, they flow back into it. Used by
// both engines.
import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';

import 'package:vibe/vibe/keepr_icons.dart';
import 'package:vibe/vibe/vibe_animated_emoji.dart';
import 'package:vibe/vibe/vibe_glyphs.dart';
import 'package:vibe/vibe/vibe_haptics.dart';
import 'package:vibe/vibe/vibe_slash.dart' show VibeSlashBubble;
import 'package:vibe/vibe/vibe_springs.dart';

class VibeDropAction {
  final VibeGlyph icon;
  final String label;
  final VoidCallback run;
  final bool danger;

  /// Struck through (Unpin): the same icon with a line across it.
  final bool off;
  const VibeDropAction(
    this.icon,
    this.label,
    this.run, {
    this.danger = false,
    this.off = false,
  });
}

/// The held message as it was on screen: where, its colour, and a picture.
class VibeHeld {
  final Rect rect;
  final Color? color;
  final ui.Image? picture;

  /// Its place in [picture], in the picture's own pixels.
  final Rect from;
  const VibeHeld(this.rect, this.color, this.picture, this.from);
}

abstract class VibeDropMenu {
  static const reactions = ['👍', '❤️', '😂', '😮', '😢', '🙏'];

  static VibeHeld? _held;
  static DateTime? _at;

  static ui.FragmentProgram? _liquid;
  static Future<void>? _loading;

  /// Loaded when a chat opens, so the first menu is as smooth as the rest.
  static Future<void> warm() => _loading ??= () async {
    try {
      _liquid = await ui.FragmentProgram.fromAsset('shaders/drop.frag');
    } catch (_) {
      // without it the same menu opens as plain shapes
      _liquid = null;
    }
  }();

  static final _finger = StreamController<(Offset, bool)>.broadcast();

  /// The finger that opened the menu, still down: where it moves and where it
  /// lifts, so it can glide onto an action and let go.
  static void move(Offset global) => _finger.add((global, false));
  static void release(Offset global) => _finger.add((global, true));

  /// Remembers the message [row] shows, as it is now.
  static void hold(RenderBox row) {
    _held?.picture?.dispose();
    _held = null;
    if (!row.hasSize || !row.attached) return;
    var box = row;
    Color? color;
    void visit(RenderObject o) {
      if (box != row) return;
      if (o is RenderMetaData && o.metaData is VibeSlashBubble && o.hasSize) {
        box = o;
        color = (o.metaData as VibeSlashBubble).color;
        return;
      }
      o.visitChildren(visit);
    }

    row.visitChildren(visit);
    ui.Image? picture;
    var from = Rect.zero;
    try {
      RenderObject? r = row;
      while (r != null && r is! RenderRepaintBoundary) {
        r = r.parent;
      }
      final view = WidgetsBinding.instance.platformDispatcher.views.first;
      final dpr = math.min(view.devicePixelRatio, 3.0);
      if (r is RenderRepaintBoundary &&
          r.size.height * dpr < 8000 &&
          r.size.width * dpr < 8000) {
        picture = r.toImageSync(pixelRatio: dpr);
        final at = box.localToGlobal(Offset.zero, ancestor: r);
        from = Rect.fromLTWH(
          at.dx * dpr,
          at.dy * dpr,
          box.size.width * dpr,
          box.size.height * dpr,
        );
      }
    } catch (_) {
      picture = null;
    }
    _held = VibeHeld(
      box.localToGlobal(Offset.zero) & box.size,
      color,
      picture,
      from,
    );
    _at = DateTime.now();
  }

  /// The message held a moment ago, once.
  static VibeHeld? take() {
    final held = _held, at = _at;
    _held = null;
    if (held == null ||
        at == null ||
        DateTime.now().difference(at).inMilliseconds > 1500) {
      held?.picture?.dispose();
      return null;
    }
    return held;
  }

  static Future<void> show(
    BuildContext chat, {
    required VibeHeld held,
    required bool own,
    required List<VibeDropAction> actions,

    /// Null where you can't react.
    ValueChanged<String>? onReact,
    VoidCallback? onAllEmoji,
  }) {
    final done = Completer<void>();
    late final OverlayEntry entry;
    entry = OverlayEntry(
      builder: (_) => _Drop(
        chat: chat,
        held: held,
        own: own,
        // what can't be undone stands apart, last
        actions: [
          ...actions.where((a) => !a.danger),
          ...actions.where((a) => a.danger),
        ],
        onReact: onReact,
        onAllEmoji: onAllEmoji,
        onClosed: () {
          entry.remove();
          if (!done.isCompleted) done.complete();
        },
      ),
    );
    // on top of the chat, not a new page: opening a page cancels every finger
    // that's down
    Overlay.of(chat, rootOverlay: true).insert(entry);
    return done.future;
  }
}

/// One drop: how far it has fallen, and how far it has opened each way.
class _Bead {
  final go = VibeSpring(185, .88);
  final wide = VibeSpring(205, .82);
  final tall = VibeSpring(165, .86);
  Rect pane = Rect.zero;

  /// Down (1) or up (-1) from the message.
  double way = 1;
  double get open => math.max(wide.x, tall.x);
  bool get still => go.still && wide.still && tall.still;

  void quick() {
    wide.tune(520);
    tall.tune(560);
    go.tune(330);
  }

  void step(double h) {
    go.step(h);
    wide.step(h);
    tall.step(h);
  }

  /// Where it is now, leaving a message whose edge is at [edge], at [x].
  _Shape shape(double x, double edge) {
    final s = go.x, w1 = wide.x, h1 = tall.x;
    final r = _mix(6, 16, vibeEase(0, .42, s));
    final hang = edge + way * _mix(-10, 37, s);
    final pull =
        (go.v * .011).clamp(-.16, .2) * (1 - (w1 * 2).clamp(0.0, 1.0));
    final w = math.max(1.0, _mix(r * (1 - pull), pane.width / 2, w1));
    final h = math.max(1.0, _mix(r * (1 + pull), pane.height / 2, h1));
    final k = math.max(w1, h1).clamp(0.0, 1.0);
    final near = way > 0 ? pane.top : pane.bottom;
    final side = _mix(hang - way * r * (1 + pull), near, vibeEase(0, .6, h1));
    final cy = _mix(hang, side + way * h, vibeEase(0, .35, h1));
    final cx = _mix(x, pane.center.dx, w1);
    final small = math.min(w, h);
    return _Shape(
      Rect.fromCenter(center: Offset(cx, cy), width: w * 2, height: h * 2),
      math.min(_mix(small, 26, vibeEase(.1, .55, k)), small),
      x,
      edge - way * 3,
      hang,
      _mix(14, -10, vibeEase(.28, 1.05, s)) - vibeEase(0, .7, w1) * 34,
      math.min(small, 16),
      _mix(15, 0, vibeEase(.1, .55, k)) * vibeEase(0, .12, s),
      vibeEase(.25, 1, s),
      1 - vibeEase(.2, .8, k),
    );
  }
}

double _mix(double a, double b, double t) => a + (b - a) * t;

class _Shape {
  final Rect rect;
  final double radius, x, from, to, thread, end, cling, turn, wet;
  const _Shape(
    this.rect,
    this.radius,
    this.x,
    this.from,
    this.to,
    this.thread,
    this.end,
    this.cling,
    this.turn,
    this.wet,
  );
}

class _Tick extends ChangeNotifier {
  void beat() => notifyListeners();
}

class _Drop extends StatefulWidget {
  final BuildContext chat;
  final VibeHeld held;
  final bool own;
  final List<VibeDropAction> actions;
  final ValueChanged<String>? onReact;
  final VoidCallback? onAllEmoji;
  final VoidCallback onClosed;
  const _Drop({
    required this.chat,
    required this.held,
    required this.own,
    required this.actions,
    required this.onReact,
    required this.onAllEmoji,
    required this.onClosed,
  });

  @override
  State<_Drop> createState() => _DropState();
}

class _DropState extends State<_Drop> with SingleTickerProviderStateMixin {
  static const _width = 226.0, _rxH = 52.0, _gap = 12.0, _cell = 42.0;

  late final Ticker _ticker = createTicker(_beat);
  final _tick = _Tick();
  final _menu = _Bead(), _react = _Bead();
  final _bump = VibeSpring(420, .5, -1.4)..to = 0;
  Duration _last = Duration.zero;
  double _age = 0;
  bool _open = true, _let = false, _laid = false;

  /// The message on screen, moved aside when there's no room beside it.
  Rect _msg = Rect.zero;
  double _shift = 0, _tall = 0;
  double _x = 0, _row = 48;

  /// Side by side on a screen too short for one column.
  int _cols = 1;

  final _hot = ValueNotifier<int?>(null);
  Offset? _down, _start;
  bool _slid = false, _glided = false, _following = true;
  StreamSubscription<(Offset, bool)>? _follow;

  // the chat behind, blurred once; then it only fades, so no frame has to
  // work out a blur again
  ui.Image? _blurred;
  Rect? _shotRect;

  int get _n => widget.actions.length;
  bool get _reacts => widget.onReact != null;

  @override
  void initState() {
    super.initState();
    _follow = VibeDropMenu._finger.stream.listen(_onFinger);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final first = !_laid;
    _layout();
    if (!first) return;
    _takeShot(MediaQuery.sizeOf(context));
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      for (final b in [_menu, _react]) {
        b.go.jump(1);
        b.wide.jump(1);
        b.tall.jump(1);
      }
      _bump.jump(0);
    } else {
      _ticker.start();
    }
  }

  void _layout() {
    _laid = true;
    final size = MediaQuery.sizeOf(context);
    final pad = MediaQuery.paddingOf(context);
    final at = widget.held.rect;
    final top = pad.top + 8, bottom = size.height - pad.bottom - 10;
    var apart = widget.actions.any((a) => a.danger) && _n > 1 ? 9.0 : 0.0;
    final rx = _reacts ? _rxH + _gap : 0.0;
    // a long message is cut short, so the menu has room beside it
    _row = 48;
    _cols = 1;
    var lines = _n;
    final room = bottom - top - rx - _gap - 37;
    if (_n * 40 + apart > room && size.width > _width * 2 + 24) {
      _cols = 2;
      lines = (_n + 1) ~/ 2;
      apart = 0;
    }
    var menu = lines * _row + 13 + apart;
    if (menu + rx + _gap + 60 > bottom - top) {
      _row = ((room - apart) / lines).clamp(36.0, 48.0);
      menu = lines * _row + 13 + apart;
    }
    _tall = math.max(
      24.0,
      math.min(at.height, bottom - top - rx - _gap - menu),
    );
    // under it, or over it, whichever moves it less
    double under(double y) =>
        y.clamp(top + rx, math.max(top + rx, bottom - menu - _gap - _tall))
            .toDouble();
    double over(double y) =>
        y.clamp(top + menu + _gap, math.max(top + menu + _gap, bottom - rx - _tall))
            .toDouble();
    final yU = under(at.top), yO = over(at.top);
    final below = (yU - at.top).abs() <= (yO - at.top).abs();
    final y = below ? yU : yO;
    _shift = y - at.top;
    double left(double w) => (widget.own ? at.right - w : at.left)
        .clamp(12.0, math.max(12.0, size.width - w - 12))
        .toDouble();
    final rw = math.min(
      VibeDropMenu.reactions.length * _cell + 58,
      size.width - 24,
    );
    _menu
      ..way = below ? 1 : -1
      ..pane = Rect.fromLTWH(
        left(_width * _cols),
        below ? y + _tall + _gap : y - _gap - menu,
        _width * _cols,
        menu,
      );
    _react
      ..way = below ? -1 : 1
      ..pane = Rect.fromLTWH(
        left(rw),
        below ? y - _gap - _rxH : y + _tall + _gap,
        rw,
        _rxH,
      );
    final half = math.min(56.0, at.width / 2);
    _x = widget.own ? at.right - half : at.left + half;
    _place();
  }

  void _place() {
    final at = widget.held.rect;
    final k = vibeEase(0, 1, _menu.go.x);
    _msg = Rect.fromLTWH(
      at.left,
      at.top + _shift * k,
      at.width,
      _mix(at.height, _tall, k),
    );
  }

  void _beat(Duration at) {
    var dt = (at - _last).inMicroseconds / 1e6;
    _last = at;
    dt = dt.clamp(0.0, .034);
    while (dt > 0) {
      final h = math.min(dt, .004);
      _step(h);
      dt -= h;
    }
    _place();
    _tick.beat();
    if (!_open && _menu.go.x < .02 && _react.go.x < .02) {
      _ticker.stop();
      widget.onClosed();
      return;
    }
    if (_open && _menu.still && _react.still && _bump.still) _ticker.stop();
  }

  void _step(double h) {
    _age += h;
    for (final b in [_menu, _react]) {
      if (_open) {
        // the reactions a moment after the menu
        if (b == _menu || _age > .045) b.go.to = 1;
        // it starts to open while it's still falling, sideways a touch first
        if (b.go.x > .84) b.wide.to = 1;
        if (b.go.x > .89) b.tall.to = 1;
      } else {
        b.wide.to = b.tall.to = 0;
        b.go.to = b.open < .16 ? 0 : 1;
      }
      b.step(h);
    }
    if (_open && !_let && _menu.go.x > .7) {
      // it lets go: the message springs back a little
      _let = true;
      _bump.v += 7;
      VibeHaptics.selection();
    }
    _bump.step(h);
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
      final img = b.toImageSync(pixelRatio: .25);
      final rec = ui.PictureRecorder();
      Canvas(rec).drawImage(
        img,
        Offset.zero,
        Paint()
          ..imageFilter = ui.ImageFilter.blur(
            sigmaX: 2.2,
            sigmaY: 2.2,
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
    _ticker.dispose();
    _tick.dispose();
    _hot.dispose();
    _blurred?.dispose();
    widget.held.picture?.dispose();
    super.dispose();
  }

  void _stopFollowing() {
    if (!_following) return;
    _following = false;
    _follow?.cancel();
  }

  /// The row of action [i], inside the menu.
  Rect _rowAt(int i) => Rect.fromLTWH(
    _width * (i % _cols) + 7,
    6.5 +
        (i ~/ _cols) * _row +
        (_cols == 1 && _n > 1 && widget.actions[i].danger ? 9 : 0),
    _width - 14,
    _row - 2,
  );

  /// The action under [p] (0 and up), a reaction (-1 - i), or none.
  int? _near(Offset p) {
    if (math.min(_menu.wide.x, _menu.tall.x) < .6) return null;
    if (_reacts && _react.pane.inflate(8).contains(p)) {
      final i = ((p.dx - _react.pane.left - 6) / _cell).floor();
      if (i >= 0 && i < VibeDropMenu.reactions.length) return -1 - i;
      return null;
    }
    if (!_menu.pane.inflate(14).contains(p)) return null;
    final q = p - _menu.pane.topLeft;
    for (var i = 0; i < _n; i++) {
      final r = _rowAt(i);
      if (q.dy < r.top - 2 || q.dy >= r.bottom + 2) continue;
      if (_cols == 1 || (q.dx < _width) == (i % 2 == 0)) return i;
    }
    return null;
  }

  void _heat(int? hit) {
    if (hit == _hot.value) return;
    if (hit != null) VibeHaptics.selection();
    _hot.value = hit;
  }

  void _onFinger((Offset, bool) f) {
    if (!mounted || !_open) return;
    final (p, up) = f;
    _start ??= p;
    if ((p - _start!).distance > 18) _glided = true;
    if (!up) {
      if (_glided) _heat(_near(p));
      return;
    }
    // only a glide picks; a plain hold and lift leaves the menu open
    _stopFollowing();
    final picked = _glided ? _near(p) : null;
    if (picked == null) _heat(null);
    if (picked != null) _pick(picked);
  }

  // a new finger on the open menu: the row under it lights up; slide to
  // another and let go there, or slide off it
  void _onDown(PointerDownEvent p) {
    if (!_open) return;
    _stopFollowing();
    _down = p.position;
    _slid = false;
    _hot.value = _near(p.position);
  }

  void _onMove(PointerMoveEvent p) {
    final d = _down;
    if (d == null || !_open) return;
    if (!_slid && (p.position - d).distance < 12) return;
    _slid = true;
    _heat(_near(p.position));
  }

  void _onUp(PointerUpEvent p) {
    final d = _down;
    _down = null;
    if (d == null || !_open) return;
    final picked = _near(p.position);
    if (picked != null) {
      _pick(picked);
    } else {
      _hot.value = null;
      // beside everything: that closes it
      if (!_slid &&
          !_menu.pane.contains(p.position) &&
          !(_reacts && _react.pane.contains(p.position))) {
        _close();
      }
    }
  }

  void _close([VoidCallback? then]) {
    if (!_open) return;
    _stopFollowing();
    setState(() => _open = false);
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      widget.onClosed();
      then?.call();
      return;
    }
    _menu.quick();
    _react.quick();
    if (!_ticker.isActive) {
      _last = Duration.zero;
      _ticker.start();
    }
    // the pick happens as the menu goes, not after
    if (then != null) {
      Future<void>.delayed(const Duration(milliseconds: 130), then);
    }
  }

  void _pick(int i) {
    if (i < 0) {
      VibeHaptics.light();
      final react = widget.onReact;
      _close(() => react?.call(VibeDropMenu.reactions[-1 - i]));
      return;
    }
    VibeHaptics.medium();
    _close(widget.actions[i].run);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final light = Theme.of(context).brightness == Brightness.light;
    final fill = light ? cs.surfaceContainerLowest : cs.surfaceContainerHigh;
    final held = widget.held;
    // Back closes it; once closing, touches go through to the chat
    Widget back(Widget child) => Router.maybeOf(context) == null
        ? child
        : BackButtonListener(
            onBackButtonPressed: () async {
              if (!_open) return false;
              _close();
              return true;
            },
            child: child,
          );
    return back(
      IgnorePointer(
        ignoring: !_open,
        child: Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: _onDown,
          onPointerMove: _onMove,
          onPointerUp: _onUp,
          onPointerCancel: (_) {
            _down = null;
            _hot.value = null;
          },
          child: Material(
            type: MaterialType.transparency,
            child: Stack(
              fit: StackFit.expand,
              children: [
                CustomPaint(
                  painter: _Behind(this, _blurred, _shotRect, light),
                ),
                CustomPaint(
                  painter: _Liquid(
                    this,
                    dpr: MediaQuery.devicePixelRatioOf(context),
                    from: held.color ?? fill,
                    to: fill,
                    light: light,
                  ),
                ),
                _Inside(
                  state: this,
                  bead: _menu,
                  child: _rows(cs),
                ),
                if (_reacts)
                  _Inside(state: this, bead: _react, child: _faces(cs)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _rows(ColorScheme cs) => ValueListenableBuilder<int?>(
    valueListenable: _hot,
    builder: (context, hot, _) => Stack(
      children: [
        for (final (i, a) in widget.actions.indexed) ...[
          if (_cols == 1 && a.danger && i > 0 && !widget.actions[i - 1].danger)
            Positioned(
              left: 20,
              right: 20,
              top: _rowAt(i).top - 6,
              height: 1,
              child: ColoredBox(color: cs.onSurface.withValues(alpha: .09)),
            ),
          Positioned.fromRect(
            rect: _rowAt(i),
            child: Semantics(
              button: true,
              label: a.label,
              excludeSemantics: true,
              onTap: () => _pick(i),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 130),
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                  color: (a.danger ? cs.error : cs.onSurface).withValues(
                    alpha: hot == i ? .11 : 0,
                  ),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Row(
                  children: [
                    VibeGlyphIcon(
                      a.icon,
                      size: 21,
                      color: a.danger ? cs.error : cs.onSurface,
                      off: a.off,
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Text(
                        a.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 15.5,
                          height: 1.2,
                          fontWeight: FontWeight.w600,
                          color: a.danger ? cs.error : cs.onSurface,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ],
    ),
  );

  Widget _faces(ColorScheme cs) => ValueListenableBuilder<int?>(
    valueListenable: _hot,
    builder: (context, hot, _) => Stack(
      children: [
        for (final (i, e) in VibeDropMenu.reactions.indexed)
          Positioned(
            left: 6 + i * _cell,
            top: 0,
            width: _cell,
            height: _rxH,
            child: Semantics(
              button: true,
              label: 'React $e',
              excludeSemantics: true,
              onTap: () => _pick(-1 - i),
              child: Center(
                child: AnimatedScale(
                  scale: hot == -1 - i ? 1.25 : 1,
                  duration: const Duration(milliseconds: 170),
                  curve: Curves.easeOutCubic,
                  child: VibeAnimatedEmoji(e, size: 31),
                ),
              ),
            ),
          ),
        if (widget.onAllEmoji != null)
          Positioned(
            right: 8,
            top: (_rxH - 36) / 2,
            width: 36,
            height: 36,
            child: IconButton(
              padding: EdgeInsets.zero,
              tooltip: 'All emoji',
              style: IconButton.styleFrom(
                backgroundColor: cs.onSurface.withValues(alpha: .08),
              ),
              icon: Icon(KeeprIcons.add, size: 20, color: cs.onSurface),
              onPressed: () => _close(widget.onAllEmoji),
            ),
          ),
      ],
    ),
  );
}

/// The words of a pane: they come up once the drop has nearly opened, cut to
/// its shape.
class _Inside extends StatelessWidget {
  final _DropState state;
  final _Bead bead;
  final Widget child;
  const _Inside({required this.state, required this.bead, required this.child});

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: state._tick,
    child: RepaintBoundary(child: child),
    builder: (context, child) {
      final v = vibeEase(.5, .94, math.min(bead.wide.x, bead.tall.x));
      return Positioned.fromRect(
        rect: bead.pane,
        child: v <= 0
            ? const SizedBox.shrink()
            : ClipPath(
                clipper: _ToShape(state, bead),
                child: Opacity(
                  opacity: v,
                  child: Transform.scale(
                    scale: _mix(.9, 1, v),
                    alignment: Alignment(
                      ((state._x - bead.pane.left) / bead.pane.width * 2 - 1)
                          .clamp(-1.0, 1.0),
                      -bead.way,
                    ),
                    child: child,
                  ),
                ),
              ),
      );
    },
  );
}

class _ToShape extends CustomClipper<Path> {
  final _DropState state;
  final _Bead bead;
  _ToShape(this.state, this.bead);

  @override
  Path getClip(Size size) {
    final s = state._shapeOf(bead);
    return Path()..addRRect(
      RRect.fromRectAndRadius(
        s.rect.shift(-bead.pane.topLeft),
        Radius.circular(s.radius),
      ),
    );
  }

  @override
  bool shouldReclip(_ToShape old) => true;
}

extension on _DropState {
  _Shape _shapeOf(_Bead b) =>
      b.shape(_x, b.way > 0 ? _msg.bottom : _msg.top);
  double get _swell => 1 + _bump.x * .018;
}

/// The chat behind: blurred once, it fades in and dims.
class _Behind extends CustomPainter {
  final _DropState s;
  final ui.Image? shot;
  final Rect? at;
  final bool light;
  _Behind(this.s, this.shot, this.at, this.light) : super(repaint: s._tick);

  @override
  void paint(Canvas canvas, Size size) {
    final o = s._menu.go.x.clamp(0.0, 1.0);
    final img = shot, to = at;
    if (img != null && to != null) {
      canvas.drawImageRect(
        img,
        Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
        to,
        Paint()
          ..filterQuality = FilterQuality.medium
          ..color = Color.fromRGBO(0, 0, 0, o),
      );
    }
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = Color.fromRGBO(8, 8, 12, (light ? .28 : .46) * o),
    );
  }

  @override
  bool shouldRepaint(_Behind old) => true;
}

/// The message and its two drops.
class _Liquid extends CustomPainter {
  final _DropState s;
  final double dpr;
  final Color from, to;
  final bool light;
  final ui.FragmentShader? _shader = VibeDropMenu._liquid?.fragmentShader();
  _Liquid(
    this.s, {
    required this.dpr,
    required this.from,
    required this.to,
    required this.light,
  }) : super(repaint: s._tick);

  @override
  void paint(Canvas canvas, Size size) {
    final a = s._shapeOf(s._menu), b = s._shapeOf(s._react);
    final z = s._swell, m = s._msg;
    final msg = Rect.fromCenter(
      center: m.center,
      width: m.width * z,
      height: m.height * z,
    );
    final rm = math.min(20.0, math.min(msg.width, msg.height) / 2);
    final shader = _shader;
    if (shader == null) {
      for (final (r, k, c) in [
        (msg, rm, from),
        (a.rect, a.radius, Color.lerp(from, to, a.turn)!),
        if (s._reacts) (b.rect, b.radius, Color.lerp(from, to, b.turn)!),
      ]) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(r, Radius.circular(k)),
          Paint()..color = c,
        );
      }
    } else {
      // no reactions: that drop stays inside the message
      final hide = !s._reacts;
      final inner = Rect.fromCenter(center: msg.center, width: 2, height: 2);
      var i = 0;
      void put(List<double> v) {
        for (final x in v) {
          shader.setFloat(i++, x);
        }
      }

      List<double> box(Rect r) =>
          [r.center.dx, r.center.dy, r.width / 2, r.height / 2];
      put([dpr, light ? 1 : 0]);
      put(box(msg));
      put(box(a.rect));
      put(box(hide ? inner : b.rect));
      put([rm, a.radius, hide ? 1 : b.radius]);
      put([a.x, a.from, a.to, a.thread]);
      put(hide ? [msg.center.dx, 0, 0, -50] : [b.x, b.from, b.to, b.thread]);
      put([a.end, hide ? 0 : b.end]);
      put([a.cling, hide ? 0 : b.cling]);
      put([from.r, from.g, from.b]);
      put([to.r, to.g, to.b]);
      put([a.turn, hide ? 0 : b.turn]);
      put([a.wet, hide ? 0 : b.wet]);
      var area = msg.expandToInclude(a.rect);
      if (!hide) area = area.expandToInclude(b.rect);
      canvas.drawRect(
        area.inflate(48).intersect(Offset.zero & size),
        Paint()..shader = shader,
      );
    }
    // the message itself, sharp, on its own colour
    final img = s.widget.held.picture;
    if (img == null) return;
    final full = s.widget.held.rect;
    final from2 = s.widget.held.from;
    canvas
      ..save()
      ..clipRRect(RRect.fromRectAndRadius(msg, Radius.circular(rm)))
      ..drawImageRect(
        img,
        Rect.fromLTWH(
          from2.left,
          from2.top,
          from2.width,
          from2.height * (m.height / full.height),
        ),
        msg,
        Paint()..filterQuality = FilterQuality.medium,
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_Liquid old) =>
      old.from != from || old.to != to || old.light != light;
}
