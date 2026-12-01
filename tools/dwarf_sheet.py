"""The Dwarf's sheet: the Dwarf with the great hammer in hand.

    python3 tools/dwarf_sheet.py                  # writes the sheet, picture and hammer
    python3 tools/dwarf_sheet.py --preview DIR    # also writes enlarged copies to DIR

See charsheet.py for the layout every character's sheet shares. The body is drawn below
without arms: both are on the hammer, which is built as a solid in 3D. The attacks are
a sweep from the left, a sweep back from the right and a leaping smash (dwarf.lua plays
them).
"""

import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import png  # noqa: E402
from charsheet import (Character, blank, body_point, direction, line, opaque, outline,  # noqa: E402
                       project, stamp, CELL, FLAT, DEPTH, BEHIND, FRONT, UNDER_HEAD, SCALE, swipe)

SHOULDER_HEIGHT = 12
SHOULDER_OUT = 8
ARM = 7                     # from between the shoulders to the hands
GRIP = 5                    # the handle behind the hands
HANDLE = 15                 # from the top hand to the middle of the head
HEAD_LONG = 13              # the head, face to face
HEAD_THICK = 8              # ...and across
CARRY = "carry"             # a pose resting the hammer on the right shoulder
CARRY_AT = 5

COLORS = {
    "A": "1e1a28",
    "E": "d7dbe6", "G": "a2a9bb", "F": "646b80",    # steel
    "H": "e8b84a", "I": "b0803e", "K": "74502a",    # bronze
    "B": "c8562a", "D": "9c3a1c", "C": "6a2512",    # beard
    "S": "f2c196", "T": "c98f66",                   # skin
    "J": "2c3f66",                                  # eyes
    "x": "5c7bab", "y": "3d5786", "z": "27375c",    # tunic
    "L": "8a5a36", "M": "674024", "N": "452a17",    # leather
}

HAMMER = {"top": "c4cbdb", "side": "8b93a8", "under": "565d73", "face": "a9b1c4", "rim": "eef1f8",
          "band": "e8b84a", "band_dark": "9a6c2c", "rune": "7ae8ff", "grip": "674024",
          "wrap": "a9763f"}


def _rows(rows):
    """32x32 from {row: (first column, letters)}."""
    out = [["."] * 32 for _ in range(32)]
    for y, (x, text) in rows.items():
        for i, ch in enumerate(text):
            out[y][x + i] = ch
    return ["".join(r) for r in out]


# Shades for the mirrored right half of a front or back view, which is away from the light
SHADE = str.maketrans("EGBDxySL", "GFDCyzTM")


def _mirrored(halves):
    """Rows from their left halves, ending at column 15, mirrored round the middle."""
    return _rows({y: (16 - len(h), h + h[::-1].translate(SHADE)) for y, h in halves.items()})


BODIES = {
    "S": dict(hip=26, split=16, rows=_mirrored({
        7: "AAAA",
        8: "AAEEII",
        9: "AEEEGII",
        10: "AEEGGGII",
        11: "AHHHHHIH",
        12: "AEFAMMMM",
        13: "AEAASJSS",
        14: "AEABBSSS",
        15: "AAABBBDD",
        16: "AEEABBBBB",
        17: "AEGGABBBBD",
        18: "AGFAABBBDD",
        19: "AAAxABBBDD",
        20: "AxyAABBDD",
        21: "AxyyAABDD",
        22: "ALMMMAAHH",
        23: "AMMMMMAHI",
        24: "AxyyyyAAA",
        25: "AxyyyzzzA",
        26: "ALMMAAAA",
        27: "ALMNA",
        28: "AEGGFA",
        29: "ALMMNNA",
        30: "AAAAAAA",
    })),
    "SE": dict(hip=26, split=16, rows=_rows({
        7: (13, "AAAAAA"),
        8: (11, "AAEEEIIGAA"),
        9: (10, "AEEEEGIIGGFA"),
        10: (9, "AEEGGGGIIGGFFA"),
        11: (9, "AHHHHHHIHHIIKA"),
        12: (9, "AEGFAAMMMMMMFA"),
        13: (9, "AEGFASJSSSJSAA"),
        14: (9, "AEGAABBSSSSBBA"),
        15: (9, "AAAABBBDDDBBBA"),
        16: (8, "AEEAABBBBBBBBDA"),
        17: (7, "AEGGAAABBBBBBDDCA"),
        18: (7, "AGFAyyABBBBBDDDCA"),
        19: (8, "AAyyyABBBBDDDCA"),
        20: (9, "AxyyyABBBDDCCA"),
        21: (9, "AxyyyyABBDCAyA"),
        22: (9, "ALMMMMMADCAMNA"),
        23: (9, "AMMMMMMHAAMMNA"),
        24: (9, "AxyyyyyAHHAzzA"),
        25: (9, "AxyyyyzzzzzzzA"),
        26: (10, "ALMMAAAALMMA"),
        27: (10, "ALMNA..ALMNA"),
        28: (9, "AEGGFA.AEGGFA"),
        29: (9, "ALMMNNAALMMNNA"),
        30: (9, "AAAAAAAAAAAAAA"),
    })),
    "E": dict(hip=26, split=16, rows=_rows({
        7: (12, "AAAAA"),
        8: (10, "AAEEIIAA"),
        9: (9, "AEEEGIIGGA"),
        10: (9, "AEGGGGIGGFA"),
        11: (9, "AHHHHHHHHIIA"),
        12: (9, "AEGGFAAMMMMA"),
        13: (9, "AEGGFASSSJSAA"),
        14: (9, "AEGFAABBSSSSTA"),
        15: (9, "AAAAABBBBBSSA"),
        16: (9, "AEEEABBBBBBBBA"),
        17: (8, "AzAEGGABBBBBBBDA"),
        18: (8, "AzAGFFABBBBBBDDA"),
        19: (7, "AzzAAAyABBBBBDDDA"),
        20: (7, "AzzAxyyyABBBDDDCA"),
        21: (7, "AzzAxyyyyABDDDCA"),
        22: (8, "AzALMMMMMADCCA"),
        23: (8, "AAAMMMMMHHACA"),
        24: (9, "AxyyyyyyAAA"),
        25: (9, "AxyyyyzzzA"),
        26: (11, "ALMMLMMA"),
        27: (11, "ALMNLMNA"),
        28: (11, "AEGGAEGGFA"),
        29: (11, "ALMMALMMNNA"),
        30: (11, "AAAAAAAAAAA"),
    })),
    "NE": dict(hip=26, split=16, rows=_rows({
        7: (13, "AAAAAA"),
        8: (11, "AAEIIEGGAA"),
        9: (10, "AEEIIEGGGGFA"),
        10: (9, "AEEIIGGGGGGFFA"),
        11: (9, "AHHIHHHHHHIIKA"),
        12: (9, "AEIIGGGGGGGFFA"),
        13: (9, "AEIGGGGGGGFFSA"),
        14: (9, "AAEGGGGGGFFABA"),
        15: (9, "ABAAAAAAAAABBA"),
        16: (8, "AEEAzzyyyyyAEEA"),
        17: (7, "AEGGAzyyyyyyAGGFA"),
        18: (7, "AGGFAyyyyyyzAGFFA"),
        19: (8, "AAAxyyyyyzzzAAA"),
        20: (9, "AxyyyyyzzzzzDA"),
        21: (9, "AxyyyyyzzzzzCA"),
        22: (9, "ALMMMMMMMMMNNA"),
        23: (9, "AMMMMHHMMMMNNA"),
        24: (9, "AxyyyyyyzzzzzA"),
        25: (9, "AxyyyyzzzzzzzA"),
        26: (10, "ALMMAAAALMMA"),
        27: (10, "ALMNA..ALMNA"),
        28: (9, "AEGGFA.AEGGFA"),
        29: (9, "ALMMNNAALMMNNA"),
        30: (9, "AAAAAAAAAAAAAA"),
    })),
    "N": dict(hip=26, split=16, rows=_mirrored({
        7: "AAAA",
        8: "AAEEEI",
        9: "AEEEGGI",
        10: "AEEGGGGI",
        11: "AHHHHHHI",
        12: "AEEGGGGI",
        13: "AEGGGGGI",
        14: "AAEGGGGI",
        15: "ABAAAAAA",
        16: "AEEAxyyyy",
        17: "AEGGAxyyyy",
        18: "AGFFAyyyyy",
        19: "AAAxyyyyz",
        20: "ABxyyyyzz",
        21: "ADxyyyyzz",
        22: "ALMMMMMMM",
        23: "AMMMMMMHH",
        24: "AxyyyyyyH",
        25: "AxyyyyzzA",
        26: "ALMMAAAA",
        27: "ALMNA",
        28: "AEGGFA",
        29: "ALMMNNA",
        30: "AAAAAAA",
    })),
}


def grip(facing, pose):
    """Where the top hand holds the handle for a pose, and the way the handle points.
    A pose is (turn, elevation, roll[, CARRY])."""
    turn, elevation = pose[0], pose[1]
    dx, dy, dz = direction(facing, turn, elevation)
    if len(pose) > 3 and pose[3] == CARRY:
        sx, sy, sz = body_point(facing, SHOULDER_OUT - 1, 1, SHOULDER_HEIGHT + 3)
        return sx - dx * CARRY_AT, sy - dy * CARRY_AT, sz - dz * CARRY_AT, dx, dy, dz
    sx, sy, sz = body_point(facing, 0, 0, SHOULDER_HEIGHT - 2)
    top = sz + ARM + 4 if elevation >= 70 else sz + 2
    return sx + dx * ARM, sy + dy * ARM, max(4, min(top, sz + dz * ARM)), dx, dy, dz


def head_axes(facing, pose):
    """The head's own directions: along the handle, face to face (the way it strikes)
    and the last across. `roll` 0 lays the faces level, for a sweep; 90 turns them up
    and down, for the smash."""
    turn, elevation, roll = pose[0], pose[1], pose[2]
    d = direction(facing, turn, elevation)
    side = direction(facing, turn + 90, 0)
    up = (d[1] * side[2] - d[2] * side[1], d[2] * side[0] - d[0] * side[2], d[0] * side[1] - d[1] * side[0])
    if up[2] < 0 and elevation < 90:
        up = tuple(-v for v in up)
    c, s = math.cos(math.radians(roll)), math.sin(math.radians(roll))
    strike = tuple(side[i] * c + up[i] * s for i in range(3))
    across = tuple(up[i] * c - side[i] * s for i in range(3))
    return d, strike, across


def head_layer(centre, axes, depth):
    """The hammer's head, a solid block with a bronze band round the middle and a rune,
    drawn nearest over farthest."""
    d, strike, across = axes
    half = (HEAD_THICK / 2, HEAD_LONG / 2, HEAD_THICK / 2)
    basis = (d, strike, across)
    seen = {}               # pixel -> (nearness, colour)
    steps = [int(h * 4) for h in half]
    for fixed in range(3):
        i, j = [k for k in range(3) if k != fixed]
        for sign in (-1, 1):
            normal = tuple(basis[fixed][k] * sign for k in range(3))
            # seen from above and in front
            if normal[1] * 1.0 + normal[2] * 1.0 <= 0.01:
                continue
            for a in range(steps[i] + 1):
                for b in range(steps[j] + 1):
                    at = [0, 0, 0]
                    at[fixed] = sign * half[fixed]
                    at[i] = -half[i] + 2 * half[i] * a / steps[i]
                    at[j] = -half[j] + 2 * half[j] * b / steps[j]
                    p = [centre[k] + sum(basis[n][k] * at[n] for n in range(3)) for k in range(3)]
                    x, y = project(p[0], p[1], p[2], depth)
                    key = (int(x), int(y))
                    near = p[1] + p[2]
                    if key in seen and seen[key][0] >= near:
                        continue
                    edges = sum(1 for k in (i, j) if abs(at[k]) > half[k] - 1.2)
                    along = at[1]               # face to face
                    if fixed == 1:              # a striking face
                        colour = HAMMER["rim"] if edges else HAMMER["face"]
                    else:
                        colour = (HAMMER["top"] if normal[2] > 0.6 else
                                  HAMMER["under"] if normal[2] < -0.3 else HAMMER["side"])
                        if abs(along) < 2.6:
                            colour = HAMMER["band"] if normal[2] > 0.3 else HAMMER["band_dark"]
                            other = at[i] if i != 1 else at[j]
                            if abs(along) < 1.2 and abs(other) < 1.6:
                                colour = HAMMER["rune"]
                        elif abs(along) > HEAD_LONG / 2 - 2:
                            colour = HAMMER["rim"] if normal[2] > 0.3 else HAMMER["under"]
                        elif edges == 2:
                            colour = HAMMER["under"]
                    seen[key] = (near, colour)
    layer = blank()
    for (x, y), (_, colour) in seen.items():
        if 0 <= x < CELL and 0 <= y < CELL:
            layer[y][x] = opaque(colour)
    return outline(layer)


class Dwarf(Character):
    bodies = BODIES
    colors = COLORS
    head_rows = 16          # helmet, face and moustache: the arms pass under these
    skins = {"dwarf": dict(still=True, slash=("fff6dc", "ffc870", "d97b28"))}
    # (turn, elevation, roll): where the handle points from where the Dwarf faces
    # (positive toward his right hand), how far above level, and how the head is turned
    rest = (150, 38, 0, CARRY)
    # Each sweep is wound up, swung across, and carried on through; the torso turns with
    # it. The smash crouches, leaps with the hammer overhead, and brings it down.
    attacks = [
        ("swing1a", (-115, 18, 0), False, dict(twist=-45, lean=-2, dip=1)),
        ("swing1b", (-35, -2, 0), True, dict(lunge=2, lean=1, dip=1)),
        ("swing1c", (50, -8, 0), True, dict(twist=45, lunge=4, lean=3, dip=2)),
        ("swing1d", (115, 0, 0), True, dict(twist=45, lunge=3, lean=2, dip=1)),
        ("swing2a", (115, 18, 0), False, dict(twist=45, lean=-2, dip=1)),
        ("swing2b", (35, -2, 0), True, dict(lunge=2, lean=1, dip=1)),
        ("swing2c", (-50, -8, 0), True, dict(twist=-45, lunge=4, lean=3, dip=2)),
        ("swing2d", (-115, 0, 0), True, dict(twist=-45, lunge=3, lean=2, dip=1)),
        ("smash_a", (0, 95, 90), False, dict(lean=2, dip=4)),              # crouched to spring
        ("smash_b", (0, 112, 90), False, dict(jump=10, lean=-1)),           # rising
        ("smash_c", (0, 140, 90), False, dict(jump=18, lean=-3)),           # the top of the leap
        ("smash_d", (0, 45, 90), True, dict(jump=10, lunge=3, lean=2)),     # coming down
        ("smash_e", (0, -30, 90), True, dict(lunge=5, lean=4, dip=4)),      # landed
    ]
    eyes = {"S": [(13.5, 13.5), (18.5, 13.5)], "SE": [(15.5, 13.5), (19.5, 13.5)], "E": [(18.5, 13.5)]}
    # dwarf.lua's SWEEP_ARC and SWEEP_REACH, for the --hits previews
    hits = {"swing1c": (150, 65), "swing2c": (150, 65)}
    shows = {"swing1b": ("slash", "sweep", 2, 1), "swing1c": ("slash", "sweep", 3, 1),
             "swing1d": ("slash", "sweep", 4, 1), "swing2b": ("slash", "sweep", 2, -1),
             "swing2c": ("slash", "sweep", 3, -1), "swing2d": ("slash", "sweep", 4, -1)}
    holds = {"swing1a": 0.28, "swing1b": 0.11, "swing1c": 0.11, "swing1d": 0.25,
             "swing2a": 0.28, "swing2b": 0.11, "swing2c": 0.11, "swing2d": 0.25,
             "smash_a": 0.22, "smash_b": 0.14, "smash_c": 0.11, "smash_d": 0.11, "smash_e": 0.44}

    def effects(self, skin):
        """sprites/dwarf_slash.png: the swipe over a sweep, out to its real reach."""
        colors = skin["slash"]
        size = 2 * int(65 / SCALE) + 4
        sweep = [swipe(size, 65, 150, 0.35, colors, thick=0.5), swipe(size, 65, 150, 0.7, colors, thick=0.5),
                 swipe(size, 65, 150, 1.0, colors, fade=0.9, thick=0.5),
                 swipe(size, 65, 150, 1.0, colors, 0.4, 0.2)]
        return {"slash": [("sweep", 65, sweep)]}

    def still(self, skin):
        """The Dwarf's picture: facing front, arms hanging at his sides."""
        frame = Character.body_grid(self, "S", skin)
        arm = ["AEEA", "AGGFA", "AGFFA", "AHHKA", "ASSTA", "ASTA", ".AA"]
        colors = self.palette(skin)
        for row, text in enumerate(arm):
            for i, ch in enumerate(text):
                if ch != ".":
                    for x in (5 + i, 26 - i):
                        frame[18 + row][x] = opaque(colors[ch])
        row = [[p or (0, 0, 0, 0) for p in r] * 2 for r in frame]
        return 64, 64, row + [r[:] for r in row]

    def held(self, facing, pose, skin):
        """Both arms and the hammer, outlined, and where they go."""
        colors = self.palette(skin)
        hx, hy, hz, dx, dy, dz = grip(facing, pose)
        carry = len(pose) > 3 and pose[3] == CARRY
        depth = DEPTH if carry else FLAT

        def at(t):      # t along the handle from the top hand
            return project(hx + dx * t, hy + dy * t, max(0, hz + dz * t), depth)

        centre = (hx + dx * HANDLE, hy + dy * HANDLE, max(HEAD_THICK / 2, hz + dz * HANDLE))
        head = head_layer(centre, head_axes(facing, pose), depth)

        shaft = blank()
        for i in range((HANDLE + GRIP) * 2 + 1):
            t = -GRIP + i / 2
            colour = HAMMER["grip"] if t < 3 and int(t + GRIP) % 3 else HAMMER["wrap"]
            stamp(shaft, *at(t), opaque(colour), 2)
        stamp(shaft, at(-GRIP)[0] - 1, at(-GRIP)[1] - 1, opaque(HAMMER["band"]), 3)

        arms = blank()
        for side, t in ((SHOULDER_OUT, 0), (-SHOULDER_OUT, -GRIP + 1)):
            s = project(*body_point(facing, side, 0, SHOULDER_HEIGHT), depth)
            h = at(t)
            line(arms, s, h, opaque(colors["z"]), 3)
            line(arms, s, h, opaque(colors["y"]))
            wrist = (h[0] + (s[0] - h[0]) * 0.3, h[1] + (s[1] - h[1]) * 0.3)
            line(arms, wrist, h, opaque(colors["I"]), 3)
            stamp(arms, s[0] - 2, s[1] - 2, opaque(colors["G"]), 4)
            stamp(arms, s[0] - 2, s[1] - 2, opaque(colors["E"]), 2)
            stamp(arms, h[0] - 1, h[1] - 1, opaque(colors["S"]), 3)
            stamp(arms, h[0], h[1], opaque(colors["T"]), 2)

        away = centre[1] < -3
        head_place = BEHIND if away else FRONT
        if math.sin(math.radians(facing)) >= 0:
            hands_place = UNDER_HEAD
        elif hy > 2:
            hands_place = FRONT
        else:
            hands_place = BEHIND
        # the head over the end of the handle, and the hands over both
        return [(outline(shaft), BEHIND if away else hands_place), (head, head_place), (outline(arms), hands_place)]

    def swept(self, facing, before, after):
        """A streak over the path the hammer's head swept between two (pose, twist)."""
        layer = blank()
        steps = 70
        (before, twist_before), (after, twist_after) = before, after
        for i in range(steps + 1):
            t = i / steps
            pose = tuple(b + (a - b) * t for b, a in zip(before[:3], after[:3]))
            torso = twist_before + (twist_after - twist_before) * t
            hx, hy, hz, dx, dy, dz = grip(facing + torso, (pose[0] - torso,) + pose[1:])
            reach = HANDLE - HEAD_THICK / 2
            while reach <= HANDLE + HEAD_THICK / 2:
                alpha = int(200 * t ** 1.5)
                x, y = project(hx + dx * reach, hy + dy * reach, max(0, hz + dz * reach), FLAT)
                px, py = int(x), int(y)
                if 0 <= px < CELL and 0 <= py < CELL and layer[py][px][3] < alpha:
                    layer[py][px] = (255, 236, 200, alpha)
                reach += 0.5
        return layer


# The hammer on its own, for the castle: 32x32, upright, the end of the handle at (16, 30)
ICON = {"A": "1e1a28", "r": HAMMER["rim"], "t": HAMMER["top"], "s": HAMMER["side"], "u": HAMMER["under"],
        "H": HAMMER["band"], "K": HAMMER["band_dark"], "c": HAMMER["rune"], "w": HAMMER["wrap"],
        "g": HAMMER["grip"]}


def write_icon(path):
    drop = 6            # how far down the head sits: a short handle
    rows = {1: (6, "AAAAAAAAAAAAAAAAAAAA"), 2: (6, "ArrttttHHHHHHttttrrA"), 3: (6, "ArrttttHHccHHttttrrA"),
            4: (6, "ArssssssHccccHssssrA"), 5: (6, "AussssssHccccHssssuA"), 6: (6, "AussssssKKccKKssssuA"),
            7: (6, "AuuuuuuuKKKKKKuuuuuA"), 8: (6, "AuuuuuuuKKKKKKuuuuuA"), 9: (6, "AAAAAAAAAAAAAAAAAAAA")}
    rows = {y + drop: row for y, row in rows.items()}
    for y in range(10 + drop, 29):
        rows[y] = (14, "AwgA" if y % 3 else "AgwA") if y >= 21 else (14, "AwgA")
    rows[29] = (13, "AHHHHA")
    rows[30] = (13, "AKKKKA")
    rows[31] = (14, "AAAA")
    grid = _rows(rows)
    png.write(path, 32, 32, [[opaque(ICON[c]) if c != "." else (0, 0, 0, 0) for c in row] for row in grid])


if __name__ == "__main__":
    Dwarf().run()
    write_icon(os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "sprites", "hammer.png"))
