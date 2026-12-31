// SPDX-License-Identifier: AGPL-3.0-or-later

// One capsule for everything Keepr has to say: copied, photos saved, no
// connection, a device that isn't verified. It opens out of a small round
// under the chat's bar, as wide as its words, and goes back the same way.
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import 'package:vibe/vibe/keepr_icons.dart';
import 'package:vibe/vibe/vibe_glyphs.dart';
import 'package:vibe/vibe/vibe_haptics.dart';
import 'package:vibe/vibe/vibe_springs.dart';

class VibeNotice {
  final String words;

  /// What shows in the round it opens from (a [VibeNoticeMark], or pictures).
  final Widget? face;
  final String? action;
  final VoidCallback? onAction;

  /// Something to look into: black with a red shield, whatever the theme.
  final bool critical;

  /// How long it stays; [forever] until something replaces it.
  final Duration? stay;
  final VoidCallback? onGone;
  const VibeNotice(
    this.words, {
    this.face,
    this.action,
    this.onAction,
    this.critical = false,
    this.stay,
    this.onGone,
  });

  static const forever = Duration(days: 1);
}

abstract class VibeNotices {
  static _VibeNoticeHostState? _host;
  static int _id = 0;

  /// The chat bars on screen: the capsule comes out from under them.
  static final _bars = <BuildContext>[];
  static void bar(BuildContext c) => _bars.add(c);
  static void unbar(BuildContext c) => _bars.remove(c);

  /// Shows [n] in place of whatever is up; its number is for [change] and
  /// [gone].
  static int show(VibeNotice n) {
    final id = ++_id;
    _host?._show(n);
    return id;
  }

  /// New words for a notice that's still up.
  static void change(int id, VibeNotice n) {
    if (id == _id) _host?._show(n, same: true);
  }

  static void gone([int? id]) {
    if (id == null || id == _id) _host?._gone();
  }

  // ---- the connection ----

  static bool _off = false, _told = false;
  static Timer? _offTimer;

  /// Told by the engine whenever the connection comes or goes. A short drop
  /// isn't worth a word.
  static void line({required bool online}) {
    if (online) {
      _off = false;
      _offTimer?.cancel();
      if (!_told) return;
      _told = false;
      show(
        const VibeNotice(
          'Back online',
          face: VibeNoticeMark(VibeNoticeKind.online),
        ),
      );
      return;
    }
    if (_off) return;
    _off = true;
    _waitOff();
  }

  static void _waitOff() {
    _offTimer?.cancel();
    if (!_off || _told) return;
    _offTimer = Timer(const Duration(seconds: 6), () {
      final life = WidgetsBinding.instance.lifecycleState;
      // not looking at Keepr: asked again on the way back in
      if (!_off || (life != null && life != AppLifecycleState.resumed)) return;
      _told = true;
      show(
        const VibeNotice(
          'No connection',
          face: VibeNoticeMark(VibeNoticeKind.offline),
        ),
      );
    });
  }
}

/// Every old-style bar at the bottom ends up in the capsule: screens go on
/// calling ScaffoldMessenger, this answers.
class VibeMessenger extends ScaffoldMessenger {
  const VibeMessenger({required super.child, super.key});

  @override
  ScaffoldMessengerState createState() => _VibeMessengerState();
}

class _VibeMessengerState extends ScaffoldMessengerState {
  int? _mine;

  @override
  ScaffoldFeatureController<SnackBar, SnackBarClosedReason> showSnackBar(
    SnackBar snackBar, {
    AnimationStyle? snackBarAnimationStyle,
  }) {
    final read = _read(snackBar.content);
    // something that isn't words: shown the old way
    if (read == null || VibeNotices._host == null) {
      return super.showSnackBar(
        snackBar,
        snackBarAnimationStyle: snackBarAnimationStyle,
      );
    }
    final (words, busy) = read;
    final done = Completer<SnackBarClosedReason>();
    final action = snackBar.action;
    const usual = Duration(milliseconds: 4000);
    final id = _mine = VibeNotices.show(
      VibeNotice(
        words,
        face: VibeNoticeMark.of(words, busy: busy),
        action: action?.label,
        onAction: action?.onPressed,
        stay: snackBar.duration == usual ? null : snackBar.duration,
        onGone: () {
          if (!done.isCompleted) done.complete(SnackBarClosedReason.timeout);
        },
      ),
    );
    return _Shown(done.future, () => VibeNotices.gone(id));
  }

  /// The words of a bar, and whether it shows something going on.
  static (String, bool)? _read(Widget w) {
    final all = <String>[];
    var busy = false, odd = false;
    void walk(Widget w) {
      switch (w) {
        case Text(:final data, :final textSpan):
          all.add(data ?? textSpan?.toPlainText() ?? '');
        case ProgressIndicator():
          busy = true;
        case Flex(:final children):
          children.forEach(walk);
        case Flexible(:final child):
          walk(child);
        case Padding(:final child):
          if (child != null) walk(child);
        case Center(:final child):
          if (child != null) walk(child);
        case SizedBox(:final child):
          if (child != null) walk(child);
        case Icon():
          break;
        default:
          odd = true;
      }
    }

    walk(w);
    final words = all.join(' ').trim();
    return odd || words.isEmpty ? null : (words, busy);
  }

  @override
  void hideCurrentSnackBar({
    SnackBarClosedReason reason = SnackBarClosedReason.hide,
  }) {
    _drop();
    super.hideCurrentSnackBar(reason: reason);
  }

  @override
  void removeCurrentSnackBar({
    SnackBarClosedReason reason = SnackBarClosedReason.remove,
  }) {
    _drop();
    super.removeCurrentSnackBar(reason: reason);
  }

  @override
  void clearSnackBars() {
    _drop();
    super.clearSnackBars();
  }

  void _drop() {
    final id = _mine;
    _mine = null;
    if (id != null) VibeNotices.gone(id);
  }
}

class _Shown
    implements ScaffoldFeatureController<SnackBar, SnackBarClosedReason> {
  @override
  final Future<SnackBarClosedReason> closed;
  @override
  final VoidCallback close;
  const _Shown(this.closed, this.close);

  @override
  StateSetter? get setState => null;

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

/// Holds the capsule over the app.
class VibeNoticeHost extends StatefulWidget {
  final Widget child;
  const VibeNoticeHost({required this.child, super.key});

  @override
  State<VibeNoticeHost> createState() => _VibeNoticeHostState();
}

class _VibeNoticeHostState extends State<VibeNoticeHost>
    with SingleTickerProviderStateMixin {
  static const _h = 50.0;

  late final Ticker _ticker = createTicker(_beat);
  late final AppLifecycleListener _life;
  final _tick = ValueNotifier(0);
  final _wide = VibeSpring(230, .80), _fall = VibeSpring(260, .86);
  Duration _last = Duration.zero;
  Timer? _timer;
  VibeNotice? _now;
  bool _want = false;
  int _face = 0;

  /// How big it is when open, and where.
  Size _full = const Size(_h, _h);
  double _wordsW = 0, _pull = 0;
  Offset _at = Offset.zero;

  @override
  void initState() {
    super.initState();
    VibeNotices._host = this;
    _life = AppLifecycleListener(onResume: VibeNotices._waitOff);
  }

  @override
  void dispose() {
    if (VibeNotices._host == this) VibeNotices._host = null;
    _timer?.cancel();
    _life.dispose();
    _ticker.dispose();
    _tick.dispose();
    super.dispose();
  }

  TextStyle _style(FontWeight w) =>
      (Theme.of(context).textTheme.bodyMedium ?? const TextStyle()).copyWith(
        fontSize: 15.5,
        height: 1.28,
        fontWeight: w,
        letterSpacing: 0,
        decoration: TextDecoration.none,
        fontFeatures: const [FontFeature.tabularFigures()],
      );

  /// Under the bar of the chat that's open, else at the top of the screen.
  (Offset, double) _spot() {
    final screen = MediaQuery.sizeOf(context);
    for (final c in VibeNotices._bars.reversed) {
      if (!c.mounted || ModalRoute.of(c)?.isCurrent == false) continue;
      final box = c.findRenderObject();
      final me = context.findRenderObject();
      if (box is! RenderBox || !box.hasSize || !box.attached) continue;
      final at = box.localToGlobal(
        Offset.zero,
        ancestor: me is RenderBox ? me : null,
      );
      // a bar that's sliding away or off the screen
      if (at.dy < 0 || at.dy > 160 || at.dx < -1 || at.dx > screen.width) {
        continue;
      }
      return (
        Offset(at.dx + box.size.width / 2, at.dy + box.size.height + 10),
        box.size.width,
      );
    }
    return (
      Offset(screen.width / 2, MediaQuery.paddingOf(context).top + 12),
      screen.width,
    );
  }

  void _show(VibeNotice n, {bool same = false}) {
    if (!mounted) return;
    final before = _now;
    if (same && (before == null || !_want)) return;
    _timer?.cancel();
    if (!same && _want) before?.onGone?.call();
    final (at, room) = _spot();
    final most = math.min(room - 24, 480.0);
    double width(String s, FontWeight w) {
      final tp = TextPainter(
        text: TextSpan(text: s, style: _style(w)),
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
      )..layout();
      final v = tp.width;
      tp.dispose();
      return v.ceilToDouble() + 1;
    }

    final act = n.action;
    final right = act == null ? 20.0 : width(act, FontWeight.w700) + 34;
    final left = n.face == null ? 22.0 : 52.0;
    _wordsW = math.min(
      width(n.words, FontWeight.w600),
      math.max(60.0, most - left - right),
    );
    final tp = TextPainter(
      text: TextSpan(text: n.words, style: _style(FontWeight.w600)),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 5,
      ellipsis: '…',
    )..layout(maxWidth: _wordsW);
    final full = Size(left + _wordsW + right, math.max(_h, tp.height + 28));
    tp.dispose();
    // already open: it grows or shrinks from the width it has
    if (_wide.x > .2 && full.width > _h) {
      _wide.x =
          (_h + (_full.width - _h) * _wide.x - _h) / (full.width - _h);
    }
    setState(() {
      _now = n;
      _full = full;
      _at = at;
      _pull = 0;
      if (!same) _face++;
    });
    _want = true;
    _fall.to = 1;
    if (_fall.x > .7) _wide.to = 1;
    if (!same && n.critical) VibeHaptics.medium();
    _go();
    final stay =
        n.stay ??
        // longer words, longer to read them
        Duration(
          milliseconds: math.min(
            9000,
            math.max(act == null ? 3200 : 5000, 1200 + n.words.length * 55),
          ),
        );
    if (stay < VibeNotice.forever) _timer = Timer(stay, _gone);
  }

  void _gone() {
    _timer?.cancel();
    if (!_want) return;
    _want = false;
    _go();
    _now?.onGone?.call();
  }

  void _go() {
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      _wide.jump(_want ? 1 : 0);
      _fall.jump(_want ? 1 : 0);
      if (!_want) _now = null;
      setState(() {});
      return;
    }
    if (_ticker.isActive) return;
    _last = Duration.zero;
    _ticker.start();
  }

  void _beat(Duration at) {
    var dt = ((at - _last).inMicroseconds / 1e6).clamp(0.0, .034);
    _last = at;
    while (dt > 0) {
      final h = math.min(dt, .004);
      if (_want) {
        if (_fall.x > .72) _wide.to = 1;
      } else {
        _wide.to = 0;
        if (_wide.x < .22) _fall.to = 0;
      }
      _wide.step(h);
      _fall.step(h);
      dt -= h;
    }
    _tick.value++;
    if (!_want && _fall.to == 0 && _fall.x < .02) {
      _ticker.stop();
      _wide.jump(0);
      _fall.jump(0);
      setState(() => _now = null);
    } else if (_want && _wide.still && _fall.still) {
      _ticker.stop();
    }
  }

  void _drag(double dy) {
    _pull += dy < 0 || _pull < 0 ? dy : dy * .18;
    _tick.value++;
  }

  // flick it up to send it away
  void _letGo(double v) {
    if (_pull < -12 || v < -250) {
      _fall.x += _pull / 64;
      _pull = 0;
      _gone();
    } else {
      _pull = 0;
      _tick.value++;
    }
  }

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.passthrough,
    children: [
      widget.child,
      if (_now case final n?)
        ValueListenableBuilder<int>(
          valueListenable: _tick,
          child: _inside(n),
          builder: (context, _, inside) => _capsule(n, inside!),
        ),
    ],
  );

  Widget _capsule(VibeNotice n, Widget inside) {
    final light =
        Theme.of(context).brightness == Brightness.light && !n.critical;
    final o = _wide.x;
    final w = math.max(_h, _h + (_full.width - _h) * o);
    final h = _h + (_full.height - _h) * o.clamp(0.0, 1.0);
    final screen = MediaQuery.sizeOf(context).width;
    final fall = _fall.x;
    return Positioned(
      left: (_at.dx - w / 2)
          .clamp(math.min(8.0, screen - w - 8), math.max(8.0, screen - w - 8))
          .toDouble(),
      top: _at.dy - 64 * (1 - fall) + _pull,
      width: w,
      height: h,
      child: Opacity(
        opacity: vibeEase(0, .45, fall),
        child: Transform.scale(
          scale: .72 + .28 * fall.clamp(0.0, 1.0),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onVerticalDragUpdate: (d) => _drag(d.delta.dy),
            onVerticalDragEnd: (d) => _letGo(d.primaryVelocity ?? 0),
            onVerticalDragCancel: () => _letGo(0),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: n.critical
                    ? const Color(0xFF130C0D)
                    : light
                    ? const Color(0xFFFFFFFF)
                    : const Color(0xFF24252E),
                borderRadius: BorderRadius.circular(_h / 2),
                border: Border.all(
                  width: .6,
                  color: n.critical
                      ? const Color(0x3DFF8A8A)
                      : light
                      ? const Color(0x12000000)
                      : const Color(0x1FFFFFFF),
                ),
                boxShadow: [
                  BoxShadow(
                    color: light
                        ? const Color(0x2E2A2840)
                        : const Color(0x4D000000),
                    blurRadius: 26,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(_h / 2),
                child: OverflowBox(
                  alignment: Alignment.topLeft,
                  minWidth: 0,
                  maxWidth: math.max(_full.width, w),
                  minHeight: 0,
                  maxHeight: math.max(_full.height, h),
                  child: inside,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _inside(VibeNotice n) {
    final light =
        Theme.of(context).brightness == Brightness.light && !n.critical;
    final ink = light ? const Color(0xFF1B1B21) : Colors.white;
    final act = n.action;
    final face = n.face;
    return SizedBox(
      width: _full.width,
      height: _full.height,
      child: Stack(
        children: [
          if (face != null)
            Positioned(
              left: 0,
              top: 0,
              width: _h,
              height: _h,
              child: IconTheme(
                data: IconThemeData(color: ink, size: 23),
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 240),
                  child: SizedBox.square(
                    key: ValueKey(_face),
                    dimension: _h,
                    child: Center(child: face),
                  ),
                ),
              ),
            ),
          // the words come out once there's room for them
          Positioned.fill(
            child: ValueListenableBuilder<int>(
              valueListenable: _tick,
              builder: (context, _, child) {
                final o = vibeEase(.35, .9, _wide.x);
                return Opacity(
                  opacity: o,
                  child: Transform.translate(
                    offset: Offset((1 - o) * -10, 0),
                    child: child,
                  ),
                );
              },
              child: Row(
                children: [
                  SizedBox(width: face == null ? 22 : 52),
                  SizedBox(
                    width: _wordsW,
                    child: Semantics(
                      liveRegion: true,
                      child: Text(
                        n.words,
                        maxLines: 5,
                        overflow: TextOverflow.ellipsis,
                        style: _style(FontWeight.w600).copyWith(color: ink),
                      ),
                    ),
                  ),
                  if (act != null)
                    Expanded(
                      child: Semantics(
                        button: true,
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () {
                            VibeHaptics.light();
                            _gone();
                            n.onAction?.call();
                          },
                          child: Center(
                            child: Text(
                              act,
                              maxLines: 1,
                              softWrap: false,
                              style: _style(FontWeight.w700).copyWith(
                                color: n.critical
                                    ? const Color(0xFFFF8D90)
                                    : light
                                    ? const Color(0xFF3F55A0)
                                    : const Color(0xFFAFC0FF),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

enum VibeNoticeKind { tick, alert, shield, safe, offline, online, busy, bell, quiet }

/// The small drawings in the capsule.
class VibeNoticeMark extends StatelessWidget {
  final VibeNoticeKind kind;
  const VibeNoticeMark(this.kind, {super.key});

  /// The one that goes with [words], if any does.
  static Widget? of(String words, {bool busy = false}) {
    final w = words.toLowerCase();
    bool has(String r) => RegExp(r).hasMatch(w);
    final kind = busy || w.endsWith('…') || w.endsWith('...')
        ? VibeNoticeKind.busy
        : has(
            r"(could ?n.t|could not|can.t|cannot|failed|error|exception|wrong|"
            r"denied|no permission|\bnot found|needs the|isn.t|doesn.t|oops)",
          )
        ? VibeNoticeKind.alert
        : has(r'^muted')
        ? VibeNoticeKind.quiet
        : has(r'^notifications on')
        ? VibeNoticeKind.bell
        : has(
            r'\b(copied|saved|added|deleted|created|changed|sent|imported|'
            r'scheduled|reported|invited|removed|joined|up to date|'
            r'latest version|done|installed|exported)\b',
          )
        ? VibeNoticeKind.tick
        : null;
    return kind == null ? null : VibeNoticeMark(kind);
  }

  @override
  Widget build(BuildContext context) {
    final ink = IconTheme.of(context).color ?? Colors.white;
    return switch (kind) {
      VibeNoticeKind.busy => SizedBox.square(
        dimension: 21,
        child: CircularProgressIndicator(
          strokeWidth: 2.4,
          color: ink,
          backgroundColor: ink.withValues(alpha: .16),
        ),
      ),
      VibeNoticeKind.bell => const Icon(KeeprIcons.notifications),
      VibeNoticeKind.quiet => const Icon(KeeprIcons.notifications_off),
      _ => TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 580),
        curve: const Interval(.28, 1, curve: Cubic(.3, 0, .1, 1)),
        builder: (context, t, _) =>
            CustomPaint(size: const Size.square(25), painter: _Mark(kind, ink, t)),
      ),
    };
  }
}

class _Mark extends CustomPainter {
  final VibeNoticeKind kind;
  final Color ink;
  final double t;
  const _Mark(this.kind, this.ink, this.t);

  static const _shield =
      'M12 2.3L19.8 5.3V11.2C19.8 16.5 16.5 19.7 12 21.7'
      'C7.5 19.7 4.2 16.5 4.2 11.2V5.3Z';

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24);
    Paint line(Color c, double w) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = w
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = c;
    // a line being drawn
    void draw(String d, Paint p) {
      for (final m in VibeGlyph.path(d).computeMetrics()) {
        if (t > 0) canvas.drawPath(m.extractPath(0, m.length * t), p);
      }
    }

    void waves(Paint p) {
      for (final r in [5.6, 10.6]) {
        canvas.drawArc(
          Rect.fromCircle(center: const Offset(12, 18), radius: r),
          -math.pi * .75,
          math.pi / 2,
          false,
          p,
        );
      }
      canvas.drawCircle(const Offset(12, 18), 1.5, Paint()..color = p.color);
    }

    switch (kind) {
      case VibeNoticeKind.tick:
        draw('M5.5 12.7L9.8 17L18.8 7.5', line(ink, 2.5));
      case VibeNoticeKind.alert:
        canvas.drawCircle(
          const Offset(12, 12),
          9.6,
          Paint()..color = const Color(0xFFFF7A6B),
        );
        final p = line(const Color(0xFF2A0F0C), 2.3);
        canvas
          ..drawLine(const Offset(12, 7.4), const Offset(12, 12.6), p)
          ..drawLine(const Offset(12, 16.3), const Offset(12, 16.4), p);
      case VibeNoticeKind.shield:
        canvas.drawPath(
          VibeGlyph.path(_shield),
          Paint()..color = const Color(0xFFFF5A60),
        );
        final p = line(const Color(0xFF130C0D), 2.3);
        canvas
          ..drawLine(const Offset(12, 7.7), const Offset(12, 12.7), p)
          ..drawLine(const Offset(12, 16.1), const Offset(12, 16.2), p);
      case VibeNoticeKind.safe:
        canvas.drawPath(
          VibeGlyph.path(_shield),
          Paint()..color = const Color(0xFF4CC38A),
        );
        draw(
          'M8.3 12.1L10.9 14.7L15.8 9.5',
          line(const Color(0xFF0E1F17), 2.3),
        );
      case VibeNoticeKind.online:
        waves(line(const Color(0xFF4CC38A), 2.3));
      case VibeNoticeKind.offline:
        canvas.saveLayer(const Rect.fromLTWH(-2, -2, 28, 28), Paint());
        waves(line(ink, 2.3));
        canvas
          ..drawLine(
            const Offset(4.6, 4.6),
            const Offset(19.6, 19.6),
            line(ink, 6)..blendMode = BlendMode.clear,
          )
          ..drawLine(
            const Offset(4.6, 4.6),
            Offset.lerp(const Offset(4.6, 4.6), const Offset(19.6, 19.6), t)!,
            line(ink, 2.3),
          )
          ..restore();
      default:
    }
  }

  @override
  bool shouldRepaint(_Mark old) =>
      old.t != t || old.ink != ink || old.kind != kind;
}

/// Photos being saved: a small pile with a ring that fills round it.
class VibeNoticePile extends StatelessWidget {
  final List<Widget> photos;

  /// 0 to 1, or null once there's nothing more to wait for.
  final double? done;
  const VibeNoticePile(this.photos, {this.done, super.key});

  @override
  Widget build(BuildContext context) {
    final ink = IconTheme.of(context).color ?? Colors.white;
    final edge = ink.computeLuminance() > .5
        ? const Color(0xFF24252E)
        : Colors.white;
    final shown = photos.take(3).toList();
    final n = shown.length;
    final ring = done;
    return Stack(
      alignment: Alignment.center,
      children: [
        // the ones behind lean out to the right
        for (var k = n - 1; k >= 0; k--)
          Transform.translate(
            offset: Offset(k * 3.6 - (n - 1) * 2.4, k * -.5),
            child: Transform.rotate(
              angle: k * .15,
              alignment: const Alignment(0, .8),
              child: Container(
                width: 22 - k * 1.3,
                height: 22 - k * 1.3,
                decoration: BoxDecoration(
                  color: Color.lerp(edge, ink, .25),
                  borderRadius: BorderRadius.circular(6.5),
                  boxShadow: [BoxShadow(color: edge, spreadRadius: 1.5)],
                ),
                clipBehavior: Clip.antiAlias,
                child: FittedBox(
                  fit: BoxFit.cover,
                  clipBehavior: Clip.hardEdge,
                  child: SizedBox.square(dimension: 44, child: shown[k]),
                ),
              ),
            ),
          ),
        if (ring != null)
          SizedBox.square(
            dimension: 42,
            child: TweenAnimationBuilder<double>(
              tween: Tween(end: math.max(.04, ring)),
              duration: const Duration(milliseconds: 400),
              curve: const Cubic(.2, 0, 0, 1),
              builder: (_, v, _) => CircularProgressIndicator(
                value: v,
                strokeWidth: 2.4,
                color: ink,
                backgroundColor: ink.withValues(alpha: .16),
              ),
            ),
          ),
      ],
    );
  }
}
