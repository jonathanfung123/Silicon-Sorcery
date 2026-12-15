"""The forest's slimes and what they drop: sprites/monsters/slime_small.png, slime_spitter.png,
slime_king.png and sprites/slime_glob.png. Standard library only; run from the project folder:

    python3 tools/slime_sprites.py                 # writes the sprites
    python3 tools/slime_sprites.py --preview DIR   # and enlarged copies in DIR to look at

Each slime is a teardrop of jelly in the style of the reference: a black outline, a light
rim just inside it, a mid-toned body with a darker patch low on the right, a cream streak
of shine, and one big eye. Hops and hits are done in slimes.lua by squashing the picture, so
each is one frame.
"""

import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import png

CLEAR = (0, 0, 0, 0)


def hexc(h, a=255):
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)


class Canvas:
    def __init__(self, w, h):
        self.w, self.h = w, h
        self.px = [[CLEAR] * w for _ in range(h)]

    def put(self, x, y, c):
        if 0 <= x < self.w and 0 <= y < self.h:
            self.px[y][x] = c

    def get(self, x, y):
        return self.px[y][x] if 0 <= x < self.w and 0 <= y < self.h else CLEAR

    def ellipse(self, cx, cy, rx, ry, c):
        for y in range(int(cy - ry) - 1, int(cy + ry) + 2):
            for x in range(int(cx - rx) - 1, int(cx + rx) + 2):
                if ((x + 0.5 - cx) / rx) ** 2 + ((y + 0.5 - cy) / ry) ** 2 <= 1:
                    self.put(x, y, c)

    def save(self, path):
        png.write(path, self.w, self.h, self.px)


BLACK = hexc("0d0d12")
CREAM = hexc("f6f1d6")
EYE_RING, EYE_RED, EYE_AMBER, EYE_SLIT = hexc("7a2540"), hexc("d0384e"), hexc("f2a52e"), hexc("140a10")


def drop_mask(cw, ch, aw, ah, tip=1.2, lean=0.0):
    """The teardrop curve, x = sin(a) * sin(a / 2) ** tip, y = cos(a): round at the bottom,
    drawn up to a point (a larger `tip` is sharper). The very base is cut flat. `lean` bends
    the point sideways, in pixels."""
    top = ch - ah
    cx = cw / 2
    peak = max(math.sin(a / 200) * math.sin(a / 400) ** tip for a in range(1, 628 // 2 * 2))
    mask = set()
    for y in range(top, ch):
        u = (y + 0.5 - top) / ah                  # 0 at the point, 1 at the base
        angle = math.acos(1 - 2 * min(u * 0.94, 1))       # stops short of the curve's closing point
        hw = aw / 2 * math.sin(angle) * math.sin(angle / 2) ** tip / peak
        hw = max(hw, 1.1 if tip < 1.5 else 0.5)       # a rounded nub, not a needle
        if y == ch - 1:
            hw = max(hw, aw / 2 * 0.5)
        off = lean * (1 - u) ** 2
        for x in range(cw):
            if abs(x + 0.5 - cx - off) <= hw:
                mask.add((x, y))
    return mask


def drop(cw, ch, aw, ah, rim, mid, dark, eye_size, tip=1.2, lean=0.0, eye_at=(-0.08, 0.62)):
    cv = Canvas(cw, ch)
    outer = drop_mask(cw, ch - 0, aw, ah, tip, lean)
    # everything is drawn one pixel in from the edge of the picture's art, so the outline fits
    body = set()
    for (x, y) in outer:
        if all(((x + dx, y + dy) in outer) for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))) and y < ch - 1:
            body.add((x, y))
    cx = cw / 2
    top = ch - ah
    for (x, y) in body:
        cv.put(x, y, mid)
    # a darker patch low on the right, behind the eye
    sx, sy, sa, sb = cx + aw * 0.12, top + ah * 0.7, aw * 0.36, ah * 0.27
    for (x, y) in body:
        if ((x + 0.5 - sx) / sa) ** 2 + ((y + 0.5 - sy) / sb) ** 2 <= 1:
            cv.put(x, y, dark)
    # the light rim just inside the outline
    for (x, y) in body:
        if not all(((x + dx, y + dy) in body) for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))):
            cv.put(x, y, rim)
    # the outline
    for (x, y) in outer:
        if (x, y) not in body:
            cv.put(x, y, BLACK)
    for (x, y) in list(outer):
        for dx, dy in ((1, 0), (-1, 0), (0, -1)):
            n = (x + dx, y + dy)
            if n not in outer and 0 <= n[0] < cw and 0 <= n[1] < ch:
                cv.put(n[0], n[1], BLACK)
    # a streak of shine on the upper right, and a speck at the lower right
    hx, hy = int(cx + aw * 0.14), top + int(ah * 0.33)
    for i, (dx, dy) in enumerate(((0, 0), (1, 0), (1, 1), (2, 1), (2, 2), (0, 1), (3, 2))):
        if (hx + dx, hy + dy) in body:
            cv.put(hx + dx, hy + dy, CREAM)
    if (int(cx + aw * 0.3), top + int(ah * 0.9)) in body:
        cv.put(int(cx + aw * 0.3), top + int(ah * 0.9), CREAM)
    # the eye
    if eye_size:
        ex, ey = cx + eye_at[0] * aw, top + eye_at[1] * ah
        r = eye_size / 2
        for y in range(int(ey - r) - 1, int(ey + r) + 2):
            for x in range(int(ex - r) - 1, int(ex + r) + 2):
                d = math.hypot(x + 0.5 - ex, y + 0.5 - ey)
                if d > r:
                    continue
                if d > r - 1:
                    cv.put(x, y, BLACK)
                elif d > r - 2.2:
                    cv.put(x, y, EYE_RING)
                elif d > r * 0.5:
                    cv.put(x, y, EYE_AMBER if y + 0.5 < ey + r * 0.35 else EYE_RED)
                else:
                    cv.put(x, y, EYE_AMBER)
        slit = max(1, int(r * 0.45))
        for y in range(int(ey - r * 0.62), int(ey + r * 0.62) + 1):
            for x in range(int(ex - slit / 2 + 0.3), int(ex - slit / 2 + 0.3) + slit):
                cv.put(x, y, EYE_SLIT)
        cv.put(int(ex - r * 0.45), int(ey - r * 0.4), CREAM)
        cv.put(int(ex - r * 0.45), int(ey - r * 0.4) + 1, CREAM)
    return cv


def blob_mask(cw, ch, aw, ah, power=2.1, bulge=0.0, nub=0, sag=0.0):
    """A round, squat blob: a superellipse that sags at the base (`sag` flattens it) and can
    bulge to one side or have a small nub on top."""
    top = ch - ah
    cx = cw / 2
    mask = set()
    for y in range(top, ch):
        v = ((y + 0.5 - top) / ah) * 2 - 1              # -1 at the top, 1 at the base
        vv = abs(v) ** power
        if v > 0:
            vv = (abs(v) * (1 - sag)) ** power
        hw = aw / 2 * max(0.0, 1 - vv) ** (1 / power)
        off = bulge * math.sin((v + 1) * math.pi / 2)    # the middle leans to one side
        if y == ch - 1:
            hw = max(hw, aw / 2 * 0.62)
        for x in range(cw):
            if abs(x + 0.5 - cx - off) <= hw:
                mask.add((x, y))
    for dy in range(nub):                                # a small nub on top
        w = 1.4 + dy * 0.9
        for x in range(cw):
            if abs(x + 0.5 - cx) <= w:
                mask.add((x, top - nub + dy))
    return mask


def blob(cw, ch, aw, ah, rim, mid, dark, core, eye_size=9, eyes=1, nub=0, bulge=0.0, power=2.5,
         sag=0.12, eye_at=(-0.05, 0.5)):
    """A round slime: black outline, light rim, a mid-toned body that deepens into a dark
    center, cream shine and an eye (or two)."""
    outer = blob_mask(cw, ch, aw, ah, power, bulge, nub, sag)
    body = {(x, y) for (x, y) in outer
            if all((x + dx, y + dy) in outer for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))) and y < ch - 1}
    cv = Canvas(cw, ch)
    top = ch - ah
    cx = cw / 2
    ccx, ccy = cx + bulge * 0.4, top + ah * 0.58
    ra, rb = aw * 0.34, ah * 0.32
    for (x, y) in body:
        d = math.hypot((x + 0.5 - ccx) / ra, (y + 0.5 - ccy) / rb)
        cv.put(x, y, core if d < 0.55 else dark if d < 1.0 else mid)
    for (x, y) in body:                                  # the light rim
        if not all((x + dx, y + dy) in body for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))):
            cv.put(x, y, rim)
    for (x, y) in outer:
        if (x, y) not in body:
            cv.put(x, y, BLACK)
    for (x, y) in list(outer):
        for dx, dy in ((1, 0), (-1, 0), (0, -1)):
            n = (x + dx, y + dy)
            if n not in outer and 0 <= n[0] < cw and 0 <= n[1] < ch:
                cv.put(n[0], n[1], BLACK)
    # shine, up on the right as in the reference, and a speck low on the right
    hx, hy = int(cx + aw * 0.2), top + int(ah * 0.2)
    for dx, dy in ((0, 0), (1, 0), (2, 0), (0, 1), (1, 1), (-1, 1)):
        if (hx + dx, hy + dy) in body:
            cv.put(hx + dx, hy + dy, CREAM)
    if (int(cx + aw * 0.33), top + int(ah * 0.82)) in body:
        cv.put(int(cx + aw * 0.33), top + int(ah * 0.82), CREAM)
    # bubbles drifting in the dark center
    for bx, by in ((0.12, 0.6), (-0.2, 0.7), (0.0, 0.45)):
        px, py = int(ccx + bx * aw), int(ccy + (by - 0.58) * ah)
        if (px, py) in body:
            cv.put(px, py, mid)
    # the eye(s)
    for i in range(eyes):
        ex = cx + eye_at[0] * aw + (i - (eyes - 1) / 2) * (aw * 0.32 if eyes > 1 else 0)
        ey = top + eye_at[1] * ah
        r = eye_size / 2
        for y in range(int(ey - r) - 1, int(ey + r) + 2):
            for x in range(int(ex - r) - 1, int(ex + r) + 2):
                d = math.hypot(x + 0.5 - ex, y + 0.5 - ey)
                if d > r:
                    continue
                if d > r - 1:
                    cv.put(x, y, BLACK)
                elif d > r - 2.2 and r > 4.2:
                    cv.put(x, y, EYE_RING)
                elif d > r * 0.5:
                    cv.put(x, y, EYE_AMBER if y + 0.5 < ey + r * 0.35 else EYE_RED)
                else:
                    cv.put(x, y, EYE_AMBER)
        slit = max(1, int(r * 0.45))
        for y in range(int(ey - r * 0.62), int(ey + r * 0.62) + 1):
            for x in range(int(ex - slit / 2 + 0.3), int(ex - slit / 2 + 0.3) + slit):
                cv.put(x, y, EYE_SLIT)
        cv.put(int(ex - r * 0.45), int(ey - r * 0.4), CREAM)
    return cv


GREEN = (hexc("b7f090"), hexc("5fc23a"), hexc("3a9a32"), hexc("236b2c"))
YELLOW = (hexc("f4f59a"), hexc("cfd83a"), hexc("a4b52a"), hexc("6e7c1c"))
TEAL = (hexc("a9f0c9"), hexc("35b27a"), hexc("22875e"), hexc("145a46"))


def designs():
    """Round candidates for the small slime, to choose between."""
    return {
        "A_round": blob(32, 32, 28, 24, *GREEN, eye_size=9),
        "B_puddle": blob(32, 32, 30, 19, *GREEN, eye_size=8, power=2.0, sag=0.0, eye_at=(-0.06, 0.52)),
        "C_nub": blob(32, 32, 27, 24, *GREEN, eye_size=7, eyes=2, nub=3, bulge=1.2, power=2.2, eye_at=(0.0, 0.5)),
        "D_bean": blob(32, 32, 28, 22, *GREEN, eye_size=10, bulge=-1.6, power=2.3, eye_at=(-0.12, 0.5)),
    }


# The small slime, pixel for pixel from the reference the art follows (16 x 12).
# . clear, S slate rim, W white glint, G bright green, D dark green inside (the same green as
# the screenshot's background), N navy. The reference's dark flares at the base were its
# shadow, which slimes.lua draws on the ground instead, so it stays put when the slime hops.
SMALL = [
    "......SSSS......",
    "....SWWWWWGS....",
    "...SWWGGGGWWS...",
    "..SWWWWGGGGGWS..",
    "..SWGWWGGGGGWS..",
    ".SWGGGGGNGGNGWS.",
    ".SWGGDDDNDDNGWS.",
    ".NWGDDDDDDDDGWN.",
    ".NGGDDDDDDDDGGN.",
    "..NGGDDDDDDGGN..",
    "..NNNGGGGGGNNN..",
    "....NNNNNNNN....",
]
SMALL_COLORS = {
    "S": hexc("4d5b79"), "W": hexc("f7f7f7"), "G": hexc("5cb029"), "D": hexc("197b48"),
    "N": hexc("21253a"), "K": hexc("252525"),
}


def small():
    cv = Canvas(16, 12)
    for y, row in enumerate(SMALL):
        for x, ch in enumerate(row):
            if ch != ".":
                cv.put(x, y, SMALL_COLORS[ch])
    return cv


def spitter():
    # a sharper tip that leans over, and a smaller eye: it spits from the side
    return drop(32, 32, 24, 30, hexc("f4f59a"), hexc("cfd83a"), hexc("8a9a22"), 7, tip=1.0, lean=2.0,
                eye_at=(-0.04, 0.64))


def king():
    cv = drop(64, 64, 56, 56, hexc("a9f0c9"), hexc("35b27a"), hexc("1c6e52"), 22, tip=0.5, eye_at=(-0.06, 0.6))
    GOLD, GOLD_D, GEM = hexc("ffd23c"), hexc("b8801c"), hexc("ff4d6a")
    base = 64 - 56 + 3                            # sits on the top of the head
    for x in range(25, 40):
        cv.put(x, base, GOLD_D)
        cv.put(x, base - 1, GOLD)
    for tip in (25, 29, 32, 35, 39):
        for dy in range(2, 5):
            cv.put(tip, base - dy, GOLD)
            if dy < 4 and tip not in (25, 39):
                cv.put(tip + 1, base - dy, GOLD)
        cv.put(tip, base - 5, GOLD)
    cv.put(31, base, GEM); cv.put(32, base, GEM)
    return cv


def glob():
    return drop(16, 16, 11, 13, hexc("b7f090"), hexc("5fc23a"), hexc("2f8a2e"), 0)


def main():
    out = {
        "sprites/monsters/slime_small.png": small(),
        "sprites/monsters/slime_spitter.png": spitter(),
        "sprites/monsters/slime_king.png": king(),
        "sprites/slime_glob.png": glob(),
    }
    if "--designs" in sys.argv:       # candidates only, so nothing in the game changes
        folder = sys.argv[sys.argv.index("--designs") + 1]
        os.makedirs(folder, exist_ok=True)
        for name, cv in designs().items():
            w, h, px = png.scaled(cv.w, cv.h, cv.px, 12, (88, 96, 110, 255))
            png.write(os.path.join(folder, name + ".png"), w, h, px)
            cv.save(os.path.join(folder, name + "_1x.png"))
        return
    preview = None
    if "--preview" in sys.argv:
        preview = sys.argv[sys.argv.index("--preview") + 1]
        os.makedirs(preview, exist_ok=True)
    for path, cv in out.items():
        cv.save(path)
        if preview:
            w, h, px = png.scaled(cv.w, cv.h, cv.px, 8, (40, 52, 44, 255))
            png.write(os.path.join(preview, os.path.basename(path)), w, h, px)
        print("wrote", path)


main()
