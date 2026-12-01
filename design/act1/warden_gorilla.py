"""The Hollow Warden as a vine ape: a hulking, knuckle-walking body made entirely of braided
thorn vines, the great red machine eye for its head. Concept art only, a draft beside the
mound version (warden_vines.py), whose kit it borrows. Needs Pillow.
`python3 warden_gorilla.py` writes warden_gorilla.png and anim_warden_gorilla_walk.gif."""
import math, os, random
from PIL import Image, ImageDraw
import warden_vines as wv
from warden_vines import (Canvas, vine, eye, bud, leaf, cable, font, C, OUT, BACK, SHADOW,
                          VINE, VINED, BARK, LEAF, EARTH)

W, H = 300, 260
GROUND = 236
FRAMES = 12

def wave(off=0.0, amp=1.0):
    return wv.wave(off, amp)

def lerp(a, b, t): return (a[0] + (b[0] - a[0])*t, a[1] + (b[1] - a[1])*t)

def ik(a, b, l1, l2, bend):
    """Two-bone reach from `a` toward `b`: returns (joint, end). `bend` +1 or -1 picks the side."""
    dx, dy = b[0] - a[0], b[1] - a[1]
    d = max(1.0, min(math.hypot(dx, dy), l1 + l2 - 0.5))
    base = math.atan2(dy, dx)
    k = math.acos(max(-1, min(1, (l1*l1 + d*d - l2*l2)/(2*l1*d))))
    j = (a[0] + math.cos(base + bend*k)*l1, a[1] + math.sin(base + bend*k)*l1)
    return j, (a[0] + math.cos(base)*d, a[1] + math.sin(base)*d)

# ------------------------------------------------------------------ body parts

def bundle(c, joints, widths, skin, strands, seed, thorns=0.6, back=VINED):
    """A limb as a rope of vines: a dark core so no gaps show, then strands braiding
    across one another from joint to joint, and a knot of vine at each bend."""
    m = c.mask(lambda d: [d.ellipse((x - w*0.8, y - w*0.8, x + w*0.8, y + w*0.8), fill=255)
                          for i in range(len(joints) - 1) for t in range(13)
                          for (x, y), w in [(lerp(joints[i], joints[i+1], t/12),
                                             widths[i] + (widths[i+1] - widths[i])*t/12)]])
    c.shade(m, back, lit=1, dark=3)
    r = random.Random(seed)
    for s in range(strands):
        off = (s - (strands - 1)/2)/max(1, (strands - 1)/2)
        for i in range(len(joints) - 1):
            a, b = joints[i], joints[i+1]
            dx, dy = b[0] - a[0], b[1] - a[1]
            l = math.hypot(dx, dy) or 1
            px, py = -dy/l, dx/l
            a, b = (a[0] - dx/l*4, a[1] - dy/l*4), (b[0] + dx/l*4, b[1] + dy/l*4)   # overlap at the joints
            wa, wb = widths[i], widths[i+1]
            twist = r.choice((-1, 1))*0.7
            offs = (off*wa*0.55, twist*off*wa*0.5, -twist*off*wb*0.5, off*wb*0.55)
            pts = [(p[0] + px*o, p[1] + py*o) for p, o in zip((a, lerp(a, b, 1/3), lerp(a, b, 2/3), b), offs)]
            sw0, sw1 = max(2.5, wa*1.3/strands), max(2.0, wb*1.3/strands)
            vine(c, pts, sw0, sw1, skin if (s + i) % 3 else VINED, thorns=thorns, seed=seed*50 + s*7 + i)
    for j, w in zip(joints[1:-1], widths[1:-1]):         # knots where the vines bunch at the bends
        c.oval(j[0], j[1], w*0.75, w*0.7, skin, lit=2, dark=3)
        vine(c, ((j[0] - w*0.8, j[1] - w*0.3), (j[0] - w*0.2, j[1] - w), (j[0] + w*0.6, j[1] - w*0.6),
                 (j[0] + w*0.7, j[1] + w*0.4)), 3.5, 2.5, skin, thorns=0.6, seed=seed + 900)

def fist(c, p, size, skin, seed, lifted=0):
    """A knuckle of knotted vine, thorny across the knuckles, pressed to the ground."""
    x, y = p
    c.oval(x, y, size*1.05, size*0.85, skin, lit=2, dark=3)
    r = random.Random(seed)
    for k in range(3):
        a = r.uniform(0, 2*math.pi)
        vine(c, ((x + math.cos(a)*size, y + math.sin(a)*size*0.8), (x + math.cos(a + 1)*size*1.2, y + math.sin(a + 1)*size),
                 (x + math.cos(a + 2)*size*1.1, y + math.sin(a + 2)*size*0.9), (x + math.cos(a + 2.6)*size*0.8, y + math.sin(a + 2.6)*size*0.7)),
             3.5, 2.5, VINE, thorns=1.2, seed=seed*10 + k)
    for k in range(3):                                    # the knuckle thorns, big ones
        kx = x - size*0.5 + k*size*0.5
        c.poly([(kx - 2, y + size*0.5), (kx + 1, y + size*0.5 + 5 - lifted*0.3), (kx + 3, y + size*0.5)],
               wv.THORN, lit=1, dark=1)

def foot(c, p, skin, seed, planted=True):
    """Root toes splayed out from the heel, curling where they grip."""
    x, y = p
    r = random.Random(seed)
    for k in range(4):
        reach = 16 + k*4 + r.randint(-3, 3)
        a = math.radians(-10 + k*12) if planted else math.radians(40 + k*10)
        tip = (x + math.cos(a)*reach, y + math.sin(a)*reach*0.3 + (2 if planted else 0))
        vine(c, ((x - 4, y - 4), (x + 4, y - 6), (tip[0] - 4, tip[1] - 3), tip), 5, 2, BARK if k % 2 else skin,
             thorns=0.3, seed=seed*10 + k, curl=(160 if planted else 240))
    c.oval(x - 2, y - 4, 7, 6, skin, lit=2, dark=2)

# ------------------------------------------------------------------ poses

def rig(pose, t=0.0):
    """Where everything goes. `t` runs 0..1 through the walk cycle."""
    G = GROUND
    if pose == "walk":
        cyc = lambda ph: 2*math.pi*(t + ph)
        bob = 2.5*math.cos(2*cyc(0))
        sx = 3*math.sin(cyc(0))
        p = dict(hip=(116, 164 + bob), sN=(168 + sx, 100 + bob), sF=(184 - sx, 94 + bob), head=(204, 116 + bob*1.3))
        def step(ph, x, y, stride, lift):
            s, cs = math.sin(cyc(ph)), math.cos(cyc(ph))
            return (x + stride*s, y - lift*max(0, cs)), max(0, cs)
        p["fN"], p["fN_up"] = step(0.0, 200, G - 8, 16, 14)
        p["fF"], p["fF_up"] = step(0.5, 224, G - 10, 16, 14)
        p["tN"], p["tN_up"] = step(0.5, 132, G, 10, 8)
        p["tF"], p["tF_up"] = step(0.0, 104, G - 2, 10, 8)
        p["eye"] = (0.55, 0.1)
        return p
    base = dict(hip=(116, 164), sN=(168, 100), sF=(184, 94), head=(204, 116),
                fN=(200, G - 8), fF=(224, G - 10), tN=(132, G), tF=(104, G - 2), eye=(0.5, 0.1))
    breath = wave(0, 2)
    base.update(hip=(116, 164 + breath*0.5), sN=(168, 100 + breath), sF=(184, 94 + breath), head=(204, 116 + breath))
    if pose == "idle" and wv.PHASE is not None:
        base["eye"] = (0.5 + wave(0.1, 0.4), 0.1 + wave(0.35, 0.3))
    if pose == "asleep":
        base.update(hip=(112, 190), sN=(160, 166), sF=(174, 162), head=(198, 184),
                    fN=(196, G - 8), fF=(214, G - 10), eye=(0, 0))
    if pose == "rear":                                    # up on its legs, both fists raised to pound
        base.update(hip=(122, 162), sN=(140, 92), sF=(158, 86), head=(170, 106),
                    fN=(110, 34), fF=(196, 30), tN=(138, G), tF=(106, G - 2), eye=(0.3, -0.2))
    if pose == "pound":                                   # thrown forward, both fists driven into the earth
        base.update(hip=(112, 160), sN=(168, 120), sF=(182, 114), head=(204, 140),
                    fN=(196, G - 6), fF=(220, G - 8), eye=(0.3, 0.5))
    if pose == "lunge":                                   # one great overhand swing
        base.update(hip=(116, 164), sN=(166, 98), sF=(182, 92), head=(204, 114),
                    fN=(140, 40), fF=(226, G - 10), eye=(0.7, 0.0))
    return base

def warden(pose="idle", t=0.0):
    c = Canvas(W, H)
    p = rig(pose, t)
    asleep = pose == "asleep"
    hip, sN, sF, hd = p["hip"], p["sN"], p["sF"], p["head"]
    raised = pose in ("rear",)

    # the far side first, in shade
    elbF, wrF = ik(sF, p["fF"], 70, 66, -1 if raised else 1)
    bundle(c, (sF, elbF, wrF), (22, 17, 13), VINED, 5, seed=1, back=wv.ramp("101e1a", "182c28", "233f37", "2f5244", "3c6452", "548068"))
    fist(c, wrF, 13, VINED, seed=2, lifted=p.get("fF_up", 0))
    hipF = (hip[0] - 4, hip[1] - 4)
    kneeF, ftF = ik(hipF, p["tF"], 40, 40, -1)
    bundle(c, (hipF, kneeF, ftF), (20, 15, 10), VINED, 4, seed=3)
    foot(c, ftF, VINED, seed=4, planted=p.get("tF_up", 0) < 0.3)

    # the torso: a heavy tangle, the shoulders high and the hips low, the way an ape stands
    tc = lerp(hip, sN, 0.5)
    ang = math.atan2(sN[1] - hip[1], sN[0] - hip[0])
    trx, try_ = math.hypot(sN[0] - hip[0], sN[1] - hip[1])/2 + 22, 46
    def tor(a, k=1.0):
        x, y = math.cos(a)*trx*k, math.sin(a)*try_*k
        return (tc[0] + x*math.cos(ang) - y*math.sin(ang), tc[1] + x*math.sin(ang) + y*math.cos(ang))
    c.blob([tor(k*math.pi/6) for k in range(12)], VINED, lit=2, dark=6)
    r = random.Random(5)
    for layer, (count, skin, depth, wdt) in enumerate(((18, VINED, 0.95, 5), (16, VINED, 0.6, 5.5), (18, VINE, 0.75, 6), (12, VINE, 0.35, 6))):
        for k in range(count):
            a = r.uniform(0, 2*math.pi)
            span = r.uniform(1.4, 2.6)
            pts = (tor(a, r.uniform(0.75, 1.0)), tor(a + span/3, depth + r.uniform(-0.1, 0.1)),
                   tor(a + 2*span/3, depth + r.uniform(-0.1, 0.1)), tor(a + span, r.uniform(0.75, 1.0)))
            pts = [(x, y + wave(0.1*k, 1)) for x, y in pts]
            vine(c, pts, wdt + r.random()*2, wdt*0.6, skin, thorns=0.7, seed=500 + layer*50 + k)
    for k in range(7):                                    # a mane of curling ends along the back
        a = math.pi*1.15 + k*0.16
        base = tor(a, 0.9)
        tip = tor(a + 0.05, 1.3 + (k % 3)*0.1)
        vine(c, (base, lerp(base, tip, 0.4), (tip[0] - 6, tip[1] + wave(0.15*k, 2)), (tip[0] - 10, tip[1] + 4)),
             4.5, 1.5, VINE if k % 2 else VINED, thorns=0.8, seed=560 + k, curl=-260)

    # the near leg
    hipN = (hip[0] + 8, hip[1] + 6)
    kneeN, ftN = ik(hipN, p["tN"], 40, 40, -1)
    bundle(c, (hipN, kneeN, ftN), (23, 17, 11), VINE, 5, seed=6)
    foot(c, ftN, VINE, seed=7, planted=p.get("tN_up", 0) < 0.3)

    # the shoulders: great knots of vine, the near one the biggest thing on it
    for sp, rr, skin, sd in ((sF, 20, VINED, 8), (sN, 26, VINE, 9)):
        c.oval(sp[0], sp[1], rr, rr*0.85, VINED, lit=2, dark=4)
        rs = random.Random(sd)
        for k in range(6):
            a = rs.uniform(0, 2*math.pi)
            pts = [(sp[0] + math.cos(a + i*0.7)*rr*(0.95 if i in (0, 3) else 0.75),
                    sp[1] + math.sin(a + i*0.7)*rr*0.85*(0.95 if i in (0, 3) else 0.75)) for i in range(4)]
            vine(c, pts, 5.5, 4, skin, thorns=0.7, seed=sd*20 + k)

    # the near arm: long, thick, nearly straight, walking on its knuckles
    elbN, wrN = ik(sN, p["fN"], 70, 66, -1 if raised or pose == "lunge" else 1)
    bundle(c, (sN, elbN, wrN), (27, 21, 16), VINE, 6, seed=10)
    for k in range(3):                                    # long hanging curls off the forearm, like an ape's hair
        q = lerp(elbN, wrN, 0.25 + k*0.25)
        vine(c, (q, (q[0] - 6, q[1] + 4), (q[0] - 10 + wave(0.2*k, 2), q[1] + 10), (q[0] - 12, q[1] + 16)),
             3.5, 1.2, VINE, thorns=0.6, seed=600 + k, curl=200)
    fist(c, wrN, 16, VINE, seed=11, lifted=p.get("fN_up", 0))

    # the head is the eye: set low and forward between the shoulders, under a brow of vines
    ex, ey = hd
    c.oval(ex - 4, ey + 4, 30, 28, VINED, lit=2, dark=4)  # the neck and socket
    for k in range(4):                                    # thick vines from the chest up into the head
        x0 = ex - 26 + k*6
        vine(c, ((x0 - 14, ey + 30), (x0 - 4, ey + 22), (x0 + 4, ey + 16), (x0 + 10, ey + 10)), 6, 4, VINE if k % 2 else VINED,
             thorns=0.4, seed=700 + k)
    eye(c, ex, ey, 21, 0.0 if asleep else (1.0 if pose == "pound" else 0.85), p["eye"],
        0.6 if pose in ("pound", "rear") else 0.15 + 0.1*wave(0, 1))
    wr = random.Random(12)
    for k in range(10):                                   # vines wound round the housing
        a = k*2*math.pi/10 + wr.uniform(-0.2, 0.2)
        span = wr.uniform(0.9, 1.4)
        r0, r1, mid = wr.uniform(26, 30), wr.uniform(26, 30), 31 + wr.uniform(0, 6)
        pts = [(ex + math.cos(a + span*f)*rr, ey + math.sin(a + span*f)*rr) for f, rr in ((0, r0), (0.33, mid), (0.66, mid), (1, r1))]
        vine(c, pts, 5, 3.5, VINE, thorns=0.6, seed=720 + k)
    brow = -6 if pose in ("pound", "rear", "lunge") else 0  # the brow drops when it means it
    for k in range(3):                                    # the brow ridge: heavy vines arched over the eye
        y0 = ey - 22 - k*3 + brow*0.4
        vine(c, ((ex - 32, y0 + 8 - k*2), (ex - 14, y0 - 6), (ex + 10, y0 - 6 + brow*0.4), (ex + 28, y0 + 6 + k*3)),
             8 - k*1.5, 3.5, VINE if k != 1 else VINED, thorns=0.9, seed=740 + k)
    if asleep:                                            # grown over while it sleeps
        vine(c, ((ex - 28, ey - 6), (ex - 8, ey + 4), (ex + 10, ey - 2), (ex + 28, ey + 8)), 5, 3.5, VINE, thorns=0.6, seed=760)
    cable(c, ((ex - 18, ey + 14), (ex - 36, ey + 30), (sN[0] - 4, sN[1] + 20), (sN[0] - 20, sN[1] + 30)), live=not asleep)

    # leaves and red sensor buds grown through it
    gl = random.Random(13)
    for k in range(8):
        x, y = tor(gl.uniform(math.pi, 2*math.pi), gl.uniform(0.5, 0.95))
        if not asleep or k % 2: leaf(c, x, y + wave(0.2*k, 1), gl.uniform(180, 340) + wave(0.13*k, 8))
    if not asleep:
        for k in range(6):
            x, y = tor(gl.uniform(0, 2*math.pi), gl.uniform(0.4, 0.85))
            bud(c, x, y, 0.6 + 0.4*(0.5 + 0.5*wave(0.37*k, 1)))
        bud(c, sN[0] + 6, sN[1] - 8, 1.0)
        bud(c, elbN[0], elbN[1] + 6, 0.8)

    if pose == "pound":                                   # the earth split, roots bursting up round the fists
        d = ImageDraw.Draw(c.im)
        for fx, fy in (wrN, wrF):
            for k in range(6):
                a = math.pi*(0.05 + k*0.18)
                d.line([(fx, GROUND), (fx + math.cos(a)*30, GROUND + 4 - math.sin(a)*4)], fill=EARTH[0], width=2)
        for k, dx in enumerate((-56, -36, 40, 54, 66)):
            x = wrN[0] + dx
            vine(c, ((x, GROUND + 2), (x + 2, GROUND - 10), (x - 3, GROUND - 22), (x + 4, GROUND - 30 - k*3)),
                 6, 1.5, BARK if k % 2 else VINE, thorns=1.0, seed=800 + k)
    if pose == "lunge":                                   # the swing's arc
        trail = Image.new("RGBA", c.im.size)
        dd = ImageDraw.Draw(trail)
        pts = [wv.bez((80, 150), (70, 40), (130, 10), wrN, i/24) for i in range(25)]
        for i in range(1, 25):
            f = i/24
            dd.line([pts[i-1], pts[i]], fill=LEAF[4][:3] + (int(220*f),), width=max(1, int(7*f)))
        c.im.alpha_composite(trail)
    return c.im

# ------------------------------------------------------------------ sheet and loop

def on_floor(art, k=1):
    im = Image.new("RGBA", (art.width + 16, art.height + 8), BACK)
    d = ImageDraw.Draw(im)
    d.ellipse((art.width*0.18 + 8, GROUND - 6, art.width*0.86 + 8, GROUND + 12), fill=SHADOW)
    im.alpha_composite(art, (8, 0))
    return im.resize((im.width*k, im.height*k), Image.NEAREST)

def sheet():
    poses = (("asleep", 0, "Asleep", "hunched over, grown over"), ("idle", 0, "Awake", "knuckles down, the eye on you"),
             ("walk", 0.12, "Walk", "near fist forward"), ("walk", 0.62, "Walk", "far fist forward"),
             ("rear", 0, "Rear Up", "both fists raised"), ("pound", 0, "Root Eruption", "fists driven into the earth"),
             ("lunge", 0, "Vine Lash", "one great overhand swing"))
    k, cw = 2, (W + 16)*2 + 20
    rows = (len(poses) + 3)//4
    im = Image.new("RGBA", (cw*4, ((H + 8)*k + 110)*rows), C("6f8a5a"))
    d = ImageDraw.Draw(im)
    for i, (pose, t, label, note) in enumerate(poses):
        x, y = (i % 4)*cw + 10, (i // 4)*((H + 8)*k + 110)
        im.alpha_composite(on_floor(warden(pose, t), k), (x, y + 10))
        d.text((x + cw//2 - 10, y + (H + 8)*k + 40), label, font=font(30), fill="white", anchor="mm",
               stroke_width=2, stroke_fill=C("14101a"))
        d.text((x + cw//2 - 10, y + (H + 8)*k + 76), note, font=font(20), fill="white", anchor="mm",
               stroke_width=2, stroke_fill=C("14101a"))
    im.save(os.path.join(OUT, "warden_gorilla.png"))
    print("warden_gorilla.png")

def walk_loop():
    frames = []
    for i in range(FRAMES):
        wv.PHASE = i/FRAMES
        frames.append(on_floor(warden("walk", i/FRAMES), 2).convert("RGB"))
    wv.PHASE = None
    strip = Image.new("RGB", (frames[0].width, frames[0].height*len(frames)))
    for i, f in enumerate(frames): strip.paste(f, (0, i*f.height))
    palette = strip.quantize(255, dither=Image.Dither.NONE)
    out = [f.quantize(palette=palette, dither=Image.Dither.NONE) for f in frames]
    out[0].save(os.path.join(OUT, "anim_warden_gorilla_walk.gif"), save_all=True, append_images=out[1:],
                duration=100, loop=0, disposal=1)
    print("anim_warden_gorilla_walk.gif")

if __name__ == "__main__":
    sheet()
    walk_loop()
