"""Builds sprites/warrior_sheet.png: the Warrior with the sword in hand, in every direction.

    python3 tools/warrior_sheet.py            # writes the sheet
    python3 tools/warrior_sheet.py --preview  # also writes an enlarged copy to look at

The sheet has one row per direction the art is drawn for (S, SE, E, NE, N; the game
mirrors the east-facing rows for the west) and one 64x64 cell per frame (see FRAMES).

The body is drawn by hand below, without the sword arm. The arm and sword are drawn by
this script from a pose (where the blade points, relative to where the Warrior faces),
so every direction swings the same way and the blade goes behind the body when it
points away from the viewer.
"""

import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import png  # noqa: E402

CELL = 64
BODY = 32
BODY_AT = (16, 20)          # where the 32x32 body sits in its cell
FEET = (32, 50)             # the point on the ground under the Warrior, in a cell
DEPTH = 0.5                 # how much a step toward the viewer moves down the screen
SHOULDER_HEIGHT = 15
SHOULDER_OUT = 6
ARM = 6                     # shoulder to hand
BLADE = 16
GRIP = 3
LEG_LIFT = 2

PALETTE = {
    "A": (0x1e, 0x1a, 0x28),    # outline
    "B": (0xe2, 0x54, 0x4a), "D": (0xb0, 0x2b, 0x30), "C": (0x70, 0x16, 0x1f),   # reds
    "E": (0xe6, 0xed, 0xf7), "G": (0xa3, 0xb1, 0xc7), "F": (0x5f, 0x6b, 0x85),   # steel
    "H": (0xff, 0xe5, 0x8a), "I": (0xe6, 0xb2, 0x2e), "K": (0xa9, 0x78, 0x1a),   # gold
    "J": (0xff, 0xd9, 0xa0),    # eyes
    "L": (0x8a, 0x5a, 0x36), "M": (0x67, 0x40, 0x24), "N": (0x45, 0x2a, 0x17),   # leather
    "O": (0xf0, 0xc4, 0x9a),    # hand
    "P": (0x8d, 0x9a, 0xb3), "Q": (0x6b, 0x77, 0x90), "R": (0x48, 0x52, 0x6a),   # greaves
    "W": (0xff, 0xff, 0xff),    # blade shine
}

# The body without the sword arm. `hip` is the first row of legs, `split` the column
# between them, for the walk.
BODIES = {
    "S": dict(hip=24, split=16, rows=[
        "................................",
        "................AAAAAA..........",
        ".............AAABBBCCCAA........",
        "............ABBBDDDDDCCCA.......",
        ".............AAAAAADDDCCCA......",
        "...........AAEEEFFFAABCCCA......",
        "..........AEEEGGGGFFFACCCA......",
        ".........AEEEGGGGGGFFFACCA......",
        ".........AEEEGGGGGGFFFAAA.......",
        ".........AHHHHIIIIIIIIA.........",
        ".........AEEEGGGGGGFFFA.........",
        ".........AEEAJAAAAJAFFA.........",
        ".........AEEEGGAAGGFFFA.........",
        ".........AEEFGGAAGGFFFA.........",
        "..........AEEEGGGGFFFA.AAA......",
        ".........AEAAAAAAAAAAFAEEFA.....",
        ".........AEEGGGGGGGFFFAEEFA.....",
        ".........AEEBBDHHDCCFFAHHKA.....",
        ".........AEEBBIIIICCFFAEGFA.....",
        ".........AEEBBDIIDCCFFALMNA.....",
        ".........AEEBBDIIDCCFFAAOOA.....",
        ".........ALLMMMHHMMNNNA.AA......",
        ".......AAAEFBBDDDDCCEFAAA.......",
        "......ABBAEFBBDDDDCCEFACCA......",
        "......ABBDAAAAAAAAAAAACCCA......",
        "......ABBDAPQQRAAPQQRACCCA......",
        ".....ABBDDAHIIKAAHIIKADCCCA.....",
        ".....ABBDDAEGGFAAEGGFADCCCA.....",
        "......AAAAAEGGFAAEGGFAAAAA......",
        ".........AEGGGFAAEGGGFA.........",
        "..........AAAAA..AAAAA..........",
        "................................",
    ]),
    "SE": dict(hip=24, split=16, rows=[
        "................................",
        "...............AAAAAA...........",
        "............AAABBBCCCAA.........",
        "...........ABBBDDDDDCCCA........",
        "............AAAAAADDDCCCA.......",
        "..........AAEEEGFFFAABCCA.......",
        ".........AEEEGGGGGFFFACCA.......",
        ".........AEEGGGGGGGFFFACA.......",
        ".........AEEGGGGGGGGFFAAA.......",
        ".........AHHHHHIIIIIIIA.........",
        ".........AEEGGGGGGGGFFA.........",
        ".........AEEGGAJAAAAJAA.........",
        ".........AEEGGGGGAAGGFA.........",
        ".........AEEFGGGGAAGGFA.........",
        "..........AEEGGGGGGGFA.AA.......",
        ".........AEAAAAAAAAAAAAEFA......",
        ".........AEEGGGGGGGGFFAEFA......",
        ".........AEEBBBDHHDCCFAHKA......",
        ".........AEEBBBIIIICCFAGFA......",
        ".........AEEBBBDIIDCCFAMNA......",
        ".........AEEBBBDIIDCCFAAOA......",
        ".........ALLMMMMHHMMNNA.A.......",
        ".......AAAEFBBBDDDDCCFAA........",
        "......ABBAEFBBBDDDDCCFACA.......",
        "......ABBDAAAAAAAAAAAACCA.......",
        "......ABBDA.APQQRAPQQRACA.......",
        ".....ABBDDA.AHIIKAHIIKADCA......",
        ".....ABBDDA.AEGGFAEGGFADCA......",
        "......AAAAA.AEGGFAEGGFAAA.......",
        "...........AEGGGFAEGGGGFA.......",
        "............AAAAA.AAAAAA........",
        "................................",
    ]),
    "E": dict(hip=24, split=16, rows=[
        "................................",
        "...........AAAAA................",
        ".........AABBBBBAA..............",
        "........ABBDDDDDCCA.............",
        ".......ABDDAAAAAADCA............",
        ".......ACDAEEEGGGAACA...........",
        ".......ACAEEEGGGGGFAA...........",
        "........AEEEGGGGGGFFA...........",
        "........AEEGGGGGGGGFFA..........",
        "........AHHHHIIIIIIIIA..........",
        "........AEEGGGGGGGGGFA..........",
        "........AEEGGGGAAAAJAA..........",
        "........AEEEGGGGGGGFFA..........",
        ".........AEEGGGGGGGFA...........",
        ".........AAAAAAAAAAAA...........",
        "......AAAEEGGGGGGGFFA...........",
        ".....ACCAEEGGGGGGGFFA...........",
        ".....ACDAEEBBBBDDDCFA...........",
        ".....ACDAEEBBBDDDDCFA...........",
        ".....ACDAEEBBBDDDDCFA...........",
        ".....ACDAEEBBBDDDDCFA...........",
        ".....ACDALLMMMMHMNNNA...........",
        "....ACDDAEFBBBDDDCEFA...........",
        "....ACDDAEFBBBDDDCEFA...........",
        "....ACCDAAAAAAAAAAAAA...........",
        "....ACCDDA.APQQRAPQQRA..........",
        "....ACCCDA.AHIIKAHIIKA..........",
        ".....AAAAA.AEGGFAEGGFA..........",
        "...........AEGGFAEGGFA..........",
        "...........AEGGGGFAEGGGGA.......",
        "...........AAAAAAAAAAAAAA.......",
        "................................",
    ]),
    "NE": dict(hip=25, split=16, rows=[
        "................................",
        ".............AAAA...............",
        "............ABBBCA..............",
        "............ABDDCA..............",
        "..........AAABDDCAAA............",
        ".........AEEABDDCAFFA...........",
        ".........AEGABDDCAGFFA..........",
        ".........AEGGABDCAGGFFA.........",
        ".........AEGGGACAGGGGFA.........",
        ".........AHHHIIIIIIIIIA.........",
        ".........AEEGGGGGGGFFFA.........",
        ".........AEEGGGGGGGFFAA.........",
        ".........AEEGGGGGGGFFFA.........",
        "..........AEGGGGGGGFFA..........",
        "......AAA.AAAAAAAAAAAA..........",
        ".....AEEFAABBBBBDDDDCA..........",
        ".....AEEFABBBBBDDDDDCA..........",
        ".....AHHKABBBBDDDDDDCA..........",
        ".....AEGFABBBDDDDDDDCA..........",
        ".....ALMNABBBDDDDDDCCA..........",
        ".....AOOAABBDDDDDDDCCA..........",
        "......AA.ABBDDDDDDDCCA..........",
        ".......AAABBDDDDDDDCCAA.........",
        "........ABBDDDDDDDDCCCA.........",
        "........ABDDDDDDDDCCCCA.........",
        "........AAAAAAAAAAAAAAA.........",
        "...........AEGGFAEGGFA..........",
        "...........AEGGFAEGGFA..........",
        "...........AEGGFAEGGFA..........",
        "..........AEGGGFAEGGGFA.........",
        "...........AAAAA.AAAAA..........",
        "................................",
    ]),
    "N": dict(hip=25, split=16, rows=[
        "................................",
        "..............AAAA..............",
        ".............ABBBCA.............",
        ".............ABDDCA.............",
        "...........AAABDDCAAA...........",
        "..........AEEABDDCAFFA..........",
        ".........AEEGABDDCAGFFA.........",
        ".........AEEGGABDCAGGFA.........",
        ".........AEEGGGACAGGGFA.........",
        ".........AHHHHIIIIIIIIA.........",
        ".........AEEEGGGGGGFFFA.........",
        ".........AEEEGGGGGGFFFA.........",
        ".........AEEEGGGGGGFFFA.........",
        "..........AEEGGGGGGFFA..........",
        "......AAA.AAAAAAAAAAAA..........",
        ".....AEEFAABBBBBDDDDCA..........",
        ".....AEEFABBBBBDDDDDCA..........",
        ".....AHHKABBBBDDDDDDCA..........",
        ".....AEGFABBBDDDDDDDCA..........",
        ".....ALMNABBBDDDDDDCCA..........",
        ".....AOOAABBDDDDDDDCCA..........",
        "......AA.ABBDDDDDDDCCA..........",
        ".......AAABBDDDDDDDCCAA.........",
        "........ABBDDDDDDDDCCCA.........",
        "........ABDDDDDDDDCCCCA.........",
        "........AAAAAAAAAAAAAAA.........",
        "..........AEGGFAAEGGFA..........",
        "..........AEGGFAAEGGFA..........",
        "..........AEGGFAAEGGFA..........",
        ".........AEGGGFAAEGGGFA.........",
        "..........AAAAA..AAAAA..........",
        "................................",
    ]),
}

DIRECTIONS = [("S", 90), ("SE", 45), ("E", 0), ("NE", -45), ("N", -90)]

# Each frame: (name, legs, pose) where legs is 0 standing or 1/2 for a step, and pose is
# (turn, elevation) in degrees: turn is where the blade points from where the Warrior
# faces (positive toward its sword hand), elevation how far above level. `smear` frames
# trail a streak from the previous frame's blade.
REST = (35, 55)
FRAMES = [
    ("idle", 0, REST, False),
    ("walk1", 1, REST, False),
    ("walk2", 2, REST, False),
    # first swing: forehand, from the sword side across
    ("swing1a", 0, (105, 15), False),
    ("swing1b", 0, (15, 0), True),
    ("swing1c", 0, (-75, -5), True),
    # second swing: backhand, back across
    ("swing2a", 0, (-95, 10), False),
    ("swing2b", 0, (-5, 0), True),
    ("swing2c", 0, (85, -5), True),
    # third swing: raised overhead, then brought straight down
    ("swing3a", 0, (20, 85), False),
    ("swing3b", 0, (0, 140), False),
    ("swing3c", 0, (0, 15), True),
    ("swing3d", 0, (0, -35), True),
]


def blank(w, h):
    return [[(0, 0, 0, 0)] * w for _ in range(h)]


def solid(p):
    return p[3] > 0


def body_layers(direction, legs):
    """The body above the hip, and the legs (lifted for a step), each a cell-sized layer."""
    spec = BODIES[direction]
    rows = spec["rows"]
    assert len(rows) == BODY and all(len(r) == BODY for r in rows), direction
    top, bottom = blank(CELL, CELL), blank(CELL, CELL)
    ox, oy = BODY_AT
    for y, row in enumerate(rows):
        for x, ch in enumerate(row):
            if ch == ".":
                continue
            colour = (*PALETTE[ch], 255)
            if y < spec["hip"]:
                top[oy + y][ox + x] = colour
            else:
                lift = 0
                if legs == 1 and x < spec["split"]:
                    lift = LEG_LIFT
                elif legs == 2 and x >= spec["split"]:
                    lift = LEG_LIFT
                bottom[oy + y - lift][ox + x] = colour
    return top, bottom


def over(dest, src):
    for y in range(CELL):
        for x in range(CELL):
            if solid(src[y][x]):
                dest[y][x] = src[y][x]


def project(x, y, z):
    return FEET[0] + x, FEET[1] + y * DEPTH - z


def blade_direction(facing, turn, elevation):
    a, e = math.radians(facing + turn), math.radians(elevation)
    return math.cos(e) * math.cos(a), math.cos(e) * math.sin(a), math.sin(e)


def shoulder(facing):
    a = math.radians(facing + 90)       # toward the sword hand
    return SHOULDER_OUT * math.cos(a), SHOULDER_OUT * math.sin(a), SHOULDER_HEIGHT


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
    out = [row[:] for row in layer]
    ink = (*PALETTE["A"], 255)
    for y in range(CELL):
        for x in range(CELL):
            if solid(layer[y][x]):
                continue
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                nx, ny = x + dx, y + dy
                if 0 <= nx < CELL and 0 <= ny < CELL and solid(layer[ny][nx]) and layer[ny][nx][3] == 255:
                    out[y][x] = ink
                    break
    return out


def colour(ch, alpha=255):
    return (*PALETTE[ch], alpha)


def arm_and_sword(facing, pose):
    """The sword arm and sword, outlined, and whether they are in front of the body."""
    sx, sy, sz = shoulder(facing)
    dx, dy, dz = blade_direction(facing, *pose)
    hx, hy, hz = sx + dx * ARM, sy + dy * ARM, max(sz - 6, sz + dz * ARM)

    def at(t):
        return project(hx + dx * t, hy + dy * t, max(0, hz + dz * t))

    layer = blank(CELL, CELL)
    s, h = project(sx, sy, sz), project(hx, hy, hz)
    tip = at(GRIP + BLADE)
    # blade, darker edge first, the bright spine over it
    line(layer, at(GRIP), tip, colour("G"), 2)
    line(layer, at(GRIP), at(GRIP + BLADE - 2), colour("E"))
    stamp(layer, *at(GRIP + 2), colour("W"))
    # crossguard, across the blade on screen
    bx, by = tip[0] - h[0], tip[1] - h[1]
    length = math.hypot(bx, by) or 1
    px, py = -by / length, bx / length
    g = at(GRIP - 0.5)
    line(layer, (g[0] - px * 2.5, g[1] - py * 2.5), (g[0] + px * 2.5, g[1] + py * 2.5), colour("I"))
    stamp(layer, *g, colour("H"))
    # grip and pommel
    line(layer, at(-1), at(GRIP - 1.5), colour("M"))
    stamp(layer, *at(-1.5), colour("I"))
    # the arm: pauldron, arm, glove
    line(layer, s, h, colour("G"), 3)
    line(layer, s, h, colour("E"))
    stamp(layer, s[0] - 1, s[1] - 1, colour("E"), 3)
    stamp(layer, s[0] - 1, s[1] + 1, colour("G"), 3)
    stamp(layer, s[0] - 1, s[1] + 1, colour("F"))
    stamp(layer, h[0] - 1, h[1] - 1, colour("L"), 2)
    stamp(layer, h[0], h[1], colour("M"))
    layer = outline(layer)
    # in front of the body unless the blade reaches away from the viewer
    mid_depth = hy + dy * (GRIP + BLADE / 2)
    return layer, mid_depth > -3


def smear(facing, before, after):
    """A solid crescent over the path the blade swept between two poses, brightest
    at the tip and at the newest end."""
    layer = blank(CELL, CELL)
    sx, sy, sz = shoulder(facing)
    steps, tip = 60, ARM + GRIP + BLADE
    for i in range(steps + 1):
        t = i / steps
        turn = before[0] + (after[0] - before[0]) * t
        elevation = before[1] + (after[1] - before[1]) * t
        dx, dy, dz = blade_direction(facing, turn, elevation)
        reach = tip * 0.5
        while reach <= tip:
            out = (reach - tip * 0.5) / (tip * 0.5)
            alpha = int(230 * (0.25 + 0.75 * t) * (0.3 + 0.7 * out))
            x, y = project(sx + dx * reach, sy + dy * reach, max(0, sz + dz * reach))
            px, py = int(x), int(y)
            if 0 <= px < CELL and 0 <= py < CELL and layer[py][px][3] < alpha:
                layer[py][px] = (255, 255, 255, alpha)
            reach += 0.5
    return layer


def frame(direction, facing, legs, pose, previous):
    cell = blank(CELL, CELL)
    top, bottom = body_layers(direction, legs)
    weapon, in_front = arm_and_sword(facing, pose)
    if previous:
        over(cell, smear(facing, previous, pose))
    if not in_front:
        over(cell, weapon)
    over(cell, bottom)      # legs first, so a lifted one tucks behind the body
    over(cell, top)
    if in_front:
        over(cell, weapon)
    return cell


def build():
    width, height = CELL * len(FRAMES), CELL * len(DIRECTIONS)
    sheet = blank(width, height)
    for row, (direction, facing) in enumerate(DIRECTIONS):
        previous = None
        for col, (name, legs, pose, streak) in enumerate(FRAMES):
            cell = frame(direction, facing, legs, pose, previous if streak else None)
            for y in range(CELL):
                sheet[row * CELL + y][col * CELL:(col + 1) * CELL] = cell[y]
            previous = pose
    return width, height, sheet


def main():
    root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    width, height, sheet = build()
    png.write(os.path.join(root, "sprites", "warrior_sheet.png"), width, height, sheet)
    if "--preview" in sys.argv:
        out = sys.argv[sys.argv.index("--preview") + 1] if len(sys.argv) > sys.argv.index("--preview") + 1 \
            else os.path.join(root, "warrior_sheet_preview.png")
        png.write(out, *png.scaled(width, height, sheet, 4, background=(70, 90, 70, 255)))
        print("preview:", out)


if __name__ == "__main__":
    main()
