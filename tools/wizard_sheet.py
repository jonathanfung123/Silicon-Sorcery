"""The Wizard's sheets: the Wizard with a stick or staff in hand, one sheet for each skin
and each of its two forms (the stick, then the staff once a skill is learned).

    python3 tools/wizard_sheet.py                  # writes every sheet
    python3 tools/wizard_sheet.py --preview DIR    # also writes enlarged copies to DIR

See charsheet.py for the layout every character's sheet shares. The front view is cut
from the skin's stick picture (sprites/starter_wizard*.png) without the stick or arms;
the back and turned views are worked out from it. The arms and staff are drawn in 3D.
spells.lua plays the frames: drawing a spell, and casting it.
"""

import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import png  # noqa: E402
from charsheet import (Character, OUTLINE, blank, line, opaque, outline,  # noqa: E402
                       project, stamp, BODY_AT, CELL, FEET, HEAD_ROWS,  # noqa: E402
                       BEHIND, FRONT, UNDER_HEAD, LEG_LIFT)

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

SHOULDER_HEIGHT = 11
SHOULDER_OUT = 5
GRIP_OUT = 10               # the staff hand, out to the side: just clear of the face
ABOVE = 15                  # how far the staff reaches up from the hand
BELOW = 10                  # ...and down
LEAN_DEPTH = 0.75           # how much of a staff tipped toward the viewer shows
NECK = 18                   # the Wizard's face reaches down to here in the body art
# Wizardo's two feet, just poking out from under the robe, as body art pixels: the toes
# and their outline, left foot then right
ROBED_FEET = (((12, 29), (12, 30), (11, 30), (13, 30), (12, 31)),
              ((20, 28), (20, 29), (19, 29), (21, 29), (20, 30)))

# Each skin: the sleeves, the hand, the back of the head and robe (light to dark) seen from
# behind, and the two staffs: shaft (light, dark), what tops it, and that top's colors
SKINS = {
    "original": dict(
        suffix="", sleeve=("554bcb", "3d359c"), hand="f5d9b1",
        head=("8a8a8a", "5b5b5b", "444444"), robe=("6a60e0", "554bcb", "3d359c"),
        stick=("7b552f", "4f3419", "knob", ("a77a48", "7b552f")),
        staff=("6b571f", "473a17", "crook", ("cdebfa", "57b8e9"))),
    "teal": dict(
        suffix="_teal", sleeve=("3d7d85", "25464d"), hand="efe3c3",
        head=("3d7d85", "25464d", "12101b"), robe=("3d7d85", "2f6168", "25464d"),
        stick=("7a5230", "56311d", "knob", ("ffd75e", "ff9b1a")),
        staff=("7a5230", "56311d", "knob", ("ffd75e", "ff9b1a"))),
    "druid": dict(
        suffix="_druid", sleeve=("4a7a30", "34561f"), hand="c8a074",
        head=("8c6540", "6b4a2c", "4a321d"), robe=("628c3c", "4a7230", "34561f"),
        stick=("a07848", "6b4a2c", "sprig", ("d8ff90", "80d840")),
        staff=("a07848", "6b4a2c", "orb", ("d8ff90", "80d840"))),
    "desert_mystic": dict(
        suffix="_desert_mystic", sleeve=("f2e4c0", "c8b48c"), hand="b88058",
        head=("fffaf0", "e8dcc0", "c0ac88"), robe=("40c4c0", "28a4a0", "187070"),
        stick=("e8b830", "a87c18", "knob", ("ffd0e0", "e84878")),
        staff=("e8b830", "a87c18", "crook", ("ffd0e0", "e84878"))),
    "battle_mage": dict(
        suffix="_battle_mage", sleeve=("c8d4e8", "8c9cbc"), hand="f0c8a0",
        head=("ffffff", "d4dcea", "9ca8c0"), robe=("e0524a", "b02e30", "7c1c24"),    # the cape
        stick=("e0e8f4", "9ca8c0", "knob", ("e8fcff", "48d0ff")),
        staff=("e0e8f4", "9ca8c0", "crystal", ("e8fcff", "48d0ff"))),
}


def _sheets():
    """One sheet for each skin's two forms, named after the picture it replaces."""
    out = {}
    for skin, spec in SKINS.items():
        for form, picture in (("stick", "starter_wizard"), ("staff", "wizard")):
            out[picture + spec["suffix"]] = dict(spec, form=form, skin=skin)
    return out


# Poses: (turn, hand, tip, unused). The staff is held in one hand. `hand` is how it is held,
# as (out to the right, forward, height), though only forward and height still count (see
# `held`); `tip` is how far above level the staff points the way the Wizard faces (90 is
# upright, over 90 tipped back).
REST = (0, (8, 2, 10), 90, False)
attacks = [
    # an orb: drawn back, then thrust out
    ("cast1a", (0, (8, -3, 11), 108, False), False, dict()),
    ("cast1c", (0, (4, 10, 10), 18, False), False, dict(lunge=3)),
    # charging: lifting it high beside the head
    ("raise2a", (0, (7, 6, 15), 78, True), False, dict(dip=1)),
    ("raise2b", (0, (8, 3, 22), 90, True), False, dict()),
    ("raise2c", (0, (8, 2, 26), 96, True), False, dict()),
    # the slam: coming down, then driven into the ground in front
    ("slam3a", (0, (6, 10, 18), 62, True), False, dict(lunge=1, dip=2)),
    ("slam3b", (0, (6, 9, 13), 90, True), False, dict(lunge=1, dip=2)),
]


class Wizard(Character):
    rest = REST
    attacks = attacks
    holds = {"slam3b": 0.4, "raise2c": 0.5}
    # staff.lua's FULL_RADIUS, for the --hits previews
    hits = {"slam3b": (359, 88)}

    def __init__(self):
        self.skins = _sheets()
        self.bodies = {}

    def build(self, skin):
        # the others' boots; the original has only its ROBED_FEET (see body_layers)
        hip = 28 if skin["skin"] == "original" else 25
        self.bodies = {d: dict(hip=hip, split=16) for d in ("S", "SE", "E", "NE", "N")}
        return super().build(skin)

    # The body

    def body_layers(self, direction, legs, skin):
        """The whole face counts as head, so that arms always pass underneath it.
        Wizardo's robe reaches the ground, so only its feet step: cutting the hem in
        two like a pair of legs would tear the robe."""
        robed = skin["skin"] == "original"
        head, top, bottom = super().body_layers(direction, 0 if robed else legs, skin)
        if robed:
            ox, oy = BODY_AT
            feet = []
            for side, foot in enumerate(ROBED_FEET, 1):
                for x, y in foot:
                    feet.append((ox + x, oy + y - (LEG_LIFT if legs == side else 0), bottom[oy + y][ox + x]))
                    bottom[oy + y][ox + x] = (0, 0, 0, 0)
            for x, y, p in feet:        # a lifted foot goes up behind the robe
                if not (top[y][x][3] or bottom[y][x][3]):
                    bottom[y][x] = p
        for y in range(BODY_AT[1] + HEAD_ROWS, BODY_AT[1] + NECK):
            for x in range(CELL):
                if top[y][x][3]:
                    head[y][x], top[y][x] = top[y][x], (0, 0, 0, 0)
        return head, top, bottom

    def picture(self, skin):
        """The skin's front view without the stick or arms, centred, as rows of colors."""
        _, _, pixels = png.read(os.path.join(ROOT, "sprites", "starter_wizard" + skin["suffix"] + ".png"))
        grid = [[None] * 32 for _ in range(32)]
        ink = opaque(OUTLINE)
        for y in range(32):
            for x in range(32):
                p = pixels[y][x] if pixels[y][x][3] else None
                if skin["skin"] == "original":      # drawn left of centre; the stick is right
                    if p and x <= (21 if y < 12 else 19):
                        grid[y][x + 4] = p
                else:           # symmetric but for the stick: the left half and its mirror
                    if x > 14:
                        continue
                    if p and 17 <= y <= 24 and x < 9 and skin["skin"] != "teal":
                        if skin["skin"] != "battle_mage":
                            continue        # the arm
                        if x >= 4:          # the cape shows where the arm was
                            p = opaque("a8262c")
                    if p and 18 <= y <= 24 and x == 9 and skin["skin"] != "teal":
                        p = ink
                    grid[y][x + 1] = p
                    grid[y][30 - x] = p
        return grid

    def body_grid(self, direction, skin):
        grid = self.picture(skin)
        if direction in ("N", "NE"):
            grid = self.back(grid, skin)
        slide = {"SE": (2, 1), "E": (5, 3), "NE": (2, 1)}.get(direction)
        return self.turn(grid, *slide) if slide else grid

    def back(self, grid, skin):
        """The same outline from behind: no face, just the hat, hair or hood and robe."""
        out = [row[:] for row in grid]
        ink = opaque(OUTLINE)
        first = 11 if skin["skin"] == "original" else 9
        for y in range(first, 25):
            solid = [x for x in range(32) if grid[y][x]]
            if not solid:
                continue
            left, right = min(solid), max(solid)
            for x in solid:
                if any(not (0 <= x + dx < 32 and 0 <= y + dy < 32 and grid[y + dy][x + dx])
                       for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                    continue
                across = (x - left) / max(1, right - left)
                shade = 0 if across < 0.32 else 1 if across < 0.7 else 2
                colors = skin["head"] if y < 17 else skin["robe"]
                if y >= 18 and x in (15, 16):
                    shade = 2
                out[y][x] = ink if y == 17 else opaque(colors[shade])
        if skin["skin"] == "original":      # the stars on the robe
            for x, y in ((13, 20), (19, 22), (15, 25), (21, 19)):
                out[y][x] = opaque("e6fa33")
        return out

    def turn(self, grid, head, body):
        """A turned view: everything inside the outline slid toward the right."""
        out = [row[:] for row in grid]
        ink = (opaque(OUTLINE), opaque("000000"))
        for y in range(25):
            slide = head if y < 17 else body
            solid = [x for x in range(32) if grid[y][x]]
            if len(solid) < 3:
                continue
            for x in solid[1:-1]:
                if grid[y][x] in ink and (y < 8 or x in (solid[1], solid[-2])):
                    continue
                source = max(solid[1], x - slide)
                if grid[y][source]:
                    out[y][x] = grid[y][source]
        return out

    # The arms and staff

    def held(self, facing, pose, skin):
        turn, (across, forward, z), tip, _ = pose
        aim = facing + turn         # where the Wizard really faces, whatever the torso does
        shaft_light, shaft_dark, top, colors = skin[skin["form"]]
        fx, fy = math.cos(math.radians(aim)), math.sin(math.radians(aim))
        level, rise = math.cos(math.radians(tip)), math.sin(math.radians(tip))
        # Always off to one side, so it never crosses the face: the hand's side from the
        # front, and out ahead seen from the side or behind
        side_on = -1 if round(aim / 45) % 8 in (1, 2) else 1

        # The arm stays short. A higher pose lifts the hand only a little and takes hold
        # lower down the staff, so it is the staff that goes up; a low one takes hold higher.
        lift = max(-1, min(6, (z - 11) * 0.4))
        hold = max(-8, min(3, (13 - z) * 0.6))        # where on the staff the hand is
        shoulder = (FEET[0] + side_on * SHOULDER_OUT, FEET[1] - SHOULDER_HEIGHT)
        grip = (FEET[0] + side_on * GRIP_OUT, shoulder[1] - lift + forward * fy * 0.15)

        def along(t):       # t up the staff, measured from where it is level with a resting hand
            d = t - hold
            return grip[0] + fx * level * d, grip[1] + fy * level * d * LEAN_DEPTH - rise * d

        staff = blank()
        a, b = along(-BELOW), along(ABOVE)
        line(staff, (a[0] - 1, a[1]), (b[0] - 1, b[1]), opaque(shaft_light))
        line(staff, a, b, opaque(shaft_dark))
        self.top(staff, top, along, colors, shaft_light, shaft_dark)
        staff = outline(staff)

        arms = blank()
        sleeve, shade = (opaque(c) for c in skin["sleeve"])
        skin_color = opaque(skin["hand"])
        rest = (FEET[0] - side_on * (SHOULDER_OUT + 2), FEET[1] - 9)     # the free hand
        other = (FEET[0] - side_on * SHOULDER_OUT, shoulder[1])
        for start, end in ((shoulder, grip), (other, rest)):
            line(arms, (start[0] - 1, start[1]), (end[0] - 1, end[1]), shade, 3)
            line(arms, (start[0] - 1, start[1] - 1), (end[0] - 1, end[1] - 1), sleeve, 3)
            stamp(arms, end[0] - 1, end[1] - 1, skin_color, 3)
        arms = outline(arms)

        # facing away, what is held out ahead is behind the body unless raised over it
        toward = math.sin(math.radians(aim))
        raised = z > 20
        if toward >= -0.2:
            staff_place = FRONT if forward > -3 or raised else BEHIND
            arm_place = UNDER_HEAD
        else:
            staff_place = FRONT
            arm_place = BEHIND
        return [(arms, arm_place), (staff, staff_place)]

    def top(self, layer, kind, along, colors, shaft_light, shaft_dark):
        light, mid = (opaque(c) for c in colors)
        x, y = along(ABOVE + 2)
        if kind == "knob":
            stamp(layer, x - 2, y - 1, mid, 3)
            stamp(layer, x - 2, y - 1, light, 2)
        elif kind == "sprig":       # a twig with new leaves
            for dx, dy in ((0, -2), (-3, 1), (2, 0)):
                stamp(layer, x + dx - 1, y + dy, mid, 2)
                stamp(layer, x + dx - 1, y + dy, light)
        elif kind == "crystal":
            for dy in range(-5, 5):
                half = 3 - abs(dy + 1) // 2
                for dx in range(-half, half + 1):
                    stamp(layer, x + dx - 0.5, y + dy, light if dx < 0 else mid)
        else:       # a gem, in a crook or on its own
            if kind == "crook":
                for i in range(21):
                    a = math.radians(100 + i * 13)
                    stamp(layer, x + math.cos(a) * 5.5 - 0.5, y + math.sin(a) * 5.5,
                          opaque(shaft_light if i % 3 else shaft_dark), 2)
            for dy in range(-3, 4):
                for dx in range(-3, 4):
                    if abs(dx) + abs(dy) <= 3:
                        stamp(layer, x + dx - 0.5, y + dy, light if dx + dy < 0 else mid)


if __name__ == "__main__":
    Wizard().run()
