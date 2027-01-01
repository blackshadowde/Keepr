// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher_string.dart';

import 'package:vibe/vibe/keepr_icons.dart';
import 'package:vibe/vibe/vibe_app_info.dart';
import 'package:vibe/vibe/vibe_motion.dart';

const _github = 'https://github.com/blackshadowde';

/// Credits: Keepr's own mark in motion, who made it, and everything it is
/// built on, set like the credits of a film.
class VibeCreditsSheet extends StatelessWidget {
  final ScrollController? scroll;
  const VibeCreditsSheet({this.scroll, super.key});

  static Future<void> show(BuildContext context) => showVibeSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Theme.of(context).colorScheme.surface,
    builder: (_) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: .96,
      minChildSize: .4,
      maxChildSize: .96,
      snap: true,
      builder: (_, scroll) => VibeCreditsSheet(scroll: scroll),
    ),
  );

  static final List<({String role, String name, String? note, String? link})>
  _roll = [
    (
      role: 'Built on',
      name: 'FluffyChat',
      note: 'GNU AGPL v3. Christian Kußowski and contributors',
      link: 'https://github.com/krille-chan/fluffychat',
    ),
    (
      role: 'Network',
      name: 'Matrix',
      note: 'Apache License 2.0. The Matrix.org Foundation',
      link: 'https://matrix.org',
    ),
    (
      role: 'Typeface',
      name: 'Lexend Deca, Google Sans Flex, Open Runde',
      note: 'SIL Open Font License 1.1',
      link: 'https://github.com/googlefonts/lexend',
    ),
    (
      role: 'Sticker lettering',
      name: 'Bangers, Caveat Brush, Lobster, Pacifico',
      note: 'SIL Open Font License 1.1',
      link: 'https://fonts.google.com',
    ),
    (
      role: '',
      name: 'Luckiest Guy, Permanent Marker',
      note: 'Apache License 2.0',
      link: 'https://fonts.google.com',
    ),
    (
      role: 'Sounds',
      name: 'Pixabay',
      note: null,
      link: 'https://pixabay.com',
    ),
    (
      role: 'Animated emoji',
      name: 'Noto Animated Emoji (made smaller)',
      note: 'CC BY 4.0. Google',
      link: 'https://googlefonts.github.io/noto-emoji-animation/',
    ),
    (
      role: 'Notifications',
      name: 'ntfy',
      note: 'Apache License 2.0 / GPL v2',
      link: 'https://ntfy.sh',
    ),
    for (final m in VibeAppInfo.team)
      (role: m.role, name: m.name, note: null, link: null),
  ];

  static void _open(String link) =>
      launchUrlString(link, mode: LaunchMode.externalApplication);

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final soft = TextStyle(
      fontSize: 12,
      height: 1.4,
      color: cs.onSurfaceVariant,
    );
    return ListView(
      controller: scroll,
      padding: EdgeInsets.fromLTRB(
        0,
        12,
        0,
        24 + MediaQuery.paddingOf(context).bottom,
      ),
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16),
                  child: _Hero(),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 20, 24, 28),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Designed and built by',
                              style: soft.copyWith(fontSize: 13),
                            ),
                            Text(
                              'Ashish',
                              style: TextStyle(
                                fontSize: 32,
                                height: 1.15,
                                fontWeight: FontWeight.w700,
                                letterSpacing: -.8,
                                color: cs.onSurface,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Material(
                        color: cs.onSurface,
                        shape: const StadiumBorder(),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: () => _open(_github),
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(16, 12, 13, 12),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  'blackshadowde',
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    height: 1.2,
                                    fontWeight: FontWeight.w600,
                                    color: cs.surface,
                                  ),
                                ),
                                const SizedBox(width: 5),
                                Icon(
                                  KeeprIcons.arrow_outward,
                                  size: 16,
                                  color: cs.surface,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                for (final r in _roll)
                  InkWell(
                    onTap: r.link == null ? null : () => _open(r.link!),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(24, 6, 24, 6),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            flex: 38,
                            child: Text(
                              r.role,
                              textAlign: TextAlign.right,
                              style: soft.copyWith(fontSize: 12.5, height: 1.5),
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            flex: 62,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  r.name,
                                  style: TextStyle(
                                    fontSize: 14,
                                    height: 1.35,
                                    fontWeight: FontWeight.w600,
                                    color: cs.onSurface,
                                  ),
                                ),
                                if (r.note != null) Text(r.note!, style: soft),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 26, 24, 10),
                  child: Text(
                    'More from Ashish',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: cs.onSurface,
                    ),
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 24),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: _VibeXCard(),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 26, 24, 0),
                  child: Text(
                    'Keepr is free software under the GNU AGPL v3, like '
                    'FluffyChat. Every library\'s licence: About, Open-source '
                    'licences.',
                    style: soft,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// The card with Keepr's mark: it types, then its lock closes. Tap it to see
/// it again.
class _Hero extends StatefulWidget {
  const _Hero();

  @override
  State<_Hero> createState() => _HeroState();
}

class _HeroState extends State<_Hero> with SingleTickerProviderStateMixin {
  late final _play = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3300),
  );
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    MediaQuery.disableAnimationsOf(context) ? _play.value = 1 : _play.forward();
  }

  @override
  void dispose() {
    _play.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Keepr',
      button: true,
      excludeSemantics: true,
      child: GestureDetector(
        onTap: () {
          if (!MediaQuery.disableAnimationsOf(context)) _play.forward(from: 0);
        },
        child: Container(
          height: 200,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(28),
            gradient: const RadialGradient(
              center: Alignment(0, -.16),
              radius: 1.25,
              colors: [Color(0xFF3A4CC9), Color(0xFF10123C)],
            ),
          ),
          child: Stack(
            children: [
              Positioned.fill(
                bottom: 28,
                child: Center(
                  child: RepaintBoundary(
                    child: CustomPaint(
                      size: const Size.square(132),
                      painter: _Mark(
                        _play,
                        body: const Color(0xFFEEF1FF),
                        dots: const Color(0xFF2A5BEA),
                        badge: const Color(0xFF2F62F0),
                        lock: Colors.white,
                      ),
                    ),
                  ),
                ),
              ),
              const Positioned(
                left: 18,
                right: 18,
                bottom: 13,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Keepr',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                      ),
                    ),
                    Text(
                      'Private chat',
                      style: TextStyle(fontSize: 12.5, color: Color(0xCCFFFFFF)),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _VibeXCard extends StatelessWidget {
  const _VibeXCard();

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(22),
    child: Material(
      child: Ink(
        width: 104,
        height: 112,
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            radius: 1.1,
            colors: [Colors.white, Color(0xFFD5E1FF)],
          ),
        ),
        child: InkWell(
          onTap: () => VibeCreditsSheet._open('$_github/Vibe-X'),
          child: const Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CustomPaint(
                size: Size.square(62),
                painter: _Mark(
                  AlwaysStoppedAnimation(1),
                  body: Color(0xFF1F6BFF),
                  dots: Colors.white,
                  badge: Color(0xFFF3F6FF),
                  lock: Color(0xFF1F6BFF),
                ),
              ),
              SizedBox(height: 4),
              Text(
                'Vibe X',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF10131F),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// The speech bubble with its three dots and the lock, as in the app's icon.
class _Mark extends CustomPainter {
  final Animation<double> play;
  final Color body, dots, badge, lock;
  const _Mark(
    this.play, {
    required this.body,
    required this.dots,
    required this.badge,
    required this.lock,
  }) : super(repaint: play);

  // grows in and settles, a touch past its size on the way
  static double _pop(double ms, double from, double long) {
    final x = ((ms - from) / long).clamp(0.0, 1.0);
    if (x == 0 || x == 1) return x;
    return 1 - math.pow(2, -9 * x) * math.cos(x * 7.6) * (1 - x);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final ms = play.value * 3300;
    final paint = Paint();
    // the icon's own measures: 320 wide, starting at 96
    canvas.scale(size.width / 320);
    canvas.translate(-96, -96);

    void grown(Offset from, double scale, VoidCallback draw) {
      if (scale <= 0) return;
      canvas.save();
      canvas.translate(from.dx, from.dy);
      canvas.scale(scale);
      canvas.translate(-from.dx, -from.dy);
      draw();
      canvas.restore();
    }

    grown(const Offset(134, 344), _pop(ms, 100, 900), () {
      canvas.drawPath(
        Path()
          ..moveTo(182, 167)
          ..lineTo(331, 167)
          ..arcToPoint(
            const Offset(331, 320),
            radius: const Radius.elliptical(73, 76.5),
          )
          ..lineTo(181, 320)
          ..lineTo(134, 344)
          ..lineTo(144, 306)
          ..arcToPoint(const Offset(182, 167), radius: const Radius.circular(76))
          ..close(),
        paint..color = body,
      );
      for (var i = 0; i < 3; i++) {
        final x = 181.0 + 67 * i;
        // typing: each dot hops twice, one after the other
        final hop = (ms - 1050 - i * 110) / 520;
        final up = hop > 0 && hop < 2 ? math.sin(hop * math.pi).abs() * 18 : 0;
        canvas.drawCircle(
          Offset(x, 240.0 - up),
          21.5 * _pop(ms, 420 + i * 90, 600),
          paint..color = dots,
        );
      }
    });

    grown(const Offset(371, 289), _pop(ms, 2250, 700), () {
      // where the badge is the page's own colour it cuts into the bubble
      canvas.drawCircle(
        const Offset(371, 289),
        lock == body ? 41 : 35,
        paint..color = badge,
      );
      // the shackle drops shut
      final shut = Curves.easeInOutCubic.transform(
        ((ms - 2700) / 320).clamp(0.0, 1.0),
      );
      final y = -9 * (1 - shut);
      canvas.drawPath(
        Path()
          ..moveTo(360, 289 + y)
          ..lineTo(360, 278.5 + y)
          ..arcToPoint(Offset(382, 278.5 + y), radius: const Radius.circular(11))
          ..lineTo(382, 289 + y),
        Paint()
          ..color = lock
          ..style = PaintingStyle.stroke
          ..strokeWidth = 6.5
          ..strokeCap = StrokeCap.round,
      );
      canvas.drawRRect(
        RRect.fromLTRBR(355, 286, 387, 311, const Radius.circular(6)),
        paint..color = lock,
      );
      canvas.drawCircle(const Offset(371, 297.5), 4, paint..color = badge);
    });
  }

  @override
  bool shouldRepaint(_Mark old) => old.body != body || old.play != play;
}
