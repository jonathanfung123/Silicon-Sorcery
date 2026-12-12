"""The twins' magic in the same chunky pixel art, shown at 2x: the lightning ball, the bolt
that falls from the sky, and the tornado."""
import math
import random
from PIL import Image, ImageDraw
import twins_chunky as T

DEEP, MID_BLUE, CYAN, PALE, WHITE = (T.C(h) for h in ("14305c", "2b7fc0", "4fd4f4", "b8f4ff", "ffffff"))
DUST = T.ramp("d8bc8a", "b99a68", "96784c", "735a3a")
GREY = T.ramp("c4c6d8", "a2a5bc", "80829e", "616380")

def ball_frames():
    """Lightning knotted up: no two frames the same shape."""
    frames = {}
    for i in range(6):
        rng = random.Random(100 + i)
        im = Image.new("RGBA", (28, 28))
        d = ImageDraw.Draw(im)
        def star(points, near, far):
            out = []
            for k in range(points):
                a = 2 * math.pi * (k + rng.uniform(-.3, .3)) / points
                r = rng.uniform(*(far if k % 2 else near))
                out.append((14 + r * math.cos(a), 14 + r * math.sin(a)))
            return out
        for _ in range(3):                                  # arcs spitting off it
            a = rng.uniform(0, 2 * math.pi)
            arm, r = [], 4
            for _ in range(3):
                a += rng.uniform(-.8, .8)
                r += rng.uniform(2, 4)
                arm.append((14 + r * math.cos(a), 14 + r * math.sin(a)))
            d.line(arm, fill=DEEP, width=3)
            d.line(arm, fill=CYAN, width=1)
        d.polygon(star(14, (3.5, 6), (7, 11)), fill=CYAN, outline=DEEP)
        d.polygon(star(10, (2, 3.5), (4.5, 7)), fill=PALE)
        d.polygon(star(8, (1, 2), (2.5, 4.5)), fill=WHITE)
        frames[f"ball{i}"] = im
    return frames, (14, 14)

def strike_frames():
    """A forked bolt from above, ending in a splash on the ground."""
    frames = {}
    for i in range(4):
        rng = random.Random(40 + i)
        im = Image.new("RGBA", (64, 168))
        d = ImageDraw.Draw(im)
        trunk, y, way = [(32 + rng.randint(-8, 8), 0)], 0, rng.choice((-1, 1))
        while y < 140:
            y += rng.randint(9, 20)
            way = -way
            trunk.append((32 + way * rng.randint(2, 11), min(y, 144)))
        trunk.append((32, 156))
        forks = []
        for at in rng.sample(range(1, len(trunk) - 2), 3):
            x, y = trunk[at]
            out = -1 if x < 32 else 1
            branch = [(x, y)]
            for _ in range(3):
                x += out * rng.randint(3, 9)
                y += rng.randint(2, 11)
                branch.append((x, y))
                out = out if rng.random() < .7 else -out
            forks.append(branch)
        splash = [[(32, 156), (32 - 9, 153), (32 - 14, 158), (32 - 22, 155)],
                  [(32, 156), (32 + 8, 159), (32 + 15, 154), (32 + 23, 157)],
                  [(32, 156), (32 - 6, 163), (32 - 12, 161)], [(32, 156), (32 + 7, 150), (32 + 12, 144)]]
        thin = forks + splash
        for line in thin: d.line(line, fill=DEEP, width=3)
        d.line(trunk, fill=DEEP, width=7)
        for line in thin: d.line(line, fill=CYAN, width=1)
        d.line(trunk, fill=CYAN, width=5)
        d.line(trunk, fill=PALE, width=3)
        d.line(trunk, fill=WHITE, width=1)
        d.ellipse((26, 152, 38, 160), fill=PALE)
        d.ellipse((29, 154, 35, 158), fill=WHITE)
        frames[f"strike{i}"] = im
    return frames, (32, 156)

def tornado_frames():
    """Rings of cloud and sand stacked on a narrow foot, each swaying and turning."""
    frames = {}
    for i in range(8):
        turn = i / 8
        im = Image.new("RGBA", (64, 70))
        d = ImageDraw.Draw(im)
        cx, foot = 32, 62
        T.balls(im, [(cx - 11, foot, 3), (cx - 4, foot + 1, 4), (cx + 4, foot, 3), (cx + 11, foot + 1, 3)],
                DUST, shade=2)
        for k in range(8):
            y = foot - 4 - k * 6
            half = 4 + k * 2.6
            sway = round(math.sin(2 * math.pi * turn + k * 0.8) * (3.2 - k * 0.25))
            r = DUST if k < 4 else GREY
            box = (cx + sway - half, y - 4, cx + sway + half, y + 4)
            m = T.mask(im.size, lambda md: md.ellipse(box, fill=255))
            T.outline(im, m)
            T.paint(im, m, r, 2)
            for n, (col, long) in enumerate(((r[0], 70), (r[3], 45))):       # the turning
                a = (turn * 360 + k * 47 + n * 95) % 180
                d.arc((box[0] + 2, box[1] + 1, box[2] - 2, box[3] - 1), a, min(180, a + long), fill=col, width=1)
        for n in range(6):                                                   # grit caught up in it
            a = 2 * math.pi * (turn + n / 6)
            k = (n * 3) % 8
            r = min(27, 7 + k * 2.8)
            x, y = round(cx + r * math.cos(a)), round(foot - 5 - k * 6 + 3 * math.sin(a))
            if math.sin(a) > -0.3:
                T.poly(im, [(x, y), (x + 1, y), (x + 1, y + 1), (x, y + 1)], DUST if k < 4 else GREY, shade=0)
        frames[f"spin{i}"] = im
    return frames, (32, 63)
