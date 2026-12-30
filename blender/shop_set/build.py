"""The ice cream shop on opening day: the shopfront, the street, the room, the counter and what's on it.

    /Applications/Blender.app/Contents/MacOS/Blender -b --factory-startup --python-exit-code 1 \
        --python blender/shop_set/build.py -- front street far room counter props cone shade       (or just some)

Each one becomes godot/models/shop_<name>.glb, already standing in the right place: ending.gd just adds them.
Sizes are in cm. Where things are: x is the same as in the game, y = minus the game's z (so the street is at
+y and the counter's staff side is at -y), z = up. The front wall is at y = 240, the counter at y = 0.

Lettering (the sign, the menu, OPEN, the flavour cards) is NOT here: the game draws it on top, so it stays sharp.
"""
import math
import os
import sys

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "lib"))
import numpy as np
from mathutils import Vector

import handpaint as H
import paint as P

BRICK = ["#3a1a2c", "#6b2a33", "#99402f", "#bd5a3c", "#d77a50", "#efa673"]
BRICK2 = ["#33172c", "#5c2431", "#84352f", "#a64a37", "#c2644a", "#dc8c68"]
BRICK3 = ["#472032", "#7e3a36", "#ad5638", "#cf7547", "#e5985f", "#f7c188"]
MORTAR = ["#5a4654", "#87707a", "#b09a92", "#d0bda8", "#e6d8c0", "#f6ecd8"]
PALE = ["#7d6076", "#ab8a90", "#d0b2a4", "#e9d2ba", "#f6e6cd", "#fff6e2"]        # whitewashed brick, wall paper
WASH = ["#8a6a78", "#b08d90", "#d0aca4", "#e6c8b6", "#f3dfcb", "#fff2e0"]        # the whitewashed brick indoors
PINK = ["#5d2a4c", "#8f4a66", "#c06f80", "#e3969c", "#f6bcb6", "#ffe0d4"]
MINT = ["#1f4653", "#33706f", "#559a8b", "#86c2ac", "#b2dfc6", "#ddf5de"]
GREEN = ["#0c2430", "#14403f", "#1f5e50", "#2f7f66", "#52a380", "#92cba0"]        # the door and the lamps
CREAM = ["#6e5468", "#9f8288", "#cbb09e", "#ead6b8", "#faedd2", "#fffaea"]
MAROON = ["#260c22", "#48132c", "#6f1f30", "#933334", "#b7514a", "#db8068"]
AWN = ["#481030", "#7a1c34", "#b02f38", "#d94c42", "#f07a58", "#ffb088"]
PAVE = ["#57506a", "#7f7889", "#a49c9f", "#c4bab0", "#ddd2c0", "#f1e8d4"]
ROAD = ["#26283c", "#383c50", "#4c5163", "#616777", "#7b818d", "#9ba0a6"]
LEAF = ["#12303a", "#1d4f45", "#34764a", "#5b9c4c", "#92c057", "#cfe07c"]
WOOD = ["#3a1b2a", "#66302c", "#955032", "#c07a3e", "#e2a656", "#f8d086"]
OAK = ["#4a2430", "#7d4430", "#ae6a38", "#d6944a", "#f0bc6c", "#ffe09c"]
SKYB = ["#4c86c0", "#6aa6d8", "#8cc2e8", "#b2daf0", "#d6edf4", "#f2f8f0"]
YEL = ["#6b3f3c", "#9e6a3c", "#cf9a48", "#edc468", "#fbe098", "#fff5cc"]
BLUE = ["#1d2c50", "#304c78", "#4c749e", "#74a0c0", "#a6c8d8", "#dbecec"]
CHOC = ["#1d0d18", "#36181e", "#542a26", "#753f30", "#99593f", "#c48a62"]
STRAW = ["#7a2f52", "#b0506c", "#dc7a88", "#f4a2a6", "#fdc8c0", "#ffeae0"]
MINTICE = ["#2f6e6a", "#549a86", "#82c4a4", "#aee0c0", "#d2f2d8", "#f2fff0"]
WAFFLE = ["#4e2430", "#85472e", "#b8733a", "#dda050", "#f3c676", "#ffe6ae"]
RED = ["#3a0d28", "#6d1530", "#a82536", "#d8403e", "#f27458", "#ffb48c"]

STONE = dict(kind="plain", size=14, base=0.52, crease=0.6, edge=0.3, light=0.22, grain=0.10)
WALL = dict(kind="plain", size=40, base=0.54, crease=0.55, edge=0.0, light=0.14, grain=0.05)
TRIM = dict(kind="plain", size=8, base=0.54, crease=0.6, edge=0.35, light=0.24, grain=0.05)
SMALL = dict(kind="plain", size=3, base=0.50, crease=0.6, edge=0.4, light=0.28, grain=0.05)
METAL = dict(kind="steel", size=3, base=0.48, crease=0.5, edge=0.6, light=0.34, grain=0.10)
LEAFY = dict(kind="plain", size=10, base=0.46, crease=0.7, edge=0.2, light=0.42, grain=0.25)

obs = []


def add(o):
    obs.append(o)
    return o


def bx(x0, x1, y0, y1, z0, z1, tag, bevel=0.0, **kw):
    """A box given by its edges"""
    return add(H.box("b%d" % len(obs), (x1 - x0, y1 - y0, z1 - z0), tag, at=((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), bevel=bevel, **kw))


def rod(a, b, r, tag, n=6, **kw):
    a, b = Vector(a), Vector(b)
    up = (0, 0, 1) if abs((b - a).normalized().z) < 0.9 else (0, 1, 0)
    return add(H.limb("rod%d" % len(obs), [a, b], (r, r), tag, n=n, up=up, **dict(METAL, **kw)))


def part(name, n, at):
    """Make the last n things added one part that the game can move by itself; at: the point it turns about"""
    o = H.join(name, obs[-n:])
    del obs[-n:]
    return (o, at)


def finish(name, px, fn, light=(-0.3, -0.5, 0.85), keep=()):
    """Join everything but the `keep` parts (from part(): each with its turning point), paint, write the file"""
    turn = {o.name: at for o, at in keep}
    keep = [o for o, _ in keep]
    rest = [o for o in obs if o not in keep]
    whole = H.join(name, rest)
    allp = [whole] + list(keep)
    m = H.paint_all(allp, name, px, fn, light=light, samples=16)
    H.put_material(allp, m)
    for o in keep:
        H.pivot(o, turn[o.name])
    H.export("shop_" + name)
    obs.clear()


# ---------- patterns: all worked out from where a spot is, in cm ----------

def bricks(S, m, u, ramps, mortar=MORTAR, w=30.0, h=10.0, gap=1.5, vary=0.12, seed=0, dv=0.0):
    """A brick wall: u runs along it. Each brick gets its own shade, a light top edge and a dark bottom one"""
    row = np.floor(S.z / h)
    uu = u + np.where(row % 2 > 0, w / 2, 0)
    col = np.floor(uu / w)
    a, b = uu - col * w, S.z - row * h
    r = H.hash2(col, row, seed)
    r2 = H.hash2(col + 31, row + 7, seed)
    for i, rp in enumerate(ramps):
        k = m & (r2 >= i / len(ramps)) & (r2 < (i + 1) / len(ramps))
        S.ramp(k, rp, dv=dv + (r - 0.5) * 2 * vary + 0.10 * (b > h - gap * 0.9) - 0.08 * (b < gap * 1.9))
    S.ramp(m & ((a < gap) | (b < gap)), mortar, dv=dv - 0.10)


def boards(S, m, u, ramp, w=12.0, gap=1.0, vary=0.06, seed=3, dv=0.0, deep=0.22):
    """Upright (or lying) boards: a dark groove, a light edge beside it"""
    i = np.floor(u / w)
    a = u - i * w
    r = H.hash2(i + 9, i * 0 + 4, seed)
    S.ramp(m, ramp, dv=dv + (r - 0.5) * 2 * vary - deep * (a < gap) + 0.09 * ((a >= gap) & (a < gap * 2)))


def wood(S, m, along, across, ramp, w=14.0, seed=5, dv=0.0, vary=0.10, gap=0.9):
    """Planks with grain running along them"""
    i = np.floor(across / w)
    a = across - i * w
    r = H.hash2(i + 5, i * 0 + 2, seed)
    g = H.noise2(along / 16 + r * 40, across / 1.3, seed) - 0.5
    S.ramp(m, ramp, dv=dv + (r - 0.5) * 2 * vary + g * 0.20 - 0.2 * (a < gap))


def paper(S, m, u):
    """The pink-striped wallpaper over a mint boarded lower wall with a pink rail"""
    st = np.floor(u / 15.0) % 2 > 0
    S.ramp(m, PALE, dv=0.02)
    S.ramp(m & st, PINK, dv=0.12)
    S.ramp(m & (np.abs((u % 15.0) - 0.6) < 0.7), PALE, dv=0.14)
    boards(S, m & (S.z < 88), u, MINT, w=15.0, gap=1.3)
    S.ramp(m & (np.abs(S.z - 91) < 4.0), PINK, dv=-0.05)
    S.ramp(m & (np.abs(S.z - 94) < 1.0), PINK, dv=0.2)
    S.ramp(m & (S.z < 11), MINT, dv=-0.16)


# =====================================================================

def bush(x, y, z, r, seed, wide=2.0, blooms=9):
    """A low, leafy bush full of flowers, for a planter"""
    rng = np.random.RandomState(seed)
    lumps = []
    for i in range(9):
        a = rng.uniform(0, 6.28)
        q = (x + (i / 8 * 2 - 1) * r * wide * 0.85, y + math.sin(a) * r * 0.45, z + rng.uniform(-0.15, 0.45) * r)
        k = r * rng.uniform(0.62, 0.9)
        lumps.append((q, k))
        add(H.blob("leaf", k, "leaf", at=q, rough=0.22, sub=1, seed=seed * 20 + i, stretch=(1.1, 0.95, 0.8), rot=(rng.uniform(0, 90), rng.uniform(0, 90), 0), **LEAFY))
    for i in range(blooms):
        (cx, cy, cz), k = lumps[i % len(lumps)]
        d = Vector((rng.uniform(-0.6, 0.6), rng.uniform(0.35, 1.0), rng.uniform(0.2, 1.0))).normalized() * k
        at = Vector((cx, cy, cz)) + d
        for p in range(5):                                       # five petals round a yellow middle
            t = p / 5 * 6.283
            side, up = Vector((1, 0, 0)), Vector((0, -0.45, 0.9))
            add(H.blob("petal", r * 0.115, "fl%d" % (i % 3), at=at + (side * math.cos(t) + up * math.sin(t)) * r * 0.15, sub=1, stretch=(1, 0.6, 1), **dict(SMALL, light=0.2)))
        add(H.blob("eye", r * 0.09, "fleye", at=at + Vector((0, 0.8, 0.3)) * r * 0.08, sub=1, **SMALL))


def front():
    """The shopfront: brick outside, whitewashed brick inside, the window, the door, the sign board, the awning"""
    H.reset()
    Y0, Y1 = 231.0, 249.0
    for x0, x1, z0, z1 in ((-300, -175, 0, 320), (-5, 42, 0, 320), (138, 300, 0, 320), (-175, -5, 0, 75), (-175, -5, 215, 320), (42, 138, 208, 320)):
        bx(x0, x1, Y0, Y1, z0, z1, "wall", **WALL)
    bx(-300, 300, Y0 + 4, Y1, 320, 392, "wall", **WALL)
    # the cornice along the top, with little blocks under it
    bx(-312, 312, Y0, Y1 + 10, 340, 350, "stone", 1.5, **STONE)
    bx(-318, 318, Y0, Y1 + 20, 392, 402, "stone", 2, **STONE)
    bx(-312, 312, Y0, Y1 + 12, 402, 412, "stone", 2, **STONE)
    for i in range(24):
        x = -290 + i * 25.2
        bx(x - 5, x + 5, Y1 - 1, Y1 + 13, 378, 392.5, "stone", 1, **STONE)
    # corner pillars and a stone foot
    for sd in (-1, 1):
        bx(sd * 300 - 14, sd * 300 + 14, Y1 - 3, Y1 + 9, 0, 340, "pier", 1.5, **STONE)
        bx(sd * 300 - 18, sd * 300 + 18, Y1 - 3, Y1 + 13, 0, 30, "stone", 2, **STONE)
        bx(sd * 300 - 18, sd * 300 + 18, Y1 - 3, Y1 + 13, 318, 340, "stone", 2, **STONE)
    for x0, x1 in ((-286, 34), (146, 286)):
        bx(x0, x1, Y1 - 2, Y1 + 5, 0, 20, "stone", 1.5, **STONE)
    # window: frame, crossbar with small panes above, sill outside and a wooden ledge inside
    for a in ((-181, -169, 69, 221), (-11, 1, 69, 221), (-181, 1, 211, 222), (-181, 1, 69, 78)):
        bx(a[0], a[1], Y0 - 4, Y1 + 4, a[2], a[3], "trim", 1.2, **TRIM)
    bx(-170, -10, 236, 244, 192, 196, "trim", 0.8, **TRIM)
    for x in (-130, -90, -50):
        bx(x - 2, x + 2, 237, 243, 195, 212, "trim", 0.6, **TRIM)
    bx(-190, 10, Y1 - 2, Y1 + 16, 62, 71, "stone", 1.5, **STONE)
    bx(-186, 6, Y0 - 18, Y0 + 2, 71, 77, "ledge", 1.2, **TRIM)
    # door frame, a step, a lamp each side of the sign
    for a in ((32, 42.5, 0, 218), (137.5, 148, 0, 218), (32, 148, 207, 219)):
        bx(a[0], a[1], Y0 - 4, Y1 + 5, a[2], a[3], "trim", 1.2, **TRIM)
    bx(30, 150, Y0 - 2, Y1 + 24, -4, 2.5, "stone", 1, **STONE)
    # the sign board (the letters are drawn on by the game)
    bx(-176, 146, Y1 - 2, Y1 + 9, 228, 296, "sign", 2.0, **TRIM)
    for a in ((-180, 150, 225, 231), (-180, 150, 293, 299), (-180, -174, 225, 299), (144, 150, 225, 299)):
        bx(a[0], a[1], Y1 - 2, Y1 + 13, a[2], a[3], "gilt", 1.5, **TRIM)
    for x in (-120, -15, 90):
        add(H.limb("neck", [(x, Y1, 312), (x, Y1 + 18, 319), (x, Y1 + 34, 317), (x, Y1 + 38, 309)], (1.5, 1.5), "black", n=5, up=(1, 0, 0), **METAL))
        add(H.lathe("shade", [(2.5, 6), (4, 4), (10, -3), (9, -3), (3, 2)], "green", n=8, at=(x, Y1 + 38, 305), caps=(True, True), **METAL))
    # the awning: striped, with a scalloped edge
    zt, zb, out = 227.0, 206.0, 50.0
    n = 14
    for i in range(n):
        x0 = -188 + i * 14.0
        x1 = x0 + 14.0
        tg = "awnR" if i % 2 == 0 else "awnW"
        ya, yb = Y1 + 1, Y1 + out
        t = 1.0
        add(H.tube("aw", [[(x0, ya, zt), (x1, ya, zt), (x1, ya, zt - t), (x0, ya, zt - t)], [(x0, (ya + yb) / 2, (zt + zb) / 2 - 1.5), (x1, (ya + yb) / 2, (zt + zb) / 2 - 1.5), (x1, (ya + yb) / 2, (zt + zb) / 2 - 1.5 - t), (x0, (ya + yb) / 2, (zt + zb) / 2 - 1.5 - t)],
                               [(x0, yb, zb), (x1, yb, zb), (x1, yb - 0.6, zb - t), (x0, yb - 0.6, zb - t)]], tg, **dict(TRIM, size=20)))
        o = [(x0, zb), (x0, zb - 6), (x0 + 3, zb - 10), (x0 + 11, zb - 10), (x1, zb - 6), (x1, zb)]
        add(H.slab("sc", o, 1.0, tg, at=(0, yb - 0.4, 0), **dict(TRIM, size=8)))
    for x in (-187, 7):
        rod((x, Y1, 186), (x, Y1 + out - 2, zb - 1), 1.1, "black")
        rod((x, Y1, zt - 2), (x, Y1 + out - 2, zb - 1), 1.1, "black")
    # planters with flowers either side, and a little bench under the window
    for x, sd in ((-240, 1), (218, 5)):
        bx(x - 27, x + 27, Y1 + 8, Y1 + 38, 2, 38, "crate", 1.5, taper=(1.08, 1.1), **TRIM)
        bx(x - 31, x + 31, Y1 + 5, Y1 + 41, 34, 40, "crate", 1.2, **TRIM)
        bush(x, Y1 + 23, 46, 14, sd)
    for z, y in ((40, Y1 + 24), (40, Y1 + 34), (40, Y1 + 44)):
        bx(-150, -30, y - 4, y + 4, z - 1.6, z + 1.6, "plank", 0.8, **TRIM)
    for x in (-140, -40):
        bx(x - 3, x + 3, Y1 + 21, Y1 + 47, 34, 38.5, "black", 0.8, **METAL)
        for y in (Y1 + 23, Y1 + 45):
            bx(x - 2.4, x + 2.4, y - 2.4, y + 2.4, 0, 35, "black", 0.6, **METAL)
    # inside: opening-day flags on a string, and pictures on the wall
    flags = []
    for (xa, za), (xb, zb2), sag in (((-296, 226), (-178, 226), 16), ((-4, 226), (40, 226), 10), ((140, 226), (296, 226), 20)):
        k = max(3, int(abs(xb - xa) / 16))
        last, n0 = None, len(obs)
        for i in range(k + 1):
            t = i / k
            x, z = xa + (xb - xa) * t, za - sag * 4 * t * (1 - t)
            if last:
                rod((last[0], Y0 - 5, last[1]), (x, Y0 - 5, z), 0.5, "string", n=3, size=1)
                xm, zm = (last[0] + x) / 2, (last[1] + z) / 2
                w = abs(x - last[0]) * 0.42
                add(H.slab("flag", [(-w, 0), (0, -17), (w, 0)], 0.6, "flag%d" % (i % 4), at=(xm, Y0 - 5, zm), rot=(0, -math.degrees(math.atan2(z - last[1], x - last[0])), 0), **SMALL))
            last = (x, z)
        flags.append(part("flags%d" % len(flags), len(obs) - n0, ((xa + xb) / 2, Y0 - 5, za - sag / 2)))
    # a lucky horseshoe over a plaque, and a framed picture of a pony
    fr = lambda x, z, w, h: [bx(x - w / 2, x + w / 2, Y0 - 3, Y0 + 1, z - h / 2, z + h / 2, "picture", 0.0, **SMALL)] + \
        [bx(*q, "frame", 0.8, **SMALL) for q in ((x - w / 2 - 3, x - w / 2 + 1, Y0 - 5, Y0 + 1, z - h / 2 - 3, z + h / 2 + 3), (x + w / 2 - 1, x + w / 2 + 3, Y0 - 5, Y0 + 1, z - h / 2 - 3, z + h / 2 + 3),
                                                 (x - w / 2 - 3, x + w / 2 + 3, Y0 - 5, Y0 + 1, z - h / 2 - 3, z - h / 2 + 1), (x - w / 2 - 3, x + w / 2 + 3, Y0 - 5, Y0 + 1, z + h / 2 - 1, z + h / 2 + 3))]
    fr(192, 165, 44, 36)
    pony_pic = part("pony", 5, (192, Y0 - 1, 192))
    add(H.slab("plaque", [(-15, -17), (-15, 13), (-9, 19), (9, 19), (15, 13), (15, -17), (0, -23)], 2.5, "plaque", at=(253, Y0 - 1.5, 160), bevel=0.8, **SMALL))
    sh = [(248 + 5 - 9 * math.sin(math.radians(a)), Y0 - 4, 160 - 9.5 * math.cos(math.radians(a))) for a in range(-150, 151, 30)]
    add(H.limb("shoe", sh, [(2.0, 1.0)] * len(sh), "steel", n=4, turn=0, p=5, up=(0, 1, 0), **METAL))
    lucky = part("lucky", 1, (253, Y0 - 4, 160))
    # the door: hangs from its hinge at x = 42, so the game can swing it
    d = []
    D = lambda *a, **k: d.append(bx(*a, **k))
    ya, yb = 237.4, 242.6
    for a in ((42.5, 56, 1.5, 206.5), (124, 137.5, 1.5, 206.5), (54, 126, 190, 206.5), (54, 126, 1.5, 26), (54, 126, 92, 106)):
        D(a[0], a[1], ya, yb, a[2], a[3], "door", 0.8, **TRIM)
    D(55, 125, 239, 241, 25, 93, "door", 0.0, **TRIM)
    D(63, 117, 237.8, 242.2, 35, 83, "door", 1.8, **TRIM)
    D(88.2, 91.8, 238.4, 241.6, 105, 191, "door", 0.6, **TRIM)
    D(54, 126, 238.4, 241.6, 160, 163.6, "door", 0.6, **TRIM)
    for s in (ya - 0.6, yb + 0.6):
        D(56, 124, s - 0.5, s + 0.5, 5, 22, "brass", 0.3, **METAL)
        D(127, 134.5, s - 0.6, s + 0.6, 88, 112, "brass", 0.4, **METAL)
        y2 = s + (3.4 if s > 240 else -3.4)
        d.append(rod((130.7, y2, 91), (130.7, y2, 109), 1.2, "brass"))
        for z in (91.5, 108.5):
            d.append(rod((130.7, s, z), (130.7, y2, z), 1.0, "brass"))
    door = H.join("door", d)
    obs[:] = [o for o in obs if o not in d]

    def paint(S):
        w = S.is_("wall")
        side = np.abs(S.y - 240) < 8.6                       # the cut ends, in the door and window openings
        u = np.where(side, S.y + 3, S.x)
        bricks(S, w & (S.y > 236), u, [BRICK, BRICK2, BRICK, BRICK3], seed=1)
        inn = w & (S.y <= 236)
        bricks(S, inn, u, [WASH], mortar=WASH, vary=0.045, seed=2, dv=0.0)
        boards(S, inn & (S.z < 70), S.x, MINT, w=15.0, gap=1.3)
        S.ramp(inn & (np.abs(S.z - 72) < 3.5), PINK, dv=-0.02)
        S.ramp(inn & (S.z < 11), MINT, dv=-0.16)
        S.ramp(S.is_("stone", "pier"), PAVE, dv=0.06)
        pr = S.is_("pier")
        S.shade(pr & ((S.z % 32) < 2.2), 0.68)
        S.ramp(S.is_("trim"), CREAM, dv=0.06)
        wood(S, S.is_("ledge"), S.x, S.y, OAK, w=9)
        S.ramp(S.is_("sign"), MAROON)
        S.ramp(S.is_("gilt"), "gold")
        S.ramp(S.is_("black", "string"), "black", dv=0.1)
        S.ramp(S.is_("green"), GREEN, dv=0.05)
        S.ramp(S.is_("awnR"), AWN, dv=0.03)
        S.ramp(S.is_("awnW"), CREAM, dv=0.08)
        wood(S, S.is_("crate"), S.x, S.z, WOOD, w=9, vary=0.08)
        wood(S, S.is_("plank"), S.x, S.y, OAK, w=50, dv=-0.05)
        S.ramp(S.is_("leaf"), LEAF)
        S.ramp(S.is_("fl0"), RED, dv=0.05)
        S.ramp(S.is_("fl1"), PINK, dv=0.0)
        S.ramp(S.is_("fl2"), CREAM, dv=0.05)
        S.ramp(S.is_("fleye"), YEL, dv=0.0)
        S.ramp(S.is_("door"), GREEN, dv=0.02)
        S.ramp(S.is_("brass"), "brass", dv=0.08)
        S.ramp(S.is_("steel"), "steel")
        S.ramp(S.is_("frame"), "gold", dv=-0.05)
        S.ramp(S.is_("plaque"), WOOD, dv=-0.05)
        for i, r in enumerate((RED, YEL, MINT, PINK)):
            S.ramp(S.is_("flag%d" % i), r, dv=0.1)
        pony(S, S.is_("picture"), 192, 165)
    finish("front", 2048, paint, light=(-0.25, 0.35, 0.9), keep=[(door, (42, 240, 0)), pony_pic, lucky, *flags])


def pony(S, m, cx, cz):
    """The picture on the wall: a brown pony looking over a green field"""
    x, z = -(S.x - cx), S.z - cz
    S.flat(m, "#a9d6ea")
    S.flat(m & (np.hypot((x + 10) / 7, (z - 9) / 3) < 1), "#f4f8ee")
    S.flat(m & (z < -5 + 2 * np.sin(x / 6)), "#7fb457")
    S.flat(m & (z < -11), "#5f9a4a")
    b = lambda ex, ez, rx, rz: m & (np.hypot((x - ex) / rx, (z - ez) / rz) < 1)
    neck = m & (x > -4 + (z + 18) * 0.2) & (x < 9 + (z + 18) * 0.12 - np.clip(z - 2, 0, 9)) & (z < 6)
    S.flat(neck | b(3, 5, 7, 5.5), "#a45d34")
    S.flat(b(-4.5, 1.5, 6.5, 4.2), "#b56b3c")
    S.flat(b(-8.5, 0, 3.2, 3.2), "#e6c3a0")
    S.flat(m & (np.abs(x - 6 - np.clip(-z, -9, 18) * 0.25) < 2.6) & (z < 10) & (z > -14), "#4a2622")
    S.flat(b(4.5, 12, 1.8, 3.2), "#a45d34")
    S.flat(b(0.5, 4.8, 1.2, 1.2), "#22131c")


def street():
    """Close by: the pavement, the kerb, the road, and the shops next door"""
    H.reset()
    bx(-620, 620, 249, 480, -12, 0, "pave", **WALL)
    bx(-620, 620, 480, 494, -14, 1.5, "kerb", 1.5, **STONE)
    bx(-700, 700, 494, 960, -20, -10, "road", **WALL)
    # the shop next door on each side: a blue boarded one, a yellow one
    for sd, tg, top in ((1, "blue", 356), (-1, "yellow", 440)):
        x0, x1 = (sd * 316, sd * 640) if sd > 0 else (sd * 640, sd * 316)
        bx(x0, x1, 226, 246, 0, top, tg, **WALL)
        bx(x0 - 4, x1 + 4, 226, 262, top, top + 12, "trim", 2, **STONE)
        bx(x0 - 2, x1 + 2, 226, 254, top - 16, top, "trim", 2, **STONE)
        cx = sd * 455
        bx(cx - 90, cx + 90, 243, 248, 74, 206, "pane", **WALL)
        for a in ((cx - 98, cx - 88, 64, 214), (cx + 88, cx + 98, 64, 214), (cx - 98, cx + 98, 204, 216), (cx - 102, cx + 102, 62, 74), (cx - 4, cx + 4, 74, 206)):
            bx(a[0], a[1], 244, 256, a[2], a[3], "trim", 1.5, **TRIM)
        bx(x0, x1, 244, 252, 0, 26, "kerb", 1.5, **STONE)
        add(H.tube("aw", [[(cx - 104, 248, 252), (cx + 104, 248, 252), (cx + 104, 248, 250), (cx - 104, 248, 250)], [(cx - 104, 306, 218), (cx + 104, 306, 218), (cx + 104, 305, 216), (cx - 104, 305, 216)]], "awn" + tg, **dict(TRIM, size=20)))
        add(H.slab("val", [(cx - 104, 218), (cx - 104, 206), (cx + 104, 206), (cx + 104, 218)][::1], 1.0, "awn" + tg, at=(0, 305.5, 0), **TRIM))
        if top > 400:
            for wx in (cx - 60, cx + 60):
                bx(wx - 32, wx + 32, 243, 248, 292, 392, "pane", **WALL)
                for a in ((wx - 38, wx - 30, 286, 398), (wx + 30, wx + 38, 286, 398), (wx - 38, wx + 38, 390, 399), (wx - 42, wx + 42, 284, 293)):
                    bx(a[0], a[1], 244, 254, a[2], a[3], "trim", 1.2, **TRIM)
    # a red letter box and a street lamp
    add(H.lathe("post", [(15, 0), (15, 8), (13, 10), (13, 96), (16, 100), (16, 106), (9, 114), (2, 117)], "letter", n=10, at=(276, 430, 0), **TRIM))
    bx(268, 284, 441, 445, 78, 82, "dark", **SMALL)
    add(H.lathe("lamp", [(11, 0), (11, 12), (6, 18), (4, 24), (3.4, 250), (5, 254), (5, 262)], "iron", n=8, at=(-276, 455, 0), **TRIM))
    add(H.lathe("lantern", [(7, 262), (12, 296), (15, 298), (8, 310), (2, 316)], "glow", n=6, at=(-276, 455, 0), **SMALL))

    def paint(S):
        p = S.is_("pave")
        gx, gy = np.floor(S.x / 62), np.floor(S.y / 58)
        S.ramp(p, PAVE, dv=(H.hash2(gx + 20, gy, 7) - 0.5) * 0.16 + (H.noise2(S.x / 24, S.y / 24, 8) - 0.5) * 0.10)
        S.ramp(p & (((S.x % 62) < 2.2) | ((S.y % 58) < 2.2)), PAVE, dv=-0.24)
        S.ramp(p & ((((S.x % 62) > 2.2) & ((S.x % 62) < 4.4)) | (((S.y % 58) > 55.8))), PAVE, dv=0.12)
        S.ramp(S.is_("kerb"), PAVE, dv=0.10)
        r = S.is_("road")
        S.ramp(r, ROAD, dv=(H.noise2(S.x / 9, S.y / 9, 9) - 0.5) * 0.16 + (H.noise2(S.x / 70, S.y / 50, 3) - 0.5) * 0.14)
        S.ramp(r & (np.abs(S.y - 730) < 7) & ((S.x % 150) < 90), CREAM, dv=0.0)
        S.ramp(r & (S.y < 508), ROAD, dv=-0.14)
        boards(S, S.is_("blue"), S.z, BLUE, w=17, gap=1.6, dv=0.05)
        bricks(S, S.is_("yellow"), S.x, [YEL, PALE, YEL], mortar=YEL, vary=0.05, seed=5, dv=0.02)
        S.ramp(S.is_("trim"), CREAM, dv=0.06)
        window(S, S.is_("pane"))
        S.ramp(S.is_("awnblue"), CREAM, dv=0.06)
        S.ramp(S.is_("awnblue") & ((S.x % 40) < 20), BLUE, dv=0.05)
        S.ramp(S.is_("awnyellow"), CREAM, dv=0.06)
        S.ramp(S.is_("awnyellow") & ((S.x % 40) < 20), GREEN, dv=0.15)
        S.ramp(S.is_("letter"), RED, dv=0.02)
        S.ramp(S.is_("letter") & (np.abs(S.z - 98) < 1.2), "gold")
        S.ramp(S.is_("dark"), "black")
        S.ramp(S.is_("iron"), GREEN, dv=-0.12)
        S.ramp(S.is_("glow"), YEL, dv=0.25)
    finish("street", 1024, paint, light=(-0.25, 0.35, 0.9))


def window(S, m, a=None):
    """A shop window seen from outside: dark blue-green, with slanting bands of reflected sky"""
    u = (S.x if a is None else a) + S.z * 0.6
    S.ramp(m, BLUE, dv=-0.16 + (S.z % 140) / 140 * 0.10)
    S.ramp(m & ((u % 110) < 26), BLUE, dv=0.16)
    S.ramp(m & (np.abs((u % 110) - 34) < 3), BLUE, dv=0.10)


def far():
    """Across the road, seen through the shop window: little shops, a park with trees, hills and the sky"""
    H.reset()
    bx(-1700, 1700, 960, 1130, -16, 0, "pave", **WALL)
    bx(-1700, 1700, 948, 962, -20, 2, "kerb", 2, **STONE)
    bx(-1700, 1700, 1130, 2100, -20, -1, "grass", **WALL)
    # two small shops, with the park between them
    for x0, x1, top, tg, aw in ((-1060, -600, 235, "pinkw", "awna"), (260, 640, 250, "bluew", "awnb"), (640, 1100, 330, "yelw", "awna")):
        cx = (x0 + x1) / 2
        bx(x0, x1, 1140, 1400, 0, top, tg, **WALL)
        bx(x0 - 8, x1 + 8, 1128, 1400, top, top + 14, "trim", 3, **STONE)
        # a pitched roof
        add(H.tube("roof", [[(x0 - 16, 1120, top + 12), (x1 + 16, 1120, top + 12), (x1 + 16, 1420, top + 12), (x0 - 16, 1420, top + 12)], [(x0 + 40, 1262, top + 120), (x1 - 40, 1262, top + 120), (x1 - 40, 1278, top + 120), (x0 + 40, 1278, top + 120)]], "roof", **dict(WALL, light=0.3, sharp=20)))
        w = (x1 - x0) * 0.30
        bx(cx - w * 1.35, cx + w * 0.45, 1136, 1142, 70, 190, "pane", **WALL)
        for a in ((cx - w * 1.35 - 8, cx - w * 1.35, 62, 198), (cx + w * 0.45, cx + w * 0.45 + 8, 62, 198), (cx - w * 1.35 - 8, cx + w * 0.45 + 8, 190, 200), (cx - w * 1.35 - 12, cx + w * 0.45 + 12, 58, 70), (cx - w * 0.45 - 3, cx - w * 0.45 + 3, 70, 190)):
            bx(a[0], a[1], 1130, 1142, a[2], a[3], "trim", 1.5, **TRIM)
        bx(cx + w * 0.8, cx + w * 1.42, 1134, 1142, 0, 196, "fdoor", 2, **TRIM)
        bx(cx + w * 0.92, cx + w * 1.3, 1131, 1136, 100, 180, "pane", **WALL)
        add(H.tube("aw", [[(x0 + 20, 1140, 246), (x1 - 20, 1140, 246), (x1 - 20, 1140, 240), (x0 + 20, 1140, 240)], [(x0 + 20, 1072, 212), (x1 - 20, 1072, 212), (x1 - 20, 1074, 192), (x0 + 20, 1074, 192)]], aw, **dict(TRIM, size=20)))
    # the park: a white fence, trees and round bushes
    for i in range(31):
        x = -588 + i * 26.6
        add(H.slab("pk", [(-7, 0), (-7, 74), (0, 84), (7, 74), (7, 0)], 4, "fence", at=(x, 1150, 0), **TRIM))
    for z in (24, 58):
        bx(-598, 236, 1152, 1156, z, z + 8, "fence", **TRIM)
    def tree(x, y, h, r, seed):
        add(H.limb("trunk", [(x, y, 0), (x + 4, y, h * 0.4), (x - 4, y, h)], [(r * 0.16, r * 0.16), (r * 0.12, r * 0.12), (r * 0.09, r * 0.09)], "bark", n=6, **dict(TRIM, size=20)))
        rng = np.random.RandomState(seed)
        for dx, dz, k in ((0, 0.55, 1.0), (-0.75, 0.1, 0.72), (0.75, 0.05, 0.76), (0.1, -0.15, 0.8), (-0.3, 0.95, 0.62), (0.45, 0.8, 0.6)):
            add(H.blob("crown", r * k, "leaf", at=(x + dx * r, y + rng.uniform(-0.4, 0.4) * r, h + dz * r), rough=0.14, seed=seed + int(k * 100), stretch=(1, 0.9, 0.86), **dict(LEAFY, size=40)))
    tree(-440, 1260, 170, 84, 3)
    tree(75, 1330, 200, 95, 8)
    tree(-250, 1700, 150, 90, 11)
    tree(700, 1600, 420, 160, 14)
    for i, (x, r) in enumerate(((-540, 34), (-350, 34), (-310, 24), (-120, 40), (-60, 30), (10, 36), (190, 38))):
        add(H.blob("shrub", r, "leaf", at=(x, 1180, r * 0.7), rough=0.12, seed=20 + i, **dict(LEAFY, size=25)))
    # hills far off
    for x, y, w, h, tg in ((-900, 2500, 800, 262, "hill"), (500, 2600, 1000, 285, "hill"), (-150, 2300, 700, 190, "hill2"), (1500, 2400, 900, 260, "hill2"), (-1700, 2400, 900, 230, "hill2")):
        add(H.blob("hill", 1.0, tg, at=(x, y, -20), stretch=(w, 260, h), sub=2, **dict(WALL, light=0.3, size=100)))
    # a van and a bench give it some life
    bx(-150, 10, 1000, 1076, 22, 118, "van", 8, **TRIM)
    bx(-206, -146, 1002, 1074, 22, 76, "van", 8, **TRIM)
    bx(-190, -142, 1004, 1072, 72, 114, "vanglass", 6, taper=(0.75, 0.94), **TRIM)
    bx(-206, 14, 996, 1002, 44, 54, "vanline", **TRIM)
    bx(-120, -20, 996, 1001, 66, 104, "vansign", **TRIM)
    for x in (-168, -30):
        add(H.lathe("wheel", [(20, -4), (20, 4), (10, 5)], "tyre", n=10, at=(x, 998, 20), rot=(90, 0, 0), **SMALL))
    van = part("van", 7, (-80, 1038, 0))

    def paint(S):
        S.ramp(S.is_("pave"), PAVE, dv=0.02)
        S.ramp(S.is_("pave") & (((S.x % 90) < 5) | (np.abs(S.y - 1045) < 3)), PAVE, dv=-0.14)
        S.ramp(S.is_("kerb"), PAVE, dv=0.1)
        S.ramp(S.is_("grass"), LEAF, dv=0.12 + (H.noise2(S.x / 40, S.y / 40, 2) - 0.5) * 0.2)
        boards(S, S.is_("pinkw"), S.z, PINK, w=20, gap=2.6, dv=0.06, deep=0.14)
        boards(S, S.is_("bluew"), S.z, SKYB, w=20, gap=2.6, dv=-0.06, deep=0.14)
        bricks(S, S.is_("yelw"), S.x, [BRICK, BRICK3], w=44, h=16, gap=3, seed=6)
        S.ramp(S.is_("trim", "fence"), CREAM, dv=0.1)
        rf = S.is_("roof")
        S.ramp(rf, BRICK2, dv=(H.hash2(np.floor(S.x / 24) + 40, np.floor(S.z / 13), 4) - 0.5) * 0.2)
        S.ramp(rf & ((S.z % 13) < 3), BRICK2, dv=-0.16)
        window(S, S.is_("pane"))
        S.ramp(S.is_("fdoor"), GREEN, dv=0.08)
        for t, r in (("awna", RED), ("awnb", YEL)):
            S.ramp(S.is_(t), CREAM, dv=0.08)
            S.ramp(S.is_(t) & ((S.x % 60) < 30), r, dv=0.08)
        S.ramp(S.is_("leaf"), LEAF, dv=0.04)
        S.ramp(S.is_("bark"), WOOD, dv=-0.12)
        S.ramp(S.is_("hill"), ["#4a7f96", "#5f9a9c", "#7cb39c", "#9cc99c", "#bedba4", "#e2ecb8"])
        S.ramp(S.is_("hill2"), ["#357064", "#4b8c62", "#6aa862", "#92c26c", "#bcd884", "#e4eda8"])
        S.ramp(S.is_("van"), CREAM, dv=0.1)
        S.ramp(S.is_("vanglass"), BLUE, dv=-0.1)
        S.ramp(S.is_("vanline"), RED, dv=0.05)
        S.ramp(S.is_("vansign"), MINT, dv=0.05)
        S.ramp(S.is_("tyre"), "black", dv=0.05)
    finish("far", 2048, paint, light=(-0.3, -0.5, 0.8), keep=[van])


def sky_picture():
    """The sky: blue, paler toward the ground, with chunky clouds. Wraps round, and round again"""
    W, HH = 768, 192
    y, x = np.indices((HH, W)).astype(float)
    t = y / HH                                                 # 0 = the ground, 1 = high up
    S = H.Sheet(x, t, y, np.full((HH, W), 0.5), np.ones((HH, W), int))
    S.v = np.clip(0.98 - t * 1.0, 0, 1)
    S.ramp(np.ones((HH, W), bool), ["#3f83cc", "#5b9fdd", "#7fbbe8", "#a6d3ee", "#cbe6f0", "#eaf3ea"])
    rng = np.random.RandomState(4)
    clouds = [(60, 96, 1.2), (190, 128, 0.9), (300, 84, 1.4), (430, 118, 1.1), (560, 90, 1.3), (690, 130, 1.0), (130, 58, 0.8), (370, 52, 0.9), (500, 56, 0.7), (640, 54, 0.9)]
    depth = np.full((HH, W), -9.0)
    base = np.zeros((HH, W))
    for cx, cy, s in clouds:
        for k in range(8):
            q = (k - 3.5) / 3.5
            r = (20 * (1 - q * q * 0.75) + rng.uniform(-3, 3)) * s
            px, py = cx + q * 40 * s, cy + rng.uniform(0, 8) * s * (1 - abs(q))
            dx = (x - px + W / 2) % W - W / 2
            d = r - np.hypot(dx, (y - py) * 1.25)
            d = np.where(y < cy - 5 * s, -9, d)                 # flat bottoms
            up = np.clip((y - cy) / (24 * s), -0.3, 1) * 0.55 + np.clip(-dx / r, -1, 1) * 0.18 + 0.42
            hit = d > np.maximum(depth, 0)
            base = np.where(hit, up, base)
            depth = np.maximum(depth, d)
    m = depth > 0
    S.v = base
    S.ramp(m, ["#93b4d8", "#b3cce6", "#d4e2ee", "#f2f3ec", "#fffdf2", "#ffffff"])
    im = H.to_image("sky", S.img)
    im.filepath_raw = os.path.join(P.ROOT, "godot", "models", "shop_sky.png")
    im.file_format = "PNG"
    im.save()
    print("SKY", im.filepath_raw)


def room():
    """Inside: the floor, the papered walls, the ceiling, shelves of jars, the menu's frame, lamps, a table"""
    H.reset()
    bx(-300, 300, -200, 232, -6, 0, "floor", **WALL)
    bx(-300, 300, -208, -200, 0, 320, "paperx", **WALL)
    bx(-308, -300, -208, 232, 0, 320, "papery", **WALL)
    bx(300, 308, -208, 232, 0, 320, "papery", **WALL)
    bx(-308, 308, -208, 232, 320, 328, "ceil", **WALL)
    for x in (-300, 300):
        bx(min(x, x - math.copysign(3, x)), max(x, x - math.copysign(3, x)), -200, 231, 0, 11, "skirt", 0.8, **TRIM)
        bx(min(x, x - math.copysign(4, x)), max(x, x - math.copysign(4, x)), -200, 231, 86, 95, "rail", 1.0, **TRIM)
        bx(min(x, x - math.copysign(8, x)), max(x, x - math.copysign(8, x)), -200, 231, 310, 320, "crown", 2.0, **TRIM)
    for y in (-110, 10, 130):
        bx(-300, 300, y - 8, y + 8, 306, 321, "beam", 1.5, **TRIM)
    # the menu board's frame on the left wall (the game draws the menu on it)
    for a in ((52, 148, 238, 246), (52, 148, 124, 132), (52, 60, 124, 246), (140, 148, 124, 246)):
        bx(-301, -295, a[0], a[1], a[2], a[3], "wood", 1.2, **TRIM)
    # shelves behind you, with jars and boxes
    rng = np.random.RandomState(5)
    for x0, x1 in ((-240, -84), (100, 256)):
        for z in (138, 182):
            bx(x0, x1, -200, -176, z - 3, z, "wood", 0.8, **TRIM)
            for x in (x0 + 14, x1 - 14):
                add(H.slab("bracket", [(-200, z - 3), (-182, z - 3), (-200, z - 20)], 3, "brass", plane="YZ", at=(x, 0, 0), **METAL))
            x = x0 + 14
            while x < x1 - 10:
                k = rng.randint(0, 4)
                if k < 2:
                    r, h = rng.uniform(6.5, 8.5), rng.uniform(16, 24)
                    add(H.lathe("jar", [(r * 0.9, 0), (r, 2), (r, h * 0.8), (r * 0.7, h)], "jar%d" % rng.randint(0, 4), n=8, at=(x, -188, z), **SMALL))
                    add(H.lathe("lid", [(r * 0.8, 0), (r * 0.8, 3), (r * 0.3, 4.5)], "brass", n=8, at=(x, -188, z + h), **METAL))
                    x += r * 2 + 4
                elif k == 2:
                    bx(x - 6, x + 12, -197, -180, z, z + 15, "box%d" % rng.randint(0, 3), 0.8, **SMALL)
                    x += 25
                else:
                    for q in range(3):
                        add(H.lathe("bowl", [(4, 0), (8.5, 6), (7.5, 6), (3, 1)], "cup", n=8, at=(x + 2, -188, z + q * 3.2), **SMALL))
                    x += 23
    # three green lamps over the counter
    for x in (-130, -20, 90):
        rod((x, -10, 322), (x, -10, 271), 0.8, "black", n=4)
        add(H.lathe("shade", [(3, 12), (4.5, 8), (9, 6), (17, -5), (16, -5), (8, 4), (3, 6)], "green", n=10, at=(x, -10, 262), **dict(TRIM, size=6)))
        add(H.blob("bulb", 4.2, "bulb", at=(x, -10, 258), **SMALL))
        add(H.lathe("rose", [(6, 0), (6, 3), (2, 5)], "brass", n=8, at=(x, -10, 316), **METAL))
    # a little round table with two stools by the window side, and a vase
    tx, ty = 226, 150
    add(H.lathe("top", [(28, 0), (30, 1), (30, 4), (28, 5)], "marble", n=12, at=(tx, ty, 70), **TRIM))
    add(H.lathe("leg", [(17, 0), (17, 2), (4, 5), (2.6, 12), (2.6, 66), (8, 70)], "black", n=8, at=(tx, ty, 0), **METAL))
    for sx, sy in ((-46, -14), (10, 50), ):
        add(H.lathe("seat", [(15, 0), (17, 2), (17, 7), (13, 10)], "cushion", n=10, at=(tx + sx, ty + sy, 44), **TRIM))
        add(H.lathe("post", [(14, 0), (14, 2), (3, 5), (2.4, 44)], "steel", n=8, at=(tx + sx, ty + sy, 0), **METAL))
    add(H.lathe("vase", [(3.5, 0), (5, 4), (4.5, 9), (2.6, 13), (3.4, 15)], "cup", n=8, at=(tx, ty, 75), **SMALL))
    for i, (dx, dy, dz) in enumerate(((-4, 1, 27), (4, -2, 30), (0, 4, 24), (6, 3, 25))):
        rod((tx, ty, 86), (tx + dx, ty + dy, 75 + dz), 0.45, "leaf", n=3)
        add(H.blob("bloom", 3.4, "fl%d" % (i % 3), at=(tx + dx, ty + dy, 76 + dz), **SMALL))
    vase = part("vase", 9, (tx, ty, 75))
    # a pot plant on the window ledge
    add(H.lathe("pot", [(6, 0), (8, 11), (9, 11), (9, 14), (7, 14)], "pot", n=8, at=(-158, 222, 77), **SMALL))
    for i in range(7):
        a = i * 0.9
        q = Vector((-158 + math.cos(a) * 9, 220 + math.sin(a) * 6, 103 + (i % 3) * 5))
        add(H.limb("lf", [(-158, 222, 90), ((-158 + q.x) / 2, (222 + q.y) / 2, 99), tuple(q)], [(0.8, 0.5), (3.6, 0.8), (0.4, 0.2)], "leaf", n=4, up=(0, 0, 1), flat=True, **LEAFY))
    plant = part("plant", 7, (-158, 222, 89))
    # the door mat
    bx(44, 136, 165, 222, 0, 1.6, "mat", 0.6, **TRIM)

    def paint(S):
        f = S.is_("floor")
        i, j = np.floor(S.x / 25), np.floor(S.y / 25)
        a, b = S.x % 25, S.y % 25
        chk = (i + j) % 2 > 0
        dv = (H.hash2(i + 30, j + 30, 3) - 0.5) * 0.12 + 0.10 * ((b > 21.5) | (a < 3.0)) - 0.08 * ((b < 3.0) | (a > 22.0))
        S.ramp(f & chk, CREAM, dv=dv + 0.02)
        S.ramp(f & ~chk, MINT, dv=dv - 0.03)
        S.ramp(f & ((a < 1.1) | (b < 1.1)), MINT, dv=-0.30)
        paper(S, S.is_("paperx"), S.x)
        paper(S, S.is_("papery"), S.y)
        boards(S, S.is_("ceil"), S.x, CREAM, w=24, gap=1.6, dv=0.08)
        S.ramp(S.is_("skirt"), MINT, dv=-0.08)
        S.ramp(S.is_("rail"), PINK, dv=0.02)
        S.ramp(S.is_("crown"), CREAM, dv=0.08)
        wood(S, S.is_("beam"), S.x, S.z, OAK, w=30, dv=-0.08)
        wood(S, S.is_("wood"), S.x + S.y, S.z, WOOD, w=30, dv=0.0)
        S.ramp(S.is_("brass"), "brass", dv=0.05)
        S.ramp(S.is_("black"), "black", dv=0.1)
        S.ramp(S.is_("green"), GREEN, dv=0.06)
        S.ramp(S.is_("bulb"), YEL, dv=0.35)
        S.ramp(S.is_("marble"), "marble")
        S.ramp(S.is_("steel"), "steel", dv=0.05)
        S.ramp(S.is_("cushion"), RED, dv=0.02)
        S.ramp(S.is_("cup"), CREAM, dv=0.05)
        S.ramp(S.is_("pot"), BRICK3)
        S.ramp(S.is_("leaf"), LEAF, dv=0.06)
        for k, r in enumerate((RED, YEL, PINK)):
            S.ramp(S.is_("fl%d" % k), r, dv=0.12)
        for k, r in enumerate((STRAW, YEL, MINTICE, CHOC)):
            m = S.is_("jar%d" % k)
            S.ramp(m, r, dv=(H.noise2(S.x / 1.8, S.z / 1.8, k) - 0.5) * 0.5)
            S.ramp(m & (np.sin(S.x * 0.9) > 0.75), CREAM, dv=0.15)
        for k, r in enumerate((MAROON, MINT, PINK)):
            S.ramp(S.is_("box%d" % k), r, dv=0.05)
            S.ramp(S.is_("box%d" % k) & (np.abs(S.z % 44 - 13) < 2.5), CREAM)
        m = S.is_("mat")
        S.ramp(m, WOOD, dv=-0.14 + (H.noise2(S.x / 2, S.y / 2, 6) - 0.5) * 0.2)
        S.ramp(m & ((np.abs(np.abs(S.x - 90) - 40) < 2) | (np.abs(np.abs(S.y - 193.5) - 23) < 2)), CREAM, dv=-0.05)
    finish("room", 2048, paint, light=(0.05, -0.1, 1.0), keep=[vase, plant])


def shade():
    """A roller shade for the big window, under its crossbar, modelled pulled down. The game rolls it up
    (shop_toys.gd): the hem moves, and the cloth is eight strips that follow it and vanish into the roll"""
    H.reset()
    X0, X1, Y, top, low, n = -165.0, -15.0, 230.0, 187.5, 95.5, 8
    for x, s in ((X0, -1), (X1, 1)):                             # the brackets, on the window frame
        bx(min(x, x + s * 4), max(x, x + s * 4), Y - 4.5, Y + 5, top - 5, top + 4.4, "brass", 0.8, **METAL)
    keep = []
    rod((X0, Y + 0.6, top), (X1, Y + 0.6, top), 3.6, "cloth", n=8, **dict(TRIM, crease=0.3))
    keep.append(part("shade_roll", 1, (-90, Y + 0.6, top)))
    h = (top - low) / n
    for i in range(n):                                           # 0 is the lowest
        z = low + i * h
        bx(X0 - 2, X1 + 2, Y - 0.4, Y + 0.4, z, z + h, "cloth", kind="plain", size=30, base=0.56, crease=0.0, edge=0.0, light=0.0, grain=0.03)
        keep.append(part("shade_s%d" % i, 1, (-90, Y, z)))
    bx(X0 - 2.5, X1 + 2.5, Y - 1.6, Y + 1.6, low - 3.2, low, "wood", 0.7, **SMALL)      # the hem's slat, a cord and a ring to pull
    rod((-90, Y - 0.6, low - 3), (-90, Y - 0.6, low - 10), 0.55, "string", n=4, size=1)
    add(H.limb("ring", [(-90 + 2.7 * math.sin(a), Y - 0.6, low - 12.6 + 2.7 * math.cos(a)) for a in [math.radians(k * 45) for k in range(9)]], [(0.8, 0.8)] * 9, "ring", n=5, up=(0, 1, 0), **SMALL))
    keep.append(part("shade_hem", 3, (-90, Y, low)))

    def paint(S):
        c = S.is_("cloth")
        S.ramp(c, CREAM, dv=0.04)
        S.ramp(c & (np.floor((S.x - X0) / 10.0) % 2 < 1), PINK, dv=0.10)
        f = c & (S.z < top - 5)                                  # (not on the roll) a scoop in a cone, on a cream round
        r = np.hypot(S.x + 90, S.z - 142)
        S.ramp(f & (r < 31), PINK, dv=-0.08)
        S.ramp(f & (r < 28.5), CREAM, dv=0.10)
        k = f & (S.z > 119) & (S.z < 142) & (np.abs(S.x + 90) < (S.z - 119) * 0.46)
        S.ramp(k, WAFFLE, dv=0.0)
        S.ramp(k & ((((S.x + S.z) % 6) < 1.5) | (((S.x - S.z) % 6) < 1.5)), WAFFLE, dv=-0.2)
        q = np.hypot(S.x + 90, S.z - 148)
        s = f & ((q < 12) | ((np.abs(S.z - 141) < 2.6) & (np.abs(S.x + 90) < 13.5)))
        S.ramp(s, MINTICE, dv=-0.12)
        S.ramp(s & (np.hypot(S.x + 94, S.z - 152) < 6), MINTICE, dv=0.14)
        S.ramp(f & (np.hypot(S.x + 90, S.z - 161) < 3.6), RED, dv=0.05)
        wood(S, S.is_("wood"), S.x, S.z, OAK, w=30, dv=-0.05)
        S.ramp(S.is_("brass", "ring"), "brass", dv=0.06)
        S.ramp(S.is_("string"), CREAM, dv=0.0)
    finish("shade", 1024, paint, light=(0.05, -0.6, 0.8), keep=keep)


def ringplate(cx, cy, half, r, z0, z1, tag, n=24, **kw):
    """A square plate with a round hole, for a tub to sit in"""
    outer, inner = [], []
    for k in range(n):
        a = 2 * math.pi * k / n
        c, s = math.cos(a), math.sin(a)
        q = half / max(abs(c), abs(s))
        outer.append((cx + c * q, cy + s * q))
        inner.append((cx + c * r, cy + s * r))
    P3 = lambda pts, z: [(x, y, z) for x, y in pts]
    return add(H.tube("plate", [P3(outer, z0), P3(outer, z1), P3(inner, z1), P3(inner, z0)], tag, caps=(False, False), sharp=30, **kw))


def counter():
    """The counter: pink panelled front, staff side with drawers and doors, a butcher-block top, and the
    ice cream case with a hole for each tub (yours is lifted out by the game)"""
    H.reset()
    hx, hy, hh = -42.0, -2.0, 16.0
    def holed(x0, x1, y0, y1, z0, z1, tag, **kw):
        bx(x0, hx - hh, y0, y1, z0, z1, tag, **kw)
        bx(hx + hh, x1, y0, y1, z0, z1, tag, **kw)
        bx(hx - hh, hx + hh, y0, hy - hh, z0, z1, tag, **kw)
        bx(hx - hh, hx + hh, hy + hh, y1, z0, z1, tag, **kw)
    holed(-180, 120, -26, 26, 8, 90, "body", **WALL)
    bx(hx - hh, hx + hh, hy - hh, hy + hh, 8, 66, "body", **WALL)
    bx(-176, 116, -22, 22, 0, 9, "kick", **WALL)
    holed(-184, 124, -31, 31, 90, 94, "top", **dict(TRIM, size=6))
    # customer side: raised panels with a rounded top edge
    for i in range(6):
        x = -155 + i * 50
        bx(x - 20, x + 20, 25, 28, 18, 80, "panel", 1.5, **TRIM)
    # staff side: two doors, a stack of drawers, an open shelf with bowls
    for x0, x1 in ((-176, -132), (-130, -86), (-84, -40), (74, 116)):
        bx(x0, x1, -29, -25, 12, 66 if x0 < 60 else 86, "panel", 1.4, **TRIM)
        bx(x0 + 7, x1 - 7, -30.2, -28, 19, 59 if x0 < 60 else 79, "inset", 1.0, **TRIM)
        kx = x1 - 4 if x0 != -130 else x0 + 4
        add(H.blob("knob", 1.9, "brass", at=(kx, -31.5, 46), **METAL))
    # four drawers that open (Liam, Dec 29: more to play with). Each is painted while it's 15 cm out, in the light; the game shuts it
    keep = []
    for name, x0, x1, z0, z1 in (("drawer_a", -130, -86, 68, 86), ("drawer_b", -84, -40, 68, 86), ("drawer_c", -38, 16, 64, 86), ("drawer_d", 18, 72, 64, 86)):
        bx(x0 + 1.5, x1 - 1.5, -26.8, -25.8, z0 + 1.5, z1 - 1.5, "hole", 0.0, **SMALL)
        n0, cx, cz, o = len(obs), (x0 + x1) / 2, (z0 + z1) / 2, -15
        bx(x0, x1, -29 + o, -25 + o, z0, z1, "panel", 1.4, **TRIM)
        add(H.limb("pull", [(cx - 6, -29 + o, cz), (cx - 5, -32 + o, cz), (cx + 5, -32 + o, cz), (cx + 6, -29 + o, cz)], (1.0, 1.0), "brass", n=5, up=(0, 0, 1), **METAL))
        bx(x0 + 2.5, x1 - 2.5, -26 + o, 2 + o, z0 + 2.5, z0 + 3.5, "boxwood", 0.0, **SMALL)
        for q in (x0 + 2.5, x1 - 4):
            bx(q, q + 1.5, -26 + o, 2 + o, z0 + 2.5, z1 - 3.5, "boxwood", 0.0, **SMALL)
        z = z0 + 3.5
        if name in ("drawer_a", "drawer_b"):                      # little jars of toppings
            for i, tg in enumerate((("bit_straw", "mint", "choc"), ("mint", "straw", "bit_straw"))[name == "drawer_b"]):
                q = x0 + 9.5 + i * 12.5
                add(H.lathe("pot", [(4.2, 0), (4.6, 1), (4.6, 7), (3.8, 8.4)], tg, n=9, at=(q, -17.5 + o, z), **SMALL))
                add(H.lathe("lid", [(4.4, 0), (4.4, 1.6), (3.6, 2.2)], "steel", n=9, at=(q, -17.5 + o, z + 8), **METAL))
        elif name == "drawer_c":                                  # paper cups, in stacks
            for i in range(4):
                for j in range(3):
                    add(H.lathe("cup", [(3.6, 0), (4.8, 6), (5.4, 6.2), (5.4, 7), (4.6, 7), (3.4, 1)], "towel" if (i + j) % 2 else "case", n=9, at=(x0 + 10 + i * 11.4, -17.5 + o, z + j * 2.6), **SMALL))
        else:                                                     # a spare scoop, and napkins
            bx(x0 + 7, x0 + 22, -24 + o, -9 + o, z, z + 7, "case", 0.6, **SMALL)
            add(H.limb("sh", [(x0 + 48, -13 + o, z + 3), (x0 + 36, -17 + o, z + 3.4)], (1.4, 1.4), "straw", n=6, up=(0, 0, 1), **SMALL))
            add(H.blob("bowl", 4.4, "steel", at=(x0 + 31, -18.6 + o, z + 4.2), stretch=(1, 1, .7), **METAL))
        keep.append(part(name, len(obs) - n0, (cx, -27 + o, cz)))
    for x0, x1, z0, z1 in ((-176, -132, 68, 86), (-38, 16, 40, 62), (18, 72, 40, 62), (-38, 16, 12, 38), (18, 72, 12, 38)):
        bx(x0, x1, -29, -25, z0, z1, "panel", 1.4, **TRIM)
        cx, cz = (x0 + x1) / 2, (z0 + z1) / 2
        add(H.limb("pull", [(cx - 6, -29, cz), (cx - 5, -32, cz), (cx + 5, -32, cz), (cx + 6, -29, cz)], (1.0, 1.0), "brass", n=5, up=(0, 0, 1), **METAL))
    # a tea towel over a drawer pull
    add(H.slab("towel", [(-9, 0), (9, 0), (8.4, -30), (-8.6, -28)], 1.6, "towel", at=(45, -48.4, 76), bevel=0.5, **TRIM))      # (on its drawer, painted open too)
    keep.append(part("towel", 1, (45, -47, 76)))
    # the case: a cream enamel top with a steel edge, one hole per tub
    x0, x1, z0, z1 = -167.5, -22.5, 92, 98
    holes = [-150, -114, -78, hx]
    for cx in holes:
        ringplate(cx, hy, 17.2, 14.9, z0, z1, "case", **dict(TRIM, size=5))
        add(H.lathe("rim", [(15.0, 0), (16.6, 0.2), (16.6, 1.2), (15.0, 1.4)], "steel", n=20, at=(cx, hy, z1 - 0.3), caps=(False, False), **METAL))
    edges = [x0] + [c + s * 17.2 for c in holes for s in (-1, 1)] + [x1]
    for a, b in zip(edges[::2], edges[1::2]):
        if b - a > 0.2:
            bx(a, b, hy - 17.2, hy + 17.2, z0, z1, "case", **dict(TRIM, size=5))
    bx(x0, x1, -28, hy - 17.2, z0, z1, "case", **dict(TRIM, size=5))
    bx(x0, x1, hy + 17.2, 28, z0, z1, "case", **dict(TRIM, size=5))
    for a in ((x0 - 1.5, x1 + 1.5, -29.5, -27.5), (x0 - 1.5, x1 + 1.5, 27.5, 29.5), (x0 - 1.5, x0 + 0.5, -29, 29), (x1 - 0.5, x1 + 1.5, -29, 29)):
        bx(a[0], a[1], a[2], a[3], 91.5, 99.0, "steel", 0.7, **METAL)
    # the other tubs: full and level like yours, smoothed over with a paddle (Liam, Dec 26: flat, no extra scoops)
    rng = np.random.RandomState(3)
    for cx, tg in zip(holes[:3], ("choc", "straw", "mint")):
        n0 = len(obs)
        add(H.lathe("wall", [(13.6, -12), (14.4, -2.4)], "tubrim", n=20, at=(cx, hy, 101.4), caps=(True, False), **SMALL))
        add(H.lathe("tubrim", [(14.95, -2.2), (16.0, -2.0), (16.3, -1.0), (16.0, 0.0), (15.0, 0.2), (14.5, -0.2), (14.3, -2.0)], "tubrim", n=28, at=(cx, hy, 101.4), caps=(False, False), **SMALL))
        rings, n = [], 28
        for r in (14.5, 12.4, 10.0, 7.6, 5.2, 2.8, 0.8):          # a shallow wave runs round in a spiral
            ring = []
            for k in range(n):
                a = 2 * math.pi * k / n
                dz = 0.0 if r > 14 else 0.34 * math.sin(a + r * 0.85 + cx) + 0.2 * math.sin(3 * a - r * 0.5)
                ring.append((cx + math.cos(a) * r, hy + math.sin(a) * r, 99.7 + (14.5 - r) * 0.04 + dz))
            rings.append(ring)
        add(H.tube("ice", rings, tg, caps=(False, True), sharp=60, **dict(LEAFY, size=6, grain=0.12, light=0.3)))
        for k in range(15 if tg != "straw" else 11):               # bits half sunk in it
            a, r = rng.uniform(0, 6.283), 12.6 * math.sqrt(rng.uniform(0.02, 1))
            add(H.box("bit", (2.0, 1.4, 1.2), "bit_" + tg, at=(cx + math.cos(a) * r, hy + math.sin(a) * r, 100.1), rot=(rng.uniform(-30, 30), rng.uniform(-30, 30), rng.uniform(0, 180)), **SMALL))
        keep.append(part("tub_" + tg, len(obs) - n0, (cx, hy, 99.7)))
    # the glass's frame: posts, a rail along the top (the panes themselves are made in the game)
    for x in (-166, -94.5, -23):
        add(H.limb("post", [(x, 28.5, 97), (x, 29.0, 118), (x, 25.0, 130)], (1.2, 1.2), "steel", n=6, up=(0, 1, 0), **METAL))
    rod((-168, 25, 130.5), (-21, 25, 130.5), 1.5, "steel")
    # little stands for the flavour cards, on your side of the case
    for cx in holes[:3]:
        bx(cx - 13.5, cx + 13.5, -31.6, -29.2, 90.6, 99.4, "card", 0.5, **SMALL)
    bx(hx - 17, hx + 17, -31.6, -29.2, 89.6, 103.4, "card", 0.5, **SMALL)          # yours is bigger

    def paint(S):
        S.ramp(S.is_("body"), PINK, dv=-0.05)
        S.ramp(S.is_("body") & (np.abs(S.y) < 24) & (np.abs(S.x + 42) < 17), PINK, dv=-0.35)
        S.ramp(S.is_("panel"), PINK, dv=0.05)
        S.ramp(S.is_("inset"), PINK, dv=0.12)
        S.ramp(S.is_("kick"), MAROON, dv=-0.1)
        S.ramp(S.is_("hole"), MAROON, dv=-0.36)
        S.ramp(S.is_("boxwood"), OAK, dv=-0.05)
        wood(S, S.is_("top"), S.x, S.y, OAK, w=7.6, vary=0.10, gap=0.7, dv=-0.24)
        S.ramp(S.is_("case"), CREAM, dv=-0.16)
        S.ramp(S.is_("steel"), "steel", dv=0.08)
        S.ramp(S.is_("brass"), "brass", dv=0.08)
        S.ramp(S.is_("card"), MAROON, dv=-0.18)
        swirl = (H.noise2(S.x / 5, S.y / 1.6 + S.z / 2.2, 4) - 0.5) * 0.18
        S.ramp(S.is_("tubrim"), MAROON, dv=-0.16)
        S.ramp(S.is_("choc"), CHOC, dv=swirl - 0.02)
        S.ramp(S.is_("straw"), STRAW, dv=swirl - 0.24)
        S.ramp(S.is_("mint"), MINTICE, dv=swirl - 0.24)
        S.ramp(S.is_("bit_choc"), CHOC, dv=0.35)
        S.ramp(S.is_("bit_straw"), RED, dv=0.05)
        S.ramp(S.is_("bit_mint"), CHOC, dv=-0.05)
        t = S.is_("towel")
        S.ramp(t, CREAM, dv=0.05)
        S.ramp(t & (((S.x % 6) < 1.6) | ((S.z % 6) < 1.6)), RED, dv=0.12)
    finish("counter", 2048, paint, light=(0.1, -0.35, 0.95), keep=keep)


def props():
    """What stands on the counter: the brass till, cones in a holder, sprinkle jars, a bell, napkins, a tip jar;
    and the kid's step stool in front"""
    H.reset()
    T = 94.0
    # --- the till, an old brass one: drawer, sloping keys, a window for the price, a crank
    x, y = 90.0, -7.0
    bx(x - 20, x + 20, y - 17, y + 15, T, T + 10, "tillwood", 1.2, **SMALL)
    # its drawer, painted while it's open (15 cm out) so its inside gets light; the game pushes it shut
    q, n0 = y - 15, len(obs)
    bx(x - 16.5, x + 16.5, q - 18.2, q - 16, T + 1.8, T + 8.2, "brassd", 0.7, **METAL)
    add(H.blob("k", 1.6, "steel", at=(x, q - 19, T + 5), **METAL))
    bx(x - 15.5, x + 15.5, q - 16.2, q + 6, T + 2.2, T + 3, "tillwood", 0.0, **SMALL)
    for dx in (-15.5, -5.2, 5.2, 14.7):
        bx(x + dx, x + dx + 0.8, q - 16.2, q + 6, T + 2.6, T + 7.2, "tillwood", 0.0, **SMALL)
    bx(x - 15.5, x + 15.5, q + 5.2, q + 6, T + 2.6, T + 7.2, "tillwood", 0.0, **SMALL)
    for i, (dx, h) in enumerate(((-10, 2.6), (0.2, 1.7))):
        bx(x + dx - 3.6, x + dx + 3.6, q - 14.4, q - 1.5, T + 3, T + 3 + h, "bill", 0.3, **SMALL)
        bx(x + dx - 3.7, x + dx + 3.7, q - 8.8, q - 7.2, T + 3, T + 3.3 + h, "key", 0.0, **SMALL)
    for i in range(12):
        add(H.lathe("c", [(1.3, 0), (1.3, 0.5)], "coin" if i % 3 else "steel", n=8, at=(x + 7.8 + (i % 3) * 2.5 + (i // 3 % 2) * 0.7, q - 13.5 + (i // 3) * 3.6, T + 3 + (i * 7 % 5) * 0.28), rot=((i * 37) % 21 - 10, (i * 53) % 25 - 12, 0), **SMALL))
    drawer = part("drawer", len(obs) - n0, (x, y - 1.5, T + 5))
    side = [(-16, 0), (-16, 5), (-3, 14), (-1, 24), (4, 29), (11, 29), (14, 24), (14, 0)]
    add(H.slab("till", side, 34, "brass", plane="YZ", at=(x, y, T + 10), bevel=1.2, **dict(METAL, size=6)))
    for sx in (-1, 1):
        add(H.slab("cheek", [(-14, 1), (-14, 4.4), (-2, 12.6), (0.2, 23), (4.6, 27.4), (10.4, 27.4), (12.4, 23), (12.4, 1)], 1.4, "brassd", plane="YZ", at=(x + sx * 17.4, y, T + 10), bevel=0.4, **METAL))
    for r in range(3):
        for c in range(7):
            q = 0.18 + r * 0.30
            ky, kz = y - 16 + 13 * q, T + 15 + 9 * q
            kx = x - 12.6 + c * 4.2
            rod((kx, ky, kz - 0.5), (kx, ky - 1.8, kz + 2.4), 0.5, "steel", n=4)
            add(H.lathe("key", [(1.7, 0), (1.7, 0.8), (1.2, 1.1)], "keyr" if c == 6 else "key", n=8, at=(kx, ky - 1.9, kz + 2.4), rot=(35, 0, 0), **SMALL))
    bx(x - 12, x + 12, y - 2.4, y + 0.6, T + 26.5, T + 35.5, "window", 0.6, **SMALL)
    bx(x - 13.6, x + 13.6, y - 1.6, y + 9, T + 35, T + 38, "brassd", 0.9, **METAL)
    bx(x - 13.6, x - 11.6, y - 3, y + 8, T + 24, T + 36, "brass", 0.5, **METAL)
    bx(x + 11.6, x + 13.6, y - 3, y + 8, T + 24, T + 36, "brass", 0.5, **METAL)
    add(H.slab("crest", [(-10, 0), (-7, 5), (-3, 6), (0, 9), (3, 6), (7, 5), (10, 0)], 2, "brass", at=(x, y + 3, T + 37.6), bevel=0.4, **METAL))
    rod((x + 18, y + 2, T + 20), (x + 23, y + 2, T + 20), 1.0, "steel")
    rod((x + 22.4, y + 2, T + 20), (x + 22.4, y - 7, T + 26), 0.9, "steel")
    add(H.blob("grip", 2.2, "keyr", at=(x + 24.5, y - 7.6, T + 26.4), **SMALL))
    crank = part("crank", 3, (x + 20, y + 2, T + 20))
    # --- a stack of waffle cones in a striped holder
    x, y = 45.0, -12.0
    add(H.lathe("cup", [(6.4, 0), (7.0, 1), (6.4, 12.5), (7.2, 13.5), (6.4, 13.6), (5.4, 6)], "holder", n=12, at=(x, y, T), **SMALL))
    for i in range(4):
        add(H.lathe("cone", [(1.4, 0), (5.6, 13.5), (6.0, 13.8), (6.0, 15.6), (5.0, 15.6), (1.0, 4)], "waffle", n=10, at=(x + (i % 2) * 0.3, y, T + 2.6 + i * 3.3 + (30 if i == 3 else 0)), **SMALL))      # (the top one is painted 30 cm up, in the light; the game sets it down)
        if i == 2:
            cones = part("cones", 4, (x, y, T))
    top_cone = part("top_cone", 1, (x, y, T + 42.5))
    # --- sprinkle jars
    jars = []
    for i, (jx, jy, r, h, tg) in enumerate(((-12.0, 6.0, 4.6, 12.0, "sprinkle"), (-3.0, 12.0, 4.2, 10.5, "cherry"))):
        add(H.lathe("jar", [(r * 0.92, 0), (r, 1), (r, h * 0.86), (r * 0.82, h)], tg, n=10, at=(jx, jy, T), **SMALL))
        add(H.lathe("lid", [(r * 0.96, 0), (r * 0.96, 2), (r * 0.5, 3), (0.9, 3.2), (1.5, 4.4), (0.8, 5.4)], "steel", n=10, at=(jx, jy, T + h), **METAL))
        jars.append(part("jar_" + tg, 2, (jx, jy, T)))
    # --- a tip jar, a brass bell and napkins
    add(H.lathe("tips", [(4.4, 0), (5.0, 1.2), (5.0, 10), (4.4, 12), (4.8, 12.8), (4.0, 12.8), (4.0, 9)], "tips", n=10, at=(66.5, 14, T), **SMALL))
    tips = part("tips", 1, (66.5, 14, T))
    add(H.lathe("c", [(1.7, 0), (1.7, 0.6)], "coin", n=10, at=(66.5, 14, T + 26), rot=(80, 0, 20), **SMALL))      # drops in when you click the jar
    tip_coin = part("tip_coin", 1, (66.5, 14, T + 26))
    add(H.lathe("bellb", [(4.6, 0), (4.6, 1.2), (3.6, 1.6)], "tillwood", n=12, at=(24, -14, T), **SMALL))
    add(H.lathe("bell", [(4.0, 1.6), (3.8, 3.2), (2.6, 4.8), (0.9, 5.4)], "brass", n=12, at=(24, -14, T), **METAL))
    bell = part("bell", 1, (24, -14, T + 1.6))
    add(H.lathe("plunger", [(0.8, 4.6), (0.8, 6.4), (1.3, 6.6), (0.8, 7.4)], "brass", n=12, at=(24, -14, T), **METAL))
    plunger = part("plunger", 1, (24, -14, T + 5))
    # (between the cones and the till, touching neither: Liam, Dec 29)
    bx(53.6, 65.6, -18, -9, T, T + 2, "steel", 0.4, **METAL)
    bx(54.4, 64.8, -16.4, -10.6, T + 1, T + 9.5, "napkin", 0.5, **SMALL)
    bx(54.6, 64.6, -13.7, -13.4, T + 12, T + 21, "napkin", 0.0, **SMALL)      # one to pull out
    napkin = part("napkin", 1, (59.6, -13.5, T + 12))
    for yy in (-17.4, -9.6):
        bx(53.6, 65.6, yy - 0.5, yy + 0.5, T + 1, T + 7.4, "steel", 0.3, **METAL)
    # --- the step stool
    x, y = 20.0, 78.0
    bx(x - 24, x + 24, y - 15, y + 15, 15.6, 19.0, "stool", 0.9, **TRIM)
    for sx in (-1, 1):
        add(H.slab("leg", [(-14, 0), (-8, 0), (-5, 5), (5, 5), (8, 0), (14, 0), (12, 16), (-12, 16)], 3.2, "stool", plane="YZ", at=(x + sx * 19, y, 0), bevel=0.5, **TRIM))
    bx(x - 18, x + 18, y - 1.5, y + 1.5, 7, 13, "stool", 0.6, **TRIM)

    def paint(S):
        wood(S, S.is_("tillwood"), S.x, S.z, WOOD, w=30, dv=-0.08)
        wood(S, S.is_("stool"), S.x, S.y, OAK, w=10, dv=0.0)
        b = S.is_("brass")
        S.ramp(b, "gold", dv=-0.20)
        S.shade(b & (np.abs(S.x - 90) > 14.4) & (np.abs(S.x - 90) < 15.4), 0.7)
        S.ramp(S.is_("brassd"), "brass", dv=-0.16)
        S.ramp(S.is_("steel"), "steel", dv=0.1)
        S.ramp(S.is_("key"), CREAM, dv=-0.02)
        S.ramp(S.is_("keyr"), RED, dv=0.05)
        w = S.is_("window")
        S.ramp(w, "black", dv=-0.05)
        wa = S.is_("waffle")
        an = np.arctan2(S.x - 45, S.y + 12) * 5.2
        S.ramp(wa, WAFFLE, dv=0.04)
        S.ramp(wa & ((((an + S.z) % 3.6) < 1.0) | (((an - S.z) % 3.6) < 1.0)), WAFFLE, dv=-0.18)
        h = S.is_("holder")
        S.ramp(h, CREAM, dv=0.06)
        S.ramp(h & ((np.arctan2(S.x - 45, S.y + 12) / (2 * math.pi) * 12) % 2 < 1), RED, dv=0.08)
        j = S.is_("sprinkle")
        S.ramp(j, CREAM, dv=0.05)
        i, k = np.floor(np.arctan2(S.x + 12, S.y - 6) * 4.6 / 1.1), np.floor(S.z / 1.0)
        rr = H.hash2(i + 40, k, 12)
        for q, c in enumerate(("#e2485a", "#f7c23e", "#5fb8d8", "#6cc070", "#f28cb0", "#8a62c4")):
            S.flat(j & (S.z < T + 9.2) & (rr > q / 7) & (rr < (q + 1) / 7), c, 0.92)
        c = S.is_("cherry")
        S.ramp(c, RED, dv=(H.noise2(S.x / 1.6, S.z / 1.6, 5) - 0.5) * 0.5 - 0.02)
        S.ramp(S.is_("napkin"), CREAM, dv=0.02)
        S.ramp(S.is_("coin"), "gold", dv=0.0)
        S.ramp(S.is_("bill"), LEAF, dv=0.08)
        t = S.is_("tips")
        S.ramp(t, SKYB, dv=0.12)
        S.ramp(t & (S.z < T + 5.5), "gold", dv=(H.noise2(S.x / 1.3, S.z / 1.3, 8) - 0.5) * 0.5)
        S.ramp(t & (np.abs(S.z - T - 8) < 1.8), CREAM, dv=0.1)
        for m, ax, ay in ((j, -12, 6), (c, -3, 12), (t, 66.5, 14)):      # a bright streak: these are glass
            S.flat(m & (np.abs(S.x - ax + 2.2) < 0.7) & (S.y < ay), "#ffffff", 0.6)
    finish("props", 1024, paint, light=(-0.2, -0.45, 0.9), keep=[drawer, crank, cones, top_cone, *jars, tips, tip_coin, bell, plunger, napkin])


def cone():
    """The cone you hand over (its middle at 0) with its scoop, and the tub you scoop from (also at 0)"""
    H.reset()
    c = add(H.lathe("wafer", [(0.35, -5.0), (0.7, -4.6), (2.55, 1.6), (2.75, 2.0), (3.05, 5.0), (2.6, 5.0), (2.3, 3.6)], "waffle", n=10, **SMALL))
    s = add(H.blob("scoop", 3.4, "cream", at=(0, 0, 6.2), sub=2, rough=0.03, flat=False, sharp=20, **dict(LEAFY, size=3, grain=0.08, light=0.3)))
    lip = [H.blob("drip", r, "cream", at=(math.sin(a) * 2.75, math.cos(a) * 2.75, 5.0 + dz), sub=1, stretch=(1, 1, 0.8), **dict(LEAFY, size=3, grain=0.05, light=0.3)) for a, r, dz in ((0.4, 1.0, 0.1), (1.5, 0.9, 0.2), (2.6, 1.05, -0.1), (3.8, 0.9, 0.1), (5.1, 1.0, 0.0))]
    s = H.join("scoop", [s] + lip)

    def paint(S):
        w = S.is_("waffle")
        a = np.arctan2(S.x, S.y)
        u = a * 2.4
        S.ramp(w, WAFFLE, dv=0.05)
        S.ramp(w & ((((u + S.z) % 1.7) < 0.45) | (((u - S.z) % 1.7) < 0.45)) & (S.z < 1.9), WAFFLE, dv=-0.2)
        S.ramp(w & (np.abs(S.z - 1.9) < 0.3), WAFFLE, dv=-0.24)
        S.ramp(S.is_("cream"), ["#8f7f8c", "#b8a8a8", "#d8ccc4", "#efe8dc", "#fbf8f0", "#ffffff"], dv=0.12)
    m = H.paint_all([c, s], "cone", 256, paint, light=(-0.35, -0.5, 0.8), samples=24)
    H.put_material([c, s], m)
    H.export("shop_cone")
    obs.clear()


def tub():
    """Your flavour's tub: a cream paper tub with a maroon rim and band. Its middle is at 0; inside radius 14.7"""
    H.reset()
    add(H.lathe("shell", [(12.6, -15), (13.0, -15), (14.95, 13.2)], "paper", n=28, caps=(True, False), **TRIM))
    add(H.lathe("rim", [(14.95, 12.8), (16.0, 13.0), (16.3, 14.0), (16.0, 15.0), (15.0, 15.2), (14.5, 14.8), (14.62, 13.4)], "rim", n=28, caps=(False, False), **SMALL))
    add(H.lathe("inside", [(14.62, 13.6), (12.75, -13.9), (0.5, -13.9)], "inside", n=28, caps=(False, True), faces_out=False, **TRIM))

    def paint(S):
        S.ramp(S.is_("paper"), CREAM, dv=0.05)
        a = np.arctan2(S.x, S.y) / (2 * math.pi) * 28
        S.ramp(S.is_("paper") & (S.z > 4) & (a % 2 < 1), PINK, dv=0.08)
        S.ramp(S.is_("paper") & (np.abs(S.z - 3) < 1.2), MAROON, dv=0.05)
        S.ramp(S.is_("rim"), MAROON, dv=-0.16)
        S.ramp(S.is_("inside"), CREAM, dv=0.0)
    finish("tub", 512, paint, light=(0.0, -0.2, 0.95))


if __name__ == "__main__":
    who = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else ["front", "street", "far", "room", "counter", "props", "cone", "tub", "shade", "sky"]
    for w in who:
        {"front": front, "street": street, "far": far, "room": room, "counter": counter, "props": props, "cone": cone, "tub": tub, "shade": shade, "sky": sky_picture}[w]()
