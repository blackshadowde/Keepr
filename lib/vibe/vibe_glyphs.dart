// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter/material.dart';
import 'package:vibe/vibe/keepr_icons.dart';

/// Keepr's own monochrome icons for the hold-a-message menu: a fine line
/// with a soft fill of the same colour behind it, drawn on a 24 grid.
///
/// Each shape is SVG-like path text (M L H V C Q Z, capital = absolute),
/// or `rr:x,y,w,h,r` for a rounded box and `c:x,y,r` for a circle.
class VibeGlyph {
  final List<String> lines;
  final List<String> fills;

  /// Fills that stay full strength (dots, a chosen star).
  final List<String> solid;
  /// One of Keepr's icons instead of shapes, and the same struck through.
  final IconData? icon, struck;
  const VibeGlyph({
    this.lines = const [],
    this.fills = const [],
    this.solid = const [],
    this.icon,
    this.struck,
  });

  static const reply = VibeGlyph(icon: KeeprIcons.reply);
  static const forward = VibeGlyph(icon: KeeprIcons.shortcut);
  static const edit = VibeGlyph(icon: KeeprIcons.edit);
  static const select = VibeGlyph(icon: KeeprIcons.select_all);
  static const copy = VibeGlyph(icon: KeeprIcons.copy);
  static const thread = VibeGlyph(icon: KeeprIcons.forum);
  static const star = VibeGlyph(icon: KeeprIcons.star_outline);
  static const starred = VibeGlyph(icon: KeeprIcons.star);
  static const delete = VibeGlyph(icon: KeeprIcons.delete);
  static const more = VibeGlyph(icon: KeeprIcons.more_horiz);
  static const pin = VibeGlyph(
    icon: KeeprIcons.push_pin,
    struck: KeeprIcons.push_pin_off,
  );

  static final _paths = <String, Path>{};

  /// The shape as a path on the 24 grid.
  static Path path(String d) => _paths[d] ??= _parse(d);

  static Path _parse(String d) {
    if (d.startsWith('rr:')) {
      final v = d.substring(3).split(',').map(double.parse).toList();
      return Path()
        ..addRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(v[0], v[1], v[2], v[3]),
            Radius.circular(v[4]),
          ),
        );
    }
    if (d.startsWith('c:')) {
      final v = d.substring(2).split(',').map(double.parse).toList();
      return Path()
        ..addOval(Rect.fromCircle(center: Offset(v[0], v[1]), radius: v[2]));
    }
    final p = Path();
    final tokens = RegExp(
      r'[MmLlHhVvCcQqZz]|-?\d*\.?\d+',
    ).allMatches(d).map((m) => m.group(0)!).toList();
    var i = 0, cmd = 'M';
    var x = 0.0, y = 0.0, sx = 0.0, sy = 0.0;
    double n() => double.parse(tokens[i++]);
    while (i < tokens.length) {
      if (RegExp(r'^[A-Za-z]$').hasMatch(tokens[i])) cmd = tokens[i++];
      final rel = cmd == cmd.toLowerCase();
      final ox = rel ? x : 0.0, oy = rel ? y : 0.0;
      switch (cmd.toUpperCase()) {
        case 'M':
          x = ox + n();
          y = oy + n();
          sx = x;
          sy = y;
          p.moveTo(x, y);
          cmd = rel ? 'l' : 'L';
        case 'L':
          x = ox + n();
          y = oy + n();
          p.lineTo(x, y);
        case 'H':
          x = ox + n();
          p.lineTo(x, y);
        case 'V':
          y = oy + n();
          p.lineTo(x, y);
        case 'C':
          final a = ox + n(), b = oy + n(), c = ox + n(), e = oy + n();
          x = ox + n();
          y = oy + n();
          p.cubicTo(a, b, c, e, x, y);
        case 'Q':
          final a = ox + n(), b = oy + n();
          x = ox + n();
          y = oy + n();
          p.quadraticBezierTo(a, b, x, y);
        case 'Z':
          p.close();
          x = sx;
          y = sy;
      }
    }
    return p;
  }
}

/// Draws a [VibeGlyph] in one colour; [off] strikes it through with a gap
/// either side of the line (Unpin).
class VibeGlyphIcon extends StatelessWidget {
  final VibeGlyph glyph;
  final double size;
  final Color color;
  final bool off;
  const VibeGlyphIcon(
    this.glyph, {
    required this.size,
    required this.color,
    this.off = false,
    super.key,
  });

  @override
  Widget build(BuildContext context) => glyph.icon != null
      ? Icon(
          off ? glyph.struck ?? glyph.icon : glyph.icon,
          size: size,
          color: color,
        )
      : CustomPaint(
    size: Size.square(size),
    painter: _GlyphPainter(glyph, color, off),
  );
}

class _GlyphPainter extends CustomPainter {
  final VibeGlyph glyph;
  final Color color;
  final bool off;
  _GlyphPainter(this.glyph, this.color, this.off);

  @override
  void paint(Canvas canvas, Size size) {
    final k = size.width / 24;
    canvas.saveLayer(Offset.zero & size, Paint());
    canvas.scale(k);
    final soft = Paint()..color = color.withValues(alpha: color.a * .22);
    final full = Paint()..color = color;
    final line = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.7
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    for (final d in glyph.fills) {
      canvas.drawPath(VibeGlyph.path(d), soft);
    }
    for (final d in glyph.solid) {
      canvas.drawPath(VibeGlyph.path(d), full);
    }
    for (final d in glyph.lines) {
      canvas.drawPath(VibeGlyph.path(d), line);
    }
    if (off) {
      // a clear gap, then the slash itself
      canvas.drawLine(
        const Offset(4, 4),
        const Offset(20, 20),
        Paint()
          ..blendMode = BlendMode.clear
          ..strokeWidth = 4.6
          ..strokeCap = StrokeCap.round,
      );
      canvas.drawLine(const Offset(4, 4), const Offset(20, 20), line);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_GlyphPainter old) =>
      old.glyph != glyph || old.color != color || old.off != off;
}
