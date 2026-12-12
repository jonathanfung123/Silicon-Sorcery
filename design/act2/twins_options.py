"""Choices to pick from, in the style of twins_chunky.py: three staffs for Sirocco and three
leaner Simooms. `python3 twins_options.py` writes draft64/options_*.png."""
import os
from PIL import Image, ImageDraw
import twins_chunky as T
from twins_chunky import (DIR, SLATE, SKIN, RUST, TAN, WHITE, GOLD, RED, DUNE, GLOW, balls, poly,
                          garment, mirrored, side, stroke, stamp, head, shaft, JACKAL, GRIP)
from draw import font, INK

# ------------------------------------------------------------------ weapons; (x, y) the hand

def khopesh(im, x, y):
    """The sickle sword."""
    poly(im, [(x - 2, y - 8), (x + 1, y - 8), (x + 1, y - 14), (x + 6, y - 19), (x + 7, y - 26),
              (x + 3, y - 32), (x - 3, y - 34), (x + 1, y - 28), (x + 1, y - 22), (x - 2, y - 17)], WHITE, shade=2)
    poly(im, [(x - 4, y - 9), (x + 3, y - 9), (x + 3, y - 7), (x - 4, y - 7)], GOLD, shade=1)
    shaft(im, x, y - 6, y + 9, RUST)

def axe(im, x, y):
    """A long moon-bladed axe."""
    shaft(im, x, y - 30, y + 13, RUST)
    poly(im, [(x + 1, y - 29), (x + 5, y - 32), (x + 10, y - 27), (x + 11, y - 21), (x + 7, y - 14),
              (x + 1, y - 18), (x + 4, y - 22), (x + 4, y - 25)], WHITE, shade=2)
    poly(im, [(x - 5, y - 26), (x - 2, y - 24), (x - 2, y - 21), (x - 5, y - 19)], WHITE, shade=1)
    poly(im, [(x - 2, y - 27), (x + 1, y - 27), (x + 1, y - 18), (x - 2, y - 18)], GOLD, shade=1)

def ankh(im, x, y):
    m = T.mask(im.size, lambda d: (d.ellipse((x - 6, y - 30, x + 5, y - 16), fill=255),
                                   d.ellipse((x - 3, y - 27, x + 2, y - 20), fill=0),
                                   d.rectangle((x - 8, y - 17, x + 7, y - 14), fill=255),
                                   d.polygon([(x - 2, y - 14), (x + 1, y - 14), (x + 2, y + 10), (x - 3, y + 10)],
                                             fill=255)))
    T.outline(im, m)
    T.paint(im, m, GOLD, 2)

# ------------------------------------------------------------------ jackals

CLAW = [                # a hand raised, palm out, claws up
    ".o..o..o...",
    "owoowoowo..",
    "ogoogoogo..",
    "olsolsolso.",
    "olsolsolso.",
    "olssssssso.",
    "ollsssssdoo",
    "ollssssssdo",
    ".olsssssdo.",
    "..oddddddo.",
    "...oooooo..",
]

def claw(im, cx, s, x, y):
    """x out from the middle, on side s, to the hand's inner edge."""
    stamp(im, CLAW, cx + x if s > 0 else cx - x - len(CLAW[0]), y, s < 0)

def sand_tail(im, cx, top):
    """Where the body goes back into the sand: a narrow twist over a low mound."""
    poly(im, [(cx - 7, top), (cx + 6, top), (cx + 4, top + 6), (cx + 7, top + 10), (cx + 3, top + 16),
              (cx - 6, top + 16), (cx - 3, top + 10), (cx - 6, top + 6)], DUNE, shade=3)
    for y in (top + 4, top + 10):
        stroke(im, [(cx - 4, y), (cx - 1, y + 2), (cx + 3, y)], DUNE[3])
    balls(im, [(cx - 10, top + 18, 3), (cx - 4, top + 17, 4), (cx + 3, top + 17, 4), (cx + 9, top + 18, 3)],
          DUNE, shade=2)

def lean_body(im, cx):
    """Bare chest, narrow waist, a rust wrap and a gold collar."""
    garment(im, [(mirrored(cx, [(8, 28), (10, 31), (5, 42), (5, 45)]), TAN)], [])
    stroke(im, [(cx - 1, 35), (cx - 1, 42)], TAN[2])
    poly(im, mirrored(cx, [(5, 43), (8, 52), (5, 54)]), RUST, shade=2)
    poly(im, mirrored(cx, [(6, 42), (6, 44)]), GOLD, shade=1)
    poly(im, [(cx - 2, 45), (cx + 1, 45), (cx + 2, 55), (cx - 3, 55)], GOLD, shade=1)

def collar(im, cx):
    poly(im, mirrored(cx, [(8, 28), (7, 31), (3, 34)]), GOLD, shade=1)
    for dx in (-5, -1, 3):
        stroke(im, [(cx + dx, 31), (cx + dx + 1, 31)], SLATE[1])

def raised():
    """A: slim, both claws up, ready to rake."""
    im, cx = Image.new("RGBA", (64, 76)), 32
    sand_tail(im, cx, 52)
    lean_body(im, cx)
    arm = [(6, 30), (10, 30), (16, 37), (18, 29), (22, 29), (20, 42), (15, 43), (7, 36)]
    garment(im, [(side(cx, s, arm), TAN) for s in (-1, 1)], [])
    for s in (-1, 1):
        poly(im, side(cx, s, [(17, 31), (22, 31), (22, 33), (17, 33)]), GOLD, shade=0)
        claw(im, cx, s, 14, 20)
    collar(im, cx)
    head(im, JACKAL, cx, 11)
    return im

def crossed():
    """B: tall and still, arms crossed on the chest as a tomb guardian's."""
    im, cx = Image.new("RGBA", (64, 76)), 32
    sand_tail(im, cx, 52)
    lean_body(im, cx)
    collar(im, cx)
    for s in (1, -1):                                    # one forearm laid over the other
        poly(im, side(cx, s, [(7, 29), (12, 31), (14, 42), (10, 45), (-8, 36), (-6, 32), (9, 39), (8, 34)]), TAN)
        poly(im, side(cx, s, [(-3, 33), (0, 34), (-2, 39), (-5, 38)]), GOLD, shade=1)
        poly(im, side(cx, s, [(-10, 30), (-6, 31), (-5, 35), (-8, 37), (-11, 34)]), TAN, shade=1)
        for dx, dy in ((-11, 28), (-9, 27), (-7, 28)):
            stroke(im, side(cx, s, [(dx, dy), (dx, dy + 2)]), WHITE[0])
    head(im, JACKAL, cx, 11)
    return im

def whirling():
    """C: one claw raised, the other palm out with sand turning over it."""
    im, cx = Image.new("RGBA", (64, 76)), 32
    sand_tail(im, cx, 52)
    lean_body(im, cx)
    low = [(6, 30), (10, 30), (16, 38), (23, 38), (22, 43), (14, 43), (7, 36)]
    up = [(6, 30), (10, 30), (16, 37), (18, 29), (22, 29), (20, 42), (15, 43), (7, 36)]
    garment(im, [(side(cx, -1, low), TAN), (side(cx, 1, up), TAN)], [])
    poly(im, side(cx, 1, [(17, 31), (22, 31), (22, 33), (17, 33)]), GOLD, shade=0)
    claw(im, cx, 1, 14, 20)
    stamp(im, [row.translate(str.maketrans("hbqy", "lsdw")) for row in T.PALM], cx - 27, 34)
    balls(im, [(cx - 22, 28, 4)], DUNE, shade=2)
    for pts in ([(cx - 29, 25), (cx - 25, 22), (cx - 19, 22)], [(cx - 25, 33), (cx - 19, 33), (cx - 15, 30)],
                [(cx - 24, 28), (cx - 22, 26), (cx - 20, 28)]):
        stroke(im, pts, DUNE[0])
    collar(im, cx)
    head(im, JACKAL, cx, 11)
    return im

# ------------------------------------------------------------------ the shield

def shield(im, x, y, face=RUST):
    """A tall tomb guard's shield, round headed: gold rim, red face, a sun disc. (x, y) its middle."""
    def shape(inset):
        return lambda d: (d.ellipse((x - 9 + inset, y - 14 + inset, x + 8 - inset, y + 3 - inset), fill=255),
                          d.rectangle((x - 9 + inset, y - 6, x + 8 - inset, y + 13 - inset), fill=255))
    rim = T.mask(im.size, shape(0))
    T.outline(im, rim)
    T.paint(im, rim, GOLD, 2)
    T.paint(im, T.mask(im.size, shape(2)), face, 2)
    for s in (-1, 1):                                   # wings either side of the disc
        poly(im, side(x, s, [(2, y - 3), (6, y - 6), (6, y - 3), (5, y), (2, y + 1)]), SLATE, shade=1, line=False)
    balls(im, [(x, y - 1, 3)], GOLD, shade=1)
    stroke(im, [(x - 1, y + 4), (x - 1, y + 9)], GOLD[1])
    stroke(im, [(x, y + 4), (x, y + 9)], GOLD[2])

# ------------------------------------------------------------------ armed

LOW = [(6, 30), (10, 30), (16, 38), (23, 38), (22, 43), (14, 43), (7, 36)]
UP = [(6, 30), (10, 30), (16, 37), (18, 29), (22, 29), (20, 42), (15, 43), (7, 36)]

def tan(rows):
    return [row.translate(str.maketrans("hbqy", "lsdw")) for row in rows]

def sand_orb(im, cx):
    stamp(im, tan(T.PALM), cx - 27, 34)
    balls(im, [(cx - 22, 28, 4)], DUNE, shade=2)
    for pts in ([(cx - 29, 25), (cx - 25, 22), (cx - 19, 22)], [(cx - 25, 33), (cx - 19, 33), (cx - 15, 30)],
                [(cx - 24, 28), (cx - 22, 26), (cx - 20, 28)]):
        stroke(im, pts, DUNE[0])

def armed(right, left="sand"):
    """The leaner Simoom with a weapon in the right hand; in the left a weapon, sand or a claw."""
    im, cx = Image.new("RGBA", (72, 76)), 36
    sand_tail(im, cx, 52)
    lean_body(im, cx)
    garment(im, [(side(cx, -1, UP if left == "claw" else LOW), TAN), (side(cx, 1, LOW), TAN)], [])
    for s in (-1, 1):
        if s > 0 or (callable(left) and left is not shield):
            x = cx + 23 if s > 0 else cx - 23
            (right if s > 0 else left)(im, x, 40)
            stamp(im, tan(GRIP), x - 5, 35, s < 0)
    if left is shield:
        collar(im, cx)
        head(im, JACKAL, cx, 11)
        shield(im, cx - 21, 40)
        return im
    if left == "sand":
        sand_orb(im, cx)
    elif left == "claw":
        poly(im, side(cx, -1, [(17, 31), (22, 31), (22, 33), (17, 33)]), GOLD, shade=0)
        claw(im, cx, -1, 14, 20)
    collar(im, cx)
    head(im, JACKAL, cx, 11)
    return im

# ------------------------------------------------------------------ to look at

def sheet(name, items, k=6):
    wide = sum(im.width for _, im in items)
    tall = max(im.height for _, im in items)
    out = T.sand(wide * k, tall * k + 50)
    d = ImageDraw.Draw(out)
    x = 0
    for label, im in items:
        out.alpha_composite(T.big(im, k), (x, 6))
        d.text((x + im.width * k / 2, tall * k + 28), label, font=font(24), fill="white", anchor="mm",
               stroke_width=3, stroke_fill=INK)
        x += im.width * k
    out.save(os.path.join(DIR, name))

if __name__ == "__main__":
    guard = armed(khopesh, shield)
    sheet("pair.png", [("Sirocco", T.sirocco()), ("Simoom", guard)], 6)
