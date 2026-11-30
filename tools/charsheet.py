"""The base for every character's sprite sheet: directions, walking, drawing in 3D.

A character file (warrior_sheet.py is the first) makes a subclass of Character with its
body art, skins and attack frames, and calls `run`. Every sheet has the same layout,
which charsheet.lua in the game reads:

  - one row per direction drawn, in DIRECTIONS order (S, SE, E, NE, N); the game
    mirrors the east-facing rows for the west
  - one CELL x CELL cell per frame: first the frames every character has (MOVES),
    then the character's own (its `attacks`), then each attack again mid-step
    (WALKING), named "<attack>_walk1" and "_walk2"
  - the character's position is ORIGIN in each cell

Bodies are drawn by hand as 32x32 grids of palette letters, without anything held in
the hand. Whatever is held (a sword, a staff, a bow), and horns, wings or a halo, is
placed in 3D and drawn for each direction, so all directions move the same way and
anything pointing away from the viewer goes behind the body.

In 3D, x is east, y south (toward the viewer) and z up, from the point on the ground
under the character.
"""

import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import png  # noqa: E402

CELL = 80                   # room for a long weapon at full stretch
BODY = 32
BODY_AT = (24, 30)          # where the 32x32 body sits in its cell
FEET = (40, 60)             # the point on the ground under the character, in a cell
ORIGIN = (40, 46)           # the cell pixel at the character's position (the body's middle)
DEPTH = 0.5                 # how much a step toward the viewer moves down the screen
# Weapons are drawn without that squash: in the game an attack reaches as far up and
# down the screen as across it, so a blade should look as long facing north as east
FLAT = 1.0
SCALE = 1.5                 # how large the game draws a sheet
LEG_LIFT = 2
HEAD_SIDE = 6               # from the middle of the head to the side of the helmet
HEAD_HEIGHT = 23            # the side of the head, above the ground

DIRECTIONS = [("S", 90), ("SE", 45), ("E", 0), ("NE", -45), ("N", -90)]

# The frames every character has, first on every row: (name, legs) where legs is 0
# standing or 1/2 for a step
MOVES = [("idle", 0), ("walk1", 1), ("walk2", 2)]
# Every attack frame also comes walking, after all the others: "<attack>_walk1" and
# "<attack>_walk2", so a character can attack on the move
WALKING = [("walk1", 1), ("walk2", 2)]

CLEAR = (0, 0, 0, 0)
OUTLINE = "1e1a28"


def hexes(text):
    return tuple(int(text[i:i + 2], 16) for i in (0, 2, 4))


def opaque(colour):
    return (*hexes(colour), 255)


INK = opaque(OUTLINE)


#
# Layers: a cell-sized grid of RGBA
#

def blank(w=CELL, h=CELL):
    return [[CLEAR] * w for _ in range(h)]


def solid(p):
    return p[3] > 0


def over(dest, src):
    for y in range(CELL):
        for x in range(CELL):
            if solid(src[y][x]):
                dest[y][x] = src[y][x]


def stamp(layer, x, y, colour, size=1):
    for dy in range(size):
        for dx in range(size):
            px, py = int(math.floor(x)) + dx, int(math.floor(y)) + dy
            if 0 <= px < CELL and 0 <= py < CELL:
                layer[py][px] = colour


def line(layer, a, b, colour, size=1):
    steps = max(1, int(math.ceil(max(abs(b[0] - a[0]), abs(b[1] - a[1])) * 2)))
    for i in range(steps + 1):
        t = i / steps
        stamp(layer, a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, colour, size)


def outline(layer):
    """The layer with a one pixel outline round everything fully opaque in it."""
    out = [row[:] for row in layer]
    for y in range(CELL):
        for x in range(CELL):
            if solid(layer[y][x]):
                continue
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                nx, ny = x + dx, y + dy
                if 0 <= nx < CELL and 0 <= ny < CELL and layer[ny][nx][3] == 255:
                    out[y][x] = INK
                    break
    return out


#
# 3D
#

def project(x, y, z, depth=DEPTH):
    return FEET[0] + x, FEET[1] + y * depth - z


def direction(facing, turn, elevation):
    """A unit vector `turn` degrees from where the character faces (positive toward its
    right hand) and `elevation` degrees above level."""
    a, e = math.radians(facing + turn), math.radians(elevation)
    return math.cos(e) * math.cos(a), math.cos(e) * math.sin(a), math.sin(e)


def body_point(facing, side, forward, z):
    """A point on the character: `side` toward its right hand, `forward` the way it faces."""
    a, r = math.radians(facing), math.radians(facing + 90)
    return (side * math.cos(r) + forward * math.cos(a),
            side * math.sin(r) + forward * math.sin(a), z)


#
# Things on the head, for any character's skins
#

def horn(facing, side, colors):
    """One horn: out from the side of the head, curving up. Returns (layer, depth)."""
    layer = blank()
    light, mid, dark = (opaque(c) for c in colors)
    steps, depth = 24, 0
    for i in range(steps + 1):
        t = i / steps
        p = body_point(facing, side * (HEAD_SIDE - 1 + 5 * t ** 0.7), t, HEAD_HEIGHT + 1 + 10 * t ** 1.8)
        depth += p[1] / (steps + 1)
        colour = dark if t < 0.35 else mid if t < 0.7 else light
        x, y = project(*p)
        stamp(layer, x - (0.5 if t < 0.6 else 0), y - (0.5 if t < 0.6 else 0), colour, 2 if t < 0.6 else 1)
    return outline(layer), depth


def wing(facing, side, colors):
    """One wing: a fan of feathers swept up and back from the side of the head."""
    layer = blank()
    light, mid, dark = (opaque(c) for c in colors)
    base = (side * (HEAD_SIDE - 1), -1, HEAD_HEIGHT - 1)
    upper = (side * (HEAD_SIDE + 6), -3, HEAD_HEIGHT + 11)
    lower = (side * (HEAD_SIDE + 6), -3, HEAD_HEIGHT + 4)
    depth = 0
    for i in range(21):
        t = i / 20
        for j in range(9):
            u = j / 8
            if u > t + 0.15:        # narrow at the root
                continue
            q = [base[k] + (lower[k] + (upper[k] - lower[k]) * u - base[k]) * t for k in range(3)]
            p = body_point(facing, q[0], q[1], q[2])
            depth += p[1] / 189
            colour = light if u > 0.6 else mid if u > 0.25 else dark
            stamp(layer, *project(*p), colour)
    return outline(layer), depth


def halo(facing, colors):
    layer = blank()
    light, dark = (opaque(c) for c in colors)
    for i in range(48):
        a = 2 * math.pi * i / 48
        x, y = 4.5 * math.cos(a), 4.5 * math.sin(a)
        stamp(layer, *project(x, y, HEAD_HEIGHT + 10), light if y > -1 else dark)
    return outline(layer), 99      # always in front: it floats above the head


#
# The character
#

class Character:
    """Override these for a character:

    bodies     {direction: dict(hip=, split=, rows=[32 strings of palette letters])}
    colors     {letter: "rrggbb"} for the first (default) skin
    skins      {sheet name: dict(colors={...}, face=..., horns=..., wings=..., halo=...)}
    attacks    [(name, pose, smear)]: the character's own frames after MOVES
    rest       the pose held while standing and walking
    hits       {attack frame: (arc in degrees, reach in game pixels)}: where the attack
               really hits, copied from the class's module, only to draw it on previews
    held(facing, pose, skin)   -> (layer, in front of the body?) for what is in hand, or None
    swept(facing, before, after) -> layer streaking behind a frame with `smear`, or None
    retag(direction, x, y, letter) -> the letter to color it as, to split one color
               into parts a skin can color apart
    """

    bodies = {}
    colors = {}
    skins = {}
    attacks = []
    rest = None
    hits = {}

    def held(self, facing, pose, skin):
        return None

    def swept(self, facing, before, after):
        return None

    def retag(self, direction, x, y, letter):
        return letter

    def palette(self, skin):
        return dict(self.colors, **skin.get("colors", {}))

    def frames(self):
        """Every frame: (name, legs, pose, smear_from) where smear_from is the pose a
        streak runs from (the attack frame before), or None"""
        out = [(name, legs, self.rest, None) for name, legs in MOVES]
        attacks, before = [], self.rest
        for name, pose, streak in self.attacks:
            attacks.append((name, pose, before if streak else None))
            before = pose
        out += [(name, 0, pose, start) for name, pose, start in attacks]
        out += [(name + "_" + step, legs, pose, start) for step, legs in WALKING
                for name, pose, start in attacks]
        return out

    # The body

    def tags(self, direction, skin):
        """The body's letters after `retag`, None where clear. Skins may change it here."""
        rows = self.bodies[direction]["rows"]
        assert len(rows) == BODY and all(len(r) == BODY for r in rows), direction
        return [[None if ch == "." else self.retag(direction, x, y, ch) for x, ch in enumerate(row)]
                for y, row in enumerate(rows)]

    def body_grid(self, direction, skin):
        """The body as rows of colors (None where clear), in the skin's look, face and all."""
        colors = self.palette(skin)
        grid = [[opaque(colors[t]) if t else None for t in row] for row in self.tags(direction, skin)]
        face = skin.get("face")
        if face and direction in face:
            for y, row in face[direction].items():
                for x, ch in enumerate(row):
                    if ch != ".":
                        grid[y][x] = opaque(face["colors"][ch])
        return grid

    def body_layers(self, direction, legs, skin):
        """The body above the hip, and the legs (lifted for a step), each a layer."""
        spec = self.bodies[direction]
        top, bottom = blank(), blank()
        ox, oy = BODY_AT
        for y, row in enumerate(self.body_grid(direction, skin)):
            for x, colour in enumerate(row):
                if not colour:
                    continue
                if y < spec["hip"]:
                    top[oy + y][ox + x] = colour
                else:
                    lift = 0
                    if (legs == 1 and x < spec["split"]) or (legs == 2 and x >= spec["split"]):
                        lift = LEG_LIFT
                    bottom[oy + y - lift][ox + x] = colour
        return top, bottom

    def extras(self, facing, skin):
        """The skin's horns, wings and halo, as (layer, depth) each."""
        out = []
        for side in (1, -1):
            if "horns" in skin:
                out.append(horn(facing, side, skin["horns"]))
            if "wings" in skin:
                out.append(wing(facing, side, skin["wings"]))
        if "halo" in skin:
            out.append(halo(facing, skin["halo"]))
        return out

    # The sheet

    def frame(self, direction, facing, legs, pose, previous, skin, around):
        cell = blank()
        top, bottom = self.body_layers(direction, legs, skin)
        weapon, in_front = self.held(facing, pose, skin) or (None, True)
        if previous:
            streak = self.swept(facing, previous, pose)
            if streak:
                over(cell, streak)
        for layer, depth in around:
            if depth <= 1:
                over(cell, layer)
        if weapon and not in_front:
            over(cell, weapon)
        over(cell, bottom)      # legs first, so a lifted one tucks behind the body
        over(cell, top)
        for layer, depth in around:
            if depth > 1:
                over(cell, layer)
        if weapon and in_front:
            over(cell, weapon)
        return cell

    def build(self, skin):
        frames = self.frames()
        width, height = CELL * len(frames), CELL * len(DIRECTIONS)
        sheet = blank(width, height)
        for row, (direction, facing) in enumerate(DIRECTIONS):
            around = self.extras(facing, skin)
            for col, (name, legs, pose, start) in enumerate(frames):
                cell = self.frame(direction, facing, legs, pose, start, skin, around)
                for y in range(CELL):
                    sheet[row * CELL + y][col * CELL:(col + 1) * CELL] = cell[y]
        return width, height, sheet

    def layout(self):
        """sprites/<name>_sheet.lua: what charsheet.lua needs to read the sheet."""
        names = ", ".join('"%s"' % name for name, *_ in self.frames())
        rows = ", ".join('"%s"' % d for d, _ in DIRECTIONS)
        hits = ", ".join("%s = { %g, %g }" % (name, arc, reach) for name, (arc, reach) in self.hits.items())
        return ("-- Made by tools/%s; the layout of the sheet beside it, for charsheet.lua\n"
                "return { cell = %d, origin = { %d, %d }, rows = { %s },\n"
                "         frames = { %s },\n"
                "         -- for previews only (tools/sheet_gif.py --hits): arc, reach\n"
                "         hits = { %s } }\n"
                % (os.path.basename(sys.argv[0]), CELL, ORIGIN[0], ORIGIN[1], rows, names, hits))

    def run(self):
        """Writes sprites/<name>_sheet.png and its layout for every skin.
        `--preview DIR` also writes enlarged copies to DIR."""
        root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
        preview = sys.argv[sys.argv.index("--preview") + 1] if "--preview" in sys.argv else None
        for name, skin in self.skins.items():
            width, height, sheet = self.build(skin)
            png.write(os.path.join(root, "sprites", name + "_sheet.png"), width, height, sheet)
            with open(os.path.join(root, "sprites", name + "_sheet.lua"), "w") as f:
                f.write(self.layout())
            if preview:
                out = os.path.join(preview, name + "_sheet_preview.png")
                png.write(out, *png.scaled(width, height, sheet, 4, background=(70, 90, 70, 255)))
                print("preview:", out)
        print("frames:", " ".join(name for name, *_ in self.frames()))
