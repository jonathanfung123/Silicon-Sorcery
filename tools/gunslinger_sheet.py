"""The Gunslinger's sheets (the Enforcer skin): aiming, firing and the kick, in sixteen
directions, one sheet for each weapon the class can hold.

    python3 tools/gunslinger_sheet.py                  # writes the sheets to design/gunslinger/
    python3 tools/gunslinger_sheet.py --install        # writes them to sprites/ instead
    python3 tools/gunslinger_sheet.py --preview DIR    # also writes enlarged copies to DIR

They go to design/ by default because the game picks up any sprites/<skin>_sheet.png by
itself (charsheet.lua), and nothing chooses the Gunslinger's frames yet: gun.lua would need
to pick "aim", "fire" and "kick" the way bow.lua picks the Ranger's, and main.lua to stop
drawing the separate gun over a sheet that already holds one (as it does for the bow).

See charsheet.py for the layout every sheet shares. The body is drawn below without arms
or gun; both arms and the weapon are placed in 3D, so every direction aims, fires and
kicks the same way. Like the Ranger it faces sixteen ways, the in-between ones borrowing a
neighbour's body art with the arms and gun at their true angle. Frames after standing and
walking: "aim" (raised and level), "fire" (the flash at the muzzle, a casing thrown out,
the hand knocked back) and "kick" (the muzzle thrown up by the shot, settling).

Weapons, one sheet each, named as skins.lua names them (Gun.look):
  cyber_enforcer            the pistol, held out in the right hand, the left steadying it
  cyber_enforcer_machine    the machine gun: longer, a drum of brass under it
  cyber_enforcer_launcher   the grenade launcher, a fat tube carried on the shoulder
  cyber_enforcer_siege      the siege launcher, bigger still
"""

import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import png  # noqa: E402
from charsheet import (Character, blank, body_point, line, opaque, outline, project, stamp,  # noqa: E402
                       CELL, FLAT, DEPTH, SIXTEEN, BEHIND, FRONT, UNDER_HEAD)
from ranger_sheet import grid, turn  # noqa: E402

SHOULDER_HEIGHT = 15
SHOULDER_OUT = 6
UPPER_ARM = FOREARM = 2.5      # short: a hanging arm ends at the belt

# The Enforcer's colors, as sprites/cyber_enforcer.png has them
COLORS = dict(A="1e1a28", B="6f96c8", C="c4dcff", D="40598a", E="e4f0ff", F="14121c", G="ff3b30",
              H="ffb0a8", I="f2c196", J="d2976a", K="a26a46", L="8a4a3a", N="6fe8ff", O="6d7586",
              P="3c4252", Q="6b7488", R="474f62", S="2b3040", T="e6b22e", U="9abaf0", V="55759f",
              W="33476c")

# Front: the helmet with its red visor, the face under it, the chest light and the gold
# belt, as the old sprite has them; the arms are drawn in 3D
HEAD_FRONT = {2: (15, "AA"), 3: (13, "AABBAA"), 4: (12, "ACCCDDDA"), 5: (11, "ACCCEEDDDA"),
              6: (10, "ACCCBBBBDDDA"), 7: (10, "ACCCBBBBDDDA"), 8: (10, "AFFFFFGGHGFA"),
              9: (10, "AFFFFFFFFFFA"), 10: (10, "ACCCBBBBDDDA"), 11: (10, "ADIIIJJKKKDA"),
              12: (11, "AIILLLLKKA"), 13: (12, "AIIIKKKA")}
BODY_FRONT = {14: (7, "ACCDAAAAAAAAAACCDA"), 15: (6, "ACGBBDAECCCBBDACBBGA"),
              16: (7, "AAAAACBBBBBBDAAAAAA"), 17: (11, "ACDDNNDDDA"), 18: (10, "ACCBBNNBBDDA"),
              19: (9, "ACCCBBBBBBDDDA"), 20: (9, "ACCCBBBBBBDDDA"), 21: (10, "AQQRRRRRRSSA"),
              22: (10, "AQQRTTTTRSSA"), 23: (10, "ACCBBBBBDDDA"), 24: (9, "ACAAAAAAAAAADA")}
LEGS_FRONT = {25: (9, "ACBBBDAACBBBDA"), 26: (9, "AQRRRSAAQRRRSA"), 27: (9, "AUVVVWAAUVVVWA"),
              28: (9, "AUVVVWAAUVVVWA"), 29: (8, "AUVVVVWAAUVVVVWA"), 30: (9, "AAAAAA..AAAAAA")}

# Behind: the back of the helmet with the visor's strap and a rear light, and a power pack
# on the back where the chest light is in front
HEAD_BACK = {2: (15, "AA"), 3: (13, "AABBAA"), 4: (12, "ACCCBDDA"), 5: (11, "ACCCBBDDDA"),
             6: (10, "ACCCBBBBDDDA"), 7: (10, "ACCCBBBBDDDA"), 8: (10, "ADFFFFFFFFDA"),
             9: (10, "ADFFFGFFFFDA"), 10: (10, "ACCCBBBBDDDA"), 11: (10, "ADCCBBBBDDDA"),
             12: (11, "ADBBBBBDDA"), 13: (12, "ASSSSSSA")}
BODY_BACK = {14: (7, "ACCDAAAAAAAAAACCDA"), 15: (6, "ACGBBDACCCCBBDACBBGA"),
             16: (7, "AAAAACBBBBBBDAAAAAA"), 17: (11, "ACPPPPPPDA"), 18: (10, "ACCPOOOOPDDA"),
             19: (9, "ACCCPONNOPDDDA"), 20: (9, "ACCCPOOOOPDDDA"), 21: (10, "AQQRRRRRRSSA"),
             22: (10, "AQQRTTTTRSSA"), 23: (10, "ACCBBBBBDDDA"), 24: (9, "ACAAAAAAAAAADA")}

# Side, facing right: the visor reaching forward, the pack on the back
HEAD_SIDE = {2: (14, "AAA"), 3: (12, "AABBBAA"), 4: (11, "ACCCBBBDA"), 5: (10, "ACCCBBBBDDA"),
             6: (10, "ACCCBBBBBDDA"), 7: (10, "ACCCBBBBBDDA"), 8: (10, "ACCCBBFFFFFFA"),
             9: (10, "ACCCBBFFFGHFA"), 10: (10, "ACCCBBBBBDDA"), 11: (10, "ADCCBBAIIJKA"),
             12: (11, "ADBBAIIKKA"), 13: (12, "ASSAKKA")}
BODY_SIDE = {14: (11, "ACCCCCDDA"), 15: (10, "ACCGBBBBDDA"), 16: (9, "APACBBBBBBDA"),
             17: (9, "APACBBBBBNDA"), 18: (9, "APACBBBBBBDA"), 19: (9, "APACCBBBBBDA"),
             20: (9, "AAACCBBBBDDA"), 21: (10, "AQQRRRRSSA"), 22: (10, "AQQRTTTRSA"),
             23: (10, "ACCBBBBDDA"), 24: (10, "ACAAAAAADA")}
LEGS_SIDE = {25: (11, "ACBBDACBDA"), 26: (11, "AQRRSAQRSA"), 27: (11, "AUVVWAUVWA"),
             28: (11, "AUVVWAUVWA"), 29: (11, "AUVVVVAUVVVA"), 30: (11, "AAAAAAAAAAAA")}

FRONT_ROWS = grid(HEAD_FRONT, BODY_FRONT, LEGS_FRONT)
BACK_ROWS = grid(HEAD_BACK, BODY_BACK, LEGS_FRONT)
SIDE_ROWS = grid(HEAD_SIDE, BODY_SIDE, LEGS_SIDE)

# Each weapon: how long ahead of the hand and behind it, how thick, its colors (light,
# mid, dark, trim), and whether it rides the shoulder
WEAPONS = {
    "gun":      dict(ahead=5, behind=1, thick=3, colors=("b9c0cc", "6d7586", "3c4252", "ff3b30"), heavy=False),
    "machine":  dict(ahead=9, behind=2, thick=3, colors=("b9c0cc", "6d7586", "3c4252", "f2bc3c"), heavy=False,
                     drum=("f2bc3c", "a66a18")),
    "launcher": dict(ahead=8, behind=4, thick=4, colors=("9ac24e", "587a30", "3c4252", "f2bc3c"), heavy=True),
    "siege":    dict(ahead=10, behind=5, thick=5, colors=("9ac24e", "587a30", "2b3040", "f2bc3c"), heavy=True),
}

# Poses by weapon kind: (gun hand, off hand, elevation of the barrel in degrees, flash)
# with hands as (out to the right, forward, height)
LIGHT = {
    "rest": ((6.5, 0.5, 10.5), (-6.5, 0, 10.5), -78, False),       # arms hanging, the gun low at the side
    "aim":  ((2, 12, 15), (0, 9, 14), 0, False),
    "fire": ((2, 10, 15), (0, 8, 14), 6, True),
    "kick": ((2, 9, 17), (0, 8, 15), 24, False),
}
HEAVY = {       # the gun hand at the grip, the off hand out along the tube
    "rest": ((5, 1, 11), (-4, 5, 13), 12, False),      # carried across the body
    "aim":  ((6, 2, 17), (3, 7, 16), 0, False),        # up on the shoulder, beside the head
    "fire": ((6, 0, 17), (3, 5, 16), 4, True),
    "kick": ((6, 0, 18), (3, 5, 18), 14, False),
}

AIMED = dict()
FIRED = dict(lean=-1)
KICKED = dict(lean=-2)

ARM = (("6f96c8", "40598a"), ("c4dcff", "55759f"))     # upper arm, then the bright gauntlet
HAND = "474f62"
FLASH = ("fffbe0", "ffe066", "ff9a2e")
BRASS = "f2bc3c"


def elbow(shoulder, hand, side):
    """Where the elbow goes for a hand at `hand`, with the upper arm and forearm their
    true lengths: bent downward and a little out from the body and back, never sideways
    into a hook. Points are (out to the right, forward, height)."""
    d = [h - s for s, h in zip(shoulder, hand)]
    length = math.sqrt(sum(c * c for c in d)) or 1
    mid = [s + c / 2 for s, c in zip(shoulder, d)]
    if length >= UPPER_ARM + FOREARM:
        return tuple(mid)
    rise = math.sqrt(UPPER_ARM ** 2 - (length / 2) ** 2)
    # the way the elbow points: down, slightly out and back, square to the arm's line
    want = [side * 0.35, -0.3, -1.0]
    unit = [c / length for c in d]
    dot = sum(a * b for a, b in zip(want, unit))
    bend = [w - dot * u for w, u in zip(want, unit)]
    size = math.sqrt(sum(c * c for c in bend)) or 1
    return tuple(m + rise * b / size for m, b in zip(mid, bend))


def skin_for(weapon):
    return dict(weapon=weapon)


def mirror(rows):
    return [row[::-1] for row in rows]


# The sixteen ways, all drawn: the west side is NOT left to the game to mirror, since a
# mirror would put the gun in the left hand. Facing west the right hand is on the far
# side, so the gun is behind the body and the left arm steadies it from in front.
ALL_WAYS = SIXTEEN + [("SSW", 112.5), ("SW", 135), ("WSW", 157.5), ("W", 180), ("WNW", 202.5),
                      ("NW", 225), ("NNW", 247.5)]


class Gunslinger(Character):
    skins = {"cyber_enforcer": skin_for("gun"), "cyber_enforcer_machine": skin_for("machine"),
             "cyber_enforcer_launcher": skin_for("launcher"), "cyber_enforcer_siege": skin_for("siege")}
    colors = COLORS
    directions = ALL_WAYS
    bodies = {
        "S": dict(hip=25, split=16, rows=FRONT_ROWS),
        "SE": dict(hip=25, split=16, rows=turn(FRONT_ROWS)),
        "E": dict(hip=25, split=16, rows=SIDE_ROWS),
        "NE": dict(hip=25, split=16, rows=turn(BACK_ROWS)),
        "N": dict(hip=25, split=16, rows=BACK_ROWS),
        # the in-between ways, in a neighbour's art
        "SSE": dict(hip=25, split=16, rows=FRONT_ROWS),
        "ESE": dict(hip=25, split=16, rows=turn(FRONT_ROWS)),
        "ENE": dict(hip=25, split=16, rows=turn(BACK_ROWS)),
        "NNE": dict(hip=25, split=16, rows=BACK_ROWS),
    }
    # the west side: the east side's body art mirrored (arms and gun are drawn true)
    for west, east in (("SSW", "SSE"), ("SW", "SE"), ("WSW", "ESE"), ("W", "E"),
                       ("WNW", "ENE"), ("NW", "NE"), ("NNW", "NNE")):
        bodies[west] = dict(hip=25, split=16, rows=mirror(bodies[east]["rows"]))
    del west, east
    rest = (0, "rest")
    attacks = [
        ("aim", (0, "aim"), False, AIMED),
        ("fire", (0, "fire"), False, FIRED),
        ("kick", (0, "kick"), False, KICKED),
    ]

    def held(self, facing, pose, skin):
        weapon = WEAPONS[skin["weapon"]]
        gun_hand, off_hand, elevation, flash = (HEAVY if weapon["heavy"] else LIGHT)[pose[1]]
        # at rest a heavy weapon points across the body, toward the off hand
        yaw = math.radians(-35 if weapon["heavy"] and pose[1] == "rest" else 0)
        light, mid, dark, trim = (opaque(c) for c in weapon["colors"])

        def at(across, forward, z):
            # foreshortened like the body, so a gun pointed at the viewer stays short
            return project(*body_point(facing, across, forward, z), DEPTH)

        def depth(across, forward):
            return body_point(facing, across, forward, 0)[1]

        parts = []

        def part(layer, how_near):
            parts.append((how_near, layer, FRONT if how_near > 2 else UNDER_HEAD if how_near > -1 else BEHIND))

        # the barrel's line through the hand, tipped up by `elevation`
        e = math.radians(elevation)
        ax, af, az = gun_hand

        def along(d, up=0):         # `d` along the barrel from the hand, `up` square to it
            level = d * math.cos(e) - up * math.sin(e)
            return (ax + level * math.sin(yaw), af + level * math.cos(yaw), az + d * math.sin(e) + up * math.cos(e))

        tail, tip = along(-weapon["behind"]), along(weapon["ahead"])

        # the arms: from the shoulder, bending at the elbow, to the hand
        for side, hand in ((1, gun_hand), (-1, off_hand)):
            shoulder = (side * SHOULDER_OUT, 0, SHOULDER_HEIGHT)
            s, f = at(*shoulder), at(*hand)
            el = at(*elbow(shoulder, hand, side))
            arm = blank()
            for a, b, (hi, lo) in ((s, el, ARM[0]), (el, f, ARM[1])):
                line(arm, (a[0] - 1, a[1]), (b[0] - 1, b[1]), opaque(lo), 3)
                line(arm, (a[0] - 1, a[1] - 1), (b[0] - 1, b[1] - 1), opaque(hi), 2)
            line(arm, (f[0] - 1, f[1] - 1), (f[0] - 1, f[1] - 1), opaque(HAND), 3)
            part(outline(arm), depth(hand[0], hand[1]) + (0.3 if side == 1 else -0.3))

        # the weapon
        gun = blank()
        a, b = at(*tail), at(*tip)
        t = weapon["thick"]
        line(gun, (a[0] - t / 2, a[1] - t / 2 + 1), (b[0] - t / 2, b[1] - t / 2 + 1), dark, t + 1)
        line(gun, (a[0] - t / 2, a[1] - t / 2), (b[0] - t / 2, b[1] - t / 2), mid, t)
        line(gun, (a[0] - t / 2, a[1] - t / 2), (b[0] - t / 2, b[1] - t / 2), light, max(1, t // 2))
        # the grip under the hand, a band of trim and the muzzle
        g0, g1 = at(*along(-1)), at(*along(-1, -4))
        line(gun, (g0[0] - 1, g0[1]), (g1[0] - 1, g1[1]), dark, 2)
        if weapon["heavy"] or "drum" in weapon:        # a band of trim round it
            band = at(*along(weapon["ahead"] * 0.45))
            stamp(gun, band[0] - t / 2, band[1] - t / 2, trim, max(2, t))
        stamp(gun, b[0] - t / 2 - 0.5, b[1] - t / 2 - 0.5, dark, t + 1)
        if "drum" in weapon:            # the machine gun's drum of brass under it
            d = at(*along(weapon["ahead"] * 0.3, -3))
            stamp(gun, d[0] - 2, d[1] - 2, opaque(weapon["drum"][1]), 4)
            stamp(gun, d[0] - 2, d[1] - 2.5, opaque(weapon["drum"][0]), 3)
        if weapon["heavy"]:             # the shoulder rest and a sight on top
            r0, r1 = at(*along(-weapon["behind"] + 1)), at(*along(-weapon["behind"] + 1, -3))
            line(gun, (r0[0] - 1, r0[1]), (r1[0] - 1, r1[1]), dark, 2)
            s0 = at(*along(weapon["ahead"] * 0.2, t / 2 + 1.5))
            stamp(gun, s0[0] - 1, s0[1] - 1, light, 2)
        else:                           # a red light on the slide
            s0 = at(*along(0.5, 1))
            stamp(gun, s0[0] - 0.5, s0[1] - 0.5, trim, 1)
        part(outline(gun), depth((tail[0] + tip[0]) / 2, (tail[1] + tip[1]) / 2) + 0.5)

        if flash:                       # the shot: a star of fire at the muzzle
            fl = blank()
            m = at(*along(weapon["ahead"] + 1.5))
            size = 4 + t
            for k in range(8):
                ang = k * math.pi / 4 + 0.2
                reach = size * (1.0 if k % 2 == 0 else 0.55)
                line(fl, m, (m[0] + math.cos(ang) * reach, m[1] + math.sin(ang) * reach), opaque(FLASH[2]), 2)
            for k in range(8):
                ang = k * math.pi / 4 + 0.2
                reach = size * (0.6 if k % 2 == 0 else 0.35)
                line(fl, m, (m[0] + math.cos(ang) * reach, m[1] + math.sin(ang) * reach), opaque(FLASH[1]), 1)
            stamp(fl, m[0] - 1.5, m[1] - 1.5, opaque(FLASH[0]), 3)
            if not weapon["heavy"]:     # a casing thrown out to the right
                c = at(ax + 4, af - 1, az + 4)
                stamp(fl, c[0], c[1], opaque(BRASS), 2)
            parts.append((99, fl, FRONT))

        return [(layer, place) for _, layer, place in sorted(parts, key=lambda p: p[0])]

    def run(self):
        """As Character.run, to design/gunslinger/ unless --install (see the top)."""
        root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
        out = os.path.join(root, "sprites") if "--install" in sys.argv else os.path.join(root, "design", "gunslinger")
        os.makedirs(out, exist_ok=True)
        preview = sys.argv[sys.argv.index("--preview") + 1] if "--preview" in sys.argv else None
        for name, skin in self.skins.items():
            width, height, sheet = self.build(skin)
            png.write(os.path.join(out, name + "_sheet.png"), width, height, sheet)
            with open(os.path.join(out, name + "_sheet.lua"), "w") as f:
                f.write(self.layout(skin))
            if preview:
                path = os.path.join(preview, name + "_sheet_preview.png")
                png.write(path, *png.scaled(width, height, sheet, 4, background=(70, 90, 70, 255)))
                print("preview:", path)
        print("wrote to", out)
        print("frames:", " ".join(name for name, *_ in self.frames()))


if __name__ == "__main__":
    Gunslinger().run()
