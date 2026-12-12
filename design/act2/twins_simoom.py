"""Three more takes on Simoom beside the one with sword and shield. Same style as
twins_chunky.py. `python3 twins_simoom.py` writes draft64/options_simoom.png."""
from PIL import Image, ImageDraw
import twins_chunky as T
import twins_options as O
from twins_chunky import (RUST, TAN, WHITE, GOLD, RED, DUNE, SLATE, ramp, balls, poly, garment, mirrored,
                          side, stroke, stamp, head, cloud, robe_points, lapels, belt, JACKAL, GRIP)

BLACK = ramp("77718f", "4d4866", "3b3652", "2e2942")
LINEN = ramp("f2e6c4", "d8c79c", "b29e74", "877452")
RAGS = ramp("5a4a3c", "4a3c34", "3e322e", "332a28")
LAPIS = ramp("6a8ad0", "46649f", "34497c", "26345c")

SKINS = {"l": TAN, "s": TAN, "d": TAN, "m": RUST}       # which of the head's inks are hide

def jackal(im, cx, top, skin=None):
    """The head with Sirocco's hard brow, in tan or another hide."""
    was = dict(T.INKS)
    if skin:
        T.INKS.update(l=skin[0], s=skin[1], d=skin[2], m=RED[2])
    head(im, JACKAL, cx, top)
    stamp(im, ["k..", "kkk", "AA."], cx - 6, top + 8)
    stamp(im, ["....k", ".kkkk", "kkAAk"], cx + 1, top + 8)
    T.INKS.clear()
    T.INKS.update(was)

def hold(im, weapon, x, y, s, skin=None):
    """A weapon in a fist; on the left side the weapon is mirrored too."""
    if s > 0:
        weapon(im, x, y)
    else:
        layer = Image.new("RGBA", im.size)
        weapon(layer, im.width - x, y)
        im.alpha_composite(layer.transpose(Image.FLIP_LEFT_RIGHT))
    was = dict(T.INKS)
    hide = skin or TAN
    T.INKS.update(l=hide[0], s=hide[1], d=hide[2])
    stamp(im, O.tan(GRIP), x - 5, y - 5, s < 0)
    T.INKS.clear()
    T.INKS.update(was)

def canvas():
    return Image.new("RGBA", (72, 76)), 36

# ------------------------------------------------------------------ things to hold

def sand_ball(im, cx, y, skin=None, grit=None):
    """A palm held out with sand turning over it; y the top of the palm."""
    hide = skin or TAN
    was = dict(T.INKS)
    T.INKS.update(l=hide[0], s=hide[1], d=hide[2])
    stamp(im, O.tan(T.PALM), cx - 27, y)
    T.INKS.clear()
    T.INKS.update(was)
    balls(im, [(cx - 22, y - 6, 5)], DUNE, shade=2)
    grit = grit or LINEN[0]
    for pts in ([(-29, -10), (-25, -13), (-19, -13)], [(-26, 0), (-19, 0), (-15, -3)], [(-24, -6), (-22, -8), (-20, -6)]):
        stroke(im, [(cx + x, y + dy) for x, dy in pts], grit)

def war_spear(im, x, y):
    O.shaft(im, x, y - 22, y + 13, RUST)
    poly(im, [(x - 1, y - 34), (x, y - 34), (x + 4, y - 26), (x + 1, y - 21), (x - 2, y - 21), (x - 5, y - 26)],
         WHITE, shade=2)
    poly(im, [(x - 3, y - 21), (x + 2, y - 21), (x + 2, y - 18), (x - 3, y - 18)], GOLD, shade=1)
    poly(im, [(x + 1, y - 18), (x + 7, y - 15), (x + 5, y - 13), (x + 8, y - 9), (x + 1, y - 13)], RED, shade=1)

def crook(im, x, y):
    """The king's crook, banded gold and blue."""
    m = T.mask(im.size, lambda d: (d.line([(x, y + 10), (x, y - 19), (x + 1, y - 23), (x + 4, y - 25),
                                           (x + 7, y - 23), (x + 8, y - 18)], fill=255, width=3),))
    T.outline(im, m)
    T.paint(im, m, GOLD, 1)
    for dy in (-18, -13, -8, 8):
        stroke(im, [(x - 1, y + dy), (x + 1, y + dy)], LAPIS[1])

def flail(im, x, y):
    """A short rod with three beaded strands falling from its head."""
    O.shaft(im, x, y - 17, y + 9)
    poly(im, [(x - 3, y - 20), (x + 2, y - 20), (x + 2, y - 17), (x - 3, y - 17)], LAPIS, shade=1)
    for dx, dy in ((3, -13), (5, -18), (8, -22)):
        stroke(im, [(x + 1, y - 19), (x + dx, y + dy)], T.LINE)
        for i, r in enumerate((GOLD, LAPIS, GOLD)):
            balls(im, [(x + dx, y + dy + 2 + i * 5, 2)], r, shade=1)

def cobra(im, x, y):
    """A staff with a reared cobra for its head."""
    O.shaft(im, x, y - 14, y + 12)
    poly(im, [(x - 1, y - 30), (x + 4, y - 27), (x + 6, y - 22), (x + 3, y - 16), (x, y - 13),
              (x - 1, y - 13), (x - 4, y - 16), (x - 7, y - 22), (x - 5, y - 27)], GOLD, shade=2)
    poly(im, [(x - 3, y - 31), (x + 2, y - 31), (x + 2, y - 26), (x, y - 23), (x - 1, y - 23), (x - 3, y - 26)],
         GOLD, shade=1)
    for dx in (-2, 1):
        stroke(im, [(x + dx, y - 29), (x + dx, y - 29)], RED[1])
    for dy in (-21, -18):
        stroke(im, [(x - 3, y + dy), (x + 2, y + dy)], LAPIS[1])

# ------------------------------------------------------------------ 1

def sage(right=O.ankh, left=None):
    """The tomb king: striped headdress and robe, seated on a cloud of sand as Sirocco is."""
    im, cx = canvas()
    poly(im, mirrored(cx, [(6, 18), (11, 22), (15, 36), (9, 37)]), LAPIS, shade=2)       # headdress
    for y, w in ((24, 11), (29, 12), (33, 13)):
        stroke(im, [(cx - w, y), (cx + w, y)], GOLD[1])
    arm = [(8, 33), (13, 35), (22, 39), (23, 45), (15, 49), (9, 43)]
    garment(im, [(robe_points(cx, 31, h=24), RUST)], [(side(cx, s, arm), RUST) for s in (-1, 1)])
    lapels(im, cx, 31, LINEN)
    belt(im, cx, 46, 9)
    jackal(im, cx, 15)
    cloud(im, [(cx - 16, 61, 7), (cx - 9, 58, 8), (cx + 1, 59, 8), (cx + 11, 57, 8), (cx + 17, 61, 7),
               (cx + 12, 64, 8), (cx + 2, 65, 8), (cx - 8, 64, 8)], DUNE)
    hold(im, right, cx + 24, 42, 1)
    if left:
        hold(im, left, cx - 24, 42, -1)
    else:
        sand_ball(im, cx, 36)
    return im

# ------------------------------------------------------------------ 2

def warlord(right=O.khopesh, shield=None):
    """The black jackal: gold armour, a torn red cape and a khopesh in each hand."""
    im, cx = canvas()
    poly(im, mirrored(cx, [(11, 28), (17, 44), (19, 66), (14, 60), (11, 68), (7, 58), (3, 64), (0, 56)]),
         RED, shade=4)
    O.sand_tail(im, cx, 52)
    garment(im, [(mirrored(cx, [(10, 28), (12, 32), (6, 43), (6, 46)]), BLACK)], [])
    poly(im, mirrored(cx, [(9, 30), (8, 37), (4, 41), (0, 43)]), GOLD, shade=3)          # breastplate
    stroke(im, [(cx - 7, 35), (cx - 1, 38), (cx + 5, 35)], GOLD[3])
    poly(im, mirrored(cx, [(6, 44), (9, 53), (5, 55)]), LINEN, shade=2)
    poly(im, mirrored(cx, [(7, 43), (7, 45)]), GOLD, shade=1)
    garment(im, [(side(cx, s, O.LOW), BLACK) for s in (-1, 1)], [])
    for s in (-1, 1):
        poly(im, side(cx, s, [(6, 27), (13, 27), (17, 34), (12, 36), (8, 33)]), GOLD, shade=2)   # pauldron
        poly(im, side(cx, s, [(14, 37), (18, 38), (17, 43), (13, 42)]), GOLD, shade=1)
    hold(im, right, cx + 23, 40, 1, BLACK)
    if shield is None:
        sand_ball(im, cx, 34, BLACK)
    jackal(im, cx, 11, BLACK)
    if shield is not None:
        O.shield(im, cx - 21, 42, shield)
    return im

# ------------------------------------------------------------------ 3

def stalker():
    """Hooded and wrapped, hunched low in the dunes, with long hooked claws."""
    im, cx = canvas()
    poly(im, mirrored(cx, [(7, 22), (14, 30), (17, 46), (20, 66), (15, 63), (12, 70), (7, 64), (3, 70)]),
         LINEN, shade=4)                                                                  # cloak
    for s in (-1, 1):
        stroke(im, side(cx, s, [(8, 40), (11, 52), (13, 61)]), LINEN[3])
    poly(im, mirrored(cx, [(8, 34), (6, 48), (9, 60)]), RUST, shade=3)
    for y, w in ((43, 6), (49, 7), (55, 8)):
        stroke(im, [(cx - w, y), (cx + w, y - 3)], LINEN[1])
        stroke(im, [(cx - w, y + 1), (cx + w, y - 2)], LINEN[2])
    arm = [(8, 36), (15, 37), (24, 47), (22, 55), (17, 55), (17, 49), (9, 43)]
    garment(im, [(side(cx, s, arm), LINEN) for s in (-1, 1)], [])
    poly(im, mirrored(cx, [(4, 12), (11, 16), (15, 24), (15, 36), (8, 39)]), LINEN, shade=3)     # hood, behind
    poly(im, mirrored(cx, [(4, 17), (10, 21), (11, 31), (6, 37)]), RAGS, shade=0)               # its shadow
    jackal(im, cx, 17)
    poly(im, mirrored(cx, [(4, 13), (10, 18), (11, 24), (8, 22), (4, 20)]), LINEN, shade=2)      # its brim
    for s in (-1, 1):
        for dy in (46, 50):
            stroke(im, side(cx, s, [(17, dy), (23, dy - 2)]), LINEN[3])
        T.paws(im, cx, s, 15, 53)
        for dx in (17, 21, 25):
            poly(im, side(cx, s, [(dx - 1, 61), (dx + 1, 61), (dx + 1, 66), (dx - 1, 69)]), WHITE, shade=1)
    balls(im, [(cx - 13, 71, 3), (cx - 6, 70, 4), (cx + 2, 71, 3), (cx + 9, 70, 4), (cx + 15, 71, 3)],
          DUNE, shade=2)
    return im

# ------------------------------------------------------------------ both hands on the spear

def long_spear(im, butt, tip):
    """The war spear laid at any angle, from butt to point."""
    dx, dy = tip[0] - butt[0], tip[1] - butt[1]
    n = (dx * dx + dy * dy) ** 0.5
    ux, uy = dx / n, dy / n
    def at(back, out):                      # so far back from the point, so far to one side
        return (tip[0] - ux * back - uy * out, tip[1] - uy * back + ux * out)
    poly(im, [at(n, 1), at(22, 1), at(22, -1), at(n, -1)], RUST, shade=1)
    poly(im, [at(n + 3, 0), at(n, 2), at(n - 2, 0), at(n, -2)], GOLD, shade=0)
    px, py = at(23, 0)                                  # two red ties under the head
    poly(im, [(px, py), (px + 6, py + 3), (px + 4, py + 5), (px + 7, py + 10), (px - 1, py + 4)], RED, shade=1)
    poly(im, [(px - 1, py + 1), (px + 1, py + 6), (px - 1, py + 8), (px - 3, py + 12), (px - 3, py + 3)],
         RED, shade=1)
    # a long waisted blade, flaring above the guard
    poly(im, [at(0, 0), at(5, 3), at(9, 5), at(12, 3), at(14, 2), at(17, 2),
              at(17, -2), at(14, -2), at(12, -3), at(9, -5), at(5, -3)], WHITE, shade=2)
    stroke(im, [at(3, 0), at(15, 0)], GOLD[1])          # inlaid in gold
    stroke(im, [at(8, 1), at(10, 2)], GOLD[2])
    stroke(im, [at(8, -1), at(10, -2)], GOLD[2])
    # a crescent guard, horns forward, with a blue stone in it
    poly(im, [at(10, 8), at(15, 8), at(19, 5), at(21, 2), at(21, -2), at(19, -5), at(15, -8), at(10, -8),
              at(15, -5), at(16, -2), at(16, 2), at(15, 5)], GOLD, shade=2)
    gx, gy = at(19, 0)
    balls(im, [(round(gx), round(gy), 2)], SLATE, shade=1)
    stroke(im, [(round(gx) - 1, round(gy) - 1), (round(gx) - 1, round(gy) - 1)], WHITE[0])
    poly(im, [at(22, 3), at(24, 3), at(24, -3), at(22, -3)], GOLD, shade=1)

def arm(im, pts):
    m = T.mask(im.size, lambda d: (d.line(pts, fill=255, width=5, joint="curve"),
                                   [d.ellipse((x - 3, y - 3, x + 2, y + 2), fill=255) for x, y in pts]))
    T.outline(im, m)
    T.paint(im, m, BLACK, 2)
    (ax, ay), (bx, by) = pts[-2], pts[-1]               # a gold bracer, banded across the forearm
    n = ((ax - bx) ** 2 + (ay - by) ** 2) ** 0.5
    ux, uy = (ax - bx) / n, (ay - by) / n
    at = lambda along, out: (bx + ux * along - uy * out, by + uy * along + ux * out)
    poly(im, [at(3, 3), at(6, 3), at(6, -3), at(3, -3)], GOLD, shade=1)

# Small closed hands, no fingers drawn. The shaft runs through row 3 of each.
UNDER = [               # the front hand: cupped beneath, the thumb up over the shaft
    "..ooo...",
    ".ohho...",
    ".ohboooo",
    "ohhhhhbo",
    "ohbbbbqo",
    "obbbbqqo",
    ".oqqqqo.",
    "..oooo..",
]
OVER = [                # the back hand: closed down over the shaft, the thumb beneath
    "..oooo..",
    ".ohhhho.",
    "ohhhhbbo",
    "ohbbbbqo",
    "obbbbqqo",
    ".oqqoqo.",
    "..oo.o..",
]

def fist(im, x, y, slope, rows, flip):
    """A hand at (x, y) on a shaft that climbs or falls by `slope`. The rows are drawn for a
    spear pointing left; `flip` turns them for one pointing right."""
    inks = {"o": T.LINE, "h": T.C("8e87a8"), "b": BLACK[0], "q": BLACK[2]}
    w = len(rows[0])
    for i in range(w):
        slide = round((i - w // 2) * slope)
        for j, row in enumerate(rows):
            assert len(row) == w, row
            ch = row[w - 1 - i] if flip else row[i]
            if ch != ".":
                im.putpixel((x - w // 2 + i, y - 3 + j + slide), inks[ch])

def two_handed(butt, tip, hands, elbows, lean=0, size=(88, 76), middle=44, spear=True):
    """Offsets are from `middle`; `lean` carries the body over its footing, not the spear."""
    im, cx = Image.new("RGBA", size), middle + lean
    at = lambda p: (middle + p[0], p[1])
    poly(im, mirrored(cx, [(11, 28), (17, 44), (19, 66), (14, 60), (11, 68), (7, 58), (3, 64), (0, 56)]),
         RED, shade=4)
    O.sand_tail(im, middle + lean // 2, 52)
    garment(im, [(mirrored(cx, [(10, 28), (12, 32), (6, 43), (6, 46)]), BLACK)], [])
    poly(im, mirrored(cx, [(9, 30), (8, 37), (4, 41), (0, 43)]), GOLD, shade=3)
    stroke(im, [(cx - 7, 35), (cx - 1, 38), (cx + 5, 35)], GOLD[3])
    poly(im, mirrored(cx, [(6, 44), (9, 53), (5, 55)]), LINEN, shade=2)
    poly(im, mirrored(cx, [(7, 43), (7, 45)]), GOLD, shade=1)
    front = 1 if tip[0] > 0 else -1                     # the side the point is on
    for s, hand, elbow in zip((-1, 1), hands, elbows):  # in under the front hand, over the back
        arm(im, [at((s * 11 + lean, 32)), at(elbow), at((hand[0], hand[1] + (3 if s == front else -2)))])
    for s in (-1, 1):
        poly(im, side(cx, s, [(6, 27), (13, 27), (17, 34), (12, 36), (8, 33)]), GOLD, shade=2)
    jackal(im, cx, 11, BLACK)
    for s, hand, elbow in zip((-1, 1), hands, elbows):
        arm(im, [at(elbow), at((hand[0], hand[1] + (3 if s == front else -2)))])
    if not spear:                                       # whoever asked will draw it
        return im
    long_spear(im, at(butt), at(tip))                   # held out in front of all of it
    slope = (tip[1] - butt[1]) / (tip[0] - butt[0])
    for s, hand in zip((-1, 1), hands):
        fist(im, *at(hand), slope, UNDER if s == front else OVER, front > 0)
    return im

if __name__ == "__main__":
    T.eyes = "C"
    O.sheet("warlord_two_hands.png", [
        ("1  level", two_handed((28, 43), (-42, 43), [(-9, 43), (14, 43)], [(-20, 47), (22, 42)])),
        ("2  on guard", two_handed((-28, 55), (40, 17), [(-12, 46), (11, 33)], [(-21, 36), (20, 45)])),
        ("3  levelled to strike", two_handed((28, 34), (-40, 58), [(-8, 47), (15, 39)], [(-20, 46), (23, 40)])),
    ], 6)
