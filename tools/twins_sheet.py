"""The Storm Twins' game sprites, drawn by the art code in design/act2: chunky pixel art
shown at twice the size. Needs Pillow.

`python3 tools/twins_sheet.py` writes sprites/monsters/twins_*.png and
sprites/monsters/twins_frames.lua, which says where each frame is. The warnings on the
ground are the game's own (see twins.lua and pix.lua)."""
import os, sys
sys.dont_write_bytecode = True
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "design", "act2"))
from PIL import Image
import twins_poses as P
import twins_strike as K
import twins_fx as F
import twins_empowered as M
import twins_throw as W

OUT = os.path.join(HERE, "..", "sprites", "monsters")
IDLE = 8

def sirocco_frames():
    """The plain frames, then the survivor's as `dark_*`, all about one anchor."""
    plain, (px, py) = P.sirocco_frames()
    dark, (mx, my) = M.sirocco_frames()
    frames = {}
    for key, im in plain.items():
        frames[key] = Image.new("RGBA", M.DARK)
        frames[key].paste(im, (mx - px, my - py))
    frames.update({f"dark_{k}": v for k, v in dark.items()})
    for key in W.MOVE:                                  # the throw, drawn with the body in it
        frames[key] = W.sirocco(key, False)
        frames[f"dark_{key}"] = W.sirocco(key, True)
    return frames, (mx, my)

def simoom_frames():
    ready = K.frame(K.LEVEL, 0)
    low = ready.copy()                                  # a breath: all but the sand sinks a pixel
    top = ready.crop((0, 0, ready.width, 65))
    low.paste((0, 0, 0, 0), (0, 0, ready.width, 66))
    low.alpha_composite(top, (0, 1))
    frames = {f"idle{i}": ready if i < 4 else low for i in range(IDLE)}
    for prefix, move in (("level", K.LEVEL), ("down", K.DOWN)):
        for i, key in enumerate(("draw", "coiled", "thrust", "hit", "free"), 1):
            frames[f"{prefix}_{key}"] = K.frame(move, i)
    for i in range(2):
        frames[f"charge{i}"] = P.charge(i)
    for i in range(8):
        frames[f"spin{i}"] = P.spin(i)
    for i in range(4):
        frames[f"under{i}"] = P.mound(K.SIZE, K.MID, 74, i)
    frames.update({f"storm_{k}": v for k, v in M.simoom_frames().items()})
    for i in range(len(W.DEPTHS)):                      # going under, in either look
        frames[f"dive{i}"] = W.dive(frames["idle0"], K.MID, i)
        frames[f"storm_dive{i}"] = W.dive(frames["storm_idle0"], K.MID, i)
    # one anchor for all: the others are set into the spin's wider room
    for key, im in frames.items():
        if im.width != P.WIDE[0]:
            wide = Image.new("RGBA", P.WIDE)
            wide.paste(im, (P.WIDE_MID - K.MID, 0))
            frames[key] = wide
    return frames, (P.WIDE_MID, 74)

def solid(im):
    """The soft halos are left out: they would come out as hard rings in game."""
    a = im.getchannel("A").point(lambda v: 255 if v >= 200 else 0)
    out = Image.new("RGBA", im.size)
    drawn = im.copy()
    drawn.putalpha(a)
    out.paste(drawn, (0, 0), a)             # nothing left behind in the clear pixels
    return out

def write(name, frames, anchor, lua, scale=1, columns=6):
    frames = {k: solid(v) for k, v in frames.items()}
    boxes = [f.getbbox() for f in frames.values()]
    x0, y0 = min(b[0] for b in boxes), min(b[1] for b in boxes)
    x1, y1 = max(b[2] for b in boxes), max(b[3] for b in boxes)
    w, h = x1 - x0, y1 - y0
    names = list(frames)
    sheet = Image.new("RGBA", (w*min(columns, len(names)), h*((len(names) + columns - 1)//columns)))
    cells = []
    for i, k in enumerate(names):
        x, y = (i % columns)*w, (i//columns)*h
        sheet.paste(frames[k].crop((x0, y0, x1, y1)), (x, y))
        cells.append(f"{k} = {{ {x}, {y} }}")
    sheet.save(os.path.join(OUT, f"twins_{name}.png"), optimize=True)
    lua.append(f"    {name} = {{ w = {w}, h = {h}, ox = {anchor[0] - x0}, oy = {anchor[1] - y0}, scale = {scale},\n"
               f"        at = {{ {', '.join(cells)} }} }},")
    print(name, len(names), "frames of", w, "x", h)

if __name__ == "__main__":
    lua = ["-- Written by tools/twins_sheet.py: each sheet's frame size, the point of a frame that",
           "-- stands on the ground (ox, oy), and where every frame is", "return {"]
    for name, make in (("sirocco", sirocco_frames), ("simoom", simoom_frames), ("ball", F.ball_frames),
                       ("strike", F.strike_frames)):
        frames, anchor = make()
        write(name, frames, anchor, lua, 2)
    with open(os.path.join(OUT, "twins_frames.lua"), "w") as f:
        f.write("\n".join(lua) + "\n}\n")
