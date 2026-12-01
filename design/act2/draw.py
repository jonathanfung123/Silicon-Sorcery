"""Drawing helpers for the concept sheets. Needs Pillow."""
import math, os
from PIL import Image, ImageDraw, ImageFont

OUT = os.path.dirname(os.path.abspath(__file__))
INK = (20, 16, 26, 255)

def C(h): return tuple(int(h[i:i+2], 16) for i in (0, 2, 4)) + (255,)

STEEL, STEEL_L, STEEL_D = C("4a5064"), C("7d869e"), C("2a2e3c")
RED, RED_L = C("ff2a24"), C("ff8a70")
SKIN, SKIN_L, SKIN_D = C("8e2a34"), C("b4434a"), C("5c1724")
ARMOR, ARMOR_L, ARMOR_D = C("332c3e"), C("554a66"), C("211c2a")
CYAN, CYAN_L, CYAN_D = C("35d6ff"), C("d8fbff"), C("1a7a9c")
BONE, BONE_D = C("d9cdb0"), C("9c8c70")
CAPE, CAPE_D = C("4a1230"), C("2e0a1e")
WHITE, WHITE_D = C("e9eef7"), C("a8b2c6")
FIRE, FIRE_L = C("ff7a1a"), C("ffd23a")

class S:
    """A sprite drawn on a small grid; `part` outlines each piece as it goes on."""
    def __init__(self, n=96):
        self.n = n
        self.im = Image.new("RGBA", (n, n))
    def part(self, fn, ink=True):
        layer = Image.new("RGBA", self.im.size)
        fn(ImageDraw.Draw(layer))
        if ink:
            a = layer.load()
            edge = []
            for y in range(self.n):
                for x in range(self.n):
                    if not a[x, y][3] and any(0 <= x+i < self.n and 0 <= y+j < self.n and a[x+i, y+j][3]
                                              for i, j in ((1,0),(-1,0),(0,1),(0,-1))):
                        edge.append((x, y))
            for p in edge: a[p] = INK
        self.im.alpha_composite(layer)

def mx(pts): return [(96 - x, y) for x, y in pts]

def poly(s, pts, col, shade=None, ink=True):
    def f(d):
        d.polygon(pts, fill=col)
        if shade: d.line(pts[:2], fill=shade, width=2)
    s.part(f, ink)
def both(s, pts, col, shade=None):
    poly(s, pts, col, shade); poly(s, mx(pts), col, shade)
def box(s, b, col, light=None, r=2):
    def f(d):
        d.rounded_rectangle(b, r, fill=col)
        if light: d.line([(b[0]+1, b[1]+1), (b[2]-2, b[1]+1)], fill=light, width=2)
    s.part(f)
def ball(s, b, col, light=None):
    def f(d):
        d.ellipse(b, fill=col)
        if light:
            w, h = b[2]-b[0], b[3]-b[1]
            d.ellipse((b[0]+w*.18, b[1]+h*.12, b[0]+w*.55, b[1]+h*.45), fill=light)
    s.part(f)
def lines(s, pts, col, w=2, ink=True):
    s.part(lambda d: d.line(pts, fill=col, width=w, joint="curve"), ink)
def glow(s, b, col): s.part(lambda d: d.rectangle(b, fill=col), False)

def font(size):
    for path in ("/System/Library/Fonts/Helvetica.ttc", "/Library/Fonts/Arial.ttf"):
        if os.path.exists(path): return ImageFont.truetype(path, size)
    return ImageFont.load_default()
