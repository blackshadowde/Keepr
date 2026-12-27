// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:ui' as ui;

import 'package:flutter/material.dart';

/// The chat's header: from the very top to under the buttons, from edge to
/// edge, in the theme's colour. The messages are a sheet with round corners
/// that slides beneath it, blurred where it does.
class VibeChatHeader extends StatelessWidget {
  /// How far the header reaches down in the middle; at the sides it curves on
  /// for another [curve].
  final double height;
  const VibeChatHeader({required this.height, super.key});

  static const curve = 28.0;

  /// The buttons' own colour on it.
  static Color tile(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Theme.of(context).brightness == Brightness.dark
        ? cs.onSurface.withValues(alpha: .09)
        : cs.surfaceContainerLowest.withValues(alpha: .82);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final tint = Color.alphaBlend(
      cs.primary.withValues(alpha: dark ? .17 : .20),
      cs.surfaceContainer,
    );
    return IgnorePointer(
      child: SizedBox(
        height: height + curve,
        width: double.infinity,
        child: RepaintBoundary(
          child: ClipPath(
            clipper: const _Sheet(),
            child: BackdropFilter(
              filter: ui.ImageFilter.blur(sigmaX: 18, sigmaY: 18),
              child: CustomPaint(
                painter: _Edge(
                  tint.withValues(alpha: dark ? .72 : .74),
                  cs.outlineVariant.withValues(alpha: dark ? .4 : .55),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The header's outline: straight on top, the round corners of the sheet cut
/// out of its foot.
Path _outline(Size s, {bool foot = false}) {
  const r = VibeChatHeader.curve;
  final h = s.height - r;
  final p = Path();
  if (foot) {
    p.moveTo(s.width, s.height);
  } else {
    p
      ..moveTo(0, 0)
      ..lineTo(s.width, 0)
      ..lineTo(s.width, s.height);
  }
  p
    ..arcToPoint(
      Offset(s.width - r, h),
      radius: const Radius.circular(r),
      clockwise: false,
    )
    ..lineTo(r, h)
    ..arcToPoint(
      Offset(0, s.height),
      radius: const Radius.circular(r),
      clockwise: false,
    );
  if (!foot) p.close();
  return p;
}

class _Sheet extends CustomClipper<Path> {
  const _Sheet();
  @override
  Path getClip(Size size) => _outline(size);
  @override
  bool shouldReclip(_Sheet old) => false;
}

class _Edge extends CustomPainter {
  final Color fill, line;
  const _Edge(this.fill, this.line);

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..drawRect(Offset.zero & size, Paint()..color = fill)
      ..drawPath(
        _outline(size, foot: true),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = line,
      );
  }

  @override
  bool shouldRepaint(_Edge old) => old.fill != fill || old.line != line;
}

/// Buttons side by side on the header, as one shape cut into tiles: round at
/// both ends, nearly square where they meet.
class VibeHeaderTiles extends StatelessWidget {
  final List<Widget> children;
  const VibeHeaderTiles(this.children, {super.key});

  @override
  Widget build(BuildContext context) {
    final color = VibeChatHeader.tile(context);
    const far = Radius.circular(22), near = Radius.circular(9);
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 2,
      children: [
        for (final (i, c) in children.indexed)
          Material(
            color: color,
            borderRadius: BorderRadiusDirectional.horizontal(
              start: i == 0 ? far : near,
              end: i == children.length - 1 ? far : near,
            ).resolve(Directionality.of(context)),
            child: SizedBox(width: 44, height: 44, child: c),
          ),
      ],
    );
  }
}
