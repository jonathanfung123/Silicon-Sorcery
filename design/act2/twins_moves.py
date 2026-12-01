"""The Storm Twins in action: Simoom's claw swipes and its run under the sand, Sirocco
throwing lightning and tornados, and the Haboob spinning like a top into a tornado.
Needs Pillow. `python3 twins_moves.py` writes the anim_*.gif files beside it.
Drawn with the parts in twins_refined.py, so the twins look as they do in the idle loops."""
import math, os, random
from PIL import Image, ImageChops, ImageDraw
import twins_refined as T
from twins_refined import (Canvas, bolt, cloud, curve, grains, CLOUD, CYANS, DUNE, GLASS,
                           SANDS, SKYS)
from draw import C, OUT

BACK, SHADOW = C("c2a26b"), C("a9895a")

def phase(p):
    """Sets where the twins' own idle motion is (0 to 1): hair, cloth, sparks, sand."""
    T.PHASE = p % 1

def stage(w, h):
    return Image.new("RGBA", (w, h), BACK)

def shadow(im, cx, y, w, h=8):
    ImageDraw.Draw(im).ellipse((cx-w, y-h, cx+w, y+h), fill=SHADOW)

def save(name, frames, k):
    """frames: [(image, milliseconds)]. One palette for the whole loop."""
    pics = [f.resize((f.width*k, f.height*k), Image.NEAREST).convert("RGB") for f, _ in frames]
    strip = Image.new("RGB", (pics[0].width, pics[0].height*len(pics)))
    for i, f in enumerate(pics): strip.paste(f, (0, i*f.height))
    palette = strip.quantize(255, dither=Image.Dither.NONE)
    out = [f.quantize(palette=palette, dither=Image.Dither.NONE) for f in pics]
    out[0].save(os.path.join(OUT, name), save_all=True, append_images=out[1:],
                duration=[ms for _, ms in frames], loop=0, disposal=1)
    print(name, len(frames), "frames")

def mirror_pose(pose):
    """A pose for the other side: left and right swapped, x flipped."""
    (le, lh), (re, rh) = pose
    flip = lambda p: (-p[0], p[1])
    return ((flip(re), flip(rh)), (flip(le), flip(lh)))

# ------------------------------------------------------------------ a tornado

def tornado(c, cx, top, bottom, width, turn, sky=True, sand=True, sparks=None, bend=1.0):
    """A funnel hanging from a billowing mouth at `top` down to a rope that touches the
    ground at `bottom` in a cloud of dust, its bands turned `turn` (0 to 1) round. Storm
    grey above if `sky`, sand below if `sand`; `bend` curves the rope."""
    height = bottom - top
    rng = random.Random(3)
    def half(t):                                          # t 0 at the mouth to 1 at the ground
        return width/2 * (0.86*(1-t)**2.2 + 0.1) + 1
    def middle(t):
        return (cx + bend*width*0.16*math.sin(t*math.pi)
                + width*0.05*math.sin(t*7 - turn*2*math.pi)*(0.3 + t))
    rows = [i/30 for i in range(31)]
    shape = ([(middle(t) - half(t), top + height*t) for t in rows]
             + [(middle(t) + half(t), top + height*t) for t in reversed(rows)])
    funnel = c.mask(lambda d: d.polygon(shape, fill=255))
    split = top + height*(0.5 if sand else 1.1)
    upper = c.mask(lambda d: d.rectangle((0, 0, c.n, split), fill=255))
    if sky: c.shade(ImageChops.multiply(funnel, upper), CLOUD, lit=3, dark=5)
    if sand: c.shade(ImageChops.subtract(funnel, upper) if sky else funnel, SANDS, lit=3, dark=5)
    # wind wrapped round it, climbing as it turns
    bands = Image.new("RGBA", c.im.size)
    d = ImageDraw.Draw(bands)
    gap = max(6, height//12)
    for k in range(-1, height//gap + 2):
        y = top + k*gap + int(turn*gap*2) % gap
        t = max(0, min(1, (y - top)/height))
        w, mx = half(t) + 2, middle(t)
        ramp = CLOUD if (sky and y < split) else SANDS
        tilt = 4 + 4*(1 - t)
        d.arc((mx - w, y - tilt, mx + w, y + tilt), 20, 160, fill=ramp[4], width=2)
        d.arc((mx - w*0.8, y - tilt + 2, mx + w*0.9, y + tilt + 2), 40, 140, fill=ramp[5], width=1)
        d.arc((mx - w, y - tilt + 3, mx + w, y + tilt + 3), 200, 250, fill=ramp[1], width=1)
    c.im.paste(bands, mask=ImageChops.multiply(bands.split()[3], funnel))
    # wind flung off it
    for i, f in enumerate((0.1, 0.38, 0.7)):
        y, r = top + height*f, half(f)*1.35 + 7
        a = turn*360*(1.4 + f) + i*120
        col = (CLOUD if (sky and y < split) else SANDS)[4]
        ImageDraw.Draw(c.im).arc((middle(f) - r, y - 4, middle(f) + r, y + 4), a, a + 100, fill=col, width=2)
    # grit caught up in it, in front
    for i in range(int(width*0.7)):
        f = rng.random()
        r = (half(f) + 4) * (1 + rng.random()*0.5)
        a = 2*math.pi*(rng.random() + turn*(1.5 + f))
        if math.sin(a) > -0.2:
            col = (CLOUD if (sky and top + height*f < split) else SANDS)[5 if rng.random() < .3 else 4]
            c.dot(int(middle(f) + r*math.cos(a)), int(top + height*f + math.sin(a)*3), col, rng.choice((1, 2)))
    # the storm cloud it hangs from
    if sky:
        span = width*0.5
        puffs = [(int(cx + span*(k/3 - 1) + bend*2), int(top + 2 + 3*math.sin(k*1.7 + turn*6)),
                  int(width*0.17 + 3*math.sin(k*2.1 + turn*4))) for k in range(7)]
        cloud(c, puffs, rng)
        if sparks:
            for _ in range(2):
                a = (cx + sparks.randint(-int(span*0.8), int(span*0.8)), top + sparks.randint(4, 12))
                bolt(c, a, (a[0] + sparks.randint(-16, 16), a[1] + sparks.randint(16, 30)), sparks, forks=1, w=1)
    # dust boiling up where it touches the ground
    foot, base = middle(1), min(width*0.3 + 6, 44)
    dust = [(int(foot + base*math.cos(a)), int(bottom - 4 - abs(math.sin(a))*base*0.25 + 2*math.sin(a*3 + turn*9)),
             int(base*0.38 + 2*math.sin(a + turn*7))) for a in (math.pi*k/4 + turn*2 for k in range(8))]
    m = c.mask(lambda dd: [dd.ellipse((x - r, y - r*0.7, x + r, y + r*0.7), fill=255) for x, y, r in dust])
    c.shade(m, DUNE, lit=3, dark=4)

# ------------------------------------------------------------------ the whole body in the move

class Turn:
    """The upper body bent at the waist round `pivot`: `twist` (-1 to 1) turns it toward
    the viewer's left or right, the far side narrowing and the head going with it;
    `lean` tips it that many degrees (positive, the top to the right); `shift` moves it."""
    def __init__(self, pivot, twist=0, lean=0, shift=(0, 0), stretch=1.0):
        self.pivot, self.twist, self.lean, self.stretch = pivot, twist, lean, stretch
        self.kl = 1 - 0.4*max(-twist, 0) + 0.1*max(twist, 0)
        self.kr = 1 - 0.4*max(twist, 0) + 0.1*max(-twist, 0)
        self.shift = shift                                # the whole figure moves this much
        self.dx, self.dy = shift[0] + twist*5, shift[1]     # ...and the upper body this much

    def point(self, p):
        px, py = self.pivot
        dx, dy = p[0] - px, (p[1] - py)*self.stretch
        dx *= self.kl if dx < 0 else self.kr
        a = math.radians(self.lean)
        return (px + dx*math.cos(a) - dy*math.sin(a) + self.dx,
                py + dx*math.sin(a) + dy*math.cos(a) + self.dy)

    def apply(self, art, split, column):
        """Bends everything above `split` (and the narrow `column` (x0, x1, y) below it,
        the waist and what hangs from it); what is lower stays where it stands."""
        w, h = art.size
        px = int(self.pivot[0])
        upper = Image.new("L", art.size)
        d = ImageDraw.Draw(upper)
        d.rectangle((0, 0, w, split), fill=255)
        d.rectangle((column[0], split, column[1], column[2]), fill=255)
        top = Image.new("RGBA", art.size)
        top.paste(art, (0, 0), ImageChops.multiply(art.getchannel("A"), upper))
        lower = art.copy()
        lower.putalpha(ImageChops.subtract(art.getchannel("A"), upper))
        bottom = Image.new("RGBA", art.size)
        bottom.paste(lower, (round(self.shift[0]), round(self.shift[1])), lower)
        twisted = Image.new("RGBA", art.size)
        lw, rw = max(1, round(px*self.kl)), max(1, round((w - px)*self.kr))
        left = top.crop((0, 0, px, h)).resize((lw, h), Image.NEAREST)
        right = top.crop((px, 0, w, h)).resize((rw, h), Image.NEAREST)
        twisted.paste(left, (px - lw, 0), left)
        twisted.paste(right, (px, 0), right)
        if self.stretch != 1:                             # taller, or hunched down, from the pivot
            py, sh = self.pivot[1], max(1, round(h*self.stretch))
            tall = twisted.resize((w, sh), Image.NEAREST)
            twisted = Image.new("RGBA", art.size)
            twisted.paste(tall, (0, round(py - py*self.stretch)), tall)
        turned = twisted.rotate(-self.lean, resample=Image.NEAREST, center=self.pivot,
                                translate=(round(self.dx), round(self.dy)))
        bottom.alpha_composite(turned)
        return bottom

def blend(a, b, t):
    """Partway from one body (twist, lean, shift[, stretch]) to the next."""
    out = (a[0] + (b[0]-a[0])*t, a[1] + (b[1]-a[1])*t,
           (a[2][0] + (b[2][0]-a[2][0])*t, a[2][1] + (b[2][1]-a[2][1])*t))
    if len(a) > 3 or len(b) > 3:
        sa, sb = (a[3] if len(a) > 3 else 1), (b[3] if len(b) > 3 else 1)
        out += (sa + (sb - sa)*t,)
    return out

STILL = (0, 0, (0, 0))

def claw_trail(im, path, fade):
    """Three streaks of glass along a path of screen points, brightest at the newest end."""
    trail = Image.new("RGBA", im.size)
    d = ImageDraw.Draw(trail)
    n = len(path) - 1
    for k in (-6, 0, 6):
        for i in range(1, len(path)):
            (x0, y0), (x1, y1) = path[i-1], path[i]
            t = i/n
            l = math.hypot(x1-x0, y1-y0) or 1
            ox, oy = -(y1-y0)/l*k*(0.4+0.6*t), (x1-x0)/l*k*(0.4+0.6*t)
            seg = [(x0+ox, y0+oy), (x1+ox, y1+oy)]
            alpha = int(255*fade*(0.2+0.8*t))
            d.line(seg, fill=GLASS[3][:3] + (alpha,), width=int(2+4*t))
            d.line(seg, fill=GLASS[5][:3] + (alpha,), width=int(1+2*t))
    im.alpha_composite(trail)

# ------------------------------------------------------------------ Simoom: claw swipes


SIMOOM_HY = 52
SIMOOM_PIVOT = (80, SIMOOM_HY + 60)

def rewire(art, turn, plug, bend1, bend2, end):
    """The cable from the chest plug, wherever the body has turned it, down to where it
    goes into the ground or the cloud (which moved with the whole figure)."""
    c = Canvas(art.width)
    lift = lambda p: (p[0] + turn.shift[0], p[1] + turn.shift[1])
    T.cable(c, turn.point(plug), turn.point(bend1), lift(bend2), lift(end))
    x, y = turn.point(plug)
    T.plug(c, int(round(x)) - 1, int(round(y)), live=True)      # back over the cable's end
    out = art.copy()
    out.alpha_composite(c.im)
    return out

def simoom_turned(hands, body, snarl=False, claws_up=(False, False), drag=(0, 0)):
    art = T.simoom("up", True, hands=hands, snarl=snarl, wired=False, claws_up=claws_up, drag=drag)
    turn = Turn(SIMOOM_PIVOT, body[0], body[1], body[2])
    hy = SIMOOM_HY
    art = turn.apply(art, SIMOOM_PIVOT[1], (80-14, 80+14, 132))
    return rewire(art, turn, (70, hy+38), (50, hy+44), (60, hy+80), (38, 136)), turn

REST = (((-38, 38), (-50, 50)), ((38, 38), (50, 50)))
# the right claw: the whole body coiled away to the right with the claw high behind,
# then unwinding through the rake, and on round until it has turned right past it
WIND = (((-28, 34), (-6, 50)), ((44, 4), (66, -24)))
RAKE = (((-44, 24), (-62, 6)), ((12, 46), (-26, 58)))
FOLLOW = (((-46, 16), (-58, -4)), ((-28, 42), (-66, 46)))
WIND_BODY = (0.8, 11, (6, 2))
RAKE_BODY = (-0.5, -12, (-6, 6))
FOLLOW_BODY = (-0.9, -20, (-12, 10))
SETTLE_BODY = (-0.3, -6, (-4, 3))

def swipe_frames():
    """A rake with the right claw, then the left: the body coils away with the claw
    drawn back high, unwinds through the rake, and carries on round past it."""
    frames, beats = [], []
    for side in (1, -1):
        pose = (lambda p: p) if side == 1 else mirror_pose
        body = lambda b: (b[0]*side, b[1]*side, (b[2][0]*side, b[2][1]))
        wind, rake, follow = pose(WIND), pose(RAKE), pose(FOLLOW)
        raised = (False, True) if side == 1 else (True, False)     # the raking claws, wound up, point up
        down = (False, False)
        beats += [(pose(REST), STILL, None, False, down, 90), (pose(REST), STILL, None, False, down, 90),
                  (wind, body(WIND_BODY), None, True, raised, 110), (wind, body(WIND_BODY), None, True, raised, 170),
                  (rake, body(RAKE_BODY), (wind, body(WIND_BODY), 1.0), True, down, 60),
                  (follow, body(FOLLOW_BODY), (wind, body(WIND_BODY), 0.9), True, down, 90),
                  (follow, body(FOLLOW_BODY), (wind, body(WIND_BODY), 0.4), True, down, 110),
                  (pose(REST), body(SETTLE_BODY), None, False, down, 90)]
    head = lambda b: Turn(SIMOOM_PIVOT, *b).point((80, SIMOOM_HY))
    last, drag = head(beats[-1][1]), (0, 0)
    for i, (hands, bodyp, trail, snarl, up, ms) in enumerate(beats):
        phase(i/len(beats))
        # the hair and ears lag behind the head: blown back the way it just came from,
        # then easing back
        now = head(bodyp)
        moved = (now[0] - last[0], now[1] - last[1])
        drag = tuple(max(-10, min(10, round(0.5*d - 0.55*m))) for d, m in zip(drag, moved))
        last = now
        art, turn = simoom_turned(hands, bodyp, snarl, up, drag)
        im = stage(176, 180)
        shadow(im, 88, 160, 66, 12)
        im.alpha_composite(art, (8, 8))
        if trail:                                   # where the raking claw's tips went
            start_hands, start_body, fade = trail
            s = 1 if hands[1][1][0] < start_hands[1][1][0] else -1      # which claw raked
            a = start_hands[1][1] if s == 1 else start_hands[0][1]
            b = hands[1][1] if s == 1 else hands[0][1]
            c1, c2 = (a[0] + s*30, a[1] + 56), (b[0] + s*44, b[1] + 34)
            path = []
            for k in range(31):
                t = k/30
                x, y = T.bez(a, c1, c2, b, t)
                tips = -20 + 38*t                  # the claws turn from pointing up to raking down
                p = Turn(SIMOOM_PIVOT, *blend(start_body, bodyp, t)).point((80 + x, SIMOOM_HY + y + tips))
                path.append((p[0] + 8, p[1] + 8))
            claw_trail(im, path, fade)
        frames.append((im, ms))
    return frames

# ------------------------------------------------------------------ Simoom: under the sand

def burrow_frames(count=28, width=420):
    """Only the ears show above a mound that runs across the sand, throwing grit up
    behind and leaving a furrow that settles."""
    frames = []
    trail_rng = random.Random(8)
    furrow = [(x, trail_rng.randint(-1, 1)) for x in range(0, width + 200, 6)]
    for i in range(count):
        phase(i/count)
        x = -100 + (width + 120) * i/count          # where the mound's middle is
        im = stage(width, 180)
        d = ImageDraw.Draw(im)
        for fx, dy in furrow:                       # the furrow behind, settling with distance
            behind = x - fx
            if 0 < behind < 170:
                k = 1 - behind/170
                r = 4 + 8*k
                d.ellipse((fx - r*1.5, 152 + dy - r*0.7, fx + r*1.5, 152 + dy + r*0.5), fill=DUNE[1])
                d.ellipse((fx - r*1.4, 150 + dy - r*0.7, fx + r*1.4, 150 + dy + r*0.4), fill=DUNE[3])
                d.ellipse((fx - r*1.0, 148 + dy - r*0.5, fx + r*1.0, 148 + dy + r*0.1), fill=DUNE[5 if k > 0.5 else 4])
        shadow(im, int(x), 156, 58, 10)
        art = T.simoom("under", True, drag=(-3 + int(round(2*math.sin(i/count*2*math.pi*6 + 1))), 0))
        bob = int(round(2*math.sin(i/count*2*math.pi*6)))
        im.alpha_composite(art, (int(x) - 80, 8 + bob))
        spray = random.Random(i)                    # grit thrown up behind it
        for _ in range(26):
            gx = x - 50 - spray.random()*60
            gy = 140 - spray.random()*34*(1 - (x - 50 - gx)/70)
            d.rectangle((gx, gy, gx + spray.choice((0, 1)), gy + 1), fill=SANDS[spray.choice((3, 4, 5))])
        frames.append((im, 70))
    return frames

# ------------------------------------------------------------------ Sirocco: lightning

SIROCCO_HY = 46
SIROCCO_PIVOT = (80, SIROCCO_HY + 60)
FLOAT = (((-34, 46), (-52, 36)), ((34, 46), (52, 36)))
# thrown overhand at a foe to its right, like a pitch: the elbow up at the shoulder and
# the hand raised beside the head, the body turned a little away; then the arm whips
# forward and down, letting go out in front, and carries on down across the body, the
# shoulder and body turning over after it
COCK = (((-40, 30), (-60, 16)), ((42, 12), (38, -20)))
HURL = (((-38, 38), (-58, 48)), ((44, 24), (76, 30)))
THROUGH = (((-40, 30), (-60, 18)), ((18, 44), (-2, 60)))
COCK_BODY = (-0.5, -8, (-6, 0))
HURL_BODY = (0.5, 10, (8, 4))
THROUGH_BODY = (0.8, 16, (11, 7))
EASE_BODY = (0.3, 6, (4, 2))

def sirocco_turned(hands, body, orbs=(True, True)):
    art = T.sirocco("idle", "falcon", hands=hands, orbs=orbs, wired=False)
    turn = Turn(SIROCCO_PIVOT, body[0], body[1], body[2])
    hy = SIROCCO_HY
    art = turn.apply(art, SIROCCO_PIVOT[1], (80-12, 80+12, hy + 84))
    return rewire(art, turn, (90, hy+38), (110, hy+44), (102, hy+82), (124, 130)), turn

def at(turn, rel, origin):
    """Where a point given as the hands are (from the head's middle) is on the stage."""
    x, y = turn.point((80 + rel[0], SIROCCO_HY + rel[1]))
    return (x + origin[0], y + origin[1])

def long_bolt(c, a, b, rng, w=3, jag=8):
    """A bolt across a long way: many zigzags, a wide glow and a white-hot core, forking."""
    n = max(6, int(math.hypot(b[0]-a[0], b[1]-a[1]) / 14))
    pts = [a] + [(a[0] + (b[0]-a[0])*i/n + rng.randint(-jag, jag),
                  a[1] + (b[1]-a[1])*i/n + rng.randint(-jag, jag)) for i in range(1, n)] + [b]
    c.line(pts, CYANS[2], w + 4)
    c.line(pts, CYANS[3], w + 1)
    c.line(pts, CYANS[5], max(1, w - 1))
    for i in rng.sample(range(1, n), min(3, n - 1)):          # forks off the main bolt
        x, y = pts[i]
        end = (x + rng.randint(-6, 22), y + rng.randint(-20, 20))
        mid = ((x + end[0])/2 + rng.randint(-4, 4), (y + end[1])/2 + rng.randint(-4, 4))
        c.line([(x, y), mid, end], CYANS[3], 2)
        c.line([(x, y), mid, end], CYANS[5], 1)

def strike(c, a, b, rng, size):
    """A heavy bolt from a to b, glowing along its length, with a burst where it lands."""
    for k in range(9):                                    # the air lit along its path
        f = k/8
        c.glow(a[0] + (b[0]-a[0])*f, a[1] + (b[1]-a[1])*f, 10, CYANS[3], 70)
    c.glow(b[0], b[1], size*2, CYANS[3], 160)
    long_bolt(c, a, b, rng, w=3)
    long_bolt(c, a, b, random.Random(rng.random()), w=1, jag=10)
    for k in range(7):                                    # the burst at the strike
        ang = math.pi + k*math.pi/6 + rng.uniform(-0.2, 0.2)
        end = (b[0] + math.cos(ang)*size*1.4, b[1] + math.sin(ang)*size)
        bolt(c, b, end, rng, forks=0, w=1)
    c.glow(a[0], a[1], 12, CYANS[3], 150)

def bolt_frames():
    """It turns away with the right hand cocked behind its head, the charge crackling
    bigger, then unwinds and throws: the bolt cracks across to the foe as the arm
    follows through down across its body. The strike flashes and scorches the sand."""
    w, h = 420, 212
    target = (360, 180)
    beats = (["float"]*3 + ["cock"]*3 + ["hurl", "through", "through2", "ease", "after", "after"]
             + ["regrow"]*3 + ["float"]*2)
    times = {"float": 90, "cock": 120, "hurl": 60, "through": 70, "through2": 80, "ease": 90,
             "after": 90, "regrow": 90}
    poses = {"float": (FLOAT, STILL), "cock": (COCK, COCK_BODY), "hurl": (HURL, HURL_BODY),
             "through": (THROUGH, THROUGH_BODY), "through2": (THROUGH, THROUGH_BODY),
             "ease": (FLOAT, EASE_BODY), "after": (FLOAT, STILL), "regrow": (FLOAT, STILL)}
    frames, struck = [], None
    for i, beat in enumerate(beats):
        phase(i/len(beats))
        lift = int(round(4*math.sin(2*math.pi*i/len(beats))))
        origin = (8, 26 + lift)
        im = stage(w, h)
        shadow(im, 88, 194, 50 + lift, 9)
        if beat not in ("float", "cock"):           # scorched, fused sand where it struck
            age = max(0, i - beats.index("hurl") - 1)
            d = ImageDraw.Draw(im)
            r = 18 - min(6, age)
            d.ellipse((target[0]-r*1.6, target[1]-r*0.5, target[0]+r*1.6, target[1]+r*0.5), fill=C("6d5536"))
            d.ellipse((target[0]-r, target[1]-r*0.3, target[0]+r, target[1]+r*0.3), fill=C("4a3a26"))
        hands, body = poses[beat]
        orbs = (True, beat in ("float", "cock"))
        art, turn = sirocco_turned(hands, body, orbs)
        im.alpha_composite(art, origin)
        c = Canvas(w)
        rng = random.Random(70 + i)
        if beat == "cock":                          # the gathered charge, crackling bigger
            k = i - beats.index("cock") + 1
            x, y = at(turn, (COCK[1][1][0], COCK[1][1][1] - 14), origin)
            c.glow(x, y, 16 + 6*k, CYANS[3], 160)
            c.oval(int(x), int(y), 4 + 2*k, 4 + 2*k, CYANS, lit=2, dark=2)
            for end in ((x-16-3*k, y-18), (x+18+3*k, y-14), (x+4, y-24-3*k), (x-10, y+14)):
                bolt(c, (x, y), end, rng, forks=1, w=1)
        if beat == "hurl":                          # thrown from the hand as the arm straightens
            struck = at(turn, HURL[1][1], origin)
            strike(c, struck, target, rng, 16)
        if beat == "through":                       # still crackling as the arm follows through
            strike(c, struck, target, rng, 22)
        if beat == "through2":
            long_bolt(c, struck, target, rng, w=2, jag=6)
            c.glow(target[0], target[1], 26, CYANS[3], 90)
        if beat in ("through", "through2", "ease", "after"):    # sparks thrown off the strike
            spray = random.Random(i)
            for _ in range(10 if beat.startswith("through") else 4):
                a = spray.uniform(math.pi, 2*math.pi)
                r = spray.uniform(6, 28)
                c.dot(int(target[0] + math.cos(a)*r), int(target[1] + math.sin(a)*r*0.6), CYANS[5], 2)
        if beat == "regrow":                        # a new spark in the empty hand
            x, y = at(turn, (FLOAT[1][1][0], FLOAT[1][1][1] - 14), origin)
            k = i - beats.index("regrow") + 1
            c.glow(x, y, 4 + 4*k, CYANS[3], 120)
            c.oval(int(x), int(y), 1 + k*2, 1 + k*2, CYANS, lit=1, dark=1)
        im.alpha_composite(c.im.crop((0, 0, w, h)))
        frames.append((im, times[beat]))
    return frames

# ------------------------------------------------------------------ Sirocco: tornados

# both hands carry the wind round from far behind on its left to a wide fling at the foe,
# the whole body turning with them, and on round after it
GATHER = (((-44, 30), (-68, 40)), ((-2, 40), (-36, 48)))
FLING = (((8, 36), (46, 30)), ((44, 18), (80, 6)))
SWEEP = (((18, 42), (54, 46)), ((46, 32), (80, 44)))
GATHER_BODY = (-0.9, -14, (-10, 0))
FLING_BODY = (0.7, 14, (10, 2))
SWEEP_BODY = (0.95, 20, (14, 6))

def tornado_frames():
    """It turns right round to gather the wind behind it on its left, then swings both
    arms through in one wide fling: a tornado spins up where its hands let go and runs
    out across the sand, growing, until it blows itself out."""
    w, h = 420, 200
    beats = ["float"]*3 + ["gather"]*4 + ["fling", "sweep", "sweep"] + ["run"]*12 + ["float"]*2
    times = {"float": 90, "gather": 110, "fling": 60, "sweep": 80, "run": 70}
    frames, run, start = [], 0, None
    for i, beat in enumerate(beats):
        phase(i/len(beats))
        lift = int(round(4*math.sin(2*math.pi*i/len(beats))))
        origin = (8, 14 + lift)
        im = stage(w, h)
        shadow(im, 88, 182, 50 + lift, 9)
        if beat in ("fling", "sweep", "run"):
            run += 1
        if beat == "gather":
            k = i - beats.index("gather") + 1
            hands, body = GATHER, blend(STILL, GATHER_BODY, min(1, k/2))
        elif beat == "fling": hands, body = FLING, FLING_BODY
        elif beat == "sweep": hands, body = SWEEP, SWEEP_BODY
        elif beat == "run" and run < 6: hands, body = FLOAT, blend(SWEEP_BODY, STILL, (run - 3)/3)
        else: hands, body = FLOAT, STILL
        orbs = (beat == "float" or (beat == "run" and run >= 6),) * 2
        art, turn = sirocco_turned(hands, body, orbs)
        c = Canvas(w)
        if beat == "fling":
            start = at(turn, FLING[1][1], origin)
        if run:                                     # the tornado, running out from where it was let go
            f = run/15
            x = start[0] + 20 + f*(380 - start[0])
            size = 22 + f*38
            fade = 1 if f < 0.75 else max(0, 1 - (f - 0.75)/0.25)
            shadow(im, int(x), 186, int(size*0.45), 6)
            tornado(c, int(x), int(186 - size*2.3), 186, size*1.5, f*4, sky=True, sand=f > 0.2)
            if fade < 1:
                c.im.putalpha(c.im.getchannel("A").point(lambda a: int(a*fade)))
        im.alpha_composite(art, origin)
        if beat == "gather":                        # the wind wound up between the hands
            cx, cy = at(turn, (-52, 34), origin)
            d = ImageDraw.Draw(c.im)
            for j in range(k + 2):
                r = 6 + j*5
                a = (i*70 + j*90) % 360
                d.arc((cx-r, cy-r*0.6, cx+r, cy+r*0.6), a, a+200, fill=CLOUD[4 if j % 2 else 5], width=2)
        im.alpha_composite(c.im.crop((0, 0, w, h)))
        frames.append((im, times[beat]))
    return frames

# ------------------------------------------------------------------ the Haboob: a top, then a tornado

def squash(art, scale, flip):
    """The figure turned on its axis: narrowed to `scale` of its width, seen from the
    other side when `flip`."""
    if flip: art = art.transpose(Image.FLIP_LEFT_RIGHT)
    w = max(2, int(art.width*scale))
    out = Image.new("RGBA", art.size)
    out.alpha_composite(art.resize((w, art.height), Image.NEAREST), ((art.width - w)//2, 0))
    return out

def faded(im, k):
    out = im.copy()
    out.putalpha(out.getchannel("A").point(lambda a: int(a*k)))
    return out

def spin_frames():
    """Standing on its whirl as on a point, it starts to turn, faster and faster, until
    the two of it blur into one, the storm and the sand pull out round it, and it is a
    tornado: lightning at the top, sand at the foot. Then it slows and is the twins again."""
    W, H = 280, 270
    ox, oy = 28, 6
    # (turns per frame, how far into the tornado 0 to 1, milliseconds)
    plan = ([(0, 0, 100)]*3 + [(0.06, 0, 90), (0.1, 0, 80), (0.15, 0, 70), (0.21, 0, 60), (0.28, 0, 60),
            (0.34, 0, 50), (0.4, 0, 50), (0.45, 0.15, 50), (0.45, 0.35, 50), (0.45, 0.6, 50), (0.45, 0.85, 50)]
            + [(0.45, 1, 60)]*10
            + [(0.45, 0.8, 50), (0.4, 0.55, 50), (0.34, 0.3, 50), (0.25, 0.1, 60), (0.15, 0, 70),
               (0.08, 0, 90), (0.03, 0, 100)] + [(0, 0, 100)]*2)
    angle, frames = 0.0, []
    for i, (speed, storm, ms) in enumerate(plan):
        phase(i/len(plan))
        angle += speed
        im = stage(W, H)
        shadow(im, W//2, 252, int(70 - 20*storm), 10)
        art = T.haboob("together", True, "falcon")
        body = Image.new("RGBA", (W, H))
        if storm < 1:
            turn = math.cos(2*math.pi*angle)
            figure = squash(art, max(0.1, abs(turn)), turn < 0)
            if speed > 0.25:                        # spinning too fast to see: a blur of its turns
                for back in (0.08, 0.16):
                    t = math.cos(2*math.pi*(angle - back))
                    body.alpha_composite(faded(squash(art, max(0.1, abs(t)), t < 0), 0.35), (ox, oy))
            body.alpha_composite(figure, (ox, oy))
            if storm: body = faded(body, max(0, 1 - storm*1.8))
        im.alpha_composite(body)
        c = Canvas(W)
        if speed > 0.05:                            # the wind it throws off as it turns
            d = ImageDraw.Draw(c.im)
            strength = min(1, speed/0.4)
            for k, (y, rw) in enumerate(((90, 104), (140, 96), (196, 62), (232, 40))):
                a = (angle*360*1.3 + k*95) % 360
                col = (CLOUD if y < 150 else SANDS)[4][:3] + (int(230*strength),)
                d.arc((W//2 - rw, y - 10, W//2 + rw, y + 10), a, a + 70 + 90*strength, fill=col, width=2)
        if storm:                                   # the funnel grows up out of its whirl
            tornado(c, W//2, int(150 - 100*storm), 250, 50 + 130*storm, angle, sky=True, sand=True,
                    sparks=random.Random(i // 2) if storm >= 0.85 else None, bend=0.45)
            if storm < 1:
                c.im = faded(c.im, min(1, storm*2.5))
        im.alpha_composite(c.im.crop((0, 0, W, H)))
        frames.append((im, ms))
    return frames

# ------------------------------------------------------------------ the Haboob: lightning and tornado, punches

# The joined twins pivot like a top on the point of their whirl, so the whole of them
# turns and leans into a move, with nothing left behind. Arms are (elbow, hand), x from
# the middle and y as drawn; left first. The falcon (Sirocco) is the left side, the jackal
# (Simoom) the right; the upper arms are the storm's, the lower the sand's.
HAB_PAD = 50                     # room round the drawing to lean into
HAB_MID = 112 + HAB_PAD          # the middle of the padded drawing
HAB_TIP = (HAB_MID, 214 + HAB_PAD)
SKY_REST = (((-66, 88), (-84, 40)), ((66, 88), (84, 40)))
SAND_REST = (((-58, 124), (-78, 146)), ((58, 124), (78, 146)))

HAB_WAIST = (HAB_MID, 146 + HAB_PAD)

class Chain:
    """Turns applied one after another: a point goes through each in order."""
    def __init__(self, *turns): self.turns = turns
    def point(self, p):
        for t in self.turns: p = t.point(p)
        return p

def bend(body):
    """How a move's body (twist, lean, shift) is shared out: most of it in the upper body,
    turning and leaning at the waist over the whirl, the rest tipping the whole of it on
    the whirl's point."""
    t, l, (dx, dy) = body[:3]
    stretch = body[3] if len(body) > 3 else 1.0
    return ((max(-1, min(1, t*1.2)), l*1.3, (dx*0.7, dy*0.8), stretch), (0, l*0.35, (dx*0.5, dy*0.5)))

def hab_chain(body):
    upper, whole = bend(body)
    return Chain(Turn(HAB_WAIST, *upper), Turn(HAB_TIP, *whole))

def haboob_turned(body, sky=None, sand=None, orbs=(True, True), claws_up=(False, False),
                  fists=(False,)*4, front=()):
    kw = dict(sky_arms=sky or SKY_REST, sand_arms=sand or SAND_REST, orbs=orbs, claws_up=claws_up,
              fists=fists, front=front)
    rooms = []
    for layer in ("whirl", "upper"):
        art = T.haboob("together", True, "falcon", layer=layer, **kw)
        room = Image.new("RGBA", (art.width + 2*HAB_PAD, art.height + 2*HAB_PAD))
        room.alpha_composite(art, (HAB_PAD, HAB_PAD))
        rooms.append(room)
    whirl_room, upper_room = rooms
    upper, whole = bend(body)
    waist, tip = Turn(HAB_WAIST, *upper), Turn(HAB_TIP, *whole)
    h = upper_room.height
    whirl_room.alpha_composite(waist.apply(upper_room, h, (0, 0, h)))
    return tip.apply(whirl_room, h, (0, 0, h)), Chain(waist, tip)

def hab_place(im, art, origin):
    """Puts the turned, padded drawing on the stage with its middle where `origin` says."""
    im.alpha_composite(art, (origin[0] - HAB_PAD, origin[1] - HAB_PAD))

def hab_at(turn, p, origin):
    x, y = turn.point((HAB_MID + p[0], p[1] + HAB_PAD))
    return (x + origin[0] - HAB_PAD, y + origin[1] - HAB_PAD)

def mirror_arm(arm):
    return tuple((-x, y) for x, y in arm)

def mirror_body(body):
    return (-body[0], -body[1], (-body[2][0], body[2][1]))

def with_arm(rest, side, arm):
    return tuple(arm if i == side else rest[i] for i in (0, 1))

# lightning from the storm's upper arms, pitched overhand: given for the left arm, at a
# foe on the left; the right arm throws the mirror, at a foe on the right
B_COCK = ((-58, 86), (-50, 48))          # the elbow out and the hand up beside the head
B_HURL = ((-72, 92), (-106, 104))        # whipped out and down toward the foe
B_THROUGH = ((-42, 114), (-16, 130))     # carried on down across the body
B_DRIVE = ((-64, 92), (-72, 62))         # the shoulder drives round first, the hand still back by the head
B_COCK_BODY, B_DRIVE_BODY = (0.5, 8, (5, -2)), (-0.1, -3, (-2, 2))
B_HURL_BODY, B_THROUGH_BODY = (-0.5, -12, (-7, 3)), (-0.85, -17, (-11, 6))
# both arms at once pull the body neither way, so it rears up and back, then drives
# down and forward through both throws and on into a crouch
BOTH_BODY = {"cock": (0, 0, (0, -14), 1.08), "drive": (0, 0, (0, 2), 1.0), "hurl": (0, 0, (0, 12), 0.92),
             "through": (0, 0, (0, 20), 0.84)}
# the tornado: all four hands swung round together to the left, winding up the storm,
# then flung out wide to the right, and on round
T_GATHER_SKY = (((-70, 96), (-98, 110)), ((10, 96), (-40, 104)))
T_GATHER_SAND = (((-66, 134), (-100, 150)), ((6, 146), (-44, 154)))
T_FLING_SKY = (((2, 92), (50, 84)), ((70, 82), (108, 72)))
T_FLING_SAND = (((8, 140), (52, 140)), ((68, 128), (108, 124)))
T_SWEEP_SKY = (((14, 104), (58, 108)), ((72, 96), (104, 102)))
T_SWEEP_SAND = (((16, 150), (58, 160)), ((66, 140), (100, 158)))
T_GATHER_BODY, T_FLING_BODY, T_SWEEP_BODY = (-0.8, -12, (-8, 0)), (0.7, 13, (9, 2)), (0.9, 16, (12, 4))

def storm_throw_frames(together=False):
    """Lightning pitched from both of the storm's upper hands, the left then the right
    (or, `together`, both at once), then all four hands swung round together and flung
    out in one throw: a tornado of storm and sand, lightning in its cloud, running out
    across the ground."""
    W, H = 680, 300
    origin = (W//2 - 112, 30)
    targets = ((70, 276), (W - 70, 276))
    bolts = [("bolt", (0, 1))] if together else [("bolt", (0,)), ("bolt", (1,))]
    beats = [("idle", (), 0)]*3
    for _, sides in bolts:
        beats += [("cock", sides, k) for k in range(3)] + [("drive", sides, 0), ("hurl", sides, 0),
                   ("through", sides, 0), ("through", sides, 1), ("through", sides, 2), ("ease", sides, 0)]
    beats += [("gather", (), k) for k in range(4)] + [("fling", (), 0), ("sweep", (), 0), ("sweep", (), 1)]
    beats += [("after", (), k) for k in range(10)] + [("idle", (), 0)]*2
    times = {"idle": 90, "cock": 110, "drive": 55, "hurl": 55, "through": 75, "ease": 90, "gather": 110,
             "fling": 60, "sweep": 80, "after": 70}
    frames, struck, hurled, spin_at, run = [], {}, {}, None, 0
    for i, (beat, sides, k) in enumerate(beats):
        phase(i/len(beats))
        sky, sand, body = SKY_REST, SAND_REST, STILL
        orbs, front = [True, True], ()
        if beat in ("cock", "drive", "hurl", "through"):
            arm = {"cock": B_COCK, "drive": B_DRIVE, "hurl": B_HURL, "through": B_THROUGH}[beat]
            b = {"cock": B_COCK_BODY, "drive": B_DRIVE_BODY, "hurl": B_HURL_BODY, "through": B_THROUGH_BODY}[beat]
            if beat == "through" and k: b = blend(b, STILL, 0.3*k)
            for side in sides:
                sky = with_arm(sky, side, arm if side == 0 else mirror_arm(arm))
                orbs[side] = beat in ("cock", "drive")
                if beat == "through": front += (("sky", side),)
            # one arm throwing turns the body with it; both at once, it rises then bursts out
            body = (b if sides == (0,) else mirror_body(b)) if len(sides) == 1 else \
                blend(BOTH_BODY[beat], STILL, 0.3*k if beat == "through" else 0)
        if beat == "ease":
            body = blend(B_THROUGH_BODY if sides == (0,) else mirror_body(B_THROUGH_BODY), STILL, 0.6) \
                if len(sides) == 1 else STILL
            for side in sides: orbs[side] = False
        if beat == "gather":
            sky, sand, body = T_GATHER_SKY, T_GATHER_SAND, blend(STILL, T_GATHER_BODY, min(1, (k + 1)/2))
            front = (("sky", 1), ("sand", 1))
        if beat in ("fling", "sweep"):
            sky, sand = (T_FLING_SKY, T_FLING_SAND) if beat == "fling" else (T_SWEEP_SKY, T_SWEEP_SAND)
            body = T_FLING_BODY if beat == "fling" else blend(T_SWEEP_BODY, STILL, 0.3*k)
            orbs, front = [False, False], (("sky", 0), ("sand", 0))
        if beat == "after" and k < 3:               # easing back, the lightning growing back in its hands
            body, orbs = blend(T_SWEEP_BODY, STILL, (k + 1)/3), [k == 2, k == 2]
        art, turn = haboob_turned(body, sky, sand, tuple(orbs), (False, False), (False,)*4, front)
        im = stage(W, H)
        shadow(im, W//2 + int(body[2][0]), 268, 64, 10)
        c = Canvas(W)
        rng = random.Random(90 + i)
        for side, at_frame in hurled.items():       # scorched sand where each bolt struck
            x, y = targets[side]
            r = 18 - min(6, i - at_frame)
            d = ImageDraw.Draw(im)
            d.ellipse((x-r*1.6, y-r*0.5, x+r*1.6, y+r*0.5), fill=C("6d5536"))
            d.ellipse((x-r, y-r*0.3, x+r, y+r*0.3), fill=C("4a3a26"))
        if beat == "fling":
            spin_at = hab_at(turn, T_FLING_SKY[1][1], origin)
        if spin_at:                                 # the tornado, running out to the right
            run += 1
            f = run/13
            x = spin_at[0] + 14 + f*(W - 60 - spin_at[0])
            size = 30 + f*44
            fade = 1 if f < 0.75 else max(0, 1 - (f - 0.75)/0.25)
            if fade > 0:
                shadow(im, int(x), 280, int(size*0.45), 6)
                t = Canvas(W)
                tornado(t, int(x), int(280 - size*2.3), 280, size*1.5, f*4, sky=True, sand=f > 0.2,
                        sparks=random.Random(i))
                if fade < 1:
                    t.im.putalpha(t.im.getchannel("A").point(lambda a: int(a*fade)))
                im.alpha_composite(t.im.crop((0, 0, W, H)))
        hab_place(im, art, origin)
        if beat == "cock":                          # the charge crackling bigger by the head
            for side in sides:
                hand = B_COCK[1] if side == 0 else mirror_arm(B_COCK)[1]
                x, y = hab_at(turn, (hand[0], hand[1] - 17), origin)
                c.glow(x, y, 16 + 6*(k + 1), CYANS[3], 160)
                c.oval(int(x), int(y), 5 + 2*(k + 1), 5 + 2*(k + 1), CYANS, lit=2, dark=2)
                for end in ((x-18-3*k, y-16), (x+16+3*k, y-18), (x, y-24-3*k)):
                    bolt(c, (x, y), end, rng, forks=1, w=1)
        if beat == "hurl":
            for side in sides:
                hand = B_HURL[1] if side == 0 else mirror_arm(B_HURL)[1]
                struck[side], hurled[side] = hab_at(turn, hand, origin), i
                strike(c, struck[side], targets[side], rng, 16)
        if beat == "through":
            for side in sides:
                if k == 0: strike(c, struck[side], targets[side], rng, 22)
                elif k == 1:
                    long_bolt(c, struck[side], targets[side], rng, w=2, jag=6)
                    c.glow(targets[side][0], targets[side][1], 26, CYANS[3], 90)
        if beat == "gather":                        # the storm wound up between all four hands
            cx, cy = hab_at(turn, (-74, 128), origin)
            d = ImageDraw.Draw(c.im)
            for j in range(k + 3):
                r = 8 + j*6
                a = (i*70 + j*90) % 360
                col = (CLOUD if j % 2 else SANDS)[4 + (j // 2) % 2]
                d.arc((cx-r, cy-r*0.6, cx+r, cy+r*0.6), a, a+210, fill=col, width=2)
            if k >= 2:
                bolt(c, (cx - 8, cy - 10), (cx + 10, cy + 8), rng, forks=1, w=1)
        im.alpha_composite(c.im.crop((0, 0, W, H)))
        frames.append((im, times[beat]))
    return frames

# ------------------------------------------------------------------ the Haboob: swipes and ground smashes

# the jackal's lower arms only; the storm's stay up, holding their lightning. Given for
# the left arm; the right is the mirror.
# Each blow is led by the body: it coils away, then the shoulder drives round (or down)
# while the arm still trails behind, then the arm whips through, and the body carries
# on past after it before settling.
SWIPE_WIND = ((-64, 100), (-98, 76))       # drawn back high and out, claws up
SWIPE_LEAD = ((-70, 118), (-100, 104))     # the shoulder comes round; the arm still trails back
SWIPE_RAKE = ((-22, 150), (24, 162))       # raked across low in front
SWIPE_THROUGH = ((2, 152), (54, 150))      # and on through to the far side
SWIPE_WIND_BODY, SWIPE_LEAD_BODY = (-0.9, -14, (-7, -2)), (0.2, 4, (3, 3))
SWIPE_RAKE_BODY, SWIPE_THROUGH_BODY = (0.7, 14, (8, 5)), (1.0, 21, (11, 7))
SMASH_RAISE = ((-72, 84), (-60, 38))       # raised up high over its side, claws up
SMASH_LEAD = ((-74, 96), (-70, 60))        # the body drops and the shoulder drives down; the fist still up
SMASH_DOWN = ((-66, 172), (-72, 224))      # driven straight down into the ground, fist first
SMASH_RAISE_BODY, SMASH_LEAD_BODY = (-0.4, -10, (-2, -12)), (-0.3, -6, (-5, 6))
SMASH_DOWN_BODY, SMASH_THROUGH_BODY = (-0.4, -14, (-8, 16)), (-0.55, -19, (-11, 21))
GROUND = 262                                # where the ground is on the stage

def smash_fx(under, over, x, age, rng):
    """A fist driven into the ground: cracks under it, and sand and stones thrown up and
    out in a ring that spreads and settles. `under` is drawn behind the Haboob, `over`
    in front; `age` is frames since the blow."""
    d = ImageDraw.Draw(under)
    cracks = random.Random(int(x))
    for k in range(7):                                      # cracks across the ground
        a = math.pi*(k/6) + cracks.uniform(-0.2, 0.2)
        r = 30 + cracks.randint(0, 22)
        pts, px, py = [(x, GROUND)], x, GROUND
        for step in range(1, 4):
            px = x + math.cos(a)*r*step/3 + cracks.randint(-3, 3)
            py = GROUND + math.sin(a)*r*step/3*0.35*(1 if k % 2 else -1)
            pts.append((px, py))
        d.line(pts, fill=C("5c4426"), width=2)
    d.ellipse((x-16, GROUND-5, x+16, GROUND+5), fill=C("6b4f2c"))
    if age > 3: return
    o = ImageDraw.Draw(over)
    spread = 24 + age*20
    for k, col in enumerate((DUNE[2], DUNE[4], DUNE[5])):    # the ring of dust going out
        r = spread - k*5
        o.arc((x-r*1.6, GROUND-r*0.55, x+r*1.6, GROUND+r*0.35), 180, 360, fill=col, width=3 - k//2)
    for _ in range(22 - age*5):                              # stones and sand flung up
        a = rng.uniform(math.pi*1.05, math.pi*1.95)
        r = rng.uniform(10, 26) + age*16
        sx, sy = x + math.cos(a)*r*1.5, GROUND + math.sin(a)*r*1.2 - (12 - age*4)
        s = rng.choice((2, 2, 3, 4))
        o.ellipse((sx, sy, sx+s, sy+s*0.8), fill=DUNE[rng.choice((1, 3, 4))])
    if age == 0:                                             # the flash of the blow
        o.ellipse((x-18, GROUND-20, x+18, GROUND+4), fill=SANDS[5][:3] + (200,))
        for k in range(8):                                   # and its burst
            a = math.pi + k*math.pi/7
            o.line([(x + math.cos(a)*14, GROUND + math.sin(a)*10), (x + math.cos(a)*30, GROUND + math.sin(a)*22)],
                   fill=SANDS[5], width=2)

def combo_frames():
    """With the lower arms (the jackal's, nearest the ground): a swipe with the left,
    a swipe with the right, then a smash into the ground with the left and the right,
    the whole of it turning and dropping into each blow."""
    W, H = 340, 300
    origin = (W//2 - 112, 30)
    beats = [("idle", None, 0)]*2
    for side in (0, 1):
        beats += [("wind", side, 0), ("wind", side, 1), ("lead", side, 0), ("rake", side, 0),
                  ("through", side, 0), ("through", side, 1), ("through", side, 2)]
    for side in (0, 1):
        beats += [("raise", side, 0), ("raise", side, 1), ("drop", side, 0), ("smash", side, 0),
                  ("smash", side, 1), ("smash", side, 2), ("smash", side, 3)]
    beats += [("idle", None, k) for k in range(3)]
    times = {"idle": 90, "wind": 110, "lead": 55, "rake": 55, "through": 80, "raise": 110, "drop": 55,
             "smash": 70}
    frames, smashes = [], []
    for i, (beat, side, k) in enumerate(beats):
        phase(i/len(beats))
        flip = (lambda a: a) if side == 0 else mirror_arm
        flipb = (lambda b: b) if side == 0 else mirror_body
        sand, body, up, fists, front = SAND_REST, STILL, [False, False], [False]*4, ()
        if beat == "idle" and smashes and k == 0:          # easing up out of the last smash
            body = blend(mirror_body(SMASH_THROUGH_BODY), STILL, 0.6)
        if beat in ("wind", "lead", "rake", "through", "raise", "drop", "smash"):
            arm = {"wind": SWIPE_WIND, "lead": SWIPE_LEAD, "rake": SWIPE_RAKE, "through": SWIPE_THROUGH,
                   "raise": SMASH_RAISE, "drop": SMASH_LEAD, "smash": SMASH_DOWN}[beat]
            b = {"wind": SWIPE_WIND_BODY, "lead": SWIPE_LEAD_BODY, "rake": SWIPE_RAKE_BODY,
                 "through": SWIPE_THROUGH_BODY, "raise": SMASH_RAISE_BODY, "drop": SMASH_LEAD_BODY,
                 "smash": SMASH_DOWN_BODY}[beat]
            if beat == "through" and k: b = blend(b, STILL, 0.3*k)         # carrying on, then settling
            if beat == "smash" and k == 1: b = SMASH_THROUGH_BODY          # sinking on into the blow
            if beat == "smash" and k > 1: b = blend(SMASH_THROUGH_BODY, STILL, 0.3*(k - 1))
            body = flipb(b)
            sand = with_arm(SAND_REST, side, flip(arm))
            up[side] = beat in ("wind", "raise", "drop")
            fists[2 + side] = beat == "smash"
            if beat in ("lead", "rake", "through", "raise", "drop", "smash"): front = (("sand", side),)
        art, turn = haboob_turned(body, None, sand, (True, True), tuple(up), tuple(fists), front)
        im = stage(W, H)
        over = Image.new("RGBA", (W, H))
        if beat == "smash" and k == 0:
            hx, _ = hab_at(turn, flip(SMASH_DOWN)[1], origin)
            smashes.append((hx, i))
        rng = random.Random(30 + i)
        shadow(im, W//2 + int(body[2][0]), 268, 64, 10)
        for x, at_frame in smashes:                          # every blow so far leaves its mark
            smash_fx(im, over, x, i - at_frame, rng)
        hab_place(im, art, origin)
        im.alpha_composite(over)
        c = Canvas(W)
        if beat in ("rake", "through"):                      # the claws' trail across
            fade = 1.0 if beat == "rake" else (0.85 if k == 0 else 0.4)
            end, end_body = flip(SWIPE_RAKE if beat == "rake" else SWIPE_THROUGH), flipb(
                SWIPE_RAKE_BODY if beat == "rake" else SWIPE_THROUGH_BODY)
            a, b = flip(SWIPE_WIND)[1], end[1]
            s = 1 if side == 0 else -1
            c1, c2 = (a[0] - s*20, a[1] + 70), (b[0] - s*40, b[1] + 26)
            path = []
            for j in range(31):
                t = j/30
                x, y = T.bez(a, c1, c2, b, t)
                p = hab_chain(blend(flipb(SWIPE_WIND_BODY), end_body, t)).point(
                    (HAB_MID + x, y + 18*(2*t - 1) + HAB_PAD))
                path.append((p[0] + origin[0] - HAB_PAD, p[1] + origin[1] - HAB_PAD))
            claw_trail(c.im, path, fade)
        im.alpha_composite(c.im.crop((0, 0, W, H)))
        frames.append((im, times[beat]))
    return frames

def all_moves():
    save("anim_simoom_swipe.gif", swipe_frames(), 3)
    save("anim_simoom_burrow.gif", burrow_frames(), 2)
    save("anim_sirocco_bolt.gif", bolt_frames(), 2)
    save("anim_sirocco_tornado.gif", tornado_frames(), 2)
    save("anim_haboob_spin.gif", spin_frames(), 2)
    save("anim_haboob_storm_throw.gif", storm_throw_frames(), 2)
    save("anim_haboob_storm_both.gif", storm_throw_frames(together=True), 2)
    save("anim_haboob_combo.gif", combo_frames(), 2)
    T.PHASE = None

if __name__ == "__main__":
    all_moves()
