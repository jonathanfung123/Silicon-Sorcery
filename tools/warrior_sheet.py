"""The Warrior's sheets: the Warrior with the sword in hand, one sheet for each skin.

    python3 tools/warrior_sheet.py                  # writes every sheet
    python3 tools/warrior_sheet.py --preview DIR    # also writes enlarged copies to DIR

See charsheet.py for the layout every character's sheet shares. The body is drawn once
below, in the Original skin's colors; each skin recolors it (see `retag` for which part
is which) and may add a face, a beard, horns, wings or a halo. The Warrior holds a long
two-handed cleaver; the swings are a forehand, a backhand and a heavy overhead slash
(warrior.lua plays them).
"""

import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from charsheet import (Character, OUTLINE, blank, direction, body_point, line, opaque,  # noqa: E402
                       outline, project, stamp, CELL, FLAT, DEPTH, BEHIND, FRONT, UNDER_HEAD, SCALE, swipe, lance, ring_wave, merge)

SHOULDER_HEIGHT = 15
SHOULDER_OUT = 6
ARM = 6                     # from between the shoulders to the hands
HANDS = 1                   # the hands are this far toward the right hand from the middle
GRIP = 7                    # long enough for both hands
BLADE = 32                  # a long cleaver: its tip reaches most of the way to a swing's reach
SPINE = 1.5                 # from the middle line of the blade to its straight back
EDGE = (1.5, 6.5)           # ...and to its cutting edge, near the guard and widest near the tip
NECK = 4                    # how long the blade stays narrow above the guard
CARRY = "carry"             # a pose resting the cleaver on the right shoulder
CARRY_AT = 4                # how far up the blade the shoulder takes its weight
HANDS_UP = 2                # how far above the shoulders the hands go, except overhead
OVERHEAD = 70               # degrees of elevation from which the hands go up over the head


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

# The cleaver is the same in every skin
CLEAVER = {"edge": "ffffff", "blade": "c9d3e2", "flat": "a3b1c7", "spine": "6b7790", "guard": "e6b22e",
           "guard_light": "ffe58a", "grip": "674024", "wrap": "8a5a36"}
# Where the hanging left arm is in each body grid: (first column, last column, first
# row, last row). Both hands are on the cleaver, so it comes off and is drawn reaching.
LEFT_ARM = {"S": (23, 27, 14, 21), "SE": (23, 26, 14, 21), "N": (4, 8, 14, 21), "NE": (4, 8, 14, 21)}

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
def _mirrored(halves):
    """Front-on rows from their left halves (columns 9 to 15), mirrored round the middle."""
    return {y: "." * 9 + half + half[::-1] for y, half in halves.items()}


# The Mercenary has no helmet: spiky hair, a cloth headband with a metal plate (its tails
# trailing behind), and a bandage over the lower face. Drawn over the head rows, which
# `bare_head` clears.
MERCENARY_HEAD = {
    "colors": {"A": "1e1a28", "h": "2e2f3a", "k": "4a4c5c", "b": "5a6272", "c": "3e4452",
               "m": "d4d8e2", "n": "8d93a3", "s": "e8b48a", "t": "c98f66", "i": "2a1e1e",
               "w": "ece8de", "v": "c4bfb2"},
    "S": _mirrored({1: "..A..A.", 2: ".AhAAhA", 3: "Ahhhkhh", 4: "Ahkhhhh", 5: "Abbbbmm",
                    6: "Acbbbmn", 7: "Ahsssss", 8: "Assiiss", 9: "Aswwwww", 10: "Atwwvww",
                    11: ".Awwwvw", 12: ".Avwwww", 13: "..Avvww"}),
    "SE": {1: "............A..A..A..A", 2: "...........AhAAhAAhAAhA",
           3: "..........AhhhkhhhhhhhA", 4: "..........AhkhhhhhkhhhA",
           5: "........AAAbbbbbbmmmbbA", 6: ".......AbcAcbbbbbmnmbbA",
           7: "........AbAhssssssssssA", 8: ".........A.Asssiissiis.A",
           9: "..........AswwwwwwwwwsA", 10: "..........AtwwvwwwwvwwA",
           11: "...........AwwwvwwvwwA", 12: "...........AvwwwwwwwA",
           13: "............AvvwwwwA"},
    "E": {1: "..........A..A", 2: ".........AhAAhA.A", 3: "........AhhhhhhAhA",
          4: ".......AhhkhhhhhhhA", 5: "......AhhhhhhhhhhhA", 6: "....AAbbbbbbbbbbmmA",
          7: "...AbcAcbbbbbbbbnmA", 8: "...Ab..AhhhhhssssssA", 9: "....A..AhhhhsssiissA",
          10: ".......AhhtsswwwwwA", 11: ".......AhtsswwwvwwwA", 12: "........AttwwwwwwA",
          13: ".........AAvvvwwA"},
    "NE": {1: "............A..A", 2: "...........AhAAhA.A", 3: "..........AhhhhhhAhA",
           4: ".........AhhkhhhhhhhA", 5: ".........AhhhhhhhhhhA", 6: ".........AbbbbbbbbbbA",
           7: "........AcbAcbbbbbbbA", 8: "........Ab.AbAhhhhhsA", 9: ".........A.AbAhhhhhsA",
           10: "...........A.AhhhhhhA", 11: "..............AhhhhA", 12: "..............AttttA",
           13: "...............AAAA"},
    "N": {1: "...........A..A...A..A", 2: "..........AhAAhA.AhAAhA",
          3: ".........AhhhhhhhhhhhhA", 4: ".........AhhkhhhhhhkhhA",
          5: ".........AhhhhhhhhhhhhA", 6: ".........AbbbbbccbbbbbA",
          7: ".........AbbbbAccAbbbbA", 8: ".........AhhhhAbbAhhhhA",
          9: ".........AhhhhAbbAhhhhA", 10: ".........AhhhhhAAhhhhhA",
          11: "..........AhhhhhhhhhhA", 12: "..........AttttttttttA", 13: "...........AAAAAAAAAA"},
}
MERCENARY_EYES = {"S": [(13, 8.5), (19, 8.5)], "SE": [(15, 8.5), (19, 8.5)], "E": [(16, 9.5)]}

# Each skin: the sheet it writes, the colors that differ from the Original, and what
# it adds (see charsheet.Character for the keys). `crest` False takes the plume off the helmet.
SKINS = {
    "warrior": dict(colors={}, slash=("ffffff", "c4e4ff", "7fb2e6")),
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
    }, horns=("e4e6f2", "c9ccdd", "8d90a8"), slash=("f4e8ff", "c08cff", "7a44c8")),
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
    }, crest=False, face=PALADIN_FACE, wings=("ffffff", "e9e6da", "bab5a4"), halo=("fff6b0", "e6c84a"),
        slash=("fffbe0", "ffe58a", "e6b22e")),
    "warrior_mercenary": dict(colors={
        "E": "e8b48a", "G": "c98f66", "F": "8f5e40",      # bare arms and shoulders
        "H": "6b4a30", "I": "4c321f", "K": "322013",      # leather straps
        "B": "4a5260", "D": "383e4a", "C": "262a33",      # a dark sleeveless tunic
        "u": "9aa0ad", "v": "6b7280", "w": "4a505c",      # the strap's buckle
        "x": "3e4450", "y": "2c313b", "z": "1d2129",      # a dark cloak behind
        "L": "5a4030", "M": "3e2c20", "N": "2a1d14",
        "O": "e8b48a",
        "P": "7c8494", "Q": "5c6370", "R": "3e4450",      # wrapped legs
    }, bare_head=True, face=MERCENARY_HEAD, eyes=MERCENARY_EYES, still=True,
        slash=("ffffff", "d8e2e8", "9aa8b4"), arm={"glove": "ece8de", "glove_dark": "c4bfb2"}),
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
    """Where the hands hold the cleaver for a pose (the top of the grip, where the
    blade starts), and the way the blade points. A CARRY pose rests the blade on the
    right shoulder, the grip in front of it."""
    turn, elevation = pose[0], pose[1]
    dx, dy, dz = direction(facing, turn, elevation)
    if len(pose) > 2 and pose[2] == CARRY:
        sx, sy, sz = body_point(facing, SHOULDER_OUT, 0, SHOULDER_HEIGHT + 1)
        return sx - dx * CARRY_AT, sy - dy * CARRY_AT, sz - dz * CARRY_AT, dx, dy, dz
    sx, sy, sz = body_point(facing, HANDS, 0, SHOULDER_HEIGHT)
    # the hands stay between the chest and the shoulders, below the face, unless raised overhead
    top = sz + ARM if elevation >= OVERHEAD else sz + HANDS_UP
    return sx + dx * ARM, sy + dy * ARM, max(sz - 6, min(top, sz + dz * ARM)), dx, dy, dz


class Warrior(Character):
    bodies = BODIES
    colors = ORIGINAL
    skins = SKINS
    # (turn, elevation) in degrees: where the blade points from where the Warrior faces
    # (positive toward its right hand) and how far above level. Both hands always hold it.
    # At rest it lies on the right shoulder, the blade back and up behind. Swings are drawn
    # flat (as long facing north as east, as they reach in the game); resting, it takes
    # the view's depth like the body, so it leans back rather than standing up.
    rest = (140, 45, CARRY)  # back, out past the shoulder and up, so it shows from behind too
    # Each swing is wound up, struck and followed through, with no frames between, so the
    # blade snaps from one to the next with a streak over the sweep. The whole body goes
    # into it: wound up, the torso turns back toward the side the blade starts from;
    # striking, it steps in and leans over the blow; following through, it turns on past
    # the target the way the blade went. The strike lands at the edge of the 120 degrees
    # warrior.lua hits (SWING_ARC); the wind-up and follow-through reach well past it, for
    # a deeper arc. The heavy slash rears back overhead and comes straight down the middle
    # of its narrower wedge, the body crouching into it.
    attacks = [
        ("swing1a", (105, 20), False, dict(twist=45, lean=-2)),             # forehand: wound up to the right...
        ("swing1c", (-60, -5), True, dict(lunge=4, lean=3, dip=1)),          # ...across, stepping in...
        ("swing1d", (-120, -15), True, dict(twist=-45, lunge=6, lean=3, dip=2)),  # ...and on through
        ("swing2a", (-105, 15), False, dict(twist=-45, lean=-2)),           # backhand: wound up to the left...
        ("swing2c", (60, -5), True, dict(lunge=4, lean=3, dip=1)),           # ...back across...
        ("swing2d", (120, -15), True, dict(twist=45, lunge=6, lean=3, dip=2)),   # ...and on through
        ("swing3b", (0, 135), False, dict(lean=-3)),                        # heavy slash: reared back overhead...
        ("swing3d", (0, -20), True, dict(lunge=5, lean=4, dip=3)),           # ...brought down, crouched into it
    ]
    eyes = {"S": [(13.5, 11.5), (18.5, 11.5)], "SE": [(15.5, 11.5), (20.5, 11.5)], "E": [(19.5, 11.5)]}
    # warrior.lua's SWING_ARC and SWING_REACH, and the heavy slash's HEAVY_ARC and
    # SWING_REACH * HEAVY_REACH_MULT, for the --hits previews
    hits = {"swing1c": (120, 80), "swing2c": (120, 80), "swing3d": (70, 96)}
    # The swipe over each strike, for previews (warrior.lua plays it through the swing):
    # the forehand sweeps against the drawn direction, so it is flipped
    shows = {"swing1c": ("slash", "sweep", 3, -1), "swing1d": ("slash", "sweep", 4, -1),
             "swing2c": ("slash", "sweep", 3, 1), "swing2d": ("slash", "sweep", 4, 1),
             "swing3d": ("slash", "chop", 3, 1)}
    # warrior.lua's HEAVY_SHOW_TIME + HEAVY_HOLD: the heavy slash lands and stays a moment
    holds = {"swing3d": 0.45}

    def effects(self, skin):
        """sprites/<skin>_slash.png: the swipes that show how far a swing really reaches.
        A row for the forehand and backhand (sweep), the heavy slash (chop) and Whirling
        Backswing (spin), each drawn for its reach and arc in warrior.lua."""
        colors = skin["slash"]
        size = 2 * int(96 / SCALE) + 4
        sweep = [swipe(size, 80, 120, 0.4, colors), swipe(size, 80, 120, 0.8, colors),
                 swipe(size, 80, 120, 1.0, colors, fade=0.9), swipe(size, 80, 120, 1.0, colors, 0.45, 0.15)]
        chop = [merge(lance(size, 96, colors), swipe(size, 96, 70, 1.0, colors, 0.3, 0.9, taper=False)),
                merge(lance(size, 96, colors, 0.7), ring_wave(size, 96, 70, 0.7, colors)),
                ring_wave(size, 96, 70, 1.0, colors, width=9),
                ring_wave(size, 96, 70, 1.0, colors, fade=0.4, width=4)]
        spin = [swipe(size, 80, 360, 0.4, colors), swipe(size, 80, 360, 0.75, colors),
                swipe(size, 80, 360, 1.0, colors, fade=0.9), swipe(size, 80, 360, 1.0, colors, 0.45, 0.15)]
        return {"slash": [("sweep", 80, sweep), ("chop", 96, chop), ("spin", 80, spin)]}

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

    def still(self, skin):
        """The skin's picture: facing front, both arms hanging (the left one as drawn,
        the right its mirror image), as the old pictures are and anim.lua expects."""
        frame = Character.body_grid(self, "S", skin)
        for y in range(14, 22):
            for x in range(23, 27):
                frame[y][31 - x] = frame[y][x]
        row = [[p or (0, 0, 0, 0) for p in r] * 2 for r in frame]
        return 64, 64, row + [r[:] for r in row]

    def body_grid(self, direction, skin):
        grid = super().body_grid(direction, skin)
        if direction in LEFT_ARM:       # both hands are on the cleaver
            x0, x1, y0, y1 = LEFT_ARM[direction]
            for y in range(y0, y1 + 1):
                for x in range(x0, x1 + 1):
                    grid[y][x] = None
        return grid

    def held(self, facing, pose, skin):
        """Both arms and the cleaver, outlined, and whether they are in front of the body."""
        colors = self.palette(skin)
        arm = dict(pauldron=colors["E"], pauldron_dark=colors["G"], glove=colors["L"], glove_dark=colors["M"])
        arm.update(skin.get("arm", {}))
        hx, hy, hz, dx, dy, dz = grip(facing, pose)
        carry = len(pose) > 2 and pose[2] == CARRY
        depth = DEPTH if carry else FLAT

        def at(t):      # t along the cleaver from the top of the grip
            return project(hx + dx * t, hy + dy * t, max(0, hz + dz * t), depth)

        layer = blank()         # the grip and the arms
        blade = blank()         # the blade can go behind the body while the hands stay in front
        tip = at(BLADE)
        bx, by = tip[0] - at(0)[0], tip[1] - at(0)[1]
        length = math.hypot(bx, by)
        # across the blade on screen; when it points at the viewer it is seen end on
        px, py = (-by / length, bx / length) if length > 1 else (1, 0)
        side_on = min(1, length / BLADE + 0.35)
        # the blade: a straight spine along one side; the cutting edge narrow above the
        # guard, flaring wide toward the tip, which is cut at an angle
        steps = int(BLADE * 2)
        for i in range(steps + 1):
            t = 1 + (BLADE - 1) * i / steps
            cx, cy = at(t)
            flare = max(0, (t - NECK) / (BLADE - NECK)) ** 0.7
            edge = EDGE[0] + (EDGE[1] - EDGE[0]) * flare - max(0, t - (BLADE - 3)) * 1.5
            back, edge = -SPINE * side_on, edge * side_on
            middle = (back + edge) / 2
            w = back
            while w <= edge:
                if w < back + 1.1:
                    colour = CLEAVER["spine"]
                elif w > edge - 1.1:
                    colour = CLEAVER["edge"]
                else:
                    colour = CLEAVER["flat"] if w < middle else CLEAVER["blade"]
                stamp(blade, cx + px * w, cy + py * w, opaque(colour))
                w += 0.5
        hole = at(BLADE - 5)     # the hole near the tip
        hw = (EDGE[1] - SPINE) / 2 * side_on - 1
        stamp(blade, hole[0] + px * hw - 0.5, hole[1] + py * hw - 0.5, opaque(CLEAVER["spine"]), 2)
        # guard, across the blade
        g = at(0.5)
        line(blade, (g[0] - px * 3.5, g[1] - py * 3.5), (g[0] + px * 3.5, g[1] + py * 3.5), opaque(CLEAVER["guard"]))
        stamp(blade, *g, opaque(CLEAVER["guard_light"]))
        # the long grip, wrapped, and its pommel
        for i in range(int(GRIP * 2) + 1):
            t = -GRIP * i / (GRIP * 2)
            stamp(layer, *at(t), opaque(CLEAVER["wrap"] if int(-t) % 2 else CLEAVER["grip"]), 2)
        stamp(layer, *at(-GRIP - 0.5), opaque(CLEAVER["guard"]), 2)
        # the arms, each from its shoulder to its hand on the grip
        for side, t in ((SHOULDER_OUT, -1.5), (-SHOULDER_OUT, -GRIP + 2)):
            s = project(*body_point(facing, side, 0, SHOULDER_HEIGHT), depth)
            h = at(t)
            line(layer, s, h, opaque(colors["G"]), 3)
            line(layer, s, h, opaque(colors["E"]))
            stamp(layer, s[0] - 1, s[1] - 1, opaque(arm["pauldron"]), 3)
            stamp(layer, s[0] - 1, s[1] + 1, opaque(arm["pauldron_dark"]), 3)
            stamp(layer, s[0] - 1, s[1] + 1, opaque(colors["F"]))
            stamp(layer, h[0] - 1, h[1] - 1, opaque(arm["glove"]), 2)
            stamp(layer, h[0], h[1], opaque(arm["glove_dark"]))
        # the blade in front of the body unless it reaches away from the viewer
        blade_place = FRONT if hy + dy * BLADE / 2 > -3 else BEHIND
        # when the face shows, the arms cross the chest under the head, never over the
        # face; facing away, the body hides them unless they come back past it, as when
        # raised over the head
        if math.sin(math.radians(facing)) >= 0:
            hands_place = UNDER_HEAD
        elif hy > 2:
            hands_place = FRONT
        else:
            hands_place = BEHIND
        return [(outline(blade), blade_place), (outline(layer), hands_place)]

    def swept(self, facing, before, after):
        """A solid crescent over the path the blade swept between two (pose, twist),
        brightest at the tip and at the newest end."""
        layer = blank()
        steps = 60
        (before, twist_before), (after, twist_after) = before, after
        for i in range(steps + 1):
            t = i / steps
            pose = tuple(b + (a - b) * t for b, a in zip(before[:2], after[:2]))
            torso = twist_before + (twist_after - twist_before) * t
            hx, hy, hz, dx, dy, dz = grip(facing + torso, (pose[0] - torso, pose[1]))
            reach = BLADE * 0.4
            while reach <= BLADE:
                out = (reach - BLADE * 0.4) / (BLADE * 0.6)
                alpha = int(230 * (0.25 + 0.75 * t) * (0.3 + 0.7 * out))
                x, y = project(hx + dx * reach, hy + dy * reach, max(0, hz + dz * reach), FLAT)
                px, py = int(x), int(y)
                if 0 <= px < CELL and 0 <= py < CELL and layer[py][px][3] < alpha:
                    layer[py][px] = (255, 255, 255, alpha)
                reach += 0.5
        return layer


if __name__ == "__main__":
    Warrior().run()
