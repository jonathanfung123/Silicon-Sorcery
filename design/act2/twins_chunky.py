"""The Storm Twins in chunky pixel art: a dark outline round the silhouette only, four
tones to a colour, muted colours, no glows. Drawn to be shown at 2x: Sirocco and Simoom
about 56 pixels, the Haboob about 80. Faces are placed pixel by pixel. Needs Pillow.
`python3 twins_chunky.py` writes draft64/chunky_*.png."""
import math
import os
from PIL import Image, ImageChops, ImageDraw
from draw import C, font, INK, OUT

DIR = os.path.join(OUT, "draft64")
SPRITES = os.path.join(OUT, "..", "..", "sprites")

LINE = C("241a2c")
def ramp(*tones):
    """light, base, shadow, deep"""
    return tuple(C(t) for t in tones)

SLATE = ramp("7f99c0", "5b7197", "47598a", "354067")
SKIN  = ramp("abc5e0", "8aa6c8", "6a84ac", "4d628a")
RUST  = ramp("c4724e", "a4563c", "843f34", "602d2e")
TAN   = ramp("e6b878", "cf9a58", "a87642", "805430")
WHITE = ramp("ffffff", "e6e4e8", "c0c0d2", "9897b0")
STORM = ramp("a9acc4", "8d90a8", "71738f", "565770")
GOLD  = ramp("f6d880", "dcb458", "ab8038", "7d5a2a")
RED   = ramp("d4575a", "b23a40", "8c2c3a", "682034")
DUNE  = ramp("caa36c", "b08a54", "906d42", "6f5234")
GLOW  = ramp("ffffff", "d6fbff", "8fdcec", "5cc8e0")

def mask(size, fn):
    m = Image.new("L", size)
    fn(ImageDraw.Draw(m))
    return m

def outline(im, m):
    grown = m
    for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
        grown = ImageChops.lighter(grown, ImageChops.offset(m, dx, dy))
    im.paste(LINE, (0, 0), grown)

def rim(m, dx, dy):
    """The part of m along the side facing (dx, dy)."""
    return ImageChops.subtract(m, ImageChops.offset(m, -dx, -dy))

def paint(im, m, r, shade=2):
    """Flat base, lit along the upper left, shaded in two steps to the lower right."""
    im.paste(r[1], (0, 0), m)
    if shade:
        im.paste(r[0], (0, 0), rim(m, -1, -2))
        im.paste(r[2], (0, 0), rim(m, shade, shade + 1))
        if shade > 1:
            im.paste(r[3], (0, 0), rim(m, 1, 1))

def part(im, fn, r, shade=2, line=True):
    m = mask(im.size, fn)
    if line: outline(im, m)
    paint(im, m, r, shade)

def poly(im, pts, r, **kw):
    part(im, lambda d: d.polygon(pts, fill=255), r, **kw)

def balls(im, circles, r, **kw):
    part(im, lambda d: [d.ellipse((x - n, y - n, x + n, y + n), fill=255) for x, y, n in circles], r, **kw)

def garment(im, body, sleeves):
    """Body and sleeves as one cloth: (points, ramp) pairs sharing one outline, the sleeves
    told apart from the body only by their light and shade."""
    pieces = [(mask(im.size, lambda d, p=pts: d.polygon(p, fill=255)), r) for pts, r in body + sleeves]
    whole = pieces[0][0]
    for m, _ in pieces[1:]:
        whole = ImageChops.lighter(whole, m)
    outline(im, whole)
    for m, r in pieces:
        paint(im, m, r, 3)

def stroke(im, pts, col):
    ImageDraw.Draw(im).line(pts, fill=col)

def cloud(im, lobes, r):
    """A ring of lobes about a filled middle, with a dark curl running in from each notch."""
    mx = sum(x for x, _, _ in lobes) / len(lobes)
    my = sum(y for _, y, _ in lobes) / len(lobes)
    def fill(d):
        for x, y, n in lobes:
            d.ellipse((x - n, y - n, x + n, y + n), fill=255)
        d.polygon([(x, y) for x, y, _ in lobes], fill=255)
    m = mask(im.size, fill)
    outline(im, m)
    im.paste(r[1], (0, 0), m)
    im.paste(r[0], (0, 0), rim(m, -1, -3))
    im.paste(r[2], (0, 0), rim(m, 1, 5))
    im.paste(r[3], (0, 0), rim(m, 1, 2))
    for x, y, n in lobes:                       # a soft hollow under each upper billow
        if y < my:
            ImageDraw.Draw(im).arc((x - n + 2, y - n + 2, x + n - 2, y + n - 2), 40, 130, fill=r[2])
    for i, a in enumerate(lobes):
        b = lobes[(i + 1) % len(lobes)]
        dx, dy = b[0] - a[0], b[1] - a[1]
        dist = math.hypot(dx, dy)
        along = (a[2] ** 2 - b[2] ** 2 + dist ** 2) / (2 * dist)
        if along >= a[2]: continue
        off = math.sqrt(a[2] ** 2 - along ** 2)
        px, py = a[0] + dx * along / dist, a[1] + dy * along / dist
        # the outer of the two crossings, then on round lobe a, into the cloud
        notch = max(((px - dy * off / dist * s, py + dx * off / dist * s) for s in (1, -1)),
                    key=lambda q: (q[0] - mx) ** 2 + (q[1] - my) ** 2)
        at = math.atan2(notch[1] - a[1], notch[0] - a[0])
        toward = math.atan2(b[1] - a[1], b[0] - a[0])
        turn = 1 if math.sin(toward - at) > 0 else -1
        for k in range(2):
            ang = at + turn * k * 1.15 / a[2]
            qx, qy = round(a[0] + a[2] * math.cos(ang)), round(a[1] + a[2] * math.sin(ang))
            if m.getpixel((qx, qy)): im.putpixel((qx, qy), (LINE, r[3])[k])

def mirrored(cx, pts):
    """The right-hand points, given as offsets from cx, joined to their reflection."""
    return [(cx - x - 1, y) for x, y in pts] + [(cx + x, y) for x, y in reversed(pts)]

def side(cx, s, pts):
    return [(cx + x if s > 0 else cx - x - 1, y) for x, y in pts]

# ------------------------------------------------------------------ heads

# both look forward and to their left of the screen, so the rows are the whole width
FALCON = [
    "..........ooo...........",
    "....oo..oowwwo..ooo.....",
    "....owoowwwwwwoowwwo....",
    "....owwwwwwwwwwwwggo....",
    ".....owwwwwwwwwwggoooo..",
    ".....oyyyyyyyyyyyyowwwo.",
    ".....oaaaraaaaaaaaoggo..",
    ".....oqqqqqqqqqqqqqooo..",
    ".....obbbbhhbbbbbbqo....",
    ".....obbbbhhbbbbbbbqo...",
    ".....obbbhyyhbbbbbbqo...",
    ".....obboyyyyobbbbbqo...",
    ".....obooyyyyyobbbbqo...",
    "......oyyyyyyaaobbwqo...",
    "......oyyyaaaaaowwwo....",
    "......oyaaoooooowwgo....",
    ".......oao.owwwwggo.....",
    "........o...oooooo......",
]

JACKAL = [
    "....oo..................",
    "....oso..........oo.....",
    "....omso........osso....",
    "....omso.......osmso....",
    "....ommso.....osmmso....",
    ".....omsooooooosmmso....",
    ".....osyyyyyyyyymsso....",
    ".....oaaaraaaaaaaaso....",
    ".....ossssssssssssdo....",
    ".....okkssssskkkssddo...",
    ".....oeesllssseekssdo...",
    ".....osslllsdssksssdo...",
    "....oosllllsdssssddo....",
    "..oollllllsdsssdddo.....",
    ".okkllllssdsssddo.......",
    ".okksssssdddddoo........",
    "..ooddddddooooo.........",
    "....oooooo..............",
]

INKS = {"A": C("f0a830"), "o": LINE, "k": LINE, "w": WHITE[0], "g": WHITE[2], "y": GOLD[0], "a": GOLD[2], "r": RED[1],
        "h": SKIN[0], "b": SKIN[1], "q": SKIN[2], "e": GLOW[1], "l": TAN[0], "s": TAN[1], "d": TAN[2], "m": RUST[2]}

# far eye (3 wide) and near eye (5 wide)
EYES = {
    "A": ([".k.", "kwk", "kkk", ".k."], [".kkk.", "kwkkk", "kkkkk", ".kkk."]),   # dark, with a glint
    "B": ([".k.", "kAk", "kkk", "..."], [".kkk.", "kAAAk", "kAkAk", "kAAAk", ".kkk."]),   # amber, as a raptor's
    "C": (["k..", "kkk", "kAk", ".k."], ["...kk", ".kkkk", "kkAAk", ".kkk."]),   # a lowered brow
}
eyes = "C"

def head(im, rows, cx, top):
    """(cx, top): the middle of the head's top edge."""
    for y, row in enumerate(rows):
        assert len(row) == 24, (len(row), row)
        for x, ch in enumerate(row):
            if ch != ".":
                im.putpixel((cx - 12 + x, top + y), INKS[ch])
    if rows is FALCON:
        far, near = EYES[eyes]
        stamp(im, far, cx - 6, top + 8)
        stamp(im, near, cx + 1, top + 8)

# ------------------------------------------------------------------ pieces

def robe_points(cx, y, half=11, foot=17, h=22):
    return mirrored(cx, [(half - 3, y), (half, y + 3), (foot, y + h - 4), (foot - 3, y + h)])

def lapels(im, cx, y, trim, half=11):
    for s in (-1, 1):                                   # the crossed collar, no hard edge
        poly(im, side(cx, s, [(half - 5, y + 1), (half - 2, y + 1), (-1, y + 13), (-1, y + 9)]), trim,
             line=False, shade=1)

def belt(im, cx, y, half):
    poly(im, mirrored(cx, [(half, y), (half, y + 2)]), GOLD, shade=1, line=False)
    poly(im, mirrored(cx, [(2, y), (2, y + 2)]), RED, shade=1, line=False)

GRIP = [                # a fist round an upright shaft: knuckles to the left, thumb across
    "..oooooo..",
    ".ohhhhbbo.",
    "ohhbbbbbqo",
    "oqqqqobbqo",
    ".ohhbbobqo",
    "ohbbbbobqo",
    "oqqqqobbqo",
    ".ohbbbbqqo",
    "ohbbbbqqo.",
    "oqqqqqqo..",
    ".oooooo...",
]
PALM = [                # the falcon's other hand, palm up: fingers curled, gold talons
    ".o.o.......",
    "oyoyo...o..",
    "obobo..oyo.",
    "obqbqo.obo.",
    ".obbbqoobqo",
    ".ohhhhhhbqo",
    "..obbbbbqqo",
    "...oqqqqqo.",
    "....ooooo..",
]
PAW = [                 # the jackal's: heavy, with long claws
    "...oooooooo..",
    "..ollllsssdo.",
    ".ollsssssssdo",
    "ollssssssssdo",
    "ollsdlssdlsdo",
    "olsdolsdolsdo",
    "olsdolsdolsdo",
    "owwoowwoowwoo",
    "owgoowgoowgo.",
    ".owo.owo.owo.",
    "..o...o...o..",
]

def stamp(im, rows, x, y, flip=False):
    """Rows of ink letters with their top left corner at (x, y)."""
    for j, row in enumerate(rows):
        assert len(row) == len(rows[0]), row
        for i, ch in enumerate(row[::-1] if flip else row):
            if ch != ".":
                im.putpixel((x + i, y + j), INKS[ch])

def paws(im, cx, s, x, y):
    """x out from the middle, on side s, to the paw's inner edge."""
    stamp(im, PAW, cx + x if s > 0 else cx - x - len(PAW[0]), y, s < 0)

def shaft(im, x, top, bottom, r=GOLD):
    poly(im, [(x - 1, top), (x, top), (x, bottom), (x - 1, bottom)], r, shade=0)
    poly(im, [(x - 2, bottom), (x + 1, bottom), (x, bottom + 3), (x - 1, bottom + 3)], GOLD, shade=0)

def spear(im, x, y):
    """A bolt of lightning set on a dark shaft like a spearhead: (x, y) the hand."""
    shaft(im, x, y - 11, y + 12, SLATE)
    poly(im, [(x + 1, y - 28), (x - 5, y - 19), (x - 1, y - 19), (x - 5, y - 11), (x + 5, y - 21),
              (x + 1, y - 21), (x + 5, y - 28)], GLOW, shade=2)
    poly(im, [(x - 4, y - 12), (x + 3, y - 12), (x + 2, y - 9), (x - 3, y - 9)], GOLD, shade=1)

# ------------------------------------------------------------------ the three

def spark(im, x, y):
    """A knot of lightning held over a palm."""
    balls(im, [(x, y, 4)], GLOW, shade=2)
    for pts in ([(x - 5, y - 2), (x - 7, y - 4), (x - 6, y - 6)], [(x + 4, y - 4), (x + 5, y - 6), (x + 7, y - 6)],
                [(x + 5, y + 2), (x + 7, y + 3)]):
        stroke(im, pts, GLOW[2])

def sirocco(staff=spear):
    im, cx = Image.new("RGBA", (68, 72)), 30
    right = [(8, 31), (13, 33), (22, 37), (23, 43), (15, 47), (9, 41)]
    garment(im, [(robe_points(cx, 29, h=24), SLATE)], [(side(cx, -1, right), SLATE), (side(cx, 1, right), SLATE)])
    lapels(im, cx, 29, GOLD)
    belt(im, cx, 44, 9)
    for s in (-1, 1):                                   # folds in the cloth
        stroke(im, side(cx, s, [(4, 47), (6, 51)]), SLATE[3])
        stroke(im, side(cx, s, [(12, 37), (15, 42)]), SLATE[0])
    head(im, FALCON, cx, 14)
    cloud(im, [(cx - 16, 58, 7), (cx - 9, 55, 8), (cx + 1, 56, 8), (cx + 11, 54, 8), (cx + 17, 58, 7),
               (cx + 12, 61, 8), (cx + 2, 62, 8), (cx - 8, 61, 8)], WHITE)
    staff(im, cx + 24, 40)
    stamp(im, GRIP, cx + 19, 34)
    stamp(im, PALM, cx - 27, 34)
    spark(im, cx - 22, 27)
    return im

def simoom():
    im, cx = Image.new("RGBA", (64, 72)), 32
    arm = [(8, 31), (14, 32), (22, 41), (20, 47), (15, 46), (14, 41), (8, 39)]
    garment(im, [(robe_points(cx, 29, half=12, foot=14, h=24), RUST)],
            [(side(cx, s, arm), RUST) for s in (-1, 1)])
    lapels(im, cx, 29, WHITE, half=12)
    belt(im, cx, 45, 10)
    for s in (-1, 1):
        stroke(im, side(cx, s, [(5, 48), (7, 53)]), RUST[3])
    head(im, JACKAL, cx, 14)
    balls(im, [(cx - 15, 58, 5), (cx - 7, 55, 7), (cx + 4, 56, 7), (cx + 13, 57, 5), (cx + 19, 60, 3),
               (cx - 21, 60, 3)], DUNE, shade=3)
    for s in (-1, 1): paws(im, cx, s, 12, 45)
    return im

def haboob():
    im, cx = Image.new("RGBA", (88, 88)), 44
    cloud(im, [(cx - 26, 42, 9), (cx - 17, 32, 9), (cx - 4, 29, 9), (cx + 9, 30, 9), (cx + 21, 34, 9),
               (cx + 26, 44, 9), (cx + 12, 49, 9), (cx - 13, 49, 9)], STORM)
    poly(im, mirrored(cx, [(17, 55), (14, 63), (9, 68), (10, 70), (4, 76), (5, 78), (1, 82)]), DUNE, shade=4)
    for y, w in ((64, 12), (72, 6)):                    # the whirl's turns
        stroke(im, [(cx - w, y - 2), (cx, y + 1), (cx + w, y - 2)], DUNE[3])
    for s in (-1, 1):                                   # the upper pair hold the lightning
        spear(im, cx + 34 if s > 0 else cx - 34, 29)
    upper = [(10, 34), (20, 33), (32, 28), (33, 34), (22, 43), (12, 45)]
    lower = [(11, 43), (21, 44), (29, 55), (27, 61), (22, 60), (21, 54), (12, 52)]
    garment(im, [([(cx - 13, 32), (cx, 32), (cx, 58), (cx - 16, 58), (cx - 19, 51)], SLATE),
                 ([(cx - 1, 32), (cx + 12, 32), (cx + 18, 51), (cx + 15, 58), (cx - 1, 58)], RUST)],
            [(side(cx, s, upper), SLATE) for s in (-1, 1)] + [(side(cx, s, lower), RUST) for s in (-1, 1)])
    poly(im, [(cx - 14, 35), (cx - 10, 35), (cx + 1, 49), (cx - 2, 51)], GOLD, shade=1, line=False)
    poly(im, [(cx + 13, 35), (cx + 9, 35), (cx - 2, 49), (cx + 1, 51)], WHITE, shade=1, line=False)
    belt(im, cx, 55, 15)
    for s in (-1, 1):
        stamp(im, GRIP, cx + 29 if s > 0 else cx - 39, 24, s < 0)
        paws(im, cx, s, 19, 59)                         # the lower pair are the claws
    head(im, FALCON, cx - 12, 14)
    head(im, JACKAL, cx + 12, 15)
    return im

# ------------------------------------------------------------------ to look at

def big(im, k): return im.resize((int(im.width * k), int(im.height * k)), Image.NEAREST)

def sand(w, h):
    out = Image.new("RGBA", (w, h), C("c2a26b"))
    d = ImageDraw.Draw(out)
    for x in range(0, w, 40):
        for y in range(0, h, 36):
            px, py = x + (y * 7) % 32, y + (x * 5) % 24
            d.rectangle((px, py, px + 7, py + 3), fill=C("ad8d59"))
    return out

def beside_warden(frames):
    def load(path, box):
        return Image.open(os.path.join(SPRITES, path)).convert("RGBA").crop(box)
    out = sand(800, 340)
    d = ImageDraw.Draw(out)
    def stand(im, cx, feet, k, name):
        p = big(im.crop(im.getbbox()), k)
        d.ellipse((cx - p.width * .36, feet - 9, cx + p.width * .36, feet + 9), fill=C("97794d"))
        out.alpha_composite(p, (int(cx - p.width / 2), int(feet - p.height + 2)))
        d.text((cx, 320), name, font=font(15), fill="white", anchor="mm", stroke_width=2, stroke_fill=INK)
    stand(load("monsters/hollow_warden.png", (320, 0, 480, 140)), 112, 290, 2, "Hollow Warden")
    stand(load("starter_wizard.png", (0, 0, 32, 32)), 245, 290, 1.5, "your hero")
    stand(frames["sirocco"], 355, 290, 2, "Sirocco")
    stand(frames["simoom"], 495, 290, 2, "Simoom")
    stand(frames["haboob"], 680, 290, 2, "The Haboob")
    out.save(os.path.join(DIR, "chunky_beside_warden.png"))

def close_up(frames):
    k = 6
    out = sand((68 + 64 + 88) * k, 88 * k + 20)
    x = 0
    for name in ("sirocco", "simoom", "haboob"):
        im = big(frames[name], k)
        out.alpha_composite(im, (x, out.height - 10 - im.height))
        x += im.width
    out.save(os.path.join(DIR, "chunky_close.png"))

if __name__ == "__main__":
    os.makedirs(DIR, exist_ok=True)
    frames = {"sirocco": sirocco(), "simoom": simoom(), "haboob": haboob()}
    for name, im in frames.items():
        im.save(os.path.join(DIR, f"chunky_{name}.png"))
        print(name, im.getbbox())
    beside_warden(frames)
    close_up(frames)
