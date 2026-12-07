"""Act 2 (the Sunken Sands) concepts: the Storm Twins, the Storm Sphinx, their arenas and
sample generated areas. Needs Pillow. `python3 act2_concepts.py` writes the PNGs and
prints the arena layouts."""
import math, os, random
from PIL import Image, ImageDraw
from draw import S, C, poly, box, ball, lines, glow, font, INK, OUT
from twins_refined import sirocco, simoom, sheets as twin_sheets

GAME = os.path.join(OUT, "..", "..", "sprites", "")
T = 32

STONE, STONE_L, STONE_D = C("c9a468"), C("e8cc94"), C("9a7646")
GOLD, GOLD_L, LAPIS, LAPIS_L = C("d9a62e"), C("f6d878"), C("2c4a8c"), C("4a72c0")
BRONZE, BRONZE_L, BRONZE_D = C("9c6430"), C("cc9450"), C("653c1c")
CYAN, CYAN_L, CYAN_D = C("35d6ff"), C("d8fbff"), C("1a7a9c")
PURP, PURP_L, PURP_D = C("4a2f6b"), C("6b4a94"), C("2e1c46")
IRON, IRON_L, IRON_D = C("5d6272"), C("8c92a6"), C("353949")

def big(im, k): return im.resize((im.width*k, im.height*k), Image.NEAREST)

# ------------------------------------------------------------------ the bosses

def arc(s, a, b, rng, col=CYAN_L):
    pts = [a]
    for i in range(1, 4):
        f = i/4
        pts.append((a[0]+(b[0]-a[0])*f + rng.randint(-2, 2), a[1]+(b[1]-a[1])*f + rng.randint(-3, 3)))
    lines(s, pts + [b], col, 1, False)

def sphinx(glass=False, live=True):
    s, rng = S(128), random.Random(3)
    def flip(p): return [(128-x, y) for x, y in p]
    def two(p, col, light=None): poly(s, p, col, light); poly(s, flip(p), col, light)
    # haunches and tail
    two([(8,78),(22,62),(40,66),(42,104),(12,108),(4,96)], STONE_D, STONE)
    lines(s, [(116,100),(124,88),(122,72),(112,68)], STONE_D, 5)
    box(s, (106,63,115,72), BRONZE, BRONZE_L, 3)
    # chest
    poly(s, [(36,58),(92,58),(98,100),(30,100)], STONE, STONE_L)
    # headdress: striped hood
    hood = [(46,16),(82,16),(94,30),(100,68),(86,72),(80,50),(48,50),(42,72),(28,68),(34,30)]
    poly(s, hood, GOLD, GOLD_L)
    for y in (27, 36, 45):
        two([(36-(y-27)//4,y),(48,y),(48,y+4),(35-(y-27)//4,y+4)], LAPIS, LAPIS_L)
    for y in (54, 62):
        two([(32,y),(44,y),(44,y+3),(31,y+3)], LAPIS, LAPIS_L)
    box(s, (46,15,82,24), GOLD, GOLD_L, 2)
    # coils standing from the top
    for x, tall in ((50,10),(64,14),(78,10)):
        box(s, (x-2,16-tall,x+2,16), BRONZE, None, 1)
        for y in range(16-tall+2, 15, 3): lines(s, [(x-4,y),(x+4,y)], BRONZE_L, 1)
        ball(s, (x-3,16-tall-4,x+3,16-tall+2), CYAN, CYAN_L)
    if live: arc(s, (50,4), (64,1), rng); arc(s, (64,1), (78,4), rng)
    # face: stone, one side broken to steel
    poly(s, [(50,25),(78,25),(79,48),(72,58),(56,58),(49,48)], STONE, STONE_L)
    poly(s, [(66,26),(77,26),(78,47),(71,57),(66,55),(69,46),(63,40),(68,34)], IRON, IRON_L)
    glow(s, (53,36,60,38), INK); glow(s, (55,36,57,37), STONE_D)       # her stone eye, closed and calm
    ball(s, (68,32,76,40), CYAN, CYAN_L)
    lines(s, [(63,42),(62,48)], STONE_D, 1, False)
    glow(s, (57,51,67,52), STONE_D)
    for x in (68, 71, 74): glow(s, (x,48,x+1,53), IRON_D)
    poly(s, [(58,58),(70,58),(68,70),(60,70)], GOLD, GOLD_L)            # beard plate
    # reactor in a cracked breastplate
    poly(s, [(52,70),(76,70),(82,82),(74,96),(54,96),(46,82)], CYAN_D)
    ball(s, (55,73,73,91), CYAN); ball(s, (60,78,68,86), CYAN_L)
    for p in ([(46,82),(55,80),(52,86)], [(82,82),(72,78),(75,88)], [(60,96),(63,88),(69,96)]):
        poly(s, p, STONE_D, STONE, False)
    for p in ([(46,82),(38,76),(36,84)], [(82,82),(90,90),(88,98)]):
        lines(s, p, CYAN, 1, False)
    # front legs and paws: left stone, right riveted bronze
    for flipx, col, light in ((False, STONE, STONE_L), (True, BRONZE, BRONZE_L)):
        f = flip if flipx else (lambda p: p)
        poly(s, f([(24,80),(40,76),(44,112),(22,112)]), col, light)
        poly(s, f([(14,108),(46,108),(48,122),(12,122)]), col, light)
        for x in (22, 30, 38):
            a, b = f([(x,114),(x,122)])
            lines(s, [a, b], STONE_D if not flipx else BRONZE_D, 1, False)
    for x, y in ((90,84),(102,84),(88,111),(112,111),(100,118),(94,96)):
        glow(s, (x,y,x+1,y+1), GOLD_L)
    # glyphs down the flanks, lighting like a progress bar
    for i, (x, y) in enumerate(((14,92),(18,84),(24,75),(102,75),(108,84),(112,92))):
        glow(s, (x,y,x+3,y+4), CYAN if i < 4 else STONE_D)
    if glass:
        for x, y in ((6,122),(110,121),(58,120),(78,123)):
            poly(s, [(x,y),(x+5,y-12),(x+10,y)], CYAN_D, CYAN_L)
        for a in (((50,4),(30,30)), ((78,4),(100,28)), ((55,80),(36,66)), ((73,80),(94,64))):
            arc(s, a[0], a[1], rng)
    return s.im

# ------------------------------------------------------------------ the Sphinx's fall

def unlit():
    """The Sphinx as he stands, with every light in him out."""
    im = sphinx(live=False)
    dim = {CYAN: IRON_D, CYAN_L: IRON, CYAN_D: C("23262f")}
    px = im.load()
    for y in range(im.height):
        for x in range(im.width):
            if px[x, y] in dim: px[x, y] = dim[px[x, y]]
    return im

def rubble(s, pieces):
    for x, y, w, col in pieces:
        poly(s, [(x,y+w//2),(x+w//2,y),(x+w,y+w//3),(x+w*3//4,y+w),(x+w//5,y+w*4//5)], col, STONE_L)

def sphinx_crumbling():
    s = S(128)
    s.im.alpha_composite(sphinx(live=False))
    for pts in ([(64,82),(52,72),(46,66)], [(64,82),(78,70),(84,64)], [(64,82),(56,96),(58,108)],
                [(64,82),(76,98),(72,110)], [(64,82),(44,86)], [(64,82),(86,88)]):
        lines(s, pts, INK, 2, False)
    poly(s, [(58,76),(70,74),(74,86),(64,94),(54,86)], C("1b1d26"))
    rubble(s, ((42,96,9,CYAN_D), (76,94,8,BRONZE), (50,108,7,STONE_D), (66,104,10,CYAN_D), (80,112,7,IRON),
               (38,116,8,IRON_D), (62,118,6,CYAN), (54,92,5,STONE)))
    return s.im

def sphinx_gate():
    s = S(128)
    s.im.alpha_composite(unlit())
    # the breastplate broken open, from under his beard to the ground
    poly(s, [(52,71),(76,71),(84,80),(82,92),(85,104),(83,122),(45,122),(43,104),(46,92),(44,80)], STONE_D, STONE_L)
    poly(s, [(54,75),(74,75),(80,82),(78,93),(81,104),(79,119),(49,119),(47,104),(50,93),(48,82)], C("140d08"))
    # the stair, going down: each step narrower and darker than the one above it
    for i, col in enumerate(("e0bd80", "b8935c", "8c6c40", "62492a", "3c2c19")):
        y, inset = 112 - i*7, i*3
        poly(s, [(50+inset,y),(78-inset,y),(78-inset,y+5),(50+inset,y+5)], C(col), None, False)
        glow(s, (50+inset,y,78-inset,y), C("fff0c0") if i == 0 else C(col))
    for x in (51, 75): ball(s, (x,88,x+3,92), C("ffd23a"), C("fff2b0"))        # a torch each side
    poly(s, [(44,119),(84,119),(86,125),(42,125)], STONE, STONE_L)             # the threshold
    rubble(s, ((24,116,9,CYAN_D), (36,121,6,IRON), (86,117,9,BRONZE), (98,121,6,IRON_D), (14,122,5,CYAN_D)))
    return s.im

def sheet(name, title, frames, k, bg="c2a26b"):
    n = frames[0][0].width
    cw = n*k + 40
    im = Image.new("RGBA", (cw*len(frames), n*k + 150), C(bg))
    d = ImageDraw.Draw(im)
    d.rectangle((0, 0, im.width, 52), fill=C("3a2c1c"))
    d.text((20, 26), title, font=font(24), fill="white", anchor="lm")
    for i, (fr, label, note) in enumerate(frames):
        x = i*cw + 20
        d.ellipse((x+n*k*.1, n*k+44, x+n*k*.9, n*k+74), fill=C("a9895a"))
        im.alpha_composite(big(fr, k), (x, 62))
        d.text((i*cw+cw//2, n*k+98), label, font=font(24), fill="white", anchor="mm", stroke_width=2, stroke_fill=INK)
        d.text((i*cw+cw//2, n*k+128), note, font=font(17), fill="white", anchor="mm", stroke_width=2, stroke_fill=INK)
    im.save(os.path.join(OUT, name))

# ------------------------------------------------------------------ the arenas

def blank(w, h, fill="#"):
    return [[fill]*w for _ in range(h)]

def oval(g, cx, cy, rx, ry, ch, only=None):
    for r, row in enumerate(g):
        for c in range(len(row)):
            if ((c+.5-cx)/rx)**2 + ((r+.5-cy)/ry)**2 <= 1 and (only is None or row[c] in only):
                row[c] = ch

def rect(g, c0, r0, w, h, ch):
    for r in range(r0, r0+h):
        for c in range(c0, c0+w): g[r][c] = ch

def dig_site():
    g = blank(30, 22)
    oval(g, 15, 11, 14.2, 10.2, ".")
    rect(g, 0, 9, 4, 4, "."); rect(g, 27, 9, 3, 4, ".")     # the ways in and out
    rect(g, 11, 4, 8, 2, ",")                               # the step before the door
    for c, r in ((6, 6), (20, 6), (6, 14), (20, 14)):       # four stone slabs
        rect(g, c, r, 4, 3, ",")
    rect(g, 12, 1, 6, 3, "D")                               # the sealed door
    rect(g, 14, 4, 2, 1, "K")                               # the Priest, chained before it
    for cx, cy in ((15, 17.5), (3.8, 11), (26.2, 11)): oval(g, cx, cy, 2.4, 1.7, "Q", ".")
    return g

def court():
    g = blank(36, 30)
    oval(g, 18, 15, 17.2, 13.4, ".")
    rect(g, 0, 13, 4, 4, ".")                               # the way in
    rect(g, 2, 13, 26, 4, ",")                              # the causeway
    rect(g, 16, 4, 4, 22, ",")                              # the cross walk
    rect(g, 28, 11, 6, 8, "S")                              # his plinth, against the temple
    for c, r in ((9, 7), (25, 7), (9, 21), (25, 21)): rect(g, c, r, 2, 2, "O")
    for cx, cy in ((5.5, 9), (5.5, 21), (30.5, 8), (30.5, 22)): oval(g, cx, cy, 2.4, 1.8, "Q", ".")
    return g

# ------------------------------------------------------------------ dunes and sinking

def dune(g, cx, cy, rx, ry, tiers=1):
    """A hill as the forest builds them, in sand: a flat top, a slip face along the lower
    side that only a ramp gets up."""
    def tier(cx, cy, rx, ry):
        cells = {(c, r) for r in range(len(g)) for c in range(len(g[0]))
                 if ((c+.5-cx)/rx)**2 + ((r+.5-cy)/ry)**2 <= 1 and g[r][c] in ".d"}
        for c, r in cells: g[r][c] = "d"
        face = [(c, r+k) for c, r in cells if (c, r+1) not in cells for k in (1, 2)]
        for c, r in face:
            if r < len(g) and g[r][c] in ".d": g[r][c] = "e"
        mid = int(cx) - 2
        for c in range(mid, mid+5):
            rows = [r for cc, r in cells if cc == c]
            for k in (1, 2):
                if rows and max(rows)+k < len(g): g[max(rows)+k][c] = "r"
    tier(cx, cy, rx, ry)
    if tiers > 1: tier(cx, cy-2, rx*.5, ry*.4)

def mock_dunes():
    g = blank(36, 18)
    oval(g, 18, 9, 17.4, 8.6, ".")
    dune(g, 9, 6.5, 7.5, 4.6, 1)
    dune(g, 27, 8, 7.8, 5.8, 2)
    oval(g, 18, 12, 3.5, 2.6, "Q", ".")
    oval(g, 17, 4, 2.6, 1.8, "Q", ".")
    top = draw_map(g, 5)
    put(top, hero("starter_wizard.png"), 1.5, 9*T, int(6.5*T), 30)
    W = top.width
    out = Image.new("RGBA", (W, top.height + 250), C("3a2c1c"))
    out.alpha_composite(top, (0, 0))
    d = ImageDraw.Draw(out)
    body = hero("starter_wizard.png").resize((128, 128), Image.NEAREST)
    for i, (sunk, label) in enumerate(((0, "Stepping in"), (.33, "Slowed"), (.7, "Nearly under"), (1, "Dead"))):
        x, y = i*W//4 + W//8, top.height + 168
        d.ellipse((x-100, y-30, x+100, y+30), fill=C("84663c"), outline=C("9a7a4a"), width=6)
        keep = int(128*(1-sunk))
        if keep > 8:
            out.alpha_composite(body.crop((0, 0, 128, keep)), (x-64, y-keep+8))
            d.arc((x-44, y-6, x+44, y+22), 0, 180, fill=C("c49c60"), width=4)
        else:
            out.alpha_composite(body.crop((0, 0, 128, 28)), (x-64, y-18))     # only the hat
        d.rectangle((x-60, y+38, x+60, y+48), fill=INK)
        if sunk: d.rectangle((x-58, y+40, x-58+int(116*sunk), y+46), fill=C("ff2a24" if sunk > .6 else "ffd23a"))
        d.text((x, y+66), label, font=font(24), fill="white", anchor="mm")
    out.save(os.path.join(OUT, "dunes_and_quicksand.png"))

# ------------------------------------------------------------------ sample generated areas

def sample(kind, seed):
    """A rough sketch of what the generator would make: not the game's own code."""
    rng = random.Random(seed)
    W, H = 52, 34
    g = blank(W, H)
    p1, p2 = rng.random()*6, rng.random()*6
    for r in range(1, H-1):
        for c in range(1, W-1):
            u, v = (c+.5)/W*2-1, (r+.5)/H*2-1
            wob = 1 + .07*math.sin(u*9+p1) + .06*math.sin(v*11+p2)
            if (u*wob)**2*.86 + (v*wob)**2 < .98: g[r][c] = "."
    mid = H//2
    rect(g, 0, mid-3, W//2, 6, "."); rect(g, W//2, mid-3, W-W//2, 6, ".")
    def clear(c0, r0, w, h):
        return all(0 <= r < H and 0 <= c < W and g[r][c] == "." and abs(r-mid) > 2
                   for r in range(r0-1, r0+h+1) for c in range(c0-1, c0+w+1))
    def place(w, h, draw, times, tries=400):
        done = 0
        for _ in range(tries):
            c, r = rng.randrange(2, W-w-1), rng.randrange(2, H-h-1)
            if done < times and clear(c, r, w, h):
                draw(c, r); done += 1
    def pool(w, h, ch): place(w, h, lambda c, r: oval(g, c+w/2, r+h/2, w/2, h/2, ch, "."), 1)
    def ruin(c, r):
        for i in range(7):
            if i != 3: g[r][c+i] = "W"
        for j in range(1, 5):
            if j != 2: g[r+j][c] = "W"
    def brush(c, r, across=False):
        for i in range(rng.randint(3, 5)):
            g[r+(0 if across else i)][c+(i if across else 0)] = "B"
    for cx, cy in {"road": [(39, 9)], "market": [(45, 25)], "wadi": [(12, 23), (41, 11)]}.get(kind, []):
        dune(g, cx, cy, 6.5, 4.5, 2 if kind == "wadi" else 1)
    if kind == "road":
        pool(10, 7, "~")
        for _ in range(3): pool(7, 5, "Q")
        place(7, 5, ruin, 2)
        for c in range(W):                                   # the old road, paved
            r = mid + int(round(math.sin(c*.17+p1)*2))
            for k in (-1, 0):
                if g[r+k][c] == ".": g[r+k][c] = ","
        place(1, 1, lambda c, r: rect(g, c, r, 1, 1, "T"), 8)
    elif kind == "market":
        for c0 in range(9, W-12, 11):
            for r0 in (3, mid+4):
                if rng.random() < .85:
                    w, h = rng.randint(5, 7), rng.randint(5, 8)
                    if all(g[r][c] == "." for r in range(r0, r0+h) for c in range(c0, c0+w)):
                        rect(g, c0, r0, w, h, ",");
                        for c in range(c0, c0+w): g[r0][c] = "W"
                        for r in range(r0, r0+h-2): g[r][c0] = "W"
        for _ in range(2): pool(6, 4, "Q")
        place(1, 5, brush, 4); place(5, 1, lambda c, r: brush(c, r, True), 3)
    elif kind == "wadi":
        mx = W//2 + rng.randint(-3, 3)
        for r in range(H):
            left = int(mx + math.sin(r*.21+p1)*3.2 - 3)
            for c in range(left, left+6):
                if g[r][c] == ".": g[r][c] = "Q"
        for r0 in (mid-1, 6):                                # fallen columns across it
            for r in range(r0, r0+3):
                for c in range(W):
                    if g[r][c] == "Q": g[r][c] = ","
        place(7, 5, ruin, 2)
        for _ in range(7): place(rng.randint(2, 3), 1, lambda c, r: rect(g, c, r, 2, 1, "B"), 1)
    else:                                                    # mesa
        cx = W*.55
        oval(g, cx, mid-6, 11, 9, "R", ".")
        oval(g, cx, mid-6.5, 8.6, 6.6, "h", "R")
        rect(g, int(cx)-2, mid+1, 4, 2, "s")
        for _ in range(3): pool(6, 4, "Q")
        place(2, 2, lambda c, r: rect(g, c, r, 2, 2, "O"), 3)
        place(7, 5, ruin, 1)
    return g

# ------------------------------------------------------------------ the temple

def temple_rooms():
    """Four chambers joined by short halls."""
    g = blank(70, 18)
    for c0 in (1, 19, 37): rect(g, c0, 2, 14, 14, ",")
    rect(g, 0, 7, 1, 4, ","); rect(g, 15, 7, 4, 4, ","); rect(g, 33, 7, 4, 4, ","); rect(g, 51, 7, 4, 4, ",")
    # the first: spikes
    for c0, r0 in ((4,4),(10,4),(7,8),(4,12),(10,12)): rect(g, c0, r0, 2, 2, "^")
    # the second: still quicksand under falling hammers
    rect(g, 22, 4, 3, 4, "Q"); rect(g, 27, 10, 3, 4, "Q")
    for c0, r0 in ((28,4),(22,11),(25,8)): rect(g, c0, r0, 2, 2, "H")
    # the third: plates that loose arrows from the walls
    for c0, r0 in ((40,5),(44,10),(47,5)):
        rect(g, c0, r0, 2, 2, "o")
        for c in (c0, c0+1): g[1][c] = g[16][c] = "A"      # the slits in line with it
    rect(g, 43, 7, 2, 2, "^")
    # the fourth: moving floors, each carrying you into a trap
    rect(g, 55, 2, 14, 14, ",")
    rect(g, 69, 7, 1, 4, ",")
    rect(g, 57, 4, 6, 2, ">"); rect(g, 63, 4, 2, 2, "^")          # into spikes
    rect(g, 66, 4, 2, 6, "V"); rect(g, 65, 10, 3, 4, "Q")         # into quicksand
    rect(g, 60, 12, 5, 2, "<"); rect(g, 58, 12, 2, 2, "H")        # under a hammer
    rect(g, 57, 8, 2, 4, "N"); rect(g, 57, 6, 2, 2, "o")          # onto an arrow plate
    for c in (57, 58): g[1][c] = g[16][c] = "A"
    return g

def traps(g, d):
    H, W = len(g), len(g[0])
    for r in range(H):
        for c in range(W):
            ch, x, y = g[r][c], c*T, r*T
            if ch == "^":
                d.rectangle((x, y, x+T-1, y+T-1), fill=C("6e5a3e"), outline=C("3a2c1c"), width=2)
                for px in (x+4, x+18):
                    for py in (y+15, y+29):
                        d.polygon([(px, py), (px+10, py), (px+5, py-12)], fill=C("d8dce6"), outline=INK)
            elif ch in "><NV":                                   # a moving floor
                d.rectangle((x, y, x+T-1, y+T-1), fill=C("6b5942"), outline=C("4a3a28"), width=2)
                ux, uy = {">":(1,0), "<":(-1,0), "N":(0,-1), "V":(0,1)}[ch]
                cx, cy = x+16, y+16
                d.line([(cx-ux*7-uy*8, cy-uy*7-ux*8), (cx+ux*6, cy+uy*6), (cx-ux*7+uy*8, cy-uy*7+ux*8)],
                       fill=C("35d6ff"), width=4)
            elif ch == "A":                                      # an arrow slit in the wall
                d.rectangle((x, y, x+T-1, y+T-1), fill=C("5c3e26" if r < H//2 else "7a5636"))
                d.rectangle((x+11, y+6, x+21, y+T-3), fill=INK, outline=C("d9a62e"), width=2)
    for r in range(H):                                           # plates, one to each 2 by 2
        for c in range(W):
            if g[r][c] == "o" and g[r-1][c] != "o" and g[r][c-1] != "o":
                x, y = c*T, r*T
                d.rectangle((x+3, y+3, x+60, y+60), fill=C("8e6e46"), outline=C("3a2c1c"), width=3)
                d.rectangle((x+11, y+11, x+52, y+52), fill=C("a8865a"), outline=C("d9a62e"), width=3)
                d.ellipse((x+25, y+25, x+38, y+38), outline=C("3a2c1c"), width=3)
    seen = set()
    for r in range(H):                                           # hammers, one to each 2 by 2
        for c in range(W):
            if g[r][c] == "H" and (c, r) not in seen:
                seen |= {(c+i, r+j) for i in (0,1) for j in (0,1)}
                x, y = c*T, r*T
                d.ellipse((x+4, y+18, x+60, y+60), fill=C("5c4a34"))
                d.line((x+32, y-60, x+32, y-16), fill=C("653c1c"), width=8)
                d.rectangle((x+8, y-18, x+56, y+14), fill=C("8e7654"), outline=INK, width=3)
                d.rectangle((x+8, y-4, x+56, y+2), fill=C("d9a62e"))

def mock_temple():
    g = temple_rooms()
    im = draw_map(g)
    d = ImageDraw.Draw(im)
    traps(g, d)
    put(im, hero("starter_wizard.png"), 1.5, 2*T, int(9.6*T), 30)
    for c in (44, 45):                                       # a plate pressed: arrows from both walls
        for y, way in ((4*T, 1), (14*T+8, -1)):
            x = c*T+16
            d.line((x, y-way*26, x, y), fill=C("7a5a2e"), width=5)
            d.polygon([(x-7, y), (x+7, y), (x, y+way*14)], fill=C("d8dce6"), outline=INK)
            d.line((x-6, y-way*26, x, y-way*18, x+6, y-way*26), fill=C("d82618"), width=3)
    put(im, hero("starter_wizard.png"), 1.5, 45*T, int(11.4*T), 30)
    for n, title in ((8, "Spikes"), (26, "Hammers and quicksand"), (44, "Arrow plates"), (62, "Moving floors")):
        d.text((n*T, T//2), title, font=font(26), fill="white", anchor="mm", stroke_width=3, stroke_fill=INK)
    im.save(os.path.join(OUT, "temple_traps.png"))

def mock_fall():
    sheet("sphinx_falls.png", "THE SPHINX IS BEATEN AND OPENS THE WAY",
          [(sphinx(), "Beaten", "the reactor gutters"), (sphinx_crumbling(), "The core crumbles", "his head does not move"),
           (sphinx_gate(), "The way down", "a stair inside his chest")], 4)

# ------------------------------------------------------------------ drawing a map

def ground(g, d, rng):
    H, W = len(g), len(g[0])
    for r in range(H):
        for c in range(W):
            ch, x, y = g[r][c], c*T, r*T
            d.rectangle((x, y, x+T-1, y+T-1), fill=C("c2a26b"))
            for _ in range(3):
                px, py = x+rng.randrange(0, T-8, 4), y+rng.randrange(0, T, 4)
                d.rectangle((px, py, px+7, py+3), fill=C(rng.choice(("ad8d59", "cbad76", "d8bd88"))))
            if ch == "#":
                d.rectangle((x, y, x+T-1, y+T-1), fill=C("7a5636"))
                if r+1 < H and g[r+1][c] != "#":
                    d.rectangle((x, y+10, x+T-1, y+T-1), fill=C("5c3e26"))
                    d.line((x+6, y+14, x+6, y+T-3), fill=C("432c1a"), width=3)
                elif rng.random() < .3:
                    d.rectangle((x+4, y+8, x+22, y+13), fill=C("8c6642"))
            elif ch in ",YKDSH":
                d.rectangle((x, y, x+T-1, y+T-1), fill=C("b39a74"))
                d.rectangle((x, y, x+T-1, y+T-1), outline=C("8e7654"), width=2)
                if rng.random() < .2: d.line((x+6, y+8, x+18, y+22), fill=C("8e7654"), width=2)
            elif ch in "Q~":
                col, rim, hi = (("84663c", "9a7a4a", "a88a58") if ch == "Q" else ("3f9aa8", "5c8f4e", "9cdce0"))
                d.rectangle((x, y, x+T-1, y+T-1), fill=C(col))
                for dc, dr, edge in ((0,-1,(x,y,x+T-1,y+4)), (0,1,(x,y+T-5,x+T-1,y+T-1)),
                                     (-1,0,(x,y,x+4,y+T-1)), (1,0,(x+T-5,y,x+T-1,y+T-1))):
                    if 0 <= r+dr < H and 0 <= c+dc < W and g[r+dr][c+dc] != ch: d.rectangle(edge, fill=C(rim))
                if rng.random() < .5: d.arc((x+5, y+9, x+27, y+23), 20, 220, fill=C(hi), width=2)
            elif ch in "de r".replace(" ", ""):
                col = {"d": "d9bd84", "e": "a68450", "r": "cdb078"}[ch]
                d.rectangle((x, y, x+T-1, y+T-1), fill=C(col))
                if ch == "d" and rng.random() < .5: d.arc((x+2, y+10, x+30, y+30), 200, 340, fill=C("c2a26b"), width=2)
                if ch == "d" and r > 0 and g[r-1][c] not in "dr": d.rectangle((x, y, x+T-1, y+4), fill=C("f0dcaa"))
                if ch == "e":
                    d.rectangle((x, y, x+T-1, y+5), fill=C("f0dcaa"))
                    d.line((x+9, y+8, x+6, y+T-2), fill=C("8c6c3c"), width=2)
                    d.line((x+24, y+8, x+21, y+T-2), fill=C("8c6c3c"), width=2)
                if ch == "r":
                    for k in range(4, T, 8): d.line((x, y+k, x+T-1, y+k), fill=C("e4cc98"), width=2)
            elif ch in "Rhs":
                if ch == "R":
                    d.rectangle((x, y, x+T-1, y+T-1), fill=C("8c6642"))
                    d.line((x+8, y+6, x+8, y+T-4), fill=C("5c3e26"), width=3)
                elif ch == "h":
                    d.rectangle((x, y, x+T-1, y+T-1), fill=C("d3b57e"))
                else:
                    for k in range(0, T, 8): d.rectangle((x, y+k, x+T-1, y+k+4), fill=C("b39a74"))

def things(g, d, rng):
    for r, row in enumerate(g):
        for c, ch in enumerate(row):
            x, y = c*T, r*T
            if ch == "W":
                d.rectangle((x, y-12, x+T-1, y+T-1), fill=C("9a7646"), outline=C("4e3a22"), width=2)
                d.rectangle((x+2, y-10, x+T-3, y+8), fill=C("e0c48c"))
            elif ch == "B":
                for _ in range(9):
                    px, py = x+rng.randrange(2, 30), y+rng.randrange(14, 30)
                    d.line((px, py, px+rng.choice((-7, 7)), py-rng.randrange(6, 14)), fill=C("6e5226"), width=3)
            elif ch == "T":
                d.line((x+16, y+28, x+19, y-22), fill=C("7a5a2e"), width=7)
                for dx, dy in ((-22,2),(-16,-12),(0,-18),(18,-12),(24,2)):
                    d.line((x+19, y-24, x+19+dx, y-24+dy), fill=C("3f6b3a"), width=7)
    def block(ch):                                           # top left corners of blocks
        for r, row in enumerate(g):
            for c, v in enumerate(row):
                if v == ch and (c == 0 or row[c-1] != ch) and (r == 0 or g[r-1][c] != ch):
                    w = 1
                    while c+w < len(row) and row[c+w] == ch: w += 1
                    h = 1
                    while r+h < len(g) and g[r+h][c] == ch: h += 1
                    yield c*T, r*T, w*T, h*T
    for x, y, w, h in block("O"):                            # copper capped obelisks
        d.ellipse((x+4, y+h-18, x+w-4, y+h+4), fill=C("a9895a"))
        d.polygon([(x+16, y+h-4), (x+w-16, y+h-4), (x+w-24, y-40), (x+24, y-40)], fill=C("b39058"), outline=INK)
        d.polygon([(x+24, y-40), (x+w-24, y-40), (x+w//2, y-62)], fill=C("cc9450"), outline=INK)
        for k in range(3): d.rectangle((x+w//2-4, y-24+k*22, x+w//2+4, y-16+k*22), fill=C("1a7a9c"))
    for x, y, w, h in block("D"):                            # the temple door
        d.rectangle((x-12, y-16, x+w+12, y+h), fill=C("9a7646"), outline=INK, width=3)
        d.rectangle((x+16, y+4, x+w-16, y+h), fill=C("432c1a"), outline=C("d9a62e"), width=4)
        d.line((x+w//2, y+4, x+w//2, y+h), fill=C("d9a62e"), width=3)
        d.ellipse((x+w//2-12, y+h//2-8, x+w//2+12, y+h//2+16), outline=C("35d6ff"), width=3)
    for x, y, w, h in block("S"):                            # her plinth
        d.rectangle((x, y, x+w-1, y+h-1), fill=C("a48454"), outline=INK, width=3)
        d.rectangle((x+8, y+8, x+w-9, y+h-9), fill=C("c9a468"), outline=C("7a5a2e"), width=3)

def pylon(d, x, y, lit):
    d.rectangle((x+14, y+28, x+50, y+60), fill=C("353949"), outline=INK, width=3)
    d.rectangle((x+24, y-28, x+40, y+30), fill=C("5d6272"), outline=INK, width=3)
    for k in range(-24, 28, 10): d.line((x+18, y+k, x+46, y+k), fill=C("cc9450"), width=3)
    d.ellipse((x+20, y-46, x+44, y-22), fill=C("35d6ff" if lit else "2e5560"), outline=INK, width=3)

def put(im, sprite, k, cx, feet, foot):
    p = sprite.resize((int(sprite.width*k), int(sprite.height*k)), Image.NEAREST)
    d = ImageDraw.Draw(im)
    d.ellipse((cx-p.width*.3, feet-12, cx+p.width*.3, feet+12), fill=C("a9895a"))
    im.alpha_composite(p, (int(cx-p.width/2), int(feet-foot*k)))

def hero(name):
    return Image.open(GAME + name).convert("RGBA").crop((0, 0, 32, 32))

def draw_map(g, seed=7):
    rng = random.Random(seed)
    im = Image.new("RGBA", (len(g[0])*T, len(g)*T))
    d = ImageDraw.Draw(im)
    ground(g, d, rng)
    things(g, d, rng)
    return im

def mock_dig():
    g = dig_site()
    im = draw_map(g)
    d = ImageDraw.Draw(im)
    put(im, hero("priest.png"), 1.5, 15*T, int(5.4*T), 30)
    for dx in (-30, 30): d.line((15*T+dx, 4*T, 15*T+dx//3, int(4.8*T)), fill=C("353949"), width=4)
    sx, sy = 19*T, int(10.6*T)                              # the sky twin, high over its shadow
    d.ellipse((sx-44, sy+20, sx+44, sy+44), fill=C("8c7348"))
    im.alpha_composite(sirocco("idle", "falcon"), (sx-80, sy-158))
    put(im, hero("starter_wizard.png"), 1.5, 10*T, int(12.4*T), 30)
    put(im, simoom("up", True), 1, 17*T, int(15.2*T), 150)        # the sand twin, up out of open sand
    for x, y in ((10*T, int(12.2*T)), (7*T, 10*T), (13*T, 9*T)):                # Downpour
        d.ellipse((x-40, y-26, x+40, y+26), outline=C("35d6ff"), width=4)
    im.save(os.path.join(OUT, "twin_sanctum.png"))

def mock_court():
    g = court()
    im = draw_map(g)
    put(im, sphinx(), 1.75, 31*T, int(17.6*T), 122)
    put(im, hero("starter_wizard.png"), 1.5, 12*T, int(15.6*T), 30)
    d = ImageDraw.Draw(im)
    for n, (x, y) in enumerate(((12*T, 15*T), (14*T, 10*T), (11*T, 19*T), (20*T, 18*T)), 1):   # the Riddle
        d.ellipse((x-48, y-32, x+48, y+32), outline=C("35d6ff"), width=4)
        d.text((x, y-44), str(n), font=font(24), fill=C("d8fbff"), anchor="mm", stroke_width=3, stroke_fill=INK)
    im.save(os.path.join(OUT, "sphinx_court.png"))

def mock_samples():
    names = (("road", "The Buried Road", 4), ("market", "The Sunken Market", 9),
             ("wadi", "The Dry River", 2), ("mesa", "The Mesa", 11))
    maps = [(title, draw_map(sample(kind, seed), seed)) for kind, title, seed in names]
    w, h = maps[0][1].width//2, maps[0][1].height//2
    out = Image.new("RGBA", (w*2+30, (h+50)*2+10), C("3a2c1c"))
    d = ImageDraw.Draw(out)
    for i, (title, im) in enumerate(maps):
        x, y = 10 + (i % 2)*(w+10), 10 + (i//2)*(h+50)
        d.text((x+4, y+18), title, font=font(26), fill="white", anchor="lm")
        out.alpha_composite(im.resize((w, h), Image.LANCZOS), (x, y+40))
    out.save(os.path.join(OUT, "desert_areas.png"))

if __name__ == "__main__":
    sheet("storm_sphinx.png", "ANKHARETH, THE STORM SPHINX",
          [(sphinx(), "Crouched", "glyphs fill as it charges"), (sphinx(True), "Glass Storm", "below half health")], 4)
    twin_sheets()
    mock_dig(); mock_court(); mock_samples()
    for name, g in (("TWIN SANCTUM", dig_site()), ("COURT", court())):
        print(name); print("\n".join("".join(r) for r in g))
