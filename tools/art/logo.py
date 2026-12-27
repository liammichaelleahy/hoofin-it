"""Draws the title logo, godot/ui/art/logo.png, and the app icon, godot/icon.png: the ranch-poster
letters as pixels, gold on a red block, with the two o's as iron horseshoes.
  python3 tools/art/logo.py        (needs Pillow and numpy)"""
import os
import numpy as np
from PIL import Image, ImageDraw, ImageFont
R = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "godot")
F = os.path.join(R, "ui", "fonts", "AlfaSlabOne.ttf")
def hx(s): return tuple(int(s[i:i + 2], 16) for i in (0, 2, 4))
INK = hx("2a1626")
FACE = [hx(c) for c in ("fffbe0", "fff0a8", "ffdf6e", "ffcb47", "f8b236", "ee9a30")]
SIDE = [hx(c) for c in ("c4322f", "a8283a", "7c1c38")]
IRON = [hx(c) for c in ("ffffff", "dfe9ee", "bccad6", "9aa9be", "7d89a6", "646c8c")]
B4 = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) / 16 + 1 / 32

def glyphs(text, em, up=12):
    f = ImageFont.truetype(F, em * up); out = []; x = 0
    for i, ch in enumerate(text):
        w = f.getlength(ch) / up
        if ch != " ":
            pad = 6; im = Image.new("L", ((int(w) + 2 * pad + 2) * up, (em + 24) * up), 0)
            ImageDraw.Draw(im).text((pad * up, (em + 8) * up), ch, font=f, fill=255, anchor="ls")
            a = np.asarray(im.resize((im.width // up, im.height // up), Image.BOX)) > 122
            out.append((ch, round(x) - pad, a))
        x += w + (4 if ch == "f" else 2)
    return out, int(x)

def shoe(w, h, wide=.30):
    """a horseshoe, open end down and curling in at the heels so it reads as an "o": (iron, holes)"""
    up = 8; im = Image.new("L", (w * up, h * up), 0); d = ImageDraw.Draw(im); t = w * wide
    d.ellipse((0, 0, w * up, h * up), fill=255)
    d.ellipse((t * up, t * .92 * up, (w - t) * up, (h - t * .92) * up), fill=0)
    g = w * .10                                     # half the gap between the heels, wider at the bottom
    d.polygon([((w / 2 - g) * up, h * .6 * up), ((w / 2 + g) * up, h * .6 * up), ((w / 2 + g * 1.5) * up, h * up), ((w / 2 - g * 1.5) * up, h * up)], fill=0)
    a = np.asarray(im.resize((w, h), Image.BOX)) > 128
    holes = np.zeros((h, w), bool); big = 1 if w < 34 else 2
    for k in (-.22, -.42, -.62, .22, .42, .62):
        r = 1 - wide * 1.02
        x, y = w / 2 + np.sin(k * np.pi) * r * w / 2 - big / 2, h / 2 - np.cos(k * np.pi) * r * h / 2 - 1
        x, y = int(round(x)), int(round(y)); holes[y:y + big + 1, x:x + big] = True
    return a, holes & a

GOLD = [hx(c) for c in ("fff8d0", "ffe58c", "ffcb47", "f0a532", "cc7a2a", "9a5026")]
# The logo's colours, to pick from (Liam, Dec 26: "I don't think I like the colors"): each has the letters' face
# (top to bottom), their side, the horseshoes, and maybe a pale ring round it all. The first is the one from Dec 23.
VERSIONS = [
    ("Gold on red", FACE, SIDE, IRON, None),
    ("Cream on barn red", [hx(c) for c in ("ffffff", "fffbec", "fff3d6", "fbe6bd", "f2d5a2", "e3bd86")], [hx(c) for c in ("d8413a", "b32d3a", "7c1c38")], IRON, None),
    ("Barn red, gold shoes", [hx(c) for c in ("ffab84", "f4694a", "e04a3c", "cf3a38", "b42e38", "8f2238")], [hx(c) for c in ("7a1d36", "5f1631", "46102a")], GOLD, hx("fff3d6")),
    ("Strawberry and vanilla", [hx(c) for c in ("ffffff", "fff6e6", "ffe9d6", "ffd0cc", "fbb0bb", "ef8ba4")], [hx(c) for c in ("c9486f", "a5345f", "74214b")], [hx(c) for c in ("e0a878", "b87850", "965a3e", "7a4432", "5f3029", "462022")], None),
    ("Lantern teal", [hx(c) for c in ("e4fff0", "a9f0d2", "6fdcbe", "45bfa8", "2f9e96", "257f86")], [hx(c) for c in ("1c5c70", "17455e", "13304a")], GOLD, hx("fff3d6")),
    ("Saddle leather", [hx(c) for c in ("ffe6b4", "f3bd78", "dd9550", "c4743b", "a8582f", "87412b")], [hx(c) for c in ("5f2a28", "4a1f25", "361522")], IRON, hx("fff3d6")),
    ("Neapolitan", "bands", [hx(c) for c in ("4f2628", "3f1c23", "2f131e")], GOLD, None),
]
BANDS = [[hx(c) for c in ("ffd9dc", "f9a3b4", "ee7f9b")], [hx(c) for c in ("fffdf0", "fff3d6", "f7dfb2")], [hx(c) for c in ("a5694a", "8a4f3a", "6e3a30")]]

def logo(text, em, deep=5, shoes=True, version=0):
    _, FACE, SIDE, IRON, rim = VERSIONS[version]
    gl, w = glyphs(text, em); H = em + 24 + deep + 12; W = w + 30
    face = np.zeros((H, W), bool); iron = np.zeros((H, W), bool); hole = np.zeros((H, W), bool)
    for ch, x, a in reversed(gl):
        ys, xs = np.nonzero(a); y0, y1, x0, x1 = ys.min(), ys.max() + 1, xs.min(), xs.max() + 1
        ox, oy = x + 10, 0
        if shoes and ch == "o":
            s, ho = shoe(x1 - x0, y1 - y0)
            iron[oy + y0:oy + y1, ox + x0:ox + x1] |= s; hole[oy + y0:oy + y1, ox + x0:ox + x1] |= ho
        else:
            spot = np.zeros_like(face); spot[oy:oy + a.shape[0], ox:ox + a.shape[1]] = a
            near = face | iron; near = near | np.roll(near, 1, 1) | np.roll(near, -1, 1) | np.roll(near, 1, 0) | np.roll(near, -1, 0)
            face |= spot & ~near
    allp = face | iron
    im = np.zeros((H, W, 4), np.uint8)
    def grow(m, n=1):
        for _ in range(n):
            g = m.copy(); g[1:] |= m[:-1]; g[:-1] |= m[1:]; g[:, 1:] |= m[:, :-1]; g[:, :-1] |= m[:, 1:]; m = g
        return m
    def shift(m, dy, dx=0):
        o = np.zeros_like(m); o[dy:, dx:] = m[:m.shape[0] - dy, :m.shape[1] - dx]; return o
    body = allp.copy()
    for k in range(deep + 1): body |= shift(allp, k)
    edge = grow(grow(body) | shift(grow(body), 2))
    if rim:                                          # a pale ring outside, and the little gaps between letters filled in dark
        whole = ~grow(~grow(edge, 5), 5) | edge
        im[grow(whole, 3)] = INK + (255,); im[grow(whole, 2)] = rim + (255,); im[whole] = INK + (255,)
    im[edge] = INK + (255,)
    for k in range(deep, 0, -1): im[shift(grow(allp) if 0 else allp, k)] = (SIDE[min(2, (k - 1) * 3 // deep)]) + (255,)
    ys = np.nonzero(allp)[0]; top, bot = ys.min(), ys.max()
    for y, x in zip(*np.nonzero(allp)):
        if FACE == "bands" and not iron[y, x]:          # three scoops: strawberry, vanilla, chocolate, with a wavy edge
            q = (y - top + 1.5 * np.sin(x * .32)) / max(1, bot - top) * 3; b = int(np.clip(q, 0, 2)); c = BANDS[b]
            i = int(np.clip((q - b) * 2 + (B4[y % 4, x % 4] - .5) * .8, 0, 2))
            if not allp[y - 1, x]: i = 0
            im[y, x] = c[i] + (255,); continue
        ramp = IRON if iron[y, x] else FACE
        v = (y - top) / max(1, bot - top) * (len(ramp) - 2) + .6
        i = int(v); i += (v - i) > B4[y % 4, x % 4]
        if not allp[y - 1, x]: i = 0                          # light along the top edge
        elif not allp[y, x - 1]: i = max(0, i - 1)
        elif not allp[y + 1, x] or not allp[y, x + 1]: i = min(len(ramp) - 1, i + 1)
        im[y, x] = ramp[min(i, len(ramp) - 1)] + (255,)
    im[hole] = INK + (255,)
    ys, xs = np.nonzero(im[..., 3]); return im[ys.min():ys.max() + 1, xs.min():xs.max() + 1]

for v in range(len(VERSIONS)):
    a = logo("Hoofin' It", 58, version=v)
    Image.fromarray(a).save(os.path.join(R, "ui", "art", "logo%s.png" % ("_%d" % v if v else ""))); print("logo", v, a.shape[1], "x", a.shape[0])

# ---- the app icon, 64 pixels shown at 4 times the size: a horseshoe holding an ice cream cone, on barn red
n = 64; im = np.zeros((n, n, 4), np.uint8); yy, xx = np.mgrid[:n, :n]
cut = [6, 4, 3, 2, 1, 1]
inside = np.ones((n, n), bool)
for i, c in enumerate(cut):
    for yk in (i, n - 1 - i): inside[yk, :c] = False; inside[yk, n - c:] = False
im[inside] = INK + (255,)
inner = np.zeros_like(inside); inner[2:-2, 2:-2] = inside[2:-2, 2:-2] & inside[:-4, 2:-2] & inside[4:, 2:-2] & inside[2:-2, :-4] & inside[2:-2, 4:]
RED = [hx(c) for c in ("ee6a42", "d8493a", "c0363a", "a22b3c")]
v = np.clip(yy / n * 3 + B4[yy % 4, xx % 4] - .3, 0, 3).astype(int)
for y, x in zip(*np.nonzero(inner)): im[y, x] = RED[v[y, x]] + (255,)
s, ho = shoe(50, 52, .23); full = np.zeros((n, n), bool); hh = full.copy(); full[6:58, 7:57] = s; hh[6:58, 7:57] = ho
def ring(m):
    g = m.copy(); g[1:] |= m[:-1]; g[:-1] |= m[1:]; g[:, 1:] |= m[:, :-1]; g[:, :-1] |= m[:, 1:]; return g
im[(ring(full) | np.roll(ring(full), 2, 0)) & inner] = INK + (255,)
for y, x in zip(*np.nonzero(full)):
    i = np.clip((y - 6) / 52 * 4 + .4 + B4[y % 4, x % 4], 0, 5); i = 0 if not full[y - 1, x] else int(i); im[y, x] = IRON[i] + (255,)
im[hh] = INK + (255,)
cone = (yy >= 37) & (yy < 58) & (np.abs(xx - 31.5) < (58 - yy) * .46 + .6)
ball = (xx - 31.5) ** 2 + (yy - 29) ** 2 < 10.4 ** 2
drip = ((np.abs(xx - 24) < 2.2) & (yy > 28) & (yy < 41)) | ((np.abs(xx - 33) < 2.6) & (yy > 28) & (yy < 43)) | ((np.abs(xx - 39) < 1.8) & (yy > 28) & (yy < 39))
cream = ball | drip
im[ring(ring(cone | cream)) & (yy < 62)] = INK + (255,)
for y, x in zip(*np.nonzero(cone)): im[y, x] = (hx("b8642e") if (x + y) % 5 == 0 or (x - y) % 5 == 0 else hx("f2ab4c") if x < 33 else hx("dc8a3a")) + (255,)
CR = [hx(c) for c in ("ffffff", "fff0e2", "ffd3d6", "f6a3b8", "d9789c")]
for y, x in zip(*np.nonzero(cream)):
    d = (x - 27) * .55 + (y - 23) * .8; i = int(np.clip(d / 5 + B4[y % 4, x % 4] + .3, 0, 4)); im[y, x] = CR[i] + (255,)
cherry = (xx - 32) ** 2 + (yy - 18) ** 2 < 3.4 ** 2; im[ring(cherry)] = INK + (255,); im[cherry] = hx("e23b3b") + (255,); im[17, 31] = hx("ffd0c0") + (255,)
Image.fromarray(im).resize((256, 256), 0).save(os.path.join(R, "icon.png")); print("icon")
