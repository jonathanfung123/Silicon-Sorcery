"""Sirocco's throw, with the whole body in it: turned away to wind up, whipped round at the
release, and carried on across. Both looks, plain and black storm. Also Simoom going down
into the sand. tools/twins_sheet.py puts these in the game's sprites."""
import math
from PIL import Image
import twins_chunky as T
import twins_simoom as S
import twins_poses as P
import twins_enraged as E
from twins_chunky import (SLATE, GOLD, RED, WHITE, STORM, DUNE, balls, poly, garment, stroke, stamp, head, cloud,
                          spear, robe_points, FALCON, GRIP, PALM)

SIZE, MID = (124, 94), 66            # twins_empowered's room; the plain look stands 8 lower in it

# lean: how far the top of the body goes (negative, to the screen's left)
# twist: which way the chest is turned, -1 to the left, 1 to the right
# palm: top left of the throwing hand; turned: the hand has crossed over, fingers leading
# staff: the other hand, and the tilt of what it holds, clockwise
# The arm goes up out to its own side, then is thrown across the front of the body.
MOVE = {
    "wind":    dict(lean=-2, dip=0, twist=-.5, palm=(-31, 24), turned=False, glow=(-27, 17, 4),
                    staff=(24, 41), tilt=6, arcs=()),
    "cock":    dict(lean=-5, dip=0, twist=-1, palm=(-31, 17), turned=False, glow=(-27, 9, 6),
                    staff=(25, 43), tilt=12, arcs=()),
    "hurl":    dict(lean=2, dip=2, twist=.3, palm=(-14, 27), turned=True, glow=None,
                    staff=(28, 40), tilt=24,
                    arcs=([(-31, 14), (-22, 14), (-13, 19), (-8, 25)], [(-34, 22), (-26, 23), (-19, 27)])),
    "through": dict(lean=7, dip=2, twist=1, palm=(4, 32), turned=True, glow=None,
                    staff=(28, 40), tilt=36,
                    arcs=([(-24, 21), (-13, 23), (-3, 28), (5, 32)], [(-23, 30), (-14, 32), (-6, 36)])),
    "recover": dict(lean=2, dip=1, twist=.3, palm=(-17, 41), turned=False, glow=None,
                    staff=(25, 39), tilt=12, arcs=()),
}

def shear(im, lean, hips=48):
    """The body bent from the hips: each row slid more the higher it is."""
    out = Image.new("RGBA", im.size)
    for y in range(im.height):
        slide = round(lean * max(0, hips - y) / 30)
        out.paste(im.crop((0, y, im.width, y + 1)), (slide, y))
    return out

def arm(cx, s, wrist):
    return P.sleeve(cx, s, wrist)

def body(dark, m):
    """Robe, arms and head, upright; `shear` bends it afterwards."""
    cx = MID
    robe, trim = (E.NIGHT, GOLD) if dark else (SLATE, GOLD)
    tw = m["twist"]
    wrist = (m["palm"][0] + (2 if m["turned"] else 8), m["palm"][1] + 6)
    other = (m["staff"][0] - 3, m["staff"][1])
    layer = Image.new("RGBA", SIZE)
    across = wrist[0] > -16                             # the throwing arm in front of the chest
    own = [] if across else [(arm(cx, -1, wrist), robe)]
    garment(layer, [(robe_points(cx, 29, h=24), robe)], own + [(arm(cx, 1, other), robe)])
    # the collar and sash swing with the chest
    mid = cx + round(tw * 6)
    for s in (-1, 1):
        top = cx + round(tw * 3) + s * 7
        poly(layer, [(top - 2, 30), (top + 1, 30), (mid + 1, 42), (mid - 1, 42)], trim, line=False, shade=1)
    poly(layer, [(cx - 10, 44), (cx + 9, 44), (cx + 9, 46), (cx - 10, 46)], GOLD, line=False, shade=1)
    poly(layer, [(mid - 3, 44), (mid + 2, 44), (mid + 2, 46), (mid - 3, 46)], RED, line=False, shade=1)
    if dark:
        for s in (-1, 1):
            poly(layer, [(cx + s * 15, 31), (cx + s * 8, 29), (cx + s * 9, 36)], GOLD, shade=1)
    was, T.eyes = T.eyes, "storm" if dark else "C"
    head(layer, FALCON, cx + round(tw * 2), 14 + (1 if m["dip"] > 3 else 0))
    T.eyes = was
    if across:                                          # laid over the robe, to be seen crossing it
        garment(layer, [(arm(cx, -1, wrist), robe)], [])
    stamp(layer, PALM, cx + m["palm"][0], m["palm"][1], m["turned"])
    return layer

def held(dark, m):
    """The staff in its hand, tipped over."""
    hx, hy = MID + m["staff"][0], m["staff"][1]
    layer = Image.new("RGBA", SIZE)
    if dark:
        S.long_spear(layer, (hx + 2, hy + 24), (hx + 2, max(4, hy - 34)))
    else:
        spear(layer, hx, hy)
    layer = layer.rotate(-m["tilt"], resample=Image.NEAREST, center=(hx, hy))
    stamp(layer, GRIP, hx - 5, hy - 6)
    return layer

def sirocco(name, dark):
    m = MOVE[name]
    im = Image.new("RGBA", SIZE)
    up = shear(body(dark, m), m["lean"])
    im.alpha_composite(up, (0, m["dip"]))
    drift = -m["lean"] // 3                             # the cloud swings the other way
    if dark:
        E.thundercloud(im, MID + drift, 58, sparks=False)
    else:
        cx = MID + drift
        cloud(im, [(cx - 16, 58, 7), (cx - 9, 55, 8), (cx + 1, 56, 8), (cx + 11, 54, 8), (cx + 17, 58, 7),
                   (cx + 12, 61, 8), (cx + 2, 62, 8), (cx - 8, 61, 8)], WHITE)
    slid = round(m["lean"] * max(0, 48 - m["staff"][1]) / 30)
    im.alpha_composite(held(dark, m), (slid, m["dip"]))
    if m["glow"]:
        x, y, r = m["glow"]
        P.spark(im, MID + x + round(m["lean"] * (48 - y) / 30), y + m["dip"], r)
    for pts in m["arcs"]:
        stroke(im, [(MID + x, y) for x, y in pts], WHITE[0])
        stroke(im, [(MID + x, y + 1) for x, y in pts], STORM[0])
    if not dark:                                        # the plain look floats 8 lower in the room
        low = Image.new("RGBA", SIZE)
        low.paste(im, (0, 8))
        im = low
    return im

# ------------------------------------------------------------------ Simoom going under

DEPTHS = (4, 11, 21, 33, 46, 58)

def dive(standing, middle, i, ground=74):
    """`standing` sunk further into the floor, sand heaping and spraying round the hole."""
    im = Image.new("RGBA", standing.size)
    im.paste(standing, (0, DEPTHS[i]))
    im.paste((0, 0, 0, 0), (0, ground - 2, im.width, im.height))
    wide = 20 + (6, 10, 12, 10, 6, 2)[i]
    w = wide + 3                                        # one lopsided heap with a ragged crest
    poly(im, [(middle - w - 3, ground), (middle - w + 2, ground - 4), (middle - w // 2 - 2, ground - 5),
              (middle - w // 3, ground - 9), (middle - 2, ground - 7), (middle + 6, ground - 10),
              (middle + w // 2, ground - 6), (middle + w - 3, ground - 5), (middle + w + 4, ground),
              (middle + w // 2, ground + 2), (middle - w // 3, ground + 1)], DUNE, shade=3)
    stroke(im, [(middle - w // 2, ground - 3), (middle - 3, ground - 4), (middle + 5, ground - 6),
                (middle + w // 2, ground - 3)], DUNE[3])
    for k in range(7):                                  # thrown out as it goes
        a = math.pi * (k + .5) / 7
        far = wide + 3 + i * 3 + (k % 2) * 4
        x, y = middle + round(math.cos(a) * far), ground - 6 - round(math.sin(a) * (8 + i * 2 - (k % 3) * 3))
        if 2 < x < im.width - 3 and y > 2:
            balls(im, [(x, y, 1 + (k + i) % 2)], DUNE, shade=1)
    return im
