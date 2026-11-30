"""The Warrior's sheets: the Warrior with the sword in hand, one sheet for each skin.

    python3 tools/warrior_sheet.py                  # writes every sheet
    python3 tools/warrior_sheet.py --preview DIR    # also writes enlarged copies to DIR

See charsheet.py for the layout every character's sheet shares. The body is drawn once
below, in the Original skin's colors; each skin recolors it (see `retag` for which part
is which) and may add a face, a beard, horns, wings or a halo. The swings are a
forehand, a backhand and a heavy overhead slash (warrior.lua plays them).
"""

import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from charsheet import (Character, OUTLINE, blank, direction, body_point, line, opaque,  # noqa: E402
                       outline, project, stamp, CELL, FLAT)

SHOULDER_HEIGHT = 15
SHOULDER_OUT = 6
ARM = 6                     # shoulder to hand
BLADE = 20
GRIP = 3
TWO_HANDED = 2              # the heavy slash: hands near the middle, not at the shoulder


# The colors of each part, as the body grids name them, for the Original skin
ORIGINAL = {
    "A": OUTLINE,
    "E": "e6edf7", "G": "a3b1c7", "F": "5f6b85",    # steel, light to dark
    "H": "ffe58a", "I": "e6b22e", "K": "a9781a",    # trim
    "B": "e2544a", "D": "b02b30", "C": "70161f",    # tunic
    "u": "ffe58a", "v": "e6b22e", "w": "a9781a",    # the cross on the tunic, and the buckle
    "x": "e2544a", "y": "b02b30", "z": "70161f",    # cape
    "p": "e2544a", "q": "b02b30", "r": "70161f",    # crest
    "J": "ffd9a0",                                  # eyes
    "L": "8a5a36", "M": "674024", "N": "452a17",    # belt and gloves
    "O": "f0c49a",                                  # the other hand
    "P": "8d9ab3", "Q": "6b7790", "R": "48526a",    # greaves
}

# The sword is the same in every skin
SWORD = {"blade": "e6edf7", "edge": "a3b1c7", "shine": "ffffff", "guard": "e6b22e",
         "guard_light": "ffe58a", "grip": "674024"}

# Faces and beards, over the body in the directions that show the face. '.' leaves
# the body as it is. Each is keyed by direction, with its own colors.
PALADIN_FACE = {
    "colors": {"I": "a26a46", "J": "f2c196", "K": "22509c", "L": "d2976a", "M": "8a4a3a"},
    "S": {10: "............IIIIIIII", 11: "............JKKJJKKJ",
          12: "............LLLLLLLL", 13: "............LLLMMLLL"},
    "SE": {10: ".............IIIIIIII", 11: ".............JJKKJJKK",
           12: ".............LLLLLLLL", 13: ".............LLLLMMLL"},
    "E": {10: ".................IIII", 11: ".................JJKJ",
          12: ".................LLLL", 13: "................LLML"},
}
VIKING_BEARD = {
    "colors": {"K": "d2976a", "L": "3a5a78", "1": "f08c34", "2": "cc6420", "3": "913f12",
               "A": "1e1a28"},
    "S": {10: "............AKKKKKKA", 11: "............ALLKKLLA",
          12: "...........A11KKKK33A", 13: "..........A1112222333A",
          14: "..........A1112222333A", 15: "...........A11122233A",
          16: "...........A11122233A", 17: "............A112233A",
          18: ".............A1223A", 19: "..............A23A", 20: "...............AA"},
    "SE": {10: ".............AKKKKKKA", 11: ".............AKLLKKLL",
           12: "............A11KKKK33A", 13: "...........A1112222333A",
           14: "...........A1112222333A", 15: "............A11122233A",
           16: "............A11122233A", 17: ".............A112233A",
           18: "..............A1223A", 19: "...............A23A", 20: "................AA"},
    "E": {10: ".................AKKKA", 11: ".................AKLKA",
          12: "................A11KKA", 13: "...............A11222A",
          14: "...............A112223A", 15: "................A1223A",
          16: "................A123A", 17: ".................A3A", 18: "..................A"},
}

# Each skin: the sheet it writes, the colors that differ from the Original, and what
# it adds. `crest` False takes the plume off the helmet.
SKINS = {
    "warrior": dict(colors={}),
    "warrior_black_knight": dict(colors={
        "E": "6d6f88", "G": "45475c", "F": "282938",
        "H": "d6a8ff", "I": "b98ae8", "K": "62308e",
        "B": "9a5ad0", "D": "62308e", "C": "3d1a5c",
        "u": "e8d0ff", "v": "d6a8ff", "w": "b98ae8",
        "x": "9a5ad0", "y": "62308e", "z": "3d1a5c",
        "p": "9a5ad0", "q": "62308e", "r": "3d1a5c",
        "J": "ff3b30",
        "L": "3a3040", "M": "282030", "N": "18121e",
        "O": "45475c",
        "P": "2c2a38", "Q": "1e1d28", "R": "121118",
    }, horns=("e4e6f2", "c9ccdd", "8d90a8")),
    "warrior_paladin": dict(colors={
        "E": "fff0a0", "G": "efc23c", "F": "b4841c",
        "H": "ffffff", "I": "e9e6da", "K": "bab5a4",
        "B": "ffffff", "D": "e9e6da", "C": "bab5a4",
        "u": "7ab4ff", "v": "3a78d8", "w": "22509c",
        "x": "7ab4ff", "y": "3a78d8", "z": "22509c",
        "J": "22509c",
        "L": "a9781a", "M": "86600f", "N": "5e4209",
        "O": "f2c196",
        "P": "e9e6da", "Q": "8c6612", "R": "60450a",
    }, crest=False, face=PALADIN_FACE, wings=("ffffff", "e9e6da", "bab5a4"), halo=("fff6b0", "e6c84a")),
    "warrior_viking": dict(colors={
        "E": "cfd4dc", "G": "969da9", "F": "626875",
        "H": "a07248", "I": "78522f", "K": "52361e",
        "B": "7a8a48", "D": "5a6a32", "C": "3c481f",
        "u": "a07248", "v": "78522f", "w": "52361e",
        "x": "8a3a2e", "y": "66281f", "z": "431812",
        "J": "3a5a78",
        "L": "e2b45a", "M": "b4862e", "N": "7e5c1a",
        "O": "f2c196",
        "P": "6b4a30", "Q": "4c321f", "R": "322013",
    }, crest=False, face=VIKING_BEARD, horns=("fff6da", "e8d6a8", "b59f6c"),
        arm={"pauldron": "cdbfa5", "pauldron_dark": "6c604e", "glove": "a07248", "glove_dark": "52361e"}),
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


def grip(facing, pose):
    """Where the hands hold the sword for a pose, and the way the blade points."""
    turn, elevation = pose[0], pose[1]
    side = pose[2] if len(pose) > 2 else SHOULDER_OUT
    sx, sy, sz = body_point(facing, side, 0, SHOULDER_HEIGHT)
    dx, dy, dz = direction(facing, turn, elevation)
    return sx + dx * ARM, sy + dy * ARM, max(sz - 6, sz + dz * ARM), dx, dy, dz


class Warrior(Character):
    bodies = BODIES
    colors = ORIGINAL
    skins = SKINS
    # (turn, elevation[, side]) in degrees: where the blade points from where the Warrior
    # faces (positive toward its sword hand), how far above level, and how far toward the
    # sword hand the hands are (the shoulder unless given)
    rest = (35, 55)
    # The forehand and backhand sweep the 120 degrees warrior.lua hits (SWING_ARC); the
    # heavy slash comes straight down the middle of its narrower wedge
    attacks = [
        # first swing: forehand, from the sword side across
        ("swing1a", (60, 15), False),
        ("swing1b", (0, 0), True),
        ("swing1c", (-60, -5), True),
        # second swing: backhand, back across
        ("swing2a", (-60, 10), False),
        ("swing2b", (0, 0), True),
        ("swing2c", (60, -5), True),
        # third swing: raised overhead with both hands, then brought straight down
        ("swing3a", (0, 80, TWO_HANDED), False),
        ("swing3b", (0, 135, TWO_HANDED), False),
        ("swing3c", (0, 20, TWO_HANDED), True),
        ("swing3d", (0, -20, TWO_HANDED), True),
    ]
    # warrior.lua's SWING_ARC and SWING_REACH, and the heavy slash's HEAVY_ARC and
    # SWING_REACH * HEAVY_REACH_MULT, for the --hits previews
    hits = {"swing1b": (120, 80), "swing1c": (120, 80), "swing2b": (120, 80), "swing2c": (120, 80),
            "swing3c": (70, 96), "swing3d": (70, 96)}

    def retag(self, direction, x, y, ch):
        """The grids are drawn in the Original's colors, where the crest, tunic and cape
        are all red and the trim and cross all gold. This names each part apart."""
        if ch in "BDC":
            light = "BDC".index(ch)
            if y < 14:
                return "pqr"[light]                         # the crest, on the helmet
            cape = (direction in ("N", "NE")                # seen from behind, the back is cape
                    or (direction == "E" and x < 9)
                    or (direction in ("S", "SE") and y >= 22 and (x < 10 or x > 21)))
            return "xyz"[light] if cape else ch
        if ch in "HIK" and 15 <= y <= 21 and 10 <= x <= 21:
            return "uvw"["HIK".index(ch)]                   # the cross and buckle
        return ch

    def tags(self, direction, skin):
        tags = super().tags(direction, skin)
        if skin.get("crest", True) is not False:
            return tags
        # no crest: where it ran over the helmet, the helmet shows instead, outline and all
        crest = {(x, y) for y, row in enumerate(tags) for x, t in enumerate(row) if t in ("p", "q", "r")}
        for y, row in enumerate(tags):
            steel = [x for x, t in enumerate(row) if t in ("E", "G", "F")]
            if not steel:
                continue
            for x in range(min(steel) + 1, max(steel)):
                near = any((x + dx, y + dy) in crest for dx in (-1, 0, 1) for dy in (-1, 0, 1))
                if (x, y) in crest or (row[x] == "A" and near):
                    row[x] = "G"
        for row in tags:
            for x, tag in enumerate(row):
                if tag in ("p", "q", "r"):
                    row[x] = None
        # and the outline that only went round it
        size = len(tags)
        orphans = [(x, y) for y, row in enumerate(tags) for x, tag in enumerate(row)
                   if tag == "A" and not any(0 <= y + dy < size and 0 <= x + dx < size
                                             and tags[y + dy][x + dx] not in (None, "A")
                                             for dy in (-1, 0, 1) for dx in (-1, 0, 1))]
        for x, y in orphans:
            tags[y][x] = None
        return tags

    def held(self, facing, pose, skin):
        """The sword arm and sword, outlined, and whether they are in front of the body."""
        colors = self.palette(skin)
        arm = dict(pauldron=colors["E"], pauldron_dark=colors["G"], glove=colors["L"], glove_dark=colors["M"])
        arm.update(skin.get("arm", {}))
        sx, sy, sz = body_point(facing, SHOULDER_OUT, 0, SHOULDER_HEIGHT)
        hx, hy, hz, dx, dy, dz = grip(facing, pose)

        def at(t):
            return project(hx + dx * t, hy + dy * t, max(0, hz + dz * t), FLAT)

        layer = blank()
        s, h = project(sx, sy, sz, FLAT), project(hx, hy, hz, FLAT)
        tip = at(GRIP + BLADE)
        # blade, darker edge first, the bright spine over it
        line(layer, at(GRIP), tip, opaque(SWORD["edge"]), 2)
        line(layer, at(GRIP), at(GRIP + BLADE - 2), opaque(SWORD["blade"]))
        stamp(layer, *at(GRIP + 2), opaque(SWORD["shine"]))
        # crossguard, across the blade on screen
        bx, by = tip[0] - h[0], tip[1] - h[1]
        length = math.hypot(bx, by) or 1
        px, py = -by / length, bx / length
        g = at(GRIP - 0.5)
        line(layer, (g[0] - px * 2.5, g[1] - py * 2.5), (g[0] + px * 2.5, g[1] + py * 2.5),
             opaque(SWORD["guard"]))
        stamp(layer, *g, opaque(SWORD["guard_light"]))
        # grip and pommel
        line(layer, at(-1), at(GRIP - 1.5), opaque(SWORD["grip"]))
        stamp(layer, *at(-1.5), opaque(SWORD["guard"]))
        # the arm: pauldron, arm, glove
        line(layer, s, h, opaque(colors["G"]), 3)
        line(layer, s, h, opaque(colors["E"]))
        stamp(layer, s[0] - 1, s[1] - 1, opaque(arm["pauldron"]), 3)
        stamp(layer, s[0] - 1, s[1] + 1, opaque(arm["pauldron_dark"]), 3)
        stamp(layer, s[0] - 1, s[1] + 1, opaque(colors["F"]))
        stamp(layer, h[0] - 1, h[1] - 1, opaque(arm["glove"]), 2)
        stamp(layer, h[0], h[1], opaque(arm["glove_dark"]))
        layer = outline(layer)
        # in front of the body unless the blade reaches away from the viewer
        mid_depth = hy + dy * (GRIP + BLADE / 2)
        return layer, mid_depth > -3

    def swept(self, facing, before, after):
        """A solid crescent over the path the blade swept between two poses, brightest
        at the tip and at the newest end."""
        layer = blank()
        steps, tip = 60, GRIP + BLADE
        for i in range(steps + 1):
            t = i / steps
            pose = tuple(b + (a - b) * t for b, a in zip(before, after))
            hx, hy, hz, dx, dy, dz = grip(facing, pose)
            reach = tip * 0.3
            while reach <= tip:
                out = (reach - tip * 0.3) / (tip * 0.7)
                alpha = int(230 * (0.25 + 0.75 * t) * (0.3 + 0.7 * out))
                x, y = project(hx + dx * reach, hy + dy * reach, max(0, hz + dz * reach), FLAT)
                px, py = int(x), int(y)
                if 0 <= px < CELL and 0 <= py < CELL and layer[py][px][3] < alpha:
                    layer[py][px] = (255, 255, 255, alpha)
                reach += 0.5
        return layer


if __name__ == "__main__":
    Warrior().run()
