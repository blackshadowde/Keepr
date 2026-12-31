// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:matrix/matrix.dart';

import 'package:vibe/widgets/avatar.dart';

// the app's three motion curves
const _emph = Cubic(.05, .7, .1, 1);
const _std = Cubic(.2, 0, 0, 1);
const _exit = Cubic(.3, 0, .8, .15);

/// What the signing-in screen shows. The sign-in page drives it step by
/// step with what is really happening.
class VibeSigningIn extends ChangeNotifier {
  int step = 1;
  String title = 'Finding your server';
  String detail = '';
  bool open = false, failed = false;
  Uri? picture;
  String name = '';
  Client? client;

  /// Your picture from the new engine.
  Widget Function(double size)? face;

  /// Opens the screen over the sign-in page.
  static VibeSigningIn show(BuildContext context) {
    final s = VibeSigningIn();
    Navigator.of(context).push(
      PageRouteBuilder(
        opaque: true,
        transitionDuration: const Duration(milliseconds: 400),
        reverseTransitionDuration: const Duration(milliseconds: 250),
        pageBuilder: (_, _, _) => _SigningInPage(s),
        transitionsBuilder: (_, a, _, child) => FadeTransition(
          opacity: CurvedAnimation(parent: a, curve: _std, reverseCurve: _exit),
          child: child,
        ),
      ),
    );
    return s;
  }

  void say(int step, String title, [String detail = '']) {
    this.step = step;
    this.title = title;
    this.detail = detail;
    notifyListeners();
  }

  /// The password was right: the lock opens and gives way to your picture.
  Future<void> welcome(Client client) async {
    this.client = client;
    open = true;
    say(2, 'Signed in', '');
    try {
      final p = await client
          .getProfileFromUserId(client.userID!)
          .timeout(const Duration(seconds: 4));
      picture = p.avatarUrl;
      name = p.displayName ?? '';
    } catch (_) {}
    if (name.isEmpty) name = client.userID?.localpart ?? '';
    await Future.delayed(const Duration(milliseconds: 450));
    say(2, 'Welcome back, $name', 'Signed in on this phone');
    await Future.delayed(const Duration(milliseconds: 1500));
  }

  /// The same for an account on the new engine.
  Future<void> greet(String name, Widget Function(double size) face) async {
    this.name = name;
    this.face = face;
    open = true;
    say(2, 'Signed in', '');
    await Future.delayed(const Duration(milliseconds: 450));
    say(2, 'Welcome back, $name', 'Signed in on this phone');
    await Future.delayed(const Duration(milliseconds: 1500));
  }

  /// It didn't work: the ring drains red and the lock shakes once. The
  /// sign-in page comes back with the reason by the password.
  Future<void> fail(String title, String detail) async {
    failed = true;
    say(step, title, detail);
    await Future.delayed(const Duration(milliseconds: 1700));
  }
}

class _SigningInPage extends StatefulWidget {
  final VibeSigningIn s;
  const _SigningInPage(this.s);

  @override
  State<_SigningInPage> createState() => _SigningInPageState();
}

class _SigningInPageState extends State<_SigningInPage>
    with TickerProviderStateMixin {
  // the ring turning while it works, closing when signed in, draining on fail
  late final _spin = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  )..repeat();
  late final _close = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 600),
  );
  late final _drain = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 350),
  );
  late final _shake = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
  );
  late final _shackle = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 500),
  );

  @override
  void initState() {
    super.initState();
    widget.s.addListener(_changed);
  }

  void _changed() {
    final s = widget.s;
    if (s.open && _close.status == AnimationStatus.dismissed) {
      _close.forward();
      Future.delayed(const Duration(milliseconds: 80), () {
        if (mounted) _shackle.forward();
      });
    }
    if (s.failed && _drain.status == AnimationStatus.dismissed) {
      _drain.forward();
      _shake.forward();
    }
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    widget.s.removeListener(_changed);
    for (final c in [_spin, _close, _drain, _shake, _shackle]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.s;
    final cs = Theme.of(context).colorScheme;
    final size = MediaQuery.sizeOf(context);
    final stage = math.min(size.width * .44, 200.0);
    final still = MediaQuery.disableAnimationsOf(context);
    return PopScope(
      canPop: s.failed,
      child: Scaffold(
        backgroundColor: cs.surface,
        body: SafeArea(
          // the whole width, so the ring and words sit in the middle of the
          // screen (on its own the column hugged its widest line, at the left)
          child: SizedBox(
            width: double.infinity,
            child: Column(
            children: [
              SizedBox(height: size.height * .3 - stage / 2 - 24),
              SizedBox(
                width: stage,
                height: stage,
                child: AnimatedBuilder(
                  animation: Listenable.merge([
                    _spin,
                    _close,
                    _drain,
                    _shake,
                    _shackle,
                  ]),
                  builder: (context, _) {
                    final shake = still ? 0.0 : _shakeAt(_shake.value);
                    final you = s.open && _close.isCompleted;
                    return Stack(
                      fit: StackFit.expand,
                      children: [
                        CustomPaint(
                          painter: _RingPainter(
                            spin: still ? 0 : _spin.value,
                            close: _emph.transform(_close.value),
                            drain: _exit.transform(_drain.value),
                            track: cs.surfaceContainerHighest,
                            color: s.failed ? cs.error : cs.primary,
                          ),
                        ),
                        // the lock, until your picture takes its place
                        AnimatedOpacity(
                          opacity: you ? 0 : 1,
                          duration: const Duration(milliseconds: 250),
                          curve: _exit,
                          child: AnimatedScale(
                            scale: you ? .6 : 1,
                            duration: const Duration(milliseconds: 300),
                            curve: _exit,
                            child: Transform.translate(
                              offset: Offset(shake, 0),
                              child: Padding(
                                padding: EdgeInsets.all(stage * .3),
                                child: CustomPaint(
                                  painter: _LockPainter(
                                    open: _emph.transform(_shackle.value),
                                    color: s.failed ? cs.error : cs.primary,
                                    hole: cs.surface,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        Padding(
                          padding: EdgeInsets.all(stage * .09),
                          child: AnimatedOpacity(
                            opacity: you ? 1 : 0,
                            duration: const Duration(milliseconds: 350),
                            curve: _std,
                            child: AnimatedScale(
                              scale: you ? 1 : .7,
                              duration: const Duration(milliseconds: 550),
                              curve: _emph,
                              child: s.face != null
                                  ? s.face!(stage * .82)
                                  : s.client == null
                                  ? const SizedBox.shrink()
                                  : Avatar(
                                      mxContent: s.picture,
                                      name: s.name,
                                      size: stage * .82,
                                      client: s.client,
                                    ),
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
              const SizedBox(height: 36),
              // the words: one line for the real step, slid in as it changes
              // (room for two lines of each, also with large text)
              SizedBox(
                height: MediaQuery.textScalerOf(context).scale(100) + 8,
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 320),
                  reverseDuration: const Duration(milliseconds: 220),
                  switchInCurve: _emph,
                  switchOutCurve: _exit,
                  transitionBuilder: (child, a) => FadeTransition(
                    opacity: a,
                    child: SlideTransition(
                      position: Tween(
                        begin: const Offset(0, .12),
                        end: Offset.zero,
                      ).animate(a),
                      child: child,
                    ),
                  ),
                  layoutBuilder: (current, previous) => Stack(
                    alignment: Alignment.topCenter,
                    children: [...previous, ?current],
                  ),
                  child: Padding(
                    key: ValueKey('${s.title}|${s.detail}'),
                    padding: const EdgeInsets.symmetric(horizontal: 32),
                    child: Column(
                      children: [
                        Text(
                          s.title,
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w700,
                            height: 1.2,
                            color: cs.onSurface,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          s.detail,
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          style: TextStyle(
                            fontSize: 14.5,
                            color: cs.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 4),
              // four short bars: server, password, older messages, chats
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var i = 0; i < 4; i++)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 3),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(2),
                        child: SizedBox(
                          width: 22,
                          height: 4,
                          child: ColoredBox(
                            color: cs.surfaceContainerHighest,
                            child: AnimatedFractionallySizedBox(
                              duration: const Duration(milliseconds: 500),
                              curve: _emph,
                              alignment: Alignment.centerLeft,
                              widthFactor: i < s.step ? 1 : 0,
                              child: ColoredBox(
                                color: s.failed && i == s.step - 1
                                    ? cs.error
                                    : cs.primary,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
          ),
        ),
      ),
    );
  }

  // five swings, 9 px down to 1
  static double _shakeAt(double t) {
    if (t <= 0 || t >= 1) return 0;
    const keys = [0.0, -9.0, 7.0, -5.0, 3.0, -1.0, 0.0];
    final f = t * (keys.length - 1), i = f.floor();
    return keys[i] + (keys[i + 1] - keys[i]) * (f - i);
  }
}

class _RingPainter extends CustomPainter {
  final double spin, close, drain;
  final Color track, color;
  _RingPainter({
    required this.spin,
    required this.close,
    required this.drain,
    required this.track,
    required this.color,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.width / 2 - 3;
    final c = size.center(Offset.zero);
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = track,
    );
    // working: a short arc that turns and breathes
    final breathe = .5 - .5 * math.cos(spin * 2 * math.pi);
    var sweep = (.02 + .31 * _std.transform(breathe)) * 2 * math.pi;
    var start = spin * 2 * math.pi - math.pi / 2;
    // signed in: it grows to a full circle; failed: it drains away
    sweep = sweep + (2 * math.pi - sweep) * close;
    start = start * (1 - close) + (-math.pi / 2) * close;
    sweep *= 1 - drain;
    if (sweep <= .001) return;
    canvas.drawArc(
      Rect.fromCircle(center: c, radius: r),
      start,
      sweep,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.5
        ..strokeCap = StrokeCap.round
        ..color = color.withValues(alpha: 1 - drain * .9),
    );
  }

  @override
  bool shouldRepaint(_RingPainter o) =>
      o.spin != spin ||
      o.close != close ||
      o.drain != drain ||
      o.color != color ||
      o.track != track;
}

class _LockPainter extends CustomPainter {
  final double open;
  final Color color, hole;
  _LockPainter({required this.open, required this.color, required this.hole});

  @override
  void paint(Canvas canvas, Size size) {
    final u = size.width / 24;
    canvas.scale(u);
    final body = Paint()..color = color;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(4.6, 10, 14.8, 11),
        const Radius.circular(3.2),
      ),
      body,
    );
    canvas.drawCircle(const Offset(12, 15.3), 1.7, Paint()..color = hole);
    // the shackle lifts and swings open from its right leg
    canvas.save();
    canvas.translate(16.4, 10.2 - 2.2 * open);
    canvas.rotate(-26 * math.pi / 180 * open);
    canvas.translate(-16.4, -10.2);
    canvas.drawPath(
      Path()
        ..moveTo(7.6, 10.2)
        ..lineTo(7.6, 7.4)
        ..arcToPoint(const Offset(16.4, 7.4), radius: const Radius.circular(4.4))
        ..lineTo(16.4, 10.2),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6
        ..strokeCap = StrokeCap.round
        ..color = color,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_LockPainter o) =>
      o.open != open || o.color != color || o.hole != hole;
}

/// Your picture inside the ring: closed, or turning while something works.
/// Used where signing in carries on (unlocking older messages).
class VibeRingPicture extends StatefulWidget {
  final Client client;
  final double size;
  final bool busy;
  const VibeRingPicture({
    required this.client,
    this.size = 112,
    this.busy = false,
    super.key,
  });

  @override
  State<VibeRingPicture> createState() => _VibeRingPictureState();
}

class _VibeRingPictureState extends State<VibeRingPicture>
    with SingleTickerProviderStateMixin {
  late final _spin = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  );
  late final Future<Profile> _me = widget.client.getProfileFromUserId(
    widget.client.userID!,
  );

  @override
  void initState() {
    super.initState();
    if (widget.busy) _spin.repeat();
  }

  @override
  void didUpdateWidget(VibeRingPicture old) {
    super.didUpdateWidget(old);
    if (widget.busy && !_spin.isAnimating) _spin.repeat();
    if (!widget.busy) _spin.stop();
  }

  @override
  void dispose() {
    _spin.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final s = widget.size;
    return SizedBox(
      width: s,
      height: s,
      child: Stack(
        fit: StackFit.expand,
        children: [
          AnimatedBuilder(
            animation: _spin,
            builder: (context, _) => CustomPaint(
              painter: _RingPainter(
                spin: _spin.value,
                close: widget.busy ? 0 : 1,
                drain: 0,
                track: cs.surfaceContainerHighest,
                color: cs.primary,
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.all(s * .09),
            child: FutureBuilder<Profile>(
              future: _me,
              builder: (context, snap) => Avatar(
                mxContent: snap.data?.avatarUrl,
                name:
                    snap.data?.displayName ??
                    widget.client.userID?.localpart ??
                    '',
                size: s * .82,
                client: widget.client,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A soft double pulse around an icon: waiting for another device.
class VibePulse extends StatefulWidget {
  final Widget child;
  final Color color;
  final bool on;
  const VibePulse({
    required this.child,
    required this.color,
    this.on = true,
    super.key,
  });

  @override
  State<VibePulse> createState() => _VibePulseState();
}

class _VibePulseState extends State<VibePulse>
    with SingleTickerProviderStateMixin {
  late final _t = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  )..repeat();

  @override
  void dispose() {
    _t.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 44,
    height: 44,
    child: Stack(
      clipBehavior: Clip.none,
      fit: StackFit.expand,
      children: [
        if (widget.on && !MediaQuery.disableAnimationsOf(context))
          for (final shift in const [0.0, .5])
            AnimatedBuilder(
              animation: _t,
              builder: (context, _) {
                final v = _std.transform((_t.value + shift) % 1);
                return Opacity(
                  opacity: .6 * (1 - v),
                  child: Transform.scale(
                    scale: 1 + .7 * v,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: widget.color, width: 2),
                      ),
                    ),
                  ),
                );
              },
            ),
        widget.child,
      ],
    ),
  );
}
