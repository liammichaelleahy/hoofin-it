"""The hoof nippers (trim tier 1, the starter trimming tool), built from parts.json's sizes.

Run from the project folder:
    /Applications/Blender.app/Contents/MacOS/Blender -b --factory-startup --python blender/nippers/build.py

Writes godot/models/nippers.glb (for the game, closed) and blender/nippers/preview.png (side, top,
bottom, front, close-ups of the jaws, the jaws opened 0.16 radians, and a three-quarter view), and
prints each part's measured size in cm, the joints check, a clash check (closed and opened: how far
any part of one half sinks into the other half) and how the halves' opening axis came out in the
exported file.

Which way it faces (Blender, Z up): the origin is the middle of the closed jaws' cutting edge, at
the front of the loop, on the seam where the two jaw tips meet, halfway up the jaw's depth. The
handles run back along +Y. The tool lies flat: the halves open and close in the X-Y plane, so the
view from +Z shows the loop with its hole. Z is the pivot bolt's axis and the jaw's depth.

The halves move: half_a and half_b are empties with their origins on the bolt's axis (0, 4.5, 0),
and their parts are their children. half_a opens by a positive turn about its local Z, half_b by a
negative one. In the exported file (glTF and Godot are Y up) that local axis is Y.

half_b is half_a turned half a turn about the Y axis (mirrored in X and in Z), so the two are built
by the same code.
"""
import json
import math
import os
import re
import struct

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
OUT_GLB = os.path.join(ROOT, "godot", "models", "nippers.glb")
OUT_PNG = os.path.join(HERE, "preview.png")
PARTS = json.load(open(os.path.join(HERE, "parts.json")))
CM = 0.01  # sizes below are in cm, Blender works in metres

# ---------- the sizes (parts.json) ----------
# the loop seen from above: two rounded ovals ("superellipses": the bigger the roundness number,
# the squarer the corners). (half wide, half long, roundness in front, centre Y, roundness behind)
OUTLINE = (2.2, 1.9, 3.0, 1.9, 2.2)    # 4.4 wide, Y 0 to 3.8; the back half narrows into the boss
HOLE = (1.35, 0.9, 2.5, 1.7, 2.5)      # 2.7 wide, Y 0.8 to 2.6 (parts.json had 2.4 x 1.5; the critic)
DEEP = 3.5                         # the bite, along Z
TAPER_Y0 = 2.6                     # behind the hole the jaw comes down into the boss layer ...
TOP_Y1, TOP_Z1 = 3.6, 0.8          # ... its top from 1.75 to 0.8 by Y 3.6
BOT_Y1 = 3.3                       # ... its bottom from -1.75 to 0 by Y 3.3 (parts.json: 3.6; see below)
FRONT_STATIONS = 8                 # cross-sections round the front corner of the loop
PIVOT_Y = 4.5
BOSS_R, BOSS_T, BOSS_SIDES = 1.2, 0.8, 16
TIP_LONG, TIP_SEAM = 0.6, 0.45     # the bright tip: 0.6 along the front, 0.45 thick at the seam
                                   # (parts.json had 0.15: the loop read as open at the front)
ARM_W, ARM_T, ARM_ROUND = 1.3, 0.8, 0.15
ARM_ROOT_W, ARM_ROOT_TO = 1.8, 8.5   # the forged root: 1.8 wide at the boss's back, down to 1.3 by Y 8.5
ARM_START_W = 1.2                  # ... and narrower at its hidden start, so it stays inside the boss
ARM_START = 5.0                    # the arm starts inside the boss (its back edge is at Y 5.7)
# the arm's centre line seen from above: (y, x, slope dx/dy) for half_a, a smooth curve through them
ARM_KNOTS = [(5.7, 0.0, -0.4), (7.5, -0.9, -0.15), (11.0, -1.2, -0.08), (20.0, -2.05, -0.047)]
ARM_DOWN_BY = 7.5                  # centred on Z 0 by here
ARM_CLEAR = 0.04                   # the arms only step into each other's layer once this far apart (X)
GRIP_Y0, GRIP_LEN, GRIP_END = 19.0, 17.0, 1.5
GRIP_W, GRIP_T = 1.8, 1.3
GRIP_X0, GRIP_X1 = -2.0, -2.8      # half_a's grip centre at its start and its end
GRIP_SIDES = 10
STEEL_SMOOTH = 30                  # steel: edges sharper than this stay crisp (flat faces light evenly)
SHAFT_R, HEAD_R, HEAD_TALL, HEAD_DOME = 0.35, 0.7, 0.3, 0.1
TAIL_R, TAIL_TALL = 0.55, 0.25
BOLT_SIDES, SHAFT_SIDES = 16, 8    # the shaft is hidden inside the bosses, so it gets fewer sides
OPEN = 0.16                        # the game's spring-open, radians

PIVOT = Vector((0, PIVOT_Y, 0))
HALF_B = Matrix.Rotation(math.pi, 4, "Y")    # half_b is half_a turned half a turn about Y

# ---------- helpers (from blender/hoof_grinder/build.py) ----------


def srgb(hex_):
    """'#9b5b34' -> a linear colour for Blender"""
    h = hex_.lstrip("#")
    c = [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return [(x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4) for x in c] + [1.0]


def material(name, hex_, rough, metal=0.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    p = m.node_tree.nodes["Principled BSDF"]
    p.inputs["Base Color"].default_value = srgb(hex_)
    p.inputs["Roughness"].default_value = rough
    p.inputs["Metallic"].default_value = metal
    return m


def finish(bm, name, mat, smooth_deg=50, merge=True):
    """Turn a bmesh into a smooth-shaded object with one material"""
    if merge:
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-7)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    me.shade_smooth()
    me.set_sharp_from_angle(angle=math.radians(smooth_deg))
    me.materials.append(mat)
    ob = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(ob)
    return ob


def v(x, y, z):
    return Vector((x, y, z)) * CM


def bridge(bm, rings, closed=True):
    """Join rings of vertices (all the same length) with quads"""
    for a, b in zip(rings, rings[1:]):
        n = len(a)
        for k in range(n if closed else n - 1):
            bm.faces.new([a[k], a[(k + 1) % n], b[(k + 1) % n], b[k]])


def lathe_into(bm, profile, centre, axis, sides, start=0.0):
    """Spin a profile [(along, radius), ...] (cm) around a line through centre along axis. A radius
    of 0 is a single point (a closed end)."""
    axis = Vector(axis).normalized()
    u = Vector((1, 0, 0)) if abs(axis.x) < 0.9 else Vector((0, 1, 0))
    u = (u - axis * u.dot(axis)).normalized()
    w = axis.cross(u)
    rings = []
    for along, r in profile:
        c = Vector(centre) + axis * along
        if r == 0:
            rings.append(bm.verts.new(c * CM))
            continue
        rings.append([bm.verts.new((c + (u * math.cos(a) + w * math.sin(a)) * r) * CM)
                      for a in (start + 2 * math.pi * k / sides for k in range(sides))])
    for a, b in zip(rings, rings[1:]):
        if isinstance(a, list) and isinstance(b, list):
            bridge(bm, [a, b])
        else:
            ring, tip = (b, a) if not isinstance(a, list) else (a, b)
            for k in range(sides):
                bm.faces.new([ring[k], ring[(k + 1) % sides], tip])
    return rings


def sweep(bm, rings):
    """A closed tube through rings of points (cm): quads between rings, a flat face at each end"""
    vr = [[bm.verts.new(v(*p)) for p in ring] for ring in rings]
    bridge(bm, vr)
    bm.faces.new(vr[0])
    bm.faces.new(list(reversed(vr[-1])))


# ---------- the shapes, for half_a (half_b is the same turned over) ----------


def se_x(y, shape):
    """The oval's half width at y (0 outside it)"""
    a, b, n, c, nb = shape
    n = nb if y > c else n
    t = abs((y - c) / b)
    return 0.0 if t >= 1 else a * (1 - t ** n) ** (1 / n)


def se_front_y(x, shape):
    """The oval's front edge (the smaller y) at x"""
    a, b, n, c, nb = shape
    return c - b * (1 - abs(x / a) ** n) ** (1 / n)


def se_point(psi, shape):
    """A point round the oval: psi 0 is the front middle, pi/2 the +X side, pi the back middle"""
    a, b, n, c, nb = shape
    s, co = math.sin(psi), math.cos(psi)
    n = nb if co < 0 else n
    return (a * abs(s) ** (2 / n) * (1 if s >= 0 else -1), c - b * abs(co) ** (2 / n) * (1 if co >= 0 else -1))


def ray_hit(origin, d, shape):
    """Where a ray from inside the oval crosses its edge"""
    a, b, n, c, nb = shape
    lo, hi = 0.0, 10.0
    for _ in range(60):
        t = (lo + hi) / 2
        x, y = origin[0] + d[0] * t, origin[1] + d[1] * t
        m = nb if y > c else n
        if abs(x / a) ** m + abs((y - c) / b) ** m < 1:
            lo = t
        else:
            hi = t
    return (origin[0] + d[0] * lo, origin[1] + d[1] * lo)


def top_z(y):
    if y <= TAPER_Y0:
        return DEEP / 2
    if y >= TOP_Y1:
        return TOP_Z1
    return DEEP / 2 + (TOP_Z1 - DEEP / 2) * (y - TAPER_Y0) / (TOP_Y1 - TAPER_Y0)


def bot_z(y):
    if y <= TAPER_Y0:
        return -DEEP / 2
    if y >= BOT_Y1:
        return 0.0
    return -DEEP / 2 * (1 - (y - TAPER_Y0) / (BOT_Y1 - TAPER_Y0))


def jaw_stations():
    """The jaw band as cross-sections, from the tip's cut face round the +X side to the back:
    (inner point on the hole, outer point on the outline, bottom z, top z). Round the front they are
    rays from the hole's centre; from the side back they run straight across (constant y), so the
    taper (which goes by y) is exact along each one."""
    c = (0.0, HOLE[3])
    x_cut = TIP_LONG
    y_cut = se_front_y(x_cut, OUTLINE)
    phi_cut = math.atan2(x_cut, c[1] - y_cut)
    st = []
    for k in range(FRONT_STATIONS):
        phi = phi_cut + (math.pi / 2 - phi_cut) * k / (FRONT_STATIONS - 1)
        d = (math.sin(phi), -math.cos(phi))
        st.append((ray_hit(c, d, HOLE), ray_hit(c, d, OUTLINE), -DEEP / 2, DEEP / 2))
    for k in range(1, 5):                        # round the back of the hole
        x, y = se_point(math.pi / 2 + math.pi / 2 * k / 4, HOLE)
        if k == 4:
            x, y = 0.0, HOLE[3] + HOLE[1]
        st.append(((x, y), (se_x(y, OUTLINE), y), bot_z(y), top_z(y)))
    for y in (2.95, BOT_Y1, TOP_Y1, loop_end_y()):    # behind the hole, down into the boss layer
        st.append(((0.0, y), (se_x(y, OUTLINE), y), bot_z(y), top_z(y)))
    return st


def loop_end_y():
    """Where the outline's back corner runs into the boss's round side: the jaw's band stops there"""
    for y in np.arange(TOP_Y1 + 0.02, PIVOT_Y, 0.005):
        if se_x(y, OUTLINE) <= math.sqrt(max(BOSS_R ** 2 - (y - PIVOT_Y) ** 2, 0)) - 0.01:
            return float(y)
    raise RuntimeError("the loop never meets the boss")


def arm_w(y):
    """The arm's width at y: narrow at its hidden start, flared at the boss's back, then 1.3"""
    if y <= 5.7:
        return ARM_START_W + (ARM_ROOT_W - ARM_START_W) * (y - ARM_START) / (5.7 - ARM_START)
    t = min((y - 5.7) / (ARM_ROOT_TO - 5.7), 1)
    return ARM_ROOT_W + (ARM_W - ARM_ROOT_W) * (3 * t * t - 2 * t ** 3)


def ring4(inner, outer, zb, zt):
    return [(inner[0], inner[1], zb), (inner[0], inner[1], zt), (outer[0], outer[1], zt), (outer[0], outer[1], zb)]


def arm_x(y):
    """half_a's arm centre line (x at y): a smooth curve through ARM_KNOTS, straight beyond them"""
    k = ARM_KNOTS
    if y <= k[0][0]:
        return k[0][1] + k[0][2] * (y - k[0][0])
    for (y0, x0, m0), (y1, x1, m1) in zip(k, k[1:]):
        if y <= y1:
            h = y1 - y0
            t = (y - y0) / h
            return ((2 * t ** 3 - 3 * t ** 2 + 1) * x0 + (t ** 3 - 2 * t ** 2 + t) * h * m0
                    + (-2 * t ** 3 + 3 * t ** 2) * x1 + (t ** 3 - t ** 2) * h * m1)
    return k[-1][1] + k[-1][2] * (y - k[-1][0])


def arm_slope(y):
    return (arm_x(y + 1e-4) - arm_x(y - 1e-4)) / 2e-4


def arm_step_start():
    """The arm can only step down out of its layer once its inner edge (at that y) is ARM_CLEAR
    past the middle, so the two arms never pass through each other"""
    ys = np.arange(5.7, 20.0, 0.01)
    edge = [arm_x(y) + arm_w(y) / 2 * math.sqrt(1 + arm_slope(y) ** 2) for y in ys]   # the inner edge, cut across at y
    ok = [e <= -ARM_CLEAR for e in edge]
    for i in range(len(ys)):
        if all(ok[i:]):
            return float(ys[i])
    raise RuntimeError("the arms never part")


def arm_z(y, y0, y1):
    """The arm's centre height: the top layer (0.4) to y0, then a smooth step down to 0 by y1"""
    if y <= y0:
        return ARM_T / 2
    if y >= y1:
        return 0.0
    t = (y - y0) / (y1 - y0)
    return ARM_T / 2 * (1 - (3 * t * t - 2 * t ** 3))


# ---------- the parts ----------


def build_half(name, mats, turn):
    """One half: jaw (band and boss), tip, arm and grip, as four objects in world space"""
    steel_dark, steel_bright, rubber = mats
    obs = []

    def done(bm, part, mat):
        if turn:
            bm.transform(HALF_B)
        # (nothing is merged: the jaw's band and boss share a point at the boss's front, and must stay
        # two closed pieces for the inside test)
        obs.append(finish(bm, f"{name}_{part}", mat, STEEL_SMOOTH if mat != rubber else 50, merge=False))

    st = jaw_stations()

    # jaw: the band round the +X side of the loop, and the round boss around the bolt
    bm = bmesh.new()
    sweep(bm, [ring4(*s) for s in st])
    lathe_into(bm, [(0, 0), (0, BOSS_R), (BOSS_T, BOSS_R), (BOSS_T, 0)], PIVOT, (0, 0, 1), BOSS_SIDES)
    done(bm, "jaw", steel_dark)

    # tip: carries the front band on to the seam at X 0, its inner side ground back so the band
    # thins from the cut face to TIP_SEAM at the seam
    inner_cut, outer_cut = st[0][0], st[0][1]
    rings = []
    for k in range(4):
        t = k / 3
        x = TIP_LONG * (1 - t)
        outer = (x, se_front_y(x, OUTLINE)) if k else outer_cut
        inner = (inner_cut[0] * (1 - t), inner_cut[1] + (TIP_SEAM - inner_cut[1]) * t)
        rings.append(ring4(inner, outer, -DEEP / 2, DEEP / 2))
    bm = bmesh.new()
    sweep(bm, rings)
    done(bm, "tip", steel_bright)

    # arm: a flat bar with rounded edges along its centre line, stepping down from the top layer
    y0 = arm_step_start()
    y1 = max(ARM_DOWN_BY, y0 + 0.45)
    ys = [ARM_START, 5.7, 6.35] + [y0 + (y1 - y0) * k / 3 for k in range(4)] + [8.5, 11.0, 20.0]
    ys = sorted({round(y, 4) for y in ys if not (6.35 >= y0 - 0.2 and y == 6.35)})
    print(f"ARM  steps down from Y {y0:.2f} to {y1:.2f} (stations {ys})")
    ht, r = ARM_T / 2, ARM_ROUND
    rings = []
    for y in ys:
        hw = arm_w(y) / 2
        sect = [(hw, ht - r), (hw - r, ht), (-hw + r, ht), (-hw, ht - r),
                (-hw, -ht + r), (-hw + r, -ht), (hw - r, -ht), (hw, -ht + r)]
        s = arm_slope(y)
        side = Vector((1, -s, 0)).normalized()        # across the bar, level
        c = Vector((arm_x(y), y, arm_z(y, y0, y1)))
        rings.append([tuple(c + side * a + Vector((0, 0, b))) for a, b in sect])
    bm = bmesh.new()
    sweep(bm, rings)
    done(bm, "arm", steel_dark)

    # grip: the red dip, an oval tube along a straight line, a thin rim where the dip starts and a
    # rounded, slightly pointed bullet end
    a0 = Vector((GRIP_X0, GRIP_Y0, 0))
    a1 = Vector((GRIP_X1, GRIP_Y0 + GRIP_LEN, 0))
    d = (a1 - a0).normalized()
    side = Vector((d.y, -d.x, 0))
    prof = [(0.0, 0.88), (0.1, 1.0), (GRIP_LEN - GRIP_END, 1.0)]
    for u, sc in ((0.45, 0.89), (0.75, 0.64), (0.93, 0.34)):   # the bullet end
        prof.append((GRIP_LEN - GRIP_END + GRIP_END * u, sc))
    rings = []
    for along, sc in prof:
        c = a0 + (a1 - a0) * (along / GRIP_LEN)
        rings.append([tuple(c + side * (GRIP_W / 2 * sc * math.cos(th)) + Vector((0, 0, GRIP_T / 2 * sc * math.sin(th))))
                      for th in (2 * math.pi * k / GRIP_SIDES for k in range(GRIP_SIDES))])
    bm = bmesh.new()
    vr = [[bm.verts.new(v(*p)) for p in ring] for ring in rings]
    bridge(bm, vr)
    bm.faces.new(vr[0])
    tip = bm.verts.new(a1 * CM)
    for k in range(GRIP_SIDES):
        bm.faces.new([vr[-1][k], vr[-1][(k + 1) % GRIP_SIDES], tip])
    done(bm, "grip", rubber)
    return obs


def build():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    steel_dark = material("steel_dark", "#4a4d52", 0.4, 0.35)
    steel_bright = material("steel_bright", "#c9ccd1", 0.32, 0.35)
    rubber = material("rubber", "#c8281e", 0.6)
    mats = (steel_dark, steel_bright, rubber)

    halves = {}
    parts = []
    for name, turn in (("half_a", False), ("half_b", True)):
        empty = bpy.data.objects.new(name, None)
        empty.empty_display_type = "PLAIN_AXES"
        empty.location = PIVOT * CM
        bpy.context.collection.objects.link(empty)
        halves[name] = empty
        for ob in build_half(name, mats, turn):
            ob.data.transform(Matrix.Translation(-PIVOT * CM))   # its origin on the bolt's axis too
            ob.parent = empty
            ob.location = (0, 0, 0)
            parts.append(ob)

    # pivot bolt: a domed head on half_a's boss, a hidden shaft, a short rounded tail under half_b's
    bm = bmesh.new()
    zt = BOSS_T
    lathe_into(bm, [(zt, 0), (zt, HEAD_R), (zt + HEAD_TALL - HEAD_DOME, HEAD_R), (zt + HEAD_TALL, 0)],
               PIVOT, (0, 0, 1), BOLT_SIDES, start=math.pi / BOLT_SIDES)
    lathe_into(bm, [(-zt, 0), (-zt, SHAFT_R), (zt, SHAFT_R), (zt, 0)], PIVOT, (0, 0, 1), SHAFT_SIDES)
    lathe_into(bm, [(-zt, 0), (-zt, TAIL_R), (-zt - TAIL_TALL + 0.1, TAIL_R), (-zt - TAIL_TALL, 0)],
               PIVOT, (0, 0, 1), BOLT_SIDES, start=math.pi / BOLT_SIDES)
    bolt = finish(bm, "pivot_bolt", steel_bright, STEEL_SMOOTH)
    bolt.data.transform(Matrix.Translation(-PIVOT * CM))
    bolt.location = PIVOT * CM
    parts.append(bolt)
    order = [p["name"] for p in PARTS["parts"]]
    parts.sort(key=lambda ob: order.index(ob.name))
    bpy.context.view_layer.update()
    return parts, halves


def set_open(halves, angle):
    halves["half_a"].rotation_euler = (0, 0, angle)
    halves["half_b"].rotation_euler = (0, 0, -angle)
    bpy.context.view_layer.update()


# ---------- checks ----------


def world_verts(ob):
    mw = ob.matrix_world
    return [mw @ p.co for p in ob.data.vertices]


def report(parts):
    tris = 0
    lo, hi = Vector((1e9,) * 3), Vector((-1e9,) * 3)
    print("PART         X size  Y size  Z size (cm)  tris    X from..to      Y from..to      Z from..to")
    for ob in parts:
        vs = world_verts(ob)
        a = Vector([min(p[i] for p in vs) for i in range(3)])
        b = Vector([max(p[i] for p in vs) for i in range(3)])
        lo = Vector([min(lo[i], a[i]) for i in range(3)])
        hi = Vector([max(hi[i], b[i]) for i in range(3)])
        n = sum(len(p.vertices) - 2 for p in ob.data.polygons)
        tris += n
        s, a, b = (b - a) / CM, a / CM, b / CM
        print(f"{ob.name:11s}  {s.x:6.2f}  {s.y:6.2f}  {s.z:6.2f}      {n:5d}   {a.x:6.2f}..{b.x:6.2f}"
              f"  {a.y:6.2f}..{b.y:6.2f}  {a.z:6.2f}..{b.z:6.2f}")
    s = (hi - lo) / CM
    print(f"WHOLE        {s.x:6.2f}  {s.y:6.2f}  {s.z:6.2f}      {tris:5d}   (budget {PARTS['budget']['triangles']})")
    print(f"BOUNDS cm   min {tuple(round(x / CM, 2) for x in lo)}  max {tuple(round(x / CM, 2) for x in hi)}")
    print("MATERIALS", len({m.name for ob in parts for m in ob.data.materials}),
          sorted({m.name for ob in parts for m in ob.data.materials}))
    return lo, hi


def islands(ob):
    """The separate pieces of a part, as lists of polygons"""
    parent = list(range(len(ob.data.vertices)))

    def root(i):
        while parent[i] != i:
            parent[i] = parent[parent[i]]
            i = parent[i]
        return i
    for p in ob.data.polygons:
        for a, b in zip(p.vertices, p.vertices[1:]):
            parent[root(a)] = root(b)
    groups = {}
    for p in ob.data.polygons:
        groups.setdefault(root(p.vertices[0]), []).append(p.vertices[:])
    return list(groups.values())


class Solid:
    """A part in world space: one tree for distances, one per closed piece for 'is this inside?',
    and test points (corners, edge middles and face middles, so crossing faces are caught too)"""

    def __init__(self, ob, polys=None):
        vs = world_verts(ob)
        polys = polys or [p.vertices[:] for p in ob.data.polygons]
        self.tree = BVHTree.FromPolygons(vs, polys)
        self.pieces = [BVHTree.FromPolygons(vs, ps) for ps in self.split(polys, len(vs))]
        used = sorted({i for p in polys for i in p})
        self.verts = [vs[i] for i in used]
        pts = list(self.verts)
        for p in polys:
            pts.append(sum((vs[i] for i in p), Vector()) / len(p))
            for a, b in zip(p, p[1:] + p[:1]):
                pts.append((vs[a] + vs[b]) / 2)
        self.points = pts

    @staticmethod
    def split(polys, n):
        parent = list(range(n))

        def root(i):
            while parent[i] != i:
                parent[i] = parent[parent[i]]
                i = parent[i]
            return i
        for p in polys:
            for a, b in zip(p, p[1:]):
                parent[root(a)] = root(b)
        groups = {}
        for p in polys:
            groups.setdefault(root(p[0]), []).append(p)
        return list(groups.values())

    def inside(self, x):
        """Inside any closed piece? Count how many times a ray from x crosses that piece's surface."""
        d = Vector((0.31, 0.17, 0.93)).normalized()     # an odd direction, so it doesn't run along edges
        for t in self.pieces:
            hits, p = 0, x.copy()
            for _ in range(64):
                loc, _, _, _ = t.ray_cast(p, d)
                if loc is None:
                    break
                hits += 1
                p = loc + d * 1e-7
            if hits % 2 == 1:
                return True
        return False

    def depth(self, other):
        """How deep (cm) any of other's test points sit inside this"""
        deep = 0.0
        for x in other.points:
            if self.inside(x):
                deep = max(deep, self.tree.find_nearest(x)[3])
        return deep / CM


def gap(a, b):
    """(gap, deepest overlap) between two solids, in cm. Gap 0 means they touch or cross."""
    g = 0.0 if a.tree.overlap(b.tree) else min(min(b.tree.find_nearest(x)[3] for x in a.verts),
                                                min(a.tree.find_nearest(x)[3] for x in b.verts)) / CM
    return g, max(a.depth(b), b.depth(a))


# set into another part on purpose: the sunk part doesn't show, so its depth is fine
SHAFT = "the bolt's shaft runs through the bosses (hidden)"
ARM_IN_BOSS = "the arm's front end is set into the back of the boss (hidden)"
ARM_IN_GRIP = "the arm's last 1.0 cm is inside the grip (hidden)"
HIDDEN_ON_PURPOSE = {}
for h in ("half_a", "half_b"):
    for pair, why in (((f"{h}_jaw", "pivot_bolt"), SHAFT), ((f"{h}_arm", f"{h}_jaw"), ARM_IN_BOSS),
                      ((f"{h}_arm", f"{h}_grip"), ARM_IN_GRIP)):
        HIDDEN_ON_PURPOSE[pair] = HIDDEN_ON_PURPOSE[pair[::-1]] = why


def joints(parts):
    """Every part against every part its attaches_to names. A part in several pieces (the jaw's band
    and boss, the bolt's head, shaft and tail) must have every piece joined, through its other
    pieces or straight to a part it attaches to."""
    by = {ob.name: ob for ob in parts}
    solid = {n: Solid(ob) for n, ob in by.items()}
    ok = True
    print("JOINTS      part -> attaches to: gap cm, deepest overlap cm (gap must be 0, overlap under 0.1)")
    for spec in PARTS["parts"]:
        ob = by[spec["name"]]
        targets = [n for n in by if n != ob.name and re.search(rf"\b{n}\b", spec["attaches_to"])]
        for n in targets:
            g, d = gap(solid[ob.name], solid[n])
            good = g < 0.005
            note = ""
            if good and d >= 0.1:
                why = HIDDEN_ON_PURPOSE.get((ob.name, n))
                good = why is not None
                note = f"  (hidden on purpose: {why})" if why else "  <-- sinks more than 1 mm"
            ok &= good
            print(f"  {ob.name:10s} -> {n:10s}  gap {g:6.3f}  overlap {d:5.3f}  {'OK' if good else 'FIX'}{note}")
        pieces = [Solid(ob, polys) for polys in islands(ob)]
        if len(pieces) > 1:
            joined = {i for i, p in enumerate(pieces) if min(gap(p, solid[n])[0] for n in targets) < 0.005}
            grew = True
            while grew:
                grew = False
                for i, p in enumerate(pieces):
                    if i not in joined and any(gap(p, pieces[j])[0] < 0.005 for j in joined):
                        joined.add(i)
                        grew = True
            for i in range(len(pieces)):
                good = i in joined
                ok &= good
                print(f"  {ob.name:10s} piece {i + 1} of {len(pieces)}: {'joined' if good else 'FLOATING'}")
    print("JOINTS", "ALL OK" if ok else "SOME NEED FIXING")


def clash(parts, halves):
    """Closed and opened: how deep any part of one half sinks into any part of the other. Faces that
    lie on each other (the tips' seam, the backs of the jaws, the stacked bosses) count as 0."""
    a_parts = [ob for ob in parts if ob.name.startswith("half_a")]
    b_parts = [ob for ob in parts if ob.name.startswith("half_b")]
    for angle in (0.0, OPEN):
        set_open(halves, angle)
        worst = 0.0
        sa = {ob.name: Solid(ob) for ob in a_parts}
        sb = {ob.name: Solid(ob) for ob in b_parts}
        lines = []
        for na, a in sa.items():
            for nb, b in sb.items():
                d = max(a.depth(b), b.depth(a))
                worst = max(worst, d)
                if d > 0.005:
                    lines.append(f"    {na} / {nb}: {d:.3f} cm")
        print(f"CLASH opened {angle:.2f} rad: deepest {worst:.3f} cm {'OK' if worst < 0.02 else 'PASSES THROUGH'}")
        for line in lines:
            print(line)
        if angle:
            ta = world_verts(next(ob for ob in parts if ob.name == "half_a_tip"))
            tb = world_verts(next(ob for ob in parts if ob.name == "half_b_tip"))
            front_a = min(ta, key=lambda p: p.y + abs(p.x))
            front_b = min(tb, key=lambda p: p.y + abs(p.x))
            print(f"OPENED tips' cutting edges {(front_a - front_b).to_2d().length / CM:.2f} cm apart "
                  f"(half_a's moved to X {front_a.x / CM:+.2f}, half_b's to {front_b.x / CM:+.2f})")
    set_open(halves, 0.0)


def check_glb():
    """Read the exported file back: each half's node must sit on the bolt's axis, with its local Y
    (Blender's Z) along that axis"""
    with open(OUT_GLB, "rb") as f:
        data = f.read()
    n = struct.unpack_from("<I", data, 12)[0]
    gl = json.loads(data[20:20 + n])
    nodes = gl["nodes"]
    parent = {c: i for i, nd in enumerate(nodes) for c in nd.get("children", [])}

    def axis_y(q):
        x, y, z, w = q
        return (2 * (x * y - w * z), 1 - 2 * (x * x + z * z), 2 * (y * z + w * x))   # q applied to (0, 1, 0)
    by = {}
    for i, node in enumerate(nodes):
        t = node.get("translation", [0, 0, 0])
        q = node.get("rotation", [0, 0, 0, 1])
        by[node["name"]] = (t, axis_y(q))
        p = nodes[parent[i]]["name"] if i in parent else "(root)"
        print(f"GLB NODE {node['name']:11s} parent {p:8s} at (m, glTF Y up) {tuple(round(a, 4) for a in t)}"
              f"   local Y -> {tuple(round(a, 3) for a in axis_y(q))}")
    # the bolt's mesh: its middle (across X and Z) must be its node's origin, so the axis is the bolt's
    bolt = next(nd for nd in nodes if nd["name"] == "pivot_bolt")
    acc = gl["accessors"][gl["meshes"][bolt["mesh"]]["primitives"][0]["attributes"]["POSITION"]]
    mid = [(acc["min"][i] + acc["max"][i]) / 2 for i in range(3)]
    bt = by["pivot_bolt"][0]
    print(f"GLB bolt mesh middle (local) x {mid[0]:+.5f} z {mid[2]:+.5f}  -> its axis is the line along Y"
          f" through x {bt[0]:+.4f}, z {bt[2]:+.4f}")
    for h in ("half_a", "half_b"):
        t, ay = by[h]
        on_axis = abs(t[0] - bt[0]) < 1e-5 and abs(t[2] - bt[2]) < 1e-5
        along = abs(ay[1]) > 0.99999
        print(f"GLB {h}: origin on the bolt's axis {'YES' if on_axis else 'NO'}, local Y along it "
              f"{'YES' if along else 'NO'} ({'same way' if ay[1] > 0 else 'opposite way'} as the bolt's)")
    # which sign opens: turn half_a's tip about Blender +Z, and the same point about glTF +Y
    th = OPEN
    p = Vector((0.0, -PIVOT_Y, 0.0))                            # the tip, from the pivot (Blender)
    pb = Matrix.Rotation(th, 3, "Z") @ p
    g = Vector((p.x, p.z, -p.y))                                # the same point in glTF
    pg = Matrix.Rotation(th, 3, "Y") @ g
    print(f"GLB sign: Blender +{th} about Z moves half_a's tip to x {pb.x:+.3f}; glTF +{th} about Y moves it "
          f"to x {pg.x:+.3f} ({'same' if abs(pb.x - pg.x) < 1e-6 and abs(-pb.y - pg.z) < 1e-6 else 'DIFFERENT'})")
    print("GLB MESHES", len(gl["meshes"]), " MATERIALS", [m["name"] for m in gl.get("materials", [])],
          " SIZE", len(data), "bytes")


# ---------- the preview ----------


def box_of(obs):
    vs = [p for ob in obs for p in world_verts(ob)]
    lo = Vector([min(p[i] for p in vs) for i in range(3)])
    hi = Vector([max(p[i] for p in vs) for i in range(3)])
    return [Vector((x, y, z)) for x in (lo.x, hi.x) for y in (lo.y, hi.y) for z in (lo.z, hi.z)]


def box(lo, hi):
    lo, hi = Vector(lo) * CM, Vector(hi) * CM
    return [Vector((x, y, z)) for x in (lo.x, hi.x) for y in (lo.y, hi.y) for z in (lo.z, hi.z)]


def render(parts, halves):
    scene = bpy.context.scene
    for eng in ("BLENDER_EEVEE", "BLENDER_EEVEE_NEXT", "BLENDER_WORKBENCH"):
        try:
            scene.render.engine = eng
            break
        except TypeError:
            continue
    print("RENDER ENGINE", scene.render.engine)
    scene.render.film_transparent = False
    world = bpy.data.worlds.new("w")
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs[0].default_value = (0.3, 0.34, 0.4, 1)   # dark blue-grey
    world.node_tree.nodes["Background"].inputs[1].default_value = 0.9
    scene.world = world
    for rot, energy in (((50, 10, 35), 3.0), ((-120, 0, -30), 1.2)):   # a key light and a fill from below
        sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
        sun.data.energy = energy
        sun.data.use_shadow = False
        sun.rotation_euler = [math.radians(a) for a in rot]
        scene.collection.objects.link(sun)

    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    cam.data.type = "ORTHO"
    scene.collection.objects.link(cam)
    scene.camera = cam
    label = bpy.data.objects.new("label", bpy.data.curves.new("label", "FONT"))
    label.data.materials.append(material("label", "#f2f2f2", 1.0))
    label.data.materials[0].node_tree.nodes["Principled BSDF"].inputs["Emission Color"].default_value = (1, 1, 1, 1)
    label.data.materials[0].node_tree.nodes["Principled BSDF"].inputs["Emission Strength"].default_value = 0.6
    scene.collection.objects.link(label)
    label.parent = cam
    label.visible_shadow = False

    whole = box_of(parts)
    jaws = box((-2.6, -0.6, -1.9), (2.6, 7.5, 1.9))
    set_open(halves, OPEN)
    whole_open = box_of(parts)
    set_open(halves, 0.0)
    X, Y, Z = Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))
    W, H, S = 1536, 320, 384
    q3 = Vector((1, -0.8, 0.7)).normalized()
    views = [   # name, opened?, camera direction from what it looks at, up on screen, what it fits, pixels, label
        ("side", 0, X, Z, whole, (W, H), "SIDE, from +X. Up +Z, right +Y (back)"),
        ("top", 0, Z, -X, whole, (W, H), "TOP, from +Z (the game's view). Up -X, right +Y"),
        ("bottom", 0, -Z, X, whole, (W, H), "BOTTOM, from -Z. Up +X, right +Y"),
        ("front", 0, -Y, Z, whole, (S, S), "FRONT, from -Y"),
        ("jaws_top", 0, Z, Y, jaws, (S, S), "jaws from +Z"),
        ("jaws_3q", 0, Vector((0.7, -0.9, 0.8)).normalized(), Z, jaws, (S, S), "jaws, three-quarter"),
        ("jaws_below", 0, Vector((-0.6, -0.8, -0.7)).normalized(), Z, jaws, (S, S), "jaws from below-left"),
        ("open_top", 1, Z, Y, jaws, (S, S), "OPENED 0.16, from +Z"),
        ("open_3q", 1, Vector((0.7, -0.9, 0.8)).normalized(), Z, jaws, (S, S), "OPENED 0.16, 3/4"),
        ("open_below", 1, Vector((-0.6, -0.8, -0.7)).normalized(), Z, jaws, (S, S), "OPENED 0.16, below"),
        ("open_whole", 1, Z, Y, whole_open, (S, S), "OPENED 0.16, whole"),
        ("threeq", 0, q3, Z, whole, (W, 512), "three-quarter, from +X -Y +Z"),
    ]
    tiles = {}
    for name, opened, d, up, bx, (rx, ry), text in views:
        set_open(halves, OPEN if opened else 0.0)
        scene.render.resolution_x, scene.render.resolution_y = rx, ry
        zc = d
        xc = up.cross(zc).normalized()
        yc = zc.cross(xc)
        centre = sum(bx, Vector()) / len(bx)
        cam.matrix_world = Matrix.Translation(centre + d * 1.0) @ Matrix((xc, yc, zc)).transposed().to_4x4()
        half_w = max(abs((p - centre).dot(xc)) for p in bx)
        half_h = max(abs((p - centre).dot(yc)) for p in bx)
        span = max(half_w * 2, half_h * 2 * rx / ry) * 1.1      # ortho_scale is the wider side
        cam.data.ortho_scale = span
        cam.data.clip_end = 5
        label.data.body = text
        label.data.size = span * 0.035 * (512 / rx) * (1.6 if rx > 512 else 1.25)
        label.location = (-span * 0.48, span * ry / rx * 0.5 - label.data.size * 1.3, -0.3)
        path = os.path.join(bpy.app.tempdir, f"{name}.png")
        scene.render.filepath = path
        bpy.ops.render.render(write_still=True)
        img = bpy.data.images.load(path)
        tiles[name] = np.array(img.pixels[:]).reshape(ry, rx, 4)
    set_open(halves, 0.0)
    rows = [[tiles["side"]], [tiles["top"]], [tiles["bottom"]],
            [tiles["front"], tiles["jaws_top"], tiles["jaws_3q"], tiles["jaws_below"]],
            [tiles["open_top"], tiles["open_3q"], tiles["open_below"], tiles["open_whole"]],
            [tiles["threeq"]]]
    sheet = np.concatenate([np.concatenate(r, 1) for r in reversed(rows)], 0)   # Blender's rows go bottom up
    out = bpy.data.images.new("preview", sheet.shape[1], sheet.shape[0])
    out.pixels = sheet.ravel().tolist()
    out.filepath_raw = OUT_PNG
    out.file_format = "PNG"
    out.save()
    print("PREVIEW", OUT_PNG)


def export(parts, halves):
    keep = set(parts) | set(halves.values())
    for ob in bpy.data.objects:
        ob.select_set(ob in keep)
    os.makedirs(os.path.dirname(OUT_GLB), exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=OUT_GLB, export_format="GLB", use_selection=True, export_apply=True)
    print("EXPORTED", OUT_GLB)


parts, halves = build()
report(parts)
joints(parts)
clash(parts, halves)
export(parts, halves)
check_glb()
render(parts, halves)
