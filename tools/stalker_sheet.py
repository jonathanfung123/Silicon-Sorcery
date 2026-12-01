"""The Stalker's sheet: the iron archer, a machine copy of the Ranger. Needs Pillow.

    python3 tools/stalker_sheet.py          # writes sprites/monsters/stalker.png

One row of N x N cells in the order of FRAMES; stalker.lua reads them by place.
"""

import math
import os

from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FRAMES = ["idle", "walk1", "walk2", "aim", "charge", "rain", "reload"]
INK = (20, 16, 26, 255)

def C(h): return tuple(int(h[i:i+2], 16) for i in (0, 2, 4)) + (255,)

class S:
    """A sprite drawn on a small grid; `part` outlines each piece as it goes on."""
    def __init__(self, n=96):
        self.n = n
        self.im = Image.new("RGBA", (n, n))
    def part(self, fn, ink=True):
        layer = Image.new("RGBA", self.im.size)
        fn(ImageDraw.Draw(layer))
        if ink:
            a = layer.load()
            edge = []
            for y in range(self.n):
                for x in range(self.n):
                    if not a[x, y][3] and any(0 <= x+i < self.n and 0 <= y+j < self.n and a[x+i, y+j][3]
                                              for i, j in ((1,0),(-1,0),(0,1),(0,-1))):
                        edge.append((x, y))
            for p in edge: a[p] = INK
        self.im.alpha_composite(layer)

def mx(pts): return [(96 - x, y) for x, y in pts]

def poly(s, pts, col, shade=None, ink=True):
    def f(d):
        d.polygon(pts, fill=col)
        if shade: d.line(pts[:2], fill=shade, width=2)
    s.part(f, ink)
def both(s, pts, col, shade=None):
    poly(s, pts, col, shade); poly(s, mx(pts), col, shade)
def box(s, b, col, light=None, r=2):
    def f(d):
        d.rounded_rectangle(b, r, fill=col)
        if light: d.line([(b[0]+1, b[1]+1), (b[2]-2, b[1]+1)], fill=light, width=2)
    s.part(f)
def ball(s, b, col, light=None):
    def f(d):
        d.ellipse(b, fill=col)
        if light:
            w, h = b[2]-b[0], b[3]-b[1]
            d.ellipse((b[0]+w*.18, b[1]+h*.12, b[0]+w*.55, b[1]+h*.45), fill=light)
    s.part(f)
def lines(s, pts, col, w=2, ink=True):
    s.part(lambda d: d.line(pts, fill=col, width=w, joint="curve"), ink)
def glow(s, b, col): s.part(lambda d: d.rectangle(b, fill=col), False)

N = 80

IRON, IRON_L, IRON_D, IRON_H = C("485064"), C("737d98"), C("2c3141"), C("a9b3cb")
BLACK, BLACK_L = C("23222e"), C("45435a")
RED, RED_L, RED_D = C("ff2a24"), C("ffb0a0"), C("8c1c24")
RUST, RUST_L, RUST_D = C("9c5430"), C("d08648"), C("653420")
STEAM = (225, 232, 238, 210)

def flip(pts): return [(N - x, y) for x, y in pts]
def both(s, pts, col, light=None):
    poly(s, pts, col, light); poly(s, flip(pts), col, light)
def dot(s, x, y, col): glow(s, (x, y, x, y), col)

def cloak(s, dy):
    poly(s, [(24,32+dy),(56,32+dy),(63,67),(57,63),(52,71),(46,64),(40,70),(33,64),(27,72),(22,63),(16,68)], BLACK, BLACK_L)

def quiver(s, side, dy):
    X = lambda x: x if side > 0 else N - x
    for i, (dx, up) in enumerate(((0,0),(3,-2),(6,1))):
        x0, y0 = X(52+dx), 30+dy
        x1, y1 = X(56+dx*1.4), 15+up+dy
        lines(s, [(x0,y0),(x1,y1)], IRON_L, 1)
        poly(s, [(x1,y1-5),(x1+3,y1+1),(x1,y1-1),(x1-3,y1+1)], RED, RED_L)
    poly(s, [(X(50),27+dy),(X(63),30+dy),(X(58),47+dy),(X(48),44+dy)], RUST, RUST_L)
    lines(s, [(X(50),32+dy),(X(61),35+dy)], RUST_D, 2, False)

def legs(s, step=0):
    for side, lift in ((1, 3 if step == 1 else 0), (-1, 3 if step == 2 else 0)):
        X = lambda pts: [((x if side > 0 else N - x), y - lift) for x, y in pts]
        poly(s, X([(29,54),(38,54),(37,66),(27,66)]), IRON_D, IRON)
        poly(s, X([(26,59),(38,59),(38,64),(26,64)]), IRON, IRON_L)     # knee plates
        poly(s, X([(25,66),(37,66),(38,74),(22,74)]), IRON, IRON_L)     # boots
        poly(s, X([(22,72),(38,72),(38,75),(22,75)]), IRON_D)

def torso(s, dy, core):
    poly(s, [(26,36+dy),(54,36+dy),(50,56+dy),(30,56+dy)], IRON, IRON_L)
    poly(s, [(44,38+dy),(52,37+dy),(49,54+dy),(44,54+dy)], IRON_D, ink=False)
    box(s, (29,53+dy,51,59+dy), RUST, RUST_L)
    box(s, (37,53+dy,43,59+dy), IRON_D, IRON_L, 1)
    ball(s, (35,40+dy,45,50+dy), IRON_D)
    ball(s, (37,42+dy,43,48+dy), core, RED_L if core == RED else None)
    for x in (30, 49): dot(s, x, 39+dy, IRON_H)

def pauldrons(s, dy):
    both(s, [(15,36+dy),(20,31+dy),(30,30+dy),(31,45+dy),(17,46+dy)], IRON_L, IRON_H)
    both(s, [(17,43+dy),(30,42+dy),(31,45+dy),(17,46+dy)], IRON, None)
    for x in (20, 59): dot(s, x, 36+dy, IRON_D)

def helm(s, dy, eye):
    poly(s, [(37,3+dy),(43,3+dy),(42,16+dy),(38,16+dy)], BLACK, BLACK_L)      # crest
    box(s, (27,11+dy,53,35+dy), IRON, IRON_L, 8)
    poly(s, [(47,14+dy),(52,19+dy),(52,30+dy),(47,34+dy)], IRON_D, ink=False)
    box(s, (30,20+dy,50,26+dy), BLACK, None, 2)                              # visor slit
    if eye == "off":
        glow(s, (38,22+dy,42,23+dy), RED_D)
    else:
        r = 5 if eye == "flare" else 4
        ball(s, (40-r,23+dy-r,40+r,23+dy+r), RED)
        glow(s, (38,21+dy,39,22+dy), RED_L)
        if eye == "flare":
            for a in ((-11,0),(11,0),(0,-9)):
                lines(s, [(40+a[0]*.7,23+dy+a[1]*.7),(40+a[0],23+dy+a[1])], RED_L, 1, False)
    for y in (29, 32): glow(s, (36,y+dy,44,y+dy), IRON_D)

def arm(s, shoulder, hand):
    elbow = ((shoulder[0]+hand[0])/2, (shoulder[1]+hand[1])/2 + 3)
    lines(s, [shoulder, elbow, hand], IRON_D, 6)
    x, y = hand
    box(s, (x-5,y-5,x+5,y+6), IRON_D, IRON_L, 3)
    glow(s, (x-3,y,x+3,y), IRON)

def bow_upright(s, x, top, bottom, pull=None):
    """The great bow held beside it: black limbs, steel caps, a red string."""
    m, h = (top+bottom)/2, bottom-top
    limb = [(x+7,top),(x,top+h*.07),(x+3,top+h*.22),(x-4,m-h*.14),(x,m),(x-4,m+h*.14),(x+3,top+h*.78),(x,top+h*.93),(x+7,bottom)]
    lines(s, [(x+7,top),(pull[0],pull[1]),(x+7,bottom)] if pull else [(x+7,top),(x+7,bottom)], RED, 1, False)
    lines(s, limb, BLACK_L, 4)
    for y in (top, bottom-2): box(s, (x+5,y,x+9,y+2), IRON_H, None, 1)
    box(s, (x-3,m-5,x+2,m+5), RUST, RUST_L, 1)

def bolt(s, a, b, hot=False):
    lines(s, [a,b], RED_L if hot else IRON_H, 2)
    ux, uy = b[0]-a[0], b[1]-a[1]
    d = math.hypot(ux, uy); ux, uy = ux/d, uy/d
    poly(s, [(b[0]+ux*5,b[1]+uy*5),(b[0]-uy*3,b[1]+ux*3),(b[0]+uy*3,b[1]-ux*3)], RED, RED_L)

def archer(pose):
    step = {"walk1": 1, "walk2": 2}.get(pose, 0)
    if step: pose = "idle"
    s = S(N)
    dy = {"reload": 3, "charge": 1}.get(pose, 0)
    eye = {"reload": "off", "charge": "flare", "aim": "flare"}.get(pose, "on")
    cloak(s, dy); quiver(s, 1, dy); quiver(s, -1, dy)
    legs(s, step); torso(s, dy, RED_D if pose == "reload" else RED); pauldrons(s, dy)
    helm(s, dy + (2 if pose == "reload" else 0), eye)
    if pose == "idle":
        bow_upright(s, 11, 9, 73)
        arm(s, (22,42), (15,50)); arm(s, (58,42), (62,53))
    elif pose == "aim":                                      # Bolt: bow up, string drawn
        bow_upright(s, 9, 7, 63, pull=(48,35))
        bolt(s, (48,35), (6,35))
        arm(s, (22,42), (12,36)); arm(s, (58,40), (52,36))
    elif pose == "charge":                                   # Charged Shot: braced, aimed at you
        arc = [(7,53),(12,43),(27,37),(40,43),(53,37),(68,43),(73,53)]
        lines(s, [(7,53),(40,35),(73,53)], RED, 1, False)
        lines(s, arc, BLACK_L, 5)
        both(s, [(5,51),(9,50),(10,55),(6,56)], IRON_H)
        arm(s, (58,42), (46,36)); arm(s, (22,42), (33,48))
        for r, col in ((9, RED_D), (6, RED), (3, RED_L)):    # the bolt, seen head on
            ball(s, (40-r,45-r,40+r,45+r), col)
        for a in range(0, 360, 45):
            u, v = math.cos(math.radians(a)), math.sin(math.radians(a))
            lines(s, [(40+u*11,45+v*11),(40+u*15,45+v*15)], RED_L, 1, False)
    elif pose == "rain":                                     # Arrow Rain: loosed at the sky
        lines(s, [(8,22),(40,31),(72,22)], RED, 1, False)
        lines(s, [(8,22),(11,13),(26,8),(40,12),(54,8),(69,13),(72,22)], BLACK_L, 4)
        for x, y in ((28,4),(40,2),(52,4)): bolt(s, (x,y+14), (x+(x-40)//4,y+3))
        arm(s, (22,40), (22,18)); arm(s, (58,40), (56,28))
    else:                                                    # Reload: slumped and open
        lines(s, [(5,68),(40,76)], RED_D, 1, False)
        lines(s, [(4,60),(7,72),(20,77),(34,73),(44,77)], BLACK_L, 4)
        arm(s, (22,45), (20,66)); arm(s, (58,45), (60,62))
        bolt(s, (62,63), (52,48))
        for x, y, r in ((15,22,4),(9,15,3),(66,24,4),(71,16,3),(74,9,2)):
            s.part(lambda d: d.ellipse((x-r,y-r,x+r,y+r), fill=STEAM), False)
    return s.im

if __name__ == "__main__":
    sheet = Image.new("RGBA", (N * len(FRAMES), N))
    for i, name in enumerate(FRAMES):
        sheet.paste(archer(name), (i * N, 0))
    sheet.save(os.path.join(ROOT, "sprites", "monsters", "stalker.png"))
