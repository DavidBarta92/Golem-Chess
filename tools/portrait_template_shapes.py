"""The shapes the portrait templates are drawn from; build_portrait_templates.py says
which letter gets which (Docs/Portraits/PORTRAITS.md).

Every part is drawn onto the same 249x316 canvas, in the place the drawn parts of
the letters A-E have it. Points are (distance from the middle, height), so a list
for the right side mirrors into the left one.
"""
import math
import random
import zlib
from contextlib import contextmanager

from PIL import Image, ImageChops, ImageDraw

SIZE = (249, 316)
SS = 4  # drawn this many times larger, then scaled down

INK = (0, 0, 0, 255)
WHITE = (255, 255, 255, 255)
CLEAR = (255, 255, 255, 0)
GREY = (211, 213, 216, 255)
DARK = (31, 25, 43, 255)
GINGER = (226, 124, 50, 255)

CX = 130.0  # the head's middle
EYE_Y = 125.0  # PortraitView's eyelid cover counts on this height

# --- Paths --------------------------------------------------------------------------


def mirror(points):
    return [(-x, y) for x, y in points]


def smooth(points, closed=False, step=12):
    """A soft curve through the points."""
    pts = list(points)
    if len(pts) < 3:
        return pts
    ext = [pts[-1]] + pts + pts[:2] if closed else [pts[0]] + pts + [pts[-1]]
    out = []
    for i in range(1, len(ext) - 2):
        p0, p1, p2, p3 = ext[i - 1:i + 3]
        for k in range(step):
            t = k / step
            out.append(tuple(0.5 * (2 * p1[a] + (p2[a] - p0[a]) * t
                                    + (2 * p0[a] - 5 * p1[a] + 4 * p2[a] - p3[a]) * t * t
                                    + (3 * p1[a] - p0[a] - 3 * p2[a] + p3[a]) * t ** 3) for a in (0, 1)))
    if not closed:
        out.append(pts[-1])
    return out


def corners(points, radius=6.0, closed=False):
    """Straight between the points, the corners rounded off."""
    pts = list(points)
    n = len(pts)
    out = []
    for i, p in enumerate(pts):
        if not closed and i in (0, n - 1):
            out.append(p)
            continue
        before, after = pts[i - 1], pts[(i + 1) % n]
        cut = []
        for q in (before, after):
            length = math.hypot(q[0] - p[0], q[1] - p[1]) or 1.0
            k = min(radius / length, 0.5)
            cut.append((p[0] + (q[0] - p[0]) * k, p[1] + (q[1] - p[1]) * k))
        for k in range(7):
            t = k / 6
            out.append(tuple((1 - t) ** 2 * cut[0][a] + 2 * t * (1 - t) * p[a] + t * t * cut[1][a] for a in (0, 1)))
    return out


def resample(path, step):
    out = [path[0]]
    left = step
    for (x0, y0), (x1, y1) in zip(path, path[1:]):
        length = math.hypot(x1 - x0, y1 - y0)
        at = left
        while at <= length and length > 0:
            out.append((x0 + (x1 - x0) * at / length, y0 + (y1 - y0) * at / length))
            at += step
        left = at - length
    out.append(path[-1])
    return out


def evenly(path, count):
    """`count` points along the path, the same distance apart."""
    length = sum(math.hypot(b[0] - a[0], b[1] - a[1]) for a, b in zip(path, path[1:]))
    pts = resample(path, max(length / (count - 1), 0.01))
    while len(pts) < count:
        pts.append(path[-1])
    return pts[:count - 1] + [path[-1]]


def normal(pts, i):
    """To the left of the way the path runs: outward for one going left, up, right."""
    a, b = pts[max(0, i - 2)], pts[min(len(pts) - 1, i + 2)]
    dx, dy = b[0] - a[0], b[1] - a[1]
    n = math.hypot(dx, dy) or 1.0
    return dy / n, -dx / n


class Noise:
    def __init__(self, rng):
        self.values = [rng.uniform(-1, 1) for _ in range(97)]

    def __call__(self, x):
        i = math.floor(x)
        t = x - i
        t = t * t * (3 - 2 * t)
        n = len(self.values)
        return self.values[i % n] * (1 - t) + self.values[(i + 1) % n] * t


def edge(path, kind, rng, size=1.0):
    """The path with tufts, curls or waves of hair on its outer side, no two alike."""
    if kind in (None, "plain"):
        return path
    pts = resample(path, 1.0)
    n = len(pts)
    out = []
    if kind == "tufts":
        # A tooth of hair: slowly out along the way the hair falls, sharply back.
        i, following = 0, rng.uniform(4, 12)
        while i < n:
            wide = int(rng.uniform(6, 13) * size) + 2
            if i < following or i + wide > n - 6:
                out.append(pts[i])
                i += 1
                continue
            height = rng.uniform(2.6, 5.6) * size
            falls = pts[i][0] > CX - 6  # the path runs down on the right side, up on the left
            for j in range(wide + 1):
                k = j / wide if falls else 1 - j / wide
                nx, ny = normal(pts, i + j)
                push = 3.0 * size * k ** 3 * (1 if falls else -1)
                d = height * k ** 1.5
                out.append((pts[i + j][0] + nx * d - ny * push, pts[i + j][1] + ny * d + nx * push))
            i += wide
            following = i + rng.choice((0, 2, rng.uniform(4, 16)))
        return out
    if kind == "curls":
        i = 0
        while i < n:
            width = rng.uniform(8, 15) * size
            height = rng.uniform(2.6, 5.6) * size
            end = min(n - 1, i + int(width))
            for j in range(i, end + 1):
                nx, ny = normal(pts, j)
                fade = min(1.0, j / 10, (n - 1 - j) / 10)
                d = height * math.sin((j - i) / max(1, end - i) * math.pi) ** 0.7 * fade
                out.append((pts[j][0] + nx * d, pts[j][1] + ny * d))
            i = end + 1
        return out
    # waves
    phase = rng.uniform(0, math.tau)
    pace, height = Noise(rng), Noise(rng)
    for i in range(n):
        nx, ny = normal(pts, i)
        phase += math.tau / (35 * size) * (1 + 0.5 * pace(i / 23))
        fade = min(1.0, i / 14, (n - 1 - i) / 14)
        d = 3.3 * size * (1 + 0.6 * height(i / 27)) * math.sin(phase) * fade
        out.append((pts[i][0] + nx * d, pts[i][1] + ny * d))
    return out


# --- The pen --------------------------------------------------------------------------


class Layer:
    def __init__(self, seed):
        self.im = Image.new("RGBA", (SIZE[0] * SS, SIZE[1] * SS), CLEAR)
        self.d = ImageDraw.Draw(self.im)
        self.rng = random.Random(zlib.crc32(seed.encode()))

    def at(self, points, cx=CX):
        return [(cx + x, y) for x, y in points]

    def shaken(self, points, amount=1.0):
        return [(x + self.rng.uniform(-amount, amount), y + self.rng.uniform(-amount, amount)) for x, y in points]

    def fill(self, path, color=WHITE):
        self.d.polygon([(x * SS, y * SS) for x, y in path], fill=color)

    def ink(self, path, width=3.0, taper=(0.0, 0.0), color=INK, rough=1.0, dry=0.0):
        """A brush pen on rough paper: the line swells, thins and strays. taper:
        how much of either end runs out; dry: how much of it the pen skips."""
        pts = resample(path, 0.5)
        n = len(pts) - 1
        if n < 1:
            return
        bead, slow, stray, drift, skip = (Noise(self.rng) for _ in range(5))
        for i, (x, y) in enumerate(pts):
            s, t = i * 0.5, i / n
            if dry and (skip(s / 3.1) + 1) / 2 < dry:
                continue
            w = width * max(0.4, 1 + rough * (0.36 * bead(s / 1.5) + 0.16 * slow(s / 7)))
            if taper[0] and t < taper[0]:
                w *= 0.2 + 0.8 * t / taper[0]
            if taper[1] and 1 - t < taper[1]:
                w *= 0.2 + 0.8 * (1 - t) / taper[1]
            nx, ny = normal(pts, i)
            off = rough * (0.32 * stray(s / 2.3) + 0.45 * drift(s / 12))
            x, y, r = (x + nx * off) * SS, (y + ny * off) * SS, w * SS / 2
            self.d.ellipse((x - r, y - r, x + r, y + r), fill=color)

    def shape(self, path, color=WHITE, width=3.0):
        self.fill(path, color)
        self.ink(list(path) + [path[0]], width)

    def joined(self, paths, color=WHITE, width=2.2):
        """One outline around shapes that overlap."""
        for path in paths:
            self.ink(list(path) + [path[0]], width * 2)
        for path in paths:
            self.fill(path, color)

    def line(self, points, width=2.0, taper=(0.25, 0.25), color=INK, dry=0.0):
        self.ink(smooth(points), width, taper, color, dry=dry)

    def hair(self, points, width=1.5, color=INK):
        """A single strand: thin, running out, with gaps."""
        self.ink(smooth(points), width, (0.35, 0.5), color, dry=0.22)

    def dot(self, x, y, rx, ry=None, color=INK):
        ry = rx if ry is None else ry
        self.d.ellipse(((x - rx) * SS, (y - ry) * SS, (x + rx) * SS, (y + ry) * SS), fill=color)

    def patch(self, x, y, rx, ry, color=GREY):
        """A spot with an uneven edge."""
        n = Noise(self.rng)
        self.fill([(x + math.cos(a / 24 * math.tau) * rx * (1 + 0.09 * n(a / 2)),
                    y + math.sin(a / 24 * math.tau) * ry * (1 + 0.09 * n(a / 2))) for a in range(24)], color)

    @contextmanager
    def within(self, path):
        """What is drawn meanwhile stays inside the path."""
        before = self.im.copy()
        yield
        outside = Image.new("L", self.im.size, 255)
        ImageDraw.Draw(outside).polygon([(x * SS, y * SS) for x, y in path], fill=0)
        self.im.paste(before, (0, 0), outside)
        self.d = ImageDraw.Draw(self.im)

    def finish(self, grow=1.0, shift=0.0, drop=0.0):
        """grow, shift, drop: wider around the middle, to the right, lower; for the
        letters whose drawn heads are not where these shapes are."""
        im = self.im
        if grow != 1.0 or shift or drop:
            left = CX * SS - (CX + shift) * SS / grow
            im = im.transform(im.size, Image.AFFINE, (1 / grow, 0, left, 0, 1, -drop * SS), Image.BICUBIC)
        return im.resize(SIZE, Image.LANCZOS)


# --- Heads ----------------------------------------------------------------------------

# The skull is the same on every head, so any hair fits any head.
SKULL = [(-48.5, 118), (-48, 93), (-44, 69), (-34, 53), (-15, 46.5), (14, 46), (34, 52), (44, 69), (48, 93), (48.5, 118)]
JAW_TOP = 148.0

# From below the ear to the chin: how round the corners are, and the right side.
FACES = {
    "diamond": (6, [(47, 148), (45.5, 163), (42, 175), (27, 191), (12, 204), (0, 209)]),
    "point": (7, [(47, 148), (44, 167), (29, 187), (14, 201), (0, 210)]),
    "trapezoid": (4, [(47, 148), (45.5, 160), (44, 173), (29, 189), (12, 207), (0, 209)]),
    "oval": (16, [(47, 148), (45, 166), (36, 186), (22, 200), (9, 208), (0, 209)]),
    "knob": (6, [(47, 148), (44, 165), (38, 178), (26, 188), (21, 199), (11, 206), (0, 208)]),
    "square": (9, [(48, 148), (47, 166), (45, 184), (35, 198), (18, 207), (0, 208)]),
    "round": (18, [(49, 148), (49, 164), (43, 183), (30, 198), (14, 207), (0, 208)]),
    "pear": (14, [(49, 148), (52, 162), (52, 177), (44, 193), (27, 205), (0, 208)]),
    "heart": (12, [(49, 146), (45, 160), (34, 177), (20, 194), (8, 206), (0, 208)]),
    "long": (10, [(46, 148), (43, 168), (38, 186), (26, 202), (11, 209), (0, 210)]),
    "blunt": (6, [(47, 148), (43, 168), (37, 187), (27, 203), (15, 208), (0, 208)]),
    "hollow": (6, [(49, 146), (42, 160), (41, 176), (33, 193), (16, 206), (0, 208)]),
    "lantern": (6, [(47, 148), (43, 163), (42, 180), (40, 196), (28, 207), (0, 209)]),
    "child": (18, [(49, 146), (50, 160), (44, 179), (29, 197), (12, 207), (0, 209)]),
    "cheeky": (18, [(50, 146), (53, 161), (48, 180), (30, 198), (13, 207), (0, 208)]),
}

# The outline from the top of the ear down, and the line inside it.
EARS = {
    "leaf": ([(45, 121), (50, 111), (58, 109), (61.5, 116), (58, 130), (52, 145), (45, 151)], [(51, 119), (56, 117), (54.5, 126), (51, 134)]),
    "round": ([(45, 116), (53, 110), (60, 113), (61, 125), (57, 139), (50, 148), (44, 148)], [(51, 118), (56, 119), (55, 129), (50, 135)]),
    "box": ([(45, 114), (56, 110), (58, 120), (57, 131), (60, 144), (50, 146), (44, 145)], [(51, 118), (53, 124), (50, 129), (52, 137)]),
    "small": ([(45, 119), (52, 114), (57, 118), (56, 128), (52, 138), (45, 143)], [(50, 121), (53, 123), (51, 130)]),
    "big": ([(45, 114), (54, 104), (64, 106), (67, 118), (62, 135), (53, 149), (45, 151)], [(51, 115), (59, 113), (60, 122), (53, 134)]),
    "low": ([(45, 124), (53, 117), (60, 120), (61, 133), (56, 148), (49, 155), (44, 152)], [(51, 125), (56, 126), (55, 137), (51, 142)]),
    "pointed": ([(45, 119), (51, 111), (58.5, 107), (60.5, 117), (56, 134), (50, 147), (44, 149)], [(51, 119), (56, 115), (55.5, 124), (51, 133)]),
}


def draw_head(l, face="oval", w=1.0, chin=209.0, ears="leaf", blush="dots", marks=()):
    """w: how wide the jaw is; chin: how low it comes; marks: wrinkles and the like."""
    radius, right = FACES[face]
    low = right[-1][1]

    def jaw_side(points, sign):
        out = []
        for x, y in points:
            x *= 1 + (w - 1) * min(1.0, max(0.0, (y - 138) / 18))
            if y > JAW_TOP:
                y = JAW_TOP + (y - JAW_TOP) * (chin - JAW_TOP) / (low - JAW_TOP)
                x, y = l.shaken([(x, y)], 0.8)[0]
            out.append((sign * x, y))
        return out

    for sign in (1, -1):
        outline, inner = EARS[ears]
        l.shape(smooth(l.at(l.shaken([(sign * x, y) for x, y in outline], 0.7)), True), WHITE, 2.5)
        l.line(l.at(l.shaken([(sign * x, y) for x, y in inner], 0.5)), 1.9)
    jaw = jaw_side(right[:-1], 1) + [(l.rng.uniform(-2, 2), chin)] + list(reversed(jaw_side(right[:-1], -1)))
    skull = smooth(l.at(l.shaken(SKULL, 0.5)))
    jaw = corners(l.at(jaw), radius)
    l.fill(skull + jaw)
    with l.within(skull + jaw):
        _draw_skin(l, chin, blush, marks)
    l.ink(skull, 2.8)
    # The jaw's line starts in the lower end of the ear.
    ear_end = max(y for _, y in EARS[ears][0])
    bare = [p for p in jaw if p[1] > ear_end - 6]
    l.ink(bare, 2.8)
    tip = [p for p in jaw if p[1] > chin - 5]
    l.ink(tip, 3.5, (0.3, 0.3))
    _draw_marks(l, chin, marks)


def _draw_skin(l, chin, blush, marks):
    if "shade" in marks:
        l.fill(smooth(l.at([(54, 60), (42, 72), (40, 100), (43, 130), (38, 158), (30, 182), (10, 203), (0, 220), (60, 220)]), True), GREY)
    if "stubble" in marks:
        l.fill(l.at([(-54, 143), (-45, 158), (-33, 170), (-24, 158), (-10, 154), (0, 156), (10, 154), (24, 158), (33, 170), (45, 158), (54, 143), (54, 225), (-54, 225)]), GREY)
        l.fill(smooth(l.at([(-17, 168), (-7, 163), (0, 164.5), (8, 163), (17, 168), (12, 179), (0, 182), (-12, 179)]), True))
    for sign in (1, -1):
        x = CX + sign * 23
        if blush == "dots":
            l.patch(x, 146.5, 7.4, 7.2)
        elif blush == "big":
            l.patch(x + sign, 148, 10, 8)
        elif blush == "smear":
            for i in range(5):
                y = 140.5 + i * 2.1
                half = (5, 8, 9, 7, 4)[i] + l.rng.uniform(-1, 1)
                l.ink([(x - half, y), (x + half, y + l.rng.uniform(-1, 1))], 2.4, (0.3, 0.3), GREY)
        elif blush == "hatch":
            for i in range(3):
                l.ink([(x - 6 + i * 5, 150), (x - 2 + i * 5, 143)], 1.3, (0.3, 0.3), dry=0.15)


def _draw_marks(l, chin, marks):
    def both(points, width=1.4, dry=0.15):
        for sign in (1, -1):
            l.line(l.at(l.shaken([(sign * x, y) for x, y in points], 0.5)), width, (0.3, 0.3), dry=dry)

    k = (chin - JAW_TOP) / 61.0  # below the eyes everything moves up with a short chin

    def low(points):
        return [(x, JAW_TOP + (y - JAW_TOP) * k) for x, y in points]

    for mark in marks:
        if mark == "forehead":
            for y, a, b in ((81, -13, 15), (86, -22, 24), (92, -20, 13)):
                l.line(l.at(l.shaken([(a, y + 1), (0, y - 0.8), (b, y + 0.5)], 0.8)), 1.6, dry=0.25)
        elif mark == "forehead1":
            l.line(l.at([(-16, 88), (1, 86.5), (18, 88.5)]), 1.6, dry=0.2)
        elif mark == "frown":
            l.line(l.at([(-4, 103), (-3, 112)]), 1.6)
            l.line(l.at([(4, 104), (3.5, 112)]), 1.6)
        elif mark == "crow":
            both([(36, 122.5), (41, 120)])
            both([(37, 126), (42, 126)])
            both([(36, 129), (41, 132)])
        elif mark == "bags":
            both([(14, 137), (21, 139.5), (29, 136.5)])
        elif mark == "smile":
            both(low([(17, 156), (22, 163), (23, 173)]), 1.7)
        elif mark == "smile_long":
            both(low([(15, 151), (25, 160), (28, 176)]), 1.8)
        elif mark == "dimples":
            both(low([(24, 163), (27, 168), (25, 173)]), 1.7, 0)
        elif mark == "cheekbones":
            both(low([(43, 153), (36, 158), (31, 167)]), 1.6)
        elif mark == "cleft":
            l.line(l.at([(0, chin - 15), (0.8, chin - 8)]), 1.9)
        elif mark == "double":
            l.line(l.at([(-21, chin - 9), (-8, chin - 5.5), (8, chin - 5.5), (21, chin - 9)]), 1.7)
        elif mark == "jowls":
            both(low([(27, 180), (31, 187), (31, 194)]), 1.5)
        elif mark == "freckles":
            for sign in (1, -1):
                for _ in range(7):
                    l.dot(CX + sign * l.rng.uniform(13, 32), l.rng.uniform(138, 151), l.rng.uniform(0.7, 1.1))
            for x in (-4, 1, 5):
                l.dot(CX + x, l.rng.uniform(138, 142), 0.8)
        elif mark == "mole":
            l.dot(CX + 27, JAW_TOP + 16 * k, 1.6)
        elif mark == "mole_left":
            l.dot(CX - 29, 141, 1.6)
        elif mark == "beauty":
            l.dot(CX - 15, JAW_TOP + 13 * k, 1.4)
        elif mark == "scar":
            l.line(l.at([(-29, 137), (-34, 149), (-36, 160)]), 1.8)
            for y in (142, 148, 154):
                l.line(l.at([(-36, y - 1), (-29, y + 1)]), 1.3)
        elif mark == "plaster":
            strip = l.at([(18, 151), (35, 143), (38, 149), (21, 157)])
            l.shape(corners(strip, 3, True), WHITE, 1.6)
            l.dot(CX + 28, 150, 1.7, color=GREY)


def draw_neck(l, nw=43):
    """nw: half its width, the same as the opening of the letter's clothes."""
    side = [(nw + 1, 160), (nw - 1, 180), (nw, 198), (nw + 1, 214), (nw - 3, 238), (nw * 0.55, 258)]
    path = smooth(l.at(l.shaken(side, 0.5) + mirror(l.shaken(side[::-1], 0.5)), CX + 1), True)
    l.shape(path, WHITE, 3.0)
    l.fill(smooth(l.at([(-nw + 3, 163), (nw - 3, 163), (nw - 5, 188), (nw * 0.5, 209), (0, 220), (-nw * 0.5, 211), (-nw + 5, 190)], CX + 1), True), GREY)
    for sign in (1, -1):
        l.line(l.at([(sign * 5, 239), (sign * nw * 0.5, 235)], CX + 1), 1.4, dry=0.2)


# --- Eyes ---------------------------------------------------------------------------------


def draw_pupils(l, rx=3.0, ry=6.4, dx=21.5, cx=CX, shine=False):
    for sign in (1, -1):
        l.patch(cx + sign * dx, EYE_Y, rx, ry, INK)
        if shine:
            l.dot(cx + sign * dx + 1.0, EYE_Y - 3, 1.0, 1.4, WHITE)


# The right eye's: from its middle outward, and the height. (points, width, taper)
EYELASHES = {
    "plain": [([(-9, 123.5), (-3, 120.6), (5, 120.6), (10, 124)], 2.1, (0.4, 0.2))],
    "small": [([(-5, 120), (0, 118), (6, 119.5)], 1.9, (0.3, 0.3))],
    "heavy": [([(-9.5, 124), (-3, 120.4), (5, 120.2), (10.5, 124.5)], 3.2, (0.4, 0.2))],
    "round": [([(-9, 125.5), (-4, 121), (2, 119.6), (7, 122), (10.5, 127)], 1.9, (0.4, 0.2))],
    "flat": [([(-10, 121.2), (0, 120.2), (11, 122.2)], 2.5, (0.4, 0.1))],
    "hooded": [([(-9, 119.8), (0, 119.6), (8, 122.6), (12, 126.5)], 2.2, (0.4, 0.3))],
    "sleepy": [([(-9.5, 122.6), (0, 121.6), (10, 123.4)], 2.8, (0.3, 0.2)), ([(-7, 117.6), (1, 116.2), (9, 118.2)], 1.3, (0.4, 0.4))],
    "crease": [([(-9, 123.5), (-2, 120.2), (6, 120.6), (10.5, 124)], 2.1, (0.4, 0.2)), ([(-7, 118.4), (0, 115.8), (8, 117.6)], 1.2, (0.4, 0.4))],
    "ticks": [([(-9, 123.5), (-3, 120.8), (5, 120.8), (10, 124)], 2.0, (0.4, 0.2))]
             + [([(x, 121), (x + 0.8, 117.6)], 1.2, (0, 0.6)) for x in (-6, -2.5, 1, 4.5, 8)],
    "long": [([(-9, 123.5), (-1, 119), (7, 120.6), (14, 117.8)], 2.6, (0.4, 0.15)), ([(8, 121), (13, 121.8)], 1.5, (0, 0.5))],
    "flick": [([(-9, 123), (0, 119), (9, 122.4), (12, 125)], 2.2, (0.4, 0.2)), ([(4, 119.6), (7, 115.6)], 1.5, (0, 0.6)), ([(8, 121.4), (12, 117.8)], 1.5, (0, 0.6))],
    "slant": [([(-10, 124.6), (-2, 120.2), (7, 119.8), (13, 117.6)], 2.4, (0.3, 0.2))],
    "slant_soft": [([(-9.5, 124), (-1, 120.4), (7, 120.6), (12, 119)], 1.9, (0.3, 0.3)), ([(-4, 117.4), (4, 116.4), (10, 116)], 1.1, (0.4, 0.4))],
    "cat": [([(-9, 124), (-1, 119.8), (7, 119.6), (15, 115.6)], 3.1, (0.5, 0.35))],
    "doll": [([(-9, 123.5), (-1, 119), (8, 121), (11, 124)], 2.2, (0.4, 0.2))]
            + [([(x, 119.4 + abs(x) * 0.12), (x + 1 + x * 0.22, 115.4 + abs(x) * 0.1)], 1.3, (0, 0.6)) for x in (-4, 0, 4, 8)],
    "three": [([(-8, 122), (0, 119.4), (9, 122)], 1.8, (0.4, 0.2)), ([(6, 120.4), (10, 117)], 1.4, (0, 0.6)), ([(8.6, 121.8), (13, 119.6)], 1.4, (0, 0.6)), ([(9.4, 123.4), (13.6, 123)], 1.4, (0, 0.6))],
    "child": [([(-7, 121.4), (0, 118), (8, 121.2)], 2.0, (0.4, 0.3)), ([(6, 119.6), (10.4, 116.8)], 1.5, (0, 0.5))],
    "child_soft": [([(-7.5, 121), (0, 117.8), (7.5, 121)], 1.8, (0.4, 0.4))],
}


def draw_eyelash(l, kind="plain", dx=21.5, cx=CX):
    for sign in (1, -1):
        for points, width, taper in EYELASHES[kind]:
            l.line([(cx + sign * (dx + x), y) for x, y in l.shaken(points, 0.35)], width, taper)


def draw_eyebrows(l, kind="ink", thick=4.0, arch=3.0, tilt=0.0, y=113.0, dx=21.5, length=13.0, cx=CX, glasses=None):
    """tilt > 0 lowers the inner ends: sterner. Glasses go here too: this layer is
    over the eyes and keeps still when they blink."""
    for sign in (1, -1):
        def p(x, dy):
            return (cx + sign * (dx + x), y + dy)

        def ridge(x):
            """The brow's middle line."""
            t = x / length
            peak = 0.35 if kind == "angled" else 0.05
            rise = 1 - abs((t - peak) / (1 + (peak if t < peak else -peak))) ** (1.1 if kind == "angled" else 2)
            return -arch * rise - tilt * t
        xs = [-length + i * length / 5 for i in range(11)]
        if kind in ("thin", "pencil"):
            l.ink(smooth([p(x, ridge(x)) for x in xs]), thick, (0.15, 0.55))
            continue
        half = (lambda t: 0.55 - 0.1 * abs(t)) if kind == "short" else (lambda t: 0.56 - 0.12 * t - 0.26 * max(0.0, t) ** 2)
        reach = 0.62 if kind == "short" else 1.0
        xs = [x * reach for x in xs]
        top = [p(x, ridge(x) - thick * half(x / length)) for x in xs]
        low = [p(x, ridge(x) + thick * half(x / length)) for x in xs]
        path = smooth(l.shaken(top, 0.35)) + smooth(l.shaken(low[::-1], 0.35))
        light = kind in ("white", "bushy", "grey")
        if light:
            l.shape(path, GREY if kind == "grey" else WHITE, 1.7)
        else:
            l.fill(path, INK)
            l.ink(path + [path[0]], 1.2)
        if kind in ("white", "bushy", "grey", "uni"):
            count = 9 if kind != "bushy" else 8
            for i in range(count):
                x = xs[0] + (xs[-1] - xs[0]) * (i + 0.6) / count
                lean = -1.2 if x < -length * 0.3 else 1.8
                rise = l.rng.uniform(1.8, 3.6) + (2.2 if kind == "bushy" else 0)
                a = p(x, ridge(x) - thick * 0.42)
                b = p(x + lean + (2.5 if kind == "bushy" else 0), ridge(x) - thick * 0.42 - rise)
                l.ink([a, b], 1.3, (0, 0.5))
        if kind == "slit":
            a, b = p(length * 0.36, ridge(length * 0.36) + thick), p(length * 0.5, ridge(length * 0.5) - thick)
            l.ink([a, b], 2.2, color=CLEAR)
    if kind == "uni":
        for i in range(7):
            x = cx - 8 + i * 2.7
            l.ink([(x, y + tilt - 1.5), (x + 0.6, y + tilt - 5)], 1.4, (0, 0.5))
    if glasses:
        _draw_glasses(l, glasses, dx, cx)


def _draw_glasses(l, kind, dx, cx):
    lens = {
        "round": [(math.cos(a / 16 * math.tau) * 14.5, 127 + math.sin(a / 16 * math.tau) * 14) for a in range(16)],
        "small": [(math.cos(a / 16 * math.tau) * 11.5, 128 + math.sin(a / 16 * math.tau) * 10.5) for a in range(16)],
        "big": [(math.cos(a / 16 * math.tau) * 17, 129 + math.sin(a / 16 * math.tau) * 16.5) for a in range(16)],
        "square": [(-14.5, 117.5), (15.5, 117), (15, 137), (-13.5, 137)],
        "thick": [(-15, 116.5), (16, 116), (15, 138), (-13.5, 138)],
        "half": [(-13.5, 127), (13.5, 127), (12, 137), (0, 141), (-12, 137)],
        "cat": [(-14, 119.5), (4, 117), (20, 111.5), (15.5, 131), (4, 138), (-11, 135)],
        "wire": [(-13, 118), (14, 118), (15, 131), (0, 137.5), (-13, 131)],
    }[kind]
    width = {"thick": 3.8, "cat": 3.2, "big": 2.4, "square": 2.6, "round": 2.3}.get(kind, 1.7)
    top = min(y for _, y in lens)
    inner = min(x for x, _ in lens)
    for sign in (1, -1):
        path = [(cx + sign * (dx + x), y) for x, y in lens]
        path = corners(path, 5, True) if len(lens) < 10 else smooth(path, True)
        l.ink(path + [path[0]], width)
        outer = max(x for x, _ in lens)
        l.line([(cx + sign * (dx + outer - 0.5), top + 5), (cx + sign * 48, top + 3)], width * 0.85, (0, 0))
    a = dx + inner
    if kind == "half":
        top += 2
    l.line([(cx - a, top + 7), (cx, top + 3.6), (cx + a, top + 7)], width, (0, 0))


# --- Noses and mouths ---------------------------------------------------------------------

# (points, width, taper); a nose that looks to a side looks to the right.
NOSES = {
    "arrow": [([(0, 122), (0.5, 134), (0, 144)], 2.6, (0.2, 0.2)), ([(-10, 151), (-3, 154), (0, 156), (4, 154), (10, 152)], 2.6, (0.3, 0.3))],
    "big_arrow": [([(0, 112), (-0.5, 130), (-0.5, 148)], 2.8, (0.3, 0.1)), ([(-14, 146), (-5, 154), (0, 159), (5, 154), (15, 146)], 2.7, (0.3, 0.3))],
    "long": [([(-1, 113), (0.5, 130), (0, 147)], 2.4, (0.3, 0.2)), ([(-10, 150), (-4, 157), (0, 159), (5, 157), (10, 150)], 2.9, (0.2, 0.2))],
    "small": [([(-5.5, 151.5), (0, 154.5), (5.5, 151.5)], 2.5, (0.3, 0.3))],
    "button": [([(-5, 148.5), (-3.5, 153.5), (2.5, 154), (5, 149.5)], 2.4, (0.2, 0.2))],
    "soft": [([(-2, 138), (-4, 148), (-2, 153.5), (5, 153)], 2.2, (0.3, 0.2))],
    "wide": [([(-7, 154), (0, 157.5), (7, 154)], 2.8, (0.2, 0.2)), ([(-11, 146), (-14.5, 151), (-11, 155.5)], 2.4, (0.2, 0.2)), ([(11, 146), (14.5, 151), (11, 155.5)], 2.4, (0.2, 0.2))],
    "hook": [([(-2, 119), (-1, 134), (5, 146), (6, 155), (-1, 158), (-7, 154)], 2.5, (0.3, 0.2))],
    "round": [([(-5.5, 144), (-8, 151), (0, 158), (8, 151), (5.5, 144)], 2.7, (0.2, 0.2)), ([(-12, 147), (-14, 152), (-10, 155)], 2.2, (0.2, 0.2)), ([(12, 147), (14, 152), (10, 155)], 2.2, (0.2, 0.2))],
    "side": [([(1, 120), (2, 137), (9, 148), (6, 156), (-5, 155)], 2.5, (0.4, 0.2)), ([(-9, 148), (-10, 151.5), (-8, 154)], 1.9, (0.2, 0.2))],
    "bracket": [([(-13, 144), (-14, 150), (-9, 154.5), (8, 154.5), (14, 150), (13, 143)], 3.0, (0.1, 0.1))],
    "cup": [([(0, 123), (0.6, 131), (0, 139)], 3.2, (0.3, 0.3)), ([(-8, 145), (-9.5, 151), (-3, 156), (5, 155.5), (9, 150), (8, 142)], 2.9, (0.1, 0.1))],
    "nostrils": [([(0, 135), (0, 146)], 3.0, (0.2, 0.2)), ([(-4, 149), (0, 147), (4, 149)], 2.4, (0.2, 0.2)), ([(-8, 152), (-5, 153.5)], 3.2, (0.2, 0.2)), ([(5, 153.5), (8, 152)], 3.2, (0.2, 0.2)), ([(-12, 148), (-13, 152), (-11, 156)], 2.8, (0.2, 0.2)), ([(12, 148), (13, 152), (11, 156)], 2.8, (0.2, 0.2))],
    "roman": [([(-1, 113), (4, 124), (4, 134), (10, 147), (7, 155.5), (-2, 157), (-7, 153)], 2.5, (0.3, 0.2))],
    "triangle": [([(1, 117), (6, 135), (12, 151), (3, 154.5), (-6, 154)], 2.4, (0.3, 0.2))],
    "snub": [([(-4, 143), (-7.5, 149), (-4, 152.5)], 2.3, (0.3, 0.2)), ([(4, 143), (7.5, 149), (4, 152.5)], 2.3, (0.3, 0.2)), ([(-2, 153.5), (0, 154.2), (2, 153.5)], 2.0, (0.2, 0.2))],
    "bulb": [([(-3, 139), (-10, 146), (-9, 154.5), (0, 158.5), (9, 154.5), (10, 146), (3, 139)], 2.6, (0.3, 0.3))],
    "crooked": [([(-1, 113), (3.5, 124), (-1.5, 135), (1.5, 146)], 2.4, (0.2, 0.2)), ([(-10, 151), (0, 157.5), (10, 152)], 2.8, (0.3, 0.3))],
    "narrow": [([(-4, 118), (-2.6, 128), (-3, 139)], 1.7, (0.4, 0.4)), ([(4, 118), (2.6, 128), (3, 139)], 1.7, (0.4, 0.4)), ([(-6, 151), (0, 155.5), (6, 151)], 2.5, (0.2, 0.2))],
    "dots": [([(-4.6, 152), (-3.6, 153)], 2.6, (0, 0)), ([(3.6, 153), (4.6, 152)], 2.6, (0, 0)), ([(-3, 146.5), (0, 145.6), (3, 146.5)], 1.6, (0.3, 0.3))],
    "flat": [([(-14, 151), (-9, 155.5), (0, 153.6), (9, 155.5), (14, 151)], 2.7, (0.2, 0.2))],
    "petite": [([(2, 131), (3.6, 138), (4, 146)], 1.8, (0.4, 0.4)), ([(-4, 152.5), (0, 154.4), (4, 152.5)], 2.2, (0.3, 0.3))],
    "wing": [([(3, 119), (5, 136), (11.5, 147), (9, 153.5), (2, 154)], 2.4, (0.4, 0.2)), ([(-7, 147), (-8.5, 151.5), (-5, 154.5)], 2.2, (0.2, 0.2))],
    "drop": [([(-1, 124), (-7, 146), (-5, 156), (1, 158.5), (7, 155), (7, 146), (2, 128)], 2.3, (0.4, 0.4))],
    "hawk": [([(-1, 108), (6, 125), (10, 145), (5, 160), (-2, 156)], 2.7, (0.3, 0.3)), ([(-7, 149), (-9, 153), (-6, 155.5)], 2.0, (0.2, 0.2))],
    "vee": [([(-8, 146.5), (-3, 154), (0, 157.5), (3, 154), (8, 146.5)], 2.6, (0.3, 0.3))],
    "potato": [([(-8, 142), (-14, 148), (-11, 156), (0, 159), (12, 156), (14, 147), (8, 142)], 2.8, (0.2, 0.2)), ([(-5, 155), (-2.6, 153.6)], 2.0, (0.2, 0.2)), ([(5, 155), (2.6, 153.6)], 2.0, (0.2, 0.2))],
    "child": [([(-3, 151), (0, 152.8), (3, 151)], 2.6, (0.2, 0.2))],
    "child_side": [([(0, 142), (4.5, 148.5), (1, 152)], 2.3, (0.3, 0.2))],
    "child_round": [([(-4.6, 147), (-4, 151.6), (0, 153), (4, 151.6), (4.6, 147)], 2.1, (0.3, 0.3))],
}


def draw_nose(l, kind, cx=CX, dy=0.0):
    for points, width, taper in NOSES[kind]:
        l.line(l.at([(x, y + dy) for x, y in l.shaken(points, 0.45)], cx), width, taper)


MOUTHS = {
    "line": [([(-18, 167.5), (-6, 169.5), (6, 169.5), (18, 167.5)], 2.6, (0.2, 0.2))],
    "smile": [([(-18, 165.5), (-8, 170), (4, 171.5), (18, 165)], 2.7, (0.2, 0.2))],
    "smirk": [([(-14, 170), (2, 170.6), (17, 164.5)], 2.6, (0.2, 0.2)), ([(-4, 178), (5, 177.4)], 2.0, (0.2, 0.2))],
    "stern": [([(-16, 171), (-6, 168.6), (6, 168.4), (16, 171)], 3.0, (0.2, 0.2)), ([(-6, 178.5), (5, 178.5)], 2.0, (0.2, 0.2))],
    "frown": [([(-15, 173), (-6, 167.6), (6, 167.6), (15, 173)], 2.6, (0.2, 0.2))],
    "small": [([(-9, 168), (0, 169.6), (9, 167.6)], 2.5, (0.2, 0.2)), ([(-3.5, 176), (3.5, 176)], 1.8, (0.2, 0.2))],
    "crooked": [([(-16, 172), (-4, 169.4), (7, 168.4), (17, 163)], 2.6, (0.2, 0.2))],
    "dimple": [([(-16, 166), (-6, 170), (6, 170), (16, 166)], 2.5, (0.1, 0.1)), ([(-19, 163.5), (-16.5, 169)], 1.7, (0.3, 0.3)), ([(19, 163.5), (16.5, 169)], 1.7, (0.3, 0.3))],
    "wavy": [([(-16, 169.6), (-8, 167), (0, 170), (8, 167.2), (16, 170)], 2.5, (0.2, 0.2))],
    "tight": [([(-10, 170.4), (-4, 169), (5, 169), (10, 170.4)], 3.2, (0.2, 0.2))],
    "full": [([(-16, 169), (-5, 167), (0, 168.6), (5, 167), (16, 168.6)], 2.8, (0.2, 0.2)), ([(-10, 176.4), (0, 179), (10, 176.4)], 2.2, (0.3, 0.3))],
    "thin": [([(-14, 169), (-5, 166.4), (0, 167.8), (5, 166.4), (14, 169)], 1.8, (0.3, 0.3)), ([(-14, 169.4), (0, 171), (14, 169.4)], 2.2, (0.2, 0.2)), ([(-5, 176), (5, 176)], 1.5, (0.3, 0.3))],
    "old": [([(-12, 170.4), (-4, 168.8), (5, 168.8), (12, 170.4)], 2.5, (0.2, 0.2))] + [([(x, 163), (x * 0.9, 166)], 1.3, (0.3, 0.3)) for x in (-9, -4, 1, 6)] + [([(x, 173), (x * 1.1, 176)], 1.3, (0.3, 0.3)) for x in (-6, 0, 6)],
    "child_smile": [([(-12, 165.5), (0, 171.4), (12, 165.5)], 2.5, (0.2, 0.2)), ([(-14.4, 164.6), (-11, 167)], 1.6, (0.2, 0.2))],
    "child_smirk": [([(-8, 169), (2, 169.4), (11, 164.6)], 2.4, (0.2, 0.2))],
    "pout_line": [([(-8, 170.6), (0, 167.4), (8, 170.6)], 2.5, (0.2, 0.2)), ([(-4, 176.5), (4, 176.5)], 1.8, (0.2, 0.2))],
}


def draw_mouth(l, kind, cx=CX, dy=0.0):
    def p(points):
        return [(cx + x, y + dy) for x, y in l.shaken(points, 0.4)]

    if kind in MOUTHS:
        for points, width, taper in MOUTHS[kind]:
            l.line(p(points), width, taper)
    elif kind == "shade":
        l.ink(p([(-9, 175.5), (9, 175.5)]), 3.4, (0.4, 0.4), GREY)
        l.line(p([(-19, 168), (0, 169.5), (18, 168.4)]), 3.0, (0.1, 0.1))
    elif kind in ("lips", "lips_smile", "pout", "dark", "dark_smile", "heart"):
        w = {"pout": 9, "heart": 8, "dark_smile": 14, "lips_smile": 14}.get(kind, 12)
        lift = 2.0 if kind in ("lips_smile", "dark_smile") else 0.0
        tall = 5.4 if kind in ("pout", "heart") else 4.6
        path = smooth(p([(-w, 169 - lift), (-w * 0.36, 165.4), (0, 167), (w * 0.36, 165.4), (w, 169 - lift), (w * 0.45, 170.5 + tall), (-w * 0.45, 170.5 + tall)]), True)
        dark = kind in ("dark", "dark_smile", "heart")
        l.fill(path, INK if dark else GREY)
        if dark:
            l.ink(path, 1.2)
            l.line(p([(-w * 0.8, 169 - lift * 0.8), (0, 169.8), (w * 0.8, 169 - lift * 0.8)]), 1.2, color=WHITE)
        else:
            l.line(p([(-w - 1.5, 169 - lift * 1.3), (-w * 0.35, 169.8), (0, 169), (w * 0.35, 169.8), (w + 1.5, 169 - lift * 1.3)]), 2.4, (0.2, 0.2))
            l.line(p([(-5, 177), (0, 178), (5, 177)]), 1.7)
    elif kind in ("open", "grin", "gap"):
        if kind == "grin":
            path = p([(-17, 165), (-6, 167), (6, 167), (17, 164.5), (14, 172.5), (5, 175.5), (-5, 175.5), (-14, 172.5)])
        else:
            path = p([(-15, 165), (-5, 166.6), (5, 166.6), (15, 165), (11, 173.5), (4, 178), (-4, 178), (-11, 173.5)])
        path = smooth(path, True)
        l.fill(path, INK if kind == "gap" else WHITE)
        if kind == "grin":
            l.line(p([(-15, 170), (0, 171.6), (15, 169.6)]), 1.4, (0.1, 0.1))
            for x in (-7, 0, 7):
                l.line(p([(x, 167.4), (x, 174)]), 1.1, (0.2, 0.2))
        elif kind == "gap":
            for x in (-6.5, 2.5):
                l.fill(p([(x, 166), (x + 4.4, 166), (x + 4.2, 171), (x + 0.3, 171)]), WHITE)
        else:
            l.line(p([(-12, 170), (0, 171.6), (12, 170)]), 1.4, (0.1, 0.1))
        l.ink(path + [path[0]], 2.3)
    elif kind == "tongue":
        l.shape(smooth(p([(0, 169), (10, 168.4), (10.6, 176), (6, 179.4), (1, 176)]), True), GREY, 1.9)
        l.line(p([(5.4, 171), (5.6, 175.4)]), 1.2)
        l.line(p([(-13, 166), (0, 170.4), (13, 166)]), 2.5, (0.2, 0.2))
    elif kind == "gum":
        l.line(p([(-9, 168), (0, 169), (9, 168)]), 2.4, (0.2, 0.2))
        l.shape(smooth([(cx + math.cos(a / 14 * math.tau) * 10, 175 + dy + math.sin(a / 14 * math.tau) * 9.4) for a in range(14)], True), GREY, 2.0)
        l.line(p([(-5, 172), (-2.6, 169.6)]), 1.6, color=WHITE)


# --- Beards --------------------------------------------------------------------------------


# These hang from the ears, so they are as wide as the head.
WHOLE_BEARDS = {"trim", "full", "long", "lincoln", "mutton", "burns", "stubble"}


def draw_facial_hair(l, kind, color=WHITE, chin=209.0, jaw=44.0, low=None, dense=False):
    """chin, jaw: of the letter's largest head, so the beard covers every one; low:
    its shortest chin, for what has to stay on the face. dense: dark hair, drawn
    with strands. The mouth's layer is under this one: beards have a hole for it."""
    low = low or chin
    light = color != INK
    strand = INK if light else GREY

    def hole():
        l.shape(corners(l.at([(-18, 169), (-9, 164.5), (0, 165.5), (9, 164.5), (18, 169), (13, 178), (0, 181), (-13, 178)]), 5, True), CLEAR, 1.9)

    def ticks(points, length=6.0):
        for x, y in points:
            x += l.rng.uniform(-2, 2)
            y += l.rng.uniform(-2, 2)
            l.hair(l.at([(x, y), (x * 0.97, y + length)]), 1.4, strand)

    def wings(w, top, thick, droop, curl=0.0):
        """The two halves of a moustache."""
        out = []
        for sign in (1, -1):
            wing = [(-1, top + 2), (w * 0.4, top), (w * 0.8, top + thick * 0.45 + droop * 0.4), (w, top + thick * 0.75 + droop - curl),
                    (w * 0.8, top + thick * 0.95 + droop * 0.8), (w * 0.4, top + thick), (-1, top + thick * 0.8)]
            out.append(edge(smooth(l.at([(sign * x, y) for x, y in l.shaken(wing, 0.4)]), True), "tufts" if thick > 9 else "plain", l.rng, 0.45))
        return out

    def brush(w, top, thick, droop):
        for sign in (1, -1):
            if light:
                for i in range(3):
                    x = w * (0.2 + 0.2 * i)
                    l.hair(l.at([(sign * x, top + thick * 0.3), (sign * (x + w * 0.2), top + thick * 0.5 + droop * 0.4)]), 1.2, strand)
            else:
                for i in range(6):
                    x = w * (0.12 + 0.14 * i)
                    l.ink(l.at([(sign * x, top + thick * 0.4), (sign * (x + 2), top + thick + droop * 0.6)]), 1.8, (0, 0.6), color)

    def moustache(w=26.0, top=157.0, thick=8.0, droop=3.0, curl=0.0, more=()):
        l.joined(wings(w, top, thick, droop, curl) + list(more), color, 1.8)
        brush(w, top, thick, droop)

    if kind in ("trim", "full", "long"):
        reach = {"trim": 3, "full": 7, "long": 34}[kind]
        wide = {"trim": 2, "full": 5, "long": 10}[kind]
        side = [(48.5, 121), (50.5, 138), (jaw + wide + 2, 158), (jaw + wide, 180), (37 + wide * 0.4, chin - 7 + reach * 0.45), (17, chin + reach)]
        tip = [(0, chin + reach + 1)]
        cheek = [(-44.5, 123), (-43, 146), (-34, 162), (-26, 163), (-14, 156.5), (0, 159), (14, 156.5), (26, 163), (34, 162), (43, 146), (44.5, 123)]
        outer = edge(corners(l.at(l.shaken(mirror(side), 0.6) + tip + l.shaken(side[::-1], 0.6)), 7)[::-1], "tufts" if kind != "trim" else "plain", l.rng, 0.8 if kind != "long" else 1.2)
        path = outer + corners(l.at(cheek), 5)
        l.shape(path, color, 2.5)
        if dense:
            with l.within(path):
                for _ in range(210):
                    x, y = l.rng.uniform(-jaw - 6, jaw + 6), l.rng.uniform(126, chin + reach)
                    l.hair(l.at([(x, y), (x * 0.985, y + 5), (x * 0.96, y + 10)]), 1.7, strand)
        hole()
        spots = [(-37, 168), (-30, 184), (-17, 189), (-5, 192), (9, 188), (22, 190), (33, 180), (38, 165)]
        if kind == "long":
            spots += [(-24, 205), (-10, 212), (5, 216), (17, 206), (27, 201)]
        ticks(spots, 8 if kind != "trim" else 5)
    elif kind == "lincoln":
        side = [(48.5, 121), (50, 140), (jaw + 5, 160), (jaw + 4, 182), (32, chin), (12, chin + 9)]
        inner = [(-44.5, 123), (-41, 150), (-34, 172), (-20, 184), (0, 187), (20, 184), (34, 172), (41, 150), (44.5, 123)]
        outer = edge(corners(l.at(l.shaken(mirror(side), 0.6) + [(0, chin + 10)] + l.shaken(side[::-1], 0.6)), 7)[::-1], "tufts", l.rng, 0.8)
        l.shape(outer + corners(l.at(inner), 6), color, 2.5)
        ticks([(-40, 168), (-32, 184), (-18, 195), (-3, 198), (14, 195), (29, 186), (39, 168)], 8)
    elif kind == "mutton":
        shape = [(0, 157.5), (15, 156), (27, 160), (31, 170), (38, 168), (43, 146), (44.5, 122), (48.5, 119), (51, 140), (jaw + 7, 162), (jaw + 3, 181), (33, 190), (24, 182), (21, 170), (12, 164.5), (0, 164.5)]
        path = corners(l.at(l.shaken(shape, 0.4)), 5) + corners(l.at(mirror(shape)[::-1]), 5)
        l.shape(edge(path, "tufts", l.rng, 0.5), color, 2.4)
        ticks([(-42, 158), (-36, 174), (36, 174), (42, 158)], 7)
    elif kind == "burns":
        for sign in (1, -1):
            shape = [(44, 118), (49, 119), (51, 140), (jaw + 6, 160), (jaw + 2, 178), (32, 183), (30, 172), (39, 156), (43, 138)]
            l.shape(edge(corners(l.at([(sign * x, y) for x, y in l.shaken(shape, 0.6)]), 5, True), "tufts", l.rng, 0.45), color, 2.2)
            if light:
                ticks([(sign * 45, 146), (sign * 41, 164)], 8)
    elif kind == "goatee":
        more = [edge(corners(l.at(l.shaken([(-15, 184), (-6, 181), (0, 184), (6, 181), (15, 184), (15, chin - 5), (0, chin + 7), (-15, chin - 5)], 0.6)), 5, True), "tufts", l.rng, 0.5)]
        for sign in (1, -1):
            more.append(corners(l.at([(sign * x, y) for x, y in ((17, 162), (22, 164), (21, 180), (15, 190), (11, 186), (17.5, 178))]), 3, True))
        moustache(21, 157.5, 6, 4, more=more)
        if light:
            ticks([(-7, 190), (2, 192), (8, 189)], 7)
    elif kind == "van_dyke":
        moustache(27, 156.5, 6.5, 0, 6)
        l.shape(edge(corners(l.at([(-9, 185), (0, 182), (9, 185), (10, chin - 6), (0, chin + 13), (-10, chin - 6)]), 4, True), "tufts", l.rng, 0.45), color, 2.0)
        if light:
            ticks([(-3, 190), (3, 194)], 8)
    elif kind == "horseshoe":
        moustache(24, 157, 7.5, 3, more=[
            edge(corners(l.at(l.shaken([(sign * x, y) for x, y in ((15, 161), (25, 163), (28, 180), (26, low - 14), (19, low - 12), (19, 178))], 0.5)), 4, True), "tufts", l.rng, 0.4) for sign in (1, -1)])
        if light:
            ticks([(-23, 174), (-22, 187), (23, 176), (22, 188)], 6)
    elif kind == "walrus":
        path = edge(smooth(l.at(l.shaken([(-31, 176), (-25, 163), (-10, 156), (0, 158), (10, 156), (25, 163), (31, 176)], 0.6))), "plain", l.rng)
        low = edge(smooth(l.at([(31, 176), (23, 177), (11, 172), (0, 173.5), (-11, 172), (-23, 177), (-31, 176)])), "tufts", l.rng, 0.5)
        l.shape(path + low, color, 2.3)
        ticks([(-22, 165), (-14, 162), (-5, 162), (4, 162), (13, 162), (21, 165)], 7)
    elif kind == "chevron":
        moustache(27, 155.5, 9.5, 5)
    elif kind == "moustache":
        moustache(25, 157, 7.5, 3)
    elif kind == "pencil":
        for sign in (1, -1):
            l.line(l.at([(sign * 2.5, 162), (sign * 11, 161), (sign * 21, 164.5)]), 2.8, (0.2, 0.6), color if color == INK else INK)
    elif kind == "handlebar":
        moustache(31, 156.5, 6.5, 1, 8)
        for sign in (1, -1):
            l.line(l.at([(sign * 30, 158), (sign * 35, 155), (sign * 34, 150)]), 2.2, (0, 0.5))
    elif kind == "imperial":
        moustache(32, 156, 7, 0, 7)
        l.shape(corners(l.at([(-5, 182), (0, 180), (5, 182), (3.5, 194), (0, 198), (-3.5, 194)]), 3, True), color, 1.8)
    elif kind == "soul":
        moustache(24, 157.5, 6.5, 4)
        l.patch(CX, 181, 4.4, 3.4, INK)
        for _ in range(46):
            x = l.rng.uniform(-15, 15)
            l.dot(CX + x, low - 4 - (x / 15) ** 2 * 6 - l.rng.uniform(0, 7), 0.8)
    elif kind == "stubble":
        # Inside the narrowest jaw.
        k = (low - JAW_TOP) / 60.0
        jaw_line = [(43, 146), (41, 160), (31, 177), (17, 194), (3, 205)]
        for _ in range(420):
            x, y = l.rng.uniform(-43, 43), l.rng.uniform(150, low - 3)
            level = JAW_TOP + (y - JAW_TOP) / k
            wide = next((a[0] + (b[0] - a[0]) * (level - a[1]) / (b[1] - a[1]) for a, b in zip(jaw_line, jaw_line[1:]) if level <= b[1]), 0)
            if abs(x) > wide or (abs(x) < 30 and y < 157) or (abs(x) < 18 and 164 < y < 181) or (abs(x) < 10 and y < 160):
                continue
            l.ink(l.at([(x, y), (x + 0.3, y + 1.6)]), 1.1)


# --- Hair -----------------------------------------------------------------------------------

# From the end of the left sideburn over the crown to the right one. The skull is
# 48 wide and starts at 46, so everything here is outside it.
CROWNS = {
    "close": [(-46.5, 124), (-50.5, 110), (-51.5, 92), (-49, 69), (-40, 51), (-22, 41.5), (0, 39.5), (22, 41.5), (40, 51), (49, 69), (51.5, 92), (50.5, 110), (46.5, 124)],
    "normal": [(-46, 128), (-51, 113), (-55, 97), (-54, 73), (-42, 46), (-21, 33), (2, 30), (23, 33), (43, 46), (54, 72), (55, 97), (51, 113), (46, 128)],
    "right": [(-46, 128), (-51, 114), (-57, 99), (-55, 77), (-43, 50), (-28, 37), (-6, 31), (20, 32), (44, 39), (54, 57), (57, 81), (61, 100), (54, 115), (46, 128)],
    "left": [(-46, 128), (-54, 115), (-61, 100), (-57, 81), (-54, 57), (-44, 39), (-20, 32), (6, 31), (28, 37), (43, 50), (55, 77), (57, 99), (51, 114), (46, 128)],
    "full": [(-46, 130), (-55, 117), (-61, 99), (-60, 70), (-46, 41), (-22, 27), (0, 24), (22, 27), (46, 41), (60, 70), (61, 99), (55, 117), (46, 130)],
    "mop": [(-47, 134), (-59, 124), (-62, 100), (-58, 70), (-45, 43), (-22, 30), (0, 27), (22, 30), (45, 43), (58, 70), (62, 100), (59, 124), (47, 134)],
    "quiff": [(-45, 126), (-50.5, 111), (-52, 91), (-50, 68), (-46, 46), (-31, 28), (-8, 19), (16, 18), (38, 26), (51, 45), (55, 69), (53, 92), (50.5, 111), (45, 126)],
    "flat_top": [(-46, 124), (-51, 104), (-51.5, 70), (-50, 34), (-30, 28), (0, 27), (30, 28), (50, 34), (51.5, 70), (51, 104), (46, 124)],
    "big": [(-46, 132), (-60, 124), (-70, 100), (-69, 66), (-53, 36), (-26, 19), (0, 15), (26, 19), (53, 36), (69, 66), (70, 100), (60, 124), (46, 132)],
}

# The hairline, from left to right.
HAIRLINES = {
    "swept": [(-43, 101), (-40, 87), (-29, 76), (-14, 78), (6, 85), (26, 91), (38, 96), (43, 105)],
    "swept_left": [(-43, 105), (-38, 96), (-26, 91), (-6, 85), (14, 78), (29, 76), (40, 87), (43, 101)],
    "swept_low": [(-43, 98), (-39, 82), (-25, 78), (-6, 88), (14, 99), (29, 106), (40, 109), (44, 114)],
    "spiky": [(-43, 103), (-38, 90), (-34, 80), (-30, 91), (-26, 81), (-19, 93), (-13, 83), (-6, 97), (-2, 88), (16, 93), (35, 98), (43, 107)],
    "ragged": [(-43, 104), (-39, 92), (-33, 99), (-28, 90), (-20, 101), (-13, 91), (-5, 102), (2, 92), (11, 101), (17, 91), (26, 100), (32, 91), (39, 97), (43, 105)],
    "back": [(-43, 101), (-41, 84), (-32, 72), (-12, 68), (10, 68), (31, 71), (41, 84), (43, 101)],
    "high": [(-43, 99), (-41, 80), (-33, 64), (-14, 58), (12, 58), (32, 63), (41, 80), (43, 99)],
    "receding": [(-43, 99), (-40, 78), (-31, 59), (-20, 59), (-10, 70), (2, 72), (12, 69), (22, 58), (33, 59), (41, 78), (43, 99)],
    "peak": [(-43, 103), (-37, 88), (-27, 74), (-10, 76), (0, 87), (8, 76), (25, 74), (36, 88), (43, 105)],
    "middle": [(-44, 113), (-41, 97), (-30, 80), (-14, 65), (0, 58), (14, 65), (30, 80), (41, 97), (44, 113)],
    "curtain": [(-44, 119), (-42, 106), (-33, 96), (-17, 86), (-4, 63), (4, 63), (17, 86), (33, 96), (42, 106), (44, 119)],
    "part_left": [(-44, 111), (-40, 92), (-31, 72), (-22, 61), (-8, 72), (12, 83), (30, 92), (41, 102), (44, 113)],
    "part_right": [(-44, 113), (-41, 102), (-30, 92), (-12, 83), (8, 72), (22, 61), (31, 72), (40, 92), (44, 111)],
    "bangs": [(-44, 111), (-42, 101), (-28, 102), (-10, 103), (8, 102.5), (27, 102), (42, 101), (44, 111)],
    "short_bangs": [(-44, 106), (-41, 90), (-27, 91), (-9, 92), (9, 91.5), (27, 91), (41, 90), (44, 106)],
    "arched": [(-44, 113), (-41, 105), (-22, 97), (0, 94.5), (22, 97), (41, 105), (44, 113)],
    "round": [(-44, 107), (-40, 89), (-27, 77), (-9, 72), (9, 72), (27, 77), (40, 89), (44, 107)],
    "low_round": [(-44, 108), (-41, 95), (-28, 87), (-9, 84), (9, 84), (28, 87), (41, 95), (44, 108)],
}
PARTS = {"middle": (0, 58), "curtain": (0, 63), "part_left": (-22, 61), "part_right": (22, 61), "swept": (-29, 76), "swept_left": (29, 76)}


def _lock(end, out, wide, tip):
    """Long hair on the right side: from the temple down to its end, and back up."""
    down = [(out - 6, 96), (out - 0.5, 116), (out + 1, 116 + (end - 116) * 0.5)]
    if tip == "in":
        down += [(out - 0.5, end - 14), (out - 7, end - 2), (out - wide + 1, end)]
    elif tip == "out":
        down += [(out - 1, end - 15), (out + 7, end - 1), (out - 4, end - 3)]
    elif tip == "point":
        down += [(out - 1, end - 20), (out - wide * 0.55, end)]
    else:
        down += [(out + 0.5, end - 7), (out - 2, end), (out - wide + 3, end + 1)]
    if end > 170:
        up = [(out - wide, end - 11), (out - wide - 0.5, (end + 152) / 2), (46, 138), (44.5, 118)]
    else:
        up = [(out - wide, end - 8), (45.5, min(end - 14, 132)), (44.5, 118)]
    return down, up


def draw_hair(l, crown="normal", line="swept", edging="tufts", fringe=None, color=WHITE, burn=(128, 128),
              locks=None, out=64.0, wide=16.0, tip="blunt", clusters=7, texture="strands", size=1.0, part=True, extras=(), under=None):
    """burn: where the sideburns end. locks: how far down the hair falls in front,
    left and right; None for hair that ends at the ears. fringe: the edging of the
    hairline. under: a band of this colour under the crown (shaved sides)."""
    strand = GREY if color in (INK, DARK) else INK
    hairline = l.shaken(HAIRLINES[line], 0.7)
    top = l.shaken(CROWNS[crown], 0.8)
    if locks is None:
        top[0], top[-1] = (-46, burn[0]), (46, burn[1])
        outer = edge(smooth(l.at(top)), edging, l.rng, size)
        ends = l.at([(42.5, burn[1] - 2)]), l.at([(-42.5, burn[0] - 2)])
    else:
        left, right = _lock(locks[0], out, wide, tip), _lock(locks[1], out, wide, tip)
        middle = [p for p in top if p[1] < 88]
        outer = edge(smooth(l.at(l.shaken(mirror(left[0])[::-1], 0.6) + middle + l.shaken(right[0], 0.6))), edging, l.rng, size)
        ends = smooth(l.at(right[1])), smooth(l.at(mirror(left[1])[::-1]))
    inner = corners(l.at(hairline[::-1]), 11 if line in ("back", "high", "round", "low_round", "arched", "middle") else 5)
    if fringe:
        inner = edge(inner, fringe, l.rng, size * 0.8)
    path = outer + ends[0] + inner + ends[1]
    l.shape(path, color, 2.8)
    crown_line = l.at([p for p in top if p[1] < 96])
    with l.within(path):
        if under:
            for sign in (1, -1):
                side = corners(l.at([(sign * x, y) for x, y in ((38, 74), (56, 68), (60, 140), (36, 140))]), 4, True)
                l.fill(side, under)
                for _ in range(110):
                    x, y = l.rng.uniform(40, 54), l.rng.uniform(74, 130)
                    l.ink(l.at([(sign * x, y), (sign * x, y + 2)]), 1.0, color=INK if under != INK else GREY)
        _comb(l, l.at(hairline), crown_line, _way(line), strand, clusters, texture)
        if locks is not None:
            for sign, end in ((-1, locks[0]), (1, locks[1])):
                _comb_lock(l, sign, end, out, wide, strand, texture)
    if part and line in PARTS and texture != "dots":
        x, y = PARTS[line]
        l.line(l.at([(x, y - 1), (x * 0.92, y - 12), (x * 0.86, y - 21)]), 2.0, (0.1, 0.5), strand)
    for extra in extras:
        _draw_extra(l, extra, color)


def _way(line):
    return {"swept": "right", "swept_low": "right", "swept_left": "left", "spiky": "right", "back": "back", "high": "back",
            "receding": "back", "peak": "back", "middle": "middle", "curtain": "middle", "part_left": "part_left",
            "part_right": "part_right"}.get(line, "down")


def _comb(l, hairline, crown, flow, color, clusters, texture):
    """Strands between the hairline and the crown, in small uneven groups."""
    low, high = evenly(hairline, 61), evenly(crown, 61)
    rng = l.rng

    def p(t, v):
        i = round(min(max(t, 0.0), 1.0) * 60)
        return low[i][0] + (high[i][0] - low[i][0]) * v, low[i][1] + (high[i][1] - low[i][1]) * v

    if texture == "dots":
        for _ in range(430):
            x, y = p(rng.random(), rng.uniform(0.02, 0.98))
            l.ink([(x, y), (x + 0.2, y + 1.7)], 1.0, color=color)
        return
    if texture in ("curls", "coils"):
        count, r = (34, 4.2) if texture == "curls" else (75, 2.4)
        for _ in range(count):
            x, y = p(rng.random(), rng.uniform(0.08, 0.9))
            a = rng.uniform(0, math.tau)
            l.ink([(x + math.cos(a + k * 0.62) * r, y + math.sin(a + k * 0.62) * r) for k in range(7)], 1.5, (0.3, 0.3), color)
        return
    if texture == "rows":
        for i in range(11):
            t = (i + 0.5) / 11
            path = smooth([p(t, 0.0), p(t + (t - 0.5) * 0.05, 0.4), p(t + (t - 0.5) * 0.12, 1.0)])
            l.ink(path, 1.9, color=color)
            for x, y in evenly(path, 9)[1:-1]:
                l.ink([(x - 2.2, y - 1), (x + 2.2, y + 1)], 1.2, color=color)
        return
    for c in range(clusters):
        t = (c + rng.uniform(0.2, 0.8)) / clusters
        for k in range(rng.choice((1, 2, 2, 3))):
            u = t + k * 0.032
            v0, v1 = rng.uniform(0.5, 0.85), rng.uniform(0.06, 0.3)
            if flow in ("right", "left"):
                sign = 1 if flow == "right" else -1
                a, b = (u - sign * 0.15, v0), (u + sign * 0.12, v1)
            elif flow == "back":
                a, b = (u, v1 * 0.5), (u + (u - 0.5) * 0.14, v0)
            elif flow in ("middle", "part_left", "part_right"):
                pivot = {"middle": 0.5, "part_left": 0.29, "part_right": 0.71}[flow]
                away = u - pivot
                a, b = (pivot + away * 0.45, v0), (pivot + away * 0.95 + (0.05 if away > 0 else -0.05), v1)
            else:
                a, b = (u, v0), (u + rng.uniform(-0.02, 0.02), v1)
            l.hair([p(a[0] + (b[0] - a[0]) * q, a[1] + (b[1] - a[1]) * q + 0.08 * math.sin(q * math.pi)) for q in (0, 0.33, 0.67, 1)], 1.6, color)


def _comb_lock(l, sign, end, out, wide, color, texture):
    if end < 140:
        return
    if texture in ("curls", "coils"):
        for _ in range(int((end - 105) / 5)):
            x, y = CX + sign * l.rng.uniform(out - wide + 3, out - 2), l.rng.uniform(108, end - 6)
            a = l.rng.uniform(0, math.tau)
            l.ink([(x + math.cos(a + k * 0.62) * 3.6, y + math.sin(a + k * 0.62) * 3.6) for k in range(7)], 1.4, (0.3, 0.3), color)
        return
    for i in range(max(2, int(wide / 4))):
        x = out - 2.5 - (i + l.rng.uniform(0.2, 0.8)) * (wide - 4) / max(2, int(wide / 4))
        y0, y1 = l.rng.uniform(100, 135), l.rng.uniform(end - 45, end - 8) if end > 185 else end - 8
        if y1 > y0 + 12:
            l.hair(l.at([(sign * (x - 3), y0), (sign * x, (y0 + y1) / 2), (sign * (x - 0.5), y1)]), 1.5, color)


def _draw_extra(l, kind, color):
    light = GREY if color != GREY else WHITE
    if kind == "band":
        a = smooth(l.at([(-56, 85), (-40, 55), (0, 42), (40, 55), (56, 85)]))
        b = smooth(l.at([(54, 96), (37, 65), (0, 52), (-37, 65), (-54, 96)]))
        l.shape(a + b, light, 2.2)
    elif kind == "bow":
        for sign in (1, -1):
            l.shape(corners(l.at([(35, 64), (35 + sign * 17, 54), (35 + sign * 19, 73)]), 5, True), light, 2.1)
        l.dot(CX + 35, 64, 4)
    elif kind == "clip":
        l.shape(corners(l.at([(25, 76), (41, 83), (39, 88), (23, 81)]), 2, True), light, 1.9)
    elif kind == "bandana":
        a = smooth(l.at([(-56, 92), (-42, 66), (0, 55), (42, 66), (56, 92)]))
        b = smooth(l.at([(53, 101), (37, 81), (0, 71), (-37, 81), (-53, 101)]))
        with_path = a + b
        l.shape(with_path, light, 2.4)
        with l.within(with_path):
            for _ in range(26):
                l.dot(CX + l.rng.uniform(-52, 52), l.rng.uniform(56, 98), 1.5, color=INK if light == WHITE else WHITE)
        for sign in (1, -1):
            l.shape(corners(l.at([(4, 58), (4 + sign * 16, 44), (4 + sign * 19, 58)]), 4, True), light, 2.2)
    elif kind == "buns":
        for sign in (1, -1):
            l.shape(edge(smooth(l.at([(sign * x, y) for x, y in ((38, 66), (44, 50), (60, 46), (72, 58), (71, 74), (58, 82), (45, 77))]), True), "curls", l.rng, 0.5), color, 2.6)
            strand = GREY if color in (INK, DARK) else INK
            l.hair(l.at([(sign * 47, 64), (sign * 57, 56), (sign * 65, 65), (sign * 57, 73)]), 1.6, strand)
    elif kind == "wisps":
        for sign in (1, -1):
            for x in (44, 48):
                l.hair(l.at([(sign * x, 112), (sign * (x + 1), 132), (sign * (x - 3), 150 + l.rng.uniform(-6, 6))]), 1.9, INK)
    elif kind == "plait":
        # A braid laid over the crown.
        path = evenly(smooth(l.at([(-54, 88), (-44, 60), (-20, 44), (0, 41), (20, 44), (44, 60), (54, 88)])), 15)
        for i, (x, y) in enumerate(path):
            l.shape(smooth([(x + math.cos(a) * 8, y + math.sin(a) * 6.4) for a in (0, 1.05, 2.1, 3.14, 4.2, 5.24)], True), color, 2.0)
            l.hair([(x - 4, y + (2 if i % 2 else -2)), (x + 4, y - (2 if i % 2 else -2))], 1.3)


def draw_braids(l, color=WHITE, end=236.0, x=57.0, sides=(1, -1), start=150.0, width=9.0):
    """In front of the shoulders. sides: 1 right, -1 left."""
    strand = GREY if color in (INK, DARK) else INK
    for sign in sides:
        y, i, links = start, 0, []
        while y < end:
            w = width * (1 - 0.35 * (y - start) / (end - start))
            lean = 3 if i % 2 else -3
            links.append(smooth([(CX + sign * x + a, y + b) for a, b in ((-w, 1 - lean), (0, -4), (w, 1 + lean), (w * 0.7, 9 + lean * 0.5), (0, 12), (-w * 0.7, 9 - lean * 0.5))], True))
            y, i = y + 9.5, i + 1
        tail = edge(corners([(CX + sign * x + a, y + b) for a, b in ((-4, 1), (4, 1), (7, 15), (0, 17), (-7, 15))], 3, True), "plain", l.rng)
        l.shape(tail, color, 2.0)
        for link in links[::-1]:
            l.shape(link, color, 2.1)
        for i, link in enumerate(links):
            cx, cy = sum(p[0] for p in link) / len(link), sum(p[1] for p in link) / len(link)
            l.hair([(cx - 4, cy + (2 if i % 2 else -2)), (cx + 4, cy - (2 if i % 2 else -2))], 1.2, strand)
        l.line([(CX + sign * x - 5, y + 1), (CX + sign * x + 5, y + 1)], 3.4, (0, 0))


def draw_ropes(l, roots, color=INK):
    """Dreadlocks: thick strands, each from a root to its end."""
    strand = GREY if color in (INK, DARK) else INK
    for x0, y0, x1, y1 in roots:
        path = smooth(l.at(l.shaken([(x0, y0), (x0 + (x1 - x0) * 0.6, y0 + (y1 - y0) * 0.35), (x1, y0 + (y1 - y0) * 0.7), (x1, y1)], 1.2)))
        l.ink(path, 9.5, (0, 0.12))
        l.ink(path, 6.4, (0, 0.12), strand if color == INK else color)
        if color == INK:
            l.ink(path, 5.2, (0, 0.12))
        for x, y in evenly(path, max(4, int((y1 - y0) / 9)))[1:-1]:
            l.ink([(x - 2.4, y - 1.4), (x + 2.4, y + 1.4)], 1.0, color=strand)


def draw_hair_back(l, kind="long", length=230.0, width=65.0, edging="plain", color=GREY, side=1):
    """Behind the neck and the shoulders. side: where a tail or a bun is, 1 right, -1 left."""
    strand = GREY if color in (INK, DARK) else INK
    if kind in ("long", "nape"):
        if kind == "nape":
            down = [(38, 66), (52, 100), (width, 140), (width - 1, length - 14), (width - 9, length)]
        else:
            down = [(40, 60), (58, 95), (width, 155), (width, length - 22), (width * 0.86, length)]
        outer = edge(smooth(l.at(l.shaken(mirror(down)[::-1], 0.7) + [(0, 48)] + l.shaken(down, 0.7))), edging, l.rng)
        bottom = edge(smooth(l.at([(width * 0.86, length), (width * 0.4, length + 3), (0, length), (-width * 0.4, length + 3), (-width * 0.86, length)])), "tufts" if edging != "curls" else "curls", l.rng, 0.8)
        path = outer + bottom
        l.shape(path, color, 2.8)
        with l.within(path):
            for sign in (1, -1):
                for _ in range(5):
                    x, y0 = l.rng.uniform(width * 0.5, width * 0.95), l.rng.uniform(130, 165)
                    l.hair(l.at([(sign * x, y0), (sign * (x + 2), (y0 + length) / 2), (sign * x, length - l.rng.uniform(4, 20))]), 1.5, strand)
    elif kind == "pigtails":
        for sign in (1, -1):
            tail = [(sign * x, y) for x, y in ((49, 126), (64, 117), (80, 136), (85, 170), (74, length), (64, 184), (59, 150))]
            tail = tail if sign > 0 else tail[::-1]
            path = edge(smooth(l.at(l.shaken(tail, 0.8)), True), edging, l.rng)
            l.shape(path, color, 2.8)
            with l.within(path):
                for x in (66, 72, 77):
                    l.hair(l.at([(sign * (x - 4), 130), (sign * (x + 2), 158), (sign * (x - 1), length - 24)]), 1.5, strand)
            l.shape(corners(l.at([(sign * x, y) for x, y in ((50, 119), (58, 116), (61, 131), (53, 134))]), 3, True), GREY if color != GREY else INK, 2.0)
    elif kind == "ponytail":
        tail = [(side * x, y) for x, y in ((18, 58), (50, 60), (74, 84), (83, 128), (77, 172), (64, length), (62, 172), (58, 118))]
        tail = tail if side > 0 else tail[::-1]
        path = edge(smooth(l.at(l.shaken(tail, 0.8)), True), edging, l.rng)
        l.shape(path, color, 2.8)
        with l.within(path):
            for x in (0, 6, 12):
                l.hair(l.at([(side * (54 + x), 80), (side * (65 + x), 126), (side * (62 + x * 0.6), 176)]), 1.6, strand)
    elif kind == "bun":
        ball = [(side * x, y) for x, y in ((27, 172), (46, 162), (65, 171), (70, 190), (56, 206), (34, 205), (24, 190))]
        path = edge(smooth(l.at(ball if side > 0 else ball[::-1]), True), "curls", l.rng, 0.5)
        l.shape(path, color, 2.8)
        l.hair(l.at([(side * 38, 178), (side * 53, 174), (side * 61, 186), (side * 50, 197), (side * 42, 190)]), 1.7, strand)


def draw_scarf(l, color=WHITE):
    """An old woman's headscarf, tied under the chin."""
    outer = [(-24, 214), (-50, 190), (-64, 152), (-62, 102), (-54, 64), (-35, 41), (0, 33), (35, 41), (54, 64), (62, 102), (64, 152), (50, 190), (24, 214)]
    inner = [(14, 211), (40, 188), (48.5, 150), (46, 113), (36, 85), (0, 73), (-36, 85), (-46, 113), (-48.5, 150), (-40, 188), (-14, 211)]
    path = smooth(l.at(l.shaken(outer, 0.7))) + smooth(l.at(inner))
    l.shape(path, color, 2.8)
    with l.within(path):
        for _ in range(70):
            x, y = l.rng.uniform(-64, 64), l.rng.uniform(34, 212)
            l.dot(CX + x, y, 2.3, color=GREY if color == WHITE else WHITE)
    for sign in (1, -1):
        l.hair(l.at([(sign * 41, 92), (sign * 55, 122), (sign * 55, 156)]), 1.8)
        l.hair(l.at([(sign * 20, 80), (sign * 34, 63), (sign * 45, 60)]), 1.8)
        l.shape(corners(l.at(l.shaken([(sign * 2, 212), (sign * 18, 208), (sign * 31, 233), (sign * 13, 238)], 0.8)), 5, True), color, 2.4)
    l.shape(corners(l.at([(-8, 208), (0, 205), (8, 208), (7, 219), (-7, 219)]), 4, True), color, 2.4)


def draw_bald(l, kind="horseshoe", color=WHITE):
    """Little hair, or none."""
    strand = GREY if color in (INK, DARK) else INK
    if kind == "shine":
        l.line(l.at([(17, 58), (27, 63), (33, 73)]), 2.2, (0.4, 0.4), GREY)
        l.line(l.at([(36, 79), (37, 84)]), 2.0, (0.3, 0.3), GREY)
        for _ in range(170):
            x = l.rng.uniform(43, 48.5) * l.rng.choice((1, -1))
            y = l.rng.uniform(84, 116)
            l.ink(l.at([(x, y), (x, y + 1.6)]), 1.0)
        return
    wild = kind == "wild"
    for sign in (1, -1):
        side = [(42, 126), (47, 128), (53, 113), (58, 96), (55, 76), (47, 68), (45.5, 88), (42.5, 106)]
        if wild:
            side = [(42, 128), (50, 134), (64, 128), (73, 108), (70, 84), (58, 70), (47, 68), (45.5, 88), (42.5, 106)]
        side = [(sign * x, y) for x, y in l.shaken(side, 0.6)]
        # Starts from the top so the tufts fall outward.
        path = edge(corners(l.at(side if sign < 0 else side[::-1]), 4, True), "tufts", l.rng, 1.3 if wild else 0.7)
        l.shape(path, color, 2.4)
        with l.within(path):
            for _ in range(7 if wild else 4):
                x, y = l.rng.uniform(45, 66 if wild else 54), l.rng.uniform(76, 108)
                l.hair(l.at([(sign * x, y), (sign * (x + 1.5), y + 9), (sign * (x + 1), y + 17)]), 1.5, strand)
    if kind == "combover":
        for i in range(6):
            l.line(l.at([(-46, 76 - i * 4.4), (-12, 52 - i * 2.2), (26, 52 - i * 1.4), (46, 70 - i * 3.6)]), 2.0, (0.1, 0.4), dry=0.08)
    elif wild:
        for x, y, a in ((-9, 47, -8), (-3, 45, -3), (4, 45, 4), (10, 47, 9)):
            l.line(l.at([(x, y + 3), (x + a * 0.4, y - 7), (x + a, y - 14)]), 1.7, (0.1, 0.5))


def draw_hat(l, kind, color=GREY, trim=WHITE):
    """Over hair that is drawn already. The game cuts the picture off at 58, so a
    hat shows by its lower part."""
    if kind in ("beanie", "pompom"):
        dome = smooth(l.at(l.shaken([(-56, 88), (-58, 66), (-45, 38), (-21, 25), (0, 23), (21, 25), (45, 38), (58, 66), (56, 88)], 0.7))) + smooth(l.at([(56, 80), (0, 70), (-56, 80)]))
        l.shape(dome, color, 2.8)
        with l.within(dome):
            for i in range(-5, 6):
                l.hair(l.at([(i * 5, 28), (i * 9.4, 50), (i * 10.6, 74)]), 1.5, INK if color not in (INK, DARK) else GREY)
        cuff = smooth(l.at([(-59, 76), (-34, 65), (0, 61), (34, 65), (59, 76)])) + smooth(l.at([(57, 97), (33, 88), (0, 85), (-33, 88), (-57, 97)]))
        l.shape(cuff, trim, 2.6)
        with l.within(cuff):
            for i in range(-9, 10):
                l.ink(l.at([(i * 6, 60), (i * 6.1, 100)]), 1.4, dry=0.1, color=INK if trim not in (INK, DARK) else GREY)
        if kind == "pompom":
            l.shape(edge(smooth(l.at([(math.cos(a / 10 * math.tau) * 13, 17 + math.sin(a / 10 * math.tau) * 11) for a in range(10)]), True), "tufts", l.rng, 0.7), trim, 2.2)
    elif kind in ("cap", "cap_back"):
        dome = smooth(l.at(l.shaken([(-54, 90), (-56, 66), (-43, 39), (-20, 28), (0, 26), (20, 28), (43, 39), (56, 66), (54, 90)], 0.7))) + smooth(l.at([(54, 86), (28, 76), (0, 73), (-28, 76), (-54, 86)]))
        l.shape(dome, color, 2.8)
        line = INK if color not in (INK, DARK) else GREY
        l.line(l.at([(0, 27), (0, 72)]), 1.6, (0, 0), line)
        for sign in (1, -1):
            l.line(l.at([(sign * 8, 28), (sign * 26, 48), (sign * 32, 76)]), 1.6, (0, 0), line)
        if kind == "cap":
            brim = smooth(l.at([(-50, 90), (-31, 77), (0, 73), (31, 77), (50, 90)])) + smooth(l.at([(46, 101), (24, 95), (0, 93), (-24, 95), (-46, 101)]))
            l.shape(brim, trim, 2.8)
            l.hair(l.at([(-38, 92), (0, 85), (38, 92)]), 1.5, INK if trim not in (INK, DARK) else GREY)
        else:
            # Worn backwards: the strap over the forehead, hair in its arch.
            band = smooth(l.at([(-55, 82), (-28, 73), (0, 70), (28, 73), (55, 82)])) + smooth(l.at([(54, 91), (28, 83), (0, 80), (-28, 83), (-54, 91)]))
            l.shape(band, trim, 2.4)
            l.shape(smooth(l.at([(-17, 72), (-12, 61), (0, 57), (12, 61), (17, 72)])), WHITE, 2.2)
            for x in (-8, -2, 4, 9):
                l.hair(l.at([(x, 60), (x + 2, 71)]), 1.5)
    elif kind == "flat_cap":
        l.shape(corners(l.at(l.shaken([(-54, 86), (-63, 66), (-46, 39), (0, 29), (46, 38), (64, 62), (55, 86), (0, 76)], 0.8)), 16, True), color, 2.8)
        l.shape(corners(l.at([(-47, 82), (0, 72), (47, 82), (52, 93), (0, 87), (-52, 93)]), 6, True), trim, 2.6)
        for i in range(-3, 4):
            l.hair(l.at([(i * 6, 34), (i * 13, 54), (i * 15, 72)]), 1.5, INK if color not in (INK, DARK) else GREY)
    elif kind == "fedora":
        l.shape(corners(l.at(l.shaken([(-45, 80), (-44, 44), (-30, 22), (0, 28), (30, 22), (44, 44), (45, 80)], 0.7)), 8, True), color, 2.8)
        l.shape(smooth(l.at([(-46, 65), (0, 58), (46, 65)])) + smooth(l.at([(47, 79), (0, 73), (-47, 79)])), INK if trim == WHITE else trim, 2.2)
        reach = 80
        brim = smooth(l.at(l.shaken([(-reach, 86), (-50, 77), (0, 73), (50, 77), (reach, 86)], 0.8))) + smooth(l.at([(reach - 3, 92), (52, 95), (0, 91), (-52, 95), (-reach + 3, 92)]))
        l.shape(brim, color, 2.8)
    elif kind == "beret":
        l.shape(smooth(l.at(l.shaken([(-54, 88), (-61, 70), (-47, 45), (-10, 30), (38, 28), (72, 44), (79, 65), (66, 81), (54, 88), (0, 74)], 0.8)), True), color, 2.8)
        l.ink(smooth(l.at([(-54, 90), (-28, 80), (0, 76.5), (28, 80), (54, 90)])), 5, (0.05, 0.05))
        l.hair(l.at([(-30, 62), (10, 50), (50, 54)]), 1.6, INK if color not in (INK, DARK) else GREY)
        l.hair(l.at([(6, 66), (36, 62), (62, 68)]), 1.6, INK if color not in (INK, DARK) else GREY)
    elif kind == "fur":
        l.shape(smooth(l.at([(-52, 70), (-48, 36), (0, 24), (48, 36), (52, 70), (0, 60)]), True), color, 2.8)
        band = edge(smooth(l.at(l.shaken([(-60, 98), (-66, 80), (-58, 60), (-30, 51), (0, 49), (30, 51), (58, 60), (66, 80), (60, 98)], 0.8))), "tufts", l.rng, 0.9)
        l.shape(band + edge(smooth(l.at([(60, 98), (34, 89), (0, 86), (-34, 89), (-60, 98)])), "tufts", l.rng, 0.6), trim, 2.6)
        for _ in range(26):
            x, y = l.rng.uniform(-56, 56), l.rng.uniform(62, 82)
            l.hair(l.at([(x, y), (x + x * 0.05, y + 8)]), 1.5)
    elif kind == "knit":
        # An old woman's soft hat.
        dome = edge(smooth(l.at(l.shaken([(-57, 90), (-65, 68), (-52, 42), (-24, 29), (0, 27), (24, 29), (52, 42), (65, 68), (57, 90)], 0.7))), "curls", l.rng, 0.6) + smooth(l.at([(56, 86), (0, 76), (-56, 86)]))
        l.shape(dome, color, 2.8)
        with l.within(dome):
            for row in range(5):
                for i in range(-6, 7):
                    x, y = i * 9 + (row % 2) * 4.5, 40 + row * 10 + abs(i) * 1.3
                    l.line(l.at([(x - 3.5, y), (x, y + 3.5), (x + 3.5, y)]), 1.4, color=INK if color not in (INK, DARK) else GREY)
        l.shape(smooth(l.at([(-57, 82), (0, 71), (57, 82)])) + smooth(l.at([(56, 93), (0, 82), (-56, 93)])), trim, 2.4)
    elif kind == "flaps":
        for sign in (1, -1):
            l.shape(corners(l.at([(sign * x, y) for x, y in ((42, 84), (60, 82), (63, 118), (56, 144), (48, 146), (46, 118))]), 7, True), color, 2.6)
            l.line(l.at([(sign * 52, 146), (sign * 54, 170), (sign * 50, 190)]), 2.4, (0, 0))
        draw_hat(l, "pompom", color, trim)


# --- Clothes -------------------------------------------------------------------------------

# Buttoned up to the neck; the rest are open further down.
CLOSED = {"tie", "bow_tie", "uniform", "bow_blouse", "ruffle", "lace", "track", "puffer", "turtle", "mock"}
VEES = {"shirt", "plaid", "blazer", "vee", "vest", "trench", "wrap", "sailor", "biker", "fur"}


def draw_body(l, style="crew", nw=43.0, sw=122.0, drop=0.0, cx=CX + 1, color=WHITE, trim=None, deep=None, inside=None, over=()):
    """nw: half of the neck's width, the same as the letter's neck; sw: half of the
    shoulders'; drop: how much lower the shoulders are; deep: how far down the
    opening comes; trim: the colour of the tie, the band or the pattern; inside:
    what is worn under a jacket."""
    start = 197.0 + drop * 0.4
    depth = deep or (27.0 if style in CLOSED else 46.0)
    low = start + depth
    dark = color in (INK, DARK)
    line = GREY if dark else INK
    soft = GREY if color == WHITE else WHITE
    trim = trim or soft
    trim_line = GREY if trim in (INK, DARK) else INK

    def at(points):
        return [(cx + x, y) for x, y in points]

    def sides(points):
        return at(points), at(mirror(points))

    if style in ("blazer", "jacket", "denim", "biker", "trench", "uniform", "fur"):
        slope = corners(l.shaken([(nw, start), (nw + 9, start + 5), (sw * 0.86, start + 18 + drop * 0.6), (sw * 0.97, start + 31 + drop * 0.6), (sw * 1.04, 330)], 0.8), 8)
    else:
        slope = smooth(l.shaken([(nw, start), (nw + 14, start + 8), (sw * 0.72, 214 + drop), (sw * 0.93, 229 + drop), (sw * 1.02, 252 + drop), (sw * 1.07, 330)], 0.8))
    if style in VEES:
        hole = corners([(-nw, start), (-nw * 0.8, start + depth * 0.42), (0, low), (nw * 0.8, start + depth * 0.42), (nw, start)], 5)
    else:
        hole = smooth([(-nw, start), (-nw * 0.93, start + depth * 0.43), (-nw * 0.52, start + depth * 0.86), (0, low), (nw * 0.52, start + depth * 0.86), (nw * 0.93, start + depth * 0.43), (nw, start)])
    outline = at(mirror(slope)[::-1]) + at(hole) + at(slope)
    l.fill(outline, color)

    def ring(offset, width, tone=None):
        """A line around the opening, `offset` below it."""
        k = 1 + offset / max(nw, depth)
        l.ink(at([(x * k, start + (y - start) * k + offset * 0.1) for x, y in hole]), width, (0.04, 0.04), tone or line)

    with l.within(outline):
        if color == WHITE and style in ("crew", "tee", "cardigan", "overalls", "tank", "vee", "suspenders", "apron"):
            l.fill(smooth(at([(-nw - 5, start + 5), (-nw * 0.86, low - 13), (-nw * 0.2, low + 4), (nw * 0.55, low + 1), (4, low + 13), (-nw * 0.75, low + 5), (-nw - 7, low - 18)]), True), GREY)
            l.fill(corners(at([(-10, low + 13), (nw, low + 12), (sw * 0.62, low + 30), (sw * 0.7, 316), (nw * 0.6, 316)]), 9, True), GREY)
        _draw_pattern(l, style, at, nw, sw, start, low, drop, color, line, trim, ring)
        for arm in sides([(sw * 0.8, 258 + drop), (sw * 0.78, 283), (sw * 0.8, 316)]):
            l.line(arm, 2.0, (0.4, 0), line, dry=0.1)
    l.ink(outline, 2.8)

    def wings(points, fill=None, width=2.4, radius=2.5):
        for side in sides(points):
            l.shape(corners(side, radius, True), fill or color, width)

    def open_collar(fill=None):
        wings([(nw - 1, start - 9), (nw + 7, start - 4), (nw + 15, start + 24), (nw * 0.52, start + 29), (2, low + 2), (nw * 0.77, start + depth * 0.36)], fill)

    def closed_collar(fill=None):
        wings([(nw, start - 9), (nw + 8, start - 2), (nw * 0.52 + 8, start + 40), (1.2, low + 1), (nw * 0.55, start + depth * 0.7), (nw * 0.92, start + 7)], fill)

    def placket(top, buttons=True):
        l.ink(at([(2, top), (2.4, 270), (2, 318)]), 2.1, color=line)
        if buttons:
            for y in range(int(top) + 14, 316, 21):
                l.dot(cx + 7, y, 1.8, color=line)

    def standing(rise, fall, fill=None):
        """A collar around the neck."""
        path = smooth(at([(-nw - 3, start + 15), (-nw - 2, start - rise), (-nw * 0.5, start + 5), (0, start + 10), (nw * 0.5, start + 5), (nw + 2, start - rise), (nw + 3, start + 15), (nw * 0.55, start + fall - 4), (0, start + fall), (-nw * 0.55, start + fall - 4)]), True)
        l.shape(path, fill or color, 2.6)
        return path

    if style in ("shirt", "plaid"):
        open_collar()
        placket(low + 3)
    elif style == "tie":
        placket(low + 6, False)
        blade = at([(-5, low + 11), (6, low + 11), (12, 318), (-11, 318)])
        l.shape(blade, trim, 2.2)
        with l.within(blade):
            for y in range(int(low) + 16, 330, 12):
                l.ink(at([(-14, y + 7), (15, y - 7)]), 2.6, color=trim_line)
        closed_collar()
        l.shape(corners(at([(-7, low), (8, low), (5, low + 12), (-4, low + 12)]), 2, True), trim, 2.2)
    elif style == "bow_tie":
        placket(low + 6)
        closed_collar()
        for side in sides([(1, low + 5), (17, low - 3), (19, low + 13)]):
            l.shape(corners(side, 4, True), trim, 2.2)
        l.shape(corners(at([(-4, low), (5, low), (5, low + 9), (-4, low + 9)]), 2, True), trim, 2.0)
    elif style in ("blazer", "trench"):
        under = inside or "shirt"
        shirt = at([(-nw * 0.78, start + depth * 0.3), (0, low), (nw * 0.78, start + depth * 0.3), (nw * 0.8, 274), (0, 320), (-nw * 0.8, 274)])
        l.shape(shirt, {"dark": DARK, "grey": GREY}.get(under, WHITE), 2.0)
        if under == "tie":
            blade = at([(-5, low - 1), (6, low - 1), (11, 318), (-10, 318)])
            l.shape(blade, trim, 2.0)
            with l.within(blade):
                for y in range(int(low) + 6, 330, 12):
                    l.ink(at([(-14, y + 7), (15, y - 7)]), 2.4, color=trim_line)
        if under in ("tie", "shirt"):
            wings([(nw - 2, start - 10), (nw + 3, start - 3), (nw * 0.66, start + 34), (1.5, low + 1), (nw * 0.77, start + depth * 0.36)], WHITE, 2.1)
        broad = 9 if style == "trench" else 0
        wings([(nw - 1, start - 6), (nw + 10, start + 1), (nw + 19 + broad, start + 30), (nw + 9 + broad, start + 36), (nw + 17 + broad, start + 46), (4, 320), (nw * 0.46, start + 64), (nw * 0.8, start + 24)], None, 2.5)
        if style == "trench":
            for side in sides([(nw + 38, start + 12 + drop * 0.5), (sw * 0.86, start + 20 + drop * 0.6), (sw * 0.86, start + 28 + drop * 0.6), (nw + 38, start + 20 + drop * 0.5)]):
                l.shape(corners(side, 2, True), color, 2.0)
    elif style in ("jacket", "denim", "biker"):
        shirt = at([(-nw * 0.8, start + depth * 0.5), (-nw * 0.5, low - 6), (0, low), (nw * 0.5, low - 6), (nw * 0.8, start + depth * 0.5), (nw * 0.5, 320), (-nw * 0.42, 320)])
        if style != "biker":
            l.shape(shirt, {"white": WHITE, "grey": GREY}.get(inside, INK), 2.2)
        else:
            l.shape(at([(-nw * 0.8, start + depth * 0.36), (0, low), (nw * 0.8, start + depth * 0.36), (nw * 0.7, 320), (-nw * 0.5, 320)]), WHITE, 2.2)
        if style == "biker":
            wings([(nw - 1, start - 6), (nw + 9, start), (nw + 27, start + 26), (nw + 12, start + 40), (nw * 0.72, 300), (nw * 0.6, start + 44), (nw * 0.85, start + 20)], None, 2.5)
            for side in sides([(nw + 11, start + 7), (nw + 21, start + 25), (nw + 11, start + 34)]):
                l.ink(side, 1.6, color=line)
            for sign in (1, -1):
                l.dot(cx + sign * (nw + 19), start + 25, 1.8, color=line)
        else:
            wings([(nw - 1, start - 10), (nw + 7, start - 6), (nw + 18, start + 27), (nw * 0.78, start + 22), (nw * 0.62, start + 36), (nw * 0.8, start + 12)], None, 2.4)
            for side in sides([(nw * 0.62, start + 34), (nw * 0.5, 262), (nw * 0.48, 320)]):
                l.ink(side, 2.5)
            if style == "denim":
                for side in sides([(nw * 0.62 + 8, start + 32), (nw * 0.5 + 8, 262), (nw * 0.48 + 8, 320)]):
                    l.ink(side, 1.4, color=line, dry=0.35)
                for side in sides([(nw + 14, start + 33), (sw * 0.6, start + 37 + drop * 0.6), (sw * 0.9, start + 34 + drop * 0.6)]):
                    l.ink(smooth(side), 1.8, color=line)
                    l.ink([(x, y + 3.5) for x, y in smooth(side)], 1.2, color=line, dry=0.35)
    elif style == "hoodie":
        for side in sides([(nw - 1, start - 7), (nw + 14, start - 4), (nw + 21, start + 20), (nw * 0.72, low + 11), (2, low + 14), (nw * 0.5, low - 5), (nw * 0.95, start + 19)]):
            l.shape(smooth(side, True), color, 2.6)
        for sign in (1, -1):
            l.ink(at([(sign * 12, low + 11), (sign * 14, low + 32), (sign * 12, low + 52)]), 2.6, color=line)
    elif style == "turtle":
        path = standing(10, 36)
        with l.within(path):
            for i in range(-6, 7):
                l.ink(at([(i * nw * 0.15, start - 6), (i * nw * 0.14, start + 38)]), 1.4, color=line, dry=0.15)
    elif style == "mock":
        standing(6, 25)
    elif style == "puffer":
        standing(14, 32)
        l.ink(smooth(at([(-nw - 1, start + 1), (0, start + 20), (nw + 1, start + 1)])), 1.8, color=line)
        l.ink(at([(0, start + 11), (1, 318)]), 2.6, color=line)
    elif style == "track":
        standing(9, 27, trim)
        l.ink(at([(0, start + 11), (1, 318)]), 2.4, color=line)
        l.shape(corners(at([(-2.4, low + 6), (3.4, low + 6), (3.4, low + 16), (-2.4, low + 16)]), 2, True), WHITE, 1.6)
    elif style == "uniform":
        placket(low + 2, False)
        standing(8, 26, trim)
        l.ink(at([(0, start + 10), (0, start + 26)]), 2.0)
        for y in range(int(low) + 8, 316, 18):
            l.shape(smooth(at([(math.cos(a) * 3.4, y + math.sin(a) * 3.4) for a in (0, 1.05, 2.1, 3.14, 4.2, 5.24)]), True), GREY if color != GREY else WHITE, 1.5)
        for side in sides([(nw + 30, start + 9 + drop * 0.4), (sw * 0.9, start + 19 + drop * 0.6), (sw * 0.93, start + 28 + drop * 0.6), (nw + 28, start + 19 + drop * 0.4)]):
            l.shape(corners(side, 3, True), trim, 2.0)
    elif style == "pan":
        for side in sides([(nw - 1, start - 4), (nw + 13, start + 9), (nw + 8, low - 5), (nw * 0.5, low + 12), (3, low + 8), (2, low), (nw * 0.6, low - 8)]):
            l.shape(smooth(side, True), trim, 2.4)
        l.dot(cx + 0.5, low + 14, 2.0, color=line)
    elif style == "sailor":
        wings([(nw - 1, start - 5), (nw + 13, start + 4), (nw + 25, start + 34), (nw * 0.6, start + 52), (3, low + 12), (2, low), (nw * 0.78, start + depth * 0.38)], trim, 2.4, 4)
        for side in sides([(nw + 7, start + 5), (nw + 18, start + 31), (nw * 0.62, start + 45), (5, low + 6)]):
            l.ink(corners(side, 4), 1.7, color=trim_line)
        for side in sides([(1, low + 9), (13, low + 15), (10, low + 38), (3, low + 34)]):
            l.shape(corners(side, 3, True), INK, 1.8)
    elif style == "bow_blouse":
        path = standing(5, 24, trim)
        placket(low + 10)
        for side in sides([(1, low + 3), (12, low - 9), (28, low - 5), (27, low + 9), (12, low + 10)]):
            l.shape(smooth(side, True), trim, 2.4)
        for side in sides([(2, low + 5), (9, low + 9), (17, low + 42), (6, low + 44)]):
            l.shape(corners(side, 3, True), trim, 2.2)
        l.shape(corners(at([(-5, low - 3), (6, low - 3), (6, low + 9), (-5, low + 9)]), 3, True), trim, 2.0)
    elif style == "ruffle":
        for k, (wide, y) in enumerate(((nw * 0.62, low + 40), (nw * 0.58, low + 22), (nw * 0.72, low + 4))):
            path = at([(-wide, y - 14), (wide, y - 14)])
            hem = edge(at([(wide + 3, y), (0, y + 7), (-wide - 3, y)]), "curls", l.rng, 0.75)
            l.shape(path + hem, trim, 2.0)
            for i in range(-3, 4):
                l.hair(at([(i * wide * 0.2, y - 9), (i * wide * 0.27, y + 3)]), 1.4, trim_line)
        frill = edge(smooth(at([(nw + 7, start - 1), (nw * 0.7, start + 24), (0, start + 34), (-nw * 0.7, start + 24), (-nw - 7, start - 1)])), "curls", l.rng, 0.6)
        l.shape(smooth(at([(-nw - 1, start - 9), (-nw * 0.55, start + 10), (0, start + 18), (nw * 0.55, start + 10), (nw + 1, start - 9)])) + frill, trim, 2.2)
    elif style == "lace":
        placket(low + 14)
        inner = smooth(at([(-nw, start - 5), (-nw * 0.6, start + 18), (0, low), (nw * 0.6, start + 18), (nw, start - 5)]))
        path = inner + edge(smooth(at([(nw + 17, start + 8), (nw * 0.85, start + 38), (2, low + 21), (-nw * 0.85, start + 38), (-nw - 17, start + 8)])), "curls", l.rng, 0.62)
        l.shape(path, trim, 2.2)
        for i in range(13):
            a = (i + 0.5) / 13 * math.pi
            l.dot(cx - math.cos(a) * (nw + 6), start + 4 + math.sin(a) * (depth + 7), 1.6, color=trim_line)
        l.shape(smooth(at([(math.cos(a) * 5.5, low + 5 + math.sin(a) * 4.6) for a in (0, 1.05, 2.1, 3.14, 4.2, 5.24)]), True), GREY if trim != GREY else WHITE, 2.0)
    elif style == "wrap":
        l.shape(corners(at([(-nw - 1, start - 4), (-nw - 10, start + 2), (nw * 0.5, 318), (nw * 0.9, 318), (0, low), (-nw * 0.8, start + depth * 0.4)]), 3, True), trim, 2.3)
        l.shape(corners(at([(nw + 1, start - 4), (nw + 10, start + 2), (-nw * 0.5, 318), (-nw * 0.9, 318), (0, low), (nw * 0.8, start + depth * 0.4)]), 3, True), trim, 2.3)
    elif style == "fur":
        for sign in (1, -1):
            roll = [(sign * x, y) for x, y in ((nw - 2, start - 10), (nw + 15, start - 7), (nw + 29, start + 20), (nw + 14, start + 47), (6, 296), (2, low + 6), (nw * 0.72, start + 24))]
            path = edge(corners(at(roll if sign < 0 else roll[::-1]), 8, True), "tufts", l.rng, 0.85)
            l.shape(path, trim, 2.3)
            with l.within(path):
                for _ in range(20):
                    x, y = l.rng.uniform(4, nw + 26), l.rng.uniform(start - 4, start + 80)
                    l.hair(at([(sign * x, y), (sign * (x + 2), y + 7)]), 1.4, trim_line)
    elif style == "cardigan":
        for sign in (1, -1):
            l.ink(corners(at([(sign * (nw + 7), start + 4), (sign * nw * 0.86, low - 10), (sign * 9, low + 24), (sign * 6, 318)]), 12), 2.4, color=line)
            l.ink(corners(at([(sign * (nw + 14), start + 7), (sign * (nw * 0.86 + 7), low - 6), (sign * 16, low + 28), (sign * 13, 318)]), 12), 1.7, color=line, dry=0.12)
        for y in (low + 34, low + 54, low + 74):
            l.dot(cx + 0.5, y, 2.2, color=line)
    elif style == "vest":
        # The shirt in its opening, then the knitted band.
        front = [(nw + 8, start + 8), (nw * 0.74, low), (1, low + 26)]
        l.fill(corners(at(front + mirror(front)[::-1] + [(-nw, start), (nw, start)]), 6, True) + at(hole), WHITE)
        l.fill(at(hole), CLEAR)
        for sign in (1, -1):
            l.ink(corners(at([(sign * x, y) for x, y in front]), 8), 2.4, color=line)
            l.ink(corners(at([(sign * (nw + 15), start + 11), (sign * (nw * 0.74 + 6), low + 4), (sign * 1, low + 34)]), 8), 1.7, color=line)
        l.ink(at([(1, low), (1, low + 25)]), 1.9)
        open_collar(WHITE)
    for item in over:
        _draw_over(l, item, at, sides, nw, sw, start, low, drop, trim, trim_line)


def _draw_pattern(l, style, at, nw, sw, start, low, drop, color, line, trim, ring):
    """What is knitted, woven or sewn into the cloth."""
    rng = l.rng
    if style == "tee":
        ring(5, 1.7)
    elif style == "ribbed":
        for i in range(-13, 14):
            x = i * sw * 0.078
            l.ink(at([(x * 0.94, start), (x, 270), (x * 1.02, 318)]), 1.4, color=line, dry=0.3)
        k = 1.26
        band = [(-nw * k, start + 1), (-nw * 0.9 * k, start + (low - start) * 0.5), (-nw * 0.5 * k, low + 2), (0, low + 10), (nw * 0.5 * k, low + 2), (nw * 0.9 * k, start + (low - start) * 0.5), (nw * k, start + 1)]
        l.fill(smooth(at(band)) + at([(nw, start - 4), (-nw, start - 4)]), color)
        l.ink(smooth(at(band)), 2.1, color=line)
        for i in range(-7, 8):
            a = i / 7 * 1.35
            l.ink(at([(math.sin(a) * nw * 0.98, low - (1 - math.cos(a)) * (low - start)), (math.sin(a) * nw * 1.2, low + 8 - (1 - math.cos(a)) * (low - start + 4))]), 1.3, color=line)
    elif style in ("stripes", "stripes_wide"):
        step, width = (12, 3.4) if style == "stripes" else (22, 10)
        for y in range(int(start) + 12, 330, step):
            l.ink(smooth(at([(-sw * 1.1, y + 15 + drop * 0.5), (-sw * 0.5, y + 4), (0, y + 1), (sw * 0.5, y + 4), (sw * 1.1, y + 15 + drop * 0.5)])), width, color=trim if trim != WHITE and color == WHITE else line)
        ring(5, 1.7)
    elif style == "yoke":
        ring(6, 1.8)
        for n, offset in enumerate((13, 24, 35)):
            k = 1 + offset / max(nw, low - start)
            path = evenly(smooth(at([(math.sin(a) * nw * 1.02 * k, start + (low - start) * math.cos(a) * k) for a in [i * 0.17 - 1.53 for i in range(19)]])), 29)
            if n == 1:
                for x, y in path:
                    l.ink([(x - 2.6, y - 2.6), (x + 2.6, y + 2.6)], 1.5, color=line)
                    l.ink([(x + 2.6, y - 2.6), (x - 2.6, y + 2.6)], 1.5, color=line)
            else:
                l.ink([(x, y + (3 if i % 2 else -3)) for i, (x, y) in enumerate(path)], 1.9, color=line)
    elif style == "plaid":
        for i in range(-5, 6):
            l.ink(at([(i * 23, start - 4), (i * 24, 318)]), 6.5, color=trim)
        for y in range(int(start) + 8, 330, 23):
            l.ink(smooth(at([(-sw, y + 11), (0, y), (sw, y + 11)])), 6.5, color=trim)
        for i in range(-5, 6):
            l.ink(at([(i * 23 + 7, start - 4), (i * 24 + 7, 318)]), 1.3, color=line)
        for y in range(int(start) + 15, 330, 23):
            l.ink(smooth(at([(-sw, y + 11), (0, y), (sw, y + 11)])), 1.3, color=line)
    elif style == "dots":
        for row in range(9):
            for i in range(-9, 10):
                l.dot(at([(i * 14 + (row % 2) * 7, 0)])[0][0], start + 6 + row * 13 + abs(i) * 1.4, 2.5, color=trim)
        ring(5, 1.7)
    elif style == "knit":
        for x in (-0.78, -0.5, 0.5, 0.78):
            path = evenly(at([(x * sw * 0.96, start + 8), (x * sw, 318)]), 16)
            for phase in (0, math.pi):
                l.ink(smooth([(px + math.sin(i * 1.05 + phase) * 4.2, py) for i, (px, py) in enumerate(path)]), 1.6, color=line)
        for _ in range(70):
            x, y = rng.uniform(-sw, sw), rng.uniform(start + 4, 312)
            if min(abs(abs(x) / sw - v) for v in (0.5, 0.78)) > 0.07:
                l.dot(at([(x, y)])[0][0], y, 0.9, color=line)
        ring(6, 1.9)
    elif style == "puffer":
        for y in range(int(start) + 20, 340, 15):
            l.ink(smooth(at([(-sw * 1.08, y + 20 + drop * 0.5), (-sw * 0.55, y + 6), (0, y + 2), (sw * 0.55, y + 6), (sw * 1.08, y + 20 + drop * 0.5)])), 2.0, color=line)
    elif style == "track":
        for sign in (1, -1):
            for off in (0, 5.5):
                l.ink(smooth(at([(sign * (nw + 10), start + 8 + off), (sign * sw * 0.7, start + 21 + drop * 0.8 + off), (sign * (sw * 0.9 - off), start + 36 + drop + off), (sign * (sw * 0.96 - off), 318)])), 2.6, color=line)
    elif style in ("overalls", "suspenders", "apron", "tank"):
        ring(5, 1.7)
        width = {"overalls": 15, "suspenders": 7, "apron": 9, "tank": 12}[style]
        for sign in (1, -1):
            end = 320 if style == "suspenders" else 276
            strap = at([(sign * (nw + 7), start - 2), (sign * (nw + 7 + width), start + 4), (sign * (nw + 2 + width * 0.6), end), (sign * (nw + 2 - width * 0.4), end)])
            l.shape(strap, trim, 2.1)
            if style == "overalls":
                l.dot(strap[2][0] - sign * width * 0.5, 264, 2.8)
        if style in ("overalls", "apron", "tank"):
            l.shape(at([(-nw - 10, 262), (nw + 10, 262), (nw + 20, 320), (-nw - 20, 320)]), trim, 2.3)
    elif style == "raglan":
        for sign in (1, -1):
            sleeve = smooth(at([(sign * (nw + 1), start - 2), (sign * (nw + 14), start + 28), (sign * sw * 0.72, 316)])) + at([(sign * 140, 316), (sign * 140, start - 6)])
            l.fill(sleeve, trim)
            l.ink(sleeve[:-2], 2.1, color=line)
        ring(5, 1.9)


def _draw_over(l, item, at, sides, nw, sw, start, low, drop, trim, trim_line):
    """What is worn over the clothes."""
    if item == "beads":
        for i in range(-7, 8):
            t = i / 7
            x, y = t * nw * 0.96, low + 3 - (low - start - 6) * abs(t) ** 2.2
            l.dot(*at([(x, y)])[0], 3.3)
            l.dot(*at([(x, y)])[0], 2.0, color=WHITE)
    elif item == "pendant":
        l.ink(smooth(at([(-nw * 0.95, start + 6), (-nw * 0.55, low - 12), (0, low + 2), (nw * 0.55, low - 12), (nw * 0.95, start + 6)])), 1.6)
        y = low + 7
        l.shape(corners(at([(0, y - 6), (5, y), (0, y + 8), (-5, y)]), 2, True), GREY, 1.8)
    elif item == "scarf":
        path = smooth(at(l.shaken([(-nw - 10, start + 3), (-nw - 1, start - 11), (-nw * 0.5, start + 5), (0, start + 11), (nw * 0.5, start + 5), (nw + 1, start - 11), (nw + 10, start + 3), (nw * 0.7, start + 32), (0, start + 41), (-nw * 0.7, start + 32)], 0.8)), True)
        tail = corners(at([(6, start + 33), (28, start + 29), (33, 288), (11, 291)]), 5, True)
        l.shape(tail, trim, 2.5)
        for i in range(5):
            l.ink(at([(13 + i * 4.4, 289), (14 + i * 4.4, 298)]), 1.6)
        l.shape(path, trim, 2.5)
        with l.within(path):
            for dy in (9, 20):
                l.hair(at([(-nw, start - 6 + dy), (0, start + 9 + dy), (nw, start - 6 + dy)]), 2.0, trim_line)
    elif item == "kerchief":
        l.shape(smooth(at([(-nw - 5, start + 3), (-nw, start - 7), (0, start + 14), (nw, start - 7), (nw + 5, start + 3), (nw * 0.5, start + 25), (0, start + 31), (-nw * 0.5, start + 25)]), True), trim, 2.3)
        for side in sides([(1, start + 28), (15, start + 33), (19, start + 56), (5, start + 47)]):
            l.shape(corners(side, 3, True), trim, 2.2)
        l.shape(corners(at([(-6, start + 23), (6, start + 23), (6, start + 34), (-6, start + 34)]), 3, True), trim, 2.0)
    elif item == "headphones":
        for sign in (1, -1):
            l.ink(smooth(at([(sign * (nw + 9), start + 24), (sign * (nw + 9), start + 2), (sign * (nw - 1), start - 9)])), 5.0)
            l.shape(corners(at([(sign * x, y) for x, y in ((nw - 4, start + 16), (nw + 15, start + 12), (nw + 19, start + 38), (nw + 1, start + 42))]), 6, True), trim, 2.5)
    elif item == "backpack":
        for side in sides([(nw + 15, start + 5), (nw + 31, start + 9 + drop * 0.3), (nw + 27, 318), (nw + 11, 318)]):
            l.shape(corners(side, 3, True), trim, 2.3)
            a, b = side[0], side[3]
            l.ink([(a[0] + (side[1][0] - a[0]) * 0.22, a[1] + 6), (b[0] + (side[2][0] - b[0]) * 0.22, b[1])], 1.3, color=trim_line, dry=0.35)
    elif item == "shawl":
        for sign in (-1, 1):
            band = [(sign * x, y) for x, y in ((nw - 2, start - 9), (nw + 22, start + 1), (nw + 34, start + 26), (-4, start + 86), (-22, start + 68), (nw * 0.6, start + 38))]
            path = corners(at(l.shaken(band, 0.8)), 7, True)
            l.shape(path, trim, 2.4)
            with l.within(path):
                for i in range(10):
                    l.ink(at([(sign * (nw + 36 - i * 11), start - 6 + i * 6), (sign * (nw + 8 - i * 11), start + 22 + i * 6)]), 1.4, color=trim_line, dry=0.25)
        l.shape(smooth(at([(math.cos(a) * 6, start + 61 + math.sin(a) * 6) for a in (0, 1.05, 2.1, 3.14, 4.2, 5.24)]), True), WHITE if trim != WHITE else GREY, 2.0)
    elif item == "brooch":
        l.shape(smooth(at([(nw + 14 + math.cos(a) * 5, start + 27 + math.sin(a) * 5) for a in (0, 1.05, 2.1, 3.14, 4.2, 5.24)]), True), GREY, 2.0)
        l.dot(*at([(nw + 14, start + 27)])[0], 1.6)
