"""The base for every character's sprite sheet: directions, walking, drawing in 3D.

A character file (warrior_sheet.py is the first) makes a subclass of Character with its
body art, skins and attack frames, and calls `run`. Every sheet has the same layout,
which charsheet.lua in the game reads:

  - one row per direction drawn, in the character's `directions` order: DIRECTIONS (S,
    SE, E, NE, N) to face eight ways, or SIXTEEN for the in-between ones too; the game
    mirrors the east-facing rows for the west
  - one CELL x CELL cell per frame: first the frames every character has (MOVES),
    then the character's own (its `attacks`), then each attack again mid-step
    (WALKING), named "<attack>_walk1" and "_walk2"
  - the character's position is ORIGIN in each cell, and the 32x32 body grid's top
    left corner is BODY_AT (so the game can place things, like eyes, by the body art)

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

CELL = 160                  # room for a long weapon at full stretch, held overhead or low
BODY = 32
BODY_AT = (64, 74)          # where the 32x32 body sits in its cell
FEET = (80, 104)            # the point on the ground under the character, in a cell
ORIGIN = (80, 90)           # the cell pixel at the character's position (the body's middle)
DEPTH = 0.5                 # how much a step toward the viewer moves down the screen
# Weapons are drawn without that squash: in the game an attack reaches as far up and
# down the screen as across it, so a blade should look as long facing north as east
FLAT = 1.0
SCALE = 1.5                 # how large the game draws a sheet
LEG_LIFT = 2
HEAD_SIDE = 6               # from the middle of the head to the side of the helmet
HEAD_HEIGHT = 23            # the side of the head, above the ground
HEAD_ROWS = 14              # the rows of a body grid above the neck: the head
# Where a held part goes: behind the body, in front of all of it, or over the body but
# under the head (arms crossing the chest without covering the face)
BEHIND, FRONT, UNDER_HEAD = "behind", "front", "under head"

DIRECTIONS = [("S", 90), ("SE", 45), ("E", 0), ("NE", -45), ("N", -90)]
SIXTEEN = [("S", 90), ("SSE", 67.5), ("SE", 45), ("ESE", 22.5), ("E", 0), ("ENE", -22.5), ("NE", -45),
           ("NNE", -67.5), ("N", -90)]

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


# The eight ways to face, by 45 degree steps clockwise from east: the body art drawn for
# each, and whether it is mirrored
TURNED = [("E", False), ("SE", False), ("S", False), ("SE", True),
          ("E", True), ("NE", True), ("N", False), ("NE", False)]


def turned(facing):
    """The body art (direction, mirrored) for facing `facing` degrees, to the nearest 45."""
    return TURNED[round(facing / 45) % 8]


def mirrored(layer):
    """A cell layer flipped left to right about the body's middle."""
    assert BODY_AT[0] * 2 + BODY == CELL
    return [row[::-1] for row in layer]


def shifted(layer, dx, dy):
    out = blank(len(layer[0]), len(layer))
    h, w = len(layer), len(layer[0])
    for y, row in enumerate(layer):
        for x, p in enumerate(row):
            if p[3] and 0 <= x + dx < w and 0 <= y + dy < h:
                out[y + dy][x + dx] = p
    return out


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


#
# Swipes: effect sheets the game draws over an attack, flat on the ground, turned to the
# aim and scaled to the attack's real reach. Drawn pointing east, sweeping clockwise
# (the game flips them for the other way), in pixels the game draws at SCALE.
#

EFFECT_FRAMES = 4


def _steps(alpha, levels=6):
    """Alpha in a few flat steps, as pixel art fades."""
    return max(0, min(255, int(round(alpha * levels)) * 255 // levels))


def swipe(size, reach, arc, sweep, colors, fade=1.0, thick=0.42, taper=True):
    """A crescent swept from one side of `arc` (degrees) to `sweep` (0 to 1) of the way
    across, its outer rim on `reach` (game pixels): thick and bright at the leading edge,
    thinning back along the tail, with streaks through it. Without `taper` it is an even
    band, as thick and bright all the way across."""
    rim, body, streak = (hexes(c) for c in colors)
    layer = [[CLEAR] * size for _ in range(size)]
    c, radius = size / 2, reach / SCALE
    for y in range(size):
        for x in range(size):
            dx, dy = x + 0.5 - c, y + 0.5 - c
            r = math.hypot(dx, dy)
            if r > radius + 0.5 or sweep <= 0:
                continue
            angle = math.degrees(math.atan2(dy, dx))
            if arc >= 360:
                s = (angle % 360) / 360
            else:
                if abs(angle) > arc / 2:
                    continue
                s = (angle + arc / 2) / arc
            if s > sweep:
                continue
            head = s / sweep if taper else 1.0          # 0 at the tail, 1 at the leading edge
            inner = radius * (1 - thick * (0.2 + 0.8 * head ** 1.5))
            if r < inner:
                continue
            depth = (r - inner) / max(1, radius - inner)  # 0 inside, 1 at the rim
            # the leading edge: a line about a pixel and a half wide, at any radius
            leading = taper and (sweep - s) * math.radians(min(arc, 360)) * r < 1.5
            if r > radius - 1.5 or leading:
                colour, alpha = rim, 1.0
            elif depth > 0.5:
                colour, alpha = body, 0.85
            else:
                if int(r) % 3 == 0:                     # streaks
                    continue
                colour, alpha = streak, 0.6
            alpha *= (0.3 + 0.7 * head) * fade
            if alpha > 0.05:
                layer[y][x] = (*colour, _steps(alpha))
    return layer


def lance(size, reach, colors, fade=1.0):
    """A beam of light straight out along the aim to `reach`."""
    rim, body, _ = (hexes(c) for c in colors)
    layer = [[CLEAR] * size for _ in range(size)]
    c, radius = size / 2, reach / SCALE
    for x in range(int(c + 4), min(size, int(c + radius) + 1)):
        t = (x - c) / radius
        for dy, colour, alpha in ((0, rim, 1.0), (-1, rim, 0.9), (1, body, 0.8), (-2, body, 0.5), (2, body, 0.4)):
            y = int(c) + dy
            a = alpha * fade * (0.4 + 0.6 * t)
            if a > 0.05:
                layer[y][x] = (*colour, _steps(a))
    return layer


def ring_wave(size, reach, arc, at, colors, fade=1.0, width=7):
    """A band across `arc` with its outer edge at `at` of the way out to `reach`."""
    rim, body, streak = (hexes(c) for c in colors)
    layer = [[CLEAR] * size for _ in range(size)]
    c, outer = size / 2, reach / SCALE * at
    for y in range(size):
        for x in range(size):
            dx, dy = x + 0.5 - c, y + 0.5 - c
            r = math.hypot(dx, dy)
            if r > outer + 0.5 or r < outer - width:
                continue
            if abs(math.degrees(math.atan2(dy, dx))) > arc / 2:
                continue
            depth = (r - (outer - width)) / width
            colour, alpha = (rim, 1.0) if r > outer - 1.5 else (body, 0.8) if depth > 0.45 else (streak, 0.5)
            layer[y][x] = (*colour, _steps(alpha * fade))
    return layer


def merge(*layers):
    out = [row[:] for row in layers[0]]
    for layer in layers[1:]:
        for y, row in enumerate(layer):
            for x, p in enumerate(row):
                if p[3] > out[y][x][3]:
                    out[y][x] = p
    return out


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
    attacks    [(name, pose, smear[, body])]: the character's own frames after MOVES.
               body moves the character into the attack, in pixels unless said:
               twist (degrees, by 45: the torso turned toward its right hand, drawn with
               that direction's art), lean (the upper body bent the way it faces), lunge
               (the whole character stepped forward), dip (the upper body lowered)
               and jump (the whole character up off the ground)
    rest       the pose held while standing and walking
    hits       {attack frame: (arc in degrees, reach in game pixels)}: where the attack
               really hits, copied from the class's module, only to draw it on previews
    effects(skin) -> {name: [(row name, reach in game pixels, [EFFECT_FRAMES layers])]}:
               swipe sheets written as sprites/<skin>_<name>.png; see `swipe`
    shows      {attack frame: (effect, row, frame, flip)}: which effect frame goes with
               an attack frame, only for previews (the class's module decides in game)
    holds      {attack frame: seconds}: how long the class's module shows a frame, for
               previews, where it is longer than the rest
    eyes       {direction: [(x, y)]}: the middle of each eye in the body grid, for effects
               like glowing eyes; a skin's `eyes` replaces it
    skin keys  colors, face (rows painted over the body, with their colors), bare_head
               (no helmet: `face` draws the whole head), horns, wings, halo, eyes, still
               (also write the skin's picture, see `still`)
    held(facing, pose, skin)   -> (layer, place) for what is in hand, or a list of them
               for parts that go different places (a blade behind, hands in front), or
               None. place is FRONT, BEHIND or UNDER_HEAD (True and False for the first two)
    swept(facing, before, after) -> layer streaking behind a frame with `smear`, or None;
               before and after are (pose, twist): the torso may turn between them
    retag(direction, x, y, letter) -> the letter to color it as, to split one color
               into parts a skin can color apart
    """

    directions = DIRECTIONS     # which way each row faces (see SIXTEEN)
    head_rows = HEAD_ROWS       # how many rows of a body grid are the head
    bodies = {}
    colors = {}
    skins = {}
    attacks = []
    rest = None
    hits = {}
    shows = {}
    holds = {}
    eyes = {}

    def still(self, skin):
        """The skin's one picture (64x64: the same 32x32 frame four times), for the skin
        screen and anywhere the game draws it without a sheet. Written for skins with
        `still`, so a hand-drawn one is never overwritten."""
        frame = self.body_grid("S", skin)
        row = [[p or CLEAR for p in r] * 2 for r in frame]
        return BODY * 2, BODY * 2, row + [r[:] for r in row]

    def effects(self, skin):
        return {}

    def held(self, facing, pose, skin):
        return None

    def swept(self, facing, before, after):
        return None

    def retag(self, direction, x, y, letter):
        return letter

    def palette(self, skin):
        return dict(self.colors, **skin.get("colors", {}))

    def frames(self):
        """Every frame: (name, legs, pose, smear_from, body) where smear_from is the
        (pose, twist) a streak runs from (the attack frame before), or None, and body
        how the character moves into it (see `attacks`)"""
        out = [(name, legs, self.rest, None, {}) for name, legs in MOVES]
        attacks, before = [], (self.rest, 0)
        for name, pose, streak, *body in self.attacks:
            body = body[0] if body else {}
            attacks.append((name, pose, before if streak else None, body))
            before = (pose, body.get("twist", 0))
        out += [(name, 0, pose, start, body) for name, pose, start, body in attacks]
        out += [(name + "_" + step, legs, pose, start, body) for step, legs in WALKING
                for name, pose, start, body in attacks]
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
        if skin.get("bare_head"):       # the skin draws its own head (in `face`) instead
            for y in range(self.head_rows):
                grid[y] = [None] * BODY
        face = skin.get("face")
        if face and direction in face:
            for y, row in face[direction].items():
                for x, ch in enumerate(row):
                    if ch != ".":
                        grid[y][x] = opaque(face["colors"][ch])
        return grid

    def body_layers(self, direction, legs, skin):
        """The head, the body between the neck and the hip, and the legs (lifted for a
        step), each a layer."""
        spec = self.bodies[direction]
        head, top, bottom = blank(), blank(), blank()
        ox, oy = BODY_AT
        for y, row in enumerate(self.body_grid(direction, skin)):
            for x, colour in enumerate(row):
                if not colour:
                    continue
                if y < self.head_rows:
                    head[oy + y][ox + x] = colour
                elif y < spec["hip"]:
                    top[oy + y][ox + x] = colour
                else:
                    lift = 0
                    if (legs == 1 and x < spec["split"]) or (legs == 2 and x >= spec["split"]):
                        lift = LEG_LIFT
                    bottom[oy + y - lift][ox + x] = colour
        return head, top, bottom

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

    def frame(self, direction, facing, legs, pose, previous, skin, around, body=None):
        body = body or {}
        twist = body.get("twist", 0)
        torso = facing + twist
        look, flip = turned(torso) if twist else (direction, False)
        head, top, bottom = self.body_layers(look, legs, skin)
        if flip:
            head, top, bottom = mirrored(head), mirrored(top), mirrored(bottom)
        if twist:
            around = self.extras(torso, skin)
        # what's in hand turns with the torso, still pointing the same way
        held = self.held(torso, (pose[0] - twist,) + tuple(pose[1:]), skin) or []
        held = [held] if isinstance(held, tuple) else held
        # True and False from `held` mean in front and behind
        held = [(layer, FRONT if place is True else BEHIND if place is False else place)
                for layer, place in held]
        streak = self.swept(facing, previous, (pose, twist)) if previous else None

        # moving into the attack: the whole character steps forward, the upper body
        # bends forward from the hips (more at the head) and drops
        fx, fy = math.cos(math.radians(facing)), math.sin(math.radians(facing)) * DEPTH
        lunge, lean, dip = body.get("lunge", 0), body.get("lean", 0), body.get("dip", 0)
        if lunge or lean or dip:
            hip = BODY_AT[1] + self.bodies[look]["hip"]
            neck = BODY_AT[1] + self.head_rows

            def moved(layer, bend):
                return shifted(layer, round(fx * (lunge + lean * bend)),
                               round(fy * (lunge + lean * bend)) + (dip if bend else 0))
            bent = blank()
            for y, row in enumerate(top):
                bend = max(0, min(1, (hip - y) / (hip - neck)))
                dx, dy = round(fx * (lunge + lean * bend)), round(fy * (lunge + lean * bend)) + dip
                for x, p in enumerate(row):
                    if p[3] and 0 <= x + dx < CELL and 0 <= y + dy < CELL:
                        bent[y + dy][x + dx] = p
            top, head, bottom = bent, moved(head, 1), moved(bottom, 0)
            # the arms come from the shoulders, most of the way up the bend
            held = [(moved(layer, 0.8), place) for layer, place in held]
            around = [(moved(layer, 1), depth) for layer, depth in around]
            streak = streak and moved(streak, 0.8)

        cell = blank()
        if streak:
            over(cell, streak)
        for layer, depth in around:
            if depth <= 1:
                over(cell, layer)
        for place in (BEHIND, None, UNDER_HEAD, "head", FRONT):
            if place is None:
                over(cell, bottom)      # legs first, so a lifted one tucks behind the body
                over(cell, top)
            elif place == "head":
                over(cell, head)
                for layer, depth in around:
                    if depth > 1:
                        over(cell, layer)
            else:
                for layer, where in held:
                    if where == place:
                        over(cell, layer)
        jump = body.get("jump", 0)
        return shifted(cell, 0, -jump) if jump else cell

    def build(self, skin):
        frames = self.frames()
        width, height = CELL * len(frames), CELL * len(self.directions)
        sheet = blank(width, height)
        for row, (direction, facing) in enumerate(self.directions):
            around = self.extras(facing, skin)
            for col, (name, legs, pose, start, body) in enumerate(frames):
                cell = self.frame(direction, facing, legs, pose, start, skin, around, body)
                for y in range(CELL):
                    sheet[row * CELL + y][col * CELL:(col + 1) * CELL] = cell[y]
        return width, height, sheet

    def layout(self, skin):
        """sprites/<name>_sheet.lua: what charsheet.lua needs to read the sheet."""
        names = ", ".join('"%s"' % name for name, *_ in self.frames())
        rows = ", ".join('"%s"' % d for d, _ in self.directions)
        hits = ", ".join("%s = { %g, %g }" % (name, arc, reach) for name, (arc, reach) in self.hits.items())
        shows = ", ".join('%s = { "%s", "%s", %d, %d }' % (name, *show) for name, show in self.shows.items())
        holds = ", ".join("%s = %g" % (name, secs) for name, secs in self.holds.items())
        eyes = ", ".join("%s = { %s }" % (d, ", ".join("{ %g, %g }" % e for e in spots))
                         for d, spots in skin.get("eyes", self.eyes).items())
        return ("-- Made by tools/%s; the layout of the sheet beside it, for charsheet.lua\n"
                "return { cell = %d, origin = { %d, %d }, body = { %d, %d }, rows = { %s },\n"
                "         frames = { %s },\n"
                "         -- the middle of each eye in the body art, for each row that shows the face\n"
                "         eyes = { %s },\n"
                "         -- for previews only (tools/sheet_gif.py): where attacks hit (arc, reach)\n"
                "         -- and the effect frame shown with each (effect, row, frame, flip)\n"
                "         hits = { %s },\n"
                "         shows = { %s },\n"
                "         holds = { %s } }\n"
                % (os.path.basename(sys.argv[0]), CELL, ORIGIN[0], ORIGIN[1], BODY_AT[0], BODY_AT[1], rows, names,
                   eyes, hits, shows, holds))

    def run(self):
        """Writes sprites/<name>_sheet.png and its layout for every skin.
        `--preview DIR` also writes enlarged copies to DIR."""
        root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
        preview = sys.argv[sys.argv.index("--preview") + 1] if "--preview" in sys.argv else None
        for name, skin in self.skins.items():
            width, height, sheet = self.build(skin)
            png.write(os.path.join(root, "sprites", name + "_sheet.png"), width, height, sheet)
            with open(os.path.join(root, "sprites", name + "_sheet.lua"), "w") as f:
                f.write(self.layout(skin))
            if skin.get("still"):
                png.write(os.path.join(root, "sprites", name + ".png"), *self.still(skin))
            if preview:
                out = os.path.join(preview, name + "_sheet_preview.png")
                png.write(out, *png.scaled(width, height, sheet, 4, background=(70, 90, 70, 255)))
                print("preview:", out)
            for effect, rows in self.effects(skin).items():
                self.write_effect(root, name + "_" + effect, rows)
        print("frames:", " ".join(name for name, *_ in self.frames()))

    def write_effect(self, root, name, rows):
        """An effect sheet: a row of EFFECT_FRAMES square cells for each kind, centred
        on the character, and its layout for charsheet.lua."""
        size = len(rows[0][2][0])
        sheet = blank(size * EFFECT_FRAMES, size * len(rows))
        for r, (_, _, frames) in enumerate(rows):
            for f, layer in enumerate(frames):
                for y in range(size):
                    sheet[r * size + y][f * size:(f + 1) * size] = layer[y]
        png.write(os.path.join(root, "sprites", name + ".png"), size * EFFECT_FRAMES, size * len(rows), sheet)
        with open(os.path.join(root, "sprites", name + ".lua"), "w") as f:
            f.write("-- Made by tools/%s; the layout of the effect sheet beside it, for charsheet.lua\n"
                    "return { cell = %d, origin = { %g, %g }, frames = %d,\n"
                    "         rows = { %s },\n"
                    "         reach = { %s } }     -- game pixels each row is drawn for\n"
                    % (os.path.basename(sys.argv[0]), size, size / 2, size / 2, EFFECT_FRAMES,
                       ", ".join('"%s"' % row for row, _, _ in rows),
                       ", ".join("%s = %g" % (row, reach) for row, reach, _ in rows)))
