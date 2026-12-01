"""The Hollow Warden's sheet: the forest's old guardian with a machine heart and a saw for
one hand, drawn with the forest trees' shapes and colors.

    python3 tools/warden_sheet.py                  # writes sprites/monsters/hollow_warden.png
    python3 tools/warden_sheet.py --preview DIR    # also writes an enlarged copy to DIR

One row of CELL_W x CELL_H cells in the order of FRAMES; warden.lua reads them by place.
The game draws him at 2, the trees' scale, with (ORIGIN) at his position.
"""

import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import png  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CELL_W, CELL_H = 160, 140
SHIFT_X, SHIFT_Y = 20, 16       # from the drawing's own grid (middle at x 60) to the cell
ORIGIN = (60 + SHIFT_X, 84 + SHIFT_Y)       # warden.lua draws with this at his position

# taken from the tree art
BARK, BARK_L, BARK_D, BARK_O = (170, 138, 96), (190, 164, 112), (118, 94, 70), (78, 66, 54)
DEEP = ((74, 128, 108), (104, 158, 126), (60, 108, 94), (38, 72, 66))     # base, light, shade, outline
LEAF = ((88, 148, 116), (122, 178, 134), (72, 126, 102), (46, 84, 72))
RED, RED_L, RED_D = (232, 64, 56), (255, 178, 150), (140, 36, 44)
STEEL, STEEL_L, STEEL_O = (122, 128, 140), (178, 186, 196), (58, 60, 74)


#
# Masks: sets of pixels, in the drawing's own grid
#

def ellipse(x0, y0, x1, y1):
    cx, cy, rx, ry = (x0 + x1) / 2, (y0 + y1) / 2, (x1 - x0) / 2 + 0.5, (y1 - y0) / 2 + 0.5
    return {(x, y) for y in range(math.floor(y0), math.ceil(y1) + 1)
            for x in range(math.floor(x0), math.ceil(x1) + 1)
            if ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2 <= 1}


def line(a, b):
    n = max(1, int(max(abs(b[0] - a[0]), abs(b[1] - a[1]))))
    return {(round(a[0] + (b[0] - a[0]) * i / n), round(a[1] + (b[1] - a[1]) * i / n)) for i in range(n + 1)}


def polygon(points):
    edges = list(zip(points, points[1:] + points[:1]))
    out = set()
    for a, b in edges:
        out |= line(a, b)
    ys = [p[1] for p in points]
    for y in range(math.floor(min(ys)), math.ceil(max(ys)) + 1):
        cross = sorted(a[0] + (y - a[1]) * (b[0] - a[0]) / (b[1] - a[1])
                       for a, b in edges if (a[1] <= y) != (b[1] <= y))
        for left, right in zip(cross[::2], cross[1::2]):
            out |= {(x, y) for x in range(math.ceil(left), math.floor(right) + 1)}
    return out


class Art:
    def __init__(self):
        self.pixels = [[(0, 0, 0, 0)] * CELL_W for _ in range(CELL_H)]

    def dot(self, x, y, color):
        x, y = int(x) + SHIFT_X, int(y) + SHIFT_Y
        if 0 <= x < CELL_W and 0 <= y < CELL_H:
            self.pixels[y][x] = color + (255,)

    def put(self, mask, color_at, outline=None):
        """Lays one shape on, colored per pixel, with its own colored outline."""
        if outline:
            for x, y in mask:
                for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    if (x + dx, y + dy) not in mask:
                        self.dot(x + dx, y + dy, outline)
        for x, y in sorted(mask, key=lambda p: (p[1], p[0])):
            self.dot(x, y, color_at(x, y))


#
# The parts
#

def wood(a, points, widths, grain=True, tones=(BARK, BARK_L, BARK_D, BARK_O)):
    """A limb tapering along `points`, lit from the left, with bark grain."""
    base, light, shade, edge = tones
    mask = set()
    for (p, q), (w0, w1) in zip(zip(points, points[1:]), zip(widths, widths[1:])):
        steps = int(math.dist(p, q)) * 2 + 1
        for i in range(steps + 1):
            t = i / steps
            x, y, r = p[0] + (q[0] - p[0]) * t, p[1] + (q[1] - p[1]) * t, (w0 + (w1 - w0) * t) / 2
            mask |= ellipse(x - r, y - r, x + r, y + r)

    def color(x, y):
        left = next((k for k in range(1, 5) if (x - k, y) not in mask), 9)
        right = next((k for k in range(1, 5) if (x + k, y) not in mask), 9)
        if right <= 2:
            return shade
        if left in (2, 3):
            return light
        if grain and x % 5 == 2 and (y + x * 7) % 17 < 9:
            return shade
        return base
    a.put(mask, color, edge)


def puff(a, cx, cy, rx, ry, tones):
    """One clump of leaves, as on the trees: scalloped, pale on top, dim and ragged below."""
    base, light, shade, edge = tones
    rng = random.Random(cx * 31 + cy)
    mask = ellipse(cx - rx, cy - ry, cx + rx, cy + ry)
    for k in range(12):
        t = k / 12 * 2 * math.pi
        x, y, r = cx + math.cos(t) * rx * .82, cy + math.sin(t) * ry * .82, max(2, min(rx, ry) * .27)
        mask |= ellipse(x - r, y - r, x + r, y + r)

    def color(x, y):
        u, v = (x - cx) / rx, (y - cy) / ry
        if (u + .15) ** 2 / .34 + (v + .38) ** 2 / .18 < 1:
            return light
        if v + u * u * .25 > .42 + rng.choice((0, 0, .2, -.08)):
            return shade
        return base
    a.put(mask, color, edge)


def heart(a, cx, cy, r):
    """The split trunk and the machine in it."""
    hole = polygon([(cx, cy - r * 2.1), (cx + r * .5, cy - r * 1.2), (cx + r * 1.4, cy - r * .4), (cx + r * 1.1, cy + r),
                    (cx + r * .2, cy + r * 2), (cx - r * .9, cy + r * 1.1), (cx - r * 1.4, cy - r * .3),
                    (cx - r * .5, cy - r * 1.1)])
    a.put(hole, lambda x, y: (52, 38, 40), BARK_O)
    for dx, dy in ((-2.2, -1.2), (2.2, -.8), (-1.8, 1.8), (1.9, 1.9)):
        wood(a, [(cx, cy), (cx + dx * r * .7, cy + dy * r * .4), (cx + dx * r, cy + dy * r)], [2, 2, 1.4], False,
             (STEEL, STEEL_L, STEEL, STEEL_O))
    k = r * .8

    def color(x, y):
        if (x - cx + 2) ** 2 + (y - cy + 2) ** 2 < r:
            return RED_L
        return RED_D if (x - cx) + (y - cy) > r * .6 else RED
    a.put(ellipse(cx - k, cy - k, cx + k, cy + k), color, STEEL_O)


def face(a, cx, cy, eyes=True):
    """A face grown into pale wood: a long mask with a brow ridge and two deep hollows."""
    m = polygon([(cx - 8, cy - 8), (cx - 3, cy - 11), (cx + 3, cy - 11), (cx + 8, cy - 8), (cx + 7, cy + 1),
                 (cx + 3, cy + 9), (cx, cy + 13), (cx - 3, cy + 9), (cx - 7, cy + 1)])
    pale, lit, dim = (206, 184, 134), (226, 208, 160), (170, 138, 96)
    a.put(m, lambda x, y: lit if x < cx - 2 and y < cy + 2 else dim if x > cx + 3 or y > cy + 7 else pale, BARK_O)
    for s in (-1, 1):
        if eyes:
            a.put(polygon([(cx + s * 2, cy - 2), (cx + s * 6, cy - 4), (cx + s * 5, cy + 1), (cx + s * 2, cy + 1)]),
                  lambda x, y: BARK_O)
            for dx in (3, 4):
                for dy in (-1, 0):
                    a.dot(cx + s * dx, cy + dy, RED)
        else:
            a.put(line((cx + s * 2, cy), (cx + s * 6, cy - 1)), lambda x, y: BARK_O)
        a.put(line((cx + s, cy - 4), (cx + s * 7, cy - 6)), lambda x, y: BARK_D)
    a.put(line((cx, cy - 9), (cx, cy + 3)), lambda x, y: dim)
    a.put(line((cx - 2, cy + 7), (cx + 2, cy + 7)), lambda x, y: BARK_O)


def antlers(a, base_y, spread, rise):
    for s in (-1, 1):
        def X(dx):
            return 60 + s * dx
        main = [(X(5), base_y), (X(spread * .45), base_y - rise * .35), (X(spread * .7), base_y - rise * .75),
                (X(spread * .65), base_y - rise)]
        wood(a, main, [6, 4.6, 3.2, 1.5], False)
        for start, mid, end, w in ((main[1], (spread * .75, rise * .3), (spread, rise * .55), 3.6),
                                   (main[2], (spread * .9, rise * .85), (spread * .97, rise * 1.02), 2.8),
                                   (main[1], (spread * .38, rise * .65), (spread * .3, rise * .86), 2.8)):
            wood(a, [start, (X(mid[0]), base_y - mid[1]), (X(end[0]), base_y - end[1])], [w, w * .7, 1.3], False)


def legs(a, hip, lift):
    """`lift`: how far the left and right foot are off the ground."""
    for s, up in zip((-1, 1), lift):
        def X(dx):
            return 60 + s * dx
        wood(a, [(X(7), hip), (X(13), hip + 16 - up), (X(12), 106 - up), (X(16), 111 - up)], [13, 9, 9, 11])
        for toe, y in ((27, 113), (20, 116), (8, 114)):
            wood(a, [(X(15), 108 - up), (X(toe), y - up)], [6, 1.5], False)


def hand_arm(a, shoulder, elbow, hand):
    """The left of the screen: a branch ending in twig fingers."""
    points = [shoulder, elbow, hand]
    wood(a, points, [10, 7, 8])
    # the fingers carry on the way the forearm points
    way = math.atan2(hand[1] - elbow[1], hand[0] - elbow[0])
    for turn, long in ((-.45, 13), (0, 16), (.5, 13)):
        mid = (hand[0] + math.cos(way + turn) * long * .55, hand[1] + math.sin(way + turn) * long * .55)
        end = (hand[0] + math.cos(way + turn * .6) * long, hand[1] + math.sin(way + turn * .6) * long)
        wood(a, [hand, mid, end], [4, 2.6, 1.2], False)


def saw_arm(a, shoulder, elbow, wrist, blade, spin=0.0):
    """The right of the screen: a branch ending in a rusty saw blade, roots clamped over it."""
    wood(a, [shoulder, elbow, wrist], [10, 7, 8])
    cx, cy, r = blade[0], blade[1], 17
    points = []                                     # hooked teeth, all leaning one way
    for i in range(14):
        t = i / 14 * 2 * math.pi + spin
        points.append((cx + math.cos(t) * r, cy + math.sin(t) * r))
        points.append((cx + math.cos(t + .34) * (r - 4), cy + math.sin(t + .34) * (r - 4)))

    def metal(x, y):
        u, v = x - cx, y - cy
        if math.hypot(u, v) > r - 4:
            return STEEL_L if u + v < 0 else STEEL
        if (x * 7 + y * 3) % 23 < 4 or (u > 3 and v > 2):
            return (150, 86, 58)
        return (196, 124, 76) if u + v < -9 else (174, 102, 64)
    a.put(polygon(points), metal, STEEL_O)
    a.put(ellipse(cx - 4, cy - 4, cx + 4, cy + 4), lambda x, y: STEEL_L if x + y < cx + cy - 2 else STEEL, STEEL_O)
    dx, dy = cx - wrist[0], cy - wrist[1]
    far = math.hypot(dx, dy) or 1
    dx, dy = dx / far, dy / far
    grip = (wrist[0] + dx * 8, wrist[1] + dy * 8)
    wood(a, [wrist, grip], [8, 5])
    for side in (-1, 1):
        mid = (wrist[0] + dx * 5 - dy * 6 * side, wrist[1] + dy * 5 + dx * 6 * side)
        end = (wrist[0] + dx * 10 - dy * 7 * side, wrist[1] + dy * 10 + dx * 7 * side)
        wood(a, [wrist, mid, end], [4, 2.6, 1.4], False)


def torso(a, top, bottom, wide, waist):
    m = polygon([(60 - wide, top), (60 - wide * .5, top - 5), (60 + wide * .5, top - 5), (60 + wide, top),
                 (60 + waist, bottom - 8), (60 + waist + 4, bottom + 3), (60 + 3, bottom - 2), (60, bottom + 5),
                 (60 - 3, bottom - 2), (60 - waist - 4, bottom + 3), (60 - waist, bottom - 8)])
    a.put(m, lambda x, y: BARK_D if x > 60 + waist * .55 or (x % 6 == 1 and (y + x * 5) % 19 < 11)
          else BARK_L if 60 - waist * .8 < x < 60 - waist * .4 else BARK, BARK_O)


#
# The poses
#

HAND = dict(shoulder=(43, 50), elbow=(29, 68), hand=(27, 87))
SAW = dict(shoulder=(77, 50), elbow=(91, 66), wrist=(93, 79), blade=(99, 95))


def standing(hand=HAND, saw=SAW, lift=(0, 0), bob=0, core=8, spin=0.0, antler=0, eyes=True):
    a = Art()

    def down(p):
        return (p[0], p[1] + bob)
    for x, y, rx, ry in ((60, 26, 27, 19), (34, 38, 21, 17), (86, 38, 21, 17), (27, 55, 16, 13), (93, 55, 16, 13)):
        puff(a, x, y + bob - antler // 2, rx, ry, DEEP)
    antlers(a, 36 + bob, 46, 31 + antler)
    legs(a, 78 + bob, lift)
    torso(a, 45 + bob, 80 + bob, 20, 12)
    heart(a, 60, 67 + bob, core)
    hand_arm(a, **{k: down(v) for k, v in hand.items()})
    saw_arm(a, spin=spin, **{k: down(v) for k, v in saw.items()})
    for s in (-1, 1):
        puff(a, 60 + s * 21, 50 + bob, 14, 11, LEAF)
    puff(a, 60, 46 + bob, 13, 9, DEEP)
    face(a, 60, 34 + bob, eyes)
    return a


def asleep():
    """Sat in the hollow looking like one more old tree, only his antler tips showing."""
    a = Art()
    antlers(a, 52, 50, 34)
    for s in (-1, 1):
        wood(a, [(60 + s * 8, 92), (60 + s * 18, 108), (60 + s * 32, 114)], [14, 9, 3])
    wood(a, [(60, 62), (60, 92), (60, 108)], [22, 24, 32])
    for x, y, rx, ry in ((60, 36, 28, 18), (35, 52, 22, 17), (85, 52, 22, 17), (45, 70, 22, 15),
                         (75, 70, 22, 15), (60, 56, 24, 18)):
        puff(a, x, y, rx, ry, DEEP)
    for x, y in ((44, 46), (78, 44)):
        puff(a, x, y, 13, 10, LEAF)
    # a hint of what is wrong with him
    for x, y in ((60, 92), (61, 92), (60, 93), (61, 93)):
        a.dot(x, y, RED_D)
    return a


FRAMES = [
    ("asleep", asleep),
    ("wake", lambda: standing(dict(shoulder=(43, 56), elbow=(33, 76), hand=(34, 96)),
                              dict(shoulder=(77, 56), elbow=(86, 74), wrist=(86, 86), blade=(90, 100)),
                              bob=8, core=5, antler=-6)),
    ("idle1", standing),
    ("idle2", lambda: standing(bob=1, core=7)),
    ("walk1", lambda: standing(lift=(7, 0), bob=1)),
    ("walk2", lambda: standing(lift=(0, 7), bob=1)),
    # Seed Volley: the hand drawn back, then flung forward
    ("aim", lambda: standing(hand=dict(shoulder=(43, 50), elbow=(20, 50), hand=(17, 30)), core=9)),
    ("throw", lambda: standing(hand=dict(shoulder=(43, 50), elbow=(34, 70), hand=(43, 88)), bob=2)),
    # Spore Burst: arms flung wide, heart flaring
    ("flare", lambda: standing(dict(shoulder=(43, 50), elbow=(24, 55), hand=(10, 62)),
                               dict(shoulder=(77, 50), elbow=(96, 55), wrist=(104, 62), blade=(112, 70)),
                               core=11, antler=3)),
    # Root Eruption and Call the Grove: both arms raised, antlers high
    ("raise", lambda: standing(dict(shoulder=(43, 50), elbow=(22, 40), hand=(19, 20)),
                               dict(shoulder=(77, 50), elbow=(98, 40), wrist=(101, 27), blade=(104, 13)),
                               core=10, antler=5)),
    # the sweep: wound back, then swung across in front
    ("wind", lambda: standing(saw=dict(shoulder=(77, 50), elbow=(100, 48), wrist=(106, 38), blade=(114, 26)),
                              spin=.15, core=9)),
    ("swing", lambda: standing(saw=dict(shoulder=(77, 50), elbow=(80, 76), wrist=(66, 88), blade=(50, 94)),
                               spin=.4, bob=3)),
]


def main():
    frames = [make().pixels for _, make in FRAMES]
    sheet = [sum((f[y] for f in frames), []) for y in range(CELL_H)]
    width = CELL_W * len(frames)
    png.write(os.path.join(ROOT, "sprites", "monsters", "hollow_warden.png"), width, CELL_H, sheet)
    if "--preview" in sys.argv:
        folder = sys.argv[sys.argv.index("--preview") + 1]
        rows = []
        for start in range(0, len(frames), 4):      # four to a row
            part = frames[start:start + 4]
            rows += [sum((f[y] for f in part), []) for y in range(CELL_H)]
        png.write(os.path.join(folder, "warden_frames.png"),
                  *png.scaled(CELL_W * 4, len(rows), rows, 2, (114, 178, 142, 255)))


if __name__ == "__main__":
    main()
