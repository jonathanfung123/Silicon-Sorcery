"""Simoom's two spear strikes, level and downward: a strip of frames and a moving picture of
each. `python3 twins_strike.py` writes draft64/strike_{level,down}_frames.png and .gif."""
import os
from PIL import Image, ImageDraw
import twins_chunky as T
import twins_simoom as S
from draw import font, INK

SIZE, MID = (124, 92), 72
REACH, FRONT, BACK = 70, 33, 56         # the spear's length, and where each hand sits from the point

#   name          point       aim (of the butt)  lean  front elbow  back elbow  ms
LEVEL = [
    ("ready",       (-42, 43), (1, 0),            0,   (-20, 47),   (22, 42),  420),
    ("draw back",   (-33, 43), (1, 0),            3,   (-16, 48),   (28, 38),   90),
    ("coiled",      (-26, 42), (1, 0),            5,   (-13, 48),   (32, 35),  260),
    ("thrust",      (-53, 43), (1, 0),           -4,   (-22, 49),   (15, 40),   50),
    ("full reach",  (-60, 44), (1, 0),           -6,   (-27, 50),   (11, 42),  220),
    ("recover",     (-49, 43), (1, 0),           -2,   (-22, 48),   (19, 42),  120),
]
DOWN = [
    ("ready",       (-42, 43), (1, 0),            0,   (-20, 47),   (22, 42),  420),
    ("raise",       (-30, 48), (.87, -.50),       3,   (-17, 41),   (25, 33),   90),
    ("coiled",      (-26, 49), (.83, -.56),       5,   (-14, 41),   (29, 31),  300),
    ("plunge",      (-43, 67), (.73, -.68),      -4,   (-23, 38),   (15, 42),   50),
    ("into sand",   (-47, 77), (.72, -.69),      -6,   (-27, 45),   (14, 45),  260),
    ("wrench free", (-45, 60), (.89, -.45),      -2,   (-23, 47),   (19, 44),  130),
]

def frame(move, i):
    name, tip, aim, lean, front, back, _ = move[i]
    along = lambda n: (round(tip[0] + aim[0] * n), round(tip[1] + aim[1] * n))
    sprite = S.two_handed(along(REACH), tip, [along(FRONT), along(BACK)], [front, back], lean, SIZE, MID)

    im = Image.new("RGBA", SIZE)                         # the streaks go behind the body
    d = ImageDraw.Draw(im)
    px, py = MID + tip[0], tip[1]
    if name in ("thrust", "full reach", "plunge", "into sand"):
        long = 40 if name in ("thrust", "plunge") else 24
        for out, start in ((-13, 22), (-8, 34), (10, 30), (15, 20)):
            at = lambda n: (px + aim[0] * n - aim[1] * out, py + aim[1] * n + aim[0] * out)
            d.line([at(start), at(start + long)], fill=S.WHITE[0])
    im.alpha_composite(sprite)
    d = ImageDraw.Draw(im)
    if name == "full reach":                             # the point driving home
        for dx, dy in ((-1, -1), (0, -1), (-1, 1), (0, 1), (-1, 0)):
            d.line([(px - 2 + dx * 3, py + dy * 3), (px - 2 + dx * 6, py + dy * 7)], fill=T.C("fff3b0"))
    if name == "into sand":                              # the sand thrown up round the point
        S.balls(im, [(px - 6, py + 3, 3), (px - 1, py + 2, 4), (px + 5, py + 3, 4), (px + 10, py + 4, 3)],
                S.DUNE, shade=2)
        for dx, dy, r in ((-14, -4, 2), (-10, -12, 1), (14, -6, 2), (18, 1, 1), (-17, 4, 1), (6, -14, 1)):
            S.balls(im, [(px + dx, py + dy, r)], S.DUNE, shade=1)
    if name == "wrench free":
        for dx, dy, r in ((-8, 14, 2), (2, 17, 1), (9, 12, 1)):
            S.balls(im, [(px + dx, py + dy, r)], S.DUNE, shade=1)
    return im

def scene(im, k, hero):
    """On the sand, with a hero to size it against (drawn at 1.5 to Simoom's 2)."""
    out = T.sand(im.width * k, im.height * k)
    ImageDraw.Draw(out).ellipse(((MID - 22) * k, 67 * k, (MID + 22) * k, 75 * k), fill=T.C("97794d"))
    if hero:
        who = Image.open(os.path.join(T.SPRITES, "starter_wizard.png")).convert("RGBA").crop((0, 0, 32, 32))
        size = round(32 * .75 * k)
        out.alpha_composite(who.resize((size, size), Image.NEAREST), ((MID - 47) * k - size // 2, 82 * k - size))
    out.alpha_composite(T.big(im, k))
    return out

def write(move, label, hero):
    frames = [frame(move, i) for i in range(len(move))]
    k = 4
    w, h = SIZE[0] * k, SIZE[1] * k + 36
    strip = T.sand(w * 3, h * 2)
    d = ImageDraw.Draw(strip)
    for i, im in enumerate(frames):
        x, y = (i % 3) * w, (i // 3) * h
        strip.alpha_composite(scene(im, k, hero), (x, y))
        d.text((x + w / 2, y + h - 18), f"{i + 1}  {move[i][0]}", font=font(20), fill="white", anchor="mm",
               stroke_width=3, stroke_fill=INK)
    strip.save(os.path.join(T.DIR, f"strike_{label}_frames.png"))
    moving = [scene(im, 5, hero).convert("RGB") for im in frames]
    moving[0].save(os.path.join(T.DIR, f"strike_{label}.gif"), save_all=True, append_images=moving[1:], loop=0,
                   duration=[f[-1] for f in move], disposal=1)

if __name__ == "__main__":
    T.eyes = "C"
    write(LEVEL, "level", False)
    write(DOWN, "down", True)
    for old in ("strike.gif", "strike_frames.png"):      # now written under the move's name
        if os.path.exists(os.path.join(T.DIR, old)):
            os.remove(os.path.join(T.DIR, old))
