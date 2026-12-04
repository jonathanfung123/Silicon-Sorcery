"""Draws the Priest's Demon Form (sprites/priest_demon.png) from the High Priest.

The robe and scepter keep their shape and turn to black, crimson and hellfire; the mitre
gives way to horns, the face goes red with glowing eyes and a fang, and a bat wing spreads
behind the near shoulder. The four frames are the same figure with the embers moved, as
the other Priest sheets have their sparkles.

    python3 tools/priest_demon.py
"""

import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
import png  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SOURCE = os.path.join(ROOT, "sprites", "priest_high.png")
OUT = os.path.join(ROOT, "sprites", "priest_demon.png")

CLEAR = (0, 0, 0, 0)
OUTLINE = (30, 22, 38, 255)
EMBER = (255, 110, 50, 255)

# the High Priest's colours, and what each becomes
BODY = {
    (232, 226, 212, 255): (44, 30, 48, 255),      # robe
    (244, 238, 224, 255): (74, 50, 78, 255),      # robe, lit
    (180, 170, 156, 255): (34, 22, 38, 255),      # robe, shaded
    (168, 156, 140, 255): (56, 38, 60, 255),      # robe, deep fold
    (255, 255, 255, 255): (100, 70, 104, 255),    # robe, brightest
    (232, 176, 48, 255): (190, 30, 40, 255),      # gold trim -> crimson
    (168, 120, 24, 255): (120, 16, 30, 255),      # ...shaded
    (255, 228, 120, 255): EMBER,                  # gold highlights and sparkles
    (168, 40, 56, 255): (84, 18, 64, 255),        # the red band -> deep purple
    (72, 208, 232, 255): (255, 60, 60, 255),      # the gems glow red
    (232, 184, 144, 255): (178, 40, 44, 255),     # skin
    (248, 212, 176, 255): (214, 72, 64, 255),     # skin, lit
    (192, 138, 104, 255): (120, 24, 34, 255),     # skin, shaded
    (176, 104, 104, 255): (70, 8, 20, 255),       # lips
    (216, 212, 220, 255): (34, 24, 40, 255),      # hair -> black
    (168, 160, 176, 255): (56, 40, 62, 255),      # ...shaded
    (44, 60, 108, 255): (255, 220, 80, 255),      # eyes glow
    (108, 68, 32, 255): (48, 26, 30, 255),        # boots
}
# the scepter's head burns instead, and its gold turns to dark iron
ORB = {
    (255, 216, 96, 255): (230, 70, 40, 255),
    (255, 244, 176, 255): (255, 190, 80, 255),
    (255, 255, 255, 255): (255, 240, 190, 255),
    (232, 176, 48, 255): (90, 70, 100, 255),      # its gold cage -> dark iron
    (168, 120, 24, 255): (54, 42, 64, 255),
    (255, 228, 120, 255): (150, 120, 160, 255),
}
HORN, HORN_DARK = (232, 214, 186, 255), (150, 128, 104, 255)
WING, WING_DARK = (110, 22, 38, 255), (66, 12, 28, 255)
FANG, MOUTH = (240, 236, 224, 255), (40, 6, 14, 255)


def frame(px, embers):
    img = [[CLEAR] * 32 for _ in range(32)]
    for y in range(32):
        for x in range(32):
            c = px[y][x]
            if c[3] == 0:
                continue
            # the scepter: its head (top right), and its shaft below the hand
            table = ORB if (x >= 21 and y <= 14) or x >= 23 else BODY
            img[y][x] = table.get(c, BODY.get(c, c))

    def put(x, y, c):
        img[y][x] = c

    # the mitre (and its stray sparkles) goes
    for y in range(8):
        for x in range(21):
            img[y][x] = CLEAR
    img[12][3] = CLEAR
    # the top of the head: black hair under an outline
    for x in range(10, 19):
        put(x, 6, OUTLINE)
        put(x, 7, BODY[(216, 212, 220, 255)])
    put(9, 7, OUTLINE)
    put(19, 7, OUTLINE)
    # horns, curling up from the temples
    for (x, y, c) in [(9, 6, OUTLINE), (10, 6, HORN), (11, 6, HORN_DARK),
                      (9, 5, OUTLINE), (10, 5, HORN), (11, 5, HORN_DARK), (12, 5, OUTLINE),
                      (8, 4, OUTLINE), (9, 4, HORN), (10, 4, HORN_DARK), (11, 4, OUTLINE),
                      (8, 3, OUTLINE), (9, 3, HORN), (10, 3, OUTLINE),
                      (9, 2, OUTLINE)]:
        put(x, y, c)
        put(28 - x, y, HORN if c == HORN_DARK else HORN_DARK if c == HORN else c)
    # a fang
    put(14, 13, FANG)
    put(15, 13, MOUTH)
    # a bat wing behind the near shoulder: leading edge, membrane, scalloped trailing edge
    for (x, y) in [(1, 8), (1, 9), (2, 9), (1, 10), (3, 10), (1, 11), (4, 11), (1, 12), (5, 12),
                   (1, 13), (6, 13), (2, 14), (7, 14), (3, 15), (4, 16), (5, 16)]:
        put(x, y, OUTLINE)
    for (x, y) in [(2, 10), (2, 11), (3, 11), (3, 12), (4, 12), (3, 13), (4, 13), (5, 13),
                   (4, 14), (5, 14), (6, 14), (5, 15), (6, 15)]:
        put(x, y, WING)
    for (x, y) in [(2, 12), (2, 13), (3, 14), (4, 15)]:
        put(x, y, WING_DARK)
    for (x, y) in embers:
        if img[y][x][3] == 0:
            put(x, y, EMBER)
    return img


def main():
    w, h, px = png.read(SOURCE)
    first = [row[:32] for row in px[:32]]
    spots = [[(19, 2), (30, 6), (4, 6), (22, 1)],
             [(20, 1), (29, 3), (3, 4), (23, 0)],
             [(18, 0), (31, 9), (5, 2), (21, 3)],
             [(21, 2), (28, 1), (2, 5), (24, 2)]]
    frames = [frame(first, s) for s in spots]
    sheet = [[CLEAR] * 64 for _ in range(64)]
    for i, f in enumerate(frames):
        ox, oy = (i % 2) * 32, (i // 2) * 32
        for y in range(32):
            for x in range(32):
                sheet[oy + y][ox + x] = f[y][x]
    png.write(OUT, 64, 64, sheet)
    print("wrote", OUT)


if __name__ == "__main__":
    main()
