"""Concepts for the survivor: whichever twin outlives the other takes up its power.
`python3 twins_enraged.py` writes draft64/enraged.png."""
import os
import random
from PIL import Image, ImageDraw
import twins_chunky as T
import twins_simoom as S
import twins_poses as P
import twins_fx as F
from twins_chunky import (SLATE, WHITE, GOLD, GLOW, balls, poly, garment, side, stroke, stamp, head, cloud, spear,
                          robe_points, lapels, belt, ramp, FALCON, GRIP, PALM)
from draw import font, INK

THUNDER = ramp("6c6e8c", "474961", "35374c", "25273a")
NIGHT = ramp("566394", "3b4672", "2b3358", "1e2442")
CHARGED = ramp("5fa8e0", "3478bc", "245892", "183c6c")

T.EYES["storm"] = (["k..", "kkk", "ee.", ".k."], ["...kk", ".kkkk", "keeek", ".kkk."])

def arc(im, pts, wide=1):
    d = ImageDraw.Draw(im)
    d.line(pts, fill=F.DEEP, width=wide + 2)
    d.line(pts, fill=F.CYAN, width=wide)

def crackle(im, x, y, reach, seed, forks=3):
    """Small lightning jumping about a point."""
    rng = random.Random(seed)
    for _ in range(forks):
        px, py = x, y
        dx, dy = rng.choice((-1, 1)), rng.choice((-1, 1))
        pts = [(px, py)]
        for _ in range(3):
            px += dx * rng.randint(1, reach)
            py += dy * rng.randint(-reach // 2, reach)
            pts.append((px, py))
        arc(im, pts)

def thundercloud(im, cx, y, sparks=True):
    cloud(im, [(cx - 22, y + 4, 9), (cx - 12, y - 2, 11), (cx + 1, y, 11), (cx + 14, y - 3, 11), (cx + 24, y + 3, 9),
               (cx + 15, y + 8, 10), (cx + 1, y + 10, 10), (cx - 12, y + 8, 10)], THUNDER)
    if not sparks:                                          # the game flickers its own
        return
    for x, seed in ((-16, 3), (2, 8), (17, 5)):
        crackle(im, cx + x, y + 4, 4, seed, 1)
    for x, long in ((-14, 12), (9, 15)):                    # lightning leaking to the ground
        arc(im, [(cx + x, y + 18), (cx + x + 3, y + 22), (cx + x - 2, y + 25), (cx + x + 2, y + 18 + long)])

def falcon_body(im, cx, sleeves):
    garment(im, [(robe_points(cx, 29, h=24), NIGHT)], [(p, NIGHT) for p in sleeves])
    lapels(im, cx, 29, GOLD)
    belt(im, cx, 44, 9)
    poly(im, [(cx - 15, 31), (cx - 8, 29), (cx - 9, 36)], GOLD, shade=1)
    poly(im, [(cx + 14, 31), (cx + 7, 29), (cx + 8, 36)], GOLD, shade=1)
    was, T.eyes = T.eyes, "storm"
    head(im, FALCON, cx, 14)
    T.eyes = was

def sirocco_raised():
    """The jackal's spear held aloft, calling the sky down."""
    im, cx = Image.new("RGBA", (130, 96)), 66
    for x, y, seed in ((-48, 20, 1), (48, 34, 4)):
        crackle(im, cx + x, y, 6, seed, 2)
    falcon_body(im, cx, [P.sleeve(cx, -1, (-22, 27)), P.sleeve(cx, 1, (22, 38))])
    thundercloud(im, cx, 58)
    S.long_spear(im, (cx + 26, 66), (cx + 26, 4))
    stamp(im, GRIP, cx + 21, 33)
    stamp(im, PALM, cx - 29, 19)
    P.spark(im, cx - 24, 11, 6)
    crackle(im, cx + 26, 10, 7, 11)
    return im

def sirocco_casting():
    """The spear levelled, the storm pouring out of its point."""
    im, cx = Image.new("RGBA", (130, 96)), 76
    falcon_body(im, cx, [P.sleeve(cx, -1, (-16, 44)), P.sleeve(cx, 1, (17, 42))])
    thundercloud(im, cx, 58)
    S.long_spear(im, (cx + 28, 40), (cx - 42, 40))
    for x in (-17, 17):
        balls(im, [(cx + x, 41, 4)], T.SKIN, shade=2)
    tip = cx - 42
    for pts, wide in (([(tip, 40), (tip - 9, 34), (tip - 14, 42), (tip - 24, 37), (tip - 32, 44)], 3),
                      ([(tip - 9, 34), (tip - 16, 24), (tip - 25, 26)], 1),
                      ([(tip - 14, 42), (tip - 18, 53), (tip - 29, 57)], 1)):
        arc(im, pts, wide)
    ImageDraw.Draw(im).line([(tip, 40), (tip - 9, 34), (tip - 14, 42), (tip - 24, 37)], fill=F.WHITE)
    P.spark(im, tip - 1, 40, 5)
    return im

def charged(draw):
    """Simoom's reds turned storm blue and its eyes lit, for whatever `draw` makes."""
    was_red, was_inks = S.RED, T.INKS["A"]
    S.RED, T.INKS["A"] = CHARGED, F.PALE
    try:
        return draw()
    finally:
        S.RED, T.INKS["A"] = was_red, was_inks

def simoom_charged():
    """The falcon's lightning running through the armour and along the spear."""
    im = Image.new("RGBA", (130, 96))
    cx = 68
    for x, y, seed in ((-30, 30, 2), (30, 24, 6), (34, 66, 9)):
        crackle(im, cx + x, y, 6, seed, 2)
    body = charged(lambda: S.two_handed((28, 43), (-42, 43), [(-9, 43), (14, 43)], [(-20, 47), (22, 42)], 0,
                                        (130, 76), cx))
    im.alpha_composite(body, (0, 14))
    arc(im, [(cx - 44, 57), (cx - 34, 50), (cx - 28, 60), (cx - 18, 52), (cx - 6, 61), (cx + 8, 53),
             (cx + 20, 61), (cx + 30, 56)])
    crackle(im, cx - 44, 57, 6, 12, 4)
    for x, y in ((-8, 46), (9, 52), (-2, 72)):
        crackle(im, cx + x, y, 3, x + y, 2)
    balls(im, [(cx, 52, 3)], GLOW, shade=1)
    return im

def simoom_crowned():
    """Taking the falcon's crest and spark: a spear with a blade of lightning, and the storm
    wound round the foot of the sand."""
    im, cx = Image.new("RGBA", (130, 100)), 64
    cloud(im, [(cx - 20, 86, 7), (cx - 10, 83, 8), (cx + 2, 85, 8), (cx + 13, 83, 8), (cx + 22, 87, 7),
               (cx + 8, 90, 7), (cx - 9, 90, 7)], THUNDER)
    for s in (-1, 1):                                      # Sirocco's feathers, rising from the shoulders
        for pts in ([(10, 38), (30, 18), (28, 28), (20, 36)], [(12, 44), (36, 32), (30, 40), (20, 46)]):
            poly(im, side(cx, s, pts), WHITE, shade=2)
    body = charged(lambda: S.two_handed((-28, 55), (40, 17), [(-12, 46), (11, 33)], [(-21, 36), (20, 45)], 0,
                                        (130, 76), cx))
    low = body.crop((0, 0, 130, 66))                       # without its sand: the cloud takes its place
    im.alpha_composite(low, (0, 14))
    tip = (cx + 40, 31)
    poly(im, [(tip[0] - 2, tip[1] + 2), (tip[0] + 10, tip[1] - 17), (tip[0] + 9, tip[1] - 9), (tip[0] + 20, tip[1] - 24),
              (tip[0] + 15, tip[1] - 6), (tip[0] + 11, tip[1] - 8), (tip[0] + 5, tip[1] + 3)], GLOW, shade=2)
    crackle(im, tip[0] + 8, tip[1] - 10, 5, 21, 3)
    for x, y, r in ((-40, 34, 5), (-30, 14, 4), (40, 62, 4)):
        P.spark(im, cx + x, y, r)
    return im

def as_now(frames_key):
    im = Image.new("RGBA", (130, 96))
    if frames_key == "sirocco":
        im.alpha_composite(P.sirocco(), (66 - P.MID, 20))
    else:
        body = S.two_handed((28, 43), (-42, 43), [(-9, 43), (14, 43)], [(-20, 47), (22, 42)], 0, (130, 76), 68)
        im.alpha_composite(body, (0, 18))
    return im

if __name__ == "__main__":
    rows = [
        [("Sirocco now", as_now("sirocco")), ("S1  storm herald", sirocco_raised()),
         ("S2  spear caster", sirocco_casting())],
        [("Simoom now", as_now("simoom")), ("J1  charged", simoom_charged()), ("J2  storm crowned", simoom_crowned())],
    ]
    k = 4
    w, h = 130 * k, 100 * k + 44
    out = T.sand(w * 3, h * 2)
    d = ImageDraw.Draw(out)
    for r, row in enumerate(rows):
        for c, (label, im) in enumerate(row):
            out.alpha_composite(T.big(im, k), (c * w, r * h))
            d.text((c * w + w / 2, r * h + h - 22), label, font=font(26), fill="white", anchor="mm",
                   stroke_width=3, stroke_fill=INK)
    out.save(os.path.join(T.DIR, "enraged.png"))
