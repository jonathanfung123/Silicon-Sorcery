"""The Storm Twins at higher detail: Sirocco, Simoom and the two joined. Needs Pillow.
`python3 twins_refined.py` writes the sheets. Light comes from the top left."""
import math, os, random
from PIL import Image, ImageChops, ImageDraw, ImageFilter
from draw import C, font, OUT

def ramp(*hexes):                       # outline, deep shadow, shadow, base, light, shine
    return [C(h) for h in hexes]

SKYS  = ramp("1d2a4a", "37538a", "5577b0", "7fa6d8", "aaceee", "e0f2ff")
SANDS = ramp("4a2812", "7e4a20", "ad6d30", "d6984e", "efbd78", "ffe2ad")
CLOUD = ramp("1c2036", "333a5a", "4a5378", "67719a", "8f9ac0", "c0c9e4")
HAIRS = ramp("3a4570", "6a77a6", "93a0c8", "bcc7e6", "e2e9fb", "ffffff")
HAIRD = ramp("3a1c0c", "602f14", "86471e", "ab622a", "cf8a3e", "efb766")
GOLDS = ramp("4a2e08", "7c5210", "a8761a", "d9a62e", "f6d060", "fff2b8")
LAPIS = ramp("0c1434", "18265c", "253c84", "355aae", "5c86d6", "a8c8ff")
LINEN = ramp("4e4028", "80704c", "aa9870", "d2c298", "ece0bc", "fffaea")
DUNE  = ramp("46300f", "6b4a22", "8c6634", "a88248", "c4a064", "dfc08a")
GLASS = ramp("2c4a52", "4e8088", "74aab0", "a2d2d2", "d2f2ee", "ffffff")
METAL = ramp("0e0f16", "1d1f2a", "30333f", "4a4e5e", "6c7184", "9ba0b4")
CYANS = ramp("07303f", "0d5670", "1a86a8", "35d6ff", "8cecff", "e4fdff")

# ------------------------------------------------------------------ the idle loop

FRAMES = 16
PHASE = None            # None for a still; 0 up to 1 through the idle loop

def wave(offset=0.0, amp=1):
    return 0 if PHASE is None else int(round(amp*math.sin(2*math.pi*(PHASE+offset))))

def sparks(rng):
    """Lightning redraws every other frame; a still keeps its own."""
    return rng if PHASE is None else random.Random(40 + int(PHASE*FRAMES)//2)

def blinking(at):
    return PHASE is not None and int(PHASE*FRAMES) == at

# ------------------------------------------------------------------ shapes

def curve(points, steps=8):
    """A smooth closed outline through the points."""
    n, out = len(points), []
    for i in range(n):
        p0, p1, p2, p3 = (points[(i+k-1) % n] for k in range(4))
        for j in range(steps):
            t = j/steps
            out.append(tuple(0.5*(2*p1[a] + (-p0[a]+p2[a])*t + (2*p0[a]-5*p1[a]+4*p2[a]-p3[a])*t*t
                                  + (-p0[a]+3*p1[a]-3*p2[a]+p3[a])*t**3) for a in (0, 1)))
    return out

def bez(a, b, c, d, t):
    u = 1-t
    return tuple(u**3*a[i] + 3*u*u*t*b[i] + 3*u*t*t*c[i] + t**3*d[i] for i in (0, 1))

class Canvas:
    def __init__(self, n):
        self.n, self.im = n, Image.new("RGBA", (n, n))

    def mask(self, fn):
        m = Image.new("L", (self.n, self.n))
        fn(ImageDraw.Draw(m))
        return m

    def shade(self, m, r, lit=3, dark=5, outline=True, flat=False):
        """Lays a shape down: rim lit to the top left, shadowed to the lower right."""
        def moved(dx, dy):
            return ImageChops.offset(m, dx, dy)
        layer = Image.new("RGBA", self.im.size)
        layer.paste(r[3], mask=m)
        if not flat:
            for off, col in ((dark*2, 2), (dark, 1)):
                layer.paste(r[col], mask=ImageChops.subtract(m, moved(-off, -off)))
            layer.paste(r[4], mask=ImageChops.subtract(m, moved(lit, lit)))
            layer.paste(r[5], mask=ImageChops.subtract(m, moved(1, 2)))
        if outline:
            edge = ImageChops.subtract(m.filter(ImageFilter.MaxFilter(3)), m)
            self.im.paste(r[0], mask=edge)
        self.im.alpha_composite(layer)

    def blob(self, points, r, **kw):
        self.shade(self.mask(lambda d: d.polygon(curve(points), fill=255)), r, **kw)

    def poly(self, points, r, **kw):
        self.shade(self.mask(lambda d: d.polygon(points, fill=255)), r, **kw)

    def oval(self, cx, cy, rx, ry, r, **kw):
        self.shade(self.mask(lambda d: d.ellipse((cx-rx, cy-ry, cx+rx, cy+ry), fill=255)), r, **kw)

    def limb(self, a, b, c, d, w0, w1, r, **kw):
        """A tapering stroke along a curve: arms, hair, tails."""
        def fn(draw):
            for i in range(61):
                t = i/60
                x, y = bez(a, b, c, d, t)
                w = w0 + (w1-w0)*t
                draw.ellipse((x-w, y-w, x+w, y+w), fill=255)
        self.shade(self.mask(fn), r, **kw)

    def line(self, points, col, w=1):
        ImageDraw.Draw(self.im).line(points, fill=col, width=w, joint="curve")

    def dot(self, x, y, col, s=1):
        ImageDraw.Draw(self.im).rectangle((x, y, x+s-1, y+s-1), fill=col)

    def glow(self, cx, cy, radius, col, strength=110):
        halo = Image.new("RGBA", self.im.size)
        d = ImageDraw.Draw(halo)
        for k in range(4, 0, -1):
            r = radius*k/4
            d.ellipse((cx-r, cy-r, cx+r, cy+r), fill=col[:3] + (strength*(5-k)//4,))
        self.im.alpha_composite(halo)

def bolt(c, a, b, rng, forks=2, w=2):
    pts = [a]
    for i in range(1, 6):
        f = i/6
        pts.append((a[0]+(b[0]-a[0])*f + rng.randint(-4, 4), a[1]+(b[1]-a[1])*f + rng.randint(-4, 4)))
    pts.append(b)
    c.line(pts, CYANS[3], w+1)
    c.line(pts, CYANS[5], 1)
    for i in rng.sample(range(1, 6), forks):
        x, y = pts[i]
        end = (x + rng.randint(-9, 9), y + rng.randint(-9, 9))
        c.line([(x, y), ((x+end[0])//2 + rng.randint(-2, 2), (y+end[1])//2), end], CYANS[4])

# ------------------------------------------------------------------ the parts they share

SWAY = 0.75             # how far Simoom's hair and ears move with the loop and the body
EAR_SWAY = SWAY*0.6     # ...the ears less than the hair

def hair(c, cx, cy, r, side=None, wild=0, top=True, drag=(0, 0)):
    """Locks streaming out and up. `side` -1 or 1 keeps them to one side. Each lock
    sways on its own beat, and all of them trail by `drag` (x, y) when the body moves."""
    locks = ((-1, (-12,-8), (-30,-18), (-46,-8-wild), 8), (-1, (-14,0), (-30,0), (-42,12-wild), 7),
             (-1, (-10,8), (-22,14), (-26,30-wild), 5), (1, (12,-8), (30,-18), (46,-8-wild), 8),
             (1, (14,0), (30,0), (42,12-wild), 7), (1, (10,8), (22,14), (26,30-wild), 5))
    for k, (s, a, b, end, w) in enumerate(locks):
        if side is None or s == side:
            # longer locks swing further; each starts its sway at its own point in the loop
            jx = round(SWAY*(wave(0.13*k + 0.05, 3) + drag[0]))
            jy = round(SWAY*(wave(0.13*k + 0.3, 3) + drag[1]))
            c.limb((cx+s*8, cy-6), (cx+a[0]+jx//3, cy+a[1]+jy//3), (cx+b[0]+jx*2//3, cy+b[1]+jy*2//3),
                   (cx+end[0]+jx, cy+end[1]+jy), w, 1, r)
    for k, (dx, tip, w) in enumerate(((-9, (-14,-30), 5), (0, (6,-38-wild), 7), (9, (18,-27), 5)) if top else ()):
        if side is None or (dx*side >= 0):
            jx = round(SWAY*(wave(0.21*k + 0.6, 2) + drag[0]))
            jy = round(SWAY*(wave(0.21*k + 0.85, 2) + drag[1]))
            c.limb((cx+dx, cy-10), (cx+dx-3, cy-20), (cx+tip[0]-5+jx//2, cy+tip[1]+6+jy//2),
                   (cx+tip[0]+jx, cy+tip[1]+jy), w, 1, r)

def head(c, cx, cy, skin, eyes="lit", mouth="calm"):
    for s in (-1, 1):                                                    # pointed ears with a ring
        c.poly([(cx+s*13,cy-4), (cx+s*24,cy-11), (cx+s*15,cy+7)], skin, lit=2, dark=3)
        c.oval(cx+s*16, cy+10, 3, 3, GOLDS, lit=1, dark=1)
    c.blob([(cx-15,cy-8), (cx-11,cy-16), (cx,cy-18), (cx+11,cy-16), (cx+15,cy-8), (cx+14,cy+5),
            (cx+8,cy+14), (cx,cy+19), (cx-8,cy+14), (cx-14,cy+5)], skin, lit=3, dark=4)
    for s in (-1, 1):
        c.line([(cx+s*12,cy-6), (cx+s*7,cy-5), (cx+s*3,cy-2)], skin[0], 2)            # brow
        eye = [(cx+s*11,cy-2), (cx+s*7,cy-3), (cx+s*3,cy+1), (cx+s*8,cy+2)]
        if eyes == "shut":
            c.line([(cx+s*11,cy), (cx+s*7,cy+2), (cx+s*3,cy+1)], skin[0], 2)
        else:
            c.glow(cx+s*7, cy, 7, CYANS[3], 80)
            c.poly(eye, [skin[0]]+[CYANS[5]]*5, flat=True)
            c.dot(cx+s*7-1, cy-1, CYANS[3], 2)
        c.line([(cx+s*11,cy+5), (cx+s*9,cy+8)], skin[2], 2)                          # cheek line
    c.line([(cx+1,cy-1), (cx+2,cy+6), (cx-1,cy+7)], skin[1])                          # nose
    c.line([(cx-1,cy-1), (cx,cy+5)], skin[5])
    if mouth == "open":
        c.oval(cx, cy+11, 4, 3, [skin[0]]+[skin[1]]*5, flat=True)
    else:
        c.line([(cx-4,cy+11), (cx,cy+10), (cx+4,cy+11)], skin[0])
        c.line([(cx-2,cy+13), (cx+2,cy+13)], skin[4])
    c.dot(cx-1, cy+16, skin[2], 3)

def jackal_ears(c, cx, cy, wild=0, skin=SANDS, dark=HAIRD, drag=(0, 0)):
    """Tall ears, each turning and twitching on its own (one flicks once a loop), and
    pushed back by `drag` (x, y) when the head moves."""
    for s in (-1, 1):
        flick = 4 if PHASE is not None and s == 1 and int(PHASE*FRAMES) in (9, 10) else 0
        tx = s*wild + round(EAR_SWAY*(s*(wave(0.17 + 0.41*(s > 0), 2) + flick) + drag[0]))   # the tip, turned out or in
        ty = round(EAR_SWAY*(wave(0.42 + 0.29*(s > 0), 2) + flick/2 + drag[1]))
        c.poly([(cx+s*5,cy-10), (cx+s*15+tx,cy-44+ty), (cx+s*20+tx,cy-36+ty), (cx+s*19,cy-4)], skin, lit=3, dark=4)
        c.poly([(cx+s*9,cy-12), (cx+s*15+tx,cy-35+ty), (cx+s*16,cy-10)], dark, lit=1, dark=2)
        c.line([(cx+s*12,cy-14), (cx+s*15+tx,cy-29+ty)], dark[0])

def jackal_head(c, cx, cy, mouth="calm", skin=SANDS, dark=HAIRD, eyes="lit", drag=(0, 0)):
    """Front on: broad at the brow, narrowing to a long dark muzzle."""
    jackal_ears(c, cx, cy, 3 if mouth == "open" else 0, skin, dark, drag)
    for s in (-1, 1):
        c.oval(cx+s*17, cy+9, 3, 4, GOLDS, lit=1, dark=1)
    c.blob([(cx-15,cy-9), (cx-8,cy-15), (cx,cy-16), (cx+8,cy-15), (cx+15,cy-9), (cx+18,cy+3),
            (cx+10,cy+9), (cx+6,cy+14), (cx-6,cy+14), (cx-10,cy+9), (cx-18,cy+3)], skin, lit=3, dark=4)
    for s in (-1, 1):                                                    # ruff, brow and eyes
        c.line([(cx+s*15,cy+2), (cx+s*11,cy+7), (cx+s*14,cy+7)], skin[1], 2)
        c.line([(cx+s*14,cy-8), (cx+s*8,cy-6), (cx+s*3,cy-1)], dark[0], 2)
        if eyes == "shut":
            c.line([(cx+s*15,cy-4), (cx+s*10,cy-1), (cx+s*5,cy)], dark[0], 2)
            continue
        c.glow(cx+s*10, cy-3, 8, CYANS[3], 110)
        c.poly([(cx+s*16,cy-7), (cx+s*10,cy-6), (cx+s*5,cy), (cx+s*12,cy+1)], [dark[0]]+[CYANS[5]]*5, flat=True)
        c.line([(cx+s*10,cy-4), (cx+s*10,cy-1)], CYANS[0], 2)
        c.line([(cx+s*14,cy), (cx+s*17,cy+3)], dark[0], 2)              # the painted eye line
    if mouth == "open":                                                  # the lower jaw dropped
        c.poly([(cx-7,cy+17), (cx+7,cy+17), (cx+5,cy+30), (cx,cy+33), (cx-5,cy+30)], dark, lit=2, dark=3)
        c.poly([(cx-5,cy+18), (cx+5,cy+18), (cx+3,cy+27), (cx-3,cy+27)], [dark[0]]*6, flat=True)
        for s in (-1, 1): c.poly([(cx+s*5,cy+18), (cx+s*2,cy+18), (cx+s*4,cy+24)], [LINEN[0]]+[LINEN[5]]*5, flat=True)
    # the muzzle, standing out toward the player
    c.blob([(cx-3,cy-1), (cx,cy-3), (cx+3,cy-1), (cx+8,cy+11), (cx+7,cy+18), (cx,cy+21), (cx-7,cy+18),
            (cx-8,cy+11)], skin, lit=3, dark=3)
    c.blob([(cx-7,cy+9), (cx,cy+7), (cx+7,cy+9), (cx+6,cy+18), (cx,cy+21), (cx-6,cy+18)], dark, lit=2, dark=3, outline=False)
    c.line([(cx,cy-1), (cx,cy+9)], skin[5])
    c.blob([(cx-5,cy+11), (cx,cy+9), (cx+5,cy+11), (cx+2,cy+16), (cx-2,cy+16)], METAL, lit=2, dark=2)
    c.line([(cx,cy+16), (cx,cy+19)], METAL[0])
    if mouth != "open":
        c.line([(cx-5,cy+18), (cx,cy+19), (cx+5,cy+18)], dark[0])

def feathers(c, cx, cy, wild=0):
    """A fan of long plumes behind the head, in place of hair."""
    for s in (-1, 1):
        for tip, w in (((46,-12-wild), 7), ((44,6-wild), 6), ((32,24-wild), 5)):
            end = (cx+s*tip[0], cy+tip[1])
            c.limb((cx+s*8,cy-4), (cx+s*20,cy-10), (cx+s*(tip[0]-10),cy+tip[1]-8), end, w, 1, HAIRS)
            c.line([(cx+s*18,cy-6+tip[1]//5), (cx+s*(tip[0]-8),cy+tip[1]-3)], HAIRS[1])
            c.limb(end, end, (end[0]+s*3,end[1]+2), (end[0]+s*5,end[1]+4), 2, 0.6, LAPIS, lit=1, dark=1)
    for dx, tip, w in ((-8,(-15,-34),4), (0,(0,-42-wild),5), (8,(15,-34),4)):
        c.limb((cx+dx,cy-10), (cx+dx,cy-22), (cx+tip[0],cy+tip[1]+10), (cx+tip[0],cy+tip[1]), w, 1, HAIRS)
        c.oval(cx+tip[0], cy+tip[1]+3, 2, 3, LAPIS, lit=1, dark=1)

def falcon_head(c, cx, cy, mouth="calm", eyes="lit"):
    for s in (-1, 1): c.oval(cx+s*17, cy+10, 3, 4, GOLDS, lit=1, dark=1)
    c.blob([(cx-16,cy-9), (cx-9,cy-17), (cx,cy-18), (cx+9,cy-17), (cx+16,cy-9), (cx+17,cy+5),
            (cx+9,cy+15), (cx,cy+19), (cx-9,cy+15), (cx-17,cy+5)], SKYS, lit=3, dark=4)
    for s in (-1, 1):                                                    # pale cheek patches
        c.blob([(cx+s*4,cy+2), (cx+s*12,cy+3), (cx+s*13,cy+10), (cx+s*7,cy+15), (cx+s*3,cy+10)],
               HAIRS, lit=1, dark=2, outline=False)
        for k in (0, 5):                                                 # feather ticks
            c.line([(cx+s*15,cy+k), (cx+s*12,cy+k+4)], SKYS[1])
        c.line([(cx+s*16,cy-10), (cx+s*9,cy-8), (cx+s*2,cy-1)], LAPIS[0], 3)           # fierce brow
        if eyes == "shut":
            c.line([(cx+s*15,cy-2), (cx+s*11,cy), (cx+s*7,cy)], LAPIS[0], 2)
        else:
            c.glow(cx+s*11, cy-2, 8, CYANS[3], 110)
            c.oval(cx+s*11, cy-2, 5, 4, [LAPIS[0]]+[CYANS[5]]*5, flat=True)
            c.dot(cx+s*11-1, cy-3, LAPIS[0], 3)
            # a heavy lid slanting down to the beak: a hunter's look, not an owl's
            c.poly([(cx+s*17,cy-8), (cx+s*5,cy-5), (cx+s*5,cy-1), (cx+s*17,cy-4)], LAPIS, lit=1, dark=2)
        # the falcon's painted tear, as on the old tombs
        c.line([(cx+s*11,cy+3), (cx+s*12,cy+10), (cx+s*9,cy+13)], LAPIS[0], 2)
        c.line([(cx+s*13,cy-1), (cx+s*17,cy+2)], LAPIS[0], 2)
    drop = 5 if mouth == "open" else 0
    if drop:
        c.poly([(cx-5,cy+9), (cx+5,cy+9), (cx,cy+23)], GOLDS, lit=1, dark=2)
        c.poly([(cx-3,cy+10), (cx+3,cy+10), (cx,cy+18)], [GOLDS[0]]*6, flat=True)
    # the hooked beak
    c.blob([(cx-4,cy-1), (cx,cy-3), (cx+4,cy-1), (cx+5,cy+7), (cx+3,cy+11), (cx,cy+18-drop), (cx-3,cy+11),
            (cx-5,cy+7)], GOLDS, lit=2, dark=3)
    c.line([(cx,cy-2), (cx,cy+9)], GOLDS[5])
    for sx in (-3, 2): c.dot(cx+sx, cy+4, GOLDS[0], 2)
    c.poly([(cx-2,cy+12-drop//2), (cx+2,cy+12-drop//2), (cx,cy+17-drop)], METAL, lit=1, dark=1)

def circlet(c, x0, x1, y, gems):
    c.blob([(x0,y), ((x0+x1)//2,y-3), (x1,y), (x1-1,y+6), ((x0+x1)//2,y+4), (x0+1,y+6)], GOLDS, lit=1, dark=2)
    for x in range(x0+4, x1-2, 6): c.dot(x, y+2, GOLDS[1], 2)
    for gx, big in gems:
        c.poly([(gx,y-9-big), (gx+7,y), (gx,y+8), (gx-7,y)], GOLDS, lit=2, dark=2)
        c.oval(gx, y, 4, 5, LAPIS, lit=2, dark=2)
        c.dot(gx-2, y-3, LAPIS[5], 2)

def torso(c, cx, y, skin):
    c.blob([(cx-9,y-8), (cx+9,y-8), (cx+23,y-1), (cx+19,y+14), (cx+11,y+30), (cx+13,y+40),
            (cx-13,y+40), (cx-11,y+30), (cx-19,y+14), (cx-23,y-1)], skin, lit=4, dark=6)
    for s in (-1, 1):
        c.line([(cx+s*2,y+13), (cx+s*8,y+15), (cx+s*15,y+10)], skin[1], 2)           # chest
        c.line([(cx+s*3,y+11), (cx+s*10,y+12)], skin[4])
        c.line([(cx+s*5,y+22), (cx+s*7,y+34)], skin[2])
    c.line([(cx,y+16), (cx,y+36)], skin[1])

def collar(c, cx, y, half=19):
    c.blob([(cx-half,y), (cx-9,y-2), (cx,y+1), (cx+9,y-2), (cx+half,y), (cx+half-6,y+7),
            (cx,y+12), (cx-half+6,y+7)], GOLDS, lit=2, dark=2)
    for i, dx in enumerate(range(-half+7, half-5, 7)):
        dy = int(5*(1-abs(dx)/half))
        c.oval(cx+dx+1, y+3+dy, 2, 2, LAPIS if i % 2 == 0 else GOLDS, lit=1, dark=1)

def sash(c, cx, y, w=16):
    c.blob([(cx-w,y), (cx,y+2), (cx+w,y), (cx+w-1,y+7), (cx,y+10), (cx-w+1,y+7)], GOLDS, lit=2, dark=2)
    c.poly([(cx-7,y+6), (cx+7,y+6), (cx+9,y+22), (cx+4,y+19), (cx,y+26), (cx-4,y+19), (cx-9,y+22)],
           LAPIS, lit=2, dark=2)
    for dx in (-3, 3): c.line([(cx+dx*0.7,y+8), (cx+dx*1.4,y+19)], LAPIS[1])
    c.line([(cx-7,y+17), (cx,y+21), (cx+7,y+17)], GOLDS[4])
    c.oval(cx, y+5, 4, 4, LAPIS, lit=1, dark=2)

def cable(c, a, b, d, e, live=True):
    pts = [bez(a, b, d, e, i/40) for i in range(41)]
    c.line(pts, METAL[0], 5)
    c.line(pts, METAL[3], 3)
    for i in range(3, 40, 4):
        x, y = pts[i]
        c.dot(int(x)-1, int(y)-1, METAL[5], 2)
        c.dot(int(x), int(y)+1, METAL[1], 2)
    if live:
        run = 0 if PHASE is None else int(PHASE*20)
        for i in (9 + run, 25 + run % 15): c.glow(*pts[i], 4, CYANS[3], 130); c.dot(int(pts[i][0]), int(pts[i][1]), CYANS[5], 2)

def plug(c, x, y, r=7, live=True):
    c.oval(x, y, r, r, METAL, lit=2, dark=2)
    for k in range(6):
        a = k*math.pi/3
        c.dot(int(x+math.cos(a)*(r-2)), int(y+math.sin(a)*(r-2)), METAL[5])
    if live: c.glow(x, y, r+5+wave(0, 2), CYANS[3], 90)
    c.oval(x, y, r//2, r//2, CYANS if live else METAL, lit=1, dark=1)
    if live: c.dot(x-1, y-1, CYANS[5], 2)

def arm(c, shoulder, elbow, hand, skin):
    mid1 = ((shoulder[0]+elbow[0])/2, (shoulder[1]+elbow[1])/2)
    c.limb(shoulder, mid1, mid1, elbow, 7, 5, skin, lit=2, dark=3)
    mid2 = ((elbow[0]+hand[0])/2, (elbow[1]+hand[1])/2)
    c.limb(elbow, mid2, mid2, hand, 5, 3.5, skin, lit=2, dark=3)
    for f, w, hh in ((0.12, 6, 5), (0.82, 5, 6)):                         # arm ring and bracer
        a, b = (shoulder, elbow) if f < 0.5 else (elbow, hand)
        g = f if f < 0.5 else 0.72
        p = (a[0]+(b[0]-a[0])*g, a[1]+(b[1]-a[1])*g)
        q = (a[0]+(b[0]-a[0])*(g+0.2), a[1]+(b[1]-a[1])*(g+0.2))
        c.limb(p, p, q, q, w, w-1, GOLDS, lit=2, dark=2)

def open_hand(c, x, y, s, skin, up=True):
    k = -1 if up else 1
    c.oval(x, y, 5, 5, skin, lit=2, dark=2)
    for i, (dx, dy) in enumerate(((-7,5), (-3,10), (2,10), (6,7))):
        c.limb((x+dx*0.3, y+k*2), (x+dx*0.8, y+k*5), (x+dx, y+k*7), (x+dx, y+k*dy), 2, 1, skin, lit=1, dark=1)
    c.limb((x-s*3, y), (x-s*7, y+k), (x-s*9, y+k*3), (x-s*9, y+k*5), 2, 1, skin, lit=1, dark=1)

def fist(c, x, y, s, skin):
    """A clenched fist, knuckles to the front: for punches."""
    c.oval(x, y, 8, 7, skin, lit=2, dark=3)
    for k in (-4, 0, 4):
        c.line([(x+k-1, y-3), (x+k+1, y-3)], skin[5])
        c.line([(x+k-2, y-1), (x+k+2, y-1)], skin[1])
    c.line([(x-s*6, y+2), (x-s*2, y+5)], skin[1], 2)             # the thumb across
    c.oval(x, y+6, 7, 3, GOLDS, lit=1, dark=1)                   # a gold band at the wrist

def claws(c, x, y, s, skin, reach=18, up=False):
    """Three claws of glass from a hand, hanging down, or raised pointing up if `up`."""
    k = -1 if up else 1
    c.oval(x, y, 6, 6, skin, lit=2, dark=2)
    for i, dx in enumerate((-6, 0, 6)):
        tip = (x+dx+s*7, y+k*(reach-abs(dx)//2))
        c.limb((x+dx*0.6, y+k*3), (x+dx+s*1, y+k*8), (x+dx+s*3, y+k*13), tip, 3, 0.6, GLASS, lit=2, dark=2)
        c.oval(x+dx*0.7, y+k*3, 2, 2, skin, lit=1, dark=1)

def cloud(c, puffs, rng):
    puffs = [(x, y+wave(i*0.19, 2), r) for i, (x, y, r) in enumerate(puffs)]
    m = c.mask(lambda d: [d.ellipse((x-r, y-r*0.8, x+r, y+r*0.8), fill=255) for x, y, r in puffs])
    c.shade(m, CLOUD, lit=5, dark=7)
    for x, y, r in puffs:                                    # a curl inside each billow
        d = ImageDraw.Draw(c.im)
        d.arc((x-r*0.72, y-r*0.6, x+r*0.62, y+r*0.5), 190, 300, fill=CLOUD[4], width=2)
        d.arc((x-r*0.4, y-r*0.2, x+r*0.7, y+r*0.65), 10, 120, fill=CLOUD[1], width=2)

def grains(c, box, count, col, rng):
    for _ in range(count):
        x, y = rng.randint(box[0], box[2]), rng.randint(box[1], box[3])
        size = rng.choice((1, 1, 2))
        if PHASE is not None:                            # once round the box in a loop
            y = box[1] + int(y - box[1] + PHASE*(box[3]-box[1])) % (box[3]-box[1])
            x += wave(y/37, 3)
        c.dot(x, y, col, size)

def mound(c, cx, y, w, rng):
    c.blob([(cx-w,y+12), (cx-w*0.6,y+2), (cx-w*0.2,y-3), (cx+w*0.3,y), (cx+w*0.75,y+4), (cx+w,y+13),
            (cx+w*0.4,y+19), (cx-w*0.5,y+19)], DUNE, lit=3, dark=5)
    for k, f in ((3, 0.75), (9, 0.55)):
        c.line(curve([(cx-w*f,y+k+4), (cx,y+k), (cx+w*f,y+k+5), (cx,y+k+8)])[:17], DUNE[4])
    for _ in range(16):
        x, yy = rng.randint(int(cx-w), int(cx+w)), rng.randint(y+8, y+20)
        c.oval(x, yy, rng.randint(1, 3), rng.randint(1, 2), DUNE, lit=1, dark=1)

# ------------------------------------------------------------------ Sirocco

def sirocco(pose="idle", kind="face", hands=None, orbs=(True, True), wired=True):
    """`hands` ((elbow, hand) left, then right) poses the arms; `orbs` says which hands
    still hold their lightning, and without `wired` the cable is left for the caller to
    draw (see twins_moves.py)."""
    c, rng = Canvas(160), random.Random(4)
    fall = pose == "fall"
    dy = {"fall": 28, "cast": -3, "idle": 0}[pose]
    cx, hy = 80, 46+dy
    if not fall: c.glow(80, 126, 52, CYANS[3], 40)
    # the cloud behind, then the body thinning into it
    cloud(c, [(32,132,16), (128,132,16), (54,126,17), (106,126,17)], rng)
    lean = 10 if pose == "cast" else -6 if fall else 0
    wild = lean + wave(0.2, 3)
    spark = sparks(rng)
    if kind == "falcon": feathers(c, cx, hy, lean//2 + wave(0.2, 3))
    else: hair(c, cx, hy, HAIRS, wild=wild, top=kind != "jackal")
    c.limb((cx,hy+54), (cx+2,hy+72), (cx-22,114), (cx+4,136), 13, 3, SKYS)
    c.limb((cx-8,hy+56), (cx-30,hy+66), (cx+26,hy+76), (cx+22,132), 6, 1, CLOUD)
    c.limb((cx+8,hy+58), (cx+34,hy+70), (cx-30,110), (cx-24,134), 5, 1, SKYS)
    torso(c, cx, hy+22, SKYS)
    hands = {"idle": (((cx-34,hy+46), (cx-52,hy+36)), ((cx+34,hy+46), (cx+52,hy+36))),
             "cast": (((cx-40,hy+20), (cx-44,hy-14)), ((cx+40,hy+20), (cx+44,hy-14))),
             "fall": (((cx-32,hy+52), (cx-40,hy+74)), ((cx+32,hy+52), (cx+40,hy+74)))}[pose] \
        if hands is None else [((cx+e[0], hy+e[1]), (cx+h[0], hy+h[1])) for e, h in hands]
    hands = [((e[0], e[1]+wave(0.1*s, 1)), (h[0], h[1]+wave(0.15+0.1*s, 3))) for s, (e, h) in zip((-1, 1), hands)]
    for s, (elbow, hand) in zip((-1, 1), hands):
        arm(c, (cx+s*21,hy+24), elbow, hand, SKYS)
    sash(c, cx, hy+57)
    eyes, mouth = "shut" if fall or blinking(11) else "lit", "open" if pose == "cast" else "calm"
    if kind == "face":
        head(c, cx, hy, SKYS, eyes=eyes, mouth=mouth)
        circlet(c, cx-17, cx+17, hy-15, [(cx, 2)])
    collar(c, cx, hy+24)
    if kind == "jackal":
        jackal_head(c, cx, hy, mouth, SKYS, CLOUD, eyes)
        circlet(c, cx-14, cx+14, hy-15, [(cx, 0)])
    elif kind == "falcon":
        falcon_head(c, cx, hy, mouth, eyes)
        circlet(c, cx-14, cx+14, hy-16, [(cx, 0)])
    if wired: cable(c, (cx+10,hy+38), (cx+30,hy+44), (cx+22,hy+82), (cx+44,128), live=not fall)
    plug(c, cx+9, hy+38, live=not fall)
    # the cloud in front
    front = [(30,144,13), (52,141,16), (80,147,15), (108,141,16), (130,144,13)]
    if fall: front = [(24,142,16), (52,146,15), (84,148,17), (116,145,15), (140,142,13)]
    cloud(c, front, rng)
    for s, (elbow, (x, y)), orb in zip((-1, 1), hands, orbs):
        if fall:
            open_hand(c, x, y, s, SKYS, up=False)
        elif not orb:
            open_hand(c, x, y, s, SKYS)
        else:
            c.glow(x, y-14, 17+wave(s*0.2, 2), CYANS[3], 120)
            open_hand(c, x, y, s, SKYS)
            c.oval(x, y-14, 6, 6, CYANS, lit=3, dark=2)
            c.dot(x-2, y-17, CYANS[5], 3)
            for end in ((x-18,y-24), (x+17,y-22), (x+s*8,y-32), (x-s*14,y-2)):
                bolt(c, (x, y-14), end, spark, forks=1, w=1)
    if pose == "cast":
        bolt(c, (cx-44,hy-28), (cx+44,hy-28), rng, forks=4, w=2)
    if not fall:
        for x in (36, 68, 100, 126): bolt(c, (x,146), (x+spark.randint(-8,8),159), spark, forks=1, w=1)
    return c.im

# ------------------------------------------------------------------ Simoom

def wraps(c, cx, y, skin_mask_rows):
    for k, (w, off, tilt) in enumerate(skin_mask_rows):
        c.poly([(cx-w,y+off), (cx+w,y+off-tilt), (cx+w,y+off-tilt+5), (cx-w,y+off+5)],
               LINEN, lit=1, dark=2)
        c.line([(cx-w+4,y+off+3), (cx+w-6,y+off-tilt+3)], LINEN[2])

def simoom(pose="up", jackal=False, hands=None, lean=0, slash=None, snarl=False, wired=True,
           claws_up=(False, False), drag=(0, 0)):
    """`hands` ((elbow, hand) left, then right) poses the arms, `lean` tips the upper body
    that many pixels sideways, `slash` ((four points of a curve, as the hands are given),
    fade) draws the claws' trail along it, `snarl` opens the jaws, and without `wired` the
    cable is left for the caller to draw; `claws_up` raises either hand's claws, and `drag`
    (x, y) blows the hair and ears back as the body moves
    (see twins_moves.py)."""
    c, rng = Canvas(160), random.Random(6)
    cx, given = 80, hands
    if pose == "under":
        for a, b, tip, w in (((62,138), (56,118), (46,104), 8), ((80,136), (84,106), (92,88), 11),
                             ((98,138), (108,122), (120,110), 7)):
            if not jackal: c.limb(a, ((a[0]+b[0])//2, b[1]+8), b, tip, w, 0.8, HAIRD)
        if jackal:
            jackal_ears(c, 80, 138, wild=3, drag=drag)
        mound(c, cx, 130, 58, rng)
        grains(c, (30, 84, 130, 134), 46, SANDS[4], rng)
        return c.im
    sweep = pose == "sweep"
    hy = (52 if not sweep else 55) + wave(0, 2) + abs(lean)//3
    hair(c, cx, hy, HAIRD, wild=8 if sweep else 0, top=not jackal, drag=drag)
    # a column of pouring sand for legs
    c.blob([(cx-13,hy+56), (cx+13,hy+56), (cx+19,hy+70), (cx+30,134), (cx+8,140), (cx-10,138),
            (cx-30,134), (cx-19,hy+70)], SANDS, lit=4, dark=7)
    for k in range(9):
        x = cx-22+k*5+rng.randint(-1, 1)
        c.line([(cx+(x-cx)*0.55,hy+66), (x+rng.randint(-3,3),136)], SANDS[2 if k % 2 else 4])
    if PHASE is not None:                                # the column pouring
        for k in range(11):
            x, run = cx-20+k*4, int(PHASE*40 + k*13) % 40
            c.line([(x, hy+68+run*0.9), (x+(x-cx)*0.05, hy+73+run*0.9)], SANDS[5])
    wraps(c, cx, hy, ((16,64,6), (19,72,-5), (23,80,7), (26,87,-4)))
    c.limb((cx+17,hy+68), (cx+34,hy+74), (cx+24,hy+88), (cx+40,126), 4, 1, LINEN, lit=1, dark=2)
    base = cx
    cx = base + lean                                     # the upper body leans; the column stays
    torso(c, cx, hy+22, SANDS)
    for off, tilt in ((38, 7), (47, -6)): wraps(c, cx, hy, ((14, off, tilt),))
    hands = (((cx-38,hy+38), (cx-50,hy+50)), ((cx+38,hy+38), (cx+50,hy+50)))
    if sweep:
        hands = (((cx-42,hy+22), (cx-56,hy+4)), ((cx+30,hy+50), (cx+10,hy+58)))
    if given is not None:
        hands = [((cx+e[0], hy+e[1]), (cx+h[0], hy+h[1])) for e, h in given]
    hands = [((e[0], e[1]+wave(0.1*s, 1)), (h[0], h[1]+wave(-0.12, 2))) for s, (e, h) in zip((-1, 1), hands)]
    for s, (elbow, hand) in zip((-1, 1), hands):
        arm(c, (cx+s*21,hy+24), elbow, hand, SANDS)
    sash(c, cx, hy+57)
    if not jackal:
        head(c, cx, hy, SANDS, mouth="open" if sweep else "calm")
        circlet(c, cx-17, cx+17, hy-15, [(cx, 2)])
    collar(c, cx, hy+24)
    if jackal:                                        # over the collar, so the muzzle clears it
        jackal_head(c, cx, hy, mouth="open" if sweep or snarl else "calm", eyes="shut" if blinking(5) else "lit",
                    drag=drag)
        circlet(c, cx-14, cx+14, hy-15, [(cx, 0)])
    if wired: cable(c, (cx-10,hy+38), (cx-30,hy+44), (cx-20,hy+80), (cx-42,138))
    plug(c, cx-9, hy+38)
    mound(c, base, 134, 60, rng)
    for s, (elbow, (x, y)), up in zip((-1, 1), hands, claws_up):
        claws(c, x, y, s, SANDS, reach=22 if sweep or slash or up else 18, up=up)
    if slash:                                            # three streaks of glass where the claws raked
        (p0, p1, p2, p3), fade = slash
        at = lambda p: (cx + p[0], hy + p[1] + 16)       # the claw tips, below the hand
        path = [bez(at(p0), at(p1), at(p2), at(p3), i/30) for i in range(31)]
        trail = Image.new("RGBA", c.im.size)
        d = ImageDraw.Draw(trail)
        for k in (-6, 0, 6):
            for i in range(1, len(path)):
                (x0, y0), (x1, y1) = path[i-1], path[i]
                t = i/30
                n = math.hypot(x1-x0, y1-y0) or 1
                ox, oy = -(y1-y0)/n*k*(0.4+0.6*t), (x1-x0)/n*k*(0.4+0.6*t)
                seg = [(x0+ox, y0+oy), (x1+ox, y1+oy)]
                alpha = int(255*fade*(0.25+0.75*t))
                d.line(seg, fill=GLASS[3][:3] + (alpha,), width=int(2+4*t))
                d.line(seg, fill=GLASS[5][:3] + (alpha,), width=int(1+2*t))
        c.im.alpha_composite(trail)
    if sweep:
        d = ImageDraw.Draw(c.im)
        for k, col in enumerate((GLASS[5], GLASS[4], GLASS[3])):
            d.arc((14+k*6, 36+k*6, 146-k*6, 156-k*6), 150-k*8, 236-k*14, fill=col, width=3-k)
    grains(c, (14, 92, 146, 146), 40, SANDS[4], rng)
    grains(c, (cx-30, hy+70, cx+30, 134), 30, SANDS[5], rng)
    return c.im

# ------------------------------------------------------------------ joined

def whirl(c, cx):
    """The whirl the joined twins stand on: one funnel, with bands wound round it."""
    funnel = [(cx-40,148), (cx,142), (cx+40,148), (cx+27,166), (cx+18,184), (cx+19,198), (cx+7,214),
              (cx-5,215), (cx-8,200), (cx-20,186), (cx-26,166)]
    shape = c.mask(lambda d: d.polygon(curve(funnel), fill=255))
    c.shade(shape, SANDS, lit=5, dark=9)
    bands = Image.new("RGBA", c.im.size)
    d = ImageDraw.Draw(bands)
    scroll = 0 if PHASE is None else int(PHASE*11)
    for y in range(146 - (0 if PHASE is None else 11) + scroll, 214, 11):
        w = max(10, 46 - (y-146)*6//11)
        for off, col, width in ((0, SANDS[1], 3), (3, SANDS[4], 2), (5, SANDS[5], 1)):
            d.arc((cx-w, y-12+off, cx+w+8, y+8+off), 5, 165, fill=col, width=width)
    c.im.paste(bands, mask=ImageChops.multiply(bands.split()[3], shape))
    for y, w, a, b in ((158,52,130,250), (176,38,300,60), (196,28,120,260)):    # wind flung off it
        turn = 0 if PHASE is None else PHASE*360
        ImageDraw.Draw(c.im).arc((cx-w, y-9, cx+w, y+9), a+turn, b+turn, fill=SANDS[4], width=2)

def haboob(pose="together", jackal=False, sky="face", sky_arms=None, sand_arms=None,
           orbs=(True, True), claws_up=(False, False), fists=(False, False, False, False), wired=True,
           front=(), layer=None):
    """`sky_arms` and `sand_arms` ((elbow, hand) left, then right, x from the middle and y
    as drawn) pose the upper and lower arms; `orbs` says which upper hands hold lightning,
    `claws_up` raises the lower claws, `fists` (upper left, upper right, lower left, lower
    right) clenches hands to punch, `front` lists arms (("sky" or "sand", 0 or 1)) drawn
    over the body, reaching across or out in front of it, and without `wired` the cables
    are left for the caller. `layer` draws only the "whirl" of sand below or only the
    "upper" body above it, for moving them apart (see twins_moves.py)."""
    c, rng = Canvas(224), random.Random(9)
    strain = pose == "strain"
    cx, split = 112, 15 if strain else 0
    left, right, hy = cx-21-split, cx+21+split, 62
    spark = sparks(rng)
    if layer != "whirl":
        c.glow(cx, 78, 100, CYANS[3], 26)
        cloud(c, [(34,112,24), (64,98,26), (160,98,26), (190,112,24), (20,134,17), (204,134,17),
                  (96,92,22), (128,92,22)], rng)
        if sky == "falcon":
            feathers(c, left, hy+4, 4+wave(0.2, 3))
        else:
            hair(c, left, hy, HAIRS, side=-1, wild=8, top=sky != "jackal")
        hair(c, right, hy, HAIRD, side=1, wild=8+wave(0.45, 3), top=not jackal)
    if layer != "upper":
        whirl(c, cx)
    if layer == "whirl":
        grains(c, (40, 140, 184, 220), 90, SANDS[4], rng)
        grains(c, (70, 170, 154, 220), 30, SANDS[5], rng)
        return c.im
    # four arms: the storm's above, the sand's below
    def limb_pair(kind, i):
        s = (-1, 1)[i]
        if kind == "sand":
            elbow, hand = (cx+s*58,124), (cx+s*(78+split//2), (146 if not strain else 162) + wave(0.6+0.1*s, 3))
            if sand_arms: elbow, hand = [(cx+p[0], p[1] + wave(0.6+0.1*s, 1)) for p in sand_arms[i]]
            arm(c, (cx+s*28,116), elbow, hand, SANDS)
            if fists[2+i]: fist(c, *hand, s, SANDS)
            else: claws(c, hand[0], hand[1], s, SANDS, reach=24, up=claws_up[i])
            return
        elbow, (x, y) = (cx+s*66,88), (cx+s*(84+split//2), (40 if not strain else 62) + wave(0.15+0.1*s, 3))
        if sky_arms: elbow, (x, y) = [(cx+p[0], p[1] + wave(0.15+0.1*s, 1)) for p in sky_arms[i]]
        arm(c, (cx+s*30,100), elbow, (x, y), SKYS)
        if fists[i]:
            fist(c, x, y, s, SKYS)
            return
        held = orbs[i] and not strain
        if held: c.glow(x, y-17, 22+wave(s*0.2, 2), CYANS[3], 130)
        open_hand(c, x, y, s, SKYS)
        if held:
            c.oval(x, y-17, 9, 9, CYANS, lit=4, dark=3)
            c.dot(x-3, y-21, CYANS[5], 4)
            for end in ((x-22,y-30), (x+22,y-28), (x+s*10,y-39), (x-s*22,y-4)):
                bolt(c, (x, y-17), end, spark, forks=2, w=1)
    for i in (0, 1):
        for kind in ("sky", "sand"):
            if (kind, i) not in front: limb_pair(kind, i)
    # one body, split down the middle
    body = [(cx-13,86), (cx+13,86), (cx+40,96), (cx+30,120), (cx+17,138), (cx+20,156), (cx-20,156),
            (cx-17,138), (cx-30,120), (cx-40,96)]
    whole = c.mask(lambda d: d.polygon(curve(body), fill=255))
    for skin, box in ((SKYS, (0, 0, cx-split//3, 224)), (SANDS, (cx+split//3, 0, 224, 224))):
        half = ImageChops.multiply(whole, c.mask(lambda d: d.rectangle(box, fill=255)))
        c.shade(half, skin, lit=5, dark=7)
    for s, skin in ((-1, SKYS), (1, SANDS)):
        c.line([(cx+s*4,115), (cx+s*15,118), (cx+s*27,110)], skin[1], 2)
        c.line([(cx+s*8,130), (cx+s*12,146)], skin[2], 2)
    if strain:
        seam = [(cx,92)] + [(cx+rng.randint(-5,5), y) for y in range(100,156,8)]
        c.line(seam, CYANS[3], 5); c.line(seam, CYANS[5], 2)
    sash(c, cx, 150, 24)
    mouth = "open" if strain else "calm"
    if sky == "face": head(c, left, hy+8, SKYS, mouth=mouth)
    if jackal: jackal_head(c, right, hy+8, mouth=mouth)
    else: head(c, right, hy+8, SANDS, mouth=mouth)
    if strain:
        circlet(c, left-17, left+17, hy-8, [(left, 3)])
        circlet(c, right-17, right+17, hy-8, [(right, 3)])
    else:
        circlet(c, left-17, right+17, hy-8, [(left, 0), (cx, 7), (right, 0)])
    collar(c, cx, 95, 28)
    if sky == "jackal": jackal_head(c, left, hy+8, mouth, SKYS, CLOUD)
    elif sky == "falcon": falcon_head(c, left, hy+8, mouth, "shut" if blinking(11) else "lit")
    if jackal: jackal_head(c, right, hy+8, mouth=mouth, eyes="shut" if blinking(5) else "lit")
    if jackal or sky != "face":                        # the crown again, over the animal heads
        if strain:
            circlet(c, left-15, left+15, hy-8, [(left, 0)])
            circlet(c, right-15, right+15, hy-8, [(right, 0)])
        else:
            circlet(c, left-17, right+17, hy-8, [(left, 0), (cx, 7), (right, 0)])
    if wired:
        cable(c, (cx-6,122), (cx-44,128), (cx-24,180), (cx-58,206), live=not strain)
        cable(c, (cx+6,122), (cx+44,128), (cx+24,180), (cx+58,206), live=not strain)
    plug(c, cx, 122, 12)
    for kind, i in front: limb_pair(kind, i)
    if strain:
        for end in ((cx-34,96), (cx+34,100), (cx-28,148), (cx+30,146)):
            bolt(c, (cx,122), end, rng, forks=2, w=1)
    if layer != "upper":
        grains(c, (40, 140, 184, 220), 90, SANDS[4], rng)
        grains(c, (70, 170, 154, 220), 30, SANDS[5], rng)
    return c.im

# ------------------------------------------------------------------ sheets

def sheet(name, title, frames, k=3):
    n = frames[0][0].width
    cw = n*k + 30
    im = Image.new("RGBA", (cw*len(frames), n*k + 140), C("c2a26b"))
    d = ImageDraw.Draw(im)
    d.rectangle((0, 0, im.width, 56), fill=C("3a2c1c"))
    d.text((20, 28), title, font=font(28), fill="white", anchor="lm")
    for i, (fr, label, note) in enumerate(frames):
        x = i*cw + 15
        d.ellipse((x+n*k*.14, n*k+26, x+n*k*.86, n*k+62), fill=C("a9895a"))
        im.alpha_composite(fr.resize((n*k, n*k), Image.NEAREST), (x, 62))
        d.text((i*cw+cw//2, n*k+88), label, font=font(28), fill="white", anchor="mm", stroke_width=2, stroke_fill=C("14101a"))
        d.text((i*cw+cw//2, n*k+120), note, font=font(19), fill="white", anchor="mm", stroke_width=2, stroke_fill=C("14101a"))
    im.save(os.path.join(OUT, name))

def sheets():
    sheet("storm_twins_sirocco.png", "SIROCCO, THE STORM ABOVE",
          [(sirocco("idle", "falcon"), "Aloft", "only shots reach it"), (sirocco("cast", "falcon"), "Thunderhead", "hands raised"),
           (sirocco("fall", "falcon"), "Grounded", "the opening")])
    sheet("storm_twins_simoom.png", "SIMOOM, THE SAND BELOW",
          [(simoom("under", True), "Below", "can't be hurt"), (simoom("up", True), "Surfaced", "the opening"),
           (simoom("sweep", True), "Claw Sweep", "claws drawn back")])
    sheet("twins_joined.png", "PHASE TWO: THE HABOOB",
          [(haboob("together", True, "falcon"), "Together", "storm above, sand below"),
           (haboob("strain", True, "falcon"), "Straining apart", "the opening")])

def jackal_sheets():
    sheet("simoom_jackal.png", "SIMOOM: A PROPOSAL WITH A JACKAL HEAD",
          [(simoom(), "As it is now", "for comparison"), (simoom(jackal=True), "Jackal, surfaced", "the opening"),
           (simoom("sweep", True), "Jackal, Claw Sweep", "jaws open"), (simoom("under", True), "Jackal, below", "its ears show")])
    sheet("twins_joined_jackal.png", "THE HABOOB, WITH THE JACKAL",
          [(haboob(jackal=True), "Together", "storm above, sand below"),
           (haboob("strain", True), "Straining apart", "the opening")])

def sirocco_sheets():
    for kind, label in (("jackal", "A JACKAL"), ("falcon", "A FALCON")):
        sheet(f"sirocco_{kind}.png", "SIROCCO AS " + label,
              [(sirocco("idle", kind), "Aloft", "only shots reach it"),
               (sirocco("cast", kind), "Thunderhead", "hands raised"),
               (sirocco("fall", kind), "Grounded", "the opening")])

def pairings():
    """Every pairing side by side: the two apart, then joined."""
    rows = (("1. As first drawn: two faces", "face", False), ("2. Two jackals", "jackal", True),
            ("3. Falcon and jackal", "falcon", True))
    k, w, h = 2, (160*2+224)*2 + 80, 224*2 + 60
    im = Image.new("RGBA", (w, h*len(rows) + 10), C("c2a26b"))
    d = ImageDraw.Draw(im)
    for i, (title, sky, jackal) in enumerate(rows):
        y = i*h
        d.rectangle((0, y, w, y+48), fill=C("3a2c1c"))
        d.text((20, y+24), title, font=font(28), fill="white", anchor="lm")
        x = 20
        for fr in (sirocco("idle", sky), simoom("up", jackal), haboob("together", jackal, sky)):
            big = fr.resize((fr.width*k, fr.height*k), Image.NEAREST)
            im.alpha_composite(big, (x, y + h - 8 - big.height))
            x += big.width + 20
    im.save(os.path.join(OUT, "twins_pairings.png"))

def animate(draw, float_by):
    """One loop of frames of what `draw` makes, on the sand, with room to rise and fall.
    `float_by` is how far it bobs; 0 for what stands on the ground."""
    global PHASE
    frames = []
    for i in range(FRAMES):
        PHASE = i/FRAMES
        art = draw()
        n, lift = art.width, wave(0, float_by)
        im = Image.new("RGBA", (n+16, n+20), C("c2a26b"))
        d = ImageDraw.Draw(im)
        if float_by:                                     # the shadow tightens as it rises
            w = n*0.30 + lift*1.5
            d.ellipse((n/2+8-w, n-2, n/2+8+w, n+14), fill=C("a9895a"))
        else:
            d.ellipse((n*0.1+8, n-14, n*0.9+8, n+10), fill=C("a9895a"))
        im.alpha_composite(art, (8, 8+lift))
        frames.append(im)
    PHASE = None
    return frames

def save_gif(name, frames, k):
    frames = [f.resize((f.width*k, f.height*k), Image.NEAREST).convert("RGB") for f in frames]
    strip = Image.new("RGB", (frames[0].width, frames[0].height*len(frames)))     # one palette for all
    for i, f in enumerate(frames): strip.paste(f, (0, i*f.height))
    palette = strip.quantize(255, dither=Image.Dither.NONE)
    out = [f.quantize(palette=palette, dither=Image.Dither.NONE) for f in frames]
    out[0].save(os.path.join(OUT, name), save_all=True, append_images=out[1:], duration=90, loop=0, disposal=1)

def animations():
    sky = animate(lambda: sirocco("idle", "falcon"), 4)
    sand = animate(lambda: simoom("up", True), 0)
    both = animate(lambda: haboob("together", True, "falcon"), 4)
    save_gif("anim_sirocco.gif", sky, 3)
    save_gif("anim_simoom.gif", sand, 3)
    save_gif("anim_haboob.gif", both, 3)
    # the three on one screen, feet on one line
    row = []
    for a, b, c in zip(sky, sand, both):
        im = Image.new("RGBA", (a.width+b.width+c.width, c.height), C("c2a26b"))
        x = 0
        for f in (a, b, c):
            im.alpha_composite(f, (x, c.height-f.height))
            x += f.width
        row.append(im)
    save_gif("anim_twins.gif", row, 2)

if __name__ == "__main__":
    animations()
    pairings()
    sheets()
