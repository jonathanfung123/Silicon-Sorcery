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

# ------------------------------------------------------------------ Simoom: claw swipes

REST = (((-38, 38), (-50, 50)), ((38, 38), (50, 50)))
# the right claw: drawn back high, raked across and down, carried through to the far side
WIND = (((-34, 34), (-44, 44)), ((40, 12), (56, -8)))
RAKE = (((-34, 36), (-44, 46)), ((14, 46), (-16, 58)))
FOLLOW = (((-36, 38), (-46, 48)), ((-24, 46), (-54, 50)))

# where the right claw travels: from wound up, raked across, and on through
RAKE_PATH = ((56, -8), (80, 40), (34, 82), (-16, 58))
FOLLOW_PATH = ((56, -8), (84, 52), (4, 90), (-54, 50))

def swipe_frames():
    """A rake with the right claw, then the left: wound up, raked, carried through."""
    beats = []
    for side in (1, -1):
        pose = (lambda p: p) if side == 1 else mirror_pose
        path = lambda pts: pts if side == 1 else tuple((-x, y) for x, y in pts)
        beats += [(pose(REST), 0, None, False, 90), (pose(REST), 0, None, False, 90),
                  (pose(WIND), 4*side, None, True, 110), (pose(WIND), 5*side, None, True, 160),
                  (pose(RAKE), -6*side, (path(RAKE_PATH), 1.0), True, 60),
                  (pose(FOLLOW), -9*side, (path(FOLLOW_PATH), 0.85), True, 90),
                  (pose(FOLLOW), -8*side, (path(FOLLOW_PATH), 0.4), True, 100),
                  (pose(REST), -3*side, None, False, 90)]
    frames = []
    for i, (hands, lean, slash, snarl, ms) in enumerate(beats):
        phase(i/len(beats))
        art = T.simoom("up", True, hands=hands, lean=lean, slash=slash, snarl=snarl)
        im = stage(176, 180)
        shadow(im, 88, 160, 66, 12)
        im.alpha_composite(art, (8, 8))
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
        art = T.simoom("under", True)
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

FLOAT = (((-34, 46), (-52, 36)), ((34, 46), (52, 36)))
RAISE = (((-34, 48), (-50, 38)), ((40, 8), (32, -26)))         # the right hand drawn back overhead
HURL = (((-36, 48), (-52, 40)), ((44, 26), (74, 22)))          # ...and flung out toward the foe

def sirocco_on(im, pose, x, y, orbs=(True, True), cast=False):
    art = T.sirocco("cast" if cast else "idle", "falcon", hands=pose, orbs=orbs)
    im.alpha_composite(art, (x, y))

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
    """Floating, the right hand rises with its lightning held high, then throws it: the
    bolt cracks across to the foe, flashes, and leaves the sand scorched."""
    w, h = 420, 212
    target = (360, 180)
    beats = (["float"]*4 + ["raise"]*3 + ["hurl", "flash", "flash2", "after", "after", "after"]
             + ["regrow"]*3 + ["float"]*2)
    times = {"float": 90, "raise": 110, "hurl": 60, "flash": 60, "flash2": 70, "after": 90, "regrow": 90}
    frames = []
    for i, beat in enumerate(beats):
        phase(i/len(beats))
        lift = int(round(4*math.sin(2*math.pi*i/len(beats))))
        im = stage(w, h)
        shadow(im, 88, 194, 50 + lift, 9)
        if beat in ("after", "flash2", "regrow") or beat == "flash":
            age = {"flash": 0, "flash2": 1}.get(beat, 2 + max(0, i - beats.index("after")))
            d = ImageDraw.Draw(im)                  # scorched, fused sand where it struck
            r = 18 - min(6, age)
            d.ellipse((target[0]-r*1.6, target[1]-r*0.5, target[0]+r*1.6, target[1]+r*0.5), fill=C("6d5536"))
            d.ellipse((target[0]-r, target[1]-r*0.3, target[0]+r, target[1]+r*0.3), fill=C("4a3a26"))
        pose = {"float": FLOAT, "raise": RAISE, "hurl": HURL, "flash": HURL, "flash2": HURL,
                "after": FLOAT, "regrow": FLOAT}[beat]
        orbs = (True, beat in ("float", "raise"))
        sirocco_on(im, pose, 8, 26 + lift, orbs, cast=beat == "raise")
        c = Canvas(w)
        rng = random.Random(70 + i)
        hand = (8 + 80 + 74, 26 + lift + 46 + 22 - 14)
        if beat == "raise":                         # the gathered charge, crackling bigger
            x, y = 8 + 80 + 32, 26 + lift + 46 - 26 - 14
            k = i - beats.index("raise") + 1
            c.glow(x, y, 16 + 6*k, CYANS[3], 160)
            c.oval(x, y, 4 + 2*k, 4 + 2*k, CYANS, lit=2, dark=2)
            for end in ((x-16-3*k, y-18), (x+18+3*k, y-14), (x+4, y-24-3*k), (x-10, y+14)):
                bolt(c, (x, y), end, rng, forks=1, w=1)
        if beat in ("hurl", "flash"):
            strike(c, hand, target, rng, 16 if beat == "hurl" else 22)
        if beat == "flash2":
            long_bolt(c, hand, target, rng, w=2, jag=6)
            c.glow(target[0], target[1], 26, CYANS[3], 90)
        if beat in ("flash", "flash2", "after"):    # sparks thrown off the strike
            spray = random.Random(i)
            for _ in range(10 if beat != "after" else 4):
                a = spray.uniform(math.pi, 2*math.pi)
                r = spray.uniform(6, 28)
                c.dot(int(target[0] + math.cos(a)*r), int(target[1] + math.sin(a)*r*0.6), CYANS[5], 2)
        if beat == "regrow":                        # a new spark in the empty hand
            x, y = 8 + 80 + 52, 26 + lift + 46 + 36 - 14
            k = i - beats.index("regrow") + 1
            c.glow(x, y, 4 + 4*k, CYANS[3], 120)
            c.oval(x, y, 1 + k*2, 1 + k*2, CYANS, lit=1, dark=1)
        im.alpha_composite(c.im.crop((0, 0, w, h)))
        frames.append((im, times[beat]))
    return frames

# ------------------------------------------------------------------ Sirocco: tornados

GATHER = (((-40, 20), (-20, 10)), ((-6, 36), (-26, 24)))        # both hands swept to one side, winding the air
FLING = (((-6, 40), (30, 30)), ((40, 24), (70, 14)))           # ...and flung out together

def tornado_frames():
    """Both hands gather the wind to one side, then fling it: a tornado spins up at its
    hands and runs out across the sand, growing, until it blows itself out."""
    w, h = 420, 200
    beats = ["float"]*3 + ["gather"]*4 + ["fling"] + ["run"]*14 + ["float"]*2
    times = {"float": 90, "gather": 100, "fling": 70, "run": 70}
    frames = []
    run = 0
    for i, beat in enumerate(beats):
        phase(i/len(beats))
        lift = int(round(4*math.sin(2*math.pi*i/len(beats))))
        im = stage(w, h)
        shadow(im, 88, 182, 50 + lift, 9)
        c = Canvas(w)
        if beat == "run":
            run += 1
            f = run/14
            x = 175 + f*220
            size = 26 + f*34
            fade = 1 if f < 0.75 else 1 - (f - 0.75)/0.25
            shadow(im, int(x), 186, int(size*0.45), 6)
            tornado(c, int(x), int(186 - size*2.3), 186, size*1.5, f*4, sky=True, sand=f > 0.25)
            if fade < 1:
                c.im.putalpha(c.im.getchannel("A").point(lambda a: int(a*fade)))
        pose = {"float": FLOAT, "gather": GATHER, "fling": FLING, "run": FLING if run < 3 else FLOAT}[beat]
        orbs = (beat == "float" or (beat == "run" and run >= 3),) * 2
        sirocco_on(im, pose, 8, 14 + lift, orbs)
        if beat == "gather":                        # the wind wound up between the hands
            k = i - beats.index("gather") + 1
            cx, cy = 8 + 80 - 22, 14 + lift + 46 + 18
            d = ImageDraw.Draw(c.im)
            for j in range(k + 1):
                r = 6 + j*5
                a = (i*70 + j*90) % 360
                d.arc((cx-r, cy-r*0.6, cx+r, cy+r*0.6), a, a+200, fill=CLOUD[4 if j % 2 else 5], width=2)
        if beat == "fling":
            tornado(c, 170, 150, 186, 30, 0, sky=True, sand=False)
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

def all_moves():
    save("anim_simoom_swipe.gif", swipe_frames(), 3)
    save("anim_simoom_burrow.gif", burrow_frames(), 2)
    save("anim_sirocco_bolt.gif", bolt_frames(), 2)
    save("anim_sirocco_tornado.gif", tornado_frames(), 2)
    save("anim_haboob_spin.gif", spin_frames(), 2)
    T.PHASE = None

if __name__ == "__main__":
    all_moves()
