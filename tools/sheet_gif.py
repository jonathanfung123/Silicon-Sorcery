"""Animated GIFs of character sheets, to see them move without the game.

    python3 tools/sheet_gif.py OUT_DIR                     # every sprites/*_sheet.png
    python3 tools/sheet_gif.py OUT_DIR sprites/warrior_sheet.png ...

Each GIF shows the eight directions laid out like a compass (north at the top): walking
a few steps, the character's attacks standing, then the attacks on the move.
"""

import glob
import os
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import gif  # noqa: E402
import png  # noqa: E402

SCALE = 2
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
    rows = re.findall(r'"(\w+)"', re.search(r"rows = \{([^}]*)\}", text).group(1))
    frames = re.findall(r'"(\w+)"', re.search(r"frames = \{([^}]*)\}", text).group(1))
    return cell, rows, frames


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


def picture(pixels, cell, rows, frames, name):
    """One step of the animation: the frame in every direction, as rows of RGB."""
    col = frames.index(name)
    size = cell * SCALE
    out = [[BACKGROUND] * (size * 3) for _ in range(size * 3)]
    for (cx, cy), (row, mirrored) in COMPASS.items():
        r = rows.index(row)
        for y in range(cell):
            line = pixels[r * cell + y][col * cell:(col + 1) * cell]
            if mirrored:
                line = line[::-1]
            big = [blend(p) for p in line for _ in range(SCALE)]
            for dy in range(SCALE):
                out[cy * size + y * SCALE + dy][cx * size:(cx + 1) * size] = big
    return out


def make(sheet_path, out_dir):
    cell, rows, frames = layout(sheet_path)
    _, _, pixels = png.read(sheet_path)
    steps = sequence(frames)
    cache = {}
    pictures = []
    for name, _ in steps:
        if name not in cache:
            cache[name] = picture(pixels, cell, rows, frames, name)
        pictures.append(cache[name])
    out = os.path.join(out_dir, os.path.basename(sheet_path)[:-len("_sheet.png")] + ".gif")
    gif.write(out, pictures, [d for _, d in steps], check=True)
    return out


def main():
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    out_dir = sys.argv[1]
    os.makedirs(out_dir, exist_ok=True)
    root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    sheets = sys.argv[2:] or sorted(glob.glob(os.path.join(root, "sprites", "*_sheet.png")))
    for path in sheets:
        print(make(path, out_dir))


if __name__ == "__main__":
    main()
