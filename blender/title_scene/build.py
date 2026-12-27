"""The title screen's picture: Hollis' Horse Farm, seen from the lane.

Builds the farm in Blender and photographs it as a stack of plain passes (which thing is where, how far away,
how the light falls at each time of day, how the lamps glow). pixels.py then colours those passes with small
palettes and turns them into real pixel art. Run both with build.sh, from anywhere.

Sizes in cm, Z up. The camera stands in the lane at the origin looking along +Y, eyes 3 m up, with a long lens.
Where things land in the 640 x 360 picture:  px = 320 + FPX * x / y     py = HORIZON + FPX * (EYE - z) / y
"""
import json
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.dont_write_bytecode = True
sys.path[:0] = [os.path.join(HERE, "..", "lib"), HERE]

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector

import handpaint as H
import horse

CM = 0.01
WORK = os.environ.get("TITLE_WORK", "/tmp/title_scene")
ONLY = os.environ.get("ONLY", "").split(",") if os.environ.get("ONLY") else None
W, HH, SS = 640, 360, 4             # the finished picture, and how many render pixels per finished pixel (each way)
FPX, HORIZON, EYE = 1000.0, 186.0, 300.0
# the way the light travels at each time of day (toward the picture = +y)
SUNS = {"day": (0.62, 0.62, -0.72), "night": (0.50, 0.55, -0.80), "dawn": (0.90, 0.42, -0.36), "dusk": (0.80, 0.60, -0.30)}
SOFT = {"day": 1.5, "night": 3.0, "dawn": 2.5, "dusk": 2.0}        # how soft the shadows' edges are, in degrees

groups = []                          # one number per thing, so the pixel artist can draw outlines between them


def place(name, obs, at=(0, 0, 0), yaw=0.0, scale=1.0):
    """Remember where each point sits on the thing itself (for planks and bricks), then put it in the scene"""
    m = Matrix.Translation(Vector(at) * CM) @ Matrix.Rotation(math.radians(yaw), 4, "Z") @ Matrix.Scale(scale, 4)
    groups.append(name)
    for o in obs:
        me = o.data
        co = np.empty(len(me.vertices) * 3, np.float32)
        me.vertices.foreach_get("co", co)
        me.attributes.new("lp", "FLOAT_VECTOR", "POINT").data.foreach_set("vector", co)
        me.transform(m)
        o.pass_index = len(groups)
    return m


def cut(ob, cutter):
    """Cut a hole"""
    md = ob.modifiers.new("cut", "BOOLEAN")
    md.operation = "DIFFERENCE"
    md.solver = "EXACT"
    md.object = cutter
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.modifier_apply(modifier="cut")
    bpy.data.objects.remove(cutter)


# ---------- the barn ----------

BW, BL, EAVE, KNEE, RIDGE = 840, 1120, 420, (300, 720), 900
BARN_AT, BARN_YAW = (790, 6000, 0), -30


def barn():
    o = []
    half = BW / 2
    gable = [(-half, 0), (half, 0), (half, EAVE), (KNEE[0], KNEE[1]), (0, RIDGE), (-KNEE[0], KNEE[1]), (-half, EAVE)]
    front = H.slab("front", gable, 16, "plank", at=(0, 8, 0))
    cut(front, H.box("c1", (300, 60, 300), "plank", at=(0, 8, 148)))
    cut(front, H.box("c2", (150, 60, 150), "plank", at=(0, 8, 580)))
    o.append(front)
    o.append(H.box("wall_r", (14, BL, EAVE), "side", at=(half - 7, BL / 2, EAVE / 2)))
    o.append(H.box("base_r", (14, BL + 8, 40), "stone", at=(half + 3, BL / 2, 20)))
    for s in (-1, 1):
        o.append(H.box("base%d" % s, (BW / 2 - 165, 16, 40), "stone", at=(s * (BW / 4 + 82), -4, 20)))
    # inside: plum boards, a straw floor, a loft above, bales and a post so the doorway isn't empty
    o.append(H.box("in_back", (BW - 30, 10, 440), "inner", at=(0, 640, 220)))
    o.append(H.box("in_l", (10, 620, 420), "inner", at=(-half + 22, 330, 210)))
    o.append(H.box("in_r", (10, 620, 420), "inner", at=(half - 24, 330, 210)))
    o.append(H.box("in_floor", (BW - 30, 640, 6), "strawfloor", at=(0, 325, 3)))
    o.append(H.box("in_loft", (BW - 30, 640, 14), "beam", at=(0, 325, 440)))
    o.append(H.box("in_loftback", (480, 10, 270), "inner", at=(0, 420, 600)))
    for x in (-88, 150):
        o.append(H.box("in_post%d" % x, (26, 26, 430), "beam", at=(x, 420, 215)))
    o.append(H.box("in_rail", (238, 14, 22), "beam", at=(31, 414, 120)))
    for i, (x, y, z) in enumerate([(-215, 300, 40), (-75, 310, 40), (-150, 310, 112)]):
        o.append(H.box("in_bale%d" % i, (130, 80, 72), "bale", at=(x, y, z), rot=(0, 0, 8 * i), bevel=8))
    o.append(H.blob("loft_hay", 1, "bale", at=(0, 90, 500), stretch=(105, 60, 72), sub=2, rough=0.12, seed=3))
    # corner boards and trim, all white
    for s in (-1, 1):
        o.append(H.box("corner%d" % s, (26, 10, EAVE), "trim", at=(s * (half - 12), -5, EAVE / 2 + 10)))
    o.append(H.box("corner_side", (10, 26, EAVE), "trim", at=(half + 4, 12, EAVE / 2 + 10)))
    o.append(H.box("corner_back", (10, 26, EAVE), "trim", at=(half + 4, BL - 14, EAVE / 2 + 10)))
    o.append(H.box("belt", (BW - 50, 10, 20), "trim", at=(0, -5, EAVE + 34)))
    # doorway
    o.append(H.box("door_top", (352, 16, 28), "trim", at=(0, -8, 312)))
    for s in (-1, 1):
        o.append(H.box("jamb%d" % s, (24, 14, 304), "trim", at=(s * 160, -7, 152)))
    # the two leaves, swung right back on the wall, each with a white frame and a big X
    for s in (-1, 1):
        c, w, h = s * 245, 150, 284
        o.append(H.box("leaf%d" % s, (w, 10, h), "doorleaf", at=(c, -16, h / 2 + 12)))
        for a, dims in (((c, -23, 24), (w, 7, 20)), ((c, -23, h + 4), (w, 7, 20)), ((c, -23, h / 2 + 12), (w, 7, 18)),
                        ((c - w / 2 + 10, -23, h / 2 + 12), (20, 7, h)), ((c + w / 2 - 10, -23, h / 2 + 12), (20, 7, h))):
            o.append(H.box("fr", dims, "trim", at=a))
        for zc in (h * 0.25 + 14, h * 0.75 + 10):
            q = math.degrees(math.atan2(h / 2 - 20, w - 20))
            o.append(H.box("x", (math.hypot(h / 2 - 20, w - 20), 6, 15), "trim", at=(c, -22, zc), rot=(0, q * (1 if zc > h / 2 else -1) * s, 0)))
    # hayloft door: frame, and the hoist beam over it with its rope and hook
    for a, dims in (((0, -6, 496), (200, 12, 22)), ((0, -6, 664), (200, 12, 22)), ((-86, -6, 580), (22, 12, 170)), ((86, -6, 580), (22, 12, 170))):
        o.append(H.box("loftframe", dims, "trim", at=a))
    o.append(H.box("hoist", (30, 190, 34), "beam", at=(0, -80, 770), bevel=4))
    o.append(H.lathe("pulley", [(20, -8), (20, 8)], "iron", n=10, at=(0, -150, 738), rot=(0, 90, 0)))
    o.append(H.box("rope", (9, 9, 110), "rope", at=(0, -168, 680)))
    o.append(H.box("hook", (24, 10, 20), "iron", at=(4, -168, 620)))
    # (the horseshoe over the door and the two lanterns' glass are too small to model: pixels.py draws them)
    # roof: two slopes a side, deep overhang, white barge boards
    ov, t = 55, 22
    outer = [(-half - ov, EAVE - 62), (-KNEE[0] - 16, KNEE[1] + 22), (0, RIDGE + 30), (KNEE[0] + 16, KNEE[1] + 22), (half + ov, EAVE - 62)]
    inner = [(half + ov - 26, EAVE - 72), (KNEE[0] + 2, KNEE[1] + 2), (0, RIDGE + 4), (-KNEE[0] - 2, KNEE[1] + 2), (-half - ov + 26, EAVE - 72)]
    o.append(H.slab("roof", outer + inner, BL + 100, "roof", at=(0, BL / 2, 0)))
    big = [(x * 1.012, z + 5) for x, z in outer] + [(x * 0.985, z - 13) for x, z in inner]
    o.append(H.slab("barge", big, 14, "trim", at=(0, -56, 0)))
    o.append(H.box("ridgecap", (34, BL + 96, 16), "roofcap", at=(0, BL / 2, RIDGE + 32)))
    # cupola and weathervane
    cy = 420
    o.append(H.box("cup", (120, 120, 120), "trim", at=(0, cy, RIDGE + 70)))
    for a, dims in (((0, cy - 61, RIDGE + 78), (74, 6, 74)), ((61, cy, RIDGE + 78), (6, 74, 74))):
        o.append(H.box("louvre", dims, "louvre", at=a))
    o.append(H.lathe("cuproof", [(112, 0), (100, 12), (8, 88)], "roof2", n=4, at=(0, cy, RIDGE + 128), turn=45))
    o.append(H.box("vanepole", (10, 10, 110), "iron", at=(0, cy, RIDGE + 250)))
    # the weathervane: an arrow with a strutting rooster on top, turned to face us
    o.append(H.box("vanearrow", (150, 8, 12), "iron", at=(0, cy, RIDGE + 252), rot=(0, 0, -BARN_YAW)))
    o.append(H.slab("vanetip", [(-104, 0), (-66, 24), (-66, -24)], 8, "iron", at=(0, cy, RIDGE + 252), rot=(0, 0, -BARN_YAW)))
    cock = [(-10, 0), (10, 0), (12, 14), (34, 26), (44, 46), (66, 62), (62, 92), (40, 96), (26, 74), (12, 58), (-12, 62), (-20, 84), (-22, 100),
            (-34, 108), (-46, 98), (-60, 88), (-46, 82), (-44, 50), (-34, 26), (-12, 14)]
    o.append(H.slab("vanecock", cock, 8, "iron", at=(0, cy, RIDGE + 262), rot=(0, 0, -BARN_YAW)))
    # windows along the side
    for y in (240, 560, 880):
        o.append(H.box("pane", (8, 110, 110), "glass", at=(half + 1, y, 250)))
        for a, dims in (((half + 5, y, 308), (12, 142, 18)), ((half + 5, y, 192), (12, 150, 18)), ((half + 5, y - 62, 250), (12, 18, 120)),
                        ((half + 5, y + 62, 250), (12, 18, 120)), ((half + 5, y, 250), (9, 12, 110))):
            o.append(H.box("winframe", dims, "trim", at=a))
    # lantern on an iron arm at the left corner
    lx, lz = -346, 290
    o.append(H.box("arm", (12, 60, 10), "iron", at=(lx, -30, lz + 52)))
    o.append(H.lathe("lamp_base", [(22, 0), (24, 6), (17, 14)], "teal", n=8, at=(lx, -52, lz - 40)))
    o.append(H.lathe("lamp_glass", [(17, 0), (22, 16), (22, 30), (16, 44)], "flame", n=8, at=(lx, -52, lz - 26)))
    o.append(H.lathe("lamp_top", [(25, 0), (22, 8), (10, 22), (6, 32)], "teal", n=8, at=(lx, -52, lz + 16)))
    return o


def lamp(at, energy, size=0.2, colour=(1, 1, 1)):
    d = bpy.data.lights.new("lamp", "POINT")
    d.energy, d.shadow_soft_size, d.color = energy, size, colour
    ob = bpy.data.objects.new("lamp", d)
    ob.location = at
    bpy.context.collection.objects.link(ob)
    ob["lamp"] = 1
    return ob


# ---------- the land ----------

def smooth(a, b, t):
    t = np.clip((t - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def ground_z(x, y):
    """Height of the near meadow (cm): level round the barn, a gentle swell in the pasture on the left"""
    x, y = np.asarray(x, float), np.asarray(y, float)
    left = smooth(-200, -1600, x) * smooth(3600, 6200, y)
    return 70 * left * np.sin(x / 1100.0 + 1.0) + 5 * np.sin(x / 310.0) * np.sin(y / 420.0)


def land():
    rows = [1450 * (1.0 / (1 - t * 0.892)) for t in np.linspace(0, 1, 150)]
    us = np.linspace(-0.42, 0.42, 130)
    bm = bmesh.new()
    vs = []
    for y in rows:
        zs = ground_z(us * y, np.full(len(us), y))
        vs.append([bm.verts.new((u * y, y, z)) for u, z in zip(us, zs)])
    for a, b in zip(vs, vs[1:]):
        for k in range(len(us) - 1):
            bm.faces.new((a[k], a[k + 1], b[k + 1], b[k]))
    return [H._finish(bm, "meadow", "meadow", faces_out=False)]


# the hills behind, near to far: (tag, how far, how deep, skyline as (px, py) in the picture)
HILLS = {
    "hill1": (10000, 3500, [(-60, 199), (60, 204), (170, 213), (260, 214), (330, 208), (420, 203), (520, 207), (600, 206), (700, 196)]),
    "hill2": (17000, 5000, [(-60, 193), (40, 193), (130, 188), (230, 183), (320, 189), (400, 194), (500, 188), (600, 180), (700, 176)]),
    "hill3": (30000, 8000, [(-60, 166), (30, 169), (120, 177), (210, 178), (300, 170), (380, 168), (470, 175), (560, 168), (700, 162)]),
    "blue1": (60000, 7000, [(-60, 156), (60, 162), (160, 160), (250, 153), (330, 150), (420, 158), (520, 148), (620, 154), (700, 158)]),
    "blue2": (90000, 9000, [(-60, 146), (40, 143), (120, 148), (210, 141), (290, 132), (350, 136), (450, 140), (560, 126), (640, 134), (700, 138)]),
}


LOW = {"hill1": -100, "hill2": -500, "hill3": -900, "blue1": -900, "blue2": -900}      # how deep each one starts, so no sky peeps under it


def hill(tag):
    """A rounded bank whose skyline is drawn in the picture"""
    y, depth, tops = HILLS[tag]
    xs = np.linspace(-60, 700, 150)
    py = np.interp(xs, [t[0] for t in tops], [t[1] for t in tops])
    k = np.exp(-np.linspace(-2, 2, 25) ** 2)
    py = np.convolve(np.pad(py, 12, mode="edge"), k / k.sum(), "valid")
    bm = bmesh.new()
    vs = []
    low = LOW[tag]
    for t in np.linspace(0, 1, 14):
        yy = y + depth * t
        row = []
        for px, p in zip(xs, py):
            top = EYE + (HORIZON - p) * (y + depth) / FPX
            row.append(bm.verts.new(((px - 320) / FPX * yy, yy, low + (top - low) * math.sin(t * math.pi / 2) ** 0.8)))
        vs.append(row)
    for a, b in zip(vs, vs[1:]):
        for i in range(len(xs) - 1):
            bm.faces.new((a[i], a[i + 1], b[i + 1], b[i]))
    return [H._finish(bm, tag, tag, faces_out=False)]


def on_hill(tag, px, t=0.9):
    """A spot on a hill: px across the picture, t = how far up the bank (1 = the skyline)"""
    y, depth, tops = HILLS[tag]
    yy = y + depth * t
    p = np.interp(px, [q[0] for q in tops], [q[1] for q in tops])
    top = EYE + (HORIZON - p) * (y + depth) / FPX
    return ((px - 320) / FPX * yy, yy, float(LOW[tag] + (top - LOW[tag]) * math.sin(t * math.pi / 2) ** 0.8))


def tree(seed, r, trunk=0.9):
    """A round, clumpy tree: a few big leaf balls on a short trunk"""
    rng = np.random.RandomState(seed)
    h = r * trunk
    o = [H.limb("trunk", [(0, 0, -30), (0, 0, h * 0.6), (r * 0.06, 0, h * 1.35)], [(r * 0.17,) * 2, (r * 0.12,) * 2, (r * 0.09,) * 2], "trunk", n=7)]
    c = h + r * 0.75
    o.append(H.blob("crown", r * 0.80, "leaf", at=(0, 0, c), sub=3, flat=False, stretch=(1, 1, 0.95)))
    for k in range(9):
        a = 2 * math.pi * k / 9 + rng.rand() * 0.5
        up = rng.uniform(-0.35, 0.60)
        rr = math.sqrt(max(0.1, 1 - up * up)) * 0.62
        o.append(H.blob("clump%d" % k, r * rng.uniform(0.36, 0.50), "leaf", flat=False, sub=2,
                        at=(math.cos(a) * r * rr, math.sin(a) * r * rr, c + up * r * 0.95)))
    return o


def ground_at(px, y):
    x = (px - 320) / FPX * y
    return (x, y, float(ground_z(x, y)))


def fence(path, tag="fence"):
    """Posts and three rails along a path of (x, y) points"""
    P_ = [Vector((x, y, 0)) for x, y in path]
    posts = [P_[0]]
    for a, b in zip(P_, P_[1:]):
        n = max(1, round((b - a).length / 260))
        posts += [a.lerp(b, (k + 1) / n) for k in range(n)]
    o = []
    for i, p in enumerate(posts):
        z = float(ground_z(p.x, p.y))
        q = posts[min(i + 1, len(posts) - 1)] - posts[max(i - 1, 0)]
        yaw = math.degrees(math.atan2(q.y, q.x))
        o.append(H.box("post", (20, 20, 176), tag, at=(p.x, p.y, z + 62), rot=(0, 0, yaw), bevel=2))
        o.append(H.lathe("cap", [(16, 0), (3, 12)], tag, n=4, at=(p.x, p.y, z + 150), rot=(0, 0, yaw), turn=45))
        if i:
            a = posts[i - 1]
            za = float(ground_z(a.x, a.y))
            d = p - a
            for h in (42, 84, 126):
                o.append(H.box("rail", (d.length, 7, 17), tag, at=((a.x + p.x) / 2, (a.y + p.y) / 2 - 10, (z + za) / 2 + h),
                               rot=(0, -math.degrees(math.atan2(z - za, d.length)), math.degrees(math.atan2(d.y, d.x)))))
    return o


def silo():
    r = 175
    o = [H.lathe("silo", [(r, 0), (r, 960)], "silo", n=20)]
    for z in (180, 360, 540, 720, 900):
        o.append(H.lathe("hoop", [(r + 5, z - 8), (r + 5, z + 8)], "silohoop", n=20))
    o.append(H.lathe("dome", [(r + 14, 955), (r + 14, 975), (r * 0.88, 1055), (r * 0.55, 1120), (12, 1146)], "dome", n=20))
    return o


def windmill():
    o = []
    top = 1180
    for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
        o.append(H.limb("leg", [(sx * 120, sy * 120, 0), (sx * 16, sy * 16, top)], (9, 9), "mill", n=4))
    for z0, z1 in ((0, 300), (300, 580), (580, 840), (840, 1060)):
        w0, w1 = 120 - 104 * z0 / top, 120 - 104 * z1 / top
        o.append(H.limb("br", [(-w0, -w0, z0), (w1, -w1, z1)], (6, 6), "mill", n=4))
        o.append(H.limb("br", [(w0, -w0, z0), (-w1, -w1, z1)], (6, 6), "mill", n=4))
        o.append(H.limb("bar", [(-w1, -w1, z1), (w1, -w1, z1)], (6, 6), "mill", n=4))
    hub = Vector((0, -60, top + 30))
    for k in range(12):
        a = 2 * math.pi * k / 12
        d, s = Vector((math.cos(a), 0, math.sin(a))), Vector((-math.sin(a), 0.0, math.cos(a)))
        q = [hub + d * 40 - s * 9, hub + d * 172 - s * 34, hub + d * 172 + s * 34, hub + d * 40 + s * 9]
        bm = bmesh.new()
        vs = [bm.verts.new(p) for p in q]
        bm.faces.new(vs)
        o.append(H._finish(bm, "blade", "vane", faces_out=False))
    o.append(H.blob("hub", 26, "vane", at=tuple(hub), sub=2, flat=False))
    o.append(H.box("tailarm", (190, 8, 10), "mill", at=(110, 0, top + 30)))
    o.append(H.slab("tail", [(170, top - 22), (270, top - 52), (270, top + 112), (170, top + 82)], 6, "red"))
    return o


def props(M):
    """Hay bales by the door, a water trough, a bucket"""
    def on_barn(x, y):
        p = M @ Vector((x * CM, y * CM, 0))
        return (p.x / CM, p.y / CM, 0)
    a = on_barn(330, -150)
    b = [H.box("b0", (150, 84, 76), "bale", at=(-20, 0, 38), rot=(0, 0, -4), bevel=9), H.box("b1", (150, 84, 76), "bale", at=(142, 14, 38), rot=(0, 0, 6), bevel=9),
         H.box("b2", (150, 84, 76), "bale", at=(56, 4, 113), rot=(0, 0, 3), bevel=9)]
    place("bales", b, a, BARN_YAW + 6)
    t = [H.box("tr", (240, 90, 62), "trough", at=(0, 0, 50), taper=(1.08, 1.15), bevel=4), H.box("water", (226, 76, 6), "water", at=(0, 0, 80))]
    for s in (-1, 1):
        t.append(H.box("band", (14, 104, 70), "iron", at=(s * 78, 0, 49)))
        t.append(H.box("foot", (22, 96, 22), "trough", at=(s * 96, 0, 10)))
    place("trough", t, ((566 - 320) / FPX * 4100, 4100, 0), -14)
    place("bucket", [H.lathe("bucket", [(20, 0), (27, 46), (29, 48), (24, 47), (23, 40)], "teal", n=12), H.lathe("bw", [(23, 38), (22, 39)], "water", n=12)],
          ((527 - 320) / FPX * 3900, 3900, 0), 0, 1.15)


def spot(m, p):
    """Where a named point lands in the finished picture"""
    q = m @ (Vector(p) * CM) / CM
    return [320 + FPX * q.x / q.y, HORIZON + FPX * (EYE - q.z) / q.y, q.y]


def scene():
    spots = {}
    place("land", land())
    for h in HILLS:
        place(h, hill(h))
    M = place("barn", barn(), BARN_AT, BARN_YAW)
    spots["lantern"] = spot(M, (-346, -52, 290))
    spots["horseshoe"] = spot(M, (0, -8, 383))
    spots["door"] = spot(M, (0, 0, 0))
    spots["inside"] = spot(M, (-30, 150, 250))
    spots["vane"] = spot(M, (0, 420, RIDGE + 300))
    lamp(M @ Vector((-0.5, 2.3, 3.4)), 900, 0.3)["part"] = "door"
    lamp(M @ Vector((0.2, 2.0, 7.0)), 260, 0.3)["part"] = "door"
    lamp(M @ Vector((-3.46, -1.0, 2.9)), 150, 0.15)["part"] = "lantern"
    lamp(M @ Vector((0.0, -1.2, 1.7)), 330, 0.8)["part"] = "door"
    props(M)
    place("silo", silo(), ((392 - 320) / FPX * 7700, 7700, 0))
    place("mill", windmill(), on_hill("hill1", 322, 0.72), 14)
    h, sp = horse.build()
    HM = place("horse", h, ((353 - 320) / FPX * 2250, 2250, 0), 20)
    for k, p in sp.items():
        spots[k] = spot(HM, p)
    place("fence", fence([(-1500, 3150), (330, 5980)]))
    n = 0
    for where, px, t, r, seed in (("near", 606, 7900, 330, 1), ("near", 570, 9300, 290, 2), ("hill1", 632, 0.9, 340, 15), ("hill1", 24, 0.9, 330, 9),
                                  ("hill1", 2, 0.7, 300, 10), ("hill1", 366, 0.95, 230, 6), ("hill2", 128, 0.95, 270, 11), ("hill2", 146, 0.85, 230, 12),
                                  ("hill2", 270, 0.95, 300, 7), ("hill2", 254, 0.9, 220, 8), ("hill3", 60, 0.95, 330, 13), ("hill3", 196, 0.95, 280, 14),
                                  ("hill3", 208, 0.9, 330, 16), ("hill3", 340, 0.95, 330, 17), ("hill3", 88, 0.9, 260, 18)):
        n += 1
        place("tree%d" % n, tree(seed, r), ground_at(px, t) if where == "near" else on_hill(where, px, t), seed * 40)
    # a hedge line and bushes at the barn's foot
    for i, (px, y, r) in enumerate(((602, 6350, 95), (624, 6200, 120), (586, 6600, 70), (368, 7000, 70))):
        g = ground_at(px, y)
        place("bush%d" % i, [H.blob("bush", r, "leaf", at=(0, 0, r * 0.45), stretch=(1.15, 1, 0.85), sub=2, flat=False),
                             H.blob("bush_b", r * 0.7, "leaf", at=(r * 0.8, -r * 0.3, r * 0.3), sub=2, flat=False)], g)
    return spots


# ---------- the camera and the passes ----------

def camera():
    sc = bpy.context.scene
    c = bpy.data.cameras.new("cam")
    ob = bpy.data.objects.new("cam", c)
    bpy.context.collection.objects.link(ob)
    ob.location = (0, 0, EYE * CM)
    ob.rotation_euler = (math.radians(90), 0, 0)
    c.sensor_width = 36
    c.lens = 36 * FPX / W
    c.shift_y = (HORIZON - HH / 2) / W          # look level, slide the picture: upright things stay upright
    c.clip_end = 3000
    sc.camera = ob
    sc.render.resolution_x, sc.render.resolution_y, sc.render.resolution_percentage = W * SS, HH * SS, 100
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.use_denoising = False
    sc.cycles.use_adaptive_sampling = False
    sc.cycles.pixel_filter_type = "BOX"
    sc.cycles.filter_width = 0.01
    sc.cycles.max_bounces = 2
    sc.cycles.diffuse_bounces = 1
    sc.render.film_transparent = True
    sc.render.image_settings.file_format = "OPEN_EXR"
    sc.render.image_settings.color_mode = "RGBA"
    sc.render.image_settings.color_depth = "32"
    w = bpy.data.worlds.new("w")
    w.use_nodes = True
    sc.world = w


def glow(what):
    """A material that glows with a number instead of a colour: what the thing is, or where on it we are"""
    m = bpy.data.materials.new("pass_" + what)
    m.use_nodes = True
    nt = m.node_tree
    nt.nodes.clear()
    em, out = nt.nodes.new("ShaderNodeEmission"), nt.nodes.new("ShaderNodeOutputMaterial")
    nt.links.new(em.outputs[0], out.inputs[0])
    if what == "id":
        tag, info, cam, mix = (nt.nodes.new(k) for k in ("ShaderNodeAttribute", "ShaderNodeObjectInfo", "ShaderNodeCameraData", "ShaderNodeCombineXYZ"))
        tag.attribute_name = "tag"
        nt.links.new(tag.outputs["Fac"], mix.inputs[0])
        nt.links.new(info.outputs["Object Index"], mix.inputs[1])
        nt.links.new(cam.outputs["View Z Depth"], mix.inputs[2])
        nt.links.new(mix.outputs[0], em.inputs[0])
    elif what == "lp":
        a = nt.nodes.new("ShaderNodeAttribute")
        a.attribute_name = "lp"
        nt.links.new(a.outputs["Vector"], em.inputs[0])
    else:
        g = nt.nodes.new("ShaderNodeNewGeometry")
        nt.links.new(g.outputs["Normal"], em.inputs[0])
    return m


def shoot(name, override, samples, keep):
    sc = bpy.context.scene
    bpy.context.view_layer.material_override = override
    sc.cycles.samples = samples
    path = os.path.join(WORK, name + ".exr")
    sc.render.filepath = path
    bpy.ops.render.render(write_still=True)
    im = bpy.data.images.load(path)
    im.colorspace_settings.name = "Non-Color"
    a = np.empty(im.size[0] * im.size[1] * 4, np.float32)
    im.pixels.foreach_get(a)
    a = a.reshape(im.size[1], im.size[0], 4)[::-1]
    np.save(os.path.join(WORK, name + ".npy"), a[..., keep].astype(np.float32 if name == "id" else np.float16))
    bpy.data.images.remove(im)
    os.remove(path)
    print("PASS", name)


def main():
    os.makedirs(WORK, exist_ok=True)
    H.reset()
    spots = scene()
    camera()
    sc = bpy.context.scene
    bg = sc.world.node_tree.nodes["Background"]
    bg.inputs[0].default_value = (1, 1, 1, 1)
    white = bpy.data.materials.new("white")
    white.use_nodes = True
    white.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.8, 0.8, 0.8, 1)
    white.node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = 1.0
    white.node_tree.nodes["Principled BSDF"].inputs["Specular IOR Level"].default_value = 0.0
    lamps = [o for o in bpy.data.objects if o.get("lamp")]
    want = lambda n: ONLY is None or n in ONLY
    for o in lamps:
        o.hide_render = True
    bg.inputs[1].default_value = 0.0
    if want("id"):
        shoot("id", glow("id"), 1, [0, 1, 2, 3])
        shoot("lp", glow("lp"), 1, [0, 1, 2])
        shoot("nor", glow("nor"), 1, [0, 1, 2])
    if want("sky"):
        bg.inputs[1].default_value = 1.0
        shoot("sky", white, 10, [0])
        bg.inputs[1].default_value = 0.0
    sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
    bpy.context.collection.objects.link(sun)
    sun.data.energy = 3.927                       # full light on a white thing facing the sun reads 1.0
    sc.cycles.max_bounces = 0
    sc.cycles.diffuse_bounces = 0
    for t, d in SUNS.items():
        if want("sun"):
            sun.rotation_euler = Vector(d).to_track_quat("-Z", "Y").to_euler()
            sun.data.angle = math.radians(SOFT[t])
            shoot("sun_" + t, white, 4, [0])
    sun.hide_render = True
    sc.cycles.max_bounces = 2
    sc.cycles.diffuse_bounces = 1
    for part in ("door", "lantern"):
        if want("lamp"):
            for o in lamps:
                o.hide_render = o["part"] != part
            shoot("lamp_" + part, white, 10, [0])
    json.dump({"tags": H._tags, "groups": groups, "spots": spots, "suns": SUNS}, open(os.path.join(WORK, "info.json"), "w"), indent=1)
    print("DONE")


main()
