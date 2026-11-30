// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter/material.dart';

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
  const VibeGlyph({this.lines = const [], this.fills = const [], this.solid = const []});

  static const reply = VibeGlyph(
    fills: ['M10 5.5L3.8 11.6L10 17.7Z'],
    lines: ['M10 5.5L3.8 11.6L10 17.7', 'M4.6 11.6H13.5C17.1 11.6 20.2 14.4 20.2 18.2V19'],
  );
  static const forward = VibeGlyph(
    fills: ['M14 5.5L20.2 11.6L14 17.7Z'],
    lines: ['M14 5.5L20.2 11.6L14 17.7', 'M19.4 11.6H10.5C6.9 11.6 3.8 14.4 3.8 18.2V19'],
  );
  static const edit = VibeGlyph(
    fills: ['M15.6 4.6L19.4 8.4L9.2 18.6L4.6 19.4L5.4 14.8Z'],
    lines: ['M15.6 4.6L19.4 8.4L9.2 18.6L4.6 19.4L5.4 14.8Z', 'M13.4 6.8L17.2 10.6'],
  );
  static const select = VibeGlyph(
    fills: ['rr:7,9.2,10,5.6,1.6'],
    lines: [
      'M8 4.2H6.2C5.1 4.2 4.2 5.1 4.2 6.2V8',
      'M16 4.2H17.8C18.9 4.2 19.8 5.1 19.8 6.2V8',
      'M8 19.8H6.2C5.1 19.8 4.2 18.9 4.2 17.8V16',
      'M16 19.8H17.8C18.9 19.8 19.8 18.9 19.8 17.8V16',
    ],
  );
  static const copy = VibeGlyph(
    fills: ['rr:8.6,8.6,11.4,11.4,3'],
    lines: ['rr:8.6,8.6,11.4,11.4,3', 'M15.4 8.6V7C15.4 5.3 14.1 4 12.4 4H7C5.3 4 4 5.3 4 7V12.4C4 14.1 5.3 15.4 7 15.4H8.6'],
  );
  static const thread = VibeGlyph(
    fills: ['M4.5 6.5C4.5 5.4 5.4 4.5 6.5 4.5H14C15.1 4.5 16 5.4 16 6.5V11C16 12.1 15.1 13 14 13H9L6 15.6V13H6.5C5.4 13 4.5 12.1 4.5 11Z'],
    lines: [
      'M4.5 6.5C4.5 5.4 5.4 4.5 6.5 4.5H14C15.1 4.5 16 5.4 16 6.5V11C16 12.1 15.1 13 14 13H9L6 15.6V13H6.5C5.4 13 4.5 12.1 4.5 11Z',
      'M18.6 9.4C19.1 9.6 19.5 10.1 19.5 10.7V15.4C19.5 16.2 18.8 16.9 18 16.9V19.4L15 16.9H11.5C10.8 16.9 10.2 16.5 10 15.9',
    ],
  );
  static const pin = VibeGlyph(
    fills: ['M9.2 4.2H14.8L14.1 9.8L17.2 13.1H6.8L9.9 9.8Z'],
    lines: ['M9.2 4.2H14.8L14.1 9.8L17.2 13.1H6.8L9.9 9.8Z', 'M12 13.1V20'],
  );
  static const star = VibeGlyph(
    fills: ['M12 3.8L14.5 9L20.2 9.7L16 13.6L17.1 19.3L12 16.5L6.9 19.3L8 13.6L3.8 9.7L9.5 9Z'],
    lines: ['M12 3.8L14.5 9L20.2 9.7L16 13.6L17.1 19.3L12 16.5L6.9 19.3L8 13.6L3.8 9.7L9.5 9Z'],
  );
  static const starred = VibeGlyph(
    solid: ['M12 3.8L14.5 9L20.2 9.7L16 13.6L17.1 19.3L12 16.5L6.9 19.3L8 13.6L3.8 9.7L9.5 9Z'],
    lines: ['M12 3.8L14.5 9L20.2 9.7L16 13.6L17.1 19.3L12 16.5L6.9 19.3L8 13.6L3.8 9.7L9.5 9Z'],
  );
  static const delete = VibeGlyph(
    fills: ['M6.4 7.4H17.6L16.8 18.4C16.7 19.3 16 20 15.1 20H8.9C8 20 7.3 19.3 7.2 18.4Z'],
    lines: [
      'M6.4 7.4H17.6L16.8 18.4C16.7 19.3 16 20 15.1 20H8.9C8 20 7.3 19.3 7.2 18.4Z',
      'M4.4 7.4H19.6',
      'M9.4 7.4V5.6C9.4 4.9 10 4.3 10.7 4.3H13.3C14 4.3 14.6 4.9 14.6 5.6V7.4',
      'M10.4 11V16.2',
      'M13.6 11V16.2',
    ],
  );
  static const more = VibeGlyph(solid: ['c:5.6,12,1.7', 'c:12,12,1.7', 'c:18.4,12,1.7']);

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
  Widget build(BuildContext context) => CustomPaint(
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
