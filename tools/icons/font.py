# Makes assets/fonts/KeeprIcons.ttf and lib/vibe/keepr_icons.dart from
# shapes.py. Run it here: python3 font.py
import math
import os
import re

from fontTools.fontBuilder import FontBuilder
from fontTools.pens.ttGlyphPen import TTGlyphPen

from shapes import NAMES

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")
EM = 2400
K = EM / 24
# point the way you read, also in languages written from the right
TURNS = {"arrow_back", "arrow_forward", "arrow_right", "chevron_right", "reply",
         "send", "schedule_send", "shortcut", "undo", "logout", "login",
         "keyboard_arrow_left", "keyboard_arrow_right", "subdirectory_arrow_right",
         "list", "open_in_new", "keyboard_return"}


def thin(p, tol=.006):
    """Leaves out points that change nothing."""
    if len(p) < 3:
        return p
    (ax, ay), (bx, by) = p[0], p[-1]
    n = math.hypot(bx - ax, by - ay)
    far, at = 0, 0
    for i in range(1, len(p) - 1):
        x, y = p[i]
        d = (abs((bx - ax) * (ay - y) - (ax - x) * (by - ay)) / n
             if n > 1e-6 else math.hypot(x - ax, y - ay))
        if d > far:
            far, at = d, i
    if far < tol:
        return [p[0], p[-1]]
    return thin(p[:at + 1], tol)[:-1] + thin(p[at:], tol)


def clean(p, closed):
    o = []
    for q in p:
        if not o or math.hypot(q[0] - o[-1][0], q[1] - o[-1][1]) > .02:
            o.append(q)
    if closed and len(o) > 1 and math.hypot(o[0][0] - o[-1][0], o[0][1] - o[-1][1]) < .02:
        o.pop()
    return o


def side(p, r, closed):
    """The line [r] beside a stroke, round at its outer corners."""
    n, out = len(p), []
    for i in range(n):
        a = p[i - 1] if i or closed else None
        b = p[(i + 1) % n] if i < n - 1 or closed else None
        x, y = p[i]
        t = []
        for q, s in ((a, 1), (b, -1)):
            if q:
                dx, dy = (x - q[0]) * s, (y - q[1]) * s
                t.append(math.atan2(dy, dx))
        a0, a1 = t[0], t[-1]
        d = (a1 - a0 + math.pi) % (2 * math.pi) - math.pi
        if d * r <= 0:  # the outer side of a bend
            m = max(1, int(abs(d) / math.radians(12)))
            for k in range(m + 1):
                an = a0 + d * k / m - math.pi / 2
                out.append((x + r * math.cos(an), y + r * math.sin(an)))
        else:
            an = a0 + d / 2 - math.pi / 2
            e = r / max(.35, math.cos(d / 2))
            out.append((x + e * math.cos(an), y + e * math.sin(an)))
    return out


def cap(c, start, r):
    return [(c[0] + r * math.cos(start + math.pi * k / 14),
             c[1] + r * math.sin(start + math.pi * k / 14)) for k in range(15)]


def area(p):
    return sum(a[0] * b[1] - b[0] * a[1] for a, b in zip(p, p[1:] + p[:1])) / 2


def outline(p, closed, w):
    r = w / 2
    p = clean(p, closed)
    if closed:
        a, b = side(p, r, True), side(p, -r, True)
        a, b = (a, b) if abs(area(a)) > abs(area(b)) else (b, a)
        if area(a) < 0:
            a = a[::-1]
        if area(b) > 0:
            b = b[::-1]
        return [a, b]
    if len(p) == 1:
        return [[(p[0][0] + r * math.cos(k * .22), p[0][1] + r * math.sin(k * .22)) for k in range(29)]]
    q = p[::-1]
    end = math.atan2(p[-1][1] - p[-2][1], p[-1][0] - p[-2][0])
    beg = math.atan2(q[-1][1] - q[-2][1], q[-1][0] - q[-2][0])
    o = side(p, r, False) + cap(p[-1], end - math.pi / 2, r)
    o += side(q, r, False) + cap(q[-1], beg - math.pi / 2, r)
    return [o if area(o) > 0 else o[::-1]]


def glyph(icon):
    pen = TTGlyphPen(None)
    for s, c, w in icon.strokes:
        for o in outline(s, c, w):
            draw(pen, o)
    for f in icon.fills:
        f = clean(f, True)
        a, b = side(f, .5, True), side(f, -.5, True)
        a = a if abs(area(a)) > abs(area(b)) else b
        draw(pen, a if area(a) > 0 else a[::-1])
    g = pen.glyph()
    # shapes lie over each other: drawn as one
    if g.numberOfContours > 0:
        g.flags[0] |= 0x40
    return g


def draw(pen, o):
    n = len(o) // 2
    o = thin(o[:n + 1])[:-1] + thin(o[n:] + o[:1])[:-1]
    pts = [(round(x * K), round(EM - y * K)) for x, y in o]
    pts = [p for i, p in enumerate(pts) if p != pts[i - 1]]
    pen.moveTo(pts[0])
    for p in pts[1:]:
        pen.lineTo(p)
    pen.closePath()


def main():
    glyphs, order, cmap, code = {}, [".notdef"], {}, {}
    glyphs[".notdef"] = TTGlyphPen(None).glyph()
    known = {}
    at = 0xE000
    for n in sorted(NAMES):
        i = NAMES[n]
        key = repr((i.strokes, i.fills))
        if key not in known:
            known[key] = at
            order.append(n)
            glyphs[n] = glyph(i)
            cmap[at] = n
            at += 1
        code[n] = known[key]
    fb = FontBuilder(EM, isTTF=True)
    fb.setupGlyphOrder(order)
    fb.setupCharacterMap(cmap)
    fb.setupGlyf(glyphs)
    fb.setupHorizontalMetrics({n: (EM, glyphs[n].xMin if glyphs[n].numberOfContours else 0) for n in order})
    fb.setupHorizontalHeader(ascent=EM, descent=0)
    fb.setupNameTable({"familyName": "KeeprIcons", "styleName": "Regular"})
    fb.setupOS2(sTypoAscender=EM, sTypoDescender=0, usWinAscent=EM, usWinDescent=0)
    fb.setupPost(keepGlyphNames=False)
    fb.font["head"].created = fb.font["head"].modified = 0
    fb.save(os.path.join(ROOT, "assets", "fonts", "KeeprIcons.ttf"))
    with open(os.path.join(ROOT, "lib", "vibe", "keepr_icons.dart"), "w") as f:
        f.write("""// SPDX-License-Identifier: AGPL-3.0-or-later

// Made by tools/icons/font.py: change the shapes there, not here.
import 'package:flutter/widgets.dart';

/// Keepr's own icons: open outlines with one small solid part.
@staticIconProvider
abstract final class KeeprIcons {
  static const _family = 'KeeprIcons';

""")
        for n in sorted(NAMES):
            turn = ", matchTextDirection: true" if n in TURNS else ""
            line = f"  static const {n} = IconData(0x{code[n]:x}, fontFamily: _family{turn});\n"
            if len(line) > 81:
                line = (f"  static const {n} = IconData(\n    0x{code[n]:x},\n    fontFamily: _family,\n"
                        + ("    matchTextDirection: true,\n" if turn else "") + "  );\n")
            f.write(line)
        f.write("}\n")
    print(len(order) - 1, "shapes,", len(NAMES), "names")


main()
