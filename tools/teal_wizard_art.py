"""Reads Tallow, the teal Wizard, from the 16x16 sheet in tools/reference (its first frame:
the front view) and writes sprites/starter_wizard_teal.png and sprites/wizard_teal.png.

    python3 tools/teal_wizard_art.py [--preview FILE]

The 16x16 art is doubled to fit the 32x32 body grid. wizard_sheet.py derives every direction
and pose from the front view like for any skin.
"""
import os
import sys
from collections import deque
from statistics import median
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "tools", "reference", "wizard_tallow_sheet.jpeg")
GRID = (65, 180, 334.3, 446)        # frame 1's 16x16 grid in the 1344x756 sheet: left, top, right, bottom
PALETTE = {"K": "12101B", "D": "25464D", "T": "3D7D85", "C": "6CE0CF",
           "O": "FF9B1A", "Y": "FFD75E", "B": "56311D", "W": "EFE3C3"}


def rgb(hexa):
    return tuple(int(hexa[i:i + 2], 16) for i in (0, 2, 4))


def snap(p):
    if p[0] > 140 and p[2] < 125 and p[0] - p[2] > 80:      # glowing: never the brown
        return "Y" if p[1] > 160 else "O"
    k = min(PALETTE, key=lambda k: sum((a - b) ** 2 for a, b in zip(rgb(PALETTE[k]), p)))
    return k, sum((a - b) ** 2 for a, b in zip(rgb(PALETTE[k]), p))


def cells():
    """The sheet's art is not exactly on its grid lines, so fit the figure to 16 rows
    and take the most common palette color in each cell."""
    im = Image.open(SRC).convert("RGB")
    s = im.size[0] / 1344
    l, t, r, b = (int(v * s) for v in GRID)
    fine = {}
    for y in range(t + 2, b - 2):
        for x in range(l + 2, r - 2):
            p = im.getpixel((x, y))
            k = snap(p)
            if isinstance(k, str):
                fine[x, y] = k
            elif k[0] != "K" and max(p) - min(p) >= 30:
                fine[x, y] = k[0]
            else:
                fine[x, y] = "K"
    pts = [(x, y) for (x, y), k in fine.items() if k != "K"]
    x0, x1 = min(x for x, _ in pts), max(x for x, _ in pts) + 1
    y0, y1 = min(y for _, y in pts), max(y for _, y in pts) + 1
    cell = (y1 - y0) / 16
    width = round((x1 - x0) / cell)
    rows = []
    for j in range(16):
        row = []
        for i in range(width):
            votes = {}
            for y in range(int(y0 + j * cell), int(y0 + (j + 1) * cell)):
                for x in range(int(x0 + i * cell), int(x0 + (i + 1) * cell)):
                    k = fine.get((x, y), "K")
                    votes[k] = votes.get(k, 0) + 1
            # a lone glowing or gold pixel beats the dark around it
            lit = max((votes.get(k, 0), k) for k in "OY") if any(k in votes for k in "OY") else (0, "K")
            row.append(lit[1] if lit[0] >= cell * cell * 0.38 else max(votes, key=votes.get))
        rows.append(row)
    return rows


def clear_backdrop(rows):
    """The black outside the figure is what touches the border; the face is walled in."""
    out = [r[:] for r in rows]
    q = deque((x, y) for y in range(16) for x in range(16) if x in (0, 15) or y in (0, 15))
    seen = set(q)
    while q:
        x, y = q.popleft()
        if out[y][x] != "K" or (6 <= y <= 9 and 5 <= x <= 11):      # the face is dark too
            continue
        out[y][x] = None
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            n = (x + dx, y + dy)
            if 0 <= n[0] < 16 and 0 <= n[1] < 16 and n not in seen:
                seen.add(n)
                q.append(n)
    return out


raw = cells()
buckle = [x for y in range(2, 7) for x in range(len(raw[y])) if raw[y][x] == "Y"]
shift = round(8 - (min(buckle) + max(buckle) + 1) / 2)       # the buckle marks the middle
rows = [["K"] * 16 for _ in range(16)]
for y, row in enumerate(raw):
    for x, k in enumerate(row):
        if 0 <= x + shift < 16:
            rows[y][x + shift] = k
rows = clear_backdrop(rows)
for x in (6, 9):                    # the eyes are thinner than a cell: set them by hand
    rows[7][x], rows[8][x], rows[9][x] = "O", "Y", "O"

for y in range(16):                 # the free hand's cuff: the Wizard's arms are drawn apart
    for x in range(0, 6):
        if rows[y][x] == "W":
            rows[y][x] = None
frame = Image.new("RGBA", (32, 32))
for y in range(16):
    for x in range(16):
        k = rows[y][x]
        if k:
            for dx in (0, 1):
                for dy in (0, 1):
                    frame.putpixel((x * 2 + dx - 1, y * 2 + dy), (*rgb(PALETTE[k]), 255) if x * 2 + dx - 1 >= 0 else (0, 0, 0, 0))
sheet = Image.new("RGBA", (64, 64))
for qx, qy in ((0, 0), (32, 0), (0, 32), (32, 32)):
    sheet.alpha_composite(frame, (qx, qy))
for name in ("starter_wizard_teal.png", "wizard_teal.png"):
    sheet.save(os.path.join(ROOT, "sprites", name))
if "--preview" in sys.argv:
    bg = Image.new("RGBA", sheet.size, (40, 40, 52, 255))
    bg.alpha_composite(sheet)
    bg.resize((512, 512), Image.NEAREST).save(sys.argv[sys.argv.index("--preview") + 1])
