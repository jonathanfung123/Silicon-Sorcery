"""The Guardian's sheet: an armoured knight with a heater shield on the left arm.

    python3 tools/guardian_sheet.py                  # writes the sheet and the picture
    python3 tools/guardian_sheet.py --preview DIR    # also writes enlarged copies to DIR

See charsheet.py for the layout every character's sheet shares. The body is the
Warrior's (warrior_sheet.py), recolored in the Guardian's blue and white; the left arm
comes off it and holds the shield, which is built in 3D as a flat plate so it turns with
every direction. The right hand hangs empty. The frames are a bash (pulled back, thrust
out, recovered) and the block, the shield raised in front (guardian.lua plays them).
A placeholder until the Guardian has a body of his own.
"""

import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from charsheet import (blank, body_point, direction, line, opaque, outline, project, stamp,  # noqa: E402
                       DEPTH, BEHIND, FRONT, UNDER_HEAD)
from warrior_sheet import Warrior, ORIGINAL, SHOULDER_HEIGHT, SHOULDER_OUT  # noqa: E402

SHIELD_W = 11               # across, at the top
SHIELD_H = 14               # top to the point
POINT = 1.7                 # how sharply the lower half narrows to the point (1 is straight)
RIM = 1.0                   # the steel rim round the face
TOWARD_VIEWER = 0.6         # the face is turned this far toward the viewer, so it reads from the side

# The Original Warrior's parts, recolored: steel armour, a blue tunic, cape and crest,
# gold trim and a gold cross
GUARDIAN = dict(ORIGINAL, **{
    "E": "e4ebf5", "G": "a6b3c9", "F": "5d6984",    # steel
    "B": "4f86d6", "D": "2f5ea8", "C": "1c3a6e",    # tunic
    "x": "4f86d6", "y": "2f5ea8", "z": "1c3a6e",    # cape
    "p": "ffffff", "q": "d7dde8", "r": "9aa4b8",    # a white crest
    "u": "ffe58a", "v": "e6b22e", "w": "a9781a",    # the cross on the tunic
    "J": "bfe3ff",                                  # eyes
})

SKINS = {
    "guardian": dict(colors={}, still=True),
}

# Where the shield is for a pose: (turn, elevation, forward, height, out) where turn and
# elevation are the way its face points from where the Guardian faces (positive toward
# its right hand, and above level), forward how far in front of the body its middle is,
# height how far above the ground and out how far toward the left hand.
REST = (-40, 0, 4, 10, 6)


def plate_axes(facing, turn, elevation):
    """The shield's face normal, the way across its face and the way up it. The face
    is turned a little toward the viewer, as sprites cheat, so that from the side it shows
    rather than standing edge on."""
    nx, ny, nz = direction(facing, turn, elevation)
    ny += TOWARD_VIEWER
    length = math.sqrt(nx * nx + ny * ny + nz * nz)
    nx, ny, nz = nx / length, ny / length, nz / length
    ax, ay = -ny, nx                            # across: level, square to the normal
    length = math.hypot(ax, ay) or 1
    ax, ay = ax / length, ay / length
    # up the face: square to both, leaning back as the face tips up
    ux, uy, uz = -nz * ay, nz * ax, nx * ay - ny * ax
    if uz < 0:
        ux, uy, uz = -ux, -uy, -uz
    return (nx, ny, nz), (ax, ay, 0), (ux, uy, uz)


class Guardian(Warrior):
    colors = GUARDIAN
    skins = SKINS
    rest = REST
    # The bash pulls the shield in and back, then drives it straight out at chest height,
    # the whole body stepping in behind it; the block holds it up square in front, high
    # enough to cover the chest, the body crouched a little behind it.
    attacks = [
        ("bash_a", (-30, 0, 1, 11, 7), False, dict(twist=-45, lean=-2)),   # pulled back
        ("bash_b", (0, 0, 10, 13, 2), False, dict(lunge=5, lean=3)),       # driven out
        ("bash_c", (-15, 0, 7, 12, 4), False, dict(lunge=3, lean=1)),      # recovering
        ("block", (0, 10, 7, 14, 1), False, dict(dip=1)),                  # raised in front
    ]
    eyes = {"S": [(13.5, 11.5), (18.5, 11.5)], "SE": [(15.5, 11.5), (20.5, 11.5)], "E": [(19.5, 11.5)]}
    # guardian.lua's BASH_ARC and BASH_REACH, for the --hits previews
    hits = {"bash_b": (100, 60)}
    shows = {}
    # guardian.lua's BASH_TIMES: the thrust lingers a moment
    holds = {"bash_b": 0.1}

    def effects(self, skin):
        return {}                   # guardian.lua draws its own bash cone

    def swept(self, facing, before, after):
        return None

    def held(self, facing, pose, skin):
        """The shield with the left arm behind it, and the empty right arm, each outlined
        and placed in front of or behind the body."""
        colors = self.palette(skin)
        turn, elevation, forward, height, out = pose
        normal, across, up = plate_axes(facing, turn, elevation)
        cx, cy, cz = body_point(facing, -out, forward, height)

        # the left arm, from its shoulder to the middle of the shield's back
        arm = blank()
        s = project(*body_point(facing, -SHOULDER_OUT, 0, SHOULDER_HEIGHT), DEPTH)
        h = project(cx - normal[0] * 1.5, cy - normal[1] * 1.5, cz - normal[2] * 1.5, DEPTH)
        line(arm, s, h, opaque(colors["G"]), 3)
        line(arm, s, h, opaque(colors["E"]))
        stamp(arm, s[0] - 1, s[1] - 1, opaque(colors["E"]), 3)
        stamp(arm, s[0] - 1, s[1] + 1, opaque(colors["G"]), 3)

        # the plate: a heater shield, its face toward the viewer when it points south
        shield = blank()
        facing_viewer = normal[1] > -0.15
        half_w, half_h = SHIELD_W / 2, SHIELD_H / 2
        v = -half_h
        while v <= half_h:
            # wide and square above the middle, narrowing to a point below
            below = max(0, -v) / half_h
            width = half_w * (1 - below ** POINT) if v < 0 else half_w
            u = -width
            while u <= width:
                rim = width - abs(u) < RIM or half_h - v < RIM or (v < 0 and width < RIM * 1.5)
                if not facing_viewer:
                    colour = colors["F"] if rim else colors["M"]        # the back: leather straps on wood
                    if abs(v) < 1 and abs(u) < half_w - 2:
                        colour = colors["L"]
                elif rim:
                    colour = colors["E"] if u < 0 else colors["G"]      # steel, lit from the left
                elif abs(u) < 1 or abs(v - half_h * 0.3) < 1:
                    colour = colors["u"] if u < 0 else colors["v"]      # a gold cross
                else:
                    colour = colors["B"] if u < 0 else colors["D"]      # the blue field
                px = cx + across[0] * u + up[0] * v
                py = cy + across[1] * u + up[1] * v
                pz = cz + up[2] * v
                stamp(shield, *project(px, py, max(0, pz), DEPTH), opaque(colour))
                u += 0.5
            v += 0.5

        # the right arm, hanging empty at the side with a gloved hand
        right = blank()
        s = project(*body_point(facing, SHOULDER_OUT, 0, SHOULDER_HEIGHT), DEPTH)
        h = project(*body_point(facing, SHOULDER_OUT + 1, 1, 7), DEPTH)
        line(right, s, h, opaque(colors["G"]), 3)
        line(right, s, h, opaque(colors["E"]))
        stamp(right, s[0] - 1, s[1] - 1, opaque(colors["E"]), 3)
        stamp(right, h[0] - 1, h[1] - 1, opaque(colors["L"]), 2)

        # in front of the body unless it is round the far side, away from the viewer
        shield_place = FRONT if cy > -2 else BEHIND
        right_place = UNDER_HEAD if body_point(facing, SHOULDER_OUT, 0, 0)[1] > -2 else BEHIND
        return [(outline(arm), shield_place), (outline(shield), shield_place), (outline(right), right_place)]


if __name__ == "__main__":
    Guardian().run()
