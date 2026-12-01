"""The Hollow Warden redesigned: a knot of thorn vines with a great red machine eye in the
middle of it. Concept art only; the game still draws the tree (tools/warden_sheet.py).
Needs Pillow. `python3 warden_vines.py` writes the sheet and the idle loop beside it.
Light comes from the top left; the greens are the forest trees'."""
import math, os, random
from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont

OUT = os.path.dirname(os.path.abspath(__file__))

def C(h): return tuple(int(h[i:i+2], 16) for i in (0, 2, 4)) + (255,)
def ramp(*hexes): return [C(h) for h in hexes]          # outline, deep shadow, shadow, base, light, shine

VINE  = ramp("1f3a32", "2e5446", "3d6c58", "4e8468", "6ea47e", "9cc89a")   # the forest's deep greens
VINED = ramp("182c28", "233f37", "2f5244", "3c6452", "548068", "7aa486")   # vines behind, in shade
BARK  = ramp("3c3024", "5a4834", "76604a", "927a5e", "b09878", "d2bc98")   # old woody stems
THORN = ramp("3a1e1a", "6a3226", "8e4a32", "b06a44", "d49a6a", "f2cfa4")   # rust-red thorns
METAL = ramp("0e0f16", "1d1f2a", "30333f", "4a4e5e", "6c7184", "9ba0b4")
RUST  = ramp("3a1c10", "5e2e16", "82441e", "a65e2a", "c8804a", "e8aa78")
REDS  = ramp("3a0a0e", "6e1018", "a8161e", "e8302a", "ff7a5a", "ffd8c4")
LEAF  = ramp("24402a", "345c38", "467848", "5c9458", "7eb46c", "aed490")
BACK, SHADOW = C("8fa874"), C("71885c")                  # forest floor

FRAMES, PHASE = 16, None            # PHASE: None for a still, 0 up to 1 through a loop

def wave(offset=0.0, amp=1.0):
    return 0.0 if PHASE is None else amp*math.sin(2*math.pi*(PHASE + offset))

# ------------------------------------------------------------------ drawing kit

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
    def __init__(self, w, h=None):
        self.w, self.h = w, h or w
        self.im = Image.new("RGBA", (self.w, self.h))

    def mask(self, fn):
        m = Image.new("L", (self.w, self.h))
        fn(ImageDraw.Draw(m))
        return m

    def shade(self, m, r, lit=3, dark=5, outline=True, flat=False):
        """Lays a shape down: rim lit to the top left, shadowed to the lower right."""
        moved = lambda dx, dy: ImageChops.offset(m, dx, dy)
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

    def line(self, points, col, w=1):
        ImageDraw.Draw(self.im).line(points, fill=col, width=w, joint="curve")

    def dot(self, x, y, col, s=1):
        ImageDraw.Draw(self.im).rectangle((x, y, x+s-1, y+s-1), fill=col)

    def glow(self, cx, cy, radius, col, strength=110):
        halo = Image.new("RGBA", self.im.size)
        d = ImageDraw.Draw(halo)
        for k in range(4, 0, -1):
            r = radius*k/4
            d.ellipse((cx-r, cy-r, cx+r, cy+r), fill=col[:3] + (int(strength*(5-k)/4),))
        self.im.alpha_composite(halo)

def font(size):
    for path in ("/System/Library/Fonts/Helvetica.ttc", "/Library/Fonts/Arial.ttf"):
        if os.path.exists(path): return ImageFont.truetype(path, size)
    return ImageFont.load_default()

# ------------------------------------------------------------------ vines

def vine(c, pts, w0, w1, skin=VINE, thorns=0.0, seed=0, curl=0, grooves=True):
    """A thorny vine along a curve (four points), `w0` thick at its root thinning to `w1`.
    `thorns` is how thickly hooked thorns grow along it; `curl` coils its tip round that
    many degrees (either way)."""
    rng = random.Random(seed)
    path = [bez(*pts, i/60) for i in range(61)]
    if curl:                                              # the tip winding round on itself
        (x0, y0), (x1, y1) = path[-2], path[-1]
        a = math.atan2(y1-y0, x1-x0)
        r = max(3, w1*3 + 4)
        cx, cy = x1 + math.cos(a + math.copysign(math.pi/2, curl))*r, y1 + math.sin(a + math.copysign(math.pi/2, curl))*r
        start = a - math.copysign(math.pi/2, curl)
        for k in range(1, 13):
            t = k/12
            ang = start + math.radians(curl)*t
            rr = r*(1 - 0.45*t)
            path.append((cx + math.cos(ang)*rr, cy + math.sin(ang)*rr))
    n = len(path) - 1
    widths = [w0 + (w1 - w0)*min(1, i/60) - (0.5*w1*(i-60)/12 if i > 60 else 0) for i in range(n + 1)]
    m = c.mask(lambda d: [d.ellipse((x-w, y-w, x+w, y+w), fill=255) for (x, y), w in zip(path, widths)])
    c.shade(m, skin, lit=2, dark=max(2, int(w0*0.45)))
    if grooves and w0 >= 4:                               # the twist of the stem
        for i in range(4, n - 2, 5):
            (x, y), w = path[i], widths[i]
            (nx, ny) = path[i+1]
            dx, dy = nx - x, ny - y
            l = math.hypot(dx, dy) or 1
            px, py = -dy/l, dx/l
            c.line([(x + px*w*0.7, y + py*w*0.7), (x - px*w*0.2 + dx*1.6, y - py*w*0.2 + dy*1.6)], skin[2])
    if thorns:                                            # hooked thorns, alternating sides
        side = 1
        i = rng.randint(3, 7)
        while i < n - 2:
            (x, y), w = path[i], widths[i]
            nx, ny = path[i+1]
            dx, dy = nx - x, ny - y
            l = math.hypot(dx, dy) or 1
            ux, uy, px, py = dx/l, dy/l, -dy/l*side, dx/l*side
            length = 2 + w*0.45 + rng.random()*1.5
            base = (x + px*w*0.8, y + py*w*0.8)
            tip = (base[0] + px*length + ux*length*0.6, base[1] + py*length + uy*length*0.6)    # raked toward the tip
            half = max(1.0, w*0.28)
            c.poly([(base[0] - ux*half, base[1] - uy*half), tip, (base[0] + ux*half, base[1] + uy*half)],
                   THORN, lit=1, dark=1, outline=w > 3)
            side = -side
            i += max(4, int(rng.uniform(8, 14)/thorns))
    return path

def bud(c, x, y, lit=1.0):
    """A red sensor light grown into the vines like a berry: the machine in the bramble."""
    c.glow(x, y, 5, REDS[3], int(90*lit))
    c.oval(x, y, 2, 2, REDS, lit=1, dark=1)
    c.dot(int(x) - 1, int(y) - 1, REDS[5])

def leaf(c, x, y, angle, size=6):
    a = math.radians(angle)
    tip = (x + math.cos(a)*size*1.6, y + math.sin(a)*size*1.6)
    px, py = -math.sin(a)*size*0.55, math.cos(a)*size*0.55
    mid = (x + math.cos(a)*size*0.7, y + math.sin(a)*size*0.7)
    c.poly([(x, y), (mid[0] + px, mid[1] + py), tip, (mid[0] - px, mid[1] - py)], LEAF, lit=1, dark=1)
    c.line([(x, y), (tip[0]*0.8 + x*0.2, tip[1]*0.8 + y*0.2)], LEAF[2])

# ------------------------------------------------------------------ the eye

def eye(c, cx, cy, r, opened=1.0, look=(0, 0), flare=0.0):
    """The machine eye: a riveted steel housing, an iris of shutter blades that opens and
    shuts, and behind it a glowing red lens with a slit pupil that turns to look."""
    c.glow(cx, cy, r*1.7 + flare*r, REDS[3], int(70 + 90*flare*opened))
    c.oval(cx, cy + 2, r + 5, r + 4, METAL, lit=3, dark=4)                 # the housing
    c.oval(cx, cy, r + 1, r + 1, METAL, lit=2, dark=3)
    for k in range(10):                                                    # rivets round it
        a = k*math.pi/5 + 0.3
        x, y = cx + math.cos(a)*(r + 3), cy + 2 + math.sin(a)*(r + 2.5)
        c.dot(int(x), int(y), METAL[5], 2)
        c.dot(int(x) + 1, int(y) + 1, METAL[1])
    for a0 in (2.3, 4.0):                                                  # rust streaking from the rivets
        x, y = cx + math.cos(a0)*(r + 3), cy + 2 + math.sin(a0)*(r + 3)
        c.line([(x, y), (x + 1, y + 7)], RUST[3], 2)
    lens = r - 3
    if opened > 0.05:                                                      # the lens, lit from inside
        c.oval(cx, cy, lens, lens, REDS, lit=3, dark=3, outline=False)
        lx, ly = cx + look[0]*lens*0.35, cy + look[1]*lens*0.3
        c.glow(lx, ly, lens*0.9, REDS[4], 90 + int(80*flare))
        d = ImageDraw.Draw(c.im)
        for rr, col in ((lens*0.72, REDS[2]), (lens*0.55, REDS[4])):       # rings in the glass
            d.ellipse((lx-rr, ly-rr, lx+rr, ly+rr), outline=col[:3] + (200,), width=1)
        pw = max(1.5, lens*0.16*(1 - 0.6*flare))                           # the slit pupil, narrowing as it flares
        c.blob([(lx, ly - lens*0.62), (lx + pw, ly), (lx, ly + lens*0.62), (lx - pw, ly)], [REDS[0]]*6, flat=True)
        c.dot(int(cx - lens*0.45), int(cy - lens*0.5), REDS[5], 3)           # the glint
        c.dot(int(cx - lens*0.25), int(cy - lens*0.62), REDS[5], 1)
    # the iris: six blades closing in toward the middle, leaving a hole `opened` wide
    hole = lens*opened
    blades = Image.new("L", c.im.size)
    d = ImageDraw.Draw(blades)
    d.ellipse((cx-lens, cy-lens, cx+lens, cy+lens), fill=255)
    if hole > 0.5:
        d.ellipse((cx-hole, cy-hole, cx+hole, cy+hole), fill=0)
    if opened < 0.98:
        c.shade(blades, METAL, lit=2, dark=2)
        for k in range(6):                                                 # the seams between blades
            a = k*math.pi/3 + 0.5*(1 - opened)
            x0, y0 = cx + math.cos(a)*max(hole, 1), cy + math.sin(a)*max(hole, 1)
            x1, y1 = cx + math.cos(a + 0.9)*lens, cy + math.sin(a + 0.9)*lens
            c.line([(x0, y0), (x1, y1)], METAL[1])
    c.line([(cx - r*0.6, cy - r*0.75), (cx - r*0.1, cy - r*0.95)], METAL[5])  # light on the rim

def cable(c, pts, live=True):
    path = [bez(*pts, i/30) for i in range(31)]
    c.line(path, METAL[0], 5)
    c.line(path, METAL[3], 3)
    for i in range(3, 29, 5):
        x, y = path[i]
        c.dot(int(x) - 1, int(y) - 1, METAL[5], 2)
    if live:
        run = 0 if PHASE is None else int(PHASE*30)
        x, y = path[(8 + run) % 30]
        c.glow(x, y, 4, REDS[3], 120)
        c.dot(int(x), int(y), REDS[5], 2)

# ------------------------------------------------------------------ the Warden

W, H = 300, 240
CX, EYE_Y, GROUND = 150, 136, 214
SLIME = ramp("2e4a3a", "4a6e54", "6e9474", "9cc09a", "c8e2bc", "f0fff0")
EARTH = ramp("1a120a", "33251a", "4a3826", "625036", "7c684a", "988462")
STONE = ramp("26262a", "3e3e44", "56565e", "707078", "8c8c94", "aeaeb6")

def ell(cx, cy, rx, ry, a, k=1.0):
    return (cx + math.cos(a)*rx*k, cy + math.sin(a)*ry*k)

def warden(pose="idle"):
    """One picture of the Warden: a mound of tangled thorn vines rooted to the spot, the machine
    eye in the middle of it. Poses: asleep (sunk low, the eye shut), idle, flare (Spore
    Burst), volley (Thorn Volley), lash (Vine Lash), plunge (Root Eruption)."""
    c = Canvas(W, H)
    asleep = pose == "asleep"
    torn = pose in ("exposed", "eyehit")                   # the root taps all broken: the eye torn loose
    fed = not asleep and not torn
    w = lambda off, amp=1.0: wave(off, amp)
    sink = 22 if asleep else 0
    # the body: a long low mound, the head end to the right and taller, the tail tapering left
    bx, by = CX - 4, GROUND - 74 + sink
    rx, ry = 94, 54 - sink*0.5
    heave = lambda a: w(a/(2*math.pi) + 0.1, 3)          # a slow swell rolling along it, like a slug's
    rng = random.Random(1)

    # rooted where it stands: surface roots spread out over the ground on both sides, humping up
    # and diving back into the soil, the way an old tree's do
    d = ImageDraw.Draw(c.im)
    for s in (-1, 1):
        for k in range(4):
            x0 = CX + s*(30 + k*12)
            reach = 70 + k*16 + rng.randint(-6, 6)
            x3 = CX + s*min(reach + 40, 140)
            hump = 10 + rng.randint(0, 8) - k*2
            path = vine(c, ((x0, GROUND - 8), (x0 + s*reach*0.35, GROUND - 8 - hump), (x0 + s*reach*0.75, GROUND - hump*0.6),
                     (x3, GROUND + 3)), 8 - k, 2.5, BARK if k % 2 == 0 else VINED, thorns=0.25, seed=120 + k + (s > 0)*10)
            if fed:                                       # red sap pulsing in from the root taps: while it flows, it can't be hurt
                n = len(path)
                for j in (0, n//2):
                    x, y = path[int((1 - (PHASE if PHASE is not None else 0.3))*n + j + k*9) % n]
                    bud(c, x, y - 1, 0.9)
            d.ellipse((x3 - 6, GROUND, x3 + 6, GROUND + 6), fill=EARTH[1])     # the soil it dives into
            d.arc((x3 - 6, GROUND - 1, x3 + 6, GROUND + 5), 180, 360, fill=EARTH[4])

    # the heap of torn-up earth it grows out of, with stones turned up in it
    c.blob([(CX - 112, GROUND + 6), (CX - 88, GROUND - 10), (CX - 40, GROUND - 20), (CX + 30, GROUND - 21),
            (CX + 84, GROUND - 12), (CX + 110, GROUND + 6), (CX, GROUND + 10)], EARTH, lit=2, dark=3)
    st = random.Random(11)
    for k in range(9):
        x = CX - 96 + k*24 + st.randint(-6, 6)
        y = GROUND - 2 - st.randint(0, 10) + abs(x - CX)*0.08
        c.oval(x, y, st.uniform(2, 4), st.uniform(1.5, 3), STONE, lit=1, dark=1)
    for k in range(6):                                    # cracks splitting the heap
        x = CX - 80 + k*32 + st.randint(-5, 5)
        d.line([(x, GROUND + 6), (x + st.randint(-6, 6), GROUND - 4), (x + st.randint(-8, 8), GROUND - 12)],
               fill=EARTH[0], width=1)

    # the trunk of roots: thick ones bunched out of the heap, splaying up into the underside
    for k in range(15):
        gx = CX - 84 + k*12 + rng.randint(-4, 4)
        top = (bx + (gx - bx)*0.75 + rng.randint(-6, 6), by + ry*0.45)
        vine(c, ((gx + (gx - bx)*0.2, GROUND - 2), (gx + rng.randint(-5, 5), GROUND - 18),
                 (top[0] + rng.randint(-6, 6), top[1] + 18), top), 6 + rng.random()*3, 4,
             BARK if k % 3 == 0 else VINED, thorns=0.4, seed=100 + k)

    # behind: a dark tangle backing the whole mound, so no gaps show through
    m = c.mask(lambda dd: dd.ellipse((bx - rx, by - ry, bx + rx, by + ry), fill=255))
    c.shade(m, VINED, lit=2, dark=6)
    def tangle(count, seed, skin, depth, width):
        r = random.Random(seed)
        for k in range(count):
            a = r.uniform(0, 2*math.pi)
            span = r.uniform(1.6, 2.8)
            p0, p3 = ell(bx, by, rx, ry, a, r.uniform(0.75, 1.02)), ell(bx, by, rx, ry, a + span, r.uniform(0.75, 1.02))
            # pulled toward the rim by `depth`, so they wrap round the mound like string round a ball
            p1 = ell(bx, by, rx, ry, a + span/3, depth + r.uniform(-0.1, 0.1))
            p2 = ell(bx, by, rx, ry, a + 2*span/3, depth + r.uniform(-0.1, 0.1))
            p1 = (p1[0], p1[1] + heave(a + span/3)); p2 = (p2[0], p2[1] + heave(a + 2*span/3))
            vine(c, (p0, p1, p2, p3), width + r.random()*2, width*0.6, skin, thorns=0.7, seed=seed*100 + k)
    tangle(26, 2, VINED, 0.95, 5)
    tangle(20, 3, VINE, 0.75, 5.5)

    # loose ends sticking out here and there, uneven, curling; and loops of vine that
    # leave the mound and wind back into it
    ends = random.Random(7)
    for k in range(11):
        a = ends.uniform(math.pi*1.0, math.pi*2.05)
        base = ell(bx, by, rx, ry, a, 0.85)
        out = ends.choice((12, 18, 26, 36, 46))
        sway = w(0.13*k, 4)
        tip = ell(bx, by, rx + out, ry + out*1.1, a + ends.uniform(-0.25, 0.25), 1.0)
        vine(c, (base, ell(bx, by, rx + out*0.4, ry + out*0.5, a + ends.uniform(-0.3, 0.3), 1.0),
                 (tip[0] + sway, tip[1] - 4 + w(0.13*k + 0.3, 2)), (tip[0] + sway*1.4, tip[1] - out*0.3*(0.4 if asleep else 1))),
             ends.uniform(3, 5.5), 1.2, VINE if k % 2 else VINED, thorns=0.8, seed=200 + k,
             curl=ends.choice((-300, -200, 200, 300)))
    for k in range(7):
        a = ends.uniform(math.pi*0.9, math.pi*2.1)
        span = ends.uniform(0.25, 0.55)
        out = ends.uniform(14, 30)
        p0, p3 = ell(bx, by, rx, ry, a, 0.9), ell(bx, by, rx, ry, a + span, 0.9)
        p1 = ell(bx, by, rx + out*1.6, ry + out*1.6, a - 0.1, 1.0)
        p2 = ell(bx, by, rx + out*1.6, ry + out*1.6, a + span + 0.1, 1.0)
        p1, p2 = (p1[0], p1[1] + w(0.2*k, 2)), (p2[0], p2[1] + w(0.2*k + 0.2, 2))
        vine(c, (p0, p1, p2, p3), ends.uniform(3.5, 5), 3, VINE if k % 2 else VINED, thorns=0.8, seed=250 + k)

    # the arms: two long whips, from the sides
    arms = {
        "idle":   ((-60, 40, -110, 20, -128, 56), (70, 30, 120, 10, 136, 50)),
        "asleep": ((-60, 50, -100, 56, -120, 66), (60, 50, 100, 56, 124, 66)),
        "flare":  ((-80, -10, -126, -20, -138, 10), (80, -10, 126, -20, 140, 8)),
        "volley": ((-50, -40, -80, -84, -54, -100), (60, -40, 92, -84, 66, -100)),
        "lash":   ((-60, 40, -110, 20, -128, 56), (40, -60, -40, -70, -120, -20)),
        "plunge": ((-70, 20, -100, 60, -96, 76), (76, 20, 106, 60, 104, 76)),
        "exposed": ((-60, 50, -104, 60, -124, 72), (60, 50, 100, 64, 120, 76)),     # slumped, the whips gone slack
        "eyehit":  ((-80, -20, -130, -40, -140, -10), (80, -20, 130, -50, 140, -24)),  # thrown up in pain
    }[pose]
    tips = []
    for s, (a1x, a1y, a2x, a2y, tx, ty) in zip((-1, 1), arms):
        sway = w(0.3 + 0.21*s, 3)
        pts = ((bx + s*50, by), (bx + a1x, by + a1y*0.5 + sway*0.5), (bx + a2x + sway, by + a2y*0.6),
               (bx + tx + sway*1.3, by + ty*0.6 + w(0.45 + 0.2*s, 2)))
        vine(c, pts, 10, 2, VINE, thorns=1.0, seed=20 + s,
             curl=0 if pose in ("plunge",) or (pose == "lash" and s == 1) else -s*220)
        tips.append(pts)
    if pose == "lash":                                    # where the whip's tip swept from
        trail = Image.new("RGBA", c.im.size)
        dd = ImageDraw.Draw(trail)
        path = [bez((bx + 150, by + 30), (bx + 160, by - 70), (bx + 20, by - 110), tips[1][3], i/30) for i in range(31)]
        for i in range(1, 31):
            t = i/30
            dd.line([path[i-1], path[i]], fill=LEAF[4][:3] + (int(230*t),), width=max(1, int(6*t)))
            dd.line([path[i-1], path[i]], fill=LEAF[5][:3] + (int(230*t),), width=max(1, int(2*t)))
        c.im.alpha_composite(trail)

    # the head's two feelers, a slug's, each tipped with a red sensor
    for s, (dx, lean) in ((0, (40, 10)), (1, (60, 22))):
        base = (bx + dx, by - ry*0.75)
        sway = w(0.2 + 0.3*s, 4)
        up = 20 if asleep else 58
        tip = (base[0] + lean + sway, base[1] - up + w(0.4 + 0.3*s, 2))
        vine(c, (base, (base[0] + 4, base[1] - up*0.5), (tip[0] - 6, tip[1] + 12), tip), 6, 3.5, VINE, thorns=0.3, seed=300 + s)
        if not asleep:                                    # a knob at the tip, with its red light
            c.oval(tip[0], tip[1] - 2, 5, 5, VINE, lit=2, dark=2)
            bud(c, tip[0], tip[1] - 3, 1.0)

    # the eye in the middle, wreathed in vines from every side
    ey = by - 8
    ex = bx + 6
    opened = {"asleep": 0.0, "flare": 1.0, "volley": 0.75, "plunge": 0.55, "exposed": 1.0, "eyehit": 0.4}.get(pose, 0.82)
    if pose in ("idle", "lash") and PHASE is not None:
        opened = 0.82 + 0.12*math.sin(2*math.pi*PHASE*2)
    look = (wave(0.0, 1.0), wave(0.3, 0.5)) if pose == "idle" else {"lash": (0.7, 0.2), "volley": (0, -0.4),
                                                                     "plunge": (0, 0.6)}.get(pose, (0, 0))
    c.oval(ex, ey + 2, 40, 36, VINED, lit=2, dark=4)       # the socket in the tangle
    if torn:                                               # the empty socket: dark, torn wiring, sparking
        c.oval(ex, ey, 30, 29, ramp("050605", "0a0c0b", "121614", "1a201d", "26302b", "34403a"), lit=1, dark=4)
        for a in (0.8, 2.2, 4.4):
            x, y = ex + math.cos(a)*18, ey + math.sin(a)*17
            c.line([(x, y), (x + math.cos(a)*9, y + math.sin(a)*9)], METAL[3], 2)
        sp = random.Random(int((PHASE or 0)*FRAMES))
        for k in range(6):
            a = sp.uniform(0, 2*math.pi)
            c.dot(int(ex + math.cos(a)*sp.uniform(6, 22)), int(ey + math.sin(a)*sp.uniform(6, 20)), C("ffe08a"), 2)
    else:
        eye(c, ex, ey, 27, opened, look, 1.0 if pose == "flare" else 0.15 + 0.1*wave(0, 1))
    wr = random.Random(9)
    for k in range(12):                                   # the wreath: vines curled round the housing on all sides
        a = k*2*math.pi/12 + wr.uniform(-0.2, 0.2)
        span = wr.uniform(0.9, 1.5)
        r0, r1 = wr.uniform(33, 38), wr.uniform(33, 38)
        mid = 39 + wr.uniform(0, 8)
        p0 = (ex + math.cos(a)*r0, ey + math.sin(a)*r0*0.95)
        p3 = (ex + math.cos(a + span)*r1, ey + math.sin(a + span)*r1*0.95)
        p1 = (ex + math.cos(a + span*0.33)*mid, ey + math.sin(a + span*0.33)*mid*0.95)
        p2 = (ex + math.cos(a + span*0.66)*mid, ey + math.sin(a + span*0.66)*mid*0.95)
        vine(c, (p0, p1, p2, p3), 5.5, 3.5, VINE, thorns=0.6, seed=400 + k)
    for k, (a0, a1) in enumerate(((2.6, 0.5), (4.0, 5.4)) if asleep else ()):
        # asleep, a couple have grown right across the shut eye; awake, the glass is clear
        p0, p3 = (ex + math.cos(a0)*38, ey + math.sin(a0)*34), (ex + math.cos(a1)*38, ey + math.sin(a1)*34)
        mid = ((p0[0] + p3[0])/2, (p0[1] + p3[1])/2)
        pull = 0.35
        p1 = (mid[0]*(1 - pull) + p0[0]*pull, mid[1]*(1 - pull) + p0[1]*pull + 4)
        p2 = (mid[0]*(1 - pull) + p3[0]*pull, mid[1]*(1 - pull) + p3[1]*pull + 4)
        vine(c, (p0, p1, p2, p3), 5, 3.5, VINE, thorns=0.6, seed=450 + k)
    cable(c, ((ex - 20, ey + 18), (ex - 46, ey + 36), (ex - 64, ey + 30), (ex - 84, ey + 44)), live=not asleep)
    cable(c, ((ex + 22, ey + 16), (ex + 48, ey + 34), (ex + 70, ey + 26), (ex + 86, ey + 40)), live=not asleep)
    if torn:                                               # the eye, hanging out of its socket on its cables
        hit = pose == "eyehit"
        hx = ex + 44 + wave(0.0, 4) + (8 if hit else 0)
        hy = ey + 42 + wave(0.25, 3) - (6 if hit else 0)
        for k, (dx, bend) in enumerate(((-8, 30), (2, 44), (10, 38))):
            cable(c, ((ex + dx, ey + 4), (ex + bend, ey - 6 + k*4), (hx + 14 - k*6, hy - 44), (hx - 6 + k*6, hy - 24)), live=k == 1)
        vine(c, ((ex - 4, ey + 8), (ex + 26, ey - 4), (hx + 22, hy - 30), (hx + 8, hy - 26)), 5, 3, VINE, thorns=0.6, seed=480)
        look2 = (0.6, 0.3) if hit else (wave(0.0, 0.8), 0.4 + wave(0.3, 0.3))
        eye(c, hx, hy, 27, opened, look2, 1.0 if hit else 0.45)
        d = ImageDraw.Draw(c.im)
        if hit:                                           # struck: the glass cracks, a white burst of sparks
            for a, l in ((0.4, 18), (2.1, 14), (3.6, 20), (5.0, 12)):
                d.line([(hx - 4, hy - 2), (hx - 4 + math.cos(a)*l, hy - 2 + math.sin(a)*l)], fill=REDS[5], width=1)
            for k in range(10):
                a = k*2*math.pi/10
                d.line([(hx - 30 + math.cos(a)*10, hy - 6 + math.sin(a)*10), (hx - 30 + math.cos(a)*22, hy - 6 + math.sin(a)*22)],
                       fill=(255, 250, 220, 255), width=2)

    # the vines are wet: glints all over
    gl = random.Random(5)
    for k in range(40):
        a, r = gl.uniform(0, 2*math.pi), gl.uniform(0.2, 1.0)
        x, y = ell(bx, by, rx, ry, a, r)
        if math.hypot(x - ex, y - ey) > 42 and (k + int((PHASE or 0)*FRAMES)) % 3:
            c.dot(int(x), int(y), SLIME[5], 1 + (k % 5 == 0))

    # leaves still on it, and red sensor buds where the machine has grown in
    for k in range(9):
        a = gl.uniform(math.pi, 2*math.pi)
        x, y = ell(bx, by, rx, ry, a, gl.uniform(0.6, 0.95))
        if not asleep or k % 2: leaf(c, x, y + w(0.2*k, 1), math.degrees(a) + w(0.13*k, 8))
    if not asleep:
        for k in range(8):
            a = gl.uniform(0, 2*math.pi)
            x, y = ell(bx, by, rx, ry, a, gl.uniform(0.55, 0.9))
            if math.hypot(x - ex, y - ey) > 40: bud(c, x, y, 0.6 + 0.4*(0.5 + 0.5*wave(0.37*k, 1)))

    if pose == "flare":                                   # the burst: rusty spores thrown out
        r = random.Random(70)
        for k in range(30):
            a = k*2*math.pi/30 + r.uniform(-0.1, 0.1)
            dist = r.uniform(46, 110)
            c.oval(ex + math.cos(a)*dist, ey + math.sin(a)*dist*0.8, 2, 2, RUST, lit=1, dark=1)
    if pose == "volley":                                  # thorns flung out over the top
        r = random.Random(61)
        for k in range(12):
            x, y = bx + r.uniform(-110, 110), by - 70 - r.uniform(0, 50)
            a = math.atan2(y - by, x - bx) + r.uniform(-0.3, 0.3)
            dx, dy = math.cos(a), math.sin(a)
            c.line([(x - dx*10, y - dy*10), (x, y)], LEAF[5])
            c.poly([(x - dy*2, y + dx*2), (x + dx*7, y + dy*7), (x + dy*2, y - dx*2)], THORN, lit=1, dark=1)
    if pose == "plunge":                                  # the ground cracking where the whips went in
        dd = ImageDraw.Draw(c.im)
        for pts in tips:
            x, y = pts[3]
            for k in range(5):
                a = math.pi + k*math.pi/4
                dd.line([(x, y + 4), (x + math.cos(a)*18, y + 4 - math.sin(a)*5)], fill=C("4a3a26"), width=2)
    return c.im

DEAD = ramp("2a2420", "3e3630", "564c42", "6e6254", "867a6a", "a09482")    # withered root

def tap(c, x, y, broken):
    """A root tap: a rusty pump driven into the earth, roots grown round it and down into the
    soil; it sends red sap along them to the Warden while its lamp burns."""
    skin = DEAD if broken else BARK
    for k, (dx, s) in enumerate(((-30, -1), (-14, -1), (14, 1), (32, 1))):     # roots gripping it, into the ground
        p = vine(c, ((x + dx*0.3, y - 28 + k*3), (x + dx*0.9, y - 22), (x + dx*1.2, y - 2), (x + dx*1.6, GROUND + 2)),
                 6, 2.5, skin, thorns=0 if broken else 0.4, seed=900 + k + broken*10)
        if not broken:
            n = len(p)
            px, py = p[int(((PHASE if PHASE is not None else 0.3)*n) + k*11) % n]
            bud(c, px, py, 0.9)
    c.blob([(x - 18, y - 40), (x + 18, y - 40), (x + 20, y + 4), (x, y + 8), (x - 20, y + 4)], RUST, lit=2, dark=3)
    for by_ in (-30, -8):
        c.poly([(x - 21, by_), (x + 21, by_), (x + 21, by_ + 6), (x - 21, by_ + 6)], METAL, lit=1, dark=1)
    c.poly([(x - 12, y - 50), (x + 12, y - 50), (x + 12, y - 40), (x - 12, y - 40)], METAL, lit=1, dark=1)
    vine(c, ((x - 22, y - 16), (x - 6, y - 24), (x + 10, y - 14), (x + 24, y - 22)), 5, 3.5, DEAD if broken else VINE,
         thorns=0 if broken else 0.7, seed=950 + broken)
    if broken:                                            # split open, the lamp smashed and dark
        c.poly([(x - 4, y - 40), (x + 6, y - 24), (x - 1, y - 16), (x + 7, y + 2), (x + 11, y - 40)], [C("201a1c")]*6, flat=True)
        c.poly([(x - 6, y - 58), (x + 6, y - 58), (x + 4, y - 50), (x - 4, y - 50)], METAL, lit=1, dark=1)
    else:
        beat = 0.5 + 0.5*wave(0, 1)
        c.glow(x, y - 58, 14, REDS[3], int(80 + 60*beat))
        c.oval(x, y - 58, 6, 6, REDS, lit=2, dark=2)
        c.dot(x - 3, y - 61, REDS[5], 2)

def taps():
    c = Canvas(W, H)
    tap(c, 90, GROUND - 10, False)
    tap(c, 210, GROUND - 10, True)
    return c.im

# ------------------------------------------------------------------ sheet and loop

def on_floor(art, k=1):
    im = Image.new("RGBA", (art.width + 16, art.height + 8), BACK)
    d = ImageDraw.Draw(im)
    d.ellipse((art.width*0.18 + 8, GROUND - 6, art.width*0.82 + 8, GROUND + 14), fill=SHADOW)
    im.alpha_composite(art, (8, 0))
    return im.resize((im.width*k, im.height*k), Image.NEAREST)

def sheet():
    poses = (("asleep", "Asleep", "one more thicket"), ("idle", "Awake", "the eye on you"),
             ("flare", "Spore Burst", "the eye blazes"), ("volley", "Thorn Volley", "thorns torn loose"),
             ("lash", "Vine Lash", "the great vine swept"), ("plunge", "Root Eruption", "driven into the ground"),
             ("exposed", "Eye Torn Loose", "all four taps broken: hit the eye"), ("eyehit", "Eye Struck", "the only place it hurts"),
             ("taps", "Root Taps", "fed while lit; break all four"))
    k, cw = 2, (W + 16)*2 + 20
    im = Image.new("RGBA", (cw*3, ((H + 8)*k + 110)*3), C("6f8a5a"))
    d = ImageDraw.Draw(im)
    for i, (pose, label, note) in enumerate(poses):
        x, y = (i % 3)*cw + 10, (i // 3)*((H + 8)*k + 110)
        im.alpha_composite(on_floor(taps() if pose == "taps" else warden(pose), k), (x, y + 10))
        d.text((x + cw//2 - 10, y + (H + 8)*k + 40), label, font=font(30), fill="white", anchor="mm",
               stroke_width=2, stroke_fill=C("14101a"))
        d.text((x + cw//2 - 10, y + (H + 8)*k + 76), note, font=font(20), fill="white", anchor="mm",
               stroke_width=2, stroke_fill=C("14101a"))
    im.save(os.path.join(OUT, "warden_vines.png"))
    print("warden_vines.png")

def idle_loop():
    global PHASE
    frames = []
    for i in range(FRAMES):
        PHASE = i/FRAMES
        frames.append(on_floor(warden("idle"), 2).convert("RGB"))
    PHASE = None
    strip = Image.new("RGB", (frames[0].width, frames[0].height*len(frames)))
    for i, f in enumerate(frames): strip.paste(f, (0, i*f.height))
    palette = strip.quantize(255, dither=Image.Dither.NONE)
    out = [f.quantize(palette=palette, dither=Image.Dither.NONE) for f in frames]
    out[0].save(os.path.join(OUT, "anim_warden_vines.gif"), save_all=True, append_images=out[1:],
                duration=90, loop=0, disposal=1)
    print("anim_warden_vines.gif")

if __name__ == "__main__":
    sheet()
    idle_loop()
