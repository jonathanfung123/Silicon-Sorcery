"""The Ranger's sheet: drawing the bow back and letting the arrow go.

    python3 tools/ranger_sheet.py                  # writes the sheet
    python3 tools/ranger_sheet.py --preview DIR    # also writes an enlarged copy to DIR

See charsheet.py for the layout every character's sheet shares. The body is drawn below
without arms or bow; both arms, the bow, its string and the arrow are placed in 3D, so
every direction draws and looses the same way. It faces sixteen ways, so that turning
with the string drawn is smooth: the in-between ones borrow a neighbour's body art, with
the arms, bow and arrow at their true angle. The frames after standing and walking are
"nock", "half", "full" (the draw), "loose" (the string gone, thrown back by it) and
"follow" (bow tipping forward). bow.lua picks them, and puts the charge's glow on the
arrow's point using TIP_FORWARD and ARROW_HEIGHT below.
"""

import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from charsheet import (Character, OUTLINE, blank, body_point, line, opaque, outline,  # noqa: E402
                       project, turned, CELL, FLAT, DEPTH, SIXTEEN, BEHIND, FRONT, UNDER_HEAD)

SHOULDER_HEIGHT = 14
SHOULDER_OUT = 5
LIMB = 12                   # from the grip to each end of the bow
CANT = -26                  # degrees the bow leans, so it shows from in front and behind
ARROW = 20                  # nock to point
ARROW_HEIGHT = 13           # bow.lua's SHEET_TIP_HEIGHT
FULL_NOCK = -3              # forward of the drawing hand at full draw
TIP_FORWARD = FULL_NOCK + ARROW     # bow.lua's SHEET_TIP_FORWARD (before the lean)

COLORS = dict(A=OUTLINE, B="477f35", C="d8564a", D="2b5424", E="f2eee0", F="6fae4c",
              G="1e381d", H="5c3820", I="f0c49a", J="cf996e", K="a8734e", L="2c4a22",
              M="b07a48", N="875630", P="332116", Q="f2e2b8", R="d6a35c", S="31572b",
              T="6b4a32", U="4d3322", V="e6b22e", W="4a7a3a")


def grid(*layers):
    """A 32x32 grid of letters from layers of {row: (column, letters)}, later over
    earlier; '.' lets what is under show."""
    out = [["."] * 32 for _ in range(32)]
    for layer in layers:
        for y, (x, letters) in layer.items():
            for i, ch in enumerate(letters):
                if ch != ".":
                    out[y][x + i] = ch
    return ["".join(row) for row in out]


# Front
QUIVER_PEEK = {6: (6, "AA"), 7: (4, "AAEE"), 8: (3, "AEECAA"), 9: (3, "ACAAHA"),
               10: (4, "AHAHA"), 11: (4, "AHAAA"), 12: (5, "ANNA"), 13: (5, "ANNA"),
               14: (6, "ANNA"), 15: (7, "AAA")}
HOOD_FRONT = {2: (14, "AAAA"), 3: (12, "AABBBBAA"), 4: (11, "AFFBBBDDDA"),
              5: (10, "AFFFBBBBDDDA"), 6: (9, "AFFFBBBBBBDDDA"), 7: (9, "AFFFBBBBBBDDDA"),
              8: (9, "AFFGGGGGGGGDDA"), 9: (9, "AFBDAAAAAAFBDA"), 10: (9, "AFBAIIIJJKABDA"),
              11: (9, "AFBAILIJLKABDA"), 12: (9, "AFBAIIIJJKABDA"), 13: (9, "AFBDAAAAAAFBDA")}
BODY_FRONT = {14: (10, "AFFBBBBBDDDA"), 15: (10, "AFMMNNNNNHDA"), 16: (10, "AFMMPNNNNHDA"),
              17: (10, "AFMMNPQNNHDA"), 18: (10, "AFMMNNPQNHDA"), 19: (10, "AFMMNQQPNHDA"),
              20: (10, "AFMMNNNNPHDA"), 21: (10, "ATTUUVVUUPPA"), 22: (8, "AWBBBBBBBMHDGA"),
              23: (8, "AWBBBAPABBBDGA"), 24: (8, "AWAAAAPAAAAAGA")}
LEGS_FRONT = {25: (8, "AWATUUPAATUUPAGA"), 26: (8, "AWARMMNAARMMNAGA"), 27: (8, "AAAMNNHAAMNNHAAA"),
              28: (10, "AMNNHAAMNNHA"), 29: (9, "AMNNNHAAMNNNHA"), 30: (10, "AAAAA..AAAAA")}

# Behind: the hood, the cloak, and the quiver slung across it
HOOD_BACK = {2: (14, "AAAA"), 3: (12, "AABBBBAA"), 4: (11, "AFFBBBDDDA"),
             5: (10, "AFFBBBBBDDDA"), 6: (9, "AFFBBBBBBBDDDA"), 7: (9, "AFFBBBBDBBBDDA"),
             8: (9, "AFFBBBBDBBBDDA"), 9: (9, "AFFBBBBDBBBDDA"), 10: (9, "AFBBBBBDBBBDDA"),
             11: (9, "AFBBBBBDBBBDDA"), 12: (10, "AFBBBBDBBDDA"), 13: (10, "ADFBBBDBDDGA")}
CLOAK_BACK = {14: (10, "AFBBBBBBBDDA"), 15: (10, "AFBBBBBBBDDA"), 16: (10, "AFBBBBBBBDDA"),
              17: (9, "AFFBBBBBBBDDGA"), 18: (9, "AFFBBBBBBBDDGA"), 19: (9, "AFFBBBBBBBDDGA"),
              20: (9, "AFBBBBBBBBDDGA"), 21: (9, "AFBBBDBBBDDDGA"), 22: (8, "AWFBBBDBBBDDGGA"),
              23: (8, "AWBBBBDBBBDDGGA"), 24: (8, "AWBBBADBBADDGGA")}
QUIVER_BACK = {8: (22, "AA"), 9: (21, "ACEA"), 10: (20, "ACEACA"), 11: (19, "AEAACA"),
               12: (19, "AHHAA"), 13: (18, "AMNHA"), 14: (17, "AMNHA"), 15: (16, "AMNHA"),
               16: (16, "AMNHA"), 17: (15, "AMQHA"), 18: (14, "AMNHA"), 19: (14, "AMNHA"),
               20: (13, "AMNHA"), 21: (13, "AMHA"), 22: (13, "AAA")}

# Side, facing right
SIDE_QUIVER = {7: (6, "AA"), 8: (5, "AECA"), 9: (5, "ACEAA"), 10: (6, "AAHA"), 11: (7, "ANHA"),
               12: (7, "AMNHA"), 13: (8, "AMNHA"), 14: (8, "AMNHA"), 15: (9, "AMNHA"),
               16: (10, "AMNHA"), 17: (10, "AAAA")}
HOOD_SIDE = {2: (13, "AAAAA"), 3: (11, "AABBBBBAA"), 4: (10, "ADBBBBFFFFA"),
             5: (9, "ADDBBBBFFFFFA"), 6: (8, "ADDBBBBBBFFFFA"), 7: (7, "ADDDBBBBBFFFFFA"),
             8: (9, "ADDBBBBGGGGGA"), 9: (10, "ADBBBGAAAAAA"), 10: (11, "ADBBGAIIIJA"),
             11: (11, "ADBBGAILIJA"), 12: (12, "ADBBAIIIJA"), 13: (12, "ADBBBAAAA")}
BODY_SIDE = {14: (12, "ADBBBFFA"), 15: (11, "ADBMMNNA"), 16: (11, "ADBMNQNA"),
             17: (10, "ADBBMNNNA"), 18: (10, "ADBBMNQNA"), 19: (9, "ADDBBMNNNA"),
             20: (9, "ADDBBMNNHA"), 21: (9, "ADDBTTUVPA"), 22: (8, "ADDBBBBBMHA"),
             23: (8, "ADDBBABBBDA"), 24: (7, "ASDDBAAAAAAA")}
LEGS_SIDE = {25: (7, "ASSA.ATUUPATUA"), 26: (8, "AAA.ARMMNAMMA"), 27: (12, "AMNNHANNA"),
             28: (12, "AMNNHAMNHA"), 29: (12, "AMNNNAMNNHA"), 30: (12, "AAAAAAAAAAA")}


def turn(rows):
    """A three quarter view: everything inside the outline slid toward the right."""
    out = [list(row) for row in rows]
    for y in range(2, 24):
        slide = 2 if y < 14 else 1
        inside = [x for x, ch in enumerate(rows[y]) if ch not in ".A"]
        for x in inside:
            source = x - slide
            while source not in inside and source < x:
                source += 1
            out[y][x] = rows[y][source]
    return ["".join(row) for row in out]


FRONT_ROWS = grid(QUIVER_PEEK, HOOD_FRONT, BODY_FRONT, LEGS_FRONT)
BACK_ROWS = grid(HOOD_BACK, CLOAK_BACK, LEGS_FRONT, QUIVER_BACK)
SIDE_ROWS = grid(SIDE_QUIVER, HOOD_SIDE, BODY_SIDE, LEGS_SIDE)

# Poses: (turn, bow hand, drawing hand, its elbow, pull, arrow on the string, tip).
# Hands are (out to the right, forward, height); `tip` leans the top of the bow forward,
# as it does when the string has gone. The first number is only there for charsheet.py to
# take the torso's twist from.
REST = (0, (-8, 3, 10), (7, 1, 10), (9, -1, 12), None, False, 0)
NOCK = (0, (-1, 11, 13), (0, 6, 13), (9, 1, 12), 0.0, True, 0)
HALF = (0, (-1, 11, 13), (1, 2, 14), (11, -1, 14), 0.55, True, 0)
FULL = (0, (-1, 11, 13), (2, FULL_NOCK, 14), (10, -8, 15), 1.0, True, 0)
LOOSE = (0, (-2, 14, 13), (8, -10, 15), (12, -5, 13), -0.35, False, 4)
FOLLOW = (0, (-3, 13, 11), (9, -8, 13), (11, -3, 11), 0.0, False, 9)

# the torso turns side on to draw; the string's leaving throws it back
AIM = dict(twist=45)
DRAWING = dict(twist=45, lean=-1)
DRAWN = dict(twist=45, lean=-2, dip=1)
THROWN = dict(twist=45, lean=-4, lunge=-2)
SETTLING = dict(twist=45, lean=-2, lunge=-1)


class Ranger(Character):
    skins = {"ranger": {}}
    colors = COLORS
    directions = SIXTEEN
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
    rest = REST
    attacks = [
        ("nock", NOCK, False, AIM),
        ("half", HALF, False, DRAWING),
        ("full", FULL, False, DRAWN),
        ("loose", LOOSE, True, THROWN),
        ("follow", FOLLOW, False, SETTLING),
    ]

    def held(self, facing, pose, skin):
        turn_by, bow_hand, draw_hand, elbow, pull, arrow, tip = pose
        aim = facing + turn_by          # where the Ranger really faces, whatever the torso does
        resting = pull is None

        def at(across, forward, z):
            return project(*body_point(aim, across, forward, z), FLAT)

        def depth(across, forward):
            return body_point(aim, across, forward, 0)[1]

        parts = []

        def part(layer, how_near, over_head=False):
            place = FRONT if how_near > -1 else BEHIND
            if place == FRONT and not over_head:
                place = UNDER_HEAD
            parts.append((how_near, layer, place))

        for side, hand, bend_at in ((-1, bow_hand, None), (1, draw_hand, elbow)):
            shoulder = body_point(facing, side * SHOULDER_OUT, 0, SHOULDER_HEIGHT)
            s = project(*shoulder, DEPTH)
            f = at(*hand)
            if bend_at:
                e = at(*bend_at)
            else:
                e = ((s[0] + f[0]) / 2, (s[1] + f[1]) / 2 + 1)
            arm = blank()
            for a, b, colors in ((s, e, ("6fae4c", "2b5424")), (e, f, ("b07a48", "5c3820"))):
                line(arm, (a[0] - 1, a[1]), (b[0] - 1, b[1]), opaque(colors[1]), 3)
                line(arm, (a[0] - 1, a[1] - 1), (b[0] - 1, b[1] - 1), opaque(colors[0]), 2)
            line(arm, (f[0] - 1, f[1] - 1), (f[0] - 1, f[1] - 1), opaque("f0c49a"), 3)
            part(outline(arm), depth(hand[0], hand[1]), over_head=side == 1 and not resting)

        # the bow: two limbs from the grip, bent back more the further it is drawn
        across, forward, z = bow_hand
        cant = math.radians(-14 if resting else CANT)
        curve = 4 + 4 * max(0, pull or 0)

        def limb(t):        # t from -1 (the lower end) to 1 (the upper)
            return (across + t * LIMB * math.sin(cant),
                    forward - curve * t * t + tip * t,
                    z + t * LIMB * math.cos(cant))

        bow = blank()
        points = [at(*limb(i / 6)) for i in range(-6, 7)]
        for a, b in zip(points, points[1:]):
            line(bow, (a[0] - 1, a[1] - 1), (b[0] - 1, b[1] - 1), opaque("875630"), 3)
        for a, b in zip(points, points[1:]):
            line(bow, (a[0] - 1, a[1] - 1), (b[0] - 1, b[1] - 1), opaque("d6a35c"), 2)
        bow = outline(bow)
        top, bottom = points[-1], points[0]
        string = opaque("e8eef4")
        if arrow:       # drawn back to the hand
            nock = at(*draw_hand)
        else:           # straight, or bulged forward just after the string has gone
            middle = [(a + b) / 2 for a, b in zip(limb(1), limb(-1))]
            nock = at(middle[0], middle[1] + (5 if (pull or 0) < 0 else 0), middle[2])
        line(bow, top, nock, string)
        line(bow, nock, bottom, string)
        part(bow, depth(across, forward))

        if arrow:
            tail = (draw_hand[0], draw_hand[1], ARROW_HEIGHT)
            point = (draw_hand[0] * 0.2, draw_hand[1] + ARROW, ARROW_HEIGHT)
            layer = blank()
            a, b = at(*tail), at(*point)
            line(layer, (a[0] - 0.5, a[1] - 0.5), (b[0] - 0.5, b[1] - 0.5), opaque("f2e2b8"), 2)
            # the head, and the fletching by the hand
            length = math.hypot(b[0] - a[0], b[1] - a[1]) or 1
            dx, dy = (b[0] - a[0]) / length, (b[1] - a[1]) / length
            for back, wide in ((0, 0), (1, 1), (2, 1)):
                for side in range(-wide, wide + 1):
                    line(layer, (b[0] - dx * back - dy * side - 0.5, b[1] - dy * back + dx * side - 0.5),
                         (b[0] - dx * back - dy * side - 0.5, b[1] - dy * back + dx * side - 0.5),
                         opaque("e8eef4"), 1)
            for back in (1, 2, 3):
                for side in (-2, -1, 1, 2):
                    x = a[0] + dx * (back - abs(side) + 1) - dy * side
                    y = a[1] + dy * (back - abs(side) + 1) + dx * side
                    line(layer, (x - 0.5, y - 0.5), (x - 0.5, y - 0.5),
                         opaque("d8564a" if back != 2 else "f2eee0"), 1)
            part(outline(layer), depth(point[0], point[1]) + 0.5)

        # the farther things first, so the nearer ones are drawn over them
        return [(layer, place) for _, layer, place in sorted(parts, key=lambda p: p[0])]

    def swept(self, facing, before, after):
        """Streaks off the bow as the arrow leaves it."""
        (_, _), (pose, _) = before, after
        layer = blank()
        grip = pose[1]
        for offset, reach in ((-3.5, 15), (0, 24), (3.5, 15)):
            for i in range(int(reach * 2)):
                t = i / (reach * 2)
                x, y, z = body_point(facing, grip[0] + offset, grip[1] + 3 + reach * t, ARROW_HEIGHT)
                px, py = (int(v) for v in project(x, y, z, FLAT))
                alpha = int(235 * (1 - t) ** 0.7 * (1 if offset == 0 else 0.7))
                if alpha > 20 and 0 <= px < CELL and 0 <= py < CELL:
                    layer[py][px] = (255, 255, 255, alpha)
        return layer


if __name__ == "__main__":
    Ranger().run()
