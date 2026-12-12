"""The survivor's frames: Sirocco with the jackal's spear on a thunderhead, and Simoom
crowned with the falcon's feathers and lightning. The same poses as before, so the fight
asks for them by the same names."""
import math
from PIL import Image, ImageDraw
import twins_chunky as T
import twins_simoom as S
import twins_poses as P
import twins_strike as K
import twins_enraged as E
from twins_chunky import (WHITE, GOLD, GLOW, GRIP, PALM, balls, poly, garment, side, stamp, head, lapels, belt,
                          robe_points, FALCON)

DARK, DARK_MID, DARK_GROUND = (124, 94), 66, 78

def sirocco(palm=(-27, 34), grip=(24, 40), glow=(-22, 27, 4), seed=0, dip=0, gusts=()):
    """As twins_poses.sirocco, on the black cloud with the long staff upright in the right
    hand. The lightning round the cloud and staff is drawn by the game, so that it moves."""
    im, cx = Image.new("RGBA", DARK), DARK_MID
    body = Image.new("RGBA", DARK)
    E.falcon_body(body, cx, [P.sleeve(cx, -1, (palm[0] + 8, palm[1] + 6)), P.sleeve(cx, 1, (grip[0] - 3, grip[1]))])
    im.alpha_composite(body, (0, dip))
    E.thundercloud(im, cx, 58, sparks=False)
    S.long_spear(im, (cx + grip[0] + 2, min(DARK_GROUND, grip[1] + 28)), (cx + grip[0] + 2, max(3, grip[1] - 36)))
    stamp(im, GRIP, cx + grip[0] - 3, grip[1] - 6 + dip)
    stamp(im, PALM, cx + palm[0], palm[1] + dip)
    if glow:
        P.spark(im, cx + glow[0], glow[1] + dip, glow[2], seed)
    P.wind(im, cx, gusts)
    return im

def sirocco_frames():
    raised = dict(palm=(-29, 22), glow=(-24, 15, 5))
    frames = {f"idle{i}": sirocco(seed=i // 2, dip=1 if i >= 4 else 0, **raised) for i in range(8)}
    frames["cast"] = sirocco(palm=(-27, 20), grip=(23, 33), glow=(-22, 13, 6))
    frames["cock"] = sirocco(palm=(-19, 24), glow=(-15, 17, 5))
    frames["hurl"] = sirocco(palm=(-31, 33), glow=None)
    frames["through"] = sirocco(palm=(-26, 43), glow=None)
    frames["gather"] = sirocco(palm=(-20, 24), grip=(22, 34), glow=None,
                               gusts=([(-24, 22), (-20, 15), (-11, 13)], [(-30, 33), (-28, 24)]))
    frames["fling"] = sirocco(palm=(-31, 30), glow=None)
    frames["sweep"] = sirocco(palm=(-25, 44), glow=None, gusts=([(-34, 52), (-27, 56), (-18, 55)],))
    return frames, (DARK_MID, DARK_GROUND)

def dressed(draw):
    """`draw` with Simoom's reds and sand turned to storm and its eyes lit."""
    was = S.O.DUNE
    S.O.DUNE = E.THUNDER
    try:
        return E.charged(draw)
    finally:
        S.O.DUNE = was

def crown(frame, middle, lean, tip, seed):
    """The falcon's feathers behind the shoulders, and lightning on the spearhead."""
    out = Image.new("RGBA", frame.size)
    cx = middle + lean
    for s in (-1, 1):
        for pts in ([(10, 38), (30, 18), (28, 28), (20, 36)], [(12, 44), (36, 32), (30, 40), (20, 46)]):
            poly(out, side(cx, s, pts), WHITE, shade=2)
    out.alpha_composite(frame)
    if tip:
        E.crackle(out, tip[0], tip[1], 5, seed, 3)
    return out

def simoom_frames():
    """Named as the plain ones are."""
    frames = {}
    guard = dressed(lambda: S.two_handed((-28, 55), (40, 17), [(-12, 46), (11, 33)], [(-21, 36), (20, 45)], 0,
                                         K.SIZE, K.MID))
    for i in range(8):
        im = guard
        if i >= 4:                                          # the same breath
            low = guard.copy()
            low.paste((0, 0, 0, 0), (0, 0, low.width, 66))
            low.alpha_composite(guard.crop((0, 0, guard.width, 65)), (0, 1))
            im = low
        frames[f"idle{i}"] = crown(im, K.MID, 0, (K.MID + 40, 17), 50 + i // 2)
    for prefix, move in (("level", K.LEVEL), ("down", K.DOWN)):
        for i, key in enumerate(("draw", "coiled", "thrust", "hit", "free"), 1):
            tip, lean = move[i][1], move[i][3]
            frames[f"{prefix}_{key}"] = crown(dressed(lambda: K.frame(move, i)), K.MID, lean,
                                             (K.MID + tip[0], tip[1]), 60 + i)
    for i in range(2):
        tip, lean = K.LEVEL[2][1], K.LEVEL[2][3]
        frames[f"charge{i}"] = crown(dressed(lambda: P.charge(i)), K.MID, lean, (K.MID + tip[0], tip[1]), 70 + i)
    for i in range(8):
        a = i * math.pi / 4
        tip = (P.WIDE_MID + round(math.cos(a) * 76), round(44 + math.sin(a) * 0.52 * 76))
        frames[f"spin{i}"] = crown(dressed(lambda: P.spin(i)), P.WIDE_MID, 0, tip, 80 + i)
    return frames
