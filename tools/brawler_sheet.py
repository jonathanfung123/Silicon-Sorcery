"""The Brawler's sheets: the Brawler throwing punches, one sheet for each skin.

    python3 tools/brawler_sheet.py                  # writes every sheet
    python3 tools/brawler_sheet.py --preview DIR    # also writes enlarged copies to DIR

See charsheet.py for the layout every character's sheet shares. The front view is cut
from each skin's own picture (sprites/<skin>.png) without its gloves; the back and
three-quarter views are worked out from it, and the side view is drawn below. Both arms
and gloves are drawn in 3D, so the punches reach out in every direction. The combo is
right, left, right, left, then a swinging right hook (brawler.lua plays them).
"""

import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import png  # noqa: E402
from charsheet import (Character, OUTLINE, blank, body_point, line, opaque, outline,  # noqa: E402
                       project, turned, BODY_AT, CELL, FLAT, DEPTH, BEHIND, FRONT)

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

SHOULDER_HEIGHT = 15
SHOULDER_OUT = 6
FIST = 4.6                  # radius of a glove
FIST_OUT = 5.6              # ...at the end of a punch
UPPER_ARM, FOREARM = 6, 11       # a bent arm's two halves, shoulder to elbow to glove
BENT_DEPTH = 0.85           # how much of a step toward the viewer shows in a bent arm
BODY_LEFT, BODY_RIGHT = 10, 21      # columns of the picture that aren't arms

# The side view, from the neck down. 1 to 3: the torso, light to dark; 4 5: belt;
# 6: trunks; 7: shins; 8 9: boots
SIDE_BODY = [
    "............AAAAAAA.............",
    "...........A1122233A............",
    "..........A111222233A...........",
    "..........A111222233A...........",
    "..........A112222233A...........",
    "..........A112222333A...........",
    "...........A12222333A...........",
    "...........A12222233A...........",
    "...........A44444455A...........",
    "...........A66666666A...........",
    "...........A66AAAA66A...........",
    "...........A77A..A77A...........",
    "...........A88A..A88A...........",
    "...........A89A..A89A...........",
    "...........A89A..A89A...........",
    "...........A899A.A899A..........",
    "...........AAAAA.AAAAA..........",
    "................................",
]
# The side of each head (rows 0 to 13), in the letters of HEAD_COLORS
SIDE_HEADS = {
    "brawler": [
        "................................",
        "................................",
        "............AAAAAAAA............",
        "...........ABBCCCCDDA...........",
        "..........ABCCCCCCCCDA..........",
        "..........ACCCCCCCCCCA..........",
        "..........ACCCCCCCCCCA..........",
        "........AAEEEEEEEEEEEA..........",
        ".......AFGAFFFFFFFFFFA..........",
        ".......AGA.ACCCCHHAAHA..........",
        "........A..ACCHHHHJJHHA.........",
        "...........ACCHHHHHHHA..........",
        "............AHHHHHMMA...........",
        ".............AHHHHHA............",
    ],
    "brawler_endoskeleton": [
        "................................",
        "................................",
        "................................",
        ".............AAAAAA.............",
        "...........AABBBEECAA...........",
        "..........ABBDDEEEECCA..........",
        ".........ABBBEEEEEEECA..........",
        ".........ABBEEEEEEEECA..........",
        ".........ABBEEEEEFFFCA..........",
        ".........ABBEEEEEGHFCA..........",
        ".........ABBCCEEEFFECA..........",
        "..........ABCCEEEEIIA...........",
        "...........ACCEEEEEA............",
        "............ACIEIEIA............",
    ],
    "brawler_boxer": [
        "................................",
        "............A...A...A...........",
        "...........ABA.ABA.ABA..........",
        ".......A..ABBBABBBABBA..........",
        "......ABAACCCBBBBBBBBA..........",
        ".......ABCCCBBBBBBBBBA..........",
        "........ACCCBBBBBBBBBA..........",
        ".........ACBBBBBBBBBDA..........",
        ".........ABBBBBBEEEEEA..........",
        "..........ABBBEEEEHHEA..........",
        "..........ABBFEEEEIIEA..........",
        "...........AGFEEEEEEEA..........",
        "............AGFEEEJJA...........",
        ".............AGFEEEA............",
    ],
    "brawler_luchador": [
        "................................",
        "................................",
        "................................",
        ".............AAAAAA.............",
        "...........AABBCCCDAA...........",
        "..........ABBBEEEEDDDA..........",
        ".........ABBBBBEEFEEDA..........",
        ".........ABEBBBBBEEBDA..........",
        ".........ABBEBBBBBBBDA..........",
        ".........ABEBBBBEEEEDA..........",
        ".........ABBEBBBBGHGDA..........",
        ".........ABBBBBBBBBBDA..........",
        "..........ADBBBBBIIJA...........",
        "...........ADDBBIKKA............",
    ],
}

# Each skin: how its back and side are colored (letters of its own picture's palette,
# given as colors), and its gloves and arms
SKINS = {
    "brawler": dict(
        side=dict(zip("123456789", ["f2c196", "d2976a", "a26a46", "ffe58a", "e6b22e", "363b4f",
                                    "d9d2c2", "7a4a30", "573320"])),
        back=["ee5a4c", "c4332e", "871c20"], hair=["6a4630", "4a2e1e", "2f1c13"], band=((7, 8), None),
        neck="d2976a", glove=["e9eef7", "b3bccd", "6d778f"], cuff="ee5a4c",
        arm=["b3bccd", "6d778f"]),
    "brawler_endoskeleton": dict(
        side=dict(zip("123456789", ["eef2f8", "b4bccb", "6c7589", "4a5164", "333949", "4a5164",
                                    "b4bccb", "eef2f8", "6c7589"])),
        back=["b4bccb", "4a5164", "333949"], hair=["eef2f8", "b4bccb", "6c7589"], band=None,
        neck="4a5164", glove=["eef2f8", "b4bccb", "6c7589"], cuff="ff2a24",
        arm=["b4bccb", "6c7589"]),
    "brawler_boxer": dict(
        side=dict(zip("123456789", ["8cf29a", "3ecf59", "21813a", "ffffff", "ece8e0", "3ecf59",
                                    "d2976a", "ece8e0", "2d2935"])),
        back=["8cf29a", "3ecf59", "21813a"], hair=["4a4452", "2d2935", "1a1720"], band=None,
        neck="d2976a", glove=["8cf29a", "3ecf59", "21813a"], cuff="ffffff",
        arm=["f2c196", "d2976a"]),
    "brawler_luchador": dict(
        side=dict(zip("123456789", ["e8a878", "c4824f", "925832", "ffe58a", "e6b22e", "2c58c4",
                                    "e6b22e", "ff5a4c", "d8252c"])),
        back=["e8a878", "c4824f", "925832"], hair=["ff5a4c", "d8252c", "8c0f18"], band=None,
        neck="925832", glove=["ffffff", "ece8e0", "bdb8ac"], cuff="d8252c",
        arm=["e8a878", "925832"]),
}
for _name, _skin in SKINS.items():
    _skin["name"] = _name
HEAD_COLORS = {     # each skin's picture palette, for the letters of SIDE_HEADS
    "brawler": dict(A=OUTLINE, B="4a2e1e", C="6a4630", D="2f1c13", E="ee5a4c", F="c4332e",
                    G="871c20", H="d2976a", J="2b2030", M="8a4a3a"),
    "brawler_endoskeleton": dict(A=OUTLINE, B="eef2f8", C="6c7589", D="ffffff", E="b4bccb",
                                 F="20242f", G="ff6a5a", H="ff2a24", I="333949"),
    "brawler_boxer": dict(A=OUTLINE, B="2d2935", C="4a4452", D="1a1720", E="f2c196", F="d2976a",
                          G="a26a46", H="6a4630", I="2b2030", J="b4685a"),
    "brawler_luchador": dict(A=OUTLINE, B="ff5a4c", C="ffe58a", D="8c0f18", E="e6b22e",
                             F="d8252c", G="ffffff", H="201820", I="e8a878", J="925832",
                             K="8a3a30"),
}

# Poses: (turn, right fist, left fist), each fist as (out to the right, forward, height),
# then for a bent arm where its elbow is held, as (out to the right, forward).
# The first number is only there for charsheet.py to take the torso's twist from.


def mirror(pose):
    def other(hand):
        out = (-hand[0],) + hand[1:3]
        return out + (-hand[3], hand[4]) if len(hand) > 3 else out
    _, right, left = pose
    return (0, other(left), other(right))


GUARD = (0, (10, 3, 11), (-10, 3, 11))
COCKED = (0, (10, -6, 15), (-6, 8, 15))         # right fist drawn right back
THROWN = (0, (3, 14.5, 15), (-10, 1, 14))       # ...and thrown straight out
DRAWN = (0, (4, 12, 15), (-10, 1, 14))
# The right hook: the arm stays bent, the elbow up level with the fist
HOOK_BACK = (0, (16, -1, 15, 13, -8), (-5, 9, 15))      # wound out behind the right side...
HOOK_COMING = (0, (12, 12, 15, 15, 0), (-8, 6, 15))     # ...whipped round...
HOOK_ACROSS = (0, (0, 15, 15, 13, 10), (-10, 1, 14))    # ...forearm across the front...
HOOK_PAST = (0, (-12, 8, 15, 1, 14), (-11, -5, 13))     # ...and on over the far shoulder

# `stride` steps the feet apart, the left one forward (negative: the right one)
WIND = dict(twist=45, lean=-2, dip=1, stride=-1)
STRIKE = dict(twist=-45, lunge=5, lean=3, dip=1, stride=3)
RECOVER = dict(twist=-45, lunge=3, lean=2, dip=1, stride=2)


def flipped(body):
    return dict(body, twist=-body.get("twist", 0), stride=-body.get("stride", 0))


def along(start, toward, length):
    """The point `length` from `start` on the way to `toward`."""
    far = math.dist(start, toward) or 1
    return tuple(a + (b - a) * length / far for a, b in zip(start, toward))


class Brawler(Character):
    skins = SKINS
    bodies = {d: dict(hip=24, split=16) for d in ("S", "SE", "E", "NE", "N")}
    rest = GUARD
    attacks = [
        ("punch1a", COCKED, False, WIND),
        ("punch1c", THROWN, True, STRIKE),
        ("punch1d", DRAWN, False, RECOVER),
        ("punch2a", mirror(COCKED), False, flipped(WIND)),
        ("punch2c", mirror(THROWN), True, flipped(STRIKE)),
        ("punch2d", mirror(DRAWN), False, flipped(RECOVER)),
        # the hook turns the whole body: coiled low over the back foot, then uncoiling
        # hips first and stepping through until the other shoulder leads
        ("hook3a", HOOK_BACK, False, dict(twist=90, lean=-2, dip=3, stride=-3)),
        ("hook3b", HOOK_COMING, True, dict(twist=45, lunge=3, lean=1, dip=3)),
        ("hook3c", HOOK_ACROSS, True, dict(lunge=6, lean=3, dip=2, stride=3)),
        ("hook3d", HOOK_PAST, True, dict(twist=-90, lunge=7, lean=3, dip=2, stride=4)),
    ]
    # brawler.lua's PUNCH_REACH and HOOK_ARC, HOOK_REACH, for the --hits previews
    hits = {"punch1c": (24, 105), "punch2c": (24, 105), "hook3b": (160, 80), "hook3c": (160, 80),
            "hook3d": (160, 80)}
    holds = {"hook3d": 0.3}

    # The body

    def picture(self, skin):
        """The skin's front view without the arms, as rows of colors."""
        _, _, pixels = png.read(os.path.join(ROOT, "sprites", skin["name"] + ".png"))
        grid = [[pixels[y][x] if pixels[y][x][3] else None for x in range(32)] for y in range(32)]
        for y in range(14, 32):
            for x in range(32):
                if not BODY_LEFT <= x <= BODY_RIGHT:
                    grid[y][x] = None
                elif x in (BODY_LEFT, BODY_RIGHT) and grid[y][x] and y < 24:
                    grid[y][x] = opaque(OUTLINE)
        return grid

    def frame(self, direction, facing, legs, pose, previous, skin, around, body=None):
        self.stepping = (facing, (body or {}).get("stride", 0))
        return super().frame(direction, facing, legs, pose, previous, skin, around, body)

    def body_layers(self, direction, legs, skin):
        """The legs also step apart for a blow: sheared from the hips, so they stay on."""
        head, top, bottom = super().body_layers(direction, legs, skin)
        facing, stride = getattr(self, "stepping", (0, 0))
        if not stride:
            return head, top, bottom
        fx, fy = math.cos(math.radians(facing)), math.sin(math.radians(facing))
        # the body art is mirrored after this for some turns, so mirror the step to match
        if turned(facing)[1]:
            fx = -fx
        hip, middle = BODY_AT[1] + self.bodies[direction]["hip"], CELL // 2
        out = blank()
        for y in range(CELL):
            down = max(0, min(1, (y - hip + 1) / 6))
            for x in range(CELL):
                if bottom[y][x][3]:
                    lead = 1 if x >= middle else -1         # the left leg is on the right, from the front
                    if direction in ("N", "NE"):
                        lead = -lead
                    dx = round((fx * lead * stride + lead * abs(stride) * 0.35) * down)
                    dy = round(fy * lead * stride * 0.35 * down)
                    if 0 <= x + dx < CELL and 0 <= y + dy < CELL:
                        out[y + dy][x + dx] = bottom[y][x]
        return head, top, out

    def body_grid(self, direction, skin):
        if direction == "E":
            heads = HEAD_COLORS[skin["name"]]
            colors = dict(skin["side"], A=OUTLINE)
            return ([[opaque(heads[c]) if c != "." else None for c in row] for row in SIDE_HEADS[skin["name"]]]
                    + [[opaque(colors[c]) if c != "." else None for c in row] for row in SIDE_BODY])
        grid = self.picture(skin)
        if direction in ("N", "NE"):
            grid = self.back(grid, skin)
        if direction in ("SE", "NE"):       # turned: what is on the body moves round it
            grid = self.turn(grid)
        return grid

    def back(self, grid, skin):
        """The same outline seen from behind: hair or helmet, and the back."""
        out = [row[:] for row in grid]
        belt = 22
        for y in range(belt):
            solid = [x for x in range(32) if grid[y][x]]
            if not solid:
                continue
            left, right = min(solid), max(solid)
            for x in solid:
                edge = any(not (0 <= x + dx < 32 and 0 <= y + dy < 32 and grid[y + dy][x + dx])
                           for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)))
                if edge:
                    continue
                across = (x - left) / max(1, right - left)
                shade = 0 if across < 0.3 else 1 if across < 0.7 else 2
                if y < 13:
                    colors = skin["hair"]
                    if skin["name"] == "brawler" and y in (7, 8):
                        colors = skin["back"]       # the headband goes all the way round
                    if skin["name"] == "brawler_luchador" and x in (15, 16) and y % 2 == 0:
                        colors, shade = ["ffe58a", "e6b22e", "a9781a"], 1     # the mask's lacing
                    if skin["name"] == "brawler_endoskeleton" and x == 16 and y > 4:
                        shade = 2
                    out[y][x] = opaque(colors[shade])
                elif y == 13:
                    out[y][x] = opaque(skin["neck"])
                elif y == 14:
                    out[y][x] = opaque(OUTLINE)
                else:
                    if x in (15, 16) and y < belt - 1:
                        shade = 2               # down the spine
                    if skin["name"] == "brawler_endoskeleton" and y % 2:
                        shade = 2               # ribs
                    out[y][x] = opaque(skin["back"][shade])
        return out

    def turn(self, grid):
        """A three quarter view: everything inside the outline slid toward the right."""
        out = [row[:] for row in grid]
        ink = opaque(OUTLINE)
        for y in range(24):
            slide = 2 if y < 14 else 1
            inside = [x for x in range(32) if grid[y][x] and grid[y][x] != ink]
            if not inside:
                continue
            for x in inside:
                source = x - slide
                while source not in inside and source < x:
                    source += 1
                out[y][x] = grid[y][source]
        return out

    # The arms

    def held(self, facing, pose, skin):
        turn, right, left = pose
        aim = facing + turn         # where the character really faces, whatever the torso does
        out = []
        for side, hand in ((1, right), (-1, left)):
            across, forward, z = hand[:3]
            shoulder = body_point(facing, side * SHOULDER_OUT, 0, SHOULDER_HEIGHT)
            fist = body_point(aim, across, forward, z)
            stretch = math.dist(shoulder, fist)
            if len(hand) > 3:
                # a hook: the pose says which way each half of the arm points, and the
                # halves keep their own lengths
                held_at = body_point(aim, hand[3], hand[4], z)
                elbow = along(shoulder, held_at, UPPER_ARM)
                reach = along(held_at, fist, FOREARM)
                fist = tuple(e + r - h for e, r, h in zip(elbow, reach, held_at))
                # all three seen from the shoulder, so neither half stretches up the screen
                s = project(*shoulder, DEPTH)
                e, f = ((s[0] + p[0] - shoulder[0], s[1] + (p[1] - shoulder[1]) * BENT_DEPTH - (p[2] - shoulder[2]))
                        for p in (elbow, fist))
            else:
                elbow = [(a + b) / 2 for a, b in zip(shoulder, fist)]
                bend = max(0, 14 - stretch) * 0.45
                out_x, out_y, _ = body_point(facing, side, 0, 0)
                elbow = (elbow[0] + out_x * bend, elbow[1] + out_y * bend, elbow[2] - bend * 0.6)
                s = project(*shoulder, DEPTH)
                e = project(*elbow, (DEPTH + FLAT) / 2)
                f = project(*fist, FLAT)

            layer = blank()
            light, dark = (opaque(c) for c in skin["arm"])
            for a, b in ((s, e), (e, f)):
                line(layer, (a[0] - 1, a[1] - 1), (b[0] - 1, b[1] - 1), dark, 4)
                line(layer, (a[0] - 1, a[1] - 1), (b[0] - 1, b[1] - 1), light, 3)
            arm = outline(layer)
            glove = outline(self.glove(f, e, FIST_OUT if forward > 11 and len(hand) == 3 else FIST, skin))
            for y in range(CELL):
                for x in range(CELL):
                    if glove[y][x][3]:
                        arm[y][x] = glove[y][x]
            # behind the body when it is on the far side of it
            place = FRONT if fist[1] * 0.7 + shoulder[1] * 0.3 > -1 else BEHIND
            out.append((fist[1], arm, place))
        # the farther arm first, so the nearer one is drawn over it
        return [(arm, place) for _, arm, place in sorted(out, key=lambda part: part[0])]

    def glove(self, at, elbow, radius, skin):
        """A big round glove at `at`, lit from above, with its cuff toward the elbow."""
        layer = blank()
        light, mid, dark = (opaque(c) for c in skin["glove"])
        dx, dy = elbow[0] - at[0], elbow[1] - at[1]
        length = math.hypot(dx, dy) or 1
        dx, dy = dx / length, dy / length
        for y in range(int(at[1] - radius) - 1, int(at[1] + radius) + 2):
            for x in range(int(at[0] - radius) - 1, int(at[0] + radius) + 2):
                ox, oy = x + 0.5 - at[0], y + 0.5 - at[1]
                if math.hypot(ox, oy) > radius or not (0 <= x < CELL and 0 <= y < CELL):
                    continue
                if ox * dx + oy * dy > radius * 0.5:
                    colour = opaque(skin["cuff"])
                else:
                    slope = (ox * 0.4 + oy) / radius
                    colour = light if slope < -0.35 else mid if slope < 0.35 else dark
                layer[y][x] = colour
        return layer

    def swept(self, facing, before, after):
        """Speed streaks behind whichever fist was just thrown: straight for a punch,
        round the front for the hook."""
        (before, twist_before), (after, twist_after) = before, after
        layer = blank()
        hand = 1 if abs(after[1][1] - before[1][1]) + abs(after[1][0] - before[1][0]) >= \
            abs(after[2][1] - before[2][1]) + abs(after[2][0] - before[2][0]) else 2
        a, b = before[hand], after[hand]
        straight = abs(a[0] - b[0]) < 10

        def at(t):
            if straight:
                across, forward = b[0], a[1] + (b[1] - a[1]) * t
            else:       # round an arc, not through the chest
                angle_a, angle_b = math.atan2(a[0], a[1]), math.atan2(b[0], b[1])
                angle = angle_a + (angle_b - angle_a) * t
                far = math.hypot(a[0], a[1]) + (math.hypot(b[0], b[1]) - math.hypot(a[0], a[1])) * t
                across, forward = far * math.sin(angle), far * math.cos(angle)
            return body_point(facing, across, forward, a[2] + (b[2] - a[2]) * t)

        steps = 80
        sx, sy, _ = body_point(facing, 1, 0, 0)
        for i in range(steps + 1):
            t = i / steps
            x, y, z = at(t)
            for offset in (-3.5, 0, 3.5):
                if straight:
                    px, py = project(x + sx * offset, y + sy * offset, z, FLAT)
                else:
                    px, py = project(x, y, z + offset * 0.6, FLAT)
                alpha = int(235 * t ** 1.5 * (1 if offset == 0 else 0.6))
                px, py = int(px), int(py)
                if alpha > 20 and 0 <= px < CELL and 0 <= py < CELL and layer[py][px][3] < alpha:
                    layer[py][px] = (255, 255, 255, alpha)
        return layer


if __name__ == "__main__":
    Brawler().run()
