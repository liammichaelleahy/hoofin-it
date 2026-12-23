"""Builds the barn round the hoof: board walls, floor, posts, window, stall door, and everything standing in it.

Run from the project folder:
    /Applications/Blender.app/Contents/MacOS/Blender -b --factory-startup --python-exit-code 1 --python blender/barn_set/build.py
Add  -- props straw  to paint and write only those pieces (the whole barn is still built, so shade falls right).
Pieces: room (boards, posts, window, stall), floor, props, lantern, straw (loose stalks), view (out of the window).
Sizes and places are in parts.json; colours and painting helpers in barnpaint.py.
"""
import json, math, os, random, sys, time
import bpy, bmesh
import numpy as np
from mathutils import Vector
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import barnpaint as B
from barnpaint import P

S = json.load(open(os.path.join(HERE, "parts.json")))
ALL = ["room", "floor", "props", "lantern", "straw", "view"]
WANT = (sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []) or ALL
T0 = time.time()
FZ, WY = S["floor_z"], S["wall_y"]
LIGHT = (-1.2, -2.0, 1.5)            # the way to the sun, as in the game (barn_set.gd KEY_FROM)
P.reset()
rng = random.Random(7)

straw_long = B.straw_picture("straw_long", 640, 640, 4200, (90, 260), (8, 15), lambda r: r.normal(0, 0.13) + (3.14 if r.random() < 0.5 else 0), 3, wrap=True, bg=0.1, tone=(0.25, 0.95))

# =============================================================== the room

room, gaps = [], []
wx0, wx1 = S["window"]["x"]; wz0, wz1 = S["window"]["z"]; cas = S["window"]["casing"]
sx0, sx1 = S["stall"]["x"]; sz1 = S["stall"]["z"][1]; TOP = 262
KNOTS = [(-296, 22, 5), (-262, 118, 4.5), (-138, 8, 5.5), (-108, 110, 4), (-20, -40, 5), (66, 96, 5), (92, -52, 4.5), (108, 22, 3.5), (236, -30, 5), (-160, -30, 4), (176, -48, 5), (430, 20, 5)]
wall_glow = [((wx0 + wx1) / 2, WY, (wz0 + wz1) / 2, 120, 0.16)]
wall_m = B.mat("wall", "wall_cool", base=0.39, ao=(11, 0.75), edge=(1.6, 0.16), light=0.08, wood="Z", wood_amt=0.40, blotch=(0.012, 0.18), cracks=0.8, knots=KNOTS, glow=wall_glow, low=(FZ, 75, 0.2))
gap_m = B.mat("stall", base=0.12, ao=(10, 0.2), edge=(1, 0), light=0.0, blotch=(0.02, 0.05), name="gap")

x, i = -424.0, 0
while x < 640:
    w = rng.choice([27, 31, 34, 38, 42]) + rng.uniform(-1.5, 1.5)
    g = rng.choice([1.0, 1.2, 1.6, 1.8, 2.6])
    x1 = x + w
    spans = [(FZ - 4, TOP)]
    if x1 > wx0 and x < wx1:
        if x < wx0 - 4: x1 = wx0 - 1.0                # stop at the window's edge; the next board starts there
        elif x1 > wx1 + 4 and x < wx1 - 4: x1 = wx1 + 1.0
        if x >= wx0 - 4: spans = [(FZ - 4, wz0 - 3), (wz1 + 3, TOP)]
    if x1 > sx0 and x < sx1:
        spans = [(sz1 + 2, TOP)]
    for (a, b) in spans:
        xa, xb = x, x1
        if spans[0][0] > 0:                          # over the stall: butt up to its edges
            xa, xb = max(x, sx0 - 6), min(x1, sx1 + 6)
        elif len(spans) == 1:
            if x < sx0 < x1: xb = sx0
            if x < sx1 < x1: xa = sx1
        chip = "bottom" if i in (3, 11, 19, 24) and a < -50 else None
        ob = B.plank("board%d%s" % (i, "ab"[len(room) % 2]), xa, xb, a, b, WY - rng.uniform(0, 1.6), 3.2, wall_m, rng, chip=chip, lean=rng.uniform(-0.5, 0.5))
        room.append(B.tint(ob, 0.5 + rng.uniform(-0.06, 0.06), rng.choice([0, 0.1, 0.3, 0.6, 0.9])))
    x = x1 + g; i += 1

def quad(name, pts, m):
    bm = bmesh.new(); bm.faces.new([bm.verts.new(p) for p in pts])
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    me.transform(B.Matrix.Scale(P.CM, 4)); me.materials.append(m)
    ob = bpy.data.objects.new(name, me); bpy.context.collection.objects.link(ob)
    return ob

for k, (a, b, c, d) in enumerate([(-430, wx0 - 6, FZ - 4, TOP), (wx0 - 6, wx1 + 6, FZ - 4, wz0 - 4), (wx0 - 6, wx1 + 6, wz1 + 4, TOP), (wx1 + 6, sx0 - 2, FZ - 4, TOP), (sx1 + 2, 640, FZ - 4, TOP)]):
    gaps.append(quad("gap%d" % k, [(a, WY + 3.6, c), (b, WY + 3.6, c), (b, WY + 3.6, d), (a, WY + 3.6, d)], gap_m))

# the left side wall (only wide windows see it): boards too, running away from you
side = []
y = -120.0
while y < 360:
    w = rng.choice([34, 38, 44, 48])
    ob = B.plank("side%d" % len(side), 0, w, FZ - 4, TOP, 0, 3.2, wall_m, rng, step=120)
    B.move(ob, at=(-421 + rng.uniform(0, 1.5), y, 0), rot=(0, 0, 90))
    side.append(B.tint(ob, 0.45 + rng.uniform(-0.07, 0.07), rng.random() * 0.6)); y += w + 1.6

rail_m = B.mat("wall", "post_cool", base=0.5, ao=(12, 0.7), edge=(1.6, 0.25), light=0.16, wood="X", wood_amt=0.32, cracks=0.6, glow=wall_glow)
post_m = B.mat("post", "post_cool", base=0.47, ao=(16, 0.6), edge=(2.6, 0.34), light=0.12, wood="Z", wood_amt=0.42, blotch=(0.015, 0.2), cracks=0.7, low=(FZ, 60, 0.22))
beam_m = B.mat("post", "post_cool", base=0.44, ao=(18, 0.6), edge=(2.6, 0.36), light=0.12, wood="X", wood_amt=0.42, blotch=(0.015, 0.2), cracks=0.7)
trim_m = B.mat("post", "post_cool", base=0.56, ao=(9, 0.7), edge=(1.6, 0.35), light=0.14, wood="Z", wood_amt=0.32, cracks=0.4)
trimx_m = B.mat("post", "post_cool", base=0.58, ao=(9, 0.7), edge=(1.6, 0.35), light=0.16, wood="X", wood_amt=0.32, cracks=0.4)
iron_m = B.mat("wall_cool", base=0.16, ao=(5, 0.5), edge=(1.0, 0.5), light=0.2, blotch=(0.1, 0.15), name="ironmong")

# rails the boards are nailed to, posts, the beam and its braces
for a, b in ((-424, S["posts"]["x"][0] - 12), (S["posts"]["x"][0] + 12, wx0 - cas + 2), (wx1 + cas - 2, sx0 - 2), (sx1 + 12, 640)):
    room.append(B.tint(B.beam("rail%d" % a, (a, WY - 4.6, 20), (b, WY - 4.6, 20), 5, 13, rail_m, 1.1, cuts=max(1, int((b - a) / 90)), rng=rng, wob=0.35), 0.5, 0.35))
ps, py = S["posts"]["size"], S["posts"]["y"]
bz, bs = S["beam"]["z"], S["beam"]["size"]
for k, px in enumerate(S["posts"]["x"]):
    room.append(B.tint(B.beam("post%d" % k, (px, py, FZ - 4), (px, py, bz - bs / 2 + 1), ps, ps, post_m, 3.0, up=(0, 1, 0), cuts=5, rng=rng, wob=0.8), 0.5 + 0.03 * k, 0.15))
    room.append(B.tint(B.beam("foot%d" % k, (px, py - 1, FZ - 3), (px, py - 1, FZ + 13), ps + 9, ps + 9, B.mat("wall_cool", base=0.52, ao=(14, 0.7), edge=(2.5, 0.4), light=0.2, blotch=(0.07, 0.4)), 4.0, up=(0, 1, 0), cuts=1, rng=rng)))
room.append(B.tint(B.beam("beam", (-424, py, bz), (640, py, bz), bs, bs, beam_m, 3.2, cuts=10, rng=rng, wob=0.9), 0.47, 0.25))
for k, (px, s) in enumerate(((S["posts"]["x"][0], 1), (S["posts"]["x"][0], -1), (S["posts"]["x"][1], 1))):
    room.append(B.tint(B.beam("brace%d" % k, (px + s * 6, py - 2, 84), (px + s * 66, py - 2, 144), 13, 15, trim_m, 1.8, cuts=2, rng=rng, wob=0.5), 0.5, 0.3))
    for q in (0.22, 0.86):                          # the wooden pegs that pin it
        c = Vector((px + s * (6 + 60 * q), py - 10, 84 + 60 * q))
        room.append(P.lathe("peg%d%d" % (k, q * 10), [(-1.6, 1.4), (-1.2, 1.9), (2, 2)], trim_m, 6, "Y", c))

# nail heads: two per board on each rail line
nails = []
nail_m = B.mat("wall_cool", base=0.10, ao=(5, 0.3), edge=(1, 0), light=0.05, blotch=(0.1, 0.05), name="nails")
for ob in [o for o in room if o.name.startswith("board")]:
    xs = [v.co.x / P.CM for v in ob.data.vertices]; zs = [v.co.z / P.CM for v in ob.data.vertices]
    ys = min(v.co.y for v in ob.data.vertices) / P.CM
    for nz in (128, -88):
        if min(zs) + 6 < nz < max(zs) - 6 and max(xs) - min(xs) > 14:
            for nx in (min(xs) + 6, max(xs) - 6):
                nails.append(P.lathe("nail", [(-0.7, 0.9), (0.6, 1.5)], nail_m, 5, "Y", (nx + rng.uniform(-1, 1), ys + 0.2, nz + rng.uniform(-1.5, 1.5)), caps=("fan", None)))
room += nails

# the window: a deep frame, a thick sill, one upright and one cross bar
wcx, wcz = (wx0 + wx1) / 2, (wz0 + wz1) / 2
def slab(name, a, b, w, h, m, hue=0.0, tone=0.5, bevel=1.2, cuts=1):
    room.append(B.tint(B.beam(name, a, b, w, h, m, bevel, cuts=cuts, rng=rng, wob=0.3), tone, hue)); return room[-1]
fy = WY - 4.5
slab("winL", (wx0 - cas / 2, fy, wz0 - 2), (wx0 - cas / 2, fy, wz1 + 1), 9, cas + 1.5, trim_m, 0.1, cuts=2).name
slab("winR", (wx1 + cas / 2, fy, wz0 - 2), (wx1 + cas / 2, fy, wz1 + 1), 9, cas + 1.5, trim_m, 0.2, cuts=2)
slab("winT", (wx0 - cas - 4, fy - 1, wz1 + cas / 2), (wx1 + cas + 4, fy - 1, wz1 + cas / 2), 11, cas + 1, trimx_m, 0.1, cuts=2)
slab("winS", (wx0 - cas - 6, fy - 4, wz0 - 3), (wx1 + cas + 6, fy - 4, wz0 - 3), 20, 6.5, trimx_m, 0.0, 0.54, cuts=2)
slab("winA", (wx0 - cas, fy, wz0 - 11), (wx1 + cas, fy, wz0 - 11), 6, 9, trimx_m, 0.5, 0.46)
slab("winM", (wcx, WY + 1, wz0 - 1), (wcx, WY + 1, wz1 + 1), 5, 5, trim_m, 0.0, 0.5, 0.9)
slab("winX", (wx0 - 1, WY + 1, wcz + 8), (wx1 + 1, WY + 1, wcz + 8), 5, 5, trimx_m, 0.0, 0.5, 0.9)
for k, (a, b) in enumerate((((wx0 - 1, wz0), (wx0 - 1, wz1)), ((wx1 + 1, wz0), (wx1 + 1, wz1)))):      # the hole's own thick sides
    slab("reveal%d" % k, (a[0], WY + 6, a[1] - 2), (b[0], WY + 6, b[1] + 2), 16, 3, trim_m, 0.4, 0.44, 0.4)

# the stall: a half door, and the dim stall behind it
stall_m = B.mat("stall", base=0.22, ao=(20, 0.7), edge=(1.6, 0.2), light=0.05, wood="X", wood_amt=0.3, cracks=0.4, low=(FZ, 90, 0.2))
z = FZ
while z < 190:
    h = rng.choice([24, 28, 33])
    ob = B.beam("stallb%d" % z, (195, 520, z + h / 2), (470, 520, z + h / 2), 4, h - 1.8, stall_m, 0.9, cuts=1, rng=rng)
    room.append(B.tint(ob, 0.5 + rng.uniform(-0.06, 0.06))); z += h
slab("jambL", (sx0 + 2, WY - 3, FZ - 4), (sx0 + 2, WY - 3, sz1 + 2), 12, 8, trim_m, 0.3, 0.47, cuts=3)
slab("jambR", (sx1 - 2, WY - 3, FZ - 4), (sx1 - 2, WY - 3, sz1 + 2), 12, 8, trim_m, 0.3, 0.47, cuts=3)
slab("lintel", (sx0 - 6, WY - 4, sz1 + 6), (sx1 + 6, WY - 4, sz1 + 6), 13, 13, trimx_m, 0.3, 0.45, cuts=2)
door_m = B.mat("wall_warm", "post", base=0.46, ao=(10, 0.7), edge=(1.6, 0.3), light=0.1, wood="Z", wood_amt=0.34, cracks=0.7, low=(FZ, 50, 0.2), blotch=(0.02, 0.2))
doorx_m = B.mat("post", "wall_warm", base=0.55, ao=(9, 0.7), edge=(1.6, 0.35), light=0.12, wood="X", wood_amt=0.32, cracks=0.4)
dt = S["stall"]["door_top"]; dx0, dx1 = sx0 + 7, sx1 - 7
n = 5
for k in range(n):
    a = dx0 + (dx1 - dx0) * k / n; b = dx0 + (dx1 - dx0) * (k + 1) / n - 1.2
    room.append(B.tint(B.plank("door%d" % k, a, b, FZ + 7, dt - 4 + rng.uniform(-1, 1), WY - 6, 3.4, door_m, rng, chip="bottom" if k == 1 else None), 0.5 + rng.uniform(-0.06, 0.06), rng.random() * 0.5))
slab("doorT", (dx0 - 1, WY - 8, dt - 1), (dx1 + 1, WY - 8, dt - 1), 11, 8, doorx_m, 0.1, 0.53)
slab("doorU", (dx0, WY - 9, dt - 18), (dx1, WY - 9, dt - 18), 5, 12, doorx_m, 0.3)
slab("doorB", (dx0, WY - 9, FZ + 20), (dx1, WY - 9, FZ + 20), 5, 12, doorx_m, 0.3)
slab("doorZ", (dx0 + 5, WY - 9, FZ + 26), (dx1 - 6, WY - 9, dt - 25), 4.6, 12, doorx_m, 0.35, 0.48)
for zz in (dt - 18, FZ + 20):                       # strap hinges
    room.append(P.box("strap%d" % zz, (34, 1.6, 5), iron_m, at=(dx0 + 15, WY - 12.2, zz), bevel=0.6))
    room.append(P.lathe("pin%d" % zz, [(-5, 2.4), (5, 2.4)], iron_m, 6, "Z", (dx0 - 3, WY - 12, zz)))
for o in room: B.drop_backs(o, 0.9)
print("ROOM built %.1fs" % (time.time() - T0))

# =============================================================== the floor

FX0, FX1, FY0, FY1 = -430, 640, -160, 364
def ground(x, y):
    """Height of the straw at a spot: heaped along the walls and round things, trodden flat in the middle"""
    h = 1.6 * math.sin(x * 0.031 + 1) * math.cos(y * 0.04) + 1.2 * math.sin(x * 0.071 + y * 0.05)
    h += 9 * math.exp(-((WY - y) / 22.0) ** 2) * (0.6 + 0.4 * math.sin(x * 0.05))
    for bx, by, r, a in ((-235, 214, 60, 5), (-140, 268, 60, 5), (207, 214, 40, 4), (152, 262, 45, 4), (285, 290, 50, 5), (-330, 190, 60, 7)):
        h += a * math.exp(-((x - bx) ** 2 + ((y - by) * 1.3) ** 2) / r ** 2)
    return h
nx, ny = 34, 17
bm = bmesh.new(); grid = []
for j in range(ny + 1):
    yy = FY0 + (FY1 - FY0) * (j / ny) ** 0.85
    grid.append([bm.verts.new((FX0 + (FX1 - FX0) * k / nx, yy, FZ + ground(FX0 + (FX1 - FX0) * k / nx, yy) - 1)) for k in range(nx + 1)])
uvl = bm.loops.layers.uv.new("UVMap")
FSIZE = FX1 - FX0                                    # the picture is square: x fills it, the depth uses about half
for j in range(ny):
    for k in range(nx):
        f = bm.faces.new([grid[j][k], grid[j][k + 1], grid[j + 1][k + 1], grid[j + 1][k]])
        for l in f.loops:
            l[uvl].uv = ((l.vert.co.x - FX0) / FSIZE, (l.vert.co.y - FY0) / FSIZE)
me = bpy.data.meshes.new("Floor"); bm.to_mesh(me); bm.free(); me.transform(B.Matrix.Scale(P.CM, 4)); me.shade_smooth()
floor = bpy.data.objects.new("Floor", me); bpy.context.collection.objects.link(floor)

FW = 1536; FH = int(FW * (FY1 - FY0) / FSIZE)
if "floor" in WANT:
    thick = B.soft_noise(FW, FH, (14, 7), 5)         # where the straw lies thick
    big = B.soft_noise(FW, FH, (5, 3), 8)
    yy = np.linspace(0, 1, FH)[:, None]
    thick = np.clip(thick * 1.1 - 0.15 + 0.5 * np.clip((yy - 0.72) / 0.28, 0, 1), 0, 1)
    bg = 0.40 + 0.10 * (big - 0.5) + 0.12 * (thick - 0.5)
    img = B.straw_picture("floor_straw", FW, FH, 9500, (18, 52), (2.2, 3.8), lambda r: r.uniform(0, 6.28), 11, bg=bg, tone=(0.43, 0.64),
        mask=lambda u, v: 0.22 + 0.78 * thick[min(FH - 1, int(v * FH)), min(FW - 1, int(u * FW))] ** 1.3)
    def lay(T, v, pos):
        im = T.node("ShaderNodeTexImage"); im.image = img; im.extension = "EXTEND"
        mp = T.node("ShaderNodeMapping"); mp.inputs["Scale"].default_value = (1, FSIZE / (FY1 - FY0), 1)
        T.link(T.coord.outputs["UV"], mp.inputs[0]); T.link(mp.outputs[0], im.inputs[0])
        return T.math("ADD", v, T.math("SUBTRACT", im.outputs[0], 0.5))
    floor.data.materials.append(B.mat("floor", base=0.55, ao=(34, 0.75), edge=(1, 0), light=0.0, blotch=(0.008, 0.10), extra=lay))
B.tint(floor)

# =============================================================== things standing in it

props = []
def add(ob, tone=0.5, hue=0.0):
    props.append(B.tint(ob, tone, hue)); return ob

# --- hay bales: swollen between two tight bands of twine
bale_m = B.mat("bale", "bale_green", base=0.32, ao=(13, 0.6), edge=(5, 0.08), light=0.13, wood="Z", wood_amt=0.22, blotch=(0.03, 0.22), tile=(straw_long, 105, 0.66))
twine_m = B.mat("post", base=0.34, ao=(4, 0.5), edge=(0.6, 0.3), light=0.25, blotch=(0.2, 0.2))
L, D, H = S["bale_size"]
def bale(name, at, turn, seed):
    r = random.Random(seed)
    xs = [-0.5, -0.47, -0.36, -0.285, -0.25, -0.215, -0.1, 0.04, 0.19, 0.225, 0.26, 0.295, 0.38, 0.47, 0.5]
    rings = []
    for q in xs:
        tie = min(abs(q + 0.25), abs(q - 0.26))
        k = 0.90 + 0.10 * min(1, tie / 0.085) ** 0.6
        if abs(q) > 0.49: k *= 0.90
        k *= 1 + r.uniform(-0.012, 0.012)
        rings.append([(p[0] * 1.0 + q * L, p[1] + r.uniform(-.7, .7), p[2] + r.uniform(-.7, .7)) for p in P.ring((0, 0, 0), (1, 0, 0), D / 2 * k * 1.06, H / 2 * k * 1.05, 16, power=5.5)])
    b = P.loft(name, rings, bale_m, ("flat", "flat"), sharp=50)
    parts = [b]
    for tq in (-0.25, 0.26):
        path = [Vector(p) for p in P.ring((tq * L, 0, 0), (1, 0, 0), D / 2 * 0.985, H / 2 * 0.975, 14, power=5.5)]
        rr = []
        for k2, p in enumerate(path):
            t = path[(k2 + 1) % 14] - path[k2 - 1]
            rr.append(P.ring(p, t, 1.05, 0.9, 4, up=(1, 0, 0)))
        parts.append(P.loft(name + "_twine%d" % (tq * 100), rr, twine_m, closed=True))
        parts.append(P.box(name + "_knot%d" % (tq * 100), (3, 2.4, 3.4), twine_m, at=(tq * L, -D / 2 * 0.99, H * r.uniform(-0.1, 0.25)), rot=(0, 30, 0), bevel=1))
    for o in parts:
        B.move(o, at=(at[0], at[1], at[2] + H / 2), rot=(0, 0, turn))
    return parts
bales = []
for k, b in enumerate(S["bales"]):
    for o in bale("bale%d" % k, b["at"], b["turn"], k + 1):
        add(o, 0.5 + (0.0, 0.03, -0.04)[k], (0.12, 0.0, 0.35)[k])
    bales.append(b)

# --- the galvanised bucket, with a stiff brush and a rag in it
bk = S["bucket"]; bx, by, bz0 = bk["at"]; R1, R0, HH = bk["top_r"], bk["bottom_r"], bk["height"]
galv = B.mat("galv", base=0.40, ao=(9, 0.55), edge=(1.4, 0.4), light=0.26, blotch=(0.09, 0.30), low=(FZ, 14, 0.18))
rad = lambda q: R0 + (R1 - R0) * q
prof = [(0, 3), (0, R0 - 1), (1.5, R0 + 0.6), (3, R0 + 0.6), (3.6, rad(.1))]
for q in (0.34, 0.68):
    prof += [(HH * q - 1.8, rad(q) - 0.2), (HH * q - 0.8, rad(q) + 1.3), (HH * q + 0.8, rad(q) + 1.3), (HH * q + 1.8, rad(q) + 0.1)]
prof += [(HH - 2.6, rad(.95)), (HH - 2.2, R1 + 1.8), (HH - 0.4, R1 + 2.1), (HH + 0.5, R1 + 0.8), (HH - 0.6, R1 - 0.6), (HH * .5, rad(.5) - 0.9), (4, R0 - 1), (3.5, 2)]
add(P.lathe("Bucket", prof, galv, 14, "Z", (bx, by, bz0), sharp=30))
for s in (-1, 1):
    add(P.box("ear%d" % s, (2.2, 7, 8), galv, at=(bx + s * (R1 + 1.4), by, bz0 + HH - 5), bevel=0.8), 0.45)
hp = [(bx + (R1 + 2.6) * math.cos(a), by - 4 - 27 * math.sin(a), bz0 + HH - 4 - 9 * math.sin(a)) for a in np.linspace(math.pi, 0, 11)]
add(P.sweep("bail", hp, (0.9, 0.9), B.mat("wall_cool", base=0.3, ao=(4, .4), edge=(.6, .4), light=0.3), 5))
add(P.lathe("bailgrip", [(-6, 1.6), (-5, 2.2), (5, 2.2), (6, 1.6)], B.mat("stump", base=.45, ao=(4, .5), edge=(.8, .3), light=.2, wood="X"), 6, "X", (bx, by - 31, bz0 + HH - 13)))
handle_m = B.mat("post", base=0.62, ao=(8, .6), edge=(.9, .3), light=.2, wood="Z", wood_amt=.4)
bristle_m = B.mat("bale", base=0.52, ao=(6, .6), edge=(.8, .2), light=.2, wood="Z", wood_amt=.6)
def turned(ob, at, rot): return add(B.move(ob, at=at, rot=rot))
turned(P.sweep("brushh", [(0, 0, -20), (0, 0, 0), (0.6, 0, 18), (0, 0, 34), (0, 0, 40)], [(1.6, 1.4), (1.7, 1.5), (2.1, 1.7), (2.5, 1.9), (1.8, 1.4)], handle_m, 6, up=(0, 1, 0)), (bx + 7, by + 2, bz0 + HH), (8, 24, 0))
turned(P.sweep("pickh", [(0, 0, -20), (0, 0, 6), (0, 0, 22), (0, 0, 26)], [(1.5, 1.3), (1.9, 1.6), (2.3, 1.9), (1.4, 1.2)], B.mat("enamel", base=.55, ao=(8, .6), edge=(.9, .4), light=.2), 6, up=(0, 1, 0)), (bx - 6, by + 6, bz0 + HH), (4, -16, 0))
# a rag hung over the bucket's rim
def check(T, v, pos):                                 # a woven check: pale lines both ways
    a = T.math("GREATER_THAN", T.math("SINE", T.math("MULTIPLY", pos.outputs[0], 2 * math.pi / (6.5 * P.CM))), 0.45)
    b = T.math("GREATER_THAN", T.math("SINE", T.math("MULTIPLY", pos.outputs[2], 2 * math.pi / (6.5 * P.CM))), 0.45)
    return T.math("ADD", v, T.math("MULTIPLY", T.math("ADD", a, b), 0.15))
rag_m = B.mat("denim", base=0.50, ao=(6, .5), edge=(1, .15), light=.2, blotch=(.08, .15), extra=check)
bm = bmesh.new(); rows = []
for j, (dy, dz, wd) in enumerate(((5, -6, 7), (2.0, 0.4, 8.5), (-2.4, 1.2, 9), (-4.2, -5, 9.5), (-4.0, -13, 10.5), (-3.4, -21, 9.5))):
    rows.append([bm.verts.new((wd * (k / 4 - 0.5) * 2, -R1 + dy - 0.8 + (1.4 if k % 2 else -0.6) * (j / 5) + 0.02 * (wd * (k / 2 - 1)) ** 2, HH + dz - (3.5 if k in (1, 4) and j == 5 else 0))) for k in range(5)])
for a, b in zip(rows, rows[1:]):
    for k in range(4): bm.faces.new([a[k], a[k + 1], b[k + 1], b[k]])
rag = P.make(bm, "rag", rag_m, sharp=25)
rag.modifiers.new("s", "SOLIDIFY").thickness = 0.9 * P.CM
bpy.context.view_layer.objects.active = rag; bpy.ops.object.modifier_apply(modifier="s")
add(B.move(rag, at=(bx, by, bz0), rot=(0, 0, -24)))

# --- the anvil on its stump, a hammer resting on it, two shoes at its foot
an = S["anvil"]; ax, ay, az = an["at"]; sh = an["stump_h"]; sr = an["stump_r"]
stump_m = B.mat("stump", base=0.42, ao=(13, .6), edge=(2.4, .35), light=.12, wood="Z", wood_amt=.6, cracks=1.2, low=(FZ, 30, .2))
def rings_tex(T, v, pos):                             # growth rings on the cut top
    dx = T.math("SUBTRACT", pos.outputs[0], (ax + 2) * P.CM); dy = T.math("SUBTRACT", pos.outputs[1], (ay + 1) * P.CM)
    r = T.math("SQRT", T.math("ADD", T.math("MULTIPLY", dx, dx), T.math("MULTIPLY", dy, dy)))
    return T.math("ADD", v, T.math("MULTIPLY", T.math("SINE", T.math("MULTIPLY", r, 2 * math.pi / (5.5 * P.CM))), 0.10))
top_m = B.mat("stump", base=0.66, ao=(9, .7), edge=(1.5, .2), light=.1, blotch=(.05, .15), extra=rings_tex)
r = random.Random(4)
sides = [1 + r.uniform(-.07, .07) for _ in range(12)]
def lump(z, k): return [(ax + sr * k * sides[q] * math.cos(q * math.pi / 6), ay + sr * k * sides[q] * math.sin(q * math.pi / 6), az + z) for q in range(12)]
add(P.loft("stump", [lump(-2, 1.16), lump(6, 1.05), lump(26, .98), lump(sh - 2.5, 1.0), lump(sh, .95)], stump_m, ("flat", None), sharp=28))
add(P.loft("stumptop", [lump(sh, .95), lump(sh + .4, .8)], top_m, (None, "flat")))
band = [lump(sh - 13, 1.03), lump(sh - 13, 1.07), lump(sh - 8, 1.07), lump(sh - 8, 1.03)]
add(P.loft("stumpband", band, iron_m, (None, None), sharp=28), 0.62)
steel_m = B.mat("galv", "wall_cool", base=0.22, ao=(8, .6), edge=(1.6, .75), light=.30, blotch=(.08, .22))
def rr(z, hx, hy, cx=0, c=2.0):
    p = [(hx, hy - c), (hx - c, hy), (-hx + c, hy), (-hx, hy - c), (-hx, -hy + c), (-hx + c, -hy), (hx - c, -hy), (hx, -hy + c)]
    return [(cx + a, b, z) for a, b in p]
A = []
A.append(P.loft("Anvil", [rr(0, 15, 10), rr(4, 15, 10), rr(7, 10, 7.5), rr(11, 7.5, 5.8), rr(14, 8.5, 6), rr(17, 15, 7, 1), rr(24.4, 17, 7.2, 1.5), rr(25.4, 16, 6.3, 1.5, 1.4)], steel_m, ("flat", "flat"), sharp=25))
A.append(P.sweep("horn", [(-12, 0, 20.5), (-20, 0, 21), (-27, 0, 22), (-33, 0, 23.4), (-35.5, 0, 24)], [(6.2, 4.4), (5.2, 3.9), (3.8, 3), (2, 1.7), (.8, .8)], steel_m, 8))
A.append(P.prism("heel", [(14, 24.6), (27, 24.6), (27, 20.5), (17, 16)], 13, steel_m, plane="XZ", bevel=1))
A.append(P.sweep("hamh", [(-1, -3, 27), (12, -7, 27.4), (26, -12, 28)], [(1.5, 1.3), (1.5, 1.2), (2, 1.6)], handle_m, 6))
A.append(B.move(P.box("hamhead", (6, 15, 6), steel_m, bevel=1.6), at=(-2, -2.6, 28.4), rot=(0, 0, 18)))
for o in A: add(B.move(o, at=(ax, ay, az + sh), rot=(0, 0, 10)), 0.5)
def shoe(name, r0, m, open_deg=62, thick=1.6, wide=3.6):
    """A real horseshoe: flat web, a little longer than wide, heels turned in, a groove with nail holes"""
    rs = []
    for k in range(17):
        a = math.radians(90 + open_deg / 2 + (360 - open_deg) * k / 16)
        c = Vector((r0 * 0.94 * math.cos(a), 0, r0 * 1.1 * math.sin(a) * (1.06 if math.sin(a) < 0 else 1)))
        nrm = Vector((math.cos(a), 0, math.sin(a))).normalized()
        w = wide * (0.78 if k in (0, 16) else 1)
        o, i2 = c + nrm * w / 2, c - nrm * w / 2
        g = c + nrm * w * 0.12; t = thick
        rs.append([tuple(o + Vector((0, -t / 2 + .5, 0))), tuple(o - nrm * .5 + Vector((0, -t / 2, 0))), tuple(g + Vector((0, -t / 2, 0)) + nrm * .55), tuple(g + Vector((0, -t / 2 + .9, 0))), tuple(g + Vector((0, -t / 2, 0)) - nrm * .55), tuple(i2 + Vector((0, -t / 2, 0))), tuple(i2 + Vector((0, t / 2, 0))), tuple(o + Vector((0, t / 2, 0)))])
    return P.loft(name, rs, m, ("flat", "flat"), sharp=30)
shoe_m = B.mat("galv", "wall_cool", base=0.44, ao=(4, .55), edge=(.8, .7), light=.28, blotch=(.12, .4))
hs = S["horseshoe"]
add(B.move(shoe("Horseshoe", hs["r"], shoe_m, thick=2.4, wide=5), at=(hs["at"][0], hs["at"][1] - 5.5, hs["at"][2]), rot=(-3, 6, 0)), 0.55, 0.1)
add(P.lathe("shoenail", [(-3.4, 1.2), (-2.8, 2.0), (4, 1.2)], iron_m, 6, "Y", (hs["at"][0] - 10, hs["at"][1] - 7, hs["at"][2] + 3)), .5)
add(P.lathe("shoenail2", [(-3.4, 1.2), (-2.8, 2.0), (4, 1.2)], iron_m, 6, "Y", (hs["at"][0] + 11, hs["at"][1] - 7, hs["at"][2] + 4)), .5)
add(B.move(shoe("shoe2", 11, shoe_m, thick=2.2, wide=4.4), at=(ax - 27, ay - 15, az + 12), rot=(-24, 0, 24)), 0.5, 0.3)

# --- a sack of oats against the stall door
sk = S["sack"]; kx, ky, kz = sk["at"]; sh2 = sk["height"]
def stripe(T, v, pos):                                # two dark printed bands round it, and a coarse weave
    for z, w in ((36, 2.0), (30.5, 0.9)):
        k = T.math("LESS_THAN", T.math("ABSOLUTE", T.math("SUBTRACT", pos.outputs[2], (kz + z) * P.CM)), w * P.CM)
        v = T.math("SUBTRACT", v, T.math("MULTIPLY", k, 0.26))
    return T.math("ADD", v, T.math("MULTIPLY", T.noise(0.3, 0.0), 0.22))
sack_m = B.mat("burlap", base=0.42, ao=(12, .6), edge=(2.5, .2), light=.18, blotch=(.05, .3), low=(FZ, 20, .15), extra=stripe)
prof = [(0, 21, 15), (3, 25, 18), (14, 27, 20), (28, 25.5, 18.5), (40, 23, 16), (49, 18, 11), (54, 10, 6), (56.5, 8, 5), (60, 12, 7.5), (sh2, 15, 8)]
rings = []
for k, (z, hw, hd) in enumerate(prof):
    lean = 3.0 * (z / sh2) ** 2
    rings.append([(p[0] + kx + lean + r.uniform(-.8, .8), p[1] + ky + lean * 1.5, p[2] + kz + z - 1 + (r.uniform(-2.2, 2.2) if k == len(prof) - 1 else 0)) for p in P.ring((0, 0, 0), (0, 0, 1), hw, hd, 12, up=(0, 1, 0), power=2.6)])
add(P.loft("Sack", rings, sack_m, ("flat", "fan"), sharp=32))
tie = [(kx + 2.4 + 9.4 * math.cos(a), ky + 3.4 + 6.2 * math.sin(a), kz + 55.5) for a in np.linspace(0, 2 * math.pi, 9)[:-1]]
add(P.loft("sacktie", [P.ring(p, Vector(tie[(k + 1) % 8]) - Vector(tie[k - 1]), 1.3, 1.6, 4) for k, p in enumerate(tie)], twine_m, closed=True), .7)

# --- the shelf with the farrier's tins, a jar and a body brush
sfx0, sfx1 = S["shelf"]["x"]; sfz = S["shelf"]["z"]
shelf_m = B.mat("post", "post_cool", base=0.55, ao=(9, .7), edge=(1.3, .35), light=.18, wood="X", wood_amt=.36, cracks=.5)
add(B.beam("Shelf", (sfx0, WY - 13, sfz), (sfx1, WY - 13, sfz), 24, 4.4, shelf_m, 1.0, cuts=2, rng=rng, wob=.3), .52)
for xx in (sfx0 + 10, sfx1 - 10):
    add(P.prism("bracket%d" % xx, [(WY - 23, sfz - 2), (WY - 1, sfz - 2), (WY - 1, sfz - 22), (WY - 5, sfz - 22)], 4, shelf_m, plane="YZ", at=(xx, 0, 0), bevel=.6), .42)
def tin(name, x, r2, h, m, lid, tone=.5):
    c = (x, WY - 13, sfz + 2)
    add(P.lathe(name, [(0, r2 - .5), (.8, r2), (h - 4, r2), (h - 3.6, r2 + .5), (h - .5, r2 + .5), (h, r2 - .4)], m, 10, "Z", c, sharp=30), tone)
    if lid: add(P.lathe(name + "lid", [(h - 3.8, r2 + .8), (h - .2, r2 + .8), (h + .5, r2 - .2)], lid, 10, "Z", c, sharp=30), tone)
def band_paint(ramp, ramp_label, z0, z1, base=.5, lab=.7):
    m = B.mat(ramp, ramp_label, base=base, ao=(6, .5), edge=(1, .45), light=.28, blotch=(.12, .15))
    nt = m.node_tree; T = P._Tree.__new__(P._Tree); T.t = nt; T.coord = None
    mix = next(n for n in nt.nodes if n.type == "MIX")
    geo = T.node("ShaderNodeNewGeometry"); s = T.node("ShaderNodeSeparateXYZ"); T.link(geo.outputs["Position"], s.inputs[0])
    a = T.math("GREATER_THAN", s.outputs[2], z0 * P.CM); b = T.math("LESS_THAN", s.outputs[2], z1 * P.CM)
    for l in list(mix.inputs[0].links): nt.links.remove(l)
    T.link(T.math("MULTIPLY", a, b), mix.inputs[0])
    return m
tz = sfz + 2
tin("tinred", sfx0 + 13, 8.5, 21, band_paint("red", "cream", tz + 5, tz + 13), B.mat("galv", base=.5, ao=(4, .4), edge=(.8, .4), light=.3))
tin("tinteal", sfx0 + 31, 6.5, 14, band_paint("enamel", "cream", tz + 3.5, tz + 8), None, .55)
tin("tingold", sfx0 + 47, 7.5, 9.5, B.mat("gold", base=.5, ao=(4, .5), edge=(.8, .4), light=.3), None, .47)
add(B.move(P.box("bodybrush", (15, 8, 4), handle_m, bevel=1.4), at=(sfx1 - 6, WY - 14, sfz + 9), rot=(0, -4, 12)), .5)
add(B.move(P.box("bodybristle", (13.4, 6.6, 5), bristle_m, bevel=.6), at=(sfx1 - 6, WY - 14, sfz + 4.6), rot=(0, -4, 12)), .42)

# --- a lead rope coiled on a peg on the left post, with a red halter
rope_m = B.mat("rope", base=.56, ao=(5, .6), edge=(1.2, .25), light=.2, blotch=(.25, .5))
px = S["posts"]["x"][0]; pf = py - ps / 2
add(P.sweep("ropepeg", [(px, pf + 3, 70), (px, pf - 9, 72), (px, pf - 12, 75)], [(2.2, 2.2), (2, 2), (2.6, 2.6)], handle_m, 6), .45)
for k, (w, h, dy, tw) in enumerate(((10.5, 25, 3.2, 2), (12.5, 27.5, 4.4, -5), (9, 23, 6.4, 5), (11.5, 26, 7.8, -2))):
    pts = [(px + w * math.sin(a) * (1 - .35 * math.cos(a)) + tw * .3 * math.cos(a), pf - dy, 74 - h + h * math.cos(a)) for a in np.linspace(0, 2 * math.pi, 17)[:-1]]
    add(P.loft("coil%d" % k, [P.ring(p, Vector(pts[(q + 1) % 16]) - Vector(pts[q - 1]), 1.35, 1.35, 5, up=(0, 1, 0)) for q, p in enumerate(pts)], rope_m, closed=True), .44 + .06 * k)
for k in range(3):
    add(P.sweep("ropewrap%d" % k, [(px - 7.5, pf - 5, 58 - k * 2.6), (px - 4.5, pf - 9.6, 57.6 - k * 2.6), (px + 4.5, pf - 9.6, 56.6 - k * 2.6), (px + 7.5, pf - 5, 56.2 - k * 2.6)], (1.4, 1.4), rope_m, 5), .5 + .03 * k)
add(P.sweep("ropeend", [(px + 5, pf - 9, 50), (px + 7, pf - 6, 34), (px + 5, pf - 4, 16), (px + 7.5, pf - 3, 0), (px + 6, pf - 3, -12)], (1.6, 1.6), rope_m, 5), .5)
add(P.lathe("snap", [(-26, .8), (-24, 1.6), (-18, 1.9), (-13, 2.3), (-11, 1.6)], B.mat("gold", base=.5, ao=(3, .4), edge=(.6, .5), light=.3), 6, "Z", (px + 6, pf - 3, 0)))

# --- the pitchfork, leaning on the wall behind the bales
fkx = -256
ft = Vector((fkx, WY - 8, 34)); fb = Vector((fkx - 10, WY - 46, FZ))
add(P.sweep("Forkshaft", [fb, fb.lerp(ft, .5), ft], [(2, 2), (1.9, 1.9), (2.1, 2.1)], handle_m, 6), .5)
add(P.lathe("ferrule", [(-2, 2.8), (12, 2.4), (15, 1.2)], steel_m, 6, "Z", ft - Vector((0, 0, 6))), .55)
for k in (-1.5, -.5, .5, 1.5):
    d = Vector((k * 6.5, 0, 0)); q = 1 if abs(k) > 1 else .55
    add(P.sweep("tine%d" % (k * 10), [ft + Vector((0, 0, 6)), ft + d * .7 + Vector((0, -1.5, 11)), ft + d + Vector((0, -2.5, 20)), ft + d + Vector((0, 1, 44)), ft + d * .97 + Vector((0, 3, 50))], [(1.3, 1.3), (1.3, 1.3), (1.2, 1.2), (1, 1), (.3, .3)], steel_m, 5), .58)

# --- an apple and a carrot waiting on the window sill
sz = wz0 + .4
add(P.lathe("apple", [(0, 1.5), (.6, 3.2), (3, 4.6), (5.5, 4.8), (7.6, 3.6), (8, 1.8), (7.2, .4)], P.paint("red", size=8, scale=.2, base=.55, light=.3), 8, "Z", (wx1 - 10, WY - 13, sz), sharp=60), .5)
add(P.sweep("carrot", [(wx1 - 36, WY - 15, sz + 3), (wx1 - 30, WY - 15.4, sz + 3), (wx1 - 20, WY - 16.5, sz + 2), (wx1 - 16, WY - 17, sz + 1)], [(1.8, 1.8), (3.3, 3.1), (2.2, 2.1), (.5, .5)], P.paint("rust", size=6, scale=.2, base=.42, light=.25, edge=.1, ramp_colors=["#4a1f2a", "#8f3a24", "#cf5f22", "#f08a30", "#ffb458", "#ffdc94"]), 7), .5)
print("PROPS built %.1fs" % (time.time() - T0))

# =============================================================== the lantern (hangs from its own hook, which is its origin)

lan = []
hx, hy, hz = S["lantern"]["hook"]; lz = S["lantern"]["body_z"]
lm = B.mat("enamel", base=.46, ao=(5, .55), edge=(1.0, .5), light=.28, blotch=(.12, .18))
br = B.mat("gold", base=.45, ao=(4, .55), edge=(.8, .5), light=.3, blotch=(.12, .2))
ch = B.mat("wall_cool", base=.28, ao=(3, .4), edge=(.6, .5), light=.3)
c0 = (hx, hy, lz - 21)                                # the bottom of the tank
def l(ob, tone=.5): lan.append(B.tint(ob, tone)); return ob
l(P.lathe("Lantern", [(0, 9.5), (1.2, 11.4), (3, 11.4), (6.5, 11), (9, 8.5), (10, 5.5)], lm, 10, "Z", c0, sharp=28))
l(P.lathe("burner", [(9.5, 5.6), (11, 7.2), (12.4, 7.2), (13, 5.8)], br, 10, "Z", c0, sharp=28))
l(P.lathe("filler", [(6, 1.8), (10, 1.8), (10.6, 1.2)], br, 6, "Z", (hx - 7.5, hy - 4.2, lz - 21)))
l(P.lathe("chimney", [(31, 5.6), (32.4, 8.4), (34, 8.6), (35.4, 6), (38, 5.4), (39, 7.4), (40.4, 7), (43, 2.5)], lm, 10, "Z", c0, sharp=28))
for s in (-1, 1):
    l(P.sweep("tube%d" % s, [(hx + s * 8, hy, lz - 17), (hx + s * 13, hy, lz - 13.5), (hx + s * 13.8, hy, lz - 5), (hx + s * 13.4, hy, lz + 6), (hx + s * 11.5, hy, lz + 13), (hx + s * 6, hy, lz + 15)], (1.5, 1.7), lm, 6, up=(0, 1, 0)))
    l(P.sweep("wire%d" % s, [(hx + s * 4.6, hy - 6.2, lz - 8), (hx + s * 6, hy - 8.6, lz - 2), (hx + s * 5.6, hy - 8.4, lz + 3), (hx + s * 3.8, hy - 5.6, lz + 10)], (.42, .42), lm, 4))
bailp = [(hx + 13.2 * math.cos(a), hy, lz + 14 + 17 * math.sin(a)) for a in np.linspace(0, math.pi, 11)]
l(P.sweep("lbail", bailp, (.8, .8), ch, 5, up=(0, 1, 0)))
z = lz + 31.6
while z < hz - 3:                                      # the chain
    k = int(z * 10) % 2
    for a in range(1):
        pts = [(hx + (1.7 * math.cos(q) if len(lan) % 2 else 0), hy + (0 if len(lan) % 2 else 1.7 * math.cos(q)), z + 2.6 + 3.4 * math.sin(q)) for q in np.linspace(0, 2 * math.pi, 7)[:-1]]
        up = (0, 1, 0) if len(lan) % 2 else (1, 0, 0)
        l(P.loft("link%d" % len(lan), [P.ring(p, Vector(pts[(q + 1) % 6]) - Vector(pts[q - 1]), .75, .75, 4, up=up) for q, p in enumerate(pts)], ch, closed=True))
    z += 5.0
glass = P.lathe("Glass", [(12.6, 5.4), (15, 7.6), (19.5, 9.2), (24, 8.6), (28.5, 6.6), (31.6, 5.4)], ch, 12, "Z", c0, caps=(None, None))

# =============================================================== loose straw: flat stalks poking out of everything

bits_v, bits_f, bits_uv = [], [], []
sr2 = random.Random(21)
def stalk(p, d, length, width=1.5, tone=None):
    """One stalk from p toward d: a narrow kite, folded a little along its middle"""
    p, d = Vector(p), Vector(d).normalized()
    s = d.cross(Vector((0.05, 1, 0.1))).normalized() * width / 2       # its flat side faces the camera
    b = len(bits_v); droop = Vector((0, 0, -length * sr2.uniform(0.02, 0.16)))
    m = p + d * length * .55
    bits_v.extend([p - s, p + s, m + s, m - s, p + d * length + droop + s * .3, p + d * length + droop - s * .3])
    t = sr2.randrange(6) if tone is None else tone
    v = (t + .5) / 6
    bits_f.extend([(b, b + 1, b + 2, b + 3), (b + 3, b + 2, b + 4, b + 5)])
    bits_uv.extend([(.04, v), (.04, v), (.55, v), (.55, v), (.55, v), (.55, v), (.96, v), (.96, v)])
if True:
    for k, b in enumerate(bales):                      # clumps along the bales' edges
        th = math.radians(b["turn"]); at = Vector(b["at"])
        for c in range(17):
            u = sr2.uniform(-.5, .5) * L
            if sr2.random() < .5: base = Vector((u, -D / 2 + 1, H + sr2.uniform(-5, 1))); d0 = Vector((sr2.uniform(-1, 1), -.6, sr2.uniform(.1, .9)))
            elif sr2.random() < .5: base = Vector((sr2.choice([-1, 1]) * L / 2, sr2.uniform(-.5, .1) * D, sr2.uniform(.1, .95) * H)); d0 = Vector((math.copysign(1, base.x), -.4, sr2.uniform(-.4, .5)))
            else: base = Vector((u, -D / 2 - .5, sr2.uniform(.08, .8) * H)); d0 = Vector((sr2.uniform(-1, 1), -.45, sr2.uniform(-.6, .35)))
            for q in range(sr2.choice([2, 3, 3, 4])):
                pt = base + Vector((sr2.uniform(-3, 3), 0, sr2.uniform(-1.5, 1.5))); dd = d0 + Vector([sr2.uniform(-.45, .45) for _ in range(3)])
                rot = lambda w: Vector((w.x * math.cos(th) - w.y * math.sin(th), w.x * math.sin(th) + w.y * math.cos(th), w.z))
                stalk(rot(pt) + at, rot(dd), sr2.uniform(5, 13), sr2.uniform(1.0, 1.5))
    def tuft(x, y, n, reach, flat=.35):
        for q in range(n):
            a = sr2.uniform(0, 2 * math.pi)
            px2, py2 = x + sr2.gauss(0, reach), y + sr2.gauss(0, reach * .5)
            stalk((px2, py2, FZ + ground(px2, py2) + .2), (math.cos(a), math.sin(a) * .7 - .2, sr2.uniform(.05, flat * 2)), sr2.uniform(8, 17), sr2.uniform(1.0, 1.5))
    for x in range(-400, 420, 26):                     # heaped along the foot of the wall
        if not (wx0 < x < wx1): tuft(x + sr2.uniform(-9, 9), WY - 12, 5, 9, .5)
    for x, y, n in ((-290, 196, 9), (-235, 210, 9), (-175, 212, 8), (-190, 262, 7), (-95, 262, 9), (-130, 268, 7), (bx - 24, by - 12, 5), (bx + 24, by - 6, 5), (ax - 22, ay - 20, 8), (ax + 20, ay - 18, 7), (kx - 22, ky - 22, 9), (kx + 14, ky - 24, 7), (-205, 316, 8), (232, 316, 8),
                    (-60, 190, 5), (40, 230, 5), (-110, 170, 5), (255, 175, 6), (-280, 140, 6), (20, 300, 5), (75, 290, 5)):
        tuft(x, y, n, 9, .28)
    for x in (sfx0 + 22, sfx1 - 20): stalk((x, WY - 24, sfz + 2.4), (sr2.uniform(-1, 1), -.5, -.8), 12)
me = bpy.data.meshes.new("Straw")
me.from_pydata([tuple(v * P.CM) for v in bits_v], [], bits_f)
uvd = me.uv_layers.new(name="UVMap").data
for k, uv in enumerate(bits_uv): uvd[k].uv = uv
straw = bpy.data.objects.new("Straw", me); bpy.context.collection.objects.link(straw)

# =============================================================== paint and write

for o in props:
    if not o.name.startswith("rag"): B.drop_backs(o, 0.8)
straw.hide_render = True; glass.hide_render = True
def stage(n): print("== %s at %.1fs" % (n, time.time() - T0), flush=True)
jobs = []
if "room" in WANT:
    stage("room"); g = {"Room": room, "Side": side}; obs, m = B.finish(g, "barn_room", 1536, LIGHT, samples=4, margin=.004); g["Gaps"] = gaps; jobs.append((g, m, "barn_room"))
if "floor" in WANT:
    stage("floor"); g = {"Floor": [floor]}; obs, m = B.finish(g, "barn_floor", 1536, LIGHT, uv=False, samples=8, cm=FSIZE); jobs.append((g, m, "barn_floor"))
if "props" in WANT:
    stage("props"); g = {"Props": props}; obs, m = B.finish(g, "barn_props", 1024, LIGHT, samples=8, margin=.0075); jobs.append((g, m, "barn_props"))
if "lantern" in WANT:
    stage("lantern")
    for o in lan + [glass]: o.data.transform(B.Matrix.Translation((-hx * P.CM, -hy * P.CM, -hz * P.CM)))
    g = {"Lantern": lan}; obs, m = B.finish(g, "barn_lantern", 256, LIGHT, samples=16, margin=.01)
    g["Glass"] = [glass]; jobs.append((g, m, "barn_lantern"))
if "straw" in WANT:
    # its picture is just six stalk colours, each fading from shaded root to sunlit tip
    im = bpy.data.images.new("barn_straw_paint", 32, 24, alpha=False); a = np.ones((24, 32, 4), np.float32)
    rows = [("#9a6a35", "#d9ab50"), ("#a97a3c", "#efcf76"), ("#8a5f3a", "#c99b4b"), ("#b98a45", "#f8e6a4"), ("#a07a3e", "#dcc46c"), ("#b58440", "#f3d98a")]
    for r0, (c1, c2) in enumerate(rows):
        for c in range(32):
            q = c / 31; a[r0 * 4:r0 * 4 + 4, c, :3] = [x1 + (x2 - x1) * q for x1, x2 in zip([int(c1[i:i + 2], 16) / 255 for i in (1, 3, 5)], [int(c2[i:i + 2], 16) / 255 for i in (1, 3, 5)])]
    im.pixels.foreach_set(a.ravel()); im.update(); im.pack()
    m = bpy.data.materials.new("straw_bits"); m.use_nodes = True; m.use_backface_culling = False
    t = m.node_tree.nodes.new("ShaderNodeTexImage"); t.image = im
    m.node_tree.links.new(t.outputs[0], m.node_tree.nodes["Principled BSDF"].inputs["Base Color"])
    jobs.append(({"Straw": [straw]}, m, "barn_straw"))
straw.hide_render = False; glass.hide_render = False
for g, m, n in jobs:
    B.write(g, m, n)
if "view" in WANT:
    import view; view.paint(os.path.join(P.ROOT, "godot", "models", "barn_view.png"))
print("ALL DONE %.1fs" % (time.time() - T0))
