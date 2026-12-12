"""The poses the fight needs beyond the stills: Sirocco's throws, casts and fall, and the
mound Simoom travels in. tools/twins_sheet.py turns these into the game's sprites."""
import math
from PIL import Image, ImageDraw
import twins_chunky as T
import twins_simoom as S
import twins_strike as K
from twins_chunky import (SLATE, GOLD, WHITE, STORM, GLOW, DUNE, balls, poly, garment, stroke, stamp, side,
                          head, cloud, spear, robe_points, lapels, belt, FALCON, GRIP, PALM)

SIZE, MID = (76, 72), 38
GROUND = 70                             # where Sirocco's cloud rests

T.EYES["shut"] = (["...", "...", "kkk"], [".....", ".....", ".kkk."])

def sleeve(cx, s, wrist):
    """From the shoulder to a wrist (offsets from the middle), widening to the cuff."""
    top, under = (cx + s * 9, 31), (cx + s * 9, 42)
    wx, wy = cx + wrist[0], wrist[1]
    dx, dy = wx - (cx + s * 9), wy - 35
    n = max(1, (dx * dx + dy * dy) ** 0.5)
    ox, oy = -dy / n * 5, dx / n * 5
    if oy > 0: ox, oy = -ox, -oy                        # the first cuff corner is the upper
    return [top, (wx + ox, wy + oy), (wx - ox, wy - oy), under]

def spark(im, x, y, r, turn=0):
    if r <= 0: return
    balls(im, [(x, y, r)], GLOW, shade=2)
    bolts = ([(-1, -2), (-3, -4), (-2, -6)], [(0, -4), (1, -6), (3, -6)], [(1, 2), (3, 3)], [(-1, 1), (-3, 3), (-3, 5)])
    for k in range(3):
        stroke(im, [(x + px + (r if px > 0 else -r), y + py) for px, py in bolts[(turn + k) % 4]], GLOW[2])

def wind(im, cx, lines):
    for pts in lines:
        stroke(im, [(cx + x, y) for x, y in pts], WHITE[0])
        stroke(im, [(cx + x, y + 1) for x, y in pts], STORM[0])

def sirocco(palm=(-27, 34), grip=(24, 40), glow=(-22, 27, 4), turn=0, dip=0, gusts=(), fallen=False):
    """palm: where the open hand's top left goes; grip: the hand on the staff; glow: the
    spark's middle and size, or None. All measured from the middle."""
    im, cx = Image.new("RGBA", SIZE), MID
    body = Image.new("RGBA", SIZE)
    left = (palm[0] + 8, palm[1] + 6)
    right = (grip[0] - 3, grip[1])
    garment(body, [(robe_points(cx, 29, h=24), SLATE)],
            [(sleeve(cx, -1, left), SLATE), (sleeve(cx, 1, right), SLATE)])
    lapels(body, cx, 29, GOLD)
    belt(body, cx, 44, 9)
    head(body, FALCON, cx, 14)
    im.alpha_composite(body, (0, dip))
    if fallen:                                          # the cloud sags, gone grey
        cloud(im, [(cx - 20, 64, 5), (cx - 11, 61, 6), (cx + 1, 62, 6), (cx + 12, 61, 6), (cx + 21, 64, 5),
                   (cx + 13, 64, 5), (cx + 1, 65, 4), (cx - 11, 64, 5)], STORM)
    else:
        cloud(im, [(cx - 16, 58, 7), (cx - 9, 55, 8), (cx + 1, 56, 8), (cx + 11, 54, 8), (cx + 17, 58, 7),
                   (cx + 12, 61, 8), (cx + 2, 62, 8), (cx - 8, 61, 8)], WHITE)
    spear(im, cx + grip[0], grip[1] + dip)
    stamp(im, GRIP, cx + grip[0] - 5, grip[1] - 6 + dip)
    stamp(im, PALM, cx + palm[0], palm[1] + dip)
    if glow:
        spark(im, cx + glow[0], glow[1] + dip, glow[2], turn)
    wind(im, cx, gusts)
    return im

def sirocco_frames():
    frames = {f"idle{i}": sirocco(turn=i // 2, glow=(-22, 27 - (i % 4 == 2), 4), dip=1 if i >= 4 else 0)
              for i in range(8)}
    frames["cast"] = sirocco(palm=(-27, 23), grip=(23, 33), glow=(-22, 16, 5))
    frames["cock"] = sirocco(palm=(-19, 24), glow=(-15, 17, 5))
    frames["hurl"] = sirocco(palm=(-31, 33), glow=None, gusts=([(-20, 31), (-12, 31)], [(-19, 44), (-13, 44)]))
    frames["through"] = sirocco(palm=(-26, 43), glow=None)
    frames["gather"] = sirocco(palm=(-20, 24), grip=(22, 34), glow=None,
                               gusts=([(-24, 22), (-20, 15), (-11, 13)], [(-13, 20), (-10, 16), (-5, 18)],
                                      [(-30, 33), (-28, 24)]))
    frames["fling"] = sirocco(palm=(-31, 30), glow=None,
                              gusts=([(-33, 22), (-22, 24), (-12, 22)], [(-34, 44), (-24, 45), (-15, 42)],
                                     [(-37, 32), (-33, 33)]))
    frames["sweep"] = sirocco(palm=(-25, 44), glow=None, gusts=([(-34, 52), (-27, 56), (-18, 55)],))
    was, T.eyes = T.eyes, "shut"
    frames["fall"] = sirocco(palm=(-27, 45), grip=(23, 46), glow=None, dip=5, fallen=True)
    T.eyes = was
    return frames, (MID, GROUND)

def mound(size, middle, ground, i):
    """Simoom travelling: a ridge of sand with their ears cutting through it."""
    im, cx, y = Image.new("RGBA", size), middle, ground
    sway = (0, 1, 0, -1)[i]
    for s, dx in ((-1, -6), (1, 5)):                     # ears, and the gold band between
        x = cx + dx + sway
        poly(im, [(x - 3, y - 6), (x + s, y - 18), (x + 3, y - 6)], T.ramp("77718f", "4d4866", "3b3652", "2e2942"),
             shade=2)
        poly(im, [(x - 1, y - 8), (x + s, y - 14), (x + 1, y - 8)], T.RED, shade=0, line=False)
    balls(im, [(cx - 17, y - 3, 3), (cx - 10 - sway, y - 5, 5), (cx, y - 6 + abs(sway), 6),
               (cx + 10 - sway, y - 5, 5), (cx + 18, y - 3, 3)], DUNE, shade=3)
    for dx, dy in ((-24, -3), (25, -5), (-20, -10), (21, -9)):
        if (dx + i) % 3:
            balls(im, [(cx + dx + sway * 2, y + dy, 1)], DUNE, shade=1)
    return im

def charge(i):
    """Coiled for the lunge, the head of the spear gathering light."""
    im = K.frame(K.LEVEL, 2)
    d = ImageDraw.Draw(im)
    x, y = K.MID + K.LEVEL[2][1][0], K.LEVEL[2][1][1]
    rays = [(-1, -1), (-1, 0), (-1, 1), (0, -1), (0, 1)] if i == 0 else [(-1, -.5), (-1, .5), (-.5, -1), (-.5, 1)]
    for dx, dy in rays:
        far = 11 + 3 * i
        d.line([(x + dx * 5, y + dy * 6), (x + dx * far, y + dy * (far + 1))], fill=T.C("fff3b0"), width=2)
    for dx, dy in ((3, -9), (9, -11), (3, 9), (9, 11)):
        d.rectangle((x + dx + i * 2, y + dy, x + dx + i * 2 + 1, y + dy + 1), fill=T.C("ffffff"))
    return im

WIDE, WIDE_MID = (170, K.SIZE[1]), 85          # room for the spear at arm's length

def spin(i):
    """One eighth of a turn, both arms thrown out after the spear."""
    a = i * math.pi / 4
    ux, uy = math.cos(a), math.sin(a) * 0.52
    mid, reach = 44, 76
    at = lambda n: (round(ux * n), round(mid + uy * n))
    butt, tip = at(4), at(reach)
    turned = 2 <= i <= 5                                # the body turns under it
    # a turned body is flipped afterwards, so its arms are drawn reaching the other way
    hands = sorted((-x - 1 if turned else x, y) for x, y in (at(22), at(38)))
    elbows = [((s * 11 + h[0]) // 2 + (s * 4 if s * h[0] > 0 else 0), (32 + h[1]) // 2 + 5)    # bent out only
              for s, h in zip((-1, 1), hands)]                                       # on their own side
    body = S.two_handed(butt, tip, hands, elbows, 0, WIDE, WIDE_MID, spear=False)
    if turned:
        body = body.transpose(Image.FLIP_LEFT_RIGHT)
    abs_ = lambda p: (WIDE_MID + p[0], p[1])
    lance = Image.new("RGBA", WIDE)
    S.long_spear(lance, abs_(butt), abs_(tip))
    for h in (at(22), at(38)):                           # the fists on the shaft
        S.balls(lance, [(*abs_(h), 3)], S.BLACK, shade=1)
    air = Image.new("RGBA", WIDE)
    d = ImageDraw.Draw(air)
    for long, r in ((1.5, reach - 3), (1.1, reach - 14), (.8, reach - 26)):
        trail = [(WIDE_MID + r * math.cos(a - t / 10 * long), mid + r * .52 * math.sin(a - t / 10 * long))
                 for t in range(2, 11)]
        d.line(trail, fill=T.WHITE[0])
    for layer in ((body, lance) if uy >= -0.01 else (lance, body)):
        air.alpha_composite(layer)
    return air
