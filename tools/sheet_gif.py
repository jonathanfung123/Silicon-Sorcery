"""Animated GIFs of character sheets, to see them move without the game.

    python3 tools/sheet_gif.py OUT_DIR                     # every sprites/*_sheet.png
    python3 tools/sheet_gif.py OUT_DIR sprites/warrior_sheet.png ...
    python3 tools/sheet_gif.py --hits OUT_DIR              # outline where attacks hit

With --hits, the area each attack frame really hits (from the sheet's layout) is drawn
in red round the character, to the scale the game draws the sheet; those GIFs are
named <name>_hits.gif.

Each GIF shows the eight directions laid out like a compass (north at the top): walking
a few steps, the character's attacks standing, then the attacks on the move.
"""

import glob
import math
import os
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import gif  # noqa: E402
import png  # noqa: E402

SCALE = 2
GAME_SCALE = 1.5            # how large the game draws a sheet (charsheet.lua's SCALE)
HIT_COLOR = (255, 70, 70)
ANGLES = {"N": -90, "NE": -45, "E": 0, "SE": 45, "S": 90}
BACKGROUND = (70, 90, 70)
ALPHA_STEPS = 8             # see-through pixels (swing streaks) are blended in this many steps
# Compass layout: (column, row) -> (sheet row, mirrored)
COMPASS = {(1, 0): ("N", False), (2, 0): ("NE", False), (2, 1): ("E", False), (2, 2): ("SE", False),
           (1, 2): ("S", False), (0, 2): ("SE", True), (0, 1): ("E", True), (0, 0): ("NE", True)}
WALK = [("walk1", 12), ("idle", 6), ("walk2", 12), ("idle", 6)] * 2 + [("idle", 30)]
ATTACK_DELAY = 8            # hundredths of a second for each attack frame
HOLD = 22                   # ...and for the last of each attack, as it lands


def layout(sheet_path):
    text = open(sheet_path[:-4] + ".lua").read()
    cell = int(re.search(r"cell = (\d+)", text).group(1))
    origin = tuple(int(n) for n in re.search(r"origin = \{ (\d+), (\d+) \}", text).groups())
    rows = re.findall(r'"(\w+)"', re.search(r"rows = \{([^}]*)\}", text).group(1))
    frames = re.findall(r'"(\w+)"', re.search(r"frames = \{([^}]*)\}", text).group(1))
    found = re.search(r"hits = \{(.*)\}\s*\}", text)
    hits = {name: (float(arc), float(reach)) for name, arc, reach in
            re.findall(r"(\w+) = \{ ([\d.]+), ([\d.]+) \}", found.group(1))} if found else {}
    return dict(cell=cell, origin=origin, rows=rows, frames=frames, hits=hits)


def sequence(frames):
    """(frame, delay) for one loop: the walk, each attack standing (its last frame held),
    then the attacks again on the move, the legs stepping between frames."""
    attacks = [f for f in frames if f not in ("idle", "walk1", "walk2") and "_walk" not in f]
    out = list(WALK)
    for i, name in enumerate(attacks):
        group = name.rstrip("abcdefgh")
        last = i + 1 == len(attacks) or attacks[i + 1].rstrip("abcdefgh") != group
        out.append((name, HOLD if last else ATTACK_DELAY))
    out.append(("idle", 30))
    if attacks and attacks[0] + "_walk1" in frames:
        out += [("walk1", 12), ("walk2", 12)]
        for i, name in enumerate(attacks):
            # a step every other frame, held ones too, so the feet keep going
            out.append((name + ("_walk1" if i // 2 % 2 == 0 else "_walk2"), 12))
        out += [("walk1", 12), ("walk2", 12)]
    out.append(("idle", 40))
    return out


def blend(p):
    r, g, b, a = p
    if a == 0:
        return BACKGROUND
    a = round(a / 255 * ALPHA_STEPS) / ALPHA_STEPS
    return tuple(int(c * a + bg * (1 - a)) for c, bg in zip((r, g, b), BACKGROUND))


def picture(pixels, sheet, name, show_hits):
    """One step of the animation: the frame in every direction, as rows of RGB."""
    cell, origin, frames = sheet["cell"], sheet["origin"], sheet["frames"]
    col = frames.index(name)
    hit = sheet["hits"].get(name.split("_walk")[0]) if show_hits else None
    # with hit areas, each direction gets room for the longest reach round the character
    room = cell
    if show_hits and sheet["hits"]:
        room = max(cell, 2 * int(max(r for _, r in sheet["hits"].values()) / GAME_SCALE) + 6)
    left, top = room // 2 - origin[0], room // 2 - origin[1]
    size = room * SCALE
    out = [[BACKGROUND] * (size * 3) for _ in range(size * 3)]
    for (cx, cy), (row, mirrored) in COMPASS.items():
        r = sheet["rows"].index(row)
        ox, oy = cx * size, cy * size
        for y in range(cell):
            line = pixels[r * cell + y][col * cell:(col + 1) * cell]
            if mirrored:
                line = line[::-1]
            big = [blend(p) for p in line for _ in range(SCALE)]
            x0 = ox + (left if not mirrored else room - cell - left) * SCALE
            for dy in range(SCALE):
                out[oy + (top + y) * SCALE + dy][x0:x0 + cell * SCALE] = big
        if hit:
            facing = math.radians(ANGLES[row] if not mirrored else 180 - ANGLES[row])
            arc, reach = math.radians(hit[0]), hit[1] / GAME_SCALE * SCALE
            mx, my = ox + size // 2, oy + size // 2

            def dot(x, y):
                if 0 <= x < size * 3 and 0 <= y < size * 3:
                    out[int(y)][int(x)] = HIT_COLOR
            steps = int(reach * arc) + 1
            for i in range(steps + 1):
                a = facing - arc / 2 + arc * i / steps
                dot(mx + math.cos(a) * reach, my + math.sin(a) * reach)
            for a in (facing - arc / 2, facing + arc / 2):
                for d in range(int(reach)):
                    dot(mx + math.cos(a) * d, my + math.sin(a) * d)
    return out


def make(sheet_path, out_dir, show_hits=False):
    sheet = layout(sheet_path)
    _, _, pixels = png.read(sheet_path)
    steps = sequence(sheet["frames"])
    cache = {}
    pictures = []
    for name, _ in steps:
        if name not in cache:
            cache[name] = picture(pixels, sheet, name, show_hits)
        pictures.append(cache[name])
    base = os.path.basename(sheet_path)[:-len("_sheet.png")]
    out = os.path.join(out_dir, base + ("_hits" if show_hits else "") + ".gif")
    gif.write(out, pictures, [d for _, d in steps], check=True)
    return out


def main():
    args = sys.argv[1:]
    show_hits = "--hits" in args
    args = [a for a in args if a != "--hits"]
    if not args:
        sys.exit(__doc__)
    out_dir = args[0]
    os.makedirs(out_dir, exist_ok=True)
    root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    sheets = args[1:] or sorted(glob.glob(os.path.join(root, "sprites", "*_sheet.png")))
    for path in sheets:
        print(make(path, out_dir, show_hits))


if __name__ == "__main__":
    main()
