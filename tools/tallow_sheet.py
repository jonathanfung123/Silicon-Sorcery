"""Tallow's sheets, cut straight from the generated pose sheet instead of derived from a front view.

    python3 tools/tallow_sheet.py [--preview FILE]

Every view is a figure from tools/reference/wizard_teal_sheet.jpeg (front, three-quarter and
back), cut from its backdrop, shrunk to the game's pixel size and set to the 8 colors of the
16x16 walk sheet beside it. They are set into the layout charsheet.lua reads for every sheet. The
sheet has no cast poses: a cast is a flash on the torch. Also writes the class-tile pictures.
"""
import os
import sys
from collections import deque
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
REF = os.path.join(ROOT, "tools", "reference")
WALK_SHEET = os.path.join(REF, "wizard_tallow_sheet.jpeg")
POSE_SHEET = os.path.join(REF, "wizard_teal_sheet.jpeg")
FRONT_WALK = os.path.join(REF, "wizard_front_walk.jpeg")       # six front views on magenta
PALETTE = {"K": "12101B", "D": "25464D", "T": "3D7D85", "C": "6CE0CF",
           "O": "FF9B1A", "Y": "FFD75E", "B": "56311D", "W": "EFE3C3"}
CELL, FEET = 160, (80, 104)
ROWS = ["S", "SE", "E", "NE", "N"]
FRAMES = ["idle", "walk1", "walk2", "cast1a", "cast1c", "raise2a", "raise2b", "raise2c", "slam3a", "slam3b"]
FRAMES += [f + "_walk1" for f in FRAMES[3:]] + [f + "_walk2" for f in FRAMES[3:10]]
STEPS = ["step%d" % i for i in range(1, 5)]       # facing down walks through four pictures
FRAMES += STEPS


def rgb(h):
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def is_pink(p):                  # the magenta backdrop, or edges blended with it
    return p[0] - p[1] > 50 and p[2] - p[1] > 40


def is_glow(p):
    return p[0] > 200 and p[0] - p[2] > 100 and p[1] > 90


def is_teal(p):
    return p[2] > p[0] + 20 and p[1] > p[0] + 15


def is_dark(p):
    return sum(p[:3]) < 80


def is_boot(p):
    return p[0] > p[2] + 25 and p[0] < 170 and p[1] < 110


def grid_scale(crop, bb):
    """How much to shrink a figure so each of the art's own pixels becomes one: the row count
    where the sheet's pixel edges line up best."""
    g = crop.convert("L").load()
    top, bottom, left, right = bb[1], bb[3], bb[0], bb[2]
    best = (0, 0)
    for rows in range(22, 42):
        step = (bottom - top) / rows
        edges = 0
        for k in range(1, rows):
            y = int(top + k * step)
            edges += sum(abs(g[x, y] - g[x, y - 1]) for x in range(left, right)) / (right - left)
        best = max(best, (edges / (rows - 1), rows))
    return best[1] / (bottom - top)


last_scale = None
SCALE = 0.27                # the sheet's art pixels are about 3.7 wide; the game's are 1
BACKDROP = (18, 20, 32)
FACE_SIDE, FACE_UP, FACE_DOWN = 11, 18, 22      # how far the dark face reaches past the eyes, in sheet pixels


def figure(im, box, backdrop=BACKDROP, tol=40, height=None, auto=False):
    """The figure in `box` of the generated pose sheet, as an RGBA picture at the game's scale,
    cut from its flat backdrop. Its colors are the sheet's own, merged to 160 shades."""
    crop = im.crop(box)
    quantized = crop.quantize(160, method=Image.MEDIANCUT, dither=Image.NONE).convert("RGB")
    shade = quantized.load()
    w, h = crop.size
    px = crop.load()
    gone = set()
    q = deque((x, y) for x in range(w) for y in (0, h - 1))
    q.extend((x, y) for y in range(h) for x in (0, w - 1))
    while q:
        x, y = q.popleft()
        if (x, y) in gone or not (0 <= x < w and 0 <= y < h):
            continue
        if sum(abs(a - b) for a, b in zip(px[x, y], backdrop)) > tol:
            continue
        gone.add((x, y))
        q.extend(((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)))
    # The face is as dark as the backdrop and open at the side in a three-quarter view, so the
    # flood took it too: put back the patch around the two glowing eyes
    glow = {(x, y) for x in range(w) for y in range(h)
            if px[x, y][0] > 170 and px[x, y][1] > 100 and px[x, y][2] < 130 and (x, y) not in gone}
    blobs = []
    while glow:
        seed = glow.pop()
        todo, blob = [seed], [seed]
        while todo:
            bx, by = todo.pop()
            for n in ((bx + 1, by), (bx - 1, by), (bx, by + 1), (bx, by - 1)):
                if n in glow:
                    glow.discard(n)
                    todo.append(n)
                    blob.append(n)
        if 2 <= len(blob) <= 200:
            blobs.append((sum(x for x, _ in blob) / len(blob), sum(y for _, y in blob) / len(blob)))
    eyes_at = None
    pairs = [(b[0] - a[0], a, b) for a in blobs for b in blobs if 6 < b[0] - a[0] < 45 and abs(a[1] - b[1]) < 5]
    if pairs:
        _, a, b = min(pairs)
        eyes_at = (a[0] + b[0]) / 2
        for x in range(int(a[0]) - FACE_SIDE, int(b[0]) + FACE_SIDE + 1):
            for y in range(int(min(a[1], b[1])) - FACE_UP, int(max(a[1], b[1])) + FACE_DOWN + 1):
                gone.discard((x, y))
    alpha = Image.new("L", (w, h), 255)
    for x, y in gone:
        alpha.putpixel((x, y), 0)
    xs = [x for x in range(w) for y in range(h) if (x, y) not in gone]
    ys = [y for x in range(w) for y in range(h) if (x, y) not in gone]
    bb = (min(xs), min(ys), max(xs) + 1, max(ys) + 1)
    global last_scale
    scale = grid_scale(crop, bb) if auto else height / (bb[3] - bb[1]) if height else last_scale if backdrop != BACKDROP and last_scale else SCALE
    last_scale = scale
    size = (max(1, round((bb[2] - bb[0]) * scale)), max(1, round((bb[3] - bb[1]) * scale)))
    out = Image.new("RGBA", size)
    for j in range(size[1]):
        for i in range(size[0]):
            votes, area = {}, 0
            for y in range(int(bb[1] + j / scale), max(int(bb[1] + j / scale) + 1, int(bb[1] + (j + 1) / scale))):
                for x in range(int(bb[0] + i / scale), max(int(bb[0] + i / scale) + 1, int(bb[0] + (i + 1) / scale))):
                    area += 1
                    k = None if (x, y) in gone or x >= w or y >= h or is_pink(shade[x, y]) else shade[x, y]
                    votes[k] = votes.get(k, 0) + 1
            if votes.get(None, 0) * 2 > area:
                continue
            votes.pop(None, None)
            glow = {k: n for k, n in votes.items() if is_glow(k)}
            if sum(glow.values()) * 4 >= area:          # a thin glowing eye beats the dark around it
                k = max(glow, key=glow.get)
            else:
                k = max(votes, key=votes.get)
            out.putpixel((i, j), (*k, 255))
    if eyes_at is not None:
        out.info["anchor"] = (eyes_at - bb[0]) * scale
    return out


def centred(art):
    """The picture's body in the middle: the average of its teal pixels, not the staff's."""
    px = art.load()
    teal = [x for y in range(art.size[1]) for x in range(art.size[0]) if px[x, y][3] and is_teal(px[x, y])]
    return sum(teal) / len(teal)


def even_eyes(art):
    """Mirror the right eye onto the left: the sheet's pixel grid can split one eye across two
    columns of the shrunk picture and leave the other a single column."""
    px, (w, h) = art.load(), art.size
    spans = {}                           # the dark face in each row, where it has eyes
    for y in range(h // 2):
        dark = [x for x in range(w) if px[x, y][3] and is_dark(px[x, y])]
        eyes = [x for x in range(w) if px[x, y][3] and is_glow(px[x, y]) and dark and min(dark) < x < max(dark)]
        if len(dark) >= 4 and eyes:
            spans[y] = (min(dark), max(dark))
    mid = sum(lo + hi + 1 for lo, hi in spans.values()) / (2 * len(spans))
    colour = px[next(iter(spans.values()))[0], next(iter(spans))]
    for y, (lo, hi) in spans.items():
        glow = [(x, px[x, y]) for x in range(lo, hi + 1) if is_glow(px[x, y])]
        for x, _ in glow:
            px[x, y] = colour
        for x, c in glow:
            if x + 0.5 > mid:
                px[x, y] = c
                px[round(2 * mid - 1 - x), y] = c
    return art


def flip(art):
    return art.transpose(Image.FLIP_LEFT_RIGHT)


def px_alpha(cell):
    px = cell.load()
    return [(x, y) for y in range(CELL) for x in range(CELL) if px[x, y][3]]


def spark(cell):
    """A flash on the torch, for a cast: the highest bright pixel on the right."""
    px = cell.load()
    lit = [(x, y) for y in range(CELL) for x in range(CELL) if px[x, y][3] and is_glow(px[x, y])]
    if not lit:
        return cell
    reach = max(x for x, _ in lit)                          # the torch is the farthest out
    x, y = min(((x, y) for x, y in lit if x >= reach - 2), key=lambda p: p[1])
    glow = rgb("FFD75E")
    for dx, dy, a in ((0, -5, 255), (0, -7, 200), (-3, -3, 220), (3, -3, 220), (-5, 0, 150), (5, 0, 150),
                      (0, -3, 255), (-1, -3, 255), (1, -3, 255), (0, -4, 255), (-6, -6, 130), (6, -6, 130)):
        for ox in (0, 1):
            for oy in (0, 1):
                if 0 <= x + dx + ox < CELL and 0 <= y + dy + oy < CELL and not px[x + dx + ox, y + dy + oy][3]:
                    px[x + dx + ox, y + dy + oy] = (*glow, a)
    return cell


def stepped(art, side):
    """The figure with one foot lifted (side 0 the left, 1 the right): for a view with a single
    picture. The hem and boots of that half rise two pixels."""
    out = art.copy()
    px, w, h = art.load(), *art.size
    mid = round(centred(art))
    for y in range(h - 4, h):
        for x in range(w):
            if (x < mid) == (side == 0) and px[x, y][3]:
                out.putpixel((x, y), (0, 0, 0, 0))
    for y in range(h - 4, h):
        for x in range(w):
            if (x < mid) == (side == 0) and px[x, y][3]:
                if y - 2 >= 0:
                    out.putpixel((x, y - 2), px[x, y])
    return out


def lifted(art, side, rise):
    """The figure with one boot raised `rise` pixels, tucked behind the hem (side 0: the left).
    Only the boot moves; the robe stays, so the foot reads as stepping."""
    px, (w, h) = art.load(), art.size
    mid = art.info["anchor"]
    out = art.copy()
    boots = [(x, y) for y in range(h - 4, h) for x in range(w)
             if px[x, y][3] and is_boot(px[x, y]) and abs(x + 0.5 - mid) < 9 and (x + 0.5 < mid) == (side == 0)]
    top = min(y for _, y in boots)
    for x, y in boots:
        out.putpixel((x, y), (0, 0, 0, 0))
    for x, y in boots:
        if y - rise >= 0 and (y - rise) >= top - 1:
            under = px[x, y - rise]
            if not under[3] or is_boot(under):
                out.putpixel((x, y - rise), px[x, y])
    out.info["anchor"] = mid
    return out


def walk(stand):
    """A four picture walk made from one standing figure: contact (one foot forward, the
    other lifted behind), passing (body up a pixel as the legs cross), the other contact, passing."""
    return [(lifted(stand, 1, 2), 0), (lifted(stand, 1, 1), 1), (lifted(stand, 0, 2), 0), (lifted(stand, 0, 1), 1)]


def place(art, bob=0, dx=0):
    cell = Image.new("RGBA", (CELL, CELL))
    across = art.info.get("anchor", centred(art))        # the eyes, or else the middle of the body
    cell.alpha_composite(art, (round(FEET[0] - across) + dx, FEET[1] - art.size[1] - bob))
    return cell


def main():
    pose = Image.open(POSE_SHEET).convert("RGB")
    s = pose.size[0] / 1344
    cols = (450, 598, 745, 895)             # the middle of each column of the sheet
    tops = (22, 142, 262, 382, 500)         # and where each row starts; a figure is up to 120 tall
    at = lambda row, col: figure(pose, (int((cols[col] - 60) * s), int(tops[row] * s),
                                        int((cols[col] + 60) * s), int((tops[row] + 122) * s)))
    walking = Image.open(FRONT_WALK).convert("RGB")
    w = walking.size[0] / 1344
    pink = (255, 0, 255)
    cx = 135                            # the first of the six front views: standing
    front = figure(walking, (int((cx - 106) * w), int(215 * w), int((cx + 106) * w), int(535 * w)),
                   pink, 150, auto=True)
    even_eyes(front)
    px = front.load()                   # the anchor for every walking picture: the middle of the dark face
    dark = [x for y in range(front.size[1] // 2) for x in range(front.size[0]) if px[x, y][3] and is_dark(px[x, y])]
    front.info["anchor"] = sum(dark) / len(dark) + 0.5
    stride = walk(front)
    three = [at(0, 1), at(1, 1), at(2, 1)]          # facing right, torch ahead
    behind = at(4, 1)
    back = [behind, stepped(behind, 0), stepped(behind, 1)]
    views = {
        "S": [(front, 0), stride[0], stride[2]],          # (the game walks through all four)
        "SE": [(a, 0) for a in three],
        "E": [(a, 0) for a in three],
        "NE": [(back[0], 0), (back[1], 1), (back[2], 1)],
        "N": [(back[0], 0), (back[1], 1), (back[2], 1)],
    }
    sheet = Image.new("RGBA", (CELL * len(FRAMES), CELL * len(ROWS)))
    for r, row in enumerate(ROWS):
        for i, name in enumerate(FRAMES):
            step = 1 if name.endswith("walk1") or name == "walk1" else 2 if name.endswith("walk2") or name == "walk2" else 0
            if name in STEPS:
                art, bob = stride[STEPS.index(name)] if row == "S" else views[row][0]
            else:
                art, bob = views[row][step]
            cell = place(art, bob)
            if name.startswith(("cast", "raise", "slam")):
                cell = spark(cell)
            sheet.alpha_composite(cell, (i * CELL, r * CELL))
    layout = ("-- Made by tools/tallow_sheet.py; the layout of the sheet beside it, for charsheet.lua\n"
              "return { cell = 160, origin = { 80, 90 }, body = { 64, 74 }, rows = { %s },\n"
              "         frames = { %s },\n         cycle = { S = { %s } },\n         eyes = {  }, hits = {  }, shows = {  }, holds = {  } }\n"
              % (", ".join('"%s"' % r for r in ROWS), ", ".join('"%s"' % n for n in FRAMES),
                 ", ".join('"%s"' % n for n in STEPS))).replace("\\n", "\n")
    for name in ("starter_wizard_teal", "wizard_teal"):
        sheet.save(os.path.join(ROOT, "sprites", name + "_sheet.png"))
        open(os.path.join(ROOT, "sprites", name + "_sheet.lua"), "w").write(layout)
    tile = Image.new("RGBA", (64, 64))
    tp = Image.new("RGBA", (32, 32))
    tp.alpha_composite(front, (16 - front.size[0] // 2, 31 - front.size[1]))
    for qx, qy in ((0, 0), (32, 0), (0, 32), (32, 32)):
        tile.alpha_composite(tp, (qx, qy))
    for name in ("starter_wizard_teal", "wizard_teal"):
        tile.save(os.path.join(ROOT, "sprites", name + ".png"))
    if "--preview" in sys.argv:
        out = Image.new("RGBA", (5 * 80, 5 * 80), (70, 95, 70, 255))
        for r in range(5):
            for c, name in enumerate(("idle", "walk1", "walk2", "cast1a", "cast1a")):
                i = FRAMES.index(name)
                out.alpha_composite(sheet.crop((i * CELL + 40, r * CELL + 40, i * CELL + 120, r * CELL + 120)), (c * 80, r * 80))
        out.resize((1600, 1600), Image.NEAREST).save(sys.argv[sys.argv.index("--preview") + 1])


main()
