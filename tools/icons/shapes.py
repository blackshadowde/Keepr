# Keepr's icons: open outlines with one small solid part, on a 24 grid.
# base.json holds the shapes shared with Showtune; the rest is drawn here.
import json
import math
import os
import re

HERE = os.path.dirname(os.path.abspath(__file__))
BASE = json.load(open(os.path.join(HERE, "base.json")))


def flat(d):
    """SVG path (M L H V C Q A Z, absolute) -> list of (points, closed)."""
    t = re.findall(r"[MLHVCQAZ]|-?\d*\.?\d+", d)
    out, pts, i, cmd = [], [], 0, "M"
    x = y = 0.0

    def n():
        nonlocal i
        i += 1
        return float(t[i - 1])

    while i < len(t):
        if t[i].isalpha():
            cmd = t[i]
            i += 1
            if cmd == "Z":
                if pts:
                    out.append((pts, True))
                    x, y = pts[0]
                pts = []
                continue
        if cmd == "M":
            if len(pts) > 1:
                out.append((pts, False))
            x, y = n(), n()
            pts, cmd = [(x, y)], "L"
            continue
        if not pts:
            pts = [(x, y)]
        if cmd == "L":
            x, y = n(), n()
            pts.append((x, y))
        elif cmd == "H":
            x = n()
            pts.append((x, y))
        elif cmd == "V":
            y = n()
            pts.append((x, y))
        elif cmd == "C":
            a, b, c, e, x1, y1 = (n() for _ in range(6))
            for k in range(1, 17):
                u = k / 16
                v = 1 - u
                pts.append((
                    v**3 * x + 3 * v * v * u * a + 3 * v * u * u * c + u**3 * x1,
                    v**3 * y + 3 * v * v * u * b + 3 * v * u * u * e + u**3 * y1,
                ))
            x, y = x1, y1
        elif cmd == "Q":
            a, b, x1, y1 = (n() for _ in range(4))
            for k in range(1, 13):
                u = k / 12
                v = 1 - u
                pts.append((v * v * x + 2 * v * u * a + u * u * x1,
                            v * v * y + 2 * v * u * b + u * u * y1))
            x, y = x1, y1
        elif cmd == "A":
            rx, ry, _, large, sweep, x1, y1 = (n() for _ in range(7))
            dx, dy = (x - x1) / 2, (y - y1) / 2
            k = dx * dx / rx / rx + dy * dy / ry / ry
            if k > 1:
                rx, ry = rx * math.sqrt(k), ry * math.sqrt(k)
            q = rx * rx * dy * dy + ry * ry * dx * dx
            s = math.sqrt(max(0, (rx * rx * ry * ry - q) / q)) if q else 0
            if large == sweep:
                s = -s
            cx_, cy_ = s * rx * dy / ry, -s * ry * dx / rx
            cx, cy = cx_ + (x + x1) / 2, cy_ + (y + y1) / 2
            a0 = math.atan2((dy - cy_) / ry, (dx - cx_) / rx)
            a1 = math.atan2((-dy - cy_) / ry, (-dx - cx_) / rx)
            d_ = a1 - a0
            if sweep and d_ < 0:
                d_ += 2 * math.pi
            if not sweep and d_ > 0:
                d_ -= 2 * math.pi
            m = max(4, int(abs(d_) / math.radians(7)))
            for k in range(1, m + 1):
                an = a0 + d_ * k / m
                pts.append((cx + rx * math.cos(an), cy + ry * math.sin(an)))
            x, y = x1, y1
    if len(pts) > 1:
        out.append((pts, False))
    return out


class Icon:
    """Strokes (points, closed, width) and filled shapes."""

    def __init__(self, line="", solid="", heavy=""):
        self.strokes = [(p, c, 1.6) for p, c in flat(line)]
        self.strokes += [(p, c, 2.8) for p, c in flat(heavy)]
        self.fills = [p for p, _ in flat(solid)]

    def copy(self):
        o = Icon()
        o.strokes, o.fills = list(self.strokes), list(self.fills)
        return o

    def map(self, f):
        o = Icon()
        o.strokes = [([f(*p) for p in s], c, w) for s, c, w in self.strokes]
        o.fills = [[f(*p) for p in s] for s in self.fills]
        return o

    def turn(self, deg, cx=12, cy=12):
        a = math.radians(deg)
        s, c = math.sin(a), math.cos(a)
        return self.map(lambda x, y: (cx + (x - cx) * c - (y - cy) * s,
                                      cy + (x - cx) * s + (y - cy) * c))

    def flip(self):
        return self.map(lambda x, y: (24 - x, y))

    def move(self, dx, dy):
        return self.map(lambda x, y: (x + dx, y + dy))

    def scale(self, k, cx=12, cy=12):
        return self.map(lambda x, y: (cx + (x - cx) * k, cy + (y - cy) * k))

    def cut(self, inside):
        """Leaves out the parts where [inside] says so."""
        o = Icon()
        for s, c, w in self.strokes:
            pts = s + s[:1] if c else s
            fine = [pts[0]]
            for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
                n = max(1, int(math.hypot(x1 - x0, y1 - y0) / .15))
                fine += [(x0 + (x1 - x0) * k / n, y0 + (y1 - y0) * k / n)
                         for k in range(1, n + 1)]
            if not any(inside(*p) for p in fine):
                o.strokes.append((s, c, w))
                continue
            runs, run = [], []
            for p in fine:
                if inside(*p):
                    if len(run) > 12:
                        runs.append(run)
                    run = []
                else:
                    run.append(p)
            if len(run) > 12:
                if c and runs and not inside(*fine[0]):
                    runs[0] = run + runs[0]
                else:
                    runs.append(run)
            o.strokes += [(r, False, w) for r in runs]
        o.fills = [f for f in self.fills
                   if not any(inside(*p) for p in f)]
        return o

    def __add__(self, b):
        o = self.copy()
        o.strokes += b.strokes
        o.fills += b.fills
        return o


def base(n):
    return Icon(**BASE[n])


def I(line="", dot=None, solid="", heavy=""):
    for d in dot or []:
        x, y, r = (*d, 1.3)[:3]
        solid += f"M{x - r} {y}A{r} {r} 0 1 1 {x + r} {y}A{r} {r} 0 1 1 {x - r} {y}Z"
    return Icon(line, solid, heavy)


def ring(x, y, r, a=None, b=None):
    """A circle; from [a] to [b] degrees, clockwise from the right."""
    if a is None:
        return f"M{x - r} {y}A{r} {r} 0 1 1 {x + r} {y}A{r} {r} 0 1 1 {x - r} {y}Z"
    p = [(x + r * math.cos(math.radians(t)), y + r * math.sin(math.radians(t)))
         for t in (a, b)]
    return (f"M{p[0][0]:.2f} {p[0][1]:.2f}A{r} {r} 0 {int((b - a) % 360 > 180)} 1 "
            f"{p[1][0]:.2f} {p[1][1]:.2f}")


def box(x, y, w, h, r):
    return (f"M{x + r} {y}L{x + w - r} {y}A{r} {r} 0 0 1 {x + w} {y + r}"
            f"L{x + w} {y + h - r}A{r} {r} 0 0 1 {x + w - r} {y + h}"
            f"L{x + r} {y + h}A{r} {r} 0 0 1 {x} {y + h - r}"
            f"L{x} {y + r}A{r} {r} 0 0 1 {x + r} {y}Z")


def gap(i, x, y, r=1.6):
    return i.cut(lambda a, b: math.hypot(a - x, b - y) < r)


def off(i):
    """Struck through."""
    def near(x, y):
        return abs(x - y) / math.sqrt(2) < 2.0 and 3 < x < 21
    return i.cut(near) + Icon("M4 4L20 20")


def badge(i, sign, x=18.2, y=18.2, r=5.2):
    """A small sign at the bottom right."""
    s = {
        "add": f"M{x} {y - 2.9}L{x} {y + 2.9}M{x - 2.9} {y}L{x + 2.9} {y}",
        "remove": f"M{x - 2.9} {y}L{x + 2.9} {y}",
        "check": f"M{x - 2.9} {y + .2}L{x - .8} {y + 2.2}L{x + 3} {y - 2}",
        "close": f"M{x - 2.2} {y - 2.2}L{x + 2.2} {y + 2.2}M{x + 2.2} {y - 2.2}L{x - 2.2} {y + 2.2}",
        "up": f"M{x} {y + 3}L{x} {y - 2.6}M{x - 2.4} {y - .4}L{x} {y - 2.8}L{x + 2.4} {y - .4}",
        "down": f"M{x} {y - 3}L{x} {y + 2.6}M{x - 2.4} {y + .4}L{x} {y + 2.8}L{x + 2.4} {y + .4}",
        "clock": ring(x, y, 3.4) + f"M{x} {y - 1.6}L{x} {y}L{x + 1.2} {y + .7}",
        "search": ring(x - .6, y - .6, 2.5) + f"M{x + 1.3} {y + 1.3}L{x + 3.2} {y + 3.2}",
        "lock": box(x - 2.9, y - .8, 5.8, 4.2, 1.2) + f"M{x - 1.6} {y - .8}L{x - 1.6} {y - 1.9}A1.6 1.6 0 0 1 {x + 1.6} {y - 1.9}L{x + 1.6} {y - .8}",
        "gear": ring(x, y, 1.9) + "".join(
            f"M{x + 2.9 * math.cos(t):.2f} {y + 2.9 * math.sin(t):.2f}L{x + 3.5 * math.cos(t):.2f} {y + 3.5 * math.sin(t):.2f}"
            for t in [k * math.pi / 3 for k in range(6)]),
    }[sign]
    return i.cut(lambda a, b: math.hypot(a - x, b - y) < r) + Icon(s)


HANDSET = ("M6.2 3.8L8.3 3.8C9 3.8 9.6 4.2 9.8 4.9L10.6 7.7C10.8 8.3 10.6 8.9 10.2 9.3"
           "L8.8 10.7C10 13 11.2 14.2 13.4 15.4L14.8 14C15.2 13.6 15.8 13.4 16.4 13.6L19.1 14.4"
           "C19.8 14.6 20.3 15.2 20.3 15.9L20.3 17.9C20.3 19.3 19.1 20.4 17.7 20.3"
           "C10.3 19.5 4.6 13.7 3.8 6.4C3.6 5 4.8 3.8 6.2 3.8Z")
BUBBLE = ("M20.5 10L20.5 8.5A4 4 0 0 0 16.5 4.5L7.5 4.5A4 4 0 0 0 3.5 8.5L3.5 18.8"
          "C3.5 19.8 4.5 20.3 5.3 19.7L8 17.5L16.5 17.5A4 4 0 0 0 20.5 13.5")
DOC = ("M13.5 3.5L8 3.5A3 3 0 0 0 5 6.5L5 17.5A3 3 0 0 0 8 20.5L16 20.5A3 3 0 0 0 19 17.5"
       "L19 12.5M13.5 3.5L19 9L15 9A1.500 1.500 0 0 1 13.5 7.5Z")
PHONE = "M17.5 8L17.5 5.5A3 3 0 0 0 14.5 2.5L9.5 2.5A3 3 0 0 0 6.5 5.5L6.5 18.5A3 3 0 0 0 9.5 21.5L14.5 21.5A3 3 0 0 0 17.5 18.5L17.5 11"
MAN = "M12.6 8A3.700 3.700 0 1 1 11 4.900M2.800 19.500C2.800 15.900 5.500 13.700 9 13.700C12.500 13.700 15.200 15.900 15.200 19.500"
# without what stands in its middle
SHIELD = "M" + BASE["Shield"]["line"].split("M")[1]
CLOUD = "M9 18.500L7 18.500A4.300 4.300 0 0 1 6.300 9.950A5.900 5.900 0 0 1 17.700 9.900A4.300 4.300 0 0 1 17 18.500L12.500 18.500"
SHOT = "M20.500 9.500L20.500 7.500A4 4 0 0 0 16.500 3.500L7.500 3.500A4 4 0 0 0 3.500 7.500L3.500 16.500A4 4 0 0 0 7.500 20.500L16.500 20.500A4 4 0 0 0 20.500 16.500L20.500 13"
FACE = ring(12, 12, 8.8, -20, 310)
EYES = [(8.9, 10, 1.1), (15.1, 10, 1.1)]
HAND = ("M8 13L8 6.300A1.300 1.300 0 0 1 10.600 6.300L10.600 11M10.600 10.500L10.600 4.300A1.300 1.300 0 0 1 13.200 4.300L13.200 11"
        "M13.200 10.500L13.200 5.700A1.300 1.300 0 0 1 15.800 5.700L15.800 11.500M15.800 11L15.800 8.300A1.300 1.300 0 0 1 18.400 8.300"
        "L18.400 14.500C18.400 18.200 16 20.700 12.700 20.700C10.300 20.700 8.900 19.600 7.700 17.800L5 13.800C4 12.200 6 10.900 7.100 12.200L8 13.300")
BELL = base("Notifications")
PIN = "M12 21C8 17.200 5 13.800 5 10.200A7 7 0 0 1 17.300 5.700M18.900 9C19.700 13.500 16 17.200 12 21"
SUN = "".join(f"M{12 + 7 * math.cos(t):.2f} {12 + 7 * math.sin(t):.2f}L{12 + 9 * math.cos(t):.2f} {12 + 9 * math.sin(t):.2f}"
              for t in [k * math.pi / 4 for k in range(8)])
STAR = "M12 3.500L14.500 8.800L20.300 9.500L16 13.500L17.200 19.300L12 16.400L6.800 19.300L8 13.500L3.700 9.500L9.500 8.800Z"
MAIL = "M20.500 9.500L20.500 8.500A3.500 3.500 0 0 0 17 5L7 5A3.500 3.500 0 0 0 3.500 8.500L3.500 15.500A3.500 3.500 0 0 0 7 19L17 19A3.500 3.500 0 0 0 20.500 15.500L20.500 13M7 9.300L10.700 12.200C11.500 12.800 12.500 12.800 13.300 12.200L17 9.300"
HEAD = "M12 4L12 4"

up = base("ArrowBack").turn(90)
person_plus = lambda s: Icon(MAN) + Icon(s)
qr = lambda x, y: box(x, y, 6, 6, 1.8)

D = {
    "call": I(HANDSET, [(17.2, 6.8)]),
    "call_end": Icon(HANDSET).turn(135, 11.6, 12.4).move(.4, 1.6),
    "videocam": I("M15.500 10L15.500 9.500A3.500 3.500 0 0 0 12 6L6 6A3.500 3.500 0 0 0 2.500 9.500L2.500 14.500A3.500 3.500 0 0 0 6 18L12 18A3.500 3.500 0 0 0 15.500 14.500L15.500 13.500M18.300 10.300L20.300 8.900C20.900 8.500 21.500 8.900 21.500 9.600L21.500 14.400C21.500 15.100 20.900 15.500 20.300 15.100L18.300 13.700", [(6.900, 10.300)]),
    "camera": I("M20.800 12.500L20.800 10.500A3.300 3.300 0 0 0 17.500 7.200L16.500 7.200L15.300 5.300C14.900 4.700 14.400 4.400 13.700 4.400L10.300 4.400C9.600 4.400 9.100 4.700 8.700 5.300L7.500 7.200L6.500 7.200A3.300 3.300 0 0 0 3.200 10.500L3.200 16.200A3.300 3.300 0 0 0 6.500 19.500L17.500 19.500A3.300 3.300 0 0 0 20.800 16.200L20.800 15.600" + ring(12, 13, 3.6, -50, 270), [(12, 13)]),
    "flip_camera": I("M4 10.500A8.300 8.300 0 0 1 18.500 6.800M20 13.500A8.300 8.300 0 0 1 5.500 17.200M18.900 3.300L18.900 7.200L15 7.200M5.100 20.700L5.100 16.800L9 16.800", [(12, 12, 2)]),
    "send": I("M10.300 13.700L4.200 11.200C3.300 10.800 3.300 9.600 4.200 9.300L18.700 4C19.600 3.700 20.300 4.400 20 5.300L14.700 19.800C14.400 20.700 13.200 20.700 12.800 19.800L11.500 16.600", heavy="M10.600 13.400L13.400 10.600"),
    "reply": I("M9.800 5.300L4.700 10.100C4 10.700 4 11.700 4.700 12.300L9.800 17.100M5 11.200L13 11.200C16.300 11.200 18.700 12.900 19.600 15.800", heavy="M20 18.500L20 18.800"),
    "chat": I(BUBBLE, [(12, 11)]),
    "message": I(BUBBLE + "M8 9L14 9", heavy="M8.500 13L11 13"),
    "forum": I("M16.500 9.500L16.500 7.500A3.500 3.500 0 0 0 13 4L6.500 4A3.500 3.500 0 0 0 3 7.500L3 15.300C3 16.200 3.900 16.600 4.600 16.100L6.800 14.300L9 14.300M19.500 9.700A3 3 0 0 1 21 12.400L21 19.500C21 20.400 20.100 20.800 19.400 20.300L17.400 18.700L12.500 18.700A3 3 0 0 1 9.700 16.700", [(9.700, 9.200)]),
    "group": I(MAN + "M15.300 4.600A3.500 3.500 0 0 1 15.800 11.200M17.700 14C19.900 14.800 21.300 16.800 21.300 19.500", [(9, 19.200)]),
    "person_add": person_plus("M18.700 7L18.700 13M15.700 10L21.700 10"),
    "person_remove": person_plus("M15.700 10L21.700 10"),
    "person_search": person_plus(ring(18, 9, 2.5) + "M19.900 10.900L21.700 12.700"),
    "at": I("M16.200 8L16.200 13.200C16.200 14.900 17.200 16 18.500 16C20.100 16 21 14.500 21 12A9 9 0 1 0 17.300 19.300M16.200 12A4.200 4.200 0 1 1 12 7.800C14.300 7.800 16.200 9.700 16.200 12", [(12, 12)]),
    "key": I(ring(8, 15.8, 4.5, -10, 290) + "M11.400 12.600L19.800 4.200M16.200 7.800L19 10.600", [(8, 15.800)]),
    "pin": I("M8.500 3.800L15.500 3.800M10 3.800L9.700 9C7.800 10 6.600 11.700 6.400 14L17.600 14C17.400 11.700 16.200 10 14.300 9L14.100 6.500M12 14L12 17.500", heavy="M12 20L12 20.500"),
    "place": I(PIN, [(12, 10, 2)]),
    "flag": I("M5.500 20.500L5.500 4.500C9 2.700 12 6.300 18.700 4.300L16.700 8.900L18.700 13.500C14.500 14.800 11.700 13.800 9 13.300", heavy="M5.500 20.200L5.500 20.500"),
    "alarm": I(ring(12, 13, 7.5, -20, 300) + "M12 9L12 13L14.500 14.800M5 4.200L2.900 6.200M19 4.200L21.100 6.200", [(12, 13)]),
    "archive": I(box(3.200, 4, 17.600, 4.800, 1.700) + "M4.900 8.800L4.900 16.500A3.500 3.500 0 0 0 8.400 20L15.600 20A3.500 3.500 0 0 0 19.100 16.500L19.100 12.500", heavy="M10.400 12.800L13.600 12.800"),
    "attach": I("M17.500 8.500L10.300 15.700A2.150 2.150 0 0 1 7.250 12.650L14.500 5.400A3.850 3.850 0 0 1 19.950 10.850L12.200 18.600A5.600 5.600 0 0 1 4.300 10.700L8.500 6.500", heavy="M10.900 4.100L11 4"),
    "bluetooth": I("M7 7.500L16.700 16L12 20.300L12 3.700L16.700 8L7 16.500", [(4.300, 12, 1.1), (19.700, 12, 1.1)]),
    "bolt": I("M10.800 21L18.200 11.300C18.600 10.700 18.300 10.100 17.600 10.100L13 10.100L13.700 3.800C13.700 3.200 13 2.900 12.600 3.400L5.700 12.700C5.300 13.300 5.600 13.900 6.300 13.900L11 13.900L10.600 17.500"),
    "brush": I("M13.900 13.300L20 6C20.700 5.100 20.700 4.500 20 3.900C19.300 3.300 18.700 3.400 18 4.100L10.700 10.200C12.300 10.800 13.300 11.800 13.900 13.300M10.900 10.300C7.500 10.300 6.200 12.500 6 15.300C5.900 17 5 18.300 3.500 19C8.700 21.300 13.800 18.700 13.900 13.500", [(9.800, 14.600)]),
    "cake": I("M4 20L20 20M5 20L5 13.500A3 3 0 0 1 8 10.500L16 10.500A3 3 0 0 1 19 13.500L19 16.500M5 15C7.300 17 9.700 17 12 15C14 13.300 16.500 13.300 19 15M12 10.500L12 7.500", [(12, 4.300)]),
    "megaphone": I("M14.500 6.500L8.500 8.500L6.500 8.500A3 3 0 0 0 3.500 11.500A3 3 0 0 0 6.500 14.500L8.500 14.500L17 17.700C17.800 18 18.500 17.500 18.500 16.700L18.500 6.300C18.500 5.500 17.800 5 17 5.300M7 14.500L8.200 18.900C8.500 20 11 19.900 11 18.500L11 15.500", heavy="M21.300 10.700L21.300 12.300"),
    "dice": I(SHOT, [(8.300, 8.300), (12, 12), (15.700, 15.700)]),
    "tower": I("M12 12L8 20.500M12 12L16 20.500M9.500 17.500L14.500 17.500M7.800 15A5.500 5.500 0 0 1 7.800 6.500M16.200 15A5.500 5.500 0 0 0 16.200 6.500M5 17.500A9.500 9.500 0 0 1 5 4M19 17.500A9.500 9.500 0 0 0 19 4", [(12, 10.700, 1.5)]),
    "broom": I("M19.800 4.200L13.700 10.300M10.200 9.300L14.700 13.800C15.200 14.300 15.200 14.900 14.800 15.400L10.500 20.500L3.500 13.500L8.600 9.200C9.100 8.800 9.700 8.800 10.200 9.300M7 17L9 15", [(19, 18)]),
    "cloud": I(CLOUD),
    "contrast": I(ring(12, 12, 8.8, -60, 270), solid="M12 7L12 17A5 5 0 0 0 12 7Z"),
    "crop": I("M7 2.800L7 14A3 3 0 0 0 10 17L21.200 17M2.800 7L14 7A3 3 0 0 1 17 10L17 12.500", heavy="M17 20.500L17 20.700"),
    "dashboard": I(box(3.500, 3.500, 7, 9, 2.200) + box(13.500, 11.500, 7, 9, 2.200) + box(13.500, 3.500, 7, 5, 2), heavy="M5.500 18.500L8.500 18.500"),
    "doc": I(DOC + "M8.500 13L14 13", heavy="M9 16.700L11 16.700"),
    "devices": I("M20.500 7.500L20.500 7A3 3 0 0 0 17.500 4L6 4A3 3 0 0 0 3 7L3 13.500A3 3 0 0 0 6 16.500L11 16.500M7 20L11 20M20 10.500L15.800 10.500A1.800 1.800 0 0 0 14 12.300L14 18.700A1.800 1.800 0 0 0 15.800 20.500L19.200 20.500A1.800 1.800 0 0 0 21 18.700L21 14", [(17.500, 17.300, 1.1)]),
    "phone": I(PHONE, heavy="M11 18.300L13 18.300"),
    "tablet": I("M20 8L20 6A3 3 0 0 0 17 3L7 3A3 3 0 0 0 4 6L4 18A3 3 0 0 0 7 21L17 21A3 3 0 0 0 20 18L20 11", heavy="M10.800 17.500L13.200 17.500"),
    "laptop": I("M19 9L19 7.500A2.500 2.500 0 0 0 16.500 5L7.500 5A2.500 2.500 0 0 0 5 7.500L5 15.500L19 15.500L19 12M2.800 19L15.500 19", heavy="M19.500 19L20.500 19"),
    "monitor": I("M21 9L21 7.500A3 3 0 0 0 18 4.500L6 4.500A3 3 0 0 0 3 7.500L3 13.500A3 3 0 0 0 6 16.500L18 16.500A3 3 0 0 0 21 13.500L21 12M8.500 20.500L15.500 20.500", heavy="M12 16.800L12 18.500"),
    "dialpad": I("", [(x, y, 1.5) for x in (6, 12, 18) for y in (5, 10.500, 16)] + [(12, 21, 1.3)]),
    "diamond": I("M7.500 4L16.500 4L20.800 9.500L12 20.500L3.200 9.500L7.500 4M3.500 9.500L15 9.500", [(18, 9.500, 1.1)]),
    "directions": I("M12.900 3.700L20.300 11.100C20.800 11.600 20.800 12.400 20.300 12.900L12.900 20.300C12.400 20.800 11.600 20.800 11.100 20.300L3.700 12.900C3.200 12.400 3.200 11.600 3.700 11.100L9.500 5.300M9 14.500L9 12.500A1.500 1.500 0 0 1 10.500 11L15 11M13.200 8.700L15.500 11L13.200 13.300", heavy="M11.700 3.600L11.800 3.500"),
    "server": I(box(3.500, 4, 17, 7, 2.500) + "M12 20L6 20A2.500 2.500 0 0 1 3.500 17.500L3.500 15.500A2.500 2.500 0 0 1 6 13L18 13A2.500 2.500 0 0 1 20.500 15.500L20.500 17.500A2.500 2.500 0 0 1 18 20L15.500 20", [(7.500, 7.500), (7.500, 16.500)]),
    "done_all": I("M2.500 12.800L6.800 17L13.300 10M12 16.300L12.800 17L19 10.300", heavy="M21 8.200L21.300 7.900"),
    "smile": I(FACE + "M8.300 14.300C9.900 17 14.100 17 15.700 14.300", EYES),
    "sad": I(FACE + "M8.500 16.300C10 14 14 14 15.500 16.300", EYES),
    "explore": I(ring(12, 12, 8.8, -60, 285) + "M15.800 8.200L13.700 13.700L8.200 15.800L10.300 10.300Z", [(12, 12, 1)]),
    "face": I("M3.500 8L3.500 6.500A3 3 0 0 1 6.500 3.500L8 3.500M16 3.500L17.500 3.500A3 3 0 0 1 20.500 6.500L20.500 8M20.500 16L20.500 17.500A3 3 0 0 1 17.500 20.500L16 20.500M8 20.500L6.500 20.500A3 3 0 0 1 3.500 17.500L3.500 16M8.800 15C10.300 16.800 13.700 16.800 15.200 15", [(8.900, 10, 1.1), (15.100, 10, 1.1)]),
    "fingerprint": I("M5.500 7.500A8.500 8.500 0 0 1 18.500 7.500M4.300 14.500C4.800 11 6.500 7.700 12 7.700C16.500 7.700 19 10.700 18.800 15M7.500 18.500C8.200 16.500 7.800 14.500 8.300 13C9.300 10.300 15 10.300 15.300 14.300C15.400 16 15.200 17.500 14.700 19.200M11.900 14.500C12 17 11.600 18.800 10.700 20.500", heavy="M18.300 18.300L18.250 18.500"),
    "folder_zip": base("Folder") + I("", heavy="M15 10.500L15 10.700M15 14.500L15 14.700"),
    "fill": I("M10 4L18 12C18.500 12.500 18.500 13.200 18 13.700L12.200 19.500C11.700 20 11 20 10.500 19.500L4.700 13.700C4.200 13.200 4.200 12.500 4.700 12L12 4.700M4.500 13L18 13M7.500 3L10 5.500", [(20.500, 18.500, 1.500)]),
    "quote": I("M10 7C7 8 5 10.300 5 14M19 7C16 8 14 10.300 14 14", [(7, 15.300, 2.200), (16, 15.300, 2.200)]),
    "hand": I(HAND),
    "gavel": I("M9.500 5.500L15.500 11.500M7.700 7.300L10.700 4.300M13.700 13.300L16.700 10.300M8.200 7L14 12.800M11 10L4.200 16.800A1.500 1.500 0 0 0 6.300 18.900L13 12.200", heavy="M13.500 20L19 20"),
    "gif": I(SHOT + "M9.500 9.700C7.700 8.700 6.300 10 6.300 12C6.300 14 7.700 15.300 9.500 14.300L9.500 12.300M12.300 9.500L12.300 14.500M15 14.500L15 9.500L17.700 9.500M15 12L17 12"),
    "hd": I("M21.500 9.500L21.500 9A4 4 0 0 0 17.500 5L6.500 5A4 4 0 0 0 2.500 9L2.500 15A4 4 0 0 0 6.500 19L17.500 19A4 4 0 0 0 21.500 15L21.500 13M6.800 9.500L6.800 14.500M10.800 9.500L10.800 14.500M6.800 12L10.800 12M13.700 9.500L13.700 14.500L15 14.500A2.500 2.500 0 0 0 15 9.500Z"),
    "keyboard": I("M21.500 10L21.500 9A3 3 0 0 0 18.500 6L5.500 6A3 3 0 0 0 2.500 9L2.500 15A3 3 0 0 0 5.500 18L18.500 18A3 3 0 0 0 21.500 15L21.500 13", [(6.500, 10, 1), (10.200, 10, 1), (13.800, 10, 1), (17.500, 10, 1)], heavy="M9.500 14.200L14.500 14.200"),
    "enter": I("M19.500 6L19.500 10A3 3 0 0 1 16.500 13L5 13M9 8.500L4.700 12.200C4.100 12.700 4.100 13.300 4.700 13.800L9 17.500", heavy="M19.500 5.800L19.500 6"),
    "layers": I("M11 4L4.300 7.700C3.500 8.100 3.500 8.900 4.300 9.300L11 13C11.600 13.300 12.400 13.300 13 13L19.700 9.300C20.500 8.900 20.500 8.100 19.700 7.700L13 4C12.400 3.700 11.600 3.700 11 4M4 13L11 16.800C11.600 17.100 12.400 17.100 13 16.800L20 13M4 17L10.500 20.500", heavy="M14.800 20L18 18.300"),
    "sun": I(SUN + ring(12, 12, 3.900, -30, 290), [(12, 12)]),
    "fire": I("M12.500 3C13 6.500 18.500 8.700 18.500 14.200C18.500 18 15.700 20.700 12 20.700C8.300 20.700 5.500 18 5.500 14.300C5.500 11.700 6.700 10 8.300 8.500C8.500 10.200 9.200 11 10.300 11.300C10 8 10.500 5 12.500 3", [(12, 16.300, 1.800)]),
    "login": I("M12.500 3.800L16.500 3.800A3.500 3.500 0 0 1 20 7.300L20 16.700A3.500 3.500 0 0 1 16.500 20.200L12.500 20.200M3.800 12L13.500 12M10 7.800L13.700 11.200C14.200 11.700 14.200 12.300 13.700 12.800L10 16.200"),
    "logout": I("M11.500 3.800L7.500 3.800A3.500 3.500 0 0 0 4 7.300L4 16.700A3.500 3.500 0 0 0 7.500 20.200L11.500 20.200M9.500 12L19.500 12M16.300 7.800L20 11.200C20.500 11.700 20.500 12.300 20 12.800L16.300 16.200"),
    "one": I(SHOT + "M10.300 9.300L12.500 8L12.500 16", heavy="M12.500 15.900L12.500 16"),
    "luggage": I(box(5, 7.500, 14, 12, 3) + "M9 7.500L9 5.500A2 2 0 0 1 11 3.500L13 3.500A2 2 0 0 1 15 5.500L15 7.500M9.500 11.500L9.500 15.500M14.500 11.500L14.500 15.500", [(8, 21, 1), (16, 21, 1)]),
    "mail": I(MAIL),
    "map": I("M9 4.500L4.900 6.200C4.200 6.500 3.800 7 3.800 7.700L3.800 17.800C3.800 18.900 4.700 19.400 5.700 19L9 17.500L15 19.500L19.100 17.800C19.800 17.500 20.200 17 20.200 16.300L20.200 6.200C20.200 5.100 19.300 4.600 18.300 5L15 6.500L9 4.500L9 13.500M15 10L15 19.500", heavy="M9 17L9 17.200M15 6.800L15 7"),
    "navigation": I("M12.900 4.100L19.300 18.500C19.700 19.500 18.900 20.300 18 19.900L12.900 17.600C12.300 17.300 11.700 17.300 11.100 17.600L6 19.900C5.100 20.300 4.300 19.500 4.700 18.500L10 6.600", heavy="M11.400 3.900L11.500 3.800"),
    "target": I(ring(12, 12, 6.500, -70, 280) + "M12 2.800L12 5.500M12 18.500L12 21.200M2.800 12L5.500 12M18.500 12L21.200 12", [(12, 12, 2.200)]),
    "password": I("M20.800 10L20.800 9.500A3 3 0 0 0 17.800 6.500L6.200 6.500A3 3 0 0 0 3.200 9.500L3.200 14.500A3 3 0 0 0 6.200 17.500L17.800 17.500A3 3 0 0 0 20.800 14.500L20.800 13", [(7.700, 12), (12, 12), (16.300, 12)]),
    "paw": I("M12 11.500C14.500 11.500 17.300 15 17.300 17.300C17.300 19 16 20 14.500 19.700C12.800 19.300 11.200 19.300 9.500 19.700C8 20 6.700 19 6.700 17.300C6.700 15 9.500 11.500 12 11.500", [(5, 11.300, 1.600), (9, 6.800, 1.700), (15, 6.800, 1.700), (19, 11.300, 1.600)]),
    "pie": I("M10.500 4A8.500 8.500 0 1 0 20 13.500L12 13.500A1.500 1.500 0 0 1 10.500 12L10.500 4M14.300 3.500A8.500 8.500 0 0 1 20.500 9.700L16 9.700A1.700 1.700 0 0 1 14.300 8Z"),
    "poll": I(SHOT, heavy="M8 15.500L8 11.500M12 15.500L12 8.500M16 15.500L16 13"),
    "qr": I(qr(4, 4) + qr(14, 4) + qr(4, 14) + "M14.500 14.500L14.500 17M19.700 14.500L19.700 16", [(7, 7, 1), (17, 7, 1), (7, 17, 1), (14.700, 19.800, 1), (19.500, 19.500, 1.1)]),
    "scan": I("M3.500 8L3.500 6.500A3 3 0 0 1 6.500 3.500L8 3.500M16 3.500L17.500 3.500A3 3 0 0 1 20.500 6.500L20.500 8M20.500 16L20.500 17.500A3 3 0 0 1 17.500 20.500L16 20.500M8 20.500L6.500 20.500A3 3 0 0 1 3.500 17.500L3.500 16" + box(8, 8, 8, 8, 2.300), [(12, 12)]),
    "circle": I(ring(12, 12, 8.500)),
    "radio_on": I(ring(12, 12, 8.500), [(12, 12, 4)]),
    "box_empty": I(box(4, 4, 16, 16, 4.500)),
    "box_on": I(box(4, 4, 16, 16, 4.500) + "M8.300 12.300L11 15L15.800 9.500"),
    "rocket": I("M9 14.500C9 9.500 12.500 4.500 19.500 4.500C19.500 11.500 14.500 15 9.500 15M9 10.500L6.500 10.500L4 14L8.500 14.300M13.500 15L13.500 17.500L10 20L9.700 15.500M6 17C4.800 17.500 4.300 19 4.300 19.700C5 19.700 6.500 19.200 7 18", [(14.800, 9.200, 1.500)]),
    "rotate_left": I("M5 9.500A8 8 0 1 1 4.200 14M4 4.500L4.500 9.700L9.500 9.200", [(12, 12.500)]),
    "route": I("M8 5.500L15.500 5.500A3.300 3.300 0 0 1 15.500 12L8.500 12A3.300 3.300 0 0 0 8.500 18.500L16 18.500" + ring(5.700, 5.500, 2.200), [(18.300, 18.500, 2.200)]),
    "rule": I("M3.500 8L10.500 8M3.500 16L10.500 16M14 8L16 10L20.300 5.500M14.700 14L19 18.300M19 14L14.700 18.300"),
    "screen_share": I("M21 9L21 7.500A3 3 0 0 0 18 4.500L6 4.500A3 3 0 0 0 3 7.500L3 13.500A3 3 0 0 0 6 16.500L18 16.500A3 3 0 0 0 21 13.500L21 12M8 20L16 20M12 13.500L12 8M9.500 10L12 7.600L14.500 10"),
    "select_all": I("M4 7.500L4 7A3 3 0 0 1 7 4L7.500 4M10.500 4L13.500 4M16.500 4L17 4A3 3 0 0 1 20 7L20 7.500M20 10.500L20 13.500M20 16.500L20 17A3 3 0 0 1 17 20L16.500 20M13.500 20L10.500 20M7.500 20L7 20A3 3 0 0 1 4 17L4 16.500M4 13.500L4 10.500", solid=box(8.800, 8.800, 6.400, 6.400, 1.500)),
    "game": I("M8 7L16 7C19 7 20.500 9.500 21 13.500C21.500 17.500 18.500 19 16.500 16.500L15.500 15.200L8.500 15.200L7.500 16.500C5.500 19 2.500 17.500 3 13.500C3.500 9.500 5 7 8 7M8.300 9.300L8.300 12.700M6.600 11L10 11", [(15.700, 11)]),
    "note": I("M20 10L20 7.500A3.500 3.500 0 0 0 16.500 4L7.500 4A3.500 3.500 0 0 0 4 7.500L4 16.500A3.500 3.500 0 0 0 7.500 20L13.500 20L20 13.500L16.500 13.500A3 3 0 0 0 13.500 16.500L13.500 20M8 8.500L14 8.500", heavy="M8.500 12.300L10 12.300"),
    "stop": I("", solid=box(6.500, 6.500, 11, 11, 3)),
    "sub_right": I("M5.500 4.500L5.500 11A4 4 0 0 0 9.500 15L18.500 15M15 10.800L19 14.200C19.500 14.700 19.500 15.300 19 15.800L15 19.200", heavy="M5.500 4.400L5.500 4.500"),
    "terminal": I("M21 10L21 8A3.500 3.500 0 0 0 17.500 4.500L6.500 4.500A3.500 3.500 0 0 0 3 8L3 16A3.500 3.500 0 0 0 6.500 19.500L17.500 19.500A3.500 3.500 0 0 0 21 16L21 13M7.500 9L10.500 12L7.500 15", heavy="M13.500 15L15.800 15"),
    "touch": I("M9 13.500L9 7.500A1.500 1.500 0 0 1 12 7.500L12 12L16 12.800C17.500 13.100 18.300 14 18.200 15.500L17.800 18.200C17.600 19.700 16.700 20.500 15.200 20.500L12.500 20.500C11.300 20.500 10.500 20.100 9.800 19.200L6 14.700C5.300 13.800 6.400 12.700 7.300 13.300L9 14.500M6 9.500A5 5 0 1 1 15 9.500"),
    "translate": I("M3.500 6L13 6M8.200 3.800L8.200 6M11 6C10.300 10.300 7.500 13.500 4 15.300M5.700 9.200C7 12.200 9 14 11.500 15.200M12 20.500L16.500 10L21 20.500M13.500 17L19.500 17"),
    "umbrella": I("M3.500 12.500A8.500 8.500 0 0 1 20.500 12.500C18.500 11 16.200 11 14.700 12.500C13 11 11 11 9.300 12.500C7.800 11 5.500 11 3.500 12.500M12 12.500L12 18.500A2 2 0 0 0 16 18.500", [(12, 3.500, .9)]),
    "vibration": I(box(8, 4.500, 8, 15, 2.300) + "M4.800 8.500L4.800 15.500M19.200 8.500L19.200 15.500", heavy="M11.500 16.500L12.500 16.500", dot=[(2.300, 12, .9), (21.700, 12, .9)]),
    "cube": I("M11 3.700L5 7C4.300 7.400 4 7.900 4 8.700L4 15.300C4 16.100 4.300 16.600 5 17L11 20.300C11.600 20.600 12.400 20.600 13 20.300L19 17C19.700 16.600 20 16.100 20 15.300L20 8.700C20 7.900 19.700 7.400 19 7L13 3.700C12.400 3.400 11.600 3.400 11 3.700M4.500 7.800L12 12L19.500 7.800M12 12L12 17", heavy="M12 20L12 20.200"),
    "wifi": I("M2.800 9.300C8 4.600 16 4.600 21.200 9.300M6.200 13.200C9.500 10.300 14.500 10.300 17.800 13.200", [(12, 17.800, 1.900)]),
    "spaces": I(ring(7, 16, 3.300) + ring(17, 16, 3.300) + ring(12, 7.300, 3.300), [(12, 13.600, 1)]),
    "wallet": I("M19 8.500L19 7.500A2.500 2.500 0 0 0 16.500 5L6.500 5A3 3 0 0 0 3.500 8L3.500 16A3 3 0 0 0 6.500 19L17.500 19A3 3 0 0 0 20.500 16L20.500 11.500A3 3 0 0 0 17.500 8.500L6.500 8.500", [(16.500, 13.800)]),
    "id": I("M20.500 9.500L20.500 7.500A4 4 0 0 0 16.500 3.500L7.500 3.500A4 4 0 0 0 3.500 7.500L3.500 16.500A4 4 0 0 0 7.500 20.500L16.500 20.500A4 4 0 0 0 20.500 16.500L20.500 13M7.500 17C7.800 14.800 9.500 13.600 12 13.600C14.500 13.600 16.200 14.800 16.500 17", [(12, 9.200, 2.300)]),
    "badge": I("M9.500 6L6.500 6A3 3 0 0 0 3.500 9L3.500 17A3 3 0 0 0 6.500 20L17.500 20A3 3 0 0 0 20.500 17L20.500 9A3 3 0 0 0 17.500 6L14.500 6M6.800 16.300C7.200 14.600 10.800 14.600 11.200 16.300M14.500 12L17 12M14.500 15.500L16 15.500", [(9, 11.800, 1.500)], heavy="M12 4.500L12 7"),
    "backspace": I("M20.500 9.500L20.500 8.500A2.500 2.500 0 0 0 18 6L9.500 6C8.700 6 8.100 6.300 7.600 6.900L3.600 11.200C3.100 11.700 3.100 12.300 3.600 12.800L7.600 17.100C8.100 17.700 8.700 18 9.500 18L18 18A2.500 2.500 0 0 0 20.500 15.500L20.500 12.500M11 9.700L15.500 14.300M15.500 9.700L11 14.300"),
    "battery": I("M12 6L16 6A3 3 0 0 1 19 9L19 15A3 3 0 0 1 16 18L5.500 18A3 3 0 0 1 2.500 15L2.500 9A3 3 0 0 1 5.500 6L8.500 6", heavy="M21.800 11L21.800 13"),
    "bubbles": I(ring(9, 9.500, 5.500, -20, 300) + ring(17, 16.500, 3.300), [(8, 19, 1.500), (18.500, 6.500, 1.500)]),
    "hanger": I("M9.500 6.500A2.500 2.500 0 1 1 13.500 8.500C12.500 9.200 12 9.700 12 10.700L20 16C21.300 17 20.700 18.800 19 18.800L5 18.800C3.300 18.800 2.700 17 4 16L10 12"),
    "paste": I("M8.500 5L7.500 5A2.500 2.500 0 0 0 5 7.500L5 18A2.500 2.500 0 0 0 7.500 20.500L16.500 20.500A2.500 2.500 0 0 0 19 18L19 12M15.500 5L16.500 5A2.500 2.500 0 0 1 19 7.500L19 8.500M8.500 12L14 12M8.500 16L11.500 16" + box(8.500, 3, 7, 4, 1.500)),
    "drag": I("", [(x, y, 1.400) for x in (9, 15) for y in (6, 12, 18)]),
    "hands": I("M7.800 9.300L3.500 13.500L10.700 20C11.500 20.700 12.500 20.700 13.300 20L20.500 13.500L16.200 9.300M8.300 9.200L11.300 6.500C12 5.900 12.900 5.900 13.600 6.500L18.500 11.200M12.500 9.500L10.200 11.600C9.200 12.500 7.700 11 8.700 10", [(4.500, 6, 1.600), (19.500, 6, 1.600)]),
    "tools": I("M14.500 6A4 4 0 0 0 9.300 11.200L3.900 16.600A2.200 2.200 0 0 0 7 19.700L12.400 14.300A4 4 0 0 0 17.600 9.100L15.300 11.200L12.500 10.700L12.200 8.200Z", [(18.700, 18.500, 1.500)]),
    "eq": base("GraphicEq"),
    "font": I("M4 19L10.500 5L17 19M6.500 14L14.500 14", heavy="M20 18.800L20 19"),
    "picture_broken": I("M20.500 9.500L20.500 7.500A4 4 0 0 0 16.500 3.500L7.500 3.500A4 4 0 0 0 3.500 7.500L3.500 11L7 14L11 10L15 14L20.500 10.500M3.500 14.500L3.500 16.500A4 4 0 0 0 7.500 20.500L16.500 20.500A4 4 0 0 0 20.500 16.500L20.500 14", [(15.500, 8)]),
    "star_on": I("", solid=STAR),
    "arrow_out": I("M7 17L16.500 7.500M8.500 6.500L16 6.500C17 6.500 17.500 7 17.500 8L17.500 15.500"),
    "tri_right": I("", solid="M10 7.500L14.500 12L10 16.500Z"),
    "chev_left": base("ChevronRight").flip(),
    "zoom": base("Search"),
    "exclaim": I("M12 4L12 14", heavy="M12 19L12 19.200"),
    "speaker_phone": I("M16.500 11L16.500 11.500A3 3 0 0 0 13.500 9L10.500 9A3 3 0 0 0 7.500 12L7.500 18.500A3 3 0 0 0 10.500 21.500L13.500 21.500A3 3 0 0 0 16.500 18.500L16.500 14.500M8.500 6A5 5 0 0 1 15.500 6M5.800 3.500A8.800 8.800 0 0 1 18.200 3.500", heavy="M11.500 18.300L12.500 18.300"),
}
D["wave"] = Icon(HAND).turn(-14).scale(.9) + Icon("M19.500 3.500A5 5 0 0 1 22 7M2.300 17.500A5 5 0 0 0 4.800 20.800")
D["dots_h"] = base("MoreVert").turn(90)
D["heart_on"] = base("Favorite")

b, d = base, D
A = lambda n: d[n] if n in d else b(n)

# what each name in the code stands for
NAMES = {
    "account_balance_wallet": A("wallet"), "account_box": A("id"), "add": A("Add"),
    "add_a_photo": badge(A("camera"), "add"), "add_circle": gap(A("circle"), 20.5, 12, 0) + Icon("M12 8L12 16M8 12L16 12"),
    "add_link": badge(A("Link"), "add"), "add_moderator": badge(A("Shield"), "add"),
    "add_photo_alternate": badge(A("Image"), "add"), "add_reaction": badge(A("smile"), "add"),
    "add_to_drive": badge(A("cloud"), "add"), "admin_panel_settings": badge(A("Shield"), "gear"),
    "alarm": A("alarm"), "alarm_off": off(A("alarm")), "alarm_on": badge(A("alarm"), "check"),
    "album": A("Album"), "alternate_email": A("at"), "animation": A("Animation"), "archive": A("archive"),
    "arrow_back": A("ArrowBack"), "arrow_downward": A("ArrowBack").turn(-90), "arrow_drop_down": A("tri_right").turn(90),
    "arrow_drop_up": A("tri_right").turn(-90), "arrow_forward": A("ArrowBack").flip(), "arrow_outward": A("arrow_out"),
    "arrow_right": A("tri_right"), "arrow_upward": up, "attach_file": A("attach"),
    "audio_file": Icon(DOC) + I("M12.500 16.500L12.500 11.500L14.500 12.500", [(11, 16.500, 1.5)]), "auto_awesome": A("AutoAwesome"),
    "autorenew": A("Refresh"), "backspace": A("backspace"), "backup": badge(A("cloud"), "up", 12, 17, 4.300),
    "badge": A("badge"), "battery_alert": A("battery") + Icon("M10.700 9L10.700 12.300") + I("", [(10.700, 15, 1)]),
    "battery_charging_full": A("battery") + Icon("M11.500 8.700L8.700 12.300L12.700 12.300L10 15.500"), "bedtime": A("MoonStars"),
    "block": A("Block"), "bluetooth": A("bluetooth"), "bolt": A("bolt"), "bookmark": A("Bookmark"),
    "bookmark_add": badge(A("Bookmark"), "add"), "bookmark_border": A("Bookmark"), "bookmark_remove": badge(A("Bookmark"), "remove"),
    "broken_image": A("picture_broken"), "brush": A("brush"), "bubble_chart": A("bubbles"), "cake": A("cake"),
    "call": A("call"), "call_end": A("call_end"), "camera": A("camera"), "camera_alt": A("camera"), "campaign": A("megaphone"),
    "casino": A("dice"), "cell_tower": A("tower"), "chat_bubble": A("chat"), "chat_bubble_outline": A("chat"), "check": A("Check"),
    "check_box": A("box_on"), "check_box_outline_blank": A("box_empty"), "check_circle": A("CheckCircle"), "checkroom": A("hanger"),
    "chevron_right": A("ChevronRight"), "circle": I("", [(12, 12, 8)]), "circle_outline": A("circle"), "cleaning_services": A("broom"),
    "clear": A("Close"), "close": A("Close"), "cloud": A("cloud"), "cloud_off": off(A("cloud")),
    "cloud_upload": badge(A("cloud"), "up", 12, 17, 4.300), "code": A("Code"), "compress": A("OpenInFull"),
    "contact_phone": badge(A("Person"), "add"), "content_copy": A("ContentCopy"), "content_paste": A("paste"),
    "contrast": A("contrast"), "copy": A("ContentCopy"), "crop": A("crop"), "crop_rotate": A("ScreenRotation"),
    "crop_square": A("box_empty"), "dark_mode": A("MoonStars"), "dashboard": A("dashboard"), "data_saver_on": badge(A("AccessTime"), "down"),
    "delete": A("Delete"), "delete_forever": A("Delete"), "delete_outline": A("Delete"), "delete_sweep": A("Delete"),
    "description": A("doc"), "desktop_mac": A("monitor"), "device_unknown": Icon(PHONE) + I("M10.300 8.700A1.800 1.800 0 1 1 12 11L12 12.500", [(12, 15.500, 1)]),
    "devices": A("devices"), "dialpad": A("dialpad"), "diamond": A("diamond"), "directions": A("directions"),
    "diversity_3": A("hands"), "dns": A("server"), "do_not_disturb_off": off(A("circle")), "done": A("Check"),
    "done_all": A("done_all"), "download": A("Download"), "drag_indicator": A("drag"), "edit": A("Edit"),
    "edit_calendar": A("Calendar"), "edit_note": A("doc"), "emoji_emotions": A("smile"), "enhanced_encryption": A("Lock"),
    "error": A("ErrorOutline"), "error_outline": A("ErrorOutline"), "expand_less": A("ExpandLess"), "expand_more": A("ExpandMore"),
    "explore": A("explore"), "face_unlock": A("face"), "favorite": A("Favorite"), "favorite_border": A("FavoriteBorder"),
    "file_download": A("Download"), "file_present": A("InsertDriveFile"), "fingerprint": A("fingerprint"), "fit_screen": A("AspectRatio"),
    "flag": A("flag"), "flash_off": off(A("bolt")), "flash_on": A("bolt"), "flip": A("Compare"), "flip_camera_android": A("flip_camera"),
    "folder_open": A("FolderOpen"), "folder_zip": A("folder_zip"), "font_download": A("font"), "format_color_fill": A("fill"),
    "format_quote": A("quote"), "forum": A("forum"), "front_hand": A("hand"), "fullscreen": A("OpenInFull"), "gavel": A("gavel"),
    "gif_box": A("gif"), "gpp_maybe": Icon(SHIELD) + I("M12 8L12 12.500", [(12, 15.700, 1.2)]), "gps_fixed": A("target"), "graphic_eq": A("GraphicEq"),
    "group": A("group"), "group_add": badge(A("group"), "add"), "group_work": A("spaces"), "groups": A("group"),
    "handyman": A("tools"), "hd": A("hd"), "headphones": A("Headset"), "help": A("HelpOutline"), "help_outline": A("HelpOutline"),
    "history": A("History"), "home": A("Home"), "how_to_reg": badge(A("Person"), "check"), "image": A("Image"), "info": A("Info"),
    "info_outline": A("Info"), "insert_drive_file": A("InsertDriveFile"), "inventory_2": A("archive"), "key": A("key"), "keyboard": A("keyboard"),
    "keyboard_arrow_down": A("ExpandMore"), "keyboard_arrow_left": A("chev_left"), "keyboard_arrow_right": A("ChevronRight"),
    "keyboard_arrow_up": A("ExpandLess"), "keyboard_return": A("enter"), "label": A("Tag"), "language": A("Language"), "laptop": A("laptop"),
    "layers": A("layers"), "layers_clear": off(A("layers")), "library_music": A("LibraryMusic"), "light_mode": A("sun"), "link": A("Link"),
    "list": A("ViewList"), "local_fire_department": A("fire"), "location_off": off(A("place")), "location_on": A("place"), "lock": A("Lock"),
    "lock_open": A("LockOpen"), "lock_outline": A("Lock"), "lock_reset": badge(A("Lock"), "clock"), "login": A("login"), "logout": A("logout"),
    "looks_one": A("one"), "low_priority": A("ToEnd"), "luggage": A("luggage"), "mail_outline": A("mail"), "manage_accounts": badge(A("Person"), "gear"),
    "manage_search": A("Search"), "map": A("map"), "mark_as_unread": A("mail"), "mark_chat_read": badge(A("chat"), "check"),
    "mark_chat_unread": gap(A("chat"), 19, 5.500, 4) + I("", [(19, 5.500, 2.2)]), "mark_email_unread": gap(A("mail"), 19, 5.500, 4) + I("", [(19, 5.500, 2.2)]),
    "memory": A("Memory"), "menu_book": A("MenuBook"), "message": A("message"), "mic": A("Mic"), "mic_none": A("Mic"), "mic_off": off(A("Mic")),
    "mobile_friendly": badge(A("phone"), "check"), "mood": A("smile"), "more_horiz": A("dots_h"), "more_vert": A("MoreVert"),
    "move_to_inbox": A("Download"), "movie": A("Movie"), "multitrack_audio": A("Equalizer"), "music_note": A("Audiotrack"), "my_location": A("target"),
    "navigation": A("navigation"), "notifications": BELL, "notifications_none": BELL, "notifications_off": off(BELL), "notifications_on": BELL,
    "notifications_paused": badge(BELL, "clock"), "open_in_new": A("OpenInNew"), "palette": A("Palette"), "password": A("password"), "pause": A("Pause"),
    "pause_circle_filled": A("circle") + I("", heavy="M9.700 9.500L9.700 14.500M14.300 9.500L14.300 14.500"), "people": A("group"), "person": A("Person"),
    "person_add": A("person_add"), "person_add_alt": A("person_add"), "person_add_alt_1": A("person_add"), "person_outline": A("Person"),
    "person_remove": A("person_remove"), "person_search": A("person_search"), "pets": A("paw"), "phone_android": A("phone"), "phone_iphone": A("phone"),
    "phonelink_erase": badge(A("phone"), "close"), "phonelink_lock": badge(A("phone"), "lock"), "photo": A("Image"), "photo_camera": A("camera"),
    "photo_library": A("Image"), "picture_in_picture_alt": A("PictureInPicture"), "pie_chart_outline": A("pie"), "place": A("place"),
    "play_arrow": A("PlayArrow"), "play_circle_fill": A("SmartDisplay"), "play_circle_outline": A("SmartDisplay"), "poll": A("poll"),
    "portable_wifi_off": off(A("tower")), "priority_high": A("exclaim"), "privacy_tip": Icon(SHIELD) + I("M12 11.500L12 15.500", [(12, 8.200, 1.2)]),
    "public": A("Globe"), "push_pin": A("pin"), "push_pin_off": off(A("pin")), "qr_code": A("qr"), "qr_code_2": A("qr"), "qr_code_scanner": A("scan"), "radio_button_checked": A("radio_on"),
    "radio_button_off": A("circle"), "radio_button_unchecked": A("circle"), "refresh": A("Refresh"),
    "remove_circle": A("circle") + Icon("M8 12L16 12"), "remove_circle_outline": A("circle") + Icon("M8 12L16 12"), "remove_moderator": off(A("Shield")),
    "repeat": A("Repeat"), "replay": A("RestartAlt"), "reply": A("reply"), "restart_alt": A("RestartAlt"), "rocket_launch": A("rocket"),
    "rotate_90_degrees_ccw": A("rotate_left"), "rotate_left": A("rotate_left"), "rotate_right": A("rotate_left").flip(), "route": A("route"), "rule": A("rule"),
    "save_alt": A("Download"), "schedule": A("AccessTime"), "schedule_send": badge(A("send"), "clock"), "screen_share": A("screen_share"),
    "sd_storage": A("Storage"), "search": A("Search"), "select_all": A("select_all"), "sell": A("Tag"), "send": A("send"), "sensors": A("Sensors"),
    "sentiment_dissatisfied": A("sad"), "sentiment_satisfied_alt": A("smile"), "settings": A("Settings"), "settings_applications": A("Settings"),
    "share": A("Share"), "share_location": A("place"), "shield": A("Shield"), "shield_moon": A("Shield"), "shortcut": A("reply").flip(),
    "smartphone": A("phone"), "source": A("Code"), "speaker_phone": A("speaker_phone"), "speed": A("Speed"), "sports_esports": A("game"),
    "star": A("star_on"), "star_border": A("Star"), "star_outline": A("Star"), "sticky_note_2": A("note"), "stop": A("stop"),
    "stop_screen_share": off(A("screen_share")), "subdirectory_arrow_right": A("sub_right"), "swipe": A("Swipe"), "sync": A("Refresh"),
    "system_update": badge(A("phone"), "down"), "system_update_alt": A("Download"), "tablet_android": A("tablet"), "terminal": A("terminal"),
    "timer": A("Timer"), "touch_app": A("touch"), "translate": A("translate"), "travel_explore": badge(A("Globe"), "search"), "tune": A("Tune"),
    "umbrella": A("umbrella"), "unarchive": A("archive"), "undo": A("reply"), "update": A("History"), "upgrade": up, "upload": A("FileUpload"),
    "verified": A("Verified"), "verified_user": Icon(SHIELD) + Icon("M8.700 12L11 14.300L15.300 9.700"), "vertical_align_bottom": A("ToEnd"), "vibration": A("vibration"),
    "video_file": Icon(DOC) + I("", solid="M10.500 12L14.500 14.500L10.500 17Z"), "videocam": A("videocam"), "videocam_off": off(A("videocam")), "view_in_ar": A("cube"),
    "visibility": A("Visibility"), "visibility_off": A("VisibilityOff"), "volume_up": A("VolumeUp"), "vpn_key": A("key"), "wallpaper": A("Image"),
    "warning": A("Warning"), "warning_amber": A("Warning"), "waving_hand": A("wave"), "wb_sunny": A("sun"), "web": A("Language"),
    "where_to_vote": gap(Icon(PIN), 0, 0) + Icon("M9 10.200L11.200 12.300L15 8.300"), "wifi": A("wifi"), "wifi_off": off(A("wifi")), "workspaces": A("spaces"),
    "workspaces_outline": A("spaces"), "zoom_in": A("Search") + Icon("M11 8.500L11 13.500M8.500 11L13.500 11"), "zoom_out": A("Search") + Icon("M8.500 11L13.500 11"),
}
