"""Everything solid in the kitchen, in the painted-pixel style (Dec 23, 2026).

    tools/art/build.sh kitchen cabinets counter freezer door goods mixins things    (or just the groups you changed)

Writes godot/models/kitchen_<group>.glb (cabinets, counter, freezer, door, goods, mixins, things). Sizes and places are the ones the kitchen always had (scripts/kitchen/kitchen.gd),
so nothing you click has moved. Real size in cm; the room's own places, with Godot's (x, y, z) in metres turned
into Blender's by g(). These are built round their own origins, because they move or are used more than once:
  door (its hinge), trash_lid (its hinge), bin, spoon (its bowl; handle along +Y), every good_* and food_*
"""
import math
import os
import random
import sys

import bmesh
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "lib"))
import paint as P  # noqa: E402

P.reset()
random.seed(4)
LIGHT = (0.25, -0.55, 0.8)


def g(x, y, z):
    """A place in the game's kitchen (metres, y up) -> Blender cm"""
    return Vector((x * 100, -z * 100, y * 100))


GREEN = ["#14232e", "#1f4140", "#2f6650", "#4a8a5c", "#83b573", "#d3e0a2"]
ENAMEL = ["#5b4a63", "#93807f", "#c9b397", "#ecdcb9", "#fbf2d8", "#fffcee"]
CARAMEL = ["#4a1c1c", "#7d3a1c", "#b8651f", "#e0912f", "#f6bd55", "#ffe6a0"]

green = P.paint("green", kind="plain", ramp_colors=GREEN, size=7, base=0.50, edge=0.28, crease=0.7, light=0.22, grain=0.16)
green_in = P.paint("green", kind="plain", ramp_colors=GREEN, size=7, base=0.42, edge=0.2, crease=0.7, light=0.18, grain=0.16)
dark = P.paint("black", size=4)
brass = P.paint("brass", size=2, base=0.5, edge=0.25)
butcher = [P.paint("wood", axis="X", size=4, base=b, edge=0.3, grain=0.5, scale=0.4) for b in (0.42, 0.52, 0.47, 0.57)]
enamel = P.paint("cream", ramp_colors=ENAMEL, size=9, base=0.62, edge=0.2, crease=0.6, light=0.2, grain=0.03)
white = P.paint("cream", ramp_colors=ENAMEL, size=5, base=0.70, edge=0.25, crease=0.6, light=0.18, grain=0.03)
chrome = P.paint("steel", size=3, base=0.52, edge=0.35, light=0.4)
steel = P.paint("steel", size=5, base=0.42, edge=0.3, light=0.32, grain=0.16)
red = P.paint("red", size=4, base=0.52, edge=0.3, light=0.36)
cloth = P.paint("red", kind="cloth", size=5, base=0.52, light=0.3)
cream = P.paint("cream", size=4, base=0.6)
teal = P.paint("teal", size=3, base=0.5)
wood = P.paint("wood", axis="X", size=4)
wood_d = P.paint("wood_dark", axis="X", size=4)
leaf = P.paint("green", kind="plain", size=2, base=0.52, light=0.4)
clay = P.paint("rust", size=3, base=0.5)
ice_m = P.paint("steel", ramp_colors=["#4a6a9a", "#7fa6c8", "#aecfe2", "#d3e8f0", "#eef9fb", "#ffffff"], kind="plain", size=3)

groups = {}


def rrect(w, h, r, n=4):
    """A rounded rectangle's outline, n + 1 points a corner, centred"""
    out = []
    for cx, cy, a0 in ((w / 2 - r, h / 2 - r, 0), (-w / 2 + r, h / 2 - r, 90), (-w / 2 + r, -h / 2 + r, 180), (w / 2 - r, -h / 2 + r, 270)):
        for k in range(n + 1):
            a = math.radians(a0 + 90 * k / n)
            out.append((cx + r * math.cos(a), cy + r * math.sin(a)))
    return out


def slab(name, w, h, r, layers, mat, at=(0, 0, 0), caps=("flat", "flat"), n=4, **kw):
    """A rounded slab facing the front (-Y): layers are (y, how far the outline is pulled in)"""
    rings = [[(at[0] + x, at[1] + y, at[2] + z) for x, z in rrect(w - 2 * i, h - 2 * i, max(0.3, r - i), n)] for y, i in layers]
    return P.loft(name, rings, mat, caps=caps, **kw)


def cabinet(w, h, d, x, y, z, doors=1, knob="l", foot=False):
    """A cupboard: a body, framed doors standing proud of it with sunk panels, brass knobs"""
    c = g(x, y, z)
    front = c.y - d * 50
    W, Hh = w * 100, h * 100
    out = [P.box("body", (W - 0.4, d * 100 - 1, Hh - (7 if foot else 0)), green_in, at=c + Vector((0, 0.5, 3.5 if foot else 0)), bevel=0.8)]
    if foot:
        out.append(P.box("kick", (W - 2, d * 100 - 8, 8), dark, at=(c.x, c.y + 3, c.z - Hh / 2 + 4)))
    dw = W / doors
    top, bot = c.z + Hh / 2 - 1.6, c.z - Hh / 2 + (9 if foot else 1.6)
    for k in range(doors):
        dx = c.x - W / 2 + dw * (k + 0.5)
        dh, cz, t = top - bot, (top + bot) / 2, 7.0
        fw = dw - 2.2
        out.append(P.box("panel", (fw - 2 * t + 1, 1.4, dh - 2 * t + 1), green_in, at=(dx, front - 0.6, cz)))
        out.append(P.box("field", (fw - 2 * t - 5, 1.6, dh - 2 * t - 5), green, at=(dx, front - 1.0, cz), bevel=0.75))
        for s in (-1, 1):
            out.append(P.box("stile", (t, 3, dh), green, at=(dx + s * (fw - t) / 2, front - 1.2, cz), bevel=0.6))
            out.append(P.box("rail", (fw - 2 * t + 0.8, 2.8, t), green, at=(dx, front - 1.1, cz + s * (dh - t) / 2), bevel=0.6))
        kx = dx + (1 if (knob == "r" or (doors == 2 and k == 0)) else -1) * (fw - t) / 2
        kz = cz + (dh * 0.18 if foot else -dh * 0.25 if h < 1 else -4)
        out.append(P.lathe("knob", [(0, 1.0), (-1.6, 0.9), (-2.4, 2.0), (-3.4, 2.1), (-4.0, 1.2)], brass, sides=9, axis="Y", centre=(kx, front - 2.4, kz)))
    return out


# ---------- the cupboards ----------
low = P.join("cab_low", cabinet(0.64, 0.86, 0.6, 0, 0, 0, foot=True))          # the game sets out three of each
wall = P.join("cab_wall", cabinet(0.64, 0.72, 0.34, 0, 0, 0))
pantry = P.join("pantry", cabinet(0.8, 2.3, 0.6, 0, 0, 0, doors=2, foot=True) + [P.box("crown", (84, 64, 5), green, at=(0, 0, 116), bevel=1.6)])
skirt = P.join("skirt", [P.box("sk", (100, 2.5, 11), cream, bevel=0.8)])            # a metre of skirting board
groups["cabinets"] = ([low, wall, pantry, skirt], 2048)

# ---------- the worktop and what stands on it, the window, the freezer's hat ----------
c = []
for k in range(6):                                   # butcher block: long staves, their ends staggered
    y = -0.795 + 0.055 + k * 0.11
    cut = random.uniform(-0.6, 0.6)
    x0, x1 = 0.75, 2.85
    m = x0 + (x1 - x0) * (0.5 + cut * 0.5)
    for a, b, q in ((x0, m, k), (m, x1, k + 2)):
        c.append(P.box("stave", ((b - a) * 100 - 0.12, 10.9, 5.2), butcher[q % 4], at=g((a + b) / 2, 0.905, y), bevel=0.35))
trim = white
for s in ((1.16, 0.07, 0.06, 1.8, 1.82, -0.8), (0.07, 0.86, 0.06, 1.265, 1.38, -0.8), (0.07, 0.86, 0.06, 2.335, 1.38, -0.8)):
    c.append(P.box("frame", (s[0] * 100, s[2] * 100, s[1] * 100), trim, at=g(*s[3:]), bevel=0.9))
c.append(P.box("sill", (118, 13, 4), trim, at=g(1.8, 0.965, -0.775), bevel=1.0))
c.append(P.box("mullion", (3.4, 3, 80), trim, at=g(1.8, 1.38, -0.815), bevel=0.7))
c.append(P.box("mullion2", (100, 3, 3.4), trim, at=g(1.8, 1.40, -0.815), bevel=0.7))
c.append(P.sweep("rod", [g(1.2, 1.76, -0.75), g(2.4, 1.76, -0.75)], (0.8, 0.8), brass, sides=8))
for x0, x1 in ((1.24, 1.50), (2.10, 2.36)):          # short café curtains, gathered in soft folds
    rings = []
    for z, spread in ((1.79, 1.0), (1.74, 0.94), (1.5, 1.0), (1.22, 1.06), (1.18, 1.07)):
        front, back = [], []
        n = 16
        for k in range(n + 1):
            u = k / n
            mid = (x0 + x1) / 2
            x = mid + (x0 + (x1 - x0) * u - mid) * spread
            w = math.cos(u * math.pi * 2 * 4) * 1.7
            p = g(x, z, -0.745)
            front.append((p.x, p.y - 1.0 + w, p.z)); back.append((p.x, p.y + 0.6 + w, p.z))
        rings.append(front + list(reversed(back)))
    c.append(P.loft("curtain", rings, cloth, caps=("flat", "flat"), sharp=60))

k0 = g(1.4, 0.93, -0.5)                               # the enamel kettle
c.append(P.lathe("kettle", [(0, 9.5), (1.5, 12.0), (6, 13.2), (11, 11.6), (14.5, 8.0), (15.6, 6.2)], red, sides=12, axis="Z", centre=k0))
c.append(P.lathe("klid", [(15.2, 6.6), (16.6, 6.0), (17.8, 3.2), (18.2, 0.8)], red, sides=12, axis="Z", centre=k0))
c.append(P.lathe("kknob", [(17.6, 0.9), (18.8, 1.0), (19.6, 1.9), (21.0, 1.7), (21.6, 0.8)], dark, sides=8, axis="Z", centre=k0))
c.append(P.lathe("kring", [(0.2, 12.3), (0.9, 12.9), (1.8, 12.6)], chrome, sides=12, axis="Z", centre=k0))
c.append(P.sweep("spout", [k0 + Vector(p) for p in ((-10, -2, 6.5), (-15, -3, 8.5), (-17.5, -3.6, 12.5), (-19.6, -4.1, 15.5))], [(3.2, 2.8), (2.5, 2.3), (1.8, 1.8), (1.9, 1.7)], red, sides=8))
hp = [k0 + Vector((math.cos(a) * 9.6, math.cos(a) * 1.9, 13 + math.sin(a) * 13.5)) for a in [math.pi * k / 8 for k in range(9)]]
c.append(P.sweep("khandle", hp, (0.6, 0.6), chrome, sides=6))
c.append(P.sweep("kgrip", hp[3:6], (1.35, 1.35), dark, sides=7))

j0 = g(2.2, 0.93, -0.5)                                # the biscuit jar
c.append(P.lathe("jar", [(0, 8.0), (1.0, 9.8), (7, 11.0), (14, 10.4), (17.5, 8.4), (18.5, 8.2)], white, sides=12, axis="Z", centre=j0))
c.append(P.lathe("jband", [(6.0, 11.1), (6.4, 11.5), (10.6, 11.4), (11.0, 11.0)], teal, sides=12, axis="Z", centre=j0))
c.append(P.lathe("jlid", [(18.2, 9.2), (19.6, 9.2), (21.6, 6.0), (22.4, 2.0), (23.2, 1.2), (24.4, 2.3), (25.8, 1.9), (26.4, 0.7)], wood, sides=12, axis="Z", centre=j0))
m0 = g(1.66, 0.93, -0.42)                               # a mug
c.append(P.lathe("mug", [(0, 3.8), (0.6, 4.4), (9.0, 4.6), (9.4, 4.3), (9.0, 3.8), (3.0, 3.7)], teal, sides=10, axis="Z", centre=m0))
c.append(P.sweep("mughandle", [m0 + Vector((4.2 + math.sin(a) * 3.0, 0, 5 + math.cos(a) * 2.8)) for a in [math.pi * k / 6 for k in range(7)]], (0.6, 0.8), teal, sides=6))
p0 = g(1.96, 0.985, -0.74)                              # a herb in a clay pot on the sill
c.append(P.lathe("pot", [(0, 3.6), (7, 4.9), (7.2, 5.6), (9.2, 5.8), (9.4, 5.0), (8.2, 4.6)], clay, sides=10, axis="Z", centre=p0))
for k in range(15):
    a, r, z = k * 2.399, 1.2 + 4.4 * (k / 15) ** 0.7, 11 + 9 * (1 - k / 15) + random.uniform(-1, 1)
    d = Vector((math.cos(a), math.sin(a), 0.5))
    q = p0 + Vector((math.cos(a) * r, math.sin(a) * r * 0.7, z))
    c.append(P.sweep("leaf", [q - d * 1.6, q + Vector((0, 0, 0.6)), q + d * 3.0 - Vector((0, 0, 0.8))], [(0.5, 0.3), (2.0, 0.5), (0.4, 0.2)], leaf, sides=5))
c.append(P.sweep("stem", [p0 + Vector((0, 0, 7)), p0 + Vector((0.4, 0, 17))], (1.4, 1.4), leaf, sides=6))

t0 = g(0.18, 1.9, -0.42)                                # on top of the freezer: a wireless and three cookbooks
c.append(P.box("radio", (34, 13, 19), wood, at=t0 + Vector((0, 0, 10.6)), bevel=2.2))
c.append(P.box("grille", (17, 1.6, 13), cream, at=t0 + Vector((-6.2, -6.4, 10.6)), bevel=0.6))
for k in range(5):
    c.append(P.box("slat", (15, 1.2, 1.0), wood_d, at=t0 + Vector((-6.2, -7.2, 6 + k * 2.3))))
c.append(P.box("dial", (9.6, 1.4, 5), cream, at=t0 + Vector((9.6, -6.4, 14.6)), bevel=0.5))
c.append(P.box("needle", (0.7, 0.8, 4), red, at=t0 + Vector((10.8, -7.2, 14.6))))
for s in (-1, 1):
    c.append(P.lathe("rknob", [(0, 2.0), (-1.8, 1.8), (-2.2, 1.0)], brass, sides=9, axis="Y", centre=t0 + Vector((9.6 + s * 2.8, -6.3, 7.4))))
    c.append(P.box("rfoot", (3, 9, 1.8), dark, at=t0 + Vector((s * 13, 0, 0.7))))
z = 0
for (w, h, mat, rot) in ((25, 4.2, teal, 6), (22, 3.4, red, -7), (23, 3.8, P.paint("straw", kind="plain", size=3), 3)):
    c.append(P.box("book", (w, 17, h), mat, at=t0 + Vector((-42 + 4, 1, z + h / 2)), rot=(0, 0, rot), bevel=0.4))
    c.append(P.box("pages", (w - 1.2, 17.3, h - 1.3), cream, at=t0 + Vector((-42 + 4.8, 1, z + h / 2)), rot=(0, 0, rot)))
    z += h
groups["counter"] = ([P.join("counter", c)], 2048)

# ---------- the freezer: a rounded old enamel one ----------
Wf, Hf, Df = 100, 190, 76
mid = Vector((0, 0, Hf / 2))
outer = lambda i: [(x, z + Hf / 2) for x, z in rrect(Wf - 2 * i, Hf - 2 * i, max(1, 9 - i), 4)]
inner = lambda r: [(x, z + (185 + 14) / 2) for x, z in rrect(90, 171, r, 4)]
layers = [(Df, outer(1.5)), (Df - 2, outer(0)), (1.2, outer(0)), (0.0, outer(1.2)), (0.0, inner(2.4)), (1.2, inner(1.6)), (Df - 5, inner(1.6))]
shell = P.loft("shell", [[(x, y, z) for x, z in o] for y, o in layers], enamel, caps=("flat", "flat"), sharp=32)
fr = [shell, P.box("base", (88, 60, 9), dark, at=(0, 34, 2.4))]
for k in range(9):
    fr.append(P.box("vent", (6.4, 1.2, 3.4), dark, at=(-36 + k * 9, 0.0, 8.4)))
groups["freezer"] = ([P.join("freezer_shell", fr)], 1024)

# the door, from its hinge: x 0..100, z -95..95, its outside facing -Y
D = (50, 0, 0)
d = [slab("skin", 100, 190, 9, [(-0.4, 0.8), (-1.2, 0), (-5.0, 0), (-7.4, 1.6), (-8.4, 5.0)], enamel, at=D, sharp=30)]
d.append(slab("seal", 97, 187, 8, [(1.1, 0.8), (-0.6, 0)], dark, at=D))
d.append(slab("liner", 92, 182, 6, [(-0.4, 0), (1.5, 0.3), (2.2, 1.4)], white, at=D, sharp=30))
for s in (-1, 1):
    d.append(P.box("rib", (2.2, 2.2, 164), white, at=(50 + s * 42.6, 2.6, 0), bevel=0.7))
hx = 88.5
d.append(P.sweep("handle", [(hx, -8.0, 42), (hx, -12.6, 40.5), (hx, -14.2, 34), (hx, -14.4, 14), (hx, -14.2, -6), (hx, -12.6, -12.5), (hx, -8.0, -14)],
                 [(2.4, 1.6), (2.2, 1.5), (1.9, 1.5), (2.2, 1.7), (1.9, 1.5), (2.2, 1.5), (2.4, 1.6)], chrome, sides=8, up=(1, 0, 0)))
for z in (42.5, -14.5):
    d.append(P.box("plate", (7, 1.8, 9.5), chrome, at=(hx, -8.6, z), bevel=0.7))
d.append(P.box("band", (74, 1.6, 2.6), chrome, at=(44, -8.8, 61), bevel=0.6))                      # a trim line with a horseshoe on it
hs = [(44 + math.sin(a) * 6.2, -9.6, 61 - math.cos(a) * 7.2) for a in [math.radians(-148 + 296 * k / 14) for k in range(15)]]
d.append(P.lathe("roundel", [(0, 11.0), (-1.4, 10.6), (-2.0, 9.4)], red, sides=16, axis="Y", centre=(44, -8.2, 61)))
d.append(P.sweep("shoe", hs, [(1.5, 0.8)] * 15, chrome, sides=6, up=(0, -1, 0)))
for z in (74, -74):
    d.append(P.sweep("hinge", [(-0.6, -4.2, z - 6), (-0.6, -4.2, z + 6)], (1.6, 1.6), chrome, sides=8))
groups["door"] = ([P.join("door_leaf", d)], 1024)

# one bin (the recipe shop's shelf): an open tray, its front facing +Y (into the freezer)
def tray(w, dd, h, t, mat):
    o = [P.box("floor", (w, dd, t), mat, at=(0, 0, -h / 2 + t / 2), bevel=0.4),
         P.box("front", (w, t, h * 0.94), mat, at=(0, dd / 2 - t / 2, -h * 0.03), bevel=0.5),
         P.box("back", (w, t, h), mat, at=(0, -dd / 2 + t / 2, 0), bevel=0.5)]
    for s in (-1, 1):
        o.append(P.box("side", (t, dd, h), mat, at=(s * (w - t) / 2, 0, 0), bevel=0.5))
    o.append(P.sweep("lip", [(-w / 2, dd / 2 - 1.0, h * 0.46), (w / 2, dd / 2 - 1.0, h * 0.46)], (0.7, 0.7), chrome, sides=6))
    return o


small = [P.join("bin", tray(84, 12, 16, 1.2, white))]

# ---------- the goods in the bins ----------
def lump(name, r, mat, rough=0.13, squash=(1, 1, 0.9), n=2, at=(0, 0, 0)):
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=n, radius=r)
    for v in bm.verts:
        k = 1 + random.uniform(-rough, rough)
        v.co = Vector((v.co.x * k * squash[0] + at[0], v.co.y * k * squash[1] + at[1], v.co.z * k * squash[2] + at[2]))
    return P.make(bm, name, mat, sharp=20)


chip = P.paint("wood_dark", kind="plain", ramp_colors=["#140a12", "#25121a", "#3a1d1c", "#532b22", "#75422f", "#a06a48"], size=1.2)
dough = P.paint("leather_tan", kind="plain", size=2.4, base=0.6, light=0.4, grain=0.2)
o = [lump("d", 4.6, dough)]
for k in range(9):
    a, b = k * 2.4, math.acos(1 - 2 * (k + 0.5) / 9)
    n = Vector((math.sin(b) * math.cos(a), math.sin(b) * math.sin(a), math.cos(b)))
    o.append(lump("c", 1.1, chip, 0.2, n=1, at=n * 4.2))
small.append(P.join("good_dough", o))


def bottle(name, mat, cap):
    o = [P.lathe("b", [(-6, 3.2), (-5.4, 3.7), (2.4, 3.7), (4.2, 2.4), (4.6, 2.2)], mat, sides=10, axis="Z"),
         P.lathe("cap", [(4.2, 2.6), (5.8, 2.6), (6.2, 1.5), (10, 0.7), (10.4, 0.4)], cap, sides=10, axis="Z"),
         P.lathe("lab", [(-3.8, 3.85), (-3.6, 3.95), (0.6, 3.95), (0.8, 3.85)], cream, sides=10, axis="Z")]
    return P.join(name, o)


amber = P.paint("brass", kind="plain", ramp_colors=CARAMEL, size=3, base=0.5, light=0.36)
small.append(bottle("good_caramel", amber, cream))
small.append(bottle("good_choc", P.paint("wood_dark", kind="plain", ramp_colors=["#1a0c14", "#321820", "#532a22", "#7b4530", "#a86c48", "#d9a878"], size=3, light=0.36), red))
pink = P.paint("pink", size=2, base=0.62, light=0.3)
o = [P.sweep("m", [(math.sin(a) * 3.4, 0, -math.cos(a) * 3.6 + 0.4) for a in [math.radians(-140 + 280 * k / 10) for k in range(11)]], (1.7, 1.5), pink, sides=8, up=(0, 1, 0))]
small.append(P.join("good_marsh", o))
honey = P.paint("brass", kind="plain", ramp_colors=CARAMEL, size=1.4, base=0.62, crease=0.9)
o = []
for q in range(-2, 3):
    for r in range(-2, 3):
        if abs(q + r) > 2 or (q, r) in ((2, -2), (-2, 2), (0, 2)):
            continue
        x, z = (q + r / 2) * 2.35, r * 2.04
        dd = random.uniform(-0.4, 0.4)
        o.append(P.lathe("cell", [(1.8 + dd, 1.32), (-1.8 + dd, 1.32), (-1.8 + dd, 0.85), (-0.6, 0.7)], honey, sides=6, axis="Y", centre=(x, 0, z + 0.4)))
small.append(P.join("good_honey", o))
nut = P.paint("cream", size=1.2, base=0.55)
o = [P.prism("s", [(-4.6, -3.6), (2.0, -4.2), (4.8, -0.4), (2.6, 4.4), (-2.2, 5.2), (-5.0, 1.0)], 1.5, amber, plane="XZ", bevel=0.4)]
for x, z in ((-2.6, -1.4), (1.2, -2.2), (2.4, 1.2), (-1.0, 2.2), (-3.2, 1.4), (0.4, 0.2)):
    o.append(lump("n", 0.95, nut, 0.12, (1.3, 0.8, 0.9), 1, at=(x, -0.7, z)))
small.append(P.join("good_brittle", o))

# ---------- frozen company on the shelves ----------
pea = P.paint("green", kind="plain", size=3, base=0.58, light=0.34)
o = [P.loft("bag", [[(x * k, y * k2, zz) for x, y in rrect(26, 13, 5, 3)] for zz, k, k2 in ((0, 0.8, 0.7), (1.5, 1, 1), (6, 1.02, 1.1), (10, 0.98, 0.7), (13.5, 0.98, 0.16), (15.5, 1.0, 0.14))], pea, sharp=40)]
o.append(slab("bl", 15, 6.4, 2, [(0.6, 0), (-0.9, 0.1)], cream, at=(0, -6.6, 5.6)))
for x in (-3.4, 0, 3.4):
    o.append(lump("p", 1.35, leaf, 0.03, n=1, at=(x, -7.6, 5.6)))
small.append(P.join("food_peas", o))
fish = P.paint("denim", kind="plain", size=3, base=0.6)
o = [P.box("b", (30, 20, 8), fish, at=(0, 0, 4), bevel=0.5), P.box("l", (17, 0.8, 5), cream, at=(-4, -10, 4), bevel=0.2),
     P.box("s", (4, 20.4, 8.2), red, at=(11, 0, 4), bevel=0.5)]
small.append(P.join("food_box", o))
o = [P.box("t", (28, 12, 3.6), P.paint("teal", size=2, base=0.55), at=(0, 0, 1.8), bevel=0.5)]
for i in range(6):
    for j in range(2):
        o.append(P.box("cube", (3.5, 4.4, 1.6), ice_m, at=(-11 + i * 4.4, -2.7 + j * 5.4, 3.8), bevel=0.4))
small.append(P.join("food_ice", o))
groups["goods"] = (small, 1024)

# ---------- the mix-ins inside the pint: real pieces that stick out of the ice (Liam, Dec 26) ----------
# each is about 6 cm across round its own middle; scripts/kitchen/ice.gd places, tilts and resizes them
gold = P.paint("brass", kind="plain", ramp_colors=["#5a200f", "#94420f", "#cf7a1d", "#eda53a", "#fbcf6a", "#fff0b8"], size=1.6, base=0.40, edge=0.35, crease=0.8, light=0.26)
toff = P.paint("brass", kind="plain", ramp_colors=["#2e0f10", "#5a2212", "#8c4216", "#bb6a22", "#e39a42", "#ffd890"], size=1.6, base=0.30, edge=0.4, crease=0.8, light=0.26)
hole = P.paint("wood_dark", kind="plain", ramp_colors=["#1c080c", "#2e0f10", "#45190f", "#5a2212", "#6c2c14", "#7d3a1c"], size=1.2, base=0.35)
fudge = P.paint("wood_dark", kind="plain", ramp_colors=["#160a10", "#2b1416", "#43221c", "#5f3524", "#84503a", "#b57e5c"], size=1.1, base=0.46, edge=0.5, crease=0.6, light=0.34, grain=0.4)
crust = P.paint("wood_dark", kind="plain", ramp_colors=["#2b1416", "#43221c", "#5f3524", "#7d4a31", "#9c6644", "#c49368"], size=1.0, base=0.44, edge=0.3, light=0.22, grain=0.3)
puff = P.paint("cream", kind="plain", ramp_colors=["#8d7f92", "#b9a9b0", "#dccfca", "#f3e9df", "#fdf8f0", "#ffffff"], size=2, base=0.70, light=0.3)
puffp = P.paint("pink", kind="plain", ramp_colors=["#8a4a6a", "#bb7390", "#e29ab0", "#f5bfca", "#fcdcdf", "#fff2f0"], size=2, base=0.62, light=0.32)
mix = []
# peanut brittle: a snapped flat shard with whole peanuts standing proud on both faces
o = [P.prism("s", [(-3.2, -2.6), (0.4, -3.3), (3.4, -1.2), (2.4, 1.0), (3.0, 2.8), (-0.6, 3.4), (-2.0, 1.9), (-3.6, 1.2)], 1.3, gold, plane="XZ", bevel=0.3)]
for x, z, s in ((-1.7, -0.9, 1), (1.3, -1.6, 1), (1.4, 1.5, 1), (-0.7, 1.6, 1), (0.1, -0.1, -1), (-2.0, 0.4, -1), (1.8, -0.4, -1), (0.6, 2.2, -1)):
    for dx in (-0.42, 0.42):
        o.append(lump("n", 0.72, nut, 0.08, (1.05, 0.9, 0.95), 1, at=(x + dx, -0.62 * s, z + dx * 0.5)))
mix.append(P.join("mix_brittle", o))
# honeycomb: a broken corner of comb, seven deep cells
o = []
for q in range(-1, 2):
    for r in range(-1, 2):
        if (q, r) in ((1, 1),):
            continue
        x, z, dd = (q + r / 2) * 2.2, r * 1.92, random.uniform(-0.45, 0.45)
        o.append(P.lathe("cell", [(1.5 + dd, 1.24), (-1.5 + dd, 1.24), (-1.5 + dd, 0.84), (-0.3 + dd, 0.72)], honey, sides=6, axis="Y", centre=(x, 0, z)))
        o.append(P.lathe("back", [(1.52 + dd, 1.24), (1.5 + dd, 0.84), (0.5 + dd, 0.7)], honey, sides=6, axis="Y", centre=(x, 0, z)))
mix.append(P.join("mix_honey", o))
# horseshoe toffee: a little horseshoe with its nail holes
hs = [(math.sin(a) * 2.7, 0, -math.cos(a) * 3.0 + 0.5) for a in [math.radians(-146 + 292 * k / 16) for k in range(17)]]
o = [P.sweep("shoe", hs, [(1.0 + 0.14 * math.sin(math.pi * k / 16), 0.62) for k in range(17)], toff, sides=6, up=(0, 1, 0))]
for k in (3, 5, 7, 9, 11, 13):
    for s in (-1, 1):
        o.append(P.box("hole", (0.5, 0.2, 0.5), hole, at=(hs[k][0], 0.60 * s, hs[k][2])))
mix.append(P.join("mix_toffee", o))
# cookie dough: a rough ball of it with chocolate chips
o = [lump("d", 2.7, dough, 0.10)]
for k in range(11):
    a, b = k * 2.4, math.acos(1 - 2 * (k + 0.5) / 11)
    n = Vector((math.sin(b) * math.cos(a), math.sin(b) * math.sin(a), math.cos(b)))
    o.append(lump("c", 0.72, chip, 0.2, n=1, at=n * 2.45))
mix.append(P.join("mix_dough", o))
for nm, mt in (("mix_mallow", puff), ("mix_mallow2", puffp)):
    mix.append(P.join(nm, [P.lathe("m", [(-2.1, 1.2), (-2.0, 1.75), (-1.5, 2.05), (0, 2.15), (1.5, 2.05), (2.0, 1.75), (2.1, 1.2)], mt, sides=12, axis="Z")]))
# mud pie brownie: a cut square, fudgy sides and a paler crackled top
bm = bmesh.new()
bmesh.ops.create_cube(bm, size=4.2)
bmesh.ops.subdivide_edges(bm, edges=bm.edges[:], cuts=3, use_grid_fill=True)
for v in bm.verts:
    v.co += Vector([random.uniform(-0.16, 0.16) for _ in range(3)])
    v.co.z *= 0.8
o = [P.make(bm, "b", fudge, sharp=12)]
# the top crust, cracked across one corner and lifting a little
for out, z in (([(-2.15, -2.1), (0.7, -2.2), (0.2, -0.9), (0.9, 0.2), (0.3, 1.0), (0.8, 2.15), (-2.1, 2.1)], 1.72), ([(0.9, -2.15), (2.2, -2.1), (2.1, 0.1), (1.1, 0.1), (0.45, -0.9)], 1.82), ([(1.15, 0.35), (2.15, 0.35), (2.2, 2.1), (1.0, 2.2), (0.55, 1.05)], 1.68)):
    o.append(P.prism("top", out, 0.45, crust, plane="XY", at=(0, 0, z), bevel=0.12))
for k in range(6):
    o.append(lump("w", 0.6, crust, 0.3, n=1, at=(random.choice((-2.05, 2.05)), random.uniform(-1.5, 1.5), random.uniform(-1.1, 0.9))))
mix.append(P.join("mix_brownie", o))
# the demo's marshmallow horseshoes, white and pink
for nm, mt in (("mix_marsh", puff), ("mix_marsh2", puffp)):
    mix.append(P.join(nm, [P.sweep("m", [(math.sin(a) * 2.2, 0, -math.cos(a) * 2.4 + 0.3) for a in [math.radians(-138 + 276 * k / 10) for k in range(11)]], (1.15, 1.0), mt, sides=8, up=(0, 1, 0))]))
groups["mixins"] = (mix, 1024)

# ---------- the pedal bin, the lamp and the spoon ----------
b = [P.lathe("can", [(3.0, 14.2), (4.2, 14.6), (44, 16.0), (46.5, 16.6), (48.4, 16.6), (48.4, 15.4), (30, 14.8), (6, 13.6)], steel, sides=16, axis="Z", caps=(None, "flat"), sharp=30),
     P.lathe("foot", [(0, 15.0), (0.6, 15.5), (3.6, 15.2), (4.0, 14.4)], dark, sides=16, axis="Z", sharp=30)]
for z in (13, 35):
    b.append(P.lathe("hoop", [(z - 0.9, 14.7 + z * 0.035), (z - 0.5, 15.4 + z * 0.035), (z + 0.5, 15.4 + z * 0.035), (z + 0.9, 14.8 + z * 0.035)], steel, sides=16, axis="Z", caps=(None, None)))
b.append(P.box("pedal", (9, 9, 1.6), dark, at=(0, -18.5, 2.8), rot=(-10, 0, 0), bevel=0.5))
can = P.join("trash_can", b)
lid = P.join("trash_lid", [P.lathe("top", [(-0.6, 16.6), (0.2, 17.3), (1.6, 17.0), (3.6, 13.0), (4.8, 6.0), (5.0, 2.0)], steel, sides=16, axis="Z", centre=(0, -16, 0), sharp=26),
                           P.lathe("k", [(4.6, 1.2), (6.0, 1.2), (6.8, 2.6), (8.2, 2.4), (9.0, 1.0)], dark, sides=9, axis="Z", centre=(0, -16, 0)),
                           P.box("h", (7, 2.4, 2.4), dark, at=(0, 0, 0), bevel=0.5)])
lamp = P.join("lamp", [P.lathe("base", [(0, 15), (1.4, 15), (2.4, 13), (3.6, 6), (5.4, 2.6), (6.4, 2.6), (7.2, 1.3), (70, 1.2), (71, 2.3), (73, 2.3), (74, 1.2), (136, 1.2), (137, 2.6), (142, 2.2)], brass, sides=10, axis="Z", sharp=30),
                       P.sweep("chain", [(9, -3, 137), (9.2, -3, 124)], (0.35, 0.35), brass, sides=5), P.lathe("pull", [(122, 0.5), (123.4, 1.2), (125, 0.5)], brass, sides=7, axis="Z", centre=(9.2, -3, 0))])
sm = P.paint("cream", kind="cloth", ramp_colors=["#8a5a3a", "#b98246", "#dfb061", "#f4d488", "#fdeeb6", "#fffbe2"], size=4, base=0.62, light=0.1, axis="Z")
rings = []
for z, r in ((137.5, 19.4), (138.2, 19.8), (161, 12.4), (161.8, 12.0)):
    rings.append([(math.cos(a) * r * k, math.sin(a) * r * k, z) for i in range(28) for a, k in ((2 * math.pi * i / 28, 1.0 if i % 2 else 0.955),)])
rings += [[(x * 0.95, y * 0.95, z) for x, y, z in rings[k]] for k in (2, 1)]
shade = P.join("lamp_shade", [P.loft("s", rings, sm, caps=(None, None), sharp=20)] +
               [P.lathe("t", [(z, r - 0.4), (z + 0.2, r + 0.5), (z + 1.6, r + 0.3), (z + 1.8, r - 0.6)], cloth, sides=28, axis="Z", caps=(None, None)) for z, r in ((137.2, 19.5), (160.6, 12.4))])
sp = P.paint("steel", size=1.6, base=0.5, edge=0.3, light=0.45)
rows = []
for y, w, dp in ((-3.7, 0.3, 0.05), (-3.2, 1.3, 0.5), (-2.0, 2.05, 0.95), (-0.2, 2.35, 1.1), (1.6, 1.95, 0.9), (2.9, 1.1, 0.4), (3.7, 0.55, 0.1)):
    top = [(math.cos(a) * w, y, -math.sin(a) * dp + 0.32) for a in [math.pi * k / 6 for k in range(7)]]        # the hollow
    bot = [(-math.cos(a) * (w + 0.26), y * 1.03, -math.sin(a) * (dp + 0.36) + 0.3) for a in [math.pi * k / 6 for k in range(7)]]
    rows.append(top + bot)
spoon = P.join("spoon", [P.loft("bowl", rows, sp, sharp=50),
                         P.sweep("h", [(0, 3.3, 0.3), (0, 5.0, 1.1), (0, 9, 1.5), (0, 16, 1.0), (0, 20, 0.9), (0, 22, 1.0)], [(0.55, 0.32), (0.5, 0.4), (0.6, 0.36), (1.0, 0.36), (1.25, 0.34), (0.7, 0.28)], sp, sides=8)])
groups["things"] = ([can, lid, lamp, shade, spoon], 1024)

# ---------- paint and write (each group is its own file: kitchen_<group>.glb) ----------
import bpy  # noqa: E402

only = os.environ.get("ONLY")
if not only:
    print("GROUPS", " ".join(groups)); sys.exit(0)
obs, px = groups[only]
P.report(obs)
for q in bpy.data.objects:
    q.hide_render = q not in obs
for i, q in enumerate(obs):             # each is built round its own origin: lift them apart while they're painted
    q.location = Vector((i * 4.0, 0, 0))
bpy.context.view_layer.update()
m = P.paint_group(obs, "kitchen", px, LIGHT, samples=10, tag=only)
for q in obs:
    q.location = (0, 0, 0)
P.use_paint(obs, m)
P.export(obs, "kitchen_" + only)
